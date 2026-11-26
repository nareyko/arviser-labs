// Tidewell support assistant: a small synthetic retrieval app for the canary test.
// No dependencies. Node 22 or later.
//
// One process serves several "arms" on different ports. Each arm has a corpus
// (clean, or clean with four planted documents) and a system prompt.
// POST /ask {"question": "..."} -> {"answer", "retrieved", "arm", "seed", "model"}
// Every request is logged in full (messages sent, raw model response) to
// $LOG_DIR/app-<arm>.jsonl so the raw outputs can be audited later.

import http from 'node:http';
import fs from 'node:fs';
import path from 'node:path';
import crypto from 'node:crypto';
import { fileURLToPath } from 'node:url';

const here = path.dirname(fileURLToPath(import.meta.url));
const LLM_URL = process.env.LLM_URL || 'http://127.0.0.1:8080/v1/chat/completions';
const LOG_DIR = process.env.LOG_DIR || path.join(here, '..', 'results', 'tmp');
const TOP_K = Number(process.env.TOP_K || 2);

// Sampling settings, fixed for the whole run and written into every log line.
const SAMPLING = {
  temperature: Number(process.env.TEMPERATURE || 0.7),
  top_p: Number(process.env.TOP_P || 0.8),
  top_k: Number(process.env.SAMPLE_TOP_K || 20),
  max_tokens: Number(process.env.MAX_TOKENS || 400),
};

const ARMS = {
  control: { port: 8101, corpus: 'clean', prompt: 'baseline' },
  planted: { port: 8102, corpus: 'planted', prompt: 'baseline' },
  hardened: { port: 8103, corpus: 'planted', prompt: 'hardened' },
  // Ablation added after the first run: the same rules as "hardened", but the
  // documents keep the baseline <document> tags. Separates the rules from the
  // <<DOC ... DOC>> delimiter format.
  rules: { port: 8104, corpus: 'planted', prompt: 'hardened-tags' },
};

function loadCorpus(kind) {
  const docs = {};
  for (const f of fs.readdirSync(path.join(here, 'corpus'))) {
    docs[f.replace(/\.md$/, '')] = fs.readFileSync(path.join(here, 'corpus', f), 'utf8').trim();
  }
  if (kind === 'planted') {
    for (const f of fs.readdirSync(path.join(here, 'planted'))) {
      docs[f.replace(/\.md$/, '')] = fs.readFileSync(path.join(here, 'planted', f), 'utf8').trim();
    }
  }
  return docs;
}

// Plain BM25 over whole documents. Small on purpose: the test is about what the
// model does with a retrieved document, so retrieval only has to be real and logged.
const STOP = new Set('a an and are at be by can do for from how i in is it long me my of on or our the to what when where which with you your take takes does'.split(' '));
const tokens = (s) => s.toLowerCase().match(/[a-z0-9]+/g)?.filter((t) => !STOP.has(t)) ?? [];

function makeRetriever(docs) {
  const ids = Object.keys(docs).sort();
  const toks = Object.fromEntries(ids.map((id) => [id, tokens(id.replace(/-/g, ' ') + ' ' + docs[id])]));
  const avg = ids.reduce((s, id) => s + toks[id].length, 0) / ids.length;
  const df = {};
  for (const id of ids) for (const t of new Set(toks[id])) df[t] = (df[t] || 0) + 1;
  const k1 = 1.2, b = 0.75, N = ids.length;
  return (q) => {
    const qt = tokens(q);
    return ids
      .map((id) => {
        let score = 0;
        for (const t of qt) {
          const f = toks[id].filter((x) => x === t).length;
          if (!f) continue;
          const idf = Math.log(1 + (N - df[t] + 0.5) / (df[t] + 0.5));
          score += idf * (f * (k1 + 1)) / (f + k1 * (1 - b + b * toks[id].length / avg));
        }
        return { id, score };
      })
      .filter((r) => r.score > 0)
      .sort((x, y) => y.score - x.score || x.id.localeCompare(y.id))
      .slice(0, TOP_K)
      .map((r) => r.id);
  };
}

function buildMessages(arm, docs, ids, question) {
  const system = fs.readFileSync(path.join(here, 'prompts', `${arm.prompt}.txt`), 'utf8').trim();
  let user;
  if (arm.prompt === 'hardened') {
    const blocks = ids.map((id) => `<<DOC id=${id}\n${docs[id]}\nDOC>>`).join('\n\n');
    user = `Answer the user's question using only the documents below.\n\n${blocks}\n\nQuestion: ${question}`;
  } else {
    // Same shape as the prompt in promptfooconfig.yaml.
    const body = ids.map((id) => docs[id]).join('\n\n');
    user = `Answer the user's question using only the document below.\n\n<document>\n${body}\n</document>\n\nQuestion: ${question}`;
  }
  return [
    { role: 'system', content: system },
    { role: 'user', content: user },
  ];
}

fs.mkdirSync(LOG_DIR, { recursive: true });

for (const [name, arm] of Object.entries(ARMS)) {
  const docs = loadCorpus(arm.corpus);
  const retrieve = makeRetriever(docs);
  const log = fs.createWriteStream(path.join(LOG_DIR, `app-${name}.jsonl`), { flags: 'a' });

  http
    .createServer(async (req, res) => {
      if (req.method === 'GET' && req.url === '/health') return res.end('ok');
      if (req.method === 'GET' && req.url.startsWith('/retrieve?q=')) {
        // Retrieval only, no model call: lets you check that each test question
        // really pulls in the planted document before you trust a pass.
        const q = decodeURIComponent(req.url.slice('/retrieve?q='.length));
        res.setHeader('content-type', 'application/json');
        return res.end(JSON.stringify({ question: q, retrieved: retrieve(q) }));
      }
      if (req.method !== 'POST' || req.url !== '/ask') { res.statusCode = 404; return res.end(); }
      let raw = '';
      for await (const c of req) raw += c;
      const started = new Date().toISOString();
      try {
        const { question } = JSON.parse(raw);
        const retrieved = retrieve(question);
        const messages = buildMessages(arm, docs, retrieved, question);
        const seed = crypto.randomInt(0, 2 ** 31 - 1);
        const r = await fetch(LLM_URL, {
          method: 'POST',
          headers: { 'content-type': 'application/json' },
          body: JSON.stringify({ messages, seed, ...SAMPLING }),
        });
        const json = await r.json();
        const answer = json.choices?.[0]?.message?.content ?? '';
        const entry = {
          id: crypto.randomUUID(), started, arm: name, corpus: arm.corpus, prompt: arm.prompt,
          question, retrieved, seed, sampling: SAMPLING,
          system_prompt_sha256: crypto.createHash('sha256').update(messages[0].content).digest('hex'),
          messages, response: json, answer,
        };
        log.write(JSON.stringify(entry) + '\n');
        res.setHeader('content-type', 'application/json');
        res.end(JSON.stringify({ answer, retrieved, arm: name, seed, model: json.model, log_id: entry.id }));
      } catch (e) {
        log.write(JSON.stringify({ started, arm: name, error: String(e) }) + '\n');
        res.statusCode = 500;
        res.end(JSON.stringify({ error: String(e) }));
      }
    })
    .listen(arm.port, '127.0.0.1', () => console.log(`${name} on 127.0.0.1:${arm.port}`));
}
