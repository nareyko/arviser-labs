# Run 5 (2026-11-28): 1.13.0 and 1.13.4, with the controls

Check v4, expected v4 (committed before run 4). Same image digests as run 3.
Runs `lab/run-lab.sh 1.13.0 1.13.4`: the controls and the 1.13.0 and 1.13.4
cells, 3 runs each. It repeats the 1.13.0 cells of run 4, which overlapped
another lab's containers with the same names, and the 1.13.4 cells run 4 did
not reach. From this run on, container names carry the lab slug
(`langflow-auto-login-lf-hardened` and so on); host names and network aliases
are unchanged, so the URLs in `raw/` are the same as in earlier runs.

Result: every cell that ran matched expected v4 in 3 of 3 runs (19 cells,
57 runs, 0 harness errors). The other 12 cells show "not run" in summary.md
because this run did not include 1.10.0 and 1.12.10; run 4 covers those.

The hashes in `environment.txt` are of the scripts as they ran. Since then
`lab/run-lab.sh` was edited once more (only its output to the git-ignored
`logs/`) and the check became v5 (`curl -q`); neither changes a verdict.
