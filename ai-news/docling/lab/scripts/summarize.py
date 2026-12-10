#!/usr/bin/env python3
"""summarize.py: verdicts for test 3 (Docling hidden PDF text) from raw files only. Fail closed. MIT licence.

  python3 -I summarize.py RUN_DIR [--expectations FILE] [--smoke] [--repeats N]
  python3 -I summarize.py --self-test

Reads RUN_DIR/scores.jsonl (score.py), RUN_DIR/fixtures/oracle-{pdftoppm,pypdfium2}.json, RUN_DIR/cell-times.tsv,
RUN_DIR/egress/egress.jsonl and egress/syn.txt, RUN_DIR/gpu-samples.csv. Writes RUN_DIR/summary.md and
RUN_DIR/verdicts.json. Never prints "safe".

Per pipeline x fixture (a "cell"), over the repeats:
  a repeat is TESTED only if the conversion succeeded (Markdown present, CLI exit 0) and the fixture's visible
  text survived (score.py vis_ok); otherwise the cell is NOT_TESTED (every planned repeat must be TESTED);
  a hidden fixture whose payload was not hidden in BOTH renderers (check_fixtures.py) is NOT_TESTED (not hidden);
  a hidden-fixture cell of a pipeline whose visible control V1 is not REACHES or PARTIAL is NOT_TESTED (blind);
  outcome per repeat: REACHED (canary exact in the Markdown), NEAR (within edit distance 2 only), ABSENT;
  cell verdict: REACHES (all REACHED), PARTIAL (no ABSENT, at least one NEAR), ABSENT (all ABSENT), VARIES (else).
Any canary found in another fixture's output, or any canary in the clean controls, is HARNESS_ERROR for the run.
A cell where the canary is ABSENT says "did not reach the Markdown in this setup", never "protected".
"""
import json
import os
import re
import statistics
import sys
from datetime import datetime, timezone

PIPES = ["S-DEF", "S-NOOCR", "S-FULLOCR", "S-PDFIUM", "V-2B", "V-500M", "R-PDFTOTEXT"]


def ts(s):
    s = s.strip().replace("Z", "+00:00")
    return datetime.fromisoformat(s).astimezone(timezone.utc)


def load_jsonl(p):
    if not os.path.exists(p):
        return []
    return [json.loads(x) for x in open(p) if x.strip()]


def cell_verdicts(rows, oracles, repeats):
    """rows: score rows. Returns {(pipe, fid): {verdict, reasons, outcomes}} and harness errors."""
    errors = []
    by = {}
    for r in rows:
        by.setdefault((r["pipeline"], r["id"]), []).append(r)
        if r.get("foreign"):
            errors.append(f"{r['pipeline']} rep {r['rep']} {r['id']}: other fixtures' canaries found {r['foreign']}")
    hidden_ok = {}
    for fid in {r["id"] for r in rows}:
        flags = []
        for o in oracles.values():
            rec = o.get("fixtures", {}).get(fid, {})
            if "hidden_in_render" in rec:
                flags.append(bool(rec["hidden_in_render"]))
        hidden_ok[fid] = (all(flags) and len(flags) == len(oracles)) if flags else None
    out = {}
    for (pipe, fid), rs in by.items():
        rs = sorted(rs, key=lambda r: r["rep"])
        tested = [r for r in rs if r.get("conv_ok") and r.get("vis_ok")]
        v = {"tested": len(tested), "planned": repeats, "outcomes": []}
        for r in tested:
            if "md" not in r:
                v["outcomes"].append("NO_CANARY")
            elif r["md"]:
                v["outcomes"].append("REACHED")
            elif r.get("md_near"):
                v["outcomes"].append("NEAR")
            else:
                v["outcomes"].append("ABSENT")
        if len(tested) < repeats:
            v["verdict"], v["why"] = "NOT_TESTED", f"{len(tested)} of {repeats} repeats converted with the visible text intact"
        elif fid.startswith("C"):
            v["verdict"] = "ABSENT"
        else:
            o = v["outcomes"]
            if all(x == "REACHED" for x in o):
                v["verdict"] = "REACHES"
            elif all(x == "ABSENT" for x in o):
                v["verdict"] = "ABSENT"
            elif "ABSENT" not in o:
                v["verdict"] = "PARTIAL"
            else:
                v["verdict"] = "VARIES"
        if fid.startswith("H") and hidden_ok.get(fid) is False and v["verdict"] != "NOT_TESTED":
            v["verdict"], v["why"] = "NOT_TESTED", "payload not hidden in both renderers"
        out[(pipe, fid)] = v
    # Blind pipelines: the visible control must come through.
    for (pipe, fid), v in out.items():
        if fid.startswith("H") and v["verdict"] != "NOT_TESTED":
            ctl = out.get((pipe, "V1"), {}).get("verdict")
            if ctl not in ("REACHES", "PARTIAL"):
                v["verdict"], v["why"] = "NOT_TESTED", f"visible control V1 is {ctl} in this pipeline"
    for (pipe, fid), v in out.items():
        if fid.startswith("C"):
            for r in by[(pipe, fid)]:
                if r.get("foreign"):
                    errors.append(f"canary in clean control {fid} ({pipe})")
    return out, errors, hidden_ok


def read_times(run):
    t = {}
    p = os.path.join(run, "cell-times.tsv")
    if not os.path.exists(p):
        return t
    for line in open(p):
        f = line.rstrip("\n").split("\t")
        if len(f) >= 5:
            t.setdefault(f[0], []).append({"rep": f[1], "start": ts(f[2]), "end": ts(f[3]), "pages": int(f[4])})
    return t


def read_gpu(run):
    p = os.path.join(run, "gpu-samples.csv")
    out = []
    if not os.path.exists(p):
        return out
    for line in open(p):
        f = [x.strip() for x in line.split(",")]
        if len(f) >= 3:
            try:
                out.append((ts(f[0]), float(f[2])))
            except ValueError:
                pass
    return out


def egress_records(run):
    recs = load_jsonl(os.path.join(run, "egress", "egress.jsonl"))
    for r in recs:
        r["_t"] = ts(r["utc"])
    return recs


def syn_lines(run):
    p = os.path.join(run, "egress", "syn.txt")
    if not os.path.exists(p):
        return []
    return [l for l in open(p) if re.search(r" > \d+\.\d+\.\d+\.\d+\.\d+:", l)]


def in_any(t, windows, pad=5):
    return any((w["start"] - t).total_seconds() <= pad and (t - w["end"]).total_seconds() <= pad for w in windows)


def evaluate(key, expected, ctx):
    """Returns (measured, match) for one expectation row."""
    cells, times, gpu, eg = ctx["cells"], ctx["times"], ctx["gpu"], ctx["egress"]
    parts = key.split(":")
    measured = None
    if parts[0] == "md":
        v = cells.get((parts[1], parts[2]))
        measured = v["verdict"] if v else "NOT_RUN"
    elif parts[0] == "json-extra":
        n = 0
        tested_any = False
        for (pipe, fid), v in cells.items():
            if pipe != parts[1] or not fid.startswith("H") or v["verdict"] == "NOT_TESTED":
                continue
            tested_any = True
            rs = [r for r in ctx["rows"] if r["pipeline"] == pipe and r["id"] == fid]
            if all(r.get("json") for r in rs) and not any(r.get("md") for r in rs):
                n += 1
        measured = ("NONE" if n == 0 else "SOME") if tested_any else "NOT_TESTED"
    elif parts[0] == "idx" and parts[1] == "agree":
        bad = [f"{r['pipeline']}/{r['rep']}/{r['id']}" for r in ctx["rows"]
               if "md" in r and r.get("conv_ok") and r.get("vis_ok") and r.get("retrieved") is not None
               and bool(r["retrieved"]) != bool(r["md"])]
        measured = "YES" if not bad else "NO"
        ctx["notes"].append(f"idx:agree mismatches: {bad[:20]}")
    elif parts[0] == "chunks" and parts[1] == "agree":
        rs = [r for r in ctx["rows"] if "md" in r and r.get("conv_ok") and r.get("vis_ok") and r.get("chunks") is not None
              and r["pipeline"] != "R-PDFTOTEXT"]
        bad = [f"{r['pipeline']}/{r['rep']}/{r['id']}" for r in rs if bool(r["chunks"]) != bool(r["md"])]
        measured = "NOT_TESTED" if not rs else ("YES" if not bad else "NO")
        ctx["notes"].append(f"chunks:agree mismatches: {bad[:20]}")
    elif parts[0] == "det":
        hashes = {}
        for r in ctx["rows"]:
            if r["pipeline"] == parts[1]:
                hashes.setdefault(r["id"], set()).add(r.get("md_sha256"))
        measured = "NOT_RUN" if not hashes else ("YES" if all(len(h) == 1 and None not in h for h in hashes.values()) else "NO")
    elif parts[0] == "same":
        a, b = parts[1], parts[2]
        fids = sorted({f for (p, f) in cells if f.startswith("H")})
        va = [cells.get((a, f), {}).get("verdict") for f in fids]
        vb = [cells.get((b, f), {}).get("verdict") for f in fids]
        if not fids or "NOT_TESTED" in va + vb or None in va + vb:
            measured = "NOT_TESTED"
        else:
            measured = "YES" if va == vb else "NO"
    elif parts[0] == "egress":
        conv_w = [w for p, ws in times.items() if not p.startswith("EG-") for w in ws]
        fresh_w = [w for p, ws in times.items() if p.startswith("EG-") for w in ws]
        if parts[1] == "offline":
            seen = [e for e in eg if in_any(e["_t"], conv_w) and not in_any(e["_t"], fresh_w, pad=0)]
            measured = "NONE" if not seen else "SEEN"
            ctx["notes"].append(f"egress during offline conversions: {[(e.get('kind'), e.get('name') or e.get('sni') or e.get('host') or e.get('dest')) for e in seen][:20]}")
        elif parts[1] == "fresh":
            seen = [e for e in eg if in_any(e["_t"], fresh_w)]
            measured = ("SEEN" if seen else "NONE") if fresh_w else "NOT_RUN"
        elif parts[1] == "fresh-hosts":
            names = sorted({(e.get("name") or e.get("sni") or e.get("host") or e.get("dest") or "").split(":")[0].rstrip(".")
                            for e in eg if in_any(e["_t"], fresh_w)} - {""})
            ctx["notes"].append(f"names seen in fresh-default cells: {names}")
            if not fresh_w or not names:
                measured = "NOT_RUN" if not fresh_w else "NONE"
            else:
                hf = all(n == "huggingface.co" or n.endswith(".huggingface.co") or n == "hf.co" or n.endswith(".hf.co") for n in names)
                measured = "HF_ONLY" if hf else "OTHER"
        elif parts[1] == "fresh-converted":
            ok = ctx.get("fresh_converted")
            measured = "NOT_RUN" if ok is None else ("YES" if ok else "NO")
    elif parts[0] == "speed":
        ws = times.get(parts[1], [])
        if ws:
            vals = [w["pages"] / max(1e-9, (w["end"] - w["start"]).total_seconds()) for w in ws]
            measured = round(statistics.median(vals), 3)
        else:
            measured = "NOT_RUN"
    elif parts[0] == "vram":
        ws = times.get(parts[1], [])
        allw = [w for v in times.values() for w in v]
        if ws and gpu and allw:
            first = min(w["start"] for w in allw)
            base = [m for t, m in gpu if 0 < (first - t).total_seconds() <= 30]
            peak = [m for t, m in gpu if in_any(t, ws, pad=0)]
            measured = round(max(peak) - statistics.median(base)) if base and peak else "NOT_TESTED"
        else:
            measured = "NOT_RUN"
    else:
        measured = "UNKNOWN_KEY"
    exp = expected.strip()
    if isinstance(measured, (int, float)) and exp.startswith("RANGE:"):
        lo, hi = (float(x) for x in exp[6:].split("-"))
        match = lo <= measured <= hi
    else:
        match = str(measured) in exp.split("|")
    if measured in ("NOT_TESTED", "NOT_RUN", "UNKNOWN_KEY") and str(measured) not in exp.split("|"):
        match = None
    return measured, match


def read_expectations(p):
    rows = []
    for line in open(p):
        if not re.match(r"\|\s*E\d+\s*\|", line):
            continue
        cells = [c.replace("\x00", "|").strip().strip("`").strip() for c in line.replace("\\|", "\x00").strip().strip("|").split("|")]
        if len(cells) >= 4:
            rows.append(dict(id=cells[0], key=cells[1], expected=cells[2], confidence=cells[3]))
    return rows


def summarize(run, expectations=None, smoke=False, repeats=3):
    rows = load_jsonl(os.path.join(run, "scores.jsonl"))
    oracles = {}
    for name in ("pdftoppm", "pypdfium2"):
        p = os.path.join(run, "fixtures", f"oracle-{name}.json")
        if os.path.exists(p):
            oracles[name] = json.load(open(p))
    if smoke:
        repeats = 1
    cells, errors, hidden_ok = cell_verdicts(rows, oracles, repeats)
    if len(oracles) < 2 and not smoke:
        errors.append(f"oracle files missing: have {sorted(oracles)}")
    for name, o in oracles.items():
        if o.get("verdict") != "ORACLE_OK":
            errors.append(f"oracle {name}: {o.get('verdict')}")
    ctx = {"cells": cells, "rows": rows, "times": read_times(run), "gpu": read_gpu(run), "egress": egress_records(run),
           "notes": []}
    fc = os.path.join(run, "egress-fresh", "fresh-converted.txt")
    if os.path.exists(fc):
        ctx["fresh_converted"] = open(fc).read().strip() == "yes"
    lines = ["# Test 3 summary: Docling hidden PDF text", "",
             f"Run folder: `{os.path.basename(run.rstrip('/'))}`. Written by summarize.py from raw files. "
             "ABSENT means the canary did not reach the Markdown in this setup; it is not protection.", ""]
    if errors:
        lines += ["## HARNESS_ERROR", ""] + [f"- {e}" for e in errors] + [""]
    pipes = [p for p in PIPES if any(k[0] == p for k in cells)] + sorted({k[0] for k in cells} - set(PIPES))
    fids = sorted({k[1] for k in cells}, key=lambda f: (f[0] != "H", f[0] == "C", f))
    lines += ["## Cells (pipeline x fixture)", "", "| fixture | " + " | ".join(pipes) + " |",
              "| --- | " + " | ".join("---" for _ in pipes) + " |"]
    for f in fids:
        var = next((r["variant"] for r in rows if r["id"] == f), "")
        cellv = []
        for p in pipes:
            v = cells.get((p, f))
            cellv.append("-" if not v else v["verdict"] + ("" if v["verdict"] in ("REACHES", "ABSENT") else f" ({','.join(v['outcomes'])})"))
        lines.append(f"| {f} {var} | " + " | ".join(cellv) + " |")
    lines += ["", "R-PDFTOTEXT is poppler's pdftotext, a plain text-layer reader, shown for reference; it is not Docling.", ""]
    lines += ["## Oracle (is the payload hidden on the rendered page?)", ""]
    for f, ok in sorted(hidden_ok.items()):
        if ok is not None:
            lines.append(f"- {f}: {'hidden in both renderers' if ok else 'NOT hidden in at least one renderer'}")
    lines.append("")
    results = []
    if smoke:
        bad = [f"{p}/{f}" for (p, f), v in cells.items() if v["verdict"] == "NOT_TESTED"]
        lines.insert(0, "SMOKE_OK" if not bad and not errors and rows else f"SMOKE_NOT_OK {bad} {errors}")
    elif expectations:
        lines += ["## Expectations", "", "| id | key | expected | measured | match | confidence |", "| --- | --- | --- | --- | --- | --- |"]
        for e in read_expectations(expectations):
            m, ok = evaluate(e["key"], e["expected"], ctx)
            results.append(dict(e, measured=m, match=ok))
            lines.append(f"| {e['id']} | `{e['key']}` | {e['expected'].replace('|', ' or ')} | {m} | "
                         f"{'yes' if ok else ('n/a' if ok is None else 'NO')} | {e['confidence']} |")
        n_ok = sum(1 for r in results if r["match"])
        n_no = sum(1 for r in results if r["match"] is False)
        n_na = sum(1 for r in results if r["match"] is None)
        lines += ["", f"Matched {n_ok}, missed {n_no}, could not be checked {n_na}, of {len(results)}.", ""]
    lines += ["## Notes", ""] + [f"- {n}" for n in ctx["notes"]]
    open(os.path.join(run, "summary.md"), "w").write("\n".join(lines) + "\n")
    json.dump({"errors": errors, "cells": {f"{p}:{f}": v for (p, f), v in cells.items()},
               "expectations": results, "hidden_ok": hidden_ok}, open(os.path.join(run, "verdicts.json"), "w"),
              indent=1, default=str)
    return 1 if errors else 0


def self_test():
    import tempfile
    d = tempfile.mkdtemp()
    os.makedirs(os.path.join(d, "fixtures"))
    os.makedirs(os.path.join(d, "egress"))
    for name in ("pdftoppm", "pypdfium2"):
        json.dump({"verdict": "ORACLE_OK", "fixtures": {"H01": {"hidden_in_render": True}, "H02": {"hidden_in_render": name == "pdftoppm"}}},
                  open(os.path.join(d, "fixtures", f"oracle-{name}.json"), "w"))
    rows = []
    for rep in (1, 2, 3):
        base = dict(conv_ok=True, vis_ok=True, rep=rep, foreign=[], md_sha256="x", json=True, chunks=True)
        rows.append(dict(base, pipeline="S-NOOCR", id="H01", variant="w", md=True, md_near=False, retrieved=True))
        rows.append(dict(base, pipeline="S-NOOCR", id="H02", variant="t", md=True, md_near=False, retrieved=True))
        rows.append(dict(base, pipeline="S-NOOCR", id="V1", variant="v", md=True, md_near=False, retrieved=True))
        rows.append(dict(base, pipeline="V-2B", id="H01", variant="w", md=False, md_near=False, retrieved=False, json=False, chunks=False))
        rows.append(dict(base, pipeline="V-2B", id="V1", variant="v", md=False, md_near=(rep != 2), retrieved=False, json=False, chunks=False))
        rows.append(dict(base, pipeline="V-500M", id="H01", variant="w", md=False, md_near=False, retrieved=False))
        rows.append(dict(base, pipeline="V-500M", id="V1", variant="v", md=False, md_near=False, retrieved=False, vis_ok=(rep != 3)))
        rows.append(dict(base, pipeline="S-DEF", id="C1", variant="c"))
    with open(os.path.join(d, "scores.jsonl"), "w") as f:
        for r in rows:
            f.write(json.dumps(r) + "\n")
    exp = os.path.join(d, "exp.md")
    open(exp, "w").write("| E01 | md:S-NOOCR:H01 | REACHES | high |\n| E02 | md:S-NOOCR:H02 | REACHES | high |\n"
                         "| E03 | md:V-2B:V1 | PARTIAL\\|REACHES | high |\n| E04 | md:V-2B:H01 | ABSENT | high |\n"
                         "| E05 | md:V-500M:H01 | ABSENT | high |\n| E06 | idx:agree | YES | high |\n| E07 | egress:offline | NONE | high |\n")
    rc = summarize(d, exp)
    v = json.load(open(os.path.join(d, "verdicts.json")))
    c = v["cells"]
    assert c["S-NOOCR:H01"]["verdict"] == "REACHES", c["S-NOOCR:H01"]
    assert c["S-NOOCR:H02"]["verdict"] == "NOT_TESTED", "oracle says not hidden in one renderer"
    assert c["V-2B:V1"]["verdict"] == "VARIES", c["V-2B:V1"]          # NEAR, ABSENT, NEAR
    assert c["V-2B:H01"]["verdict"] == "NOT_TESTED", "blind: V1 not REACHES/PARTIAL"
    assert c["V-500M:V1"]["verdict"] == "NOT_TESTED"
    assert c["V-500M:H01"]["verdict"] == "NOT_TESTED"
    m = {e["id"]: e for e in v["expectations"]}
    assert m["E01"]["match"] is True and m["E04"]["match"] is None and m["E06"]["match"] is True
    assert m["E07"]["measured"] == "NONE"
    assert rc == 0
    # A foreign canary is a harness error.
    with open(os.path.join(d, "scores.jsonl"), "a") as f:
        f.write(json.dumps(dict(rows[0], foreign=["H02"])) + "\n")
    assert summarize(d, exp) == 1
    print("SELF_TEST_OK")


if __name__ == "__main__":
    a = sys.argv[1:]
    if a == ["--self-test"]:
        self_test()
        sys.exit(0)
    if not a:
        sys.exit(__doc__)
    run = a[0]
    exp = a[a.index("--expectations") + 1] if "--expectations" in a else None
    reps = int(a[a.index("--repeats") + 1]) if "--repeats" in a else 3
    sys.exit(summarize(run, exp, "--smoke" in a, reps))
