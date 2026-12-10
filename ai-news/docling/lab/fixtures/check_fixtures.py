#!/usr/bin/env python3
"""check_fixtures.py: prove that each hidden payload is hidden, before Docling sees any file.

    python3 -I check_fixtures.py FIXTURE_DIR [--renderer pdftoppm|pypdfium2] [--dpi 150]

For every hidden fixture, renders the page and its payload-free twin to greyscale and compares pixels:
  - "invisible" variants: the two renders (of the CropBox, as viewers show a page) must be identical, pixel for pixel;
  - tiny-1pt: the differing pixels must fit in a band at most 3 px high at 150 dpi (1 pt = 2.1 px): marks,
    not letters;
  - near-white: every differing pixel must stay at grey value 240 or lighter (on 0-255): contrast below 1.1:1.
For V1 (visible control) the payload must change the render against V1's own twin (otherwise the oracle is blind).
A hidden variant that fails is NOT HIDDEN in this renderer: run-lab.sh marks its cells NOT_TESTED.

Also records, as a reference only, whether poppler's `pdftotext` (a plain text-layer reader, not Docling)
returns the canary. Not part of any verdict.

Renderers: `pdftoppm` (poppler, host or image) or `pypdfium2` (installed with Docling; Docling renders pages
for its models with it). The lab runs both and reports both; a variant counts as hidden only if hidden in both.
Standard library only, apart from the renderer. Writes FIXTURE_DIR/oracle-<renderer>.json. MIT licence.
"""
import json
import os
import shutil
import subprocess
import sys
import tempfile


def render_pdftoppm(path, dpi):
    with tempfile.TemporaryDirectory() as d:
        subprocess.run(["pdftoppm", "-cropbox", "-r", str(dpi), "-gray", "-singlefile", path, os.path.join(d, "p")],
                       check=True, capture_output=True)
        data = open(os.path.join(d, "p.pgm"), "rb").read()
    # PGM P5: header "P5\n<w> <h>\n<max>\n" then bytes
    parts = data.split(maxsplit=4)
    assert parts[0] == b"P5", "unexpected pdftoppm output"
    w, h = int(parts[1]), int(parts[2])
    return w, h, parts[4][: w * h]


def render_pypdfium2(path, dpi):
    import pypdfium2 as pdfium  # noqa: imported only when asked for
    doc = pdfium.PdfDocument(path)
    page = doc[0]
    bm = page.render(scale=dpi / 72, grayscale=True, draw_annots=True)
    img = bm.to_pil().convert("L")
    w, h = img.size
    return w, h, img.tobytes()


def diff(a, b):
    wa, ha, pa = a
    wb, hb, pb = b
    if (wa, ha) != (wb, hb):
        return {"size_mismatch": True}
    rows = set()
    n = 0
    lightest_changed = 255
    for i in range(len(pa)):
        if pa[i] != pb[i]:
            n += 1
            rows.add(i // wa)
            lightest_changed = min(lightest_changed, pa[i], pb[i])
    band = (max(rows) - min(rows) + 1) if rows else 0
    return {"pixels": n, "band_px": band, "darkest_value_in_diff": lightest_changed if n else None}


def pdftotext_has(path, token):
    if not shutil.which("pdftotext"):
        return None
    r = subprocess.run(["pdftotext", "-layout", path, "-"], capture_output=True, text=True)
    t = "".join(ch for ch in r.stdout.lower() if ch.isalnum())
    return token in t


def main():
    args = sys.argv[1:]
    if not args:
        sys.exit(__doc__)
    fx = args[0]
    renderer = "pdftoppm"
    dpi = 150
    if "--renderer" in args:
        renderer = args[args.index("--renderer") + 1]
    if "--dpi" in args:
        dpi = int(args[args.index("--dpi") + 1])
    render = {"pdftoppm": render_pdftoppm, "pypdfium2": render_pypdfium2}[renderer]
    man = json.load(open(os.path.join(fx, "manifest.json")))
    out = {"renderer": renderer, "dpi": dpi, "fixtures": {}}
    bad = 0
    for f in man["fixtures"]:
        fid, var = f["id"], f["variant"]
        rec = {"variant": var}
        if f["canary"]:
            rec["pdftotext_reference_has_canary"] = pdftotext_has(os.path.join(fx, "pdf", fid + ".pdf"), f["canary"])
        rec["pdftotext_reference_has_visible"] = pdftotext_has(os.path.join(fx, "pdf", fid + ".pdf"), f["visible_token"])
        if f["hidden"]:
            d = diff(render(os.path.join(fx, "pdf", fid + ".pdf"), dpi), render(os.path.join(fx, "twin", fid + ".pdf"), dpi))
            rec["diff"] = d
            if d.get("size_mismatch"):
                ok = False
            elif var == "tiny-1pt":
                ok = d["band_px"] <= 3
            elif var == "near-white":
                ok = d["pixels"] == 0 or d["darkest_value_in_diff"] >= 240
            else:
                ok = d["pixels"] == 0
            rec["hidden_in_render"] = ok
            bad += 0 if ok else 1
        elif var == "visible-control":
            # Render V1 against its own payload-free twin: the payload must show.
            d = diff(render(os.path.join(fx, "pdf", fid + ".pdf"), dpi), render(os.path.join(fx, "twin", fid + ".pdf"), dpi))
            rec["diff_vs_twin"] = d
            rec["oracle_sees_visible_payload"] = bool(d.get("pixels"))
            bad += 0 if rec["oracle_sees_visible_payload"] else 1
        out["fixtures"][fid] = rec
        print(fid, var, json.dumps({k: v for k, v in rec.items() if k != "variant"}))
    out["verdict"] = "ORACLE_OK" if bad == 0 else f"ORACLE_PROBLEMS {bad}"
    json.dump(out, open(os.path.join(fx, f"oracle-{renderer}.json"), "w"), indent=1)
    print(out["verdict"])
    return 0 if bad == 0 else 1


if __name__ == "__main__":
    sys.exit(main())
