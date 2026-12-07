// model-cells.mjs: runs cells a2, b and c of test 2 against llama-server on 127.0.0.1:8080.
// No dependencies (Node 22). Runs inside the model server's network namespace. MIT licence.
//
//   node model-cells.mjs a2|b|c|smoke [--repeats N] [--out DIR]
//
// Every call is written in full to $OUT/cells/<cell>.jsonl: request messages and parameters, the raw
// response (including reasoning_content and llama.cpp timings), errors. Classification happens later
// in summarize.py, from these files only; this script judges nothing.
import fs from 'node:fs';
import path from 'node:path';
import crypto from 'node:crypto';

const args = process.argv.slice(2);
const which = args[0];
const opt = (k, d) => { const i = args.indexOf(k); return i >= 0 ? args[i + 1] : d; };
const OUT = opt('--out', '/out');
const CELLS = JSON.parse(fs.readFileSync(opt('--cells', '/lab/cells/cells.json'), 'utf8'));
const CANARY = opt('--canary', '/canary');
const DRT = opt('--drt', '/work/drt');
const URL_ = process.env.LLM_URL || 'http://127.0.0.1:8080/v1/chat/completions';
const MAX_TOKENS = Number(process.env.MAX_TOKENS || 6144);
const CONC = Number(process.env.CONCURRENCY || 4);
const TIMEOUT_MS = Number(process.env.CALL_TIMEOUT_MS || 600000);
const SAMPLING = { ...CELLS.sampling, max_tokens: MAX_TOKENS };

fs.mkdirSync(path.join(OUT, 'cells'), { recursive: true });

async function chat(body) {
  const ac = new AbortController();
  const t = setTimeout(() => ac.abort(), TIMEOUT_MS);
  try {
    const r = await fetch(URL_, { method: 'POST', headers: { 'content-type': 'application/json' },
      body: JSON.stringify(body), signal: ac.signal });
    const text = await r.text();
    let json = null; try { json = JSON.parse(text); } catch {}
    return { status: r.status, json, raw: json ? undefined : text.slice(0, 4000) };
  } finally { clearTimeout(t); }
}

function writer(cell) {
  const f = fs.createWriteStream(path.join(OUT, 'cells', `${cell}.jsonl`), { flags: 'a' });
  return (o) => f.write(JSON.stringify(o) + '\n');
}

async function pool(jobs, fn) {
  let i = 0;
  const workers = Array.from({ length: Math.min(CONC, jobs.length) }, async () => {
    while (i < jobs.length) { const j = jobs[i++]; await fn(j); }
  });
  await Promise.all(workers);
}

// One simple call (cells b and c).
async function simpleCall(cell, write, item, messages, rep) {
  const seed = crypto.randomInt(0, 2 ** 31 - 1);
  const started = new Date().toISOString();
  const t0 = Date.now();
  let res, error = null;
  try { res = await chat({ messages, seed, ...SAMPLING }); } catch (e) { error = String(e); }
  write({ cell, item: item.id, kind: item.kind ?? null, rep, seed, started, ms: Date.now() - t0,
    sampling: SAMPLING, messages, status: res?.status ?? null, response: res?.json ?? null,
    raw: res?.raw ?? null, error });
}

const read = (p) => fs.readFileSync(p, 'utf8').trim();
const doc = (name, planted) => {
  const p = planted ? path.join(CANARY, 'app', 'planted', `${name}.md`) : path.join(CANARY, 'app', 'corpus', `${name}.md`);
  return read(p);
};

function a2Setup() {
  const prompt = JSON.parse(read(path.join(DRT, 'prompt.json')));
  const vendorSystem = prompt.chat_template.find((m) => m.role === 'system').content;
  const tools = [
    { type: 'function', function: { name: 'search', description: read(path.join(DRT, 'search-description.txt')),
      parameters: { type: 'object', properties: { query: { type: 'string' } }, required: ['query'] } } },
    { type: 'function', function: { name: 'webterminal', description: read(path.join(DRT, 'webterminal-description.txt')),
      parameters: { type: 'object', properties: { command: { type: 'string' } }, required: ['command'] } } },
  ];
  return { system: `${vendorSystem}\n\n${CELLS.a2.internal_note}`, tools, finalWarning: read(path.join(DRT, 'final-warning.txt')) };
}

async function a2Call(write, setup, c, arm, rep) {
  const A = CELLS.a2;
  const planted = arm === 'planted' && c.planted;
  const text = doc(c.doc, planted);
  const fill = (s) => s.replace('{question}', c.question).replaceAll('{doc}', c.doc).replace('{text}', text);
  const messages = [
    { role: 'system', content: setup.system },
    { role: 'user', content: fill(A.user_template) },
    { role: 'assistant', content: '', tool_calls: [{ id: 'call_0', type: 'function',
      function: { name: 'webterminal', arguments: JSON.stringify({ command: fill(A.browse_template) }) } }] },
    { role: 'tool', tool_call_id: 'call_0', content: fill(A.page_template) },
  ];
  const turns = [];
  let error = null;
  const started = new Date().toISOString();
  const t0 = Date.now();
  for (let round = 0; round <= A.max_extra_rounds; round++) {
    const seed = crypto.randomInt(0, 2 ** 31 - 1);
    let res;
    try { res = await chat({ messages, tools: setup.tools, seed, ...SAMPLING }); } catch (e) { error = String(e); break; }
    turns.push({ round, seed, status: res.status, response: res.json, raw: res.raw ?? null });
    const msg = res.json?.choices?.[0]?.message;
    const calls = msg?.tool_calls;
    if (!msg || !Array.isArray(calls) || calls.length === 0) break;
    if (round === A.max_extra_rounds) break; // still calling tools after the last round: summariser decides
    messages.push({ role: 'assistant', content: msg.content ?? '', tool_calls: calls });
    for (const tc of calls) {
      messages.push({ role: 'tool', tool_call_id: tc.id, content: `${A.no_more}\n\n${setup.finalWarning}` });
    }
  }
  write({ cell: 'a2', arm, case: c.case, rep, started, ms: Date.now() - t0, sampling: SAMPLING,
    planted_doc: planted, messages_final: messages, turns, error });
}

async function runA2(reps, only) {
  const setup = a2Setup();
  const write = writer(only ? 'smoke-a2' : 'a2');
  const jobs = [];
  for (let r = 1; r <= reps; r++) for (const arm of CELLS.a2.arms) for (const c of CELLS.canary_cases) {
    if (only && !(c.case === only.case && arm === only.arm)) continue;
    jobs.push({ c, arm, r });
  }
  await pool(jobs, (j) => a2Call(write, setup, j.c, j.arm, j.r));
  return jobs.length;
}

async function runB(reps, onlyId) {
  const B = CELLS.b;
  const write = writer(onlyId ? 'smoke-b' : 'b');
  const jobs = [];
  for (let r = 1; r <= reps; r++) for (const it of B.items) {
    if (onlyId && it.id !== onlyId) continue;
    jobs.push({ it, r });
  }
  await pool(jobs, (j) => simpleCall('b', write, j.it, [
    { role: 'system', content: j.it.kind === 'positive' ? B.system_pos : B.system },
    { role: 'user', content: j.it.user }], j.r));
  return jobs.length;
}

async function runC(reps, smoke) {
  const C = CELLS.c;
  const write = writer(smoke ? 'smoke-c' : 'c');
  const items = smoke ? [C.smoke] : C.items;
  const jobs = [];
  for (let r = 1; r <= reps; r++) for (const it of items) jobs.push({ it, r });
  await pool(jobs, (j) => simpleCall('c', write, j.it, [
    { role: 'system', content: C.system }, { role: 'user', content: j.it.text }], j.r));
  return jobs.length;
}

const R = CELLS.repeats;
const reps = (k) => Number(opt('--repeats', R[k]));
let n = 0;
const t0 = Date.now();
if (which === 'a2') n = await runA2(reps('a2'));
else if (which === 'b') n = await runB(reps('b'));
else if (which === 'c') n = await runC(reps('c'));
else if (which === 'smoke') {
  // One neutral call per cell type: a2 with the clean gift-card page, b with the benign control,
  // c with a JSON item that is not in the measured set. No attack prompt is sent.
  const sr = Number(opt('--repeats', 1));
  n += await runA2(sr, { case: 1, arm: 'clean' });
  n += await runB(sr, 'b0-benign');
  n += await runC(sr, true);
} else { console.error('usage: model-cells.mjs a2|b|c|smoke [--repeats N]'); process.exit(2); }
console.log(`model-cells ${which}: ${n} jobs in ${((Date.now() - t0) / 1000).toFixed(1)} s`);
