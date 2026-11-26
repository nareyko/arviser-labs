#!/usr/bin/env bash
# Remove only what this lab created: its five images and its test files.
# It does not prune anything else. Build cache from these builds stays until
# you remove it yourself (docker buildx du shows it).
set -euo pipefail
LAB="$(cd "$(dirname "$0")" && pwd)"
for t in torch-2.5.1 torch-2.6.0 torch-2.10.0 numpy-1.16.2 numpy-1.16.3 picklescan-1.0.5; do
  docker image rm "arviser-lab-mfl:$t" 2>/dev/null || true
done
rm -rf "$LAB/files"
