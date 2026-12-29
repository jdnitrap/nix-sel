# nix-sel roadmap

North-star plan for Nix-native SELinux on NixOS.

This repository is **docs-first**. Implementation starts in a later dedicated
session. Detailed design lives in `docs/DESIGN.md`; problems in `docs/PROBLEM.md`;
threat model in `docs/THREAT_MODEL.md`; decisions in `docs/adr/`;
writing and code rules in `docs/STYLE.md`.

**This file at the repo root is canonical.** `docs/ROADMAP.md` is retired.

## Phase-to-slice mapping

Roadmap phases and DESIGN.md vertical slices describe the same sequence.
Phase numbers are the session-planning view; slice numbers are the build-order
view. They must stay aligned — update both in the same commit when either
changes.

| Roadmap phase | DESIGN.md slice | Theme |
|---------------|-----------------|-------|
| Phase 1 | Slice 0 | Walking skeleton: hand-written policy, one service, permissive VM |
| Phase 1 | Slice 1 | Policy as derivation (build fails on invalid policy) |
| Phase 2 | Slice 2 | Label side-map, delta-only switch labeling |
| Phase 3 | Slice 3 | Second service, real domains, MCS categories |
| Phase 3 | Slice 4 | Read-time label serving (overlay/FUSE on read) |
| Phase 3 | Slice 5 | Learning loop (hashed proposals, staged merge) |
| Phase 3 | Slice 6 | Enforcing mode for allow-listed domains |
| Phase 4 | Horizontal | Policy profiles, productization |
| Phase 5 | Horizontal | Optional nix-daemon hooks |
| Phase 6 | Horizontal | Ecosystem, consumer API, docs polish |

Slices 0–6 are the **build order**. Phases 4–6 and the AppArmor/Fedora/Android
patterns are **horizontal widenings** — they improve authoring and packaging
across slices but are not themselves build steps.

```
Phase 0 (now)     paper only
Phase 1           skeleton + permissive VM
Phase 2           label side-map + incremental switch
Phase 3           service domains (narrow enforcing)
Phase 4           policy profiles
Phase 5           optional nix-daemon hooks
Phase 6           ecosystem (consumer API, docs polish)
```

---

## Phase 0 — Paper (current)

**Goal:** Capture the bet so a future session does not re-derive it from scratch.

| Deliverable | Status |
|-------------|--------|
| Problem statement (`docs/PROBLEM.md`) | Done |
| Architecture (`docs/DESIGN.md`) | Done |
| Related work (`docs/RELATED.md`) | Done |
| Threat model (`docs/THREAT_MODEL.md`) | Done |
| Style guide (`docs/STYLE.md`) | Done |
| ADR template (`docs/adr/0000-template.md`) | Done |
| ADR-0001 side-map integrity | Proposed |
| ADR-0002 AVC redaction | Proposed |
| ADR-0003 policy input pinning | Proposed |
| This roadmap | Done |

**Exit criteria:** Someone can open the repo cold and know what to build first.

---

## Gate between Phase 0 and Phase 1

Before any Phase 1 code, **all three ADRs must be accepted** (status flipped
from proposed to accepted in `docs/adr/`) and the unlabeled-domain note must
exist in `docs/DESIGN.md`. The gate is enforced by the absence of Phase 1
code in this repo — there is no `flake.nix`, no module, no VM target. A
session that starts Phase 1 code without accepted ADRs is out of process.

Gate items, all pending acceptance:

- [ ] ADR-0001 side-map integrity — status: proposed
- [ ] ADR-0002 AVC redaction — status: proposed
- [ ] ADR-0003 policy input pinning — status: proposed
- [x] `nix_sel_unlabeled_t` catch-all domain semantics documented in DESIGN.md

## Phase 1 — Skeleton

**Goal:** A flake that boots SELinux in **permissive** mode in a VM with a
minimal declarative policy derivation.

- [ ] `flake.nix` exporting `nixosModules.nix-sel` (name TBD)
- [ ] Wire LSM / SELinux enable through current NixOS options
- [ ] Minimal **policy-as-derivation** (build fails on invalid policy)
- [ ] `nixosConfigurations.demo` + `build-vm` path
- [ ] Status helper (`sestatus` / mode reporting)
- [ ] README: how to try the VM; explicit "experimental / permissive only"

** policy format for slice 0:** CIL (Common Intermediate Language) via a
checked-in `.cil` file compiled with `secilc` from refpolicy's CIL output.
Not m4 refpolicy sources, not raw TE — CIL is the format `secilc` and
modern refpolicy builds consume directly, and it round-trips cleanly through
Nix derivations. This choice is recorded here so slice 0 has no ambiguity;
if implementation reveals CIL is wrong for the NixOS overlay, that divergence
gets its own ADR.

**Exit criteria:** Demo VM boots permissive; policy is a build product; no claim of production readiness.

**Depends on:** Phase 0 + gate.

---

## Phase 2 — Label side-map

**Goal:** Stop fighting immutable `/nix/store`; make generation switch cheap enough to live with.

- [ ] ADR: overlay/metacopy vs virtual metadata vs hybrid (benchmark-driven)
- [ ] Label DB outside the store (e.g. `/var/lib/nix-sel`)
- [ ] Label **closures**, not the whole disk
- [ ] On switch: label only `new closure − old closure`
- [ ] GC labels for dead store paths
- [ ] Rollback story for label DB vs NixOS generation
- [ ] Benchmarks: boot, switch, store-heavy build vs plain NixOS
- [ ] Side-map integrity check (hash-on-write, per ADR-0001)

**Exit criteria:** Documented mechanism + numbers; switch does not require full-store relabel.

**Depends on:** Phase 1.

---

## Phase 3 — Service confinement

**Goal:** Real MAC value on a **small** allow-list of services.

- [ ] NixOS options → systemd `SELinuxContext=` / domain settings
- [ ] Confine a tiny set first (candidates: `sshd`, `nginx`)
- [ ] Permissive validation, then **enforcing for those domains only**
- [ ] AVC denial summary usable by humans (and later by other tools)
- [ ] Mutable path labeling for `/var`, sockets, etc. those services need
- [ ] AVC log redaction before any cross-user exposure (per ADR-0002)
- [ ] Per-service MCS categories (Android-derived)

**Exit criteria:** At least two services meaningfully confined in enforcing without bricking the demo VM.

**Depends on:** Phase 2 (or a documented interim using domains-mostly if side-map slips).

---

## Phase 4 — Policy productization

**Goal:** Profiles others can enable without reading kernel lore.

- [ ] `nixos-minimal` profile
- [ ] Optional Fedora/refpolicy base + NixOS overlay
- [ ] Document "add a service binding"
- [ ] Fail closed: bad policy fails evaluate/build
- [ ] Nix-specific domains: nix-daemon, activation, `/nix`, profiles
- [ ] Policy input set pinned and hash-locked (per ADR-0003)
- [ ] Neverallow rules as Nix eval-time checks

**Exit criteria:** A stranger can set a profile option and get a documented, limited enforcing surface.

**Depends on:** Phase 3.

---

## Phase 5 — Nix daemon integration (optional)

**Goal:** Label map tracks store mutations without only papering over in activation.

- [ ] Prototype activation hooks vs in-daemon updates
- [ ] Optional `libselinux` path in nix-daemon (out-of-tree first)
- [ ] Upstream notes / RFC draft if the approach holds

**Exit criteria:** Written decision: ship with activation-only, or pursue daemon patches.

**Depends on:** Phase 2–3 experience.

---

## Phase 6 — Ecosystem

**Goal:** Fit the wider NixOS security story without forcing SELinux on everyone.

- [ ] Optional status JSON for downstream consumers
- [ ] Keep **disabled by default** in general-audience products
- [ ] AppArmor remains the practical default MAC elsewhere until Phase 3+ is solid
- [ ] Refresh `docs/RELATED.md` against SENix and peers

**Exit criteria:** Clear consumer API + "when to enable" docs; no silent enforcing defaults.

**Depends on:** Phase 3+.

---

## Explicit non-goals (until late phases)

- Full Fedora desktop targeted parity
- Replacing AppArmor as the default recommendation for all NixOS users
- Enforcing-everything as the first user-facing switch
- Requiring durable in-store xattrs as the primary label model

---

## Suggested session order

When picking this up in a dedicated Grok session:

1. Re-read `docs/PROBLEM.md` + `docs/DESIGN.md` + `docs/THREAT_MODEL.md` + `docs/STYLE.md` + this file
2. Skim `docs/RELATED.md` for fresher upstream/out-of-tree state
3. Accept the three Phase 0→1 gate ADRs (flip status to accepted)
4. Start **Phase 1** only; resist jumping to desktop enforcing policy
5. Record ADRs in `docs/adr/` when implementation diverges from `docs/DESIGN.md`
6. Apply `docs/STYLE.md` to every new doc and every line of code from day one

---

## Tracking

| Phase | Theme | State |
|-------|--------|-------|
| 0 | Paper | **Current** |
| 1 | Skeleton + permissive VM | Not started |
| 2 | Label side-map | Not started |
| 3 | Service domains | Not started |
| 4 | Policy profiles | Not started |
| 5 | Daemon hooks | Not started |
| 6 | Ecosystem | Not started |
