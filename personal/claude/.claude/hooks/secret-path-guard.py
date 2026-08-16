#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
@File           :   secret-path-guard.py
@Date           :   Aug 15, 2026 19:13:38
@Author         :   Aakara
@MailTo         :   aakara.dev@gmail.com
@Project        :   dotfiles

Claude Code PreToolUse hook (matcher: Read).

The declarative `permissions.ask` / `permissions.deny` rules in settings.json do
the heavy lifting here, because they also cover Grep, Glob and @file mentions
that a Read hook never sees. This hook exists for the one thing rules cannot
express: the `.example` / `.sample` / `.template` allowlist, so that reading
`.env.example` stays friction-free while `.env` does not.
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

from guards import ALLOW, classify_path  # noqa: E402


def main() -> int:
    try:
        payload = json.loads(sys.stdin.read() or "{}")
    except json.JSONDecodeError:
        return 0

    tool_input = payload.get("tool_input") or {}
    target = tool_input.get("file_path") or tool_input.get("path") or ""
    verdict, reason = classify_path(target)

    if verdict == ALLOW:
        return 0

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
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
