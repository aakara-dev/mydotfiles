#!/usr/bin/env python3
"""
Pasted-credential guard for Claude Code (UserPromptSubmit) and Cursor
(beforeSubmitPrompt). Patterns live in agents/lib/guards.py.

High-confidence matches (PEM blocks, glpat-, ghp_, dapi, AccountKey=) stop the
prompt; weaker matches warn and let it through. Claude Code's UserPromptSubmit
has no interactive "ask", and exit 2 is its only way to block.
"""

from __future__ import annotations

import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "lib"))

from guards import ALLOW, DENY, classify_prompt  # noqa: E402
from hookio import emit, is_cursor, read_payload  # noqa: E402

AGENT_NOTE = (
    "The user's message may contain a credential. Do not echo it back, do not "
    "write it to any file, and do not include it in any command you run."
)


def main() -> int:
    payload = read_payload()
    text = payload.get("prompt") or payload.get("user_prompt") or ""
    verdict, reason = classify_prompt(text)

    if is_cursor(payload):
        out = {"continue": verdict != DENY}
        if verdict != ALLOW:
            out["user_message"] = reason
            out["agent_message"] = AGENT_NOTE
        emit(out)
        return 0

    if verdict == ALLOW:
        return 0
    if verdict == DENY:
        sys.stderr.write(reason + "\n")
        return 2
    emit(
        {
            "systemMessage": f"Warning: {reason}",
            "hookSpecificOutput": {
                "hookEventName": "UserPromptSubmit",
                "additionalContext": AGENT_NOTE,
            },
        }
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
