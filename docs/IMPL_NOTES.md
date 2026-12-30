# Implementation notes

Living notes for coding sessions. Update when reality diverges from plan.

## Toolchain

- **flake.lock: keep it.** nix-sel pins nixpkgs (currently **nixos-26.11**).
  A security project's policy hash must be reproducible — same inputs, same
  policy derivation. Do not drop the lock.
- Document the lock decision in README so it is not treated as an oversight.
- **CIL + in-repo `secilc`:** Slice 0/1 policy is hand-written CIL under
  `policy/`, compiled with `pkgs/secilc.nix` (SELinux userspace 3.11 tarball).
  nixpkgs has no top-level `secilc` attribute on this pin. Not m4, not raw TE.

## Runtime: VM, not container

- Demo target is a **NixOS VM** (`nixosConfigurations.demo` → `system.build.vm`).
- SELinux is an LSM. A container shares the host's SELinux state; a permissive
  container demo would report the host, not the guest.
- Use headless QEMU in labs: `QEMU_OPTS=-nographic` and
  `QEMU_NET_OPTS=hostfwd=tcp::2222-:22` (see README).

## Kernel and systemd (ADR-0004)

- Stock NixOS kernels **lack** `CONFIG_SECURITY_SELINUX`. Enabling SELinux
  requires `boot.kernelPatches` / `structuredExtraConfig` (module does this).
- That forces a **full kernel compile** the first time; Nix caches afterward.
- `systemd` must be `override { withSelinux = true; }` so policy can load.
- **Success proof:** `/sys/fs/selinux/enforce` exists (e.g. `0` permissive).
  `/etc/selinux/config` alone is not proof the LSM is active.
- SELinux cannot be a loadable module (`bool` Kconfig, not tristate).

## Checks and helpers

- Invalid CIL: `checks.invalid-policy` (inverted check — succeeds when
  `secilc` fails on `policy/testdata/invalid.cil`).
- `nix-sel-status`: packaged with `writeShellScriptBin`; reports selinuxfs
  and policy store.

## Session habits

1. Re-read PROBLEM, DESIGN, THREAT_MODEL, STYLE, roadmap, open ADRs
2. One GitHub issue per slice/task; live signals on tmux bus
3. Builder does not commit/push; reviewer commits after PASS
4. Resist Slice 2+ until Phase 1 exit (guest LSM evidence) is real
