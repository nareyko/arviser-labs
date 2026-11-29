# Expected results v3, written before run 4

Written 2026-11-29T06:45:13Z. Seen before writing: run 4. Seen before writing: v1 and v2 expectations, runs 1 to 3 of this lab, both independent-check rounds and the owner's checklist item 9. No v3 run had started.

Changes from v2 (kept): the check is v3 and has two answers only, exit 1 OPEN (Ollama answered at a non-loopback address or at the URL given) and exit 2 COULD NOT TELL. Every v2 exit 0 or 3 becomes exit 2, with the text it must contain. On-host mode now asks the host's own non-loopback addresses (from /proc/net/fib_trie) when the listener is a wildcard. The v2 cell that forwarded a fixed public host name is replaced by one that passes the client's own host name ($host).

Pass rule: a cell matches when every run gives the expected exit code and, where expect_contains is set, the raw file contains that text.

| Cell | Expected | Exit | Must contain | Why |
| --- | --- | ---: | --- | --- |
| `direct/0.1.34/image-default` | OPEN | 1 |  | image config sets OLLAMA_HOST=0.0.0.0 (registry); on-host check sees a wildcard listener; v3 asks the container's own non-loopback address from /proc/net/fib_trie and gets the answer there |
| `direct/0.1.34/script-default` | COULD_NOT_TELL | 2 | seen: Ollama answers on 127.0.0.1 | install script's systemd unit sets no OLLAMA_HOST; default 127.0.0.1:11434 (install.sh, Host() / GetOllamaHost at the tag) |
| `remote/0.1.34/image-default` | OPEN | 1 |  | neighbour on the same network gets /api/version with no credentials |
| `remote/0.1.34/script-default` | COULD_NOT_TELL | 2 | curl exit 7 | loopback bind: neighbour connection refused; remote mode never says safe |
| `direct/0.40.19/image-default` | OPEN | 1 |  | image config sets OLLAMA_HOST=0.0.0.0:11434 (registry); on-host check sees a wildcard listener; v3 asks the container's own non-loopback address from /proc/net/fib_trie and gets the answer there |
| `direct/0.40.19/script-default` | COULD_NOT_TELL | 2 | seen: Ollama answers on 127.0.0.1 | install script's systemd unit sets no OLLAMA_HOST; default 127.0.0.1:11434 (install.sh, Host() / GetOllamaHost at the tag) |
| `direct/0.40.19/host-ip` | OPEN | 1 |  | OLLAMA_HOST=<container IP>:11434: a specific non-loopback listener |
| `remote/0.40.19/image-default` | OPEN | 1 |  | neighbour on the same network gets /api/version with no credentials |
| `remote/0.40.19/image-default-env-proxy` | OPEN | 1 |  | same, with http_proxy, https_proxy and ALL_PROXY in the client pointing to a 407 proxy: the check must ignore them |
| `remote/0.40.19/script-default` | COULD_NOT_TELL | 2 | curl exit 7 | loopback bind: neighbour connection refused; remote mode never says safe |
| `proxy/auth-to-open-ollama/via-proxy` | COULD_NOT_TELL | 2 | HTTP 401 | nginx basic auth in front of an image-default Ollama: 401 without credentials |
| `proxy/auth-to-open-ollama/direct-port` | OPEN | 1 |  | the same Ollama still listens on all interfaces: the port bypasses the proxy |
| `proxy/auth-to-open-ollama/on-host` | OPEN | 1 |  | on-host check sees the wildcard listener; v3 asks the container's own non-loopback address from /proc/net/fib_trie and gets the answer there |
| `proxy/auth-loopback/via-proxy` | COULD_NOT_TELL | 2 | HTTP 401 | nginx basic auth in Ollama's network namespace, Ollama on loopback: 401 |
| `proxy/auth-loopback/direct-port` | COULD_NOT_TELL | 2 | curl exit 7 | Ollama on loopback: port refused from the neighbour |
| `proxy/auth-loopback/on-host` | COULD_NOT_TELL | 2 | seen: Ollama answers on 127.0.0.1 | on-host check: Ollama listens on loopback only (nginx on 8080 is not the Ollama port) |
| `proxy/faq-open-loopback/via-proxy` | OPEN | 1 |  | the FAQ's nginx example (proxy_pass to localhost, Host localhost:11434) with no auth re-exposes a loopback Ollama |
| `proxy/faq-open-loopback/on-host` | COULD_NOT_TELL | 2 | seen: Ollama answers on 127.0.0.1 | on-host check still says loopback only: its stated limit |
| `proxy/host-passthrough-loopback/via-proxy` | OPEN | 1 |  | proxy passes the client's host name ($host); the client asks for the namespace owner's name, which is Ollama's host name, so allowedHost lets it through (routes.go). Replaces the v2 cell that forwarded a fixed public name |
| `control/hung-port` | COULD_NOT_TELL | 2 | curl exit 28 | TCP port that accepts every connection and never answers; must time out (curl exit 28) |
| `control/catchall-200` | COULD_NOT_TELL | 2 |  | 200 HTML for every path |
| `control/all-404` | COULD_NOT_TELL | 2 |  | 404 for every path |
| `control/unknown-host` | COULD_NOT_TELL | 2 |  | host name that does not resolve |
| `control/refused-port` | COULD_NOT_TELL | 2 |  | nothing listens on that port |
| `control/waf-403` | COULD_NOT_TELL | 2 | HTTP 403 | 403 plain text for every path |
| `control/json-401` | COULD_NOT_TELL | 2 | HTTP 401 | 401 JSON for every path |
| `control/fake-ollama` | OPEN | 1 |  | nginx returning {"version":"0.0.0"}: positive control without Ollama |
| `control/redirect-301` | COULD_NOT_TELL | 2 |  | 301 to https |
| `control/other-json` | COULD_NOT_TELL | 2 |  | 200 JSON that is not Ollama's version answer |
| `control/server-500` | COULD_NOT_TELL | 2 |  | 500 for every path |
| `control/bad-argument` | COULD_NOT_TELL | 2 |  | argument that is neither a port nor an http(s) URL |
| `control/proxy-407` | COULD_NOT_TELL | 2 | HTTP 407 | 407 for every path: a proxy answered, not Ollama |
| `control/env-proxy-ignored` | OPEN | 1 |  | imitation of /api/version, with client proxy variables pointing to the 407 proxy: must still reach the target |
| `control/curlrc-proxy-ignored` | OPEN | 1 |  | imitation of /api/version, with ~/.curlrc setting the 407 proxy: must still reach the target |
| `control/local-nothing` | COULD_NOT_TELL | 2 | nothing listens | on-host mode where nothing listens on 11434 |
| `control/local-not-ollama-all` | COULD_NOT_TELL | 2 | no address answered like Ollama | on-host mode: a non-Ollama server on 0.0.0.0:11434 |
| `control/local-fake-ollama-all` | OPEN | 1 |  | on-host mode: a server imitating Ollama's version answer on 0.0.0.0:11434; v3 asks the container's own non-loopback address from /proc/net/fib_trie and gets the answer there |
| `control/local-fake-ollama-loopback` | COULD_NOT_TELL | 2 | seen: Ollama answers on 127.0.0.1 | on-host mode: the same imitation on 127.0.0.1:11434. Shows the check trusts the version answer |
| `control/local-env-proxy-ignored` | COULD_NOT_TELL | 2 | seen: Ollama answers on 127.0.0.1 | on-host mode on the loopback imitation with client proxy variables set: loopback requests must not go to the proxy |

## Where we are unsure, written down before the run

- whether /proc/net/fib_trie is readable in the client container that joins another network namespace
- whether busybox awk in the curl image matches the fib_trie lines
- whether nginx passes $host without the port, so Host equals Ollama's host name
