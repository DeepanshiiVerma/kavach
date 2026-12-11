const test = require('node:test');
const assert = require('node:assert/strict');
const {location, createSOS, updateSOS} = require('../src/safety');
test('location bounds', () => assert.throws(() => location({lat:NaN,lng:0})));
test('SOS creates and updates only own event', async () => {
  const record = await createSOS('alice',{location:{lat:12.97,lng:77.59}, reason:'check-in'});
  assert.equal(record.delivery,'no_contact');
  assert.equal(await updateSOS('bob',record.id,{stop:true}),null);
  const changed = await updateSOS('alice',record.id,{location:{lat:12.98,lng:77.59}});
  assert.equal(changed.location.lat,12.98);
  const closed = await updateSOS('alice',record.id,{stop:true});
  assert.equal(closed.status,'closed');
});
