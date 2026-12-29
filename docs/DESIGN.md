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

---

## Core idea

**Put labels beside the store. Confine services with domains. Build policy as a derivation.**

```
┌─────────────────────────────────────────────────────────────┐
│  NixOS generation (closure)                                 │
│    packages + unit files in /nix/store (immutable)          │
└─────────────────────────────┬───────────────────────────────┘
                              │
                              ▼
┌─────────────────────────────────────────────────────────────┐
│  Label side-map  (/var/lib/nix-sel/ or equivalent)          │
│    store-path → SELinux type / context metadata             │
│    updated incrementally on switch (delta closures)         │
└─────────────────────────────┬───────────────────────────────┘
                              │
                              ▼
┌─────────────────────────────────────────────────────────────┐
│  Runtime                                                        │
│    LSM enforcing/permissive                                     │
│    systemd SELinuxContext= / domain options                     │
│    normal xattrs on mutable paths (/var, /etc, homes, …)      │
└─────────────────────────────────────────────────────────────┘

Policy = derivation (refpolicy or Fedora base + NixOS overlay)
```

---

## Solving each major issue

### 1. Store labeling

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

### 2. Relabel cost

- Label **closures**, not the entire disk
- On switch: `new closure − old closure` → label delta only
- Persist label DB outside the store; GC entries when paths are dead
- Version the label DB with the generation where useful for rollback

### 3. systemd / services

- Prefer **unit-level domain** settings (`SELinuxContext=` / NixOS options that generate them)
- Generate contexts from the NixOS module per service
- Focus file labels on writable state and sockets the service uses
- Validate with a small service set first (e.g. sshd, nginx)

### 4. Policy authorship

- Base on **refpolicy** and/or **Fedora targeted**, plus a **NixOS overlay**
- Auto-bind common NixOS services from module metadata where possible
- Hand-maintain Nix-specific domains: nix-daemon, activation, `/nix`, profiles, switch-to-configuration
- **Policy is a derivation**: `nixos-rebuild` cannot activate an invalid policy

### 5. Nix daemon

Phased:

1. **Activation-time** updates to the label side-map (no daemon patch yet)
2. Optional **libselinux** awareness in nix-daemon so create/replace/delete updates the map
3. Upstream discussion once the side-map design is proven out-of-tree

### 6. Adoption / safety

Ship modes:

1. `disabled` (default for general products)
2. `permissive` + AVC audit collection
3. `enforcing` for a **declared allow-list of domains/services**
4. Broader profiles later

Never jump to “enforcing everything” as the first user-facing switch.

### 7. Learning loop (permissive → policy)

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

### 8. Android-derived hardening patterns

Three patterns from Android's SELinux deployment transfer directly:

- **Neverallow rules as build-time checks.** Android's policy compiler rejects
  the build if a forbidden access pattern appears. Encode neverallow assertions
  as Nix checks so a policy granting, for example, nix-daemon write access to
  `/etc` fails at evaluation time rather than at runtime. This extends the
  derivation-fails-the-build property from section four into explicit negative
  constraints.
- **Per-service MCS categories.** Android assigns each app its own
  `untrusted_app` variant with a unique MCS category so two apps cannot see
  each other's data even when allow rules overlap. Apply the same to confined
  systemd services: per-service category tags ensure sshd and nginx domains
  cannot access each other's sockets or state directories despite shared base
  policy.
- **Automated AVC triage.** Android clustered similar denials before human
  review, cutting the manual burden when permissive mode ran at scale. Add a
  clustering step to the staged-merge workflow from section seven that groups
  denials by source domain, target type, and permission class, presenting one
  representative rule per cluster for approval.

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
