const test = require('node:test');
const assert = require('node:assert/strict');
const { localGuide } = require('../src/guidance');
test('first aid does not match FIR', () => assert.match(localGuide('first aid').answer,/medical help/i));
test('Zero FIR question matches legal guidance', () => assert.match(localGuide('What is a Zero FIR?').answer,/legal advice/i));
