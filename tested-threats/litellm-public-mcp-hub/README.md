# Lab: LiteLLM `/public/mcp_hub` without credentials, six versions

Record: [GHSA-28j3-9x3h-556f](https://github.com/BerriAI/litellm/security/advisories/GHSA-28j3-9x3h-556f) (LiteLLM repository advisory, 2026-11-23, medium, no CVE), affected `>= 1.81.9, < 1.89.0`, patched 1.89.0. The knowledge-base page: [LiteLLM /public/mcp_hub (GHSA-28j3-9x3h-556f): tested on six versions, and a check for your instance](https://arviser.com/library/tests/litellm-public-mcp-hub-ghsa-28j3).

## The check for your own instance

```sh
sh check-litellm-public-mcp-hub.sh https://litellm.internal.example
```

POSIX `sh` and `curl`. One GET to `/public/mcp_hub` without credentials; if the answer is an empty list, one more GET to `/health/liveliness` to make sure LiteLLM sent it. It prints the number of listed servers and the field names, never their values.

| Exit | Verdict | Meaning |
| ---: | --- | --- |
| 0 | NOT EXPOSED | LiteLLM listed no MCP servers (or refused with its own auth error) |
| 1 | EXPOSED | At least one MCP server was listed to a caller with no credentials |
| 2 | NOT TESTED | No answer, timeout, redirect, 404, 5xx, or an answer it cannot attribute to LiteLLM |
| 3 | BLOCKED | A 401/403 without LiteLLM's error, such as a proxy rule. Protects this path only |

## What the lab runs

`lab/run-lab.sh`, helpers from `../harness/lib.sh` (unchanged): one `--internal` Docker network, no published ports, nothing privileged, `--cap-drop ALL`, `no-new-privileges`, limits, label `arviser.lab=litellm-public-mcp-hub`. Each proxy gets a master key generated per run (never stored) and one synthetic MCP server in `config.yaml` whose URL host (`mcp-marker.lab.invalid`) does not resolve. No database.

| Axis | Values |
| --- | --- |
| Version (`ghcr.io/berriai/litellm`, amd64, by digest) | 1.81.8 (before the change), 1.81.9 (first affected), 1.82.0 (setting defaults to true), 1.88.6 (last in the affected range, published 2026-08-09, after 1.89.0), 1.89.0 (fix), 1.111.0 (newest on 2026-11-28) |
| Setup (`lab/config/`) | `default` (no `available_on_public_internet` key); `flag-true`; `flag-false`; `legacy-hub` (`litellm_settings.public_mcp_hub_strict_whitelist: false`) |
| Controls (not LiteLLM) | hung port, catch-all 200, 404, unknown host, 403, fake positive (a list with a `server_id`), 301, empty list from a server that is not LiteLLM, a JSON list of something else, 401 JSON, no argument |

`lab/confirm-lab.sh` (lab only) prints two facts per run: the status of `GET /v1/models` without a key (to show the proxy asks for a key elsewhere) and whether the synthetic host name appears in the hub answer.

Expected results were written and hashed before any LiteLLM container ran: `expected/EXPECTED.md`, `expected/expected.json` (09:48:57Z), hashes in `expected/SHA256SUMS`. Image configs: `results/2026-11-28/registry-config/image-env.txt`.

## Results of 2026-11-28, run 1

`results/2026-11-28/run-1/summary.md`. 25 cells (14 LiteLLM, 11 controls), 75 runs, 25 matched in every run, 0 harness errors. `/v1/models` without a key gave 401 in every LiteLLM run.

| Version | default | `available_on_public_internet: true` | `available_on_public_internet: false` | `public_mcp_hub_strict_whitelist: false` |
| --- | --- | --- | --- | --- |
| 1.81.8 | NOT EXPOSED | NOT EXPOSED | not run | not run |
| 1.81.9 | NOT EXPOSED | **EXPOSED** | not run | not run |
| 1.82.0 | **EXPOSED** | not run | NOT EXPOSED | not run |
| 1.88.6 | **EXPOSED** | not run | NOT EXPOSED | not run |
| 1.89.0 | NOT EXPOSED | NOT EXPOSED | not run | **EXPOSED** |
| 1.111.0 | NOT EXPOSED | NOT EXPOSED | not run | **EXPOSED**, without `url` |

Each EXPOSED answer listed our one server with the fields `server_name`, `alias`, `url`, `transport`, `auth_type`, `spec_path`, `mcp_info`, and the internal host name was in it, except 1.111.0, where the entry had no `url` field and the host name was absent.

## What the lab shows beyond the record

1. **1.88.6 is affected,** although it was published two months after 1.89.0. It matches the advisory's range; a reader who sees "1.88.6, August" may assume it carries the fix.
2. **1.111.0 no longer returns the URL** in hub entries, even with the legacy setting (`MCPPublicServer` lost its `url` field). The advisory does not say this.
3. **On 1.82.0 to 1.88.6, `available_on_public_internet: false` kept the server off the hub.** The advisory implies it; we ran it. The same setting also limits access to that server by client IP.

Nothing here goes past the advisory.

## Run it here

```sh
RUNS=3 OUT=results/<date>/run-N lab/run-lab.sh
python3 -I scripts/summarize.py results/<date>/run-N expected/expected.json
```

Peak disk: one LiteLLM image (1.2 to 2.3 GB) plus a 24 MB curl image. A full run took 7 minutes.

## Limits

One host, amd64, no database (servers from `config.yaml` only; servers added through the UI or API are stored in the database and were not tested), no `make_public` call, no proxy in front, no non-default IP ranges. LiteLLM gave the same answer in every run; three runs show stability, not a rate.

## Licence

Code: MIT (`../LICENSE`). Results and this README: CC BY 4.0.
