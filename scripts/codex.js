'use strict';

const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const readline = require('node:readline');

const HOUR = 3600000;
const WEEK = 168 * HOUR;
const home = process.env.CODEX_HOME || path.join(os.homedir(), '.codex');
const cache = path.join(os.homedir(), '.cache', 'claude-touchbar', 'codex');
const chatFile = path.join(os.homedir(), '.config', 'claude-touch', 'chatgpt.json');

function read(file) {
  try { return JSON.parse(fs.readFileSync(file, 'utf8')); } catch { return null; }
}

function save(file, data) {
  fs.mkdirSync(path.dirname(file), { recursive: true, mode: 0o700 });
  const tmp = file + '.' + process.pid;
  fs.writeFileSync(tmp, JSON.stringify(data), { mode: 0o600 });
  fs.renameSync(tmp, file);
}

function* files(dir) {
  if (!fs.existsSync(dir)) return;
  for (const entry of fs.readdirSync(dir, { withFileTypes: true })) {
    const file = path.join(dir, entry.name);
    if (entry.isDirectory()) yield* files(file);
    else if (entry.isFile() && file.endsWith('.jsonl')) yield file;
  }
}

// Only persist usage metadata. Repeated token_count events can report the
// same cumulative total, including quota-only updates and forked history.
async function parse(file) {
  let model = 'unknown';
  let previous;
  const events = [];
  const lines = readline.createInterface({ input: fs.createReadStream(file), crlfDelay: Infinity });
  for await (const line of lines) {
    if (!line.includes('"token_count"') && !line.includes('"turn_context"')) continue;
    let row;
    try { row = JSON.parse(line); } catch { continue; }
    const p = row?.payload;
    if (row?.type === 'turn_context' && /^[a-z0-9._-]{1,80}$/i.test(p?.model || '')) {
      model = p.model;
    }
    const t = Date.parse(row?.timestamp);
    if (row?.type !== 'event_msg' || p?.type !== 'token_count' || !Number.isFinite(t)) continue;
    const total = p.info?.total_token_usage?.total_tokens;
    const last = p.info?.last_token_usage?.total_tokens;
    const tokens = total != null && total === previous ? 0 : last;
    if (total != null) previous = total;
    const window = p.info?.model_context_window;
    const limits = p.rate_limits;
    const quota = {};
    if (limits && (!limits.limit_id || limits.limit_id === 'codex')) {
      for (const w of [limits.primary, limits.secondary]) {
        const key = { 300: 'fiveHour', 10080: 'sevenDay' }[w?.window_minutes];
        if (key && Number.isFinite(w.used_percent) && Number.isFinite(w.resets_at)) {
          quota[key] = { pct: w.used_percent, resetsAt: new Date(w.resets_at * 1000).toISOString() };
        }
      }
    }
    events.push({ t, model, total, tokens: Number.isSafeInteger(tokens) && tokens > 0 ? tokens : 0,
      context: window > 0 && last >= 0 ? Math.round(100 * last / window) : null, quota });
  }
  return events;
}

function summarize(events, now, chat) {
  const step = HOUR / 2;
  const start = Math.floor(now / step) * step - 47 * step;
  const bins = Array.from({ length: 48 }, (_, i) => ({ t: start + i * step, models: {} }));
  const history = new Map();
  const seen = new Set();
  const d = { provider: 'codex', bins, block: { tokens: 0 }, week: { tokens: 0 }, quota: {}, chat };
  for (const e of events.sort((a, b) => a.t - b.t)) {
    if (e.t < now - WEEK || e.t > now) continue;
    for (const [key, q] of Object.entries(e.quota)) {
      if (Date.parse(q.resetsAt) <= now) continue;
      d.quota[key] = q;
      d.sampled = e.t;
      if (e.t >= start) {
        const bucket = Math.floor(e.t / 300000);
        const point = history.get(bucket) || {};
        point.t = e.t;
        point[key === 'fiveHour' ? 'five' : 'seven'] = q.pct;
        history.set(bucket, point);
      }
    }
    if (!e.tokens) continue;
    const id = [e.t, e.total, e.tokens].join('/');
    if (seen.has(id)) continue;
    seen.add(id);
    // Background review calls have a separate context window.
    if (e.model !== 'codex-auto-review') {
      d.model = e.model;
      d.context = e.context;
    }
    d.activity = e.t;
    d.week.tokens += e.tokens;
    if (e.t >= now - 5 * HOUR) d.block.tokens += e.tokens;
    const bin = bins[Math.floor((e.t - start) / step)];
    if (bin) bin.models[e.model] = (bin.models[e.model] || 0) + e.tokens;
  }
  d.quotaHistory = [...history.values()];
  return d;
}

async function collect(now) {
  const index = path.join(cache, 'index.json');
  const old = read(index);
  const next = {};
  const events = [];
  for (const file of files(path.join(home, 'sessions'))) {
    const stat = fs.statSync(file);
    if (stat.mtimeMs < now - WEEK) continue;
    const key = stat.mtimeMs + '/' + stat.size;
    const item = old?.[file];
    next[file] = item?.key === key ? item : { key, events: await parse(file) };
    for (const event of next[file].events) events.push(event);
  }
  save(index, next);
  return summarize(events, now, read(chatFile));
}

const compact = n => new Intl.NumberFormat('en', { notation: 'compact', maximumFractionDigits: 1 }).format(n);
const stamp = t => new Date(t).toLocaleString('en-GB', { dateStyle: 'medium', timeStyle: 'short' });

// Eighth-block glyphs keep low percentages visible on narrow Touch Bar buttons.
function bar(pct, width) {
  const units = Math.round(Math.min(100, Math.max(0, pct)) * width * 8 / 100);
  const full = Math.floor(units / 8);
  const partial = units % 8;
  return '█'.repeat(full) + (partial ? '▏▎▍▌▋▊▉'[partial - 1] : '') +
    '░'.repeat(width - full - Number(partial > 0));
}

function format(d, mode) {
  const { fiveHour, sevenDay } = d.quota;
  const usage = (label, q, n) => label + ' ' + (q ? q.pct + '%' : compact(n) + ' tok');
  const block = 'Codex ' + usage('5H', fiveHour, d.block.tokens);
  const week = usage('7D', sevenDay, d.week.tokens);
  const model = d.model || 'No recent session';
  const context = model + (d.context == null ? '' : ' ' + bar(d.context, 4) + ' ~' + d.context + '%');
  if (mode === 'graph') return JSON.stringify(d);
  if (mode === 'block') return fiveHour ? 'Codex 5H ' + bar(fiveHour.pct, 8) + ' ' + fiveHour.pct + '%' : block;
  if (mode === 'week') return sevenDay ? '7D ' + bar(sevenDay.pct, 5) + ' ' + sevenDay.pct + '%' : week;
  if (mode === 'context') return context;
  const lines = [
    'Codex · ' + (sevenDay ? week : usage('5H', fiveHour, d.block.tokens)),
    '---', model,
    ...(d.context == null ? [] : ['Context ' + bar(d.context, 10) + ' ~' + d.context + '% used']),
    'Local tokens · 5h ' + compact(d.block.tokens) + ' · 7d ' + compact(d.week.tokens),
  ];
  for (const [label, q] of [['5h', fiveHour], ['7d', sevenDay]]) {
    if (q) lines.push(
      label + ' ' + bar(q.pct, 10) + ' ' + q.pct + '% used · ' + Math.max(0, 1000 - Math.round(q.pct * 10)) / 10 + '% left',
      'Resets ' + stamp(q.resetsAt)
    );
  }
  lines.push(d.sampled ? 'Quota sampled ' + stamp(d.sampled) : 'No current quota sample');
  if (d.chat) lines.push('ChatGPT export · ' + d.chat.count + ' prompts · imported ' + stamp(d.chat.imported));
  if (mode === 'menu') lines.push('---', 'Open ChatGPT | href=https://chatgpt.com/',
    'Open Codex usage | href=https://chatgpt.com/codex/settings/usage', 'Refresh | refresh=true');
  return lines.join('\n');
}

function importChat(paths) {
  const ids = new Set();
  if (!paths.length) throw Error('Provide extracted ChatGPT conversations JSON files');
  for (const file of paths) {
    const list = read(file);
    if (!Array.isArray(list)) throw Error('Expected a conversation array');
    for (const c of list) {
      if (!c?.mapping) throw Error('Missing conversation mapping');
      for (const [id, node] of Object.entries(c.mapping)) {
        const m = node?.message;
        if (m?.author?.role === 'user' && !m.metadata?.is_visually_hidden_from_conversation) {
          ids.add(m.id || id);
        }
      }
    }
  }
  save(chatFile, { count: ids.size, imported: Date.now() });
  return ids.size;
}

module.exports = { parse, summarize, format, importChat };
if (require.main === module) {
  const mode = process.argv[2] || 'menu';
  if (mode === 'import') console.log('ChatGPT prompts:', importChat(process.argv.slice(3)));
  else collect(Date.now()).then(d => console.log(format(d, mode)));
}
