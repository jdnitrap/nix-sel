# Design: nix-sel

A Nix-native SELinux architecture. Implementation is underway (Phases 1–2
foundation done; Phase 3 domains in progress). Names may still change.

## Goals

1. Work with immutable `/nix/store`, not against it
2. Keep generation switch and rollback first-class
3. Prefer declarative policy (policy build fails ⇒ system does not switch)
4. Start permissive and narrow; grow enforcing surface deliberately
5. Remain optional — AppArmor can stay the default MAC for many users

## Non-goals (initial implementation era)

- Full Fedora desktop parity on day one
- Requiring in-store xattrs as the only label source
- Full relabel of the store on every boot
- Building horizontal layers before any vertical slice walks

---

## Core idea

**Put labels beside the store. Confine services with domains. Build policy as a derivation.**

But the architecture is not the build order. The layers below are the *target
shape* — what the finished system looks like decomposed. Implementation proceeds
by **vertical slices**: one complete path from module option to running
confined service, end to end, before any layer is widened.

```
┌─────────────────────────────────────────────────────────────┐
│  NixOS generation (closure)                                 │
│    packages + unit files in /nix/store (immutable)          │
└────────────────────────────────────────────────────────────┘
                              │
                              ▼
┌────────────────────────────────────────────────────────────┐
│  Label side-map  (/var/lib/nix-sel/ or equivalent)          │
│    store-path → SELinux type / context metadata             │
│    updated incrementally on switch (delta closures)         │
└────────────────────────────────────────────────────────────┘
                              │
                              ▼
┌────────────────────────────────────────────────────────────┐
│  Runtime                                                   │
│    LSM (Linux Security Module) enforcing/permissive         │
│    systemd SELinuxContext= / domain options                │
│    normal xattrs on mutable paths (/var, /etc, homes, …)  │
└────────────────────────────────────────────────────────────┘

Policy = derivation (refpolicy or Fedora base + NixOS overlay)
```

---

## Vertical slices (build order)

### Slice 0 — Walking skeleton

The smallest system that proves the LSM hook works on NixOS:

- Hand-written **CIL** under `policy/`, compiled with in-repo `secilc`
  (SELinux userspace 3.11). Not m4, not raw TE. nixpkgs may lack a top-level
  `secilc` attribute; packaging it in-tree is intentional for Phase 1.
- **ADR-0004:** stock NixOS kernels lack SELinux — enable via
  `boot.kernelPatches` / `structuredExtraConfig`, and use
  `systemd.override { withSelinux = true; }`, so `/sys/fs/selinux` can exist.
- One confined service (sshd) in permissive mode
- Boot a demo VM; prove LSM with `/sys/fs/selinux/enforce` (not config alone)
- No side-map, no delta labeling, no abstractions

**Clarification on `nix_sel_unlabeled_t` in slice 0:** Slice 0 has no side-map,
so the kernel assigns its default unlabeled context to store paths. The policy
file defines `nix_sel_unlabeled_t` as the type that context maps to — this is
not a side-map lookup, it is a static policy mapping from the kernel's
unlabeled default to the restrictive catch-all domain. The domain's rules
(deny-by-default, no transitions, neverallow target) are identical whether the
path is absent from a side-map (slices 2+) or simply unlabeled (slice 0).
Slice 0 therefore exercises the catch-all's semantics without the side-map
infrastructure.

**Exit criteria:** permissive boot, one domain, real AVC output. Everything
else in this document is subordinate to this slice succeeding.

### Slice 1 — Policy as derivation

- The hand-written CIL from slice 0 becomes a Nix derivation
- `nixos-rebuild` refuses to activate if the policy is invalid
- Module option `nixSel.mode = "permissive"` toggles the LSM state

**Exit criteria:** invalid policy fails the build; valid policy ships as a
build product with a content hash.

### Slice 2 — Delta labeling

- Side-map keyed by store path, updated on switch as
  `new closure − old closure`
- Persist outside the store; GC dead entries; version with generation
- Still permissive — the map is written but not enforced

**Exit criteria:** switch labels only the delta within a bounded time budget;
rollback leaves no contradictory map.

### Slice 3 — Second service, real domains

- Confine nginx alongside sshd with distinct domains
- File labels focused on writable state and sockets each service uses
- Per-service MCS categories so the two cannot see each other's state

**Exit criteria:** two confined services with meaningful, non-overlapping
domains; shared base policy does not leak access between them.

### Slice 4 — Read-time label serving

- Side-map becomes the read-time source; labels served via overlay or FUSE
  on read, zero setfiles I/O on the switch path
- xattr hook for confined services only, not system-wide

**Exit criteria:** switch-time work shrinks to registering new closure label
entries; boot-time labeling I/O is eliminated or bounded.

### Slice 5 — Learning loop

- Permissive AVC collection with hashed, staged, generationally tracked
  rule proposals
- Human approval via pull-request workflow before merge

**Exit criteria:** a learned rule can be proposed, reviewed, merged, and
rolled back entirely through Nix generations.

### Slice 6 — Enforcing mode

- Declared allow-list of domains/services moves to enforcing
- Deny rules as the soft lever between permissive and full enforcing
- Neverallow assertions as eval-time checks

**Exit criteria:** at least one service enforcing with audited denials;
broader profiles remain future work.

Later slices (path-to-type compiler, explicit network rules, permission
shorthand, tunables) are **horizontal widenings** — they improve authoring
experience across all slices but are not themselves slices. They slot in
when the walking skeleton justifies them.

---

## Label DB reset procedure

This section exists because ADR-0001's consequences reference it. Two
recovery paths, chosen by the operator after a failed switch:

**Legitimate loss** (disk failure, accidental deletion, VM snapshot
rollback past the DB's creation). The side-map is authoritative metadata,
not secret keying material — it can be rebuilt. Procedure: boot the
previous generation (whose label set is known), run the label-closure
scan over that generation's store closure to repopulate `/var/lib/nix-sel`,
verify the new hash matches the generation's recorded hash, then switch
forward again. This is a rebuild, not a restore — the DB is derived
state, not primary state.

**Suspected attack** (hash mismatch on a switch where no operator action
occurred). Do not rebuild. The mismatch means either the DB or the hash
file was modified after the last verified write. Preserve both the DB and
the hash file as evidence, boot a recovery generation that does not depend
on the side-map (permissive or disabled mode), and treat the incident as
a Class B compromise per the threat model — the box's integrity is in
question, not just the label metadata.

The distinction matters because rebuilding after an attack silently
accepts the attacker's last write as ground truth.

---

## Horizontal concerns (compressed — detail lives in ADRs and linked notes)

Each concern below is one paragraph. The verbose borrowed-pattern writeups
(Android neverallow/MCS/AVC-triage, Fedora Atomic label integration, AppArmor
path-to-type compiler and abstractions) were demoted from this spine because
they are adoption-phase patterns, not build-order dependencies. Their full
rationale is preserved in the commit history of this file and will be
re-expanded into `docs/BORROWED.md` when Phase 3 begins.

### Store labeling

Do not treat `/nix/store` like `/usr` with durable primary xattrs. Maintain a
side map keyed by store path; apply labels via overlay/metacopy, virtual
metadata, or equivalent; use real xattrs freely on mutable hierarchies. Pick
the mechanism with Phase 2 benchmarks (ADR pending).

### Relabel cost

Label closures, not the disk. On switch, label only `new closure − old
closure`. Persist the label DB outside the store, GC dead entries, version
with the generation. Integrity: hash-on-write, activation-time verify,
mismatch fails the switch (ADR-0001).

### systemd / services

Prefer unit-level domain settings (`SELinuxContext=`) generated from the
NixOS module per service. Focus file labels on writable state and sockets.
Validate with sshd and nginx first.

### Policy authorship

Base on refpolicy and/or Fedora targeted plus a NixOS overlay.
Auto-bind common services from module metadata; hand-maintain nix-daemon,
activation, `/nix`, profiles, switch-to-configuration. Policy is a derivation.
Inputs hash-locked per generation (ADR-0003).

### Nix daemon

Phased: activation-time side-map updates first, optional libselinux
awareness in nix-daemon second, upstream discussion only after the side-map
is proven out-of-tree.

### Adoption / safety

Modes: disabled (default), permissive with AVC collection, enforcing for a
declared allow-list, broader profiles later. Never ship enforcing-everything
as the first knob.

### Learning loop

Permissive AVC collection feeds hashed, staged, generationally tracked rule
proposals. Human approval via pull-request workflow. AVC summaries crossing
a user boundary are redacted at the producer; raw AVC stays root-only
(ADR-0002).

### The `nix_sel_unlabeled_t` catch-all

Any store path absent from the side-map receives this restrictive domain —
never unconfined. It can read nothing outside its own closure, cannot
transition to a confined service domain, and is itself a neverallow target:
no rule may grant it write access to any confined path. Fail-closed by
construction. In slice 0, before the side-map exists, the kernel's default
unlabeled context maps to this same domain via static policy (see Slice 0
clarification above).

---

## Module sketch (future; not implemented here)

Illustrative only:

```nix
nixSel = {
  enable = true;
  mode = "permissive"; # disabled | permissive | enforcing
  policy = "nixos-minimal"; # later: broader profiles
  services.sshd.confined = true;
  # labelDbDir = "/var/lib/nix-sel";
};```

Exact option names are TBD in the implementation session.

---

## Success criteria (when implementation exists)

- Permissive boot on a demo VM with declarative policy derivation
- Generation switch updates only delta labels within a bounded time budget
- At least two confined services with meaningful domains
- Rollback does not leave a contradictory label DB
- Clear docs: what works, what is experimental, what will brick you
