#!/usr/bin/env python3
"""Turn a `flutter test --reporter json` report into one CI annotation per failure.

Why: the expanded reporter prints the exception block for the *first* failing
test only, and the job log is not readable from every environment, so a run with
several failures reports one message and seven test names. Each failing test is
republished here as its own error annotation: the test name, then the head of
the message it threw.

Usage:
    flutter test --reporter json > /tmp/test.json
    python3 ../../tools/flutter_test_failures.py /tmp/test.json

Always exits 0 — the workflow step decides whether the build fails.
"""
from __future__ import annotations

import json
import sys
from typing import Dict, List

MAX_MESSAGE = 1200


def escape(text: str) -> str:
    """Annotations are single-line, and `%` starts an escape sequence."""
    return (
        text.replace("%", "%25")
        .replace("\r", "")
        .replace("\n", " ~ ")
        .strip()
    )


def load(path: str) -> List[Dict]:
    events: List[Dict] = []
    with open(path, encoding="utf-8", errors="replace") as handle:
        for line in handle:
            line = line.strip()
            if not line.startswith("{"):
                continue
            try:
                events.append(json.loads(line))
            except json.JSONDecodeError:
                continue
    return events


def main() -> int:
    if len(sys.argv) < 2:
        print("usage: flutter_test_failures.py <json-report>")
        return 2

    events = load(sys.argv[1])
    names: Dict[int, str] = {}
    urls: Dict[int, str] = {}
    errors: Dict[int, List[str]] = {}
    results: Dict[int, str] = {}
    skipped: set = set()

    for event in events:
        kind = event.get("type")
        if kind == "testStart":
            test = event.get("test") or {}
            test_id = test.get("id")
            if isinstance(test_id, int):
                names[test_id] = test.get("name") or "<unnamed>"
                urls[test_id] = str(test.get("url") or "")
        elif kind == "error":
            test_id = event.get("testID")
            if isinstance(test_id, int):
                message = event.get("error") or ""
                frames = [
                    line.strip()
                    for line in (event.get("stackTrace") or "").splitlines()
                    if line.strip().startswith("#")
                ][:4]
                errors.setdefault(test_id, []).append(
                    message + (" | " + " ".join(frames) if frames else "")
                )
        elif kind == "testDone":
            test_id = event.get("testID")
            if isinstance(test_id, int):
                if event.get("skipped"):
                    skipped.add(test_id)
                results[test_id] = str(event.get("result") or "unknown")

    failing = [
        test_id
        for test_id, result in results.items()
        if result in {"failure", "error"} and test_id not in skipped
    ]
    # A suite that fails to load reports an error against a test that never
    # finishes, so it has no result — catch those too.
    for test_id in errors:
        if test_id not in results and test_id not in skipped:
            failing.append(test_id)
    failing = sorted(dict.fromkeys(failing))

    for test_id in failing:
        name = names.get(test_id, "unknown test")
        where = urls.get(test_id) or ""
        title = f"{name} ({where})" if where else name
        message = "\n".join(errors.get(test_id) or ["no message captured"])
        head = " ~ ".join(message.splitlines()[:12])
        if len(head) > MAX_MESSAGE:
            head = head[:MAX_MESSAGE] + "…"
        print(f"::error title=flutter test::{escape(title)} :: {escape(head)}")

    passed = sum(
        1 for test_id, result in results.items()
        if result == "success" and test_id not in skipped
    )
    print(
        f"# {len(results)} tests finished, {passed} passed, "
        f"{len(failing)} failing, {len(skipped)} skipped"
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
