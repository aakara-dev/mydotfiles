---
name: python
description: >-
  Python conventions — uv, central venvs, typing, logging. Loads when editing
  .py files or pyproject.toml.
paths: ["**/*.py", "**/pyproject.toml"]
---

# Python

## Tooling
- `uv` only: `uv add <pkg>`, `uv sync`, `uv run <cmd>`. Deps in `pyproject.toml`,
  commit `uv.lock`. `pip` is aliased to `uv pip`.
- Venvs are central: `uvenv` creates `~/.venvs/<project>-py<X.Y>` and a `.venv`
  symlink. Never `python -m venv` — a real `.venv` under OneDrive corrupts.
- Verify with `uv run ruff check . && uv run ruff format --check . && uv run pytest`.

## Code
- Type hints on public functions; `pathlib.Path` over `os.path`.
- CLI entrypoints behind `if __name__ == "__main__":`.

## Logging — never `print()`
- Every module: `logger = logging.getLogger(__name__)`.
- `logging.basicConfig(...)` exactly once, at the entry point. Libraries never call it.
- Format: `"%(asctime)s | %(levelname)-8s | %(name)-20s | %(filename)s:%(lineno)-4d | %(message)s"`,
  datefmt `"%Y-%m-%d %H:%M:%S"`.
- Lazy `%`-style args, not f-strings: `logger.debug("id=%s", item.id)`. Context as `key=value`.
- Every `except` logs with `logger.exception(...)` or `exc_info=True`. Never swallow,
  never log a bare `str(e)` without the traceback.

| Level | Use for |
|-------|---------|
| DEBUG | loop iterations, variable states, branching |
| INFO | server started, job completed, user action |
| WARNING | retrying, fallback used, deprecated API |
| ERROR | request failed, file not found, upstream error |
| CRITICAL | DB unreachable, disk full, fatal config error |
