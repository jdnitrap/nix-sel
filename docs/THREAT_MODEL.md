# Threat Model: nix-sel

Status: design-phase. Revisit at the start of every implementation phase.

## Adversary classes (two, not one)

**Class A — Local unprivileged user.** The realistic multi-user case. Goal:
privilege escalation or lateral movement through confused-deputy services.
Mitigations: narrow enforcing domains, MCS categories, and the
`nix_sel_unlabeled_t` catch-all that denies unlabeled paths by default.
AVC visibility is **not** a mitigation — it is an observation channel that
feeds the learning loop. The design accepts as residual risk that Class A
can read AVC logs only where the redaction policy (ADR-0002) permits.

**Class B — Compromised process with write access to /var.** A different
adversary entirely — one that already has code execution and filesystem
write. This is the adversary the side-map integrity mechanism defends against,
not Class A. Conflating the two produces mitigations that answer for neither.

Not assumed: remote network attacker with no local foothold, or someone who
already has root. SELinux is not a root-equivalent control. Opportunistic,
not nation-state.

## Assets

1. **The label side-map** (`/var/lib/nix-sel` or equivalent) — the authority
   on what every store path is allowed to do.
2. **The policy derivation** — the allow/deny rules the kernel enforces.
3. **AVC audit logs** — a record of what was attempted and denied.
4. **Service confinement** — the boundary between sshd/nginx domains and the
   rest of the system.

## Threats mapped to design issues

| Threat | Design issue | Impact if unmitigated |
|--------|-------------|----------------------|
| Attacker writes the side-map | Issue 1 (store labeling) | Arbitrary store-path relabeling without touching immutable store; bypasses the entire immutability argument |
| Buggy or malicious NixOS overlay generates policy | Issue 4 (policy authorship) | Valid-but-wrong policy passes the build — fail-closed on syntax, not on intent |
| AVC logs leak path/process info | Issue 6 (product expectations) | Side channel on a multi-user box; store hashes and service topology exposed to any log reader |
| Full relabel on every switch | Issue 2 (relabel cost) | Not a security hole per se, but a denial-of-service via slowdown — attacker-triggered rebuilds become painful |
| nix-daemon creates paths the map doesn't know | Issue 5 (daemon awareness) | Activation scripts paper over gaps; windows where new paths are unlabeled and fall through to default contexts |

## Provisional decisions (required before Phase 1 code)

These three open questions are load-bearing. Phase 1 must not start
implementation until each has at least a provisional answer recorded as an ADR.
This matches the roadmap's Phase 0→1 gate — the threat model and roadmap
must name the same gate.

- [x] **Side-map integrity:** hash-on-write with activation-time verification.
      Chosen provisionally because signing adds a key-management problem that
      outweighs its benefit for a local integrity check. Mismatch fails the
      switch — never warns. Accepted as ADR-0001 (2026-12-29).
- [x] **AVC redaction:** store hashes and process names stripped from any
      summary that crosses a user boundary; raw AVC stays root-only.
      Accepted as ADR-0002 (2026-12-29).
- [x] **Policy input pinning:** refpolicy/Fedora base and NixOS overlay refs
      hash-locked per generation; floating nixpkgs inputs forbidden for the
      policy derivation. Accepted as ADR-0003 (2026-12-29).

## What nix-sel accepts as residual risk

- Policy is only as good as the human-written NixOS overlay domains. Auto-binding
  from module metadata reduces coverage gaps but cannot eliminate them.
- Permissive mode is explicitly non-enforcing; the threat model for it is
  *observation*, not *prevention*.
- Rollback consistency of the label DB is a reliability property (see DESIGN.md
  success criteria), not an adversarial one — but a contradictory label DB is
  also a security gap, since the kernel may deny legitimate transitions.
- Class A reading AVC logs where ADR-0002 redaction has not yet been
  implemented (Phase 3) is accepted during Phases 1–2 because those phases
  run permissive-only in a demo VM with no multi-user workload.
