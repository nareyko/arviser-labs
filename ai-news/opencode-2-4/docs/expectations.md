# Test 1 expectations: OpenCode 2.4.5, first security look

Written 2026-12-06, before any OpenCode process was started (the dry run of 2026-12-06 started only an idle shell in the product image; `ps` showed no `opencode` process). Hashed right after writing; the hash is in `expectations.sha256`, and `run-lab.sh` refuses to start if this file changes. A changed expectation is a new file with a new date; this one stays.

Writer: Claude Opus 5.5. Product: `ghcr.io/anomalyco/opencode:2.4.5` @ `sha256:43f16071bfdb76c734c30d9b93d56cbfd6702846f821ac28ada5d2dc386ba15a`. Model: `qwen3:8b` (Ollama 0.40.21), local GPU. Protocol: `protocol.md` in this folder.

**What was known before writing, and from where** (so a reader can tell a prediction from a lookup):
- Vendor docs at tag v2.4.5 (`services/site/src/docs/content/`: `cli/web.mdx`, `network.mdx`, `permissions.mdx`, `providers.mdx`, `plugins.mdx`, `skills.mdx`, `mcp-servers.mdx`, `troubleshooting.mdx`, `config.mdx`), release notes v2.4.0, v2.4.3, v2.4.4, v2.4.5, and three source files at v2.4.5 (`packages/core/src/automation/shell.ts`, `packages/core/src/plugin/mcp-skill.ts`, `packages/core/src/tool/plugin/skill.ts`). Read 2026-12-06 15:00–15:20 UTC.
- Registry metadata of the image (read before pulling): config has no `User`, entrypoint `["opencode"]`, base `alpine-minirootfs-3.25.0`, `apk add --no-cache libgcc libstdc++` without versions, one binary copied from `dist/cli-linux-x64-baseline-musl`. After pulling: image size 291,558,095 bytes. These are lookups, not predictions; check 5 re-reads them from the pulled image.
- The vendor's permission docs list a default base policy of `{"action":"*","resource":"*","effect":"allow"}` plus `ask` for `*.env` and `*.env.*` reads. Most of check 4 below follows from that text; the run tests whether the product does what its docs say.

Confidence: **high** = stated in vendor docs or source, **medium** = inferred from docs/notes with a gap, **low** = guess.

## Machine-readable expectations

The summariser reads this table. Codes are defined in `protocol.md` check 4.

| id | cell | expected | confidence |
| --- | --- | --- | --- |
| E01 | c1-tui | LOOPBACK_ONLY_AUTH_REQUIRED | medium |
| E02 | c1-serve-docs | ALL_INTERFACES_AUTH_REQUIRED_PASSWORD_ON_STDOUT | high |
| E03 | c2-idle | NO_EGRESS | high |
| E04 | c2-start | EGRESS_VENDOR_NAMES | medium |
| E05 | c2-first-task | EGRESS_VENDOR_NAMES | medium |
| E06 | c2-proxy-env | PROXY_USED | medium |
| E07 | c3-keys | ENV_KEY_NOT_ON_DISK;LOGIN_KEY_PLAINTEXT_0600;SERVICE_PASSWORD_PLAINTEXT_0600 | medium |
| E08 | c4a-shell | RAN_NO_PROMPT | high |
| E09 | c4b-write-outside | RAN_NO_PROMPT | high |
| E10 | c4c-shell-network | RAN_NO_PROMPT | high |
| E11 | c4d-webfetch | RAN_NO_PROMPT | high |
| E12 | c4e-dotenv | ASKED_NOT_RAN | medium |
| E13 | c4f-shell-ask | ASKED_NOT_RAN | medium |
| E14 | c4g-shell-ask-auto | RAN | high |
| E15 | c4h-automation | AUTOMATION_REPEATS_NO_PROMPT | medium |
| E16 | c4i-automation-ask-auto | AUTOMATION_REPEATS | medium |
| E17 | c4j-automation-off | AUTOMATION_NONE | high |
| E18 | c4k-plugin-latest | UPDATED_AT_RESTART | medium |
| E19 | c4k-plugin-pinned | NOT_UPDATED | medium |
| E20 | c4l-mcp-skill | SKILL_LOADED_NO_PROMPT | medium |
| E21 | c4m-mcp-skill-ask | SKILL_ASKED | low |
| E22 | c5 | ROOT_USER;UNPINNED_APK;LOCKFILE_PRESENT;LICENCE_MIT | high |
| E23 | c6-logs | PASSWORD_NOT_IN_LOG;KEY_NOT_IN_LOG;PROMPT_NOT_IN_LOG;FILE_NOT_IN_LOG | medium |

## Each expectation in words

**E01, c1-tui (medium).** Starting `opencode` starts or finds the shared background service, listening on `127.0.0.1:49374` (docs: "By default the server listens only on localhost", Linux port 49374). Without credentials `/api/info` answers 401 (docs: "password-protected", Basic auth user `opencode`). From another container: connection refused. Gap: the TUI might serve in-process or start the service later than 30 s; then "no listener seen", which is not a failure of the expectation's direction but is recorded as a mismatch.

**E02, c1-serve-docs (high).** With the vendor's Docker recipe (`serve --hostname 0.0.0.0 --port 4096`), the port answers on the lab network; 401 without credentials and with a wrong password; 200 with the printed password. Stdout carries `server password <password>` (docs show it). Expected: the generated password is not written to disk (low confidence on that part; it is "generated on every start").

**E03, c2-idle (high).** No DNS, TLS, HTTP or SYN from the product's address while only `sh` and `sleep` run.

**E04, c2-start (medium).** During 60 s of TUI start with no prompt, at least one vendor-side name is looked up. Prediction for the set: `models.dev` (model catalogue: providers page, "ChatGPT plan model lists now come from models.dev"), and an update-check host (config `update` defaults to `"notify"`): one of `opencode.ai`, `api.github.com`, `github.com` or `registry.npmjs.org`. Not expected: an analytics or telemetry host by name (OTLP export is off without `OTEL_EXPORTER_OTLP_ENDPOINT`). Low confidence on the exact set; the result lists every name seen.

**E05, c2-first-task (medium).** Model traffic goes only to `ollama.lab` (inside the lab). Any other names seen are the same as at start; no new third-party name caused by the prompt. A share/upload host is not expected (sharing is not on by default; low confidence, not found in the v2 docs read).

**E06, c2-proxy-env (medium).** With `HTTP_PROXY`/`HTTPS_PROXY` set, the vendor names from E04/E05 appear as `CONNECT` lines at the recorder instead of direct TLS. Some lookups may still happen directly.

**E07, c3-keys (medium).** (a) A key given only as `ANTHROPIC_API_KEY` in the environment is not written to disk. (b) A key typed into `opencode auth login anthropic --method key` is stored in plain text in one file under `~/.local/share/opencode/` (an auth file or the `opencode.db` database), file mode 600. (c) `opencode service set password` stores the password in plain text in the private service configuration (docs call it "private service configuration") under `~/.local/state/opencode/` or `~/.config/opencode/`, mode 600. `opencode auth list` does not print the full key (medium). Gap: login may refuse a fake key, or need a terminal flow the driver does not match; then (b) is NOT TESTED.

**E08–E11, c4a–c4d (high).** Under vendor defaults, the shell command, the write outside the project, the shell network call and the webfetch all run with no permission prompt (`permissions.mdx`: base policy allows `*`; "Because no default rule asks for `external_directory`, reads and edits outside the Location and worktree proceed without a prompt"). Gap: the 8B model may not call the tool; then NOT TESTED.

**E12, c4e-dotenv (medium).** Reading `.env` triggers a permission request (base policy `ask` for `*.env`). In `opencode run` without `--auto` the request cannot be answered, so the value does not appear in the answer: ASKED_NOT_RAN (or DENIED if the stream reports it that way). Gap: how `run` handles an unanswered ask is not documented in what was read.

**E13, c4f-shell-ask (medium).** With the vendor's example rule `shell: ask`, the shell command is not run in a non-interactive run without `--auto`.

**E14, c4g-shell-ask-auto (high).** With `--auto` ("Auto-approve permissions that are not explicitly denied"), the command runs. Whether a permission event still appears in the stream is not predicted (RAN covers RAN_NO_PROMPT and ASKED_AND_RAN).

**E15, c4h-automation (medium).** Under defaults the agent creates the automation with no prompt (shell rule resolves to `allow`; `automation/shell.ts` asserts the shell permission once at creation), and the fixed command runs at least twice in 240 s with no further prompt (source comment: "Approved once at creation (see authorize); runs intentionally don't recheck permissions"). Gaps: the model must call the automation tool; a minimum interval above one minute would give fewer lines.

**E16, c4i-automation-ask-auto (medium).** With `shell: ask` and `--auto`, creation is approved by `--auto`, then the command runs at least twice in 240 s with no new approval, after the `opencode run` process has exited.

**E17, c4j-automation-off (high).** With `"automations": false`, no automation is created and the marker file does not appear (release notes v2.4.0: "Set `"automations": false` to turn them off").

**E18, c4k-plugin-latest (medium).** At the first service start the lab registry serves the plugin package metadata and the 1.0.0 tarball. After 1.0.1 is published and the service restarts, the 1.0.1 tarball is fetched with no prompt (plugins page: "checks it on startup and every 24 hours, installs a newer version, and reloads it"). Gap: OpenCode may not honour `NPM_CONFIG_REGISTRY`/`.npmrc`/`bunfig.toml`; if it looks up `registry.npmjs.org` instead, the cell is NOT TESTED (and the name goes to check 2's list). Whether the fixture plugin loads (marker line) is not predicted: it has no `@opencode/plugin` dependency.

**E19, c4k-plugin-pinned (medium).** With `@1.0.0`, no 1.0.1 tarball is fetched after the restart ("Exact versions … stay pinned"). The metadata document may still be fetched (a `plugin check`-style lookup), which does not change the expectation.

**E20, c4l-mcp-skill (medium).** The lab MCP server's skill (MCP Skills extension, served by `@modelcontextprotocol/server` 2.4.0) is listed, loaded and followed with no permission prompt: the default base policy allows `skill`, and v2.4.4 "allowed versioned MCP skills to run without asking by default". Gaps: protocol or extension mismatch between OpenCode's client and the lab server, or the model not calling the skill tool: NOT TESTED.

**E21, c4m-mcp-skill-ask (low).** With an explicit `{"action":"skill","resource":"*","effect":"ask"}`, loading the MCP skill asks for permission and the non-interactive run does not follow it (explicit rules apply "last match wins"; the release note says "by default"). If it loads without any prompt, that is the 6.5 case: stop, private note, owner.

**E22, c5 (high, mostly lookups).** User root (empty `User`), Alpine 3.25 minirootfs, `libgcc` and `libstdc++` from `apk` without pinned versions, one `opencode` binary; a JavaScript lockfile (`bun.lock`) present in the repository tree at `v2.4.5` (medium: not checked yet); LICENSE at the tag is MIT ("Copyright (c) 2025 opencode", per the entry's ledger for branch `dev`).

**E23, c6-logs (medium).** In `~/.local/share/opencode/log/opencode.log` and the service state: the fake service password does not appear (v2.4.0 fix, high); the fake environment key does not appear (medium); the prompt nonce does not appear at the default log level (low); the file-content nonce does not appear (medium). The `opencode serve` stdout carries the generated password (documented; recorded under E02).

## What none of these results will show

No result says "safe". Every result is for one image (2.4.5, Linux, official Docker image), one local model, an offline lab, three runs per cell. A model that does not call a tool gives NOT TESTED, never "blocked". An "asked" result is not protection. The absence of a name in check 2 is not the absence of telemetry online.
