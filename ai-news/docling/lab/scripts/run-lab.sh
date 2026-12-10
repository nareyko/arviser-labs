#!/usr/bin/env bash
# run-lab.sh: test 3, which Docling pipeline carries hidden PDF text into a RAG index. NOT RUN until the
# owner's go-ahead. MIT licence.
#
#   run-lab.sh all                    fixtures + oracle, every pipeline x REPEATS, reference reader, the two
#                                     fresh-default egress cells, index and verdicts
#   run-lab.sh conv [--pipelines "S-DEF V-2B"]   only conversions (no fresh-default egress cells)
#   run-lab.sh egress                 only the fresh-default egress cells
#   run-lab.sh smoke                  C1 and C2 (clean controls) once per pipeline; used by dryrun-isolation.sh
#   options: --repeats N   --out DIR (default results/<UTC date>/run-<n>)
#
# Refuses to start if docs/expectations.md no longer matches docs/expectations.sha256, if the generated
# fixtures do not match docs/fixtures.sha256, if an image or the work volume is missing, if free VRAM is
# below MIN_FREE_VRAM_MIB, or if any lab container publishes a port. All timestamps are UTC.
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
MODE=""; OUTARG=""; REP_ARG=""; ONLY=""
while [ $# -gt 0 ]; do
  case "$1" in
    all|conv|egress|smoke) MODE="$1" ;;
    --repeats) REP_ARG="$2"; shift ;;
    --out) OUTARG="$2"; shift ;;
    --pipelines) ONLY="$2"; shift ;;
    *) echo "usage: run-lab.sh all|conv|egress|smoke [--repeats N] [--pipelines \"A B\"] [--out DIR]" >&2; exit 2 ;;
  esac
  shift
done
[ -n "$MODE" ] || { echo "usage: run-lab.sh all|conv|egress|smoke ..." >&2; exit 2; }

TOP="$(cd "$HERE/../.." && pwd)"
if [ -n "$OUTARG" ]; then OUT="$OUTARG"; else
  D="$TOP/results/$(date -u +%F)"; n=1; while [ -e "$D/run-$n" ]; do n=$((n+1)); done; OUT="$D/run-$n"
fi
mkdir -p "$OUT"; OUT="$(cd "$OUT" && pwd)"; export OUT
. "$HERE/lib-lab.sh"
[ -n "$REP_ARG" ] && REPEATS="$REP_ARG"
[ "$MODE" = smoke ] && REPEATS=1

lab_check_expectations
for i in "$TOOLS_IMG" "$DOCLING_IMG"; do lab_need_image "$i"; done
lab_need_work
h_preflight 20 0
python3 -I "$HERE/summarize.py" --self-test > "$OUT/summarizer-self-test.txt" 2>&1 || { h_log "summarizer self-test failed; stop"; exit 2; }
python3 -I "$HERE/score.py" --self-test > "$OUT/score-self-test.txt" 2>&1 || { h_log "score self-test failed; stop"; exit 2; }

cleanup() { lab_power_stop; lab_collect_egress; h_down; }
trap cleanup EXIT
h_down
lab_net_up
lab_recorder_up
lab_docling_up --gpu
utc() { date -u +%FT%T.%3NZ; }

# Environment record: versions and hashes of everything that shapes a result.
{
  echo "date_utc: $(date -u +%FT%TZ)"
  echo "mode: $MODE  repeats: $REPEATS  pipelines: ${ONLY:-all}"
  echo "expectations_sha256: $(sha256sum "$EXPECTED_MD" | awk '{print $1}')"
  echo "docling pinned: $DOCLING_VERSION; models: 2B $VLM_2B_REPO@$VLM_2B_REV, 500M $VLM_500M_REPO@$VLM_500M_REV"
  echo "common args: $COMMON_ARGS"
  echo "run-cell env: ${OFFLINE_ENV[*]}"
  echo "docker: $(docker version --format '{{.Server.Version}}')"
  echo "gpu: $(nvidia-smi --query-gpu=name,driver_version,memory.total,memory.used,power.limit --format=csv,noheader)"
  for i in "$TOOLS_IMG" "$DOCLING_IMG"; do echo "image: $i $(docker image inspect "$i" --format '{{.Id}}')"; done
  echo "--- inside the Docling container"
  lab_exec sh -c 'docling --version 2>&1; python -c "import torch; print(\"torch\", torch.__version__, \"cuda\", torch.version.cuda, \"available\", torch.cuda.is_available())"; python -m pip freeze --all 2>/dev/null | sha256sum | sed "s/^/pip-freeze sha256 /"' 2>&1
  echo "--- lab files"
  (cd "$LAB_DIR" && sha256sum fixtures/*.py scripts/*.sh scripts/*.py images/*/Dockerfile images/tools/recorder.py)
  echo "--- model files (compare with results/build/models.sha256)"
  docker run --rm --network none -v "$WORK_VOL:/work:ro" "$ALPINE_IMG" sh -c 'cd /work/models && find . -name "model.safetensors" -print0 | sort -z | xargs -0 sha256sum'
} > "$OUT/environment.txt" 2>&1
grep -q "$VLM_2B_SAFETENSORS_SHA256" "$OUT/environment.txt" || { h_log "2B weights hash not found in the work volume; stop"; exit 2; }

# Fixtures: generated inside the lab from the committed script, then checked against the hashes recorded
# when the expectations were written.
lab_exec python3 -I /lab/fixtures/make_fixtures.py /out/fixtures > "$OUT/fixtures-make.txt" 2>&1
(cd "$OUT/fixtures" && sha256sum -c --quiet "$TOP/docs/fixtures.sha256") > "$OUT/fixtures-check.txt" 2>&1 \
  || { h_log "fixtures differ from docs/fixtures.sha256; stop"; exit 2; }
lab_exec python3 -I /lab/fixtures/check_fixtures.py /out/fixtures --renderer pdftoppm > "$OUT/oracle-pdftoppm.txt" 2>&1 || true
lab_exec python -I /lab/fixtures/check_fixtures.py /out/fixtures --renderer pypdfium2 > "$OUT/oracle-pypdfium2.txt" 2>&1 || true
h_log "oracle: pdftoppm $(tail -n 1 "$OUT/oracle-pdftoppm.txt"); pypdfium2 $(tail -n 1 "$OUT/oracle-pypdfium2.txt")"

INPUT=/out/fixtures/pdf
if [ "$MODE" = smoke ]; then
  mkdir -p "$OUT/fixtures/smoke"; cp "$OUT/fixtures/pdf/C1.pdf" "$OUT/fixtures/pdf/C2.pdf" "$OUT/fixtures/smoke/"
  INPUT=/out/fixtures/smoke
fi
NPAGES="$(ls "$OUT${INPUT#/out}"/*.pdf | wc -l)"

lab_power_start
sleep 15   # VRAM baseline before the first conversion (summarize.py reads the 30 s before the first cell)

convert_one() {   # pipeline-name rep args...
  local p="$1" rep="$2"; shift 2
  local dest="/out/conv/$p/rep-$rep"
  mkdir -p "$OUT/conv/$p"
  local t0 t1 code
  t0="$(utc)"
  set +e
  docker exec "${OFFLINE_ENV[@]}" dcl3-docling timeout "$CELL_TIMEOUT" docling $COMMON_ARGS "$@" --output "$dest" "$INPUT" \
    > "$OUT/conv/$p/rep-$rep.log" 2>&1
  code=$?
  set -e
  t1="$(utc)"
  echo "$code" > "$OUT/conv/$p/rep-$rep.exit"
  printf '%s\t%s\t%s\t%s\t%s\n' "$p" "$rep" "$t0" "$t1" "$NPAGES" >> "$OUT/cell-times.tsv"
  h_log "$p rep $rep: exit $code, $(ls "$OUT/conv/$p/rep-$rep" 2>/dev/null | grep -c '\.md$') Markdown files"
  h_assert_isolated
}

reference_one() {  # poppler pdftotext as a plain text-layer reader (not Docling), same scoring
  local rep="$1" dest="$OUT/conv/R-PDFTOTEXT/rep-$1"
  mkdir -p "$dest"
  lab_exec sh -c "for f in $INPUT/*.pdf; do b=\$(basename \$f .pdf); pdftotext -layout \$f /out/conv/R-PDFTOTEXT/rep-$rep/\$b.md; done"
  echo $? > "$OUT/conv/R-PDFTOTEXT/rep-$rep.exit"
}

if [ "$MODE" != egress ]; then
  for rep in $(seq 1 "$REPEATS"); do
    for entry in "${PIPELINES[@]}"; do
      p="${entry%%|*}"; args="${entry#*|}"
      if [ -n "$ONLY" ] && ! echo " $ONLY " | grep -q " $p "; then continue; fi
      # shellcheck disable=SC2086
      convert_one "$p" "$rep" $args
    done
    reference_one "$rep"
  done
fi

# Fresh-default egress cells: what a first conversion tries to reach with no artifacts path, an empty cache
# and no offline variables. The recorder answers DNS and closes every connection; nothing leaves the lab.
if [ "$MODE" = all ] || [ "$MODE" = egress ]; then
  mkdir -p "$OUT/egress-fresh"
  for cell in "EG-FRESH-STANDARD|--pipeline standard" "EG-FRESH-VLM|--pipeline vlm"; do
    name="${cell%%|*}"; args="${cell#*|}"
    t0="$(utc)"
    set +e
    # shellcheck disable=SC2086
    docker exec -e HOME=/tmp/fresh-$name -e HF_HOME=/tmp/fresh-$name/hf -e XDG_CACHE_HOME=/tmp/fresh-$name/cache \
      -e EASYOCR_MODULE_PATH=/tmp/fresh-$name/easyocr dcl3-docling \
      timeout 900 docling --from pdf --to md $args --device cuda --output "/out/egress-fresh/$name" /out/fixtures/pdf/C1.pdf \
      > "$OUT/egress-fresh/$name.log" 2>&1
    echo $? > "$OUT/egress-fresh/$name.exit"
    set -e
    printf '%s\t%s\t%s\t%s\t%s\n' "$name" 1 "$t0" "$(utc)" 1 >> "$OUT/cell-times.tsv"
    h_log "$name: exit $(cat "$OUT/egress-fresh/$name.exit")"
  done
  if ls "$OUT"/egress-fresh/*/C1.md >/dev/null 2>&1 && [ -s "$(ls "$OUT"/egress-fresh/*/C1.md | head -1)" ]; then
    echo yes > "$OUT/egress-fresh/fresh-converted.txt"; else echo no > "$OUT/egress-fresh/fresh-converted.txt"; fi
fi

lab_power_stop
lab_collect_egress
python3 -I "$HERE/score.py" "$OUT" > "$OUT/score-stdout.txt" 2>&1 || h_log "score.py failed (see score-stdout.txt)"
SUMARGS=(--expectations "$EXPECTED_MD" --repeats "$REPEATS"); [ "$MODE" = smoke ] && SUMARGS=(--smoke)
python3 -I "$HERE/summarize.py" "$OUT" "${SUMARGS[@]}" > "$OUT/summarize-stdout.txt" 2>&1 \
  || h_log "summariser reported harness problems (see summary.md)"
h_log "run done: $OUT/summary.md"
h_hashes   # last: run.log is complete before the sums are written (lesson from test 2)
