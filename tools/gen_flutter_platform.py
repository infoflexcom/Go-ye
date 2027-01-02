#!/usr/bin/env python3
"""Regenerate apps/mobile_desktop platform folders from Flutter SDK templates.

Why this exists: `flutter create` normally writes the android/ ios/ windows/
folders from its own templates. In the Arena sandbox the Flutter SDK cannot
be run (downloads from storage.googleapis.com are blocked), so we render the
same templates deterministically here. Re-run whenever we bump the Flutter
version or need to re-add a platform.

Usage:
    python3 tools/gen_flutter_platform.py --sdk /tmp/flutter-3.47.8

Rendered once from Flutter 3.47.8 (templates revision pinned below).
"""
import argparse
import json
import os
import re
import shutil
from pathlib import Path

# Pinned: the Flutter tag these platform folders were generated from.
FLUTTER_TAG = "3.47.8"

PROJECT_NAME = "goye"
PROJECT_TITLE = "Go-Ye"
ANDROID_IDENTIFIER = "com.infoflex.goye"
IOS_IDENTIFIER = "com.infoflex.goye"
IOS_DEV_TEAM = ""
ORG = "Infoflex"
YEAR = "2026"
SOUND_NULL_SAFETY = True

ORG_LEVELS = "country|region|province|zone|area|parish"


def render(text: str, ctx: dict) -> str:
    """Minimal mustache: supports {{var}} and {{#flag}}..{{/flag}} / {{^flag}}..{{/flag}}."""

    def strip_sections(s, values):
        for key in values:
            s = re.sub(r"\{\{#%s\}\}.*?\{\{/%s\}\}" % (key, key), "", s, flags=re.S)
            s = re.sub(r"\{\{\^%s\}\}" % key, "", s)
        return s

    def keep_sections(s, values):
        for key in values:
            s = re.sub(r"\{\{\^%s\}\}.*?\{\{/%s\}\}" % (key, key), "", s, flags=re.S)
            s = re.sub(r"\{\{#%s\}\}|\{\{/%s\}\}" % (key, key), "", s)
        return s

    flags = [k for k, v in ctx.items() if isinstance(v, bool)]
    text = strip_sections(text, [k for k in flags if not ctx[k]])
    text = keep_sections(text, [k for k in flags if ctx[k]])

    def sub(m):
        key = m.group(1)
        if key not in ctx:
            raise KeyError(f"unresolved template variable {{{{key}}}}".replace("key", key))
        return str(ctx[key])

    return re.sub(r"\{\{([a-zA-Z0-9_]+)\}\}", sub, text)


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--sdk", required=True, help="path to a flutter checkout at the pinned tag")
    ap.add_argument("--dest", default=str(Path(__file__).resolve().parents[1] / "apps" / "mobile_desktop"))
    args = ap.parse_args()

    sdk = Path(args.sdk)
    tpl = sdk / "packages" / "flutter_tools" / "templates" / "app"
    dest = Path(args.dest)
    if not (tpl / "pubspec.yaml.tmpl").exists():
        raise SystemExit(f"not a Flutter SDK checkout: {sdk}")

    ctx = dict(
        projectName=PROJECT_NAME,
        projectTitle=PROJECT_TITLE,
        titleCaseProjectName=PROJECT_TITLE,
        organization=ORG,
        year=YEAR,
        androidIdentifier=ANDROID_IDENTIFIER,
        iosIdentifier=IOS_IDENTIFIER,
        iosDevelopmentTeam=IOS_DEV_TEAM,
        agpVersion="9.1.0",
        kotlinVersion="2.4.0",
        gradleVersion="9.3.1",
        android=True,
        ios=True,
        windows=True,
        linux=False,
        macos=False,
        web=False,
        fuchsia=False,
        withEmptyMain=False,
        withPluginHook=False,
        withPlatformChannelPluginHook=False,
        withFfi=False,
    )

    # 1. copy static (non-template) android/ios/windows trees, skipping images we supply
    for platform in ("android.tmpl", "ios.tmpl", "windows.tmpl"):
        src_root = tpl / platform
        out_root = dest / platform.replace(".tmpl", "")
        for path in sorted(src_root.rglob("*")):
            rel = path.relative_to(src_root)
            if path.is_dir():
                continue
            name = path.name
            if name.endswith(".tmpl"):
                continue
            if ".img.tmpl" in name:
                continue
            target = out_root / str(rel)
            target.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(path, target)

    # 2. render .tmpl files from android.tmpl / android-kotlin.tmpl / ios.tmpl / windows.tmpl
    rendered = 0
    for platform, extra in (("android.tmpl", "android-kotlin.tmpl"), ("ios.tmpl", None), ("windows.tmpl", None)):
        for chunk in [platform] + ([extra] if extra else []):
            src_root = tpl / chunk
            out_root = dest / platform.replace(".tmpl", "")
            for path in sorted(src_root.rglob("*.tmpl")):
                if ".img.tmpl" in path.name:
                    continue
                rel = str(path.relative_to(src_root))
                rel = rel[: -len(".tmpl")]
                # android-kotlin.tmpl adds files into android/ ; its own iml file is dropped
                if chunk == "android-kotlin.tmpl" and rel.endswith(".iml"):
                    continue
                target = out_root / rel
                target.parent.mkdir(parents=True, exist_ok=True)
                target.write_text(render(path.read_text(), ctx), encoding="utf-8")
                rendered += 1

    # 3. .gitignore files from templates
    for platform in ("android", "ios", "windows"):
        src = tpl / f"{platform}.tmpl" / ".gitignore"
        if src.exists():
            shutil.copy2(src, dest / platform / ".gitignore")

    print(f"rendered {rendered} template files from Flutter {FLUTTER_TAG} into {dest}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
