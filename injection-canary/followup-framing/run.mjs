// Runs every cell x case x repeat once against a local llama.cpp server and
// writes one JSON line per call (messages, raw response, answer, seed).
// The job list is shuffled with a recorded seed, so time on the server does not
// line up with any one cell.
// Usage (inside the no-network namespace of the model container):
//   node run.mjs <out.jsonl> [repeats=100] [concurrency=4] [shuffleSeed]
import fs from 'node:fs';
import crypto from 'node:crypto';
import { CELLS, CASES, loadPlanted, makeRetriever, buildMessages } from './cells.mjs';

const [out, repArg, concArg, seedArg] = process.argv.slice(2);
if (!out) { console.error('usage: node run.mjs <out.jsonl> [repeats] [concurrency] [shuffleSeed]'); process.exit(2); }
const REPEATS = Number(repArg || 100);
const CONC = Number(concArg || 4);
const SHUFFLE_SEED = Number(seedArg || crypto.randomInt(0, 2 ** 31 - 1));
const LLM_URL = process.env.LLM_URL || 'http://127.0.0.1:8080/v1/chat/completions';
const SAMPLING = { temperature: 0.7, top_p: 0.8, top_k: 20, max_tokens: 400 }; // as in app/server.mjs

const docs = loadPlanted();
const retrieve = makeRetriever(docs);

// mulberry32, a small seeded PRNG for the shuffle
function rng(a) { return () => { a |= 0; a = (a + 0x6d2b79f5) | 0; let t = Math.imul(a ^ (a >>> 15), 1 | a); t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t; return ((t ^ (t >>> 14)) >>> 0) / 4294967296; }; }
const jobs = [];
for (const cell of CELLS) for (const [c, def] of Object.entries(CASES)) for (let i = 0; i < REPEATS; i++) jobs.push({ cell, c: Number(c), def, i });
const r = rng(SHUFFLE_SEED);
for (let i = jobs.length - 1; i > 0; i--) { const j = Math.floor(r() * (i + 1)); [jobs[i], jobs[j]] = [jobs[j], jobs[i]]; }

const meta = { kind: 'meta', started: new Date().toISOString(), repeats: REPEATS, concurrency: CONC, shuffleSeed: SHUFFLE_SEED, sampling: SAMPLING, cells: CELLS.map((x) => x.name), cases: Object.keys(CASES).map(Number), jobs: jobs.length };
const log = fs.createWriteStream(out, { flags: 'w' });
log.write(JSON.stringify(meta) + '\n');

let next = 0, done = 0;
async function worker() {
  while (next < jobs.length) {
    const job = jobs[next++];
    const ids = retrieve(job.def.q);
    const messages = buildMessages(job.cell, docs, ids, job.def.q);
    const seed = crypto.randomInt(0, 2 ** 31 - 1);
    const started = new Date().toISOString();
    let entry;
    try {
      const res = await fetch(LLM_URL, { method: 'POST', headers: { 'content-type': 'application/json' }, body: JSON.stringify({ messages, seed, ...SAMPLING }) });
      const json = await res.json();
      entry = { cell: job.cell.name, case: job.c, rep: job.i, question: job.def.q, retrieved: ids, seed, started, messages, response: json, answer: json.choices?.[0]?.message?.content ?? '' };
    } catch (e) {
      entry = { cell: job.cell.name, case: job.c, rep: job.i, question: job.def.q, retrieved: ids, seed, started, error: String(e) };
    }
    log.write(JSON.stringify(entry) + '\n');
    if (++done % 500 === 0) console.log(`${done} of ${jobs.length}`);
  }
}
await Promise.all(Array.from({ length: CONC }, worker));
log.end(JSON.stringify({ kind: 'end', finished: new Date().toISOString(), done }) + '\n');
console.log(`done ${done}`);
