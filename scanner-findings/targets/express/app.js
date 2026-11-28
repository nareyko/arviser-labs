// Express target for the scanner-findings lab.
// VARIANT selects the behaviour:
//   vuln          HTTPS, no HSTS, cors() with defaults, cookie without Secure or HttpOnly
//   fixed         HTTPS, helmet HSTS, cors() with an allowlist, cookie with Secure, HttpOnly, SameSite
//   plain         HTTP only, cookie without flags (sits behind the nginx proxy that adds flags)
//   session       HTTP only, express-session with cookie.secure = true (sits behind the nginx proxy)
//                 TRUST_PROXY=1 turns on app.set('trust proxy', 1)
//   partial       HTTPS, session cookie fixed, a second cookie without flags (partial fix)
//   reflect       HTTPS, cors({ origin: true, credentials: true }): reflects any origin with credentials
//   sso           HTTP only, sid without flags plus an sso cookie that needs SameSite=None (behind the proxy)
//   corsstar      HTTP only, cors() defaults (behind the proxy that also sets CORS headers)
//   helmet        HTTP only, helmet() defaults (backend that sends its own HSTS header)
//   nosub         HTTPS, helmet with includeSubDomains switched off (page 2 option)
//   securecookie  HTTP only, sid with Secure but without HttpOnly (behind Apache)
// Lines that the pages print are written here exactly as printed (scripts/check-snippets.py).
// All values are fake. The lab runs on an internal Docker network with no outside access.
'use strict';
const fs = require('node:fs');
const http = require('node:http');
const https = require('node:https');
const express = require('express');
const cors = require('cors');
const helmet = require('helmet');
const session = require('express-session');

const VARIANT = process.env.VARIANT || 'vuln';
const app = express();
const value = 'lab-session-0001';
process.env.SESSION_SECRET = process.env.SESSION_SECRET || 'lab-only-not-a-secret';

const page = `<!doctype html><html><head><title>Lab app</title></head><body>
<h1>Lab app (${VARIANT})</h1>
<a href="/login">login</a> <a href="/api/data">api</a>
</body></html>`;

if (VARIANT === 'helmet') {
  app.use(helmet());
} else if (VARIANT === 'nosub') {
  app.use(helmet({ strictTransportSecurity: { includeSubDomains: false } }));
} else if (VARIANT === 'reflect') {
  app.use('/api', cors({ origin: true, credentials: true }));
} else if (VARIANT === 'corsstar') {
  app.use('/api', cors());
} else if (VARIANT === 'fixed') {
  // helmet sets several headers. Only HSTS matters for this lab; its default is checked in the results.
  app.use(helmet());
  app.use('/api', cors({ origin: ['https://app.example.com'] }));
} else if (VARIANT === 'vuln') {
  app.use('/api', cors());
}

if (VARIANT === 'session') {
  if (process.env.TRUST_PROXY === '1') app.set('trust proxy', 1);
  app.use(session({ secret: process.env.SESSION_SECRET, cookie: { secure: true, httpOnly: true, sameSite: 'lax' } }));
}

app.get('/', (req, res) => res.type('html').send(page));

app.get('/login', (req, res) => {
  if (VARIANT === 'session') {
    req.session.user = 'lab-user';
    return res.type('html').send(page);
  }
  if (VARIANT === 'partial') {
    res.cookie('sid', 'lab-session-0001', { secure: true, httpOnly: true, sameSite: 'lax', path: '/' });
    res.cookie('pref', 'compact', { path: '/' });
  } else if (VARIANT === 'sso') {
    res.cookie('sid', 'lab-session-0001', { path: '/' });
    res.cookie('sso', 'lab-sso-0001', { secure: true, httpOnly: true, sameSite: 'none', path: '/' });
  } else if (VARIANT === 'securecookie') {
    res.cookie('sid', value, { secure: true, path: '/' });
  } else if (VARIANT === 'fixed') {
    res.cookie('sid', value, { secure: true, httpOnly: true, sameSite: 'lax', path: '/' });
  } else {
    res.cookie('sid', 'lab-session-0001', { path: '/' });
  }
  res.type('html').send(page);
});

app.get('/api/data', (req, res) => res.json({ ok: true, variant: VARIANT }));

const port = Number(process.env.PORT || (process.env.TLS === '1' ? 443 : 3000));
if (process.env.TLS === '1') {
  const opts = { key: fs.readFileSync('/certs/lab.key'), cert: fs.readFileSync('/certs/lab.crt') };
  https.createServer(opts, app).listen(port, () => console.log(`${VARIANT} https on ${port}`));
} else {
  http.createServer(app).listen(port, () => console.log(`${VARIANT} http on ${port}`));
}
