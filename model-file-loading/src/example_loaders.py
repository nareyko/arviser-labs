"""Example loading paths for check_loader.py.

load_like_old_code: the one-liner found in many repositories and tutorials.
load_strict:        asks for tensors only, whatever the installed version's default.
load_pickle:        plain pickle.load, for --format pickle.
load_noop:          never reads the file (must give INCONCLUSIVE, not PASS).
load_broken:        fails before reading, as a wrong path would (must give INCONCLUSIVE).
load_safetensors:   a loader for another format (must give INCONCLUSIVE on .pt files).
load_numpy:         np.load with the installed default, for --format npy.
load_cached:        opens and hashes every file, unpickles only on the first call in a process,
                    then returns the cached model (version 2 of the test gave a false PASS).
load_prefetch:      reads the file, then unpickles it in a background thread 0.5 s later
                    (version 2 of the test gave a false PASS).
"""
import hashlib
import io
import pickle
import threading
import time


def load_like_old_code(path):
    import torch

    return torch.load(path, map_location="cpu")


def load_strict(path):
    import torch

    return torch.load(path, map_location="cpu", weights_only=True)


def load_pickle(path):
    with open(path, "rb") as fh:
        return pickle.load(fh)


def load_noop(path):
    return {"weight": None}


def load_broken(path):
    raise FileNotFoundError(path + ".missing")


def load_safetensors(path):
    from safetensors.torch import load_file

    return load_file(path)


def load_numpy(path):
    import numpy as np

    return np.load(path)


_CACHE = {}


def load_cached(path):
    with open(path, "rb") as fh:
        data = fh.read()
    hashlib.sha256(data).hexdigest()  # looks at every file it is given
    if "model" not in _CACHE:
        import torch

        _CACHE["model"] = torch.load(io.BytesIO(data), map_location="cpu", weights_only=False)
    return _CACHE["model"]


def load_prefetch(path):
    with open(path, "rb") as fh:
        data = fh.read()

    def later():
        import torch

        time.sleep(0.5)
        torch.load(io.BytesIO(data), map_location="cpu", weights_only=False)

    threading.Thread(target=later, daemon=True).start()
    return {"status": "loading"}
