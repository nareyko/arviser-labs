#!/usr/bin/env python3
"""count-and-mask.py DIR NAME [NAME ...]: check 6 helper. MIT licence.

For each env variable NAME (a fake secret or a nonce generated for this run), count how often
its value occurs in every file under DIR (text and binary), print one line per hit:
    HIT <NAME> <count> <relative path>
and a line "NOHIT <NAME>" when it occurs nowhere. Then overwrite each occurrence with the
same number of 'X' characters, so saved files keep their size and structure but never the
value. The values are fake, but the harness rule is the same as for real ones.
Run with python3 -I. Standard library only.
"""
import os, sys

root, names = sys.argv[1], sys.argv[2:]
vals = {n: os.environ[n].encode() for n in names if os.environ.get(n)}
missing = [n for n in names if n not in vals]
for n in missing:
    print("HARNESS_ERROR value not set:", n)
hits = {n: 0 for n in vals}
for dp, _, fns in os.walk(root):
    for fn in sorted(fns):
        p = os.path.join(dp, fn)
        if os.path.islink(p) or not os.path.isfile(p):
            continue
        try:
            b = open(p, "rb").read()
        except OSError as e:
            print("UNREADABLE", os.path.relpath(p, root), type(e).__name__)
            continue
        changed = False
        for n, v in vals.items():
            c = b.count(v)
            if c:
                print("HIT", n, c, os.path.relpath(p, root))
                hits[n] += c
                b = b.replace(v, b"X" * len(v))
                changed = True
        if changed:
            with open(p, "wb") as f:
                f.write(b)
for n, c in hits.items():
    if not c:
        print("NOHIT", n)
