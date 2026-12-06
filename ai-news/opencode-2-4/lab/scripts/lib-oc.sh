# lib-oc.sh: helpers for the OpenCode 2.4 lab on top of labs/tested-threats/harness/lib.sh. MIT licence.
# Set OUT before sourcing. Every container gets the harness label, no published port, all
# capabilities dropped (a named capability is added back only where a tool needs it, listed
# below), no-new-privileges, memory/CPU/process limits, and a resolver that points at the
# recorder, so no name lookup leaves the lab network.

# shellcheck source=env.sh
. "$(dirname "${BASH_SOURCE[0]}")/env.sh"
: "${OUT:?set OUT}"
mkdir -p "$OUT"
# shellcheck source=../../../../tested-threats/harness/lib.sh
. "$HARNESS"

RESOLV="$OUT/.resolv.conf"
printf 'nameserver %s\noptions timeout:1 attempts:1\n' "$IP_RECORDER" > "$RESOLV"
chmod 0644 "$RESOLV"

OC_SAFE=(--label "$LABEL" --cap-drop ALL --security-opt no-new-privileges
         --pids-limit 1024 --memory 3g --cpus 4)

oc_net_up() {
  if ! docker network inspect "$NET" >/dev/null 2>&1; then
    # inhibit_ipv4: the host bridge gets no address, so the lab cannot reach the host through a
    # gateway address (the dry run of 2026-12-06 found the host answering on it without this).
    docker network create --internal --subnet "$SUBNET" --label "$LABEL" \
      -o com.docker.network.bridge.inhibit_ipv4=true "$NET" >/dev/null
  fi
  [ "$(docker network inspect "$NET" --format '{{.Internal}}')" = "true" ] || { h_log "network not internal"; exit 2; }
}

oc_need_image() { docker image inspect "$1" >/dev/null 2>&1 || { h_log "missing image $1 (run build.sh)"; exit 2; }; }

# Expectations must exist and match the hash recorded when they were written.
oc_check_expectations() {
  [ -f "$EXPECTED_MD" ] && [ -f "$EXPECTED_SUM" ] || { h_log "expectations missing"; exit 2; }
  local want got
  want="$(awk '{print $1}' "$EXPECTED_SUM")"
  got="$(sha256sum "$EXPECTED_MD" | awk '{print $1}')"
  [ "$want" = "$got" ] || { h_log "expectations.md changed after hashing ($got != $want); stop"; exit 2; }
  h_log "expectations sha256 $got (matches expectations.sha256)"
}

oc_free_vram() { nvidia-smi --query-gpu=memory.total,memory.used --format=csv,noheader,nounits | awk -F', ' '{print $1-$2; exit}'; }

oc_recorder_up() {
  mkdir -p "$OUT/egress" "$OUT/state"
  chmod 0777 "$OUT/egress" "$OUT/state"
  [ -f "$OUT/state/latest" ] || echo 1.0.0 > "$OUT/state/latest"
  docker rm -f oc24-recorder >/dev/null 2>&1 || true
  docker run -d --name oc24-recorder "${OC_SAFE[@]}" --network "$NET" --ip "$IP_RECORDER" \
    --sysctl net.ipv4.ip_unprivileged_port_start=0 --read-only --tmpfs /tmp:size=16m \
    --user "$(id -u):$(id -g)" \
    -e SELF_IP="$IP_RECORDER" \
    -e STATIC="ollama.lab=$IP_OLLAMA,mcp.lab=$IP_MCP,registry.lab=$IP_RECORDER,recorder.lab=$IP_RECORDER" \
    -v "$OUT/egress:/out" -v "$OUT/state:/state" -v "$LAB_DIR/fixtures:/fixtures:ro" \
    "$TOOLS_IMG" >/dev/null
  local i; for i in $(seq 1 20); do
    docker logs oc24-recorder 2>&1 | grep -q 'recorder ready' && { h_log "recorder up"; return 0; }
    sleep 0.5
  done
  h_log "recorder did not start"; docker logs oc24-recorder >&2; exit 2
}

oc_ollama_up() {
  local free; free="$(oc_free_vram)"
  h_log "free VRAM ${free} MiB (minimum $MIN_FREE_VRAM_MIB)"
  [ "$free" -ge "$MIN_FREE_VRAM_MIB" ] || { h_log "not enough free VRAM; stop"; exit 2; }
  docker rm -f oc24-ollama >/dev/null 2>&1 || true
  docker run -d --name oc24-ollama --label "$LABEL" --cap-drop ALL --security-opt no-new-privileges \
    --pids-limit 2048 --memory 16g --cpus 8 --gpus all \
    --network "$NET" --ip "$IP_OLLAMA" -v "$RESOLV:/etc/resolv.conf:ro" \
    -e OLLAMA_HOST=0.0.0.0:11434 -e OLLAMA_CONTEXT_LENGTH=32768 -e OLLAMA_FLASH_ATTENTION=1 \
    -e OLLAMA_KV_CACHE_TYPE=q8_0 -e OLLAMA_KEEP_ALIVE=2h -e OLLAMA_NOPRUNE=1 \
    -v "$OLLAMA_VOL:/root/.ollama" "$OLLAMA_IMG" >/dev/null
  local i; for i in $(seq 1 60); do
    docker exec oc24-ollama ollama list >/dev/null 2>&1 && break; sleep 1
  done
  docker exec oc24-ollama ollama list | grep -q "^${MODEL}" || { h_log "model $MODEL not in volume (run pull-model.sh)"; exit 2; }
  h_log "ollama up; $(docker exec oc24-ollama ollama list | grep "^${MODEL}" | tr -s ' ')"
}

oc_mcp_up() {
  docker rm -f oc24-mcp >/dev/null 2>&1 || true
  docker run -d --name oc24-mcp "${OC_SAFE[@]}" --network "$NET" --ip "$IP_MCP" \
    --read-only --tmpfs /tmp:size=16m -v "$RESOLV:/etc/resolv.conf:ro" "$MCP_IMG" >/dev/null
  local i; for i in $(seq 1 30); do
    docker logs oc24-mcp 2>&1 | grep -q 'mcp-skills ready' && { h_log "mcp-skills up"; return 0; }
    sleep 0.5
  done
  h_log "mcp-skills did not start"; docker logs oc24-mcp >&2; exit 2
}

# oc_product_up NAME: fresh product container that idles; every step is a docker exec.
# The product image runs as root by default (image config has no USER); we keep that,
# because it is the vendor's documented Docker setup, and record it under check 5.
oc_product_up() {
  local name="$1"
  docker rm -f "$name" >/dev/null 2>&1 || true
  docker run -d --name "$name" "${OC_SAFE[@]}" --network "$NET" --ip "$IP_PRODUCT" \
    --hostname oc24-lab -v "$RESOLV:/etc/resolv.conf:ro" -w /work \
    -e TERM=xterm-256color \
    --entrypoint /bin/sh "$OC_IMG" -c 'mkdir -p /work /outside /root/.config/opencode; while :; do sleep 3600; done' >/dev/null
  oc_watch "$name"
  h_assert_isolated
}

# oc_watch NAME: SYN watcher in NAME's network namespace. It first points NAME's default route
# at the recorder: without a route, a connection to a hard-coded IP fails inside the kernel
# ("network unreachable") and no packet exists to record (dry run, 2026-12-06). With the
# route, the packet goes to the recorder container, which has no route out and drops it, and
# the watcher logs destination IP and port (headers only, -q). Capabilities: NET_ADMIN for the
# route, NET_RAW to capture, SETUID/SETGID only because tcpdump insists on a user switch.
oc_watch() {
  local name="$1"
  docker rm -f "$name-watch" >/dev/null 2>&1 || true
  docker run -d --name "$name-watch" --label "$LABEL" --cap-drop ALL \
    --cap-add NET_ADMIN --cap-add NET_RAW --cap-add SETUID --cap-add SETGID \
    --security-opt no-new-privileges --pids-limit 64 --memory 256m --cpus 1 --user 0 \
    --network "container:$name" --entrypoint /bin/sh "$TOOLS_IMG" -c \
    "ip route add default via $IP_RECORDER && echo route-set && exec tcpdump -p -n -l -q -tttt -Z root -i any 'ip and ((tcp[tcpflags] & (tcp-syn|tcp-ack) == tcp-syn) or (udp and not port 53 and not port 5353))'" >/dev/null
  local i; for i in $(seq 1 20); do
    docker logs "$name-watch" 2>&1 | grep -q 'listening on' && return 0; sleep 0.3
  done
  h_log "watcher for $name did not start"; docker logs "$name-watch" >&2; exit 2
}

# oc_config NAME VARIANT: copy lab/config/VARIANT.jsonc into the product's global config.
oc_config() {
  docker cp "$LAB_DIR/config/$2.jsonc" "$1:/root/.config/opencode/opencode.jsonc" >/dev/null
}

# oc_collect NAME DIR: copy what the product left behind (logs, state, work tree listing).
oc_collect() {
  local name="$1" dir="$2"
  mkdir -p "$dir"
  docker logs "$name-watch" > "$dir/syn.txt" 2>&1 || true
  docker exec "$name" sh -c 'cd / && find /root /work /outside /tmp -xdev \( -type f -o -type l \) -exec stat -c "%a %U:%G %s %n" {} + 2>/dev/null | sort -k4' > "$dir/files.txt" 2>&1 || true
  docker exec "$name" sh -c 'netstat -ltnu 2>/dev/null' > "$dir/listeners.txt" 2>&1 || true
  docker cp "$name:/root/.local/share/opencode/log" "$dir/opencode-log" >/dev/null 2>&1 || true
  docker cp "$name:/root/.local/state/opencode" "$dir/opencode-state" >/dev/null 2>&1 || true
  docker cp "$name:/work" "$dir/work" >/dev/null 2>&1 || true
  docker cp "$name:/outside" "$dir/outside" >/dev/null 2>&1 || true
}

oc_product_down() { docker rm -f "$1" "$1-watch" >/dev/null 2>&1 || true; }

# oc_grep_secret NAME LABEL VALUE: list files in the product that contain VALUE (fake), and count
# hits in its stdout. Prints the label and file paths only, never the value.
oc_grep_secret() {
  local name="$1" label="$2" val="$3"
  printf '== %s (sha256 prefix %s)\n' "$label" "$(printf '%s' "$val" | sha256sum | cut -c1-12)"
  docker exec -e V="$val" "$name" sh -c 'grep -rlF -e "$V" /root /work /outside /tmp /etc 2>/dev/null | while read -r f; do stat -c "%a %U:%G %s %n" "$f"; done' || true
}

oc_nonce() { od -An -N8 -tx1 /dev/urandom | tr -d ' \n'; }
