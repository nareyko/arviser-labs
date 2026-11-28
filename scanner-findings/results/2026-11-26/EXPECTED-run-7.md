# Expected results for run 7, written before it

Written 2026-11-26T18:10Z. Run 7 = run 6 (all of `EXPECTED-run-6.md` and `EXPECTED-run-4.md` apply, as amended in run 6) plus a second self-attack after run 6, and two test edits: `git-exposure.sh` ignores CR in text files, `hsts.sh` reports an empty `max-age`.

| Test | Case | Expected exit |
| --- | --- | ---: |
| HSTS | 33443 unbalanced quote `max-age="31536000` | 1 |
| HSTS | 34443 header value of one space | 1 |
| .git | 35443 SPA fallback, config deleted, HEAD is a detached hash with CRLF | 1 |
| .git | 36443 `location ~ /\.git { deny all; }`, 403 for every /.git/ path | 0 |

Run 6 itself matched `EXPECTED-run-6.md` in every row (`run-6/summary.md`), with 75 commands per client and identical exit codes.
