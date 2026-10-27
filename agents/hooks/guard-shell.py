#!/usr/bin/env python3
"""
Shell-command guard for Claude Code (PreToolUse, matcher Bash) and Cursor
(beforeShellExecution). Patterns live in agents/lib/guards.py.

Claude Code: on the allow path we emit NOTHING. An explicit
permissionDecision:"allow" would skip the normal permission prompt, which is not
what a safety hook should do.
"""

from __future__ import annotations

import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "lib"))

from guards import ALLOW, classify_command  # noqa: E402
from hookio import claude_pretool, emit, is_cursor, read_payload  # noqa: E402

CURSOR_AGENT_NOTE = {
    "deny": "A command matching a hard deny rule (destructive, or reading key material) was blocked. Choose a safer alternative.",
    "ask": "Hook flagged a potentially destructive command; wait for user approval.",
}


def main() -> int:
    payload = read_payload()

    if is_cursor(payload):
        verdict, reason = classify_command(payload.get("command") or "")
        out = {"permission": verdict}
        if verdict != ALLOW:
            out["user_message"] = reason
            out["agent_message"] = CURSOR_AGENT_NOTE[verdict]
        emit(out)
        return 0

    verdict, reason = classify_command(
        (payload.get("tool_input") or {}).get("command", "")
    )
    if verdict != ALLOW:
        claude_pretool(verdict, reason)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
