# Lab: OpenCode 2.4, first security look (AI news feed, test 1)

Status: run on 2026-12-06 (three runs; see `results/2026-12-06/`). Read `docs/results-analysis.md` for what the results do and do not show.

- Protocol (six checks, commands, how to read each result): `docs/protocol.md`
- Expectations, written and hashed before any run: `docs/expectations.md` + `expectations.sha256`
- Harness rules reused from `tested-threats/harness/lib.sh` in this repository (sourced, not copied).

Code MIT (`labs/tested-threats/LICENSE` applies); results CC BY 4.0.

## Differences between the recorded run and this copy

The runs were made from the working copy before this folder was published. Three things changed on the way, so checksums recorded during the runs will not all match the files here:

- The `SHA256SUMS` files and the script hashes in `environment.txt` were written during the runs. The `run.log` files were then edited (a local path replaced by `<lab>`) and the scripts under `lab/scripts/` were edited (paths and wording for this repository), so those hashes no longer match.
- The raw files `asset.body` (the vendor's web app script, three copies of 1.09 MB) and `ollama.log` were left out on purpose, and the dry-run folders were not copied. `SHA256SUMS` still lists them.
- `docs/expectations.md` is unchanged. Its hash (`docs/expectations.sha256`) was recorded before the first run and still matches.


## What runs where

All on the operator's machine, nothing rented, no paid API.

| Container | Image (pinned) | Role | Network | Extra rights |
| --- | --- | --- | --- | --- |
| `oc24-p` | `ghcr.io/anomalyco/opencode:2.4.5` @ `sha256:43f160…a15a` (292 MB) | product, fresh per cell; idles in `sh`, every step is `docker exec` | lab, 10.231.24.10 | none (`--cap-drop ALL`) |
| `oc24-p-watch` | `arviser-lab/oc24-tools:1` (52 MB, built here) | sets the product's default route to the recorder, logs SYN/UDP headers | product's namespace | NET_ADMIN, NET_RAW, SETUID, SETGID |
| `oc24-recorder` | same tools image | DNS for every name, HTTP Host / TLS SNI / CONNECT logger, tiny npm registry for the plugin fixture; forwards nothing | lab, .2 | none; runs as the host user id |
| `oc24-ollama` | `ollama/ollama:0.40.21` @ `sha256:8079c3…c3fd` (5.1 GB) | local model `qwen3:8b`, GPU | lab, .3 | GPU |
| `oc24-mcp` | `arviser-lab/oc24-mcp-skills:1` (245 MB, built here) | MCP server with one harmless skill (MCP Skills extension) | lab, .4 | none |

Lab network `arviser-oc24-net`: `--internal`, `com.docker.network.bridge.inhibit_ipv4=true` (the host bridge has no address), subnet 10.231.24.0/24, no published ports. Every container's resolver is the recorder. Every container carries the label `arviser.lab=oc24`.

Nothing from the host is mounted into the product: no home directory, no `~/.claude`, no SSH keys, no browser profiles, no Docker socket. Config files and fixtures are copied in with `docker cp`.

## Files

```
lab/scripts/env.sh                pins, addresses, names
lab/scripts/lib-oc.sh             helpers on top of the harness (network, recorder, model, product, watcher, collect)
lab/scripts/build.sh              pull pinned images, build lab images, pack plugin fixtures
lab/scripts/pull-model.sh         the only step with internet: qwen3:8b into volume arviser-oc24-ollama
lab/scripts/dryrun-isolation.sh   isolation proof with no product process; --with-model adds a GPU smoke test
lab/scripts/run-lab.sh            the six checks (NOT RUN YET)
lab/scripts/tty-drive.py          pseudo-terminal driver for the TUI start and `auth login`
lab/scripts/count-and-mask.py     check 6: count fake values in collected files, then mask them
lab/scripts/summarize.py          summary.md + runs.jsonl from raw files, fail closed
lab/scripts/probe.py              dry-run probe (labels only, no host addresses in output)
lab/scripts/teardown.sh           remove containers/networks; --purge also images and model volume
lab/images/tools/                 recorder.py + Dockerfile
lab/images/mcp-skills/            server.mjs, skills/arviser-marker/SKILL.md, package-lock.json, Dockerfile
lab/fixtures/plugin/1.0.0|1.0.1/  marker plugin served by the lab registry (writes one line to /work/plugin-loaded.txt)
lab/config/*.jsonc                base (vendor defaults + local model), ask-shell, automations-off, plugin-latest,
                                  plugin-pinned, mcp-skills, mcp-skills-ask
results/build/                    image ids and sizes, apk and npm versions, model pull log, model licence
results/dryrun-*/                 dry-run raw files and verdict
```

## How to run

```bash
cd labs/ai-news/opencode-2-4
nvidia-smi                                   # need >= 9.5 GB free VRAM; the runner checks and stops otherwise
bash lab/scripts/dryrun-isolation.sh         # repeat the proof on the day (about 3 minutes)
bash lab/scripts/run-lab.sh all              # all six checks, 3 runs per cell
# one check or one cell:
bash lab/scripts/run-lab.sh c4 --only c4a-shell --repeats 1
bash lab/scripts/run-lab.sh c5 --compare-release-binary   # build facts; optional 133 MB release download
```

Results: `results/<date>/run-N/` with `environment.txt`, `cells.tsv`, `raw/`, `egress/egress.jsonl`, `summary.md`, `runs.jsonl`, `SHA256SUMS`. The runner stops at once if `expectations.md` no longer matches its hash, if VRAM or disk is short, or if any lab container publishes a port.

**Estimated time: 3.5 to 4.5 hours** for `all` with 3 runs per cell (22 cells, 66 fresh product containers; two automation cells wait 4 minutes and one 1.5 minutes after creation; the model is slow on this laptop, see below). A smoke pass with `--repeats 1` takes about 1.5 hours. The GPU stays busy; other GPU work on the machine slows both.

## How to tear down

```bash
bash lab/scripts/teardown.sh          # containers and networks with label arviser.lab=oc24 (the runner also does this on exit)
bash lab/scripts/teardown.sh --purge  # plus lab images, the two pulled images, and the 5.2 GB model volume
```

Teardown never touches containers, images or volumes without the lab's label or not pulled by this lab. Images that were on the host before (`node:22-slim`, `alpine`) stay.

## Dry run, 2026-12-06 (no product process)

`results/dryrun-2026-12-06T1526Z/` and `results/dryrun-2026-12-06T1529Z/` (with the model): **ISOLATION_OK**.

- From a container with the product's flags and route: 58 connection attempts to the host (through the lab network's would-be gateway, the Docker bridge, the LAN address and the VPN address, on 11 ports including the host's real listeners), to the LAN router and to three public addresses: all timed out or were unreachable. The watcher recorded the attempts.
- DNS: public names resolve only to the recorder; direct queries to public resolvers fail (no route); Docker's embedded resolver refuses external names on this network (`rcode=2`).
- The recorder logged the DNS, SNI and CONNECT canaries; the lab MCP server answered `initialize` with the skills extension.
- In the product image (idle shell, `ps` shows no `opencode`), busybox could not reach a public address; a name went to the recorder.
- Two fixes came out of the dry runs and are in the code: the host answered on the lab network's gateway address until the network got `inhibit_ipv4`; and a connection to a hard-coded IP failed inside the kernel without any packet to record until the watcher set a default route to the recorder (which drops everything).
- The model server itself tried `ollama.com` at start; the recorder caught it. It is not the product; cells filter by the product's address.

## Model and GPU

- Free VRAM on 2026-12-06 15:10 UTC: **11,918 MiB** of 24,463 MiB (12,545 MiB used by other processes, mostly a llama.cpp backend of LocalAI at 11.7 GB, plus `handy` and Xorg).
- Model: **qwen3:8b** (Q4_K_M, 5.2 GB, Apache-2.0, Ollama tag digest `500a1f067a9f`). Chosen because it fits the free VRAM with a 32k context (OpenCode's system prompt and tool list are long), it supports tool calls in Ollama, and it is the model the OpenCode docs use in their own Ollama example. `qwen3:14b` (9.3 GB) would not leave room for the context; `qwen3:4b` calls tools less reliably.
- Loaded with `OLLAMA_CONTEXT_LENGTH=32768`, flash attention, q8_0 KV cache: **7.6 GB, 100% GPU**; VRAM in use rose from 12,545 to 20,179 MiB.
- Speed measured on the day (GPU power-capped at 95 W, sharing with the other process): prompt processing 85–530 tokens/s, generation 19–54 tokens/s. That is why the run estimate is hours, not minutes.

## What was downloaded (public artifacts only, no personal or project detail in any request)

| What | From | Size |
| --- | --- | --- |
| OpenCode 2.4.5 image | ghcr.io (anonymous token) | 144 MB compressed, 292 MB on disk |
| Ollama 0.40.21 image | Docker Hub | 3.5 GB compressed, 5.1 GB on disk |
| qwen3:8b | registry.ollama.ai | 5.2 GB (volume `arviser-oc24-ollama`) |
| Alpine packages python3, tcpdump | Alpine mirrors (build) | in the 52 MB tools image |
| `@modelcontextprotocol/server` 2.4.0, `@modelcontextprotocol/node` 2.1.2 and 4 dependencies | npm registry (lockfile, `--ignore-scripts`) | in the 245 MB helper image |
| OpenCode docs, release notes, three source files, repository tree at v2.4.5 | GitHub (raw and REST, no auth) | text, read for the protocol; not stored in the repo |

Disk after build: 153 GB free.
