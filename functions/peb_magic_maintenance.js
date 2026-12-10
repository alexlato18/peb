// Firebase Functions v2. Importar desde el index.js real:
// exports.pebMagicMaintenance = require('./peb_magic_maintenance').pebMagicMaintenance;
// Instalar firebase-functions >= 4, firebase-admin.
const {onSchedule} = require('firebase-functions/v2/scheduler');
const admin = require('firebase-admin');
if (!admin.apps.length) admin.initializeApp();
const db = admin.firestore();

exports.pebMagicMaintenance = onSchedule({
  schedule: 'every 5 minutes',
  region: 'europe-west1',
  timeZone: 'Europe/Madrid',
  retryCount: 3,
}, async () => {
  const now=admin.firestore.Timestamp.now();
  const profiles=db.collection('groups/peb/profiles');
  // Paginar durante el mantenimiento para evitar batches de >500 escrituras.
  const restore=await profiles.where('magicNameExpiresAt','<=',now).limit(350).get();
  for(const snap of restore.docs){
    await db.runTransaction(async tx=>{
      const curr=await tx.get(snap.ref);
      if(!curr.exists) return;
      const v=curr.data();
      if(!v.magicNameExpiresAt || v.magicNameExpiresAt.toMillis()>Date.now()) return;
      const updates={magicNameExpiresAt:admin.firestore.FieldValue.delete(),
        magicOriginalName:admin.firestore.FieldValue.delete(),
        magicCastName:admin.firestore.FieldValue.delete()};
      if(v.name===v.magicCastName && typeof v.magicOriginalName==='string'){
        updates.name=v.magicOriginalName;
      }
      tx.update(snap.ref,updates);
    });
  }
  const blockDocs=await db.collection('magicAppBlocks').where('until','<=',now).limit(350).get();
  if(!blockDocs.empty){
    const batch=db.batch();
    for(const d of blockDocs.docs)batch.delete(d.ref);
    await batch.commit();
  }
  const censored=await db.collection('groups/peb/social_posts')
    .where('magicHiddenUntil','<=',now).limit(350).get();
  if(!censored.empty){
    const batch=db.batch();
    for(const d of censored.docs){
      batch.update(d.ref,{magicHiddenUntil:admin.firestore.FieldValue.delete(),
        magicHiddenBy:admin.firestore.FieldValue.delete()});
    }
    await batch.commit();
  }
});
