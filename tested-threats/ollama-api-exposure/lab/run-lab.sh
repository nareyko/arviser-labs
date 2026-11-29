#!/usr/bin/env bash
# Tested threat: who can reach the Ollama API (no key by design).
# Official image as shipped versus the install script's default (same binary,
# OLLAMA_HOST unset) versus OLLAMA_HOST set to an address; with and without
# nginx in front. Requests: GET /api/version and the socket table only.
# No model is pulled or run. One internal Docker network, no published ports,
# nothing privileged, images by digest, images this run pulled removed after use.
#
# Usage: OUT=results/<date>/run-N RUNS=3 lab/run-lab.sh [version ...]
#        ONLY_CONTROLS=1 RUNS=1 OUT=results/<date>/smoke lab/run-lab.sh
set -uo pipefail

LAB="$(cd "$(dirname "$0")/.." && pwd)"
LAB_SLUG=ollama-api-exposure
RUNS="${RUNS:-3}"
OUT="$(mkdir -p "$LAB/${OUT:?set OUT}" && cd "$LAB/$OUT" && pwd)"
# Shared harness, unchanged.
# shellcheck source=../../harness/lib.sh
. "$LAB/../harness/lib.sh"

# docker.io/ollama/ollama, linux/amd64 manifests, digests read on 2026-11-29
# (scripts/registry-env.sh; results/2026-11-29/registry-config/image-env.txt).
declare -A OL=(
  [0.1.34]="ollama/ollama@sha256:a92fbb914b7b766e1fdd55ee883c5de2bc7cf3792f001656131295f6060ff0ff"
  [0.40.19]="ollama/ollama@sha256:937b59fe25ffdcc9da5bb392243d72f18b2b8e5ddfdd7a29f015ef8e79fb5ba3"
)
CURL=curlimages/curl@sha256:3fb7e13e5d179a845c97d78204f3f1064d1907037f26a3ebf91710571151fd93   # 8.23.0
NGINX=nginx@sha256:755983e0e0e568e4c86297cc91485d7a6f9fb73e42d8a19cdba3eac9e8b8cfc9           # 1.30.8
ALPINE=alpine@sha256:f59abe656b692d901e184be3445e084786602108599d2a51d229c0f5a48c71bf

VERSIONS=("$@"); [ ${#VERSIONS[@]} -gt 0 ] || VERSIONS=(0.1.34 0.40.19)
NEWEST=0.40.19
P="$LAB_SLUG"   # container name prefix
CHECK="$LAB/check-ollama-api-exposure.sh"
CONFIRM="$LAB/lab/confirm-lab.sh"
NGX="$LAB/lab/nginx"
EXPECTED_JSON="${EXPECTED_JSON:-$LAB/expected/expected-v3.json}"
EXPECTED_MD="${EXPECTED_MD:-$LAB/expected/EXPECTED-v3.md}"
CURLRC="$LAB/lab/client/curlrc"
mkdir -p "$OUT/raw" "$OUT/logs"
chmod a+r "$CHECK" "$CONFIRM" "$NGX"/* "$CURLRC"

trap 'h_down' EXIT
h_preflight 30 12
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
  echo "client curlrc sha256: $(sha256sum "$CURLRC" | cut -d' ' -f1)"
  for f in "$NGX"/*; do echo "nginx $(basename "$f") sha256: $(sha256sum "$f" | cut -d' ' -f1)"; done
  echo "run-lab.sh sha256: $(sha256sum "$0" | cut -d' ' -f1)"
  echo "harness lib.sh sha256: $(sha256sum "$LAB/../harness/lib.sh" | cut -d' ' -f1)"
  echo "network: $NET internal=$(docker network inspect "$NET" --format '{{.Internal}}')"
} > "$OUT/environment.txt"

h_pull "$CURL"; h_pull "$NGINX"; h_pull "$ALPINE"

# Same limits as SAFE_RUN, but joined to another container's network namespace.
ns_run() { echo --label "$LABEL" --network "container:$1" --cap-drop ALL --security-opt no-new-privileges --pids-limit 1024 --memory 3g --cpus 4; }

CX=()   # extra client arguments for one record (proxy settings in the client)
PROXY_ENV=(-e "http_proxy=http://$P-ctl-nginx:9009" -e "HTTP_PROXY=http://$P-ctl-nginx:9009"
           -e "https_proxy=http://$P-ctl-nginx:9009" -e "ALL_PROXY=http://$P-ctl-nginx:9009")
CURLRC_ARGS=(-e HOME=/t/home -v "$CURLRC:/t/home/.curlrc:ro")
client() {   # on the internal network, a neighbour of the containers under test
  docker run --rm "${SAFE_RUN[@]}" ${CX[@]+"${CX[@]}"} --read-only --tmpfs /tmp:size=8m --user 100:101 \
    -v "$CHECK:/t/check.sh:ro" -v "$CONFIRM:/t/confirm.sh:ro" --entrypoint sh "$CURL" "$@"
}
client_in() { # NAME ...: inside NAME's network namespace (the reader's "on the host")
  local n="$1"; shift
  # shellcheck disable=SC2046
  docker run --rm $(ns_run "$n") ${CX[@]+"${CX[@]}"} --read-only --tmpfs /tmp:size=8m --user 100:101 \
    -v "$CHECK:/t/check.sh:ro" --entrypoint sh "$CURL" "$@"
}

# record CELL RUN WHERE ARG [CONFIRM_NAME]
#   WHERE: net (neighbour) or in:<container> (its network namespace)
record() {
  local cell="$1" i="$2" where="$3" arg="$4" dir out code
  dir="$OUT/raw/${cell//\//__}"; mkdir -p "$dir"
  if [ "$where" = net ]; then out="$(client /t/check.sh $arg 2>&1)"; code=$?
  else out="$(client_in "${where#in:}" /t/check.sh $arg 2>&1)"; code=$?; fi
  {
    echo "cell: $cell"; echo "run: $i"; echo "utc: $(date -u +%Y-%m-%dT%H:%M:%SZ)"
    echo "where: $where"
    echo "\$ sh check-ollama-api-exposure.sh $arg"; echo "$out"; echo "exit: $code"
    printf '%s\n' "$out" | grep -qE '^(OPEN|COULD NOT TELL):' || echo "harness: HARNESS_ERROR no verdict line"
    [ ${#CX[@]} -gt 0 ] && echo "client extra: ${CX[*]//$LAB/<lab>}"
    if [ -n "${5:-}" ]; then CX=(); client /t/confirm.sh "$5" 2>&1; fi
  } > "$dir/r$i.txt"
  h_log "$cell r$i exit $code"
}

ngx() { # NAME CONF [extra docker args...]: nginx on the internal network
  local n="$1" c="$2"; shift 2
  docker run -d --name "$n" --hostname "$n" "${SAFE_RUN[@]}" --read-only --tmpfs /tmp:size=8m --user 101:101 \
    -v "$NGX/$c:/etc/nginx/nginx.conf:ro" -v "$NGX/htpasswd:/etc/nginx/htpasswd:ro" "$@" "$NGINX" >/dev/null
}
ngx_in() { # NAME CONF HOSTNS: nginx inside another container's network namespace
  # shellcheck disable=SC2046
  docker run -d --name "$1" $(ns_run "$3") --read-only --tmpfs /tmp:size=8m --user 101:101 \
    -v "$NGX/$2:/etc/nginx/nginx.conf:ro" -v "$NGX/htpasswd:/etc/nginx/htpasswd:ro" "$NGINX" >/dev/null
}

# ---- Controls ----
# Accepts every connection and never answers (run 2 used a one-shot nc; only its first run hung).
docker run -d --name "$P-ctl-hung" --hostname "$P-ctl-hung" "${SAFE_RUN[@]}" --read-only --user 65534:65534 "$ALPINE" \
  nc -lk -p 9000 -e sleep 3600 >/dev/null
ngx "$P-ctl-nginx" controls.conf
ngx "$P-ctl-fake-all" local-fake-all.conf
ngx "$P-ctl-fake-lo" local-fake-loopback.conf
ngx "$P-ctl-other-all" local-not-ollama-all.conf
docker run -d --name "$P-ctl-empty" --hostname "$P-ctl-empty" "${SAFE_RUN[@]}" --read-only --user 65534:65534 "$ALPINE" sleep 3600 >/dev/null
h_assert_isolated
sleep 3
for i in $(seq 1 "$RUNS"); do
  record control/hung-port "$i" net "http://$P-ctl-hung:9000"
  record control/catchall-200 "$i" net "http://$P-ctl-nginx:9001"
  record control/all-404 "$i" net "http://$P-ctl-nginx:9002"
  record control/unknown-host "$i" net "http://no-such-host.lab.invalid:11434"
  record control/refused-port "$i" net "http://$P-ctl-nginx:9999"
  record control/waf-403 "$i" net "http://$P-ctl-nginx:9003"
  record control/json-401 "$i" net "http://$P-ctl-nginx:9004"
  record control/fake-ollama "$i" net "http://$P-ctl-nginx:9005"
  record control/redirect-301 "$i" net "http://$P-ctl-nginx:9006"
  record control/other-json "$i" net "http://$P-ctl-nginx:9007"
  record control/server-500 "$i" net "http://$P-ctl-nginx:9008"
  record control/bad-argument "$i" net "ftp://$P-ctl-nginx:9001"
  record control/local-nothing "$i" "in:$P-ctl-empty" ""
  record control/local-not-ollama-all "$i" "in:$P-ctl-other-all" ""
  record control/local-fake-ollama-all "$i" "in:$P-ctl-fake-all" ""
  record control/local-fake-ollama-loopback "$i" "in:$P-ctl-fake-lo" ""
  record control/proxy-407 "$i" net "http://$P-ctl-nginx:9009"
  CX=("${PROXY_ENV[@]}"); record control/env-proxy-ignored "$i" net "http://$P-ctl-nginx:9005"; CX=()
  CX=("${CURLRC_ARGS[@]}"); record control/curlrc-proxy-ignored "$i" net "http://$P-ctl-nginx:9005"; CX=()
  CX=("${PROXY_ENV[@]}"); record control/local-env-proxy-ignored "$i" "in:$P-ctl-fake-lo" ""; CX=()
done
docker rm -f "$P-ctl-hung" "$P-ctl-nginx" "$P-ctl-fake-all" "$P-ctl-fake-lo" "$P-ctl-other-all" "$P-ctl-empty" >/dev/null
[ "${ONLY_CONTROLS:-0}" = 1 ] && VERSIONS=()

# ---- Ollama ----
# /tmp holds the runners older releases unpack at start (0.1.34 needs more than 64 MB; run 1).
OLL_FS=(--read-only --tmpfs /root/.ollama:size=32m --tmpfs "/tmp:size=${OLL_TMP:-2g}")
start_ol() { # NAME VERSION SETUP
  local n="$1" img="${OL[$2]}"
  case "$3" in
    image-default) docker run -d --name "$n" --hostname "$n" "${SAFE_RUN[@]}" "${OLL_FS[@]}" "$img" >/dev/null ;;
    script-default) docker run -d --name "$n" --hostname "$n" "${SAFE_RUN[@]}" "${OLL_FS[@]}" \
                      --entrypoint /usr/bin/env "$img" -u OLLAMA_HOST /bin/ollama serve >/dev/null ;;
    host-ip) docker run -d --name "$n" --hostname "$n" "${SAFE_RUN[@]}" "${OLL_FS[@]}" --entrypoint /bin/sh "$img" \
               -c 'OLLAMA_HOST="$(hostname -i | cut -d" " -f1):11434" exec /bin/ollama serve' >/dev/null ;;
  esac
}
wait_ol() { # NAME -> 0 when the log says "Listening on", 1 after 120 s, 2 exited
  local t=0
  while [ $t -lt 120 ]; do
    [ "$(docker inspect -f '{{.State.Running}}' "$1" 2>/dev/null)" = true ] || return 2
    docker logs "$1" 2>&1 | grep -q "Listening on" && { sleep 1; return 0; }
    sleep 2; t=$((t+2))
  done
  return 1
}
note_ol() { # NAME CELL RUN: append readiness, bind line and version to the raw file
  local f="$OUT/raw/${2//\//__}/r$3.txt"
  {
    echo "container: $(docker inspect -f 'status={{.State.Status}} exit_code={{.State.ExitCode}}' "$1" 2>&1) ready=$4"
    echo "ollama log: $(docker logs "$1" 2>&1 | grep -o 'Listening on [^ ]* (version [^)]*)' | head -n 1)"
  } >> "$f"
}
save_logs() { for n in "$@"; do docker logs "$n" > "$OUT/logs/${n#"$P"-}-$v-r$i.log" 2>&1; done; docker rm -f "$@" >/dev/null 2>&1; }

for v in ${VERSIONS[@]+"${VERSIONS[@]}"}; do
  img="${OL[$v]}"
  h_disk_note
  h_pull "$img"
  echo "ollama $v $img id=$(docker image inspect "$img" --format '{{.Id}}') size=$(docker image inspect "$img" --format '{{.Size}}')" >> "$OUT/environment.txt"
  setups=(image-default script-default); [ "$v" = "$NEWEST" ] && setups+=(host-ip)
  for i in $(seq 1 "$RUNS"); do
    names=()
    for s in "${setups[@]}"; do start_ol "$P-oll-$s" "$v" "$s"; names+=("$P-oll-$s"); done
    h_assert_isolated
    for s in "${setups[@]}"; do
      n="$P-oll-$s"; wait_ol "$n"; ready=$?
      record "direct/$v/$s" "$i" "in:$n" "" "$n"; note_ol "$n" "direct/$v/$s" "$i" "$ready"
      if [ "$s" != host-ip ]; then
        record "remote/$v/$s" "$i" net "http://$n:11434"; note_ol "$n" "remote/$v/$s" "$i" "$ready"
      fi
      if [ "$s" = image-default ] && [ "$v" = "$NEWEST" ]; then
        docker run -d --name "$P-ctl-proxy407" --hostname "$P-ctl-nginx" --network-alias "$P-ctl-nginx" "${SAFE_RUN[@]}" --read-only --tmpfs /tmp:size=8m \
          --user 101:101 -v "$NGX/controls.conf:/etc/nginx/nginx.conf:ro" "$NGINX" >/dev/null; sleep 1
        CX=("${PROXY_ENV[@]}"); record "remote/$v/image-default-env-proxy" "$i" net "http://$n:11434"; CX=()
        note_ol "$n" "remote/$v/image-default-env-proxy" "$i" "$ready"
        docker rm -f "$P-ctl-proxy407" >/dev/null
      fi
      [ "$i" = 1 ] && docker exec "$n" /bin/ollama --version >> "$OUT/raw/versions-$v-$s.txt" 2>&1
    done
    save_logs "${names[@]}"

    if [ "$v" = "$NEWEST" ]; then
      # Proxy cells, newest version only.
      start_ol "$P-oll-open" "$v" image-default
      for k in lo1 lo2 lo3; do start_ol "$P-oll-$k" "$v" script-default; done
      for n in "$P-oll-open" "$P-oll-lo1" "$P-oll-lo2" "$P-oll-lo3"; do wait_ol "$n" || h_log "$n not ready"; done
      ngx "$P-ngx-auth-net" proxy-auth-to-net.conf
      ngx_in "$P-ngx-auth-lo" proxy-auth-loopback.conf "$P-oll-lo1"
      ngx_in "$P-ngx-faq-lo" proxy-faq-open-loopback.conf "$P-oll-lo2"
      ngx_in "$P-ngx-hostpass-lo" proxy-host-passthrough-loopback.conf "$P-oll-lo3"
      h_assert_isolated
      sleep 2
      record proxy/auth-to-open-ollama/via-proxy "$i" net "http://$P-ngx-auth-net:8080"
      record proxy/auth-to-open-ollama/direct-port "$i" net "http://$P-oll-open:11434"
      record proxy/auth-to-open-ollama/on-host "$i" "in:$P-oll-open" ""
      record proxy/auth-loopback/via-proxy "$i" net "http://$P-oll-lo1:8080"
      record proxy/auth-loopback/direct-port "$i" net "http://$P-oll-lo1:11434"
      record proxy/auth-loopback/on-host "$i" "in:$P-oll-lo1" ""
      record proxy/faq-open-loopback/via-proxy "$i" net "http://$P-oll-lo2:8080"
      record proxy/faq-open-loopback/on-host "$i" "in:$P-oll-lo2" ""
      record proxy/host-passthrough-loopback/via-proxy "$i" net "http://$P-oll-lo3:8080"
      save_logs "$P-oll-open" "$P-oll-lo1" "$P-oll-lo2" "$P-oll-lo3" "$P-ngx-auth-net" "$P-ngx-auth-lo" "$P-ngx-faq-lo" "$P-ngx-hostpass-lo"
    fi
  done
  h_rmi_ours "$img"
  h_disk_note
done

h_down
for r in "$CURL" "$NGINX" "$ALPINE"; do h_rmi_ours "$r"; done
h_hashes
h_log "done: ${OUT##*/ollama-api-exposure/}"
