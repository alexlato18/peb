'use strict';
// Cloud Functions v2. Toda la escritura del Pasaporte Cervecero se valida en servidor.
const {onCall, HttpsError} = require('firebase-functions/v2/https');
const admin = require('firebase-admin');
const crypto = require('node:crypto');
const countries = require('./peb_beer_countries.json');
if (!admin.apps.length) admin.initializeApp();
const db = admin.firestore();
const F = admin.firestore.FieldValue;
const config = {region:'europe-west1',timeoutSeconds:60,maxInstances:10};
const base = 'groups/peb';

function fail(code,message){throw new HttpsError(code,message);}
function validId(s){return typeof s==='string' && s.length>0 && s.length<=140 &&
  !s.includes('/') && s!=='.' && s!=='..';}
function clean(s,max,{required=false}={}){
  if (s==null && !required)return '';
  if(typeof s!=='string')fail('invalid-argument','Se esperaba texto.');
  const t=s.replace(/\s+/gu,' ').trim();
  if(t.length>max || (required&&t.length<2))fail('invalid-argument','Texto demasiado largo o vacío.');
  return t;
}
function normalized(s){
  return s.toLowerCase().normalize('NFD').replace(/[\u0300-\u036f]/g,'')
    .replace(/[’'`]/g,'').replace(/[^a-z0-9]+/g,' ').trim().replace(/\s+/g,' ');
}
function beerIdFrom(name,brewery,code){
  return 'beer_'+crypto.createHash('sha256')
    .update(`${normalized(name)}|${normalized(brewery)}|${code}`)
    .digest('hex').slice(0,32);
}
function optionalNumber(s){
  if(s===null || s===undefined || s==='')return null;
  if(typeof s!=='number' || !Number.isFinite(s) || s<0 || s>80)
    fail('invalid-argument','Graduación no válida.');
  return s;
}
function ratingValue(v){
  if(typeof v!=='number' || !Number.isFinite(v) || v<0 || v>10 ||
    Math.round(v*2)!==v*2)fail('invalid-argument','La nota debe ir de 0 a 10 en pasos de 0,5.');
  return v;
}
function dateKey(v){
  if(typeof v!=='string' || !/^\d{4}-\d\d-\d\d$/.test(v) ||
    !Number.isFinite(Date.parse(v+'T00:00:00Z')) ||
    new Date(v+'T00:00:00Z').toISOString().slice(0,10)!==v ||
    v > new Date(Date.now()+24*60*60*1000).toISOString().slice(0,10)){
    fail('invalid-argument','Fecha inválida o posterior a hoy.');
  }
  return v;
}
function photoExt(v){
  if(v===null || v===undefined || v==='')return null;
  if(!['jpg','jpeg','png','webp'].includes(v))
    fail('invalid-argument','Extensión de imagen no admitida.');
  return v;
}
async function profileFor(request,requested){
  if(!request.auth?.uid)fail('unauthenticated','Inicia sesión.');
  if(!validId(requested))fail('invalid-argument','Perfil incorrecto.');
  const session=await db.doc(`${base}/sessions/${request.auth.uid}`).get();
  if(!session.exists || session.get('profileId')!==requested){
    fail('permission-denied','La sesión no coincide con el perfil seleccionado.');
  }
  return requested;
}
function publicCatalogRecord(data,profileId){
  const name=clean(data.name,100,{required:true});
  const brewery=clean(data.brewery,100,{required:true});
  const countryCode=data.countryCode;
  if(typeof countryCode!=='string'|| !Object.prototype.hasOwnProperty.call(countries,countryCode))
    fail('invalid-argument','Selecciona un país válido.');
  return {name,brewery,countryCode,searchName:normalized(name),
    style:clean(data.style,60)||null,abv:optionalNumber(data.abv),
    addedBy:profileId,createdAt:F.serverTimestamp(),coverPath:null};
}

exports.pebBeerCreate=onCall(config,async(request)=>{
  const data=request.data||{};
  const profileId=await profileFor(request,data.profileId);
  const entry=publicCatalogRecord(data,profileId);
  const beerId=beerIdFrom(entry.name,entry.brewery,entry.countryCode);
  const ref=db.doc(`${base}/beer_catalog/${beerId}`);
  let created=true;
  try {await ref.create(entry);}
  catch(e){
    if(e.code===6 || e.code==='already-exists')created=false;
    else throw e;
  }
  return {beerId,created};
});

exports.pebBeerSaveTasting=onCall(config,async(request)=>{
  const data=request.data||{};
  const profileId=await profileFor(request,data.profileId);
  const tastingId=data.tastingId, beerId=data.beerId;
  if(!validId(tastingId)||!validId(beerId))fail('invalid-argument','Identificador inválido.');
  const rating=ratingValue(data.rating);
  const day=dateKey(data.dateKey);
  const place=clean(data.place,120),comment=clean(data.comment,1000);
  const ext=photoExt(data.photoExt);
  const imagePath=ext?`${base}/beer_tastings/${profileId}/${tastingId}.${ext}`:null;
  if(imagePath){
    const [exists]=await admin.storage().bucket().file(imagePath).exists();
    if(!exists)fail('failed-precondition','La foto todavía no está subida a Storage.');
  }
  const beerRef=db.doc(`${base}/beer_catalog/${beerId}`);
  const tastingCollection=db.collection(`${base}/profiles/${profileId}/beer_tastings`);
  const tastingRef=tastingCollection.doc(tastingId);
  const unlockRef=db.doc(`${base}/profiles/${profileId}/beer_unlocks/${beerId}`);
  const reviewRef=db.doc(`${base}/beer_reviews/${beerId}/members/${profileId}`);
  const statsRef=db.doc(`${base}/beer_stats/${profileId}`);
  let first=false;
  await db.runTransaction(async(tx)=>{
    // Todas las lecturas ANTES de las escrituras (requisito de Firestore).
    const beer=await tx.get(beerRef);
    if(!beer.exists)fail('not-found','No existe la cerveza en el catálogo.');
    const previous=await tx.get(tastingRef);
    const sameBeer=await tx.get(tastingCollection.where('beerId','==',beerId));
    const already=await tx.get(unlockRef);
    if(previous.exists && previous.get('beerId')!==beerId){
      fail('failed-precondition','No puedes cambiar la cerveza de una degustación existente.');
    }
    const values=[];
    sameBeer.docs.forEach(d=>{if(d.id!==tastingId)values.push(Number(d.get('rating')));});
    values.push(rating);
    const ownAvg=values.reduce((a,b)=>a+b,0)/values.length;
    first=!already.exists;
    tx.set(tastingRef,{beerId,profileId,rating,dateKey:day,place,comment,
      photoExt:ext,createdAt:previous.exists?previous.get('createdAt'):F.serverTimestamp(),
      updatedAt:F.serverTimestamp()});
    tx.set(reviewRef,{profileId,beerId,rating:ownAvg,tastingCount:values.length,
      updatedAt:F.serverTimestamp()},{merge:true});
    if(first){
      tx.set(unlockRef,{beerId,profileId,countryCode:beer.get('countryCode'),
        unlockedAt:F.serverTimestamp()});
      tx.set(statsRef,{profileId,unlockedTotal:F.increment(1),
        byCountry:{[beer.get('countryCode')]:F.increment(1)},
        updatedAt:F.serverTimestamp()},{merge:true});
    }
  });
  return {ok:true,firstUnlock:first};
});

exports.pebBeerDeleteTasting=onCall(config,async(request)=>{
  const data=request.data||{};
  const profileId=await profileFor(request,data.profileId);
  const tastingId=data.tastingId;
  if(!validId(tastingId))fail('invalid-argument','Degustación inválida.');
  const tastings=db.collection(`${base}/profiles/${profileId}/beer_tastings`);
  const tastingRef=tastings.doc(tastingId);
  let deletedPhotoPath=null;
  await db.runTransaction(async(tx)=>{
    const old=await tx.get(tastingRef);
    if(!old.exists)fail('not-found','Degustación no encontrada.');
    const beerId=old.get('beerId');
    const beerRef=db.doc(`${base}/beer_catalog/${beerId}`);
    const beer=await tx.get(beerRef);
    const all=await tx.get(tastings.where('beerId','==',beerId));
    const unlockRef=db.doc(`${base}/profiles/${profileId}/beer_unlocks/${beerId}`);
    const reviewRef=db.doc(`${base}/beer_reviews/${beerId}/members/${profileId}`);
    const statsRef=db.doc(`${base}/beer_stats/${profileId}`);
    const unlock=await tx.get(unlockRef);
    const remaining=all.docs.filter(d=>d.id!==tastingId)
      .map(d=>Number(d.get('rating')));
    tx.delete(tastingRef);
    if(remaining.length){
      const avg=remaining.reduce((a,b)=>a+b,0)/remaining.length;
      tx.set(reviewRef,{profileId,beerId,rating:avg,
        tastingCount:remaining.length,updatedAt:F.serverTimestamp()},{merge:true});
    }else{
      tx.delete(reviewRef);
      if(unlock.exists){
        tx.delete(unlockRef);
        if(beer.exists){
          tx.set(statsRef,{profileId,unlockedTotal:F.increment(-1),
            byCountry:{[beer.get('countryCode')]:F.increment(-1)},
            updatedAt:F.serverTimestamp()},{merge:true});
        }
      }
    }
    const ext=old.get('photoExt');
    if(ext)deletedPhotoPath=`${base}/beer_tastings/${profileId}/${tastingId}.${ext}`;
  });
  if(deletedPhotoPath){
    try{await admin.storage().bucket().file(deletedPhotoPath).delete({ignoreNotFound:true});}
    catch(e){console.warn('Foto huérfana en Storage:',deletedPhotoPath,e);}
  }
  return {ok:true};
});

exports.pebBeerSetCover=onCall(config,async(request)=>{
  const data=request.data||{};
  const profileId=await profileFor(request,data.profileId);
  const beerId=data.beerId,extension=photoExt(data.extension);
  if(!validId(beerId)||!extension)fail('invalid-argument','Imagen inválida.');
  const path=`${base}/beer_covers/${profileId}/${beerId}.${extension}`;
  const [exists]=await admin.storage().bucket().file(path).exists();
  if(!exists)fail('failed-precondition','Sube primero la imagen.');
  const ref=db.doc(`${base}/beer_catalog/${beerId}`);
  await db.runTransaction(async(tx)=>{
    const snap=await tx.get(ref);
    if(!snap.exists)fail('not-found','Cerveza no encontrada.');
    if(snap.get('coverPath'))fail('already-exists','La cerveza ya tiene foto de catálogo.');
    tx.update(ref,{coverPath:path,coverAddedBy:profileId,coverAddedAt:F.serverTimestamp()});
  });
  return {ok:true};
});

// Exportación de utilidades puras para pruebas unitarias.
exports._test={normalized,beerIdFrom,ratingValue,dateKey};
