# Python environments — the central venv model

## The problem this solves

Work projects live under `~/onedrive/`. A virtualenv is tens of thousands of
small files with absolute paths baked into its scripts. OneDrive syncing that
produces, in roughly this order: a very slow sync, then partially-uploaded
binaries, then a venv that fails in ways that look like package bugs.

Deleting `.venv` and recreating it fixes it — until the next sync.

## The model

Real virtualenvs live **outside** any synced directory:

```
~/.venvs/
├── lion-py3.12/            ← the real venv
├── bedrock2/
└── mvislab/
```

The project keeps only a pointer:

```
~/onedrive/iqvia/lion/
├── .venv -> ~/.venvs/lion-py3.12     ← symlink; IDEs follow it
└── .uv/venv-path                     ← plain text; the shell hook reads it
```

OneDrive syncs a symlink and a one-line text file. Nothing else.

This is conda-like in the way that matters — named environments in one central
place, activated by name from anywhere — while staying pure `uv`.

## Daily use

```bash
cd ~/onedrive/iqvia/lion
uvenv                       # create or reuse ~/.venvs/lion-py3.12, link, activate
uvenv 3.11                  # pin a Python version
uvenv 3.12 lionlab          # give the env an explicit name

workon <TAB>                # activate any central env by name, from anywhere
lsvenv                      # list them
uvinfo                      # what is active, and where it really lives
va                          # re-activate the nearest project env
pynew myproject 3.12        # uv init + uvenv in one step
uvdoctor                    # find in-tree .venv directories (unsafe)
```

Version resolution for `uvenv`, in order: explicit argument →
`.python-version` → `uv python find` → the running `python3`.

## Auto-activation

`modules/python.zsh` registers a `chpwd` hook. On every directory change it walks
up looking for `.venv/bin/activate` or `.uv/venv-path`, and:

- activates the project's env when you enter its tree
- **stays** active as you move between subdirectories
- deactivates only when you leave the project entirely

It compares **physical** paths (`pwd -P`), so the symlink indirection does not
cause repeated activate/deactivate churn.

## IDE setup

| Editor | How it resolves the interpreter | Action needed |
|--------|--------------------------------|---------------|
| PyCharm / IntelliJ | Follows the `.venv` symlink natively | None — open the project |
| VS Code | `.vscode/settings.json` → `python.defaultInterpreterPath` | Written by `uvenv` if `.vscode/` exists |
| Zed | `.zed/settings.json` → pyright `venvPath`/`venv` | Written by `uvenv` if `.zed/` exists |
| Any terminal-based editor | `.envrc` + direnv | Written by `uvenv` always |

Force the IDE files to be written even when the directories do not yet exist:

```bash
UVENV_WRITE_IDE=1 uvenv
```

If PyCharm shows the interpreter as invalid, it has usually cached a previous
path: **Settings → Project → Python Interpreter → Add → Existing environment**,
and point it at `<project>/.venv/bin/python` (the symlink, not the real path — so
it keeps working if the env is recreated).

## OneDrive exclusions

`uvenv` appends `.venv`, `.uv/`, `__pycache__/` and `.envrc` to the project
`.gitignore`. Also exclude them from sync itself:

- **OneDrive → Settings → Account → Choose folders** for whole directories, or
- append `.nosync` to a folder name, or
- keep generated artifacts out of the synced tree entirely.

Run `uvdoctor` periodically. It reports any project where `.venv` is a real
directory rather than a symlink — that is a project about to corrupt.

## Where packages come from

- **Project dependencies**: `uv add`, `uv sync`, `uv run`. `pip` is aliased to
  `uv pip`, and `PIP_REQUIRE_VIRTUALENV=true` prevents accidental system installs.
- **Standalone CLIs** (ruff, mypy, yamllint; dbt/sqlfluff with the `data` bundle): `brew/uv-tools.txt` and `brew/extra/uv-tools.txt`,
  installed with `uv tool install` into `~/.local/bin`. These never enter a
  project venv, so a project's dependency resolution cannot break your tooling.
- **Python itself**: `uv python install 3.12`. pyenv is no longer installed or
  configured; uv manages interpreters.

## Troubleshooting

**The env does not auto-activate.**
`uvinfo` — check `.uv/venv-path` exists and points somewhere real. If the central
env was deleted, re-run `uvenv`.

**`pip install` refuses to run.**
That is `PIP_REQUIRE_VIRTUALENV=true` doing its job. Activate an env, or use
`uv tool install` for a standalone CLI.

**The venv broke after a machine change.**
Venvs contain absolute paths and are not portable. `~/.venvs` is deliberately not
synced. Recreate: `cd <project> && rm -rf .venv && uvenv && uv sync`.

**Wrong Python version.**
`echo "3.11" > .python-version` then `uvenv`.
