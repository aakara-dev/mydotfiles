"""Each guard hook must speak both hosts' protocols."""

import json
import subprocess
import sys
from pathlib import Path

import pytest

HOOKS = Path(__file__).resolve().parents[1] / "agents" / "hooks"


def run(hook: str, payload: dict) -> tuple[int, dict | None, str]:
    proc = subprocess.run(
        [sys.executable, str(HOOKS / hook)],
        input=json.dumps(payload),
        capture_output=True,
        text=True,
        check=False,
    )
    return (
        proc.returncode,
        json.loads(proc.stdout) if proc.stdout else None,
        proc.stderr,
    )


# ── Claude Code ───────────────────────────────────────────────────────────────


def test_claude_shell_deny() -> None:
    code, out, _ = run(
        "guard-shell.py",
        {"hook_event_name": "PreToolUse", "tool_input": {"command": "rm -fr /"}},
    )
    assert code == 0
    assert out["hookSpecificOutput"]["permissionDecision"] == "deny"


def test_claude_shell_allow_is_silent() -> None:
    assert run(
        "guard-shell.py",
        {"hook_event_name": "PreToolUse", "tool_input": {"command": "ls"}},
    )[:2] == (0, None)


def test_claude_read_ask() -> None:
    _, out, _ = run(
        "guard-read.py",
        {"hook_event_name": "PreToolUse", "tool_input": {"file_path": "/r/.env"}},
    )
    assert out["hookSpecificOutput"]["permissionDecision"] == "ask"


def test_claude_prompt_hard_block_exits_2() -> None:
    code, out, err = run(
        "guard-prompt.py",
        {"hook_event_name": "UserPromptSubmit", "prompt": "ghp_" + "A" * 36},
    )
    assert (code, out) == (2, None)
    assert "GitHub token" in err


def test_claude_prompt_warns() -> None:
    code, out, _ = run(
        "guard-prompt.py",
        {"hook_event_name": "UserPromptSubmit", "prompt": "password=" + "x" * 16},
    )
    assert code == 0
    assert out["systemMessage"].startswith("Warning:")


# ── Cursor ────────────────────────────────────────────────────────────────────


@pytest.mark.parametrize(
    ("command", "expected"),
    [("rm -fr /", "deny"), ("git reset --hard", "ask"), ("ls", "allow")],
)
def test_cursor_shell(command: str, expected: str) -> None:
    code, out, _ = run(
        "guard-shell.py",
        {"hook_event_name": "beforeShellExecution", "command": command},
    )
    assert code == 0
    assert out["permission"] == expected


def test_cursor_read() -> None:
    _, out, _ = run(
        "guard-read.py",
        {"hook_event_name": "beforeReadFile", "file_path": "file:///r/.env"},
    )
    assert out["permission"] == "ask"


@pytest.mark.parametrize(
    ("text", "cont"),
    [("ghp_" + "A" * 36, False), ("password=" + "x" * 16, True), ("hello", True)],
)
def test_cursor_prompt(text: str, cont: bool) -> None:
    code, out, _ = run(
        "guard-prompt.py", {"hook_event_name": "beforeSubmitPrompt", "prompt": text}
    )
    assert code == 0
    assert out["continue"] is cont
