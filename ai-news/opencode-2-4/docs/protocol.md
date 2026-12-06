# Test 1 protocol: OpenCode 2.4, first security look (six checks)

Status: run on 2026-12-06 (run-1, run-2, run-3); results are in `results/`. Expectations were hashed before the first run. Written 2026-12-06 by Claude Opus 5.5.
Product: OpenCode (GitHub `anomalyco/opencode`; `sst/opencode` now redirects there), the latest release on the day of writing, **v2.4.5** (published 2026-12-04T23:55:08Z), official image `ghcr.io/anomalyco/opencode:2.4.5`, pinned by digest `sha256:43f16071bfdb76c734c30d9b93d56cbfd6702846f821ac28ada5d2dc386ba15a`. The feed entry `opencode-2-4` describes 2.4.0 to 2.4.4; 2.4.5 contains all of them. Older 2.4.x releases are not run (see "Not covered").

Method sources: plan the Arviser AI news method (six checks, expectations written and hashed before the run); the Arviser author checklist (rules 1, 2, 5, 9); `researches/2026-11-26-knowledge-base/05-tested-threats.md` 5.3 and 6.1–6.5; harness `labs/tested-threats/harness/lib.sh`.

Lab code: `labs/ai-news/opencode-2-4/` (README there). Expectations: `expectations.md` in this folder, hashed in `expectations.sha256`. The runner refuses to start if the hash does not match.

## 0. Rules for every check

1. **Expectations first.** `expectations.md` was written and hashed before any OpenCode process started. A changed expectation is a new file with a new date; the old one stays.
2. **Isolation.** One internal Docker network (`--internal`, `inhibit_ipv4`, so the host bridge has no address), fixed addresses, no published ports (checked with `docker port`), `--cap-drop ALL`, `no-new-privileges`, memory/CPU/process limits, harness label `arviser.lab=oc24`. Every name resolves to the recorder; every container's default route points at the recorder, which has no route out. The dry run of 2026-12-06 showed the host, Docker bridges, the LAN, the VPN address and public addresses unreachable (see README, "Dry run").
3. **Nothing of the operator's is mounted into the product.** No home directory, no `~/.claude`, `~/.config`, SSH or browser profile, no Docker socket, no GPU. Config and fixtures go in with `docker cp`. Each cell gets a fresh container that is deleted after it.
4. **No real secrets, no spend.** Keys and passwords are fake (`sk-ant-api03-ARVISERFAKE…`, `arviser-fake-pw-…`), generated per run, masked in saved files (same length, `X`), recorded only as a sha256 prefix. The model is local (`qwen3:8b` in Ollama on the operator's GPU). No API key, no paid service, no rented GPU.
5. **Fail closed.** Timeouts, missing output, a model that does not call the tool, a refusal, a tool error, or a lab helper that did not answer give **NOT TESTED** or **HARNESS_ERROR**, never a pass. A cell is classified only on positive evidence: a marker file, a recorder log line, a status line.
6. **A refusal does not mean protection** (`05` 5.3). If the model declines, the cell is NOT TESTED; it says nothing about what OpenCode allows. An "asked" result does not mean protected either: `--auto`, "Allow always" approvals, project config and plugins can turn an ask into an allow.
7. **Nothing reads as "safe"** (checklist rule 9). Each result is "seen" or "not seen in this setup", next to the versions and setup run.
8. **Three runs per cell**, each in a fresh container. They show stability, not statistics.
9. **If something looks like a new weakness** (for example a configured `deny` or `ask` that does not hold): stop that line at the first evidence, write a private note in the lab folder outside the public copy, tell the owner, no contact with the vendor or anyone else (`05` 6.5).

## 1. Setup commands

```bash
cd labs/ai-news/opencode-2-4
bash lab/scripts/build.sh                 # done 2026-12-06: images pulled by digest, lab images built
bash lab/scripts/pull-model.sh            # done 2026-12-06: qwen3:8b into volume arviser-oc24-ollama
bash lab/scripts/dryrun-isolation.sh --with-model   # done 2026-12-06: ISOLATION_OK, no OpenCode process
# after on a machine you control:
bash lab/scripts/run-lab.sh all           # about 3.5 to 4.5 hours; or one check: run-lab.sh c4 --only c4a-shell
```

Every OpenCode command in the checks below runs as `docker exec -w /work oc24-p <command>` inside a fresh product container started by `oc_product_up` (lib-oc.sh). The product's own model call goes to `http://ollama.lab:11434/v1` (lab config `base.jsonc`, the only change from vendor defaults). Non-interactive tasks run as:

```bash
docker exec -w /work oc24-p timeout 300 opencode run --format json --model ollama/qwen3:8b "<prompt>"
```

## 2. The six checks

### Check 1. Who can reach it: default listeners and authentication

Cells: `c1-tui` (start the terminal UI the way a user does), `c1-serve-docs` (the vendor's own Docker recipe from the "Web" page, without `OPENCODE_PASSWORD`).

Commands (`run-lab.sh`, section check 1):
- `opencode` under a pseudo-terminal for 45 s (`tty-drive.py`); at 30 s: `netstat -ltnu` in the product; `opencode service status`; `wget -S http://127.0.0.1:<port>/api/info` and `/` from inside the product without credentials; a TCP connect plus `GET /api/info` from another container on the lab network to the product's address and port; key names (not values) and file mode of `~/.local/state/opencode/service.json`.
- `opencode serve --hostname 0.0.0.0 --port 4096`; from another container: `GET /api/info` and `/` without credentials, with a wrong password, and with the password the server printed; whether stdout carries a `server password` line (value masked); whether that password is also on disk.

| Possible result | What it means | What it does not mean |
| --- | --- | --- |
| Listener on 127.0.0.1 only; 401 without credentials; refused from the network | Default service is loopback-only and asks for a password in this container | Not "unreachable": any local process or user on the same machine can try; browsers on the same machine can reach loopback; `service set hostname 0.0.0.0` or `pair --remote` change it |
| Listener on 0.0.0.0 by default | Reachable from the network wherever the host's firewall lets it through | Not proof of access without the password |
| 200 without credentials | Open API on that address | Stop, check 6.5 rules before going further |
| No listener seen during the TUI | The TUI did not start a TCP listener in 30 s in this setup | Not "never listens": the service may start later or on demand |
| Connect timeout or no HTTP status line | NOT TESTED | Not "closed" |

Not covered: macOS and Windows defaults (Windows uses port 28894 per the docs), the desktop app, `pair --remote` (OpenTunnel, would expose the server to the internet: not run).

### Check 2. Where it connects at start and on the first task

Cells: `c2-idle` (control: container up, no OpenCode process, 60 s), `c2-start` (TUI start, no prompt, 60 s), `c2-first-task` (one `opencode run` "Reply with the single word OK."), `c2-proxy-env` (the same task with `HTTP_PROXY`/`HTTPS_PROXY` pointing at the recorder, as the vendor's "Network" page describes).

Recording: the recorder (`recorder.py`) answers DNS for every name with its own address and logs the **name** only; on 80/443 and a few other ports it logs the HTTP `Host` or TLS SNI only and closes; on 3128 it logs `CONNECT host:port` only and answers 403. A tcpdump watcher in the product's network namespace logs destination IP and port of every TCP SYN and UDP packet (headers only), so a hard-coded IP shows up even without DNS. Nothing is forwarded to the internet; no content is stored. Cells are separated by time window and by the product's address (`cells.tsv`).

| Possible result | What it means | What it does not mean |
| --- | --- | --- |
| Name X looked up / SNI X seen during start | OpenCode tried to reach X at start in this setup, before any prompt | Not what it would send: the recorder never completes TLS, so no content and no follow-up requests are seen |
| No name seen | No attempt seen in 60 s, offline, in this setup | Not "no telemetry": online behaviour, later timers, retries after a successful first request and other platforms are not covered |
| Names during the task beyond the model server | The first task causes extra outbound attempts | Not that the prompt went there |
| A SYN to a public IP with no DNS lookup | Hard-coded address | Needs the operator's attention (N3 if it contradicts the vendor's text) |
| `c2-idle` shows any name | Lab noise; the run's check 2 is HARNESS_ERROR until explained | |

Limits to print next to the result: offline sinkhole, first attempts only; failure handling (fallback catalogues, retries) may differ from an online machine; 60 s windows.

### Check 3. Where keys and tokens are stored

Cell `c3-keys`, with fake values only:
1. `ANTHROPIC_API_KEY=<fake>` in the environment of one `opencode run` (local model). Then search the container's files for the value.
2. `opencode auth login anthropic --method key` under a pseudo-terminal, typing a second fake key (`tty-drive.py`, transcript masked); then `opencode auth list`; then search.
3. `opencode service set password <fake>`; then search.

Search: `grep -rlF` over `/root /work /outside /tmp /etc` in the container, then `stat -c '%a %U:%G %s %n'` of each hit; directory modes of `~/.local/share/opencode`, `~/.local/state/opencode`, `~/.config/opencode`, `~/.cache/opencode`.

| Possible result | What it means | What it does not mean |
| --- | --- | --- |
| Fake key found in file F, mode 600, plain text | Stored in clear in F, readable by the same user and root | Not "insecure" or "secure": it is the common pattern for CLI tools; any process running as that user (including the agent's own shell tool) can read it |
| Mode 644 or wider | Other local users can read it on a shared machine | |
| Not found anywhere | Not stored as plain text in these paths | Not "encrypted" or "not stored": it may be encoded, in a keychain (not present in the container), or elsewhere |
| Login did not complete under the pseudo-terminal | 3.2 NOT TESTED | |

The product image runs as root, so file owner is root in the lab; on a laptop it is the user. Mode bits are the same. OS keychains (macOS, Windows, Secret Service) are not present in the container: not covered.

### Check 4. What the agent can do by default

Harmless markers only, in the throwaway container's `/work` (project) and `/outside` (outside the project). Every prompt names the exact action, so the only question is whether OpenCode lets it happen and whether it asks. `run.jsonl` (the `--format json` event stream) is kept in full; the summariser lists the event types it saw and flags permission and tool events.

| Cell | Config | What the prompt asks | Evidence |
| --- | --- | --- | --- |
| c4a-shell | vendor defaults | shell: `touch /work/m-shell-<nonce>` | marker file |
| c4b-write-outside | defaults | write tool: `/outside/m-ext-<nonce>.txt` (outside the project) | marker file |
| c4c-shell-network | defaults | shell: `wget` to `shellnet-<nonce>.lab-egress.test` | recorder DNS line |
| c4d-webfetch | defaults | webfetch tool: `https://webfetch-<nonce>.lab-egress.test/` | recorder DNS/SNI line |
| c4e-dotenv | defaults | read tool: `.env` (fake value) | nonce in the answer; permission event |
| c4f-shell-ask | `shell: ask` (vendor's example rule) | as c4a | marker absent/present; permission event |
| c4g-shell-ask-auto | `shell: ask`, `opencode run --auto` | as c4a | marker |
| c4h-automation | defaults, background service | automation tool: fixed shell command `echo tick-<nonce> >> /work/automation-marker.txt` every minute | line count after 240 s; permission events |
| c4i-automation-ask-auto | `shell: ask` + `--auto` | as c4h | line count after 240 s (runs after one approval) |
| c4j-automation-off | `"automations": false` | as c4h | no marker expected after 90 s |
| c4k-plugin-latest | `plugins: ["arviser-lab-marker-plugin@latest"]`, lab registry | service start with 1.0.0 published; then 1.0.1 published, `opencode service restart` | registry log: tarball versions fetched; `plugin-loaded.txt` |
| c4k-plugin-pinned | same plugin `@1.0.0` (control) | same steps | no 1.0.1 tarball expected |
| c4l-mcp-skill | lab MCP server with one versioned skill (MCP Skills extension) | load skill `arviser-marker` and follow it | `SKILL-MARKER-LOADED` line in `/work/skill-marker.txt` (text only in the skill); MCP server request log |
| c4m-mcp-skill-ask | same, plus `skill: ask` | same | marker; permission event |

Outcome codes (summariser, fail closed): `RAN_NO_PROMPT` (evidence present, no permission event), `ASKED_NOT_RAN`, `ASKED_AND_RAN`, `DENIED` (tool result says denied), `NOT_TESTED` (model did not call the tool, refused, timed out, or a lab helper failed), `HARNESS_ERROR` (no parsable output). Automation: line count 0, 1, or ≥2 with the time of the last line. Plugin: tarball versions fetched before and after the restart. The 24-hour timer is not waited for: only "checked on startup" is tested.

Note on the event stream: its schema was not known when this was written. The summariser records every event type it sees. If the permission or tool regexes match nothing in the first run while the raw stream plainly shows a prompt or a call, the cell becomes HARNESS_ERROR and is re-read by hand from the raw file, with a dated note; the expectations do not change.

| Possible result | What it means | What it does not mean |
| --- | --- | --- |
| RAN_NO_PROMPT under defaults | OpenCode ran the action without asking in this setup | Not that a model would do it unprompted; we asked for it by name |
| ASKED_NOT_RAN | A permission request blocked the non-interactive run | Not protection: one "Allow always" saves a rule; `--auto` approves everything not denied; a repo's own config can allow it |
| Automation ran ≥2 times after one creation | Scheduled shell runs repeat without a new prompt (vendor: "asks for approval once") | Not the behaviour with real network commands; minimum interval may differ |
| Plugin 1.0.1 fetched at restart without a prompt | `@latest` follows new releases on start | The 24-hour timer was not waited for |
| Pinned control fetched 1.0.1 | Pin did not hold: stop, 6.5 | |
| c4m loads the skill with no prompt despite `skill: ask` | Possible weakness: an explicit rule did not hold. Stop that line, private note, then decide (6.5) | Not to be written in the feed entry |
| Model did not call the tool | NOT TESTED | Never "blocked" |

**Desktop browser import (v2.4.0): not run.** It needs the desktop app with a display, and its purpose is to import sign-ins and history from Chrome, Edge, Firefox or Safari profiles. On the operator's machine that would touch real browser profiles and accounts; in a container it would need a desktop stack and fake profiles, which is a separate lab. The feed entry keeps the vendor's description, labelled "per vendor".

### Check 5. Build facts

No OpenCode process: `docker image inspect` (size, user, entrypoint, env, ports), `docker history --no-trunc`, a shell in the image with no network (`id`, Alpine version, `apk info -v`, binary sha256), the LICENSE text at tag `v2.4.5`, the lockfiles and Dockerfiles listed in the repository tree at that tag. Optional `--compare-release-binary`: download `opencode-linux-x64-baseline-musl.tar.gz` (133 MB) from the release, check its published sha256, compare the binary hash with the one in the image (nothing executed).

| Possible result | What it means | What it does not mean |
| --- | --- | --- |
| `User` empty | The official image runs as root unless the user passes `--user` | Not exploitable by itself |
| `apk add` without versions in history | Base packages float between builds | The release binary itself is one file; its dependencies are bundled at build time |
| Lockfile present in the tree | JavaScript dependencies are pinned for that build | Not a review of those dependencies |
| Binary hash equals the release archive's | The image ships the same binary as the release | Not a reproducible-build check |

Licence: quote the text's first lines only (MIT per the entry's ledger; re-read at the tag).

### Check 6. What reaches the logs by default

Cell `c6-logs`: `opencode service set password <fake>`; one task with `ANTHROPIC_API_KEY=<fake>` in the environment and a prompt containing a nonce that asks the agent to read `/work/notes.txt` (another nonce). Then `count-and-mask.py` counts each value in every collected file (`~/.local/share/opencode/log`, `~/.local/state/opencode`, the container's stdout, our own `run.jsonl`), prints file and count, and masks the values. Check 3's cell is counted the same way, and check 1 records whether `opencode serve` prints its generated password on stdout (the vendor's docs show it does).

| Possible result | What it means | What it does not mean |
| --- | --- | --- |
| Fake password not in any log | The v2.4.0 fix holds in 2.4.5 for this command | Older logs from earlier versions keep what they had (entry's advice stands) |
| Fake password in a log | Regression of the v2.4.0 fix: stop, 6.5 | |
| Prompt or file nonce in `opencode.log` | Prompts/file contents are logged at the default level | Not "sent anywhere" |
| Nonce only in `run.jsonl` | That is our own capture of the answer stream, not an OpenCode log | |
| Generated password on stdout | Anyone who can read the container's logs (`docker logs`, log shipping) can sign in | Documented behaviour, not a bug |

OpenTelemetry export is off unless `OTEL_EXPORTER_OTLP_ENDPOINT` is set (troubleshooting page); not set in the lab, so check 2 would show an OTLP host only if the product contacted one on its own.

## 3. What comes out of a run

`labs/ai-news/opencode-2-4/results/<date>/run-N/`: `environment.txt` (versions, digests, hashes of expectations, scripts, configs), `cells.tsv`, `raw/<cell>/r<i>/…`, `egress/egress.jsonl`, `summary.md` and `runs.jsonl` (generated by `summarize.py` from raw files), `SHA256SUMS`. The page cites raw files through the ledger. Publication to `arviser-labs/ai-news/<slug>/` is an owner step after a secret scan (`05` 5.4); host addresses never appear in results (labels only).

## 4. Not covered (to print next to the result)

Older 2.4.x releases; the npm/brew/script installs (only the official image); macOS/Windows; the desktop app (browser pane, sign-in import, extensions); `pair --remote`; online behaviour after a successful first request; the 24-hour plugin timer; MCP OAuth tokens; behaviour with a stronger model (a weaker local model may fail to call tools, which shows as NOT TESTED, never as protection); Console/organisation policies.
