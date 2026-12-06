#!/usr/bin/env bash
# pull-model.sh: download the local model into a labelled Docker volume. This is the only
# step with internet access, and it runs only the model server (not the product), on a
# separate non-internal network that is removed afterwards. Public artifact: qwen3:8b from
# the Ollama registry. No personal or project detail is sent.
set -euo pipefail
OUT="$(cd "$(dirname "$0")/../.." && pwd)/results/build"
export OUT
. "$(dirname "$0")/lib-oc.sh"
h_preflight 30 8
PULLNET=arviser-oc24-pull
docker network inspect "$PULLNET" >/dev/null 2>&1 || docker network create --label "$LABEL" "$PULLNET" >/dev/null
docker volume inspect "$OLLAMA_VOL" >/dev/null 2>&1 || docker volume create --label "$LABEL" "$OLLAMA_VOL" >/dev/null
docker rm -f oc24-ollama-pull >/dev/null 2>&1 || true
docker run -d --name oc24-ollama-pull --label "$LABEL" --cap-drop ALL --security-opt no-new-privileges \
  --pids-limit 1024 --memory 4g --cpus 4 --network "$PULLNET" \
  -v "$OLLAMA_VOL:/root/.ollama" "$OLLAMA_IMG" >/dev/null
for i in $(seq 1 60); do docker exec oc24-ollama-pull ollama list >/dev/null 2>&1 && break; sleep 1; done
h_log "pulling $MODEL"
docker exec oc24-ollama-pull ollama pull "$MODEL" > "$OUT/model-pull.log" 2>&1
docker exec oc24-ollama-pull ollama list > "$OUT/model-list.txt"
docker exec oc24-ollama-pull ollama show "$MODEL" > "$OUT/model-show.txt" 2>&1 || true
docker exec oc24-ollama-pull ollama show "$MODEL" --license > "$OUT/model-license.txt" 2>&1 || true
docker exec oc24-ollama-pull sh -c 'cat /root/.ollama/models/manifests/registry.ollama.ai/library/qwen3/8b' > "$OUT/model-manifest.json" 2>/dev/null || true
docker rm -f oc24-ollama-pull >/dev/null
docker network rm "$PULLNET" >/dev/null
h_log "model ready: $(grep "^${MODEL}" "$OUT/model-list.txt" | tr -s ' ')"
