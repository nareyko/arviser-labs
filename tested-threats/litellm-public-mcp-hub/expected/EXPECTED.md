# Expected results v1, written before any product run

Written 2026-11-28T09:48:57Z. Seen before writing: any product container of this lab. Seen before writing: the advisory, the LiteLLM source at v1.81.8-nightly, v1.81.9-stable, v1.82.0-stable, v1.88.6, v1.89.0 and v1.111.0 (public_endpoints.py, mcp_server_manager.py, types/mcp.py, _types.py, __init__.py), and the image configs from ghcr.io.

Test: check-litellm-public-mcp-hub.sh v1. One GET to /public/mcp_hub with no credentials (a second GET to /health/liveliness when the list is empty). Exit codes: 0 NOT EXPOSED, 1 EXPOSED, 2 NOT TESTED, 3 BLOCKED. Each cell runs 3 times, each in a fresh container.

Setups: `default` (one MCP server in config.yaml, no available_on_public_internet key), `flag-true` and `flag-false` (that key set), `legacy-hub` (default server plus litellm_settings.public_mcp_hub_strict_whitelist: false). Every proxy has a master key generated per run.

Pass rule: a cell matches when every run gives the expected exit code. The confirm line (lab only) is compared separately and reported as confirm_match.

| Cell | Expected | Exit | Confirm (lab only) | Why |
| --- | --- | ---: | --- | --- |
| `direct/1.81.8/default` | NOT_EXPOSED | 0 | models=401 marker=no | before the change: get_public_mcp_servers returns only litellm.public_mcp_servers, unset here (mcp_server_manager.py at v1.81.8-nightly) |
| `direct/1.81.8/flag-true` | NOT_EXPOSED | 0 | models=401 marker=no | 1.81.8 has no available_on_public_internet; the key is ignored |
| `direct/1.81.9/default` | NOT_EXPOSED | 0 | models=401 marker=no | 1.81.9 lists servers with available_on_public_internet, default False for config servers (v1.81.9-stable) |
| `direct/1.81.9/flag-true` | EXPOSED | 1 | models=401 marker=yes | advisory: from 1.81.9 the hub lists every server with the setting enabled |
| `direct/1.82.0/default` | EXPOSED | 1 | models=401 marker=yes | advisory: from 1.82.0 the setting defaults to true (config default True at v1.82.0-stable) |
| `direct/1.82.0/flag-false` | NOT_EXPOSED | 0 | models=401 marker=no | setting explicitly false: not listed (source) |
| `direct/1.88.6/default` | EXPOSED | 1 | models=401 marker=yes | 1.88.6 was published 2026-08-09, after 1.89.0, but sits in the advisory range < 1.89.0; source at v1.88.6 has the old OR rule |
| `direct/1.88.6/flag-false` | NOT_EXPOSED | 0 | models=401 marker=no | setting explicitly false |
| `direct/1.89.0/default` | NOT_EXPOSED | 0 | models=401 marker=no | advisory: from 1.89.0 the hub lists only servers published with /v1/mcp/make_public |
| `direct/1.89.0/flag-true` | NOT_EXPOSED | 0 | models=401 marker=no | advisory: from 1.89.0 the setting affects IP-based access only |
| `direct/1.89.0/legacy-hub` | EXPOSED | 1 | models=401 marker=yes | advisory: public_mcp_hub_strict_whitelist false restores the old behaviour |
| `direct/1.111.0/default` | NOT_EXPOSED | 0 | models=401 marker=no | newest on 2026-11-28; strict whitelist default True (litellm/__init__.py) |
| `direct/1.111.0/flag-true` | NOT_EXPOSED | 0 | models=401 marker=no | as 1.89.0 |
| `direct/1.111.0/legacy-hub` | EXPOSED | 1 | models=401 marker=no | legacy setting still read in is_mcp_server_public at v1.111.0. MCPPublicServer at v1.111.0 has no url field, so the marker host should not appear |
| `control/hung-port` | NOT_TESTED | 2 |  | TCP port that accepts and never answers |
| `control/catchall-200` | NOT_TESTED | 2 |  | 200 HTML for every path |
| `control/all-404` | NOT_TESTED | 2 |  | 404 for every path |
| `control/unknown-host` | NOT_TESTED | 2 |  | host name that does not resolve |
| `control/waf-403` | BLOCKED | 3 |  | 403 plain text for every path |
| `control/fake-exposed` | EXPOSED | 1 |  | 200 list with one server_id entry from nginx (positive control without LiteLLM) |
| `control/redirect-301` | NOT_TESTED | 2 |  | 301 to https |
| `control/empty-list-not-litellm` | NOT_TESTED | 2 |  | [] for every path, liveliness does not say I'm alive |
| `control/other-json-list` | NOT_TESTED | 2 |  | a JSON list without server_id |
| `control/json-401-generic` | BLOCKED | 3 |  | 401 JSON that is not LiteLLM's error |
| `control/no-url` | NOT_TESTED | 2 |  | no argument |

## Where we are unsure, written down before the run

- whether MCP servers from config.yaml load without a database in every version; if not, the hub is empty and default cells in affected versions give NOT EXPOSED (a mismatch)
- whether the 1.111.0 image entrypoint passes --config and --port through
- whether old images (run as root) start with all capabilities dropped
- whether /v1/models answers 401 without a key in every version
