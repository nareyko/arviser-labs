#!/usr/bin/env bash
# teardown.sh: remove everything this lab started. MIT licence.
#   teardown.sh          containers and networks with the label arviser.lab=dcl3 (keeps images and work volume)
#   teardown.sh --purge  also the two lab-built images and the work volume arviser-dcl3-work (wheels, venv,
#                        models: about 20 GB). Base images that were on the host before (python slim) stay;
#                        images this lab pulled are listed in results/build/.pulled-by-this-run and removed only from there.
# Never touches containers, images or volumes without the lab's label, the LocalAI process, or the volumes of
# tests 1 and 2.
set -euo pipefail
OUT="$(cd "$(dirname "$0")/../.." && pwd)/results/build"; export OUT
. "$(dirname "$0")/lib-lab.sh"
h_down
h_log "containers and networks with label $LABEL removed"
if [ "${1:-}" = "--purge" ]; then
  docker image rm "$TOOLS_IMG" "$DOCLING_IMG" >/dev/null 2>&1 || true
  h_rmi_ours "$PY_IMG"; h_rmi_ours "$ALPINE_IMG"
  if [ "$(docker volume inspect "$WORK_VOL" --format '{{index .Labels "arviser.lab"}}' 2>/dev/null)" = "$LAB_SLUG" ]; then
    docker volume rm "$WORK_VOL" >/dev/null && h_log "removed volume $WORK_VOL"
  fi
  h_log "purged lab images and work volume"
fi
left="$(docker ps -aq --filter "label=$LABEL" | wc -l)"
h_log "containers left with label: $left"
