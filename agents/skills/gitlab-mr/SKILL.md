---
name: gitlab-mr
description: >-
  Create and refine GitLab Dedicated merge requests with glab, including diffs,
  descriptions, and review checklists. Use when opening an MR, drafting MR text,
  or reviewing changes for GitLab.
allowed-tools: Bash(glab:*), Bash(git:*), Read, Grep
---

# GitLab MR

## Workflow

1. `git status`, `git diff`, and recent commits on the branch.
2. Prefer `glab` against GitLab Dedicated (not GitHub `gh` unless asked).
3. Draft MR: summary (why), test plan, risk notes, related Jira key if known.
4. Create or update MR with `glab mr create` / `glab mr update`.
5. Run through DE checklist: tests, secrets, migrations, rollback.

## Commands

```bash
glab auth status
glab mr list
glab mr create --fill
glab mr view
glab ci status
```

## MR body template

```markdown
## Summary
- <why / impact>

## Test plan
- [ ] <check>

## Risk / rollback
- <notes>
```

## CI changes in the MR

- Reusable includes/templates; pinned image tags.
- Cache `uv`/`npm`; lint and test fail fast before any deploy stage.
- Secrets only as protected CI variables — never echoed in job output.
