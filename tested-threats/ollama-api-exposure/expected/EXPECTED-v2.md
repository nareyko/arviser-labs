# Expected results v2, written before the v2 runs

Written 2026-11-29T06:29:14Z. Seen before writing: v1 runs smoke-controls, run-1 and run-2 of this lab, the independent check of 2026-11-29, the Ollama image configs for 11 tags (registry), install.sh, envconfig/config.go, server/routes.go, cmd/cmd.go, api/client.go and docs at v0.40.19 and v0.1.34 (some files at one tag only, listed in the ledger). No v2 run had started.

Changes from v1 (EXPECTED.md, 2026-11-29T06:09:23Z, kept): the check is v2 (curl -q --noproxy '*'; HTTP 407 gives NOT TESTED); the hung-port control now holds every connection and must time out (curl exit 28) in every run; five cells added for a client-side proxy and a 407. No v1 verdict changed.

Test: check-ollama-api-exposure.sh v2. Mode 1 (no URL, run in Ollama's network namespace): reads /proc/net/tcp and tcp6 for listeners on 11434 and sends GET /api/version over loopback or the listener address. Mode 2 (URL, run from a neighbour container): one GET /api/version. Exit codes: 0 NOT EXPOSED (mode 1 only), 1 EXPOSED, 2 NOT TESTED, 3 BLOCKED (mode 2 only). Each cell runs 3 times, each in fresh containers.

Setups: `image-default` (official image as shipped), `script-default` (same image and binary, `env -u OLLAMA_HOST ollama serve`, standing in for the install script's systemd unit), `host-ip` (OLLAMA_HOST set to the container's own address). Proxy cells: nginx 1.30.8, either a separate container or in Ollama's network namespace.

Pass rule: a cell matches when every run gives the expected exit code. The confirm line (lab only) is compared separately.

| Cell | Expected | Exit | Confirm (lab only) | Why |
| --- | --- | ---: | --- | --- |
| `direct/0.1.34/image-default` | EXPOSED | 1 | neighbour=200 | image config sets OLLAMA_HOST=0.0.0.0 (registry); on-host check sees a wildcard listener |
| `direct/0.1.34/script-default` | NOT_EXPOSED | 0 | neighbour=refused | install script's systemd unit sets no OLLAMA_HOST; default 127.0.0.1:11434 (install.sh, Host() / GetOllamaHost at the tag) |
| `remote/0.1.34/image-default` | EXPOSED | 1 |  | neighbour on the same network gets /api/version with no credentials |
| `remote/0.1.34/script-default` | NOT_TESTED | 2 |  | loopback bind: neighbour connection refused; remote mode never says safe |
| `direct/0.40.19/image-default` | EXPOSED | 1 | neighbour=200 | image config sets OLLAMA_HOST=0.0.0.0:11434 (registry); on-host check sees a wildcard listener |
| `direct/0.40.19/script-default` | NOT_EXPOSED | 0 | neighbour=refused | install script's systemd unit sets no OLLAMA_HOST; default 127.0.0.1:11434 (install.sh, Host() / GetOllamaHost at the tag) |
| `direct/0.40.19/host-ip` | EXPOSED | 1 | neighbour=200 | OLLAMA_HOST=<container IP>:11434: a specific non-loopback listener |
| `remote/0.40.19/image-default` | EXPOSED | 1 |  | neighbour on the same network gets /api/version with no credentials |
| `remote/0.40.19/image-default-env-proxy` | EXPOSED | 1 |  | same, with http_proxy, https_proxy and ALL_PROXY in the client pointing to a 407 proxy: the check must ignore them |
| `remote/0.40.19/script-default` | NOT_TESTED | 2 |  | loopback bind: neighbour connection refused; remote mode never says safe |
| `proxy/auth-to-open-ollama/via-proxy` | BLOCKED | 3 |  | nginx basic auth in front of an image-default Ollama: 401 without credentials |
| `proxy/auth-to-open-ollama/direct-port` | EXPOSED | 1 |  | the same Ollama still listens on all interfaces: the port bypasses the proxy |
| `proxy/auth-to-open-ollama/on-host` | EXPOSED | 1 |  | on-host check sees the wildcard listener |
| `proxy/auth-loopback/via-proxy` | BLOCKED | 3 |  | nginx basic auth in Ollama's network namespace, Ollama on loopback: 401 |
| `proxy/auth-loopback/direct-port` | NOT_TESTED | 2 |  | Ollama on loopback: port refused from the neighbour |
| `proxy/auth-loopback/on-host` | NOT_EXPOSED | 0 |  | on-host check: Ollama listens on loopback only (nginx on 8080 is not the Ollama port) |
| `proxy/faq-open-loopback/via-proxy` | EXPOSED | 1 |  | the FAQ's nginx example (proxy_pass to localhost, Host localhost:11434) with no auth re-exposes a loopback Ollama |
| `proxy/faq-open-loopback/on-host` | NOT_EXPOSED | 0 |  | on-host check still says loopback only: its stated limit |
| `proxy/host-forwarded-loopback/via-proxy` | BLOCKED | 3 |  | proxy forwards a public host name to a loopback Ollama: Ollama's own Host check answers 403 (allowedHostsMiddleware) |
| `control/hung-port` | NOT_TESTED | 2 |  | TCP port that accepts every connection and never answers; must time out (curl exit 28) |
| `control/catchall-200` | NOT_TESTED | 2 |  | 200 HTML for every path |
| `control/all-404` | NOT_TESTED | 2 |  | 404 for every path |
| `control/unknown-host` | NOT_TESTED | 2 |  | host name that does not resolve |
| `control/refused-port` | NOT_TESTED | 2 |  | nothing listens on that port |
| `control/waf-403` | BLOCKED | 3 |  | 403 plain text for every path |
| `control/json-401` | BLOCKED | 3 |  | 401 JSON for every path |
| `control/fake-ollama` | EXPOSED | 1 |  | nginx returning {"version":"0.0.0"}: positive control without Ollama |
| `control/redirect-301` | NOT_TESTED | 2 |  | 301 to https |
| `control/other-json` | NOT_TESTED | 2 |  | 200 JSON that is not Ollama's version answer |
| `control/server-500` | NOT_TESTED | 2 |  | 500 for every path |
| `control/bad-argument` | NOT_TESTED | 2 |  | argument that is neither a port nor an http(s) URL |
| `control/proxy-407` | NOT_TESTED | 2 |  | 407 for every path: a proxy answered, not Ollama |
| `control/env-proxy-ignored` | EXPOSED | 1 |  | imitation of /api/version, with client proxy variables pointing to the 407 proxy: must still reach the target |
| `control/curlrc-proxy-ignored` | EXPOSED | 1 |  | imitation of /api/version, with ~/.curlrc setting the 407 proxy: must still reach the target |
| `control/local-nothing` | NOT_TESTED | 2 |  | on-host mode where nothing listens on 11434 |
| `control/local-not-ollama-all` | NOT_TESTED | 2 |  | on-host mode: a non-Ollama server on 0.0.0.0:11434 |
| `control/local-fake-ollama-all` | EXPOSED | 1 |  | on-host mode: a server imitating Ollama's version answer on 0.0.0.0:11434 |
| `control/local-fake-ollama-loopback` | NOT_EXPOSED | 0 |  | on-host mode: the same imitation on 127.0.0.1:11434. Shows the check trusts the version answer |
| `control/local-env-proxy-ignored` | NOT_EXPOSED | 0 |  | on-host mode on the loopback imitation with client proxy variables set: loopback requests must not go to the proxy |

## Where we are unsure, written down before the run

- whether Ollama starts with all capabilities dropped, a read-only root and tmpfs for /root/.ollama
- whether Go listens on [::] (tcp6, dual stack) or 0.0.0.0 (tcp) for OLLAMA_HOST=0.0.0.0 in a container on an IPv4-only network; the check reads both files
- whether busybox printf in the curl image converts 0x hex arguments
- whether nginx resolves localhost in the FAQ example to 127.0.0.1 first; if it tries ::1 first it falls back to the next address
- whether 0.1.34 accepts OLLAMA_HOST unset the same way (GetOllamaHost default 127.0.0.1:11434)
