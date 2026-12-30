# Implementation Notes

## Slice 2: Systemd Oneshot for Label Persistence

**Problem:** Initial design ran labeling in `system.activationScripts` (runs during initrd-nixos-activation-start). However, `nix-store -qR` returns empty when called from initrd — the nix database isn't ready yet.

**Solution:** Split activation into two phases:

1. **Minimal activation script** (`system.activationScripts.nix-sel-side-map`):
   - Just mkdir/chmod the state directory
   - If systemd is running (booted system / `nixos-rebuild switch`), restart the oneshot service
   - No `nix-store` calls, no labeling

2. **Systemd oneshot service** (`systemd.services.nix-sel-side-map`):
   - Type: oneshot, After=local-fs.target, WantedBy=multi-user.target
   - Runs post-boot when nix database is fully initialized
   - Performs all labeling: closure snapshot, delta + GC, hash verification
   - Proper PATH includes nix, gawk, coreutils, label-map tool
   - RemainAfterExit: true ensures service stays "active" after one-time run

**Trade-off:** Labels are not ready during early boot (systemd dependencies run after service). This is acceptable for Slice 2 (permissive mode, no enforcement). Once Slice 3 adds confinement, services that need labels can depend on `nix-sel-side-map.service`.

**Benefit:** Clean separation of concerns; nix database availability guaranteed; tool PATH easily controlled via systemd unit.

## Slice 3 — sshd domain (issue #7)

- Minimal CIL must define `process` `{transition,dyntransition}` or the kernel rejects policy load.
- Initial SIDs need at least `kernel`, `security`, `unlabeled` or systemd freezes (`unrecognized SID`).
- systemd `SELinuxContext=` uses `security_bounded_transition`; requires `(typebounds parent child)` and child allows ⊆ parent.
- Guest proof: `sshd` runs as `system_u:system_r:nix_sel_sshd_t:s0` with SSH working (permissive).
