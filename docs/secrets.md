# Secrets — sops + age

Encrypted files are **committed**. The age private key **never** is.

## Why this shape

- Cloning to a new laptop brings the secrets with it — no separate transfer step.
- It works offline and needs no subscription.
- `sops` encrypts values but leaves **keys in cleartext**, so `git diff` still
  shows which variable changed without revealing anything.
- Adding a machine re-wraps the data key only, so diffs stay small.

## One-time setup per machine

```bash
scripts/secrets.sh init
```

Generates `~/.config/sops/age/keys.txt` (mode 600) and prints the **public** key.

> On macOS, sops defaults to `~/Library/Application Support/sops/age/keys.txt`,
> not the XDG path. `secrets.zsh` always exports `SOPS_AGE_KEY_FILE` explicitly
> so both locations work.

Paste the public key into `.sops.yaml`, then from a machine that already holds
the secrets:

```bash
scripts/secrets.sh rekey        # sops updatekeys on every *.enc.env
git commit -am "add <machine> age key" && git push
```

**Back up the private key.** Put it in a password manager. Without it the
encrypted files are unrecoverable — there is no reset.

## Scoping

`.sops.yaml` rules are matched **top to bottom, first match wins**, and
`path_regex` is a regular expression, not a glob.

| File | Decryptable on |
|------|----------------|
| `shared/secrets/shared.enc.env` | both machines |
| `personal/secrets/personal.enc.env` | personal M3 only |
| `work/secrets/work.enc.env` | work M4 only |

The default is a real separation: the work laptop cannot decrypt personal
credentials. Widen a scope by adding a key to that rule and running `rekey`.

Always run sops from the repo root — the `^shared/` anchors match the path as
given on the command line, so a relative path from elsewhere silently will not
match.

## Daily use

```bash
secrets edit shared          # decrypt -> $EDITOR -> re-encrypt
secrets edit work
secrets audit                # variable NAMES only, safe to paste into a ticket
secrets status               # which scopes decrypt here
secrets-reload               # re-read into the current shell
```

Quote numeric values (`PORT="5432"`) — sops has historically mishandled bare
numbers in dotenv output.

If `$EDITOR` is a GUI editor it must block, or sops re-encrypts an empty buffer.
`secrets.sh edit` appends `--wait` for `code`, `cursor` and `zed` automatically.

## How loading works

`DOTFILES_SECRETS_MODE` controls it:

| Mode | Behaviour |
|------|-----------|
| `lazy` *(default)* | Wraps `az`, `databricks`, `terraform`, `dbt`, `glab`, `gh`, `jira`, `kubectl`, `helm`. The first call to any of them decrypts, then the wrappers dissolve. Zero cost on shells that never touch a cloud tool. |
| `cached` | Decrypts at shell start into a per-user cache, reused until the encrypted file or your key changes. |
| `eager` | Decrypts on every shell start. No plaintext ever touches disk. Slowest. |
| `off` | Never loads. |

The cache lives under `getconf DARWIN_USER_TEMP_DIR` — the genuinely per-user
temp directory — not `$TMPDIR`, which on macOS is frequently `/private/tmp` and
world-writable. Before use, the loader refuses a cache directory that is a
symlink or not owned by you, writes atomically under `umask 077`, and keys the
cache on a **content hash** of the encrypted file plus your key rather than
mtime (a `git stash` or branch switch can hand back an older mtime and silently
serve stale values).

Values are exported by parsing, never by `source`, so a corrupted or
attacker-written cache cannot execute code in your shell.

## MCP servers

`.mcp.json` and `personal/mcp-servers.json` reference `${VAR}`, resolved from the
environment when the server starts. Nothing is hardcoded. This means the shell
that launches Claude Code must have the secrets loaded — with `lazy` mode, run
any wrapped command first, or set `DOTFILES_SECRETS_MODE=cached`.

## Rotating

```bash
secrets edit <scope>        # change the value
secrets-reload
```

If a **private age key** is compromised, editing values is not enough — remove
that recipient from `.sops.yaml` and run `sops rotate -i` on each file, which
generates a fresh data key and re-encrypts the contents. `rekey`
(`sops updatekeys`) only re-wraps the existing data key and is the wrong tool
for that case.

For credentials that were exposed, see [secret-rotation.md](secret-rotation.md).

## Guardrails

- `.gitignore` blocks `*.env` while allowing `*.enc.env`.
- `gitleaks` (pre-commit) catches `glpat-`, GitHub tokens, Azure client secrets,
  JWTs and PEM blocks. `.gitleaks.toml` allowlists `*.enc.env`, whose PEM-armored
  age recipient block would otherwise look like a private key.
- `scripts/hooks/no-plaintext-env.sh` rejects any staged `.env` that is not
  sops-encrypted, and any `*.enc.env` that lacks sops metadata.
- Both agent packs refuse to read the age key and warn before reading `.env`,
  `*.pem`, kubeconfigs and credential files.
- `./install.sh doctor` sweeps the working tree for plaintext credential patterns.
