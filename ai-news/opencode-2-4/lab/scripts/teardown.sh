#!/usr/bin/env bash
# teardown.sh: remove everything this lab started. MIT licence.
#   teardown.sh          containers and networks with the label arviser.lab=oc24 (keeps images and model)
#   teardown.sh --purge  also the two lab-built images, the images this lab pulled (only those listed
#                        in results/build/.pulled-by-this-run) and the model volume arviser-oc24-ollama
set -euo pipefail
OUT="$(cd "$(dirname "$0")/../.." && pwd)/results/build"; export OUT
. "$(dirname "$0")/lib-oc.sh"
h_down
docker network rm arviser-oc24-pull >/dev/null 2>&1 || true
h_log "containers and networks with label $LABEL removed"
if [ "${1:-}" = "--purge" ]; then
  docker image rm "$TOOLS_IMG" "$MCP_IMG" >/dev/null 2>&1 || true
  h_rmi_ours "$OC_IMG"; h_rmi_ours "$OLLAMA_IMG"
  docker volume rm "$OLLAMA_VOL" >/dev/null 2>&1 || true
  h_log "purged lab images, pulled images and model volume"
fi
left="$(docker ps -aq --filter "label=$LABEL" | wc -l)"
h_log "containers left with label: $left"
