// Negative cases.
// PORTS: accepts TCP connections and never answers (a hung terminator or a filtering middlebox).
// BANNER_PORTS: answers every connection with an SSH banner, a service of the wrong kind.
// FOLD_PORT (added before run 4): an HTTP page whose CSP is folded over two lines (obs-fold):
//   X-Frame-Options: DENY, and Content-Security-Policy: default-src 'self'; <fold> frame-ancestors *
// QREDIR_PORT (added before run 10): /page redirects to a query-only Location (?lang=en);
//   /page?lang=en answers an HTML page without a frame header.
'use strict';
const net = require('node:net');
for (const p of (process.env.PORTS || '8443').split(',')) net.createServer(() => {}).listen(Number(p));
for (const p of (process.env.BANNER_PORTS || '').split(',').filter(Boolean)) {
  net.createServer((s) => { s.on('error', () => {}); s.write('SSH-2.0-OpenSSH_9.9p1 Debian-1\r\n'); setTimeout(() => s.end(), 2000); }).listen(Number(p));
}
if (process.env.FOLD_PORT) {
  net.createServer((s) => {
    s.on('error', () => {});
    s.once('data', () => {
      const body = '<!doctype html><title>folded csp</title>\n';
      s.end('HTTP/1.1 200 OK\r\nContent-Type: text/html\r\nX-Frame-Options: DENY\r\n' +
        "Content-Security-Policy: default-src 'self';\r\n frame-ancestors *\r\n" +
        `Content-Length: ${body.length}\r\nConnection: close\r\n\r\n${body}`);
    });
  }).listen(Number(process.env.FOLD_PORT));
}
if (process.env.QREDIR_PORT) {
  require('node:http').createServer((req, res) => {
    if (req.url === '/page') { res.writeHead(302, { Location: '?lang=en' }); res.end(); return; }
    if (req.url === '/page?lang=en') { res.writeHead(200, { 'Content-Type': 'text/html' }); res.end('<!doctype html><title>query page</title>\n'); return; }
    res.writeHead(404); res.end();
  }).listen(Number(process.env.QREDIR_PORT));
}
