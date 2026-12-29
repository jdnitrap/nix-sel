# nix-sel

**Documentation only** for bringing SELinux to NixOS in a Nix-native way.

This repository holds design notes, problem analysis, and a phased plan.
Implementation is intentionally deferred to a later dedicated session.

> Status: **design / paper**. No modules, packages, or enforcing demos yet.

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

## Docs

| Doc | Contents |
|-----|----------|
| [roadmap.md](roadmap.md) | Phased plan (Phase 0–6) aligned with DESIGN.md vertical slices |
| [docs/PROBLEM.md](docs/PROBLEM.md) | Main issues (store, relabel cost, systemd, policy scale, daemon) |
| [docs/DESIGN.md](docs/DESIGN.md) | Proposed architecture: vertical slices first, horizontal concerns second |
| [docs/THREAT_MODEL.md](docs/THREAT_MODEL.md) | Adversary classes, assets, provisional decisions |
| [docs/RELATED.md](docs/RELATED.md) | Related repos and how this differs |
| [docs/adr/](docs/adr/) | Architecture decision records; three gate ADRs pending acceptance |
| [docs/STYLE.md](docs/STYLE.md) | Writing and code rules: KISS, modularity, human-readable, idiot test |

## Non-goals (for now)

- Shipping a usable NixOS module in this repo today
- Replacing AppArmor as the default MAC story for general NixOS users
- Fine-grained desktop policy comparable to Fedora targeted on day one

## License

MIT — see [LICENSE](LICENSE).
