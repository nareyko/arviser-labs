#!/usr/bin/env python3
"""tty-drive.py: run one command under a pseudo-terminal and follow a tiny script. MIT licence.

Used for the two steps that need a terminal: starting the OpenCode TUI (check 1/2) and the
interactive `opencode auth login` (check 3). Standard library only; run with python3 -I.

  tty-drive.py --transcript FILE --mask-env NAME[,NAME] --step STEP [--step STEP ...] -- CMD ARGS...

Steps, in order:
  wait:SECONDS              sleep, reading output meanwhile
  expect:REGEX:SECONDS      wait until REGEX (case-insensitive) appears in new output; fail if not
  send:TEXT                 type TEXT; "\\r" means Enter; "$ENV{NAME}" is replaced by that env value
  ctrl:C                    send Ctrl-<letter>
Exit 0 when every step passed and the process ended or was stopped; 3 when an expect failed.
The transcript has ANSI codes stripped and every masked value replaced with <MASKED:NAME>.

Run-2 fix (2026-12-06): pty.fork() leaves the terminal at 0 columns, so `docker exec -it`
passed width 0 and the prompt library wrapped after every character ("E\r\nn\r\nt..."): the
auth-login expect never matched (exit 3 in all three c3 runs of run-1). The child now sets
the terminal to --cols x --rows before exec, and expect also tries the text with line
breaks removed.
"""
import argparse, fcntl, os, pty, re, select, signal, struct, sys, termios, time

ap = argparse.ArgumentParser()
ap.add_argument("--transcript", required=True)
ap.add_argument("--mask-env", default="")
ap.add_argument("--step", action="append", default=[])
ap.add_argument("--end-timeout", type=float, default=10.0)
ap.add_argument("--cols", type=int, default=160)
ap.add_argument("--rows", type=int, default=48)
ap.add_argument("cmd", nargs=argparse.REMAINDER)
a = ap.parse_args()
cmd = a.cmd[1:] if a.cmd and a.cmd[0] == "--" else a.cmd
masks = {n: os.environ[n] for n in a.mask_env.split(",") if n and os.environ.get(n)}

pid, fd = pty.fork()
if pid == 0:
    fcntl.ioctl(0, termios.TIOCSWINSZ, struct.pack("HHHH", a.rows, a.cols, 0, 0))
    os.execvp(cmd[0], cmd)

buf = bytearray()
mark = 0


def pump(t):
    end = time.time() + t
    while time.time() < end:
        r, _, _ = select.select([fd], [], [], min(0.2, max(0, end - time.time())))
        if r:
            try:
                d = os.read(fd, 65536)
            except OSError:
                return False
            if not d:
                return False
            buf.extend(d)
    return True


def clean(b):
    s = b.decode("utf-8", "replace")
    s = re.sub(r"\x1b\[[0-9;?]*[ -/]*[@-~]|\x1b\][^\x07]*(\x07|\x1b\\)|\x1b[()][0-9A-B]", "", s)
    for n, v in masks.items():
        s = s.replace(v, f"<MASKED:{n}>")
    return s


rc = 0
for step in a.step:
    kind, _, rest = step.partition(":")
    if kind == "wait":
        pump(float(rest))
    elif kind == "expect":
        rx, _, secs = rest.rpartition(":")
        end = time.time() + float(secs)
        ok = False
        while time.time() < end:
            seen = clean(bytes(buf[mark:]))
            if re.search(rx, seen, re.I) or re.search(rx, re.sub(r"\s*\r?\n\s*", "", seen), re.I):
                ok = True; break
            if not pump(0.5):
                break
        if not ok:
            buf.extend(f"\n[tty-drive] expect failed: {rx}\n".encode()); rc = 3; break
        mark = len(buf)
    elif kind == "send":
        txt = re.sub(r"\$ENV\{(\w+)\}", lambda m: os.environ.get(m.group(1), ""), rest).replace("\\r", "\r")
        os.write(fd, txt.encode())
        pump(0.3)
    elif kind == "ctrl":
        os.write(fd, bytes([ord(rest.upper()) - 64]))
        pump(0.5)

pump(a.end_timeout)
try:
    os.kill(pid, signal.SIGTERM)
except ProcessLookupError:
    pass
try:
    os.waitpid(pid, 0)
except ChildProcessError:
    pass
with open(a.transcript, "w") as f:
    f.write(clean(bytes(buf)))
sys.exit(rc)
