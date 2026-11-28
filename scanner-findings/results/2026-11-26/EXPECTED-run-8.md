# Expected results for run 8, written before it

Written 2026-11-26T18:22Z. Run 8 = run 7 (all earlier expectations apply) plus the cases from round 3 of an independent review (3 rounds, 2026-11-26): every HTTP test now checks for its tools, and `hsts.sh` fails a directive name that is not a valid token.

| Test | Case | Expected exit |
| --- | --- | ---: |
| HSTS | 37443 `max-age=31536000; includeSubDomains preload` (missing `;`, R3-2) | 1 |
| HSTS | 22443 `Max-Age = "31536000" ;  includeSubDomains` (valid, must still pass) | 0 |
| tools | cors.sh, hsts.sh, cookie-flags.sh without `awk`; git-exposure.sh without `cmp`, then without `dd`; hsts.sh without `curl`; tls-old-versions.sh without `timeout` (R3-1), all against vulnerable targets | 2 each |

Wording edited after the run (2026-11-26): the reference to the review file was replaced with "an independent review (3 rounds, 2026-11-26)". The expectations are unchanged.
