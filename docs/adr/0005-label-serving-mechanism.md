# ADR-0005: Label Serving Mechanism

## Status
Proposed

## Context

Slice 2 introduces a side-map database outside `/nix/store` to hold SELinux labels for store paths. The side-map must be:

1. **Readable at runtime** by the SELinux LSM without blocking on disk I/O per access
2. **Writable incrementally** on NixOS generation switch (delta closures only)
3. **Atomic and consistent** (ADR-0001 integrity constraints)
4. **Garbage collectable** when store paths are deleted

This ADR evaluates three approaches:

### Option A: Overlay (metacopy)
- Overlay filesystem layers the side-map DB as metadata on top of `/nix/store`
- **Pro:** Minimal userspace overhead; kernel handles caching
- **Con:** Overlay may not be stable for xattr redirection; kernel version sensitivity
- **Complexity:** Medium (kernel config, mount ordering)

### Option B: Virtual Metadata (read-time FUSE)
- FUSE daemon serves label queries on demand, caches in userspace
- **Pro:** Full control; portable; testable in userspace
- **Con:** FUSE round-trip per first access; tunable caching complexity
- **Complexity:** High (FUSE daemon, cache coherency, error handling)

### Option C: Hybrid (write-time staging)
- Slice 2 writes labels to DB; Slice 4+ chooses overlay or FUSE for read-time serving
- Slice 2 responsibility: persist labels consistently, support rollback
- Slice 4 responsibility: pick read-time mechanism
- **Pro:** Decouples concerns; simpler Slice 2 scope
- **Con:** Two integration points; defer optimization
- **Complexity:** Medium (simpler for Slice 2; deferred to Slice 4)

## Decision

**Hybrid approach (Option C)** for Slice 2.

Slice 2 builds the side-map database (`/var/lib/nix-sel/labels.sqlite` or JSON), persists labels per closure, and validates integrity per ADR-0001. Read-time serving (overlay, FUSE, or other) is Slice 4 scope.

## Consequences

- **Slice 2 scope:** Database design, delta computation, GC, rollback, write-time consistency
- **Slice 4 scope:** Choose overlay vs FUSE vs future; integrate read path
- **Benchmarking:** Slice 2 measures write-time delta labeling; Slice 4 measures read-time overhead
- **Testing:** Unit tests for database ops; integration tests for switch + rollback + GC

## Rollback Strategy

When NixOS rolls back to a previous generation (via `nixos-rebuild switch --rollback`):

1. The activation script runs again with the rolled-back closure
2. The side-map database is regenerated from the rolled-back store closure via delta computation
3. `nix-sel-label-map gc --keep-list` removes labels for paths no longer in that generation
4. The generation marker at `$STATE_DIR/generation` is updated to match the rolled-back closure
5. No separate undo log is required; the side-map converges to the rolled-back closure

**Key property:** The side-map always reflects the current NixOS generation (never stale), so rollback requires no special label handling — the GC logic handles alignment automatically.

## References

- ADR-0001: Side-map integrity constraints
- docs/DESIGN.md Slice 2–4
- roadmap.md Phase 2–3
