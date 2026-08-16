#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
@File           :   secret-path-guard.py
@Date           :   Aug 15, 2026 19:32:44
@Author         :   Rajnish.Kumar
@MailTo         :   rajnish.kumar@iqvia.com
@Project        :   dotfiles

Cursor beforeReadFile hook — asks (or refuses) before a credential-bearing file
is read into the conversation. Patterns live in shared/agent-lib/guards.py.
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


def extract_path(payload: dict) -> str:
    for key in ("file_path", "path", "filePath", "uri"):
        value = payload.get(key)
        if isinstance(value, str) and value.strip():
            return value.replace("file://", "")
    return ""


def main() -> int:
    try:
        payload = json.loads(sys.stdin.read() or "{}")
    except json.JSONDecodeError:
        payload = {}

    verdict, reason = classify_path(extract_path(payload))

    out = {"permission": verdict}
    if verdict != ALLOW:
        out["user_message"] = reason
        out["agent_message"] = (
            "This file may contain credentials. Do not echo its contents."
        )

    sys.stdout.write(json.dumps(out))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
