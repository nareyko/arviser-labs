# Expected results v2, written before run 3

Written 2026-11-28T10:28:54Z. Supersedes EXPECTED.md (2026-11-28T09:45:16Z), kept unchanged. Written before run 3. Seen before writing: runs 1 and 2 (all cells matched expected.json). Changes: check v2 drops the message 'Could not validate credentials' from the list of Langflow refusals; the runner keeps full container logs privately and saves stripped copies. No verdict changed; every v1 expectation is carried over.

Test: check-langflow-validate-code.sh v2. One POST to /api/v1/validate/code, body {} (no code field), no credentials. Exit codes: 0 NOT EXPOSED, 1 EXPOSED, 2 NOT TESTED, 3 BLOCKED. Each cell runs 3 times, each in a fresh container.

Pass rule: a cell matches when every run gives the expected exit code. The chain line (lab only) is compared separately and reported as chain_match.

| Cell | Expected | Exit | Chain (lab only) | Why |
| --- | --- | ---: | --- | --- |
| `direct/1.2.0/image-default` | EXPOSED | 1 | token=yes validate=422 | 1.2.0 post_validate_code has no auth dependency (validate.py at 1.2.0); CVE-2025-3248 range < 1.3.0 |
| `direct/1.2.0/hardened` | EXPOSED | 1 | token=no | no auth dependency on the route at 1.2.0, so AUTO_LOGIN=false and a password do not protect it |
| `direct/1.3.0/image-default` | EXPOSED | 1 | token=yes validate=422 | 1.3.0 adds CurrentActiveUser, but with AUTO_LOGIN on (package default True, image sets nothing) api_key_security returns the superuser when no key is sent (auth/utils.py at 1.3.0) |
| `direct/1.3.0/hardened` | NOT_EXPOSED | 0 | token=no | AUTO_LOGIN=false: no key gives 403 'An API key must be passed as query or header' |
| `direct/1.5.0/image-default` | EXPOSED | 1 | token=yes validate=422 | 1.5.0: AUTO_LOGIN True and skip_auth_auto_login True by default (settings/auth.py at 1.5.0), so no key returns the superuser |
| `direct/1.5.0/hardened` | NOT_EXPOSED | 0 | token=no | AUTO_LOGIN=false |
| `direct/1.6.0/image-default` | NOT_EXPOSED | 0 | token=yes validate=422 | 1.6.0: skip_auth_auto_login default False in code, so a request with no key gets 403 AUTO_LOGIN_ERROR. The 1.6.0 docs table says the default is True; the code decides |
| `direct/1.6.0/hardened` | NOT_EXPOSED | 0 | token=no | AUTO_LOGIN=false |
| `direct/1.7.3/image-default` | NOT_EXPOSED | 0 | token=yes validate=422 | 1.7.3 (end of the CVE-2026-0770 range): skip default False; direct request refused. auto_login still hands out a token (CVE-2026-9103), which opens the route (CVE-2026-9198) |
| `direct/1.7.3/skip-auth` | EXPOSED | 1 | token=yes validate=422 | LANGFLOW_AUTO_LOGIN=true with LANGFLOW_SKIP_AUTH_AUTO_LOGIN=true: documented to skip authentication for API requests |
| `direct/1.7.3/hardened` | NOT_EXPOSED | 0 | token=no | AUTO_LOGIN=false |
| `direct/1.13.4/image-default` | NOT_TESTED | 2 |  | image sets LANGFLOW_AUTO_LOGIN=false and no password; the pilot saw 1.13.4 exit at startup with 'Username and password must be set' (langflow-auto-login run 3). Nothing to ask |
| `direct/1.13.4/auto-login-true` | NOT_EXPOSED | 0 | token=yes validate=422 | AUTO_LOGIN=true without skip: direct request refused with 403; auto_login token opens the route |
| `direct/1.13.4/skip-auth` | EXPOSED | 1 | token=yes validate=422 | AUTO_LOGIN=true and SKIP_AUTH_AUTO_LOGIN=true: superuser fallback in AuthService (service.py at v1.13.4) |
| `direct/1.13.4/hardened` | NOT_EXPOSED | 0 | token=no | AUTO_LOGIN=false with a password |
| `control/hung-port` | NOT_TESTED | 2 |  | TCP port that accepts and never answers |
| `control/catchall-200` | NOT_TESTED | 2 |  | 200 HTML for every path |
| `control/all-404` | NOT_TESTED | 2 |  | 404 for every path |
| `control/unknown-host` | NOT_TESTED | 2 |  | host name that does not resolve |
| `control/waf-403` | BLOCKED | 3 |  | 403 plain text for every path |
| `control/fake-exposed` | EXPOSED | 1 |  | 422 with loc body.code from nginx (positive control without Langflow) |
| `control/redirect-301` | NOT_TESTED | 2 |  | 301 to https |
| `control/other-422` | NOT_TESTED | 2 |  | 422 for a different field |
| `control/method-405` | NOT_TESTED | 2 |  | 405 for POST |
| `control/json-403-generic` | BLOCKED | 3 |  | 403 JSON 'Not authenticated', not a Langflow message |
| `control/no-url` | NOT_TESTED | 2 |  | no argument |

## Where we are unsure, written down before the run

- FastAPI resolves dependencies before validating the body in every version we run; the hardened cells test this. If a fixed version answers 422 to the anonymous {} the expectation is wrong and the check would over-report
- the exact 403 message on 1.6.0 and 1.13.4 auto-login-true; the check accepts five Langflow messages from the source
- whether 1.2.0 hardened auto_login answers 400 or 403; only token=no is expected
- 1.13.4 custom component policy runs inside the handler, after body validation, so it should not change the 422
