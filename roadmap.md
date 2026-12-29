# nix-sel roadmap

North-star plan for Nix-native SELinux on NixOS.

This repository is **docs-first**. Implementation starts in a later dedicated
session. Detailed design lives in `docs/DESIGN.md`; problems in `docs/PROBLEM.md`;
threat model in `docs/THREAT_MODEL.md`; decisions in `docs/adr/`.

**This file at the repo root is canonical.** `docs/ROADMAP.md` is retired.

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
| ADR template (`docs/adr/0000-template.md`) | Done |
| This roadmap | Done |

**Exit criteria:** Someone can open the repo cold and know what to build first.

---

## Gate between Phase 0 and Phase 1

Before any Phase 1 code:

- [ ] Record ADRs for the three provisional threat-model decisions (side-map
  integrity mechanism, AVC redaction, policy input pinning)
- [ ] Confirm `nix_sel_unlabeled_t` catch-all domain semantics with a one-page
  note in `docs/DESIGN.md`

## Phase 1 — Skeleton

**Goal:** A flake that boots SELinux in **permissive** mode in a VM with a
minimal declarative policy derivation.

- [ ] `flake.nix` exporting `nixosModules.nix-sel` (name TBD)
- [ ] Wire LSM / SELinux enable through current NixOS options
- [ ] Minimal **policy-as-derivation** (build fails on invalid policy)
- [ ] `nixosConfigurations.demo` + `build-vm` path
- [ ] Status helper (`sestatus` / mode reporting)
- [ ] README: how to try the VM; explicit "experimental / permissive only"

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
- [ ] Side-map integrity check (hash-on-write, provisionally decided)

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
- [ ] AVC log redaction before any cross-user exposure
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
- [ ] Policy input set pinned and hash-locked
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

1. Re-read `docs/PROBLEM.md` + `docs/DESIGN.md` + `docs/THREAT_MODEL.md` + this file
2. Skim `docs/RELATED.md` for fresher upstream/out-of-tree state
3. Clear the Phase 0→1 gate (three ADRs + unlabeled-domain note)
4. Start **Phase 1** only; resist jumping to desktop enforcing policy
5. Record ADRs in `docs/adr/` when implementation diverges from `docs/DESIGN.md`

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
