#!/usr/bin/env python3
"""Mutation tests for `tools/check_version.py`.

A checker that has only ever been run against a clean tree proves nothing -- that
is D-58's lesson, learned when `check_i18n.py` passed a file `flutter analyze`
rejected. So every case here breaks exactly one source of truth in a temporary
copy of the tree and asserts that the check fails, and says which source.

Run: python3 tools/test_check_version.py
Exit code 0 = all cases behave, 1 = a case did not.
"""
from __future__ import annotations

import pathlib
import shutil
import subprocess
import sys
import tempfile

REPO = pathlib.Path(__file__).resolve().parent.parent

# The files the checker reads, copied into each temporary tree.
SOURCES = [
    "apps/mobile_desktop/pubspec.yaml",
    "apps/mobile_desktop/lib/data/updater.dart",
    "apps/mobile_desktop/lib/app_strings.dart",
    "apps/api/src/releases/releases.service.ts",
]

problems: list[str] = []


def fresh_tree() -> pathlib.Path:
    root = pathlib.Path(tempfile.mkdtemp(prefix="goye-ver-"))
    for rel in SOURCES:
        dest = root / rel
        dest.parent.mkdir(parents=True, exist_ok=True)
        shutil.copy(REPO / rel, dest)
    (root / "tools").mkdir()
    shutil.copy(REPO / "tools/check_version.py", root / "tools/check_version.py")
    return root


def run(root: pathlib.Path, *args: str) -> tuple[int, str]:
    res = subprocess.run(
        [sys.executable, str(root / "tools/check_version.py"), *args],
        capture_output=True,
        text=True,
        cwd=root,
    )
    return res.returncode, res.stdout + res.stderr


def edit(root: pathlib.Path, rel: str, old: str, new: str) -> None:
    path = root / rel
    text = path.read_text()
    if old not in text:
        raise AssertionError(f"fixture drift: {old!r} not found in {rel}")
    path.write_text(text.replace(old, new, 1))


def case(name: str, mutate, *, expect_fragment: str, args: tuple[str, ...] = ()) -> None:
    """Apply `mutate`, expect a non-zero exit mentioning `expect_fragment`."""
    root = fresh_tree()
    try:
        mutate(root)
        code, out = run(root, *args)
        if code == 0:
            problems.append(f"{name}: expected a failure, got exit 0")
        elif expect_fragment not in out:
            problems.append(
                f"{name}: failed but did not mention {expect_fragment!r}\n    got: {out.strip()}"
            )
    finally:
        shutil.rmtree(root, ignore_errors=True)


def case_ok(name: str, mutate, *, args: tuple[str, ...] = ()) -> None:
    """Apply a *harmless* mutation and expect a pass."""
    root = fresh_tree()
    try:
        mutate(root)
        code, out = run(root, *args)
        if code != 0:
            problems.append(f"{name}: expected a pass, got exit {code}\n    got: {out.strip()}")
    finally:
        shutil.rmtree(root, ignore_errors=True)


def main() -> int:
    # --- the positive control: the tree as it stands -------------------------
    root = fresh_tree()
    code, out = run(root)
    shutil.rmtree(root, ignore_errors=True)
    if code != 0:
        problems.append(f"clean tree should pass, got exit {code}: {out.strip()}")

    # --- pubspec bumped without the compiled default --------------------------
    case(
        "pubspec bumped alone",
        lambda r: edit(r, "apps/mobile_desktop/pubspec.yaml", "version: 0.8.0+8", "version: 0.9.0+9"),
        expect_fragment="GOYE_VERSION",
    )

    # --- the display constant drifts -----------------------------------------
    case(
        "display constant lags",
        lambda r: edit(
            r,
            "apps/mobile_desktop/lib/app_strings.dart",
            "static const String version = '0.8.0';",
            "static const String version = '0.5.0';",
        ),
        expect_fragment="app_strings.dart says '0.5.0'",
    )

    # --- the API fallback catalogue drifts ------------------------------------
    case(
        "API fallback version lags",
        lambda r: edit(
            r,
            "apps/api/src/releases/releases.service.ts",
            "env.RELEASE_WINDOWS_VERSION ?? '0.8.0'",
            "env.RELEASE_WINDOWS_VERSION ?? '0.5.0'",
        ),
        expect_fragment="RELEASE_WINDOWS_VERSION",
    )

    # --- the build number goes backwards (Play would reject the upload) -------
    case(
        "build number regresses",
        lambda r: edit(
            r,
            "apps/api/src/releases/releases.service.ts",
            "env.RELEASE_ANDROID_BUILD ?? 8",
            "env.RELEASE_ANDROID_BUILD ?? 5",
        ),
        expect_fragment="store upload would be rejected",
    )

    # --- the phase tag disagrees with the app version -------------------------
    case(
        "tag disagrees",
        lambda r: None,
        expect_fragment="tag v0.5 is 0.5 but the app is 0.8.0",
        args=("--tag", "v0.5"),
    )

    # --- a malformed tag is refused rather than ignored ----------------------
    case(
        "malformed tag",
        lambda r: None,
        expect_fragment="is not of the form",
        args=("--tag", "release-8"),
    )

    # --- a harmless change must NOT fail -------------------------------------
    case_ok(
        "phase tag agrees",
        lambda r: None,
        args=("--tag", "v0.8"),
    )
    case_ok(
        "patch tag agrees",
        lambda r: None,
        args=("--tag", "v0.8.3"),
    )

    if problems:
        print(f"check_version tests: {len(problems)} failure(s):")
        for problem in problems:
            print(f"  - {problem}")
        return 1
    print("check_version tests: all 8 cases behave (6 mutations caught, 3 passes)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
