#!/usr/bin/env python3
"""Generate a typed Dart API client from apps/api/openapi.json.

The source of truth is the OpenAPI document the NestJS app emits about itself
(`npm run openapi` in apps/api), so the client can never describe an endpoint the
server does not serve.

Why a local generator: openapi-generator-cli needs a JVM and pub.dev access, and
neither exists in the build sandbox. This emits the same product — typed request
models plus one method per operation — with **zero third-party dependencies** (no
`http`, no `json_annotation`), so `dart analyze` can prove it compiles anywhere.

Usage:
    python3 tools/gen_dart_client.py
    python3 tools/gen_dart_client.py --spec apps/api/openapi.json --out packages/shared/lib
"""
from __future__ import annotations

import argparse
import json
import re
from pathlib import Path

DART_RESERVED = {
    "class", "for", "if", "in", "is", "new", "null", "var", "void", "while",
    "switch", "case", "default", "return", "final", "const", "static", "this",
    "super", "extends", "implements", "with", "try", "catch", "throw", "else",
    "do", "break", "continue", "enum", "import", "export", "library", "part",
    "typedef", "assert", "rethrow", "async", "await", "yield", "operator", "when",
}

TYPE_MAP = {
    "string": "String",
    "integer": "int",
    "number": "double",
    "boolean": "bool",
    "object": "Map<String, dynamic>",
}


# ---------------------------------------------------------------------------
# Request bodies the API actually validates.
#
# Why a table: `swagger-cli` (used by `nest build`) parses DTOs statically and
# cannot see `PartialType(...)` or the controller's parameter types, so an update
# DTO is described as if every field were mandatory. The server uses
# `ValidationPipe({ whitelist: true })`, which drops unknown keys, so sending a
# field the route does not accept is harmless anyway — these tables keep the
# generated Dart honest about what is required and what the JSON key is.
# Response models are *not* listed here: they mirror the SQL columns.
# ---------------------------------------------------------------------------
# Response-model key aliases beyond camelCase/snake_case. `UnitStatsModel.unitId`
# is the one case where the SQL column is simply `id`: older servers return that
# bare `id`, newer ones alias it to `unit_id`, and the client must read both or a
# unit tap silently fails to parse (the Abuja Region bug, 2026-12-30).
MODEL_ALIASES: dict[str, dict[str, list[str]]] = {
    "UnitStatsModel": {"unitId": ["unitId", "unit_id", "id"]},
}

REQUEST_KEYS: dict[str, dict] = {
    "CreateConvertDto": {
        "keys": [
            "fullName", "phone", "gender", "ageRange", "address", "decisionDate",
            "language", "notes", "consentGiven", "ownerOrgUnitId",
            "assignedParishId", "assignedFollowupUserId", "clientUuid",
        ],
        "required": ["fullName", "consentGiven", "ownerOrgUnitId"],
    },
    "UpdateConvertDto": {
        "keys": [
            "fullName", "phone", "gender", "ageRange", "address", "decisionDate",
            "language", "notes", "stage", "status",
        ],
        "required": [],
    },
    "CreateMemberDto": {
        "keys": [
            "fullName", "phone", "email", "gender", "dateOfBirth", "address",
            "maritalStatus", "department", "dateJoined", "orgUnitId", "clientUuid",
        ],
        "required": ["fullName", "orgUnitId"],
    },
    "UpdateMemberDto": {
        "keys": [
            "fullName", "phone", "email", "gender", "dateOfBirth", "address",
            "maritalStatus", "department", "dateJoined", "isActive",
        ],
        "required": [],
    },
    "PromoteConvertDto": {"keys": ["department", "maritalStatus"], "required": []},
    "CreateOrgUnitDto": {
        "keys": [
            "level", "name", "code", "parentId", "address", "lat", "lng",
            "leaderName", "leaderPhone",
        ],
        "required": ["level", "name"],
    },
    "UpdateOrgUnitDto": {
        "keys": [
            "name", "code", "address", "lat", "lng", "leaderName", "leaderPhone",
            "isActive",
        ],
        "required": [],
    },
    "MoveOrgUnitDto": {"keys": ["parentId"], "required": ["parentId"]},
    "CreateUserDto": {
        "keys": ["name", "phone", "email", "role", "orgUnitId", "language", "password"],
        "required": ["name", "role"],
    },
    "UpdateUserDto": {
        "keys": ["name", "phone", "email", "role", "orgUnitId", "language", "password", "isActive"],
        "required": [],
    },
}


def snake(name: str) -> str:
    """SQL columns are snake_case; Dart fields are camelCase."""
    return re.sub(r"_([a-z0-9])", lambda m: m.group(1).upper(), name)


def camel(name: str) -> str:
    parts = re.split(r"[_\-\s]+", name)
    out = snake(parts[0])
    out += "".join(p[:1].upper() + p[1:] for p in parts[1:])
    return out + "_" if out in DART_RESERVED else out


def _lower_first(name: str) -> str:
    """`AuthControllerLogin` -> `authControllerLogin`."""
    return name[:1].lower() + name[1:] if name else name


def pascal(name: str) -> str:
    spaced = re.sub(r"(?<=[a-z0-9])(?=[A-Z])", " ", name)
    out = "".join(p[:1].upper() + p[1:] for p in re.split(r"[_\-\s]+", spaced) if p)
    return out or "Value"


def ref_name(ref: str) -> str:
    return pascal(ref.rsplit("/", 1)[-1])


def is_nullable(schema: dict | None, required: bool) -> bool:
    """A field is nullable if it is optional, or required-but-`nullable: true`.

    `@ApiProperty({ nullable: true })` on a required property means the key is
    always present but may hold null (a convert with no member record). Treating
    it as non-nullable made `fromJson` cast null to Map<String, dynamic> and throw
    at runtime — the app showed an error where it should have shown "no member
    record yet" (found by the privacy sheet test, CI).
    """
    schema = schema or {}
    return (not required) or bool(schema.get("nullable"))


def dart_type(schema: dict | None, required: bool = True) -> str:
    schema = schema or {}
    # `nullable: true` on a required property (e.g. `remaining: number | null`)
    # means the key is always present but may hold null. Without this the model
    # types it non-nullable and fromJson throws on the first null the API sends.
    if is_nullable(schema, required):
        required = False
    if "$ref" in schema:
        base = ref_name(schema["$ref"])
    elif "enum" in schema and schema.get("type") in (None, "boolean"):
        # `@IsIn([true])` emits `enum: [true]` with no type; the value is a bool.
        base = "bool"
    elif schema.get("type") == "array":
        base = f"List<{dart_type(schema.get('items'), True)}>"
    elif "enum" in schema:
        base = "String"
    else:
        base = TYPE_MAP.get(schema.get("type", ""), "dynamic")
    return base if required else f"{base}?"


def is_plain(schema: dict) -> bool:
    """True when the JSON value maps straight onto the Dart value."""
    return "$ref" not in schema and not (
        schema.get("type") == "array" and "$ref" in (schema.get("items") or {})
    )


def from_json_expr(spec: dict, src: str, required: bool = False) -> str:
    """Non-required fields stay nullable, so the fallback is always `null`."""
    if not required:
        return from_json_opt_expr(spec, src)
    if "$ref" in spec:
        t = ref_name(spec["$ref"])
        return f"{t}.fromJson({src} as Map<String, dynamic>)"
    if spec.get("type") == "integer":
        return f"({src} as num).toInt()"
    if spec.get("type") == "number":
        return f"({src} as num).toDouble()"
    if spec.get("type") == "boolean":
        return f"{src} as bool"
    if spec.get("type") == "string":
        return f"{src} as String"
    if spec.get("type") == "array":
        inner = spec.get("items") or {}
        if "$ref" in inner:
            t = ref_name(inner["$ref"])
            return (
                f"({src} as List<dynamic>)"
                f".map((e) => {t}.fromJson(e as Map<String, dynamic>)).toList()"
            )
        inner_type = inner.get("type")
        if inner_type in ("string", "integer", "number", "boolean"):
            # A scalar array (`string[]`) is a straight cast; mapping it as a Map
            # produced `List<Map<String,dynamic>>` where `List<String>` was
            # declared, which `dart analyze` rejected (CI, Phase 4.5).
            scalar = {"string": "String", "integer": "int", "number": "double",
                      "boolean": "bool"}[inner_type]
            return f"({src} as List<dynamic>).cast<{scalar}>()"
        # Array of free-form objects (e.g. the CSV import's per-row errors).
        # The field is typed `List<Map<String, dynamic>>`, so the raw list has
        # to be converted — `dart analyze` rejects the bare cast.
        return (
            f"({src} as List<dynamic>)"
            f".map((e) => (e as Map).cast<String, dynamic>()).toList()"
        )
    return f"{src} as Map<String, dynamic>"


def from_json_opt_expr(spec: dict, src: str) -> str:
    if "$ref" in spec:
        t = ref_name(spec["$ref"])
        return f"{src} == null ? null : {t}.fromJson({src} as Map<String, dynamic>)"
    if spec.get("type") == "array":
        inner = spec.get("items") or {}
        if "$ref" in inner:
            t = ref_name(inner["$ref"])
            return (
                f"({src} as List<dynamic>?)"
                f"?.map((e) => {t}.fromJson(e as Map<String, dynamic>)).toList()"
            )
        return (
            f"({src} as List<dynamic>?)"
            f"?.map((e) => (e as Map).cast<String, dynamic>()).toList()"
        )
    if spec.get("type") == "object":
        return f"{src} as Map<String, dynamic>?"
    if spec.get("type") == "number":
        return f"({src} as num?)?.toDouble()"
    if spec.get("type") == "integer":
        return f"({src} as num?)?.toInt()"
    if spec.get("type") == "number":
        return f"({src} as num?)?.toDouble()"
    if spec.get("type") == "boolean":
        return f"{src} as bool?"
    if spec.get("type") == "string":
        return f"{src} as String?"
    return f"{src} as Map<String, dynamic>?"


def to_json_expr(spec: dict, value: str, required: bool = False) -> str:
    """Encode a field for the wire.

    Required fields are non-nullable, so they are written unconditionally and
    need no `!` — `dart analyze` rejects both `if (x != null)` on a non-nullable
    and a needless `!`, and CI treats warnings as errors.
    """
    bang = "" if required else "!"
    if "$ref" in spec:
        return f"{value}{bang}.toJson()"
    if spec.get("type") == "array" and "$ref" in (spec.get("items") or {}):
        return f"{value}{bang}.map((e) => e.toJson()).toList()"
    return value


def render_model(name: str, schema: dict) -> str:
    props: dict = schema.get("properties") or {}
    # A *Dto is a request body: the WireFormat map at the end of this file decides
    # which JSON keys it actually carries (response models name every field).
    keys = REQUEST_KEYS.get(pascal(name), {})
    # A request body follows its table; a response model follows its own schema.
    required: set = set(keys["required"] if keys else (schema.get("required") or []))
    cls = pascal(name)
    out = [f"/// `{name}` from the OpenAPI schema.", f"class {cls} {{"]

    if not props:
        out.append("  final Map<String, dynamic> raw;")
    for prop, spec in props.items():
        out.append(f"  final {dart_type(spec, prop in required)} {camel(prop)};")
    out.append("")

    out.append(f"  const {cls}({{")
    if not props:
        out.append("    this.raw = const <String, dynamic>{},")
    for prop in props:
        prefix = "required this." if prop in required else "this."
        out.append(f"    {prefix}{camel(prop)},")
    out.append("  });")
    out.append("")

    out.append("  factory " + cls + ".fromJson(Map<String, dynamic> json) {")
    if not props:
        out.append(f"    return {cls}(raw: json);")
    else:
        out.append("    return " + cls + "(")
        for prop, spec in props.items():
            json_src = "json['" + prop + "']"
            # SQL rows reach the wire under their column names (`full_name`),
            # while DTOs and computed aliases use camelCase (`totalConverts`).
            # Both spellings are read so a model can never silently arrive
            # empty because the two halves of the API disagreed — that bug
            # reads as "the app has no data" and is expensive to chase.
            aliases = [prop]
            snake_prop = re.sub(r"([A-Z])", lambda m: "_" + m.group(1).lower(), prop)
            if snake_prop != prop:
                aliases.append(snake_prop)
            camel_prop = camel(prop)
            if camel_prop != prop:
                aliases.append(camel_prop)
            for extra in MODEL_ALIASES.get(cls, {}).get(prop, []):
                if extra not in aliases:
                    aliases.append(extra)
            if len(aliases) == 1:
                src_expr = json_src
            else:
                parts = " ?? ".join("json['" + a + "']" for a in aliases)
                src_expr = "(" + parts + ")"
            out.append(
                "      " + camel(prop) + ": "
                + from_json_expr(spec, src_expr, not is_nullable(spec, prop in required))
                + ","
            )
        out.append("    );")
    out.append("  }")
    out.append("")

    out.append("  Map<String, dynamic> toJson() {")
    if not props:
        out.append("    return raw;")
    else:
        out.append("    final map = <String, dynamic>{};")
        for prop, spec in props.items():
            if keys and prop not in keys["keys"]:
                continue
            v = camel(prop)
            if prop in required:
                out.append(
                    "    map['" + prop + "'] = " + to_json_expr(spec, v, True) + ";"
                )
            else:
                out.append(
                    "    if (" + v + " != null) map['" + prop + "'] = "
                    + to_json_expr(spec, v) + ";"
                )
        out.append("    return map;")
    out.append("  }")
    out.append("")
    if props:
        out.append("  " + cls + " copyWith({")
        for prop in props:
            out.append(f"    {dart_type(props[prop], False)} {camel(prop)},")
        out.append("  }) {")
        out.append("    return " + cls + "(")
        for prop in props:
            v = camel(prop)
            out.append(f"      {v}: {v} ?? this.{v},")
        out.append("    );")
        out.append("  }")
        out.append("")
    out.append("  static List<" + cls + "> listFromJson(dynamic json) =>")
    out.append("      (json as List<dynamic>? ?? const <dynamic>[])")
    out.append(f"          .map((e) => {cls}.fromJson(e as Map<String, dynamic>))")
    out.append("          .toList();")
    out.append("}")
    return "\n".join(out)


def response_schema(op: dict) -> dict | None:
    responses = op.get("responses") or {}
    for code in ("200", "201", "202"):
        content = (responses.get(code) or {}).get("content") or {}
        spec = (content.get("application/json") or {}).get("schema")
        if spec:
            return spec
    return None


def response_type(op: dict) -> str:
    spec = response_schema(op)
    return dart_type(spec, True) if spec else "dynamic"


def decode_expr(spec: dict | None) -> str | None:
    """Closure that turns raw JSON into the promised Dart type, or None."""
    if not spec or "$ref" not in spec and spec.get("type") != "array":
        return None
    if "$ref" in spec:
        t = ref_name(spec["$ref"])
        return f"(json) => {t}.fromJson(json as Map<String, dynamic>)"
    inner = spec.get("items") or {}
    if "$ref" in inner:
        t = ref_name(inner["$ref"])
        return f"(json) => {t}.listFromJson(json)"
    return None


def success_code(op: dict) -> int | None:
    """The status the route actually returns.

    Checked in ascending order: a handler marked @HttpCode(204) has only a 204
    (an @ApiOkResponse would otherwise add a misleading 200 alongside it).
    """
    for code in ("200", "201", "202", "204"):
        if code in (op.get("responses") or {}):
            return int(code)
    return None


def render_op(path: str, method: str, op: dict) -> str:
    op_id = op.get("operationId") or method + "".join(pascal(p) for p in path.split("/") if p)
    # NestJS operationIds are `ControllerName_methodName`. The Dart-facing name
    # is lowerCamel (`authControllerLogin`), because Dart lint and this project's
    # style keep method names lowerCamel. Only the first letter changes, so the
    # mapping stays mechanical and predictable.
    fn = _lower_first(camel(op_id))
    summary = (op.get("summary") or f"{method.upper()} {path}").replace("\n", " ")

    params = [p for p in op.get("parameters") or [] if p.get("in") in ("path", "query")]
    content = (op.get("requestBody") or {}).get("content") or {}
    json_spec = (content.get("application/json") or {}).get("schema")
    json_props = (json_spec or {}).get("properties") or {}
    # The member CSV import is the one route whose body is *text*: it accepts a
    # multipart upload from browsers and a JSON `{csv: "..."}` from our clients.
    # Both map to one Dart parameter, `file`, carrying the CSV text.
    csv_import = "csv" in json_props and "$ref" not in (json_spec or {})
    body_spec = None if csv_import else json_spec
    multipart = None if (body_spec or csv_import) else (
        (content.get("multipart/form-data") or {}).get("schema")
    )

    args = []
    path_fmt = path
    for prm in params:
        is_required = bool(prm.get("required"))
        if prm["in"] == "path":
            is_required = True
        prefix = "required " if is_required else ""
        where = "path" if prm["in"] == "path" else "query"
        if prm["in"] == "path":
            path_fmt = path_fmt.replace("{" + prm["name"] + "}", f"${camel(prm['name'])}")
        args.append(
            "    " + prefix + dart_type(prm.get("schema"), is_required) + " "
            + camel(prm["name"]) + ", // " + where
        )
    if body_spec:
        args.append(f"    required {dart_type(body_spec, True)} body,")
    elif csv_import:
        args.append("    required String file, // CSV text (`csv` field)")
    elif multipart:
        props = (multipart.get("properties") or {})
        if "file" in props:
            args.append("    required String file, // multipart field `file`")

    rt = response_type(op)
    out = [f"  /// {summary}", f"  Future<ApiResponse<{rt}>> {fn}({{"]
    out.extend(args)
    out.append("    String? bearerToken,")
    out.append("  }) {")

    # query params
    query_lines = []
    for prm in params:
        if prm["in"] == "query":
            n = camel(prm["name"])
            query_lines.append(f"        '{prm['name']}': {n}?.toString(),")
    q = "null"
    if query_lines:
        q = "buildQuery(<String, String?>{\n" + "\n".join(query_lines) + "\n      })"

    if body_spec:
        body_expr = "body.toJson()"
    elif csv_import:
        # The API's import route reads the raw body as CSV when no uploaded file
        # is present, so the client sends the text as JSON `{csv: ...}` — one
        # transport for every client, and no multipart encoder in the app.
        body_expr = "{'csv': file}"
    else:
        body_expr = "null"

    code = success_code(op)
    rt_spec = response_schema(op)
    decoder = decode_expr(rt_spec)

    out.append("    return call<" + rt + ">((")
    out.append("      String baseUrl,")
    out.append("      Map<String, String> headers,")
    out.append("    ) => ApiRequest(")
    out.append(f"      method: '{method.upper()}',")
    out.append(f"      url: '{path_fmt}',")
    out.append("      baseUrl: baseUrl,")
    out.append("      headers: headers,")
    out.append(f"      query: {q},")
    out.append(f"      body: {body_expr},")
    if multipart and not body_spec:
        out[-1] = f"      body: {body_expr},"
        out.append("      // JSON body: the route also accepts `{csv: string}`.")
    out.append(f"      expectStatus: {code},")
    out.append("    ),")
    out.append("      bearerToken: bearerToken,")
    if decoder:
        out.append(f"      decode: {decoder},")
    out.append("    );")
    out.append("  }")
    return "\n".join(out)


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--spec", default="apps/api/openapi.json")
    ap.add_argument("--out", default="packages/shared/lib")
    ap.add_argument("--codes", default=None)
    args = ap.parse_args()

    spec_path = Path(args.spec)
    if not spec_path.exists():
        raise SystemExit(
            f"{spec_path} not found. Generate it first:\n"
            "  cd apps/api && npm run openapi   "
            "(boots the compiled app and writes the document)"
        )
    spec = json.loads(spec_path.read_text())
    out = Path(args.out)
    src = out / "src"
    src.mkdir(parents=True, exist_ok=True)

    schemas = spec.get("components", {}).get("schemas", {})
    models = "\n\n".join(render_model(n, s) for n, s in sorted(schemas.items()))

    ops, seen = [], set()
    for path in sorted(spec.get("paths", {})):
        for method, op in sorted(spec["paths"][path].items()):
            if method not in ("get", "post", "put", "patch", "delete"):
                continue
            block = render_op(path, method, op)
            key = block.splitlines()[1]
            if key in seen:  # operationId collision – make it unique
                block = block.replace(key, f"{key[:-2]}({method}_{len(seen)}()")
            seen.add(key)
            ops.append(block)

    header = """// GENERATED FILE — do not edit by hand.
// Source: apps/api/openapi.json, which the NestJS app emits about itself.
// Regenerate: python3 tools/gen_dart_client.py
// ignore_for_file: type=lint, unused_field, unnecessary_cast
"""
    (src / "models.dart").write_text(header + "\n" + models + "\n", encoding="utf-8")

    header_ops = """// GENERATED FILE — do not edit by hand.
// Regenerate: python3 tools/gen_dart_client.py
// ignore_for_file: type=lint
"""
    (src / "operations.dart").write_text(
        header_ops
        + "\nimport '../api_client.dart';\nimport 'models.dart';\n\n"
        + "extension GoYeApi on ApiClient {\n"
        + "\n\n".join(ops)
        + "\n}\n",
        encoding="utf-8",
    )
    # Phase 4.5: the error codes, so the app cannot reference a reason the API
    # never sends. The API is the source of truth; this copies the list.
    codes_path = Path(args.codes) if args.codes else (
        spec_path.parent / "src" / "common" / "error-codes.ts"
    )
    codes: list[str] = []
    if codes_path.exists():
        source = codes_path.read_text(encoding="utf-8")
        block = source.split("export const ERROR_CODES = [", 1)[-1].split("] as const", 1)[0]
        codes = [m.group(1) for m in re.finditer(r"'([a-z_]+)'", block)]
        (src / "error_codes.dart").write_text(
            header_ops
            + "\n/// Every error code the API can send (mirrors src/common/error-codes.ts).\n"
            + "/// The app translates these; it never shows the English `message`\n"
            + "/// when a translation exists.\n"
            + "const Set<String> goyeErrorCodes = <String>{\n"
            + "".join(f"  '{c}',\n" for c in codes)
            + "};\n",
            encoding="utf-8",
        )
    print(
        f"models: {len(schemas)}  operations: {len(ops)}  "
        f"error codes: {len(codes)}  -> {src}"
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
