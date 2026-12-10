#!/usr/bin/env bash
# build.sh: the PREPARE step, the only step with internet. NOT RUN: needs the owner's go-ahead (downloads
# about 12 to 16 GB; protocol section 6). MIT licence.
#
#  1. pulls the pinned base images (python slim is already on this host) and builds the two lab images;
#  2. in a throwaway container on Docker's default bridge: downloads Docling 2.157.0 with the extras
#     vlm, rapidocr, easyocr and every dependency (PyTorch with its CUDA libraries included) as wheels into
#     the work volume, checks the docling wheel against the PyPI sha256, installs them offline from that
#     folder into /work/venv, and records every wheel's sha256 and a hash-pinned lock file;
#  3. downloads the model artifacts with Docling's own `docling-tools models download` into /work/models and
#     REFUSES unless both Granite Docling V2 weight files match the sha256 read from the Hugging Face API;
#  4. records versions and hashes in results/build/.
# Public artifacts only (PyPI, Hugging Face, Debian and Alpine mirrors, Docker Hub). Requests carry no
# owner or project detail; pip and huggingface_hub send their own default User-Agent. Starts no conversion.
set -euo pipefail
OUT="$(cd "$(dirname "$0")/../.." && pwd)/results/build"
export OUT
. "$(dirname "$0")/lib-lab.sh"
NETRUN=(docker run --rm --label "$LABEL" --cap-drop ALL --security-opt no-new-privileges --user "$ME"
        --read-only --tmpfs /tmp:size=8g,exec -e HOME=/tmp -e PIP_DISABLE_PIP_VERSION_CHECK=1
        -e PIP_NO_INPUT=1 -e HF_HUB_DISABLE_TELEMETRY=1 -v "$WORK_VOL:/work")

# Chunk tokenizer (deviation 2026-12-08, see env.sh and README "Deviations"): only the tokenizer files of
# $CHUNK_TOK_REPO at the pinned revision, no weights; hashed into results/build/chunk-tokenizer.sha256.
fetch_chunk_tokenizer() {
  h_log "downloading chunk tokenizer $CHUNK_TOK_REPO@$CHUNK_TOK_REV: $CHUNK_TOK_FILES"
  "${NETRUN[@]}" -e REPO="$CHUNK_TOK_REPO" -e REV="$CHUNK_TOK_REV" -e FILES="$CHUNK_TOK_FILES" -e DEST="$CHUNK_TOK_DIR" \
    --entrypoint /work/venv/bin/python "$DOCLING_IMG" -I -c '
import os
from huggingface_hub import hf_hub_download
for f in os.environ["FILES"].split():
    p = hf_hub_download(os.environ["REPO"], f, revision=os.environ["REV"], local_dir=os.environ["DEST"])
    print("got", p)
' 2>&1 | tail -n 10 | tee -a "$OUT/run.log"
  docker run --rm --network none -v "$WORK_VOL:/work:ro" -e D="$CHUNK_TOK_DIR" "$ALPINE_IMG" sh -c \
    'cd "$D" && for f in '"$CHUNK_TOK_FILES"'; do sha256sum "$f"; done' > "$OUT/chunk-tokenizer.sha256"
  [ "$(wc -l < "$OUT/chunk-tokenizer.sha256")" -eq "$(echo $CHUNK_TOK_FILES | wc -w)" ] || { h_log "chunk tokenizer files missing; stop"; exit 3; }
  echo "$CHUNK_TOK_REPO revision $CHUNK_TOK_REV fetched $(date -u +%FT%TZ) into $CHUNK_TOK_DIR" > "$OUT/chunk-tokenizer.txt"
  h_log "chunk tokenizer: $(wc -l < "$OUT/chunk-tokenizer.sha256") files hashed"
}
if [ "${1:-}" = "--chunk-tokenizer-only" ]; then
  h_preflight 20 1
  lab_need_image "$DOCLING_IMG"; lab_need_work
  fetch_chunk_tokenizer; h_hashes; exit 0
fi

h_preflight 40 25
h_log "build start"
h_pull "$PY_IMG"
h_pull "$ALPINE_IMG"
docker build -q --label "$LABEL" -t "$TOOLS_IMG" "$LAB_DIR/images/tools" >/dev/null
docker build -q --label "$LABEL" -t "$DOCLING_IMG" "$LAB_DIR/images/docling" >/dev/null
h_log "built $TOOLS_IMG $(docker image inspect "$TOOLS_IMG" --format '{{.Id}} {{.Size}}')"
h_log "built $DOCLING_IMG $(docker image inspect "$DOCLING_IMG" --format '{{.Id}} {{.Size}}')"

docker volume inspect "$WORK_VOL" >/dev/null 2>&1 || docker volume create --label "$LABEL" "$WORK_VOL" >/dev/null
docker run --rm --label "$LABEL" --network none -v "$WORK_VOL:/work" "$ALPINE_IMG" \
  sh -c "mkdir -p /work/wheels /work/models && chown -R $ME /work" >/dev/null

# Throwaway container with internet (default bridge), host user, read-only root, nothing of the owner's mounted
# (NETRUN is defined at the top).

h_log "downloading wheels (docling[$DOCLING_EXTRAS]==$DOCLING_VERSION and dependencies)"
"${NETRUN[@]}" --entrypoint sh "$DOCLING_IMG" -c "
  set -e
  python -m pip download --dest /work/wheels --only-binary=:all: 'docling[$DOCLING_EXTRAS]==$DOCLING_VERSION'
  got=\$(sha256sum /work/wheels/docling-$DOCLING_VERSION-py3-none-any.whl | cut -d' ' -f1)
  [ \"\$got\" = '$DOCLING_WHEEL_SHA256' ] || { echo \"HASH MISMATCH docling wheel \$got\"; exit 3; }
  [ -x /work/venv/bin/python ] || python -m venv /work/venv
  /work/venv/bin/python -m pip install --no-index --find-links /work/wheels 'docling[$DOCLING_EXTRAS]==$DOCLING_VERSION'
  /work/venv/bin/python -m pip freeze --all > /work/pip-freeze.txt
" 2>&1 | tail -n 40 | tee -a "$OUT/run.log"

# Hash list of every wheel and a lock file with hashes (a later rebuild can use pip install --require-hashes).
docker run --rm --network none -v "$WORK_VOL:/work:ro" --entrypoint python3 "$DOCLING_IMG" -I -c '
import hashlib, os, re
rows = []
for f in sorted(os.listdir("/work/wheels")):
    h = hashlib.sha256(open("/work/wheels/" + f, "rb").read()).hexdigest()
    print(h, f)
' > "$OUT/wheels.sha256"
docker run --rm --network none -v "$WORK_VOL:/work:ro" "$ALPINE_IMG" cat /work/pip-freeze.txt > "$OUT/pip-freeze.txt"
python3 -I - "$OUT/wheels.sha256" > "$OUT/requirements.lock" <<'PY'
import re, sys
for line in open(sys.argv[1]):
    h, f = line.split()
    m = re.match(r"([A-Za-z0-9_.]+?)-([0-9][^-]*)-", f)
    if m:
        print(f"{m.group(1).replace('_', '-').lower()}=={m.group(2)} --hash=sha256:{h}")
PY
h_log "wheels: $(wc -l < "$OUT/wheels.sha256") files; $(grep -iE '^(docling|docling-slim|docling-parse|docling-core|torch|transformers|rapidocr|easyocr|pypdfium2)==' "$OUT/pip-freeze.txt" | tr '\n' ' ')"

# Model artifacts through Docling's own downloader (the path a user takes), then hash checks.
h_log "downloading models: $DOCLING_MODELS"
"${NETRUN[@]}" --entrypoint /work/venv/bin/docling-tools "$DOCLING_IMG" \
  models download $DOCLING_MODELS -o /work/models 2>&1 | tail -n 30 | tee -a "$OUT/run.log"
docker run --rm --network none -v "$WORK_VOL:/work:ro" "$ALPINE_IMG" sh -c \
  'cd /work/models && find . -type f -print0 | sort -z | xargs -0 sha256sum' > "$OUT/models.sha256"
docker run --rm --network none -v "$WORK_VOL:/work:ro" "$ALPINE_IMG" sh -c 'du -sh /work/models/* /work/venv /work/wheels' > "$OUT/sizes.txt"
for pair in "granite-docling-v2-2b:$VLM_2B_SAFETENSORS_SHA256" "granite-docling-v2-500m:$VLM_500M_SAFETENSORS_SHA256"; do
  name="${pair%%:*}"; want="${pair#*:}"
  got="$(grep -E "${name}[^/]*/.*model\.safetensors$" "$OUT/models.sha256" | awk '{print $1}' | head -1)"
  if [ "$got" != "$want" ]; then
    h_log "MODEL HASH MISMATCH for $name: got '${got:-none}', want $want (the Hugging Face repo may have moved); stop"
    exit 3
  fi
  h_log "model $name sha256 ok"
done
fetch_chunk_tokenizer

# Build facts (offline): versions Docling reports, the VLM presets it knows, apt versions.
docker run --rm --network none -v "$WORK_VOL:/work:ro" --read-only --tmpfs /tmp -e HOME=/tmp \
  --entrypoint sh "$DOCLING_IMG" -c 'docling --version; echo "--- docling models --vlm"; docling models --vlm 2>&1 | head -n 80; echo "--- torch"; python -c "import torch; print(torch.__version__, torch.version.cuda)"' \
  > "$OUT/docling-version.txt" 2>&1 || h_log "could not record docling version (see docling-version.txt)"
docker run --rm --network none --entrypoint dpkg-query "$DOCLING_IMG" -W poppler-utils libgl1 libglib2.0-0 > "$OUT/docling-image-apt.txt" 2>&1
docker run --rm --network none --entrypoint apk "$TOOLS_IMG" info -v 2>/dev/null | sort > "$OUT/tools-apk-versions.txt"
{
  echo "date_utc: $(date -u +%FT%TZ)"
  echo "docker: $(docker version --format '{{.Server.Version}}')"
  for i in "$PY_IMG" "$ALPINE_IMG" "$TOOLS_IMG" "$DOCLING_IMG"; do
    echo "image: $i id=$(docker image inspect "$i" --format '{{.Id}}') size_bytes=$(docker image inspect "$i" --format '{{.Size}}')"
  done
  echo "work volume: $WORK_VOL"
} > "$OUT/images.txt"
h_disk_note
h_log "build done"
h_hashes
