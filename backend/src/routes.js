// Google Directions and spatial risk orchestration.
const {calculateDistance} = require("./geospatial");
function decodePolyline(encoded) {
  const points = [];
  let i = 0, lat = 0, lng = 0;
  function next() {
    let result = 0, shift = 0, b;
    do {
      if (i >= encoded.length || shift > 30) throw new Error('Invalid polyline');
      b = encoded.charCodeAt(i++) - 63;
      if (b < 0 || b > 63) throw new Error('Invalid polyline');
      result |= (b & 31) << shift;
      shift += 5;
    } while (b >= 32);
    return result & 1 ? ~(result >> 1) : result >> 1;
  }
  while (i < encoded.length) {
    lat += next();
    lng += next();
    points.push([lat / 1e5, lng / 1e5]);
  }
  return points;
}

function validateCandidates(routes) {
  if (!Array.isArray(routes) || routes.length < 1 || routes.length > 10) throw Error('Provide 1–10 routes');
  const candidates = routes.map((route, i) => {
    const { path, duration_seconds } = route;
    if (!Array.isArray(path) || path.length < 2 || path.length > 5000 ||
        !path.every(p => Array.isArray(p) && p.length === 2 &&
          p.every(Number.isFinite) && Math.abs(p[0]) <= 90 && Math.abs(p[1]) <= 180) ||
        !Number.isFinite(duration_seconds) || duration_seconds <= 0 || duration_seconds > 86400)
      throw Error('Invalid candidate route');
    return { id: String(route.id ?? i).slice(0, 80), duration_seconds, path };
  });
  const first = candidates[0].path;
  for (const route of candidates.slice(1)) {
    if (calculateDistance(...first[0], ...route.path[0]) > 500 ||
        calculateDistance(...first.at(-1), ...route.path.at(-1)) > 500)
      throw Error("Candidate routes must share origin and destination");
  }
  return candidates;
}

async function getCandidates({source, destination, mode = 'walking'}) {
  const key = process.env.GOOGLE_MAPS_API_KEY;
  if (!key) throw Error('Configure GOOGLE_MAPS_API_KEY or supply candidate routes');
  if (typeof source !== 'string' || typeof destination !== 'string' ||
      !source.trim() || !destination.trim() || !['walking','driving','bicycling','transit'].includes(mode))
    throw Error('Invalid source, destination or travel mode');
  const params = new URLSearchParams({ origin: source, destination, mode, key, alternatives: 'true' });
  const response = await fetch('https://maps.googleapis.com/maps/api/directions/json?' + params,
    { signal: AbortSignal.timeout(15000) });
  const data = await response.json();
  if (!response.ok || data.status !== 'OK') throw Error('Directions unavailable: ' + (data.status || 'request failed'));
  return data.routes.map((route, i) => {
    const path = route.legs.flatMap(leg => leg.steps.flatMap(step => decodePolyline(step.polyline.points)));
    return { id: String(i), duration_seconds: route.legs.reduce((sum, leg) => sum + leg.duration.value, 0),
      path: path.length >= 2 ? path : decodePolyline(route.overview_polyline.points) };
  });
}

async function requestModel(endpoint, body, headers = {}) {
  const response = await fetch((process.env.MODEL_URL || 'http://127.0.0.1:5001') + endpoint, {
    method: 'POST', headers: {'Content-Type':'application/json', ...headers},
    body: JSON.stringify(body), signal: AbortSignal.timeout(30000)
  });
  if (!response.ok) throw Error('Risk model unavailable or rejected the request');
  return response.json();
}

module.exports = { decodePolyline, validateCandidates, getCandidates, requestModel };
