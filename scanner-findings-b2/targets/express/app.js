// Express and Node targets for the version-disclosure finding (ZAP 10036, 10037 and related IDs).
// VARIANT selects the behaviour (all plain HTTP on PORT, default 3000):
//   vuln     Express defaults: sends X-Powered-By: Express
//   disable  app.disable('x-powered-by')
//   helmet   app.use(helmet())
//   pyish    plain Node http server that sends "Server: gunicorn/23.0.0", standing in for a
//            Python app server behind a proxy (no Express)
// Lines that the pages print are written here exactly as printed.
'use strict';
const http = require('node:http');
const express = require('express');
const helmet = require('helmet');

const VARIANT = process.env.VARIANT || 'vuln';
const PORT = Number(process.env.PORT || 3000);

if (VARIANT === 'pyish') {
  http.createServer((req, res) => {
    res.setHeader('Server', 'gunicorn/23.0.0');
    if (req.url === '/' || req.url.startsWith('/api/')) { res.end('ok\n'); return; }
    res.statusCode = 404; res.end('not found\n');
  }).listen(PORT);
} else {
  const app = express();
  if (VARIANT === 'disable') app.disable('x-powered-by');
  if (VARIANT === 'helmet') app.use(helmet());
  app.get('/', (req, res) => res.send('ok\n'));
  app.get('/api/data', (req, res) => res.json({ ok: true }));
  app.listen(PORT);
}
