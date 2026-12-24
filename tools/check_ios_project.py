#!/usr/bin/env python3
"""Check the iOS project actually is an Xcode project, not a Flutter template.

**Why this exists.** `apps/mobile_desktop/ios/Runner.xcodeproj/project.pbxproj`
was committed with Flutter's Mustache placeholders still in it:

    {{#withSwiftPackageManager}}
    78A318202AECB46A00862997 /* FlutterGeneratedPluginSwiftPackage */ = { ... };
    {{/withSwiftPackageManager}}

The file is emitted by `flutter create` and then rendered; these copies were never
rendered. `xcodebuild` reports it as:

    The project 'Runner' is damaged and cannot be opened due to a parse error.

which sounds like a corrupt file and is really "every template conditional is
still in here". `Runner.xcscheme` had the same, and `RunnerTests.swift` had a
dangling `{{/withPlatformChannelPluginHook}}` with no opening tag — that one is a
Swift syntax error, so the tests could not have compiled either.

None of it was visible because `ios.yml` was a stub: the job that would have run
`xcodebuild` had `if: false` on it. The first time the workflow actually ran, the
project had to be repaired. **A stub does not protect code from not compiling; it
only hides that it does not.**

The checks, in the order they fire:

  1. no `{{` or `}}` in any text file under `apps/mobile_desktop/ios/`;
  2. `project.pbxproj` starts with the UTF-8 header Xcode writes;
  3. its braces and parentheses balance, ignoring quoted strings and comments;
  4. every 24-hex object id that is *referenced* is also *defined*;
  5. the files Xcode needs on disk are present;
  6. the scheme, workspace and Info.plist are well-formed XML.

Check 4 is not redundant with check 3. A *half*-removed Mustache block — stanza
deleted, the `files = ( ... )` entry that names it left behind — keeps every
bracket balanced and is accepted by a lenient parser, while the project
references an object that does not exist. The first version of this checker
missed exactly that, which is why check 4 was added after mutation-testing it.

Usage:
    python3 tools/check_ios_project.py
"""
from __future__ import annotations

import pathlib
import re
import sys
import xml.etree.ElementTree as ET

ROOT = pathlib.Path(__file__).resolve().parent.parent
IOS = ROOT / "apps" / "mobile_desktop" / "ios"

problems: list[str] = []

# Files that are binary and legitimately contain any byte sequence.
BINARY_SUFFIXES = {".png", ".jpg", ".jpeg", ".gif", ".pdf", ".car", ".a", ".o"}


def text_files() -> list[pathlib.Path]:
    out: list[pathlib.Path] = []
    if not IOS.exists():
        return out
    for path in IOS.rglob("*"):
        if not path.is_file():
            continue
        if path.suffix.lower() in BINARY_SUFFIXES:
            continue
        try:
            path.read_text(encoding="utf-8")
        except UnicodeDecodeError:
            continue
        out.append(path)
    return out


def check_no_placeholders(files: list[pathlib.Path]) -> None:
    for path in files:
        text = path.read_text(encoding="utf-8")
        for match in re.finditer(r"\{\{[^}]*\}\}", text):
            line = text.count("\n", 0, match.start()) + 1
            problems.append(
                f"{path.relative_to(ROOT)}:{line}: unrendered Flutter template "
                f"marker '{match.group(0)}' — Xcode will call the project damaged"
            )


def check_pbxproj_header(path: pathlib.Path) -> str | None:
    if not path.exists():
        problems.append(f"{path.relative_to(ROOT)}: missing")
        return None
    text = path.read_text(encoding="utf-8")
    # Xcode writes exactly this as byte 0. A BOM or a leading blank line is a sign
    # the file was edited by something that does not understand it.
    if not text.startswith("// !$*UTF8*$!"):
        problems.append(
            f"{path.relative_to(ROOT)}: does not start with '// !$*UTF8*$!'"
        )
    return text


def check_balanced(path: pathlib.Path, text: str) -> None:
    """Walk the file, skipping strings and comments, and check bracket nesting."""
    stack: list[tuple[str, int]] = []
    i, line, n = 0, 1, len(text)
    while i < n:
        c = text[i]
        if c == "\n":
            line += 1
            i += 1
            continue
        if text.startswith("/*", i):
            end = text.find("*/", i + 2)
            if end < 0:
                problems.append(f"{path.relative_to(ROOT)}:{line}: unterminated comment")
                return
            i = end + 2
            continue
        if text.startswith("//", i):
            end = text.find("\n", i)
            i = n if end < 0 else end
            continue
        if c == '"':
            j = i + 1
            while j < n:
                if text[j] == "\\":
                    j += 2
                    continue
                if text[j] == '"':
                    break
                j += 1
            i = j + 1
            continue
        if c in "{(":
            stack.append((c, line))
        elif c in "})":
            want = "{" if c == "}" else "("
            if not stack or stack[-1][0] != want:
                problems.append(f"{path.relative_to(ROOT)}:{line}: unmatched '{c}'")
                return
            stack.pop()
        i += 1
    if stack:
        char, at = stack[-1]
        problems.append(
            f"{path.relative_to(ROOT)}:{at}: unclosed '{char}' "
            f"({len(stack)} bracket(s) left open)"
        )


def check_references(path: pathlib.Path, text: str) -> None:
    """Every 24-hex object id that is referenced must also be defined.

    This is the check that catches a *half-removed* Mustache block. Removing

        {{#withSwiftPackageManager}}
        78A318202AECB46A00862997 /* ... in Frameworks */ = { ... };
        {{/withSwiftPackageManager}}

    but leaving the `files = ( ... )` entry that points at it leaves the file
    balanced — braces still match, and a lenient property-list parser accepts it —
    while the project references an object that does not exist. Xcode treats that
    as a damaged project.
    """
    objects_start = text.find("objects = {")
    if objects_start < 0:
        problems.append(f"{path.relative_to(ROOT)}: no 'objects = {{' section")
        return
    body = text[objects_start:]
    # A definition looks like:  ID /* comment */ = {  or  ID = {
    defined = set(re.findall(r"([0-9A-Fa-f]{24})(?:\s*/\*[^*]*\*/)?\s*=", body))
    referenced = set(re.findall(r"\b([0-9A-Fa-f]{24})\b", body))
    if not defined:
        problems.append(f"{path.relative_to(ROOT)}: no object definitions found")
        return
    for ref in sorted(referenced - defined)[:10]:
        line = text.count("\n", 0, text.find(ref)) + 1
        problems.append(
            f"{path.relative_to(ROOT)}:{line}: references object {ref}, "
            "which is not defined anywhere in the project"
        )


def check_required() -> None:
    """Files Xcode needs on disk for this project to open at all."""
    for name in (
        "Runner.xcodeproj/project.pbxproj",
        "Runner.xcodeproj/xcshareddata/xcschemes/Runner.xcscheme",
        "Runner.xcodeproj/project.xcworkspace/contents.xcworkspacedata",
        "Runner/Info.plist",
        "Runner/AppDelegate.swift",
        "Flutter/Debug.xcconfig",
        "Flutter/Release.xcconfig",
        "Flutter/AppFrameworkInfo.plist",
    ):
        if not (IOS / name).exists():
            problems.append(f"apps/mobile_desktop/ios/{name}: missing")


def check_xml(path: pathlib.Path) -> None:
    if not path.exists():
        return
    try:
        ET.parse(path)
    except ET.ParseError as err:
        problems.append(f"{path.relative_to(ROOT)}: invalid XML — {err}")


def main() -> int:
    files = text_files()
    check_no_placeholders(files)

    pbx = IOS / "Runner.xcodeproj" / "project.pbxproj"
    text = check_pbxproj_header(pbx)
    if text is not None:
        check_balanced(pbx, text)
        check_references(pbx, text)
        # Every object stanza ends `};`. This catches a block removed mid-stanza.
        if text.count("};") < 20:
            problems.append(
                f"{pbx.relative_to(ROOT)}: only {text.count('};')} object stanzas — "
                "a Flutter iOS project has dozens; the file looks truncated"
            )

    check_required()
    check_xml(IOS / "Runner.xcodeproj" / "xcshareddata" / "xcschemes" / "Runner.xcscheme")
    check_xml(IOS / "Runner.xcodeproj" / "project.xcworkspace" / "contents.xcworkspacedata")
    check_xml(IOS / "Runner" / "Info.plist")

    if problems:
        print(f"ios project: {len(problems)} problem(s)")
        for problem in problems:
            print(f"  - {problem}")
        return 1

    print(
        f"ios project: OK — {len(files)} text files, no template markers, "
        "pbxproj balanced and self-consistent, scheme and Info.plist valid XML"
    )
    return 0


if __name__ == "__main__":
    sys.exit(main())
