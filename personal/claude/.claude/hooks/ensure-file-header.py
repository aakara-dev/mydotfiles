#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
@File           :   ensure-file-header.py
@Date           :   Aug 15, 2026 19:15:20
@Author         :   Aakara
@MailTo         :   aakara.dev@gmail.com
@Project        :   dotfiles

Claude Code PostToolUse hook (matcher: Edit|Write).

Prepends the standard @File/@Date/@Author/@MailTo/@Project header to newly
created source files. All of the template mapping, skip rules and identity
resolution live in shared/agent-lib/headers.py so the Cursor pack behaves
identically.

Only `Write` is treated as file creation — an `Edit` implies the file already
existed, and headers.py refuses to touch a file that already has a header
anyway.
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

from headers import apply_header  # noqa: E402


def main() -> int:
    try:
        payload = json.loads(sys.stdin.read() or "{}")
    except json.JSONDecodeError:
        return 0

    if payload.get("tool_name") != "Write":
        return 0

    target = (payload.get("tool_input") or {}).get("file_path")
    if not target:
        return 0

    message = apply_header(Path(target).expanduser())
    if not message:
        return 0

    print(
        json.dumps(
            {
                "hookSpecificOutput": {
                    "hookEventName": "PostToolUse",
                    "additionalContext": message,
                }
            }
        )
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
