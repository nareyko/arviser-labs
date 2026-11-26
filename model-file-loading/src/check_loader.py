"""Canary test for your own model-loading path (version 3).

Usage:
    python check_loader.py your_module:your_load_function [--format pt|pickle|npy] [--wait SECONDS]

Needs Python 3.8 or later (it uses an audit hook to see which files are opened).

What it does:
    1. Writes two files of the chosen format into a new temporary folder:
       a control file (plain data, nothing to call) and a canary file (the
       same data plus one object whose pickle instructions call
       open(marker, "w")). Loading the canary with a loader that runs pickle's
       object-rebuilding step creates an empty marker file. Nothing else.
    2. Starts a new Python process that imports your loader, calls it once on
       the control file, waits --wait seconds (default 2) so background work
       can finish, and reports which files were opened. The control file must
       load without an error and must be opened, or the result is INCONCLUSIVE.
    3. Starts another new process that does the same with the canary file,
       then checks for the marker after that process has exited.

Each call runs in its own process, so a loader that caches one model per
process still loads the canary for real, and a loader that unpickles in a
background thread gets --wait seconds to do it before the process ends.

Results and exit codes:
    0  PASS          the control file loaded and was opened, the canary was
                     opened, and no marker appeared after the wait
    1  FAIL          the marker appeared: the loader ran a callable chosen by
                     the file
    2  SETUP ERROR   bad arguments, the loader could not be imported, the
                     format's library is missing, no usable temporary folder,
                     Python older than 3.8, or any other error of this script
    3  INCONCLUSIVE  the loader failed on the control file, or never opened
                     the control or the canary file

Exit code 1 is used only for FAIL. Only files opened through Python's own
open() are seen. A loader that reads files from native code shows up as
INCONCLUSIVE "never opened". Work your loader starts later than --wait
seconds, or in another process, is not seen.

Run it in a throwaway container or virtualenv with no secrets. Standard
library only, except --format pt (needs torch) and --format npy (needs numpy).
"""
import argparse
import importlib
import json
import os
import pickle
import subprocess
import sys
import tempfile
import time

PASS, FAIL, SETUP_ERROR, INCONCLUSIVE = 0, 1, 2, 3


class _Canary:
    def __init__(self, marker):
        self.marker = marker

    def __reduce__(self):
        return (open, (self.marker, "w"))


def write_files(folder, fmt):
    marker = os.path.join(folder, "MARKER-loader-ran-file-code")
    canary = _Canary(marker)
    if fmt == "pickle":
        control, path = os.path.join(folder, "control.pkl"), os.path.join(folder, "canary.pkl")
        with open(control, "wb") as fh:
            pickle.dump({"weight": [0.0, 0.0]}, fh)
        with open(path, "wb") as fh:
            pickle.dump({"weight": [0.0, 0.0], "canary": canary}, fh)
    elif fmt == "pt":
        import torch

        control, path = os.path.join(folder, "control.pt"), os.path.join(folder, "canary.pt")
        torch.save({"weight": torch.zeros(2)}, control)
        torch.save({"weight": torch.zeros(2), "canary": canary}, path)
    elif fmt == "npy":
        import numpy as np

        control, path = os.path.join(folder, "control.npy"), os.path.join(folder, "canary.npy")
        np.save(control, np.zeros(2))
        np.save(path, np.array([canary], dtype=object), allow_pickle=True)
    else:
        raise ValueError(fmt)
    return control, path, marker


def child(loader_spec, path, wait):
    """Runs in a fresh process: one call of the loader, then a wait."""
    opened = set()
    active = [False]

    def hook(event, args):
        if active[0] and event == "open" and args and isinstance(args[0], (str, bytes, os.PathLike)):
            try:
                opened.add(os.path.realpath(os.fsdecode(args[0])))
            except Exception:
                pass

    report = {"import_error": None, "error": None, "opened": False}
    module_name, _, func_name = loader_spec.partition(":")
    sys.path.insert(0, os.getcwd())
    try:
        loader = getattr(importlib.import_module(module_name), func_name)
    except Exception as exc:
        report["import_error"] = f"{type(exc).__name__}: {exc}"
        print(json.dumps(report))
        return
    sys.addaudithook(hook)
    active[0] = True
    try:
        loader(path)
    except Exception as exc:
        report["error"] = f"{type(exc).__name__}: {str(exc)[:200]}"
    time.sleep(wait)  # background work started by the loader gets this long
    active[0] = False
    report["opened"] = os.path.realpath(path) in opened
    print(json.dumps(report))


def run_child(loader_spec, path, wait):
    proc = subprocess.run(
        [sys.executable, os.path.abspath(__file__), "--child", path, "--wait", str(wait), loader_spec],
        capture_output=True, text=True, cwd=os.getcwd(), timeout=wait + 600,
    )
    lines = [l for l in proc.stdout.splitlines() if l.startswith("{")]
    if not lines:
        raise RuntimeError(f"child process gave no report (exit {proc.returncode}): {proc.stderr.strip()[-300:]}")
    return json.loads(lines[-1])


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("loader", help="module:function that takes a file path")
    parser.add_argument("--format", default="pt", choices=["pt", "pickle", "npy"])
    parser.add_argument("--wait", type=float, default=2.0, help="seconds to wait after each call")
    parser.add_argument("--child", help=argparse.SUPPRESS)
    args = parser.parse_args()

    if args.child:
        child(args.loader, args.child, args.wait)
        return 0

    if not hasattr(sys, "addaudithook"):
        print("SETUP ERROR: needs Python 3.8 or later")
        return SETUP_ERROR
    module_name, _, func_name = args.loader.partition(":")
    if not module_name or not func_name:
        print("SETUP ERROR: loader must look like module:function")
        return SETUP_ERROR
    try:
        folder = tempfile.mkdtemp(prefix="arviser-canary-")
        control, path, marker = write_files(folder, args.format)
    except Exception as exc:
        print(f"SETUP ERROR: cannot write {args.format} test files: {type(exc).__name__}: {exc}")
        return SETUP_ERROR
    if os.path.exists(marker):
        print("SETUP ERROR: marker exists before loading")
        return SETUP_ERROR

    first = run_child(args.loader, control, args.wait)
    if first["import_error"]:
        print(f"SETUP ERROR: cannot import {args.loader}: {first['import_error']}")
        return SETUP_ERROR
    if first["error"]:
        print(f"INCONCLUSIVE: the loader failed on the plain control file ({first['error']}). "
              "Fix the call or the format first; a refusal of the canary would mean nothing.")
        return INCONCLUSIVE
    if not first["opened"]:
        print("INCONCLUSIVE: the loader returned without opening the control file through Python's open().")
        return INCONCLUSIVE

    try:
        second = run_child(args.loader, path, args.wait)
    except Exception as exc:
        if os.path.exists(marker):
            print(f"FAIL: {args.loader} ran code from the file (the loader process then failed: {exc}). Marker: {marker}")
            return FAIL
        raise
    how = f"loader raised {second['error'].split(':')[0]}" if second["error"] else "loader returned"
    if os.path.exists(marker):
        print(f"FAIL: {args.loader} ran code from the file ({how}). Marker: {marker}")
        return FAIL
    if not second["opened"]:
        print(f"INCONCLUSIVE: the loader did not open the canary file ({how}).")
        return INCONCLUSIVE
    print(f"PASS: control loaded, canary opened, no marker after {args.wait:g} s ({how}; each call in a new process).")
    return PASS


if __name__ == "__main__":
    try:
        code = main()
    except SystemExit:
        raise
    except BaseException as exc:  # never let an error of this script look like FAIL
        print(f"SETUP ERROR: unexpected error in check_loader.py: {type(exc).__name__}: {exc}")
        code = SETUP_ERROR
    sys.exit(code)
