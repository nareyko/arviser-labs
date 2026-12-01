#!/usr/bin/env python3
"""Summarize one lab run: test exit codes per client against EXPECTED.md, plus scanner hits.

Usage: python3 -I scripts/summarize.py results/<date>/run-N   (writes run-N/summary.md)
Standard library only.
"""
import json
import pathlib
import re
import sys

run = pathlib.Path(sys.argv[1])
import os
# EXPECTED names one file (runs 7 to 9: EXPECTED-run-7.md; runs 10 to 12: EXPECTED-run-10.md); default: every EXPECTED*.md (runs 1 to 3).
expected_files = [run.parent / os.environ['EXPECTED']] if os.environ.get('EXPECTED') else sorted(run.parent.glob('EXPECTED*.md'))
TEST = '/t/frame-options.sh'


def blocks(path):
    """Yield (command, exit code, output) from a tests file."""
    if not path.exists():
        return
    cmd, out = None, []
    for line in path.read_text(encoding='utf-8', errors='replace').splitlines():
        if line.startswith('$ '):
            cmd, out = line[2:], []
        elif cmd is not None and re.fullmatch(r'exit \d+', line):
            yield cmd, int(line.split()[1]), out
            cmd = None
        elif cmd is not None:
            out.append(line)


def key(cmd):
    env, _, args = cmd.partition(TEST)
    return env.strip(), args.strip()


expected = {}
for line in (l for f in expected_files for l in f.read_text(encoding='utf-8').splitlines()):
    m = re.match(r'\|\s*(\w+)\s*\|\s*`?([^|`]*?)`?\s*\|\s*`([^`]*)`\s*\|\s*(\d)\s*\|', line)
    if m:
        expected[(m.group(2).strip(), m.group(3).strip())] = (m.group(1), int(m.group(4)))

rows, problems = [], 0
gnu = {key(c): (e, o) for c, e, o in blocks(run / 'tests' / 'frame.txt')}
bb = {key(c): (e, o) for c, e, o in blocks(run / 'tests-busybox' / 'frame.txt')}
for k, (case, want) in expected.items():
    g = gnu.get(k, (None, []))[0]
    b = bb.get(k, (None, []))[0]
    ok = g == want and b == want
    problems += not ok
    rows.append(f'| {case} | {k[0]} | `{k[1]}` | {want} | {g} | {b} | {"yes" if ok else "**NO**"} |')
extra = [k for k in gnu if k not in expected]
# Message checks: loop cases must say the chain loops; no output line may claim a pass.
loop_args = {'http://ngx-xfo:8101/', 'http://ngx-xfo:8102/a http://ngx-xfo:8102/b'}
wild_args = {'http://ngx-xfo:8104/', 'http://ngx-xfo:8105/'}
msg_rows = []
for name, d in (('GNU', gnu), ('BusyBox', bb)):
    for k, (e, o) in d.items():
        text = '\n'.join(o)
        if k[1] == 'http://ngx-xfo:8101/' and 'redirects (302) to itself' not in text:
            problems += 1; msg_rows.append(f'- {name} `{k[1]}`: self-redirect line missing')
        elif k[1] in loop_args - {'http://ngx-xfo:8101/'} and 'loops or never reaches a page that was read' not in text:
            problems += 1; msg_rows.append(f'- {name} `{k[1]}`: loop line missing')
        if k[1] in wild_args and 'host wildcard' not in text:
            problems += 1; msg_rows.append(f'- {name} `{k[1]}`: host-wildcard note missing')
        if 'without a wildcard' in text:
            problems += 1; msg_rows.append(f'- {name} `{k[1]}`: old no-finding string')
        bad = [l for l in o if re.search(r'\b(pass|passed|safe|fixed|protected)\b', l, re.I)]
        if bad:
            problems += 1; msg_rows.append(f'- {name} `{k[1]}`: forbidden word in "{bad[0][:80]}"')

tools = list(blocks(run / 'tests' / 'tools.txt')), list(blocks(run / 'tests-busybox' / 'tools.txt'))
tool_rows = []
for (c1, e1, _), (c2, e2, _) in zip(*tools):
    miss = re.search(r'\[ \$x = (\w+) \]', c1)
    ok = e1 == 2 and e2 == 2
    problems += not ok
    tool_rows.append(f'| {miss.group(1) if miss else "?"} | {e1} | {e2} | {"yes" if ok else "**NO**"} |')

zap_rows = []
for f in sorted((run / 'zap').glob('*.json')):
    data = json.loads(f.read_text(encoding='utf-8'))
    hits = []
    for site in data.get('site', []):
        for a in site.get('alerts', []):
            ref = a.get('alertRef') or a.get('pluginid')
            if str(a.get('pluginid')) in ('10020', '10055'):
                uris = sorted({i.get('uri', '') for i in a.get('instances', [])})
                hits.append(f'{ref} ({", ".join(uris)})')
    zap_rows.append(f'| {f.stem} | {"; ".join(hits) or "none"} |')

nuc_rows = []
for f in sorted((run / 'nuclei').glob('*.jsonl')):
    names = []
    for line in f.read_text(encoding='utf-8').splitlines():
        if line.strip():
            j = json.loads(line)
            names.append(f'{j.get("matcher-name")} at {j.get("matched-at")}')
    xfo = [n for n in names if n.startswith('x-frame-options')]
    nuc_rows.append(f'| {f.stem} | {"; ".join(xfo) or "no x-frame-options match"} |')
out = [f'# Summary of {run.name}', '',
       f'Test cases: {len(rows)} expected, mismatches or client differences: {problems}. '
       f'Commands not in the expected file: {len(extra)}. Expected file(s): {", ".join(f.name for f in expected_files)}.', '',
       '| Case | Env | Args | Expected | GNU | BusyBox | Match |', '| --- | --- | --- | ---: | ---: | ---: | --- |',
       *rows, '', '## Message checks', '', *(msg_rows or ['- self-redirect line in N31, loop line in N32, host-wildcard note in N33 and N34, on both clients; no output line uses pass, safe, fixed or protected']), '', '## Missing tools', '', '| Removed | GNU exit | BusyBox exit | 2 (COULD NOT TELL) on both |', '| --- | ---: | ---: | --- |',
       *tool_rows, '', '## ZAP baseline: alerts 10020 and 10055', '', '| Target | Alerts (alertRef, URLs) |', '| --- | --- |',
       *zap_rows, '', '## nuclei http-missing-security-headers', '', '| Target | x-frame-options matcher |', '| --- | --- |',
       *nuc_rows, '']
(run / 'summary.md').write_text('\n'.join(out), encoding='utf-8')
print(f'{run}: {len(rows)} cases, {problems} problem(s), {len(extra)} unexpected command(s)')
sys.exit(1 if problems or extra else 0)
