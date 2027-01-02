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
     produce (the exe name in particular);
  5. version metadata: the runner's CMakeLists must take the version from
     pubspec.yaml, because otherwise the exe says 1.0.0 while the installer and
     Add/Remove Programs say 0.3.0 (Phase 4.6).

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


def check_vc_runtime(text: str) -> None:
    """If the installer stages the VC++ runtime, it must also run it.

    `Source: ... Flags: deleteafterinstall` copies the redistributable into {tmp}
    and deletes it at the end of the install — with no matching [Run] entry the
    file is fetched, shipped and thrown away, and the installer silently does not
    do the one thing it was added for.
    """
    workflow = WORKFLOW.read_text(encoding="utf-8")
    if "vc_redist" not in text:
        problems.append("installer no longer mentions the VC++ runtime")
        return
    if "vc_redist" not in workflow:
        problems.append("workflow does not fetch vc_redist for the installer")
    if 'Filename: "{tmp}\\vc_redist.x64.exe"' not in text:
        problems.append("the VC++ runtime is staged but never run")


def check_runner_version() -> None:
    """The exe's version resource must follow pubspec.yaml, not the template.

    `flutter build window` only defines FLUTTER_VERSION when --build-name is
    passed, so the stock runner compiled a 1.0.0 resource into a 0.3.0 build.
    windows/runner/CMakeLists.txt now reads the version out of pubspec.yaml; this
    asserts that wiring is still there.
    """
    cmake = ROOT / "apps" / "mobile_desktop" / "windows" / "runner" / "CMakeLists.txt"
    text = cmake.read_text(encoding="utf-8")
    if "pubspec.yaml" not in text:
        problems.append("runner CMakeLists.txt no longer reads the version from pubspec.yaml")
    for part in ("FLUTTER_VERSION_MAJOR", "FLUTTER_VERSION_MINOR",
                 "FLUTTER_VERSION_PATCH", "FLUTTER_VERSION_BUILD"):
        if f"set({part}" not in text:
            problems.append(f"runner CMakeLists.txt does not set {part}")
    rc = ROOT / "apps" / "mobile_desktop" / "windows" / "runner" / "Runner.rc"
    if "VERSION_AS_STRING" not in rc.read_text(encoding="utf-8"):
        problems.append("Runner.rc no longer uses VERSION_AS_STRING")


def check_distributed_build_is_clean() -> None:
    """Packaged artefacts must come from a build with no gate account in it.

    The Windows job proves sign-in with a gate binary (GOYE_GATE_* compiled
    in; the app then auto-signs-in at startup — lib/main.dart). Packaging
    that binary shipped a test account inside the installer and left the
    app on its splash screen on any machine with no server at the baked-in
    loopback address. So: the clean rebuild step must exist, must come
    before packaging, and no gate define may appear from it onwards. The
    iOS signed build and the Android release builds have no gate step to
    fall back on, so they must not carry the defines at all.
    """
    workflow = WORKFLOW.read_text(encoding="utf-8")
    clean = workflow.find("Build the clean release binary for distribution")
    package = workflow.find("Package portable app")
    if clean == -1:
        problems.append(
            "windows.yml never rebuilds clean for distribution; the gate "
            "binary is what would be packaged (D-75)"
        )
    elif package == -1 or clean > package:
        problems.append(
            "the clean distribution build comes after packaging in "
            "windows.yml; the portable zip / installer would still hold "
            "the gate binary"
        )
    else:
        segment = workflow[clean:]
        for define in ("GOYE_GATE_EMAIL=", "GOYE_GATE_PASSWORD="):
            if define in segment:
                problems.append(
                    f"windows.yml passes {define} after the clean-build "
                    "step; a gate define must not reach a packaged build"
                )
        if "--dart-define=GOYE_VERSION" not in workflow[clean:package]:
            problems.append(
                "the clean distribution build does not stamp GOYE_VERSION; "
                "the updater would compare against a compiled-in default"
            )
    for name in ("ios.yml", "android-release.yml"):
        path = ROOT / ".github" / "workflows" / name
        if path.exists() and "--dart-define=GOYE_GATE" in path.read_text(encoding="utf-8"):
            problems.append(
                f"{name} compiles the gate account into a distributed "
                "build; distributed builds are clean (D-75)"
            )


def main() -> int:
    if not ISS.exists():
        print(f"{ISS} not found", file=sys.stderr)
        return 1
    text = ISS.read_text(encoding="utf-8")
    check_files_section(text)
    check_output(text)
    check_version(text)
    check_exe_name(text)
    check_runner_version()
    check_vc_runtime(text)
    check_distributed_build_is_clean()
    if problems:
        print(f"{len(problems)} installer problem(s):")
        for p in problems:
            print("  -", p)
        return 1
    print("installer check: OK")
    return 0


if __name__ == "__main__":
    sys.exit(main())
