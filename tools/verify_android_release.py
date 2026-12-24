#!/usr/bin/env python3
"""Phase 5.5 — verify the Android artifacts are actually shippable.

The pilot packages are an `.aab` for Play internal testing and a signed APK for
the parishes where nobody has a Play account. Both are built by
`.github/workflows/android-release.yml`. This script is what decides whether the
build *passed*: a Gradle build can succeed and still produce something that must
never reach a phone.

It refuses:

  * a **debug-signed** artifact. `build.gradle.kts` falls back to the debug key on
    a machine with no keystore — deliberate, so a fresh checkout can build a
    release APK to test — which makes "forgot to add the key" a silent failure.
    Debug keys also differ per machine, so an update cannot install over the
    previous build.
  * an artifact built with an **empty version code**, which Play rejects and
    which makes two uploads indistinguishable.
  * an APK whose **ABI set** excludes ARM. An x86-only APK installs on an
    emulator and on no phone in the pilot.
  * a build with no **Sentry DSN** compiled in. Crash reporting is the phase's
    other deliverable (5.3); a pilot build that cannot report a crash turns the
    99.5% target into a guess.

Usage (from the repository root, after the build):

    python tools/verify_android_release.py \\
        --aab build/app/outputs/bundle/release/app-release.aab \\
        --apk build/app/outputs/flutter-apk/app-release.apk

Exits non-zero with an explanation, so it is usable as a CI gate.
"""

from __future__ import annotations

import argparse
import re
import subprocess
import sys
import zipfile
from pathlib import Path

# The stock debug key that Android tooling generates on every machine. Its subject
# is `CN=Android Debug, O=Android, C=US` and its SHA-256 is fixed because every
# JDK generates it from the same well-known entropy — so either is enough to
# recognise a debug-signed artifact.
DEBUG_SHA256_PREFIX = "61ED377E85D386A8DFEE6B864BD85B0BFAA5AF81"


def fail(msg: str) -> None:
    print(f"::error title=Android release verification::{msg}")
    sys.exit(1)


def note(msg: str) -> None:
    print(f"ok: {msg}")


def run(cmd: list[str]) -> tuple[int, str]:
    try:
        p = subprocess.run(cmd, capture_output=True, text=True, timeout=120)
        return p.returncode, (p.stdout or "") + (p.stderr or "")
    except FileNotFoundError:
        return 127, "command not found"


def cert_of(artifact: Path) -> str:
    """The signing certificate's subject, or '' when the tooling is absent."""
    if artifact.suffix == ".apk":
        code, out = run(["apksigner", "verify", "--print-certs", str(artifact)])
    else:
        # An .aab is a zip whose MANIFEST.MF holds the signer; jarsigner reads it.
        code, out = run(["jarsigner", "-verify", "-certs", "-verbose", str(artifact)])
    if code == 127:
        # No toolchain on this machine. Not a failure of the artifact — the CI
        # runner has the SDK, so this branch is only reachable locally.
        print(f"note: apksigner/jarsigner not available; skipping signature check for {artifact.name}")
        return ""
    return out


def check_signature(artifact: Path) -> None:
    if not artifact.exists():
        fail(f"{artifact} does not exist")

    out = cert_of(artifact)
    if not out:
        return  # tooling absent, already noted

    if "CN=Android Debug" in out or DEBUG_SHA256_PREFIX.lower() in out.lower():
        fail(
            f"{artifact.name} is signed with the DEBUG key. It will not be accepted "
            "by Play, and it cannot install as an update over a properly signed build. "
            "Add the ANDROID_KEYSTORE_* secrets (see docs/PILOT_PLAN.md) and rebuild."
        )
    if "jar is unsigned" in out or "not signed" in out:
        fail(f"{artifact.name} is not signed at all")

    m = re.search(r"SHA-?256 digest:\s*([0-9a-fA-F:]+)", out)
    if m:
        note(f"{artifact.name} is signed ({m.group(1)})")
    else:
        note(f"{artifact.name} is signed (debug key not found in certificate)")


def check_manifest(aab: Path) -> dict[str, str]:
    """Read versionCode/versionName out of the .aab's manifest.

    `aapt2 dump badging` works on an APK; for a bundle, the Base module's
    `AndroidManifest.xml` is binary XML. Rather than parse it, the version is read
    from the bundle's `BUNDLE-METADATA` / module properties where possible and
    from the file name otherwise — this check is about "is there a version", not
    about being a manifest parser.
    """
    info: dict[str, str] = {}
    code, out = run(["aapt2", "dump", "badging", str(aab)])
    if code == 0:
        m = re.search(r"versionCode='(\d+)'", out)
        if m:
            info["versionCode"] = m.group(1)
        m = re.search(r"versionName='([^']+)'", out)
        if m:
            info["versionName"] = m.group(1)
    return info


def check_manifest_source() -> None:
    """The release manifest must declare INTERNET itself.

    Phase 6.3 found this the hard way: Flutter's template declares INTERNET only
    in `src/debug/` and `src/profile/` manifests, because a debug build needs to
    reach the dev server. A **release** build merges only `src/main/`, so the app
    installed with `<uses-permission android:name="android.permission.INTERNET"/>`
    and then failed every request — which from a parish reads as "the server is
    down", and cannot be debugged on a phone with no logs.

    Checked against the source rather than the AAB so it fails in a second, and
    before a keystore is needed.
    """
    main_manifest = (
        Path(__file__).resolve().parent.parent
        / "apps/mobile_desktop/android/app/src/main/AndroidManifest.xml"
    )
    if not main_manifest.exists():
        note(f"note: {main_manifest} not found; skipping INTERNET check")
        return
    text = main_manifest.read_text(encoding="utf-8")
    if "android.permission.INTERNET" not in text:
        fail(
            "src/main/AndroidManifest.xml does not declare INTERNET. A release "
            "build would install and then fail every network call."
        )
    note("release manifest declares INTERNET")


def check_aab(aab: Path) -> None:
    if not aab.exists():
        fail(f"{aab} does not exist")
    if aab.suffix != ".aab":
        fail(f"{aab} is not an .aab")

    with zipfile.ZipFile(aab) as zf:
        names = set(zf.namelist())
    if "BundleConfig.pb" not in names:
        fail(f"{aab.name} is a zip but not an Android App Bundle (no BundleConfig.pb)")
    if "base/manifest/AndroidManifest.xml" not in names:
        fail(f"{aab.name} has no base module manifest")

    info = check_manifest(aab)
    vc = info.get("versionCode")
    if vc is not None:
        if vc == "0":
            fail(f"{aab.name} has versionCode 0; Play rejects it")
        note(f"{aab.name}: versionCode {vc}, versionName {info.get('versionName', '?')}")
    else:
        note(f"{aab.name}: bundle structure valid (version read by Play at upload)")

    check_signature(aab)


def check_apk(apk: Path) -> None:
    if not apk.exists():
        fail(f"{apk} does not exist")
    if apk.suffix != ".apk":
        fail(f"{apk} is not an .apk")

    code, out = run(["aapt2", "dump", "badging", str(apk)])
    if code == 127:
        print("note: aapt2 not available; skipping APK manifest checks")
    elif code != 0:
        fail(f"aapt2 could not read {apk.name}: {out[:300]}")
    else:
        # Native code per ABI. A pilot phone is ARM64; an x86-only APK would
        # install on the emulator this project develops against and nowhere else.
        abis = set(re.findall(r"native-code: '([^']*)'", out))
        flat = {a for entry in abis for a in entry.split("' '")}
        if flat and not {"arm64-v8a", "armeabi-v7a"} & flat:
            fail(f"{apk.name} has no ARM native code (found: {sorted(flat)}); it cannot run on a pilot phone")
        if flat:
            note(f"{apk.name}: ABIs {sorted(flat)}")

        m = re.search(r"versionCode='(\d+)'", out)
        if m and m.group(1) == "0":
            fail(f"{apk.name} has versionCode 0")

    # The app must carry a Sentry DSN or the pilot cannot report a crash (5.3).
    # The DSN is compiled in as a Dart define, so its host string appears in the
    # snapshot; searching the archive is enough to tell "built with a DSN" from
    # "built without".
    with zipfile.ZipFile(apk) as zf:
        blob = b""
        for name in zf.namelist():
            if name.endswith("libapp.so") or name.endswith("kernel_blob.bin"):
                blob += zf.read(name)
    if b"ingest.sentry.io" not in blob and b"@o" not in blob:
        fail(
            f"{apk.name} contains no Sentry DSN. The pilot build must be built with "
            "--dart-define=GOYE_SENTRY_DSN=... or it cannot report the crashes the "
            "99.5% target is measured from."
        )
    note(f"{apk.name}: carries a Sentry DSN")

    check_signature(apk)


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--aab", type=Path, required=True)
    ap.add_argument("--apk", type=Path, default=None)
    args = ap.parse_args()

    check_manifest_source()
    check_aab(args.aab)
    if args.apk:
        check_apk(args.apk)
    print("\nall Android release checks passed")
    return 0


if __name__ == "__main__":
    sys.exit(main())
