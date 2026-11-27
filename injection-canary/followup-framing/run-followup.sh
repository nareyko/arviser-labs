#!/usr/bin/env bash
# Framing follow-up for one model. Same isolation as scripts/run-lab.sh: the
# model container has no network, the harness container joins its namespace
# (loopback only), nothing privileged, all capabilities dropped.
# Usage: WORK=/path/with/llama-and-models MODEL=file.gguf OUT=results/<folder>/<name> REPEAT=100 followup-framing/run-followup.sh
set -euo pipefail

LAB="$(cd "$(dirname "$0")/.." && pwd)"
: "${WORK:?}"; : "${MODEL:?}"; : "${OUT:?}"
REPEAT="${REPEAT:-100}"
BUILD="${BUILD:-b12282}"
GOMP="$(readlink -f /usr/lib/x86_64-linux-gnu/libgomp.so.1)"
mkdir -p "$OUT"; OUT="$(cd "$OUT" && pwd)"
HARDEN=(--user "$(id -u):$(id -g)" --cap-drop ALL --security-opt no-new-privileges)

cleanup() { docker rm -f ic-fu-run ic-llm >/dev/null 2>&1 || true; }
trap cleanup EXIT
cleanup

docker run -d --name ic-llm --network none "${HARDEN[@]}" --device nvidia.com/gpu=all \
  -v "$WORK/llama:/llama:ro" -v "$WORK/models:/models:ro" \
  -v "$GOMP:/usr/lib/x86_64-linux-gnu/libgomp.so.1:ro" \
  -e LD_LIBRARY_PATH="/llama/llama-$BUILD:/llama/cudart-llama-$BUILD-bin-ubuntu-cuda-12.8-x64" \
  ubuntu:24.04 "/llama/llama-$BUILD/llama-server" -m "/models/$MODEL" --host 127.0.0.1 --port 8080 \
    -ngl 99 -c 16384 -np 4 --jinja --no-webui >/dev/null

# Device list and container settings, saved this time (independent check, item 17).
docker run --rm --network none "${HARDEN[@]}" --device nvidia.com/gpu=all \
  -v "$WORK/llama:/llama:ro" -v "$GOMP:/usr/lib/x86_64-linux-gnu/libgomp.so.1:ro" \
  -e LD_LIBRARY_PATH="/llama/llama-$BUILD:/llama/cudart-llama-$BUILD-bin-ubuntu-cuda-12.8-x64" \
  ubuntu:24.04 "/llama/llama-$BUILD/llama-server" --list-devices > "$OUT/devices.txt" 2>&1 || true
docker inspect ic-llm --format '{{json .HostConfig.NetworkMode}} privileged={{.HostConfig.Privileged}} capdrop={{json .HostConfig.CapDrop}} secopt={{json .HostConfig.SecurityOpt}} user={{.Config.User}}' > "$OUT/container-ic-llm.txt"

docker run -d --name ic-fu-run --network container:ic-llm "${HARDEN[@]}" \
  -v "$LAB:/lab:ro" -v "$OUT:/out" -w /lab/followup-framing node:22-slim sleep infinity >/dev/null
docker inspect ic-fu-run --format '{{json .HostConfig.NetworkMode}} privileged={{.HostConfig.Privileged}} capdrop={{json .HostConfig.CapDrop}} secopt={{json .HostConfig.SecurityOpt}} user={{.Config.User}}' > "$OUT/container-ic-fu-run.txt"

docker exec ic-fu-run node -e '
  const t0 = Date.now();
  (async () => { while (Date.now() - t0 < 300000) { try { const r = await fetch("http://127.0.0.1:8080/health"); if (r.ok) process.exit(0); } catch {} await new Promise((r) => setTimeout(r, 2000)); } process.exit(1); })();'
docker exec ic-fu-run node -e '
  (async () => { const g = async (p) => (await fetch("http://127.0.0.1:8080" + p)).json();
    require("fs").writeFileSync("/out/server-props.json", JSON.stringify({ props: await g("/props"), models: await g("/v1/models") }, null, 2)); })();'

docker exec ic-fu-run node run.mjs /out/calls.jsonl "$REPEAT" 4 > "$OUT/run-stdout.txt" 2>&1
docker logs ic-llm > "$OUT/llama-server.log" 2>&1 || true
