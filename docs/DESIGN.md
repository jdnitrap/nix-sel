# Design: nix-sel

A Nix-native SELinux architecture. Documentation only; names may change when
implementation starts.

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
│    LSM enforcing/permissive                                │
│    systemd SELinuxContext= / domain options                │
│    normal xattrs on mutable paths (/var, /etc, homes, …)  │
└────────────────────────────────────────────────────────────┘

Policy = derivation (refpolicy or Fedora base + NixOS overlay)
```

---

## Vertical slices (build order)

### Slice 0 — Walking skeleton

The smallest system that proves the LSM hook works on NixOS:

- Hand-written policy file (no compiler, no generator)
- One confined service (sshd) in permissive mode
- Boot a demo VM, confirm the domain loads and AVCs appear in the log
- No side-map, no delta labeling, no abstractions

**Exit criteria:** permissive boot, one domain, real AVC output. Everything
else in this document is subordinate to this slice succeeding.

### Slice 1 — Policy as derivation

- The hand-written policy from slice 0 becomes a Nix derivation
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
  rule proposals (section 7)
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

## Horizontal concerns (apply within slices, not before them)

### Store labeling

**Do not** treat `/nix/store` like `/usr` with durable primary xattrs.

**Do:**

- Maintain a **side map** keyed by store path (and/or stable identity)
- Apply labels via overlay/metacopy, virtual metadata, or equivalent
- Use real xattrs freely on **mutable** hierarchies (`/var`, `/etc`, `/home`, sockets)

Candidate mechanisms (pick during implementation with benchmarks):

| Mechanism | Role |
|-----------|------|
| Metadata overlay / metacopy | Lower = store content; upper = labels |
| Virtual metadata (FUSE/metafs) | Serve labels without rewriting store |
| Path-pattern + strong domains | Reduce dependence on per-file store labels |

**Recommended bias:** side-map + overlay if performance is acceptable; FUSE only if needed; always invest in systemd domains so not every permission depends on store file labels.

### Relabel cost

- Label **closures**, not the entire disk
- On switch: `new closure − old closure` → label delta only
- Persist label DB outside the store; GC entries when paths are dead
- Version the label DB with the generation where useful for rollback

### systemd / services

- Prefer **unit-level domain** settings (`SELinuxContext=` / NixOS options that generate them)
- Generate contexts from the NixOS module per service
- Focus file labels on writable state and sockets the service uses
- Validate with a small service set first (e.g. sshd, nginx)

### Policy authorship

- Base on **refpolicy** and/or **Fedora targeted**, plus a **NixOS overlay**
- Auto-bind common NixOS services from module metadata where possible
- Hand-maintain Nix-specific domains: nix-daemon, activation, `/nix`, profiles, switch-to-configuration
- **Policy is a derivation**: `nixos-rebuild` cannot activate an invalid policy

### Nix daemon

Phased:

1. **Activation-time** updates to the label side-map (no daemon patch yet)
2. Optional **libselinux** awareness in nix-daemon so create/replace/delete updates the map
3. Upstream discussion once the side-map design is proven out-of-tree

### Adoption / safety

Ship modes:

1. `disabled` (default for general products)
2. `permissive` + AVC audit collection
3. `enforcing` for a **declared allow-list of domains/services**
4. Broader profiles later

Never jump to "enforcing everything" as the first user-facing switch.

### Learning loop (permissive → policy)

Permissive mode logs denials without a human in the loop. The improvement over
Fedora's `audit2allow` and AppArmor's complain-mode tooling is that every
learned rule is forced through Nix's accountability properties:

- **Hashed proposals.** Auto-generated allow rules become derivation inputs with
  content hashes, so the diff between what the learner proposed and what
  actually shipped is always visible — Fedora's audit2allow leaves no paper trail.
- **Staged merge.** Generated rules land in a staging set and only enter policy
  after explicit human approval, turning the learning loop into a pull-request
  workflow instead of a silent file edit on a live system.
- **Generational history.** Because each system generation is a commit, the full
  timeline of what the learner changed and when is queryable, and a bad learned
  rule rolls back the same way any other config does.

The judgment of which denials are legitimate traffic versus an attack remains
human — the loop removes the manual transcription, not the responsibility.

### Android-derived hardening patterns

Three patterns from Android's SELinux deployment transfer directly:

- **Neverallow rules as build-time checks.** Android's policy compiler rejects
  the build if a forbidden access pattern appears. Encode neverallow assertions
  as Nix checks so a policy granting, for example, nix-daemon write access to
  `/etc` fails at evaluation time rather than at runtime. This extends the
  derivation-fails-the-build property from policy authorship into explicit
  negative constraints.
- **Per-service MCS categories.** Android assigns each app its own
  `untrusted_app` variant with a unique MCS category so two apps cannot see
  each other's data even when allow rules overlap. Apply the same to confined
  systemd services: per-service category tags ensure sshd and nginx domains
  cannot access each other's sockets or state directories despite shared base
  policy.
- **Automated AVC triage.** Android clustered similar denials before human
  review, cutting the manual burden when permissive mode ran at scale. Add a
  clustering step to the staged-merge workflow that groups denials by source
  domain, target type, and permission class, presenting one representative rule
  per cluster for approval.

### Fedora Atomic-derived label integration

Fedora Atomic (Silverblue, Kinoite, CoreOS) bakes SELinux into the OSTree
commit: libostree's OstreeSePolicy extracts policy from the commit and runs
setfiles across the checked-out tree at finalize time, with the immutable
policy copy under `/usr/etc/selinux` and a mutable `/etc/selinux` overlay for
booleans and local modules. Three improvements over that model, adapted to
Nix:

- **Labels as derivation inputs, not stamps.** Fedora stamps labels onto the
  tree after the build; Nix can make the label a pure function of the store
  path and an input to the derivation hash itself. A tampered label fails the
  build rather than surviving to a later verification step. Same derivation,
  same hash, same label, every time, with zero reconciliation.
- **Eliminate the /etc overlay merge problem.** Fedora's mutable overlay is
  where package post-install scripts drop SELinux modules, and image swaps can
  leave duplicate `file_contexts` specs that break every future deployment
  (ostreedev#3563). Compose booleans and local modules as NixOS options into
  one policy derivation at eval time — no rsync reset, no stale modules, no
  failed switches. The policy is just another build product.
- **Zero labeling I/O on the switch path.** Fedora still runs setfiles across
  the whole tree at finalize, which is where boot-time cost hides. Since the
  store is immutable, serve labels through an overlay or FUSE layer that
  applies them on read — the side-map becomes the read-time source of truth,
  and switch-time work shrinks to registering the new closure's label entries.

The side-map is not deleted by this; it becomes the serving layer rather than
a write-time database. The integrity question from the threat model (Class B
adversary writing `/var/lib`) is narrowed to protecting the read-time source
rather than a post-boot reconciliation target.

### AppArmor-derived approachability patterns

nix-sel selectively borrows from AppArmor where it solves SELinux's
approachability gap without inheriting AppArmor's limitations. The principle:
path-oriented shorthand that compiles down to type-enforcement rules, so the
user writes rules a sysadmin can read and never sees a domain.

- **Path-to-type compiler as the front door.** The user writes path rules in
  the NixOS module; the compiler emits the TE rules and file_contexts behind
  the scenes. This is the single biggest approachability win SELinux has
  always lacked — AppArmor proved path-based rules are learnable in an
  afternoon, and Nix expressions can generate the equivalent policy directly.
- **Named abstractions via Nix functions.** AppArmor's `abstractions/`
  include mechanism reuses common rule bundles across profiles. In Nix this
  is a function returning a rule set that modules import and compose — same
  reuse, no new DSL.
- **Explicit network rules.** AppArmor's `network tcp` / `network dgram`
  statements make socket access visible and auditable. SELinux type-enforcement
  handles sockets implicitly through types, which obscures who can connect
  where. Emitting explicit network-access statements in the generated policy
  is a readability win for review.
- **Four-letter permission shorthand.** AppArmor's r/w/x/m collapses verbose
  allow statements into glanceable form. Map onto a Nix function taking a
  path and a permission list.
- **Deny rules as a soft enforcement lever.** AppArmor's explicit denial
  overrides any allow at runtime while staying visible in the policy text —
  the inverse of neverallow, which fails the build. Deny rules give a middle
  ground between permissive and full enforcing that remains auditable.
- **Tunables as NixOS options.** AppArmor's boolean tunables map directly
  onto NixOS module options, already consistent with eval-time composition.
- **Complain mode.** Already present in the design (adoption modes, mode two);
  AppArmor's equivalent is the proven template for the permissive learning
  loop.

**Explicitly skipped:** AppArmor's profile language / DSL. Writing another
policy DSL when Nix expressions generate policy directly would duplicate what
Nix already solves. The compiler approach inverts it — Nix is the authoring
language, TE rules are the output.

**Sequencing:** documentation only for now. The path-to-type compiler is a
later widening, not a slice; do not build it before the permissive VM
produces real denials that justify which abstractions to extract first.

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
