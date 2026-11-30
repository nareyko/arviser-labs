# Run 2: stopped during 1.12.10, kept as a record

Test v2, expected v2. Controls (27 runs) and all 1.10.0 cells (12 runs) are
complete. Stopped by hand at 18:26Z: the 1.12.10 image-default container had
exited at 18:23:26Z with "ValueError: Username and password must be set"
(logs/1.12.10-image-default-r1.log), and the runner would have waited 300 s per
dead container. The runner was changed to notice an exited container and
record its state (run 3). Run 3 repeats every cell, including those in run 2.

Edited 2026-11-28 for publication: informational lines and one expected-file column that no verdict uses were removed. Verdicts, exit codes, lifetimes and `confirm:` lines are as recorded. The pre-run hashes in `environment.txt` are of the files before this edit.
