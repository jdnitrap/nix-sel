{ pkgs }:

pkgs.writeShellApplication {
  name = "nix-sel-label-map";
  runtimeInputs = [ pkgs.jq pkgs.gawk pkgs.coreutils ];
  checkPhase = "";
  text = ''
    set -e
    STATE_DIR="''${NIX_SEL_STATE_DIR:-/var/lib/nix-sel}"
    LABELS="$STATE_DIR/labels.json"
    HASH_FILE="$STATE_DIR/labels.json.sha256"

    mkdir -p "$STATE_DIR"

    compute_hash() {
      if [[ -f "$LABELS" ]]; then
        sha256sum "$LABELS" | awk '{print $1}'
      else
        echo ""
      fi
    }

    verify_hash() {
      if [[ ! -f "$LABELS" ]] || [[ ! -f "$HASH_FILE" ]]; then
        return 0
      fi
      local current=$(compute_hash)
      local stored=$(cat "$HASH_FILE")
      [[ "$current" == "$stored" ]] || return 1
    }

    update_hash() {
      compute_hash > "$HASH_FILE"
    }

    case "''${1:-}" in
      add)
        path="$2" context="$3"
        [[ -z "$path" || -z "$context" ]] && { echo "add <path> <context>"; exit 1; }

        if [[ ! -f "$LABELS" ]]; then
          echo "{}" > "$LABELS"
        fi

        jq --arg p "$path" --arg c "$context" '.[$p] = {context: $c}' "$LABELS" > "$LABELS.tmp" && mv "$LABELS.tmp" "$LABELS"
        update_hash
        ;;

      get)
        path="$2"
        [[ -z "$path" ]] && { echo "get <path>"; exit 1; }
        if [[ -f "$LABELS" ]]; then
          jq -r --arg p "$path" '.[$p] // "NOT_FOUND"' "$LABELS"
        fi
        ;;

      verify)
        verify_hash && echo "OK" || { echo "HASH_MISMATCH"; exit 1; }
        ;;

      gc)
        keep_file="$3"
        [[ -z "$keep_file" ]] && { echo "gc --keep-list <file>"; exit 1; }

        if [[ -f "$LABELS" ]]; then
          # Convert line-delimited paths to JSON array for jq
          keep_array=$(jq -R -s 'split("\n") | map(select(length > 0))' "$keep_file")
          jq --argjson keep "$keep_array" 'with_entries(select(.key as $k | $keep | index($k)))' "$LABELS" > "$LABELS.tmp" && mv "$LABELS.tmp" "$LABELS"
          update_hash
        fi
        ;;

      *)
        echo "Usage: nix-sel-label-map {add|get|verify|gc}"
        exit 1
        ;;
    esac
  '';
}
