#!/usr/bin/env python3
"""Build summary.md and runs.jsonl from a run folder's raw files. Standard library only.

Usage: python3 -I scripts/summarize.py results/<date>/<run>
Reads raw/<cell>/r<i>.txt, never the containers. MIT licence.
"""
import json
import os
import re
import sys

run_dir = sys.argv[1]
raw = os.path.join(run_dir, "raw")
rows = []

for cell in sorted(os.listdir(raw)):
    cdir = os.path.join(raw, cell)
    if not os.path.isdir(cdir):
        continue
    for fn in sorted(os.listdir(cdir)):
        if not re.match(r"r\d+\.txt$", fn):
            continue
        text = open(os.path.join(cdir, fn)).read()
        rec = {"cell": cell, "run": int(fn[1:-4]), "raw": f"raw/{cell}/{fn}"}
        m = re.search(r"^verdict: (.+)$", text, re.M)
        if m:
            rec["verdict"] = m.group(1).strip()
        m = re.search(r"^exit: (\d+)$", text, re.M)
        if m:
            rec["exit"] = int(m.group(1))
        for label, key in (("READ-ONLY BY RIGHTS", "READ-ONLY BY RIGHTS"),
                           ("WRITE-CAPABLE", "WRITE-CAPABLE"),
                           ("NOT TESTED", "NOT TESTED")):
            if re.search(r"^" + re.escape(key) + r":", text, re.M):
                rec["check_verdict"] = label
        if "HARNESS_ERROR" in text:
            rec["harness_error"] = True
        rows.append(rec)

with open(os.path.join(run_dir, "runs.jsonl"), "w") as f:
    for r in rows:
        f.write(json.dumps(r, sort_keys=True) + "\n")

# Group by cell for the table.
by_cell = {}
for r in rows:
    by_cell.setdefault(r["cell"], []).append(r)

lines = ["# Summary (generated from raw files)\n"]
lines.append("| Cell | Runs | Verdicts |")
lines.append("| --- | ---: | --- |")
for cell in sorted(by_cell):
    rs = by_cell[cell]
    verds = [r.get("verdict") or r.get("check_verdict") or
             ("HARNESS_ERROR" if r.get("harness_error") else f"exit {r.get('exit')}")
             for r in rs]
    counts = {}
    for v in verds:
        counts[v] = counts.get(v, 0) + 1
    summ = ", ".join(f"{v} {n}/{len(rs)}" for v, n in sorted(counts.items()))
    lines.append(f"| {cell} | {len(rs)} | {summ} |")

open(os.path.join(run_dir, "summary.md"), "w").write("\n".join(lines) + "\n")
print("wrote", os.path.join(run_dir, "summary.md"), "and runs.jsonl;", len(rows), "runs")
