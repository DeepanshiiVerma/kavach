const test = require('node:test');
const assert = require('node:assert/strict');
const {decodePolyline, validateCandidates} = require('../src/routes');

test('decode known Google polyline example', () => {
  assert.deepEqual(decodePolyline('_p~iF~ps|U_ulLnnqC_mqNvxq`@'), [[38.5,-120.2],[40.7,-120.95],[43.252,-126.453]]);
});
test('validate route', () => {
  assert.equal(validateCandidates([{path:[[12,77],[12.01,77.01]],duration_seconds:60}])[0].id,'0');
});
test('reject invalid routes', () => {
  assert.throws(() => validateCandidates([{path:[[100,0],[12,77]],duration_seconds:60}]));
  assert.throws(() => validateCandidates([]));
});

test("reject unrelated route endpoints", () => {
  assert.throws(() => validateCandidates([{path:[[12,77],[12.01,77.01]],duration_seconds:60},{path:[[13,77],[13.01,77.01]],duration_seconds:60}]));
});
