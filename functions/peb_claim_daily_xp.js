/**
 * PEB - XP de juegos diarios y primera batalla diaria.
 * Firebase Functions v2 callable, Europe West 1.
 * No confia en el profileId ni amount enviados por el cliente.
 * Cada premio es exactamente 25 XP, maximo 1 por juego y fecha.
 */
'use strict';

const { onCall, HttpsError } = require('firebase-functions/v2/https');
const admin = require('firebase-admin');
if (!admin.apps.length) admin.initializeApp();
const db = admin.firestore();

const DAILY_GAMES = Object.freeze([
  'wordle', 'sudoku', 'loldle', 'pokedle',
  'queens', 'tango', 'zip', 'patches',
]);
const ACTIVITIES = Object.freeze([...DAILY_GAMES, 'battle']);
const XP_PER_ACTIVITY = 25;

function madridDayKey(date = new Date()) {
  const parts = new Intl.DateTimeFormat('en-GB', {
    timeZone: 'Europe/Madrid',
    year: 'numeric', month: '2-digit', day: '2-digit',
  }).formatToParts(date);
  const value = (type) => parts.find((p) => p.type === type).value;
  return `${value('year')}-${value('month')}-${value('day')}`;
}

function progressXp(currentXp, currentLevel, amount) {
  if (!Number.isInteger(currentXp) || currentXp < 0 ||
      !Number.isInteger(currentLevel) || currentLevel < 1) {
    throw new HttpsError('failed-precondition', 'Datos de XP/nivel invalidos.');
  }
  let xp = currentXp + amount;
  let level = currentLevel;
  let next = 100 + level * 50;
  while (xp >= next) {
    xp -= next;
    level++;
    next = 100 + level * 50;
  }
  return { xp, level };
}

async function claimOne({ profileId, gameId, dateKey }) {
  const characterRef = db.doc(`characters/${profileId}`);
  const rewardRef = db.doc(`rpgXpRewards/${profileId}_${dateKey}_${gameId}`);
  const battle = gameId === 'battle';
  const resultRef = battle
    ? db.doc(`dailyBattleRuns/${profileId}_${dateKey}`)
    : db.doc(`groups/peb/daily_game_results/${gameId}_${dateKey}/entries/${profileId}`);
  const sessionRef = battle ? null :
    db.doc(`groups/peb/daily_game_sessions/${gameId}_${dateKey}_${profileId}`);

  return db.runTransaction(async (tx) => {
    // Todas las lecturas ANTES de cualquier escritura.
    const priorReward = await tx.get(rewardRef);
    if (priorReward.exists) return { gameId, status: 'already_paid', xp: 0 };

    const result = await tx.get(resultRef);
    if (!result.exists) return { gameId, status: 'not_completed', xp: 0 };
    const resultData = result.data() || {};
    if (resultData.dateKey !== dateKey ||
        (battle ? resultData.userId !== profileId
          : (resultData.profileId !== profileId || resultData.gameId !== gameId))) {
      return { gameId, status: 'not_completed', xp: 0 };
    }

    if (sessionRef) {
      const sessionSnap = await tx.get(sessionRef);
      const session = sessionSnap.data() || {};
      if (!sessionSnap.exists || session.status !== 'COMPLETED' ||
          session.profileId !== profileId || session.gameId !== gameId ||
          session.dateKey !== dateKey) {
        return { gameId, status: 'not_completed', xp: 0 };
      }
    }

    const character = await tx.get(characterRef);
    if (!character.exists) {
      return { gameId, status: 'no_character', xp: 0 };
    }
    const data = character.data() || {};
    if (data.userId !== profileId) {
      throw new HttpsError('failed-precondition', 'Personaje asociado a otro perfil.');
    }
    const next = progressXp(data.xp, data.level, XP_PER_ACTIVITY);

    tx.update(characterRef, {
      xp: next.xp,
      level: next.level,
      updatedAt: new Date().toISOString(),
    });
    tx.create(rewardRef, {
      profileId, gameId, dateKey, amount: XP_PER_ACTIVITY,
      claimedAt: admin.firestore.FieldValue.serverTimestamp(),
      levelAfter: next.level,
    });
    return { gameId, status: 'awarded', xp: XP_PER_ACTIVITY,
      level: next.level, remainingXp: next.xp };
  });
}

exports.pebClaimDailyXp = onCall({ region: 'europe-west1' }, async (request) => {
  const uid = request.auth?.uid;
  if (!uid) throw new HttpsError('unauthenticated', 'Necesitas iniciar sesion.');

  const requestedProfileId = request.data?.profileId;
  if (typeof requestedProfileId !== 'string' ||
      !/^[a-zA-Z0-9_-]{1,128}$/.test(requestedProfileId)) {
    throw new HttpsError('invalid-argument', 'profileId invalido.');
  }

  // Viene de la sesion PEB, no de un UID usado como personaje.
  const sessionSnap = await db.doc(`groups/peb/sessions/${uid}`).get();
  if (!sessionSnap.exists || sessionSnap.data()?.profileId !== requestedProfileId) {
    throw new HttpsError('permission-denied', 'El perfil no coincide con la sesion.');
  }

  const syncToday = request.data?.syncToday === true;
  const gameId = request.data?.gameId;
  if (!syncToday && !ACTIVITIES.includes(gameId)) {
    throw new HttpsError('invalid-argument', 'Juego no admitido.');
  }

  const dateKey = madridDayKey();
  if (!syncToday) {
    return await claimOne({ profileId: requestedProfileId, gameId, dateKey });
  }

  const results = [];
  // Secuencial para evitar contencion al actualizar el mismo personaje.
  for (const activityId of ACTIVITIES) {
    results.push(await claimOne({
      profileId: requestedProfileId, gameId: activityId, dateKey,
    }));
  }
  return {
    dateKey,
    results,
    awardedXp: results.reduce((sum, item) => sum + item.xp, 0),
  };
});

// Pruebas matematicas sin acceder a Firebase (ver README).
exports._test = { progressXp, madridDayKey, DAILY_GAMES };
