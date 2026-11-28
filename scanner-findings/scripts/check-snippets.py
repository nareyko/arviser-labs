#!/usr/bin/env python3
"""Check that every configuration line the pages print for a lab-tested platform appears in the
lab's targets, so "lab-tested" means the printed snippet ran.

Usage: python3 -I scripts/check-snippets.py <pages-dir>

For each fenced block tagged nginx, apache or js on the five pages, each non-trivial line is
normalised (whitespace collapsed, trailing // comment removed) and must appear as a substring of
a normalised line in the matching target files. Skipped on purpose, and printed:
- lines that only open or close a block ("{", "}", "server {", "location / {");
- placeholder lines ("...");
- upstream addresses (proxy_pass, ProxyPass), which name the lab's own containers;
- blocks under a heading that says "from documentation, not run by us".
Exit 0 when every checked line is found, 1 otherwise.
"""
import pathlib
import re
import sys

LAB = pathlib.Path(__file__).resolve().parent.parent
TARGETS = {
    "nginx": sorted((LAB / "targets/nginx").glob("*.conf")),
    "apache": [LAB / "targets/apache/lab.conf"],
    "js": [LAB / "targets/express/app.js"],
}
PAGES = ["tls-1-0-1-1-enabled.md", "hsts-missing.md", "zap-10098-cross-domain-misconfiguration.md",
         "exposed-git-config.md", "cookie-without-secure-httponly.md"]


def norm(line, kind):
    if kind == "js":
        line = re.sub(r"\s+//\s.*$", "", line)
    return re.sub(r"\s+", " ", line).strip()


def target_lines(kind):
    out = []
    for f in TARGETS[kind]:
        out += [norm(l, kind) for l in f.read_text().splitlines()]
    return out


def main():
    pages = pathlib.Path(sys.argv[1])
    bad = checked = skipped = 0
    for name in PAGES:
        text = (pages / name).read_text()
        heading = ""
        for m in re.finditer(r"(?ms)^(#{2,3} [^\n]*)$|^```(\w+)\n(.*?)^```", text):
            if m.group(1):
                heading = m.group(1)
                continue
            kind, body = m.group(2), m.group(3)
            if kind not in TARGETS:
                continue
            if "not run by us" in heading:
                print(f"skip block  {name} [{heading.strip('# ')}]: documentation only")
                continue
            lines = target_lines(kind)
            for raw in body.splitlines():
                n = norm(raw, kind)
                if not n or n.startswith("#") or n in ("{", "}", "};") or n.endswith("{") and len(n.split()) <= 3 or "..." in n:
                    continue
                if re.match(r"(proxy_pass|ProxyPass)\b", n):
                    skipped += 1
                    print(f"skip line   {name}: {n} (upstream address)")
                    continue
                checked += 1
                if any(n in l for l in lines):
                    continue
                bad += 1
                print(f"NOT IN LAB  {name} [{heading.strip('# ')}]: {n}")
    print(f"{checked} printed lines checked, {bad} not found in the lab targets, {skipped} upstream lines skipped")
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
