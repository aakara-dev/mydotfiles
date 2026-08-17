# dotfiles

Profile-layered macOS dotfiles for two machines:

| Profile | Machine | Agent | Container runtime | Git identity |
|---------|---------|-------|-------------------|--------------|
| `personal` | MacBook Pro M3 | Claude Code | Docker Desktop | Aakara |
| `work` | MacBook Pro M4 (Jamf) | Cursor | Rancher Desktop | Rajnish.Kumar |

One repo, cloned to both. `shared/` holds everything common; `personal/` and
`work/` add only what differs. Secrets never live in the repo — see
[Secrets](#secrets).

---

## Quick start

### A brand-new laptop

```bash
xcode-select --install                       # wait for it to finish
git clone <your-remote> ~/.mydotfiles        # any path works — see note below
cd ~/.mydotfiles

./install.sh --profile personal              # or: --profile work
```

> The clone can live anywhere. `link.sh` records the repo path in
> `~/.dotfiles-path`, and `.zshrc` reads it (falling back to resolving its own
> symlink), so `$DOTFILES` is always correct even if the two laptops keep the
> repo in different places.

Add any credentials to `~/.zshrc.local` (machine-local, never committed — see
[Secrets](#secrets)), then:

```bash
./install.sh mcp                             # personal only — wires up MCP servers
./install.sh doctor                          # verify everything
exec zsh
```

### A laptop already in use

The risky path, so it is staged. Nothing is destroyed — real files are backed up
to `<file>.bak.<timestamp>` and stale symlinks from a previous dotfiles install
are removed (the files they pointed at stay where they are).

```bash
git clone <your-remote> ~/.mydotfiles && cd ~/.mydotfiles

# 1. See exactly what would change. Touches nothing.
./install.sh --check

# 2. Look at the conflict list. If you want to KEEP your current files and pull
#    them into the repo instead of overwriting them:
bash scripts/link.sh --adopt
git diff                                     # review what your old files changed
git checkout .                               # discard, if you preferred the repo version

# 3. Otherwise link normally — your files are backed up, not lost.
./install.sh link

# 4. Install packages and verify.
./install.sh bootstrap
./install.sh doctor
```

Your originals:

```bash
ls ~/*.bak.* ~/.config/**/*.bak.*
mv ~/.zshrc.bak.20260815193905 ~/.zshrc      # restore one if you change your mind
```

### Adding a third machine

Clone, `./install.sh`, paste credentials into that machine's `~/.zshrc.local`.
No key exchange, no repo-side setup.

---

## Layout

```
.
├── install.sh                    entrypoint — --profile, --check, or a single step
│
├── shared/                       linked on BOTH machines
│   ├── Brewfile                  core CLI, TUI, data, docs, JVM/Scala
│   ├── uv-tools.txt              Python CLIs (dbt, sqlfluff, harlequin, …)
│   ├── npm-tools.txt             marp, mermaid
│   ├── zsh/                      .zshrc + .config/zsh/{path,exports,aliases,functions}
│   │   └── .config/zsh/modules/  one file per tool — AUTO-DISCOVERED
│   ├── git/                      .gitconfig + per-identity includes
│   ├── config/                   starship, and other ~/.config payloads
│   ├── templates/headers/        file-header templates — ONE copy, both agents
│   └── agent-lib/                guard + header logic shared by both agent packs
│
├── personal/                     M3 only
│   ├── claude/.claude/           CLAUDE.md, settings.json, skills, agents, hooks
│   ├── mcp-servers.json          MCP manifest (applied by scripts/mcp-install.sh)
│   └── zsh/…/profile.d/          personal-only shell config
│
├── work/                         M4 only
│   ├── cursor/.cursor/           rules, skills, hooks
│   └── zsh/…/profile.d/          work-only shell config
│
└── scripts/                      bootstrap link macos profile doctor
                                  mcp-install new-module new-skill uninstall
```

Secrets (JIRA/Confluence tokens, cloud keys, DB passwords) live in
`~/.zshrc.local` — outside the repo, never committed. See [Secrets](#secrets).

---

## Everyday commands

| Command | What it does |
|---------|--------------|
| `./install.sh doctor` | health check — symlinks, tools, brew drift, shell startup time |
| `./install.sh --check` | dry run; changes nothing |
| `reload` | restart the shell with new config |
| `scripts/new-module.sh <tool>` | scaffold a new shell module |
| `scripts/new-skill.sh <name>` | scaffold an agent skill for both packs |
| `uvenv` | create/attach the central venv for this project |
| `workon <TAB>` | activate any central venv by name |
| `uvdoctor` | find projects whose `.venv` is a real dir (OneDrive-unsafe) |
| `lineage file.sql` | table + column lineage |
| `tfdocs` | regenerate a Terraform module README |

---

## How it fits together

### Profiles

`install.sh --profile <name>` writes `~/.dotfiles-profile`. After that, everything
resolves it automatically. Without it, detection looks for Jamf/MDM enrollment or
a corporate `$HOME` and picks `work`, else `personal`.

```bash
scripts/profile.sh explain     # shows exactly how it resolved
```

### Linking

GNU Stow with `--no-folding`. That flag is load-bearing: without it stow links a
whole directory at once, and the second layer cannot contribute into the same
tree. With it, `~/.config/zsh/` is a real directory holding symlinks from both
`shared/` and the active profile.

`~/.claude` and `~/.cursor` stay real directories too, so the agents can keep
writing their session state there while only the curated files are symlinked.

### Adding a tool

No registry to update — `.zshrc` globs `modules/*.zsh` and `profile.d/*.zsh`.

```bash
scripts/new-module.sh terraform-cloud       # creates the module from a template
$EDITOR shared/zsh/.config/zsh/modules/terraform-cloud.zsh
echo 'brew "terraform-cloud"' >> shared/Brewfile
reload
```

Python CLIs go in `shared/uv-tools.txt`, npm CLIs in `shared/npm-tools.txt`, and
`./install.sh bootstrap` picks them up.

### Python environments

Real virtualenvs live in `~/.venvs/<project>-py<X.Y>`. Projects keep only a
`.venv` **symlink** plus `.uv/venv-path`. This is deliberate: work projects live
in OneDrive, and a real `.venv` there corrupts on sync.

```bash
cd ~/onedrive/iqvia/lion
uvenv                    # creates ~/.venvs/lion-py3.12, symlinks .venv, activates
uvinfo                   # show what is active and where it really lives
```

Auto-activation happens on `cd` and follows you into subdirectories. PyCharm and
IntelliJ resolve the `.venv` symlink natively; `uvenv` also writes `.envrc` for
direnv and, when the directory exists, `.vscode/settings.json` and
`.zed/settings.json`.

See [docs/python-venvs.md](docs/python-venvs.md).

### Secrets

Not stored in the repo at all — plaintext or encrypted. Export credentials in
`~/.zshrc.local`, a machine-local file outside the repo that `.zshrc` loads
last:

```bash
# ~/.zshrc.local
export JIRA_API_TOKEN=...
export DATABRICKS_TOKEN=...
```

`.gitignore` and a pre-commit hook both refuse any `.env` file that tries to
enter a commit, as a backstop.

See [docs/secrets.md](docs/secrets.md).

### Agents

Both packs enforce the same standards from the same source: the guard patterns
live in `shared/agent-lib/guards.py` and the header templates in
`shared/templates/headers/`, so a rule added once applies to both.

|  | Claude Code (personal) | Cursor (work) |
|--|------------------------|---------------|
| Instructions | `~/.claude/CLAUDE.md` | `~/.cursor/rules/*.mdc` |
| Skills | 17 in `~/.claude/skills/` | 17 in `~/.cursor/skills/` |
| Subagents | `sql-reviewer`, `k8s-debugger`, `pipeline-reviewer` | — |
| Destructive-command guard | PreToolUse hook | beforeShellExecution hook |
| Secret-path guard | permission rules + hook | beforeReadFile hook |
| Header injection | PostToolUse hook | afterFileEdit hook |

See [docs/agents.md](docs/agents.md).

---

## Docs

- [docs/secrets.md](docs/secrets.md) — where credentials live and how MCP servers pick them up
- [docs/python-venvs.md](docs/python-venvs.md) — the central venv model and IDE setup
- [docs/agents.md](docs/agents.md) — what each agent pack provides
- [docs/adding-a-tool.md](docs/adding-a-tool.md) — extending the setup
- [docs/cursor-pack.md](docs/cursor-pack.md) — the Cursor pack in detail
