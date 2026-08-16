#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
@File           :   block-destructive.py
@Date           :   Aug 15, 2026 19:12:03
@Author         :   Aakara
@MailTo         :   aakara.dev@gmail.com
@Project        :   dotfiles

Claude Code PreToolUse hook (matcher: Bash).

Classifies the proposed shell command with shared/agent-lib/guards.py and
returns a permission decision.

Protocol notes:
  * On the allow path we emit NOTHING and exit 0. Returning
    permissionDecision:"allow" would actively skip the normal permission prompt,
    which is not what we want as a default.
  * exit 2 is a hard block that cannot be overridden, and is evaluated BEFORE
    permission rules — so it beats any allow rule. We reserve it for the
    catastrophic set and use JSON "deny" for everything else.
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

from guards import ALLOW, ASK, DENY, classify_command  # noqa: E402


def decide(verdict: str, reason: str) -> None:
    print(
        json.dumps(
            {
                "hookSpecificOutput": {
                    "hookEventName": "PreToolUse",
                    "permissionDecision": verdict,
                    "permissionDecisionReason": reason,
                }
            }
        )
    )


def main() -> int:
    try:
        payload = json.loads(sys.stdin.read() or "{}")
    except json.JSONDecodeError:
        return 0

    command = (payload.get("tool_input") or {}).get("command", "")
    verdict, reason = classify_command(command)

    if verdict == DENY:
        decide(DENY, reason)
        return 0
    if verdict == ASK:
        decide(ASK, reason)
        return 0

    # ALLOW: stay silent so normal permission handling applies.
    assert verdict == ALLOW
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
