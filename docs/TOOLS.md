# nix-sel Tools

## nix-sel-status
Report SELinux mode and nix-sel policy installation status.

```bash
nix-sel-status
```

## nix-sel-avc-summary
Summarize and analyze AVC denial audit logs with optional redaction of sensitive data (store hashes, process names).

**Default mode (redacted):**
```bash
journalctl -k -b | grep avc | nix-sel-avc-summary
```

**Raw mode (unredacted):**
```bash
journalctl -k -b | grep avc | nix-sel-avc-summary --raw
```

**From file:**
```bash
nix-sel-avc-summary /var/log/audit/audit.log
```

Redaction replaces `/nix/store/<32-hex>-*` with `/nix/store/<HASH>-*` and sensitive fields (`comm`, `name`, `path`) with `<REDACTED>` by default, suitable for sharing summary output with non-root users. Use `--raw` to see unredacted output (root-only context).
