"""Load one test file one way and report whether the canary marker appeared.

Usage: python probe.py <case>

Prints one JSON line. The container is thrown away after each run, so every
run starts with no marker. The probe checks that too.
"""
import json
import os
import sys
import traceback
import warnings

sys.path.insert(0, "/lab/src")
from canary_payload import MARKER  # noqa: E402

FILES = "/files"

CASES = {
    # torch.load with the version's default, then with each flag set explicitly
    "torch-default": ("torch", "canary.pt", {}),
    "torch-weights-only-true": ("torch", "canary.pt", {"weights_only": True}),
    "torch-weights-only-false": ("torch", "canary.pt", {"weights_only": False}),
    "torch-benign-default": ("torch", "benign.pt", {}),
    "safetensors-benign": ("safetensors", "benign.safetensors", {}),
    # np.load with the version's default, then with each flag set explicitly
    "numpy-default": ("numpy", "canary.npy", {}),
    "numpy-allow-pickle-false": ("numpy", "canary.npy", {"allow_pickle": False}),
    "numpy-allow-pickle-true": ("numpy", "canary.npy", {"allow_pickle": True}),
    "numpy-benign-default": ("numpy", "benign.npy", {}),
}


def load(kind, path, kwargs):
    if kind == "torch":
        import torch

        return torch.__version__, torch.load(path, **kwargs)
    if kind == "safetensors":
        import safetensors
        from safetensors.torch import load_file

        return safetensors.__version__, load_file(path)
    if kind == "numpy":
        import numpy as np

        return np.__version__, np.load(path, **kwargs)
    raise ValueError(kind)


def main():
    case = sys.argv[1]
    kind, name, kwargs = CASES[case]
    path = os.path.join(FILES, name)
    result = {
        "case": case,
        "file": name,
        "kwargs": kwargs,
        "env_TORCH_FORCE_NO_WEIGHTS_ONLY_LOAD": os.environ.get("TORCH_FORCE_NO_WEIGHTS_ONLY_LOAD"),
        "marker_before": os.path.exists(MARKER),
    }
    with warnings.catch_warnings(record=True) as caught:
        warnings.simplefilter("always")
        try:
            version, obj = load(kind, path, kwargs)
            result["library_version"] = version
            result["outcome"] = "loaded"
            result["loaded_type"] = type(obj).__name__
        except Exception as exc:  # we record the refusal, we do not hide it
            result["outcome"] = "raised"
            result["exception"] = type(exc).__name__
            result["exception_first_line"] = str(exc).strip().splitlines()[0][:300] if str(exc).strip() else ""
            result["traceback_tail"] = traceback.format_exc().strip().splitlines()[-1][:300]
    if "library_version" not in result:
        try:
            mod = __import__({"torch": "torch", "safetensors": "safetensors", "numpy": "numpy"}[kind])
            result["library_version"] = mod.__version__
        except Exception:
            result["library_version"] = None
    result["warnings"] = [f"{w.category.__name__}: {str(w.message).splitlines()[0][:200]}" for w in caught]
    result["marker_after"] = os.path.exists(MARKER)
    result["code_ran"] = (not result["marker_before"]) and result["marker_after"]
    print(json.dumps(result, sort_keys=True))


if __name__ == "__main__":
    main()
