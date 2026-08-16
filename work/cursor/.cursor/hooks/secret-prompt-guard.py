#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
@File           :   secret-prompt-guard.py
@Date           :   Aug 15, 2026 19:34:11
@Author         :   Rajnish.Kumar
@MailTo         :   rajnish.kumar@iqvia.com
@Project        :   dotfiles

Cursor beforeSubmitPrompt hook — catches credentials pasted into a prompt before
they reach the transcript. Patterns live in shared/agent-lib/guards.py.

Unlike Claude Code's UserPromptSubmit, Cursor can genuinely ask here, so both
DENY and ASK verdicts map onto a confirmation rather than a hard block.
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

from guards import ALLOW, classify_prompt  # noqa: E402


def main() -> int:
    try:
        payload = json.loads(sys.stdin.read() or "{}")
    except json.JSONDecodeError:
        payload = {}

    text = payload.get("prompt") or payload.get("text") or payload.get("message") or ""
    verdict, reason = classify_prompt(text)

    if verdict == ALLOW:
        sys.stdout.write(json.dumps({"continue": True}))
        return 0

    sys.stdout.write(
        json.dumps(
            {
                "permission": "ask",
                "user_message": reason,
                "agent_message": (
                    "The prompt may contain a credential. Do not echo it back, write "
                    "it to a file, or include it in a command."
                ),
            }
        )
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
