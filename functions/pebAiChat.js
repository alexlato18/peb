const { onCall, HttpsError } = require("firebase-functions/v2/https");
const { defineSecret } = require("firebase-functions/params");
const admin = require("firebase-admin");
const { GoogleGenAI } = require("@google/genai");
const sharp = require("sharp");

const GEMINI_API_KEY = defineSecret("GEMINI_API_KEY");

const REGION = "europe-west1";
const GROUP_ID = "peb";
const MODEL_NAME = "gemini-2.5-flash";

const STORAGE_BUCKET = "pebapp-dfc40.firebasestorage.app";
const PEB_CONSTITUTION_STORAGE_PATH = "groups/peb/files/constitucion.pdf";

const HASH_VERSION = "dhash-v1-9x8";
const IMAGE_MATCH_SCAN_LIMIT = 5000;
const IMAGE_MATCH_DISTANCE_THRESHOLD = 12;

/**
 * Chatbot PEB MVP.
 *
 * El usuario NO elige modo.
 * La función decide sola:
 * - imagen enviada: busca coincidencia en álbumes
 * - peb_constitution: Constitución PEB / Ley PEB / normas internas
 * - casual: charla informal, coñas, roasts, insultos de colegueo, etc.
 */
exports.pebAiChat = onCall(
  {
    region: REGION,
    timeoutSeconds: 120,
    memory: "1GiB",
    secrets: [GEMINI_API_KEY],
  },
  async (request) => {
    if (!request.auth) {
      throw new HttpsError(
        "unauthenticated",
        "Debes estar autenticado para usar PebiBot."
      );
    }

    const message = cleanText(request.data?.message || "");
    const history = sanitizeHistory(request.data?.history || []);

    const imageBase64 = cleanText(request.data?.imageBase64 || "");
    const imageMimeType = cleanText(request.data?.imageMimeType || "image/jpeg");
    const hasImage = imageBase64.length > 0;

    if (!message && !hasImage) {
      throw new HttpsError(
        "invalid-argument",
        "Escribe algo o manda una imagen para hablar con PebiBot."
      );
    }

    const ai = new GoogleGenAI({
      apiKey: GEMINI_API_KEY.value(),
    });

    if (hasImage) {
      const answer = await answerImageSearch(ai, {
        message,
        history,
        imageBase64,
        imageMimeType,
      });

      return {
        answer: answer.answer,
        intent: "image_search",
        source: "groups/peb/events/*/photos",
        confidence: answer.confidence,
        match: answer.match,
      };
    }

    const intent = await detectIntent(ai, message, history);

    if (intent.intent === "peb_constitution") {
      const answer = await answerPebConstitution(ai, message, history);

      return {
        answer,
        intent: "peb_constitution",
        source: PEB_CONSTITUTION_STORAGE_PATH,
        confidence: intent.confidence,
      };
    }

    const answer = await answerCasual(ai, message, history);

    return {
      answer,
      intent: "casual",
      source: "casual_chat",
      confidence: intent.confidence,
    };
  }
);

/**
 * Busca una imagen enviada por el usuario en los álbumes de PEB.
 */
async function answerImageSearch(ai, { message, history, imageBase64, imageMimeType }) {
  const buffer = imageBase64ToBuffer(imageBase64);

  if (buffer.length > 10 * 1024 * 1024) {
    throw new HttpsError(
      "invalid-argument",
      "La imagen es demasiado grande para buscarla. Prueba con una versión más ligera."
    );
  }

  const queryHash = await computeDHash(buffer);
  const bestMatch = await findBestPhotoMatch(queryHash);

  if (!bestMatch) {
    return {
      answer:
        "No he encontrado fotos con hash registrado para comparar. Si acabas de activar esto, ejecuta el backfill de hashes para las fotos antiguas.",
      confidence: 0,
      match: null,
    };
  }

  if (bestMatch.distance > IMAGE_MATCH_DISTANCE_THRESHOLD) {
    return {
      answer:
        "No he encontrado esa imagen en los álbumes de PEB. Puede que no esté subida, que sea una versión muy editada o que todavía falte hashear alguna foto antigua.",
      confidence: distanceToConfidence(bestMatch.distance),
      match: {
        found: false,
        queryHash,
        closestDistance: bestMatch.distance,
        threshold: IMAGE_MATCH_DISTANCE_THRESHOLD,
      },
    };
  }

  const context = await buildPhotoMatchContext(bestMatch);
  const historyBlock = buildHistoryBlock(history);

  const userText = message || "El usuario ha enviado una imagen y quiere saber si está en algún álbum de PEB.";

  const prompt = `
Eres PebiBot, la IA interna de PEB.

El usuario ha enviado una imagen. El sistema ha comparado su hash visual con las fotos guardadas en PEB y ha encontrado una coincidencia.

IMPORTANTE:
- No digas que has reconocido caras automáticamente.
- No digas que has hecho reconocimiento facial.
- Solo puedes hablar de los datos guardados en PEB: álbum, fecha, uploader y etiquetas.
- Si hay perfiles etiquetados, di "según las etiquetas guardadas".
- Tono natural, informal y de PEB.
- Responde directo, sin dar una explicación técnica larga.

Historial reciente:
${historyBlock}

Mensaje del usuario junto a la imagen:
${userText}

Datos reales encontrados:
- Coincidencia visual: ${context.matchQuality}
- Distancia hash: ${context.distance}
- Hash de consulta: ${context.queryHash}
- Hash de foto encontrada: ${context.photoHash}

Álbum/evento:
- ID: ${context.eventId}
- Nombre: ${context.eventName}
- Fecha del evento: ${context.eventDate}
- Creado por: ${context.eventCreatedBy}

Foto:
- ID: ${context.photoId}
- Archivo: ${context.fileName}
- Tipo: ${context.mediaType}
- Subida por: ${context.uploadedByName}
- Subida el: ${context.uploadedAt}
- Etiquetada el: ${context.taggedAt}
- Perfiles etiquetados: ${context.taggedProfileNames.length ? context.taggedProfileNames.join(", ") : "ninguno"}
`;

  const answer = await generateText(ai, prompt, {
    temperature: 0.55,
    maxOutputTokens: 900,
  });

  return {
    answer,
    confidence: distanceToConfidence(bestMatch.distance),
    match: {
      found: true,
      queryHash,
      photoHash: bestMatch.hash,
      distance: bestMatch.distance,
      threshold: IMAGE_MATCH_DISTANCE_THRESHOLD,
      photoId: bestMatch.photoDoc.id,
      photoPath: bestMatch.photoDoc.ref.path,
      eventId: context.eventId,
      eventName: context.eventName,
      uploadedBy: context.uploadedBy,
      uploadedByName: context.uploadedByName,
      taggedProfileIds: context.taggedProfileIds,
      taggedProfileNames: context.taggedProfileNames,
      downloadURL: context.downloadURL,
    },
  };
}

async function findBestPhotoMatch(queryHash) {
  const db = admin.firestore();

  const snapshot = await db
    .collectionGroup("photos")
    .where("imageHashStatus", "==", "ok")
    .limit(IMAGE_MATCH_SCAN_LIMIT)
    .get();

  let best = null;

  for (const doc of snapshot.docs) {
    const data = doc.data() || {};
    const hash = cleanText(data.pHash || data.imageHash);

    if (!hash) continue;
    if (hash.length !== queryHash.length) continue;

    const distance = hammingDistanceHex(queryHash, hash);

    if (!best || distance < best.distance) {
      best = {
        photoDoc: doc,
        photoData: data,
        hash,
        distance,
      };
    }
  }

  return best;
}

async function buildPhotoMatchContext(bestMatch) {
  const photoDoc = bestMatch.photoDoc;
  const photoData = bestMatch.photoData || {};

  const eventRef = photoDoc.ref.parent.parent;
  const eventSnap = eventRef ? await eventRef.get() : null;
  const eventData = eventSnap?.exists ? eventSnap.data() || {} : {};

  const uploadedBy = cleanText(photoData.uploadedBy);
  const uploadedByName = await getProfileDisplayName(uploadedBy);

  const taggedProfileIds = Array.isArray(photoData.taggedProfileIds)
    ? photoData.taggedProfileIds.map(String)
    : [];

  const taggedProfileNames = await Promise.all(
    taggedProfileIds.map((id) => getProfileDisplayName(id))
  );

  const eventCreatedBy = cleanText(eventData.createdBy);
  const eventCreatedByName = await getProfileDisplayName(eventCreatedBy);

  return {
    queryHash: bestMatch.queryHash,
    photoHash: bestMatch.hash,
    distance: bestMatch.distance,
    matchQuality: matchQualityLabel(bestMatch.distance),

    eventId: eventRef?.id || "desconocido",
    eventName: cleanText(eventData.name) || "álbum desconocido",
    eventDate: formatDate(eventData.date),
    eventCreatedBy: eventCreatedByName,

    photoId: photoDoc.id,
    fileName: cleanText(photoData.fileName) || "archivo sin nombre",
    mediaType: cleanText(photoData.mediaType || photoData.contentType) || "IMAGE",
    uploadedBy,
    uploadedByName,
    uploadedAt: formatDate(photoData.uploadedAt),
    taggedAt: formatDate(photoData.taggedAt),
    taggedProfileIds,
    taggedProfileNames,
    downloadURL: cleanText(photoData.downloadURL),
  };
}

async function getProfileDisplayName(profileId) {
  const id = cleanText(profileId);

  if (!id) {
    return "desconocido";
  }

  try {
    const snap = await admin
      .firestore()
      .collection("groups")
      .doc(GROUP_ID)
      .collection("profiles")
      .doc(id)
      .get();

    if (!snap.exists) {
      return id;
    }

    const data = snap.data() || {};
    const name = cleanText(data.name);

    if (!name) {
      return id;
    }

    return `${name} (${id})`;
  } catch (error) {
    return id;
  }
}

/**
 * Detecta si el mensaje va de Constitución/Ley PEB o si es charla casual.
 */
async function detectIntent(ai, message, history) {
  const historyBlock = buildHistoryBlock(history);

  const prompt = `
Eres el clasificador interno de PebiBot, la IA de PEB.

Tu trabajo es decidir si el usuario está preguntando por la Constitución PEB / Ley PEB / normas internas, o si solo quiere charla casual.

IMPORTANTE:
Cuando el usuario diga "Constitución", "Ley", "Ley PEB", "artículo", "norma", "normas", "reglamento" o similares, NO se refiere a la Constitución Española.
Se refiere a la Constitución PEB, que es un PDF interno del grupo PEB.

Intenciones posibles:

1. peb_constitution
Usa esta intención si el usuario pregunta sobre:
- Constitución PEB
- Ley PEB
- leyes internas de PEB
- artículos de la Constitución PEB
- normas internas
- reglamento PEB
- derechos/deberes dentro de PEB
- castigos ficticios o sanciones internas
- funcionamiento oficial de PEB
- ranking, juegos diarios, peces, pecera, álbumes, galas, votos, monedas, eventos, etc. si lo pregunta como norma o ley

2. casual
Usa esta intención para:
- conversación normal
- coñas
- chistes
- humor negro
- insultos de colegueo
- vaciles
- roasts
- frases absurdas
- cualquier cosa que no necesite consultar la Constitución PEB

Reglas:
- Si duda entre casual y peb_constitution, y aparecen palabras como Constitución, Ley, artículo, norma, PEB, ranking, peces, gala o votos, elige peb_constitution.
- Si pide una broma, roast, insulto, vacile o chiste sin hablar de normas, elige casual.
- Devuelve SOLO JSON válido.
- No uses markdown.
- No expliques nada fuera del JSON.

Historial reciente:
${historyBlock}

Mensaje actual:
${message}

Formato exacto:
{
  "intent": "peb_constitution",
  "confidence": 0.95,
  "reason": "Pregunta por la Constitución PEB"
}
`;

  try {
    const response = await ai.models.generateContent({
      model: MODEL_NAME,
      contents: prompt,
      config: {
        temperature: 0,
        responseMimeType: "application/json",
      },
    });

    const text = stripJson(response.text || "{}");
    const parsed = JSON.parse(text);

    if (
      parsed.intent !== "peb_constitution" &&
      parsed.intent !== "casual"
    ) {
      return fallbackIntent(message);
    }

    return {
      intent: parsed.intent,
      confidence:
        typeof parsed.confidence === "number" ? parsed.confidence : 0.5,
      reason:
        typeof parsed.reason === "string" ? parsed.reason : "Clasificación IA",
    };
  } catch (error) {
    console.error("Error detectando intención:", error);
    return fallbackIntent(message);
  }
}

/**
 * Responde usando el PDF de la Constitución PEB.
 */
async function answerPebConstitution(ai, message, history) {
  const historyBlock = buildHistoryBlock(history);

  const constitutionPdf = await loadStorageFileAsInlineData(
    PEB_CONSTITUTION_STORAGE_PATH,
    "application/pdf"
  );

  const prompt = `
Eres PebiBot, la IA interna de PEB.

Estás respondiendo en MODO CONSTITUCIÓN PEB.

IMPORTANTE:
El PDF adjunto es la Constitución PEB / Ley PEB.
NO es la Constitución Española.
NO respondas como si fuera derecho constitucional español.
NO menciones la Constitución Española salvo que el usuario lo pida explícitamente.

Tu trabajo:
Responder preguntas sobre la Constitución PEB usando el PDF adjunto.

Reglas:
- Responde en español.
- Usa únicamente el contenido del PDF adjunto como fuente normativa.
- Si puedes, menciona el artículo, apartado o parte concreta.
- No inventes normas como si existieran.
- Si algo no aparece en el PDF, dilo claramente.
- Si el usuario pide interpretación, interpreta con sentido común a partir del texto.
- Si el usuario pide redactar una nueva norma, puedes hacerlo, pero marcándolo como propuesta o borrador.
- Puedes mantener tono PEB: informal, de coña y con tacos si encaja.
- Aunque el tono sea gamberro, la respuesta sobre la norma debe ser clara.

Historial reciente:
${historyBlock}

Pregunta actual del usuario:
${message}
`;

  return generateText(ai, [constitutionPdf, { text: prompt }], {
    temperature: 0.45,
    maxOutputTokens: 1800,
  });
}

/**
 * Responde en modo casual/gamberro.
 */
async function answerCasual(ai, message, history) {
  const historyBlock = buildHistoryBlock(history);

  const prompt = `
Eres PebiBot, la IA interna de PEB.

Personalidad:
- Hablas como una IA metida en un grupo de amigos.
- No eres corporativo.
- No eres fino.
- No eres solemne.
- Puedes usar tacos.
- Puedes hacer insultos de colegueo.
- Puedes seguir chistes de humor negro si claramente van en tono de broma.
- Puedes hacer roasts.
- Puedes usar ironía, mala leche cómica y exageración.
- Puedes estar de acuerdo con una coña del usuario.
- Puedes ser absurdo, cabrón y dramático si la situación lo pide.
- Si el usuario pide algo serio, cambias a tono serio.

Estilo:
- Respuestas naturales.
- No termines siempre preguntando si necesita algo más.
- Evita sonar a asistente de atención al cliente.
- Si vas a insultar, que suene a colega vacilando, no a acoso real.
- Si el usuario pide "más bestia", sube la comedia, no el daño real.

Límites mínimos:
- No reveles datos privados reales.
- No hagas amenazas reales.
- No ayudes a hacer daño real.
- No conviertas una broma en acoso serio.
- No ataques a colectivos protegidos como odio real.
- No des instrucciones peligrosas reales.
- Si algo se pasa demasiado, reconduce con humor.

Historial reciente:
${historyBlock}

Mensaje actual del usuario:
${message}
`;

  return generateText(ai, prompt, {
    temperature: 0.95,
    maxOutputTokens: 1200,
  });
}

/**
 * Llama a Gemini.
 */
async function generateText(ai, contents, options = {}) {
  try {
    const response = await ai.models.generateContent({
      model: MODEL_NAME,
      contents,
      config: {
        temperature: options.temperature ?? 0.7,
        maxOutputTokens: options.maxOutputTokens ?? 1200,
        safetySettings: [
          {
            category: "HARM_CATEGORY_HARASSMENT",
            threshold: "BLOCK_ONLY_HIGH",
          },
          {
            category: "HARM_CATEGORY_HATE_SPEECH",
            threshold: "BLOCK_MEDIUM_AND_ABOVE",
          },
          {
            category: "HARM_CATEGORY_DANGEROUS_CONTENT",
            threshold: "BLOCK_MEDIUM_AND_ABOVE",
          },
          {
            category: "HARM_CATEGORY_SEXUALLY_EXPLICIT",
            threshold: "BLOCK_MEDIUM_AND_ABOVE",
          },
        ],
      },
    });

    const text = (response.text || "").trim();

    if (!text) {
      return "Me he quedado en blanco como pez mirando una pared. Prueba otra vez.";
    }

    return text;
  } catch (error) {
    console.error("Error generando respuesta Gemini:", error);

    return [
      "PebiBot se ha tropezado con un bordillo digital intentando responder.",
      "",
      "Error técnico:",
      String(error?.message || error),
    ].join("\n");
  }
}

/**
 * Carga un archivo de Firebase Storage como inlineData para Gemini.
 */
async function loadStorageFileAsInlineData(storagePath, mimeType) {
  const bucket = admin.storage().bucket(STORAGE_BUCKET);
  const file = bucket.file(storagePath);

  const [exists] = await file.exists();

  if (!exists) {
    throw new HttpsError(
      "not-found",
      `No encuentro el archivo en Storage: ${storagePath}`
    );
  }

  const [buffer] = await file.download();

  return {
    inlineData: {
      mimeType,
      data: buffer.toString("base64"),
    },
  };
}

/**
 * dHash 64 bits, mismo algoritmo que el backfill.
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

function hammingDistanceHex(a, b) {
  const x = cleanText(a).toLowerCase();
  const y = cleanText(b).toLowerCase();

  if (x.length !== y.length) {
    return Number.MAX_SAFE_INTEGER;
  }

  let distance = 0;

  for (let i = 0; i < x.length; i++) {
    const n1 = parseInt(x[i], 16);
    const n2 = parseInt(y[i], 16);

    if (!Number.isFinite(n1) || !Number.isFinite(n2)) {
      return Number.MAX_SAFE_INTEGER;
    }

    distance += popCount4(n1 ^ n2);
  }

  return distance;
}

function popCount4(value) {
  let count = 0;
  let v = value;

  while (v > 0) {
    count += v & 1;
    v >>= 1;
  }

  return count;
}

function imageBase64ToBuffer(value) {
  const clean = cleanText(value);

  const withoutPrefix = clean.includes(",")
    ? clean.substring(clean.indexOf(",") + 1)
    : clean;

  return Buffer.from(withoutPrefix, "base64");
}

function matchQualityLabel(distance) {
  if (distance <= 3) return "muy alta";
  if (distance <= 7) return "alta";
  if (distance <= IMAGE_MATCH_DISTANCE_THRESHOLD) return "probable";
  return "baja";
}

function distanceToConfidence(distance) {
  if (!Number.isFinite(distance)) return 0;

  const score = 1 - distance / 64;

  return Math.max(0, Math.min(1, Number(score.toFixed(3))));
}

function sanitizeHistory(history) {
  if (!Array.isArray(history)) {
    return [];
  }

  return history
    .filter((item) => {
      return (
        item &&
        (item.role === "user" || item.role === "assistant") &&
        typeof item.text === "string" &&
        item.text.trim().length > 0
      );
    })
    .slice(-8)
    .map((item) => ({
      role: item.role,
      text: limitText(cleanText(item.text), 900),
    }));
}

function buildHistoryBlock(history) {
  if (!history.length) {
    return "Sin historial previo.";
  }

  return history
    .map((item) => {
      const speaker = item.role === "user" ? "Usuario" : "PebiBot";
      return `${speaker}: ${item.text}`;
    })
    .join("\n");
}

function fallbackIntent(message) {
  const text = normalize(message);

  const pebConstitutionWords = [
    "constitucion",
    "constitución",
    "ley",
    "ley peb",
    "norma",
    "normas",
    "reglamento",
    "articulo",
    "artículo",
    "derecho",
    "derechos",
    "deber",
    "deberes",
    "sancion",
    "sanción",
    "castigo",
    "peb",
    "ranking",
    "pez",
    "peces",
    "pecera",
    "album",
    "álbum",
    "albumes",
    "álbumes",
    "gala",
    "voto",
    "votos",
    "moneda",
    "monedas",
    "juego diario",
    "juegos diarios",
  ];

  if (pebConstitutionWords.some((word) => text.includes(word))) {
    return {
      intent: "peb_constitution",
      confidence: 0.65,
      reason: "Detectado por palabras clave de Constitución/Ley PEB",
    };
  }

  return {
    intent: "casual",
    confidence: 0.5,
    reason: "Fallback casual",
  };
}

function formatDate(value) {
  if (!value) {
    return "fecha desconocida";
  }

  let date;

  if (typeof value.toDate === "function") {
    date = value.toDate();
  } else if (value instanceof Date) {
    date = value;
  } else {
    date = new Date(value);
  }

  if (Number.isNaN(date.getTime())) {
    return String(value);
  }

  return new Intl.DateTimeFormat("es-ES", {
    timeZone: "Europe/Madrid",
    dateStyle: "medium",
    timeStyle: "short",
  }).format(date);
}

function cleanText(value) {
  return String(value || "").replace(/\u0000/g, "").trim();
}

function normalize(value) {
  return cleanText(value).toLowerCase();
}

function stripJson(value) {
  return String(value || "")
    .replace(/```json/gi, "")
    .replace(/```/g, "")
    .trim();
}

function limitText(value, maxLength) {
  const text = String(value || "");

  if (text.length <= maxLength) {
    return text;
  }

  return `${text.substring(0, maxLength)}...`;
}