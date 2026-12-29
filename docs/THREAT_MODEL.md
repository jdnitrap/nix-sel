# Threat Model: nix-sel

Status: design-phase. Revisit at the start of every implementation phase.

## Adversary

- **Local unprivileged user** on a multi-user NixOS box (the realistic case).
- Not assumed: remote network attacker with no local foothold, or someone who
  already has root. Those are out of scope — SELinux is not a root-equivalent
  control.
- Opportunistic, not nation-state. Goal is lateral movement or persistence,
  not bespoke zero-days.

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

## What nix-sel accepts as residual risk

- Policy is only as good as the human-written NixOS overlay domains. Auto-binding
  from module metadata reduces coverage gaps but cannot eliminate them.
- Permissive mode is explicitly non-enforcing; the threat model for it is
  *observation*, not *prevention*.
- Rollback consistency of the label DB is a reliability property (see DESIGN.md
  success criteria), not an adversarial one — but a contradictory label DB is
  also a security gap, since the kernel may deny legitimate transitions.

## Open questions for implementation

- [ ] Side-map integrity mechanism: hash-on-write vs. signed entries?
- [ ] Who may read AVC summaries, and what redaction is mandatory before they
      leave the host?
- [ ] Is the policy derivation input set pinned and hash-locked, or does it float
      with nixpkgs?
