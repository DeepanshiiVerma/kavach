const { put, get } = require('./store');

function location(value) {
  if (!value || !Number.isFinite(value.lat) || !Number.isFinite(value.lng) ||
      Math.abs(value.lat) > 90 || Math.abs(value.lng) > 180) throw Error('Valid location required');
  return {lat: value.lat, lng: value.lng};
}

async function deliver(event, type) {
  const url = process.env.SOS_WEBHOOK_URL;
  if (!url || !process.env.SOS_WEBHOOK_TOKEN) return 'not_configured';
  try {
    if (!url.startsWith('https://')) throw Error('HTTPS required');
    const response = await fetch(url, {method: 'POST',
      headers: {'Content-Type': 'application/json', Authorization: 'Bearer ' + process.env.SOS_WEBHOOK_TOKEN,
        'Idempotency-Key': type === 'sos' ? event.id : event.id + ':' + type + ':' + event.updatedAt},
      body: JSON.stringify({eventId: event.id, type, to: event.contact, location: event.location, reason: event.reason}),
      signal: AbortSignal.timeout(8000)});
    return response.ok ? 'provider_accepted' : 'provider_rejected';
  } catch {
    return 'provider_unavailable';
  }
}

async function createSOS(uid, body) {
  const contact = String(body.contact || '').trim();
  if (contact && !/^\+?[0-9]{7,15}$/.test(contact)) throw Error('Invalid trusted contact number');
  const event = await put('sosEvents', {
    uid, location: location(body.location), contact,
    reason: String(body.reason || 'manual').slice(0, 80),
    status: 'active', delivery: contact ? 'queued' : 'no_contact',
    createdAt: new Date().toISOString()
  });
  if (!contact) return event;
  const outbox = await put('sosOutbox', {eventId: event.id, contact, location: event.location,
    delivery: 'queued'}, event.id);
  const delivery = await deliver(event, 'sos');
  await put('sosOutbox', {...outbox, delivery}, outbox.id);
  return put('sosEvents', {...event, delivery}, event.id);
}

async function updateSOS(uid, id, body) {
  const event = await get('sosEvents', id);
  if (!event || event.uid !== uid) return null;
  if (event.status !== 'active') return event;
  const changed = await put('sosEvents', body.stop === true
    ? {...event, status: 'closed'} : {...event, location: location(body.location)}, id);
  if (!changed.contact || event.delivery !== 'provider_accepted') return changed;
  const updateDelivery = await deliver(changed, body.stop === true ? 'closed' : 'location_update');
  return put('sosEvents', {...changed, updateDelivery}, id);
}

module.exports = {location, createSOS, updateSOS};
