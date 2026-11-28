# Expected results for runs 7 to 9, written before run 7

Written 2026-11-28T11:21Z, before run 7. Runs 7 to 9 = runs 4 to 6 (all rows of EXPECTED.md and EXPECTED-run-4.md apply) plus two cases from the release check of the version page (2026-11-28). `version-disclosure.sh` changed: a redirect now resolves its target (absolute, `//host`, `/path`, relative) and is not tested unless that exact URL is listed; curl runs with `-q`. These cases were not tried before this file was written. Both clients, same exit codes.

| Case | Before the change | Expected exit now |
| --- | --- | ---: |
| http://ngx-ver:8090/ alone: `Location: //ngx-ver:80/` (scheme-relative, another port, nginx defaults there) | 0 (false pass: treated as same origin, "which is listed") | 2 |
| http://ngx-ver:8090/ plus http://ngx-ver:80/ | | 1, version on port 80 |
| http://ngx-ver:8091/ alone: `Location: /app/`, /app/ sends X-Powered-By | 0 (false pass) | 2 |
| http://ngx-ver:8091/ plus http://ngx-ver:8091/app/ | | 1, X-Powered-By on /app/ |
| http://ngx-ver:8088/ plus https://ngx-ver:8443/ (exact target listed) | 1 | 1 |
| http://ngx-ver:8088/ plus https://ngx-ver:8444/ | 2 | 2 |
| every other row | as runs 4 to 6 | unchanged |

Amended 2026-11-28T11:26Z, before the restarted run 7: port 8090 now sends a single `Location: //ngx-ver:80/` (see smoke-3-8090-no-location/NOTE.txt). Expectations unchanged.
