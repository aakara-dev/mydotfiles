#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
@File           :   headers.py
@Date           :   Aug 15, 2026 19:04:11
@Author         :   Aakara
@MailTo         :   aakara.dev@gmail.com
@Project        :   dotfiles

Standard file-header rendering, shared by the Claude Code and Cursor hook packs.

IDE-agnostic on purpose: the thin wrappers in personal/claude/.claude/hooks and
work/cursor/.cursor/hooks translate their own JSON protocol and then call in
here, so the template mapping, skip rules and identity resolution exist once.

Identity resolution order (first non-empty wins):
    1. <git root>/.agent-identity.json     — per-repo override
    2. <git root>/.cursor/identity.json    — legacy per-repo override
    3. `git config user.name` / `user.email` evaluated IN the repo directory,
       which means the includeIf rules in ~/.gitconfig pick personal vs work
       automatically.
    4. ~/.config/dotfiles/identity.json    — per-machine default
    5. DEFAULTS below
"""

from __future__ import annotations

import json
import os
import subprocess
from datetime import datetime
from pathlib import Path

DEFAULTS = {
    "author": "Aakara",
    "email": "aakara.dev@gmail.com",
    "date_format": "%b %d, %Y %H:%M:%S",
}

HEADER_MARK = "@File"

SKIP_DIR_PARTS = {
    "node_modules", ".venv", "venv", ".git", ".terraform", "dist", "build",
    "__pycache__", ".uv", ".mypy_cache", ".pytest_cache", ".ruff_cache",
    "target", ".gradle", ".idea", "site-packages",
}

SKIP_SUFFIXES = {".md", ".json", ".lock", ".txt", ".csv", ".parquet", ".ipynb"}

SKIP_NAMES = {
    "poetry.lock", "uv.lock", "package-lock.json", "yarn.lock",
    "pnpm-lock.yaml", "Cargo.lock", "go.sum",
}

EXT_TEMPLATE = {
    ".py": "python.py.tmpl",
    ".sh": "shell.sh.tmpl",
    ".bash": "shell.sh.tmpl",
    ".zsh": "shell.sh.tmpl",
    ".scala": "scala.scala.tmpl",
    ".sbt": "scala.scala.tmpl",
    ".sql": "sql.sql.tmpl",
    ".ddl": "sql.sql.tmpl",
    ".dml": "sql.sql.tmpl",
    ".yml": "yaml.yaml.tmpl",
    ".yaml": "yaml.yaml.tmpl",
    ".ts": "javascript.js.tmpl",
    ".tsx": "javascript.js.tmpl",
    ".js": "javascript.js.tmpl",
    ".jsx": "javascript.js.tmpl",
    ".tf": "terraform.tf.tmpl",
    ".tfvars": "terraform.tf.tmpl",
    ".hcl": "terraform.tf.tmpl",
}


def dotfiles_root() -> Path:
    """Locate the dotfiles repo from this file's REAL path.

    Works through stow symlinks: ~/.claude/hooks/x.py -> <repo>/personal/... so
    resolve() lands us inside the repo regardless of where we were invoked.
    """
    env = os.environ.get("DOTFILES")
    if env and (Path(env) / "shared" / "templates").is_dir():
        return Path(env)
    here = Path(__file__).resolve()
    for parent in here.parents:
        if (parent / "shared" / "templates" / "headers").is_dir():
            return parent
    return Path.home() / ".mydotfiles"


def templates_dir() -> Path:
    return dotfiles_root() / "shared" / "templates" / "headers"


def _load_json(path: Path) -> dict:
    try:
        return json.loads(path.read_text(encoding="utf-8"))
    except (OSError, json.JSONDecodeError):
        return {}


def _run(args: list[str], cwd: Path) -> str | None:
    try:
        out = subprocess.run(
            args, cwd=str(cwd), capture_output=True, text=True, check=False, timeout=5
        )
    except (OSError, subprocess.SubprocessError):
        return None
    return out.stdout.strip() if out.returncode == 0 and out.stdout.strip() else None


def git_root(start: Path) -> Path | None:
    base = start if start.is_dir() else start.parent
    if not base.is_dir():
        return None
    root = _run(["git", "rev-parse", "--show-toplevel"], base)
    return Path(root) if root else None


def resolve_identity(file_path: Path) -> dict:
    identity = dict(DEFAULTS)

    machine = Path.home() / ".config" / "dotfiles" / "identity.json"
    identity.update({k: v for k, v in _load_json(machine).items() if v})

    root = git_root(file_path) or file_path.parent

    # git config is evaluated inside the repo, so ~/.gitconfig includeIf rules
    # select the right persona (personal vs work) without any extra plumbing.
    name = _run(["git", "config", "--get", "user.name"], root)
    email = _run(["git", "config", "--get", "user.email"], root)
    if name:
        identity["author"] = name
    if email:
        identity["email"] = email

    for candidate in (root / ".agent-identity.json", root / ".cursor" / "identity.json"):
        identity.update({k: v for k, v in _load_json(candidate).items() if v})

    identity.setdefault("project", root.name)
    if not identity.get("project"):
        identity["project"] = root.name
    return identity


def is_dockerfile(path: Path) -> bool:
    return path.name == "Dockerfile" or path.name.startswith("Dockerfile.")


def template_name_for(path: Path) -> str | None:
    if is_dockerfile(path):
        return "dockerfile.tmpl"
    return EXT_TEMPLATE.get(path.suffix.lower())


def should_skip(path: Path) -> bool:
    if any(part in SKIP_DIR_PARTS for part in path.parts):
        return True
    if path.suffix.lower() in SKIP_SUFFIXES:
        return True
    if path.name in SKIP_NAMES:
        return True
    return template_name_for(path) is None


def has_header(text: str) -> bool:
    return HEADER_MARK in "\n".join(text.splitlines()[:40])


def is_k8s_manifest(text: str, path: Path) -> bool:
    """K8s/Helm manifests must start with apiVersion — never prepend to those."""
    if path.suffix.lower() not in {".yml", ".yaml"}:
        return False
    for line in text.splitlines()[:30]:
        stripped = line.strip()
        if not stripped or stripped.startswith("#"):
            continue
        return stripped.startswith(("apiVersion:", "{{-", "{{"))
    return False


def render_header(template: str, identity: dict, filename: str) -> str:
    fmt = identity.get("date_format") or DEFAULTS["date_format"]
    return (
        template.replace("{{FILE}}", filename)
        .replace("{{DATE}}", datetime.now().strftime(fmt))
        .replace("{{AUTHOR}}", str(identity.get("author", DEFAULTS["author"])))
        .replace("{{EMAIL}}", str(identity.get("email", DEFAULTS["email"])))
        .replace("{{PROJECT}}", str(identity.get("project", "project")))
    )


def apply_header(path: Path) -> str | None:
    """Prepend a header if the file needs one.

    Returns a short human-readable message when a header was written, else None.
    """
    if not path.is_file() or should_skip(path):
        return None
    try:
        text = path.read_text(encoding="utf-8")
    except (OSError, UnicodeDecodeError):
        return None
    if has_header(text) or is_k8s_manifest(text, path):
        return None

    tmpl_path = templates_dir() / template_name_for(path)
    if not tmpl_path.is_file():
        return None

    header = render_header(
        tmpl_path.read_text(encoding="utf-8"), resolve_identity(path), path.name
    )
    if not header.endswith("\n"):
        header += "\n"
    if text and not text.startswith("\n"):
        header = header.rstrip("\n") + "\n\n"

    try:
        path.write_text(header + text, encoding="utf-8")
    except OSError:
        return None
    return f"Prepended standard file header to {path.name}"
