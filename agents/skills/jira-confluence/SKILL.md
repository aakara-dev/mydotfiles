---
name: jira-confluence
description: Draft Jira tickets with acceptance criteria and Confluence page outlines from diffs or requirements.
---

# Jira / Confluence

## Jira ticket

```markdown
**Type:** Story | Bug | Task
**Summary:** <imperative, concise>
**Background:** <why>
**Scope:**
- In:
- Out:
**Acceptance criteria:**
- [ ] ...
**Tech notes:** <repos, systems, risks>
**Test plan:** ...
```

## Confluence outline

```markdown
# <Title>
## Purpose
## Architecture / flow
## Prerequisites
## Steps
## Validation
## Rollback
## References (Jira, MRs, dashboards)
```

## Instructions

1. Infer context from diff or user description.
2. Keep AC testable and binary.
3. Link systems (Azure, Databricks, GitLab) by name; no secrets.
4. Match existing team tone if samples are in the repo.
