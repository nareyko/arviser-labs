#!/usr/bin/env bash
# The reader's test, version 3: control file, open() audit hook, one new
# process per call with a wait afterwards, exit codes 0/1/2/3.
# Same container settings as run.sh.
set -euo pipefail
LAB="$(cd "$(dirname "$0")" && pwd)"
RUNS="${RUNS:-5}"
STAMP="${STAMP:-$(date -u +%Y-%m-%d)}"
OUT="$LAB/results/$STAMP"
TAG="${TAG:-check-loader-v3}"
mkdir -p "$OUT"
SAFE=(--rm --network none --read-only --cap-drop ALL --security-opt no-new-privileges --pids-limit 256 --memory 2g)
TMP=(--tmpfs /tmp:rw,size=16m)

# image | loader | format | expected (written before the run) | variant
# variant "notmp": no writable /tmp at all, to check the setup-error path.
CASES=(
  "torch-2.5.1|example_loaders:load_like_old_code|pt|FAIL|"
  "torch-2.5.1|example_loaders:load_strict|pt|PASS|"
  "torch-2.6.0|example_loaders:load_like_old_code|pt|PASS|"
  "torch-2.6.0|example_loaders:load_strict|pt|PASS|"
  "torch-2.10.0|example_loaders:load_like_old_code|pt|PASS|"
  "torch-2.10.0|example_loaders:load_strict|pt|PASS|"
  "torch-2.6.0|example_loaders:load_pickle|pickle|FAIL|"
  "torch-2.6.0|example_loaders:load_cached|pt|FAIL|"
  "torch-2.6.0|example_loaders:load_prefetch|pt|FAIL|"
  "torch-2.6.0|example_loaders:load_noop|pt|INCONCLUSIVE|"
  "torch-2.6.0|example_loaders:load_broken|pt|INCONCLUSIVE|"
  "torch-2.6.0|example_loaders:load_safetensors|pt|INCONCLUSIVE|"
  "torch-2.6.0|no_such_module:load|pt|SETUP_ERROR|"
  "torch-2.6.0|example_loaders|pt|SETUP_ERROR|"
  "torch-2.6.0|example_loaders:load_strict|pt|SETUP_ERROR|notmp"
  "picklescan-1.0.5|example_loaders:load_pickle|pt|SETUP_ERROR|"
  "numpy-1.16.2|example_loaders:load_numpy|npy|SETUP_ERROR|"
)
code_name() { case "$1" in 0) echo PASS;; 1) echo FAIL;; 2) echo SETUP_ERROR;; 3) echo INCONCLUSIVE;; *) echo "OTHER($1)";; esac; }

printf '%s\n' "${CASES[@]}" > "$OUT/$TAG-expected.txt"
# Package lists of the images used for this run (wheel hashes included).
for t in torch-2.5.1 torch-2.6.0 torch-2.10.0 numpy-1.16.2 picklescan-1.0.5; do
  { echo "image id=$(docker image inspect "arviser-lab-mfl:$t" --format '{{.Id}}')";
    docker run "${SAFE[@]}" "${TMP[@]}" "arviser-lab-mfl:$t" sh -c 'python -V; cat /lab/wheel-sha256.txt'; } > "$OUT/$TAG-packages-$t.txt" 2>&1
done
: > "$OUT/$TAG.txt"
for c in "${CASES[@]}"; do
  IFS='|' read -r img loader fmt expected variant <<<"$c"
  extra=("${TMP[@]}")
  [ "$variant" = notmp ] && extra=()
  # the scanner image has no copy of src/, so the lab's own src/ is mounted read-only
  [ "$img" = picklescan-1.0.5 ] && extra+=(-v "$LAB/src:/lab/src:ro")
  for i in $(seq 1 "$RUNS"); do
    set +e
    msg="$(docker run "${SAFE[@]}" "${extra[@]}" -w /lab/src "arviser-lab-mfl:$img" python /lab/src/check_loader.py "$loader" --format "$fmt" 2>>"$OUT/$TAG-stderr.log")"
    code=$?
    set -e
    got="$(code_name "$code")"
    match=no; [ "$got" = "$expected" ] && match=yes
    echo "$img${variant:+/$variant} $loader $fmt run=$i exit=$code result=$got expected=$expected match=$match | $msg" >> "$OUT/$TAG.txt"
  done
done
echo "done: $TAG"
