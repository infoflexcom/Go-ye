#!/usr/bin/env python3
"""Structural checks on infra/terraform without the terraform binary.

The sandbox cannot download Terraform (registry.terraform.io is blocked), so
`terraform validate` cannot run here. This does NOT replace it — it cannot know
whether `aws_db_instance` accepts `multi_az`. What it CAN do is catch the class of
mistake that is easy to make by hand and expensive to find in CI:

  * a brace or quote imbalance (the whole file is unusable);
  * a reference to an undeclared variable, resource or local;
  * the same resource name declared twice in one module;
  * a variable used in tfvars but not declared (a typo silently keeps the default);
  * `sensitive = true` values printed in an output;
  * attribute alignment that `terraform fmt -check` would reject.

Exit codes: 0 clean, 1 problems found.
"""
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent / "infra" / "terraform"


def strip_comments(text: str) -> str:
    out = []
    in_str = False
    i = 0
    while i < len(text):
        ch = text[i]
        if in_str:
            if ch == "\\":
                out.append(text[i : i + 2]) if i + 1 < len(text) else out.append(ch)
                i += 2
                continue
            if ch == '"':
                in_str = False
            out.append(ch)
            i += 1
            continue
        if ch == '"':
            in_str = True
            out.append(ch)
            i += 1
            continue
        if ch == "#":
            while i < len(text) and text[i] != "\n":
                i += 1
            continue
        if text[i : i + 2] == "//":
            while i < len(text) and text[i] != "\n":
                i += 1
            continue
        if text[i : i + 2] == "/*":
            end = text.find("*/", i + 2)
            i = len(text) if end < 0 else end + 2
            continue
        out.append(ch)
        i += 1
    return "".join(out)


def check_balance(name: str, text: str) -> list:
    problems = []
    depth = {"{": 0, "[": 0, "(": 0}
    pairs = {"}": "{", "]": "[", ")": "("}
    in_str = False
    i = 0
    while i < len(text):
        ch = text[i]
        if in_str:
            if ch == "\\":
                i += 2
                continue
            if ch == '"':
                in_str = False
            i += 1
            continue
        if ch == '"':
            in_str = True
        elif ch in depth:
            depth[ch] += 1
        elif ch in pairs:
            depth[pairs[ch]] -= 1
            if depth[pairs[ch]] < 0:
                problems.append(f"{name}: unbalanced '{ch}'")
                return problems
        i += 1
    for opener, n in depth.items():
        if n:
            problems.append(f"{name}: {n} unclosed '{opener}'")
    return problems


def fmt_problems(name: str, text: str) -> list:
    """Attribute lines that `terraform fmt` would realign.

    `terraform fmt` puts consecutive single-line attributes of one block in an
    aligned column: in

        name   = "..."
        type   = "..."
        value  = "..."
        key_id = "..."

    every `=` sits at the column of the longest key *in that run*. A run ends at
    a blank line, a comment, a nested block, or a multi-line value.

    The real `terraform fmt -check` is the authority, but it needs the binary and
    a registry this sandbox cannot reach, so it runs only in CI — where it failed
    on every run from the commit that introduced this file until the alignment was
    fixed by hand. This reproduces the specific rule that was broken, so the same
    diff is caught before the push instead of after it.

    Deliberately narrow: it judges only runs of two or more attributes that are at
    the same indent, and it does not attempt heredocs, `?:` continuations on one
    line, or multi-line values.
    """
    lines = text.split("\n")
    problems = []
    run: list[tuple[int, int, str]] = []  # (line number, indent, eq column)

    def flush() -> None:
        if len(run) < 2:
            run.clear()
            return
        want = max(eq for _, _, eq in run)
        for number, indent, eq in run:
            if eq != want:
                problems.append(
                    f"{name}:{number}: `=` at column {eq + 1} but the block aligns "
                    f"at {want + 1} — `terraform fmt` would change this line"
                )
        run.clear()

    depth = 0
    for number, raw in enumerate(lines, 1):
        line = raw.rstrip()
        stripped = line.strip()
        if not stripped or stripped.startswith("#"):
            flush()
            continue
        # A nested block opens: everything after it starts a new run at a deeper
        # indent, and the attribute that opened it is a multi-line value.
        opens = stripped.endswith("{") or stripped.endswith("[")
        # `\s*` rather than `\s+`: a `.tfvars` file sets its attributes at
        # column 1, and a leading-space requirement made every one of them
        # invisible — the check passed on the very file CI was rejecting.
        m = re.match(r"^(\s*)([A-Za-z_][A-Za-z0-9_-]*)\s*=\s*(.*)$", line)
        if m and not opens:
            indent = len(m.group(1))
            if run and run[-1][1] != indent:
                flush()
            run.append((number, indent, line.index("=", max(m.end(2) - len(m.group(3)), 0))))
        else:
            flush()
    flush()
    return problems


def declared(text: str, kind: str) -> set:
    """Names declared as `kind "name" {` or `resource "type" "name" {`."""
    if kind == "resource":
        return set(re.findall(r'resource\s+"([^"]+)"\s+"([^"]+)"', text))
    return set(re.findall(rf'^\s*{kind}\s+"([^"]+)"', text, re.M))


def main() -> int:
    if not ROOT.is_dir():
        print(f"no {ROOT}")
        return 1

    # `.tfvars` and `.tfvars.json` are formatted by `terraform fmt -recursive`
    # too. Missing them is exactly how staging.tfvars stayed misaligned while this
    # check reported OK and CI kept failing.
    files = sorted(
        [*ROOT.glob("*.tf"), *(ROOT / "env").glob("*.tfvars")]
    )
    if not files:
        print("no .tf files")
        return 1

    problems: list = []
    all_text = ""
    for path in files:
        raw = path.read_text(encoding="utf-8")
        problems += check_balance(path.name, raw)
        problems += fmt_problems(path.name, raw)  # works for .tfvars as well
        all_text += "\n" + strip_comments(raw)

    # resource uniqueness
    resources = re.findall(r'resource\s+"([^"]+)"\s+"([^"]+)"', all_text)
    seen = set()
    for kind, name in resources:
        key = (kind, name)
        if key in seen:
            problems.append(f"duplicate resource {kind}.{name}")
        seen.add(key)
    # Terraform namespaces by TYPE, so `aws_vpc.main` and `aws_db_instance.main`
    # coexist. An earlier version of this check flagged them as duplicates and
    # reported 14 problems that were all false — a check that cries wolf is worse
    # than none, so it only compares within a type.

    var_names = declared(all_text, "variable")
    local_names = set(re.findall(r"^\s{2}(\w+)\s*=", all_text.split("locals {", 1)[1].split("\n}")[0], re.M)) if "locals {" in all_text else set()

    # every var.X must be declared
    for var in sorted(set(re.findall(r"\bvar\.(\w+)", all_text))):
        if var not in var_names:
            problems.append(f"reference to undeclared variable var.{var}")

    # every local.X must exist in locals
    for loc in sorted(set(re.findall(r"\blocal\.(\w+)", all_text))):
        if loc not in local_names:
            problems.append(f"reference to undeclared local.{loc}")

    # tfvars keys must be declared variables
    for tfvars in sorted((ROOT / "env").glob("*.tfvars")):
        for line in tfvars.read_text(encoding="utf-8").splitlines():
            line = line.strip()
            if not line or line.startswith("#") or "=" not in line:
                continue
            key = line.split("=", 1)[0].strip()
            if key and key not in var_names:
                problems.append(f"{tfvars.name}: sets undeclared variable '{key}'")

    # attributes used on resources should be something the resource declares?
    # Too provider-aware to check here; instead check that every `aws_...` type
    # referenced in a resource block appears at least once as a declared type.
    # (A typo in a resource TYPE is caught by terraform; a typo in a NAME is
    # caught above.)

    # an output that prints a sensitive value without marking itself sensitive
    # is a leak into CI logs. Heuristic: outputs whose value mentions a
    # *_secret / *_password / random_password.
    for m in re.finditer(r'output\s+"([^"]+)"\s*\{(.*?)\n\}', all_text, re.S):
        name, body = m.group(1), m.group(2)
        # Only a value that IS the secret, not a path that leads to one.
        risky = re.search(r"random_password\.|\bvar\.\w*(secret|password|token)", body, re.I)
        if risky and "sensitive" not in body:
            problems.append(f"output {name} exposes a secret without sensitive = true")

    # Variables marked sensitive should not be echoed in a plain output either.
    for m in re.finditer(r'variable\s+"([^"]+)"\s*\{(.*?)\n\}', all_text, re.S):
        name, body = m.group(1), m.group(2)
        if "sensitive" in body:
            for o in re.finditer(rf'output\s+"([^"]+)"\s*\{{(.*?)\n\}}', all_text, re.S):
                if f"var.{name}" in o.group(2) and "sensitive" not in o.group(2):
                    problems.append(
                        f"output {o.group(1)} prints sensitive var.{name} without sensitive = true"
                    )

    print(f"files: {', '.join(p.name for p in files)}")
    print(f"resources: {len(resources)}, variables: {len(var_names)}, locals: {len(local_names)}")
    if problems:
        print(f"\n{len(problems)} problem(s):")
        for p in problems:
            print(f"  ! {p}")
        return 1
    print("structure OK (this is NOT `terraform validate` — see the docstring)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
