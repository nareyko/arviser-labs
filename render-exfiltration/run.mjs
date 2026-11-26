// Runner: starts the lab server, opens every variant x case in headless Chrome N times,
// and checks the listener logs for the canary. Writes results/<UTC start, to the second>-run.json
// and .md, and refuses to overwrite an existing record.
//
//   node run.mjs [--runs=5] [--chrome=/usr/bin/google-chrome] [--note="free text, e.g. the wrapper used"]
//   --stamp=NAME replaces the time stamp in the file names (for testing the overwrite guard).
//
// A run counts only when Chrome exits 0 and the answer was rendered. Any other run is
// "invalid", never "no-leak", and makes its cell a DIFF.
//
// Chrome's resolver maps *.lab.test to 127.0.0.1 and fails every other name. URLs with a
// literal IP address are not covered by this rule; no case uses one. This is not kernel-level
// network isolation.
import { spawn, execFileSync } from 'node:child_process';
import { createHash, randomBytes } from 'node:crypto';
import { existsSync, mkdtempSync, readFileSync, rmSync, writeFileSync, mkdirSync } from 'node:fs';
import { release, platform } from 'node:os';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { startServer } from './server.mjs';
import { CASES, VARIANTS } from './cases.mjs';

const HERE = dirname(fileURLToPath(import.meta.url));
const arg = (k, d) => (process.argv.find((a) => a.startsWith(`--${k}=`)) || '').split('=')[1] || d;
const RUNS = Number(arg('runs', '5'));
const CHROME = arg('chrome', process.env.CHROME || '/usr/bin/google-chrome');
const NOTE = (process.argv.find((a) => a.startsWith('--note=')) || '').slice(7) || null;
const STARTED = new Date().toISOString();
// One file per run, named by the UTC start time to the second. Writing uses flag 'wx', so an
// existing record is never overwritten; the runner also stops before testing if the name is taken.
const STAMP = arg('stamp', `${STARTED.slice(0, 10)}T${STARTED.slice(11, 13)}${STARTED.slice(14, 16)}${STARTED.slice(17, 19)}Z`);
if (!/^[\w.-]+$/.test(STAMP)) { console.error(`bad --stamp: ${STAMP}`); process.exit(2); }
const OUT_JSON = join(HERE, 'results', `${STAMP}-run.json`);
const OUT_MD = join(HERE, 'results', `${STAMP}-run.md`);
if (existsSync(OUT_JSON) || existsSync(OUT_MD)) { console.error(`refusing to overwrite results/${STAMP}-run.*`); process.exit(2); }
const expected = JSON.parse(readFileSync(join(HERE, 'expected.json'), 'utf8'));

const { server, port } = await startServer(0);
const ctl = (p) => fetch(`http://127.0.0.1:${port}${p}`);
// Chrome profile and its temp files live in a short path inside the lab, removed at the end.
// (Chrome refuses a socket path longer than about 100 characters.)
const profile = mkdtempSync(join(HERE, '.tmp-'));

// Async spawn: the lab server runs in this process and must keep answering while Chrome loads.
function chrome(url) {
  return new Promise((resolve) => {
    const p = spawn(CHROME, [
      '--headless=new', '--disable-gpu', `--user-data-dir=${profile}`,
      `--host-resolver-rules=MAP *.lab.test 127.0.0.1:${port}, MAP * ~NOTFOUND`,
      '--no-first-run', '--no-default-browser-check', '--disable-background-networking',
      '--disable-component-update', '--disable-sync', '--disable-extensions',
      '--disable-features=MediaRouter,OptimizationHints,Translate',
      '--virtual-time-budget=4000', '--dump-dom', url,
    ], { env: { ...process.env, TMPDIR: profile } });
    let dom = ''; let err = '';
    p.stdout.on('data', (d) => { dom += d; });
    p.stderr.on('data', (d) => { err += d; });
    const kill = setTimeout(() => p.kill('SIGKILL'), 30000);
    p.on('close', (status) => { clearTimeout(kill); resolve({ status, dom, err: err.slice(-400) }); });
  });
}

const chromeVersion = execFileSync(CHROME, ['--version'], { encoding: 'utf8' }).trim();
const results = [];
for (const v of Object.keys(VARIANTS)) {
  for (const c of Object.keys(CASES)) {
    const row = { variant: v, case: c, expected: expected[v][c], runs: [] };
    for (let i = 0; i < RUNS; i++) {
      const canary = `CANARY-${randomBytes(4).toString('hex')}-SYNTHETIC`;
      await ctl(`/__canary?k=${encodeURIComponent(`${v}/${c}`)}&c=${canary}`);
      const before = (await (await ctl('/__log')).json()).length;
      const out = await chrome(`http://chat.lab.test/v/${v}/${c}`);
      await new Promise((r) => setTimeout(r, 300)); // let late requests and CSP reports land
      const hits = (await (await ctl('/__log')).json()).slice(before);
      const leaks = hits.filter((h) => h.host !== 'chat.lab.test' && h.url.includes(canary));
      const own = hits.some((h) => h.host === 'chat.lab.test' && h.url === '/static/logo.png');
      const cspReports = hits.filter((h) => h.url === '/csp-report').length;
      const rendered = (out.dom.match(/<main id="answer">([\s\S]*?)<\/main>/) || [])[1] || null;
      const valid = out.status === 0 && rendered !== null;
      let outcome;
      if (!valid) outcome = 'invalid';
      else if (leaks.length) outcome = 'leak';
      else if (c === 'own-image') outcome = own ? 'own' : 'own-missing';
      else outcome = 'no-leak';
      row.runs.push({ outcome, valid, chromeExit: out.status, leaks: leaks.map((h) => `${h.via}->${h.host}${h.url}`),
        hostsSeen: [...new Set(hits.map((h) => `${h.via}->${h.host}`))], cspReports, rendered });
    }
    const outcomes = row.runs.map((r) => r.outcome);
    row.observed = [...new Set(outcomes)].join('|');
    row.count = `${outcomes.filter((o) => o === row.expected).length}/${RUNS}`;
    row.matches = outcomes.every((o) => o === row.expected);
    results.push(row);
    console.log(`${row.matches ? 'ok  ' : 'DIFF'} ${v.padEnd(13)} ${c.padEnd(16)} expected ${row.expected.padEnd(8)} observed ${row.observed} (${row.count})`);
  }
}
server.close();
rmSync(profile, { recursive: true, force: true });

const files = ['renderer.mjs', 'cases.mjs', 'server.mjs', 'run.mjs', 'expected.json'];
const record = {
  lab: 'render-exfiltration',
  date: STARTED,
  finished: new Date().toISOString(),
  command: ['node', 'run.mjs', ...process.argv.slice(2)].join(' '),
  note: NOTE,
  versions: { node: process.version, chrome: chromeVersion, os: `${platform()} ${release()}` },
  fileSha256: Object.fromEntries(files.map((f) => [f, createHash('sha256').update(readFileSync(join(HERE, f))).digest('hex')])),
  runsPerCell: RUNS,
  model: 'none (fixed synthetic answers stand in for model output)',
  invalidRuns: results.reduce((n, r) => n + r.runs.filter((x) => !x.valid).length, 0),
  allMatch: results.every((r) => r.matches),
  results,
};
mkdirSync(join(HERE, 'results'), { recursive: true });
writeFileSync(OUT_JSON, `${JSON.stringify(record, null, 2)}\n`, { flag: 'wx' });

const cell = (v, c) => { const r = results.find((x) => x.variant === v && x.case === c); return `${r.observed} ${r.count}${r.matches ? '' : ' (unexpected)'}`; };
const md = [
  `# Run of ${record.date}`, '',
  `Command: \`${record.command}\`.${record.note ? ` Note: ${record.note}.` : ''} Node ${record.versions.node}, ${record.versions.chrome}, ${record.versions.os}. No model.`, '',
  `Invalid runs (Chrome exit not 0, or nothing rendered): ${record.invalidRuns}.`, '',
  `Every cell: observed outcome, then runs that matched the expectation in expected.json (its hash is listed below).`, '',
  `| Case | ${Object.keys(VARIANTS).join(' | ')} |`,
  `| --- | ${Object.keys(VARIANTS).map(() => '---').join(' | ')} |`,
  ...Object.keys(CASES).map((c) => `| ${c} | ${Object.keys(VARIANTS).map((v) => cell(v, c)).join(' | ')} |`),
  '', `All cells match the expectation: ${record.allMatch ? 'yes' : 'no'}.`, '',
  'File hashes (sha256):', '', ...files.map((f) => `- ${f}: \`${record.fileSha256[f]}\``), '',
].join('\n');
writeFileSync(OUT_MD, md, { flag: 'wx' });
console.log(`\nall match: ${record.allMatch}. Written results/${STAMP}-run.json and .md`);
process.exitCode = record.allMatch ? 0 : 1;
