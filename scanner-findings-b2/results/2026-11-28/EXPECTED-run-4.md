# Expected results for runs 4 to 6, written before run 4

Written 2026-11-28T10:32Z, before run 4. Runs 4 to 6 = runs 1 to 3 (all rows of EXPECTED.md apply, unchanged) plus the cases from an independent check of the version page (2026-11-28). Both tests were changed; the changes are in the test headers. These cases were not tried before this file was written. Both clients, same exit codes.

| Test | Case | Before the change | Expected exit now |
| --- | --- | --- | ---: |
| version | http:// to a TLS port with server_tokens off (ngx-ver:8444): nginx answers 400 | 0 (false pass, M1) | 2, "the URL itself was rejected (400)" |
| version | http:// to a TLS port with defaults (ngx-ver:8443) | 1 (from the probes) | 2, the origin's probes are skipped |
| version | http://ngx-ver:8088/ alone, which redirects to https://ngx-ver:8443 (version shown there) | 0 (false pass, M2) | 2, redirect to an origin that is not listed |
| version | http://ngx-ver:8088/ plus https://ngx-ver:8443/ | | 1, version on 8443 |
| version | http://ngx-ver:8088/ plus https://ngx-ver:8444/ (redirect target not listed: 8443) | | 2 |
| version | ngx-ver:8089 / and /api/data: proxy_hide_header X-Powered-By at server level, /api/ has its own proxy_hide_header for another header | | 1 on /api/data (inheritance cancelled; our expectation, the proxy_hide_header text does not state it), 0 on / |
| version | every passing case from runs 1 to 3 | 0 | 0, now with a "note only the N listed URL(s)" line |
| version | any 400-probe that gets a status below 400 | | a "note 400-probe" line, exit unchanged |
| cert | '[::1]:443' (IPv6) | | 2, "IPv6 addresses are not supported" |
| cert info | the page's section 2 command against ngx-cert:8443 and :443 (with -CAfile root A) | | 8443: one s: line and code 21; 443: two s: lines and code 0 |
| all | every row of EXPECTED.md | as runs 1 to 3 | unchanged |

Scanners: unchanged targets, results expected as in runs 1 to 3.
