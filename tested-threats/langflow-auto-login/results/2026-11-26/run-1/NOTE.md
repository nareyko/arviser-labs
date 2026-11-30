# Run 1: stopped after 1.10.0, kept as a record

Test v1 (`check-langflow-auto-login.sh`, sha256 in environment.txt) used the
advisory's path `/api/v1/login/auto_login`. Every Langflow cell of 1.10.0 gave
exit 2, NOT TESTED, HTTP 404. Controls matched EXPECTED.md (27 of 27).
Stopped by hand (pkill) during the 1.12.10 pull. See ../probe-path/NOTE.md.
The test was corrected as v2; expectations v2 are in expected/EXPECTED-v2.md.

Edited 2026-11-28 for publication: informational lines and one expected-file column that no verdict uses were removed. Verdicts, exit codes, lifetimes and `confirm:` lines are as recorded. The pre-run hashes in `environment.txt` are of the files before this edit.
