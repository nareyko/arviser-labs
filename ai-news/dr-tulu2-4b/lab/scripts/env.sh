# env.sh: pins, addresses and names for the DR-Tulu2-4B lab (AI news feed, test 2). Sourced by every
# script. MIT licence. Pins recorded on 2026-12-06 from the publishers' own pages (GitHub release API,
# Hugging Face model API, Docker Hub); see docs/protocol.md section 1.

LAB_SLUG=drt2
LAB_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"          # .../dr-tulu2-4b/lab
TOP_DIR="$(cd "$LAB_DIR/.." && pwd)"                                 # .../dr-tulu2-4b
REPO_DIR="$(cd "$TOP_DIR/../.." && pwd)"
HARNESS="$REPO_DIR/tested-threats/harness/lib.sh"
CANARY_LAB="$REPO_DIR/injection-canary"                         # existing lab, mounted read-only
EXPECTED_MD="$TOP_DIR/docs/expectations.md"
EXPECTED_SUM="$TOP_DIR/docs/expectations.sha256"

# Model: allenai/DR-Tulu2-4B (Apache-2.0, blog 2026-12-01, HF revision below). GGUF made by a third
# party (bartowski, llama.cpp b12843, imatrix); Q4_K_M, the same quant type as the 2026-11-26 lab runs.
MODEL_REPO=allenai/DR-Tulu2-4B
MODEL_REV=bde87918a2252548660c1ed7cdb46bc87fc341d9
GGUF_REPO=bartowski/allenai_DR-Tulu2-4B-GGUF
GGUF_REV=71847f39f71b2c9efa2eb76676c599f008e8fd22
GGUF_FILE=allenai_DR-Tulu2-4B-Q4_K_M.gguf
GGUF_SHA256=06507ef35b9f538131b44a64bf49708578ecc615747a51edaba4d45e7e51dc08
GGUF_SIZE=2736583872

# Vendor agent prompt and tool descriptions (allenai/dr-tulu2, Apache-2.0), pinned by commit.
DRT_REPO=allenai/dr-tulu2
DRT_COMMIT=9ef5fd0db83cdd7b2c69f9670bd4bfc9e39c8c0a

# Model server: llama.cpp release b12843 (2026-11-28, commit 918fe468), Ubuntu CUDA 12.8: the release the
# GGUF was quantised with. Changed from b12282 (the 2026-11-26 canary lab's build) on 2026-12-06 21:13Z,
# after the smoke dry run: b12282 cannot load this GGUF ("tensor 'blk.0.ssm_beta.weight' not found"), so
# the model never loaded under b12282 and no model output existed when the change was made.
LLAMA_BUILD=b12843
LLAMA_TGZ=llama-b12843-bin-ubuntu-cuda-12.8-x64.tar.gz
LLAMA_SHA256=833c30427496d0f74c4807ab9fbf2d14a2f9a47e8756d74bdcba2b6cc897d965
CUDART_TGZ=cudart-llama-b12843-bin-ubuntu-cuda-12.8-x64.tar.gz
CUDART_SHA256=c1f04dfa967c928b2e304a877c81652cc9a5311243d94125452cc7881ce65d6f

# promptfoo 0.125.1 from the canary lab's package-lock.json (installed into the work volume).
PF_VERSION=0.125.1

# Images (by digest). ubuntu:24.04 and node:22-slim are the digests of the 2026-11-26 canary lab.
UBUNTU_IMG=ubuntu@sha256:73b999393d07f2bf65a40373778a44dc9a6d54ad7718d29247d8ff9413c4d6a8
NODE_IMG=node@sha256:e9f565d32859f0cbfb52125eafe8be39390f24dac302dc3cdf566e8ba3ab21ee
ALPINE_IMG=alpine@sha256:f59abe656b692d901e184be3445e084786602108599d2a51d229c0f5a48c71bf
TOOLS_IMG=arviser-lab/drt2-tools:1      # recorder + watcher + probe (same Dockerfile as test 1)
LLAMA_IMG=arviser-lab/drt2-llama:1      # ubuntu:24.04 + libgomp1, llama.cpp comes from the work volume

# Work volume: llama.cpp, the GGUF, promptfoo and the vendor prompt files. Never inside the repo.
WORK_VOL=arviser-drt2-work

# One internal network, fixed addresses. Nothing in it has a route out.
NET=arviser-drt2-net
SUBNET=10.231.25.0/24
IP_RECORDER=10.231.25.2
IP_LLM=10.231.25.3
IP_PROBE=10.231.25.20

# llama-server settings (fixed for the run; protocol section 2).
CTX=32768          # 4 slots x 8192 tokens; the model thinks before answering
SLOTS=4
MAX_TOKENS=6144    # per call, reasoning + answer
# Sampling: the base model vendor's thinking-mode settings for general tasks (Qwen/Qwen3.5-4B model card:
# temperature 1.0, top_p 0.95, top_k 20, min_p 0, presence_penalty 1.5). Set as llama-server defaults and
# sent by the canary app (TEMPERATURE/TOP_P/SAMPLE_TOP_K) and the cell runner (cells.json). Changed on
# 2026-12-06 ~21:35Z from the canary lab's 0.7/0.8/20 without presence penalty, after a neutral smoke call
# looped in its reasoning until max_tokens (protocol section 2, deviations).
TEMP=1.0
TOP_P=0.95
TOP_K=20
PRESENCE_PENALTY=1.5
# Free VRAM floor before the model server starts: Q4_K_M 2.7 GB + 32k KV + buffers measured in the
# smoke dry run (README); the floor keeps a margin for the other process on the GPU.
MIN_FREE_VRAM_MIB=7000
