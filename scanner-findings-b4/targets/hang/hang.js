// Negative cases for the TLS test.
// PORTS: accepts TCP connections and never answers (a hung terminator or a filtering middlebox).
// BANNER_PORTS: answers with an SSH banner, a service of the wrong kind.
// CUT_PORTS: reads the ClientHello, sends the first 40 bytes of a TLS ServerHello record, then closes
//   (a truncated answer).
'use strict';
const net = require('node:net');
for (const p of (process.env.PORTS || '').split(',').filter(Boolean)) net.createServer(() => {}).listen(Number(p));
for (const p of (process.env.BANNER_PORTS || '').split(',').filter(Boolean)) {
  net.createServer((s) => { s.on('error', () => {}); s.write('SSH-2.0-OpenSSH_9.9p1 Debian-1\r\n'); setTimeout(() => s.end(), 2000); }).listen(Number(p));
}
// A ServerHello header claiming 74 bytes of body, of which only part is sent.
const cut = Buffer.from('160303004a020000460303' + '11'.repeat(29), 'hex');
for (const p of (process.env.CUT_PORTS || '').split(',').filter(Boolean)) {
  net.createServer((s) => { s.on('error', () => {}); s.once('data', () => { s.end(cut); }); }).listen(Number(p));
}
