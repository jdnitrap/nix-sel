# Roadmap

Implementation is deferred. Use this checklist in a dedicated session.

## Phase 0 — Paper (this repo)

- [x] Problem statement
- [x] Design doc
- [x] Related work pointers
- [x] Phased roadmap

## Phase 1 — Skeleton

- [ ] Flake with `nixosModules.nix-sel` stub
- [ ] Policy derivation that builds a minimal policy
- [ ] Kernel/LSM enable hooks via existing NixOS LSM options
- [ ] `build-vm` demo in **permissive** mode
- [ ] Status command / simple `/proc` + `sestatus` reporting

## Phase 2 — Label side-map

- [ ] Choose mechanism (overlay vs virtual metadata) with a written ADR
- [ ] Label DB layout under `/var/lib/nix-sel` (or chosen path)
- [ ] Incremental label on generation switch (delta closures)
- [ ] GC for dead store paths
- [ ] Benchmarks: boot, switch, store-heavy build vs plain NixOS

## Phase 3 — Service confinement

- [ ] NixOS options → systemd SELinux domain/context
- [ ] Confine a tiny set (e.g. sshd, nginx) in permissive, then enforcing
- [ ] AVC → human-readable denial summary for debugging

## Phase 4 — Policy productization

- [ ] `nixos-minimal` profile
- [ ] Optional import path from Fedora/refpolicy with NixOS overlay
- [ ] Document how to add a service binding
- [ ] Fail closed: bad policy fails evaluate/build

## Phase 5 — Daemon integration (optional)

- [ ] Prototype nix-daemon / activation hooks for side-map updates
- [ ] Upstream notes / RFC draft if the approach holds

## Phase 6 — Ecosystem

- [ ] Optional consumer API for Security Center (status JSON)
- [ ] Stay out of general “anyone can use” defaults until Phase 3+ is solid

## Session handoff notes

When picking this up later:

1. Re-read `docs/PROBLEM.md` and `docs/DESIGN.md`
2. Survey `docs/RELATED.md` for fresher upstream/out-of-tree state
3. Start at Phase 1; do not skip to enforcing desktop policy
4. Keep this repo’s first commits implementation-focused; leave these docs as the north star (update ADRs when reality diverges)
