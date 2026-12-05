# Lab: Langflow code-validation endpoint without credentials, six versions

Records: CVE-2025-3248 ([GHSA-rvqx-wpfh-mfx7](https://github.com/langflow-ai/langflow/security/advisories/GHSA-rvqx-wpfh-mfx7)), with the later records on the same endpoint, CVE-2026-0770 (GHSA-g22f-v6f7-2hrh) and CVE-2026-9198 (GHSA-5wm9-vgmg-cjv6). All three are in CISA KEV.

**Detection only.** No request in this lab carries code. Every request to `/api/v1/validate/code` has the JSON body `{}`, with no `code` field, so Langflow rejects it with 422 before its validator runs. The lab does not test the `exec_globals` path of CVE-2026-0770 or anything the validator does.

## The check for your own instance

```sh
sh check-langflow-validate-code.sh https://langflow.internal.example
```

POSIX `sh` and `curl`. One POST to `/api/v1/validate/code`, body `{}`, no credentials. Langflow checks credentials before it reads the body, so the answer tells which happened:

| Exit | Verdict | Meaning |
| ---: | --- | --- |
| 0 | NOT EXPOSED | Langflow refused for missing credentials (401/403 with one of four messages from its source) |
| 1 | EXPOSED | Langflow answered 422 for the missing `code` field: the request got past authentication |
| 2 | NOT TESTED | No answer, timeout, redirect, 404, 405, 5xx, or an answer it cannot attribute to Langflow |
| 3 | BLOCKED | A 401/403 without Langflow's message, or a 407/451, such as a proxy rule. Protects this path only |

It does not test `/api/v1/auto_login`. A token from that route opens this endpoint on every version we ran with automatic login on. Check `/api/v1/auto_login` too: the Langflow item of our [weekly digest of 27 November 2026](https://arviser.com/guides/ai-security-week-2026-11-27) gives a one-request check and how to read its answer.

## What the lab runs

`lab/run-lab.sh`, helpers from `../harness/lib.sh` (unchanged): one `--internal` Docker network, no published ports, nothing privileged, `--cap-drop ALL`, `no-new-privileges`, memory, CPU and process limits, label `arviser.lab=langflow-validate-code`.

| Axis | Values |
| --- | --- |
| Version (official image `langflowai/langflow`, amd64, by digest) | 1.2.0 (last before the CVE-2025-3248 fix), 1.3.0 (fix), 1.5.0 (`skip_auth_auto_login` default true), 1.6.0 (default false), 1.7.3 (end of the CVE-2026-0770 range), 1.13.4 (newest on 2026-11-28) |
| Setup | `image-default` (as shipped; images before 1.10.2 set no `LANGFLOW_AUTO_LOGIN`, so this is also the package default there); `auto-login-true` (1.13.4); `skip-auth` (`LANGFLOW_AUTO_LOGIN=true` and `LANGFLOW_SKIP_AUTH_AUTO_LOGIN=true`; 1.7.3, 1.13.4); `hardened` (`LANGFLOW_AUTO_LOGIN=false`, a superuser name and a password generated per run, never stored) |
| Controls (not Langflow) | hung port, catch-all 200, 404, unknown host, 403 plain text, fake positive (422 for `body.code`), 301, 422 for another field, 405, 403 JSON "Not authenticated", no argument |

In every running cell, `lab/confirm-chain.sh` (lab only) follows the chain named in CVE-2026-9198 up to authentication: it asks `/api/v1/auto_login` for a token and sends the same `{}` with it. It prints status codes only and drops the token.

Static check before the run: `scripts/registry-env.sh` read the image configs (`results/2026-11-28/registry-config/image-env.txt`).

Expected results were written and hashed before any Langflow container ran: `expected/EXPECTED.md`, `expected/expected.json` (09:45:16Z), and v2 (10:28:54Z, before run 3; check v2 drops one generic refusal message, no verdict changed), hashes in `expected/SHA256SUMS`.

## Results of 2026-11-28, run 4 (the record)

`results/2026-11-28/run-4/summary.md`, generated from `raw/` by `scripts/summarize.py`. 26 cells (15 Langflow, 11 controls), 78 runs, 26 cells matched the expectation in every run, 0 harness errors.

| Version | Image default | `AUTO_LOGIN=true` | `AUTO_LOGIN=true` + `SKIP_AUTH_AUTO_LOGIN=true` | Hardened |
| --- | --- | --- | --- | --- |
| 1.2.0 | EXPOSED | (same as image default) | not run | **EXPOSED** |
| 1.3.0 | **EXPOSED** | (same as image default) | not run | NOT EXPOSED |
| 1.5.0 | **EXPOSED** | (same as image default) | not run | NOT EXPOSED |
| 1.6.0 | NOT EXPOSED; auto_login token opens it | (same as image default) | not run | NOT EXPOSED |
| 1.7.3 | NOT EXPOSED; token opens it | (same as image default) | EXPOSED | NOT EXPOSED |
| 1.13.4 | does not start (no password) | NOT EXPOSED; token opens it | EXPOSED | NOT EXPOSED |

"Token opens it": `auto_login` answered 200 with a token, and the same `{}` with that token got 422 for `body.code` (3 of 3 runs). In hardened cells `auto_login` gave no token (400 on 1.2.0 to 1.7.3, 403 on 1.13.4). Installed versions were read inside the containers.

Run 4 used check version 2 (`expected/EXPECTED-v2.md`, written before run 3). Earlier runs are kept: run 1 was killed from outside during the 1.6.0 pull; run 2 (check version 1) gave the same verdicts as run 4 in all 26 cells; run 3 is not a record, because another lab on the host used the same container names and its cleanup removed one of ours (`run-3/NOTE.md`). Containers are now named `lvc-*`. The smoke run ran the controls once before any Langflow container.

Container logs under `results/` are copies with some lines removed for publication; the first line of each says how many. Full logs are kept privately.

## Run of 2026-12-05: 1.13.5

`results/2026-12-05/run-2` (run 1 stopped at the disk preflight before any container started). Langflow 1.13.5 (released 2026-12-01) by digest `sha256:b199f02915addac2a835e9cd43a2f3e8d384380bc8a4b2e24bb9bb7e63be326a`, the same four setups as 1.13.4, check v2, `expected/EXPECTED-v3-1135.md` and `expected-v3-1135.json` written first (2026-12-05T13:23:59Z in the JSON, 13:24:07Z in the note; the run started 13:28:28Z), each 1.13.5 cell with the 1.13.4 expectation. 15 cells (4 Langflow, 11 controls), 45 runs: all matched in 3 of 3 runs, 0 harness errors, no code sent.

| Version | Image default | `AUTO_LOGIN=true` | `AUTO_LOGIN=true` + `SKIP_AUTH_AUTO_LOGIN=true` | Hardened |
| --- | --- | --- | --- | --- |
| 1.13.5 | does not start (no password) | NOT EXPOSED; token opens it | EXPOSED | NOT EXPOSED (auto_login 403, no token) |

The run copy of `lab/run-lab.sh` added the 1.13.5 digest and setups and lowered the disk floor from 30 to 28 GB (`run-2/run-lab.diff`, `run-2/NOTE.md`). Container logs have lines removed for publication as in the earlier runs.

## What the lab shows that the records do not say

1. **The 1.3.0 fix put a login check on the route, and the default settings answered it.** With automatic login on (the default of 1.3.0 and 1.5.0, image or package), Langflow 1.3.0 treats a request with no key as the superuser (`api_key_security` at 1.3.0), and so does 1.5.0, where `LANGFLOW_SKIP_AUTH_AUTO_LOGIN` defaults to true. The CVE-2025-3248 records say "prior to 1.3.0". Langflow's docs at 1.6.0 say the same as the lab: "In Langflow versions earlier than 1.5, if `LANGFLOW_AUTO_LOGIN=True` ... API requests don't require a Langflow API key." So this is documented behaviour, not a new weakness.
2. **Before 1.3.0, turning automatic login off did not protect the route.** 1.2.0 hardened was EXPOSED: the route had no authentication dependency at all.
3. **From 1.6.0, a direct request is refused but the auto_login token opens the route,** on 1.13.4 too, whenever automatic login is on. That is the chain in CVE-2026-9198, whose IBM bulletin names 1.10.1 as the fix. In our runs 1.13.4 with `AUTO_LOGIN=true` still chains; the auto_login advisory (GHSA-fjgc-vj2f-77hm) calls such deployments "single-user/dev-mode by design".
4. **Record disagreements, not tested:** GHSA-g22f-v6f7-2hrh lists `langflow <= 1.7.3` with no patched version; the KEV entry for the same CVE points to the v1.9.0 release, whose notes do not name it. The 1.6.0 docs table gives `LANGFLOW_SKIP_AUTH_AUTO_LOGIN` a default of `True`; the 1.6.0 code and our 1.6.0 run say false.
5. **The check needs no code to decide.** The order "credentials, then body" held on every version: hardened 1.3.0 to 1.13.4 answered 403, never 422.

## Run it here

```sh
RUNS=3 OUT=results/<date>/run-N lab/run-lab.sh
ONLY_CONTROLS=1 RUNS=1 OUT=results/<date>/smoke lab/run-lab.sh
python3 -I scripts/summarize.py results/<date>/run-N expected/expected.json
```

Needs Docker and network access for the pulls only. Peak disk: one Langflow image plus a 24 MB curl image. The images are 2.3 to 2.7 GB, except 1.6.0 (10.0 GB) and 1.7.3 (12.1 GB), which go past the programme's 8 GB budget per threat. A full run took 15 minutes. `LOG_FILTER_RX` (an extended regex) sets which lines are left out of saved output and container logs, and `PRIVATE_LOG_DIR` where the full container logs go; by default nothing is left out.

## Limits

One host (Linux, Docker 29), amd64 images, SQLite. No pip install, no compose with PostgreSQL, no Helm, no proxy in front. Versions 1.4.x, 1.8.x to 1.12.x were read in part from the source, not run. Langflow gave the same answer in every run; three runs show the lab is stable, not a rate. The lab says whether a request reaches the endpoint, not what the validator would do with code.

## Public copy

Two changes from the files that ran, both for publication. `lab/run-lab.sh` reads the log filter and the private log directory from the environment instead of fixed values, so its hash differs from the one in `results/2026-11-28/run-*/environment.txt`. In `expected/EXPECTED-v2.md` and `expected/expected-v2.json`, the phrase that named the private log folder now reads "privately"; `expected/SHA256SUMS` and the run records hold the hashes of the files as written before run 3, and `expected/SHA256SUMS.public` holds the hashes of the copies here. No expectation, raw result or summary was changed.

## Licence

Code: MIT (`../LICENSE`). Results and this README: CC BY 4.0.
