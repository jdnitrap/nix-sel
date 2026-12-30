# nix-sel

Nix-native SELinux for NixOS: a phased approach to bringing SELinux to immutable systems.

> **Status: Phase 1 / Slice 0 (walking skeleton)**. Permissive-mode demo available; production use not recommended.
> **Experimental / under development.** This is a proof-of-concept; breaking changes expected.

## Why this exists

SELinux on NixOS is still experimental. Several out-of-tree efforts explore
different approaches. The hard problem is not enabling the LSM — it is making
**labels and policy coexist with an immutable, content-addressed `/nix/store`**.

`nix-sel` captures one coherent design:

- Labels **beside** the store (side map), not classic in-store xattrs as the primary model
- **Incremental**, generation-aware labeling
- **systemd domain** confinement as a first-class path
- **Policy as a derivation** (invalid policy fails the build)
- Optional later **nix-daemon** integration
- Ship **permissive → narrow enforcing → broader profiles**, not all-or-nothing

## Try the demo

Build and run the Slice 0 demo VM (permissive mode, sshd confined):

```bash
nix build .#nixosConfigurations.demo.config.system.build.vm
./result/bin/run-nixos-vm
```

The VM runs QEMU locally with sshd available on port 2222 (host). SELinux starts in permissive mode; confined domains log denials to audit log without blocking access.

To verify: `ssh -p 2222 root@localhost` (password: nix-sel), then `getenforce` and `ausearch -k denials`.

## Status helper

When `nixSel.enable = true`, the `nix-sel-status` helper is available on `PATH`:

```bash
nix-sel-status
```

Shows current SELinux mode (from `getenforce` or config), policy type, and policy store location.

**Flake lock: Intentional.** Security policy reproducibility requires pinned nixpkgs, not floating channels. See `docs/IMPL_NOTES.md`.

## Docs

| Doc | Contents |
|-----|----------|
| [roadmap.md](roadmap.md) | Phased plan (Phase 0–6) aligned with DESIGN.md vertical slices |
| [docs/PROBLEM.md](docs/PROBLEM.md) | Main issues (store, relabel cost, systemd, policy scale, daemon) |
| [docs/DESIGN.md](docs/DESIGN.md) | Proposed architecture: vertical slices first, horizontal concerns second |
| [docs/THREAT_MODEL.md](docs/THREAT_MODEL.md) | Adversary classes, assets, provisional decisions |
| [docs/RELATED.md](docs/RELATED.md) | Related repos and how this differs |
| [docs/adr/](docs/adr/) | Architecture decision records; gate ADRs 0001–0003 accepted |
| [docs/STYLE.md](docs/STYLE.md) | Writing and code rules: KISS, modularity, human-readable, idiot test |
| [docs/IMPL_NOTES.md](docs/IMPL_NOTES.md) | Implementation session notes (toolchain, runtime, format choices) |

## Non-goals (for now)

- Replacing AppArmor as the default MAC story for general NixOS users
- Fine-grained desktop policy comparable to Fedora targeted on day one
- Production-ready enforcement (Slice 1 is permissive-only walking skeleton)

## License

MIT — see [LICENSE](LICENSE).
