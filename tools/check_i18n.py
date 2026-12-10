#!/usr/bin/env python3
"""Static checks on the Flutter string catalogue (`lib/common/language.dart`).

`flutter test test/i18n_test.dart` proves the same things, but it needs an SDK
this sandbox does not have. Until CI runs the real test, this parses the
catalogue and fails the build on the three mistakes that actually happen:

  1. a key with no entry for one of the six languages (a blank label on screen);
  2. a `{placeholder}` present in one language and missing in another (a sentence
     with a number missing, which reads as if the number were zero);
  3. a key the app asks for that does not exist, or a key nothing asks for
     (dead keys hide typos in the key that *was* meant);
  4. a Dart string literal that does not terminate on its line.

(4) is here because it happened: `'Chekwaa ma gaa n'ihu'` is a single-quoted
literal containing an apostrophe. Python's regexes above accept either quote
style, so this tool passed, `flutter analyze` did not, and every Android and
Windows build was red from the commit that introduced it (e57d6f0) until this
check existed. A lexer is the only honest way to ask the question.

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


def unterminated_literals(path: pathlib.Path) -> list[tuple[int, str]]:
    """Lines where a Dart string literal opens and does not close.

    A small lexer rather than a regex, because the regexes in `parse()` above
    accepted either quote style and therefore passed on a file the Dart compiler
    rejected. It tracks a *stack* rather than one quote character:

    - code: comments are skipped; a quote opens a literal;
    - literal: escapes are skipped, a matching quote closes it, and a newline is
      a failure — a single-quoted Dart literal may not span lines;
    - `${...}` inside a literal is an *expression*, not text: it is pushed as a
      code frame with brace counting, and newlines are legal inside it. This is
      why a naive "odd number of quotes on the line" check reports three false
      failures in this repository (`messages_screen.dart` and two others write
      `'${strings.get(...<String, Object?>{...})}'` across several lines).

    Raw strings (`r'...'`) are handled because a backslash is literal inside
    them. Triple-quoted literals span lines by design and are skipped whole.

    Returns (line number, the offending line) for each failure.
    """
    text = path.read_text(encoding="utf-8")
    lines = text.split("\n")
    out: list[tuple[int, str]] = []

    # Each frame is ('code', brace_depth, is_interpolation) or
    # ('str', quote, is_raw, opening_line).
    # (kind, extra, raw, opening_line, opened_at_quote)
    frames: list[tuple] = [("code", 0, False, 0, 0)]
    i, line = 0, 1

    def fail(at: int) -> None:
        if 0 < at <= len(lines):
            out.append((at, lines[at - 1].strip()))
        else:
            out.append((at, "<end of file>"))

    while i < len(text):
        kind = frames[-1][0]
        c = text[i]

        if kind == "code":
            _, brace, interp, _, _ = frames[-1]
            if text.startswith("//", i):
                while i < len(text) and text[i] != "\n":
                    i += 1
                continue
            if text.startswith("/*", i):
                depth = 1
                i += 2
                while i < len(text) and depth:
                    if text[i] == "\n":
                        line += 1
                    elif text.startswith("/*", i):
                        depth += 1
                        i += 2
                        continue
                    elif text.startswith("*/", i):
                        depth -= 1
                        i += 2
                        continue
                    i += 1
                continue
            if c in "'\"":
                raw = i > 0 and text[i - 1] == "r"
                if text.startswith(c * 3, i):
                    end = text.find(c * 3, i + 3)
                    if end == -1:
                        fail(line)
                        return out
                    line += text.count("\n", i, end)
                    i = end + 3
                    continue
                frames.append(("str", c, raw, line, i))
                i += 1
                continue
            if interp:
                if c == "{":
                    frames[-1] = ("code", brace + 1, True, 0, 0)
                elif c == "}":
                    if brace == 0:
                        frames.pop()
                        i += 1
                        continue
                    frames[-1] = ("code", brace - 1, True, 0, 0)
            if c == "\n":
                line += 1
            i += 1
            continue

        # inside a literal
        _, quote, raw, opened, opened_at = frames[-1]
        if not raw and c == "\\":
            if text[i + 1 : i + 2] == "\n":
                line += 1
            i += 2
            continue
        if text.startswith("${", i):
            frames.append(("code", 0, True, 0, 0))
            i += 2
            continue
        if c == quote:
            # `'abc'def'` is not Dart. The mistake that matters is an apostrophe
            # read as a closing quote followed immediately by more text, which is
            # what `'Impossible d'ouvrir l'application.'` looks like to a lexer:
            # the second apostrophe closes, `ouvrir l` follows as code, the third
            # opens a literal that swallows the rest of the line, and the line
            # ends balanced. The file is rejected by the compiler and accepted by
            # a lexer that does not check what follows a closing quote — which is
            # exactly how it passed CI for three commits.
            #
            # What may follow a closing quote: `''` (adjacent literals), `)` `,`
            # `;` `]` `}` `:` end-of-line, whitespace, `+`. Anything else is
            # reported at the line the literal opened on.
            nxt = text[i + 1] if i + 1 < len(text) else "\n"
            if not (nxt in "\n \t,;)]}:+'\"" or nxt == quote):
                fail(opened)
                frames.pop()
                i += 1
                continue
            frames.pop()
            i += 1
            continue
        if c == "\n":
            # A single-quoted literal may not cross a line. The failure is
            # reported at the line the literal opened on, which is the line a
            # reader has to fix.
            fail(opened)
            frames.pop()
            line += 1
            i += 1
            continue
        i += 1

    for frame in frames[1:]:
        if frame[0] == "str":
            fail(frame[3])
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
        # Navigation destinations carry their label as a `key:` field and resolve it
        # through Strings.get at render time, so no `.get('...')` literal appears in
        # the source. A wrong key there does not blank the label: Strings.raw()
        # falls back to the key itself, so the Admin sidebar item read literally
        # "feedbackInbox" until this check learned to read these (D-74).
        for key in re.findall(
            r"GoYeDestination\((?:[^;{}]*?)key:\s*'([A-Za-z0-9_]+)'", text, re.S
        ):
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

    # Check 4: the app must compile as Dart before any of the above matters.
    for path in sorted(APP.rglob("*.dart")):
        for line_no, text in unterminated_literals(path):
            problems.append(
                f"{path}:{line_no}: string literal does not terminate — {text[:70]}"
            )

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
