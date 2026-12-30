# nix-sel roadmap

North-star plan for Nix-native SELinux on NixOS.

Detailed design lives in `docs/DESIGN.md`; problems in `docs/PROBLEM.md`;
threat model in `docs/THREAT_MODEL.md`; decisions in `docs/adr/`;
writing and code rules in `docs/STYLE.md`.

**Phase 0 paper is done. Phase 1 implementation is in progress** (Slices 0–1
landed; LSM/kernel activation tracked in issue #4 and ADR-0004).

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
Phase 0 (done)    paper + gate ADRs
Phase 1 (active)  skeleton + permissive VM + real LSM
Phase 2           label side-map + incremental switch
Phase 3           service domains (narrow enforcing)
Phase 4           policy profiles
Phase 5           optional nix-daemon hooks
Phase 6           ecosystem (consumer API, docs polish)
```

---

## Phase 0 — Paper (done)

**Goal:** Capture the bet so a future session does not re-derive it from scratch.

| Deliverable | Status |
|-------------|--------|
| Problem statement (`docs/PROBLEM.md`) | Done |
| Architecture (`docs/DESIGN.md`) | Done |
| Related work (`docs/RELATED.md`) | Done |
| Threat model (`docs/THREAT_MODEL.md`) | Done |
| Style guide (`docs/STYLE.md`) | Done |
| ADR template (`docs/adr/0000-template.md`) | Done |
| ADR-0001 side-map integrity | Accepted |
| ADR-0002 AVC redaction | Accepted |
| ADR-0003 policy input pinning | Accepted |
| This roadmap | Done |

**Exit criteria:** Someone can open the repo cold and know what to build first.

---

## Gate between Phase 0 and Phase 1

Before Phase 1 code, **ADRs 0001–0003** had to be accepted and the unlabeled
domain note had to exist in `docs/DESIGN.md`. That gate was cleared
2026-12-29; Phase 1 code followed.

Gate items (accepted 2026-12-29):

- [x] ADR-0001 side-map integrity — status: accepted
- [x] ADR-0002 AVC redaction — status: accepted
- [x] ADR-0003 policy input pinning — status: accepted
- [x] `nix_sel_unlabeled_t` catch-all domain semantics documented in DESIGN.md

## Phase 1 — Skeleton (active)

**Goal:** A flake that boots SELinux in **permissive** mode in a VM with a
minimal declarative policy derivation and a **real** LSM (`/sys/fs/selinux`).

- [x] `flake.nix` exporting `nixosModules` + packages/checks
- [x] Minimal **policy-as-derivation** (CIL → binary via in-repo `secilc`)
- [x] Invalid policy fails closed (`checks.invalid-policy`)
- [x] `nixosConfigurations.demo` + `system.build.vm` path
- [x] Status helper (`nix-sel-status`)
- [x] README: how to try the VM; experimental banner
- [x] ADR-0004: SELinux-enabled kernel + systemd `withSelinux`
- [x] Wire/prove LSM in guest: `/sys/fs/selinux/enforce` is `0` (issue #4)
- [x] Demo runbook validated end-to-end (headless + hostfwd)

**Policy format for slices 0–1:** hand-written CIL under `policy/`, compiled
with in-repo `pkgs/secilc.nix` (SELinux userspace 3.11). Not m4 refpolicy
sources, not raw TE. nixpkgs on this pin has no top-level `secilc` attribute.

**Exit criteria:** Demo VM boots with selinuxfs present and permissive
(`enforce=0` or equivalent); policy is a build product; no claim of
production readiness.

**Depends on:** Phase 0 + gate.

---

## Phase 2 — Label side-map

**Goal:** Stop fighting immutable `/nix/store`; make generation switch cheap enough to live with.

- [x] ADR: overlay/metacopy vs virtual metadata vs hybrid (ADR-0005 Proposed — hybrid write-time staging; benchmarks deferred)
- [x] Label DB outside the store (e.g. `/var/lib/nix-sel`) — JSON map + sha256 (Slice 2 foundation)
- [x] Label **closures**, not the whole disk
- [x] On switch: label only `new closure − old closure`
- [x] GC labels for dead store paths
- [x] Rollback story for label DB vs NixOS generation (converge via delta+GC; ADR-0005)
- [ ] Benchmarks: boot, switch, store-heavy build vs plain NixOS
- [x] Side-map integrity check (hash-on-write, per ADR-0001)
- [ ] Read-time label serving (overlay/FUSE) — Slice 4 / deferred by ADR-0005

**Exit criteria:** Documented mechanism + numbers; switch does not require full-store relabel.
**Slice 2 foundation (issue #5):** write-path side-map landed; serving + benchmarks still open.

**Depends on:** Phase 1.

---

## Phase 3 — Service confinement

**Goal:** Real MAC value on a **small** allow-list of services.

- [x] NixOS options → systemd `SELinuxContext=` / domain settings (`sshd`)
- [x] Confine `sshd` in guest (permissive) — issue #7 / `4c8b653` (policy load + typebounds)
- [x] Confine `nginx` as second service (permissive) — issue #8 (dual domain + non-regression proof)
- [x] Global `enforcing=1` with labeled sshd/nginx (issue #9 interim; domains still typepermissive)
- [x] Hard sshd domain enforcing (issue #10; AVC-driven single signull allow; SSH verified)
- [x] nginx labeled under enforce=1 with `typepermissive` interim (issue #11; curl OK in `nix_sel_nginx_t`)
- [x] Hard nginx domain enforcing (issue #12; drop `typepermissive`; curl HTTP 200 in `nix_sel_nginx_t`; sshd non-regression)
- [x] AVC denial summary usable by humans (and later by other tools) (issue #13)
- [ ] Mutable path labeling for `/var`, sockets, etc. those services need
- [x] AVC log redaction before any cross-user exposure (per ADR-0002) (issue #13)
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

1. Re-read `docs/PROBLEM.md` + `docs/DESIGN.md` + `docs/THREAT_MODEL.md` + `docs/STYLE.md` + this file + `docs/IMPL_NOTES.md`
2. Skim open GitHub issues (Phase 3 enforcing / issue #9; Slice 4 later)
3. Prefer vertical slices with guest evidence; Grok reviews and commits
4. Record ADRs when implementation diverges from `docs/DESIGN.md`
5. Apply `docs/STYLE.md` to every new doc and every line of code

---

## Tracking

| Phase | Theme | State |
|-------|--------|-------|
| 0 | Paper | **Done** |
| 1 | Skeleton + permissive VM + real LSM | **Done** (exit evidence 2026-12-29) |
| 2 | Label side-map | **Foundation done** (benchmarks open) |
| 3 | Service domains | **In progress** (sshd + nginx live, permissive) |
| 4 | Policy profiles | Not started |
| 5 | Daemon hooks | Not started |
| 6 | Ecosystem | Not started |
