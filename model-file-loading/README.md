# Lab: loading a model file runs code

A lab for the Arviser knowledge base article [Loading a model file runs code](https://arviser.com/library/patterns/model-file-loading). Defensive lab: the only payload is a marker file created inside a throwaway container.

## What it checks

A test file holds one extra object whose pickle instructions say "call `open(MARKER, "w")`". If the marker exists after a load, the loader ran a callable named by the file, so it would also have run any other callable. That is the whole test.

| Case | Variants | What changes |
| --- | --- | --- |
| `torch.load(path)` | torch 2.5.1 (default `weights_only=False`), 2.6.0 and 2.10.0 (default `weights_only=True`) | The default, per the [2.6.0 release notes](https://github.com/pytorch/pytorch/releases/tag/v2.6.0) |
| `torch.load(path, weights_only=True/False)` | all three | The explicit flag wins |
| `TORCH_FORCE_NO_WEIGHTS_ONLY_LOAD=1` | 2.6.0 and 2.10.0 | An environment variable puts the old default back |
| `np.load(path)` on an object array | numpy 1.16.2 (default `allow_pickle=True`), 1.16.3 (default `allow_pickle=False`) | The default, per the [1.16.3 release notes](https://github.com/numpy/numpy/releases/tag/v1.16.3) (CVE-2019-6446) |
| safetensors `load_file` | safetensors 0.4.5 | Control: the format has no object rebuilding step |
| `check_loader.py` | example loaders in `src/example_loaders.py` | The test a reader runs on their own loader, including loaders that must not PASS |
| picklescan 1.0.5 | scan only, default, `--globals`, `--strict` | What a scanner reports for the same files, and its exit code |

A refusal on torch 2.6.0 does not make 2.6.0 safe: versions before 2.10.0 are affected by [CVE-2026-24747](https://github.com/advisories/GHSA-63cw-57p8-fm3p), a `weights_only=True` bypass this lab does not test.

Not in this lab: the `weights_only=True` bypasses (CVE-2025-32434, CVE-2026-24747), Keras `safe_mode` bypasses, scanner bypasses, vLLM, transformers, MLflow and GGUF chat templates. We did not build or run payloads for those.

## Run it

Needs Docker, about 3.5 GB of disk for the images and a few minutes.

```sh
./build.sh                       # the only step that uses the network
RUNS=5 ./run.sh                  # loads and scans, test files in files/
RUNS=5 ./run_check_loader.sh     # the reader's test (version 3), 17 cases
RUNS=5 ./run_torch_2_10.sh       # torch 2.10.0, writes its own test files in files-2.10/
python3 -I summarize.py results/<date>
./clean.sh                       # removes the lab images and files/
```

Every container runs with `--network none --read-only --tmpfs /tmp --cap-drop ALL --security-opt no-new-privileges`, as user 10001, not privileged. The only host paths mounted are this lab's `files/` and `files-2.10/` (read-only during loads; written once by a container running as your own user ID, so no folder is world-writable) and, for one test case, this lab's `src/` (read-only). Both test-file folders are in `.gitignore`.

## Test your own loader

```sh
python check_loader.py your_module:your_load_function --format pt   # or pickle, npy
```

Needs Python 3.8 or later. The script loads a plain control file first, then the canary, each call in a new Python process that waits 2 seconds afterwards (`--wait`), and watches `open()` calls with an audit hook. The new process per call catches loaders that cache one model per process; the wait catches loaders that unpickle in a background thread. `example_loaders.py` has one of each, and both must give FAIL.

| Exit | Result | Meaning |
| --- | --- | --- |
| 0 | PASS | Control loaded and was opened, canary was opened, no marker |
| 1 | FAIL | Marker appeared: the loader ran code from the file |
| 2 | SETUP ERROR | Bad arguments, import failed, format library missing, no usable temporary folder, Python older than 3.8, or any other error of the script. Exit 1 means only FAIL |
| 3 | INCONCLUSIVE | Loader failed on the control file, or never opened a file through Python's `open()` |

Run it in a container or virtualenv without secrets. It does not cover other formats, other code paths in your app, loaders that read files from native code, loaders that start loading later than the wait or in another process, or known bypasses of the loader you use.

## Pinned versions

- Base images: `python:3.12-slim@sha256:191083cdf6c7bda8c76158983163ead5d5cf7b77cf3033e805bb0f5296f51b4b` (Python 3.12.16), `python:3.7-slim@sha256:b53f496ca43e5af6994f8e316cf03af31050bf7944e0e4a308ad86c001cf028b` (Python 3.7.17, for the numpy 1.16 line).
- torch `2.5.1+cpu`, `2.6.0+cpu` and `2.10.0+cpu` from the PyTorch CPU index; other packages from PyPI, pinned in `images/*/requirements.txt` and the Dockerfiles. Wheel hashes are recorded in `results/<date>/packages-*.txt`.
- Local image IDs: `results/<date>/environment*.txt`. These are IDs of images we built, not registry digests.

## Results of 2026-11-26

`results/2026-11-26/summary.md` is generated from the raw files next to it.

- 125 loads (25 cases x 5), all matching the recorded expectation, no run started with a marker present.
- `check-loader.txt`: first version of the reader's test (20 runs). That version reported PASS on any exception and on a loader that never read the file. It is kept as a record and replaced by the second version.
- `check-loader-v2.txt` and `check-loader-v2-torch-2.10.0.txt`: second version, 70 runs. It gave a false PASS for loaders that cache per process or unpickle in a background thread, found in a later check of the script. Kept as a record. `check-loader-v2-smoke.txt` is its smoke test, with a note on one row that matched for the wrong reason.
- `check-loader-v3.txt`: third version, 85 runs (17 cases x 5), expectations in `check-loader-v3-expected.txt` written before the run, smoke test in `check-loader-v3-smoke.txt`, image package lists in `check-loader-v3-packages-*.txt`.
- `runs-torch-2.10.0.jsonl`, `files-torch-2.10.0*.{json,txt}`: torch 2.10.0 loads with files written by torch 2.10.0.
- `wheel-lists-compared.txt`: the first and third image builds have equal wheel hash lists.
- `../2026-11-26-run-sh-permissions-check/`: one run of `run.sh` after the change that writes test files as the host user.
- `picklescan.txt`: 60 scans.

These loaders are deterministic. Five runs check that the setup is stable, they are not a statistical sample.

## License

Code: MIT (see `LICENSE`). Result files and this README: CC BY 4.0.
