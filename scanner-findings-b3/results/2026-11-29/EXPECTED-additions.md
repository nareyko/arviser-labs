# Expected results for two cases added after smoke-1, written before run 1

Written 2026-11-29T06:19Z, after `smoke-1-relative-out` (the first start; all 46 cases of `EXPECTED.md` matched on both clients, the scanners did not run because `OUT` was a relative path) and before run 1. Both cases put Apache in front of an app that sends its own CSP (`frame-ancestors 'self' https://partner.example.test`, helmet's other directives) and its own `X-Frame-Options: SAMEORIGIN`.

| ID | Env | Args | Exit | Reason |
| --- | --- | --- | ---: | --- |
| A5 | | `http://apache-xfo-fixed:8081/app/` | 0 | the printed snippet: one XFO; two CSP lines, the app's and Apache's; the "every policy" note is printed (the partner is allowed in one list only) |
| A6 | | `http://apache-xfo-fixed:8082/app/` | 0 | `Header set` replaces the app's CSP: one CSP line, `frame-ancestors 'self'` only; the app's own directives (script-src and the rest) are gone, which the raw-header probe shows; the test cannot see that loss |

The scanner expectations in `EXPECTED.md` stand unchanged; no scanner output has been seen yet.
