require('dotenv').config();
const express = require('express');
const { getCandidates, validateCandidates, requestModel } = require('./routes');
const { auth, put, list } = require('./store');
const { location, createSOS, updateSOS } = require('./safety');
const { guidance } = require('./guidance');

const app = express();
app.use(express.json({limit:'1mb'}));
const run = fn => (req, res) => Promise.resolve(fn(req,res)).catch(error => {
  // Never log API keys or request bodies.
  res.status(400).json({error: String(error.message).replace(/AIza[\w-]+/g,'[redacted]')});
});
app.get('/health', (_, res) => res.json({ok: true, project: 'Kavach'}));

app.post('/safest-route', auth, run(async (req,res) => {
  const alpha = req.body.alpha ?? .35;
  if (!Number.isFinite(alpha) || alpha < 0 || alpha > 1) throw Error('alpha must be between 0 and 1');
  const routes = validateCandidates(req.body.routes || await getCandidates(req.body));
  res.json(await requestModel('/rank', {routes, alpha}));
}));

app.post('/reports', auth, run(async (req,res) => {
  const categories = ['poor_lighting','deserted','safe_spot'];
  if (!categories.includes(req.body.category)) throw Error('Unknown category');
  const report = await put('communityReports', {...location(req.body.location),
    category: req.body.category, approved: false, uid: req.uid});
  res.status(201).json({id: report.id, status:'pending review'});
}));
app.get('/reports', auth, run(async (_,res) => {
  const records = await list('communityReports');
  res.json(records.filter(r => r.approved).map(({id, lat, lng, category}) => ({id, lat, lng, category})));
}));
app.post('/sos', auth, run(async (req,res) => res.status(201).json(await createSOS(req.uid, req.body))));
app.patch('/sos/:id', auth, run(async (req,res) => {
  const event = await updateSOS(req.uid, req.params.id, req.body);
  if (!event) return res.status(404).json({error:'Incident not found'});
  res.json(event);
}));
app.post('/guidance', auth, run(async (req,res) => {
  if (typeof req.body.query !== 'string' || !req.body.query.trim() || req.body.query.length > 1000)
    throw Error('Enter a question of at most 1000 characters');
  res.json(await guidance(req.body.query, req.uid));
}));
app.use((_,res) => res.status(404).json({error:'Not found'}));

if (require.main === module) {
  const host = process.env.HOST || '127.0.0.1';
  if (host !== '127.0.0.1' && process.env.FIREBASE_ENABLED !== 'true')
    throw Error('Firebase authentication is required for a non-loopback deployment');
  app.listen(Number(process.env.PORT || 8080), host, () => console.log('Kavach API ready on ' + host));
}
module.exports = app;
