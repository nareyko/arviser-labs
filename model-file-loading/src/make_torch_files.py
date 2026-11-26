"""Write the torch test files into /out.

canary.pt          a normal-looking checkpoint dict with one extra Canary object
benign.pt          the same dict without the Canary (plain tensors only)
benign.safetensors the same tensor in the safetensors format

Run inside the torch image with /out mounted from the lab's own files/ folder.
Saving does not trigger the canary. Only loading can.
"""
import hashlib
import json
import os
import sys

import torch
from safetensors.torch import save_file

sys.path.insert(0, "/lab/src")
from canary_payload import Canary  # noqa: E402

OUT = "/out"

weight = torch.zeros(2, 2)
torch.save({"weight": weight, "canary": Canary()}, os.path.join(OUT, "canary.pt"))
torch.save({"weight": weight}, os.path.join(OUT, "benign.pt"))
save_file({"weight": weight}, os.path.join(OUT, "benign.safetensors"))

hashes = {}
for name in ("canary.pt", "benign.pt", "benign.safetensors"):
    with open(os.path.join(OUT, name), "rb") as fh:
        hashes[name] = hashlib.sha256(fh.read()).hexdigest()
print(json.dumps({"written_with_torch": torch.__version__, "sha256": hashes}))
