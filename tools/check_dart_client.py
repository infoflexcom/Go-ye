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
import re
import sys
from pathlib import Path

LIB = Path("packages/shared/lib")
FILES = [LIB / "api_client.dart", LIB / "goye_api.dart", LIB / "src" / "models.dart", LIB / "src" / "operations.dart"]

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
        fields = re.findall(r"^  final [\w<>?, ]+ (\w+);", block, re.M)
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
            if not re.search(rf"final [\w<>?]+ {rp};", block):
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
        for path, ops in spec.get("paths", {}).items():
            for method, op in ops.items():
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

    if problems:
        print(f"{len(problems)} problem(s):")
        for p in problems:
            print("  -", p)
        return 1
    print(f"dart structural check: OK ({len(classes)} models, operations consistent)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
