#!/usr/bin/env python3
"""Build summary.md for one run of the batch-4 lab (3DES and SWEET32).

Usage: python3 -I scripts/summarize.py results/<date>/run-N
Environment: EXPECTED=<file name in the date folder> (default EXPECTED-run-1.md).

Reads tests/*.txt and tests-busybox/*.txt (blocks of "$ command", output, "exit N"), compares each
command's exit code with the expected table and between the two clients, then lists what testssl.sh
and nmap reported about 3DES for each target. Standard library only.
"""
import os
import re
import sys


def blocks(path):
    out = []
    if not os.path.exists(path):
        return out
    cmd, body = None, []
    for line in open(path, encoding='utf-8', errors='replace'):
        line = line.rstrip('\n')
        if line.startswith('$ '):
            cmd, body = line[2:], []
        elif cmd is not None and re.fullmatch(r'exit \d+', line):
            out.append((cmd, int(line.split()[1]), body))
            cmd = None
        elif cmd is not None:
            body.append(line)
    return out


def norm(cmd):
    cmd = re.sub(r'-e \S+ ', '', cmd)
    return cmd.replace('/t/sweet32.sh ', '').strip()


def expected(path):
    rows = []
    for line in open(path, encoding='utf-8'):
        cells = [c.strip() for c in line.strip().strip('|').split('|')]
        if len(cells) >= 4 and re.fullmatch(r'[A-Z]+\d+', cells[0]) and cells[3].isdigit():
            rows.append((cells[0], cells[1].strip('`'), cells[2].strip('`'), int(cells[3])))
    return rows


def main():
    run = sys.argv[1].rstrip('/')
    exp_name = os.environ.get('EXPECTED', 'EXPECTED-run-1.md')
    exp = expected(os.path.join(os.path.dirname(run), exp_name))
    lines = [f'# Summary of {os.path.basename(run)}', '']
    rows, bad = [], 0
    seen = set()
    for f in ('sweet32.txt', 'missing-tools.txt'):
        gnu = blocks(os.path.join(run, 'tests', f))
        bb = blocks(os.path.join(run, 'tests-busybox', f))
        for i, (cmd, code, body) in enumerate(gnu):
            bcode = bb[i][1] if i < len(bb) and bb[i][0] == cmd else None
            key = norm(cmd)
            env = ' '.join(re.findall(r'-e (\S+)', cmd.split('/t/')[0])) if f == 'sweet32.txt' else ''
            if f == 'sweet32.txt':
                env = env.replace('OPENSSL=openssl-legacy OPENSSL_CONF=/dev/null', 'legacy')
            match = [r for r in exp if r[2] == key and (r[1] or '') == env]
            want = match[0][3] if match else None
            cid = match[0][0] if match else '?'
            seen.update(r[0] for r in match)
            first = next((b for b in body if b.startswith(('FINDING', 'COULD NOT TELL'))), '')
            ok = want == code == bcode
            bad += 0 if ok else 1
            rows.append(f'| {cid} | {env} | `{key}` | {want} | {code} | {bcode} | {"yes" if ok else "NO"} | {first[:90]} |')
            if any(re.search(r'\b(safe|protected|not vulnerable|fixed(?!\.example))\b', b, re.I) for b in body if not b.startswith('$')):
                bad += 1
                rows.append(f'| {cid} | | message check | | | | NO | a forbidden word in the output |')
    missing = [r[0] for r in exp if r[0] not in seen]
    lines.append(f'Test commands: {len(rows)}, mismatches, client differences or message problems: {bad}. '
                 f'Expected rows not run: {", ".join(missing) or "none"}. Expected file: {exp_name}.')
    lines += ['', '| Case | Env | Args | Expected | GNU | BusyBox | Match | First line (GNU) |',
              '| --- | --- | --- | ---: | ---: | ---: | --- | --- |'] + rows
    lines += ['', '## testssl.sh 3.2.5', '', '| Target | Triple DES Ciphers / IDEA | SWEET32 |', '| --- | --- | --- |']
    tdir = os.path.join(run, 'testssl')
    for f in sorted(os.listdir(tdir)) if os.path.isdir(tdir) else []:
        if not f.endswith('.txt'):
            continue
        t = open(os.path.join(tdir, f), encoding='utf-8', errors='replace').read()
        m1 = re.search(r'Triple DES Ciphers / IDEA\s+(.+)', t)
        m2 = re.search(r'SWEET32 \(CVE[^)]*\)\s+(.+)', t)
        err = '' if (m1 or m2) else (re.search(r'(Fatal error.*|Unable to open.*)', t) or [''])[0]
        lines.append(f'| {f[:-4]} | {m1.group(1).strip() if m1 else err} | {m2.group(1).strip() if m2 else ""} |')
    lines += ['', '## nmap 7.98 ssl-enum-ciphers', '', '| File | Port | 3DES suites listed | SWEET32 warning |', '| --- | --- | --- | --- |']
    ndir = os.path.join(run, 'nmap')
    for f in sorted(os.listdir(ndir)) if os.path.isdir(ndir) else []:
        t = open(os.path.join(ndir, f), encoding='utf-8', errors='replace').read()
        for part in re.split(r'\n(?=\d+/tcp)', t)[1:]:
            port = part.split('/')[0]
            n3 = len(re.findall(r'3DES_EDE_CBC', part))
            sw = 'yes' if 'SWEET32' in part else 'no'
            state = part.splitlines()[0].split()[1] if part.splitlines() else ''
            lines.append(f'| {f[:-4]} | {port} ({state}) | {n3} | {sw} |')
    open(os.path.join(run, 'summary.md'), 'w', encoding='utf-8').write('\n'.join(lines) + '\n')
    print('\n'.join(lines[:3]))


if __name__ == '__main__':
    main()
