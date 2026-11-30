# Run 4 (2026-11-28): stopped before 1.13.4, kept as a record

Check v4, expected v4 (committed before this run). Same image digests as run 3.
Started 10:23:22Z. Stopped by hand at about 10:32:40Z, after the 1.13.0 cells
and before 1.13.4, because another lab on the same host had started containers
with the same names (`lf-image-default`, `lf-hardened`).

Effect on this run: controls, 1.10.0 and 1.12.10 (to 10:29:06Z) ran before the
other lab started any Langflow container (its image pull finished at 10:30:39Z),
so those cells are clean. The 1.13.0 cells (10:29:35Z to 10:32:26Z) overlapped
it. Their verdicts match expected v4, but the runner reads container state and
logs by name, so 1.13.0 here is not used as evidence. Run 5 repeats 1.13.0 and
1.13.4 with container names that carry the lab slug. Run 4 itself, like runs 1
to 3, used the unprefixed names (`lf-*`, `ctl-*`).

Summary: summary.md (generated). The four 1.13.4 cells show "not run".
The run stopped before the runner wrote SHA256SUMS; it was written by hand
with the same command afterwards.

The hashes in `environment.txt` are of the scripts as they ran. Since then
`lab/run-lab.sh` was edited once more (only its output to the git-ignored
`logs/`) and the check became v5 (`curl -q`); neither changes a verdict.
