#!/usr/bin/env bash
# Lab: "Loading a model file runs code". Builds nothing; run build.sh first.
# Every load runs in a fresh container with no network, no capabilities,
# a read-only root filesystem, a non-root user and a small /tmp.
# The only host path mounted is this lab's own files/ folder (read-only at
# load time; written once, by a container running as your own user ID, so the
# folder never needs to be world-writable).
set -euo pipefail

LAB="$(cd "$(dirname "$0")" && pwd)"
RUNS="${RUNS:-5}"
STAMP="${STAMP:-$(date -u +%Y-%m-%d)}"
OUT="$LAB/results/$STAMP"
mkdir -p "$OUT" "$LAB/files"
chmod 0755 "$LAB/files"
WRITER=(--user "$(id -u):$(id -g)")   # write as the host user, not as uid 10001

SAFE=(--rm --network none --read-only --tmpfs /tmp:rw,size=16m
      --cap-drop ALL --security-opt no-new-privileges --pids-limit 256 --memory 2g)

img() { echo "arviser-lab-mfl:$1"; }

# 1. Environment record: images, digests, wheel hashes, Docker version.
{
  echo "date_utc: $(date -u +%Y-%m-%dT%H:%M:%SZ)"
  echo "docker: $(docker version --format '{{.Server.Version}}')"
  echo "host_kernel: $(uname -r)"
  for t in torch-2.5.1 torch-2.6.0 numpy-1.16.2 numpy-1.16.3 picklescan-1.0.5; do
    echo "image $t id=$(docker image inspect "$(img $t)" --format '{{.Id}}')"
  done
} > "$OUT/environment.txt"
for t in torch-2.5.1 torch-2.6.0 numpy-1.16.2 numpy-1.16.3 picklescan-1.0.5; do
  docker run "${SAFE[@]}" "$(img $t)" sh -c 'python -V; cat /lab/pip-freeze.txt; cat /lab/wheel-sha256.txt' \
    > "$OUT/packages-$t.txt" 2>&1
done

# 2. Write the test files (saving never triggers the canary).
docker run "${SAFE[@]}" "${WRITER[@]}" -v "$LAB/files:/out" "$(img torch-2.6.0)" python /lab/src/make_torch_files.py > "$OUT/files-torch.json"
docker run "${SAFE[@]}" "${WRITER[@]}" -v "$LAB/files:/out" "$(img numpy-1.16.3)" python /lab/src/make_numpy_files.py > "$OUT/files-numpy.json"
(cd "$LAB/files" && sha256sum *) > "$OUT/files-sha256.txt"

# 3. Loads. One fresh container per run.
probe() { # image case [extra docker args...]
  local t="$1" c="$2"; shift 2
  docker run "${SAFE[@]}" -v "$LAB/files:/files:ro" "$@" "$(img "$t")" python /lab/src/probe.py "$c" 2>>"$OUT/stderr.log"
}
: > "$OUT/runs.jsonl"
record() { # label image case [extra...]
  local label="$1"; shift
  for i in $(seq 1 "$RUNS"); do
    line="$(probe "$@")"
    printf '{"variant":"%s","image":"%s","run":%s,"result":%s}\n' "$label" "$1" "$i" "$line" >> "$OUT/runs.jsonl"
  done
}
for t in torch-2.5.1 torch-2.6.0; do
  for c in torch-default torch-weights-only-true torch-weights-only-false torch-benign-default safetensors-benign; do
    record "$t/$c" "$t" "$c"
  done
done
# PyTorch 2.6 documents an environment variable that turns the old default back on.
record "torch-2.6.0/torch-default+TORCH_FORCE_NO_WEIGHTS_ONLY_LOAD=1" torch-2.6.0 torch-default -e TORCH_FORCE_NO_WEIGHTS_ONLY_LOAD=1
for t in numpy-1.16.2 numpy-1.16.3; do
  for c in numpy-default numpy-allow-pickle-false numpy-allow-pickle-true numpy-benign-default; do
    record "$t/$c" "$t" "$c"
  done
done

# 4. The reader's test (check_loader.py) runs in run_check_loader.sh.
#    results/2026-11-26/check-loader.txt is the record of its first version,
#    which this step used to run.

# 5. A pickle scanner on the same files (scanning does not load them).
: > "$OUT/picklescan.txt"
for i in $(seq 1 "$RUNS"); do
  for f in canary.pt benign.pt canary.npy benign.npy; do
    for mode in default --globals --strict; do
      flag=(); [ "$mode" != default ] && flag=("$mode")
      set +e
      msg="$(docker run "${SAFE[@]}" -v "$LAB/files:/files:ro" "$(img picklescan-1.0.5)" picklescan "${flag[@]}" --path "/files/$f" 2>&1)"
      code=$?
      set -e
      printf '=== run=%s file=%s mode=%s exit=%s\n%s\n' "$i" "$f" "$mode" "$code" "$msg" >> "$OUT/picklescan.txt"
    done
  done
done

echo "done: $OUT"
