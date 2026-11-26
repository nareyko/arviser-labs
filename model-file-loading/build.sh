#!/usr/bin/env bash
# Build the five lab images. This is the only step that uses the network.
set -euo pipefail
LAB="$(cd "$(dirname "$0")" && pwd)"
cd "$LAB"
for t in torch-2.5.1 torch-2.6.0 torch-2.10.0 numpy-1.16.2 numpy-1.16.3 picklescan-1.0.5; do
  docker build -f "images/$t/Dockerfile" -t "arviser-lab-mfl:$t" .
done
