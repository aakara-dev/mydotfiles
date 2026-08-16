#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
@File           :   secret-prompt-guard.py
@Date           :   Aug 15, 2026 19:16:52
@Author         :   Aakara
@MailTo         :   aakara.dev@gmail.com
@Project        :   dotfiles

Claude Code UserPromptSubmit hook.

Catches credentials pasted into a prompt before they reach the transcript.

IMPORTANT PROTOCOL DIFFERENCE from the Cursor version: UserPromptSubmit's
hookSpecificOutput supports only hookEventName / additionalContext /
systemMessage. There is NO permissionDecision, so "ask the user" is impossible.
The behaviour is therefore binary:

  * High-confidence matches (PEM blocks, glpat-, ghp_, dapi, Azure AccountKey)
    -> exit 2, which blocks submission and erases the prompt.
  * Everything else -> exit 0 with a visible warning, and a note to Claude not
    to echo the value back or write it to disk.

This event has a 30-second timeout, so keep it fast.
"""

from __future__ import annotations

import json
import sys
from pathlib import Path

_here = Path(__file__).resolve()
for _parent in _here.parents:
    if (_parent / "shared" / "agent-lib").is_dir():
        sys.path.insert(0, str(_parent / "shared" / "agent-lib"))
        break
else:
    sys.path.insert(0, str(Path.home() / ".mydotfiles" / "shared" / "agent-lib"))

from guards import ALLOW, DENY, classify_prompt  # noqa: E402


def main() -> int:
    try:
        payload = json.loads(sys.stdin.read() or "{}")
    except json.JSONDecodeError:
        return 0

    prompt = payload.get("user_prompt") or payload.get("prompt") or ""
    verdict, reason = classify_prompt(prompt)

    if verdict == ALLOW:
        return 0

    if verdict == DENY:
        # exit 2 is the only way to stop submission; the reason goes to stderr.
        sys.stderr.write(reason + "\n")
        return 2

    print(
        json.dumps(
            {
                "systemMessage": f"Warning: {reason}",
                "hookSpecificOutput": {
                    "hookEventName": "UserPromptSubmit",
                    "additionalContext": (
                        "The user's message may contain a credential. Do not echo it "
                        "back, do not write it to any file, and do not include it in "
                        "any command you run."
                    ),
                },
            }
        )
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
