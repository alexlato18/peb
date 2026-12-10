'use strict';
/**
 * Modo por defecto: dry-run. Para escribir: --apply.
 * Ejecución: node functions/seed_beer_catalog.cjs --apply
 * Requiere credenciales ADC de Firebase Admin y ejecutar en el proyecto correcto.
 */
const admin=process.argv.includes('--apply')?require('firebase-admin'):null;
const crypto=require('node:crypto');
const seed=require('./peb_beer_seed.json');
if(process.argv.includes('--apply') && !admin.apps.length)admin.initializeApp();
const db=process.argv.includes('--apply')?admin.firestore():null;
const norm=s=>s.toLowerCase().normalize('NFD').replace(/[\u0300-\u036f]/g,'')
  .replace(/[’'`]/g,'').replace(/[^a-z0-9]+/g,' ').trim().replace(/\s+/g,' ');
const idFor=x=>'beer_'+crypto.createHash('sha256')
 .update(`${norm(x.name)}|${norm(x.brewery)}|${x.countryCode}`)
 .digest('hex').slice(0,32);
(async()=>{
 const apply=process.argv.includes('--apply');
 let newCount=0,existing=0;
 for(const row of seed){
  const id=idFor(row);
  if(!apply){console.log(`DRY ${row.countryCode} ${row.name}`);continue;}
  const ref=db.doc(`groups/peb/beer_catalog/${id}`);
  try{
   await ref.create({...row,searchName:norm(row.name),addedBy:'SEED',
     coverPath:null,abv:null,createdAt:admin.firestore.FieldValue.serverTimestamp()});
   newCount++;
  }catch(e){if(e.code===6 || e.code==='already-exists')existing++;
    else throw e;}
 }
 console.log(apply?`Importación: ${newCount} añadidas, ${existing} existentes.`:
   `Simulación: ${seed.length} entradas. Vuelve a ejecutar con --apply para importar.`);
})().catch(e=>{console.error(e);process.exitCode=1;});
