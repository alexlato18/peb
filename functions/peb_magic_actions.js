'use strict';

// PEB Granja/RPG v5. Operaciones mágicas autoritativas.
// Esta función usa Firebase Admin: las reglas de Firestore SIGUEN cerradas.
// No expongas escritura directa sobre mageSpellStates/mageSpellCasts/etc.
// IMPORTANTE: las sesiones de la versión antigua de PEB son editables por el cliente.
// Este archivo comprueba UID -> session.profileId, pero necesitas blindar las
// sesiones en el servidor antes de considerar seguras estas operaciones.
const {onCall, HttpsError} = require('firebase-functions/v2/https');
const admin = require('firebase-admin');
const {randomInt} = require('node:crypto');
const spells = require('./peb_magic_catalog.json');
const items = require('./peb_magic_items.json');
if (!admin.apps.length) admin.initializeApp();
const db = admin.firestore();
const FV = admin.firestore.FieldValue;
const TS = admin.firestore.Timestamp;
const nowMs = () => Date.now();
const days = (n) => n * 24 * 60 * 60 * 1000;
const hours = (n) => n * 60 * 60 * 1000;
const validId = (v) => typeof v === 'string' && v.length > 0 && v.length <= 160 && !v.includes('/') && v !== '.' && v !== '..';
const optionalId = (v) => v == null || v === '' ? null : validId(v) ? v : null;
const textOrNull = (v, max) => v == null ? null : typeof v === 'string' && v.length <= max ? v.trim() : null;
const error = (code, message) => { throw new HttpsError(code, message); };
const num = (v) => (typeof v === 'number' && Number.isFinite(v) ? v : 0);
const timestamp = (epoch) => TS.fromMillis(epoch);
function inventoryItem(docId, definitionId, level) {
  return {id: docId, itemDefinitionId: definitionId, itemLevel: level,
    quantity: 1, equipped: false, equippedSlot: null, acquiredAt: new Date().toISOString()};
}
function pick(values) { return values[randomInt(values.length)]; }
function effectiveSpell(canonical, raw) {
  let selected = canonical, option = raw.option;
  if (canonical.effect === 'overcast') {
    const segments = (typeof option === 'string' ? option : '').split('|');
    selected = spells[segments[0]] ? {...spells[segments[0]], id: segments[0]} : null;
    if (!selected || ['overcast', 'randomSpell'].includes(selected.effect)) {
      error('invalid-argument', 'Elige un hechizo válido para Exceso de medios.');
    }
    option = segments.length > 1 ? segments.slice(1).join('|') : null;
  }
  if (canonical.effect === 'randomSpell') {
    const roll = randomInt(100);
    const tier = roll < 5 ? 1 : roll < 20 ? 2 : roll < 50 ? 3 : roll < 80 ? 4 : roll < 95 ? 5 : 6;
    const pool = Object.entries(spells).filter(([, s]) => s.tier === tier &&
      !['overcast', 'randomSpell'].includes(s.effect) &&
      (!s.requiresTarget || validId(raw.targetId)) &&
      (!['fakePost', 'temporaryName'].includes(s.effect) ||
         (typeof raw.details === 'string' && raw.details.trim().length > 0)) &&
      (!['postCensor', 'animalTheft', 'disarm', 'summonItem'].includes(s.effect) ||
         (typeof option === 'string' && option.length > 0)));
    if (!pool.length) error('failed-precondition', 'Azar no tiene un hechizo compatible con esos parámetros.');
    const [selectedId, newSelected] = pick(pool);
    selected = {...newSelected, id: selectedId};
  }
  return {selected, option};
}
async function sessionForRequest(request, providedProfile) {
  if (!request.auth || !validId(request.auth.uid)) error('unauthenticated', 'Inicia sesión en PEB.');
  if (!validId(providedProfile)) error('invalid-argument', 'Perfil inválido.');
  const s = await db.doc(`groups/peb/sessions/${request.auth.uid}`).get();
  if (!s.exists || s.get('profileId') !== providedProfile) {
    error('permission-denied', 'Tu sesión no corresponde al perfil seleccionado.');
  }
  return providedProfile;
}

exports.pebCastMageSpell = onCall({region: 'europe-west1', timeoutSeconds: 60}, async (request) => {
  const a = request.data || {};
  const mageId = a.mageId;
  await sessionForRequest(request, mageId);
  if (!validId(a.spellId) || !spells[a.spellId]) error('invalid-argument', 'Hechizo desconocido.');
  const canonical = {...spells[a.spellId], id: a.spellId};
  const {selected: effective, option} = effectiveSpell(canonical, a);
  const targetId = optionalId(a.targetId);
  if (a.targetId && !targetId) error('invalid-argument', 'ID de objetivo inválido.');
  if (effective.requiresTarget && (!targetId || targetId === mageId)) {
    error('invalid-argument', 'Selecciona otro jugador como objetivo.');
  }
  const details = textOrNull(a.details, 500);
  if (a.details != null && details == null) error('invalid-argument', 'Texto inválido.');
  if (effective.effect === 'fakePost' && (!details || details.length > 500)) error('invalid-argument', 'Escribe un mensaje de hasta 500 caracteres.');
  if (effective.effect === 'temporaryName' && (!details || details.length > 35)) error('invalid-argument', 'El nombre debe tener entre 1 y 35 caracteres.');
  if (['postCensor', 'animalTheft', 'disarm'].includes(effective.effect) && !validId(option)) {
    error('invalid-argument', 'Selecciona un documento válido.');
  }
  if (effective.effect === 'summonItem' && !['common','uncommon','rare','epic','legendary'].includes(option)) {
    error('invalid-argument', 'Selecciona una rareza.');
  }
  const summonDays = {common:2, uncommon:5, rare:10, epic:20, legendary:45};
  const castTime = nowMs();
  const cooldownDays = canonical.effect === 'overcast' ? effective.cooldownDays * 3 :
    effective.effect === 'summonItem' ? summonDays[option] : canonical.cooldownDays;
  const nextAt = timestamp(castTime + days(cooldownDays));
  const charRef = db.doc(`characters/${mageId}`);
  const grimRef = db.doc(`mageGrimoires/${mageId}`);
  const stateRef = db.doc(`mageSpellStates/${mageId}/spells/${canonical.id}`);
  const logRef = db.collection('mageSpellCasts').doc();
  const targetRef = targetId ? db.doc(`groups/peb/profiles/${targetId}`) : null;
  const myFarmMetaRef = db.doc(`groups/peb/profiles/${mageId}/farm_meta/state`);
  const marketCreditRef = db.doc(`marketCredits/${mageId}`);
  const battleCreditRef = db.doc(`battleExtraCredits/${mageId}`);
  const rogueShieldRef = db.doc(`rogueShields/${mageId}`);
  const appBlockRef = targetId ? db.doc(`magicAppBlocks/${targetId}`) : null;
  const luckRef = db.doc(`casinoLuck/${mageId}`);
  const disarmRef = db.doc(`battleDisarms/${targetId || mageId}`);
  const postRef = effective.effect === 'postCensor' ? db.doc(`groups/peb/social_posts/${option}`) : null;
  const victimAnimalRef = effective.effect === 'animalTheft' ? db.doc(`groups/peb/profiles/${targetId}/farm_animals/${option}`) : null;
  const victimItemRef = effective.effect === 'disarm' ? db.doc(`inventories/${targetId}/items/${option}`) : null;
  const newPostRef = db.collection('groups/peb/social_posts').doc();
  const newItemRef = db.collection(`inventories/${mageId}/items`).doc();
  const newAnimalRef = db.collection(`groups/peb/profiles/${mageId}/farm_animals`).doc();
  let item = null;
  if (effective.effect === 'summonItem') {
    const candidates = items.filter((x) => x.tier === option);
    if (!candidates.length) error('failed-precondition', 'No hay objetos de esa rareza.');
    item = pick(candidates);
  }
  try {
    const message = await db.runTransaction(async (tx) => {
      // Todas las lecturas ANTES de hacer cualquier escritura.
      const [char, grim, state, target, meta, credit, battle, post, animal,
        gear, shield, block, luck, disarmed] = await Promise.all([
        tx.get(charRef), tx.get(grimRef), tx.get(stateRef),
        targetRef ? tx.get(targetRef) : Promise.resolve(null),
        effective.effect === 'extraFarmPack' ? tx.get(myFarmMetaRef) : Promise.resolve(null),
        effective.effect === 'marketReroll' ? tx.get(marketCreditRef) : Promise.resolve(null),
        effective.effect === 'extraBattle' ? tx.get(battleCreditRef) : Promise.resolve(null),
        postRef ? tx.get(postRef) : Promise.resolve(null),
        victimAnimalRef ? tx.get(victimAnimalRef) : Promise.resolve(null),
        victimItemRef ? tx.get(victimItemRef) : Promise.resolve(null),
        effective.effect === 'rogueShield' ? tx.get(rogueShieldRef) : Promise.resolve(null),
        effective.effect === 'appBlock' && appBlockRef ? tx.get(appBlockRef) : Promise.resolve(null),
        effective.effect === 'casinoWin' ? tx.get(luckRef) : Promise.resolve(null),
        effective.effect === 'disarm' ? tx.get(disarmRef) : Promise.resolve(null),
      ]);
      if (!char.exists || char.get('characterClass') !== 'mage') error('failed-precondition', 'No eres Mago o no existe tu personaje.');
      const level = Number(char.get('level'));
      const minLevel = ({1:1,2:5,3:10,4:15,5:20,6:30})[canonical.tier];
      if (!Number.isInteger(level) || level < minLevel) error('failed-precondition', 'No tienes nivel suficiente para este tier.');
      const known = grim.exists ? grim.get('learnedIds') : [];
      if (!Array.isArray(known) || !known.includes(canonical.id)) error('failed-precondition', 'No has aprendido este hechizo.');
      const prev = state.exists ? state.get('nextAvailableAt') : null;
      if (prev instanceof TS && prev.toMillis() > castTime) error('failed-precondition', 'Este hechizo todavía está en cooldown.');
      if (targetRef && !target.exists) error('not-found', 'No existe el perfil de destino.');
      let message = `Hechizo lanzado: ${effective.name}`;
      switch (effective.effect) {
        case 'irlCard':
          tx.create(newItemRef, inventoryItem(newItemRef.id, `spell_card_${effective.id}`, level));
          message = `Carta ${effective.name} añadida a tu inventario.`; break;
        case 'fakePost':
          tx.create(newPostRef, {authorId:targetId, text:details, mediaUrl:null, mediaType:'text',
            likedBy:[], reactions:{}, createdAt:FV.serverTimestamp(),
            spellForged:true, spellCastBy:mageId, spellCastId:logRef.id});
          message = 'Mensaje falso publicado en el muro.'; break;
        case 'temporaryName': {
          const original = target.get('magicOriginalName') || target.get('name');
          if (typeof original !== 'string') error('failed-precondition', 'El perfil no tiene nombre.');
          tx.update(targetRef, {magicOriginalName:original, name:details, magicCastName:details,
            magicNameExpiresAt:timestamp(castTime + days(7))});
          message = 'Nombre cambiado durante siete días.'; break;
        }
        case 'fortune':
          message = `🥠 ${pick(['El próximo sobre traerá drama.','La vaca sabe demasiado.',
            'Un Hidalgo acecha en tu futuro.','No confíes en el último en llegar.',
            'Los dados sonríen, pero el Rogue te vigila.','La granja te observa en silencio.'])}`;
          break;
        case 'marketReroll':
          tx.set(marketCreditRef, {freeRerolls: num(credit?.get('freeRerolls')) + 1,
            updatedAt: FV.serverTimestamp()}, {merge:true});
          message = 'Un reroll gratuito añadido a tu tienda.'; break;
        case 'extraFarmPack':
          tx.set(myFarmMetaRef, {extraPackCredits: num(meta?.get('extraPackCredits')) + 1,
            updatedAt:FV.serverTimestamp()}, {merge:true});
          message = 'Sobre extra disponible en la granja.'; break;
        case 'postCensor':
          if (!post?.exists || post.get('authorId') !== targetId) error('failed-precondition', 'La publicación no pertenece al objetivo.');
          tx.update(postRef, {magicHiddenUntil:timestamp(castTime + hours(24)),magicHiddenBy:mageId});
          message = 'Publicación censurada durante 24 horas.'; break;
        case 'animalTheft': {
          if (!animal?.exists) error('not-found', 'El animal ya no está en la granja.');
          const payload = {...animal.data(), ownerProfileId:mageId,senderProfileId:targetId,
            stolenByMagic:true,obtainedAt:FV.serverTimestamp()};
          delete payload.id; payload.id = newAnimalRef.id;
          tx.delete(victimAnimalRef);tx.create(newAnimalRef,payload);
          message = 'Animal robado y trasladado a tu granja.'; break;
        }
        case 'extraBattle':
          tx.set(battleCreditRef,{credits:num(battle?.get('credits'))+1},{merge:true});
          message = 'Batalla extra concedida.'; break;
        case 'disarm':
          if (!gear?.exists || gear.get('equipped') !== true) error('failed-precondition','El objeto ya no está equipado.');
          if (disarmed?.get('expiresAt') instanceof TS && disarmed.get('expiresAt').toMillis()>castTime)
            error('failed-precondition','Este jugador ya está desarmado.');
          tx.set(disarmRef,{itemId:option,expiresAt:timestamp(castTime+hours(48)),castBy:mageId});
          message = 'Desarme activado durante un máximo de 48 horas.';break;
        case 'rogueShield':
          if (shield?.get('expiresAt') instanceof TS && shield.get('expiresAt').toMillis()>castTime)
            error('failed-precondition','Ya tienes un Escudo Rogue activo.');
          tx.set(rogueShieldRef,{expiresAt:timestamp(castTime+hours(48)),ownerId:mageId});
          message = 'Escudo Rogue activado durante 48 horas.';break;
        case 'appBlock':
          if (block?.get('until') instanceof TS && block.get('until').toMillis()>castTime)
            error('failed-precondition','El usuario ya está bloqueado.');
          tx.set(appBlockRef,{until:timestamp(castTime+hours(48)),castBy:mageId,
            createdAt:FV.serverTimestamp()});
          message='Block App registrado durante 48 horas.';break;
        case 'summonItem':
          tx.create(newItemRef, inventoryItem(newItemRef.id,item.id,level));
          message = `Objeto invocado: ${item.name}.`;break;
        case 'casinoWin':
          if (num(luck?.get('charges'))>0) error('failed-precondition','Ya tienes un Dado trucado pendiente.');
          tx.set(luckRef,{charges:1,updatedAt:FV.serverTimestamp()});
          message='La próxima apuesta elegible será ganadora.';break;
        default: error('invalid-argument','El hechizo elegido no tiene un efecto permitido.');
      }
      tx.set(stateRef,{spellId:canonical.id,lastCastAt:timestamp(castTime),
        nextAvailableAt:nextAt,lastTargetId:targetId,lastTargetName:target?.get('name') || null});
      tx.create(logRef,{mageId,spellId:canonical.id,resolvedSpellId:effective.id,spellName:effective.name,
        spellTier:effective.tier,targetId,targetName:target?.get('name') || null,
        details,option:option || null,result:message,
        status:effective.effect==='irlCard'?'card_in_inventory':'applied',
        createdAt:FV.serverTimestamp()});
      return message;
    });
    return {message, castId:logRef.id, resolvedSpellId:effective.id};
  } catch (e) {
    if (e instanceof HttpsError) throw e;
    console.error('Error al lanzar hechizo PEB',e);
    error('internal','No se pudo completar el lanzamiento en Firestore. Consulta los logs de la función.');
  }
});

// Leer únicamente las piezas que el objetivo lleva EQUIPADAS, no su inventario completo.
exports.pebMagicEquippedChoices = onCall({region:'europe-west1'}, async (request) => {
  const a = request.data || {};
  await sessionForRequest(request, a.mageId);
  if (!validId(a.targetId) || a.targetId === a.mageId) error('invalid-argument','Objetivo inválido.');
  const character = await db.doc(`characters/${a.mageId}`).get();
  if (!character.exists || character.get('characterClass') !== 'mage') error('permission-denied','Solo un mago puede consultar esto.');
  const docs = await db.collection(`inventories/${a.targetId}/items`).where('equipped','==',true).limit(10).get();
  return {items: docs.docs.map((d)=>({id:d.id,itemDefinitionId:d.get('itemDefinitionId')||''}))};
});

exports.pebRedeemMageCard = onCall({region:'europe-west1'},async (request)=>{
  const a=request.data||{};
  await sessionForRequest(request,a.ownerId);
  if(!validId(a.inventoryItemId)) error('invalid-argument','ID de carta inválido.');
  const ref=db.doc(`inventories/${a.ownerId}/items/${a.inventoryItemId}`);
  const log=db.collection('mageCardRedemptions').doc();
  return db.runTransaction(async tx=>{
    const doc=await tx.get(ref);
    if(!doc.exists) error('not-found','Carta no encontrada.');
    const item=doc.data();
    if(typeof item.itemDefinitionId!=='string'||!item.itemDefinitionId.startsWith('spell_card_'))
      error('failed-precondition','El objeto no es una carta mágica.');
    const spellId=item.itemDefinitionId.slice('spell_card_'.length),spell=spells[spellId];
    if(!spell||spell.effect!=='irlCard') error('failed-precondition','Esta carta no se puede canjear.');
    if(!Number.isInteger(item.quantity)||item.quantity<1)error('failed-precondition','Cantidad inválida.');
    if(item.quantity===1)tx.delete(ref);else tx.update(ref,{quantity:item.quantity-1});
    tx.create(log,{ownerId:a.ownerId,spellId,name:spell.name,redeemedAt:FV.serverTimestamp()});
    return {message:`${spell.name} canjeada. Su efecto se resuelve en persona.`};
  });
});
