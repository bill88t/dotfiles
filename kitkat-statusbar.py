#!/usr/bin/env python3
"""Keep the KitKat statusbar running for the lifetime of the Niri session."""

import fcntl
import os
from pathlib import Path
import signal
import subprocess
import sys
import time

UID = os.getuid()
LOCKFILE = f"/tmp/kitkat-statusbar.{UID}.lock"

child: subprocess.Popen | None = None


def find_niri_pid() -> int:
    for entry in Path("/proc").iterdir():
        if not entry.name.isdigit():
            continue
        try:
            if (entry / "comm").read_text(encoding="ascii").strip() == "niri":
                return int(entry.name)
        except (FileNotFoundError, ProcessLookupError, PermissionError):
            continue
    raise RuntimeError("niri not running")


try:
    NIRI_PID = find_niri_pid()
except RuntimeError:
    sys.exit(1)


def niri_alive() -> bool:
    try:
        os.kill(NIRI_PID, 0)
        return True
    except ProcessLookupError:
        return False
    except PermissionError:
        return True


def cleanup(*_args) -> None:
    if child is not None and child.poll() is None:
        child.terminate()
        try:
            child.wait(timeout=2)
        except subprocess.TimeoutExpired:
            child.kill()
            child.wait()
    raise SystemExit(0)


signal.signal(signal.SIGINT, cleanup)
signal.signal(signal.SIGTERM, cleanup)

lock_fd = os.open(LOCKFILE, os.O_RDWR | os.O_CREAT, 0o600)
try:
    fcntl.flock(lock_fd, fcntl.LOCK_EX | fcntl.LOCK_NB)
except BlockingIOError:
    sys.exit(1)

fail_times: list[float] = []
start_time = time.time()

while niri_alive():
    child = subprocess.Popen(["kitkat-statusbar"])
    while child.poll() is None:
        if not niri_alive():
            cleanup()
        time.sleep(0.5)

    now = time.time()
    fail_times = [failed_at for failed_at in fail_times if now - failed_at <= 4]
    fail_times.append(now)
    if len(fail_times) >= 3 and now - start_time > 10:
        break

sys.exit(0)
