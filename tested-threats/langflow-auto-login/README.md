# Lab: Langflow `auto_login`, tested on four versions and four setups

Record: [GHSA-fjgc-vj2f-77hm](https://github.com/langflow-ai/langflow/security/advisories/GHSA-fjgc-vj2f-77hm), CVE-2026-9103. The knowledge-base page will be linked here when it is published.

## The check for your own instance

```sh
sh check-langflow-auto-login.sh https://langflow.internal.example
```

POSIX `sh` and `curl`. It sends one GET without credentials to `/api/v1/auto_login`, the route in Langflow's source, and to the advisory's path `/api/v1/login/auto_login` only if the first answers 404. It never prints, stores or reuses a token. Run it only against an instance you own or may test, and from each network position that matters (outside the proxy and inside).

| Exit | Verdict | Meaning |
| ---: | --- | --- |
| 0 | NOT EXPOSED | Langflow itself answered 403 with `"auto_login": false` |
| 1 | EXPOSED | The answer carried an access token |
| 2 | NOT TESTED | No answer, timeout, redirect, 404, 5xx, or an answer the script cannot attribute to Langflow |
| 3 | BLOCKED | A 401 or 403 without Langflow's message, such as a proxy rule. Protects this path only |

## What the lab runs

`lab/run-lab.sh` on one internal Docker network (`--internal`, no published ports, nothing privileged, `--cap-drop ALL`, `no-new-privileges`, memory, CPU and process limits), helpers from `../harness/lib.sh`.

| Axis | Values |
| --- | --- |
| Version (official image `langflowai/langflow`, amd64, by digest) | 1.10.0 (before the partial fix), 1.12.10 (last 1.12 release, after 1.13.0), 1.13.0 (first full fix), 1.13.4 (newest on 2026-11-26) |
| Setup | `image-default` (as shipped), `package-default` (the image's `LANGFLOW_AUTO_LOGIN` removed with `env -u`, which stands in for a pip or uv install; we did not pip install), `auto-login-true`, `hardened` (`AUTO_LOGIN=false`, superuser name, a password generated per run and never stored, explicit `LANGFLOW_CORS_ORIGINS`) |
| Deployment | direct; nginx 1.30.8 pass-through; nginx with a 403 rule for the advisory's path; nginx with a 403 rule for the source route; the same Langflow checked from inside, behind that rule |
| Controls (not Langflow) | hung port, catch-all 200, 404, unknown host, 403 for every path, fake positive (200 JSON with a marker token), 301 redirect, 200 JSON without a token, no argument |

Run 3 used check version 2. Version 3 (2026-11-27) only changes the `fix:` lines, which now point to Langflow's upgrade guide. Version 4 (2026-11-28) removes informational output lines. Version 5 (2026-11-28) adds `curl -q`, so a local `.curlrc` cannot change the request. The verdict logic is the same in versions 2 to 5. Runs 4 and 5 used version 4; the lab's curl image has no `.curlrc`, so `-q` changes nothing there and v5 was not rerun.

Each cell runs 3 times, each time with fresh containers. In cells that come back EXPOSED, `lab/confirm-exposed.sh` repeats steps 1 and 2 of the advisory's own proof (get a token, call `/api/v1/users/whoami`) and prints only the token lifetime and `is_superuser`.

Expected results were written first: `expected/EXPECTED.md` (v1, 2026-11-26 18:11:15Z), `EXPECTED-v2.md` (18:19:56Z), `EXPECTED-v3.md` (18:27:37Z) and `EXPECTED-v4.md` (2026-11-28, before run 4), with hashes in `expected/SHA256SUMS`. Each version says what was seen before it was written. On 2026-11-28 v1 to v3 were edited for publication (one column that no verdict uses); each file says so, and the pre-run hashes in each run's `environment.txt` are of the files before that edit. No expected verdict was changed.

## Results of 2026-11-26, run 3

`results/2026-11-26/run-3/summary.md`, generated from `raw/` by `scripts/summarize.py`. 31 cells, 93 runs, 25 cells matched every run, 0 harness errors.

| Version | image default | package default | `AUTO_LOGIN=true` | hardened |
| --- | --- | --- | --- | --- |
| 1.10.0 | EXPOSED, token lasts 31,536,000 s (365 days) | EXPOSED, 365 days | EXPOSED, 365 days | NOT EXPOSED |
| 1.12.10 | does not start (no password) | EXPOSED, 3,600 s access token plus a 7-day refresh token | EXPOSED, same | NOT EXPOSED |
| 1.13.0 | does not start | does not start | EXPOSED, 3,600 s | NOT EXPOSED |
| 1.13.4 | does not start | does not start | EXPOSED, 3,600 s | NOT EXPOSED |

Every EXPOSED token belonged to a superuser (`whoami` `is_superuser: true`, 3 of 3 runs in each cell). "Does not start" means the container exited with code 3 and `ValueError: Username and password must be set`; the check gave NOT TESTED, and these six cells (with the proxy cell in front of one of them) did not match the expectation, which was NOT EXPOSED.

Proxy, 1.12.10 with `AUTO_LOGIN=true`: pass-through EXPOSED; a rule for the advisory's path EXPOSED (it blocks a route Langflow does not have); a rule for `/api/v1/auto_login` BLOCKED from outside and EXPOSED from inside. Proxy, 1.13.0 hardened: NOT EXPOSED through the proxy. All 27 control runs matched.

## Runs 4 and 5 (2026-11-28)

Same images by digest, check v4, `expected/EXPECTED-v4.md` written and committed first. Run 4 covered the controls, 1.10.0 and 1.12.10 (21 of 21 cells matched, 3 of 3 runs each). It was stopped before 1.13.4 because another lab on the host used the same container names; its 1.13.0 cells are kept but not used (`results/2026-11-28/run-4/NOTE.md`). Container names now carry the lab slug. Run 5 covered the controls, 1.13.0 and 1.13.4 (19 of 19 cells matched). Every verdict equals run 3.

## Run of 2026-12-05: 1.13.5

`results/2026-12-05/run-1`. Langflow 1.13.5 (released 2026-12-01) by digest `sha256:b199f02915addac2a835e9cd43a2f3e8d384380bc8a4b2e24bb9bb7e63be326a`, check v5, `expected/EXPECTED-v5-1135.md` and `expected-v5-1135.json` written first (2026-12-05T13:23:59Z in the JSON, 13:24:07Z in the note; the run started 13:24:13Z), each 1.13.5 cell with the 1.13.4 expectation. The controls and the four direct cells ran, 13 cells, 39 runs: all matched in 3 of 3 runs, 0 harness errors. 1.13.5 behaves as 1.13.4: the image default and the package default do not start, `AUTO_LOGIN=true` is EXPOSED (3,600 s access token, superuser), hardened is NOT EXPOSED. The image config is the same as 1.13.4 (`LANGFLOW_AUTO_LOGIN=false`). The proxy cells were not repeated (they run on 1.12.10 and 1.13.0 only). The run copy of `lab/run-lab.sh` only added the 1.13.5 digest (`run-1/run-lab.diff`). Container logs have lines removed for publication; the first line of each says how many.

## Surprises, kept

1. **The advisory's path does not exist.** Langflow answers 404 for `/api/v1/login/auto_login` on every version we ran. The route is `/api/v1/auto_login` (login router with no prefix, `login.py` at v1.7.3, v1.9.6, v1.10.0, v1.12.10, v1.13.0, v1.13.4). The CVE record uses the same wrong path. Test v1 asked that path and gave NOT TESTED for all 12 runs of 1.10.0 (run 1). Fail closed held.
2. **The official image has turned automatic login off since 1.10.2,** by `ENV LANGFLOW_AUTO_LOGIN=false` (registry config of every tag from 1.10.2; commit c6dbca308d, PR #13822, 2026-06-25). The package default stayed on until 1.13.0. The Langflow docs say "As of Langflow 1.11.x".
3. **Off without a password means no service.** From the 1.10.2 image, and in the package from 1.13.0, Langflow refuses to start with automatic login off and no `LANGFLOW_SUPERUSER_PASSWORD`. The operator must set a password or set `AUTO_LOGIN=true`. The docs' custom-image examples set `-e LANGFLOW_AUTO_LOGIN=true` up to v1.13.4, and the quickstart did in the v1.10.2 and v1.10.3 docs.
4. **Smoke run:** the test file was unreadable inside the container (mode 640), `sh` exited 2, and that looked like NOT TESTED. The harness now marks any run without a verdict line as HARNESS_ERROR.
5. **The GHSA lists the package as `npm`.** Langflow is on PyPI.

## Run it here

```sh
lab/run-lab.sh                                   # all four versions, RUNS=3, OUT=results/<date>/run-N
ONLY_CONTROLS=1 RUNS=1 OUT=results/<date>/smoke lab/run-lab.sh
python3 -I scripts/summarize.py results/<date>/run-N expected/expected-v4.json
```

Needs Docker and network access for the pulls. Peak disk is one Langflow image (4.1 GB for 1.10.0, about 2.5 GB for the others) plus a 24 MB curl image; each Langflow image is removed after its cells. nginx and alpine images that were already on the host are used and kept. A full run took 12 minutes.

## Limits

One host (Linux, Docker 29), amd64 images only, SQLite (no compose with PostgreSQL), no Helm chart, no desktop app, no browser. The package default is emulated in the official image, not a pip install. Langflow behaves the same in each run; three runs show the lab is stable, not a statistical rate. Versions between 1.10.0 and 1.12.10 were not run (1.10.1 is the partial fix; 1.10.2 is the first image with the variable, read from the registry only).

## Licence

Code: MIT (`../LICENSE`). Results and this README: CC BY 4.0.
