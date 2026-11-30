#!/usr/bin/env bash
# Static check before any run: read each image's config from Docker Hub
# (amd64 manifest) and print the LANGFLOW_* variables and the command.
# Usage: scripts/registry-env.sh langflowai/langflow 1.10.0 1.10.1 ...
set -euo pipefail
repo="$1"; shift
tok=$(curl -s "https://auth.docker.io/token?service=registry.docker.io&scope=repository:$repo:pull" | python3 -I -c 'import json,sys;print(json.load(sys.stdin)["token"])')
H=(-H "Authorization: Bearer $tok")
for tag in "$@"; do
  idx=$(curl -s "${H[@]}" -H 'Accept: application/vnd.oci.image.index.v1+json, application/vnd.docker.distribution.manifest.list.v2+json' "https://registry-1.docker.io/v2/$repo/manifests/$tag")
  dig=$(printf '%s' "$idx" | python3 -I -c 'import json,sys;d=json.load(sys.stdin);print([m["digest"] for m in d["manifests"] if m.get("platform",{}).get("architecture")=="amd64"][0])')
  cfg=$(curl -s "${H[@]}" -H 'Accept: application/vnd.oci.image.manifest.v1+json, application/vnd.docker.distribution.manifest.v2+json' "https://registry-1.docker.io/v2/$repo/manifests/$dig" | python3 -I -c 'import json,sys;print(json.load(sys.stdin)["config"]["digest"])')
  curl -sL "${H[@]}" "https://registry-1.docker.io/v2/$repo/blobs/$cfg" | python3 -I -c '
import json,sys
c=json.load(sys.stdin)["config"]
env=[e for e in c.get("Env",[]) if e.startswith("LANGFLOW_")]
print(sys.argv[1], sys.argv[2], "cmd="+" ".join(c.get("Cmd") or []), " ".join(env) or "(no LANGFLOW_ variables)")' "$repo:$tag" "$dig"
done
