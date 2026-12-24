#!/usr/bin/env python3
"""Read Go-Ye's gate result on any platform, and say whether it is a pass.

Phase 6.7 — the production smoke test needs one question answered on every
platform: *did this build sign in, and as whom?* The app already answers it. When
it is compiled with `--dart-define=GOYE_GATE_EMAIL=…/GOYE_GATE_PASSWORD=…` it signs
in at launch and writes a single line to `gate-status.txt` next to its own data
(`_gateSignIn` in `apps/mobile_desktop/lib/main.dart`), because a Windows GUI binary
has no stdout for a gate to read.

The line looks like:

    GOYE_GATE login ok=true status=signedIn unit=3f2c… error=none

Three clients, three places to look, one format. This reads it and exits non-zero
if the sign-in did not happen — printing *what the app said*, not a guess, so a
failure names its own cause (D-45).

Usage:
    read_gate_status.py --android      # adb pull from the app's private dir
    read_gate_status.py --windows      # %LOCALAPPDATA%\\GoYe
    read_gate_status.py --ios          # app container, via `xcrun simctl`
    read_gate_status.py --file PATH    # already pulled (CI does this)

Exit codes: 0 signed in · 1 signed out or errored · 2 the file does not exist.
"""
from __future__ import annotations

import argparse
import os
import pathlib
import re
import subprocess
import sys

PKG = "com.infoflex.goye"
BUNDLE = "com.infoflex.goye"

#: The statuses `AuthStatus` can report. `mustChangePassword` is a real pass for a
#: fresh account and a real failure for the smoke test, so it is listed and then
#: rejected explicitly rather than falling through a truthiness check.
STATUSES = ("restoring", "signedOut", "mustChangePassword", "signedIn")

# Tolerates a log prefix (`flutter: `, an adb timestamp, `I/flutter ( 1234): `):
# the same line reaches a human through `debugPrint` as often as through the file,
# and a gate that only accepted the file's exact bytes would be pasted around and
# edited until it "worked".
LINE = re.compile(
    r"GOYE_GATE login ok=(true|false) status=(\w+)(?: unit=(\S*))?(?: error=(.*))?\s*$"
)


class Gate:
    """The parsed result, kept separate from how it was found."""

    def __init__(self, ok: bool, status: str, unit: str, error: str) -> None:
        self.ok = ok
        self.status = status
        self.unit = unit
        self.error = error

    @property
    def passed(self) -> bool:
        # `ok=true` alone is not enough: the app reports ok for a session that is
        # signed in but owes a password change (a freshly bootstrapped Admin), and
        # that build would show the change-password screen instead of the product.
        return self.ok and self.status == "signedIn" and self.unit not in (
            "",
            "none",
        )

    def why(self) -> str:
        if self.passed:
            return f"signed in, unit {self.unit}"
        if self.status == "mustChangePassword":
            return (
                "signed in but must change password — this account has an "
                "operator-issued password; use a normal account or change it first"
            )
        if self.status == "signedOut":
            return f"not signed in (error: {self.error or 'none given'})"
        return f"status {self.status} (ok={self.ok}, error: {self.error or 'none'})"


def parse(text: str) -> Gate | None:
    """The last gate line in [text], or None.

    Last, not first: a build that signed in, was signed out by a token expiry, then
    signed in again writes two lines, and the newest one is the answer. `debugPrint`
    also splits long lines, so leading/trailing whitespace is stripped per line.
    """
    found: Gate | None = None
    for raw in text.splitlines():
        m = LINE.search(raw.strip())
        if not m:
            continue
        found = Gate(
            ok=m.group(1) == "true",
            status=m.group(2),
            unit=(m.group(3) or "").strip(),
            error=(m.group(4) or "").strip(),
        )
    if found is not None and found.status not in STATUSES:
        # A status the app does not define means this reader and the app disagree;
        # say so rather than silently failing the gate.
        found.error = f"{found.error} (unknown status '{found.status}')".strip()
        found.ok = False
    return found


def _adb(arguments: list[str]) -> tuple[int, str]:
    try:
        done = subprocess.run(
            ["adb", *arguments], capture_output=True, text=True, timeout=60
        )
    except (FileNotFoundError, subprocess.TimeoutExpired) as exc:
        return 127, str(exc)
    return done.returncode, (done.stdout or "") + (done.stderr or "")


def android() -> str | None:
    """`run-as` reads the app's own private directory on a debuggable build."""
    path = f"/data/data/{PKG}/files/gate-status.txt"
    code, out = _adb(["shell", "run-as", PKG, "cat", path])
    if code != 0 or "No such file" in out:
        return None
    return out


def windows() -> str | None:
    base = os.environ.get("LOCALAPPDATA")
    if not base:
        return None
    path = pathlib.Path(base) / "GoYe" / "gate-status.txt"
    return path.read_text(encoding="utf-8", errors="replace") if path.exists() else None


def ios() -> str | None:
    """The app container on a simulator. On a device, `--file` is the route."""
    try:
        done = subprocess.run(
            ["xcrun", "simctl", "get_app_container", "booted", BUNDLE, "data"],
            capture_output=True,
            text=True,
            timeout=60,
        )
    except (FileNotFoundError, subprocess.TimeoutExpired):
        return None
    if done.returncode != 0:
        return None
    container = pathlib.Path(done.stdout.strip())
    for candidate in (
        container / "Documents" / "gate-status.txt",
        container / "Library" / "Application Support" / "gate-status.txt",
        container / "Library" / "Caches" / "gate-status.txt",
    ):
        if candidate.exists():
            return candidate.read_text(encoding="utf-8", errors="replace")
    return None


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__)
    group = ap.add_mutually_exclusive_group(required=True)
    group.add_argument("--android", action="store_true")
    group.add_argument("--windows", action="store_true")
    group.add_argument("--ios", action="store_true")
    group.add_argument("--file", type=pathlib.Path)
    args = ap.parse_args()

    if args.file is not None:
        if not args.file.exists():
            print(f"::error title=gate::no gate-status.txt at {args.file}")
            return 2
        text = args.file.read_text(encoding="utf-8", errors="replace")
    elif args.android:
        text = android()
    elif args.windows:
        text = windows()
    else:
        text = ios()

    if text is None:
        where = (
            "\\%LOCALAPPDATA%\\GoYe\\gate-status.txt"
            if args.windows
            else "the app's private directory"
        )
        print(
            f"::error title=gate::the app wrote no gate-status.txt in {where}. "
            "Either the build has no GOYE_GATE_EMAIL/PASSWORD (so it signed in "
            "nobody) or it never reached the sign-in code."
        )
        return 2

    gate = parse(text)
    if gate is None:
        print(
            "::error title=gate::gate-status.txt exists but holds no GOYE_GATE line. "
            f"It said: {text.strip()[:400] or '<empty>'}"
        )
        return 1

    if gate.passed:
        print(f"gate OK: {gate.why()}")
        return 0
    print(f"::error title=gate::{gate.why()}")
    return 1


if __name__ == "__main__":
    sys.exit(main())
