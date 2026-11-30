#!/usr/bin/env bash
# Tested threat: Langflow code-validation endpoint without authentication
# (CVE-2025-3248; later records CVE-2026-0770, CVE-2026-9198).
# Runs check-langflow-validate-code.sh against official Langflow images on an
# internal Docker network. The check sends the body {} only: no code field,
# no code. No published ports, no privileged containers, no real secrets.
# Images by digest; images this run pulled are removed after use.
#
# Usage: OUT=results/<date>/run-N RUNS=3 lab/run-lab.sh [version ...]
#        ONLY_CONTROLS=1 RUNS=1 OUT=results/<date>/smoke lab/run-lab.sh
set -uo pipefail
# Container names start with "lvc-" (langflow-validate-code): Docker names are
# global on the host, and other labs use names such as lf-hardened.

LAB="$(cd "$(dirname "$0")/.." && pwd)"
LAB_SLUG=langflow-validate-code
RUNS="${RUNS:-3}"
OUT="$(mkdir -p "$LAB/${OUT:?set OUT}" && cd "$LAB/$OUT" && pwd)"
# Shared harness, unchanged.
# shellcheck source=../../harness/lib.sh
. "$LAB/../harness/lib.sh"

# Official images, linux/amd64 manifests, digests read from registry-1.docker.io
# on 2026-11-28 (scripts/registry-env.sh; results/2026-11-28/registry-config/).
declare -A LF=(
  [1.2.0]="langflowai/langflow@sha256:307fb62f510925eaf30c4ee1a24aaeb8201ea41ea1ac8c893f821a9c02246bac"
  [1.3.0]="langflowai/langflow@sha256:aae73a565b3fc879e4bbd8778452f0f4300c1d40b6385e1c722bfbc67cf2b596"
  [1.5.0]="langflowai/langflow@sha256:9f2c2d6f20455ce413530dd5f7bfb03f650665de73a74ad083fbabd9640b74c3"
  [1.6.0]="langflowai/langflow@sha256:696e7afcb8de7cd292edbfd50517f727b02cd77ac62d338ef25bbdca20e78a17"
  [1.7.3]="langflowai/langflow@sha256:a262fa7779186a8469f276b5d7106d2b16cda518ec0efabcceaaa547f96b3cc2"
  [1.13.4]="langflowai/langflow@sha256:266a12cdb0d871addb4248589dee60d5eeb91692fefebb46880ee2e6a34bfd8f"
)
# Setups per version (static diff first: images before 1.10.2 carry no
# LANGFLOW_AUTO_LOGIN, so image default = package default there).
declare -A CFG=(
  [1.2.0]="image-default hardened"
  [1.3.0]="image-default hardened"
  [1.5.0]="image-default hardened"
  [1.6.0]="image-default hardened"
  [1.7.3]="image-default skip-auth hardened"
  [1.13.4]="image-default auto-login-true skip-auth hardened"
)
CURL=curlimages/curl@sha256:3fb7e13e5d179a845c97d78204f3f1064d1907037f26a3ebf91710571151fd93   # 8.23.0
NGINX=nginx@sha256:755983e0e0e568e4c86297cc91485d7a6f9fb73e42d8a19cdba3eac9e8b8cfc9           # 1.30.8
ALPINE=alpine@sha256:f59abe656b692d901e184be3445e084786602108599d2a51d229c0f5a48c71bf

VERSIONS=("$@"); [ ${#VERSIONS[@]} -gt 0 ] || VERSIONS=(1.2.0 1.3.0 1.5.0 1.6.0 1.7.3 1.13.4)
CHECK="$LAB/check-langflow-validate-code.sh"
CHAIN="$LAB/lab/confirm-chain.sh"
EXPECTED_JSON="${EXPECTED_JSON:-$LAB/expected/expected.json}"
EXPECTED_MD="${EXPECTED_MD:-$LAB/expected/EXPECTED.md}"
mkdir -p "$OUT/raw" "$OUT/logs"
chmod a+r "$CHECK" "$CHAIN" "$LAB"/lab/nginx/*.conf   # containers run as other users

# Lines not needed for the verdict are removed from saved output and container
# logs: lines that match LOG_FILTER_RX (an extended regex the operator sets;
# empty removes nothing). The full container log goes to PRIVATE_LOG_DIR, which
# is not published; the saved copy says how many lines were removed.
LOG_FILTER_RX="${LOG_FILTER_RX:-}"
strip_filtered() { if [ -n "$LOG_FILTER_RX" ]; then grep -v -i -E "$LOG_FILTER_RX" || true; else cat; fi; }
PRIVATE_LOG_DIR="${PRIVATE_LOG_DIR:-$LAB/private-logs/${OUT#"$LAB"/}}"
save_log() { # file: stdin -> full private copy in PRIVATE_LOG_DIR, filtered copy in OUT
  local rel="${1#"$OUT"/}" tmp n=0
  mkdir -p "$PRIVATE_LOG_DIR/$(dirname "$rel")"
  tmp="$PRIVATE_LOG_DIR/$rel"; cat > "$tmp"
  if [ -n "$LOG_FILTER_RX" ]; then n=$(grep -c -i -E "$LOG_FILTER_RX" "$tmp" || true); fi
  { echo "note: $n line(s) removed for publication; the full log is kept privately"
    strip_filtered < "$tmp"
  } > "$1"
}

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
  echo "chain script sha256: $(sha256sum "$CHAIN" | cut -d' ' -f1)"
  echo "run-lab.sh sha256: $(sha256sum "$0" | cut -d' ' -f1)"
  echo "harness lib.sh sha256: $(sha256sum "$LAB/../harness/lib.sh" | cut -d' ' -f1)"
  echo "network: $NET internal=$(docker network inspect "$NET" --format '{{.Internal}}')"
} > "$OUT/environment.txt"

h_pull "$CURL"; h_pull "$NGINX"; h_pull "$ALPINE"

client() {
  docker run --rm "${SAFE_RUN[@]}" --read-only --tmpfs /tmp:size=8m --user 100:101 \
    -v "$CHECK:/t/check.sh:ro" -v "$CHAIN:/t/chain.sh:ro" --entrypoint sh "$CURL" "$@"
}

# record CELL RUN URL [chain]: run the check once, keep raw output.
record() {
  local cell="$1" i="$2" url="$3" dir out code
  dir="$OUT/raw/${cell//\//__}"; mkdir -p "$dir"
  out="$(client /t/check.sh "$url" 2>&1)"; code=$?
  {
    echo "cell: $cell"; echo "run: $i"; echo "utc: $(date -u +%Y-%m-%dT%H:%M:%SZ)"
    echo "\$ sh check-langflow-validate-code.sh $url"; echo "$out"; echo "exit: $code"
    printf '%s\n' "$out" | grep -qE '^(PASS|FAIL|NOT TESTED|BLOCKED):' || echo "harness: HARNESS_ERROR no verdict line"
    if [ "${4:-}" = chain ]; then client /t/chain.sh "$url" 2>&1; fi
  } | strip_filtered > "$dir/r$i.txt"
  h_log "$cell r$i exit $code"
}

# ---- Controls ----
docker run -d --name lvc-ctl-nginx --hostname lvc-ctl-nginx "${SAFE_RUN[@]}" --read-only --tmpfs /tmp:size=8m \
  --user 101:101 -v "$LAB/lab/nginx/controls.conf:/etc/nginx/nginx.conf:ro" "$NGINX" >/dev/null
docker run -d --name lvc-ctl-hung --hostname lvc-ctl-hung "${SAFE_RUN[@]}" --read-only --user 65534:65534 "$ALPINE" \
  sh -c 'while true; do sleep 3600 | nc -l -p 9000 >/dev/null 2>&1; done' >/dev/null
h_assert_isolated
sleep 3
for i in $(seq 1 "$RUNS"); do
  record control/hung-port "$i" http://lvc-ctl-hung:9000
  record control/catchall-200 "$i" http://lvc-ctl-nginx:9001
  record control/all-404 "$i" http://lvc-ctl-nginx:9002
  record control/unknown-host "$i" http://no-such-host.lab.invalid:7860
  record control/waf-403 "$i" http://lvc-ctl-nginx:9003
  record control/fake-exposed "$i" http://lvc-ctl-nginx:9004
  record control/redirect-301 "$i" http://lvc-ctl-nginx:9005
  record control/other-422 "$i" http://lvc-ctl-nginx:9006
  record control/method-405 "$i" http://lvc-ctl-nginx:9007
  record control/json-403-generic "$i" http://lvc-ctl-nginx:9008
  record control/no-url "$i" ""
done
docker rm -f lvc-ctl-nginx lvc-ctl-hung >/dev/null
[ "${ONLY_CONTROLS:-0}" = 1 ] && VERSIONS=()

# ---- Langflow cells ----
start_lf() { # version config -> starts container lvc-lf-<config>
  local c="$2" name="lvc-lf-$2" img="${LF[$1]}" envs=()
  case "$c" in
    image-default) ;;
    auto-login-true) envs=(-e LANGFLOW_AUTO_LOGIN=true) ;;
    skip-auth) envs=(-e LANGFLOW_AUTO_LOGIN=true -e LANGFLOW_SKIP_AUTH_AUTO_LOGIN=true) ;;
    hardened) envs=(-e LANGFLOW_AUTO_LOGIN=false -e LANGFLOW_SUPERUSER=labadmin -e "LANGFLOW_SUPERUSER_PASSWORD=$PW") ;;
  esac
  docker run -d --name "$name" --hostname "$name" "${SAFE_RUN[@]}" "${envs[@]}" "$img" >/dev/null
}

wait_ready() { # container -> 0 ready, 1 not ready after 300 s, 2 container exited
  local t=0
  while [ $t -lt 300 ]; do
    [ "$(docker inspect -f '{{.State.Running}}' "$1" 2>/dev/null)" = true ] || return 2
    client -c "a=\$(curl -s -o /dev/null -w '%{http_code}' --max-time 3 http://$1:7860/health); b=\$(curl -s -o /dev/null -w '%{http_code}' --max-time 3 http://$1:7860/api/v1/version); [ \"\$a\$b\" = 200200 ]" && return 0
    sleep 3; t=$((t+5))
  done
  return 1
}

for v in ${VERSIONS[@]+"${VERSIONS[@]}"}; do
  img="${LF[$v]}"; read -r -a CONFIGS <<< "${CFG[$v]}"
  h_disk_note
  h_pull "$img"
  echo "langflow $v $img id=$(docker image inspect "$img" --format '{{.Id}}') size=$(docker image inspect "$img" --format '{{.Size}}')" >> "$OUT/environment.txt"
  echo "langflow $v image env: $(docker image inspect "$img" --format '{{range .Config.Env}}{{println .}}{{end}}' | grep -E '^LANGFLOW_' | tr '\n' ' ')" >> "$OUT/environment.txt"
  for i in $(seq 1 "$RUNS"); do
    PW="$(head -c 24 /dev/urandom | base64 | tr -dc 'A-Za-z0-9')"   # synthetic, per run, never stored
    for c in "${CONFIGS[@]}"; do start_lf "$v" "$c"; done
    h_assert_isolated
    for c in "${CONFIGS[@]}"; do
      cell="direct/$v/$c"
      wait_ready "lvc-lf-$c"; ready=$?
      if [ "$ready" = 0 ]; then
        [ "$i" = 1 ] && docker exec "lvc-lf-$c" python -c 'import importlib.metadata as m; print("installed langflow", m.version("langflow"))' >> "$OUT/raw/versions-$v-$c.txt" 2>&1
        record "$cell" "$i" "http://lvc-lf-$c:7860" chain
      else
        record "$cell" "$i" "http://lvc-lf-$c:7860"
        st="$(docker inspect -f 'status={{.State.Status}} exit_code={{.State.ExitCode}}' "lvc-lf-$c" 2>&1)"
        last="$(docker logs "lvc-lf-$c" 2>&1 | grep -E 'Error|must be set|failed' | tail -n 3 | sed "s/$PW/[redacted]/g")"
        printf 'container: %s ready=%s\ncontainer log, last error lines:\n%s\n' "$st" "$ready" "$last" | strip_filtered >> "$OUT/raw/${cell//\//__}/r$i.txt"
        h_log "$cell r$i: not ready ($st)"
      fi
    done
    for c in "${CONFIGS[@]}"; do
      docker logs "lvc-lf-$c" 2>&1 | sed "s/$PW/[redacted]/g" | save_log "$OUT/logs/$v-$c-r$i.log"
      docker rm -f "lvc-lf-$c" >/dev/null 2>&1
    done
    PW=""
  done
  h_rmi_ours "$img"
  h_disk_note
done

h_down
for r in "$CURL" "$NGINX" "$ALPINE"; do h_rmi_ours "$r"; done
h_hashes
h_log "done: ${OUT##*/langflow-validate-code/}"
