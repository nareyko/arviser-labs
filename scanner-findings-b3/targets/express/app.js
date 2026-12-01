// Express targets for the anti-clickjacking finding (ZAP 10020 and related IDs).
// VARIANT selects the behaviour (plain HTTP on PORT, default 3000):
//   vuln    Express defaults: no X-Frame-Options, no CSP
//   helmet  app.use(helmet()): X-Frame-Options SAMEORIGIN and a CSP with frame-ancestors 'self'
//   xfo     helmet without its CSP: X-Frame-Options SAMEORIGIN only (an upstream for the proxy cases)
//   embed   helmet with frame-ancestors 'self' and one partner origin allowed to frame the pages
//   signin  /login sends helmet's headers; /account redirects to /login without the lab cookie,
//           and with it (sid=lab) answers a page without any frame header (a partial fix)
// Lines that the page prints are written here exactly as printed.
'use strict';
const express = require('express');
const helmet = require('helmet');

const VARIANT = process.env.VARIANT || 'vuln';
const PORT = Number(process.env.PORT || 3000);
const page = (t) => `<!doctype html><title>${t}</title><a href="/app/">app</a>\n`;

const app = express();
if (VARIANT === 'helmet') app.use(helmet());
if (VARIANT === 'xfo') app.use(helmet({ contentSecurityPolicy: false }));
if (VARIANT === 'embed') {
  app.use(
    helmet({
      contentSecurityPolicy: {
        directives: { frameAncestors: ["'self'", 'https://partner.example.test'] },
      },
    }),
  );
}
if (VARIANT === 'signin') {
  app.get('/login', helmet(), (req, res) => res.send(page('sign in')));
  app.get('/account', (req, res) => {
    if (!/(^|;\s*)sid=lab(;|$)/.test(req.headers.cookie || '')) return res.redirect(302, '/login');
    res.send(page('account, no frame header'));
  });
}
app.get('/', (req, res) => res.send(page(`express ${VARIANT}`)));
app.get('/app/', (req, res) => res.send(page(`express ${VARIANT} app`)));
app.listen(PORT);
