const { randomUUID } = require('node:crypto');
const admin = require('firebase-admin');

const enabled = process.env.FIREBASE_ENABLED === 'true';
if (enabled) admin.initializeApp({ credential: admin.credential.applicationDefault(),
  projectId: process.env.FIREBASE_PROJECT_ID });
const database = enabled ? admin.firestore() : null;
const memory = new Map();

async function auth(req, res, next) {
  if (!enabled) {
    // Local mode is deliberately bound to loopback by default. Not a multi-user deployment.
    req.uid = 'local-demo';
    return next();
  }
  try {
    const header = req.get('Authorization') || '';
    if (!header.startsWith('Bearer ')) throw Error('Missing token');
    req.uid = (await admin.auth().verifyIdToken(header.slice(7))).uid;
    next();
  } catch {
    res.status(401).json({error: 'Sign in with Firebase'});
  }
}

async function put(collection, value, id = randomUUID()) {
  const record = {...value, id, updatedAt: new Date().toISOString()};
  if (database) await database.collection(collection).doc(id).set(record);
  else {
    if (!memory.has(collection)) memory.set(collection, new Map());
    memory.get(collection).set(id, record);
  }
  return record;
}

async function get(collection, id) {
  if (database) {
    const snap = await database.collection(collection).doc(id).get();
    return snap.exists ? snap.data() : null;
  }
  return memory.get(collection)?.get(id) || null;
}

async function list(collection) {
  if (database) return (await database.collection(collection).limit(5000).get()).docs.map(d => d.data());
  return Array.from(memory.get(collection)?.values() || []);
}

module.exports = { auth, put, get, list, admin, enabled };
