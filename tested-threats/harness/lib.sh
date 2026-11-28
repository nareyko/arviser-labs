# harness/lib.sh: shared shell helpers for Arviser tested-threat labs.
# Source it from a lab's run script after setting LAB_SLUG and OUT.
#
# What it enforces:
#   - every container gets the label arviser.lab=$LAB_SLUG, no published
#     ports, no privileged mode, all capabilities dropped, no-new-privileges,
#     memory, CPU and process limits;
#   - one internal Docker network per run (no route outside the host);
#   - images only by digest; an image that was already on the host before
#     the run is never removed by cleanup;
#   - a free-disk floor and a budget for the images the lab pulls;
#   - a hash list of every raw file at the end.
# MIT licence.

: "${LAB_SLUG:?set LAB_SLUG}"
: "${OUT:?set OUT}"
LABEL="arviser.lab=$LAB_SLUG"
NET="${NET:-arviser-$LAB_SLUG-net}"
PULLED_LIST="$OUT/.pulled-by-this-run"

SAFE_RUN=(--label "$LABEL" --network "$NET" --cap-drop ALL
          --security-opt no-new-privileges --pids-limit 1024
          --memory 3g --cpus 4)

h_log() { printf '%s %s\n' "$(date -u +%H:%M:%SZ)" "$*" | tee -a "$OUT/run.log" >&2; }

# h_preflight MIN_FREE_GB BUDGET_GB: refuse to start when the Docker disk
# has less than MIN_FREE_GB free, or less than BUDGET_GB plus a 20 GB margin.
h_preflight() {
  local min="$1" budget="$2" root free
  root="$(docker info --format '{{.DockerRootDir}}')"
  free=$(df -BG --output=avail "$root" 2>/dev/null | tail -n 1 | tr -dc 0-9)
  [ -n "$free" ] || free=$(df -BG --output=avail / | tail -n 1 | tr -dc 0-9)
  h_log "preflight: docker root $root, free ${free} GB, budget ${budget} GB"
  if [ "$free" -lt "$min" ] || [ "$free" -lt $((budget + 20)) ]; then
    h_log "preflight: not enough free disk, stopping"; exit 2
  fi
}

# h_pull REF@sha256:...: pull by digest, remember it if it was not here before.
h_pull() {
  local ref="$1"
  case "$ref" in *@sha256:*) ;; *) h_log "refusing unpinned image $ref"; exit 2;; esac
  if docker image inspect "$ref" >/dev/null 2>&1; then
    h_log "image present before this run, will not remove: $ref"
  else
    docker pull -q "$ref" >/dev/null || { h_log "pull failed: $ref"; exit 2; }
    echo "$ref" >> "$PULLED_LIST"
    h_log "pulled: $ref ($(docker image inspect "$ref" --format '{{.Size}}') bytes)"
  fi
}

# h_rmi_ours REF: remove an image only if this run pulled it.
h_rmi_ours() {
  local ref="$1"
  if [ -f "$PULLED_LIST" ] && grep -qxF "$ref" "$PULLED_LIST"; then
    docker image rm "$ref" >/dev/null 2>&1 && h_log "removed our image $ref"
    grep -vxF "$ref" "$PULLED_LIST" > "$PULLED_LIST.tmp" || true
    mv "$PULLED_LIST.tmp" "$PULLED_LIST"
  fi
}

h_net_up() {
  docker network inspect "$NET" >/dev/null 2>&1 || \
    docker network create --internal --label "$LABEL" "$NET" >/dev/null
  [ "$(docker network inspect "$NET" --format '{{.Internal}}')" = "true" ] || { h_log "network not internal"; exit 2; }
}

# Stop and remove only containers and networks that carry this lab's label.
h_down() {
  local ids
  ids="$(docker ps -aq --filter "label=$LABEL")"
  [ -n "$ids" ] && docker rm -f $ids >/dev/null 2>&1
  docker network ls -q --filter "label=$LABEL" | xargs -r docker network rm >/dev/null 2>&1
  return 0
}

# Refuse if any of our containers publishes a port or runs privileged.
h_assert_isolated() {
  local id
  for id in $(docker ps -q --filter "label=$LABEL"); do
    if [ -n "$(docker port "$id")" ]; then h_log "container $id publishes a port"; exit 2; fi
    if [ "$(docker inspect "$id" --format '{{.HostConfig.Privileged}}')" = "true" ]; then h_log "container $id is privileged"; exit 2; fi
  done
}

h_hashes() { (cd "$OUT" && find . -type f ! -name SHA256SUMS ! -name '.pulled-by-this-run' -print0 | sort -z | xargs -0 sha256sum > SHA256SUMS); }

h_disk_note() { h_log "disk: $(df -h --output=avail / | tail -n 1 | tr -d ' ') free; docker images $(docker system df --format '{{.Type}} {{.Size}}' | grep Images)"; }
