# ADR-0002: AVC redaction policy

- Status: accepted
- Date: 2026-12-29
- Accepted: 2026-12-29
- Deciders: jdnitrap

## Context

AVC audit logs record denied accesses including store paths and process
names. On a multi-user box this is an info-leak side channel (docs/THREAT_MODEL.md,
multi-user info leak row). Raw logs must stay root-only; any summary that
crosses a user boundary needs redaction. This is the second of three
load-bearing provisional decisions for the Phase 0→1 gate.

## Decision

Store hashes and process names are stripped from any AVC summary that
crosses a user boundary. Raw AVC output remains root-only, served only by
root-restricted tooling (journalctl with appropriate ACLs or the nix-sel
status helper running as the dedicated service user). Redaction happens at
the producer (the nix-sel AVC collector), not at each consumer.

## Alternatives considered

- **Redact at every consumer** — pros: defense in depth; cons: every future
  consumer must reimplement correctly, and one missed consumer leaks.
- **No redaction, root-only raw logs only** — pros: zero leak risk; cons:
  kills the learning loop's usability for non-root reviewers and blocks the
  Phase 3 human-review workflow.

## Consequences

- The AVC collector becomes the single redaction point; all downstream
  consumers (dashboards, status APIs) receive pre-redacted data.
- Follow-up: define the exact redaction regex set in the Phase 3 AVC
  collector implementation; test against synthetic AVC lines.

## Links

- docs/THREAT_MODEL.md — AVC log threat row, provisional decisions
- docs/DESIGN.md — Learning loop horizontal concern
