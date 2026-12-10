/**
 * PEB: uso de consumibles por Cloud Function callable (2a gen).
 * Generado a partir del catálogo de 30 consumibles de Granja/RPG v5.
 * IMPORTANTE: las reglas antiguas permiten crear objetos y cambiar la sesión
 * desde Flutter; hay que asegurar esas operaciones antes de producción.
 */
'use strict';
const {onCall, HttpsError} = require('firebase-functions/v2/https');
const admin = require('firebase-admin');
if (!admin.apps.length) admin.initializeApp();
const db = admin.firestore();
const FieldValue = admin.firestore.FieldValue;

// El importe/efecto se decide EXCLUSIVAMENTE en el servidor.
const CONSUMABLES = {
  "piedra_de_afilar": {
    "name": "Piedra de afilar",
    "tier": "common",
    "effect": "battleBuff",
    "amount": 0,
    "stats": {
      "health": 0,
      "attack": 4,
      "defense": 0,
      "attackSpeed": 0,
      "critChance": 0,
      "critMultiplier": 0
    }
  },
  "vendaje_de_taberna": {
    "name": "Vendaje de taberna",
    "tier": "common",
    "effect": "battleBuff",
    "amount": 0,
    "stats": {
      "health": 25,
      "attack": 0,
      "defense": 0,
      "attackSpeed": 0,
      "critChance": 0,
      "critMultiplier": 0
    }
  },
  "cafe_del_dia_despues": {
    "name": "Café del día después",
    "tier": "common",
    "effect": "battleBuff",
    "amount": 0,
    "stats": {
      "health": 0,
      "attack": 0,
      "defense": 0,
      "attackSpeed": 0.1,
      "critChance": 0,
      "critMultiplier": 0
    }
  },
  "tonico_de_hierro": {
    "name": "Tónico de hierro",
    "tier": "uncommon",
    "effect": "battleBuff",
    "amount": 0,
    "stats": {
      "health": 0,
      "attack": 0,
      "defense": 6,
      "attackSpeed": 0,
      "critChance": 0,
      "critMultiplier": 0
    }
  },
  "tinta_de_criticos": {
    "name": "Tinta de críticos",
    "tier": "uncommon",
    "effect": "battleBuff",
    "amount": 0,
    "stats": {
      "health": 0,
      "attack": 0,
      "defense": 0,
      "attackSpeed": 0,
      "critChance": 0.05,
      "critMultiplier": 0
    }
  },
  "pocima_del_bocazas": {
    "name": "Pócima del bocazas",
    "tier": "uncommon",
    "effect": "battleBuff",
    "amount": 0,
    "stats": {
      "health": 0,
      "attack": 0,
      "defense": 0,
      "attackSpeed": 0,
      "critChance": 0,
      "critMultiplier": 0.2
    }
  },
  "elixir_de_las_tres": {
    "name": "Elixir de las tres",
    "tier": "rare",
    "effect": "battleBuff",
    "amount": 0,
    "stats": {
      "health": 20,
      "attack": 10,
      "defense": 0,
      "attackSpeed": 0,
      "critChance": 0,
      "critMultiplier": 0
    }
  },
  "infusion_del_duende": {
    "name": "Infusión del duende",
    "tier": "rare",
    "effect": "battleBuff",
    "amount": 0,
    "stats": {
      "health": 0,
      "attack": 6,
      "defense": 3,
      "attackSpeed": 0.12,
      "critChance": 0.02,
      "critMultiplier": 0
    }
  },
  "racion_del_campeon": {
    "name": "Ración del campeón",
    "tier": "rare",
    "effect": "battleBuff",
    "amount": 0,
    "stats": {
      "health": 55,
      "attack": 0,
      "defense": 6,
      "attackSpeed": 0,
      "critChance": 0,
      "critMultiplier": 0
    }
  },
  "pocima_de_furia": {
    "name": "Pócima de furia",
    "tier": "epic",
    "effect": "battleBuff",
    "amount": 0,
    "stats": {
      "health": 0,
      "attack": 18,
      "defense": 0,
      "attackSpeed": 0,
      "critChance": 0.07,
      "critMultiplier": 0
    }
  },
  "escudo_en_frasco": {
    "name": "Escudo en frasco",
    "tier": "epic",
    "effect": "battleBuff",
    "amount": 0,
    "stats": {
      "health": 70,
      "attack": 0,
      "defense": 10,
      "attackSpeed": 0,
      "critChance": 0,
      "critMultiplier": 0
    }
  },
  "esencia_de_critico_perfecto": {
    "name": "Esencia de crítico perfecto",
    "tier": "epic",
    "effect": "battleBuff",
    "amount": 0,
    "stats": {
      "health": 0,
      "attack": 8,
      "defense": 0,
      "attackSpeed": 0,
      "critChance": 0.09,
      "critMultiplier": 0.25
    }
  },
  "ambrosia_de_la_gala": {
    "name": "Ambrosía de la Gala",
    "tier": "legendary",
    "effect": "battleBuff",
    "amount": 0,
    "stats": {
      "health": 90,
      "attack": 18,
      "defense": 8,
      "attackSpeed": 0.16,
      "critChance": 0.05,
      "critMultiplier": 0.2
    }
  },
  "frasco_del_ultimo_superviviente": {
    "name": "Frasco del Último Superviviente",
    "tier": "legendary",
    "effect": "battleBuff",
    "amount": 0,
    "stats": {
      "health": 120,
      "attack": 20,
      "defense": 12,
      "attackSpeed": 0,
      "critChance": 0,
      "critMultiplier": 0
    }
  },
  "azucar_de_guerra": {
    "name": "Azúcar de guerra",
    "tier": "common",
    "effect": "battleBuff",
    "amount": 0,
    "stats": {
      "health": 10,
      "attack": 0,
      "defense": 0,
      "attackSpeed": 0.06,
      "critChance": 0,
      "critMultiplier": 0
    }
  },
  "tirita_del_gladiador": {
    "name": "Tirita del gladiador",
    "tier": "common",
    "effect": "battleBuff",
    "amount": 0,
    "stats": {
      "health": 15,
      "attack": 0,
      "defense": 3,
      "attackSpeed": 0,
      "critChance": 0,
      "critMultiplier": 0
    }
  },
  "chuleta_de_combate": {
    "name": "Chuleta de combate",
    "tier": "common",
    "effect": "battleBuff",
    "amount": 0,
    "stats": {
      "health": 0,
      "attack": 3,
      "defense": 2,
      "attackSpeed": 0,
      "critChance": 0,
      "critMultiplier": 0
    }
  },
  "frasco_de_eco": {
    "name": "Frasco de eco",
    "tier": "uncommon",
    "effect": "battleBuff",
    "amount": 0,
    "stats": {
      "health": 0,
      "attack": 0,
      "defense": 0,
      "attackSpeed": 0.06,
      "critChance": 0.02,
      "critMultiplier": 0
    }
  },
  "polvo_de_suerte": {
    "name": "Polvo de suerte",
    "tier": "uncommon",
    "effect": "battleBuff",
    "amount": 0,
    "stats": {
      "health": 0,
      "attack": 0,
      "defense": 0,
      "attackSpeed": 0,
      "critChance": 0.04,
      "critMultiplier": 0
    }
  },
  "pergamino_del_aprendiz": {
    "name": "Pergamino del aprendiz",
    "tier": "uncommon",
    "effect": "grantXp",
    "amount": 60,
    "stats": {
      "health": 0,
      "attack": 0,
      "defense": 0,
      "attackSpeed": 0,
      "critChance": 0,
      "critMultiplier": 0
    }
  },
  "bolsa_de_monedas_olvidada": {
    "name": "Bolsa de monedas olvidada",
    "tier": "uncommon",
    "effect": "grantCoins",
    "amount": 100,
    "stats": {
      "health": 0,
      "attack": 0,
      "defense": 0,
      "attackSpeed": 0,
      "critChance": 0,
      "critMultiplier": 0
    }
  },
  "papiro_del_veterano": {
    "name": "Papiro del veterano",
    "tier": "rare",
    "effect": "grantXp",
    "amount": 180,
    "stats": {
      "health": 0,
      "attack": 0,
      "defense": 0,
      "attackSpeed": 0,
      "critChance": 0,
      "critMultiplier": 0
    }
  },
  "cheque_de_la_gala": {
    "name": "Cheque de la Gala",
    "tier": "rare",
    "effect": "grantCoins",
    "amount": 350,
    "stats": {
      "health": 0,
      "attack": 0,
      "defense": 0,
      "attackSpeed": 0,
      "critChance": 0,
      "critMultiplier": 0
    }
  },
  "cupon_del_mercader": {
    "name": "Cupón del mercader",
    "tier": "rare",
    "effect": "freeMarketReroll",
    "amount": 1,
    "stats": {
      "health": 0,
      "attack": 0,
      "defense": 0,
      "attackSpeed": 0,
      "critChance": 0,
      "critMultiplier": 0
    }
  },
  "pase_de_la_segunda_oportunidad": {
    "name": "Pase de la segunda oportunidad",
    "tier": "rare",
    "effect": "manual",
    "amount": 0,
    "stats": {
      "health": 0,
      "attack": 0,
      "defense": 0,
      "attackSpeed": 0,
      "critChance": 0,
      "critMultiplier": 0
    }
  },
  "pergamino_de_sabiduria": {
    "name": "Pergamino de sabiduría",
    "tier": "epic",
    "effect": "grantXp",
    "amount": 500,
    "stats": {
      "health": 0,
      "attack": 0,
      "defense": 0,
      "attackSpeed": 0,
      "critChance": 0,
      "critMultiplier": 0
    }
  },
  "saco_del_botin": {
    "name": "Saco del botín",
    "tier": "epic",
    "effect": "grantCoins",
    "amount": 900,
    "stats": {
      "health": 0,
      "attack": 0,
      "defense": 0,
      "attackSpeed": 0,
      "critChance": 0,
      "critMultiplier": 0
    }
  },
  "pase_del_mercader": {
    "name": "Pase del mercader",
    "tier": "epic",
    "effect": "freeMarketReroll",
    "amount": 2,
    "stats": {
      "health": 0,
      "attack": 0,
      "defense": 0,
      "attackSpeed": 0,
      "critChance": 0,
      "critMultiplier": 0
    }
  },
  "escudo_de_antimagia": {
    "name": "Escudo de Antimagia",
    "tier": "legendary",
    "effect": "manual",
    "amount": 0,
    "stats": {
      "health": 0,
      "attack": 0,
      "defense": 0,
      "attackSpeed": 0,
      "critChance": 0,
      "critMultiplier": 0
    }
  },
  "espejo_de_rebote": {
    "name": "Espejo de Rebote",
    "tier": "legendary",
    "effect": "manual",
    "amount": 0,
    "stats": {
      "health": 0,
      "attack": 0,
      "defense": 0,
      "attackSpeed": 0,
      "critChance": 0,
      "critMultiplier": 0
    }
  }
};
const TIER_BONUS = {common: 1, uncommon: 1.08, rare: 1.18, epic: 1.32, legendary: 1.50};
function asInt(value, fallback = 0) {
  return Number.isSafeInteger(value) ? value : fallback;
}
function statsForLevel(def, level) {
  const multiplier = (1 + (Math.max(1, level) - 1) * 0.1) * TIER_BONUS[def.tier];
  const s = def.stats;
  const integer = n => n === 0 ? 0 : Math.min(999999, Math.max(1, Math.round(n * multiplier)));
  return {
    health: integer(s.health), attack: integer(s.attack), defense: integer(s.defense),
    attackSpeed: s.attackSpeed * multiplier,
    critChance: Math.max(0, Math.min(0.65, s.critChance * multiplier)),
    critMultiplier: s.critMultiplier * multiplier,
  };
}

exports.pebUseConsumable = onCall({region: 'europe-west1'}, async (request) => {
  if (!request.auth?.uid) throw new HttpsError('unauthenticated', 'Inicia sesión en PEB.');
  const data = request.data ?? {};
  const profileId = data.profileId;
  const inventoryItemId = data.inventoryItemId;
  if (typeof profileId !== 'string' || profileId.length < 1 || profileId.length > 150
      || typeof inventoryItemId !== 'string' || inventoryItemId.length < 1 || inventoryItemId.length > 150
      || profileId.includes('/') || inventoryItemId.includes('/')) {
    throw new HttpsError('invalid-argument', 'Perfil u objeto no válido.');
  }
  const sessionRef = db.doc(`groups/peb/sessions/${request.auth.uid}`);
  const itemRef = db.doc(`inventories/${profileId}/items/${inventoryItemId}`);
  const activeRef = db.doc(`battleConsumables/${profileId}`);
  const characterRef = db.doc(`characters/${profileId}`);
  const userRef = db.doc(`users/${profileId}`);
  const creditRef = db.doc(`marketCredits/${profileId}`);
  const useLogRef = db.collection('rpgConsumableUses').doc();
  const economyLogRef = db.collection('economyLogs').doc();

  try {
    return await db.runTransaction(async tx => {
      // Leer antes de escribir para mantener atomicidad.
      const [sessionSnap, itemSnap] = await Promise.all([tx.get(sessionRef), tx.get(itemRef)]);
      if (!sessionSnap.exists || sessionSnap.get('profileId') !== profileId) {
        throw new HttpsError('permission-denied', 'El perfil no coincide con tu sesión.');
      }
      if (!itemSnap.exists) throw new HttpsError('not-found', 'No tienes este consumible.');
      const inv = itemSnap.data();
      const definition = CONSUMABLES[inv.itemDefinitionId];
      if (!definition) throw new HttpsError('failed-precondition', 'El objeto no es un consumible válido.');
      if (!Number.isSafeInteger(inv.quantity) || inv.quantity < 1) {
        throw new HttpsError('failed-precondition', 'No quedan unidades de este objeto.');
      }
      const itemLevel = asInt(inv.itemLevel, 1);
      if (itemLevel < 1 || itemLevel > 500) {
        throw new HttpsError('failed-precondition', 'Nivel de objeto no válido.');
      }
      let effectSnapshot = null;
      if (definition.effect === 'battleBuff') effectSnapshot = await tx.get(activeRef);
      if (definition.effect === 'grantXp') effectSnapshot = await tx.get(characterRef);
      if (definition.effect === 'grantCoins') effectSnapshot = await tx.get(userRef);
      if (definition.effect === 'freeMarketReroll') effectSnapshot = await tx.get(creditRef);
      if (definition.effect === 'battleBuff' && effectSnapshot.exists) {
        throw new HttpsError('failed-precondition', 'Ya tienes un potenciador preparado para la próxima batalla.');
      }
      const now = new Date().toISOString();
      let message;
      switch (definition.effect) {
        case 'battleBuff':
          tx.set(activeRef, {
            itemDefinitionId: inv.itemDefinitionId,
            itemLevel,
            stats: statsForLevel(definition, itemLevel),
            preparedAt: FieldValue.serverTimestamp(),
          });
          message = 'Potenciador preparado para tu siguiente batalla.';
          break;
        case 'grantXp': {
          if (!effectSnapshot?.exists) throw new HttpsError('failed-precondition', 'No tienes personaje RPG.');
          const char = effectSnapshot.data();
          if (char.userId !== profileId || !Number.isSafeInteger(char.level) || !Number.isSafeInteger(char.xp)) {
            throw new HttpsError('failed-precondition', 'Los datos del personaje no son válidos.');
          }
          let xp = char.xp + definition.amount;
          let level = char.level;
          while (xp >= 100 + level * 50) {xp -= 100 + level * 50; level++;}
          tx.update(characterRef, {xp, level, updatedAt: now});
          message = `+${definition.amount} XP. ¡Revisa tu nivel!`;
          break;
        }
        case 'grantCoins': {
          const oldCoins = asInt(effectSnapshot?.get('coins'), 0);
          const newCoins = oldCoins + definition.amount;
          tx.set(userRef, {coins: newCoins, updatedAt: now}, {merge: true});
          tx.create(economyLogRef, {
            userId: profileId, type: 'add', amount: definition.amount,
            reason: `consumable_${inv.itemDefinitionId}`,
            coinsBefore: oldCoins, coinsAfter: newCoins, createdAt: now,
          });
          message = `+${definition.amount} monedas añadidas.`;
          break;
        }
        case 'freeMarketReroll': {
          const count = asInt(effectSnapshot?.get('freeRerolls'), 0);
          tx.set(creditRef, {
            freeRerolls: count + definition.amount,
            updatedAt: FieldValue.serverTimestamp(),
          }, {merge: true});
          message = `+${definition.amount} reroll(s) gratis para el mercado.`;
          break;
        }
        case 'manual':
          message = 'Uso social registrado. El efecto se resuelve fuera de la app.';
          break;
        default:
          throw new HttpsError('failed-precondition', 'Efecto no reconocido.');
      }
      if (inv.quantity === 1) tx.delete(itemRef);
      else tx.update(itemRef, {quantity: inv.quantity - 1});
      tx.create(useLogRef, {
        userId: profileId,
        itemDefinitionId: inv.itemDefinitionId,
        itemName: definition.name,
        effectType: definition.effect,
        effectAmount: definition.amount,
        status: definition.effect === 'manual' ? 'pending_real_world' : 'applied',
        usedAt: FieldValue.serverTimestamp(),
      });
      return {message, itemDefinitionId: inv.itemDefinitionId};
    });
  } catch (err) {
    if (err instanceof HttpsError) throw err;
    console.error('Error en pebUseConsumable', err);
    throw new HttpsError('internal', 'No se pudo consumir el objeto.');
  }
});
