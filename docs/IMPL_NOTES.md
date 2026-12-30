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

## Slice 3 — nginx domain (issue #8)

- Same pattern as sshd: `nix_sel_nginx_t`, `typebounds` from `nix_sel_unlabeled_t`, parent/child allow parity, `SELinuxContext=`.
- Demo enables a trivial `localhost` vhost; guest curl confirms service up.
- Non-regression: sshd must remain in `nix_sel_sshd_t` when nginx is added.

## Policy load lessons (issues #4 → #7)

Stock Phase 1 demos can show `/sys/fs/selinux/enforce` while **custom `policy.31` still fails to load**. Required for modern kernels:

1. `process` class includes **`transition` and `dyntransition`**
2. Initial SIDs at least **`kernel` / `security` / `unlabeled`** (else systemd freezes on unrecognized SIDs)
3. systemd domain changes need **`(typebounds parent child)`** and child allows ⊆ parent (incl. `entrypoint`)

`load_policy /nix/store/...` on current policycoreutils may **ignore the path** and reload `/etc/selinux/...` only — prefer system rebuild so `/etc` carries the new policy.

## Narrow enforcing (issue #9 — in progress)

- Pattern: `nixSel.mode = "enforcing"` (`enforcing=1`) + remove `typepermissive` from allow-listed domains only; keep `typepermissive` on `nix_sel_unlabeled_t` (and temporarily nginx).
- First attempt: SSH kex-reset under enforce=1 — need serial AVC capture and minimal allows before claiming PASS.
- coreutils `runcon` is **not** SELinux-aware; use kernel `/proc/self/attr/exec` or policycoreutils tools for probes.

## Narrow enforcing interim (issue #9)

- Demo `nixSel.mode = "enforcing"` → kernel `enforcing=1`.
- Expanded CIL classes: `file`, `dir`, `lnk_file`, `process` (full common perms). Incomplete class defs caused hard denials under enforce=1.
- sshd/nginx stay **typepermissive** for now so SSH auth works while labeled. Hard sshd enforcing needs AVC-driven allowlist (authorized_keys/PAM).
- Demo SSH tests must use `ssh -i /tmp/nix-sel-demo-key -o IdentitiesOnly=yes` (agent keys confuse results).

## Hard sshd enforcing (issue #10)

- Removed `typepermissive` from `nix_sel_sshd_t` under global `enforcing=1`.
- AVC harvest under temporary typepermissive found `unlabeled → sshd:process signull` (systemd-journal); added explicit allow.
- Guest proof: `SSH_OK` with IdentitiesOnly; `ENFORCE=1`; sessions run as `nix_sel_sshd_t`.
- nginx + unlabeled remain typepermissive.

## nginx interim under enforce=1 (issue #11)

- Hard nginx (no `typepermissive`) denied writes to `/run/nginx` and `/var/log/nginx` despite expanded dir write/add_name allows; AVCs hard to harvest via hard `sshd_t`.
- Interim: restore `(typepermissive nix_sel_nginx_t)`; guest proof under `enforcing=1`: nginx active, curl HTTP 200, domain `nix_sel_nginx_t` (read via brief `setenforce 0` — hard sshd cannot read peer `/proc/.../attr`).
- Expanded class perms during investigation: `execmem`/`execstack`/`execheap`, `execmod`, dir `execute`.
- Hard nginx allowlist deferred to a follow-up issue.

## Hard nginx enforcing (issue #12)

- Removed `(typepermissive nix_sel_nginx_t)`; keep unlabeled typepermissive only.
- Clean VM rebuild under `enforcing=1`: nginx active, curl HTTP 200, domain `nix_sel_nginx_t`; sshd hard non-regression.
- #11 write denials on `/run/nginx` / `/var/log/nginx` did not reproduce on the clean hard rebuild (dir/file allows from the #11 investigation were enough).
- Demo `authorizedKeys` synced to host `/tmp/nix-sel-demo-key.pub` after bus key regen; password `nix-sel` remains a fallback. Always use `IdentitiesOnly=yes` + `ConnectTimeout` for SSH waits.
