// Node.js HTTPS target for the certificate-trust finding. CERT selects the certificate file:
//   cert.pem       leaf only (vulnerable)
//   fullchain.pem  leaf plus intermediate (fixed, the page snippet)
'use strict';
const fs = require('node:fs');
const https = require('node:https');

const file = process.env.CERT || 'fullchain.pem';
const handler = (req, res) => res.end('ok\n');
if (file === 'fullchain.pem') {
  https.createServer({ key: fs.readFileSync('/etc/ssl/site/privkey.pem'), cert: fs.readFileSync('/etc/ssl/site/fullchain.pem') }, handler).listen(8443);
} else {
  https.createServer({ key: fs.readFileSync('/etc/ssl/site/privkey.pem'), cert: fs.readFileSync('/etc/ssl/site/' + file) }, handler).listen(8443);
}
