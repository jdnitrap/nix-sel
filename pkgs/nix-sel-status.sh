#!/bin/bash
# nix-sel-status: report SELinux mode and nix-sel policy path
# See also: nix-sel-avc-summary (pipe journalctl AVCs with: journalctl -k -b | grep avc | nix-sel-avc-summary)

set -e

echo "nix-sel status:"

# Kernel truth first (selinuxfs)
if [[ -e /sys/fs/selinux/enforce ]]; then
    enf=$(cat /sys/fs/selinux/enforce 2>/dev/null || echo "?")
    case "$enf" in
        0) echo "  Kernel enforce: 0 (permissive)" ;;
        1) echo "  Kernel enforce: 1 (enforcing)" ;;
        *) echo "  Kernel enforce: $enf" ;;
    esac
else
    echo "  Kernel enforce: selinuxfs missing (LSM not active)"
fi

# Userspace getenforce if available
if command -v getenforce &>/dev/null; then
    mode=$(getenforce 2>/dev/null || echo "unavailable")
    echo "  getenforce: $mode"
elif [[ -f /etc/selinux/config ]]; then
    mode=$(grep "^SELINUX=" /etc/selinux/config | cut -d= -f2)
    echo "  Mode (from config): $mode"
else
    echo "  Mode: unknown (not configured)"
fi

# Show policy type/path
if [[ -f /etc/selinux/config ]]; then
    policytype=$(grep "^SELINUXTYPE=" /etc/selinux/config | cut -d= -f2)
    policypath="/etc/selinux/$policytype"
    echo "  Policy type: $policytype"
    echo "  Policy store: $policypath"
    if [[ -d "$policypath" ]]; then
        echo "  Status: installed"
    else
        echo "  Status: not installed at $policypath"
    fi
else
    echo "  Policy type: unknown (no config)"
fi
