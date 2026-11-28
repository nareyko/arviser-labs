# Expected results for run 4, written before it

Written 2026-11-26T15:41Z, before run 4. Run 4 uses nginx 1.30.8, Apache httpd 2.4.71, all images pinned by digest, the rewritten tests (fail closed) and the negative cases from the independent check (an independent review, 3 rounds, 2026-11-26). Each test runs twice, with GNU tools (nginx image) and with BusyBox (alpine). Both clients must give the same exit code. Exit 2 = not tested.

| Test | Case | Expected exit |
| --- | --- | ---: |
| TLS | ngx-vuln:443 | 1 |
| TLS | ngx-fixed:443, ngx-traps:443 (listed, default level), app-vuln:8443 (Node) | 0 |
| TLS | ngx-traps:11443 (TLS 1.0 off, 1.1 on) | 1 |
| TLS | apache:443 (`SSLProtocol all -SSLv3 -TLSv1 -TLSv1.1`) | 0 |
| TLS | apache:8443 (`SSLProtocol all`, `@SECLEVEL=0`) | 1 |
| TLS | ngx-fixed:80 (plain HTTP), hang:443 (never answers), no-such-host:443 | 2 |
| HSTS | ngx-vuln (2 URLs), app-vuln | 1 |
| HSTS | ngx-fixed (4 URLs incl. 404), app-fixed (helmet) | 0 |
| HSTS | ngx-traps:8443 (`/app/` loses it) | 1 |
| HSTS | ngx-traps:12443 (two headers, first max-age=0) | 1 |
| HSTS | ngx-traps:13443 (max-age=300) | 1 |
| HSTS | apache:443 (`onsuccess unset` + `always set`; / , /helmet/ proxied to helmet, 404) | 0 |
| HSTS | apache:8443/helmet/ (`always set` only, backend also sends it) | 1 (two headers) |
| HSTS | hang:8443 | 2 |
| CORS | ngx-vuln, app-vuln (`*`) | 1 |
| CORS | ngx-fixed, app-fixed | 0 |
| CORS | app-reflect (`origin: true, credentials: true`) | 1 |
| CORS | ngx-proxy:10443 (nginx allowlist over an app sending `*`) | 1 |
| CORS | ngx-proxy:11443 (same with `proxy_hide_header`) | 0 |
| CORS | hang:8443 | 2 |
| .git | ngx-vuln | 1 |
| .git | ngx-fixed, ngx-traps:9443 (SPA, no repo), :10443 (catch-all), :15443 root, :16443/static | 0 |
| .git | ngx-traps:14443 (SPA, config deleted, HEAD left) | 1 |
| .git | ngx-traps:15443/static (`^~` alias bypass) | 1 |
| .git | apache:443 (`RedirectMatch 404 /\.git(/\|$)`) | 0 |
| .git | apache:8443 (no rule) | 1 |
| .git | hang:8443 | 2 |
| Cookie | ngx-vuln, app-vuln, app-partial (one cookie without flags), proxy:443 (no trust proxy, no cookie) | 1 |
| Cookie | ngx-fixed, app-fixed, proxy:9443, proxy:8443 | 0 |
| Cookie | proxy:12443 with SAMESITE_NONE=sso (`samesite=lax` rewrites None) | 1 |
| Cookie | proxy:13443 with SAMESITE_NONE=sso (`secure httponly` only) | 0 |
| Cookie | apache:443 (`Header edit`, onsuccess, sid only) | 0 |
| Cookie | apache:8443 (`Header always edit` on a proxied app) | 1 (cookie unchanged) |
| Cookie | hang:8443 | 2 |

Scanners: testssl.sh offers TLS 1/1.1 on ngx-vuln and apache:8443, TLS 1.1 only on ngx-traps:11443, none elsewhere. nuclei `deprecated-tls` matches the same host:port targets; the URL-without-port debug run shows the `:443` connection error; `git-config` matches ngx-vuln only (not :14443, which has no config; not :15443/static? it should match there: config served). ZAP baseline as in runs 2 and 3.

Wording edited after the run (2026-11-26): the reference to the review file was replaced with "an independent review (3 rounds, 2026-11-26)". The expectations are unchanged.
