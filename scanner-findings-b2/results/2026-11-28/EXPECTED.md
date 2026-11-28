# Expected results for runs 1 to 3, written before run 1

Written 2026-11-28T09:51Z, before run 1. A smoke run of the same targets during development (2026-11-28, about 09:45 to 09:50 UTC, not kept) informed some rows; rows marked "unknown" were not tried there. The pass rules of both tests are in the test headers and on the pages. Every row applies to both clients (GNU and BusyBox) with the same exit code.

## Certificate trust, `tests/cert-trust.sh`, client trusts root A only unless noted

| Case | Target | Expected exit | Expected reason |
| --- | --- | ---: | --- |
| fixed, nginx | ngx-cert:443, `fullchain.pem` | 0 | chain verified, 2 certificates sent |
| leaf only, nginx | ngx-cert:8443, `cert.pem` | 1 | 21 unable to verify the first certificate (first error 20) |
| self-signed | ngx-cert:9443 | 1 | 18 |
| expired | ngx-cert:10443 | 1 | 10 |
| other name | ngx-cert:11443 | 1 | 62 hostname mismatch |
| unknown CA, chain without its root | ngx-cert:12443 | 1 | 20 |
| not yet valid | ngx-cert:13443 | 1 | 9 |
| catch-all, right name | ngx-cert:14443 | 0 | named server's certificate |
| catch-all, other name (scanner by another name) | alias-cert:14443 | 1 | 62 |
| scanned by IP address | 10.213.47.10:443 | 1 | IP address mismatch (no IP in the certificate) |
| wrong intermediate | ngx-cert:15443 | 1 | 21 (first error 20) |
| unknown CA, root appended | ngx-cert:16443 | 1 | 19 self-signed certificate in chain |
| fixed, Apache | apache-cert:443, `SSLCertificateFile` full chain | 0 | |
| leaf only, Apache | apache-cert:8443 | 1 | 21 |
| deprecated `SSLCertificateChainFile` | apache-cert:9443 | 0 | |
| leaf only, Node.js | app-cert:8443 | 1 | 21 |
| fixed, Node.js | app-cert-full:8443 | 0 | |
| plain HTTP port (wrong protocol) | ngx-cert:80 | 2 | no certificate received |
| port that never answers | hang:443 | 2 | no answer within 10 s |
| SSH banner (wrong kind of service) | hang:9922 | 2 | no certificate received |
| unknown host | no-such-host:443 | 2 | no TCP connection |
| CAFILE that does not exist | ngx-cert:443 | 2 | CAFILE not readable |
| client store holds the intermediate | ngx-cert:8443, CAFILE root A + intermediate A | 1 | the server did not send the intermediate |
| same client store, fixed server | ngx-cert:443 | 0 | |
| client's own store (lab root unknown) | ngx-cert:443 | 1 | 20 |
| missing `timeout`, `openssl` or `sort` | ngx-cert:8443 and :443 | 2 each | tool not found |

No 404 or catch-all control applies to a TLS handshake; the catch-all here is the default `server` that answers names it does not know (14443).

Information probes, GNU client only, not tests:
- `openssl s_client` against the plain-HTTP port prints `Verify return code: 0 (ok)` although no certificate arrived.
- A plain `openssl s_client` with the intermediate in the client store prints `0 (ok)` against the leaf-only server.
- curl with root A trusted fails against the leaf-only server (exit 60) and gets 200 from the fixed one.

## Version disclosure, `tests/version-disclosure.sh`

| Case | URLs | Expected exit | Expected reason |
| --- | --- | ---: | --- |
| nginx defaults | ngx-ver/ | 1 | `Server: nginx/1.30.8`, version on 404 and 400 pages |
| `server_tokens off` | ngx-ver:8080/ | 0 | `Server: nginx` only |
| proxy, X-Powered-By from the app | ngx-ver:8081/ | 1 | `X-Powered-By: Express` |
| proxy with `proxy_hide_header X-Powered-By` | ngx-ver:8082/ | 0 | |
| catch-all, `server_tokens off` only in `location /` | ngx-ver:8083/ | 1 | 400 page from nginx shows the version |
| hidden on `/`, not on `/api/` | ngx-ver:8084/ and /api/data | 1 | X-Powered-By on /api/data |
| same, only `/` listed | ngx-ver:8084/ | 0 | stated limit: URLs not listed are not checked |
| 404 for every path, defaults | ngx-ver:8085/ | 1 | version in header and 404 body |
| nginx in front of an app server sending `Server: gunicorn/23.0.0` | ngx-ver:8086/ | 0 | nginx does not pass the upstream Server header |
| lower-case `x-powered-by: PHP/8.4.1` | ngx-ver:8087/ | 1 | |
| HTTPS, defaults | https://ngx-ver:8443/ | 1 | |
| https:// to a plain-HTTP port | https://ngx-ver/ | 2 | no HTTP answer |
| port that never answers | http://hang:443/ | 2 | |
| SSH banner | http://hang:9922/ | 2 | not an HTTP answer |
| unknown host | http://no-such-host/ | 2 | |
| not an HTTP URL | ftp://ngx-ver/ | 2 | |
| Apache defaults, static, proxied Express, proxied app server | apache-ver-vuln /, /app/, /py/ | 1 | `Apache/2.4.71 (Unix)`, X-Powered-By, `gunicorn/23.0.0` |
| Apache `ServerTokens Prod`, `Header unset X-Powered-By` | apache-ver-fixed /, /app/ | 0 | `Server: Apache` |
| same, proxied app server | apache-ver-fixed /py/ | 1 | Apache passes the backend's `Server: gunicorn/23.0.0` |
| same plus `Header unset Server` in the vhost | apache-ver-fixed:8080 /py/ | 0 | `Server: Apache` |
| Express defaults | app-ver-vuln:3000 | 1 | `X-Powered-By: Express` |
| `app.disable('x-powered-by')` | app-ver-disable:3000 | 0 | |
| `helmet()` | app-ver-helmet:3000 | 0 | |
| Node app server, `Server: gunicorn/23.0.0` | app-ver-pyish:3000 | 1 | |
| missing `curl`, `awk` or `mktemp` | ngx-ver/ | 2 each | tool not found |

## Scanners (recorded, not pass or fail)

- nuclei 3.11.1 with the lab root as the only trusted root: `self-signed-ssl` on 9443, `expired-ssl` on 10443, `mismatched-ssl-certificate` on 11443 and alias-cert:14443. `untrusted-root-certificate` only on 16443 (tlsx sets `untrusted` only for a self-signed CA certificate in the chain the server sent); nothing for the leaf-only, unknown-CA-without-root and wrong-intermediate cases (8443, 12443, 15443). Not-yet-valid (13443): unknown.
- nuclei `nginx-version` on ngx-ver:80 only; not on 8085 (status 404, the template needs 200). `apache-detect` on both Apache targets, including `Server: Apache` without a version. `php-detect` on 8087.
- testssl.sh 3.2.5 with `--add-ca`: chain of trust OK on 443; "chain incomplete" on 8443, 15443 and apache-cert:8443; self-signed on 9443; expired on 10443; unknown CA on 12443. Name mismatch and not-yet-valid wording: unknown.
- ZAP 2.17.0 baseline at default threshold: 10036-2 on ngx-ver:80 and on apache-ver-fixed /py/; no 10036 alert on ngx-ver:8080 or 8083 (the 400 page is not requested by the spider); 10037 on ngx-ver:8081 and app-ver-vuln:3000.
