'use strict';

const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { execFileSync } = require('node:child_process');
const { parse, summarize, format } = require('../scripts/codex');

function temp(t) {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'touch-test-'));
  t.after(() => fs.rmSync(dir, { recursive: true, force: true }));
  return dir;
}

test('weekly-only primary, repeated totals, copied history and incomplete lines', async t => {
  const file = path.join(temp(t), 'session.jsonl');
  const now = Date.now();
  const event = {
    timestamp: new Date(now).toISOString(), type: 'event_msg',
    payload: {
      type: 'token_count',
      info: { last_token_usage: { total_tokens: 150 }, total_token_usage: { total_tokens: 900 },
        model_context_window: 1000 },
      rate_limits: { primary: { window_minutes: 10080, used_percent: 7, resets_at: now / 1000 + 3600 } },
    },
  };
  fs.writeFileSync(file, [{ type: 'turn_context', payload: { model: 'gpt-test' } }, event,
    { ...event, timestamp: new Date(now + 1).toISOString() }].map(x => JSON.stringify(x)).join('\n') + '\n{"token_count":');
  const events = await parse(file);
  const d = summarize([...events, ...events], now + 2);
  assert.equal(d.bins.length, 48);
  assert.equal(d.bins[47].models['gpt-test'], 150);
  assert.equal(d.context, 15);
  assert.equal(format(d, 'block'), 'Codex 5H 150 tok');
  assert.equal(format(d, 'week'), '7D ▍░░░░ 7%');
  assert.equal(format(summarize(events, now + 6 * 3600000), 'week'), '7D 150 tok');
  assert.equal(summarize(events, now + 8 * 86400000).week.tokens, 0);
});

test('empty sessions and ChatGPT import retain only aggregate metadata', t => {
  const dir = temp(t);
  const run = (...args) => execFileSync(process.execPath, [require.resolve('../scripts/codex'), ...args],
    { env: { HOME: dir }, encoding: 'utf8' });
  assert.match(run('menu'), /No current quota sample/);
  const file = path.join(dir, 'export.json');
  const message = role => ({ message: { author: { role }, content: 'private' } });
  fs.writeFileSync(file, JSON.stringify([{ mapping: { a: message('user'), b: message('assistant') } }]));
  run('import', file, file);
  const d = JSON.parse(run('graph'));
  assert.equal(d.chat.count, 1);
  assert.deepEqual(Object.keys(d.chat), ['count', 'imported']);
  assert.match(run('menu'), /ChatGPT export/);
});

test('quota meters handle zero, full, decimal values and absent context', () => {
  const d = summarize([], Date.now());
  d.quota.fiveHour = { pct: 100, resetsAt: Date.now() };
  d.quota.sevenDay = { pct: 0, resetsAt: Date.now() };
  assert.equal(format(d, 'block'), 'Codex 5H ████████ 100%');
  assert.equal(format(d, 'week'), '7D ░░░░░ 0%');
  assert.doesNotMatch(format(d, 'menu'), /Context/);
  d.context = 50;
  d.quota.sevenDay.pct = 12.3;
  assert.match(format(d, 'context'), /██░░ ~50%/);
  assert.match(format(d, 'menu'), /12.3% used · 87.7% left/);
});

test('background reviews contribute tokens without replacing the session meter', () => {
  const now = Date.now();
  const d = summarize([
    { t: now - 1, model: 'gpt-test', context: 25, tokens: 5, quota: {} },
    { t: now, model: 'codex-auto-review', context: 80, tokens: 3, quota: {} },
  ], now);
  assert.equal(d.context, 25);
  assert.equal(d.week.tokens, 8);
});
