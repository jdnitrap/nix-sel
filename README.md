# nix-sel

Nix-native SELinux for NixOS: a phased approach to bringing SELinux to immutable systems.

> **Status: Phase 1 ✓ / Phase 2 Slice 2 ✓** (Slices 0–1 + side-map foundation)
> - Phase 1: Kernel + systemd SELinux-enabled, permissive mode proven — [issue #4](https://github.com/jdnitrap/nix-sel/issues/4), [ADR-0004](docs/adr/0004-selinux-enabled-kernel.md)
> - Phase 2 Slice 2: Label persistence (side-map DB) working, 586 paths labeled on first boot — [issue #6](https://github.com/jdnitrap/nix-sel/issues/6)
> - Next: Phase 2 benchmarks (optional) / Phase 3 Slice 3 confinement — no FUSE until Slice 4
> **Experimental.** Not for production. Breaking changes expected.

## Why this exists

SELinux on NixOS is still experimental. Several out-of-tree efforts explore
different approaches. The hard problem is not only turning on an LSM — it is
making **labels and policy coexist with an immutable, content-addressed
`/nix/store`**, and (on stock NixOS) shipping a **kernel and systemd that
actually include SELinux**.

`nix-sel` captures one coherent design:

- Labels **beside** the store (side map), not classic in-store xattrs as the primary model
- **Incremental**, generation-aware labeling
- **systemd domain** confinement as a first-class path
- **Policy as a derivation** (invalid policy fails the build)
- Optional later **nix-daemon** integration
- Ship **permissive → narrow enforcing → broader profiles**, not all-or-nothing

## Try the demo

Requires a flake checkout with `flake.lock` (nixpkgs **nixos-26.11**).

```bash
nix build .#nixosConfigurations.demo.config.system.build.vm
```

**First build after enabling SELinux in the module compiles a custom kernel.**
That can take a long time; later builds reuse the Nix store cache (ADR-0004).

Run headless with SSH port-forward (typical lab/tmux host):

```bash
export QEMU_OPTS='-nographic'
export QEMU_NET_OPTS='hostfwd=tcp::2222-:22'
./result/bin/run-*-vm
```

- SSH: `ssh -p 2222 root@localhost` (password `nix-sel`, or the demo pubkey if configured)
- **Kernel truth:** `cat /sys/fs/selinux/enforce` → expect `0` in permissive
- Also: `getenforce`, `nix-sel-status`, `systemctl is-active sshd`

If `/sys/fs/selinux` is missing, the LSM is not active (config files alone are not enough).

## Status helper

When `nixSel.enable = true`, `nix-sel-status` is on `PATH`:

```bash
nix-sel-status
```

Reports kernel enforce (selinuxfs), `getenforce` when available, and the policy store path.

**Flake lock: intentional.** Policy reproducibility requires pinned nixpkgs.
See `docs/IMPL_NOTES.md` and ADR-0003.

## Docs

| Doc | Contents |
|-----|----------|
| [roadmap.md](roadmap.md) | Phased plan (Phase 0–6) aligned with DESIGN.md vertical slices |
| [docs/PROBLEM.md](docs/PROBLEM.md) | Main issues (store, relabel cost, systemd, policy scale, daemon) |
| [docs/DESIGN.md](docs/DESIGN.md) | Architecture: vertical slices first, horizontal concerns second |
| [docs/THREAT_MODEL.md](docs/THREAT_MODEL.md) | Adversary classes, assets, gate decisions |
| [docs/RELATED.md](docs/RELATED.md) | Related repos and how this differs |
| [docs/adr/](docs/adr/) | ADRs; gate 0001–0003 accepted; 0004 SELinux kernel/systemd |
| [docs/STYLE.md](docs/STYLE.md) | Writing and code rules |
| [docs/IMPL_NOTES.md](docs/IMPL_NOTES.md) | Toolchain, VM-not-container, kernel compile cost |
| [docs/AGENT_WORKFLOW.md](docs/AGENT_WORKFLOW.md) | Claude builds / Grok reviews handshake |

## Non-goals (for now)

- Replacing AppArmor as the default MAC story for general NixOS users
- Fine-grained desktop policy comparable to Fedora targeted on day one
- Production-ready enforcement (Phase 1 stays permissive-focused)

## License

MIT — see [LICENSE](LICENSE).
