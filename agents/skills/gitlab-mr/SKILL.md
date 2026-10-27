---
name: gitlab-mr
description: Open and refine GitLab merge requests with glab — description, diff summary, review checklist.
allowed-tools: Bash(glab mr view:*), Bash(glab mr list:*), Bash(glab mr diff:*), Bash(git diff:*), Bash(git log:*), Read, Grep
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
