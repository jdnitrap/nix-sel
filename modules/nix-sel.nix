{ config, lib, pkgs, ... }:

let
  cfg = config.nixSel;
  secilc = pkgs.callPackage ../pkgs/secilc.nix { };
  nix-sel-policy = pkgs.callPackage ../pkgs/selinux-policy.nix { inherit secilc; };
  nix-sel-status = pkgs.writeShellScriptBin "nix-sel-status" (builtins.readFile ../pkgs/nix-sel-status.sh);
in

{
  options.nixSel = with lib; {
    enable = mkOption {
      type = types.bool;
      default = false;
      description = mdDoc ''
        Enable nix-sel SELinux support (experimental).
        Default disabled; set to true to load the nix-sel policy.
      '';
    };

    mode = mkOption {
      type = types.enum [ "disabled" "permissive" "enforcing" ];
      default = "disabled";
      description = mdDoc ''
        SELinux mode: disabled (no LSM), permissive (LSM active, denials logged), or enforcing (denials blocked).
        Slice 0 supports disabled and permissive. Enforcing requires Slice 3+.
      '';
    };
  };

  config = lib.mkIf cfg.enable {
    boot.kernelParams = lib.mkIf (cfg.mode != "disabled") [
      "selinux=1"
    ];

    security.lsm = lib.mkIf (cfg.mode != "disabled") [ "selinux" ];

    environment.etc."selinux/config" = lib.mkIf (cfg.mode != "disabled") {
      text = ''
        SELINUX=${cfg.mode}
        SELINUXTYPE=nix-sel
      '';
    };

    system.activationScripts = {
      selinux-policy-install = lib.mkIf (cfg.mode != "disabled") ''
        mkdir -p /etc/selinux/nix-sel
        cp -r ${nix-sel-policy}/etc/selinux/nix-sel/* /etc/selinux/nix-sel/
        chmod -R u+rX /etc/selinux/nix-sel
      '';
    };

    systemd.services.sshd.serviceConfig = lib.mkIf (cfg.mode != "disabled") {
      SELinuxContext = "system_u:system_r:nix_sel_sshd_t:s0";
    };

    environment.systemPackages = lib.mkIf cfg.enable
      ([ nix-sel-status ] ++ lib.optionals (cfg.mode != "disabled" && (pkgs ? selinux-userspace)) [ pkgs.selinux-userspace ]);
  };
}
