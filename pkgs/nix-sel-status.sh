#!/bin/bash
# nix-sel-status: report SELinux mode and nix-sel policy path

set -e

echo "nix-sel status:"

# Try to get SELinux mode from getenforce if available
if command -v getenforce &>/dev/null; then
    mode=$(getenforce 2>/dev/null || echo "unavailable (not root?)")
    echo "  Mode: $mode"
else
    # Fallback to config if getenforce unavailable
    if [[ -f /etc/selinux/config ]]; then
        mode=$(grep "^SELINUX=" /etc/selinux/config | cut -d= -f2)
        echo "  Mode (from config): $mode"
    else
        echo "  Mode: unknown (not configured)"
    fi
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
