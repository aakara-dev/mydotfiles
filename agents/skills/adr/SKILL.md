---
name: adr
description: >-
  Write an Architecture Decision Record capturing a technical decision, its
  context, the options considered, and the consequences. Use when the user asks
  for an ADR, a design doc, a decision record, or wants to document why an
  architectural choice was made.
allowed-tools: Read, Grep, Glob, Write, Bash(git log:*)
---

# adr — Architecture Decision Record

An ADR exists so that in eighteen months someone can tell whether a decision is
still valid, without finding the people who made it. That means the **context**
and **consequences** sections matter more than the decision itself.

## Location and naming

`docs/adr/NNNN-kebab-case-title.md`, zero-padded and sequential.
`docs/adr/0007-use-delta-lake-for-bronze-layer.md`

## Template

```markdown
# NNNN. <Title as a decision, not a topic>

**Status:** Proposed | Accepted | Deprecated | Superseded by [ADR-NNNN](...)
**Date:** YYYY-MM-DD
**Deciders:** <roles>

## Context

What forces are at play. Include the constraints that actually bound the
decision — cost, latency, an existing contract, team skills, a compliance rule.
State what was true *at the time*; do not update this section later.

## Decision

One sentence, active voice: "We will use X for Y."
Then the specifics: versions, boundaries, what is explicitly out of scope.

## Options considered

### Option A: <name>
- Pros: ...
- Cons: ...
- Why not chosen: ...

(Repeat. An ADR with one option is not a decision, it is a note.)

## Consequences

### Positive
...

### Negative
The costs you are knowingly accepting. This section being empty means the
analysis is incomplete.

### Neutral / follow-up
What must now happen: migrations, docs, monitoring, a revisit trigger.

## Revisit when
The specific condition that should make someone reopen this — a volume
threshold, a version EOL, a cost ceiling.
```

## Rules

- **Title states the decision**, not the subject. "Use Delta Lake for the bronze
  layer", not "Storage format".
- **Status is never edited away.** Supersede with a new ADR and link both ways.
- **Record the options you rejected**, with the actual reason. "Too expensive" is
  not a reason; "$4k/month vs $600 at our volume" is.
- **Consequences must include the negatives.** If you cannot name one, you have
  not understood the tradeoff.
- Keep it under two pages. Link out for detail.

## Do not

- Do not write an ADR for a reversible, low-cost choice. Use a code comment.
- Do not retroactively edit Context to make the decision look better.
