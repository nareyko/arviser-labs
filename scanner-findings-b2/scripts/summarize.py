#!/usr/bin/env python3
"""Summarize one lab run: exit code per test command for both clients, and whether they agree.

Usage: python3 -I scripts/summarize.py results/<date>/run-N
Writes results/<date>/run-N/summary.md. Standard library only.
"""
import pathlib
import re
import sys


def commands(path):
    """Return a list of (command, exit code, first result line) from one test output file."""
    out = []
    cmd, first = None, None
    for line in path.read_text(errors="replace").splitlines():
        if line.startswith("$ "):
            cmd, first = line[2:], None
        elif cmd is not None and re.match(r"^exit \d+$", line):
            out.append((cmd, int(line.split()[1]), first or ""))
            cmd = None
        elif cmd is not None and first is None and line.strip():
            first = line.strip()
    return out


def main():
    run = pathlib.Path(sys.argv[1])
    rows, same, total = [], True, 0
    for f in sorted((run / "tests").glob("*.txt")):
        gnu = commands(f)
        bb_file = run / "tests-busybox" / f.name
        bb = commands(bb_file) if bb_file.exists() else []
        bb_codes = {}
        for c, e, _ in bb:
            bb_codes.setdefault(c, []).append(e)
        for c, e, first in gnu:
            total += 1
            b = bb_codes.get(c, [None]).pop(0) if bb_codes.get(c) else None
            if b != e:
                same = False
            rows.append(f"| {f.stem} | `{c}` | {e} | {b} | {first[:110].replace('|', '/')} |")
    text = [f"# Summary of {run.name}", "",
            f"Test commands: {total} per client. Exit codes identical on GNU and BusyBox: {'yes' if same else 'NO'}.", "",
            "| File | Command | GNU exit | BusyBox exit | First line (GNU) |", "| --- | --- | ---: | ---: | --- |"]
    text += rows
    (run / "summary.md").write_text("\n".join(text) + "\n")
    print(f"{run}: {total} commands, identical: {same}")


if __name__ == "__main__":
    main()
