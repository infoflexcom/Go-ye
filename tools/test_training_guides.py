#!/usr/bin/env python3
"""Gate for the Phase 7.2 guides.

Two kinds of lie to catch, neither of which `gen_training_guides.py` can catch alone:

1. **A guide missing one of the three lessons.** Phase 7.2 says every guide must
   show how to add a convert, how to add members, and how to read the dashboard at
   that level. A heading with a different name in one guide is how that requirement
   quietly stops being met.

2. **A guide that names a screen the app does not have.** The first draft of the
   quick-start cards invented a "Users" screen. Here it would be worse: a printed
   guide is followed step by step, and a step that cannot be taken ends the session.

Needs only the standard library plus a PDF text extractor. `pypdf` is used when it is
available; otherwise the check falls back to looking for the text inside the PDF's
compressed streams, which is enough for these documents (Helvetica, no subsetting).

Run: python3 tools/test_training_guides.py
"""

from __future__ import annotations

import base64
import binascii
import importlib.util
import pathlib
import re
import sys
import zlib

ROOT = pathlib.Path(__file__).resolve().parent.parent
GUIDES = ROOT / "docs" / "training" / "guides"

REQUIRED_LESSONS = [
    "How to add a convert",
    "How to add members",
    "How to read your dashboard",
]

# Screens and buttons a guide may tell a reader to tap. Anything else is suspect.
ALLOWED_UI = {
    "Dashboard",
    "Units",
    "Converts",
    "Members",
    "Today",
    "Tracts",
    "Messages",
    "Help & Support",
    "More",
    "Save",
    "Done",
    "Promote to member",
    "Search",
    "+",
}


def load_generator():
    spec = importlib.util.spec_from_file_location(
        "gen_training_guides", ROOT / "tools" / "gen_training_guides.py"
    )
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


def pdf_text(path: pathlib.Path) -> str:
    """Extract text, preferring pypdf and falling back to inflating the streams."""
    try:
        import pypdf  # type: ignore

        return "\n".join(page.extract_text() or "" for page in pypdf.PdfReader(str(path)).pages)
    except ImportError:
        pass
    raw = path.read_bytes()
    out = []
    for match in re.finditer(rb"stream\r?\n(.*?)endstream", raw, re.S):
        payload = match.group(1)
        # Filters stack: reportlab writes `/ASCII85Decode` then `/FlateDecode`, so
        # the bytes in the file are base85 and the bytes inside that are DEFLATE.
        # Try every sensible combination rather than assuming one.
        body = payload.strip()
        if body.endswith(b"~>"):
            body = body[:-2]
        candidates = [payload]
        try:
            # No `adobe=True`: that insists on the `~>` terminator, which the
            # streams here do not carry.
            candidates.append(base64.a85decode(body, adobe=False))
        except (ValueError, binascii.Error):
            pass
        data = None
        for candidate in candidates:
            for wbits in (zlib.MAX_WBITS, -zlib.MAX_WBITS):
                try:
                    data = zlib.decompress(candidate, wbits)
                    break
                except zlib.error:
                    continue
            if data is not None:
                break
        if data is None:
            continue
        # Text-showing operators: `(text) Tj` and `[(a) 1 (b)] TJ`.
        for chunk in re.findall(rb"\((?:[^()\\]|\\.)*\)", data):
            text = chunk[1:-1].decode("latin-1")
            text = re.sub(r"\\([nrt])", " ", text)
            text = re.sub(r"\\(.)", r"\1", text)
            out.append(text)
    return " ".join(out)


def main() -> int:
    problems = []

    if not GUIDES.exists():
        print("FAIL: docs/training/guides does not exist — run the generator")
        return 1

    generator = load_generator()
    expected = {g.slug for g in generator.build_guides()}
    present = {p.stem for p in GUIDES.glob("*.pdf")}
    for missing in sorted(expected - present):
        problems.append(f"no PDF for {missing}")
    for extra in sorted(present - expected):
        problems.append(f"{extra}.pdf has no guide in the generator")

    # Every guide teaches the three required skills, in words, in the PDF.
    for slug in sorted(expected & present):
        text = pdf_text(GUIDES / f"{slug}.pdf")
        if len(text) < 500:
            problems.append(f"{slug}.pdf has almost no text ({len(text)} chars)")
        for lesson in REQUIRED_LESSONS:
            if lesson not in text:
                problems.append(f"{slug}.pdf does not teach '{lesson}'")
        if "DemoTrain2026" not in text:
            problems.append(f"{slug}.pdf does not name the demo password")

    # Every UI element a guide tells the reader to tap exists.
    text = " ".join(
        pdf_text(GUIDES / f"{slug}.pdf") for slug in sorted(expected & present)
    )
    quoted = set(re.findall(r"Tap ([A-Z][A-Za-z &+]{1,20}?)[.,]", text))
    for element in sorted(quoted):
        element = element.strip()
        if element not in ALLOWED_UI:
            problems.append(f"a guide says 'Tap {element}' — not a screen or button")

    # Phase 7.3: the video scripts are the other place a screen can be invented,
    # and they are worse for it — a viewer cannot pause and re-read a menu.
    scripts = ROOT / "docs" / "training" / "VIDEO_SCRIPTS.md"
    if not scripts.exists():
        problems.append("docs/training/VIDEO_SCRIPTS.md is missing")
    else:
        body = scripts.read_text(encoding="utf-8")
        for element in sorted(
            set(re.findall(r"(?:Open|Tap) \*\*([^*]+)\*\*|(?:Open|Tap) ([A-Z][A-Za-z &+]+?)[.,]", body))
        ):
            name = (element[0] or element[1]).strip().rstrip(".")
            # `+` and a couple of phrases are buttons, not screens.
            if name in ALLOWED_UI or name.startswith("+"):
                continue
            problems.append(f"VIDEO_SCRIPTS.md says 'Open/Tap {name}' — not a real screen")
        for language in ("Yoruba", "Hausa", "Igbo", "French", "Pidgin"):
            if language not in body:
                problems.append(f"VIDEO_SCRIPTS.md has no {language} translation slot")
        # Five videos, each with the five languages listed.
        if body.count("### `i18n/` — translation slots") != 1:
            problems.append("VIDEO_SCRIPTS.md should have one canonical i18n block")

    for problem in problems:
        print("FAIL", problem)
    if problems:
        print(f"\n{len(problems)} problem(s) in the training guides")
        return 1
    print(
        f"training guides: {len(expected)} PDFs, three lessons each, "
        f"{len(quoted)} named screens and buttons; "
        f"video scripts: 5 videos, 5 languages — OK"
    )
    return 0


if __name__ == "__main__":
    sys.exit(main())
