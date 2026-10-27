#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
@File           :   ensure-file-header.py
@Date           :   Aug 15, 2026 19:35:29
@Author         :   Rajnish.Kumar
@MailTo         :   rajnish.kumar@iqvia.com
@Project        :   dotfiles

Cursor afterFileEdit hook — prepends the standard file header when missing.

The template mapping, skip rules and identity resolution live in
agents/lib/headers.py, shared with the Claude Code pack, so a header
written on either machine looks identical.
"""

from __future__ import annotations

import json
import sys
from pathlib import Path

# <repo>/agents/<tool>/.<tool>/hooks/x.py -> <repo>/agents/lib (resolve() follows stow links)
sys.path.insert(0, str(Path(__file__).resolve().parents[3] / "lib"))

from headers import apply_header  # noqa: E402


def extract_path(payload: dict) -> Path | None:
    for key in ("file_path", "path", "filePath", "uri"):
        value = payload.get(key)
        if isinstance(value, str) and value.strip():
            return Path(value.replace("file://", "")).expanduser()

    edits = payload.get("edits")
    if isinstance(edits, list) and edits and isinstance(edits[0], dict):
        for key in ("file_path", "path", "filePath"):
            value = edits[0].get(key)
            if isinstance(value, str) and value.strip():
                return Path(value).expanduser()
    return None


def main() -> int:
    try:
        payload = json.loads(sys.stdin.read() or "{}")
    except json.JSONDecodeError:
        payload = {}

    target = extract_path(payload)
    message = apply_header(target) if target else None

    sys.stdout.write(json.dumps({"additional_context": message} if message else {}))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
