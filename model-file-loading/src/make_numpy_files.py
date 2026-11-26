"""Write the NumPy test files into /out.

canary.npy  an object array holding one Canary (NumPy stores it with pickle)
benign.npy  a plain float array (no pickle inside)
"""
import hashlib
import json
import os
import sys

import numpy as np

sys.path.insert(0, "/lab/src")
from canary_payload import Canary  # noqa: E402

OUT = "/out"

np.save(os.path.join(OUT, "canary.npy"), np.array([Canary()], dtype=object), allow_pickle=True)
np.save(os.path.join(OUT, "benign.npy"), np.zeros((2, 2)))

hashes = {}
for name in ("canary.npy", "benign.npy"):
    with open(os.path.join(OUT, name), "rb") as fh:
        hashes[name] = hashlib.sha256(fh.read()).hexdigest()
print(json.dumps({"written_with_numpy": np.__version__, "sha256": hashes}))
