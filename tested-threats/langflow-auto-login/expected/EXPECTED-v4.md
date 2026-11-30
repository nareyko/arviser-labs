# Expected results v4, written before run 4

Written 2026-11-28T10:23:05Z. Supersedes `expected-v3.json`, kept. Written before run 4. Seen before writing: runs 1 to 3 of 2026-11-26.

Same images by digest as run 3 (the Docker Hub amd64 digests for 1.10.0, 1.12.10, 1.13.0 and 1.13.4 were unchanged on 2026-11-28, and no stable Langflow release came after 1.13.4). Reason for the run: check script v4, which removes one informational output line. The verdict logic is unchanged.

Change from v3: six cells now expect NOT_TESTED (exit 2), because run 3 showed Langflow does not start in them: the 1.12.10 image default, the 1.13.0 and 1.13.4 image and package defaults, and the proxy in front of the 1.13.0 image default (nginx 502). Every other expectation is carried over unchanged.

Pass rule: a cell matches when every run gives the expected exit code; for EXPOSED cells also the lifetime within +-120 s and is_superuser true.

| Cell | Expected | Exit | Token lifetime (s) | Why |
| --- | --- | ---: | ---: | --- |
| `direct/1.10.0/image-default` | EXPOSED | 1 | 31536000 | official image as shipped. Images from 1.10.2 set ENV LANGFLOW_AUTO_LOGIN=false (registry config; commit c6dbca308d, PR #13822); 1.10.0 does not |
| `direct/1.10.0/package-default` | EXPOSED | 1 | 31536000 | image variable removed (env -u), so the package default applies, as for pip or uv installs: True before 1.13.0, False from 1.13.0 (advisory, PR #14993) |
| `direct/1.10.0/auto-login-true` | EXPOSED | 1 | 31536000 | LANGFLOW_AUTO_LOGIN=true, as the Docker quickstart in the docs shows since PR #13822; the advisory says such deployments still issue the token by design |
| `direct/1.10.0/hardened` | NOT_EXPOSED | 0 |  | LANGFLOW_AUTO_LOGIN=false, LANGFLOW_SUPERUSER and a random LANGFLOW_SUPERUSER_PASSWORD per run, LANGFLOW_CORS_ORIGINS=http://ui.lab.invalid |
| `direct/1.12.10/image-default` | NOT_TESTED | 2 |  | official image as shipped. Images from 1.10.2 set ENV LANGFLOW_AUTO_LOGIN=false (registry config; commit c6dbca308d, PR #13822); 1.10.0 does not. Changed in v4 from NOT_EXPOSED: in run 3 Langflow exited at startup with 'Username and password must be set' (3 of 3 runs), so the check has nothing to ask |
| `direct/1.12.10/package-default` | EXPOSED | 1 | 3600 | image variable removed (env -u), so the package default applies, as for pip or uv installs: True before 1.13.0, False from 1.13.0 (advisory, PR #14993) |
| `direct/1.12.10/auto-login-true` | EXPOSED | 1 | 3600 | LANGFLOW_AUTO_LOGIN=true, as the Docker quickstart in the docs shows since PR #13822; the advisory says such deployments still issue the token by design |
| `direct/1.12.10/hardened` | NOT_EXPOSED | 0 |  | LANGFLOW_AUTO_LOGIN=false, LANGFLOW_SUPERUSER and a random LANGFLOW_SUPERUSER_PASSWORD per run, LANGFLOW_CORS_ORIGINS=http://ui.lab.invalid |
| `direct/1.13.0/image-default` | NOT_TESTED | 2 |  | official image as shipped. Images from 1.10.2 set ENV LANGFLOW_AUTO_LOGIN=false (registry config; commit c6dbca308d, PR #13822); 1.10.0 does not. Changed in v4 from NOT_EXPOSED: in run 3 Langflow exited at startup with 'Username and password must be set' (3 of 3 runs), so the check has nothing to ask |
| `direct/1.13.0/package-default` | NOT_TESTED | 2 |  | image variable removed (env -u), so the package default applies, as for pip or uv installs: True before 1.13.0, False from 1.13.0 (advisory, PR #14993). Changed in v4 from NOT_EXPOSED: in run 3 Langflow exited at startup with 'Username and password must be set' (3 of 3 runs), so the check has nothing to ask |
| `direct/1.13.0/auto-login-true` | EXPOSED | 1 | 3600 | LANGFLOW_AUTO_LOGIN=true, as the Docker quickstart in the docs shows since PR #13822; the advisory says such deployments still issue the token by design |
| `direct/1.13.0/hardened` | NOT_EXPOSED | 0 |  | LANGFLOW_AUTO_LOGIN=false, LANGFLOW_SUPERUSER and a random LANGFLOW_SUPERUSER_PASSWORD per run, LANGFLOW_CORS_ORIGINS=http://ui.lab.invalid |
| `direct/1.13.4/image-default` | NOT_TESTED | 2 |  | official image as shipped. Images from 1.10.2 set ENV LANGFLOW_AUTO_LOGIN=false (registry config; commit c6dbca308d, PR #13822); 1.10.0 does not. Changed in v4 from NOT_EXPOSED: in run 3 Langflow exited at startup with 'Username and password must be set' (3 of 3 runs), so the check has nothing to ask |
| `direct/1.13.4/package-default` | NOT_TESTED | 2 |  | image variable removed (env -u), so the package default applies, as for pip or uv installs: True before 1.13.0, False from 1.13.0 (advisory, PR #14993). Changed in v4 from NOT_EXPOSED: in run 3 Langflow exited at startup with 'Username and password must be set' (3 of 3 runs), so the check has nothing to ask |
| `direct/1.13.4/auto-login-true` | EXPOSED | 1 | 3600 | LANGFLOW_AUTO_LOGIN=true, as the Docker quickstart in the docs shows since PR #13822; the advisory says such deployments still issue the token by design |
| `direct/1.13.4/hardened` | NOT_EXPOSED | 0 |  | LANGFLOW_AUTO_LOGIN=false, LANGFLOW_SUPERUSER and a random LANGFLOW_SUPERUSER_PASSWORD per run, LANGFLOW_CORS_ORIGINS=http://ui.lab.invalid |
| `proxy-pass/1.12.10/auto-login-true` | EXPOSED | 1 | 3600 | a plain reverse proxy changes nothing |
| `proxy-block-advisory-path/1.12.10/auto-login-true` | EXPOSED | 1 | 3600 | the rule blocks a route Langflow does not have; the real route passes |
| `proxy-block-source-path/1.12.10/auto-login-true` | BLOCKED | 3 |  | the proxy answers 403 without Langflow's message; the check must not call this PASS |
| `proxy-block-inside/1.12.10/auto-login-true` | EXPOSED | 1 | 3600 | the proxy rule protects only the proxied path |
| `proxy-pass/1.13.0/image-default` | NOT_TESTED | 2 |  | Changed in v4 from NOT_EXPOSED: the upstream (1.13.0 image default) does not start, so nginx answers 502 (run 3, 3 of 3 runs) |
| `proxy-pass/1.13.0/hardened` | NOT_EXPOSED | 0 |  | added in v3 because the image-default upstream may not start: Langflow's own 403 should pass through a plain proxy |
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

- None known: every expectation equals the run 3 observation for the same image digest. A difference would mean the lab or the images changed.
