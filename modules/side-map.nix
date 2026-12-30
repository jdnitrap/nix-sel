{ config, lib, pkgs, ... }:

let
  cfg = config.nixSel.sideMap;
  sideMapTools = pkgs.callPackage ../pkgs/side-map-tools.nix { };
in

{
  options.nixSel.sideMap = with lib; {
    enable = mkOption {
      type = types.bool;
      default = false;
      description = mdDoc ''
        Enable nix-sel side-map labeling (Slice 2).
        When enabled, SELinux labels are persisted outside /nix/store
        in a side-map database. Requires nixSel.enable = true.
      '';
    };

    stateDir = mkOption {
      type = types.path;
      default = "/var/lib/nix-sel";
      description = mdDoc ''
        Directory for side-map database and label persistence.
        Must be writable; contents are GC'd when store paths are deleted.
      '';
    };

    database = mkOption {
      type = types.enum [ "sqlite" "json" ];
      default = "json";
      description = mdDoc ''
        Backend for side-map label storage (JSON only in Slice 2).
        - json: human-readable, easier debugging (currently implemented)
        - sqlite: structured queries, compact, transactional (future, not yet implemented)
      '';
    };
  };

  config = lib.mkIf (config.nixSel.enable && cfg.enable) {
    # Install label-map tool
    environment.systemPackages = [ sideMapTools ];

    # Minimal activation script: just ensure state dir and trigger service if systemd is running
    system.activationScripts.nix-sel-side-map = lib.stringAfter [ "etc" ] ''
      set -e
      STATE_DIR="${cfg.stateDir}"
      mkdir -p "$STATE_DIR"
      chmod 700 "$STATE_DIR"

      # If systemd is running (after boot / during nixos-rebuild switch), restart the labeling service
      if [ -d /run/systemd/system ]; then
        ${pkgs.systemd}/bin/systemctl restart nix-sel-side-map.service
      fi
    '';

    # Systemd oneshot service: performs labeling after nix database is ready
    systemd.services.nix-sel-side-map = {
      description = "nix-sel side-map label DB update";
      wantedBy = [ "multi-user.target" ];
      after = [ "local-fs.target" ];
      path = [ pkgs.nix pkgs.coreutils pkgs.gnused pkgs.findutils sideMapTools ];
      serviceConfig = {
        Type = "oneshot";
        RemainAfterExit = true;
      };
      script = ''
        set -e

        STATE_DIR="${cfg.stateDir}"
        KEEP_LIST="$STATE_DIR/current-paths.txt"
        OLD_KEEP_LIST="$STATE_DIR/previous-paths.txt"
        GENERATION_MARKER="$STATE_DIR/generation"

        # Ensure state directory exists
        mkdir -p "$STATE_DIR"
        chmod 700 "$STATE_DIR"

        # Get current system from /run/current-system (ready after boot)
        CURRENT_GEN=$(readlink -f /run/current-system)
        if [[ -z "$CURRENT_GEN" || ! -e "$CURRENT_GEN" ]]; then
          echo "FATAL: /run/current-system unset or inaccessible" >&2
          exit 1
        fi

        # Build keep-list from new system closure
        echo "Recording store paths from $CURRENT_GEN..." >&2
        ${pkgs.nix}/bin/nix-store -qR "$CURRENT_GEN" | sort > "$KEEP_LIST.tmp"

        # Fail if keep-list is empty
        if [[ ! -s "$KEEP_LIST.tmp" ]]; then
          echo "FATAL: nix-store -qR produced empty closure" >&2
          rm -f "$KEEP_LIST.tmp"
          exit 1
        fi
        mv "$KEEP_LIST.tmp" "$KEEP_LIST"

        # Determine new paths: those not in previous closure (or all paths on first boot)
        if [[ -f "$OLD_KEEP_LIST" ]]; then
          echo "Computing delta for new paths..." >&2
          # New paths: those in current closure but not in previous
          comm -23 <(sort "$KEEP_LIST") <(sort "$OLD_KEEP_LIST") > "$STATE_DIR/new-paths.tmp"
        else
          echo "First activation: treating all paths as new..." >&2
          # First boot: all current paths are new
          cp "$KEEP_LIST" "$STATE_DIR/new-paths.tmp"
        fi

        # Add default labels for new paths
        if [[ -s "$STATE_DIR/new-paths.tmp" ]]; then
          while read path; do
            # Default to unlabeled type (permissive, Slice 2 no enforcement)
            nix-sel-label-map add "$path" "system_u:object_r:nix_sel_unlabeled_t:s0"
          done < "$STATE_DIR/new-paths.tmp"
          rm -f "$STATE_DIR/new-paths.tmp"
        fi

        # GC: remove labels for paths not in new closure (keep-list = full new closure)
        nix-sel-label-map gc --keep-list "$KEEP_LIST"

        # Write generation marker for rollback coordination
        echo "$CURRENT_GEN" > "$GENERATION_MARKER"

        # Verify side-map integrity per ADR-0001
        if ! nix-sel-label-map verify; then
          echo "FATAL: side-map hash verification failed (ADR-0001)" >&2
          exit 1
        fi

        # Save old keep-list for next switch
        cp "$KEEP_LIST" "$OLD_KEEP_LIST"

        echo "Side-map activation complete" >&2
      '';
    };
  };
}
