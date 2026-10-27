#!/usr/bin/env python3
"""
Secret-file guard for Claude Code (PreToolUse, matcher Read) and Cursor
(beforeReadFile). Patterns live in agents/lib/guards.py.
"""

from __future__ import annotations

import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "lib"))

from guards import ALLOW, classify_path  # noqa: E402
from hookio import claude_pretool, emit, is_cursor, read_payload  # noqa: E402


def cursor_path(payload: dict) -> str:
    for key in ("file_path", "path", "filePath", "uri"):
        value = payload.get(key)
        if isinstance(value, str) and value.strip():
            return value.replace("file://", "")
    return ""


def main() -> int:
    payload = read_payload()

    if is_cursor(payload):
        verdict, reason = classify_path(cursor_path(payload))
        out = {"permission": verdict}
        if verdict != ALLOW:
            out["user_message"] = reason
            out["agent_message"] = (
                "This file may contain credentials. Do not echo its contents."
            )
        emit(out)
        return 0

    tool_input = payload.get("tool_input") or {}
    verdict, reason = classify_path(
        tool_input.get("file_path") or tool_input.get("path") or ""
    )
    if verdict != ALLOW:
        claude_pretool(verdict, reason)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
