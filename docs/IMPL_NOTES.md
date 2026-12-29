# Implementation notes (for the coding session)

Captured 2026-12-29 from the design discussion. Read before starting Phase 1.

## Toolchain

- **flake.lock: keep it.** Unlike `basic` / `testnix` (which ride nixos-26.05
  with no lock on purpose), nix-sel pins nixpkgs via flake.lock. A security
  project's policy hash must be reproducible across machines — same inputs,
  same policy derivation output, same content hash. Do not "fix" this back to
  no-lock; that divergence is intentional and documented here.
- Document the lock decision in one line in README.md so future sessions do
  not treat it as an oversight.

## Runtime: VM, not container

- Slice 0's demo target is a **NixOS VM** (`nixos-rebuild build-vm`), not a
  container.
- SELinux is a Linux Security Module. It hooks the kernel's security hooks
  per-namespace-tree; a container shares the **host's** SELinux policy and
  enforcement state, which makes a permissive container demo meaningless —
  it would report the host's mode, not the guest's.
- The VM gives an isolated kernel where permissive mode, AVC collection, and
  the CIL policy load can be observed without contaminating or being
  contaminated by the host.

## Slice 0 policy format (reiterated)

- CIL via `secilc`, from refpolicy's CIL output. Not m4, not raw TE.
- If implementation proves CIL wrong for the NixOS overlay, file an ADR —
  do not silently switch.

## Session order (from roadmap, repeated)

1. Re-read PROBLEM, DESIGN, THREAT_MODEL, STYLE, roadmap
2. Accept the three gate ADRs
3. Phase 1 only — resist scope creep into desktop policy
4. Apply STYLE.md to every line of code from day one
