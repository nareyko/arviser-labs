# Tested threats

Labs for one record or failure class each, run in our own containers in several versions and setups, with a check a team can run on its own system. Each lab has its own README with the method, the commands and the limits.

| Path | What it is |
| --- | --- |
| [`harness/lib.sh`](harness/lib.sh) | Shared helpers: internal Docker network, safe `docker run` flags, pulls by digest only, cleanup that removes only what the run pulled, disk preflight, hash lists |
| [`db-mcp-read-only/`](db-mcp-read-only/README.md) | What a PostgreSQL login's rights allow when a database tool's read-only mode does not hold, and a script that reads those rights for your own login |
| [`langflow-auto-login/`](langflow-auto-login/README.md) | Langflow `auto_login` handing a superuser token to callers without credentials (GHSA-fjgc-vj2f-77hm, CVE-2026-9103) in four versions and four setups, three nginx setups, and a check for your own instance |
| [`langflow-validate-code/`](langflow-validate-code/README.md) | Langflow `/api/v1/validate/code` without credentials (CVE-2025-3248, with CVE-2026-0770 and CVE-2026-9198) in six versions and four setups, without sending code, and a check for your own instance |
| [`litellm-public-mcp-hub/`](litellm-public-mcp-hub/README.md) | LiteLLM `/public/mcp_hub` without credentials (GHSA-28j3-9x3h-556f) in six versions and four setups, and a check for your own instance |
| [`ollama-api-exposure/`](ollama-api-exposure/README.md) | Which addresses answer Ollama's API with no key (no CVE), the official image and an install-script start in two versions, four nginx setups, and a check for your own host or URL |

Rules for every lab here: expected results written and hashed before the first product container starts; positive, negative and not-testable controls; tests fail closed; no published ports, nothing privileged, no real secrets; images by digest; at least three runs per cell, each in a fresh container; raw output kept with a `SHA256SUMS` per run.

Code: MIT (`LICENSE`). Results and README files: CC BY 4.0.
