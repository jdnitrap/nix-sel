# ADR-0003: Policy input pinning

- Status: accepted
- Date: 2026-12-29
- Accepted: 2026-12-29
- Deciders: jdnitrap

## Context

The policy derivation builds on refpolicy and/or Fedora targeted plus a
NixOS overlay. If those inputs float with nixpkgs, two machines on
"the same" nix-sel version produce different policy, and the build-fails-
closed guarantee becomes meaningless — a policy that built last week may not
reproduce. This is the third of three load-bearing provisional decisions for
the Phase 0→1 gate.

## Decision

refpolicy and Fedora base refs are hash-locked per generation inside the
policy derivation's input set. Floating nixpkgs inputs are forbidden for
the policy derivation specifically (the rest of the system config may float
normally). The lock is recorded in the generation's metadata so a rollback
restores the exact policy inputs that generation was built with.

## Alternatives considered

- **Float with nixpkgs** — pros: less maintenance, always latest; cons:
  non-reproducible policy, breaks the fail-closed reproducibility argument,
  and couples security policy updates to unrelated package updates.
- **Pin via flake input with no per-generation record** — pros: simple
  pinning; cons: rollback cannot restore the policy that was active, leaving
  a generation whose policy inputs no longer resolve.

## Consequences

- The policy derivation gains an explicit input-lock attribute; CI or the
  build itself should fail if an unlocked ref sneaks in.
- Follow-up: define the lock format (NAR hash vs. git rev) in the Phase 1
  policy-derivation implementation.

## Links

- docs/THREAT_MODEL.md — provisional decisions
- docs/DESIGN.md — Policy authorship, policy-as-derivation
- docs/PROBLEM.md — Issue 4, policy authorship at NixOS scale
