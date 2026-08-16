#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
@File           :   block-destructive.py
@Date           :   Aug 15, 2026 19:31:07
@Author         :   Rajnish.Kumar
@MailTo         :   rajnish.kumar@iqvia.com
@Project        :   dotfiles

Cursor beforeShellExecution hook.

Thin wrapper over shared/agent-lib/guards.py so the destructive-command patterns
are maintained in exactly one place and stay identical to the Claude Code pack
on the personal machine.

Replaces the previous block-destructive.sh, whose regexes lived only here.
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

AGENT_NOTE = {
    DENY: "A destructive command matching a hard deny pattern was blocked. Choose a safer alternative.",
    ASK: "Hook flagged a potentially destructive command; wait for user approval.",
}


def main() -> int:
    try:
        payload = json.loads(sys.stdin.read() or "{}")
    except json.JSONDecodeError:
        payload = {}

    command = payload.get("command") or payload.get("cmd") or ""
    verdict, reason = classify_command(command)

    out = {"permission": verdict}
    if verdict != ALLOW:
        out["user_message"] = reason
        out["agent_message"] = AGENT_NOTE[verdict]

    sys.stdout.write(json.dumps(out))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
