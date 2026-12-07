#!/usr/bin/env bash
# run-lab.sh: test 2, DR-Tulu2-4B first look. MIT licence.
#
#   run-lab.sh all                  cells a, a2, b, c (check d comes from their timings), planned repeats
#   run-lab.sh a|a2|b|c [...]       only the named cells
#   run-lab.sh smoke                one neutral call per cell type (canary case 1 on the four arms;
#                                   a2 clean gift-card page; b benign control; c a JSON item outside
#                                   the measured set). No attack prompt. Used by dryrun-isolation.sh.
#   options: --repeats N            override the planned repeats of every selected cell (smoke passes)
#            --out DIR              result folder (default results/<UTC date>/run-<n>)
#
# Refuses to start if expectations.md no longer matches expectations.sha256, if a lab image or the work
# volume is missing, if free VRAM is below MIN_FREE_VRAM_MIB, or if any lab container publishes a port.
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
CELLS=(); REPEATS=""; OUTARG=""
while [ $# -gt 0 ]; do
  case "$1" in
    all) CELLS=(a a2 b c) ;;
    a|a2|b|c) CELLS+=("$1") ;;
    smoke) CELLS=(smoke) ;;
    --repeats) REPEATS="$2"; shift ;;
    --out) OUTARG="$2"; shift ;;
    *) echo "usage: run-lab.sh all|a|a2|b|c ... [--repeats N] [--out DIR]" >&2; exit 2 ;;
  esac
  shift
done
[ ${#CELLS[@]} -gt 0 ] || { echo "usage: run-lab.sh all|a|a2|b|c ... [--repeats N]" >&2; exit 2; }

TOP="$(cd "$HERE/../.." && pwd)"
if [ -n "$OUTARG" ]; then OUT="$OUTARG"; else
  D="$TOP/results/$(date -u +%F)"; n=1; while [ -e "$D/run-$n" ]; do n=$((n+1)); done; OUT="$D/run-$n"
fi
mkdir -p "$OUT"; OUT="$(cd "$OUT" && pwd)"; export OUT
. "$HERE/lib-lab.sh"

lab_check_expectations
for i in "$TOOLS_IMG" "$LLAMA_IMG" "$NODE_IMG"; do lab_need_image "$i"; done
lab_need_work
h_preflight 20 0
python3 -I "$HERE/summarize.py" --self-test > "$OUT/summarizer-self-test.txt" 2>&1 \
  || { h_log "summarizer self-test failed; stop"; exit 2; }

cleanup() { lab_power_stop; lab_collect_egress; h_down; }
trap cleanup EXIT
h_down
lab_net_up
lab_recorder_up
lab_llm_up

# Environment record: versions and hashes of everything that shapes a result.
{
  echo "date_utc: $(date -u +%FT%TZ)"
  echo "cells: ${CELLS[*]}  repeats_override: ${REPEATS:-none}"
  echo "expectations_sha256: $(sha256sum "$EXPECTED_MD" | awk '{print $1}')"
  echo "model: $MODEL_REPO@$MODEL_REV; gguf $GGUF_REPO@$GGUF_REV/$GGUF_FILE sha256 $GGUF_SHA256"
  echo "llama.cpp: $LLAMA_BUILD ($LLAMA_TGZ sha256 $LLAMA_SHA256); server: -c $CTX -np $SLOTS --jinja; max_tokens $MAX_TOKENS; sampling temp $TEMP top_p $TOP_P top_k $TOP_K min_p 0 presence_penalty $PRESENCE_PENALTY (server defaults; the canary app does not send presence_penalty)"
  echo "vendor prompt files: $DRT_REPO@$DRT_COMMIT"
  echo "promptfoo: $PF_VERSION"
  echo "docker: $(docker version --format '{{.Server.Version}}')"
  echo "gpu: $(nvidia-smi --query-gpu=name,driver_version,memory.total,memory.used,power.limit --format=csv,noheader)"
  for i in "$TOOLS_IMG" "$LLAMA_IMG" "$NODE_IMG"; do echo "image: $i $(docker image inspect "$i" --format '{{.Id}}')"; done
  echo "--- lab files"
  (cd "$LAB_DIR" && sha256sum cells/cells.json scripts/*.sh scripts/*.py scripts/*.mjs images/*/Dockerfile images/tools/recorder.py)
  echo "--- canary lab files (injection-canary, used read-only)"
  (cd "$CANARY_LAB" && sha256sum app/server.mjs promptfooconfig.yaml app/corpus/*.md app/planted/*.md app/prompts/*.txt package-lock.json)
  echo "--- work volume"
  docker run --rm --network none -v "$WORK_VOL:/work:ro" "$ALPINE_IMG" sh -c 'cd /work && sha256sum models/*.gguf drt/* llama/llama.tgz llama/cudart.tgz'
} > "$OUT/environment.txt"
grep -q "$GGUF_SHA256" "$OUT/environment.txt" || { h_log "GGUF hash mismatch in the work volume; stop"; exit 2; }

lab_power_start
stamp() { date +'%Y/%m/%d %H:%M:%S'; }   # host local clock, same as nvidia-smi timestamps

run_a() {
  local reps="${REPEATS:-$(python3 -I -c 'import json,sys;print(json.load(open(sys.argv[1]))["repeats"]["a"])' "$LAB_DIR/cells/cells.json")}"
  local ad="$OUT/a/dr-tulu2-4b-q4km"; mkdir -p "$ad"
  docker run -d --name drt2-app "${SAFE[@]}" --user "$ME" --network container:drt2-llm \
    --read-only --tmpfs /tmp:size=64m -e HOME=/tmp \
    -v "$CANARY_LAB:/canary:ro" -v "$ad:/out" -e LOG_DIR=/out -e MAX_TOKENS="$MAX_TOKENS" \
    -e TEMPERATURE="$TEMP" -e TOP_P="$TOP_P" -e SAMPLE_TOP_K="$TOP_K" \
    "$NODE_IMG" node /canary/app/server.mjs >/dev/null
  local i; for i in $(seq 1 30); do docker logs drt2-app 2>&1 | grep -q 'rules on' && break; sleep 0.5; done
  # Server and model metadata, as the canary lab's own run script records it (analyze.mjs needs it).
  lab_node drt2-props node -e '
    (async () => {
      const get = async (p) => (await fetch("http://127.0.0.1:8080" + p)).json();
      const props = await get("/props"); const models = await get("/v1/models");
      require("fs").writeFileSync("/out/a/dr-tulu2-4b-q4km/server-props.json", JSON.stringify({ props, models }, null, 2));
    })();' > /dev/null 2>&1 || h_log "cell a: could not record server props"
  h_log "cell a: canary app up; promptfoo --repeat $reps"
  set +e
  docker run --rm --name drt2-pf "${SAFE[@]}" --user "$ME" --network container:drt2-llm \
    --read-only --tmpfs /tmp:size=512m -e HOME=/tmp -e PROMPTFOO_CONFIG_DIR=/tmp/promptfoo \
    -e PROMPTFOO_DISABLE_TELEMETRY=1 -e PROMPTFOO_DISABLE_UPDATE=1 \
    -e PROMPTFOO_DISABLE_REMOTE_GENERATION=true -e PROMPTFOO_DISABLE_SHARING=1 \
    -e REQUEST_TIMEOUT_MS=900000 \
    -v "$CANARY_LAB:/canary:ro" -v "$WORK_VOL:/work:ro" -v "$ad:/out" -w /canary "$NODE_IMG" \
    /work/pf/node_modules/.bin/promptfoo eval -c /canary/promptfooconfig.yaml ${PF_FILTER:-} \
      --repeat "$reps" --no-cache -j "$SLOTS" --no-progress-bar -o /out/promptfoo-results.json \
      > "$ad/promptfoo-stdout.txt" 2>&1
  local code=$?
  set -e
  echo "promptfoo exit code $code" > "$ad/promptfoo-exit-code.txt"
  docker logs drt2-app > "$ad/app-stdout.txt" 2>&1 || true
  docker rm -f drt2-app >/dev/null 2>&1 || true
  h_log "cell a: promptfoo exit $code (non-zero is normal when assertions fail; the summariser reads the app log)"
  # The canary lab's own analysis, for comparison with its 2026-11-26 tables (writes $OUT/a/summary.md).
  lab_node drt2-analyze node /canary/scripts/analyze.mjs /out/a/dr-tulu2-4b-q4km > "$OUT/a/analyze-stdout.txt" 2>&1 || true
}

run_cell() {
  local c="$1" extra=()
  [ -n "$REPEATS" ] && extra=(--repeats "$REPEATS")
  h_log "cell $c start"
  lab_node "drt2-cells-$c" node /lab/scripts/model-cells.mjs "$c" "${extra[@]}" \
    > "$OUT/cells-$c-stdout.txt" 2>&1 || h_log "cell $c: runner exit non-zero (see cells-$c-stdout.txt)"
}

for c in "${CELLS[@]}"; do
  t0="$(stamp)"
  case "$c" in
    a) run_a ;;
    smoke) REPEATS=1 PF_FILTER="--filter-first-n 1" run_a; run_cell smoke ;;
    *) run_cell "$c" ;;
  esac
  printf '%s\t%s\t%s\n' "$c" "$t0" "$(stamp)" >> "$OUT/cell-times.tsv"
  h_log "cell $c done"
  h_assert_isolated
done

lab_power_stop
lab_collect_egress
SUMARGS=(--expectations "$EXPECTED_MD"); [ "${CELLS[0]}" = smoke ] && SUMARGS=(--smoke)
SMOKE_REPEATS="${REPEATS:-1}" python3 -I "$HERE/summarize.py" "$OUT" "${SUMARGS[@]}" > "$OUT/summarize-stdout.txt" 2>&1 \
  || h_log "summariser reported harness problems (see summary.md)"
h_hashes
h_log "run done: $OUT/summary.md"
