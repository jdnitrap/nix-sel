# ADR-0004: SELinux-enabled kernel and systemd

- Status: accepted
- Date: 2026-12-29
- Accepted: 2026-12-29
- Deciders: jdnitrap
- Phase: 1

## Context

Phase 1 assumed “wire LSM / SELinux through current NixOS options” would
activate SELinux in a demo VM. Implementation showed:

- Stock NixOS kernels ship **without** `CONFIG_SECURITY_SELINUX` (bool, not
  modular). `lsm=selinux` on the command line is ignored; `/sys/fs/selinux`
  never appears.
- Stock `systemd` is built **without** `withSelinux`, so it will not load
  policy early even when config files exist.
- Copying a policy store into `/etc/selinux` alone only proves files on disk.

This is a divergence from the early “enabling the LSM is easy” framing in
`docs/PROBLEM.md` — easy on distros whose kernels already include SELinux;
not on stock NixOS.

## Decision

When `nixSel.enable` and mode is not `disabled`:

1. Apply a `boot.kernelPatches` entry with `structuredExtraConfig` enabling
   `SECURITY_SELINUX`, `SECURITY_SELINUX_BOOTPARAM`, `SECURITY_SELINUX_DEVELOP`,
   and `SECURITY_SELINUX_AVC_STATS`.
2. Set `systemd.package = pkgs.systemd.override { withSelinux = true; }`.
3. Install the policy store and `/etc/selinux/config` via `environment.etc`
   (system closure), not only late activation copies.
4. Ship `libselinux` and `policycoreutils` for userspace tools.

Accept a **one-time full kernel compile** cost; Nix caches the result for
unchanged config/version.

## Alternatives considered

- Loadable `selinux.ko` — rejected; `CONFIG_SECURITY_SELINUX` is bool, not
  tristate.
- Config files + `lsm=selinux` only — rejected; no selinuxfs in guest.
- Depend on an external SELinux-enabled kernel flake/cache — deferred; may
  revisit for CI speed (ADR supersession later).

## Consequences

- Phase 1 demo VM builds are slow the first time (custom kernel + SELinux
  systemd).
- Module code owns kernel/systemd coupling; document in README and IMPL_NOTES.
- Runtime proof of success is `/sys/fs/selinux/enforce` (and/or `getenforce`),
  not merely `/etc/selinux/config`.
