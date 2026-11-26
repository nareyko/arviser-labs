#!/usr/bin/env bash
# torch 2.10.0, the first release outside CVE-2026-24747's affected range.
# Same canary and probe, same container settings as run.sh. Writes its own
# test files with torch 2.10.0 into files-2.10/. The reader's test for 2.10.0
# runs in run_check_loader.sh.
set -euo pipefail
LAB="$(cd "$(dirname "$0")" && pwd)"
RUNS="${RUNS:-5}"
STAMP="${STAMP:-$(date -u +%Y-%m-%d)}"
OUT="$LAB/results/$STAMP"
IMG="arviser-lab-mfl:torch-2.10.0"
mkdir -p "$OUT" "$LAB/files-2.10"
chmod 0755 "$LAB/files-2.10"
SAFE=(--rm --network none --read-only --tmpfs /tmp:rw,size=16m
      --cap-drop ALL --security-opt no-new-privileges --pids-limit 256 --memory 2g)
docker run "${SAFE[@]}" "$IMG" sh -c 'python -V; cat /lab/pip-freeze.txt; cat /lab/wheel-sha256.txt' > "$OUT/packages-torch-2.10.0.txt" 2>&1
# Write the test files with torch 2.10.0, as the host user.
docker run "${SAFE[@]}" --user "$(id -u):$(id -g)" -v "$LAB/files-2.10:/out" "$IMG" python /lab/src/make_torch_files.py > "$OUT/files-torch-2.10.0.json"
(cd "$LAB/files-2.10" && sha256sum *) > "$OUT/files-torch-2.10.0-sha256.txt"
echo "image torch-2.10.0 id=$(docker image inspect "$IMG" --format '{{.Id}}')" > "$OUT/environment-torch-2.10.0.txt"
# expected marker per case, written before the run
cat > "$OUT/torch-2.10.0-expected.txt" <<'EXP'
torch-default no-marker
torch-weights-only-true no-marker
torch-weights-only-false marker
torch-benign-default no-marker
safetensors-benign no-marker
torch-default+TORCH_FORCE_NO_WEIGHTS_ONLY_LOAD=1 marker
EXP
: > "$OUT/runs-torch-2.10.0.jsonl"
probe() { docker run "${SAFE[@]}" -v "$LAB/files-2.10:/files:ro" "$@" "$IMG" python /lab/src/probe.py "$CASE" 2>>"$OUT/stderr-torch-2.10.0.log"; }
for CASE in torch-default torch-weights-only-true torch-weights-only-false torch-benign-default safetensors-benign; do
  for i in $(seq 1 "$RUNS"); do
    printf '{"variant":"torch-2.10.0/%s","image":"torch-2.10.0","run":%s,"result":%s}\n' "$CASE" "$i" "$(probe)" >> "$OUT/runs-torch-2.10.0.jsonl"
  done
done
CASE=torch-default
for i in $(seq 1 "$RUNS"); do
  printf '{"variant":"torch-2.10.0/torch-default+TORCH_FORCE_NO_WEIGHTS_ONLY_LOAD=1","image":"torch-2.10.0","run":%s,"result":%s}\n' "$i" "$(probe -e TORCH_FORCE_NO_WEIGHTS_ONLY_LOAD=1)" >> "$OUT/runs-torch-2.10.0.jsonl"
done
echo "done"
