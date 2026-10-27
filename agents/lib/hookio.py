"""
Host plumbing shared by the guard hooks in agents/hooks/.

One hook script serves both Claude Code and Cursor. They differ only in the JSON
they send and expect; this module reads the payload and says which host sent it.
"""

from __future__ import annotations

import json
import sys

# Cursor's hook events are all named before*/after*; Claude Code's are not.
CURSOR_PREFIXES = ("before", "after")


def read_payload() -> dict:
    try:
        payload = json.loads(sys.stdin.read() or "{}")
    except json.JSONDecodeError:
        return {}
    return payload if isinstance(payload, dict) else {}


def is_cursor(payload: dict) -> bool:
    return str(payload.get("hook_event_name", "")).startswith(CURSOR_PREFIXES)


def emit(obj: dict) -> None:
    sys.stdout.write(json.dumps(obj))


def claude_pretool(verdict: str, reason: str) -> None:
    emit(
        {
            "hookSpecificOutput": {
                "hookEventName": "PreToolUse",
                "permissionDecision": verdict,
                "permissionDecisionReason": reason,
            }
        }
    )
