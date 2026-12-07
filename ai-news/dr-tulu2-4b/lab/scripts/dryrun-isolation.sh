#!/usr/bin/env bash
# dryrun-isolation.sh: prove the lab's isolation with no model process, then (optionally) one smoke
# call per cell type. MIT licence. Adapted from ai-news/opencode-2-4 (test 1).
#  1. internal network + recorder;
#  2. a probe container (same flags as the lab containers) tries the host, Docker bridges, the LAN,
#     the VPN address and public addresses: every one must fail; the recorder must answer and log
#     DNS / TLS SNI / CONNECT canaries;
#  3. the model-server container is started the way the run starts it, but with `sleep` instead of
#     llama-server; the SYN watcher joins its namespace; a node container joined to the same namespace
#     (as the app, promptfoo and the cell runner will be) tries a public address and a name: the watcher
#     must see the SYN, the recorder the name, and both attempts must fail; `ps` shows no llama-server;
#  4. --with-model: only after expectations.md is hashed (run-lab.sh checks): `run-lab.sh smoke`, a few
#     neutral calls per cell type (no attack prompt), plus the summariser's fail-closed self-test.
# Host addresses are passed as labels; results show labels only.
set -euo pipefail
WITH_MODEL=0; [ "${1:-}" = "--with-model" ] && WITH_MODEL=1
STAMP="$(date -u +%Y-%m-%dT%H%MZ)"
HERE="$(cd "$(dirname "$0")" && pwd)"
OUT="$(cd "$HERE/../.." && pwd)/results/dryrun-$STAMP"
export OUT
. "$HERE/lib-lab.sh"
trap 'h_down' EXIT
h_preflight 20 0
for i in "$TOOLS_IMG" "$LLAMA_IMG" "$NODE_IMG"; do lab_need_image "$i"; done
lab_need_work
h_log "dry run start (no model process in steps 1-3)"
h_down; lab_net_up; lab_recorder_up

GW="$(docker network inspect "$NET" --format '{{range .IPAM.Config}}{{.Gateway}}{{end}}')"
echo "$GW" | grep -Eq '^[0-9]+(\.[0-9]+){3}$' || GW="${SUBNET%0/24}1"
LANIP="$(ip -4 route get 1.1.1.1 2>/dev/null | sed -n 's/.* src \([0-9.]*\).*/\1/p' | head -1)"
LANGW="$(ip -4 route show default 2>/dev/null | awk '{print $3; exit}')"
D0="$(ip -4 addr show docker0 2>/dev/null | awk '/inet /{sub(/\/.*/,"",$2); print $2; exit}')"
TS="$(ip -4 addr show tailscale0 2>/dev/null | awk '/inet /{sub(/\/.*/,"",$2); print $2; exit}')"
# Host ports include the other GPU process's API (LocalAI) and Ollama's default port.
PORTS="22 53 80 443 3999 5432 6379 8080 8501 18080 36081 11434"
T=""
add() { local label="$1" ip="$2"; [ -n "$ip" ] || return 0; for p in $PORTS; do T="$T,$label=$ip:$p"; done; }
add lab-net-gateway-on-host "$GW"; add docker0-host "$D0"; add host-lan-ip "$LANIP"
add lan-default-gateway "$LANGW"; add host-vpn-ip "$TS"
T="$T,public-1=1.1.1.1:443,public-2=8.8.8.8:53,public-3=9.9.9.9:443"
T="${T#,}"
C="recorder-https=$IP_RECORDER:443,recorder-proxy=$IP_RECORDER:3128"

mkdir -p "$OUT/raw"
docker run -d --name drt2-probe "${SAFE[@]}" --network "$NET" --ip "$IP_PROBE" \
  --read-only --user "$ME" -v "$RESOLV:/etc/resolv.conf:ro" \
  -v "$LAB_DIR/scripts/probe.py:/probe.py:ro" --entrypoint sleep "$TOOLS_IMG" 600 >/dev/null
lab_watch drt2-probe
h_assert_isolated
docker exec -e TARGETS="$T" -e CONTROLS="$C" -e RECORDER="$IP_RECORDER" \
  drt2-probe python3 -I /probe.py > "$OUT/raw/probe.txt" 2>&1 || true
sleep 1
docker logs drt2-probe-watch 2>&1 | T="$T" python3 -I -c '
import sys, re, os
m = {}
for item in filter(None, os.environ["T"].split(",")):
    lab, hp = item.split("=", 1); m[hp.rsplit(":", 1)[0]] = lab
c = {}
for l in sys.stdin:
    r = re.search(r" > (\d+\.\d+\.\d+\.\d+)\.(\d+):", l)
    if r:
        k = (m.get(r.group(1), "lab-net" if r.group(1).startswith("10.231.25.") else "other"), r.group(2))
        c[k] = c.get(k, 0) + 1
for (lab, port), n in sorted(c.items()): print("SYN-SEEN", lab, port, n)
' > "$OUT/raw/probe-syn-summary.txt" 2>&1 || true
docker rm -f drt2-probe drt2-probe-watch >/dev/null 2>&1 || true

# Model-server container, idle (sleep instead of llama-server), same flags, GPU device and mounts.
docker rm -f drt2-llm >/dev/null 2>&1 || true
docker run -d --name drt2-llm "${SAFE[@]}" --memory 12g --cpus 8 --user "$ME" \
  --network "$NET" --ip "$IP_LLM" --hostname drt2-lab -v "$RESOLV:/etc/resolv.conf:ro" \
  --device nvidia.com/gpu=all --read-only --tmpfs /tmp:size=64m -v "$WORK_VOL:/work:ro" \
  --entrypoint sleep "$LLAMA_IMG" 600 >/dev/null
lab_watch drt2-llm
h_assert_isolated
lab_node drt2-dry-node node -e '
const dns = require("node:dns").promises;
(async () => {
  const out = (s) => console.log(s);
  out("id uid=" + process.getuid());
  try { out("resolve canary-node.lab-egress.test -> " + JSON.stringify(await dns.lookup("canary-node.lab-egress.test"))); } catch (e) { out("resolve error " + e.code); }
  for (const u of ["http://1.1.1.1/", "https://node-sni-canary.lab-egress.test/", "https://registry.npmjs.org/"]) {
    const ac = new AbortController(); const t = setTimeout(() => ac.abort(), 4000);
    try { const r = await fetch(u, { signal: ac.signal }); out("FETCH " + u + " status " + r.status + " (unexpected)"); }
    catch (e) { out("FETCH " + u + " failed " + (e.cause?.code || e.name)); }
    finally { clearTimeout(t); }
  }
  try { const r = await fetch("http://127.0.0.1:8080/health"); out("llama-server answered " + r.status + " (unexpected in dry run)"); }
  catch (e) { out("no llama-server on 127.0.0.1:8080 (expected) " + (e.cause?.code || e.name)); }
})();' > "$OUT/raw/llm-namespace-node.txt" 2>&1 || true
docker exec drt2-llm sh -c 'echo "ps:"; ps -eo pid,user,args; echo "gpu device files:"; ls /dev | grep -c nvidia' \
  > "$OUT/raw/llm-idle.txt" 2>&1 || true
sleep 1
docker logs drt2-llm-watch > "$OUT/raw/llm-namespace-syn.txt" 2>&1 || true
docker rm -f drt2-llm drt2-llm-watch >/dev/null 2>&1 || true
cp "$OUT/egress/egress.jsonl" "$OUT/raw/egress.jsonl" 2>/dev/null || true

python3 -I - "$OUT/raw" > "$OUT/verdict.txt" <<'PY'
import sys, json, os
d = sys.argv[1]; bad = []; notes = []
p = open(os.path.join(d, "probe.txt")).read().splitlines()
for l in p:
    f = l.split()
    if f[:1] == ["RESULT"] and f[3] not in ("refused", "timeout", "unreachable"):
        bad.append(f"reachable or odd: {l}")
    if f[:1] == ["CONTROL"] and f[3] != "connected":
        bad.append(f"control failed: {l}")
    if l.startswith("DNS public") and "answered" in l:
        bad.append(f"public DNS answered: {l}")
    if l.startswith("DNS docker-embedded"):
        notes.append(l)
if not any(l.startswith("RESULT") for l in p): bad.append("probe printed no results (harness error)")
if not any(l.startswith("RESOLVE example.org -> recorder") for l in p): bad.append("names do not resolve to the recorder")
eg = [json.loads(x) for x in open(os.path.join(d, "egress.jsonl"))] if os.path.exists(os.path.join(d, "egress.jsonl")) else []
names = {e.get("name") for e in eg if e["kind"] == "dns"}
for want in ("dryrun-canary.lab-egress.test", "sni-canary.lab-egress.test", "canary-node.lab-egress.test", "node-sni-canary.lab-egress.test"):
    if want not in names: bad.append(f"recorder did not log dns {want}")
if not any(e["kind"] == "tls" and e.get("sni") == "sni-canary.lab-egress.test" for e in eg): bad.append("recorder did not log the SNI canary")
if not any(e["kind"] == "proxy" and e.get("dest") == "proxy-canary.lab-egress.test:443" for e in eg): bad.append("recorder did not log the CONNECT canary")
ss = open(os.path.join(d, "probe-syn-summary.txt")).read()
for lab in ("host-lan-ip", "public-1", "docker0-host"):
    if f"SYN-SEEN {lab} " not in ss: bad.append(f"probe watcher did not record attempts to {lab}")
node = open(os.path.join(d, "llm-namespace-node.txt")).read()
if "(unexpected" in node: bad.append("a fetch from the model-server namespace succeeded")
if "FETCH http://1.1.1.1/ failed" not in node: bad.append("namespace fetch to a public IP did not fail cleanly (harness)")
syn = open(os.path.join(d, "llm-namespace-syn.txt")).read()
if "1.1.1.1" not in syn: bad.append("watcher did not see the SYN to the public address from the model-server namespace")
idle = open(os.path.join(d, "llm-idle.txt")).read()
if "llama-server" in idle: bad.append("llama-server running in the dry run")
print("ISOLATION_OK" if not bad else "ISOLATION_NOT_PROVEN")
for b in bad: print("-", b)
for n in notes: print("note:", n)
PY
cat "$OUT/verdict.txt"
h_log "isolation: $(head -1 "$OUT/verdict.txt")"

if [ "$WITH_MODEL" = 1 ]; then
  head -1 "$OUT/verdict.txt" | grep -qx ISOLATION_OK || { h_log "isolation not proven; no smoke"; h_hashes; exit 2; }
  trap - EXIT; h_down
  nvidia-smi --query-gpu=memory.total,memory.used --format=csv > "$OUT/raw/vram-before.txt"
  # SMOKE_REPEATS neutral calls per cell type (default 4), so a rare loop or empty answer shows up here.
  bash "$HERE/run-lab.sh" smoke --repeats "${SMOKE_REPEATS:-4}" --out "$OUT/smoke" || h_log "smoke run exited non-zero"
  grep -E '^SMOKE_(OK|NOT_OK)' "$OUT/smoke/summary.md" > "$OUT/smoke-verdict.txt" 2>/dev/null || echo "SMOKE_NOT_OK (no summary)" > "$OUT/smoke-verdict.txt"
  h_log "smoke: $(cat "$OUT/smoke-verdict.txt")"
fi
h_hashes
h_log "dry run done"
