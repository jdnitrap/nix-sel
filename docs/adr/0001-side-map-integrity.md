# ADR-0001: Side-map integrity mechanism

- Status: accepted
- Date: 2026-12-29
- Accepted: 2026-12-29
- Deciders: jdnitrap

## Context

The label side-map in `/var/lib/nix-sel` is the only mutable security
metadata in the design (docs/THREAT_MODEL.md, Class B adversary). A Class B
attacker with write access to `/var` could forge label entries and bypass
the entire immutability argument. This is one of three load-bearing
provisional decisions required by the Phase 0→1 gate.

## Decision

Hash-on-write with activation-time verification. Each label DB write
computes a content hash stored alongside the DB. On switch, activation
recomputes the hash and compares; mismatch fails the switch — never warns.
Signing was considered and rejected: it introduces key-management overhead
that outweighs the benefit for a local integrity check where the adversary
is already code-executing on the box.

## Alternatives considered

- **Signing (e.g. age-encrypted manifest)** — pros: detects in-place
  tampering even if the hash file is also overwritten; cons: key
  management on a local box where the attacker has execution, adds
  operational complexity for marginal gain.
- **No integrity check** — pros: simplest; cons: the side-map's entire
  security property collapses, which is the load-bearing asset in the
  threat model.

## Consequences

- Activation scripts gain a hash-verify step before applying labels.
- A corrupted or attacked label DB blocks the switch rather than silently
  degrading — operators must repair or reset the DB, which is the correct
  failure mode.
- Reset procedure: documented in DESIGN.md under "Label DB reset
  procedure." Two paths — legitimate loss triggers a rebuild from the
  previous generation's known closure; suspected attack preserves evidence
  and boots a recovery generation that does not depend on the side-map.
  The rebuild-vs-preserve distinction prevents silently accepting an
  attacker's last write as ground truth.

## Links

- docs/THREAT_MODEL.md — Class B adversary, provisional decisions
- docs/DESIGN.md — Store labeling section, side-map, Label DB reset procedure
