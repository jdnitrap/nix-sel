# Architecture Decision Records

ADRs record where implementation diverges from `docs/DESIGN.md`. One file per
decision, numbered in order. Template:

```markdown
# ADR-NNNN: <short title>

**Date:** YYYY-MM-DD
**Status:** proposed | accepted | superseded
**Phase:** <roadmap phase this belongs to>

## Context

What forces the decision. Quote or link the DESIGN.md section it diverges from.

## Decision

What we chose, in one or two sentences.

## Alternatives considered

- Option A — why rejected
- Option B — why rejected

## Consequences

What gets easier, what gets harder, what must be revisited later.
```

## Index

| ADR | Title | Status | Phase |
|-----|-------|--------|-------|
| 0001 | Side-map integrity | Accepted | Phase 2 |
| 0002 | AVC redaction policy | Accepted | Phase 3 |
| 0003 | Policy input pinning | Accepted | Phase 1 |
| 0004 | SELinux-enabled kernel and systemd | Accepted | Phase 1 |
| 0005 | Label serving mechanism | Proposed | Phase 2 |
