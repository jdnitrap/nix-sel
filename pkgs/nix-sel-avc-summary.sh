#!/bin/bash
# nix-sel-avc-summary: parse and summarize AVC denials with redaction

REDACT=1
INPUT_FILE=""

show_help() {
    cat << 'EOF'
Usage: nix-sel-avc-summary [OPTIONS] [FILE]

Summarize AVC denial lines with counting and optional redaction.
Reads from FILE or stdin.

Options:
  --raw      Show unredacted output (store hashes and comm fields visible)
  --help     Show this help message

Redaction (default):
  - Replaces /nix/store/<32-hex>-* with /nix/store/<HASH>-*
  - Replaces comm="..." with comm="<REDACTED>"
  - Replaces name="..." with name="<REDACTED>"
  - Replaces path="..." with path="<REDACTED>"

Examples:
  journalctl -k -b | grep avc | nix-sel-avc-summary
  nix-sel-avc-summary /var/log/audit/audit.log
  nix-sel-avc-summary --raw /var/log/audit/audit.log
EOF
}

redact_line() {
    local line="$1"

    if [[ $REDACT -eq 0 ]]; then
        echo "$line"
        return
    fi

    # Redact /nix/store/<32-hex>-* → /nix/store/<HASH>-*
    line=$(echo "$line" | sed 's|/nix/store/[a-f0-9]\{32\}-|/nix/store/<HASH>-|g')

    # Redact comm="..." → comm="<REDACTED>"
    line=$(echo "$line" | sed 's/comm="[^"]*"/comm="<REDACTED>"/g')

    # Redact name="..." → name="<REDACTED>"
    line=$(echo "$line" | sed 's/name="[^"]*"/name="<REDACTED>"/g')

    # Redact path="..." → path="<REDACTED>"
    line=$(echo "$line" | sed 's/path="[^"]*"/path="<REDACTED>"/g')

    echo "$line"
}

# Parse command line arguments
while [[ $# -gt 0 ]]; do
    case "$1" in
        --raw)
            REDACT=0
            shift
            ;;
        --help)
            show_help
            exit 0
            ;;
        -*)
            echo "Error: unknown option $1" >&2
            show_help >&2
            exit 1
            ;;
        *)
            INPUT_FILE="$1"
            shift
            ;;
    esac
done

# Determine input source
input_source="/dev/stdin"
if [[ -n "$INPUT_FILE" ]]; then
    if [[ ! -f "$INPUT_FILE" ]]; then
        echo "Error: file not found: $INPUT_FILE" >&2
        exit 1
    fi
    input_source="$INPUT_FILE"
fi

# Use awk to process and summarize after redaction
awk -v redact="$REDACT" '
function redact_string(s) {
    if (redact == 0) return s

    # Redact /nix/store/<32-hex>-* → /nix/store/<HASH>-*
    gsub(/\/nix\/store\/[a-f0-9]{32}-/, "/nix/store/<HASH>-", s)

    # Redact comm="..." → comm="<REDACTED>"
    gsub(/comm="[^"]*"/, "comm=\"<REDACTED>\"", s)

    # Redact name="..." → name="<REDACTED>"
    gsub(/name="[^"]*"/, "name=\"<REDACTED>\"", s)

    # Redact path="..." → path="<REDACTED>"
    gsub(/path="[^"]*"/, "path=\"<REDACTED>\"", s)

    return s
}

function extract_field(line, field) {
    # Extract field value using string search
    idx = index(line, field "=")
    if (idx == 0) return "unknown"

    start = idx + length(field) + 1
    rest = substr(line, start)

    # Handle quoted values
    if (substr(rest, 1, 1) == "\"") {
        close_idx = index(substr(rest, 2), "\"")
        if (close_idx > 0) {
            return substr(rest, 2, close_idx - 1)
        }
    }

    # Handle unquoted values (space-delimited)
    space_idx = index(rest, " ")
    if (space_idx > 0) {
        return substr(rest, 1, space_idx - 1)
    }
    return rest
}

function extract_denied(line) {
    # Extract denied permissions from "denied  { perms }"
    idx = index(line, "denied")
    if (idx == 0) return "unknown"

    rest = substr(line, idx + 6)
    brace_start = index(rest, "{")
    brace_end = index(rest, "}")

    if (brace_start > 0 && brace_end > brace_start) {
        result = substr(rest, brace_start + 1, brace_end - brace_start - 1)
        # Trim whitespace
        gsub(/^[ \t]+|[ \t]+$/, "", result)
        return result
    }
    return "unknown"
}

BEGIN {
    count = 0
}

/avc:/ {
    # Redact the line first
    redacted = redact_string($0)

    # Extract fields from redacted line
    scontext = extract_field(redacted, "scontext")
    tcontext = extract_field(redacted, "tcontext")
    tclass = extract_field(redacted, "tclass")
    denied = extract_denied(redacted)

    # Extract identity fields (may be redacted)
    path = extract_field(redacted, "path")
    name = extract_field(redacted, "name")
    comm = extract_field(redacted, "comm")

    # Create a summary key that includes redacted path/name/comm for identity
    # Prefer path, then name, then comm for object identity
    if (path != "unknown") {
        object_id = " path=" path
    } else if (name != "unknown") {
        object_id = " name=" name
    } else if (comm != "unknown") {
        object_id = " comm=" comm
    } else {
        object_id = ""
    }

    key = scontext " → " tcontext " : " tclass " { " denied " }" object_id

    # Track order of first appearance
    if (!(key in counts)) {
        order[count++] = key
        counts[key] = 0
    }
    counts[key]++
}

END {
    if (count == 0) {
        print "No AVC denials found."
        exit 0
    }

    print "AVC Denial Summary:"
    print "=================="
    for (i = 0; i < count; i++) {
        key = order[i]
        printf "%d × %s\n", counts[key], key
    }
    print ""
    print "Total unique denial patterns: " count
}
' "$input_source"
