# Credential rotation — action required

## What happened

The pre-restructure config kept ~17 live credentials in plaintext at
`zsh/.config/zsh/exports.zsh`. That file was **never committed** — `.gitignore`
covered it and the repo had a single commit with no remote — so there is no
public exposure to remediate.

It was still plaintext on disk, readable by any process running as your user,
and one `git add -f` or `.gitignore` edit away from being pushed. Now that this
repo is going to a remote and onto a second machine, treat these as compromised
and rotate them.

The originals are preserved at `~/dotfiles-legacy-backup/zsh/.config/zsh/exports.zsh`
(mode `go-rwx`). The live copy the old shell used is at
`~/.mydotfiles/zsh/.config/zsh/exports.zsh`.

## Migrate first, then rotate

Import the existing values into sops so nothing is lost while you rotate:

```bash
cd ~/.mydotfiles
scripts/secrets.sh init                                  # if you have not already
scripts/secrets.sh migrate ~/.mydotfiles/zsh/.config/zsh/exports.zsh work
scripts/secrets.sh audit work                            # confirm the names arrived
```

`migrate` never prints values and never writes an intermediate plaintext file
inside the repo. Once you have verified the import:

```bash
rm -P ~/.mydotfiles/zsh/.config/zsh/exports.zsh
rm -rP ~/dotfiles-legacy-backup
```

## Rotation checklist

Work through these. Tick each one off as you go, and update the value in sops
immediately (`scripts/secrets.sh edit work`) so nothing breaks.

### GitLab — highest priority

Four tokens. GitLab PATs are `glpat-` prefixed and are one of the most reliably
detected secret formats, meaning a leak is found fast by scrapers.

- [ ] `GITLAB_TOKEN`
- [ ] `GITLAB_FEED_TOKEN`
- [ ] `GITLAB_READ_TOKEN`
- [ ] `GITLAB_FEED_READ_TOKEN`

Rotate at: **GitLab → User Settings → Access Tokens**. Revoke the old token
before creating the replacement, and scope the new one to the minimum needed
(`read_api` for the feed tokens, not `api`).

### Azure

- [ ] `AZURE_DEVOPS_PAT` — Azure DevOps → User settings → Personal access tokens
- [ ] `DEPLOY_ADMIN_CLIENT_SECRET` — Entra ID → App registrations → Certificates & secrets
- [ ] `APP_ADMIN_CLIENT_SECRET` — same
- [ ] `STO_CLIENT_SECRET` — same

For the three client secrets: add the new secret first, deploy, then delete the
old one. Consider moving these to a workload identity or a Key Vault reference so
there is no long-lived secret to rotate next time.

### Atlassian

- [ ] `JIRA_MCP_TOKEN` → becomes `JIRA_API_TOKEN`
- [ ] `CONFLUENCE_MCP_TOKEN` → becomes `CONFLUENCE_API_TOKEN`

Rotate at: **id.atlassian.com → Security → API tokens**. Rename them on the way
in — the new `modules/jira.zsh` and `personal/mcp-servers.json` expect
`JIRA_API_TOKEN` / `CONFLUENCE_API_TOKEN`, with a back-compat fallback from the
old names.

### Other

- [ ] `CLOUDABILITY_KEY` — Cloudability → Settings → API keys
- [ ] `AIRFLOW_ADMIN_PASSWORD` — change in the Airflow UI or via your deployment
- [ ] `EXCH_FTP_PASS` — FTP credentials; also fix the malformed variable name
      (`EXCH_FTP_USE=R"..."` had a stray `R` and should be `EXCH_FTP_USER`)
- [ ] `GITHUB_TOKEN` — github.com → Settings → Developer settings → PATs

## After rotating

```bash
scripts/secrets.sh edit work        # update every rotated value
secrets-reload                      # refresh the current shell
./install.sh doctor                 # confirms the scopes still decrypt
pre-commit run --all-files          # gitleaks sweep
```

## Preventing a recurrence

Already in place after the restructure:

- `exports.zsh` in the repo contains **only** non-secret env and is committed as
  such. Secrets live exclusively in sops-encrypted `*.enc.env` files.
- `gitleaks` runs as a pre-commit hook and catches `glpat-`, GitHub tokens, Azure
  client secrets, JWTs, and PEM blocks by default.
- `scripts/hooks/no-plaintext-env.sh` rejects any staged `.env` that is not
  sops-encrypted.
- Both agent packs refuse to read `~/.config/sops/age/keys.txt`, `~/.ssh/id_*`
  and `~/.aws/credentials`, and warn before reading `.env`, `*.pem`, kubeconfigs.
- Both agent packs block credentials pasted into a prompt.
- `./install.sh doctor` sweeps the repo for plaintext credential patterns.
