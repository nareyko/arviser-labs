// Negative case: accepts TCP connections on the given ports and never answers.
// Stands in for a hung terminator or a filtering middlebox.
'use strict';
const net = require('node:net');
for (const p of (process.env.PORTS || '8443').split(',')) net.createServer(() => {}).listen(Number(p));
