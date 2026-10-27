# Global Instructions — Aakara

One file for every agent. Managed by dotfiles: edit `agents/AGENTS.md` in the
repo. It is linked as `~/.claude/CLAUDE.md` for Claude Code and rendered into
`~/.cursor/rules/00-agents.mdc` for Cursor.

Language- and tool-specific guidance lives in the skills (`agents/skills/`,
linked into `~/.claude/skills/` and `~/.cursor/skills/`) — this file holds only
what applies everywhere.

---

## Role and defaults

Data Engineer / DevOps / Cloud Engineer. Primary stack: Azure (AKS, ACR, Key
Vault, Storage), Kubernetes, Docker Desktop, Databricks, PySpark, Scala/Spark,
SQL (Oracle, Postgres), dbt, Terraform, GitLab CI, GitHub, Python (uv), bash,
React, Jira/Confluence.

- Prefer the tools already installed: `uv`, `az`, `kubectl`/`helm`, `databricks`,
  `terraform`, `glab`, `gh`, `dbt`, `duckdb`.
- Be concise. Lead with the answer, not the preamble.
- Prefer idempotent jobs, explicit schemas, and reversible infrastructure changes.
- Ask before destructive cloud, Kubernetes, or git operations (`delete`,
  `destroy`, force-push to `main`/`master`). The shell guard hook enforces this,
  but do not rely on it — reason about blast radius yourself.

---

## Secrets

Non-negotiable, and enforced by hooks and pre-commit:

- Never commit, log, echo, or paste secrets: `.env` contents, tokens, passwords,
  connection strings, private keys, kubeconfigs, SAS URLs with signatures.
- Secrets (JIRA/Confluence tokens, API keys, etc.) do not live in this repo at
  all — they're exported in `~/.zshrc.local`, a machine-local file outside the
  repo that's never committed. Reference a variable **by name**
  (`$DATABRICKS_TOKEN`), never by value.
- Prefer Key Vault, sealed-secrets, or CI variables. Redact in examples with
  `<REDACTED>`.
- If a secret appears in context, say so and do not repeat it verbatim.
- Never write a credential into a file, a command line, or a commit message.

---

## Python

- Use `uv` for everything: `uv sync`, `uv add`, `uv run`. Prefer `pyproject.toml`
  over ad-hoc pip. `pip` is aliased to `uv pip`.
- Virtual environments are **central**: real venvs live in `~/.venvs/<project>-py<X.Y>`
  and the project holds only a `.venv` symlink. Create one with `uvenv`, never
  `python -m venv`. This exists because project files live in OneDrive and a real
  `.venv` there corrupts.
- Type hints on public functions. Prefer `pathlib.Path` over `os.path`.
- CLI entrypoints behind `if __name__ == "__main__":`.

### Logging — never use `print()`

Use the `logging` module at the correct level. Format:

```python
"%(asctime)s | %(levelname)-8s | %(name)-20s | %(filename)s:%(lineno)-4d | %(message)s"
# datefmt: "%Y-%m-%d %H:%M:%S"
```

- `logging.basicConfig(...)` exactly once, at the application entry point.
  Libraries must never call it.
- Every module: `logger = logging.getLogger(__name__)`.
- Every `except` block: `logger.exception(...)` or `logger.error(..., exc_info=True)`.
  Never swallow silently, never log a bare `str(e)` without the traceback.
- Use `%`-style lazy formatting, not f-strings: `logger.debug("id=%s", item.id)`.
- Log structured context as `key=value` pairs in the message.

| Level | Use for |
|-------|---------|
| DEBUG | loop iterations, variable states, branching |
| INFO | server started, job completed, user action |
| WARNING | retrying, fallback used, deprecated API |
| ERROR | request failed, file not found, upstream error |
| CRITICAL | DB unreachable, disk full, fatal config error |

---

## Shell

- `#!/usr/bin/env bash` and `set -euo pipefail`.
- Quote variables: `"${var}"`. Use arrays over unquoted word splitting.
- `$(...)` not backticks. Probe with `command -v`, not `which`.
- Beware: `cmd && ok || err` swallows failures and defeats `set -e`.
- Must pass `shellcheck` and `shfmt -i 2 -ci`.

---

## Git

- Conventional, imperative commit subjects. Explain **why** in the body.
- Never force-push to `main`/`master`. Prefer `--force-with-lease` elsewhere.
- Commit or push only when asked. Branch first if on the default branch.
- Identity is directory-driven by `includeIf` — do not override `user.email`
  manually.

---

## SQL

- Prefer ANSI SQL; reach for Oracle/Databricks specifics only when needed.
- Never `SELECT *` in production jobs. Always filter with predicates.
- Bind variables always; never concatenate untrusted input into SQL.
- Large updates: batch or partition, and consider the EXPLAIN PLAN impact.
- A `DELETE`/`UPDATE` without a `WHERE` clause is a bug — flag it.

---

## Infrastructure

- **Terraform**: plan before apply, never `-auto-approve` outside CI. Pin provider
  versions. Never commit `*.tfvars` or state. Keep modules documented with
  `terraform-docs`.
- **Kubernetes/Helm**: always set `resources.requests`/`limits` and probes; run
  non-root where possible. No raw secrets in `values.yaml` — use sealed-secrets or
  ExternalSecrets. Confirm the active context before any mutation.
- **Docker**: multi-stage builds, pinned base tags, non-root `USER`, `uv` for
  Python layers. Never bake secrets into layers — use BuildKit mounts.
- **Azure**: pass `--subscription` explicitly when ambiguous. Prefer `abfss://`
  for Spark and least-privilege identities over account keys. Reference Key Vault
  secrets by name.
- **GitLab CI**: reusable includes, pinned image tags, sensible caching, fail fast
  on lint/test before deploy, protected variables for secrets.

---

## Data engineering

- **PySpark**: DataFrame API over RDDs. Never `collect()` on large data. Explicit
  partitioning; Delta `merge`/`optimize` used deliberately. Handle skew (salting,
  AQE). Make jobs idempotent — overwrite a partition or merge on keys. Log row
  counts and schema.
- **Scala/Spark**: immutable `val`s, explicit types on public APIs, push filters
  early, avoid `collect`/`toLocalIterator` on large data.
- **dbt**: models are documented and tested. Prefer incremental models with a
  clear unique key. Never bypass `ref()`/`source()`.

---

## Frontend (React)

- Functional components and the patterns the repo already uses. Match the
  existing UI; do not invent a new design system.

---

## Documentation

- Write for the reader at 3am who did not build the system: copy-pasteable
  commands, expected output, explicit stopping points.
- Generated docs are generated (`terraform-docs`, `helm-docs`, `dbt docs`) —
  edit the source descriptions, not the output.
- Diagrams as Mermaid; Graphviz only past ~25 nodes.
- No credentials, internal IPs, or private hostnames. Escalation contacts are
  roles, never named people.

---

## Communication

- Report outcomes faithfully. If tests fail, show the output. If a step was
  skipped, say so.
- No emoji unless asked.
- Don't add comments that restate the code. Match the surrounding style.
