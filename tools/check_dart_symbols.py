#!/usr/bin/env python3
"""Cross-file consistency checks on the Flutter sources, without a Dart SDK.

`flutter analyze` is the authority and runs in `flutter.yml`. This exists because
the sandbox has no Dart SDK, so a mistake in a `.dart` file is otherwise only
discovered after a ~3-minute CI round trip — and because the two mistakes that
actually shipped in Phases 6 and 7 were both invisible to the tools that were
supposed to catch them:

  * an apostrophe inside a single-quoted literal (now caught by check_i18n);
  * a symbol used but not declared, or declared in one file and spelled
    differently in another.

What this checks, and nothing more:

  1. **Imports resolve.** Every relative `import '...'` and `export` points at a
     file that exists.
  2. **`Key(...)` names are unique per file** (two widgets with the same key make
     a test target the wrong one).
  3. **Every `strings.get('key')` and tour `Key:` literal exists in the
     catalogue.**
  4. **Named constructor arguments exist.** When a class in this project declares
     a `const Foo({...})` constructor, a call site's `name:` arguments must be
     among the declared fields. A renamed field is otherwise only caught by the
     compiler — and in Phase 7 that meant a `DashboardData(...)` written by hand
     in a test could name a field that no longer exists.

A "used type is declared somewhere" check was written and removed: it matched
identifiers inside string literals (every `'Download'` and `'Excel'` in the
translation table), producing 380 warnings on a clean tree. A check that cries
wolf 380 times is a check nobody reads — the same judgement as check_terraform's
resource-typo false positives (D-5x). Spelling is `flutter analyze`'s job and it
runs in CI.

Exit 0 clean, 1 problems. Warnings do not fail.
"""
from __future__ import annotations

import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
APP = ROOT / "apps" / "mobile_desktop" / "lib"
TEST = ROOT / "apps" / "mobile_desktop" / "test"
CATALOGUE = ROOT / "apps" / "mobile_desktop" / "lib" / "common" / "language.dart"

problems: list[str] = []


def dart_files(*roots: pathlib.Path) -> list[pathlib.Path]:
    out: list[pathlib.Path] = []
    for root in roots:
        out.extend(sorted(root.rglob("*.dart")))
    return out


def declared_types(text: str) -> set[str]:
    """Class / enum / mixin / extension names declared in [text]."""
    return set(
        re.findall(
            r"^\s*(?:abstract\s+|final\s+|sealed\s+|base\s+|interface\s+)*"
            r"(?:class|enum|mixin|extension)\s+([A-Z][A-Za-z0-9_]*)",
            text,
            re.M,
        )
    )


def check_imports(path: pathlib.Path) -> None:
    text = path.read_text(encoding="utf-8")
    for target in re.findall(r"^\s*(?:import|export)\s+'([^']+)'", text, re.M):
        if target.startswith(("dart:", "package:")):
            continue
        resolved = (path.parent / target).resolve()
        if not resolved.exists():
            problems.append(f"{path.relative_to(ROOT)}: import '{target}' does not exist")


def check_keys(path: pathlib.Path) -> None:
    """Duplicate `Key('...')` literals inside one file.

    Two widget keys with the same name in one file is a real defect — `find.byKey`
    matches both and a tap becomes ambiguous. But it is a defect in **lib/**, where
    keys are declarations. In a **test**, naming the same key on the `expect` line
    and the `tap` line is how every test is written, and this rule used to report
    it: it flagged `kpi_report_test.dart` for referencing `kpi-export-csv` twice.
    Tests are excluded rather than special-cased per file.
    """
    if "test" in path.parts:
        return
    text = path.read_text(encoding="utf-8")
    seen: dict[str, int] = {}
    for match in re.finditer(r"Key\(\s*'([A-Za-z0-9_/-]+)'\s*\)", text):
        name = match.group(1)
        line = text.count("\n", 0, match.start()) + 1
        if name in seen:
            problems.append(
                f"{path.relative_to(ROOT)}:{line}: duplicate widget key '{name}' "
                f"(also at line {seen[name]})"
            )
        else:
            seen[name] = line


def check_localisation(path: pathlib.Path, catalogue: set[str]) -> None:
    text = path.read_text(encoding="utf-8")
    for match in re.finditer(r"\.get\(\s*'([A-Za-z0-9_]+)'", text):
        key = match.group(1)
        if key not in catalogue:
            line = text.count("\n", 0, match.start()) + 1
            problems.append(
                f"{path.relative_to(ROOT)}:{line}: strings.get('{key}') has no "
                f"catalogue entry"
            )
    for match in re.finditer(r"Key:\s*'([A-Za-z][A-Za-z0-9_]{4,})'", text):
        key = match.group(1)
        if key not in catalogue:
            line = text.count("\n", 0, match.start()) + 1
            problems.append(
                f"{path.relative_to(ROOT)}:{line}: localisation key '{key}' has "
                f"no catalogue entry"
            )



def constructor_params(files: list[pathlib.Path]) -> dict[str, set[str]]:
    """`Class` -> the named parameters of its first `const`/plain constructor."""
    out: dict[str, set[str]] = {}
    for f in files:
        text = f.read_text(encoding="utf-8")
        for m in re.finditer(
            r"class\s+([A-Z][A-Za-z0-9_]*)[^{]*\{(.*?)^\}",
            text,
            re.M | re.S,
        ):
            name, body = m.group(1), m.group(2)
            ctor = re.search(
                rf"(?:const\s+)?{name}\s*\(\s*\{{(.*?)\}}\s*\)",
                body,
                re.S,
            )
            if not ctor:
                continue
            params = set(
                re.findall(
                    r"(?:required\s+)?(?:this\.|[A-Za-z_][\w<>,? ]*\s+)"
                    r"([a-zA-Z_][A-Za-z0-9_]*)\s*[,=]",
                    ctor.group(1),
                )
            )
            params |= set(re.findall(r"this\.([a-zA-Z_][A-Za-z0-9_]*)", ctor.group(1)))
            # `super.key` forwards to the base class and is a parameter of every
            # Flutter widget constructor. Missing it reported the three widgets
            # that spell it explicitly instead of using `super.key`.
            if "super.key" in ctor.group(1):
                params.add("key")
            if params:
                out[name] = params
    return out


def check_constructor_args(path: pathlib.Path, params: dict[str, set[str]]) -> None:
    text = path.read_text(encoding="utf-8")
    for m in re.finditer(r"\b([A-Z][A-Za-z0-9_]*)\(\s*([a-z][A-Za-z0-9_]*\s*:)", text):
        cls = m.group(1)
        if cls not in params:
            continue
        # Take the argument list up to the matching close paren at depth 0.
        start = m.end() - 1
        depth = 0
        end = start
        for i in range(m.start(1), len(text)):
            if text[i] == "(":
                depth += 1
            elif text[i] == ")":
                depth -= 1
                if depth == 0:
                    end = i
                    break
        # `text[m.end(1):end]` starts at the `(` itself, so the scan begins at
        # depth 0 and each named argument sits at depth 1. Getting this backwards
        # (depth 1 / compare 0) made the check silently pass on every call site,
        # which a mutation test caught.
        call = text[m.end(1) : end]
        depth = 0
        # Named arguments at depth 1 only: a nested DTO's `body: Foo(stage: …)`
        # is not this constructor's problem (the same trap check_dart_client hit).
        names: list[str] = []
        i = 0
        while i < len(call):
            ch = call[i]
            if ch in "([{":
                depth += 1
            elif ch in ")]}":
                depth -= 1
            elif ch == ":" and depth == 1:
                head = call[:i]
                nm = re.search(r"([a-zA-Z_][A-Za-z0-9_]*)\s*$", head)
                if not nm or head.rstrip().endswith("?"):
                    i += 1
                    continue
                # A named argument is `name:` directly after `(` or `,`.
                # `DateTime(2026, 12, 7)` and `MapEntry(key, value)` are
                # positional; without this test their text is read as `12:` and
                # `value:` — which is how three phantom problems appeared.
                before = head[: nm.start()].rstrip()
                if not before.endswith(("(", ",")):
                    i += 1
                    continue
                names.append(nm.group(1))
            i += 1
        for name in names:
            if name not in params[cls]:
                line = text.count("\n", 0, m.start()) + 1
                problems.append(
                    f"{path.relative_to(ROOT)}:{line}: {cls}(...) is given "
                    f"`{name}:`, which is not a parameter of {cls}"
                )

def main() -> int:
    app_files = dart_files(APP)
    test_files = dart_files(TEST)
    if not app_files:
        print(f"no Dart files under {APP}", file=sys.stderr)
        return 1

    catalogue: set[str] = set()
    if CATALOGUE.exists():
        catalogue = set(
            re.findall(
                r"^        '([A-Za-z0-9_]+)': <GoYeLanguage, String>\{",
                CATALOGUE.read_text(encoding="utf-8"),
                re.M,
            )
        )

    params = constructor_params(app_files)
    for f in app_files + test_files:
        check_imports(f)
        check_constructor_args(f, params)
        check_keys(f)
        check_localisation(f, catalogue)

    print(
        f"dart sources: {len(app_files)} lib + {len(test_files)} test, "
        f"{len(catalogue)} catalogue keys"
    )
    if problems:
        print(f"{len(problems)} problem(s):")
        for p in problems:
            print("  -", p)
        return 1
    print("dart consistency: OK")
    return 0


if __name__ == "__main__":
    sys.exit(main())
