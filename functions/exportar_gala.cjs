/**
 * Exportación de Gala PEB: exactamente 2 CSV.
 * Solo lectura: NO modifica Firestore.
 *
 * Ejecutar desde la raíz de PEB:
 *   $env:GOOGLE_APPLICATION_CREDENTIALS="C:\\ruta\\clave-servicio.json"
 *   node functions/exportar_gala.cjs
 *
 * Requiere firebase-admin instalado en functions/node_modules.
 */
'use strict';
const fs = require('node:fs');
const path = require('node:path');
const admin = require('firebase-admin');

admin.initializeApp({credential: admin.credential.applicationDefault()});
const db = admin.firestore();
const ROOT = 'groups/peb';
const OUTPUT = path.join(process.cwd(), 'exportaciones_gala');

const rows = {frases: [], momentos: []};
const seen = new Set();
const unmatchedVoteKeys = new Set();
const normalize = s => String(s || '').normalize('NFD').replace(/[\u0300-\u036f]/g, '').toLowerCase().replace(/[^a-z0-9]/g, '');
const quoteKeys = new Set([
  'phraseofyearcandidate', 'phraseoftheyearcandidate', 'fraseofyearcandidate',
  'frasedelano', 'frasedelano', 'frasedelanocandidata', 'frasedelaniocandidata',
  'frasedelanopropuesta', 'frasedelano', 'bestphrase', 'bestquote', 'frase',
  'quotecandidate', 'quoteoftheyearcandidate', 'phrasecandidate', 'frasecandidate'
]);
const momentKeys = new Set([
  'momentofyearcandidate', 'momentoofyearcandidate', 'momentodelano',
  'momentodelanocandidato', 'momentodelanopropuesto', 'momento',
  'bestmoment', 'momentcandidate', 'momentodelanio'
]);
function isTargetKey(key, kind) {
  const n = normalize(key);
  if (kind === 'frases') return quoteKeys.has(n) ||
    ((n.includes('phrase') || n.includes('frase') || n.includes('quote')) &&
      (n.includes('year') || n.includes('ano') || n.includes('candidate') || n.includes('propuesta')));
  return momentKeys.has(n) ||
    ((n.includes('moment') || n.includes('momento')) &&
      (n.includes('year') || n.includes('ano') || n.includes('candidate') || n.includes('propuesta')));
}
function asDate(value) {
  if (value?.toDate) return value.toDate().toISOString();
  if (value instanceof Date) return value.toISOString();
  if (typeof value === 'string') return value;
  return '';
}
function stringsFrom(v) {
  if (v == null) return [];
  if (typeof v === 'string' || typeof v === 'number') {
    const t = String(v).trim();
    return t ? [t] : [];
  }
  if (Array.isArray(v)) return v.flatMap(stringsFrom);
  if (typeof v === 'object') {
    for (const k of ['text', 'texto', 'content', 'contenido', 'value', 'answer', 'respuesta', 'candidate', 'candidato', 'title', 'titulo', 'description', 'descripcion', 'phrase', 'frase', 'moment', 'momento']) {
      if (v[k] != null) return stringsFrom(v[k]);
    }
  }
  return [];
}
function save(kind, text, origin, doc, {eventId = '', voterId = '', author = '', when = '', answerKey = ''} = {}) {
  const key = `${kind}|${doc}|${answerKey}|${text}`;
  if (seen.has(key)) return;
  seen.add(key);
  rows[kind].push({texto: text, origen: origin, evento_id: eventId,
    perfil_id: voterId || author, fecha: when, ruta_firestore: doc});
}
function csvCell(value) {
  let s = String(value ?? '');
  // Excel/Sheets: evita que texto proporcionado por usuarios se interprete como fórmula.
  if (/^[\s\t\r\n]*[=+@-]/.test(s)) s = "'" + s;
  return '"' + s.replace(/"/g, '""') + '"';
}
function writeCsv(file, data) {
  const keys = ['texto', 'origen', 'evento_id', 'perfil_id', 'fecha', 'ruta_firestore'];
  const output = '\uFEFF' + keys.map(csvCell).join(',') + '\r\n' +
    data.map(row => keys.map(k => csvCell(row[k])).join(',')).join('\r\n') + (data.length ? '\r\n' : '');
  fs.writeFileSync(path.join(OUTPUT, file), output, 'utf8');
}
async function readManual(kind) {
  // Las rutas de Gala pueden tener documentos directamente o subcolecciones items.
  // Revisamos ambos esquemas: ninguna lectura modifica documentos.
  const colName = kind === 'frases' ? 'phrases' : 'moments';
  const root = db.collection(`${ROOT}/gala_extras/_root/${colName}`);
  const direct = await root.get();
  for (const doc of direct.docs) {
    const data = doc.data();
    const texts = stringsFrom(data.text ?? data.texto ?? data.phrase ?? data.frase ??
      data.moment ?? data.momento ?? data.content ?? data.value);
    for (const text of texts) save(kind, text, 'manual', doc.ref.path, {
      author: String(data.createdBy ?? data.authorId ?? ''),
      when: asDate(data.createdAt ?? data.timestamp)
    });
    // Captura también documentos de colección raíz que alberguen una subcolección items.
    const nested = await doc.ref.collection('items').get();
    for (const item of nested.docs) {
      const x = item.data();
      const more = stringsFrom(x.text ?? x.texto ?? x.phrase ?? x.frase ??
        x.moment ?? x.momento ?? x.content ?? x.value);
      for (const text of more) save(kind, text, 'manual', item.ref.path, {
        author: String(x.createdBy ?? x.authorId ?? ''),
        when: asDate(x.createdAt ?? x.timestamp)
      });
    }
  }
  // Si el documento padre no existe, la subcolección puede existir igualmente.
  const itemsRoot = db.collection(`${ROOT}/gala_extras/_root/${colName}/items_root/items`);
  const extra = await itemsRoot.get();
  for (const item of extra.docs) {
    const x = item.data();
    for (const text of stringsFrom(x.text ?? x.texto ?? x.phrase ?? x.frase ??
      x.moment ?? x.momento ?? x.content ?? x.value)) {
      save(kind, text, 'manual', item.ref.path, {
        author: String(x.createdBy ?? x.authorId ?? ''),
        when: asDate(x.createdAt ?? x.timestamp)
      });
    }
  }
}
function collectAnswers(node, prefix, output) {
  if (!node || typeof node !== 'object') return;
  if (Array.isArray(node)) {
    node.forEach((v, index) => collectAnswers(v, `${prefix}.${index}`, output));
    return;
  }
  for (const [k,v] of Object.entries(node)) {
    const answerKey = prefix ? `${prefix}.${k}` : k;
    if (isTargetKey(k, 'frases')) {
      for (const text of stringsFrom(v)) output.push({kind:'frases', text, answerKey});
    } else if (isTargetKey(k, 'momentos')) {
      for (const text of stringsFrom(v)) output.push({kind:'momentos', text, answerKey});
    } else if (v && typeof v === 'object') {
      collectAnswers(v, answerKey, output);
    } else if (prefix === '' || prefix === 'answers') {
      unmatchedVoteKeys.add(answerKey);
    }
  }
}
async function readVotes() {
  const events = await db.collection(`${ROOT}/events`).get();
  let voters = 0;
  for (const event of events.docs) {
    const votes = await event.ref.collection('galaVotes').get();
    for (const vote of votes.docs) {
      voters++;
      const data = vote.data();
      const answers = data.answers ?? data.respuestas;
      const candidates = [];
      if (answers != null) collectAnswers(answers, '', candidates);
      // También admitimos que el campo esté almacenado en el documento de voto.
      collectAnswers(Object.fromEntries(Object.entries(data).filter(([k]) =>
        isTargetKey(k, 'frases') || isTargetKey(k, 'momentos'))), '', candidates);
      for (const x of candidates) save(x.kind, x.text, 'votación', vote.ref.path, {
        eventId: event.id, voterId: vote.id,
        when: asDate(data.updatedAt ?? data.createdAt ?? data.submittedAt),
        answerKey: x.answerKey
      });
    }
  }
  console.log(`Eventos revisados: ${events.size}; votos revisados: ${voters}`);
}
(async () => {
  fs.mkdirSync(OUTPUT, {recursive:true});
  await Promise.all([readManual('frases'), readManual('momentos')]);
  await readVotes();
  writeCsv('frases.csv', rows.frases);
  writeCsv('momentos.csv', rows.momentos);
  console.log(`frases.csv: ${rows.frases.length} registros`);
  console.log(`momentos.csv: ${rows.momentos.length} registros`);
  console.log(`Archivos creados en: ${OUTPUT}`);
  if (unmatchedVoteKeys.size) console.log('Otros campos de voto detectados (por si el nombre real fuese distinto):', [...unmatchedVoteKeys].sort().join(', '));
})().catch(err => {console.error('No se pudo completar la exportación:', err); process.exitCode = 1;});
