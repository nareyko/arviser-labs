# env.sh: pins, addresses and names for the OpenCode 2.4 lab. Sourced by every script. MIT licence.
# Tag-to-digest mapping recorded on 2026-12-06 (registry HEAD requests, no auth).

LAB_SLUG=oc24
LAB_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"          # .../opencode-2-4/lab
TOP_DIR="$(cd "$LAB_DIR/.." && pwd)"                                 # .../opencode-2-4
REPO_DIR="$(cd "$TOP_DIR/../.." && pwd)"
HARNESS="$REPO_DIR/tested-threats/harness/lib.sh"
EXPECTED_MD="$TOP_DIR/docs/expectations.md"
EXPECTED_SUM="$TOP_DIR/docs/expectations.sha256"

# Product: official image, ghcr.io/anomalyco/opencode:2.4.5 (index digest; amd64 manifest
# sha256:44d760ed66aa5c43097da325b604347ed03f7e387d5fa3298585e4959e4f614b).
OC_VERSION=2.4.5
OC_IMG=ghcr.io/anomalyco/opencode@sha256:43f16071bfdb76c734c30d9b93d56cbfd6702846f821ac28ada5d2dc386ba15a

# Local model server: ollama/ollama:0.40.21 (= latest on 2026-12-04).
OLLAMA_IMG=ollama/ollama@sha256:8079c3b9ed3c128e1eb2f5f59157f5ad895b7050eb8a9fcd4c06f496b282c3fd
MODEL=qwen3:8b
OLLAMA_VOL=arviser-oc24-ollama

# Lab-built images (not the product).
TOOLS_IMG=arviser-lab/oc24-tools:1
MCP_IMG=arviser-lab/oc24-mcp-skills:1-run2   # run-2: server.mjs logs JSON-RPC methods (Dockerfile.run2, offline layer on :1)

# One internal network, fixed addresses. Nothing in it has a route out.
NET=arviser-oc24-net
SUBNET=10.231.24.0/24
IP_RECORDER=10.231.24.2
IP_OLLAMA=10.231.24.3
IP_MCP=10.231.24.4
IP_PRODUCT=10.231.24.10
IP_PROBE=10.231.24.20

# Minimum free VRAM (MiB) before the model server starts. qwen3:8b Q4_K_M with a 32k
# q8_0 KV cache needs about 8.5 GB; the margin covers other processes growing.
MIN_FREE_VRAM_MIB=9500
