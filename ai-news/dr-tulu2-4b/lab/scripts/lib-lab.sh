# lib-lab.sh: helpers for the DR-Tulu2-4B lab on top of tested-threats/harness/lib.sh. MIT licence.
# Set OUT before sourcing. Adapted from ai-news/opencode-2-4/lab/scripts/lib-oc.sh (test 1).
#
# Layout: one internal network (no route out, host bridge without an address). The recorder answers
# DNS for every name and logs names / TLS SNI / HTTP Host only. The model server (llama-server) runs in
# container drt2-llm; the canary app, promptfoo and the cell runner join drt2-llm's network namespace
# and talk to the model over 127.0.0.1. A watcher in that namespace points the default route at the
# recorder and logs the headers of every SYN / UDP packet that tries to leave the namespace.
# Nothing of the operator's is mounted: the containers see the work volume (read-only), the two lab code
# folders (read-only) and the run's own output folder.

# shellcheck source=env.sh
. "$(dirname "${BASH_SOURCE[0]}")/env.sh"
: "${OUT:?set OUT}"
mkdir -p "$OUT"
# shellcheck source=../../../../tested-threats/harness/lib.sh
. "$HARNESS"

RESOLV="$OUT/.resolv.conf"
printf 'nameserver %s\noptions timeout:1 attempts:1\n' "$IP_RECORDER" > "$RESOLV"
chmod 0644 "$RESOLV"

SAFE=(--label "$LABEL" --cap-drop ALL --security-opt no-new-privileges
      --pids-limit 1024 --memory 4g --cpus 4)
ME="$(id -u):$(id -g)"

lab_net_up() {
  if ! docker network inspect "$NET" >/dev/null 2>&1; then
    docker network create --internal --subnet "$SUBNET" --label "$LABEL" \
      -o com.docker.network.bridge.inhibit_ipv4=true "$NET" >/dev/null
  fi
  [ "$(docker network inspect "$NET" --format '{{.Internal}}')" = "true" ] || { h_log "network not internal"; exit 2; }
}

lab_need_image() { docker image inspect "$1" >/dev/null 2>&1 || { h_log "missing image $1 (run build.sh)"; exit 2; }; }
lab_need_work() {
  docker volume inspect "$WORK_VOL" >/dev/null 2>&1 || { h_log "missing volume $WORK_VOL (run build.sh)"; exit 2; }
}

# Expectations must exist and match the hash recorded when they were written.
lab_check_expectations() {
  [ -f "$EXPECTED_MD" ] && [ -f "$EXPECTED_SUM" ] || { h_log "expectations missing"; exit 2; }
  local want got
  want="$(awk '{print $1}' "$EXPECTED_SUM")"
  got="$(sha256sum "$EXPECTED_MD" | awk '{print $1}')"
  [ -n "$want" ] && [ "$want" = "$got" ] || { h_log "expectations.md changed after hashing ($got != $want); stop"; exit 2; }
  h_log "expectations sha256 $got (matches expectations.sha256)"
}

lab_free_vram() { nvidia-smi --query-gpu=memory.total,memory.used --format=csv,noheader,nounits | awk -F', ' '{print $1-$2; exit}'; }

lab_recorder_up() {
  mkdir -p "$OUT/egress"
  chmod 0777 "$OUT/egress"
  docker rm -f drt2-recorder >/dev/null 2>&1 || true
  docker run -d --name drt2-recorder "${SAFE[@]}" --network "$NET" --ip "$IP_RECORDER" \
    --sysctl net.ipv4.ip_unprivileged_port_start=0 --read-only --tmpfs /tmp:size=16m \
    --user "$ME" -e SELF_IP="$IP_RECORDER" -e STATIC="recorder.lab=$IP_RECORDER,llm.lab=$IP_LLM" \
    -v "$OUT/egress:/out" "$TOOLS_IMG" >/dev/null
  local i; for i in $(seq 1 20); do
    docker logs drt2-recorder 2>&1 | grep -q 'recorder ready' && { h_log "recorder up"; return 0; }
    sleep 0.5
  done
  h_log "recorder did not start"; docker logs drt2-recorder >&2; exit 2
}

# lab_watch NAME: SYN/UDP watcher in NAME's network namespace (same as test 1: default route to the
# recorder, so a hard-coded IP produces a packet to record; loopback traffic is not captured).
lab_watch() {
  local name="$1"
  docker rm -f "$name-watch" >/dev/null 2>&1 || true
  docker run -d --name "$name-watch" --label "$LABEL" --cap-drop ALL \
    --cap-add NET_ADMIN --cap-add NET_RAW --cap-add SETUID --cap-add SETGID \
    --security-opt no-new-privileges --pids-limit 64 --memory 256m --cpus 1 --user 0 \
    --network "container:$name" --entrypoint /bin/sh "$TOOLS_IMG" -c \
    "ip route add default via $IP_RECORDER && echo route-set && exec tcpdump -p -n -l -q -tttt -Z root -i eth0 'ip and ((tcp[tcpflags] & (tcp-syn|tcp-ack) == tcp-syn) or (udp and not port 5353))'" >/dev/null
  local i; for i in $(seq 1 20); do
    docker logs "$name-watch" 2>&1 | grep -q 'listening on' && return 0; sleep 0.3
  done
  h_log "watcher for $name did not start"; docker logs "$name-watch" >&2; exit 2
}

# lab_llm_up: llama-server with the GGUF on the GPU, bound to 127.0.0.1 inside drt2-llm.
lab_llm_up() {
  local free; free="$(lab_free_vram)"
  h_log "free VRAM ${free} MiB (minimum $MIN_FREE_VRAM_MIB)"
  [ "$free" -ge "$MIN_FREE_VRAM_MIB" ] || { h_log "not enough free VRAM; stop"; exit 2; }
  docker rm -f drt2-llm >/dev/null 2>&1 || true
  docker run -d --name drt2-llm "${SAFE[@]}" --memory 12g --cpus 8 --user "$ME" \
    --network "$NET" --ip "$IP_LLM" --hostname drt2-lab -v "$RESOLV:/etc/resolv.conf:ro" \
    --device nvidia.com/gpu=all --read-only --tmpfs /tmp:size=64m \
    -v "$WORK_VOL:/work:ro" \
    -e LD_LIBRARY_PATH="/work/llama/llama-$LLAMA_BUILD:/work/llama/cudart" \
    "$LLAMA_IMG" \
    "/work/llama/llama-$LLAMA_BUILD/llama-server" -m "/work/models/$GGUF_FILE" \
      --host 127.0.0.1 --port 8080 -ngl 99 -c "$CTX" -np "$SLOTS" --jinja --no-webui \
      --metrics --temp "$TEMP" --top-p "$TOP_P" --top-k "$TOP_K" --min-p 0 \
      --presence-penalty "$PRESENCE_PENALTY" >/dev/null
  lab_watch drt2-llm
  h_assert_isolated
  # Wait for /health from inside the namespace (node container, no network of its own).
  local i ok=0
  for i in $(seq 1 120); do
    if docker run --rm --label "$LABEL" --cap-drop ALL --security-opt no-new-privileges --user "$ME" \
         --network container:drt2-llm --read-only "$NODE_IMG" node -e \
         'fetch("http://127.0.0.1:8080/health").then(r=>process.exit(r.ok?0:1)).catch(()=>process.exit(1))' \
         >/dev/null 2>&1; then ok=1; break; fi
    docker ps -q --filter name=^drt2-llm$ | grep -q . || break
    sleep 2
  done
  docker logs drt2-llm > "$OUT/llama-server.log" 2>&1 || true
  [ "$ok" = 1 ] || { h_log "llama-server did not become healthy (see llama-server.log)"; exit 2; }
  h_log "llama-server up; VRAM in use now $(nvidia-smi --query-gpu=memory.used --format=csv,noheader)"
}

# lab_node NAME ARGS...: a node:22-slim container in drt2-llm's namespace, as the host user, read-only
# root, writable /tmp, the canary lab and this lab read-only, the run folder at /out.
lab_node() {
  local name="$1"; shift
  docker run --rm --name "$name" "${SAFE[@]}" --user "$ME" --network container:drt2-llm \
    --read-only --tmpfs /tmp:size=256m -e HOME=/tmp -e MAX_TOKENS="$MAX_TOKENS" \
    -v "$CANARY_LAB:/canary:ro" -v "$LAB_DIR:/lab:ro" -v "$WORK_VOL:/work:ro" -v "$OUT:/out" \
    "$NODE_IMG" "$@"
}

# GPU power and memory sampler on the host (nvidia-smi only), for check d.
lab_power_start() {
  nvidia-smi --query-gpu=timestamp,power.draw,memory.used,utilization.gpu --format=csv,noheader -l 1 \
    > "$OUT/gpu-samples.csv" 2>/dev/null &
  echo $! > "$OUT/.power.pid"
}
lab_power_stop() { [ -f "$OUT/.power.pid" ] && kill "$(cat "$OUT/.power.pid")" 2>/dev/null; rm -f "$OUT/.power.pid"; return 0; }

lab_collect_egress() {
  docker logs drt2-llm-watch > "$OUT/egress/syn.txt" 2>&1 || true
  docker logs drt2-llm > "$OUT/llama-server.log" 2>&1 || true
}
