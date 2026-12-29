'use strict';

const test = require('node:test');
const assert = require('node:assert/strict');
const path = require('node:path');
const os = require('node:os');
const fs = require('node:fs');
const { execFileSync } = require('node:child_process');

test('audio controls survive repeated installs and preserve configured buttons', t => {
  const home = fs.mkdtempSync(path.join(os.tmpdir(), 'touch-audio-'));
  t.after(() => fs.rmSync(home, { recursive: true, force: true }));
  const file = path.join(home, 'Library/Application Support/MTMR/items.json');
  const run = (...args) => execFileSync(process.execPath,
    [require.resolve('../scripts/merge-items'), ...args], { env: { HOME: home } });
  const read = () => JSON.parse(fs.readFileSync(file, 'utf8'));
  run();
  run();
  const items = read();
  assert.deepEqual(items.slice(0, 5).map(i => i.type),
    ['brightnessDown', 'brightnessUp', 'volumeDown', 'volumeUp', 'mute']);
  items[3].width = 52;
  fs.writeFileSync(file, JSON.stringify(items.filter(i => i.type !== 'mute')));
  run('--audio-only');
  run('--audio-only');
  assert.deepEqual(read(), items);
  assert.ok(items.at(-1).image.base64);
  fs.writeFileSync(file, JSON.stringify(items.slice(0, -1)));
  run('--lock-only');
  run('--lock-only');
  assert.deepEqual(read(), items);
  assert.equal(items.filter(i => i.actions?.[0]?.executablePath === '/usr/bin/osascript').length, 1);
});
