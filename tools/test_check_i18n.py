#!/usr/bin/env python3
"""Tests for the lexer behind `check_i18n.py`.

Why this file exists: `unterminated_literals` passed a `language.dart` that the
Dart compiler rejected, three commits in a row. It read
`'Impossible d'ouvrir l'application'` as two adjacent literals — a line with an
even number of apostrophes ends balanced, so the whole check went green while
`flutter analyze` and every build went red. A checker nobody tests is a checker
that is wrong about the case that ships.

Run: python3 tools/test_check_i18n.py
"""

import importlib.util
import pathlib
import sys
import tempfile

ROOT = pathlib.Path(__file__).resolve().parent.parent


def load():
    spec = importlib.util.spec_from_file_location(
        "check_i18n", ROOT / "tools" / "check_i18n.py"
    )
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


CHECK = load()

# (name, dart source, should it be reported?)
CASES = [
    # --- the bug that shipped ------------------------------------------------
    ("one apostrophe", "x = 'Chekwaa ma gaa n'ihu',\n", True),
    ("two apostrophes", "x = 'Impossible d'ouvrir l'application.',\n", True),
    ("French apostrophe mid-string", "GoYeLanguage.fr: 'Quelqu'un m'a dit',\n", True),
    ("Igbo apostrophes", "'N'ime mba, a na-edeputa n'akụkụ, ka '\n", True),
    # --- things that are valid Dart and must stay quiet ----------------------
    ("plain literal", "x = 'Save and continue',\n", True == False),
    ("empty literal", "x = '',\n", False),
    ("escaped apostrophe", "x = 'it\\'s fine',\n", False),
    ("adjacent literals", "x = 'abc''def';\n", False),
    ("concatenation", "x = 'a' + 'b';\n", False),
    ("list of literals", "x = ['a', 'b'];\n", False),
    ("map entry", "'k': <GoYeLanguage, String>{\n", False),
    ("multiline interpolation", "x = '${strings.get('k', <String, Object?>{\n 'a': 1,\n})}';\n", False),
    ("string ends a line", "x = 'a '\n  'b';\n", False),
]


def run():
    problems = []
    for name, source, should_flag in CASES:
        with tempfile.NamedTemporaryFile(
            "w", suffix=".dart", delete=False, encoding="utf-8"
        ) as handle:
            handle.write(source)
            path = pathlib.Path(handle.name)
        try:
            flagged = bool(CHECK.unterminated_literals(path))
        finally:
            path.unlink()
        if flagged != should_flag:
            problems.append(
                f"{'MISSED' if should_flag else 'FALSE ALARM'}: {name} "
                f"({source!r})"
            )

    # The real catalogue must be clean: the lexer is allowed to be strict above,
    # but it is not allowed to reject the shipped file.
    real = CHECK.unterminated_literals(
        ROOT / "apps" / "mobile_desktop" / "lib" / "common" / "language.dart"
    )
    if real:
        problems.append(f"the real language.dart reports {len(real)} literal(s): {real[:3]}")

    for problem in problems:
        print("FAIL", problem)
    if problems:
        print(f"\n{len(problems)} problem(s) in the i18n lexer")
        return 1
    print(f"i18n lexer: {len(CASES)} cases + the real catalogue — OK")
    return 0


if __name__ == "__main__":
    sys.exit(run())
