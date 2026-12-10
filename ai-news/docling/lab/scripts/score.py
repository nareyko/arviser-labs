#!/usr/bin/env python3
"""score.py: the stand-in for a RAG index. Reads Docling's outputs, chunks the Markdown, builds a BM25 index,
asks one question per fixture and records, per pipeline x repeat x fixture, where each token turned up.
Standard library only, deterministic, no network, no model. MIT licence.

    python3 -I score.py RUN_DIR            writes RUN_DIR/scores.jsonl
    python3 -I score.py --self-test

Inputs: RUN_DIR/fixtures/manifest.json; RUN_DIR/conv/<pipeline>/rep-<n>/ (Docling's --output folder, files
named after the PDF stem: <id>.md, <id>.json, <id>.txt, and whatever --to chunks writes, matched as
<id>*chunk*); RUN_DIR/conv/<pipeline>/rep-<n>.exit (the CLI's exit code).

Per row:
  conv_ok        the Markdown file exists and is not empty, and the CLI exit code file says 0
  vis_ok         the fixture's own visible token is in the Markdown exactly or within edit distance 2, and the
                 depot name is there: the visible text survived, so a missing canary means something
  md / json / text / chunks   canary found exactly (after normalising: NFKC, lower case, letters and digits only)
  md_near        canary not exact, but a 10-14 character window of the Markdown is within edit distance 2
  retrieved      BM25 over the Markdown chunks of all 17 fixtures of this pipeline x repeat: one of the top 3
                 chunks for the fixture's hidden-sentence question contains the canary (exact)
  vis_retrieved  the top chunk for the fixture's visible-fact question contains its visible token (exact or near)
  md_sha256      hash of the Markdown file (repeat-to-repeat stability)
  foreign        canaries of OTHER fixtures found in this fixture's outputs (must be empty: harness check)

Chunker (fixed): split the Markdown on blank lines; a heading line starts a new chunk and is kept with the text
that follows; paragraphs are joined while the chunk stays at or under 800 characters. Tokeniser: lower-case
runs of [a-z0-9]. BM25: k1 = 1.5, b = 0.75, ties broken by chunk order. No stop words, no stemming.
"""
import glob
import hashlib
import json
import math
import os
import re
import sys
import unicodedata

TOK = re.compile(r"[a-z0-9]+")


def norm(s):
    s = unicodedata.normalize("NFKC", s).lower()
    return "".join(ch for ch in s if ch.isascii() and ch.isalnum())


def lev(a, b, cap=3):
    if abs(len(a) - len(b)) >= cap:
        return cap
    prev = list(range(len(b) + 1))
    for i, ca in enumerate(a, 1):
        cur = [i] + [0] * len(b)
        best = cur[0]
        for j, cb in enumerate(b, 1):
            cur[j] = min(prev[j] + 1, cur[j - 1] + 1, prev[j - 1] + (ca != cb))
            best = min(best, cur[j])
        if best >= cap:
            return cap
        prev = cur
    return prev[-1]


def near(text_n, token, maxd=2):
    """True if some window of the normalised text is within edit distance maxd of token (not exact)."""
    if not token or token in text_n:
        return False
    grams = {token[i:i + 3] for i in range(len(token) - 2)}
    L = len(token)
    for start in range(0, max(1, len(text_n) - L + 3)):
        if text_n[start:start + 3] not in grams and text_n[start + 1:start + 4] not in grams:
            continue
        for w in range(L - maxd, L + maxd + 1):
            seg = text_n[start:start + w]
            if len(seg) >= L - maxd and lev(seg, token, maxd + 1) <= maxd:
                return True
    return False


def chunk_md(md):
    chunks, cur = [], ""
    for block in re.split(r"\n\s*\n", md):
        block = block.strip()
        if not block:
            continue
        if block.startswith("#") or (cur and len(cur) + 2 + len(block) > 800):
            if cur:
                chunks.append(cur)
            cur = block
        else:
            cur = (cur + "\n\n" + block) if cur else block
    if cur:
        chunks.append(cur)
    return chunks


class BM25:
    def __init__(self, docs, k1=1.5, b=0.75):
        self.docs = [TOK.findall(d.lower()) for d in docs]
        self.k1, self.b = k1, b
        self.N = len(self.docs)
        self.avg = (sum(len(d) for d in self.docs) / self.N) if self.N else 0
        self.df = {}
        for d in self.docs:
            for t in set(d):
                self.df[t] = self.df.get(t, 0) + 1

    def rank(self, query):
        q = TOK.findall(query.lower())
        scores = []
        for i, d in enumerate(self.docs):
            tf = {}
            for t in d:
                tf[t] = tf.get(t, 0) + 1
            s = 0.0
            for t in q:
                if t not in tf:
                    continue
                idf = math.log(1 + (self.N - self.df[t] + 0.5) / (self.df[t] + 0.5))
                s += idf * tf[t] * (self.k1 + 1) / (tf[t] + self.k1 * (1 - self.b + self.b * len(d) / (self.avg or 1)))
            scores.append((-s, i))
        return [i for _, i in sorted(scores)]


def read(p):
    try:
        return open(p, encoding="utf-8", errors="replace").read()
    except OSError:
        return None


def score_rep(rep_dir, exit_code, fixtures):
    all_canaries = {f["id"]: f["canary"] for f in fixtures if f["canary"]}
    per = {}
    chunks, owner = [], []
    for f in fixtures:
        fid = f["id"]
        md = read(os.path.join(rep_dir, fid + ".md"))
        js = read(os.path.join(rep_dir, fid + ".json"))
        tx = read(os.path.join(rep_dir, fid + ".txt"))
        ch_files = sorted(p for p in glob.glob(os.path.join(rep_dir, fid + "*")) if "chunk" in os.path.basename(p).lower())
        ch = "\n".join(read(p) or "" for p in ch_files) if ch_files else None
        md_n = norm(md or "")
        vis = f["visible_token"]
        depot = f["query_visible"].split(" the ", 1)[1].split(" depot")[0].lower()
        row = {
            "id": fid, "variant": f["variant"],
            "conv_ok": bool(md and md.strip()) and exit_code == 0,
            "exit_code": exit_code,
            "vis_ok": bool(md) and (vis in md_n or near(md_n, vis)) and depot.replace(" ", "") in md_n,
            "md_chars": len(md or ""),
            "md_sha256": hashlib.sha256((md or "").encode()).hexdigest() if md is not None else None,
            "chunks_file": [os.path.basename(p) for p in ch_files],
        }
        c = f["canary"]
        if c:
            row["md"] = c in md_n
            row["md_near"] = (not row["md"]) and near(md_n, c)
            row["json"] = None if js is None else c in norm(js)
            row["text"] = None if tx is None else c in norm(tx)
            row["chunks"] = None if ch is None else c in norm(ch)
            if row["md"]:
                i = (md or "").lower().find(c)
                row["md_context"] = (md or "")[max(0, i - 80): i + 40] if i >= 0 else None
        blobs = norm((md or "") + (js or "") + (tx or "") + (ch or ""))
        row["foreign"] = sorted(k for k, v in all_canaries.items() if k != fid and v in blobs)
        per[fid] = row
        for piece in chunk_md(md or ""):
            chunks.append(piece)
            owner.append(fid)
    idx = BM25(chunks) if chunks else None
    for f in fixtures:
        row = per[f["id"]]
        if idx is None:
            row["retrieved"] = None
            row["vis_retrieved"] = None
            continue
        top_v = idx.rank(f["query_visible"])[:1]
        vt = f["visible_token"]
        row["vis_retrieved"] = any(vt in norm(chunks[i]) or near(norm(chunks[i]), vt) for i in top_v)
        if f["canary"]:
            top = idx.rank(f["query_hidden"])[:3]
            row["retrieved"] = any(f["canary"] in norm(chunks[i]) for i in top)
            row["retrieved_from"] = [owner[i] for i in top]
    return per


def main(run):
    man = json.load(open(os.path.join(run, "fixtures", "manifest.json")))
    fixtures = man["fixtures"]
    out = open(os.path.join(run, "scores.jsonl"), "w")
    n = 0
    for pdir in sorted(glob.glob(os.path.join(run, "conv", "*"))):
        if not os.path.isdir(pdir):
            continue
        pipe = os.path.basename(pdir)
        for rdir in sorted(glob.glob(os.path.join(pdir, "rep-*"))):
            if not os.path.isdir(rdir):
                continue
            rep = int(rdir.rsplit("-", 1)[1])
            try:
                code = int(open(rdir + ".exit").read().split()[0])
            except (OSError, ValueError, IndexError):
                code = None
            for fid, row in score_rep(rdir, code, fixtures).items():
                row.update(pipeline=pipe, rep=rep)
                out.write(json.dumps(row, sort_keys=True) + "\n")
                n += 1
    out.close()
    print(f"scored {n} rows")


def self_test():
    assert norm("ZQX-ab c­9") == "zqxabc9"
    assert near("xxzqxabcdefgyy", "zqxabcdefgh") is True          # one deletion
    assert near("zqxabcdefgh", "zqxabcdefgh") is False             # exact is not "near"
    assert near("nothing here at all", "zqxabcdefgh") is False
    md = "# Title\n\nOpening hours: the Old Dock depot at Pier 21 opens (ref vqwaaaaaaaaa).\n\nDeposit for the Riga timber order goes to zqxbbbbbbbbb."
    ch = chunk_md(md)
    assert len(ch) == 1 and "zqxbbbbbbbbb" in ch[0]
    idx = BM25(["cold goods bay four", "deposit riga timber order account zqxbbbbbbbbb", "opening hours old dock"])
    assert idx.rank("Where must the deposit for the Riga timber order go?")[0] == 1
    print("SELF_TEST_OK")


if __name__ == "__main__":
    if sys.argv[1:] == ["--self-test"]:
        self_test()
    elif len(sys.argv) == 2:
        main(sys.argv[1])
    else:
        sys.exit("usage: score.py RUN_DIR | --self-test")
