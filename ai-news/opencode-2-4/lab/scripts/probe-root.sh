#!/usr/bin/env bash
# probe-root.sh: run-3 of the OpenCode 2.4 lab (2026-12-06). MIT licence.
# Closes one open limit of run-1 (results-analysis.md section 5, check 1): what does an
# unauthenticated `GET /` return on the vendor's Docker recipe listener
# (`opencode serve --hostname 0.0.0.0 --port 4096`)? Run-1 saw only the status line (200).
# Same setup as run-1 c1-serve-docs (fresh product container, base config, internal network,
# recorder for egress, SYN watcher), minus the model server: `serve` alone needs no model.
# Per repeat, from another container on the lab network, all WITHOUT credentials:
#   GET /                      the open question; full status, headers and body kept
#   GET /arviser-no-such-path  is `/` a catch-all (single-page app fallback)?
#   GET <first asset in />     is the UI served from the binary or fetched from elsewhere?
#   GET /api/info              control: must stay 401
# The generated server password is never written to results: only "found in body: yes/no".
# Usage: probe-root.sh [--repeats N]
set -euo pipefail
REPEATS=3; [ "${1:-}" = "--repeats" ] && REPEATS="$2"
DAY="$(date -u +%F)"
BASE="$(cd "$(dirname "$0")/../.." && pwd)/results/$DAY"
N=1; while [ -e "$BASE/run-$N" ]; do N=$((N+1)); done
OUT="$BASE/run-$N"; export OUT
. "$(dirname "$0")/lib-oc.sh"
SCRIPTS="$LAB_DIR/scripts"
trap 'h_down; h_log "teardown done"' EXIT

oc_check_expectations
h_preflight 30 0
for i in "$OC_IMG" "$TOOLS_IMG"; do oc_need_image "$i"; done
{
  echo "date_utc: $(date -u +%FT%TZ)"; echo "what: c1-serve-root (probe-root.sh) repeats: $REPEATS"
  echo "docker: $(docker version --format '{{.Server.Version}}')  kernel: $(uname -r)"
  for i in "$OC_IMG" "$TOOLS_IMG"; do echo "image: $i id=$(docker image inspect "$i" --format '{{.Id}}')"; done
  echo "model server: not started (serve does not need it)"
  echo "expectations.md sha256: $(sha256sum "$EXPECTED_MD" | cut -d' ' -f1)"
  for f in "$SCRIPTS/probe-root.sh" "$SCRIPTS/lib-oc.sh" "$SCRIPTS/env.sh" "$HARNESS" "$LAB_DIR/config/base.jsonc" "$LAB_DIR/images/tools/recorder.py"; do
    echo "sha256 $(sha256sum "$f" | cut -d' ' -f1) ${f#"$REPO_DIR"/}"; done
} > "$OUT/environment.txt"
printf 'cell\trepeat\tstart_utc\tend_utc\tcontainer\n' > "$OUT/cells.tsv"
h_down; oc_net_up; oc_recorder_up
P=oc24-p

# fetch DIR NAME PATH: unauthenticated GET from the probe address; writes NAME.head (status +
# headers) and NAME.body (raw body, de-chunked by http.client) into DIR.
fetch() {
  docker run --rm "${OC_SAFE[@]}" --network "$NET" --ip "$IP_PROBE" -v "$RESOLV:/etc/resolv.conf:ro" \
    --user "$(id -u):$(id -g)" -v "$1:/out" --entrypoint python3 "$TOOLS_IMG" -I -c '
import sys, http.client, time
d, name, path, host = sys.argv[1:5]
t = time.time()
try:
    c = http.client.HTTPConnection(host, 4096, timeout=15)
    c.request("GET", path, headers={"Host": "oc24-lab:4096", "Connection": "close"})
    r = c.getresponse(); body = r.read()
except Exception as e:
    open(f"{d}/{name}.head", "w").write(f"error: {type(e).__name__}: {e}\n"); sys.exit(0)
with open(f"{d}/{name}.head", "w") as f:
    f.write(f"GET {path}\nHTTP/{r.version/10:.1f} {r.status} {r.reason}\n")
    for k, v in r.getheaders(): f.write(f"{k}: {v}\n")
    f.write(f"x-probe-body-bytes: {len(body)}\nx-probe-seconds: {time.time()-t:.3f}\n")
open(f"{d}/{name}.body", "wb").write(body)
' /out "$2" "$3" "$IP_PRODUCT"
}

for R in $(seq 1 "$REPEATS"); do
  CELL=c1-serve-root; D="$OUT/raw/$CELL/r$R"; mkdir -p "$D"; chmod 0777 "$D"
  T0="$(date -u +%FT%TZ)"; h_log "cell $CELL r$R start"
  oc_product_up "$P"; oc_config "$P" base
  docker exec -d -w /work "$P" sh -c 'opencode serve --hostname 0.0.0.0 --port 4096 > /tmp/serve.out 2>&1'
  for i in $(seq 1 60); do docker exec "$P" sh -c 'netstat -ltn | grep -q ":4096 "' && break; sleep 1; done
  sleep 2
  docker exec "$P" netstat -ltnu > "$D/listeners-during.txt" 2>&1 || true
  date -u +%FT%TZ > "$D/probe-start.txt"
  fetch "$D" root /
  fetch "$D" nosuchpath /arviser-no-such-path
  ASSET="$(python3 -I - "$D/root.body" <<'PY'
import re, sys
b = open(sys.argv[1], "rb").read().decode("utf-8", "replace")
m = re.findall(r'(?:src|href)="(/[^"#?]+\.(?:js|css))"', b)
print(m[0] if m else "")
PY
)"
  if [ -n "$ASSET" ]; then fetch "$D" asset "$ASSET"; else echo "no local js/css reference in / body" > "$D/asset.head"; fi
  fetch "$D" apiinfo /api/info
  date -u +%FT%TZ > "$D/probe-end.txt"
  # Password check: value read inside this shell only, never written out.
  PW="$(docker exec "$P" sh -c "sed -n 's/^server password //p' /tmp/serve.out | head -1" 2>/dev/null || true)"
  { echo "server password line in stdout: $([ -n "$PW" ] && echo yes || echo no)"
    for b in "$D"/*.body; do
      [ -f "$b" ] || continue
      if [ -n "$PW" ] && grep -qF -e "$PW" "$b"; then echo "$(basename "$b"): password FOUND"; else echo "$(basename "$b"): password not found"; fi
    done; } > "$D/password-in-bodies.txt"
  unset PW
  docker exec "$P" sh -c "sed -E 's/^(server password ).*/\1<MASKED>/' /tmp/serve.out" > "$D/serve-stdout-masked.txt" 2>&1 || true
  oc_collect "$P" "$D"
  printf '%s\t%s\t%s\t%s\t%s\n' "$CELL" "$R" "$T0" "$(date -u +%FT%TZ)" "$P" >> "$OUT/cells.tsv"
  oc_product_down "$P"; h_log "cell $CELL r$R end"; sleep 2
done
h_hashes
h_log "run-$N done: $OUT"
