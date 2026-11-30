// Run with node tests/test_web_camera_distance.cjs. No browser or saved profiles used.
'use strict';
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');
const source = fs.readFileSync(process.argv[2] || path.join(__dirname, '../scripts/game/field_preferences.gd'), 'utf8');
function literal(name) {
  const m = source.match(new RegExp('const '+name+' := """([\\s\\S]*?)"""'));
  assert.ok(m, name);return m[1];
}
const key = literal('WEB_DISTANCE_KEY');
const read = literal('WEB_READ_DISTANCE').replace('%s', key);
const write = value => literal('WEB_WRITE_DISTANCE').replace('%s', key).replace('%s', String(value));
const data = new Map();
const localStorage = {
  getItem(k) { return data.get(k) ?? null; },
  setItem(k, v) { data.set(k, v); },
};
function evalAt(js, pathname = '/arc/', storage = localStorage) {
  return vm.runInNewContext(js, {
    localStorage: storage, URL, location: { href: 'https://game.example' + pathname },
  });
}

assert.equal(evalAt(read), null);
evalAt(write(4.2));
assert.equal(evalAt(read), 4.2);
evalAt(write(1.8), '/arc/index.html?version=2');
assert.equal(evalAt(read), 1.8);
assert.equal(evalAt(read, '/another/'), null);
evalAt(write(3.1), '/another/');
assert.equal(evalAt(read), 1.8);
assert.equal(evalAt(read, '/another/'), 3.1);
assert.deepEqual([...data.keys()], ['arc.camera-distance.v1:/arc/', 'arc.camera-distance.v1:/another/']);
for (const value of ['', '  ', 'no-number', 'NaN', 'Infinity', '-Infinity']) {
  data.set('arc.camera-distance.v1:/arc/', value);
  assert.equal(evalAt(read), null, JSON.stringify(value));
}
const unavailable = { getItem() { throw Error('denied'); }, setItem() { throw Error('denied'); } };
assert.equal(evalAt(read, '/arc/', unavailable), null);
assert.doesNotThrow(() => evalAt(write(2.3), '/arc/', unavailable));
console.log('ARC_WEB_CAMERA_DISTANCE_OK');
