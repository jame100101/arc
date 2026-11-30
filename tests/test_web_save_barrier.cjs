'use strict';
// Browser-adapter contract only. Actual storage and reload are exercised in Chromium.
const assert = require('node:assert/strict');
const { readFileSync } = require('node:fs');
const { join } = require('node:path');
const { runInNewContext } = require('node:vm');
const src = readFileSync(join(__dirname, '../scripts/campaign/web_save_barrier.gd'), 'utf8');
const body = src.match(/const INSTALL := """([\s\S]*?)"""/)[1];
const raw = '{"generation":7,"receipt":"调度清单"}';
function execute(samples, fault = '') {
  let stamp = 0, serial = 0, inComplete = false, reads = 0, opened = 0, closed = 0;
  let blocked = false; const timers = new Map(), callbacks = [];
  const encode = value => new TextEncoder().encode(value);
  const setTimeout = (fn, n) => { timers.set(++serial, { fn, at: stamp + n }); return serial; };
  const clearTimeout = id => timers.delete(id);
  const window = {};
  const db = {
    close() { closed++; },
    transaction(name, mode) {
      assert.equal(name, 'FILE_DATA'); assert.equal(mode, 'readonly');
      if (fault === 'transaction-throws') throw Error('access unavailable');
      const q = {}, tx = {
        objectStore(store) { assert.equal(store, 'FILE_DATA'); return {get(path) {
          assert.equal(path, '/userfs/test/arc_web_preview_v1.json');
          setTimeout(() => {
            const v = samples[Math.min(reads++, samples.length - 1)];
            q.result = v === null ? undefined : {contents: encode(v)};
            q.onsuccess();
          }, 1);
          if (fault !== 'stall') setTimeout(() => {
            if (fault === 'abort') { tx.onabort(); return; }
            inComplete = true; tx.oncomplete(); inComplete = false;
          }, 5);
          return q;
        }}; },
      };
      return tx;
    },
  };
  const indexedDB = {open(name) {
    assert.equal(name, '/userfs'); opened++;
    if (fault === 'open-throws') throw Error('storage denied');
    const q = {result: db, transaction: {abort() { blocked = true; setTimeout(() => q.onerror(), 0); }}};
    setTimeout(() => {
      if (fault === 'upgrade') q.onupgradeneeded();
      else if (fault === 'blocked') q.onblocked();
      else if (fault === 'open-error') q.onerror();
      else q.onsuccess();
    }, 0);
    return q;
  }};
  runInNewContext(body, {window, indexedDB, TextDecoder, setTimeout, clearTimeout, performance: {now: () => stamp}});
  window.arcReadSavedProfile('/userfs/test/arc_web_preview_v1.json', raw, ok => {
    if (ok) assert(inComplete, 'must wait for transaction completion');
    callbacks.push(ok);
  });
  while (timers.size) {
    const [id, t] = [...timers.entries()].sort((a,b) => a[1].at - b[1].at)[0];
    if (t.at > 6300) throw Error('unbounded retry');
    timers.delete(id); stamp = t.at; t.fn();
  }
  assert.equal(opened, 1);
  if (fault === 'upgrade') assert(blocked, 'do not create missing Godot FS schema');
  if (!fault) assert.equal(closed, 1);
  return callbacks;
}
assert.deepEqual(execute([raw]), [true]);
assert.deepEqual(execute(['{"generation":6}','{"generation":7,"receipt":"wrong"}',raw]), [true]);
assert.deepEqual(execute([null]), [false]);
assert.deepEqual(execute(['{"generation":7,"receipt":"wrong"}']), [false]);
for (const f of ['open-throws','open-error','blocked','upgrade','transaction-throws','abort','stall'])
  assert.deepEqual(execute([raw],f), [false], f);
console.log('ARC_WEB_SAVE_BARRIER 11 PASS 0 FAIL');
