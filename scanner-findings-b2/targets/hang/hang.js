// Negative cases.
// PORTS: accepts TCP connections and never answers (a hung terminator or a filtering middlebox).
// BANNER_PORTS: answers every connection with an SSH banner, a service of the wrong kind.
'use strict';
const net = require('node:net');
for (const p of (process.env.PORTS || '8443').split(',')) net.createServer(() => {}).listen(Number(p));
for (const p of (process.env.BANNER_PORTS || '').split(',').filter(Boolean)) {
  net.createServer((s) => { s.on('error', () => {}); s.write('SSH-2.0-OpenSSH_9.9p1 Debian-1\r\n'); setTimeout(() => s.end(), 2000); }).listen(Number(p));
}
