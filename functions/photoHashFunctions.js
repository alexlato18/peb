const { onCall, HttpsError } = require("firebase-functions/v2/https");
const { onDocumentCreated } = require("firebase-functions/v2/firestore");
const admin = require("firebase-admin");
const sharp = require("sharp");

const REGION = "europe-west1";
const GROUP_ID = "peb";
const STORAGE_BUCKET = "pebapp-dfc40.firebasestorage.app";

const HASH_VERSION = "dhash-v1-9x8";

/**
 * Backfill retroactivo.
 *
 * Recorre documentos:
 * groups/{groupId}/events/{eventId}/photos/{photoId}
 *
 * y añade:
 * - pHash
 * - imageHash
 * - imageHashAlgorithm
 * - imageHashStatus
 * - imageHashUpdatedAt
 */
exports.backfillPhotoHashes = onCall(
  {
    region: REGION,
    timeoutSeconds: 540,
    memory: "1GiB",
  },
  async (request) => {
    if (!request.auth) {
      throw new HttpsError(
        "unauthenticated",
        "Debes estar autenticado para ejecutar el backfill."
      );
    }

    const scanLimit = clampNumber(request.data?.scanLimit, 1, 10000, 5000);
    const processLimit = clampNumber(request.data?.processLimit, 1, 500, 100);
    const force = request.data?.force === true;
    const dryRun = request.data?.dryRun === true;

    const db = admin.firestore();

    const snapshot = await db
      .collectionGroup("photos")
      .limit(scanLimit)
      .get();

    const result = {
      ok: true,
      hashVersion: HASH_VERSION,
      dryRun,
      scanLimit,
      processLimit,
      scanned: snapshot.size,
      processed: 0,
      wouldProcess: 0,
      skippedAlreadyHasHash: 0,
      skippedNotImage: 0,
      skippedNoStoragePath: 0,
      success: 0,
      failed: 0,
      errors: [],
    };

    for (const photoDoc of snapshot.docs) {
      if (result.processed >= processLimit) {
        break;
      }

      const data = photoDoc.data() || {};

      if (!isImagePhoto(data)) {
        result.skippedNotImage++;
        continue;
      }

      if (!force && hasValidHash(data)) {
        result.skippedAlreadyHasHash++;
        continue;
      }

      const storagePath = getStoragePathFromPhoto(data);

      if (!storagePath) {
        result.skippedNoStoragePath++;

        if (!dryRun) {
          await photoDoc.ref.set(
            {
              imageHashStatus: "no_storage_path",
              imageHashAlgorithm: HASH_VERSION,
              imageHashUpdatedAt: admin.firestore.FieldValue.serverTimestamp(),
            },
            { merge: true }
          );
        }

        continue;
      }

      if (dryRun) {
        result.wouldProcess++;
        result.processed++;
        continue;
      }

      result.processed++;

      try {
        await hashAndSavePhoto({
          photoRef: photoDoc.ref,
          photoData: data,
          storagePath,
          force,
        });

        result.success++;
      } catch (error) {
        result.failed++;

        const errorMessage = String(error?.message || error);

        result.errors.push({
          photoPath: photoDoc.ref.path,
          storagePath,
          error: errorMessage,
        });

        await photoDoc.ref.set(
          {
            imageHashStatus: "error",
            imageHashError: errorMessage.slice(0, 500),
            imageHashAlgorithm: HASH_VERSION,
            imageHashUpdatedAt: admin.firestore.FieldValue.serverTimestamp(),
          },
          { merge: true }
        );
      }
    }

    result.ok = result.failed === 0;

    return result;
  }
);

/**
 * Hash automático para fotos nuevas.
 *
 * Cuando se cree una foto nueva en:
 * groups/{groupId}/events/{eventId}/photos/{photoId}
 *
 * calcula el hash y lo guarda.
 */
exports.hashPhotoOnCreate = onDocumentCreated(
  {
    document: "groups/{groupId}/events/{eventId}/photos/{photoId}",
    region: REGION,
    timeoutSeconds: 120,
    memory: "1GiB",
  },
  async (event) => {
    const groupId = event.params.groupId;

    if (groupId !== GROUP_ID) {
      return;
    }

    const snap = event.data;

    if (!snap) {
      return;
    }

    const data = snap.data() || {};

    if (!isImagePhoto(data)) {
      await snap.ref.set(
        {
          imageHashStatus: "skipped_not_image",
          imageHashAlgorithm: HASH_VERSION,
          imageHashUpdatedAt: admin.firestore.FieldValue.serverTimestamp(),
        },
        { merge: true }
      );
      return;
    }

    if (hasValidHash(data)) {
      return;
    }

    const storagePath = getStoragePathFromPhoto(data);

    if (!storagePath) {
      await snap.ref.set(
        {
          imageHashStatus: "no_storage_path",
          imageHashAlgorithm: HASH_VERSION,
          imageHashUpdatedAt: admin.firestore.FieldValue.serverTimestamp(),
        },
        { merge: true }
      );
      return;
    }

    try {
      await hashAndSavePhoto({
        photoRef: snap.ref,
        photoData: data,
        storagePath,
        force: false,
      });
    } catch (error) {
      await snap.ref.set(
        {
          imageHashStatus: "error",
          imageHashError: String(error?.message || error).slice(0, 500),
          imageHashAlgorithm: HASH_VERSION,
          imageHashUpdatedAt: admin.firestore.FieldValue.serverTimestamp(),
        },
        { merge: true }
      );
    }
  }
);

async function hashAndSavePhoto({
  photoRef,
  photoData,
  storagePath,
  force,
}) {
  if (!force && hasValidHash(photoData)) {
    return;
  }

  const bucket = admin.storage().bucket(STORAGE_BUCKET);
  const file = bucket.file(storagePath);

  const [exists] = await file.exists();

  if (!exists) {
    throw new Error(`No existe el archivo en Storage: ${storagePath}`);
  }

  const [buffer] = await file.download();

  const pHash = await computeDHash(buffer);

  await photoRef.set(
    {
      pHash,
      imageHash: pHash,
      imageHashAlgorithm: HASH_VERSION,
      imageHashStatus: "ok",
      imageHashError: admin.firestore.FieldValue.delete(),
      imageHashUpdatedAt: admin.firestore.FieldValue.serverTimestamp(),
    },
    { merge: true }
  );
}

/**
 * dHash 64 bits.
 *
 * Funcionamiento:
 * 1. Corrige orientación EXIF con rotate().
 * 2. Convierte a escala de grises.
 * 3. Redimensiona a 9x8.
 * 4. Compara cada pixel con el de su derecha.
 * 5. Genera 64 bits.
 * 6. Devuelve hex de 16 caracteres.
 */
async function computeDHash(buffer) {
  const raw = await sharp(buffer)
    .rotate()
    .resize(9, 8, {
      fit: "fill",
    })
    .grayscale()
    .raw()
    .toBuffer();

  let bits = "";

  for (let y = 0; y < 8; y++) {
    for (let x = 0; x < 8; x++) {
      const leftIndex = y * 9 + x;
      const rightIndex = y * 9 + x + 1;

      const left = raw[leftIndex];
      const right = raw[rightIndex];

      bits += left > right ? "1" : "0";
    }
  }

  return bitsToHex(bits);
}

function bitsToHex(bits) {
  let hex = "";

  for (let i = 0; i < bits.length; i += 4) {
    const chunk = bits.slice(i, i + 4);
    hex += parseInt(chunk, 2).toString(16);
  }

  return hex.padStart(16, "0");
}

function isImagePhoto(data) {
  const mediaType = String(data.mediaType || "").toLowerCase();
  const contentType = String(data.contentType || "").toLowerCase();
  const fileName = String(data.fileName || "").toLowerCase();

  if (mediaType === "image") return true;
  if (mediaType === "photo") return true;
  if (contentType.startsWith("image/")) return true;

  return (
    fileName.endsWith(".jpg") ||
    fileName.endsWith(".jpeg") ||
    fileName.endsWith(".png") ||
    fileName.endsWith(".webp") ||
    fileName.endsWith(".gif")
  );
}

function hasValidHash(data) {
  return (
    typeof data.pHash === "string" &&
    data.pHash.trim().length > 0 &&
    data.imageHashAlgorithm === HASH_VERSION &&
    data.imageHashStatus === "ok"
  );
}

function getStoragePathFromPhoto(data) {
  const directPath = cleanText(data.storagePath);

  if (directPath) {
    return directPath;
  }

  const downloadURL = cleanText(data.downloadURL);

  if (!downloadURL) {
    return "";
  }

  return storagePathFromDownloadUrl(downloadURL);
}

function storagePathFromDownloadUrl(downloadURL) {
  try {
    const url = new URL(downloadURL);
    const marker = "/o/";
    const index = url.pathname.indexOf(marker);

    if (index === -1) {
      return "";
    }

    const encodedPath = url.pathname.substring(index + marker.length);

    return decodeURIComponent(encodedPath);
  } catch (error) {
    return "";
  }
}

function cleanText(value) {
  return String(value || "").trim();
}

function clampNumber(value, min, max, fallback) {
  const parsed = Number(value);

  if (!Number.isFinite(parsed)) {
    return fallback;
  }

  return Math.max(min, Math.min(max, Math.floor(parsed)));
}

/**
 * Lo usaremos en la siguiente fase para comparar imágenes.
 */
exports._internal = {
  computeDHash,
};