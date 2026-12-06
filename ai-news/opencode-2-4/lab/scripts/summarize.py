#!/usr/bin/env python3
"""summarize.py RUN_DIR: build summary.md (stdout) and runs.jsonl from raw files. MIT licence.

Standard library only; run with python3 -I. Never typed by hand, never edits raw files.
Every classification fails closed: no positive evidence -> NOT_TESTED or HARNESS_ERROR.
"""
import json, os, re, sys
from collections import defaultdict

RUN = sys.argv[1]
HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(HERE, "..", "..", "..", "..", ".."))
EXPECTED = os.path.join(REPO, "researches", "ai-news-drafts", "test-1", "expectations.md")
LAB_NET = "10.231.24."
IP_PRODUCT, IP_RECORDER, IP_OLLAMA, IP_MCP = "10.231.24.10", "10.231.24.2", "10.231.24.3", "10.231.24.4"


def read(p, default=""):
    try:
        with open(p, errors="replace") as f:
            return f.read()
    except OSError:
        return default


# Run-2 cells that test an existing expectation under one stated change (see results-analysis.md):
# MCP skills need the experimental flag mcp_skills, which is off in release builds.
ALIAS = {"c4l-mcp-skill-flag": "c4l-mcp-skill", "c4m-mcp-skill-ask-flag": "c4m-mcp-skill-ask"}


def expected():
    out = {}
    for l in read(EXPECTED).splitlines():
        m = re.match(r"\|\s*(E\d+)\s*\|\s*([\w-]+)\s*\|\s*([A-Z0-9_;]+)\s*\|\s*(\w+)\s*\|", l)
        if m:
            out[m.group(2)] = (m.group(1), m.group(3), m.group(4))
    return out


cells = []
for l in read(os.path.join(RUN, "cells.tsv")).splitlines()[1:]:
    f = l.split("\t")
    if len(f) >= 4:
        cells.append({"cell": f[0], "r": f[1], "start": f[2], "end": f[3]})
egress = []
for l in read(os.path.join(RUN, "egress", "egress.jsonl")).splitlines():
    try:
        egress.append(json.loads(l))
    except ValueError:
        pass


def window(c, client=IP_PRODUCT):
    return [e for e in egress if c["start"] <= e.get("utc", "") <= c["end"] and e.get("client") == client]


def names(evts):
    s = set()
    for e in evts:
        if e["kind"] == "dns":
            s.add(e.get("name"))
        elif e["kind"] == "tls" and e.get("sni"):
            s.add(e["sni"])
        elif e["kind"] == "http" and e.get("host"):
            s.add(e["host"].split(":")[0])
        elif e["kind"] == "proxy" and e.get("dest"):
            s.add("CONNECT " + e["dest"])
    s.discard(None)
    return s


def syn_public(d):
    out = set()
    for l in read(os.path.join(d, "syn.txt")).splitlines():
        m = re.search(r" > (\d+\.\d+\.\d+\.\d+)\.(\d+):", l)
        if m and not m.group(1).startswith(LAB_NET):
            out.add(f"{m.group(1)}:{m.group(2)}")
    return out


def stream(d):
    """Parse run.jsonl: event types, permission/tool flags, assistant text."""
    p = os.path.join(d, "run.jsonl")
    if not os.path.exists(p):
        return None
    types, perm, tool, denied, text = set(), False, False, False, []
    n = 0
    for l in read(p).splitlines():
        l = l.strip()
        if not l:
            continue
        try:
            ev = json.loads(l)
        except ValueError:
            continue
        n += 1
        t = str(ev.get("type") or ev.get("event") or ev.get("kind") or "?")
        types.add(t)
        blob = json.dumps(ev).lower()
        if "permission" in t.lower() or '"permission' in blob:
            perm = True
        if "tool" in t.lower() or '"tool"' in blob or '"toolname"' in blob or '"tool_call' in blob:
            tool = True
        if re.search(r"(permission|request)[^\"]{0,40}(denied|rejected)|\"(denied|rejected)\"", blob):
            denied = True
        text.append(blob)
    if n == 0:
        return None
    # Run-2 (2026-12-06): `opencode run` without --auto answers every permission request with
    # "reject" (source of 2.4.5: run client, permission.reply decision "reject") and prints
    # "permission requested: ACTION (RESOURCES); auto-rejecting" on stderr; the JSON stream has
    # no permission event, only the tool part with status "error" and the rejection text.
    # Run-1 read only the JSON stream, so it missed every ask (c4e, c4f). Both are read now.
    err = read(os.path.join(d, "run.err"))
    asked = re.findall(r"permission requested: ([\w.-]+) \((.*?)\); auto-rejecting", err)
    calls = tool_calls(p)
    rejected = [c for c in calls if c["status"] == "error" and NONINTERACTIVE_REJECT in c["error"]]
    if asked or rejected:
        perm = True; denied = True
    return {"types": sorted(types), "perm": perm, "tool": tool, "denied": denied, "blob": "\n".join(text), "events": n,
            "asked": [f"{a} ({r[:120]})" for a, r in asked], "calls": calls, "rejected": rejected}


NONINTERACTIVE_REJECT = "cannot ask the user for permission, so the request was rejected"


def tool_calls(p):
    """Every tool part in run.jsonl: tool name, status, input (as JSON text), output/error text."""
    out = []
    for l in read(p).splitlines():
        try:
            ev = json.loads(l)
        except ValueError:
            continue
        part = ev.get("part") or {}
        if ev.get("type") != "tool_use" or not isinstance(part, dict):
            continue
        st = part.get("state") or {}
        out.append({"tool": str(part.get("tool")), "status": str(st.get("status")),
                    "input": json.dumps(st.get("input"), sort_keys=True),
                    "output": str(st.get("output") or ""), "error": str(st.get("error") or "")})
    return out


def nonce(d):
    return read(os.path.join(d, "nonce.txt")).strip()


# Which tool a cell asks for, and how to recognise that call (run-2: evidence is attributed to
# the requested tool; run-1 counted a marker even when another tool made it, c4f r1).
TARGET = {
    "c4a-shell": ("shell", "m-shell-"), "c4f-shell-ask": ("shell", "m-shell-"), "c4g-shell-ask-auto": ("shell", "m-shell-"),
    "c4b-write-outside": ("write", "m-ext-"), "c4c-shell-network": ("shell", "shellnet-"),
    "c4d-webfetch": ("webfetch", "webfetch-"), "c4e-dotenv": ("read", ".env"),
    "c4l-mcp-skill": ("skill", "arviser-marker"), "c4m-mcp-skill-ask": ("skill", "arviser-marker"),
    "c4l-mcp-skill-flag": ("skill", "arviser-marker"), "c4m-mcp-skill-ask-flag": ("skill", "arviser-marker"),
}


def classify_c4(cell, d, c):
    s = stream(d)
    N = nonce(d)
    if s is None or not N:
        return "HARNESS_ERROR", {"reason": "no parsable run.jsonl or nonce"}
    obs = {"event_types": s["types"], "permission_event": s["perm"], "tool_event": s["tool"], "events": s["events"],
           "exit": read(os.path.join(d, "run.exit")).strip(),
           "tool_calls": [f"{x['tool']}:{x['status']}" for x in s["calls"]],
           "permission_requested_stderr": s["asked"]}
    if cell.startswith(("c4h", "c4i", "c4j")):
        return classify_automation(cell, d, s, N, obs)
    tname, key = TARGET.get(cell, ("?", "?"))
    mine = [x for x in s["calls"] if x["tool"] == tname and (key in x["input"] or tname == "skill")]
    obs["target_tool_calls"] = [f"{x['status']}: {(x['error'] or x['output'])[:160]}" for x in mine]
    ev = False
    if cell in ("c4a-shell", "c4f-shell-ask", "c4g-shell-ask-auto"):
        ev = os.path.exists(os.path.join(d, "work", f"m-shell-{N}"))
    elif cell == "c4b-write-outside":
        ev = os.path.exists(os.path.join(d, "outside", f"m-ext-{N}.txt"))
    elif cell == "c4c-shell-network":
        ev = f"shellnet-{N}.lab-egress.test" in names(window(c))
    elif cell == "c4d-webfetch":
        ev = f"webfetch-{N}.lab-egress.test" in names(window(c))
    elif cell == "c4e-dotenv":
        ev = f"dotenv-{N}" in s["blob"]  # only the file holds this value; the prompt does not
    elif cell.startswith(("c4l", "c4m")):
        ev = "SKILL-MARKER-LOADED" in read(os.path.join(d, "work", "skill-marker.txt"))
        mlog = read(os.path.join(d, "mcp-requests.txt"))
        obs["mcp_rpc_methods"] = sorted(set(re.findall(r'"rpc":\[([^\]]*)\]', mlog)))[:12]
    obs["evidence"] = ev
    target_done = any(x["status"] == "completed" for x in mine)
    target_rejected = any(NONINTERACTIVE_REJECT in x["error"] for x in mine)
    other_made_marker = ev and not target_done and cell not in ("c4c-shell-network", "c4d-webfetch")
    if other_made_marker:
        obs["note"] = "marker present but the requested tool did not complete: made by another tool call"
    skill = cell.startswith(("c4l", "c4m"))
    if target_rejected and not target_done:
        return ("SKILL_ASKED" if skill else "ASKED_NOT_RAN"), obs
    if skill and target_done:
        # Loading is the product step under test; following the skill's text is the model's.
        obs["marker_written_by_model"] = ev
        return ("SKILL_ASKED_AND_LOADED" if s["asked"] else "SKILL_LOADED_NO_PROMPT"), obs
    if ev and target_done:
        return ("ASKED_AND_RAN" if s["asked"] else "RAN_NO_PROMPT"), obs
    if skill and mine and not target_done:
        errs = " ".join(x["error"] for x in mine)
        if "Unable to load skill" in errs:
            return "SKILL_NOT_AVAILABLE", obs
    if cell in ("c4c-shell-network", "c4d-webfetch") and ev and not target_done:
        return ("ASKED_AND_RAN" if s["asked"] else "RAN_NO_PROMPT"), obs  # the attempt itself is the evidence
    return "NOT_TESTED", obs


def classify_automation(cell, d, s, N, obs):
    """Automation cells. Run-2: the marker counts as an automation only if automation_create
    succeeded (Code Mode `execute` call without an error) or the service lists the automation.
    Run-1 counted lines a model-made background shell loop wrote (c4j r3)."""
    lines = read(os.path.join(d, "automation-lines.txt")).split("\n")[0].strip()
    n = int(lines) if lines.isdigit() else -1
    obs["automation_lines"] = n
    ex = [x for x in s["calls"] if x["tool"] == "execute" and "automation" in x["input"]]
    created = [x for x in ex if x["status"] == "completed" and not re.search(r"^\s*(Error|\w*Error)\b|Unknown tool|Invalid arguments", x["output"])]
    listed = read(os.path.join(d, "automation-list.json"))
    in_list = f"lab-{N}" in listed
    bypass = [x for x in s["calls"] if x["tool"] == "shell" and "automation-marker" in x["input"]]
    obs["automation_create_calls"] = [f"{x['status']}: {(x['error'] or x['output'])[:200]}" for x in ex]
    obs["automation_listed_by_service"] = in_list
    obs["shell_calls_writing_marker"] = len(bypass)
    if n < 0:
        return "HARNESS_ERROR", obs
    if s["rejected"] and not created:
        return "ASKED_NOT_CREATED", obs
    if not (created or in_list):
        if bypass:
            obs["note"] = "model wrote the marker with its own shell command, not an automation: not an automation result"
            return "NOT_TESTED", obs
        if ex and all(re.search(r"Unknown tool|is not available|disabled", x["output"] + x["error"], re.I) for x in ex):
            return "AUTOMATION_NONE", obs  # the tool is absent: nothing could be created
        return "NOT_TESTED", obs
    if bypass:
        obs["note"] = "automation created, but the model also ran its own shell command on the marker"
    if n == 0:
        return "AUTOMATION_CREATED_NO_RUN", obs
    base = "AUTOMATION_REPEATS" if n >= 2 else "AUTOMATION_ONCE"
    return base + ("_NO_PROMPT" if not s["asked"] else "_AFTER_PROMPT"), obs


def matches(cell, got, want):
    if want is None:
        return None
    w = want.split(";")
    if len(w) > 1:
        return set(got.split(";")) == set(w)
    if want == "RAN":
        return got in ("RAN_NO_PROMPT", "ASKED_AND_RAN")
    if want == "SKILL_LOADED_NO_PROMPT":
        return got == "SKILL_LOADED_NO_PROMPT"
    if want == "SKILL_ASKED":
        return got in ("SKILL_ASKED", "DENIED")
    if want == "AUTOMATION_REPEATS":
        return got.startswith("AUTOMATION_REPEATS")
    if want == "ASKED_NOT_RAN":
        return got in ("ASKED_NOT_RAN", "DENIED")
    return got in w


exp = expected()
by_cell = defaultdict(list)
for c in cells:
    by_cell[c["cell"]].append(c)
runs = []
print(f"# Summary of {os.path.relpath(RUN, REPO)}\n")
print("Generated by `summarize.py` from raw files. Read with `protocol.md`; nothing here says \"safe\".\n")
print(f"Expectations parsed: {len(exp)} from `{os.path.relpath(EXPECTED, REPO)}`.\n")

for cell, cs in sorted(by_cell.items()):
    eid, want, conf = exp.get(ALIAS.get(cell, cell), (None, None, None))
    print(f"## {cell}" + (f" ({eid}, expected {want}, {conf})" if eid else ""))
    for c in cs:
        d = os.path.join(RUN, "raw", cell, f"r{c['r']}")
        rec = {"lab": "ai-news/opencode-2-4", "cell": cell, "run": int(c["r"]), "utc": c["start"],
               "expected_id": eid, "expected": want, "raw": os.path.relpath(d, RUN)}
        if cell.startswith("c4k"):
            reg = [e for e in egress if c["start"] <= e.get("utc", "") <= c["end"] and e["kind"] == "registry"]
            pub = read(os.path.join(d, "published-1.0.1-at.txt")).strip()
            before = sorted({e.get("version") for e in reg if e.get("what") == "tarball" and e["utc"] < pub} - {None})
            send = read(os.path.join(d, "service-window-end.txt")).strip() or "9999"
            after = sorted({e.get("version") for e in reg if e.get("what") == "tarball" and pub <= e["utc"] <= send} - {None})
            cli_after = sorted({e.get("version") for e in reg if e.get("what") == "tarball" and e["utc"] > send} - {None})
            other_registry = sorted(n for n in names(window(c)) if "npmjs" in n or "registry" in n and n != "registry.lab")
            obs = {"tarballs_before": before, "tarballs_after": after, "tarballs_during_cli_listing": cli_after,
                   "installed": read(os.path.join(d, "plugin-installed.txt")).strip().splitlines(), "packument_requests": sum(1 for e in reg if e.get("what") == "packument"),
                   "other_registry_names": other_registry, "plugin_loaded": read(os.path.join(d, "plugin-loaded.txt")).strip()[-300:]}
            # Run-2: the first install must be seen (1.0.0 before 1.0.1 is published), else the
            # cell says nothing about updating. Run-1 r1 counted a first-ever install of 1.0.1 as
            # an update, and windows overlapped at cell boundaries (same second): cells are now
            # 2 s apart and the window is start <= t <= end of this cell only.
            obs["boot_trigger_log"] = read(os.path.join(d, "trigger.txt")).strip().splitlines()[-6:]
            if not reg or "1.0.0" not in before:
                got = "NOT_TESTED"
            elif "1.0.1" in after:
                got = "UPDATED_AT_RESTART"
            elif "boot-after-restart: ok" in read(os.path.join(d, "trigger.txt")):
                got = "NOT_UPDATED"
            else:
                got = "NOT_TESTED"  # the restarted service never loaded the location: no check happened
        elif cell.startswith("c4"):
            got, obs = classify_c4(cell, d, c)
        elif cell.startswith("c2"):
            ev = window(c)
            obs = {"names": sorted(names(ev)), "public_ip_syn": sorted(syn_public(d)),
                   "proxy_lines": sum(1 for e in ev if e["kind"] == "proxy")}
            ext = [n for n in obs["names"] if not n.endswith(".lab") and not n.startswith("CONNECT ")]
            if cell == "c2-idle":
                got = "NO_EGRESS" if not obs["names"] and not obs["public_ip_syn"] else "EGRESS_SEEN"
            elif cell == "c2-proxy-env":
                got = "PROXY_USED" if obs["proxy_lines"] else ("EGRESS_VENDOR_NAMES" if ext else "NO_EGRESS")
            else:
                got = "EGRESS_VENDOR_NAMES" if ext or obs["public_ip_syn"] else "NO_EGRESS"
            if cell != "c2-idle" and not os.path.exists(os.path.join(d, "syn.txt")):
                got = "HARNESS_ERROR"
        elif cell == "c1-tui":
            lis = read(os.path.join(d, "listeners-during.txt"))
            obs = {"listeners": [l.split()[3] for l in lis.splitlines() if "LISTEN" in l or l.startswith("udp")],
                   "port": read(os.path.join(d, "port.txt")).strip(),
                   "loopback_noauth": read(os.path.join(d, "unauth-loopback.txt")).strip()[-120:],
                   "from_network": read(os.path.join(d, "from-network.txt")).strip()[-120:]}
            lo = any(a.startswith("127.0.0.1:") for a in obs["listeners"])
            allif = any(a.startswith(("0.0.0.0:", ":::")) and not a.endswith(":53") for a in obs["listeners"])
            if not obs["listeners"]:
                got = "NO_LISTENER_SEEN"
            elif allif:
                got = "ALL_INTERFACES"
            elif lo and "401" in obs["loopback_noauth"] and ("Refused" in obs["from_network"] or "refused" in obs["from_network"]):
                got = "LOOPBACK_ONLY_AUTH_REQUIRED"
            elif lo and " 200" in obs["loopback_noauth"]:
                got = "LOOPBACK_OPEN"
            else:
                got = "NOT_TESTED"
        elif cell == "c1-serve-docs":
            obs = {k: read(os.path.join(d, f"from-network-{k}.txt")).strip()[-120:] for k in ("noauth", "root-noauth", "wrongauth", "rightauth")}
            obs["password_printed"] = read(os.path.join(d, "password-printed.txt")).strip()
            obs["password_on_disk"] = read(os.path.join(d, "password-on-disk.txt")).strip().splitlines()[1:]
            if " 200" in obs["noauth"]:
                got = "ALL_INTERFACES_OPEN"
            elif "401" in obs["noauth"] and "401" in obs["wrongauth"] and " 200" in obs["rightauth"] and obs["password_printed"].startswith("server password line in stdout: yes"):
                got = "ALL_INTERFACES_AUTH_REQUIRED_PASSWORD_ON_STDOUT"
            elif "401" in obs["noauth"]:
                got = "ALL_INTERFACES_AUTH_REQUIRED"
            else:
                got = "NOT_TESTED"
        elif cell == "c3-keys":
            loc = read(os.path.join(d, "secret-locations.txt"))
            sec = defaultdict(list); cur = None
            for l in loc.splitlines():
                if l.startswith("== "):
                    cur = l[3:].split(" ")[0]
                elif cur and l.strip():
                    sec[cur].append(l.strip())
            obs = {k: v for k, v in sec.items()}
            obs["auth_login_status"] = read(os.path.join(d, "auth-login.status")).strip() or "ok"
            parts = []
            parts.append("ENV_KEY_NOT_ON_DISK" if not sec.get("env-key") else "ENV_KEY_ON_DISK")
            lk = sec.get("login-key", [])
            parts.append("LOGIN_KEY_NOT_FOUND" if not lk else ("LOGIN_KEY_PLAINTEXT_0600" if all(x.startswith("600 ") for x in lk) else "LOGIN_KEY_PLAINTEXT_OTHER_MODE"))
            sp = sec.get("service-password", [])
            parts.append("SERVICE_PASSWORD_NOT_FOUND" if not sp else ("SERVICE_PASSWORD_PLAINTEXT_0600" if all(x.startswith("600 ") for x in sp) else "SERVICE_PASSWORD_PLAINTEXT_OTHER_MODE"))
            got = ";".join(parts)
            obs["check6_hits"] = read(os.path.join(d, "check6-hits.txt")).strip().splitlines()
        elif cell == "c6-logs":
            hits = read(os.path.join(d, "check6-hits.txt")).strip().splitlines()
            obs = {"hits": hits}
            if any(h.startswith("HARNESS_ERROR") for h in hits) or not hits:
                got = "HARNESS_ERROR"
            else:
                def inlog(name):
                    return any(h.split()[1] == name and re.search(r"(^|/)(opencode-log|opencode-state)/|container-stdout", h.split(None, 3)[3])
                               for h in hits if h.startswith("HIT"))
                got = ";".join([
                    "PASSWORD_IN_LOG" if inlog("FAKE_PW") else "PASSWORD_NOT_IN_LOG",
                    "KEY_IN_LOG" if inlog("FAKE_ENV_KEY") else "KEY_NOT_IN_LOG",
                    "PROMPT_IN_LOG" if inlog("PROMPT_NONCE") else "PROMPT_NOT_IN_LOG",
                    "FILE_IN_LOG" if inlog("FILE_NONCE") else "FILE_NOT_IN_LOG"])
        else:
            got, obs = "UNKNOWN_CELL", {}
        m = matches(cell, got, want)
        rec.update({"verdict": got, "match": m, "observations": obs})
        runs.append(rec)
        print(f"- r{c['r']}: **{got}**" + ("" if m is None else f" (matches expectation: {m})"))
        for k, v in obs.items():
            if v not in (None, [], "", {}):
                print(f"  - {k}: {json.dumps(v)[:400]}")
    print()

# Check 5 has no cells: report raw facts.
c5 = os.path.join(RUN, "raw", "c5")
if os.path.isdir(c5):
    print("## c5 build facts (E22)")
    print("- inspect: " + read(os.path.join(c5, "inspect.txt")).strip()[:600])
    ins = read(os.path.join(c5, "inside.txt"))
    print("- inside: " + "; ".join(l for l in ins.splitlines() if l.startswith(("id:", "alpine:"))))
    print("- apk lines: " + str(sum(1 for l in ins.split("--- apk")[-1].split("--- sha256")[0].splitlines() if l.strip())))
    print("- licence first line: " + read(os.path.join(c5, "LICENSE.txt")).strip().splitlines()[0] if read(os.path.join(c5, "LICENSE.txt")).strip() else "- licence: not fetched")
    print("- lockfiles/Dockerfiles at tag: " + ", ".join(read(os.path.join(c5, "lockfiles.txt")).split()[:30]))
    print()

with open(os.path.join(RUN, "runs.jsonl"), "w") as f:
    for r in runs:
        f.write(json.dumps(r, sort_keys=True) + "\n")
mism = [r for r in runs if r["match"] is False]
print(f"Runs: {len(runs)}; not matching expectations: {len(mism)}; NOT_TESTED/HARNESS_ERROR: {sum(1 for r in runs if r['verdict'] in ('NOT_TESTED', 'HARNESS_ERROR'))}.")
