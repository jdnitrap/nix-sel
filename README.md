# nix-sel

Nix-native SELinux for NixOS: a phased approach to bringing SELinux to immutable systems.

> **Status: Phase 1 ✓ / Phase 2 foundation ✓ / Phase 3 in progress**
> - Phase 1: SELinux LSM up (custom kernel + systemd), permissive guest proof — [#4](https://github.com/jdnitrap/nix-sel/issues/4), [ADR-0004](docs/adr/0004-selinux-enabled-kernel.md)
> - Phase 2: Side-map write-path (delta/GC/integrity) guest-proven (~586 paths) — [#5](https://github.com/jdnitrap/nix-sel/issues/5)/[#6](https://github.com/jdnitrap/nix-sel/issues/6); benchmarks still open
> - Phase 3: `sshd` + `nginx` **hard-enforced** under global `enforcing=1` — [#7](https://github.com/jdnitrap/nix-sel/issues/7)–[#12](https://github.com/jdnitrap/nix-sel/issues/12)
> - Next: mutable paths / MCS; FUSE deferred to Slice 4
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

- SSH: `ssh -p 2222 -i /tmp/nix-sel-demo-key root@localhost` (or password `nix-sel`)
- **Kernel truth:** `cat /sys/fs/selinux/enforce` → `0` permissive / `1` when `nixSel.mode = "enforcing"`
- Domains (permissive demo on main): `ps -eZ | grep -E 'sshd|nginx'` → `nix_sel_sshd_t` / `nix_sel_nginx_t`
- Also: `getenforce`, `nix-sel-status`, `systemctl is-active sshd nginx`

If `/sys/fs/selinux` is missing, the LSM is not active (config files alone are not enough).

## Status helpers

When `nixSel.enable = true`, `nix-sel-status` and `nix-sel-avc-summary` are on `PATH`:

```bash
nix-sel-status       # Kernel enforce mode and policy installation
nix-sel-avc-summary  # Summarize AVC denials (redacted by default, see docs/TOOLS.md)
```

`nix-sel-status` reports kernel enforce (selinuxfs), `getenforce` when available, and the policy store path.

`nix-sel-avc-summary` processes audit logs (pipe `journalctl -k -b | grep avc | nix-sel-avc-summary`) with redaction of store hashes and sensitive fields by default; use `--raw` for unredacted output (root-only context). See [docs/TOOLS.md](docs/TOOLS.md).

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
| [docs/adr/](docs/adr/) | ADRs; gate 0001–0003 accepted; 0004 kernel/systemd; 0005 label serving (Proposed) |
| [docs/STYLE.md](docs/STYLE.md) | Writing and code rules |
| [docs/IMPL_NOTES.md](docs/IMPL_NOTES.md) | Toolchain, VM-not-container, kernel compile cost |
| [docs/AGENT_WORKFLOW.md](docs/AGENT_WORKFLOW.md) | Claude builds / Grok reviews handshake |

## Non-goals (for now)

- Replacing AppArmor as the default MAC story for general NixOS users
- Fine-grained desktop policy comparable to Fedora targeted on day one
- Production-ready full-system enforcement (Phase 3 aims at **narrow** domain enforcing first)

## License

MIT — see [LICENSE](LICENSE).
