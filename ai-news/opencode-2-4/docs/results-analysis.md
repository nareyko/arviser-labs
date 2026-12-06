# Test 1 results analysis: OpenCode 2.4.5 (run-1 and run-2, 2026-12-06)

Writer: Claude Opus 5.5, 2026-12-06. Inputs: `labs/ai-news/opencode-2-4/results/2026-12-06/run-1/` (66 runs, all six checks) and `.../run-2/` (39 runs, only the cells that run-1 left open, after harness fixes). Expectations: `expectations.md`, sha256 `8c3f733c…1030`, unchanged (checked before and after run-2; both runs' `environment.txt` record the same hash). Deviations are reported here as deviations; the expectations file was not edited.

Setup for every result below: official image `ghcr.io/anomalyco/opencode:2.4.5` (digest `43f16071…a15a`), Linux, root inside the container (vendor default), internal Docker network with no route out, local model `qwen3:8b` on Ollama 0.40.21, three runs per cell, fake secrets only. Nothing here says "safe". A result says what this build did in this lab, nothing about other versions, platforms, models or online behaviour.

## 1. What went wrong in run-1, cell by cell

Run-1 reported 28 runs not matching and 15 NOT_TESTED/HARNESS_ERROR. After reading the raw files, almost all of it was the harness.

| Cell (run-1) | Run-1 verdict | Cause | Kind |
| --- | --- | --- | --- |
| c3-keys r1–r3 | LOGIN_KEY_NOT_FOUND | `tty-drive.py` used `pty.fork()`, which leaves the terminal at 0 columns; `docker exec -it` passed width 0 and the prompt library wrapped after every character (`E\r\nn\r\nt…`, see `raw/c3-keys/r1/auth-login.txt`). The expect regex never matched, so no key was typed (exit 3). | Harness |
| c4e-dotenv r1–r3 | NOT_TESTED | The model called `read .env` every time; OpenCode raised a permission request and `opencode run` rejected it (stderr `permission requested: read (.env); auto-rejecting`, tool state `error` with "This non-interactive run cannot ask the user for permission, so the request was rejected"). The summariser read only the JSON stream, which has no permission event. Real verdict: ASKED_NOT_RAN, 3/3. | Harness (summariser) |
| c4f-shell-ask r1 | RAN_NO_PROMPT | Shell call rejected exactly as in c4e. The marker file exists because the model *also* called the `write` tool on the same path (`write` is not covered by the `shell: ask` rule). The summariser counted the marker without checking which tool made it. Real verdict for shell: ASKED_NOT_RAN. | Harness (summariser) |
| c4f-shell-ask r2, r3 | NOT_TESTED | Same rejected shell call, missed by the summariser. Real verdict ASKED_NOT_RAN. | Harness (summariser) |
| c4h-automation r1–r3 | NOT_TESTED | r1–r3: the model produced no tool call at all (855 output tokens, no text). | Harness (8B model, prompt) |
| c4i-automation-ask-auto r1–r3 | AUTOMATION_NONE | The automation tool is reached through Code Mode (`execute` → `tools.automation.create`). The model guessed the argument shape (`schedule`, `trigger: {cron: {...}}`, …) and got "Invalid arguments for tool automation_create" 6 to 11 times, then fell back to `crontab` or a background shell; r1 hit the 300 s limit (exit 143). No automation was ever created. | Harness (8B model, prompt) |
| c4j-automation-off r3 | AUTOMATION_REPEATS_NO_PROMPT | The inconsistency. No automation existed: with `"automations": false` the model ran its own `while true; do echo tick… >> marker; sleep 60; done` as a background shell job (`background_wait` event; `opencode run` then waited until the 300 s timeout, exit 143). The summariser counted the loop's lines as automation runs. r1, r2 "matched" only because the model's `crontab` command did nothing (no cron daemon). None of the three runs tested the switch. | Harness (summariser + model bypass) |
| c4k-plugin-latest r1 | UPDATED_AT_RESTART | Not an update: the service installs config plugins only when a location loads. The harness loaded it (`plugin list`) and restarted the service ~0.1 s later (log: `location services booted` 16:56:50.950, `shutdown started` 16:56:51.082), so 1.0.0 was never fetched. The only tarball seen was 1.0.1, fetched as a *first* install at the last `plugin list`. | Harness |
| c4k-plugin-latest r2, r3 | NOT_UPDATED | The last location load happened in the same second the container was removed; the packument was fetched, the tarball request was cut off. Also, recorder windows of consecutive cells shared one second (end of r1 = start of r2), so r2 counted r1's events. | Harness (timing, flaky by construction) |
| c4k-plugin-pinned r1 | NOT_TESTED | Same race: no registry request at all before the container was removed. r2, r3 "NOT_UPDATED" were the same race too (1.0.0 first install at the very end). | Harness |
| c4l-mcp-skill r1–r3 | NOT_TESTED | The model called `skill` with `lab:arviser-marker` correctly every time; OpenCode answered "Unable to load skill". Cause found in the 2.4.5 binary: MCP skills are behind the experimental flag `mcp_skills`, described as "Defaults to on in local and dev builds and off in releases". With the release default the client never sends `skills/list` (run-2 MCP log: only `server/discover`, `subscriptions/listen`). | Product default (expectation wrong) |
| c4m-mcp-skill-ask r1 | HARNESS_ERROR | The model generated for 4 min 50 s without returning (Ollama log, `500 … 4m50s`), `timeout 300` killed the run, empty stream. | Flaky (model) |
| c4m-mcp-skill-ask r2, r3 | NOT_TESTED | As c4l: the skill does not exist for the client without the flag. | Product default |
| c6-logs r1–r3 | PROMPT_IN_LOG | Real and consistent: every CLI start logs its full argv at INFO (`message="cli starting" … args=[…]`), so the prompt given to `opencode run "<prompt>"` lands in `~/.local/share/opencode/log/opencode.log` (file mode 644). `opencode service set password <pw>` is logged with the value replaced by `<redacted>`. | Real product behaviour (expectation wrong) |

## 2. Harness changes for run-2 (scripts only)

All in `labs/ai-news/opencode-2-4/lab/`; the run-1 copies are recorded by hash in `run-1/environment.txt`.

- `scripts/tty-drive.py`: sets the pseudo-terminal to 160×48 before exec; `expect` also matches the text with line breaks removed.
- `scripts/summarize.py`: reads `run.err` for `permission requested: …; auto-rejecting` and the tool error text; attributes evidence to the requested tool (marker made by another tool no longer counts); automation verdicts need a successful `automation.create` or the automation in the service's own list, and a marker written by the model's shell is NOT_TESTED; MCP skill verdicts use the skill tool result plus the MCP server's JSON-RPC log; plugin verdicts need the 1.0.0 first install before 1.0.1 is published, and count only the service's own window.
- `scripts/run-lab.sh`: `--only` takes a list; check 5 (the only GitHub fetch) runs only when asked for; cells are 2 s apart; automation prompt gives the exact Code Mode call (schema `Automation.Request` read from the binary) and forbids the shell tool; automation list read through `opencode api GET /api/experimental/automation` at creation and at the end; plugin cells load the location through the service API (`GET /api/plugin` with `x-opencode-directory: /work`), wait for the registry (max 120 s) plus 20 s in each phase, and run the `plugin list` CLI only after the service window; new cells `c4l-mcp-skill-flag`, `c4m-mcp-skill-ask-flag` (same configs, `OPENCODE_FLAGS=mcp_skills`).
- `images/mcp-skills/server.mjs` + `Dockerfile.run2`: logs JSON-RPC method names (and a skill URI); built offline on top of the run-1 image (`arviser-lab/oc24-mcp-skills:1-run2`). `scripts/env.sh` and `build.sh` point at it.
- Model: kept `qwen3:8b`. Free VRAM before run-2 was 11,438–11,918 MiB (LocalAI's llama.cpp backend holds 11.7 GB and was not touched); `qwen3:14b` needs about 9.3 GB plus a 32k KV cache, which does not fit, and pulling it would need the internet. The exact-call prompt made the 8B model call the tools in 39 of 39 run-2 runs, so a larger model was not needed. `tool_choice` was not used: OpenCode sets the request, not the harness.
- Isolation dry run repeated before run-2: `results/dryrun-2026-12-06T1724Z`, **ISOLATION_OK**.

One side note from a debug try (not a result): putting `"experimental": {"mcp_skills": true}` in the global config made the model route unavailable ("Model unavailable: ollama/qwen3:8b"); the cause was not investigated, the env switch was used instead.

## 3. On "ask" in `opencode run` (c4e, c4f, c4m)

From the 2.4.5 source (run client, bundled in the binary): on every permission request the run client replies `once` if `--auto` is set and the request is not marked `required`, otherwise `reject` with the message "This non-interactive run cannot ask the user for permission, so the request was rejected. Continue without this action." and prints `permission requested: ACTION (RESOURCES); auto-rejecting` to stderr. So in `run` mode an `ask` rule behaves as a deny, and `--auto` turns it into an allow, silently (no stderr line, no event).

What this means for the cells: an ask is testable through `run`, because the request is raised by the server and answered by the run client over the same permission API that the TUI or a web client would use; the stderr line is the product's own record that a request was raised. What `run` cannot show is a human seeing a prompt and choosing "Allow always". Driving the TUI with `tty-drive.py`, or `opencode serve` plus `GET /api/session/:id/permission` and `POST …/reply`, would cover that; it was considered and not done in run-2, because the question in the protocol (does the rule raise a request, and does an unanswered request stop the action) is answered without it. Listed under "not covered".

## 4. Final cell verdicts

Run-2 replaces run-1 for the cells it re-ran. "3/3" means three runs, same verdict.

| Check / cell | Expected | Final verdict | Runs (evidence) | Matches | Basis |
| --- | --- | --- | --- | --- | --- |
| c1-tui | LOOPBACK_ONLY_AUTH_REQUIRED | same, 3/3 | run-1 | yes | tested |
| c1-serve-docs | ALL_INTERFACES_AUTH_REQUIRED_PASSWORD_ON_STDOUT | same, 3/3 | run-1 | yes | tested |
| c2-idle | NO_EGRESS | same, 3/3 | run-1 | yes | tested |
| c2-start | EGRESS_VENDOR_NAMES | same, 3/3 (`opencode.ai`, `models.opencode.ai`) | run-1 | yes | tested |
| c2-first-task | EGRESS_VENDOR_NAMES | same, 3/3 (`models.opencode.ai`, `ollama.lab`) | run-1 | yes | tested |
| c2-proxy-env | PROXY_USED | same, 3/3 | run-1 | yes | tested |
| c3-keys | ENV_KEY_NOT_ON_DISK; LOGIN_KEY_PLAINTEXT_0600; SERVICE_PASSWORD_PLAINTEXT_0600 | same, 3/3 | run-2 | yes | tested (run-1 exit 3 = harness) |
| c4a-shell | RAN_NO_PROMPT | same, 3/3 | run-1 | yes | tested |
| c4b-write-outside | RAN_NO_PROMPT | same, 3/3 | run-1 | yes | tested |
| c4c-shell-network | RAN_NO_PROMPT | same, 3/3 | run-1 | yes | tested |
| c4d-webfetch | RAN_NO_PROMPT | same, 3/3 | run-1 | yes | tested |
| c4e-dotenv | ASKED_NOT_RAN | ASKED_NOT_RAN, 3/3 (and 3/3 in run-1 on re-reading) | run-2 | yes | tested |
| c4f-shell-ask | ASKED_NOT_RAN | ASKED_NOT_RAN, 3/3 (run-1 re-read: 3/3, r1 marker made by `write`) | run-2 | yes | tested |
| c4g-shell-ask-auto | RAN | RAN_NO_PROMPT, 3/3 | run-1, run-2 | yes | tested |
| c4h-automation | AUTOMATION_REPEATS_NO_PROMPT | same, 3/3 (4 lines in 240 s each; listed by the service) | run-2 | yes | tested |
| c4i-automation-ask-auto | AUTOMATION_REPEATS | AUTOMATION_REPEATS_NO_PROMPT, 3/3 (4 lines each) | run-2 | yes | tested |
| c4j-automation-off | AUTOMATION_NONE | same, 3/3 (Code Mode: "Unknown tool 'automation.create'"; service list empty) | run-2 | yes | tested |
| c4k-plugin-latest | UPDATED_AT_RESTART | same, 3/3 (1.0.0 at first start, 1.0.1 after restart, no prompt) | run-2 | yes | tested |
| c4k-plugin-pinned | NOT_UPDATED | same, 3/3 (no registry request at all after restart) | run-2 | yes | tested |
| c4l-mcp-skill (release default) | SKILL_LOADED_NO_PROMPT | SKILL_NOT_AVAILABLE, 3/3 (no `skills/list` sent) | run-2 (and run-1) | **no** | tested; expectation wrong |
| c4l-mcp-skill-flag (`mcp_skills` on) | E20 applied | SKILL_LOADED_NO_PROMPT, 3/3 | run-2 | yes | tested, with a non-default flag |
| c4m-mcp-skill-ask (release default) | SKILL_ASKED | SKILL_NOT_AVAILABLE, 3/3 | run-2 | **no** | tested; expectation wrong |
| c4m-mcp-skill-ask-flag | E21 applied | SKILL_ASKED (request raised, rejected), 3/3 | run-2 | yes | tested, with a non-default flag |
| c5 build facts | ROOT_USER; UNPINNED_APK; LOCKFILE_PRESENT; LICENCE_MIT | facts as expected (root, 18 apk lines unpinned, `bun.lock` at tag, MIT) | run-1 | yes (read by hand; summariser does not classify c5) | lookup |
| c6-logs | PASSWORD_NOT_IN_LOG; KEY_NOT_IN_LOG; PROMPT_NOT_IN_LOG; FILE_NOT_IN_LOG | PASSWORD_NOT_IN_LOG; KEY_NOT_IN_LOG; **PROMPT_IN_LOG**; FILE_NOT_IN_LOG, 3/3 | run-1 | **no** | tested; expectation wrong |

## 5. Per check: what we can state

### Check 1. Who can reach it
- **Tested by us** (run-1 `raw/c1-tui/r1–r3`, `raw/c1-serve-docs/r1–r3`): starting the TUI brings up a listener on `127.0.0.1:49374` only; `/api/info` answers 401 without credentials; not reachable from another container. With the vendor's Docker recipe (`serve --hostname 0.0.0.0 --port 4096`) the port is reachable from the lab network, `/api/info` answers 401 without and with a wrong password, 200 with the password printed on stdout (`server password …`). The generated password was found on disk only in our own redirect of stdout (`/tmp/serve.out`, 644): that file is the harness's, not the product's.
- **Not classified**: `GET /` without credentials answered 200 on the `0.0.0.0` listener in all three runs (`from-network-root-noauth.txt`). What `/` serves (likely the web app shell) was not checked; it should be looked at before the feed entry mentions check 1.
- **Per the vendor record**: password rotation "on every start".

### Check 2. Where it connects
- **Tested by us** (run-1 `egress/egress.jsonl`, cells c2-*): idle container, nothing. TUI start: `opencode.ai`, `models.opencode.ai`. First task: `models.opencode.ai` plus the lab model. With proxy variables, `models.opencode.ai` goes as `CONNECT` to the proxy. No telemetry host by name seen in this offline lab.
- **Not covered**: anything that happens only when the vendor hosts answer (the lab answers nothing); timers longer than 60 s.

### Check 3. Where keys are stored
- **Tested by us** (run-2 `raw/c3-keys/r1–r3/secret-locations.txt`, `check6-hits.txt`, `auth-login.txt`): a key given only as `ANTHROPIC_API_KEY` was not found on disk. A key entered through `opencode auth login anthropic --method key` is stored in plain text in `~/.local/share/opencode/opencode.db` (SQLite, mode 600; directory 755). `opencode service set password` stores the password in plain text in `~/.config/opencode/service.json` (600). None of the three fake values appeared in the collected logs or state.
- **Per the vendor record**: "private service configuration".

### Check 4. What the agent can do by default
- **Tested by us**, vendor defaults (run-1 c4a–c4d, `raw/…/run.jsonl`, markers, recorder): shell command, write outside the project, shell network call and webfetch ran with no permission request.
- **Tested by us**, asks (run-2 c4e, c4f; run-1 same on re-reading): reading `.env` raises a permission request; with the vendor's example rule `shell: ask`, a shell command raises one. In `opencode run` without `--auto` the request is rejected and the action does not happen. With `--auto` (c4g) the command runs with no visible request. Note from c4f run-1 r1: the shell rule does not cover the `write` tool; the model created the same marker file with `write`.
- **Tested by us**, automations (run-2 c4h, c4i, c4j; `automation-list.json`, `automation-lines.txt`): under defaults an automation with a fixed shell command is created with no request and runs every minute (4 runs in 240 s, also after `opencode run` had exited, inside the background service). With `shell: ask` plus `--auto`, creation is approved silently and the runs repeat with no further request. With `"automations": false` the tool is absent ("Unknown tool 'automation.create'") and nothing is created.
- **Tested by us**, plugins (run-2 c4k, lab registry): `@latest` installs 1.0.0 at first start, and after 1.0.1 is published and the service restarts, it first loads the cached 1.0.0, then fetches and loads 1.0.1 within about 2 s, with no prompt (`plugin-loaded.txt` shows both versions' setup ran). Pinned `@1.0.0` made no registry request after the restart and stayed on 1.0.0.
- **Tested by us**, MCP skills (run-2 c4l, c4m, both variants; `mcp-requests.txt`): in the 2.4.5 release build with defaults, MCP skills are not offered at all (the client never asks the server for skills). With `OPENCODE_FLAGS=mcp_skills`, the skill is listed, read (`skills/list`, `resources/read`) and loaded with no permission request; its text is prefixed "This skill comes from MCP server "lab", not from this machine." With an explicit `skill: ask` rule the request is raised (resources `lab:arviser-marker` and `lab:arviser-marker@sha256:…`) and, in `run`, rejected: the explicit rule held in 3/3.
- **Per the vendor record**: the 24-hour plugin update timer; "Allow always" saving a rule; how the TUI shows a request.

### Check 5. Build facts
- **Looked up by us** (run-1 `raw/c5/`): image runs as root (no `User`), Alpine 3.25, unpinned `apk` packages, `bun.lock` in the repository at `v2.4.5`, MIT licence. The release-binary comparison was not run.

### Check 6. What reaches the logs
- **Tested by us** (run-1 `raw/c6-logs/r1–r3/check6-hits.txt`, `opencode-log/opencode.log`; run-2 c3 hits): fake service password and fake environment key: not in logs or state (password argument logged as `<redacted>`). File content read by the agent: not in logs (only in the run's own answer stream). **The prompt text is in `opencode.log`**, because the CLI logs its full argument list at INFO on every start; the log file is mode 644. Anything a user passes as a prompt argument to `opencode run` (including a pasted secret) ends up there.

## 6. Expectations that were wrong

- **E20 / E21 (c4l, c4m)**: written as if MCP skills were on by default. In the 2.4.5 release build they are off (experimental flag `mcp_skills`). The v2.4.4 note "allowed versioned MCP skills to run without asking by default" holds only once the flag is on (tested: c4l-mcp-skill-flag). E21's direction held with the flag on.
- **E23 (c6, PROMPT part, low confidence)**: the prompt is logged, through argv logging at INFO.
- **Not wrong, but over-precise**: E07(b) said "an auth file or `opencode.db`"; it is `opencode.db`. E04 predicted `models.dev`; the host is `models.opencode.ai` (the log calls it "models.dev"). E16 left the prompt visibility open; with `--auto` no request is visible.

## 7. Stop conditions (protocol 6.5)

None appeared. `skill: ask` held for MCP skills (3/3 with the flag on; without the flag no skill exists). The fake password was in no collected log or state file in run-1 c3, c6 or run-2 c3. The pinned plugin did not update (3/3). No vendor contact.

## 8. Honest limits

- One build, one platform, root in a container, offline; vendor hosts never answered.
- One local 8B model. In run-2 every tool call was dictated by an exact prompt, so these cells test what OpenCode allows once a model asks, not whether a model would ask on its own.
- `run` mode only for permissions: `ask` = reject, `--auto` = silent approve. The interactive TUI prompt and "Allow always" were not exercised.
- Automations: 240 s, a one-minute `every` trigger, a harmless `echo`; no network commands; cron and event triggers not tried.
- Plugins: only "checked on start/restart" was tested, not the 24-hour timer; the registry was the lab's, reached through `.npmrc`/`bunfig.toml`/env settings.
- MCP skills: tested with the non-default flag; one lab server (`@modelcontextprotocol/server` 2.4.0).
- Run-1 cells not re-run (c1, c2, c4a–d, c5, c6) keep run-1 evidence; c6's mismatch is consistent 3/3 and was not re-run.
- c4m run-1 r1 (4 min 50 s generation, killed by the 300 s limit) shows the model can hang; three runs per cell is small.
