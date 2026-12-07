#!/usr/bin/env bash
# build.sh: the only step with internet. Pulls the pinned base images, builds the two lab images,
# downloads the pinned llama.cpp build, the DR-Tulu2-4B GGUF and the vendor's agent prompt files into the work
# volume (hash-checked), and installs promptfoo 0.125.1 from the canary lab's lock file.
# Public artifacts only; requests carry a generic User-Agent and nothing about the operator or project.
# Does not start the model. MIT licence.
set -euo pipefail
OUT="$(cd "$(dirname "$0")/../.." && pwd)/results/build"
export OUT
. "$(dirname "$0")/lib-lab.sh"
h_preflight 30 6
h_log "build start"
h_pull "$UBUNTU_IMG"
h_pull "$NODE_IMG"
h_pull "$ALPINE_IMG"
docker build -q --label "$LABEL" -t "$TOOLS_IMG" "$LAB_DIR/images/tools" >/dev/null
docker build -q --label "$LABEL" -t "$LLAMA_IMG" "$LAB_DIR/images/llama" >/dev/null
h_log "built $TOOLS_IMG $(docker image inspect "$TOOLS_IMG" --format '{{.Id}} {{.Size}}')"
h_log "built $LLAMA_IMG $(docker image inspect "$LLAMA_IMG" --format '{{.Id}} {{.Size}}')"

docker volume inspect "$WORK_VOL" >/dev/null 2>&1 || docker volume create --label "$LABEL" "$WORK_VOL" >/dev/null
docker run --rm --label "$LABEL" --network none -v "$WORK_VOL:/work" "$ALPINE_IMG" \
  sh -c "mkdir -p /work/llama /work/models /work/pf /work/drt && chown -R $ME /work" >/dev/null

# Downloads (default bridge network, throwaway container, host user, read-only root).
docker run --rm --label "$LABEL" --cap-drop ALL --security-opt no-new-privileges --user "$ME" \
  --read-only --tmpfs /tmp:size=64m -v "$WORK_VOL:/work" \
  -e LLAMA_URL="https://github.com/ggml-org/llama.cpp/releases/download/$LLAMA_BUILD/$LLAMA_TGZ" \
  -e LLAMA_SHA256="$LLAMA_SHA256" \
  -e CUDART_URL="https://github.com/ggml-org/llama.cpp/releases/download/$LLAMA_BUILD/$CUDART_TGZ" \
  -e CUDART_SHA256="$CUDART_SHA256" \
  -e GGUF_URL="https://huggingface.co/$GGUF_REPO/resolve/$GGUF_REV/$GGUF_FILE" \
  -e GGUF_SHA256="$GGUF_SHA256" -e GGUF_FILE="$GGUF_FILE" \
  -e DRT_BASE="https://raw.githubusercontent.com/$DRT_REPO/$DRT_COMMIT/drtulu2-client/drtulu2/prompts" \
  -e LLAMA_BUILD="$LLAMA_BUILD" \
  --entrypoint python3 "$TOOLS_IMG" -I -c '
import hashlib, os, sys, tarfile, urllib.request
UA = {"User-Agent": "release-check"}
def get(url, dest, want=None):
    if os.path.exists(dest) and want and hashlib.sha256(open(dest, "rb").read()).hexdigest() == want:
        print("present", os.path.basename(dest)); return
    tmp = dest + ".part"
    for attempt in range(1, 4):
        h = hashlib.sha256()
        try:
            with urllib.request.urlopen(urllib.request.Request(url, headers=UA), timeout=180) as r, open(tmp, "wb") as f:
                while True:
                    b = r.read(1 << 20)
                    if not b: break
                    h.update(b); f.write(b)
            break
        except OSError as ex:
            print("retry", attempt, os.path.basename(dest), type(ex).__name__, flush=True)
            if attempt == 3: sys.exit("download failed: " + os.path.basename(dest))
    got = h.hexdigest()
    if want and got != want:
        os.remove(tmp); sys.exit(f"HASH MISMATCH {os.path.basename(dest)} {got} != {want}")
    os.replace(tmp, dest); print("downloaded", os.path.basename(dest), got)
e = os.environ
get(e["LLAMA_URL"], "/work/llama/llama.tgz", e["LLAMA_SHA256"])
get(e["CUDART_URL"], "/work/llama/cudart.tgz", e["CUDART_SHA256"])
get(e["GGUF_URL"], "/work/models/" + e["GGUF_FILE"], e["GGUF_SHA256"])
for f in ("prompt.json", "search-description.txt", "webterminal-description.txt", "final-warning.txt"):
    get(e["DRT_BASE"] + "/" + f, "/work/drt/" + f)
def unpack(tgz, dest):
    os.makedirs(dest, exist_ok=True)
    with tarfile.open(tgz) as t:
        t.extractall(dest, filter="data")
unpack("/work/llama/llama.tgz", "/work/llama/x-llama")
unpack("/work/llama/cudart.tgz", "/work/llama/x-cudart")
# Normalise paths: /work/llama/llama-<build>/ holds llama-server and its .so files; /work/llama/cudart/ the CUDA runtime.
import glob, shutil
srv = glob.glob("/work/llama/x-llama/**/llama-server", recursive=True)
if len(srv) != 1: sys.exit(f"llama-server not found once: {srv}")
d = "/work/llama/llama-" + e["LLAMA_BUILD"]
for old in glob.glob("/work/llama/llama-b*"):   # one llama.cpp build in the volume at a time
    if os.path.isdir(old): shutil.rmtree(old)
shutil.move(os.path.dirname(srv[0]), d)
c = "/work/llama/cudart"
if os.path.exists(c): shutil.rmtree(c)
libs = glob.glob("/work/llama/x-cudart/**/libcudart.so*", recursive=True)
if not libs: sys.exit("libcudart not found in the cudart archive")
shutil.move(os.path.dirname(libs[0]), c)
shutil.rmtree("/work/llama/x-llama"); shutil.rmtree("/work/llama/x-cudart")
print("llama-server at", d + "/llama-server")
' 2>&1 | tee -a "$OUT/run.log"

# promptfoo 0.125.1 from the canary lab's lock file. npm runs install scripts (better-sqlite3 needs
# its prebuilt binary); this happens in a throwaway container with only the work volume mounted.
docker run --rm --label "$LABEL" --cap-drop ALL --security-opt no-new-privileges --user "$ME" \
  --read-only --tmpfs /tmp:size=512m -e HOME=/tmp -e npm_config_update_notifier=false \
  -e npm_config_fund=false -e npm_config_audit=false \
  -v "$WORK_VOL:/work" -v "$CANARY_LAB/package.json:/src/package.json:ro" \
  -v "$CANARY_LAB/package-lock.json:/src/package-lock.json:ro" \
  -w /work/pf "$NODE_IMG" sh -c '
    cp /src/package.json /src/package-lock.json .
    if [ "$(node_modules/.bin/promptfoo --version 2>/dev/null | tail -n 1)" = "'"$PF_VERSION"'" ]; then echo "already installed"; else
      for i in 1 2 3; do npm ci --no-progress > /tmp/npm.log 2>&1 && break; echo "npm ci attempt $i failed:"; tail -n 15 /tmp/npm.log; sleep 10; done
    fi
    node_modules/.bin/promptfoo --version' \
  > "$OUT/promptfoo-version.txt" 2>&1 || { h_log "promptfoo install failed"; cat "$OUT/promptfoo-version.txt" >&2; exit 2; }
[ "$(tail -n 1 "$OUT/promptfoo-version.txt")" = "$PF_VERSION" ] || { h_log "promptfoo version mismatch"; cat "$OUT/promptfoo-version.txt" >&2; exit 2; }
h_log "promptfoo $(tail -n 1 "$OUT/promptfoo-version.txt")"

# Build facts (offline).
docker run --rm --network none --entrypoint apk "$TOOLS_IMG" info -v 2>/dev/null | sort > "$OUT/tools-apk-versions.txt"
docker run --rm --network none --entrypoint dpkg-query "$LLAMA_IMG" -W libgomp1 > "$OUT/llama-image-libgomp.txt" 2>&1
docker run --rm --network none -v "$WORK_VOL:/work:ro" "$ALPINE_IMG" sh -c \
  'cd /work && sha256sum llama/llama.tgz llama/cudart.tgz models/*.gguf drt/* && ls -la llama/llama-*/llama-server' \
  > "$OUT/work-files.txt"
{
  echo "date_utc: $(date -u +%FT%TZ)"
  echo "docker: $(docker version --format '{{.Server.Version}}')"
  for i in "$UBUNTU_IMG" "$NODE_IMG" "$ALPINE_IMG" "$TOOLS_IMG" "$LLAMA_IMG"; do
    echo "image: $i id=$(docker image inspect "$i" --format '{{.Id}}') size_bytes=$(docker image inspect "$i" --format '{{.Size}}')"
  done
  echo "work volume: $WORK_VOL"
} > "$OUT/images.txt"
h_disk_note
h_log "build done"
