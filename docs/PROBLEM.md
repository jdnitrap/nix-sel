# Problem: SELinux on NixOS

## Summary

Enabling SELinux in the kernel is easy. Making it **correct, fast, and
declarative** on NixOS is hard because NixOS does not look like Fedora or RHEL
at the filesystem layer.

## Issue 1 — The Nix store (primary)

SELinux traditionally labels files with extended attributes and treats those
labels as authoritative.

On NixOS, most executables, libraries, and unit files live under `/nix/store`:

- Content-addressed and treated as **immutable**
- Shared across system generations
- Historically **hostile to durable SELinux xattrs** (Nix does not preserve
  labels the way a normal distro package manager does)

So “`restorecon -R /nix/store` like `/usr`” is the wrong mental model.

### Consequences

- Labels written into the store may not persist or may fight the daemon
- Bind mounts and activation scripts complicate where the labeled inode is
- Any design that requires mutating store metadata on every build will hurt

## Issue 2 — Relabel cost on switch / boot

Experimental integrations that fully relabel on boot or switch show large
overheads (reports of multi-fold slowdowns on boot and store-heavy workloads).

NixOS switches generations often. A design that relabels the world each time
will never feel native.

## Issue 3 — systemd units live in the store

Unit files and many service binaries are store paths. Classic “label the unit
file, domain transition from the binary label” is awkward when those paths are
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

## Issue 6 — Product expectations

Users expect either:

- “It just works enforcing,” or
- A clear experimental switch with audit/permissive first

Shipping enforcing-all as the first knob will brick exploratory machines and
poison adoption.

## What is *not* the main issue

- Missing `libselinux` packages in nixpkgs (packaging has improved)
- Lack of people interested (multiple experimental repos exist)
- Secure Boot (important, but a separate track)

## Bottom line

Until **labels beside the store**, **incremental per-generation updates**, and
**service domain wiring** are solved, SELinux on NixOS stays experimental —
regardless of how polished `sestatus` looks after a kernel boot param.
