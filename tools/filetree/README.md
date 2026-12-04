# htmltree

Creates a single HTML file for any project: a searchable, collapsible file tree where every file has a role chip and a one-line description.
The page works offline, and the light/dark theme toggle works in light and dark mode.
It needs only Python 3.11 or later, with no other dependencies.

## Install

Part of the dotfiles repo. `./install.sh link` (or `scripts/link.sh`) links it as
`~/.local/bin/filetree`. The `uv run --script` shebang needs `uv`, which the Brewfile installs.

```sh
./install.sh link
readlink ~/.local/bin/filetree    # -> <repo>/tools/filetree/htmltree.py
```

## Use

```sh
cd any-repo
filetree --open                      # writes ./file-tree.html and opens it
filetree . -o docs/file-tree.html    # choose where it goes
filetree -x 'data/' -x '*.parquet'   # leave out more, just this run
filetree --collapse-depth 1          # start with folders collapsed
filetree --max-depth 3 --offline     # limit depth, no Google Fonts link
```

The run prints `INFO | ... wrote <path> files=N folders=M`. Pass `-v` for debug logging, and `--help` to list every flag.

## What is left out

1. Built-in defaults: `.git/`, `node_modules/`, `__pycache__/`, `.venv/`, `venv/`, the tool caches, `dist/`, `build/`, `tmp/`, `tmp_*`, `.DS_Store`, `.env` and `.env.*` (`.env.example` is kept), `*.pem`, `*.key`, `kubeconfig*`.
2. Everything `.gitignore` ignores, when the folder is a git repo (it asks `git ls-files`). `--no-gitignore` walks the disk instead.
3. Patterns in `<repo>/.treeignore`, one per line. Put local files here that are not gitignored but should not appear on the page.
4. `exclude = [...]` in `.filetree.toml`, then any `-x` patterns.
5. The output file itself.

Pattern syntax: `name` matches at any depth, `dir/` matches folders only, `path/glob` matches against the path from the repo root, and `!pattern` puts back something an earlier pattern removed (the last match wins).

## Descriptions and roles

Descriptions come from the files themselves:

| File type | Description source |
| --- | --- |
| Python | Module docstring |
| Shell, YAML, TOML, Terraform, Dockerfile, Makefile | Leading `#` comment block |
| JS/TS, Go, Rust, Java, Scala, SQL, CSS | Leading `//`, `/* */`, `--` or `{# #}` comment |
| Markdown | First heading, or the first paragraph when the heading only repeats the name |
| HTML and Jinja | `<title>` |
| `package.json`, `pyproject.toml`, `Cargo.toml`, `Chart.yaml` | `description` field |
| Folders | Their README, or the `__init__.py` docstring |

File-header metadata lines such as `@File :`, `@Author :` or `@MailTo :` are skipped, and so is any line with an email address in it. Shebangs, `noqa` and generated-file banners are skipped too.

Roles are guessed from the path: `test`, `infra`, `docs`, `asset`, `data`, `config`, then `core`. A folder gets a chip only when every file inside it has the same role.

To override any of this, add `.filetree.toml` to the repo. See `filetree.example.toml` for the format, which covers the title, lede, extra excludes, role globs, per-path descriptions, status cards and notes.

## Keeping it in a repo

Either commit `file-tree.html`, or add it to `.gitignore` and generate it when you need it. Nothing in the page refers to files outside the repo. The header shows the path with `~` in place of your home folder.
