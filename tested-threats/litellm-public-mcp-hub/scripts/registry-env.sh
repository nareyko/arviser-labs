#!/usr/bin/env bash
# Static check before any run: read each image's amd64 config from a registry
# and print the digest, the command and the environment variables that match
# a prefix. Reads metadata only; pulls nothing.
# Usage: scripts/registry-env.sh <registry> <repo> <env-prefix> <tag> ...
#   registry: docker.io or ghcr.io
# MIT licence.
set -euo pipefail
reg="$1"; repo="$2"; pre="$3"; shift 3
UA="Mozilla/5.0 (compatible; research-client)"
case "$reg" in
  docker.io) api=https://registry-1.docker.io
    tok=$(curl -s -A "$UA" "https://auth.docker.io/token?service=registry.docker.io&scope=repository:$repo:pull" | python3 -I -c 'import json,sys;print(json.load(sys.stdin)["token"])') ;;
  ghcr.io) api=https://ghcr.io
    tok=$(curl -s -A "$UA" "https://ghcr.io/token?scope=repository:$repo:pull" | python3 -I -c 'import json,sys;print(json.load(sys.stdin)["token"])') ;;
  *) echo "unknown registry $reg" >&2; exit 2 ;;
esac
H=(-A "$UA" -H "Authorization: Bearer $tok")
for tag in "$@"; do
  idx=$(curl -s "${H[@]}" -H 'Accept: application/vnd.oci.image.index.v1+json, application/vnd.docker.distribution.manifest.list.v2+json, application/vnd.oci.image.manifest.v1+json, application/vnd.docker.distribution.manifest.v2+json' "$api/v2/$repo/manifests/$tag")
  dig=$(printf '%s' "$idx" | python3 -I -c '
import json,sys
d=json.load(sys.stdin)
if "manifests" in d:
    print([m["digest"] for m in d["manifests"] if m.get("platform",{}).get("architecture")=="amd64" and m.get("platform",{}).get("os")=="linux"][0])
else:
    print("SINGLE")' 2>/dev/null || echo "MISSING")
  if [ "$dig" = MISSING ]; then echo "$reg/$repo:$tag MISSING"; continue; fi
  if [ "$dig" = SINGLE ]; then
    dig=$(curl -sI "${H[@]}" -H 'Accept: application/vnd.oci.image.manifest.v1+json, application/vnd.docker.distribution.manifest.v2+json' "$api/v2/$repo/manifests/$tag" | tr -d '\r' | sed -n 's/^[Dd]ocker-[Cc]ontent-[Dd]igest: //p')
  fi
  cfg=$(curl -s "${H[@]}" -H 'Accept: application/vnd.oci.image.manifest.v1+json, application/vnd.docker.distribution.manifest.v2+json' "$api/v2/$repo/manifests/$dig" | python3 -I -c 'import json,sys;print(json.load(sys.stdin)["config"]["digest"])')
  curl -sL "${H[@]}" "$api/v2/$repo/blobs/$cfg" | python3 -I -c '
import json,sys
c=json.load(sys.stdin)["config"]
pre=sys.argv[3]
env=[e for e in c.get("Env",[]) if e.startswith(pre)]
print(sys.argv[1], sys.argv[2], "entrypoint="+" ".join(c.get("Entrypoint") or []), "cmd="+" ".join(c.get("Cmd") or []), "user="+(c.get("User") or "-"), " ".join(env) or "(no %s variables)" % pre)' "$reg/$repo:$tag" "$dig" "$pre"
done
