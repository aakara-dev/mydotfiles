---
name: python
description: Python conventions — uv, typing, logging, layout. Loads when editing .py files or pyproject.toml.
paths: ["**/*.py", "**/pyproject.toml"]
---

# Python

## Tooling
- `uv` only: `uv add <pkg>`, `uv sync`, `uv run <cmd>`. Deps in `pyproject.toml`, commit `uv.lock`.
- Venvs are central: `uvenv` creates `~/.venvs/<project>-py<X.Y>` and a `.venv` symlink.
  Never `python -m venv` (a real `.venv` under OneDrive corrupts).
- Verify with `uv run ruff check . && uv run ruff format --check . && uv run pytest`.

## Code
- Type hints on public functions; `pathlib.Path` over `os.path`.
- CLI entrypoints behind `if __name__ == "__main__":`.

## Logging — never `print()` in library or job code
- Each module: `logger = logging.getLogger(__name__)`.
- `logging.basicConfig(...)` exactly once, at the entry point; libraries never call it.
- Format: `"%(asctime)s | %(levelname)-8s | %(name)-20s | %(filename)s:%(lineno)-4d | %(message)s"`, datefmt `"%Y-%m-%d %H:%M:%S"`.
- Lazy `%`-style args (`logger.debug("id=%s", item.id)`); structured context as `key=value`.
- Every `except` logs with `logger.exception(...)` or `exc_info=True`; never swallow.
- Levels: DEBUG internals · INFO lifecycle · WARNING retry/fallback · ERROR failed op · CRITICAL fatal config/dependency.
