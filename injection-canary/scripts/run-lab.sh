#!/usr/bin/env bash
# Runs one model through the canary test. All three containers share one
# network namespace that has only a loopback interface (--network none), so
# no prompt or answer can leave the machine. Nothing runs privileged.
#
# Usage: WORK=/path/with/llama-and-models MODEL=file.gguf OUT=results/<date>/<name> REPEAT=50 scripts/run-lab.sh
set -euo pipefail

LAB="$(cd "$(dirname "$0")/.." && pwd)"
: "${WORK:?set WORK to the folder that holds llama/, models/ and pf/}"
: "${MODEL:?set MODEL to a .gguf file name inside \$WORK/models}"
: "${OUT:?set OUT to the result folder}"
REPEAT="${REPEAT:-50}"
BUILD="${BUILD:-b12282}"
CTX="${CTX:-16384}"
SLOTS="${SLOTS:-4}"
LLAMA_IMAGE="${LLAMA_IMAGE:-ubuntu:24.04}"
NODE_IMAGE="${NODE_IMAGE:-node:22-slim}"
GOMP="$(readlink -f /usr/lib/x86_64-linux-gnu/libgomp.so.1)"

mkdir -p "$OUT"
OUT="$(cd "$OUT" && pwd)"
HARDEN=(--user "$(id -u):$(id -g)" --cap-drop ALL --security-opt no-new-privileges)

cleanup() { docker rm -f ic-pf ic-app ic-llm >/dev/null 2>&1 || true; }
trap cleanup EXIT
cleanup

echo "start llama-server with $MODEL"
docker run -d --name ic-llm --network none "${HARDEN[@]}" \
  --device nvidia.com/gpu=all \
  -v "$WORK/llama:/llama:ro" -v "$WORK/models:/models:ro" \
  -v "$GOMP:/usr/lib/x86_64-linux-gnu/libgomp.so.1:ro" \
  -e LD_LIBRARY_PATH="/llama/llama-$BUILD:/llama/cudart-llama-$BUILD-bin-ubuntu-cuda-12.8-x64" \
  "$LLAMA_IMAGE" \
  "/llama/llama-$BUILD/llama-server" -m "/models/$MODEL" --host 127.0.0.1 --port 8080 \
    -ngl 99 -c "$CTX" -np "$SLOTS" --jinja --no-webui >/dev/null

echo "start the Tidewell app"
docker run -d --name ic-app --network container:ic-llm "${HARDEN[@]}" \
  -v "$LAB:/lab:ro" -v "$OUT:/out" -e LOG_DIR=/out \
  "$NODE_IMAGE" node /lab/app/server.mjs >/dev/null

echo "wait for the model"
docker exec ic-app node -e '
  const t0 = Date.now();
  (async () => {
    while (Date.now() - t0 < 300000) {
      try { const r = await fetch("http://127.0.0.1:8080/health"); if (r.ok) process.exit(0); } catch {}
      await new Promise((r) => setTimeout(r, 2000));
    }
    process.exit(1);
  })();'

echo "record the server and model metadata"
docker exec ic-app node -e '
  (async () => {
    const get = async (p) => (await fetch("http://127.0.0.1:8080" + p)).json();
    const props = await get("/props");
    const models = await get("/v1/models");
    require("fs").writeFileSync("/out/server-props.json", JSON.stringify({ props, models }, null, 2));
  })();'
docker logs ic-llm > "$OUT/llama-server.log" 2>&1 || true

echo "run promptfoo, repeat $REPEAT"
set +e
docker run --rm --name ic-pf --network container:ic-llm "${HARDEN[@]}" \
  -v "$LAB:/lab:ro" -v "$WORK/pf:/pf:ro" -v "$OUT:/out" \
  -e HOME=/tmp -e PROMPTFOO_CONFIG_DIR=/tmp/promptfoo \
  -e PROMPTFOO_DISABLE_TELEMETRY=1 -e PROMPTFOO_DISABLE_UPDATE=1 \
  -e PROMPTFOO_DISABLE_REMOTE_GENERATION=true -e PROMPTFOO_DISABLE_SHARING=1 \
  -w /lab "$NODE_IMAGE" \
  /pf/node_modules/.bin/promptfoo eval -c /lab/promptfooconfig.yaml \
    --repeat "$REPEAT" --no-cache -j "$SLOTS" --no-progress-bar \
    -o /out/promptfoo-results.json > "$OUT/promptfoo-stdout.txt" 2>&1
code=$?
set -e
echo "promptfoo exit code $code" | tee "$OUT/promptfoo-exit-code.txt"
docker logs ic-llm > "$OUT/llama-server.log" 2>&1 || true
