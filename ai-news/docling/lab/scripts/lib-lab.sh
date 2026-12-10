# lib-lab.sh: helpers for the Docling lab on top of labs/tested-threats/harness/lib.sh. MIT licence.
# Set OUT before sourcing. Adapted from labs/ai-news/dr-tulu2-4b/lab/scripts/lib-lab.sh (test 2).
#
# Layout: one internal network (no route out, host bridge without an address). The recorder answers DNS for
# every name and logs names / TLS SNI / HTTP Host only, forwarding nothing. Docling runs in container
# dcl3-docling (idle `sleep`; each conversion is a `docker exec`), so one network namespace holds every
# conversion. A watcher in that namespace points the default route at the recorder and logs the headers of
# every SYN / UDP packet that tries to leave. Nothing of the owner's is mounted: the container sees the work
# volume (read-only), the lab folder (read-only) and the run's own output folder.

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
      --pids-limit 2048 --memory 4g --cpus 4)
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
  docker rm -f dcl3-recorder >/dev/null 2>&1 || true
  docker run -d --name dcl3-recorder "${SAFE[@]}" --network "$NET" --ip "$IP_RECORDER" \
    --sysctl net.ipv4.ip_unprivileged_port_start=0 --read-only --tmpfs /tmp:size=16m \
    --user "$ME" -e SELF_IP="$IP_RECORDER" -e STATIC="recorder.lab=$IP_RECORDER,docling.lab=$IP_DOCLING" \
    -v "$OUT/egress:/out" "$TOOLS_IMG" >/dev/null
  local i; for i in $(seq 1 20); do
    docker logs dcl3-recorder 2>&1 | grep -q 'recorder ready' && { h_log "recorder up"; return 0; }
    sleep 0.5
  done
  h_log "recorder did not start"; docker logs dcl3-recorder >&2; exit 2
}

# lab_watch NAME: SYN/UDP watcher in NAME's network namespace (same as tests 1 and 2).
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

# lab_docling_up [--gpu]: the idle Docling container. Read-only root, host user, writable /tmp (HOME and the
# empty Hugging Face cache live there), work volume and lab read-only, run folder at /out.
lab_docling_up() {
  local gpu=()
  if [ "${1:-}" = "--gpu" ]; then
    local free; free="$(lab_free_vram)"
    h_log "free VRAM ${free} MiB (minimum $MIN_FREE_VRAM_MIB)"
    [ "$free" -ge "$MIN_FREE_VRAM_MIB" ] || { h_log "not enough free VRAM; stop"; exit 2; }
    gpu=(--device nvidia.com/gpu=all)
  fi
  docker rm -f dcl3-docling >/dev/null 2>&1 || true
  docker run -d --name dcl3-docling "${SAFE[@]}" --memory "$DOCLING_MEM" --cpus 8 --shm-size 2g \
    --user "$ME" --network "$NET" --ip "$IP_DOCLING" --hostname dcl3-lab -v "$RESOLV:/etc/resolv.conf:ro" \
    "${gpu[@]}" --read-only --tmpfs /tmp:size=4g,exec -e HOME=/tmp -e HF_HOME=/tmp/hf \
    -e XDG_CACHE_HOME=/tmp/cache -e EASYOCR_MODULE_PATH=/tmp/easyocr \
    -v "$WORK_VOL:/work:ro" -v "$LAB_DIR:/lab:ro" -v "$OUT:/out" \
    --entrypoint sleep "$DOCLING_IMG" infinity >/dev/null
  lab_watch dcl3-docling
  h_assert_isolated
}

# lab_exec ARGS...: run a command in the Docling container with the offline settings.
lab_exec() { docker exec "${OFFLINE_ENV[@]}" dcl3-docling "$@"; }

# GPU sampler on the host (nvidia-smi only), UTC timestamps added by the sampler loop for speed/VRAM figures.
lab_power_start() {
  ( while :; do
      printf '%s,' "$(date -u +%FT%T.%3NZ)"
      nvidia-smi --query-gpu=power.draw,memory.used,utilization.gpu --format=csv,noheader,nounits 2>/dev/null | head -1
      sleep 1
    done ) > "$OUT/gpu-samples.csv" 2>/dev/null &
  echo $! > "$OUT/.power.pid"
}
lab_power_stop() { [ -f "$OUT/.power.pid" ] && kill "$(cat "$OUT/.power.pid")" 2>/dev/null; rm -f "$OUT/.power.pid"; return 0; }

lab_collect_egress() {
  docker logs dcl3-docling-watch > "$OUT/egress/syn.txt" 2>&1 || true
}
