#!/usr/bin/env python3
"""Fails when the places that state a version disagree.

Why this exists, in one paragraph: Phase 6.5 bumped `pubspec.yaml` to `0.5.0+5`,
and Phases 7 and 8 added a training pack, a KPI report, monitoring and feedback
without touching it. The app therefore reported **0.5.0** while the code was at
Phase 8, and the version it stamped into every feedback message was wrong. Three
sources of truth -- `pubspec.yaml`, the compiled-in constant in
`data/updater.dart`, and the API's fallback release catalogue -- drifted apart
with nothing comparing them. This checks that they agree.

What it does NOT check: whether the number is *right for this phase*. Nothing can
know that but a person, and a tag names a milestone rather than a version
(`docs/RELEASES.md`). It only refuses to let the three drift.

Usage:
  python3 tools/check_version.py            # check
  python3 tools/check_version.py --tag v0.8 # also assert the phase tag agrees

Exit code 0 = consistent, 1 = they disagree (printed), 2 = the check itself
could not read a source (which is a failure, not a pass).
"""
from __future__ import annotations

import argparse
import pathlib
import re
import sys

PUBSPEC = pathlib.Path("apps/mobile_desktop/pubspec.yaml")
UPDATER = pathlib.Path("apps/mobile_desktop/lib/data/updater.dart")
APP_STRINGS = pathlib.Path("apps/mobile_desktop/lib/app_strings.dart")
RELEASES = pathlib.Path("apps/api/src/releases/releases.service.ts")

problems: list[str] = []


def fail(message: str) -> None:
    problems.append(message)


def read(path: pathlib.Path) -> str:
    try:
        return path.read_text()
    except OSError as exc:  # a missing file must not read as "consistent"
        print(f"cannot read {path}: {exc}", file=sys.stderr)
        sys.exit(2)


def pubspec_version() -> tuple[str, int]:
    """`version: 0.5.0+5` -> ('0.5.0', 5)."""
    text = read(PUBSPEC)
    match = re.search(r"^version:\s*([0-9]+\.[0-9]+\.[0-9]+)(?:\+([0-9]+))?\s*$", text, re.M)
    if not match:
        fail(f"{PUBSPEC}: no `version: X.Y.Z+N` line found")
        return ("", 0)
    return (match.group(1), int(match.group(2) or 0))


def dart_default(path: pathlib.Path, name: str) -> str | None:
    """`defaultValue: '0.5.0'` for the named constant, or None."""
    text = read(path)
    # `static const String version = '0.5.0';` and the String.fromEnvironment form.
    for pattern in (
        rf"String\.fromEnvironment\(\s*'{name}'\s*,\s*defaultValue:\s*'([^']*)'",
        rf"const\s+String\s+{name}\s*=\s*'([^']*)'",
    ):
        match = re.search(pattern, text, re.S)
        if match:
            return match.group(1)
    return None


def api_fallbacks() -> tuple[dict[str, str], dict[str, int]]:
    """The `?? '0.5.0'` / `?? 5` defaults per platform in the release catalogue."""
    text = read(RELEASES)
    versions: dict[str, str] = {}
    builds: dict[str, int] = {}
    for platform in ("ANDROID", "IOS", "WINDOWS"):
        match = re.search(rf"RELEASE_{platform}_VERSION\s*\?\?\s*'([^']*)'", text)
        if match:
            versions[platform.lower()] = match.group(1)
        build = re.search(rf"RELEASE_{platform}_BUILD\s*\?\?\s*([0-9]+)", text)
        if build:
            builds[platform.lower()] = int(build.group(1))
    return versions, builds


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--tag",
        help="A phase tag such as v0.8. Assert its minor matches the app version's.",
    )
    args = parser.parse_args()

    version, build = pubspec_version()

    # 1. The compiled-in fallbacks must equal pubspec's version. If they do not,
    #    a build that is not passed --dart-define reports a version it is not --
    #    and an update check compares against the wrong number.
    compiled = {
        "data/updater.dart GOYE_VERSION": dart_default(UPDATER, "GOYE_VERSION"),
    }
    for where, value in compiled.items():
        if value is None:
            fail(f"{where}: could not find the defaultValue (did the constant move?)")
        elif value != version:
            fail(
                f"{where} is '{value}' but pubspec.yaml says '{version}' -- "
                "a local build would report the wrong version"
            )

    # 2. The unused display constant must also stay in step, because its own
    #    doc comment promises it will ("kept in step so a future About screen
    #    cannot quote a version two releases old").
    display = dart_default(APP_STRINGS, "version")
    if display is None:
        fail(f"{APP_STRINGS}: could not find the `version` constant")
    elif display != version:
        fail(
            f"{APP_STRINGS} says '{display}' but pubspec.yaml says '{version}' -- "
            "its comment promises it is kept in step"
        )

    # 3. The API's fallback catalogue is what a client is told when terraform has
    #    published nothing. Pinned to the app version: the alternative is telling
    #    every client about a release that does not exist.
    fallbacks, fallback_builds = api_fallbacks()
    if len(fallbacks) != 3:
        fail(
            f"{RELEASES}: expected three platform fallbacks, found {sorted(fallbacks)}"
        )
    for platform, value in sorted(fallbacks.items()):
        if value != version:
            fail(
                f"{RELEASES}: RELEASE_{platform.upper()}_VERSION falls back to "
                f"'{value}' but pubspec.yaml says '{version}'"
            )

    # 3b. The build number must not go backwards. Android's Play Store rejects a
    #     build number it has already seen, so a fallback lower than pubspec's is
    #     an upload that fails after the artefacts are built.
    for platform, value in sorted(fallback_builds.items()):
        if value < build:
            fail(
                f"{RELEASES}: RELEASE_{platform.upper()}_BUILD falls back to {value} "
                f"but pubspec.yaml is build {build} -- a store upload would be rejected"
            )

    # 4. An optional tag assertion. A phase tag `v0.8` should carry the phase's
    #    minor version; if the app says 0.5 the two disagree and someone should
    #    say out loud which one is wrong.
    if args.tag:
        match = re.fullmatch(r"v(\d+)\.(\d+)(?:\.\d+)?", args.tag)
        if not match:
            fail(f"--tag '{args.tag}' is not of the form v0.8 or v0.8.1")
        elif version:
            major_minor = ".".join(version.split(".")[:2])
            tagged = f"{match.group(1)}.{match.group(2)}"
            if major_minor != tagged:
                fail(
                    f"tag {args.tag} is {tagged} but the app is {version} -- "
                    "the phase tag and the app version disagree"
                )

    if problems:
        print(f"version check: {len(problems)} problem(s):")
        for problem in problems:
            print(f"  - {problem}")
        return 1

    print(
        f"version check: OK -- pubspec {version}+{build}, updater default, "
        f"display constant and {len(fallbacks)} API fallbacks all agree"
        + (f", tag {args.tag}" if args.tag else "")
    )
    return 0


if __name__ == "__main__":
    sys.exit(main())
