#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
@File           :   headers.py
@Date           :   Aug 15, 2026 19:04:11
@Author         :   Aakara
@MailTo         :   aakara.dev@gmail.com
@Project        :   dotfiles

Standard file-header rendering, shared by the Claude Code and Cursor hook packs.

IDE-agnostic on purpose: the thin wrappers in agents/claude/.claude/hooks and
agents/cursor/.cursor/hooks translate their own JSON protocol and then call in
here, so the template mapping, skip rules and identity resolution exist once.

Identity resolution order (later wins):
    1. DEFAULTS below
    2. ~/.config/dotfiles/identity.json    — per-machine default
    3. `git config user.name` / `user.email` evaluated IN the repo directory,
       which means the includeIf rules in ~/.gitconfig pick personal vs work
       automatically.
    4. <git root>/.agent-identity.json     — per-repo override
"""

from __future__ import annotations

import json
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
    "node_modules",
    ".venv",
    "venv",
    ".git",
    ".terraform",
    "dist",
    "build",
    "__pycache__",
    ".uv",
    ".mypy_cache",
    ".pytest_cache",
    ".ruff_cache",
    "target",
    ".gradle",
    ".idea",
    "site-packages",
}

SKIP_SUFFIXES = {".md", ".json", ".lock", ".txt", ".csv", ".parquet", ".ipynb"}

SKIP_NAMES = {
    "poetry.lock",
    "uv.lock",
    "package-lock.json",
    "yarn.lock",
    "pnpm-lock.yaml",
    "Cargo.lock",
    "go.sum",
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


def templates_dir() -> Path:
    # agents/lib/headers.py -> agents/templates/headers; resolve() follows the
    # stow symlinks back into the repo.
    return Path(__file__).resolve().parent.parent / "templates" / "headers"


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

    repo_identity = _load_json(root / ".agent-identity.json")
    identity.update({k: v for k, v in repo_identity.items() if v})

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


def _merge_docstring(header: str, text: str) -> tuple[str, str]:
    body = text.lstrip()
    for quote in ('"""', "'''"):
        if body.startswith(quote):
            end = body.find(quote, len(quote))
            if end == -1:
                break
            doc = body[len(quote) : end].strip("\n")
            rest = body[end + len(quote) :].lstrip("\n")
            closing = header.rstrip("\n").rfind('"""')
            merged = header[:closing] + "\n" + doc + "\n" + header[closing:]
            return merged, rest
    return header, text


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
    # zsh files are sourced, not executed: a bash shebang on them is wrong.
    if path.suffix == ".zsh" and header.startswith("#!"):
        header = header.partition("\n")[2]
    # Keep the file's own interpreter line (it may be zsh, python3 -I, ...) and
    # drop the template's, so the result never has two shebangs.
    if header.startswith("#!") and text.startswith("#!"):
        shebang, _, text = text.partition("\n")
        header = shebang + "\n" + header.partition("\n")[2]
        text = text.lstrip("\n")
    # Python: the header IS the module docstring. Fold an existing docstring into
    # it, otherwise the original becomes a stray expression and breaks
    # `from __future__` imports.
    if path.suffix == ".py":
        header, text = _merge_docstring(header, text)
    if text and not text.startswith("\n"):
        header = header.rstrip("\n") + "\n\n"

    try:
        path.write_text(header + text, encoding="utf-8")
    except OSError:
        return None
    return f"Header prepended to {path.name}; re-read before editing its first lines."
