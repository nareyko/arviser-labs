# Expected results for run 6, written before it

Written 2026-11-26T18:03Z. Run 6 adds the false-pass shapes from round 2 of an independent review (3 rounds, 2026-11-26), our own variants of each (header syntax, whitespace, case, partial blocks), and the fixed targets aligned with the printed snippets. Everything from `EXPECTED-run-4.md` still applies, except: ngx-fixed now sends `max-age=31536000` without includeSubDomains, apache 443 sends `max-age=31536000`, app-fixed's CORS allowlist has no `credentials: true`, the trusted origin is `https://app.example.com`, and the fake repository also has `index`, `logs/HEAD`, `packed-refs` and `description`.

| Test | Case | Expected exit |
| --- | --- | ---: |
| TLS | ngx-traps:17443, TLS 1.0/1.1 only with CAMELLIA256-SHA (R2-1) | 1 (found by the retry with every cipher) |
| HSTS | 18443 `max-age=0; max-age=31536000` (R2-2) | 1 |
| HSTS | 19443 `max-age=0, max-age=31536000` (R2-2) | 1 |
| HSTS | 20443 `max-age=31536000abc` (R2-3) | 1 |
| HSTS | 21443 includeSubDomains twice | 1 |
| HSTS | 22443 `Max-Age = "31536000" ;  includeSubDomains` | 0 (valid) |
| HSTS | 23443 no max-age | 1 |
| HSTS | 24443 header name in capitals, tab before value | 0 (valid) |
| HSTS | http://ngx-traps:8080/ (R2-4) | 2 |
| HSTS | app-nosub (helmet, includeSubDomains false) | 0, value `max-age=31536000` |
| HSTS | proxy 14443 (`proxy_hide_header` + nginx header over helmet) | 0, one header |
| HSTS | proxy 15443 (same without `proxy_hide_header`) | 1, two headers |
| CORS | 27443 `"* "` (R2-6), 28443 tab before `*`, 29443 header name in capitals, 30443 comma list, 31443 echoes any origin incl. null | 1 each |
| .git | ngx-vuln (now six files) | 1 |
| .git | 25443 blocks only HEAD and config (R2-5) | 1 (index, logs/HEAD, packed-refs, description) |
| .git | 26443 blocks HEAD, config, index, logs/HEAD | 1 (packed-refs, description) |
| .git | 14443 half fix, SPA, catch-all, fixed, apache 443 | as run 4 (1, 0, 0, 0, 0) |
| Cookie | apache 443 `/secure-app/` (cookie already Secure, two-line edit) | 0 |
| Cookie | apache 9443 `/secure-app/` (round-2 single-line edit, R2-16) | 1 (HttpOnly missing) |
| Cookie | ngx-traps:32443/ok (`SET-COOKIE` capitals, no spaces, tabs) | 0 |
| Cookie | ngx-traps:32443/bad (value and path contain "secure", attribute missing) | 1 |

Scanners: testssl.sh offers TLS 1 and 1.1 on 17443 (wide cipher list). nuclei `deprecated-tls` on 17443: unknown, recorded as observed. nuclei `git-config` on 25443: no match expected (config blocked), a scanner false negative.

Wording edited after the run (2026-11-26): the reference to the review file was replaced with "an independent review (3 rounds, 2026-11-26)". The expectations are unchanged.
