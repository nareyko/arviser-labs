# Probe after run 1 (2026-11-26, about 18:17Z to 18:20Z), kept as a record

Run 1 was stopped by hand after the 1.10.0 cells: all twelve gave exit 2
(NOT TESTED, HTTP 404 from Langflow itself) for the path the advisory gives,
`/api/v1/login/auto_login`. Fail closed held: no cell reported PASS.

Manual probe, one container of langflowai/langflow 1.12.10
(sha256:b490f1aa...a6c9) started with `env -u LANGFLOW_AUTO_LOGIN langflow run`
on an internal network, curl 8.23.0 client on the same network:

    t+3  s  /health 000, /api/v1/login/auto_login 000 (not listening yet)
    t+10 s  /health 200, /api/v1/login/auto_login 404
    t+40 s  /health 200, /api/v1/login/auto_login 404 {"detail":"Not Found"}
    /api/v1/version            200 {"version":"1.12.10","main_version":"1.12.10","package":"Langflow"}
    /api/v1/auto_login         200   (body not printed)
    /api/v1/login/auto_login/  404
    /api/v1/login              404   (login is POST /api/v1/login; GET gives 404 or 405)

Source at the release tags (gh api .../contents/...?ref=<tag>):
`src/backend/base/langflow/api/v1/login.py` has `router = APIRouter(tags=["Login"])`
with no prefix and `@router.get("/auto_login")`; `api/router.py` includes it in
`router_v1` (prefix /api/v1). Same at v1.10.0, v1.12.10, v1.13.0, v1.13.4.
A GitHub code search of the repository finds `api/v1/auto_login` in code, tests
and docs, and no file with `login/auto_login`.

Consequence: the advisory's path, and the check in our digest page draft
(the weekly digest of 2026-11-27, section 2 and table row 2),
query a route that does not exist. Test v1 used the same path.

Seen before expected v2 was written: 1.12.10 with the package default answers
200 on /api/v1/auto_login. Its v1 expectation was already EXPOSED.

Edited 2026-11-30 for the public copy: the path of a file in our private repository was replaced with the date of the digest.
