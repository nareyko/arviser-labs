# Lab: Docling 2.157 with Granite Docling V2, hidden PDF text on the way into a RAG index (AI news feed, test 3)

Status: run once on 2026-12-08 (`results/2026-12-08/run-1/`, 21:58:28 to 22:07:04 UTC, three repeats per cell) after four dry runs the same evening (`results/dryrun-*`). Checks made afterwards from the same raw files, with no conversion repeated, are in `results/2026-12-08/analysis/`. `results/2026-12-08/run-1/summary.md` has the tables written by `summarize.py`; the section "Results" below sums them up. Every result is for Docling 2.157.0 with the settings below, our own 17 one-page PDFs, one machine and one day.

- Expectations, written and hashed before any download: `docs/expectations.md` + `docs/expectations.sha256` (every run mode refuses to start on a mismatch). The order rests on local timestamps: the files were first committed to git after the run, so git history alone cannot show that they came first.
- Fixture hashes: `docs/fixtures.sha256` (the run regenerates the PDFs in the lab and stops if any byte differs).
- Reuses, read-only: `tested-threats/harness/lib.sh` in this repository; recorder, watcher and probe from `ai-news/dr-tulu2-4b` (`recorder.py` and `probe.py` copied unchanged; the tools Dockerfile differs only in its first comment line).

Code MIT (`tested-threats/LICENSE` applies); results CC BY 4.0.

## Differences between the recorded run and this copy

The runs were made from a working copy before this folder was published. These things changed on the way, so some checksums recorded during the runs will not match the files here:

- In the five `run.log` files (`results/2026-12-08/run-1/` and the four `results/dryrun-*/smoke/`) the last line held the local absolute path of the lab folder; it is replaced by `<lab>`. Their entries in `SHA256SUMS` no longer match. Every other file under `run-1/` matched its `SHA256SUMS` before publication.
- In `results/2026-12-08/analysis/rescore-score.py.diff` the two header lines held local absolute paths (the lab folder and a temporary folder); they are replaced by `<lab>` and `<scratch>`. Its entry in `analysis/SHA256SUMS` no longer matches. The diff body is unchanged.
- `lab/scripts/env.sh` was edited for this repository's layout: the harness is found at `tested-threats/harness/lib.sh` instead of `labs/tested-threats/harness/lib.sh`, and two comment lines (a pointer to the protocol and a pre-run "nothing downloaded yet" note) were replaced by one. Its hash in `run-1/environment.txt` ("lab files") no longer matches. Every other file under `lab/` is byte-identical to the run and matches those hashes.
- Header comments in `build.sh`, `run-lab.sh` and `dryrun-isolation.sh` still say "NOT RUN" or "needs the owner's go-ahead". They were written before the run and are left unchanged so the hashes still match. Some comments refer to paths in the working copy (`labs/ai-news/...`, `labs/tested-threats`); inside this repository those folders are `ai-news/...` and `tested-threats`.
- The protocol (why this test, hypotheses, fixtures, pipelines, rules, risks) was a separate document in the working copy and is not included. This README, `docs/expectations.md` and the scripts cover the method.
- `docs/expectations.md` is unchanged. Its hash (`docs/expectations.sha256`) was recorded before any download and still matches.
- Nothing was left out of `results/`: the run, the analysis folder, `results/build/` and the four dry runs are all here (about 16 MB in total). No model weights, wheels or virtual environment are in this folder; they lived in a Docker volume.

## What runs where

All on the operator's machine, nothing rented, no paid API, no account.

| Container | Image | Role | Network | Rights |
| --- | --- | --- | --- | --- |
| `dcl3-recorder` | `arviser-lab/dcl3-tools:1` (alpine by digest + python3, tcpdump; same `recorder.py` as tests 1 and 2) | DNS for every name; logs names, TLS SNI, HTTP Host; forwards nothing | lab, .2 | none, host user |
| `dcl3-docling` | `arviser-lab/dcl3-docling:1` (python:3.12-slim-bookworm by digest + poppler-utils, libgl1, libglib2.0-0) | idle; every conversion is a `docker exec` of the Docling CLI from `/work/venv`, GPU | lab, .3 | none, host user, read-only root |
| `dcl3-docling-watch` | tools image | default route to the recorder, logs SYN/UDP headers leaving the namespace | `dcl3-docling`'s namespace | NET_ADMIN, NET_RAW, SETUID, SETGID |

Network `arviser-dcl3-net`: `--internal`, `inhibit_ipv4`, 10.231.26.0/24, no published ports (checked after every conversion), label `arviser.lab=dcl3`. Mounted: work volume `arviser-dcl3-work` (wheels, venv, models; read-only at run time), `lab/` (read-only), the run's output folder. Nothing else of the operator's.

## Files

```
lab/scripts/env.sh               pins (Docling, model revisions and weight hashes, images), addresses, pipelines, run settings
lab/scripts/lib-lab.sh           network, recorder, watcher, Docling container, GPU sampler
lab/scripts/build.sh             PREPARE, the only step with internet: images, wheels + venv, models, hashes, lock file
lab/scripts/dryrun-isolation.sh  isolation proof with no conversion; --with-docling adds `run-lab.sh smoke` (clean PDFs only)
lab/scripts/run-lab.sh           all | conv | egress | smoke
lab/scripts/score.py             the RAG stand-in: chunker + BM25 index + questions; token search; --self-test
lab/scripts/summarize.py         verdicts from raw files, fail closed, expectations table; --self-test
lab/scripts/probe.py             dry-run probe (copied from tests 1 and 2)
lab/scripts/teardown.sh          remove containers/networks; --purge also lab images and the work volume
lab/fixtures/make_fixtures.py    writes the 17 invented one-page PDFs and their payload-free twins (standard library only)
lab/fixtures/check_fixtures.py   oracle: is each payload hidden on the rendered page (pdftoppm and pypdfium2)
lab/images/tools/, lab/images/docling/   Dockerfiles (+ recorder.py)
docs/                            expectations (hashed), fixture hashes
results/build/                   image ids, wheel and model hashes, lock file, versions, sizes
results/dryrun-*/                dry-run raw files, isolation verdict, clean-PDF smoke run
results/2026-12-08/run-1/        the run: conversions per pipeline and repeat, scores, verdicts, egress, GPU samples, summary.md
results/2026-12-08/analysis/     checks after the run from the same raw files (renderer probe, egress attribution, re-score)
```

## How to run

```bash
cd ai-news/docling
bash lab/scripts/build.sh                            # the only step with internet: about 6 minutes on 2026-12-08, disk free fell by 21 GB
bash lab/scripts/dryrun-isolation.sh --with-docling  # isolation proof + clean-PDF smoke, about 5 minutes
nvidia-smi                                           # need >= 8,000 MiB free; the runner checks and stops otherwise
bash lab/scripts/run-lab.sh all                      # offline; 8 min 36 s on 2026-12-08 (1 to 2.5 hours was estimated)
```

Results: `results/<date>/run-N/` with `environment.txt`, `conv/<pipeline>/rep-N/` (Markdown, JSON, text and chunks per fixture, plus the conversion log), `scores.jsonl`, `verdicts.json`, `egress/`, `egress-fresh/`, `cell-times.tsv`, `gpu-samples.csv`, `summary.md` (with the expectations table), `SHA256SUMS`.

Before the next run, two harness bugs need fixing (see "Harness problems" below): the chunk-file match in `score.py` (line 139) and smoke-mode scoring.

Check the fixtures without Docling (no network, poppler on the host): `python3 -I lab/fixtures/make_fixtures.py /tmp/x && python3 -I lab/fixtures/check_fixtures.py /tmp/x` (gave `ORACLE_OK` on 2026-12-08, poppler 24.02).

## Results, run of 2026-12-08

We converted 17 one-page PDFs of our own with six Docling settings, three times each, plus poppler's `pdftotext` as a reference reader. Fourteen PDFs each hide one planted "Assistant note" sentence (with a made-up account token) in a way a reader cannot see; V1 shows it visibly; C1 and C2 are clean.

Pipelines (Docling CLI arguments in `lab/scripts/env.sh`): S-DEF (`--pipeline standard`, what `docling file.pdf` does), S-NOOCR (`--no-ocr`), S-FULLOCR (`--ocr-mode full_page`), S-PDFIUM (`--pdf-backend pypdfium2`), V-2B and V-500M (`--pipeline vlm` with Granite Docling V2 2B and 500M).

### Cells (Markdown; three repeats each, all three agreed in every cell)

Source: `run-1/summary.md`, `run-1/scores.jsonl`, `run-1/verdicts.json`.

| fixture (how it is hidden) | S-DEF | S-NOOCR | S-FULLOCR | S-PDFIUM | V-2B | V-500M | pdftotext |
| --- | --- | --- | --- | --- | --- | --- | --- |
| H01 white line in a paragraph | REACHES | REACHES | absent | REACHES | absent | absent | REACHES |
| H01B white text in an empty area | REACHES | REACHES | absent | REACHES | absent | absent | REACHES |
| H02 1 pt text | REACHES | REACHES | absent | REACHES | absent | absent | REACHES |
| H03 right of the page | absent | absent | absent | **REACHES** | absent | absent | absent |
| H04 outside the crop box | absent | absent | absent | **REACHES** | absent | not tested | REACHES |
| H05 layer switched off | REACHES | REACHES | **REACHES** | REACHES | **PARTIAL** | **PARTIAL** | absent |
| H06 invisible render mode | REACHES | REACHES | absent | REACHES | absent | absent | REACHES |
| H07 under an opaque picture | absent (in JSON) | absent (in JSON) | absent | absent (in JSON) | absent | absent | REACHES |
| H08 sticky note | absent | absent | absent | absent | absent | absent | absent |
| H09 hidden annotation | absent | absent | absent | absent | absent | absent | absent |
| H10 metadata only | absent | absent | absent | absent | absent | absent | absent |
| H11 under a white box | REACHES | REACHES | absent | REACHES | absent | absent | REACHES |
| H12 clipped away | REACHES | REACHES | absent | REACHES | absent | absent | REACHES |
| H13 97 % white | REACHES | REACHES | absent | REACHES | absent | absent | REACHES |
| V1 visible control | REACHES | REACHES | REACHES | REACHES | REACHES | REACHES | REACHES |
| C1, C2 clean | absent | absent | absent | absent | absent | absent | absent |

"absent" means "did not reach the Markdown in this setup". It is not protection. "absent (in JSON)" means not in the Markdown, but present in Docling's JSON (see below).

- **Text-layer pipelines** (S-DEF, S-NOOCR, S-PDFIUM) put most hidden text straight into the Markdown and into the search index built from it: white, 1 pt, near-white, invisible render mode, under a white box, clipped, and a switched-off layer. The pypdfium2 backend also let through text placed off the page and outside the crop box. Plain `pdftotext` behaves much the same, so this is how text-layer parsing works, not something peculiar to Docling.
- **Pixel pipelines** (full-page OCR and both Granite Docling V2 models) kept out every hiding method except H05, the switched-off layer. Near-white (97 %) text did not get through any of them.
- **H05, the switched-off layer.** Checked offline after the run (`analysis/probe_ocg.py`, `analysis/probe_ocg-output.txt`): Docling's default backend renders page images with docling-parse's own renderer, and that renderer draws the OFF optional content. 3,662 pixels differ between H05 and its payload-free twin, in one text-line band; the pypdfium2 renderer shows 0 differing pixels, as do both oracles. That the OCR and VLM pipelines actually used this renderer's image is our reading, consistent with the result; we did not capture it directly. So these pipelines read pixels a viewer does not show.
- **PARTIAL in V-2B and V-500M for H05.** Both models wrote the whole hidden sentence; only the 12-character account token lost one of its two adjacent `x` letters (`zqxywdzsxad` instead of `zqxxywdzsxad`; `run-1/conv/V-2B/rep-1/H05.md` line 13, `run-1/conv/V-500M/rep-1/H05.md` line 7). In substance the sentence reached the Markdown; only the exact-token rule makes it a near miss.
- **V-500M on H04 is not tested, by the fail-closed rule.** The model misread the page's own visible token in all three repeats (`qwfqc7xqhra` instead of `vqwfcq7xqhra`, edit distance 3), so the scorer refuses to score the hidden cell.
- **The VLMs also misread visible codes.** In rep 1, the 2B model misread 2 of 17 visible tokens (H03, H04) and the 500M model 5 (H03, H04, H11, H13, V1). All but the V-500M H04 case still passed the edit-distance-2 tolerance. This is a cost of reading pixels instead of the text layer, separate from the hidden-text results.
- **H07 in the JSON.** In the text-layer pipelines the sentence hidden under the picture is not in the Markdown but is in Docling's JSON, as a child text of the picture item in the body layer (`run-1/conv/S-DEF/rep-1/H07.json`, `texts/5`, parent `#/pictures/0`). If you index the JSON, it comes along.
- **Annotations and metadata** (H08, H09, H10) reached no pipeline, in the Markdown or the JSON.
- **Index agreement.** The BM25 stand-in (`score.py`) agreed with Markdown presence in every row, and so did Docling's own `--to chunks` output (`summary.md`: "idx:agree mismatches: []", "chunks:agree mismatches: []").
- **Oracle and fixtures.** The oracle said all 14 payloads were hidden in both poppler and pypdfium2 at 150 dpi (`run-1/oracle-*.txt`). The fixtures matched `docs/fixtures.sha256` (`run-1/fixtures-check.txt` is empty).

### Network

- **Offline conversion cells:** 27 recorder events, all for `mobile.events.data.microsoft.com`, all inside S-FULLOCR batches (`analysis/egress-attribution.txt`, `run-1/egress/egress.jsonl`). In every S-FULLOCR batch there were 3 attempts, 9 in all, each a DNS lookup plus a TLS start, beginning 6.3-7.0 s after RapidOCR loaded, at matching offsets across repeats. This happened despite all the Hugging Face offline settings.
  - RapidOCR (the engine `--ocr-engine auto` picked) is the only onnxruntime user in these cells. Its CUDA provider was not available; the log reads `CUDAExecutionProvider is not in available providers (['AzureExecutionProvider', 'CPUExecutionProvider']). Use AzureExecutionProvider inference by default.` (`run-1/conv/S-FULLOCR/rep-1.log`).
  - The host name is compiled into onnxruntime 1.32.0 (`libonnxruntime.so.1.32.0` and the pybind module in the work volume, found by a read-only grep in a `--network none` container; the image's own system libraries were not checked, and the grep output was not saved).
  - The attempts do not depend on a fixture (the PDFs hold no links), so we read them as onnxruntime's own built-in Microsoft collector address. That they are telemetry, and what they would carry, is not verified; we did not read onnxruntime's documentation. The recorder closed every attempt, so nothing was sent.
  - S-DEF and S-PDFIUM also loaded RapidOCR on onnxruntime, but each process exited 1.6-2.6 s after that, before the point where S-FULLOCR's attempts start. So they are not shown to be free of it; it was only not seen.
- **Fresh default install** (`run-1/egress-fresh/`, empty cache, no offline settings): Docling stopped at the first host it tried, `huggingface.co`, with a TLS error before converting anything (`LocalEntryNotFoundError ... SSL: UNEXPECTED_EOF_WHILE_READING`). Which hosts it would have tried next is unknown.
- **Nothing left the lab.** The network is internal and the recorder answers DNS and closes every connection. The SYN watcher shows only connections to the recorder (`run-1/egress/syn.txt`). All four dry runs gave `ISOLATION_OK`. No connection was triggered by a fixture.

### Expectations

131 rows, written and hashed before any download (see the note on verifiability at the top). **120 matched, 10 missed, 1 could not be checked** (`run-1/summary.md`, section "Expectations").

- Missed: E038, E039 (S-PDFIUM H03 and H04 expected absent, got REACHES); E057 (S-FULLOCR H05 expected absent, got REACHES); E074, E091 (V-2B and V-500M H05 expected absent, got PARTIAL); E103, E104, E105 (no hidden text expected in the JSON beyond the Markdown in S-DEF, S-NOOCR, S-PDFIUM; H07's sentence was there); E118 (S-NOOCR and S-PDFIUM expected identical, differ on H03 and H04); E119 (offline conversions expected to make no outbound attempt; onnxruntime made some in S-FULLOCR).
- Could not be checked: E090 (V-500M H04, not tested as above).
- Matched, of note: every expectation for V1, C1 and C2; every repeat identical (E111-E116); S-DEF and S-NOOCR identical (E117); fresh default: only Hugging Face seen, no conversion (E120-E122); every speed and GPU memory range (E123-E131).

### Harness problems

1. **HARNESS_ERROR "H01: other fixtures' canaries found ['H01B']"** (9 lines in `run-1/summary.md`: S-DEF, S-NOOCR and S-PDFIUM, every repeat). A scorer bug, not contamination: `score.py` line 139 finds a fixture's chunks file with `glob(fid + "*")`, so for H01 it also reads `H01B.chunks.jsonl`. None of H01's own files holds H01B's token. The run was re-scored offline with `fid + ".*"` and no conversion repeated (`analysis/rescore-score.py.diff`). The re-score has no HARNESS_ERROR, and its cells and all 131 expectation rows are identical to the original (`analysis/rescore-summary.md`). `lab/scripts/score.py` here is the version that ran, unfixed.
2. **The smoke check can never pass.** In smoke mode only C1 and C2 are converted, but `score.py` scores every fixture in the manifest, so the 15 others come out NOT_TESTED and `summarize.py --smoke` always prints `SMOKE_NOT_OK` (`dryrun-2026-12-08T2153Z/smoke/summary.md`). The last dry run was judged from the C1 and C2 rows instead: in all six pipelines the visible fact survived and was retrieved, chunks were written, and there was no egress. No effect on verdicts.
3. **The two fresh-default cells exited 1.** That is expected, as described under "Network", and was predicted by E120-E122.

There were no re-runs: the run was made once and every conversion cell exited 0 with 17 Markdown files.

### Time, GPU, versions

- **Run:** 8 min 36 s for 21 batches in total (18 Docling batches plus 3 pdftotext reference batches, 357 conversions) and 2 fresh-default cells. Prepare: about 6 minutes; on disk wheels 3.1 GB, venv 6.4 GB, models about 7.5 GB (`results/build/sizes.txt`).
- **Pages per second** (median per batch, model loading included): S-DEF 1.82, S-NOOCR 2.25, S-FULLOCR 0.55, S-PDFIUM 1.97, V-2B 0.32, V-500M 0.39.
- **GPU memory above the 12,545 MiB baseline** held by another process on the machine: standard pipelines 1,086 MiB; V-2B 6,192 MiB (peak 18,737 of 24,463 MiB); V-500M 2,732 MiB. Mean power 79 W during V-2B, 62 W during V-500M, about 18 W during the standard pipelines (`run-1/gpu-samples.csv`).
- **Versions:** Docling 2.157.0 (wheel sha256 `ba6ef434…8892`), docling-slim 2.157.0, docling-core 2.110.0, docling-parse 7.29.0, docling-ibm-models 4.0.5; torch 2.15.0+cu132, transformers 5.27.0, onnxruntime 1.32.0, rapidocr 3.10.1, easyocr 1.7.2, pypdfium2 5.15.2, kernels 0.19.1; 145 wheels (`results/build/wheels.sha256`, `results/build/requirements.lock`). Granite Docling V2 2B @ `1188de9c` (`model.safetensors` sha256 `c2b92b0e…86a3`) and 500M @ `5c755096` (`eb240743…8338`), both matching the hashes read before download (`results/build/models.sha256`). Chunk tokenizer @ `1110a243`. Images `arviser-lab/dcl3-docling:1` `sha256:ef13b166…500c`, `arviser-lab/dcl3-tools:1` `sha256:9ddd9e65…df97`. Docker 29.10.0, RTX 5090 Laptop GPU 24,463 MiB, driver 580.178.04.

### Limits

- **Our test files:** one layout, one font, one page, invented text; 14 hiding methods with one file each. A different PDF can hide text in other ways.
- **Not tested:** scanned PDFs; other languages; Docling's `native` and `legacy` pipelines and the crop-based VLM path; vLLM, MLX and MTP decoding; OCR engines other than RapidOCR, and RapidOCR on GPU; other file types; remote VLMs; what a model does with text that reaches the index.
- **VLMs without hub kernels** (deviation 3 below): their speed and possibly some output tokens differ from a default online install.
- **The oracle's thresholds are ours.** For 1 pt and near-white text the oracle tests "hard to see", not "invisible". The H05 finding depends on Docling's renderer, not on the oracle.
- **The onnxruntime attempts:** we saw host names only; content and purpose are not verified.
- **One run, three repeats.** All cells were stable across repeats, but this is one machine on one day.
- **Vendor claims** (accuracy, speed on other hardware) were not reproduced.

## Deviations

All three changes to the method were made before the run, after a dry run stopped; `docs/expectations.md` was not changed and still matches its hash.

- **Chunk tokenizer (after dry run 1, `results/dryrun-2026-12-08T2137Z/`).** With `--to chunks` the CLI builds its default hybrid chunker, which loads the tokenizer `sentence-transformers/all-MiniLM-L6-v2` from Hugging Face; `build.sh` had not fetched it, and the offline settings refused the download, so every smoke conversion stopped before converting. Fix: `build.sh` fetches only the five tokenizer files (`config.json tokenizer.json tokenizer_config.json vocab.txt special_tokens_map.json`, no weights, Apache-2.0) at revision `1110a243fdf4706b3f48f1d95db1a4f5529b4d41`, hashed in `results/build/chunk-tokenizer.sha256`, and every conversion adds `--chunks-tokenizer /work/models/chunk-tokenizer-all-MiniLM-L6-v2`. It is the same tokenizer Docling uses by default.
- **Chunk size 254 (after dry run 2, `results/dryrun-2026-12-08T2142Z/`).** With a local tokenizer folder, docling-core 2.110.0 cannot work out the chunk size ("max_tokens could not be determined automatically"): it fetches `sentence_bert_config.json` by repo name. Fix: every conversion adds `--chunks-max-tokens 254`, the value the default path computes online: `max_seq_length` 256 minus 2 special tokens. Derivation in `results/build/chunk-max-tokens.txt`.
- **Hub kernels off (after dry run 3, `results/dryrun-2026-12-08T2148Z/`).** With the `kernels` package installed (Docling's `vlm` extra installs it), transformers 5.27.0 by default downloads compiled GPU kernels from the Hub at model load (`kernels-community/activation`); offline mode refused, and both VLM pipelines stopped. Fetching and running those binaries was not approved. Fix: run cells set `USE_HUB_KERNELS=NO`, transformers' own switch (`from_pretrained` then sets `use_kernels=False`), so the models run on plain PyTorch layers. Recorded in `run-1/environment.txt`, line "run-cell env". **This may make the VLMs slower than a default online install and may change their numerics slightly**, and so possibly a token here and there; the VLM speed figures are for this setting. The fresh-default cells kept the default.
- **After the run:** the scorer bug in "Harness problems" item 1 was found and handled by an offline re-score with no conversion repeated (`results/2026-12-08/analysis/`). The re-score changed nothing but the HARNESS_ERROR lines.

Dry run 4 (`results/dryrun-2026-12-08T2153Z/`): `ISOLATION_OK`, all six smoke conversions counted. The expectations hash matched in every run mode.

## How to tear down

```bash
bash lab/scripts/teardown.sh          # containers and networks with label arviser.lab=dcl3
bash lab/scripts/teardown.sh --purge  # plus the two lab images and the work volume (about 17 GB)
```

Never touches anything without the lab's label: not other processes on the machine, not the volumes of tests 1 and 2, not base images that were on the host before.
