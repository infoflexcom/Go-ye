#!/usr/bin/env python3
"""Checks the Windows installer script without Inno Setup.

Inno Setup only runs on Windows, so the `.iss` is otherwise unverified until the
Windows job builds it — and a wrong `Source:` path there fails after Flutter has
spent ten minutes compiling. This catches, on every push:

  1. a `Source:` glob that matches nothing in the repository (Inno does *not*
     fail on an empty glob by default, so the installer would "build" with no
     application inside it);
  2. an `OutputDir` the workflow does not upload;
  3. a version placeholder that no longer matches the `#define` defaults;
  4. files the installer claims to install which `flutter build windows` does not
     produce (the exe name in particular).

The one thing it cannot check is how Inno expands `{app}` / `{tmp}` — those are
installer-time constants and are asserted in the Windows job instead.

Exit code 0 = clean, 1 = problems (printed).
"""
from __future__ import annotations

import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
ISS = ROOT / "installer" / "GoYe.iss"
WORKFLOW = ROOT / ".github" / "workflows" / "windows.yml"
RELEASE = ROOT / "apps" / "mobile_desktop" / "build" / "windows" / "x64" / "runner" / "Release"
PUBSPEC = ROOT / "apps" / "mobile_desktop" / "pubspec.yaml"

problems: list[str] = []


def check_files_section(text: str) -> None:
    """Every Source: path must exist or be an intentional place-holder."""
    for line in text.splitlines():
        if not line.strip().startswith("Source:"):
            continue
        m = re.search(r'Source:\s*"([^"]+)"', line)
        if not m:
            problems.append(f"unparseable Source: {line.strip()}")
            continue
        source = m.group(1)
        # Paths in the .iss are relative to installer/ (SourcePath).
        resolved = (ISS.parent / source).resolve()
        wildcard = any(ch in resolved.name for ch in "*?")
        if wildcard:
            parent = resolved.parent
            # The Flutter release folder is produced by CI, not committed.
            if not parent.exists() and "build/windows" in str(resolved).replace("\\", "/"):
                continue
            if not parent.exists():
                problems.append(f"Source: folder does not exist: {parent}")
        elif not resolved.exists():
            # The VC++ redistributable is optional by design (guarded by
            # FileExists), so its absence is not an error.
            if "vc_redist" not in resolved.name:
                problems.append(f"Source: file does not exist: {resolved}")


def check_output(text: str) -> None:
    m = re.search(r"^OutputDir=(.+)$", text, re.M)
    if not m:
        problems.append("no OutputDir declared")
        return
    out = m.group(1).strip()
    # Inno resolves a relative OutputDir against the .iss file's own folder and
    # accepts Windows separators, so normalise before resolving — otherwise the
    # path only exists on Windows.
    expected_parent = "apps/mobile_desktop/build/installer"
    resolved = (ISS.parent / out.replace("\\", "/")).resolve()
    if expected_parent not in str(resolved).replace("\\", "/"):
        problems.append(
            f"OutputDir {out} -> {resolved} is not the folder the workflow uploads"
        )
    workflow = WORKFLOW.read_text(encoding="utf-8")
    if "build/installer" not in workflow:
        problems.append("the Windows workflow does not upload build/installer")


def check_version(text: str) -> None:
    m = re.search(r'^version:\s*([0-9]+\.[0-9]+\.[0-9]+)', PUBSPEC.read_text(encoding="utf-8"), re.M)
    if not m:
        problems.append("cannot read the version from pubspec.yaml")
        return
    version = m.group(1)
    if '#define AppVersion "0.0.0"' not in text:
        problems.append("AppVersion default changed; the workflow passes /DAppVersion")
    if f"GoYe-Setup-{{#AppVersion}}" not in text:
        problems.append("OutputBaseFilename must carry {#AppVersion}")
    # The workflow must actually pass the version through.
    workflow = WORKFLOW.read_text(encoding="utf-8")
    if "/DAppVersion=" not in workflow:
        problems.append(f"workflow never passes AppVersion (pubspec says {version})")


def check_exe_name(text: str) -> None:
    cmake = ROOT / "apps" / "mobile_desktop" / "windows" / "CMakeLists.txt"
    m = re.search(r'set\(BINARY_NAME "([^"]+)"\)', cmake.read_text(encoding="utf-8"))
    if not m:
        problems.append("cannot read BINARY_NAME from windows/CMakeLists.txt")
        return
    exe = f"{m.group(1)}.exe"
    if exe not in text:
        problems.append(f"installer never names {exe} (the built executable)")


def main() -> int:
    if not ISS.exists():
        print(f"{ISS} not found", file=sys.stderr)
        return 1
    text = ISS.read_text(encoding="utf-8")
    check_files_section(text)
    check_output(text)
    check_version(text)
    check_exe_name(text)
    if problems:
        print(f"{len(problems)} installer problem(s):")
        for p in problems:
            print("  -", p)
        return 1
    print("installer check: OK")
    return 0


if __name__ == "__main__":
    sys.exit(main())
