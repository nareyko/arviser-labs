#!/usr/bin/env bash
# build.sh: pull the pinned product and model-server images, build the two lab images,
# pack the plugin fixtures. Downloads public artifacts only. Does not start the product.
set -euo pipefail
OUT="$(cd "$(dirname "$0")/../.." && pwd)/results/build"
export OUT
. "$(dirname "$0")/lib-oc.sh"
h_preflight 30 12
h_log "build start"
h_pull "$OC_IMG"
h_pull "$OLLAMA_IMG"
docker build -q --label "$LABEL" -t "$TOOLS_IMG" "$LAB_DIR/images/tools" >/dev/null
docker build -q --label "$LABEL" -t "${MCP_IMG%:*}:1" "$LAB_DIR/images/mcp-skills" >/dev/null
# run-2: offline layer that only replaces server.mjs (JSON-RPC method logging)
docker build -q --network none --label "$LABEL" -f "$LAB_DIR/images/mcp-skills/Dockerfile.run2" -t "$MCP_IMG" "$LAB_DIR/images/mcp-skills" >/dev/null
h_log "built $TOOLS_IMG $(docker image inspect "$TOOLS_IMG" --format '{{.Id}} {{.Size}}')"
h_log "built $MCP_IMG $(docker image inspect "$MCP_IMG" --format '{{.Id}} {{.Size}}')"
docker run --rm --network none --entrypoint apk "$TOOLS_IMG" info -v 2>/dev/null | sort > "$OUT/tools-apk-versions.txt"
docker run --rm --network none --entrypoint npm "$MCP_IMG" ls --all 2>/dev/null > "$OUT/mcp-npm-ls.txt" || true

# Plugin fixtures: npm-style tarballs (package/...), fixed mtime so the hash is stable.
python3 -I - "$LAB_DIR/fixtures/plugin" <<'PY'
import os, sys, tarfile, io, gzip
base = sys.argv[1]
for v in sorted(os.listdir(base)):
    pkg = os.path.join(base, v, "package")
    if not os.path.isdir(pkg): continue
    raw = io.BytesIO()
    with tarfile.open(fileobj=raw, mode="w") as t:
        for n in sorted(os.listdir(pkg)):
            ti = t.gettarinfo(os.path.join(pkg, n), arcname="package/" + n)
            ti.mtime, ti.uid, ti.gid, ti.uname, ti.gname, ti.mode = 0, 0, 0, "", "", 0o644
            with open(os.path.join(pkg, n), "rb") as f: t.addfile(ti, f)
    with open(os.path.join(base, v, "pkg.tgz"), "wb") as f:
        with gzip.GzipFile(fileobj=f, mode="wb", mtime=0) as g: g.write(raw.getvalue())
    print("packed", v)
PY
{
  echo "date_utc: $(date -u +%FT%TZ)"
  echo "docker: $(docker version --format '{{.Server.Version}}')"
  for i in "$OC_IMG" "$OLLAMA_IMG" "$TOOLS_IMG" "$MCP_IMG"; do
    echo "image: $i id=$(docker image inspect "$i" --format '{{.Id}}') size_bytes=$(docker image inspect "$i" --format '{{.Size}}')"
  done
  (cd "$LAB_DIR" && sha256sum fixtures/plugin/*/pkg.tgz)
} > "$OUT/images.txt"
h_disk_note
h_log "build done"
