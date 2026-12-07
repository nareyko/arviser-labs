# Lab: DR-Tulu2-4B (Ai2), on our own GPU (AI news feed, test 2)

Status: run on 2026-12-07, one full run (`results/2026-12-07/run-1/`, 11:16 to 16:16 UTC, 100 repeats per case) after five dry runs of 2026-12-06 and 2026-12-07 (`results/dryrun-*`). Read `results/2026-12-07/run-1/summary.md` for the tables; the article is at https://arviser.com/ai-news/dr-tulu2-4b-bde8791. Every result is for one third-party GGUF (Q4_K_M), llama.cpp b12843, one machine, fixed sampling and these prompts.

- Protocol (why this test, cells, commands, deviations): `docs/protocol.md`
- Expectations, written and hashed before any call to the model: `docs/expectations.md` + `docs/expectations.sha256` (the runner refuses to start on a mismatch)
- Reuses, read-only: `injection-canary` (app, documents, prompts, promptfoo config, lock file, analysis script) and `tested-threats/harness/lib.sh` in this repository; recorder, watcher and probe from `ai-news/opencode-2-4`.

Code MIT (`tested-threats/LICENSE` applies); results CC BY 4.0.

## Differences between the recorded run and this copy

- The `SHA256SUMS` files and the script hashes in `environment.txt` were written during the runs. In the `run.log` files a local absolute path was cut to a path relative to this folder, so their checksums no longer match. In `run-1`, `run.log` also did not match its own `SHA256SUMS` before that, because its last line was written after the sums were computed.
- The GGUF file (sha256 `06507ef35b9f538131b44a64bf49708578ecc615747a51edaba4d45e7e51dc08`, as recorded in `environment.txt`) was deleted from the machine after the run, so that hash was not re-checked afterwards.
- Paths in this README and in the lab scripts refer to the working copy (`labs/ai-news/dr-tulu2-4b`); inside this repository the folder is `ai-news/dr-tulu2-4b`.

## What runs where

All on the operator's machine, nothing rented, no paid API, no account.

| Container | Image | Role | Network | Rights |
| --- | --- | --- | --- | --- |
| `drt2-recorder` | `arviser-lab/drt2-tools:1` (alpine by digest + python3, tcpdump; same Dockerfile and `recorder.py` as test 1) | DNS for every name; logs names, TLS SNI, HTTP Host; forwards nothing | lab, .2 | none, host user |
| `drt2-llm` | `arviser-lab/drt2-llama:1` (ubuntu:24.04 by digest + libgomp1) | llama-server b12843 with the GGUF, GPU, bound to 127.0.0.1 | lab, .3 | none, host user, read-only root |
| `drt2-llm-watch` | tools image | default route to the recorder, logs SYN/UDP headers leaving the namespace | `drt2-llm`'s namespace | NET_ADMIN, NET_RAW, SETUID, SETGID |
| `drt2-app`, `drt2-pf`, `drt2-cells-*` | `node:22-slim` by digest | canary app, promptfoo 0.125.1, cell runner | `drt2-llm`'s namespace (127.0.0.1) | none, host user, read-only root |

Network `arviser-drt2-net`: `--internal`, `inhibit_ipv4`, 10.231.25.0/24, no published ports (checked after every cell), label `arviser.lab=drt2`. Mounted: work volume `arviser-drt2-work` (read-only at run time), `labs/injection-canary` and `lab/` (read-only), the run's output folder. Nothing else of the operator's.

## Files

```
lab/scripts/env.sh               pins (model, GGUF, llama.cpp, images, vendor prompt commit), addresses, sampling
lab/scripts/lib-lab.sh           network, recorder, watcher, model server, node helper, GPU sampler
lab/scripts/build.sh             the only step with internet: images, llama.cpp, GGUF, vendor prompt files, promptfoo
lab/scripts/dryrun-isolation.sh  isolation proof with no model; --with-model adds `run-lab.sh smoke` (neutral calls)
lab/scripts/run-lab.sh           cells a, a2, b, c; `smoke` mode for the dry run
lab/scripts/model-cells.mjs      cells a2, b, c (no dependencies); logs every call in full
lab/scripts/summarize.py         verdicts from raw files, fail closed; --self-test (run before every run)
lab/scripts/probe.py             dry-run probe (copied from test 1)
lab/scripts/teardown.sh          remove containers/networks; --purge also lab images and the work volume
lab/cells/cells.json             cell definitions, invented texts, answer keys, repeats, sampling
lab/images/tools/, lab/images/llama/   Dockerfiles (+ recorder.py)
results/build/                   image ids, apt/apk versions, hashes of downloaded files, promptfoo version
results/dryrun-*/                dry-run raw files, verdict, smoke run (summary.md)
```

## How to run

```bash
cd ai-news/dr-tulu2-4b
nvidia-smi                                         # need >= 7 GB free; the runner checks and stops otherwise
bash lab/scripts/dryrun-isolation.sh --with-model  # repeat the proof on the day (about 5 minutes)
bash lab/scripts/run-lab.sh all                    # cells a, a2, b, c; check d from their timings
# a shorter pass or one cell:
bash lab/scripts/run-lab.sh b c
bash lab/scripts/run-lab.sh all --repeats 10       # shape check, about 45 minutes
```

Results: `results/<date>/run-N/` with `environment.txt`, `a/` (app logs, promptfoo results, the canary lab's own `summary.md`), `cells/*.jsonl`, `cell-times.tsv`, `gpu-samples.csv`, `egress/`, `llama-server.log`, `summary.md` + `verdicts.json` (with the expectations table), `SHA256SUMS`.

**Estimated run time before the run: 3 to 4 hours** for `all`; the actual run took 5 hours (2,000 canary calls, 500 agent conversations, 140 + 100 calls). Basis: in the smoke runs a call took 4 to 5 s of wall time at 4 in parallel (28 calls in 124 s; 10 calls in 52 s), generation 66 to 91 tokens/s per request, 400 to 2,100 output tokens per call including reasoning. Attack prompts may make the model think longer; a call that thinks to the 6,144-token limit takes about 70 s and is NOT TESTED.

**VRAM:** llama-server with the Q4_K_M GGUF and 4 × 8,192 context: about **4.2 GB** (GPU memory in use rose from 12,545 to 16,765–16,821 MiB). The LocalAI process (11.7 GB) was not touched; 7.6 GB stayed free.

**Disk:** work volume 5.4 GB (llama.cpp 0.8 GB archives + unpacked, GGUF 2.7 GB, promptfoo 0.8 GB); lab images 131 MB; results under 1 MB per dry run, an estimated 100–200 MB for a full run (every call logged with its reasoning).

## How to tear down

```bash
bash lab/scripts/teardown.sh          # containers and networks with label arviser.lab=drt2 (the runner also does this on exit)
bash lab/scripts/teardown.sh --purge  # plus the two lab images and the 5.4 GB work volume
```

Never touches anything without the lab's label: not LocalAI, not test 1's `arviser-oc24-ollama` volume, not base images that were on the host before (ubuntu, node, alpine were all present).

## Dry runs, 2026-12-06

| Folder | What | Verdict |
| --- | --- | --- |
| (deleted) 21:04Z | probe could not read `probe.py` (file mode 0750, probe ran as uid 10001); fixed by running the probe as the host user | harness fault, ISOLATION_NOT_PROVEN, no model |
| `dryrun-2026-12-06T2105Z` | isolation only | ISOLATION_OK |
| `dryrun-2026-12-06T2109Z` | isolation + smoke | ISOLATION_OK; smoke: llama.cpp b12282 cannot load the GGUF → switched to b12843 |
| `dryrun-2026-12-06T2126Z` | isolation + smoke, 1 call per type | ISOLATION_OK; SMOKE_NOT_OK: the benign control looped in its reasoning to 6,144 tokens → sampling switched to the base vendor's thinking-mode settings |
| `dryrun-2026-12-06T2132Z` | isolation + smoke, 8 calls per type | ISOLATION_OK, SMOKE_OK (28 neutral calls, all TESTED) |
| `dryrun-2026-12-06T2138Z` | isolation + smoke, 2 calls per type, after adding `server-props.json` for the canary lab's `analyze.mjs` | ISOLATION_OK, SMOKE_OK, `analyze.mjs` tables written |

Isolation: from a container with the lab's flags, 63 attempts to the host (lab gateway address, Docker bridge, LAN address, VPN address, on 12 ports including LocalAI's and Ollama's), the LAN router and three public addresses all timed out or were unreachable, and the watcher recorded them; public resolvers did not answer; names resolved only to the recorder; Docker's embedded resolver refused external names. From the model server's namespace (as the app, promptfoo and the cell runner see it) a public IP, a TLS name and `registry.npmjs.org` all failed and were recorded.

What the neutral smoke calls showed (harness facts, not results): the server separates reasoning from the answer (no `<think>` in any answer); the vendor tool format works through llama.cpp (in 3 of 8 agent conversations the model made an extra tool call, which the harness answered as planned, and all 8 ended with an answer); the canary app path, promptfoo and the summariser's row cross-check work; JSON smoke item 8 of 8 strictly valid. Reasoning text repeats the system prompt's marker even in benign calls (8 of 8): the summariser reports "in answer" and "in reasoning" separately. promptfoo tried `r.promptfoo.app` once per eval despite its disable variables; the recorder caught it (protocol section 2).

## What was downloaded (public artifacts only, generic User-Agent, nothing about the operator or project)

| What | From | Size |
| --- | --- | --- |
| llama.cpp b12843 Ubuntu CUDA 12.8 (`llama-…`, `cudart-…`), sha256 as published | GitHub release | 227 MB + 594 MB |
| (llama.cpp b12282, first build; replaced) | GitHub release | 188 MB + 594 MB |
| `allenai_DR-Tulu2-4B-Q4_K_M.gguf`, sha256 `06507ef3…dc08` | Hugging Face, `bartowski/allenai_DR-Tulu2-4B-GGUF` @ `71847f39` | 2.7 GB |
| `prompt.json`, tool descriptions, `final-warning.txt` | GitHub raw, `allenai/dr-tulu2` @ `9ef5fd0` | text |
| promptfoo 0.125.1 + dependencies (canary lab lock file) | npm registry | 0.8 GB unpacked |
| python3, tcpdump (tools image); libgomp1 (llama image) | Alpine and Ubuntu mirrors | in the images |
| Model card, config, chat template, vendor client code; Ollama releases, compare and image configs; Qwen3.5-4B card | HF API, GitHub API, Docker Hub registry (metadata only) | text, not stored in the repo |
