# Run 1 (2026-12-05): 1.13.5, with the controls

Check v5 and `lab/confirm-exposed.sh` as published (hashes in `environment.txt`).
Expected results: `expected/expected-v5-1135.json` and `EXPECTED-v5-1135.md`,
written before any 1.13.5 container started (the JSON says 2026-12-05T13:23:59Z, the note 13:24:07Z; the run started 13:24:13Z). Every
1.13.5 cell carries over the 1.13.4 expectation of runs 3 to 5; controls
unchanged.

The run copy of `lab/run-lab.sh` differed from the published one by one line,
the 1.13.5 image digest (`run-lab.diff`). Runs `lab/run-lab.sh 1.13.5`: the
controls and the four direct 1.13.5 cells, 3 runs each. The proxy cells run
only on 1.12.10 and 1.13.0 and were not repeated.

Result: 13 of 13 cells matched in 3 of 3 runs (39 runs, 0 harness errors).
1.13.5 behaves as 1.13.4: the image default and the package default do not
start (exit 3, `ValueError: Username and password must be set`), so the check
gives NOT TESTED; `AUTO_LOGIN=true` is EXPOSED (3,600 s access token,
`is_superuser: true`); hardened is NOT EXPOSED.

Container logs in `logs/` are copies with some lines removed for publication,
as in the earlier runs of this lab; the first line of each says how many. The
full logs are kept privately.

The harness writes `SHA256SUMS` before its last `run.log` line ("done"), so
`SHA256SUMS` was rewritten over the final files, after the log edit, with
`NOTE.md` and `run-lab.diff` included. No raw result or summary was changed.
