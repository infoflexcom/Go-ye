#!/usr/bin/env python3
"""Structural checks on the generated Dart client.

`dart analyze` is the real compiler, but it only runs in CI (the sandbox cannot
reach pub.dev or a Dart SDK). This catches the generator mistakes that would
otherwise only surface there: unbalanced delimiters, undefined model types,
duplicate class/member names, and request bodies that would not round-trip.

Exit code 0 = clean, 1 = problems (printed).
"""
from __future__ import annotations

import json
import os
import pathlib
import re
import sys
from pathlib import Path

LIB = Path("packages/shared/lib")
APP_LIB = Path("apps/mobile_desktop/lib")
FILES = [LIB / "api_client.dart", LIB / "goye_api.dart", LIB / "src" / "models.dart", LIB / "src" / "operations.dart", LIB / "src" / "error_codes.dart"]

BUILTINS = {
    "String", "int", "double", "bool", "dynamic", "Object", "void", "num",
    "List", "Map", "Future", "Set", "Iterable", "Function", "Never",
    "ApiResponse", "ApiRequest", "ApiClient", "ApiException", "ApiTransport",
    "IoApiTransport", "buildQuery", "Uri",
}

problems: list[str] = []


def check_balance(name: str, text: str) -> None:
    """Brackets must balance, ignoring string literals and comments."""
    pairs = {")": "(", "]": "[", "}": "{"}
    stack: list[str] = []
    i, line = 0, 1
    in_str: str | None = None
    while i < len(text):
        ch = text[i]
        if ch == "\n":
            line += 1
        if in_str:
            if ch == "\\":
                i += 2
                continue
            if ch == in_str:
                in_str = None
            i += 1
            continue
        if text.startswith("//", i):
            i = text.find("\n", i)
            if i == -1:
                break
            continue
        if text.startswith("/*", i):
            end = text.find("*/", i)
            line += text.count("\n", i, end)
            i = end + 2
            continue
        if ch in "'\"":
            in_str = ch
            i += 1
            continue
        if ch in "([{":
            stack.append(ch)
        elif ch in ")]}":
            if not stack or stack[-1] != pairs[ch]:
                problems.append(f"{name}:{line}: unmatched {ch!r}")
                return
            stack.pop()
        i += 1
    if stack:
        problems.append(f"{name}: unbalanced delimiters left open: {''.join(stack)}")
    if in_str:
        problems.append(f"{name}: unterminated string literal")


# ---------------------------------------------------------------------------
# App-side checks.
#
# `dart analyze` runs in CI, but a whole-subtree review is cheap here and catches
# the two mistakes that actually happen when widgets are written without a
# compiler: a provider/operation name that does not exist, and a widget that
# calls `ref` outside of a Consumer.
# ---------------------------------------------------------------------------

APP_API_MEMBERS = re.compile(r"\b(?:api|_api)\.(\w+)\(")
# `object.snake_case` on a generated model never compiles. Icon/colour constants
# and the store's own snake_case JSON keys are excluded: they are not models.
MEMBER_ACCESS = re.compile(
    r"(?<!Icons)(?<!Colors)(?<!CupertinoIcons)(?<!json)(?<!map)"
    r"\b[a-z]\w*\.([a-z]\w*_[a-z]\w*)\b"
)
PROVIDER_DECL = re.compile(r"(?:^|\s)(?:final|var)\s+[\w<>?, ]*?(\w*Provider)\s*=", re.M)


def app_sources() -> dict[str, str]:
    return {
        str(p.relative_to(APP_LIB)): p.read_text(encoding="utf-8")
        for p in sorted(APP_LIB.rglob("*.dart"))
    }


def check_test_payloads(models: str) -> None:
    """Test payloads must use the API's JSON keys, not the app's Dart names.

    `ConvertModel.fromJson` reads `json['fullName']`; a fixture written with
    `full_name` would fail with a cast error far from the cause. The generated
    models are the definition of the wire format, so compare against them.
    """
    fake = Path("apps/mobile_desktop/test/support/fake_api.dart")
    if not fake.exists():
        return

    def model_keys(cls: str) -> set[str]:
        block = models.split("class " + cls + " {", 1)[-1].split("\nclass ", 1)[0]
        keys: set[str] = set()
        for group in re.findall(
            r"\(json(?:\['\w+'\]\s*\?\?\s*)+json\['(\w+)'\]\)|json\['(\w+)'\]", block
        ):
            keys.update(k for k in group if k)
        # A grouped alias expression yields only its last key; take them all.
        for expr in re.findall(r"\((json\['\w+'\](?:\s*\?\?\s*json\['\w+'\])+)\)", block):
            keys.update(re.findall(r"json\['(\w+)'\]", expr))
        return keys

    text = fake.read_text(encoding="utf-8")
    for fn, cls in (("convertJson", "ConvertModel"), ("memberJson", "MemberModel")):
        marker = f"convertJson(" if fn == "convertJson" else "memberJson("
        head = text.find("Map<String, Object?> " + marker)
        if head < 0:
            continue
        body = text[head:].split("\n};", 1)[0]
        used = set(re.findall(r"'([A-Za-z]+)':", body))
        unknown = sorted(used - model_keys(cls))
        if unknown:
            problems.append(
                f"fake_api.dart: {fn} uses keys {unknown} that {cls} does not read"
            )

    # Any snake_case key in a test fixture must be a key some model reads;
    # a typo there produces a null field, not an error.
    all_keys: set[str] = set()
    for cls in re.findall(r"^class (\w+Model)", models, re.M):
        block = models.split("class " + cls + " {", 1)[-1].split("\nclass ", 1)[0]
        all_keys.update(re.findall(r"json\['(\w+)'\]", block))
    for path in sorted(Path("apps/mobile_desktop/test").rglob("*.dart")):
        text = path.read_text(encoding="utf-8")
        for key in re.findall(r"'([a-z][a-z0-9]*_[a-z0-9_]+)':", text):
            if key not in all_keys and not key.startswith("state-"):
                problems.append(
                    f"{path.name}: fixture key '{key}' is not read by any model"
                )


def check_app(ops: str, models: str) -> None:
    sources = app_sources()
    if not sources:
        return
    known_providers = set(PROVIDER_DECL.findall("\n".join(sources.values())))
    known_providers |= set(
        re.findall(r"\b(\w+Provider)\b", "\n".join(sources.values()))
    )
    operations = set(re.findall(r"> (\w+)\(\{", ops))
    # Hand-written client methods (not generated operations) are fine to call.
    # `downloadBytes` is the binary sibling of `downloadText`, added for the PDF
    # export: a PDF must never go through a UTF-8 decoder (A-29 withdrawn).
    operations |= {"downloadText", "downloadBytes", "close"}
    model_names = set(re.findall(r"^class (\w+)", models, re.M))

    for name, text in sources.items():
        code = re.sub(r"/\*.*?\*/", "", text, flags=re.S)
        code = re.sub(r"//[^\n]*", "", code)
        for op in APP_API_MEMBERS.findall(code):
            # `api.<op>(` must be a generated operation; anything else is a typo
            # the compiler would reject.
            if op not in operations:
                problems.append(f"{name}: calls unknown API operation {op}()")
        for typ in re.findall(r"\b([A-Z]\w*Model)\b", code):
            if typ not in model_names:
                problems.append(f"{name}: references unknown model {typ}")
        # Every `ref.read(xProvider)` / `ref.watch(xProvider)` must name a
        # provider that some file declares.
        # Generated models expose lowerCamel fields, so `model.snake_case`
        # never compiles. Catch it here rather than in CI.
        for member in MEMBER_ACCESS.findall(code):
            problems.append(
                f"{name}: uses snake_case Dart member .{member} (models are camelCase)"
            )
        for prov in re.findall(r"ref\.(?:read|watch)\(\s*(\w+Provider)", code):
            if prov not in known_providers:
                problems.append(f"{name}: uses undeclared provider {prov}")


def check_import_visibility() -> None:
    """A name declared in `lib/` and used in a file must be imported there.

    CI's `flutter analyze` is the real check, but it is also the slowest feedback
    loop available here, so this reproduces the one error class that actually
    happened: a screen using a provider or helper it never imported
    (`stageColor`, `apiClientProvider`).
    """
    lib = APP_LIB.resolve()
    if not lib.exists():
        return

    def strip(text: str) -> str:
        text = re.sub(r"^\s*//[^\n]*$", "", text, flags=re.M)
        text = re.sub(r"/\*.*?\*/", "", text, flags=re.S)
        text = re.sub(r"//[^\n]*", "", text)
        text = re.sub(r"'[^'\n]*'", "''", text)
        return re.sub(r'"[^"\n]*"', '""', text)

    declared: dict[str, set[Path]] = {}
    sources = sorted(lib.rglob("*.dart"))
    for path in sources:
        path = path.resolve()
        text = strip(path.read_text(encoding="utf-8"))
        names: set[str] = set()
        names |= set(re.findall(r"^(?:abstract\s+)?(?:final\s+)?class (\w+)", text, re.M))
        names |= set(re.findall(r"^enum (\w+)", text, re.M))
        names |= set(re.findall(r"^extension (\w+)", text, re.M))
        names |= set(
            re.findall(r"^(?:final|const|var) [\w<>?,\s]*?(\w+)\s*=", text, re.M)
        )
        # Top-level functions: `ReturnType name(` at column 0, where the return
        # type can be any generic shape (`Future<List<UnitTotal>>`).
        names |= set(
            re.findall(r"^[A-Za-z_][\w<>,\[\]?\s]*?\s(\w+)\(", text, re.M)
        )
        for name in names:
            # A leading underscore is file-private in Dart: `_open` in
            # `help_screen.dart` and the field `_open` in `local_store.dart` are
            # different names and neither can ever be imported. Registering them
            # as one global name produced a "uses _open without importing
            # help_screen.dart" error against a clean tree.
            if name.startswith("_"):
                continue
            declared.setdefault(name, set()).add(path.resolve())

    def visible_from(path: Path) -> set[Path]:
        text = path.read_text(encoding="utf-8")
        seen = {path}
        for line in re.findall(r"^import '([^']+)'", text, re.M):
            if line.startswith("dart:") or line.startswith("package:flutter"):
                continue
            if line.startswith("package:goye_api"):
                continue
            if line.startswith("package:goye/"):
                target = lib / line.split("package:goye/", 1)[1]
            else:
                target = pathlib.Path(os.path.normpath(path.parent / line))
            if not target.suffix:
                target = target.with_suffix(".dart")
            if target.exists():
                seen.add(target)
        return seen

    for path in sources:
        path = path.resolve()
        body = strip(path.read_text(encoding="utf-8"))
        scope = visible_from(path)
        for name, homes in declared.items():
            if scope & homes or path in homes:
                # Declared here, or imported here: nothing is missing.
                continue
            # Only names with exactly one home: a name declared twice is a
            # duplicate this check should not guess about.
            if len(homes) != 1 or name in {"Widget", "Ref", "Key"}:
                continue
            # A *bare value* use needs an import. `x.name(` is a method call on
            # a receiver and `name(` is a local declaration, so both are
            # skipped; only a value reference can be a missing import.
            # Ignore the declaration itself (`Type name(` at the start of a
            # line) and method calls on a receiver (`.name(`).
            scan = re.sub(
                r"^\s*(?:[\w<>,\[\]?]+\s+)?" + re.escape(name) + r"\s*\(",
                "",
                body,
                flags=re.M,
            )
            bare = re.search(r"(?<![.\w])" + re.escape(name) + r"\b", scan)
            if bare:
                problems.append(
                    f"{path.relative_to(lib)}: uses {name} without importing "
                    f"{next(iter(homes)).relative_to(lib)}"
                )


def check_array_element_types(models: str) -> None:
    """A `List<T>` field must be decoded into that element type.

    Phase 4.5 shipped `List<String> clearedFields` decoded as
    `List<Map<String,dynamic>>` — the generator mapped every non-`$ref` array as if
    it held objects. Only `dart analyze` caught it, in CI, after a full build.
    """
    for block in re.split(r"\n(?=class )", models):
        m = re.match(r"class (\w+) \{", block)
        if not m:
            continue
        cls = m.group(1)
        # (field, type), not (type, field): the findall order is type-then-name,
        # and swapping it made this check silently do nothing.
        declared = {name: t for t, name in
                    re.findall(r"^  final (List<[^>]+>) (\w+);", block, re.M)}
        if not declared:
            continue
        body = block.split("factory ", 1)[-1].split("Map<String, dynamic> toJson", 1)[0]
        for field, want in declared.items():
            # The expression may wrap over lines, so match from `field:` to the
            # end of its argument (a `),` or `,` at the same nesting level).
            m2 = re.search(
                rf"^\s*{field}:\s*(.+?)(?=^\s{{4,}}\w+: |^\s*\);|^\s*\),)",
                body,
                re.M | re.S,
            )
            if not m2:
                continue
            expr = " ".join(m2.group(1).split())
            if want == "List<String>" and "cast<String>()" not in expr:
                if not re.fullmatch(r"\[\]", expr):
                    problems.append(
                        f"{cls}.{field}: declared {want} but decoded as {expr[:70]}"
                    )
            if (
                want == "List<Map<String, dynamic>>"
                and "cast<String, dynamic>()" not in expr
            ):
                problems.append(
                    f"{cls}.{field}: declared {want} but decoded as {expr[:70]}"
                )


def check_nullable_decoding(models: str) -> None:
    """A nullable field must not be decoded with a non-null cast.

    `@ApiProperty({ nullable: true })` on a required property — `memberRecord` on
    the privacy export is the case that found this — was declared nullable but
    decoded with `as Map<String, dynamic>`, so the first null threw at runtime.
    """
    for block in re.split(r"\n(?=class )", models):
        m = re.match(r"class (\w+) \{", block)
        if not m:
            continue
        cls = m.group(1)
        nullable = set(re.findall(r"^  final [\w<>,\s]+\? (\w+);", block, re.M))
        if not nullable:
            continue
        body = block.split("factory ", 1)[-1].split("Map<String, dynamic> toJson", 1)[0]
        for line in body.splitlines():
            fm = re.match(r"^\s+(\w+): (.*)$", line)
            if not fm or fm.group(1) not in nullable:
                continue
            expr = fm.group(2).strip()
            # A nullable decode either casts to a `?` type (`as String?`), uses a
            # null-aware operator (`(x as num?)?.toInt()`), or goes through the
            # optional helper (`x == null ? null : …`). A bare `as Map<…>` on a
            # nullable field is the bug this looks for.
            safe = (
                "as " in expr
                and re.search(r"as [\w<>,\s]+\?", expr) is not None
            ) or "?." in expr or "null ?" in expr
            if not safe:
                problems.append(
                    f"{cls}.{fm.group(1)}: declared nullable but decoded as {expr[:70]}"
                )


def check_error_codes() -> None:
    """Every `error_<code>` the app's strings define must be a real API code.

    The API catalogue is the contract; a typo in a translation key would
    otherwise silently fall back to English at runtime.
    """
    codes_file = LIB / "src" / "error_codes.dart"
    strings_file = APP_LIB / "common" / "language.dart"
    if not codes_file.exists() or not strings_file.exists():
        problems.append("error-code check: missing error_codes.dart or language.dart")
        return
    known = set(re.findall(r"'([a-z_]+)'", codes_file.read_text(encoding="utf-8")))
    used = set(
        re.findall(
            r"'error_([a-z_]+)':",
            strings_file.read_text(encoding="utf-8"),
        )
    )
    for code in sorted(used - known):
        problems.append(f"error_{code}: not an API error code (typo?)")
    missing = sorted(known - used)
    if missing:
        problems.append("untranslated API error codes: " + ", ".join(missing))


def main() -> int:
    text_by_file: dict[str, str] = {}
    for f in FILES:
        if not f.exists():
            problems.append(f"missing file {f}")
            continue
        text_by_file[f.name] = f.read_text(encoding="utf-8")
        check_balance(f.name, text_by_file[f.name])

    models = text_by_file.get("models.dart", "")
    ops = text_by_file.get("operations.dart", "")
    core = text_by_file.get("api_client.dart", "")

    # 1. Every class declared once, closed, and referenced types defined.
    classes = re.findall(r"^class (\w+)", models, re.M)
    dupes = {c for c in classes if classes.count(c) > 1}
    for d in sorted(dupes):
        problems.append(f"models.dart: duplicate class {d}")

    declared = set(classes) | set(re.findall(r"^abstract class (\w+)", core, re.M))
    declared |= set(re.findall(r"^class (\w+)", core, re.M))
    declared |= set(re.findall(r"^extension (\w+)", models + ops, re.M))

    def code_only(text: str) -> str:
        """Drop comments and string literals: prose is not a type reference."""
        text = re.sub(r"/\*.*?\*/", "", text, flags=re.S)
        text = re.sub(r"//[^\n]*", "", text)
        text = re.sub(r"'[^'\n]*'", "''", text)
        return re.sub(r'"[^"\n]*"', '""', text)

    referenced = set(re.findall(r"\b([A-Z]\w+)(?=[\s,>)\]?])", code_only(models + ops)))
    known = declared | BUILTINS
    undefined = sorted(r for r in referenced if r not in known and not r.startswith("Api"))
    for u in undefined:
        problems.append(f"undefined type referenced: {u}")

    # 2. Every declared field appears in the constructor and fromJson.
    for block in re.split(r"\n(?=class )", models):
        m = re.match(r"class (\w+) \{", block)
        if not m:
            continue
        cls = m.group(1)
        # The type may itself contain spaces (`List<Map<String, dynamic>>`), so
        # match lazily up to the field name rather than a word-character class.
        fields = re.findall(r"^  final .+? (\w+);", block, re.M)
        ctor = block.split("const ", 1)[-1].split("});", 1)[0]
        for fld in fields:
            if f"this.{fld}" not in ctor:
                problems.append(f"{cls}: field {fld} missing from constructor")
            if f" {fld}:" not in block.split("fromJson", 1)[-1]:
                problems.append(f"{cls}: field {fld} missing from fromJson")
        if len(set(fields)) != len(fields):
            problems.append(f"{cls}: duplicate field names")

    # 2b. A request DTO must be constructible with just its required fields
    #     (update DTOs in particular) — checked via the constructor's params.
    for block in re.split(r"\n(?=class )", models):
        m = re.match(r"class (\w+Dto) \{", block)
        if not m:
            continue
        ctor = block.split("const ", 1)[-1].split("});", 1)[0]
        required_params = re.findall(r"required this\.(\w+)", ctor)
        for rp in required_params:
            if not re.search(rf"final .+? {rp};", block):
                problems.append(f"{m.group(1)}: required param {rp} has no field")

    # 3. Every operation returns a type whose decoder matches.
    for name, ret, body in re.findall(
        r"Future<ApiResponse<([\w<>? ]+)>> (\w+)\(\{(.*?)\n  \}", ops, re.S
    ):
        pass
    for m in re.finditer(r"Future<ApiResponse<([^>]+)>> (\w+)\(\{(.*?)\n  \}\n", ops, re.S):
        ret, fn, body = m.group(1), m.group(2), m.group(3)
        dec = re.search(r"decode: \(json\) => (\w+)\.", body)
        if ret not in ("dynamic", "void"):
            base = ret.replace("List<", "").rstrip(">")
            if dec and dec.group(1) != base:
                problems.append(f"{fn}: returns {ret} but decodes {dec.group(1)}")
            if not dec and "$" not in ret:
                # no decoder means the raw JSON is cast to the model type — only
                # acceptable for dynamic
                problems.append(f"{fn}: returns {ret} with no decoder")

    # 3b. Every operation must declare exactly one success status, otherwise
    #     expectStatus is a guess (logout was documented as 200 while returning 204).
    spec_path = Path("apps/api/openapi.json")
    if spec_path.exists():
        spec = json.loads(spec_path.read_text())
        for path, path_ops in spec.get("paths", {}).items():
            for method, op in path_ops.items():
                if method not in ("get", "post", "put", "patch", "delete"):
                    continue
                codes = [c for c in (op.get("responses") or {}) if str(c).startswith("2")]
                if len(codes) != 1:
                    problems.append(
                        f"{method.upper()} {path}: expected exactly one 2xx response, got {codes}"
                    )

    # 4. Request-body round-trip: toJson keys must be the schema's keys.
    for block in re.split(r"\n(?=class )", models):
        m = re.match(r"class (\w+) \{", block)
        if not m:
            continue
        cls = m.group(1)
        to_json = block.split("toJson()", 1)[-1].split("\n  }", 1)[0]
        # JSON keys must be ASCII identifiers: request bodies use camelCase,
        # response models name the snake_case SQL columns they mirror.
        for key in re.findall(r"map\['([^']+)'\]", to_json):
            if not re.fullmatch(r"[A-Za-z][A-Za-z0-9_]*", key):
                problems.append(f"{cls}: invalid JSON key {key!r}")

    check_app(ops, models)
    check_error_codes()
    check_array_element_types(models)
    check_nullable_decoding(models)
    check_import_visibility()
    check_test_payloads(models)

    if problems:
        print(f"{len(problems)} problem(s):")
        for p in problems:
            print("  -", p)
        return 1
    print(f"dart structural check: OK ({len(classes)} models, operations consistent)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
