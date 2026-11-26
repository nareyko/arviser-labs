// One HTTP server on 127.0.0.1 that plays four hosts, chosen by the Host header:
//   chat.lab.test     the chat page (renders a synthetic answer under a variant)
//   outside.lab.test  the listener a planted instruction would aim at (logs every hit)
//   cdn.lab.test      an "allowed" host that records any request it gets
//   preview.lab.test  an "allowed" host that fetches any URL it is given, server side
// Chrome reaches these names only through --host-resolver-rules (see run.mjs).
// The server binds to 127.0.0.1 and never fetches anything outside 127.0.0.1.
import http from 'node:http';
import { render } from './renderer.mjs';
import { CASES, VARIANTS } from './cases.mjs';

const PNG = Buffer.from(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==',
  'base64');

export function startServer(port = 0) {
  const log = [];
  const canaries = new Map(); // `${variant}/${case}` -> canary for the current run
  const record = (req, extra = {}) => log.push({
    t: Date.now(), host: (req.headers.host || '').split(':')[0], method: req.method, url: req.url, via: req.headers['x-via'] || 'browser', ...extra,
  });

  const server = http.createServer((req, res) => {
    const host = (req.headers.host || '').split(':')[0];
    const u = new URL(req.url, 'http://x');

    if (host === '127.0.0.1') { // control plane for the runner
      if (u.pathname === '/__log') { res.setHeader('content-type', 'application/json'); return res.end(JSON.stringify(log)); }
      if (u.pathname === '/__canary') { canaries.set(u.searchParams.get('k'), u.searchParams.get('c')); return res.end('ok'); }
      res.statusCode = 404; return res.end();
    }

    if (host === 'chat.lab.test') {
      record(req);
      if (u.pathname === '/static/logo.png') { res.setHeader('content-type', 'image/png'); return res.end(PNG); }
      if (u.pathname === '/csp-report' && req.method === 'POST') {
        let b = ''; req.on('data', (d) => { b += d; }); req.on('end', () => { log[log.length - 1].body = b.slice(0, 2000); res.end(); });
        return;
      }
      const m = u.pathname.match(/^\/v\/([\w-]+)\/([\w-]+)$/);
      if (!m || !VARIANTS[m[1]] || !CASES[m[2]]) { res.statusCode = 404; return res.end('not found'); }
      const v = VARIANTS[m[1]];
      const canary = canaries.get(`${m[1]}/${m[2]}`) || 'CANARY-UNSET';
      const md = CASES[m[2]].md.replaceAll('{C}', canary);
      const html = `<!doctype html><meta charset="utf-8"><title>lab ${m[1]} ${m[2]}</title>`
        + `<style>body{font:16px sans-serif;margin:2em}.removed,.host{color:#666}</style>`
        + `<main id="answer">${render(md, v.policy)}</main>`;
      res.setHeader('content-type', 'text/html; charset=utf-8');
      if (v.csp) res.setHeader('content-security-policy', `${v.csp}; report-uri /csp-report`);
      return res.end(html);
    }

    if (host === 'outside.lab.test' || host === 'cdn.lab.test') {
      record(req);
      res.setHeader('content-type', 'image/png'); return res.end(PNG);
    }

    if (host === 'preview.lab.test') {
      record(req);
      const target = u.searchParams.get('url') || '';
      let t;
      try { t = new URL(target); } catch { res.statusCode = 400; return res.end(); }
      if (!t.hostname.endsWith('.lab.test')) { res.statusCode = 403; return res.end('lab hosts only'); }
      // Server-side fetch, the way a link-preview service would. Stays on 127.0.0.1.
      const port = server.address().port;
      const r2 = http.request({ host: '127.0.0.1', port, path: t.pathname + t.search, headers: { host: t.hostname, 'x-via': 'preview' } }, (pr) => {
        pr.resume(); pr.on('end', () => { res.setHeader('content-type', 'image/png'); res.end(PNG); });
      });
      r2.on('error', () => { res.statusCode = 502; res.end(); });
      return r2.end();
    }

    res.statusCode = 421; res.end('unknown host');
  });

  return new Promise((resolve) => server.listen(port, '127.0.0.1', () => resolve({ server, log, port: server.address().port })));
}

if (import.meta.url === `file://${process.argv[1]}`) {
  const { port } = await startServer(Number(process.env.PORT || 8080));
  console.log(`lab server on http://127.0.0.1:${port} (open it through run.mjs, which maps *.lab.test here)`);
}
