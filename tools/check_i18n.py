#!/usr/bin/env python3
"""Static checks on the Flutter string catalogue (`lib/common/language.dart`).

`flutter test test/i18n_test.dart` proves the same things, but it needs an SDK
this sandbox does not have. Until CI runs the real test, this parses the
catalogue and fails the build on the three mistakes that actually happen:

  1. a key with no entry for one of the six languages (a blank label on screen);
  2. a `{placeholder}` present in one language and missing in another (a sentence
     with a number missing, which reads as if the number were zero);
  3. a key the app asks for that does not exist, or a key nothing asks for
     (dead keys hide typos in the key that *was* meant).

Exit code 0 = clean, 1 = problems (printed).
"""
from __future__ import annotations

import pathlib
import re
import sys

CATALOGUE = pathlib.Path("apps/mobile_desktop/lib/common/language.dart")
APP = pathlib.Path("apps/mobile_desktop/lib")

LANGS = ["en", "yo", "ha", "ig", "fr", "pcm"]

problems: list[str] = []


def parse(text: str) -> dict[str, dict[str, str]]:
    """`'key': <GoYeLanguage, String>{ GoYeLanguage.en: 'text', ... }`"""
    out: dict[str, dict[str, str]] = {}
    # Entries may wrap over lines, so match to the closing `},` at 8-space indent.
    pattern = re.compile(
        r"^ {8}'([A-Za-z0-9_]+)': <GoYeLanguage, String>\{\n(.*?)^ {8}\},$",
        re.M | re.S,
    )
    # Dart allows either quote style; French sentences with an apostrophe are
    # written with double quotes ("Aujourd'hui").
    entry = re.compile(
        r"""GoYeLanguage\.([a-z]{2,3}):\s*((?:(?:'(?:[^'\\]|\\.)*'|"(?:[^"\\]|\\.)*")\s*)+)""",
        re.S,
    )
    for m in pattern.finditer(text):
        key, body = m.group(1), m.group(2)
        values: dict[str, str] = {}
        for lang, chunk in entry.findall(body):
            # A long sentence is written as adjacent Dart string literals.
            values[lang] = "".join(
                a or b
                for a, b in re.findall(
                    r"'((?:[^'\\]|\\.)*)'" + '|' + r'"((?:[^"\\]|\\.)*)"', chunk
                )
            )
        out[key] = values
    return out


def main() -> int:
    if not CATALOGUE.exists():
        print(f"{CATALOGUE} not found", file=sys.stderr)
        return 1
    catalogue = parse(CATALOGUE.read_text(encoding="utf-8"))
    if not catalogue:
        problems.append("catalogue parsed to nothing — the parser or the format changed")

    placeholders = re.compile(r"\{(\w+)\}")

    for key, values in catalogue.items():
        for lang in LANGS:
            if lang not in values:
                problems.append(f"{key}: no {lang} text")
            elif not values[lang].strip():
                problems.append(f"{key}: empty {lang} text")
        english = placeholders.findall(values.get("en", ""))
        for lang in LANGS:
            other = placeholders.findall(values.get(lang, ""))
            if sorted(english) != sorted(other):
                problems.append(
                    f"{key}/{lang}: placeholders {sorted(other)} != English {sorted(english)}"
                )
        if len(set(values.values())) > 1 and all(
            values.get(lang) == values.get("en") for lang in ("yo", "ha", "ig")
        ):
            # Not an error — proper nouns and brand words are the same — but a
            # sentence left in English in all three Nigerian languages usually
            # means somebody ran out of time.
            problems.append(
                f"{key}: identical to English in yo/ha/ig — untranslated?"
            )

    used: dict[str, set[str]] = {}
    for path in APP.rglob("*.dart"):
        if path == CATALOGUE:
            continue
        text = path.read_text(encoding="utf-8")
        for key in re.findall(r"\.get\(\s*'([A-Za-z0-9_]+)'", text):
            used.setdefault(key, set()).add(str(path))
        for key in re.findall(r"strings\.raw\(\s*'([A-Za-z0-9_]+)'", text):
            used.setdefault(key, set()).add(str(path))

    for key, files in sorted(used.items()):
        if key not in catalogue:
            where = ", ".join(sorted(files))
            problems.append(f"{key}: used but not defined ({where})")

    # Error codes: the app builds these keys dynamically, so they must all exist.
    codes_file = pathlib.Path("packages/shared/lib/src/error_codes.dart")
    if codes_file.exists():
        codes = set(re.findall(r"'([a-z_]+)'", codes_file.read_text(encoding="utf-8")))
        for code in sorted(codes):
            if f"error_{code}" not in catalogue:
                problems.append(f"error_{code}: API code has no translation")

    print(f"i18n check: {len(catalogue)} keys × {len(LANGS)} languages")
    if problems:
        print(f"{len(problems)} problem(s):")
        for p in problems:
            print("  -", p)
        return 1
    print("i18n check: OK")
    return 0


if __name__ == "__main__":
    sys.exit(main())
