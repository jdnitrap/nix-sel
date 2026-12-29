# Related work

Out-of-tree SELinux-on-NixOS experiments (as of late 2026). Re-check dates when
resuming implementation — this space moves.

## Primary references

| Project | URL | Notes |
|---------|-----|--------|
| **SENix** | https://github.com/Naxdy/SENix | Best-known integration attempt; declarative policy; FUSE/virtual metadata direction; highly experimental |
| SENix discourse | https://discourse.nixos.org/t/senix-towards-selinux-on-nixos/81418 | Design discussion and overhead reports |
| WitteShadovv/nixos-selinux | https://github.com/WitteShadovv/nixos-selinux | Fedora targeted policy on NixOS; demo-VM oriented |
| sjcobb2022/senix | https://github.com/sjcobb2022/senix | Out-of-tree SELinux support experiments |
| alisonjenkins/nix-selinux | https://github.com/alisonjenkins/nix-selinux | Incremental labeling approach |
| Yunor743/security.nix | https://github.com/Yunor743/security.nix | Broader NixOS security experiments |

## Upstream / packaging

| Item | Notes |
|------|--------|
| nixpkgs SELinux userspace / refpolicy | Packaging improved 2025–2026; not the same as full NixOS integration |
| NixOS wiki Security | Still lists SELinux as awaiting proper support |
| Historical Nix SELinux PRs | Store/daemon labeling remains the long-standing blocker |

## How nix-sel differs (intent)

- **Docs-first** north star before code
- Explicit bet: **side-map labels + incremental generations + systemd domains + policy-as-derivation**
- Willing to learn from SENix/Fedora-port repos without copying one mechanism blindly
- Keeps **AppArmor** as the practical default MAC for general products until nix-sel is proven

## Survey legend (from community comparisons)

Approaches seen in the wild:

- Virtual inodes / FUSE metadata
- Native incremental labeling
- Filesystem metadata overlays
- Immutable metadata images (e.g. EROFS)
- Process-domain confinement with lighter file labeling
- FHS/policy translation experiments

`nix-sel` should pick with benchmarks and an ADR, not by popularity alone.
