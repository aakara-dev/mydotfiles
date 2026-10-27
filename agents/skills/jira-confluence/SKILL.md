---
name: jira-confluence
description: >-
  Draft Jira tickets, acceptance criteria, and Confluence page outlines from
  code diffs or requirements. Use when the user asks for Jira stories, bugs, AC,
  Confluence docs, or runbook outlines.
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
5. Titles state the outcome, not the activity: "Orders mart returns duplicate
   rows after backfill", not "Investigate orders issue".
6. Bugs carry observed vs expected behaviour, repro steps, environment, and
   blast radius (who is affected right now).
7. Branch names carry the key: `feature/PROJ-123-short-slug` (`jstart PROJ-123`).
8. Redact logs before pasting: no credentials, connection strings, PII, or
   internal IPs in tickets or pages.
9. Confluence: summary and decision first; detail below the fold.
