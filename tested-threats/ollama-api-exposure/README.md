# Lab: who can reach the Ollama API

No CVE: Ollama's local API has no key, and the bind address differs by install method. The knowledge-base page: [Ollama: who can reach the API](https://arviser.com/library/tests/ollama-api-exposure).

## The check

```sh
sh check-ollama-api-exposure.sh                        # on the Linux host where Ollama runs
sh check-ollama-api-exposure.sh http://10.0.0.5:11434  # from another machine, or a proxy URL
```

POSIX `sh` with the usual tools, and `curl` (run with `-q --noproxy '*'`, so client proxy variables and `~/.curlrc` are ignored). On the host: reads `/proc/net/tcp` and `/proc/net/tcp6` for listeners on the port, and `/proc/net/fib_trie` for the host's own addresses, and sends `GET /api/version` to each non-loopback address Ollama listens on. With a URL: one `GET /api/version` with no credentials. No model name, prompt, pull or delete.

Two answers only:

| Exit | Answer | Meaning |
| ---: | --- | --- |
| 1 | OPEN | Ollama answered with no credentials at a non-loopback address, or at the URL given |
| 2 | COULD NOT TELL | Anything else; the lines above it say what was seen (127.0.0.1 only, 401, 403, 407, refused, timeout, redirect, no Ollama, not Linux) |

## What the lab runs

`lab/run-lab.sh`, helpers from `../harness/lib.sh` (unchanged): one `--internal` Docker network, no published ports, nothing privileged, `--cap-drop ALL`, `no-new-privileges`, limits, read-only root, label `arviser.lab=ollama-api-exposure`, container names start with `ollama-api-exposure-`. No model, no secret; the nginx password file holds no usable hash and the lab never sends credentials.

| Axis | Values |
| --- | --- |
| Version (`ollama/ollama`, amd64, by digest) | 0.1.34 (2024-05), 0.40.19 (newest on 2026-11-29) |
| Setup | `image-default` (as shipped, `OLLAMA_HOST=0.0.0.0[:11434]`); `script-default` (`env -u OLLAMA_HOST ollama serve`, standing in for the install script's systemd unit); `host-ip` (`OLLAMA_HOST=<container IP>:11434`, 0.40.19) |
| Where the check runs | In Ollama's network namespace (as on the host), and from a neighbour container |
| Proxy (nginx 1.30.8, 0.40.19) | basic auth in front of an image-default Ollama; basic auth in Ollama's namespace with Ollama on loopback; the FAQ's example without auth; a proxy that passes the client's host name (`$host`) |
| Controls | remote: hung port, catch-all 200, 404, unknown host, refused port, 403, 401, imitation of `/api/version`, 301, other JSON, 500, 407, bad argument, proxy variables and a `~/.curlrc` proxy in the client (both pointing at the 407 server; the check must ignore them); on the host: nothing listening, non-Ollama server on 0.0.0.0, imitation on 0.0.0.0, imitation on 127.0.0.1, the same with proxy variables set |

`lab/confirm-lab.sh` (lab only) asks the Ollama port from a neighbour container and prints the status or `refused`. Expected results were written and hashed before the runs they cover: v1 `expected/EXPECTED.md`, `expected/expected.json` (2026-11-29T06:09:23Z, before any Ollama container, `expected/SHA256SUMS`) for runs 1 and 2; v2 `expected/EXPECTED-v2.md`, `expected/expected-v2.json` (2026-11-29T06:29:14Z, `expected/SHA256SUMS-v2`) for run 3; v3 `expected/EXPECTED-v3.md`, `expected/expected-v3.json` (2026-11-29T06:45:13Z, `expected/SHA256SUMS-v3`) for run 4, the record run. v2 added five cells and required the hung port to time out in every run. v3 maps every answer to OPEN or COULD NOT TELL, pins the text each COULD NOT TELL must contain, and replaces the fixed-public-name proxy cell with a `$host` one. Static check: `results/2026-11-29/registry-config/image-env.txt` (image configs of 11 tags) and `results/2026-11-29/source/` (install script, docs and source files at v0.40.19 and v0.1.34, copied for reference, with Ollama's MIT licence; see `NOTICE.md`).

## Erratum, 2026-11-29

`expected/EXPECTED-v3.md` line 3 and `written_before` in `expected/expected-v3.json` say "Seen before writing: run 4" and "both independent-check rounds". Both are wrong. The files were written at 06:45:13Z, before run 4 started (06:45:21Z). Before writing, we had seen `smoke-controls/`, runs 1 to 3, the v1 and v2 expectations, one independent-check round and the owner's checklist item 9. The files are hashed and stay as written.

## Results of 2026-11-29

`results/2026-11-29/run-4/summary.md` (check v3, the record run): 39 cells (19 Ollama, 20 controls), 117 runs, 39 matched in every run, 0 harness errors.

| Setup | Ollama log | On the host | Neighbour |
| --- | --- | --- | --- |
| image-default, 0.1.34 and 0.40.19 | `Listening on [::]:11434` | OPEN (answered at 172.20.0.2) | OPEN |
| script-default, 0.1.34 and 0.40.19 | `Listening on 127.0.0.1:11434` | COULD NOT TELL (127.0.0.1 only) | COULD NOT TELL (refused) |
| host-ip, 0.40.19 | `Listening on 172.20.0.4:11434` | OPEN | not run (confirm: 200) |

| Proxy cell (0.40.19) | Proxy URL | Ollama port | On the host |
| --- | --- | --- | --- |
| basic auth, image-default | COULD NOT TELL (401) | OPEN | OPEN |
| basic auth, loopback | COULD NOT TELL (401) | COULD NOT TELL (refused) | COULD NOT TELL (127.0.0.1 only) |
| FAQ example, no auth, loopback | OPEN | not run | COULD NOT TELL (127.0.0.1 only) |
| `$host` passed, loopback | OPEN | not run | not run |

In the `$host` cell the client asked for the name of the container that owns the shared network namespace, which is Ollama's own host name; Ollama's Host check accepts that name. Other names were not run.

Earlier runs, kept: run 1 (check v1) had 0.1.34 exit at start because `/tmp` was 64 MB (`no space left on device`); run 2 (v1) matched, but its hung-port control held only its first run; run 3 (v2) matched 39 of 39 with the old verdict words. `smoke-controls/` is a controls-only run before any Ollama container.

## Points beyond the records

1. `OLLAMA_HOST=0.0.0.0` produced one IPv6 wildcard socket (`[::]:11434`) on both versions, so a grep for `0.0.0.0:11434` misses it.
2. The FAQ's nginx example, without auth, answers with no key while the on-host check sees 127.0.0.1 only.

## Run it here

```sh
RUNS=3 OUT=results/<date>/run-N lab/run-lab.sh
python3 -I scripts/summarize.py results/<date>/run-N expected/expected-v3.json
```

Peak disk: the 0.40.19 image (5.1 GB unpacked) plus nginx and curl. A full run took about 3 minutes (run 4: 06:45:21Z to 06:48:25Z).

## Limits

One host, amd64, Docker 29.10.0, IPv4-only internal network. Not run: the install script and systemd, Docker port publishing, ufw or firewalld, Docker Desktop, the macOS and Windows apps, Kubernetes, TLS on the proxy, versions between 0.1.34 and 0.40.19. Ollama gave the same answer in every run; three runs show stability, not a rate.

## Licence

Code: MIT (`../LICENSE`). Results and this README: CC BY 4.0. Files under `results/2026-11-29/source/` are Ollama's, MIT.
