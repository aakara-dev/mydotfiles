---
name: gitlab-ci
description: GitLab CI pipeline conventions — includes, pinned images, caching, protected variables. Loads when editing .gitlab-ci.yml.
paths: ["**/.gitlab-ci.yml", "**/*.gitlab-ci.yml", "**/.gitlab/ci/**/*.yml"]
---

# GitLab CI

- Reuse via `include:` (project/template) and `extends:`; no copy-pasted jobs.
- Pin image tags (never `latest`); cache `uv`/`npm` keyed on the lockfile.
- Stage order fails fast: lint → test → build → plan → deploy. Deploy jobs need `rules:` on protected branches and `environment:`.
- Secrets only as protected + masked CI variables; never `echo` them, avoid `set -x` in jobs that touch them.
- Terraform: `plan` artifact in one job, `apply` of that artifact in a manual job.
- Validate before pushing: `glab ci lint`.
