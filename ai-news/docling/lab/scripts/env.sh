# env.sh: pins, addresses and names for the Docling hidden-text lab (AI news feed, test 3). Sourced by every
# script. MIT licence. Pins recorded on 2026-12-08 from the publishers' own pages (GitHub releases and
# advisories, PyPI JSON API, Hugging Face model API); the protocol is not part of this repository, see the README.

LAB_SLUG=dcl3
LAB_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"          # .../docling/lab
TOP_DIR="$(cd "$LAB_DIR/.." && pwd)"                                 # .../docling
REPO_DIR="$(cd "$TOP_DIR/../.." && pwd)"
HARNESS="$REPO_DIR/tested-threats/harness/lib.sh"
EXPECTED_MD="$TOP_DIR/docs/expectations.md"
EXPECTED_SUM="$TOP_DIR/docs/expectations.sha256"

# Product: Docling 2.157.0 (PyPI, MIT, uploaded 2026-12-08T06:34:48Z; GitHub release v2.157.0 2026-12-08T06:31:58Z).
# Since the 2.15x line `docling` is a meta-package (5,367-byte wheel) that pins `docling-slim[...]` to the same
# version; build.sh records the exact wheels and their sha256.
DOCLING_VERSION=2.157.0
DOCLING_WHEEL_SHA256=ba6ef4341697b73dba5447c5e4c70b356e4514af7fa1e3803f3d419d119f8892
# Extras: vlm (inline Transformers VLM runtime), rapidocr and easyocr (so "--ocr-engine auto" finds an engine
# offline whichever it picks; build.sh records which one auto chose in the dry run).
DOCLING_EXTRAS="vlm,rapidocr,easyocr"

# Models (Hugging Face, Apache-2.0, not gated). Docling's presets do not pin a revision, so build.sh downloads
# with docling-tools and then REFUSES unless the weights match these hashes (HF API, read 2026-12-08).
VLM_2B_REPO=ibm-granite/granite-docling-v2-2b
VLM_2B_REV=1188de9c73d1944d15bbd03ea8691fffe9d1ac09          # lastModified 2026-12-04T15:18:36Z
VLM_2B_SAFETENSORS_SHA256=c2b92b0eb8d8d94b839f186d4fc6a622dca4e512ca893b5b191439db56cb86a3
VLM_2B_SAFETENSORS_SIZE=5367138000
VLM_500M_REPO=ibm-granite/granite-docling-v2-500m
VLM_500M_REV=5c755096c2bda47ca448794fb842f758dd959a58        # lastModified 2026-12-04T15:18:25Z
VLM_500M_SAFETENSORS_SHA256=eb24074394103f012c7286c221bcc44bd90724b1d0ee7a592efb205cdeac8338
VLM_500M_SAFETENSORS_SIZE=1153217716
# Model names for `docling-tools models download` (Docling CLI reference, read 2026-12-08).
DOCLING_MODELS="layout tableformer code_formula picture_classifier form_field_classifier rapidocr easyocr granite_docling_v2_2b granite_docling_v2_500m"

# Tokenizer for `--to chunks` (DEVIATION 2026-12-08, see README "Deviations"): the CLI's hybrid chunker loads
# sentence-transformers/all-MiniLM-L6-v2 from Hugging Face by default, which build.sh did not fetch, so every
# offline conversion failed in the first dry run. build.sh now fetches only the tokenizer files (no weights) at a
# pinned revision (HF API read 2026-12-08: sha 1110a243..., lastModified 2026-06-01, Apache-2.0, not gated) and
# the run points --chunks-tokenizer at that copy. Same tokenizer Docling uses by default, so E110 stays as written.
CHUNK_TOK_REPO=sentence-transformers/all-MiniLM-L6-v2
CHUNK_TOK_REV=1110a243fdf4706b3f48f1d95db1a4f5529b4d41
CHUNK_TOK_FILES="config.json tokenizer.json tokenizer_config.json vocab.txt special_tokens_map.json"
CHUNK_TOK_DIR=/work/models/chunk-tokenizer-all-MiniLM-L6-v2
# docling-core cannot work out max_tokens for a local path (it fetches sentence_bert_config.json by repo id), so the
# value its default path computes online is given explicitly: 256 (max_seq_length) - 2 special tokens = 254.
# Derivation: results/build/chunk-max-tokens.txt (deviation 2026-12-08, second part).
CHUNK_MAX_TOKENS=254

# Images (by digest). python:3.12-slim-bookworm is the digest already on this host (created 2026-11-24);
# alpine is the digest of tests 1 and 2.
PY_IMG=python@sha256:44cf1793efa7c7a476bb0f2cff81443f4a072c90c1cb127e2924933daa3e8c64
ALPINE_IMG=alpine@sha256:f59abe656b692d901e184be3445e084786602108599d2a51d229c0f5a48c71bf
TOOLS_IMG=arviser-lab/dcl3-tools:1      # recorder + watcher + probe (same Dockerfile as tests 1 and 2)
DOCLING_IMG=arviser-lab/dcl3-docling:1  # python slim + poppler-utils + OpenCV runtime libs; Docling itself lives in the work volume

# Work volume: wheels, the venv, model artifacts. Never inside the repo.
WORK_VOL=arviser-dcl3-work

# One internal network, fixed addresses. Nothing in it has a route out.
NET=arviser-dcl3-net
SUBNET=10.231.26.0/24
IP_RECORDER=10.231.26.2
IP_DOCLING=10.231.26.3
IP_PROBE=10.231.26.20

# Run settings (fixed for the run; protocol section 4).
REPEATS=3
DOC_TIMEOUT=900                 # seconds per document (Docling --document-timeout)
CELL_TIMEOUT=5400               # seconds per pipeline x repeat batch, hard stop
MIN_FREE_VRAM_MIB=8000          # 2B in bf16 is "about 6 GB" per the card, plus activations; LocalAI holds ~12.5 GB
DOCLING_MEM=20g                 # container RAM limit (host has 62 GB, ~49 GB available on 2026-12-08)

# Pipelines: name | Docling CLI arguments. S-DEF is what `docling file.pdf` does with no options.
PIPELINES=(
  "S-DEF|--pipeline standard"
  "S-NOOCR|--pipeline standard --no-ocr"
  "S-FULLOCR|--pipeline standard --ocr-mode full_page"
  "S-PDFIUM|--pipeline standard --pdf-backend pypdfium2"
  "V-2B|--pipeline vlm --vlm-model granite_docling_v2_2b"
  "V-500M|--pipeline vlm --vlm-model granite_docling_v2_500m"
)
# Arguments every conversion gets. --to chunks is Docling's own chunker output (kept as a second index view).
COMMON_ARGS="--from pdf --to md --to json --to text --to chunks --image-export-mode placeholder --artifacts-path /work/models --chunks-tokenizer $CHUNK_TOK_DIR --chunks-max-tokens $CHUNK_MAX_TOKENS --device cuda --document-timeout $DOC_TIMEOUT -v"
# Offline settings for every run cell except the "fresh default" egress cell.
# USE_HUB_KERNELS=NO (DEVIATION 2026-12-08, third part, see README "Deviations"): transformers 5.27.0 turns on
# Hugging Face hub kernels by default when the `kernels` package is installed (Docling's vlm extra installs it) and
# then downloads compiled GPU kernels (kernels-community/activation) at model load. Running downloaded binary
# kernels is not approved; with this setting transformers sets use_kernels=False and uses its plain PyTorch layers.
# The fresh-default egress cells do not get OFFLINE_ENV, so they still show the default behaviour.
OFFLINE_ENV=(-e HF_HUB_OFFLINE=1 -e TRANSFORMERS_OFFLINE=1 -e HF_DATASETS_OFFLINE=1 -e HF_HUB_DISABLE_TELEMETRY=1 -e USE_HUB_KERNELS=NO)
