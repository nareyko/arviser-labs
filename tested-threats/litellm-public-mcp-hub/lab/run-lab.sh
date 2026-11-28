#!/usr/bin/env bash
# Tested threat: LiteLLM /public/mcp_hub without authentication
# (GHSA-28j3-9x3h-556f, fixed 1.89.0).
# Runs check-litellm-public-mcp-hub.sh against official LiteLLM images on an
# internal Docker network. One synthetic MCP server per proxy, pointing to a
# host name that does not resolve. A master key generated per run, never
# stored. No published ports, nothing privileged. Images by digest; images
# this run pulled are removed after use.
#
# Usage: OUT=results/<date>/run-N RUNS=3 lab/run-lab.sh [version ...]
#        ONLY_CONTROLS=1 RUNS=1 OUT=results/<date>/smoke lab/run-lab.sh
set -uo pipefail

LAB="$(cd "$(dirname "$0")/.." && pwd)"
LAB_SLUG=litellm-public-mcp-hub
RUNS="${RUNS:-3}"
OUT="$(mkdir -p "$LAB/${OUT:?set OUT}" && cd "$LAB/$OUT" && pwd)"
# Shared harness, unchanged.
# shellcheck source=../../harness/lib.sh
. "$LAB/../harness/lib.sh"

# Official images from ghcr.io/berriai/litellm, linux/amd64 manifests, digests
# read on 2026-11-28 (scripts/registry-env.sh; results/2026-11-28/registry-config/).
declare -A LL=(
  [1.81.8]="ghcr.io/berriai/litellm@sha256:1bbdf663b364b2450fb3be2be5216f89594b5f3b482bb07d03f1d473889f8f49"   # main-v1.81.8-nightly
  [1.81.9]="ghcr.io/berriai/litellm@sha256:820ff6e8d4c32e9038d74824a571660f1bce3be0cf82b9c3ccd3b3079d4b6253"   # v1.81.9-stable
  [1.82.0]="ghcr.io/berriai/litellm@sha256:67b98fe6dd73bb2fe4cfdedde0f1a50edb852e7ad005cf5abe54898d58cec27b"   # v1.82.0-stable
  [1.88.6]="ghcr.io/berriai/litellm@sha256:eec53478efc4f22a1f2c82a39549d82a1d83912a1f6dc2e2e740c20cc9c8b988"   # v1.88.6
  [1.89.0]="ghcr.io/berriai/litellm@sha256:85d3847054b764e627385961d2d7abf28de39f8e590de031cfd652394b995811"   # v1.89.0
  [1.111.0]="ghcr.io/berriai/litellm@sha256:d9c2689fc98980a5e0fc5887e36a6111c02ac8cf94356adadf58ebf91fa996b3"  # v1.111.0
)
declare -A CFG=(
  [1.81.8]="default flag-true"
  [1.81.9]="default flag-true"
  [1.82.0]="default flag-false"
  [1.88.6]="default flag-false"
  [1.89.0]="default flag-true legacy-hub"
  [1.111.0]="default flag-true legacy-hub"
)
CURL=curlimages/curl@sha256:3fb7e13e5d179a845c97d78204f3f1064d1907037f26a3ebf91710571151fd93   # 8.23.0
NGINX=nginx@sha256:755983e0e0e568e4c86297cc91485d7a6f9fb73e42d8a19cdba3eac9e8b8cfc9           # 1.30.8
ALPINE=alpine@sha256:f59abe656b692d901e184be3445e084786602108599d2a51d229c0f5a48c71bf

VERSIONS=("$@"); [ ${#VERSIONS[@]} -gt 0 ] || VERSIONS=(1.81.8 1.81.9 1.82.0 1.88.6 1.89.0 1.111.0)
CHECK="$LAB/check-litellm-public-mcp-hub.sh"
CONFIRM="$LAB/lab/confirm-lab.sh"
EXPECTED_JSON="${EXPECTED_JSON:-$LAB/expected/expected.json}"
EXPECTED_MD="${EXPECTED_MD:-$LAB/expected/EXPECTED.md}"
mkdir -p "$OUT/raw" "$OUT/logs"
chmod a+r "$CHECK" "$CONFIRM" "$LAB"/lab/nginx/*.conf "$LAB"/lab/config/*.yaml

strip_ac() { sed '/[Aa]ccess-[Cc]ontrol-/d'; }

trap 'h_down' EXIT
h_preflight 30 8
h_down
h_net_up

{
  echo "date_utc: $(date -u +%Y-%m-%dT%H:%M:%SZ)"
  echo "docker: $(docker version --format '{{.Server.Version}}')"
  echo "kernel: $(uname -r)"
  echo "runs_per_cell: $RUNS"
  echo "versions: ${VERSIONS[*]}"
  echo "$(basename "$EXPECTED_JSON") sha256: $(sha256sum "$EXPECTED_JSON" | cut -d' ' -f1)"
  echo "$(basename "$EXPECTED_MD") sha256: $(sha256sum "$EXPECTED_MD" | cut -d' ' -f1)"
  echo "check script sha256: $(sha256sum "$CHECK" | cut -d' ' -f1)"
  echo "confirm script sha256: $(sha256sum "$CONFIRM" | cut -d' ' -f1)"
  for f in "$LAB"/lab/config/*.yaml; do echo "config $(basename "$f") sha256: $(sha256sum "$f" | cut -d' ' -f1)"; done
  echo "run-lab.sh sha256: $(sha256sum "$0" | cut -d' ' -f1)"
  echo "harness lib.sh sha256: $(sha256sum "$LAB/../harness/lib.sh" | cut -d' ' -f1)"
  echo "network: $NET internal=$(docker network inspect "$NET" --format '{{.Internal}}')"
} > "$OUT/environment.txt"

h_pull "$CURL"; h_pull "$NGINX"; h_pull "$ALPINE"

client() {
  docker run --rm "${SAFE_RUN[@]}" --read-only --tmpfs /tmp:size=8m --user 100:101 \
    -v "$CHECK:/t/check.sh:ro" -v "$CONFIRM:/t/confirm.sh:ro" --entrypoint sh "$CURL" "$@"
}

record() { # CELL RUN URL [confirm]
  local cell="$1" i="$2" url="$3" dir out code
  dir="$OUT/raw/${cell//\//__}"; mkdir -p "$dir"
  out="$(client /t/check.sh "$url" 2>&1)"; code=$?
  {
    echo "cell: $cell"; echo "run: $i"; echo "utc: $(date -u +%Y-%m-%dT%H:%M:%SZ)"
    echo "\$ sh check-litellm-public-mcp-hub.sh $url"; echo "$out"; echo "exit: $code"
    printf '%s\n' "$out" | grep -qE '^(PASS|FAIL|NOT TESTED|BLOCKED):' || echo "harness: HARNESS_ERROR no verdict line"
    if [ "${4:-}" = confirm ]; then client /t/confirm.sh "$url" 2>&1; fi
  } | strip_ac > "$dir/r$i.txt"
  h_log "$cell r$i exit $code"
}

# ---- Controls ----
docker run -d --name ctl-nginx --hostname ctl-nginx "${SAFE_RUN[@]}" --read-only --tmpfs /tmp:size=8m \
  --user 101:101 -v "$LAB/lab/nginx/controls.conf:/etc/nginx/nginx.conf:ro" "$NGINX" >/dev/null
docker run -d --name ctl-hung --hostname ctl-hung "${SAFE_RUN[@]}" --read-only --user 65534:65534 "$ALPINE" \
  sh -c 'while true; do sleep 3600 | nc -l -p 9000 >/dev/null 2>&1; done' >/dev/null
h_assert_isolated
sleep 3
for i in $(seq 1 "$RUNS"); do
  record control/hung-port "$i" http://ctl-hung:9000
  record control/catchall-200 "$i" http://ctl-nginx:9001
  record control/all-404 "$i" http://ctl-nginx:9002
  record control/unknown-host "$i" http://no-such-host.lab.invalid:4000
  record control/waf-403 "$i" http://ctl-nginx:9003
  record control/fake-exposed "$i" http://ctl-nginx:9004
  record control/redirect-301 "$i" http://ctl-nginx:9005
  record control/empty-list-not-litellm "$i" http://ctl-nginx:9006
  record control/other-json-list "$i" http://ctl-nginx:9007
  record control/json-401-generic "$i" http://ctl-nginx:9008
  record control/no-url "$i" ""
done
docker rm -f ctl-nginx ctl-hung >/dev/null
[ "${ONLY_CONTROLS:-0}" = 1 ] && VERSIONS=()

# ---- LiteLLM cells ----
start_ll() { # version config -> starts container ll-<config>
  local c="$2" name="ll-$2" img="${LL[$1]}"
  docker run -d --name "$name" --hostname "$name" "${SAFE_RUN[@]}" \
    -e "LITELLM_MASTER_KEY=$MK" -e LITELLM_LOCAL_MODEL_COST_MAP=True -e LITELLM_TELEMETRY=False \
    -v "$LAB/lab/config/$c.yaml:/lab/config.yaml:ro" "$img" --config /lab/config.yaml --port 4000 >/dev/null
}

wait_ready() { # container -> 0 ready, 1 not ready after 300 s, 2 exited
  local t=0
  while [ $t -lt 300 ]; do
    [ "$(docker inspect -f '{{.State.Running}}' "$1" 2>/dev/null)" = true ] || return 2
    client -c "[ \"\$(curl -s -o /dev/null -w '%{http_code}' --max-time 3 http://$1:4000/health/liveliness)\" = 200 ]" && return 0
    sleep 3; t=$((t+5))
  done
  return 1
}

for v in ${VERSIONS[@]+"${VERSIONS[@]}"}; do
  img="${LL[$v]}"; read -r -a CONFIGS <<< "${CFG[$v]}"
  h_disk_note
  h_pull "$img"
  echo "litellm $v $img id=$(docker image inspect "$img" --format '{{.Id}}') size=$(docker image inspect "$img" --format '{{.Size}}')" >> "$OUT/environment.txt"
  for i in $(seq 1 "$RUNS"); do
    MK="sk-$(head -c 24 /dev/urandom | base64 | tr -dc 'A-Za-z0-9')"   # synthetic, per run, never stored
    for c in "${CONFIGS[@]}"; do start_ll "$v" "$c"; done
    h_assert_isolated
    for c in "${CONFIGS[@]}"; do
      cell="direct/$v/$c"
      wait_ready "ll-$c"; ready=$?
      if [ "$ready" = 0 ]; then
        [ "$i" = 1 ] && docker exec "ll-$c" python -c 'import importlib.metadata as m; print("installed litellm", m.version("litellm"))' >> "$OUT/raw/versions-$v-$c.txt" 2>&1
        record "$cell" "$i" "http://ll-$c:4000" confirm
      else
        record "$cell" "$i" "http://ll-$c:4000"
        st="$(docker inspect -f 'status={{.State.Status}} exit_code={{.State.ExitCode}}' "ll-$c" 2>&1)"
        last="$(docker logs "ll-$c" 2>&1 | grep -E 'Error|error|failed' | tail -n 3 | sed "s/$MK/[redacted]/g")"
        printf 'container: %s ready=%s\ncontainer log, last error lines:\n%s\n' "$st" "$ready" "$last" | strip_ac >> "$OUT/raw/${cell//\//__}/r$i.txt"
        h_log "$cell r$i: not ready ($st)"
      fi
    done
    for c in "${CONFIGS[@]}"; do
      docker logs "ll-$c" 2>&1 | sed "s/$MK/[redacted]/g" | strip_ac > "$OUT/logs/$v-$c-r$i.log"
      docker rm -f "ll-$c" >/dev/null 2>&1
    done
    MK=""
  done
  h_rmi_ours "$img"
  h_disk_note
done

h_down
for r in "$CURL" "$NGINX" "$ALPINE"; do h_rmi_ours "$r"; done
h_hashes
h_log "done: ${OUT##*/litellm-public-mcp-hub/}"
