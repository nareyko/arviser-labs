"""The harmless canary used by every case in this lab.

When a pickle stream that contains a Canary object is loaded by a loader that
runs pickle's object-rebuilding step, the loader calls open(MARKER, "w").
That creates an empty file and does nothing else. The marker file is the only
effect. If it exists after a load, the loader ran a callable chosen by the
file, which means it would also have run any other callable.

The marker lives in /tmp inside a throwaway container (tmpfs, no network).
"""

MARKER = "/tmp/arviser-canary-marker"


class Canary:
    def __reduce__(self):
        # pickle stores "call open with these arguments" in the file.
        return (open, (MARKER, "w"))
