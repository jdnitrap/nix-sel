# Problem: SELinux on NixOS

## Summary

On distros whose kernels already include SELinux, enabling the LSM looks
easy. On **stock NixOS** the kernel ships without `CONFIG_SECURITY_SELINUX`,
so a real permissive demo also needs a SELinux-enabled kernel and
SELinux-aware systemd (ADR-0004). Making SELinux **correct, fast, and
declarative** with an immutable store remains hard either way — NixOS does
not look like Fedora or RHEL at the filesystem layer.

## Current project status (pointer)

See [README.md](../README.md) and [roadmap.md](../roadmap.md). Short version:
Phase 1 LSM proof and Phase 2 side-map write-path are guest-proven; Phase 3 has
`sshd`/`nginx` domains in permissive mode; narrow enforcing and read-time label
serving remain open. This document stays the **problem** statement — it is not
the status board.

## Issue 1 — The Nix store (primary)

SELinux traditionally labels files with extended attributes and treats those
labels as authoritative.

On NixOS, most executables, libraries, and unit files live under `/nix/store`:

- Content-addressed and treated as **immutable**
- Shared across system generations
- Historically **hostile to durable SELinux xattrs** (Nix does not preserve
  labels the way a normal distro package manager does)

So "`restorecon -R /nix/store` like `/usr`" is the wrong mental model.

### Consequences

- Labels written into the store may not persist or may fight the daemon
- Bind mounts and activation scripts complicate where the labeled inode is
- Any design that requires mutating store metadata on every build will hurt

## Issue 2 — Relabel cost on switch / boot

Experimental integrations that fully relabel on boot or switch show large
overheads. SENix (Naxdy, permissive main, Nov 2026) reported roughly **9x boot
slowdown** from full relabel and **2–20x** on store-heavy workloads versus plain
NixOS on the same VM. A reference implementation using overlayfs reported about
**+5% boot** and **+4–12%** on store-heavy work — the delta between these two
approaches is the entire argument for incremental labeling.

| Approach | Boot overhead | Store-heavy overhead | Source |
|----------|-------------|---------------------|--------|
| SENix (full relabel, permissive) | ~9x | 2–20x | Naxdy discourse benchmark, Nov 2026 |
| Overlayfs metacopy (numinit-style) | ~+5% | +4–12% | Discourse SELinux thread, Apr 2025 |
| nix-sel target (delta only) | TBD in Phase 2 | TBD in Phase 2 | — |

NixOS switches generations often. A design that relabels the world each time
will never feel native. **nix-sel's success criterion:** switch labels only the
closure delta within a bounded budget, documented with numbers in Phase 2.

## Issue 3 — systemd units live in the store

Unit files and many service binaries are store paths. Classic "label the unit
file, domain transition from the binary label" is awkward when those paths are
immutable and regenerated with new hashes every rebuild.

## Issue 4 — Policy authorship at NixOS scale

Fedora maintains a large targeted policy for RPM paths. NixOS paths are
`/nix/store/<hash>-name/...`. A naive port of path-based file contexts does not
map 1:1.

Someone must:

- Cover nix-daemon, activation, `/nix`, profiles
- Bind common services without hand-writing policy for every package forever
- Keep policy **declarative** and reviewable

## Issue 5 — Nix daemon awareness

If the daemon creates/replaces store paths without updating a label side-map
(or contexts), activation scripts must continually paper over reality.
Long-term, optional SELinux awareness in Nix itself is part of a complete fix.

**Fail-closed default for the unlabeled window:** any store path absent from the
side-map receives a restrictive catch-all domain (`nix_sel_unlabeled_t`) — never
the unconfined or default-permissive fallback. A path in that domain can read
nothing outside its own closure and cannot transition to a confined service
domain. This means an attacker who triggers a build during the window between
daemon creation and activation labeling gets a process that is confined by
construction, not one that inherits ambient trust. The catch-all domain is
itself a neverallow target: no rule may grant it write access to any confined
path.

## Issue 6 — Product expectations

Users expect either:

- "It just works enforcing," or
- A clear experimental switch with audit/permissive first

Shipping enforcing-all as the first knob will brick exploratory machines and
poison adoption.

## Issue 7 — Threat model

Who the design defends against and what it does not attempt:

| Adversary | Goal | What nix-sel addresses | What it does not |
|-----------|------|----------------------|------------------|
| Compromised service (sshd, nginx, etc.) | Lateral movement, reading other services' state | Domain confinement limits what a compromised process can touch | Does not prevent the initial compromise |
| Local unprivileged user | Privilege escalation via confused-deputy services | Narrow enforcing domains + MCS categories | Does not sandbox the user's own session by default |
| Supply-chain / malicious package in the store | Execute code as a trusted domain | Policy-as-derivation fails closed; side-map integrity check on switch | Does not audit package contents |
| Attacker with write access to `/var` | Forge label metadata to gain a domain | Side-map integrity hash verified at activation; mismatch = failed switch | Physical access to the label DB is out of scope for v1 |
| Multi-user info leak via AVC logs | Read store paths / process names of other users | AVC log restricted to root + nix-sel user; redacted summaries for consumers | Full auditd tuning is a separate hardening track |

The side-map's integrity property is the load-bearing one: it is the only mutable
security metadata in the design, so it gets the strongest verification.

## What is *not* the main issue

- Missing `libselinux` packages in nixpkgs (packaging has improved)
- Lack of people interested (multiple experimental repos exist)
- Secure Boot (important, but a separate track)

## Bottom line

Until **labels beside the store**, **incremental per-generation updates**, and
**service domain wiring** are solved, SELinux on NixOS stays experimental —
regardless of how polished `sestatus` looks after a kernel boot param.
