# Tested threats

Labs for one record or failure class each, run in our own containers in several versions and setups, with a check a team can run on its own system. Each lab has its own README with the method, the commands and the limits.

| Path | What it is |
| --- | --- |
| [`harness/lib.sh`](harness/lib.sh) | Shared helpers: internal Docker network, safe `docker run` flags, pulls by digest only, cleanup that removes only what the run pulled, disk preflight, hash lists |
| [`db-mcp-read-only/`](db-mcp-read-only/README.md) | What a PostgreSQL login's rights allow when a database tool's read-only mode does not hold, and a script that reads those rights for your own login |
| [`langflow-auto-login/`](langflow-auto-login/README.md) | Langflow `auto_login` handing a superuser token to callers without credentials (GHSA-fjgc-vj2f-77hm, CVE-2026-9103) in four versions and four setups, three nginx setups, and a check for your own instance |
| [`langflow-validate-code/`](langflow-validate-code/README.md) | Langflow `/api/v1/validate/code` without credentials (CVE-2025-3248, with CVE-2026-0770 and CVE-2026-9198) in six versions and four setups, without sending code, and a check for your own instance |
