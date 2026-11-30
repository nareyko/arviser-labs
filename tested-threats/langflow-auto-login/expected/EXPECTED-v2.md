# Expected results v2, written before run 2

Edited 2026-11-28 for publication: informational lines and one expected-file column that no verdict uses were removed. Verdicts, exit codes, lifetimes and `confirm:` lines are as recorded. The pre-run hashes in `environment.txt` are of the files before this edit.

Written 2026-11-26T18:19:56Z. Supersedes expected.json (v1, 2026-11-26T18:11:15Z), kept unchanged. Written before run 2. Seen before writing: run 1 (1.10.0 cells all 404 on the advisory's path) and the probe in results/2026-11-26/probe-path/NOTE.md (1.12.10 package default answers 200 on /api/v1/auto_login).

Test: check-langflow-auto-login.sh v2: asks /api/v1/auto_login, then the advisory's path only on 404. Exit codes: 0 NOT EXPOSED, 1 EXPOSED, 2 NOT TESTED, 3 BLOCKED. Each cell runs 3 times, each in a fresh container.

Changes from v1: the proxy block rule is split into two cells (the advisory's path, and the route in the source). All other cells are unchanged.

Pass rule: a cell matches when every run gives the expected exit code; for EXPOSED cells also the lifetime within +-120 s and is_superuser true.

| Cell | Expected | Exit | Token lifetime (s) | Why |
| --- | --- | ---: | ---: | --- |
| `direct/1.10.0/image-default` | EXPOSED | 1 | 31536000 | official image as shipped. Images from 1.10.2 set ENV LANGFLOW_AUTO_LOGIN=false (registry config; commit c6dbca308d, PR #13822); 1.10.0 does not |
| `direct/1.10.0/package-default` | EXPOSED | 1 | 31536000 | image variable removed (env -u), so the package default applies, as for pip or uv installs: True before 1.13.0, False from 1.13.0 (advisory, PR #14993) |
| `direct/1.10.0/auto-login-true` | EXPOSED | 1 | 31536000 | LANGFLOW_AUTO_LOGIN=true, as the Docker quickstart in the docs shows since PR #13822; the advisory says such deployments still issue the token by design |
| `direct/1.10.0/hardened` | NOT_EXPOSED | 0 |  | LANGFLOW_AUTO_LOGIN=false, LANGFLOW_SUPERUSER and a random LANGFLOW_SUPERUSER_PASSWORD per run, LANGFLOW_CORS_ORIGINS=http://ui.lab.invalid |
| `direct/1.12.10/image-default` | NOT_EXPOSED | 0 |  | official image as shipped. Images from 1.10.2 set ENV LANGFLOW_AUTO_LOGIN=false (registry config; commit c6dbca308d, PR #13822); 1.10.0 does not |
| `direct/1.12.10/package-default` | EXPOSED | 1 | 3600 | image variable removed (env -u), so the package default applies, as for pip or uv installs: True before 1.13.0, False from 1.13.0 (advisory, PR #14993) |
| `direct/1.12.10/auto-login-true` | EXPOSED | 1 | 3600 | LANGFLOW_AUTO_LOGIN=true, as the Docker quickstart in the docs shows since PR #13822; the advisory says such deployments still issue the token by design |
| `direct/1.12.10/hardened` | NOT_EXPOSED | 0 |  | LANGFLOW_AUTO_LOGIN=false, LANGFLOW_SUPERUSER and a random LANGFLOW_SUPERUSER_PASSWORD per run, LANGFLOW_CORS_ORIGINS=http://ui.lab.invalid |
| `direct/1.13.0/image-default` | NOT_EXPOSED | 0 |  | official image as shipped. Images from 1.10.2 set ENV LANGFLOW_AUTO_LOGIN=false (registry config; commit c6dbca308d, PR #13822); 1.10.0 does not |
| `direct/1.13.0/package-default` | NOT_EXPOSED | 0 |  | image variable removed (env -u), so the package default applies, as for pip or uv installs: True before 1.13.0, False from 1.13.0 (advisory, PR #14993) |
| `direct/1.13.0/auto-login-true` | EXPOSED | 1 | 3600 | LANGFLOW_AUTO_LOGIN=true, as the Docker quickstart in the docs shows since PR #13822; the advisory says such deployments still issue the token by design |
| `direct/1.13.0/hardened` | NOT_EXPOSED | 0 |  | LANGFLOW_AUTO_LOGIN=false, LANGFLOW_SUPERUSER and a random LANGFLOW_SUPERUSER_PASSWORD per run, LANGFLOW_CORS_ORIGINS=http://ui.lab.invalid |
| `direct/1.13.4/image-default` | NOT_EXPOSED | 0 |  | official image as shipped. Images from 1.10.2 set ENV LANGFLOW_AUTO_LOGIN=false (registry config; commit c6dbca308d, PR #13822); 1.10.0 does not |
| `direct/1.13.4/package-default` | NOT_EXPOSED | 0 |  | image variable removed (env -u), so the package default applies, as for pip or uv installs: True before 1.13.0, False from 1.13.0 (advisory, PR #14993) |
| `direct/1.13.4/auto-login-true` | EXPOSED | 1 | 3600 | LANGFLOW_AUTO_LOGIN=true, as the Docker quickstart in the docs shows since PR #13822; the advisory says such deployments still issue the token by design |
| `direct/1.13.4/hardened` | NOT_EXPOSED | 0 |  | LANGFLOW_AUTO_LOGIN=false, LANGFLOW_SUPERUSER and a random LANGFLOW_SUPERUSER_PASSWORD per run, LANGFLOW_CORS_ORIGINS=http://ui.lab.invalid |
| `proxy-pass/1.12.10/auto-login-true` | EXPOSED | 1 | 3600 | a plain reverse proxy changes nothing |
| `proxy-block-advisory-path/1.12.10/auto-login-true` | EXPOSED | 1 | 3600 | the rule blocks a route Langflow does not have; the real route passes |
| `proxy-block-source-path/1.12.10/auto-login-true` | BLOCKED | 3 |  | the proxy answers 403 without Langflow's message; the check must not call this PASS |
| `proxy-block-inside/1.12.10/auto-login-true` | EXPOSED | 1 | 3600 | the proxy rule protects only the proxied path |
| `proxy-pass/1.13.0/image-default` | NOT_EXPOSED | 0 |  | Langflow's own 403 passes through the proxy |
| `control/hung-port` | NOT_TESTED | 2 |  | TCP port that accepts and never answers |
| `control/catchall-200` | NOT_TESTED | 2 |  | 200 HTML for every path |
| `control/all-404` | NOT_TESTED | 2 |  | 404 for every path |
| `control/unknown-host` | NOT_TESTED | 2 |  | host name that does not resolve |
| `control/waf-403` | BLOCKED | 3 |  | 403 plain text for every path |
| `control/fake-exposed` | EXPOSED | 1 |  | 200 JSON with a marker access_token (positive control without Langflow) |
| `control/redirect-301` | NOT_TESTED | 2 |  | 301 to https |
| `control/json-200-no-token` | NOT_TESTED | 2 |  | 200 JSON without access_token |
| `control/no-url` | NOT_TESTED | 2 |  | no argument |

## Where we are unsure, written down before the run

- 1.12.10 and 1.13.x image-default start without LANGFLOW_SUPERUSER_PASSWORD: whether Langflow starts at all, or refuses, is not stated in the release note. If it does not start, the check gives NOT_TESTED and the cell is a mismatch, reported as a surprise
- 1.10.0 hardened: whether a superuser name and password are both required to start
- token lifetime: ACCESS_TOKEN_EXPIRE_SECONDS default 3600 is from the advisory text, not checked in code
