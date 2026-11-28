# db-mcp-read-only (version 3)

The knowledge-base page: [A database tool's read-only mode that still lets writes through](https://arviser.com/library/patterns/read-only-mode-that-writes).

Lab for the Arviser knowledge-base page "A database tool's read-only mode that still lets writes through".

## What it does, and does not

It runs **no** vulnerable product and reproduces **no** bypass. It uses stock PostgreSQL 18 and six logins to measure the control the page recommends: what a login's rights allow. Every statement is one plain statement in a new session; there is no `COMMIT` and no chaining.

Version 1, run earlier the same day, used two `COMMIT`-shaped statements that match the bypass of an unfixed record. The independent check ruled them out: a lab here does not reproduce an unfixed bypass. Its expectations and raw output are not in this folder; summaries and hash lists are kept privately.

## Files

| Path | What it is |
| --- | --- |
| `check-db-login.sh` | The reader's test. Asks PostgreSQL which write rights a login holds, directly or through `SET ROLE`. Writes nothing. Exit 0 read-only by rights, 1 write-capable, 2 not tested (fails closed) |
| `sql/seed.sql` | Our throwaway schema and the five logins. Passwords are injected per run |
| `sql/W1_setval.sql`, `W2_select_into.sql`, `W3_insert.sql`, `W4_update_column.sql` | The four plain statements |
| `sql/X1_temp_table.sql`, `X2_large_object.sql`, `harden.sql` | The two PUBLIC-default cells and the revokes |
| `sql/control.sql`, `sql/check_marker.sql` | The per-session control read and the host's marker read |
| `lab/run-lab.sh` | The runner. Sources `../../harness/lib.sh` |
| `lab/stub/psql`, `lab/stub-test.sh` | A stub `psql` and the fail-closed test of the reader's script |
| `expected/EXPECTED-v2.md`, `expected-v2.json`, `EXPECTED-v3.md`, `expected-v3.json`, `SHA256SUMS` | Expectations, each version written and hashed before its first container started |
| `scripts/summarize.py` | Builds `summary.md` and `runs.jsonl` from the raw files |
| `results/2026-11-28/v2-smoke-1/`, `v2-run-1/`, `v3-smoke-1/`, `v3-run-1/` | Smoke runs (with `NOTE.txt`) and recorded runs; version 3 is current (column-level rights added to the reader's test) |

## Run it

```sh
OUT=results/<date>/<run> RUNS=3 bash lab/run-lab.sh
python3 -I scripts/summarize.py results/<date>/<run>
```

## Safety

Own containers on one internal Docker network, no published ports, nothing privileged, all capabilities dropped, PostgreSQL running as its own uid, image by digest. Passwords are generated per run and never written to disk. Markers live in our own throwaway database and are reset between cells. Local paths are removed from `run.log`.

Code: MIT (`../LICENSE`). Results and this README: CC BY 4.0.
