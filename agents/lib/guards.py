#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
@File           :   guards.py
@Date           :   Aug 15, 2026 19:07:44
@Author         :   Aakara
@MailTo         :   aakara.dev@gmail.com
@Project        :   dotfiles

Safety classifiers shared by the Claude Code and Cursor hook packs.

Pure functions, no I/O and no protocol knowledge: each returns a verdict plus a
human-readable reason. The per-IDE wrappers translate a verdict into whatever
JSON their host expects. Keeping the patterns here means a rule added for one
agent is immediately live for the other.
"""

from __future__ import annotations

import re
import shlex
from pathlib import Path

# ── Verdicts ──────────────────────────────────────────────────────────────────
ALLOW = "allow"
ASK = "ask"
DENY = "deny"

# ── Shell commands ────────────────────────────────────────────────────────────
# `rm` carrying both a recursive and a force flag, in any order or spelling
# (-rf, -fr, -r -f, --recursive --force). The lookaheads check the flags; the
# tail consumes them so the caller's pattern anchors on the target.
_RM_RF = (
    r"(^|\s)rm\s+"
    r"(?=(?:\S+\s+)*?-(?:-recursive\b|[a-zA-Z]*[rR]))"
    r"(?=(?:\S+\s+)*?-(?:-force\b|[a-zA-Z]*f))"
    r"(?:-{1,2}[a-zA-Z-]+\s+)+"
)

# Catastrophic and effectively unrecoverable — never run these.
DENY_PATTERNS: list[tuple[str, str]] = [
    (_RM_RF + r"/\*?(\s|$)", "recursive force-delete of the filesystem root"),
    (
        _RM_RF + r"(~|\$HOME|\"\$HOME\"|\$\{HOME\})/?\*?(\s|$)",
        "recursive force-delete of the home directory",
    ),
    (r"(^|\s)mkfs\.", "filesystem format"),
    (r"(^|\s)dd\s+.*\bof=/dev/(disk|rdisk|sd|nvme)", "raw write to a block device"),
    (r">\s*/dev/(disk|rdisk|sd|nvme)", "raw write to a block device"),
    (r"(^|\s):\(\)\s*\{.*\|.*&\s*\}\s*;", "fork bomb"),
    (
        r"(^|\s)chmod\s+-R\s+777\s+/(\s|$)",
        "world-writable permissions on the filesystem root",
    ),
]

# Destructive but legitimate — surface to the human before running.
ASK_PATTERNS: list[tuple[str, str]] = [
    # Kubernetes
    (r"kubectl\s+delete\s+(ns|namespace)\b", "deletes a Kubernetes namespace"),
    (r"kubectl\s+delete\s+.*--all\b", "deletes every resource of a kind"),
    (r"kubectl\s+drain\b", "drains a node"),
    (r"helm\s+uninstall\b", "uninstalls a Helm release"),
    (r"helm\s+rollback\b", "rolls a Helm release back"),
    # Terraform / IaC
    (r"terraform\s+destroy\b", "destroys Terraform-managed infrastructure"),
    (r"terraform\s+apply\b.*-auto-approve", "applies Terraform without confirmation"),
    (r"terraform\s+state\s+(rm|mv)\b", "rewrites Terraform state"),
    (r"terragrunt\s+destroy\b", "destroys Terragrunt-managed infrastructure"),
    (r"pulumi\s+destroy\b", "destroys Pulumi-managed infrastructure"),
    # Azure
    (r"az\s+group\s+delete\b", "deletes an Azure resource group"),
    (r"az\s+aks\s+delete\b", "deletes an AKS cluster"),
    (r"az\s+storage\s+(account|container)\s+delete\b", "deletes Azure storage"),
    (r"az\s+keyvault\s+(delete|purge)\b", "deletes an Azure Key Vault"),
    # Databricks
    (r"databricks\s+(clusters|jobs)\s+delete\b", "deletes a Databricks cluster or job"),
    (r"databricks\s+fs\s+rm\b.*-r", "recursively deletes DBFS paths"),
    # Git
    # The lookahead sits immediately after `push` so it scans the whole remainder;
    # placed later it would only see the text after the flag and let
    # `--force-with-lease` through.
    (
        r"git\s+push\s+(?!.*--force-with-lease).*(--force|(?<![\w-])-f)\b",
        "force-pushes",
    ),
    (r"git\s+reset\s+--hard\b", "discards uncommitted work"),
    (r"git\s+clean\s+-[a-zA-Z]*[fd]", "deletes untracked files"),
    (r"git\s+branch\s+-D\b", "force-deletes a branch"),
    # Containers
    (r"docker\s+system\s+prune\s+.*-a", "prunes all Docker images and volumes"),
    (r"docker\s+volume\s+rm\b", "deletes a Docker volume"),
    (r"nerdctl\s+system\s+prune\s+.*-a", "prunes all containerd images"),
    # Databases
    (r"\bDROP\s+(TABLE|DATABASE|SCHEMA)\b", "drops a database object"),
    (r"\bTRUNCATE\s+TABLE\b", "truncates a table"),
    (r"\bDELETE\s+FROM\b(?!.*\bWHERE\b)", "unqualified DELETE with no WHERE clause"),
    # Package managers with global reach
    (r"brew\s+uninstall\s+.*--force", "force-uninstalls Homebrew packages"),
    (r"(^|\s)sudo\s+rm\b", "privileged delete"),
]

_DENY_RE = [(re.compile(p, re.IGNORECASE), why) for p, why in DENY_PATTERNS]
_ASK_RE = [(re.compile(p, re.IGNORECASE), why) for p, why in ASK_PATTERNS]

# Separators Claude Code itself uses to split compound commands. We evaluate the
# whole string too, so a pattern spanning a pipe is still caught.
_SPLIT_RE = re.compile(r"&&|\|\||;|\|&|\||\n")


# Commands that copy file contents somewhere the transcript can see. Read()
# permission rules and the Read hook never see a Bash call, so `cat .env` would
# sail past them; the path arguments of these commands are classified as reads.
_READERS = {
    "cat",
    "bat",
    "less",
    "more",
    "head",
    "tail",
    "nl",
    "strings",
    "xxd",
    "od",
    "hexdump",
    "base64",
    "grep",
    "egrep",
    "fgrep",
    "rg",
    "awk",
    "sed",
    "cut",
    "sort",
    "jq",
    "yq",
    "cp",
    "scp",
    "rsync",
    "source",
    ".",
    "openssl",
    "diff",
}
_WRAPPERS = {"sudo", "command", "env", "nice", "time", "xargs"}
_UPLOADERS = {"curl", "xh", "http", "https", "wget"}
_REDIRECT_RE = re.compile(r"<\s*([^\s<>|;&]+)")


def _segment_paths(segment: str) -> list[str]:
    """File paths a single shell segment would read, best effort."""
    paths = _REDIRECT_RE.findall(segment)
    try:
        tokens = shlex.split(segment, comments=True)
    except ValueError:
        tokens = segment.split()

    # Skip leading VAR=value assignments and wrappers like sudo/env.
    while tokens and (
        ("=" in tokens[0] and not tokens[0].startswith("-")) or tokens[0] in _WRAPPERS
    ):
        tokens = tokens[1:]
    if not tokens:
        return paths

    name = Path(tokens[0]).name
    for tok in tokens[1:]:
        if name in _READERS and not tok.startswith("-"):
            paths.append(tok)
        # curl -d @file, --data-binary @file, -F key=@file; xh/http key=@file
        if "@" in tok and name in _UPLOADERS:
            paths.append(tok.split("@", 1)[1])
    return paths


def classify_command(command: str) -> tuple[str, str]:
    """Return (verdict, reason) for a shell command."""
    if not command or not command.strip():
        return ALLOW, ""

    parts = [s.strip() for s in _SPLIT_RE.split(command) if s.strip()]
    segments = [command] + parts

    for segment in segments:
        for pattern, why in _DENY_RE:
            if pattern.search(segment):
                return DENY, f"Blocked — {why}."

    path_verdicts = [classify_path(p) for seg in parts for p in _segment_paths(seg)]
    for verdict, reason in path_verdicts:
        if verdict == DENY:
            return DENY, reason

    for segment in segments:
        for pattern, why in _ASK_RE:
            if pattern.search(segment):
                return ASK, f"This command {why} — confirm before running."

    for verdict, reason in path_verdicts:
        if verdict == ASK:
            return ASK, reason

    return ALLOW, ""


# ── Sensitive file paths ──────────────────────────────────────────────────────
# Never readable, even with confirmation: reading these into a transcript is the
# leak itself.
SECRET_PATH_DENY = [
    r"/\.config/sops/age/keys\.txt$",
    r"/sops/age/keys\.txt$",
    r"/\.ssh/id_[^/.]+$",
    r"/\.aws/credentials$",
    r"/\.gnupg/",
    r"\.agekey$",
]

SECRET_PATH_ASK = [
    r"(^|/)\.env$",
    r"(^|/)\.env\.[^/]+$",
    r"\.pem$",
    r"\.key$",
    r"\.p12$",
    r"\.pfx$",
    r"\.pkcs12$",
    r"(^|/)id_rsa",
    r"(^|/)id_ed25519",
    r"(^|/)id_ecdsa",
    r"(^|/)kubeconfig",
    r"/\.kube/config$",
    r"(^|/)credentials(\.[^/]+)?$",
    r"(^|/)secrets?(\.[^/]+)?$",
    r"service-account.*\.json$",
    r"\.databrickscfg$",
    r"(^|/)\.netrc$",
    r"\.npmrc$",
    r"\.pypirc$",
]

# Templates and examples are safe — they exist to be read.
SECRET_PATH_SAFE = [
    r"\.example$",
    r"\.sample$",
    r"\.template$",
    r"\.tmpl$",
    r"\.dist$",
    r"\.enc\.env$",  # sops ciphertext
    r"\.md$",
]

_DENY_PATH_RE = [re.compile(p, re.IGNORECASE) for p in SECRET_PATH_DENY]
_ASK_PATH_RE = [re.compile(p, re.IGNORECASE) for p in SECRET_PATH_ASK]
_SAFE_PATH_RE = [re.compile(p, re.IGNORECASE) for p in SECRET_PATH_SAFE]


def classify_path(raw_path: str) -> tuple[str, str]:
    """Return (verdict, reason) for a file about to be read."""
    if not raw_path:
        return ALLOW, ""
    path = str(Path(raw_path).expanduser())

    for pattern in _SAFE_PATH_RE:
        if pattern.search(path):
            return ALLOW, ""

    for pattern in _DENY_PATH_RE:
        if pattern.search(path):
            return DENY, (
                f"Blocked: {Path(path).name} holds private key material that must "
                "never enter a transcript."
            )

    for pattern in _ASK_PATH_RE:
        if pattern.search(path):
            return ASK, (
                f"{Path(path).name} may contain credentials — confirm before reading."
            )

    return ALLOW, ""


# ── Secrets pasted into a prompt ──────────────────────────────────────────────
PROMPT_PATTERNS: list[tuple[str, str]] = [
    (r"-----BEGIN [A-Z ]*PRIVATE KEY-----", "a PEM private key block"),
    (r"-----BEGIN OPENSSH PRIVATE KEY-----", "an OpenSSH private key"),
    (r"\bglpat-[A-Za-z0-9_\-]{20,}", "a GitLab personal access token"),
    (r"\bgh[pousr]_[A-Za-z0-9]{36,}", "a GitHub token"),
    (r"\bdapi[a-f0-9]{32}", "a Databricks personal access token"),
    (r"AccountKey=[A-Za-z0-9+/=]{40,}", "an Azure storage account key"),
    (r"\bSharedAccessSignature\b.*\bsig=", "an Azure SAS token"),
    (r"\beyJ[A-Za-z0-9_\-]{10,}\.[A-Za-z0-9_\-]{10,}\.[A-Za-z0-9_\-]{10,}", "a JWT"),
    (r"\bAKIA[0-9A-Z]{16}\b", "an AWS access key id"),
    (
        r"(?i)\b(password|passwd|secret|client_secret|api[_-]?key|token)\s*[:=]\s*"
        r"[\"']?[^\s\"']{12,}",
        "an inline credential assignment",
    ),
    (
        r"(?i)\b(postgres(ql)?|mysql|mongodb(\+srv)?|oracle)://[^\s:]+:[^\s@]+@",
        "a database connection string with an embedded password",
    ),
]

_PROMPT_RE = [(re.compile(p), why) for p, why in PROMPT_PATTERNS]

# High-confidence patterns worth hard-blocking rather than warning about.
_HARD_BLOCK = {
    "a PEM private key block",
    "an OpenSSH private key",
    "a GitLab personal access token",
    "a GitHub token",
    "a Databricks personal access token",
    "an Azure storage account key",
}


def classify_prompt(text: str) -> tuple[str, str]:
    """Return (verdict, reason) for text the user is about to submit.

    DENY means "refuse to submit"; ASK means "warn but continue" — note that
    Claude Code's UserPromptSubmit hook has no interactive 'ask', so the wrapper
    maps ASK onto a visible warning.
    """
    if not text:
        return ALLOW, ""
    for pattern, why in _PROMPT_RE:
        if pattern.search(text):
            verdict = DENY if why in _HARD_BLOCK else ASK
            return verdict, (
                f"Your message appears to contain {why}. Redact it before sending — "
                "anything pasted here is stored in the session transcript."
            )
    return ALLOW, ""
