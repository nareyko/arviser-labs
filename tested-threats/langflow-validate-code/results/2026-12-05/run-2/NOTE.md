# Run 2 (2026-12-05): 1.13.5, with the controls. The record

Check v2 and `lab/confirm-chain.sh` as published (hashes in `environment.txt`).
Expected results: `expected/expected-v3-1135.json` and `EXPECTED-v3-1135.md`,
written before any 1.13.5 container started (the JSON says 2026-12-05T13:23:59Z,
the note 13:24:07Z; the run started 13:28:28Z). Every
1.13.5 cell carries over the 1.13.4 expectation of run 4; controls unchanged.

The run copy of `lab/run-lab.sh` differed from the published one in three
lines (`run-lab.diff`): the 1.13.5 image digest, the 1.13.5 setups (the same
four as 1.13.4), and the disk floor of the preflight, lowered from 30 to 28 GB
after run 1 stopped at 29 GB free. The budget rule (free space of at least
8 + 20 GB) was unchanged and met.

Result: 15 of 15 cells matched in 3 of 3 runs (45 runs, 0 harness errors).
No code was sent; every request body was `{}`. 1.13.5 behaves as 1.13.4: the
image default does not start; `AUTO_LOGIN=true` is NOT EXPOSED to a request
with no credentials (403), and a token from `/api/v1/auto_login` opens the
endpoint (lab chain only); `AUTO_LOGIN=true` with `SKIP_AUTH_AUTO_LOGIN=true`
is EXPOSED (422, field `code` required); hardened is NOT EXPOSED and gets no
token.

Container logs in `logs/` are copies with some lines removed for publication,
as in the 2026-11-28 runs; the first line of each says how many. The full logs
are kept privately. `SHA256SUMS` was rewritten over the final files, after that
edit and after the harness's last `run.log` line. No raw result or summary was
changed.
