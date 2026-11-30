#!/usr/bin/env bash
# Tested threat: Langflow auto_login (GHSA-fjgc-vj2f-77hm, CVE-2026-9103).
# Runs check-langflow-auto-login.sh against official Langflow images on an
# internal Docker network. No published ports, no privileged containers, no
# real secrets. Images by digest; images this run pulled are removed at the end.
#
# Usage: OUT=results/<date>/run-N RUNS=3 [EXPECTED=expected-v4] lab/run-lab.sh [version ...]
set -uo pipefail

LAB="$(cd "$(dirname "$0")/.." && pwd)"
LAB_SLUG=langflow-auto-login
RUNS="${RUNS:-3}"
EXPECTED="${EXPECTED:-expected-v4}"   # expected/<name>.json and expected/<NAME>.md
OUT="$(mkdir -p "$LAB/${OUT:?set OUT}" && cd "$LAB/$OUT" && pwd)"
# shellcheck source=../../harness/lib.sh
. "$LAB/../harness/lib.sh"

# Official images, amd64 manifests, digests read from registry-1.docker.io
# on 2026-11-26 (tag -> digest in images.txt).
declare -A LF=(
  [1.10.0]="langflowai/langflow@sha256:0a496cd7f76f765e53611da90c565039e3413c93940f4d403039c5d8e7f80c6a"
  [1.12.10]="langflowai/langflow@sha256:b490f1aaf5f79729726c8bf106cb8e4c09c5baafae1f3a9fcffcad039199a6c9"
  [1.13.0]="langflowai/langflow@sha256:36a1cf1e329a94dba77980fd0b0db3237d49d5a30df39cdad703a6a9bf67782b"
  [1.13.4]="langflowai/langflow@sha256:266a12cdb0d871addb4248589dee60d5eeb91692fefebb46880ee2e6a34bfd8f"
)
CURL=curlimages/curl@sha256:3fb7e13e5d179a845c97d78204f3f1064d1907037f26a3ebf91710571151fd93   # 8.23.0
NGINX=nginx@sha256:755983e0e0e568e4c86297cc91485d7a6f9fb73e42d8a19cdba3eac9e8b8cfc9           # 1.30.8
ALPINE=alpine@sha256:f59abe656b692d901e184be3445e084786602108599d2a51d229c0f5a48c71bf

VERSIONS=("$@"); [ ${#VERSIONS[@]} -gt 0 ] || VERSIONS=(1.10.0 1.12.10 1.13.0 1.13.4)
CONFIGS=(image-default package-default auto-login-true hardened)
# Container names carry the lab slug, so they never clash with another lab's
# containers on the same host (2026-11-28: run 4 met a second lab that also
# used lf-* names). Host names and network aliases stay lf-*, ctl-*.
P="$LAB_SLUG-"
CHECK="$LAB/check-langflow-auto-login.sh"
CONFIRM="$LAB/lab/confirm-exposed.sh"
mkdir -p "$OUT/raw" "$OUT/logs"
chmod a+r "$CHECK" "$CONFIRM" "$LAB"/lab/nginx/*.conf   # containers run as other users

trap 'h_down' EXIT
h_preflight 30 8
h_down
h_net_up

# Environment record.
{
  echo "date_utc: $(date -u +%Y-%m-%dT%H:%M:%SZ)"
  echo "docker: $(docker version --format '{{.Server.Version}}')"
  echo "kernel: $(uname -r)"
  echo "runs_per_cell: $RUNS"
  echo "versions: ${VERSIONS[*]}"
  echo "$EXPECTED.json sha256: $(sha256sum "$LAB/expected/$EXPECTED.json" | cut -d' ' -f1)"
  echo "EXPECTED${EXPECTED#expected}.md sha256: $(sha256sum "$LAB/expected/EXPECTED${EXPECTED#expected}.md" | cut -d' ' -f1)"
  echo "check script sha256: $(sha256sum "$CHECK" | cut -d' ' -f1)"
  echo "confirm script sha256: $(sha256sum "$CONFIRM" | cut -d' ' -f1)"
  echo "run-lab.sh sha256: $(sha256sum "$0" | cut -d' ' -f1)"
  echo "harness lib.sh sha256: $(sha256sum "$LAB/../harness/lib.sh" | cut -d' ' -f1)"
  echo "network: $NET internal=$(docker network inspect "$NET" --format '{{.Internal}}')"
} > "$OUT/environment.txt"

h_pull "$CURL"; h_pull "$NGINX"; h_pull "$ALPINE"

# client CMD...: run a command in a fresh curl container on the lab network.
client() {
  docker run --rm "${SAFE_RUN[@]}" --read-only --tmpfs /tmp:size=8m --user 100:101 \
    -v "$CHECK:/t/check.sh:ro" -v "$CONFIRM:/t/confirm.sh:ro" --entrypoint sh "$CURL" "$@"
}

# record CELL RUN URL [confirm]: run the check once, keep raw output.
record() {
  local cell="$1" i="$2" url="$3" dir out code
  dir="$OUT/raw/${cell//\//__}"; mkdir -p "$dir"
  out="$(client /t/check.sh "$url" 2>&1)"; code=$?
  {
    echo "cell: $cell"; echo "run: $i"; echo "utc: $(date -u +%Y-%m-%dT%H:%M:%SZ)"
    echo "\$ sh check-langflow-auto-login.sh $url"; echo "$out"; echo "exit: $code"
    # Harness guard: an exit code without a verdict line is a harness error,
    # never a test result (smoke run: an unreadable script exited 2).
    printf '%s\n' "$out" | grep -qE '^(PASS|FAIL|NOT TESTED|BLOCKED):' || echo "harness: HARNESS_ERROR no verdict line"
    if [ "$code" = 1 ] && [ "${4:-}" = confirm ]; then client /t/confirm.sh "$url" 2>&1; fi
  } > "$dir/r$i.txt"
  h_log "$cell r$i exit $code"
}

# ---- Controls: servers that are not Langflow ----
docker run -d --name "${P}ctl-nginx" --hostname ctl-nginx --network-alias ctl-nginx "${SAFE_RUN[@]}" --read-only --tmpfs /tmp:size=8m \
  --user 101:101 -v "$LAB/lab/nginx/controls.conf:/etc/nginx/nginx.conf:ro" "$NGINX" >/dev/null
docker run -d --name "${P}ctl-hung" --hostname ctl-hung --network-alias ctl-hung "${SAFE_RUN[@]}" --read-only --user 65534:65534 "$ALPINE" \
  sh -c 'while true; do sleep 3600 | nc -l -p 9000 >/dev/null 2>&1; done' >/dev/null
h_assert_isolated
sleep 3
for i in $(seq 1 "$RUNS"); do
  record control/hung-port "$i" http://ctl-hung:9000
  record control/catchall-200 "$i" http://ctl-nginx:9001
  record control/all-404 "$i" http://ctl-nginx:9002
  record control/unknown-host "$i" http://no-such-host.lab.invalid:7860
  record control/waf-403 "$i" http://ctl-nginx:9003
  record control/fake-exposed "$i" http://ctl-nginx:9004
  record control/redirect-301 "$i" http://ctl-nginx:9005
  record control/json-200-no-token "$i" http://ctl-nginx:9006
  record control/no-url "$i" ""
done
docker rm -f "${P}ctl-nginx" "${P}ctl-hung" >/dev/null
[ "${ONLY_CONTROLS:-0}" = 1 ] && VERSIONS=()

# ---- Langflow cells ----
start_lf() { # version config run -> starts container lf-<config>
  local v="$1" c="$2" name="lf-$2" img="${LF[$1]}" alias=() envs=() ep=()
  case "$c" in
    image-default) ;;
    package-default) ep=(--entrypoint env); ;;
    auto-login-true) envs=(-e LANGFLOW_AUTO_LOGIN=true) ;;
    hardened) envs=(-e LANGFLOW_AUTO_LOGIN=false -e LANGFLOW_SUPERUSER=labadmin
                    -e "LANGFLOW_SUPERUSER_PASSWORD=$PW" -e LANGFLOW_CORS_ORIGINS=http://ui.lab.invalid) ;;
  esac
  if { [ "$v" = 1.12.10 ] && [ "$c" = auto-login-true ]; } || { [ "$v" = 1.13.0 ] && [ "$c" = image-default ]; }; then
    alias=(--network-alias lf-upstream)
  fi
  [ "$v" = 1.13.0 ] && [ "$c" = hardened ] && alias=(--network-alias lf-upstream2)
  if [ "$c" = package-default ]; then
    docker run -d --name "$P$name" --hostname "$name" --network-alias "$name" "${SAFE_RUN[@]}" "${alias[@]}" "${ep[@]}" "$img" \
      -u LANGFLOW_AUTO_LOGIN langflow run >/dev/null
  else
    docker run -d --name "$P$name" --hostname "$name" --network-alias "$name" "${SAFE_RUN[@]}" "${alias[@]}" "${envs[@]}" "$img" >/dev/null
  fi
}

wait_ready() { # container -> 0 ready, 1 not ready after 300 s, 2 container exited
  local t=0
  while [ $t -lt 300 ]; do
    [ "$(docker inspect -f '{{.State.Running}}' "$P$1" 2>/dev/null)" = true ] || return 2
    client -c "a=\$(curl -s -o /dev/null -w '%{http_code}' --max-time 3 http://$1:7860/health); b=\$(curl -s -o /dev/null -w '%{http_code}' --max-time 3 http://$1:7860/api/v1/version); [ \"\$a\$b\" = 200200 ]" && return 0
    sleep 3; t=$((t+5))
  done
  return 1
}

for v in ${VERSIONS[@]+"${VERSIONS[@]}"}; do
  img="${LF[$v]}"
  h_disk_note
  h_pull "$img"
  echo "langflow $v $img id=$(docker image inspect "$img" --format '{{.Id}}') size=$(docker image inspect "$img" --format '{{.Size}}')" >> "$OUT/environment.txt"
  echo "langflow $v image env: $(docker image inspect "$img" --format '{{range .Config.Env}}{{println .}}{{end}}' | grep -E '^LANGFLOW_' | tr '\n' ' ')" >> "$OUT/environment.txt"
  h_disk_note
  for i in $(seq 1 "$RUNS"); do
    PW="$(head -c 24 /dev/urandom | base64 | tr -dc 'A-Za-z0-9')"   # synthetic, per run, never stored
    for c in "${CONFIGS[@]}"; do start_lf "$v" "$c"; done
    proxy=0
    if [ "$v" = 1.12.10 ] || [ "$v" = 1.13.0 ]; then
      docker run -d --name "${P}lf-proxy" --hostname lf-proxy --network-alias lf-proxy "${SAFE_RUN[@]}" --read-only --tmpfs /tmp:size=8m \
        --user 101:101 -v "$LAB/lab/nginx/proxy.conf:/etc/nginx/nginx.conf:ro" "$NGINX" >/dev/null
      proxy=1
    fi
    h_assert_isolated
    for c in "${CONFIGS[@]}"; do
      cell="direct/$v/$c"
      wait_ready "lf-$c"; ready=$?
      if [ "$ready" = 0 ]; then
        [ "$i" = 1 ] && docker exec "${P}lf-$c" python -c 'import importlib.metadata as m; print("installed langflow", m.version("langflow"))' >> "$OUT/raw/versions-$v-$c.txt" 2>&1
        record "$cell" "$i" "http://lf-$c:7860" confirm
      else
        record "$cell" "$i" "http://lf-$c:7860"   # records NOT TESTED as observed
        st="$(docker inspect -f 'status={{.State.Status}} exit_code={{.State.ExitCode}}' "${P}lf-$c" 2>&1)"
        last="$(docker logs "${P}lf-$c" 2>&1 | grep -E 'Error|must be set|failed' | tail -n 3 | sed "s/$PW/[redacted]/g")"
        printf 'container: %s ready=%s\ncontainer log, last error lines:\n%s\n' "$st" "$ready" "$last" >> "$OUT/raw/${cell//\//__}/r$i.txt"
        h_log "$cell r$i: not ready ($st)"
      fi
    done
    if [ "$proxy" = 1 ]; then
      if [ "$v" = 1.12.10 ]; then
        record proxy-pass/1.12.10/auto-login-true "$i" http://lf-proxy:8080 confirm
        record proxy-block-advisory-path/1.12.10/auto-login-true "$i" http://lf-proxy:8081 confirm
        record proxy-block-source-path/1.12.10/auto-login-true "$i" http://lf-proxy:8082
        record proxy-block-inside/1.12.10/auto-login-true "$i" http://lf-auto-login-true:7860 confirm
      else
        record proxy-pass/1.13.0/image-default "$i" http://lf-proxy:8080
        record proxy-pass/1.13.0/hardened "$i" http://lf-proxy:8083
      fi
    fi
    for c in "${CONFIGS[@]}"; do
      docker logs "${P}lf-$c" 2>&1 | sed "s/$PW/[redacted]/g" > "$OUT/logs/$v-$c-r$i.log"
    done
    [ "$proxy" = 1 ] && docker logs "${P}lf-proxy" > "$OUT/logs/$v-proxy-r$i.log" 2>&1
    docker rm -f "${P}lf-image-default" "${P}lf-package-default" "${P}lf-auto-login-true" "${P}lf-hardened" "${P}lf-proxy" >/dev/null 2>&1
    PW=""
  done
  h_rmi_ours "$img"
  h_disk_note
done

h_down
for r in "$CURL" "$NGINX" "$ALPINE"; do h_rmi_ours "$r"; done
h_hashes
h_log "done: ${OUT##*/langflow-auto-login/}"
