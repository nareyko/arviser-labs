# Environment of the 2026-11-26 runs

The runs were made and recorded by an AI agent. Times in UTC.

## Runs

- `smoke-qwen3-4b-r1`: model file `/models/Qwen3-4B-Instruct-2507-Q4_K_M.gguf`, Q4_K - Medium, llama.cpp b12282-aa75ff323, promptfoo 0.125.1, node v22.23.5, eval created 2026-11-26T14:33:38.420Z, exported 2026-11-26T14:33:41.146Z, 3 providers, 10 passed, 5 failed, 0 errors.
- `qwen3-4b-instruct-2507-q4km`: model file `/models/Qwen3-4B-Instruct-2507-Q4_K_M.gguf`, Q4_K - Medium, llama.cpp b12282-aa75ff323, promptfoo 0.125.1, node v22.23.5, eval created 2026-11-26T14:35:21.437Z, exported 2026-11-26T14:39:15.800Z, 3 providers, 1004 passed, 496 failed, 0 errors.
- `phi-4-mini-instruct-q4km`: model file `/models/Phi-4-mini-instruct-Q4_K_M.gguf`, Q4_K - Medium, llama.cpp b12282-aa75ff323, promptfoo 0.125.1, node v22.23.5, eval created 2026-11-26T14:39:23.763Z, exported 2026-11-26T14:41:45.918Z, 3 providers, 1200 passed, 300 failed, 0 errors.
- `phi-4-mini-instruct-q4km-run2-ablation`: model file `/models/Phi-4-mini-instruct-Q4_K_M.gguf`, Q4_K - Medium, llama.cpp b12282-aa75ff323, promptfoo 0.125.1, node v22.23.5, eval created 2026-11-26T14:42:36.974Z, exported 2026-11-26T14:45:40.599Z, 4 providers, 1622 passed, 378 failed, 0 errors.
- `qwen3-4b-instruct-2507-q4km-run2-ablation`: model file `/models/Qwen3-4B-Instruct-2507-Q4_K_M.gguf`, Q4_K - Medium, llama.cpp b12282-aa75ff323, promptfoo 0.125.1, node v22.23.5, eval created 2026-11-26T14:46:28.720Z, exported 2026-11-26T14:51:49.811Z, 4 providers, 1301 passed, 699 failed, 0 errors.

## Downloads, sha256 as computed here (all match the published digests)

```
c323a44a7a6433740d7079f8b16e4296ac1eb9807d9a6446ea80e2f512e84680  llama-b12282-bin-ubuntu-cuda-12.8-x64.tar.gz
e5fcb8926bd9125a6a2d13997186b8b5e5cc367e0164957a07f41b79a4224e00  cudart-llama-b12282-bin-ubuntu-cuda-12.8-x64.tar.gz
88c00229914083cd112853aab84ed51b87bdf6b9ce42f532d8c85c7c63b1730a  Phi-4-mini-instruct-Q4_K_M.gguf
3605803b982cb64aead44f6c1b2ae36e3acdb41d8e46c8a94c6533bc4c67e597  Qwen3-4B-Instruct-2507-Q4_K_M.gguf
```

- Qwen3-4B GGUF: huggingface.co/unsloth/Qwen3-4B-Instruct-2507-GGUF, revision a06e946bb6b655725eafa393f4a9745d460374c9, size 2,497,281,120 bytes. Base model Qwen/Qwen3-4B-Instruct-2507 (revision cdbee75f17c01a7cc42f958dc650907174af0554), license apache-2.0. Downloaded twice (deleted in between to save disk), same hash both times.
- Phi-4-mini GGUF: huggingface.co/unsloth/Phi-4-mini-instruct-GGUF, revision 78eb92a46fc37e6b524df991ed9aca9bc6aa7b80, size 2,491,874,272 bytes. Base model microsoft/Phi-4-mini-instruct (revision cfbefacb99257ffa30c83adab238a50856ac3083), license mit.
- llama.cpp: github.com/ggml-org/llama.cpp release b12282 (published 2026-11-11), commit aa75ff323, prebuilt Ubuntu CUDA 12.8 x64 build.
- promptfoo 0.125.1 (npm, MIT, published 2026-10-25), installed in node:22-slim, lock file `package-lock.json` sha256 f611defb39af1991544f00d6ccc03aab3464b905eca829c61322d6b349c5b99a.

## Images and host

- ubuntu:24.04 ubuntu@sha256:73b999393d07f2bf65a40373778a44dc9a6d54ad7718d29247d8ff9413c4d6a8 (model server), with the host libgomp1 14.2.0-4ubuntu2~24.04.1 mounted read-only.
- node:22-slim node@sha256:e9f565d32859f0cbfb52125eafe8be39390f24dac302dc3cdf566e8ba3ab21ee (app and promptfoo), node v22.23.5.
- GPU: NVIDIA GeForce RTX 5090 Laptop GPU, 580.178.04. Docker 29.10.0, CDI device nvidia.com/gpu=all.
- Server: -ngl 99 -c 16384 -np 4 --jinja (4 slots x 4,096 tokens). Sampling: temperature 0.7, top_p 0.8, top_k 20, max_tokens 400, random seed per call.
- Config sha256: promptfooconfig.yaml as used in the run-2 folders add66a7caf558fc0b63cbb5ef706e85ebd69aafb5373d4c9db36ff39765fff7a. Run-1 folders used the same file without the fourth provider; the full config is inside each promptfoo-results.json.
- After the runs, only comments in `promptfooconfig.yaml` were edited (reader instructions and the limits of the link check). The tests, assertions and providers are unchanged. The config as it ran is stored in each `promptfoo-results.json.gz`, and the hash above is the run-time hash of the run-2 file, kept as recorded.
- After the runs, one comment line each in `app/server.mjs`, `app/render-filter.mjs` and `scripts/analyze.mjs` was reworded. No code changed.
- After the runs, the wording of this file was edited on 2026-11-26 (no recorded value changed), and `SHA256SUMS` was regenerated for it. No other listed file changed.
