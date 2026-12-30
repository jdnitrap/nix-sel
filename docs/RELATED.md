# Related work

Out-of-tree SELinux-on-NixOS experiments (as of late 2026). Re-check dates when
resuming — this space moves.

## Primary references

| Project | URL | Notes |
|---------|-----|--------|
| **SENix** | https://github.com/Naxdy/SENix | Best-known integration attempt; declarative policy; FUSE/virtual metadata; highly experimental |
| SENix discourse | https://discourse.nixos.org/t/senix-towards-selinux-on-nixos/81418 | Design discussion; full-relabel overhead reports (~9x boot in one measurement) |
| WitteShadovv/nixos-selinux | https://github.com/WitteShadovv/nixos-selinux | Fedora targeted policy on NixOS; demo-VM oriented |
| sjcobb2022/senix | https://github.com/sjcobb2022/senix | Out-of-tree SELinux support experiments |
| alisonjenkins/nix-selinux | https://github.com/alisonjenkins/nix-selinux | Incremental labeling approach |
| Yunor743/security.nix | https://github.com/Yunor743/security.nix | Broader NixOS security experiments |
| Ross / Expidus packaging | nixpkgs PRs / blog posts | Userspace + refpolicy packaging; `selinuxSupport` plumbing |

## Upstream / packaging

| Item | Notes |
|------|--------|
| nixpkgs SELinux userspace / refpolicy | Packaging improved 2025–2026; not the same as full NixOS integration |
| NixOS wiki Security | Still lists SELinux as awaiting proper support |
| Historical Nix SELinux PRs | Store/daemon labeling remains the long-standing blocker |

## How nix-sel differs (current)

| Dimension | Typical peers | nix-sel |
|-----------|---------------|---------|
| Store labels | Full relabel, FUSE, overlays, or Fedora xattrs | **Side-map DB** + delta/GC (guest-proven write-path) |
| Policy | Often Fedora targeted / refpolicy | **Tiny in-repo CIL** + `secilc` as derivation |
| Domains | Varied | **systemd `SELinuxContext=`** + `typebounds` (sshd + nginx live, permissive) |
| Process | Build-first | Docs + gate ADRs + evidence bus; reviewer commits |

**Honest position:** Not ahead of SENix overall (community mindshare / fuller stacks). Ahead on the **generation-aware side-map** bet and on **documented fail-closed process**. Behind on narrow **enforcing** (issue #9 in progress) and read-time serving (Slice 4 / ADR-0005).

Keeps **AppArmor** as the practical default MAC for general products until nix-sel is proven.

## Survey legend (from community comparisons)

Approaches seen in the wild:

- Virtual inodes / FUSE metadata
- Native incremental labeling
- Filesystem metadata overlays
- Immutable metadata images (e.g. EROFS)
- Process-domain confinement with lighter file labeling
- FHS/policy translation experiments

`nix-sel` picks with ADRs and guest evidence, not by popularity alone.
