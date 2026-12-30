{ config, lib, pkgs, ... }:

let
  cfg = config.nixSel;
  secilc = pkgs.callPackage ../pkgs/secilc.nix { };
  nix-sel-policy = pkgs.callPackage ../pkgs/selinux-policy.nix { inherit secilc; };
  nix-sel-status = pkgs.writeShellScriptBin "nix-sel-status" (builtins.readFile ../pkgs/nix-sel-status.sh);
  selinuxEnabled = cfg.enable && cfg.mode != "disabled";
in

{
  imports = [ ./side-map.nix ];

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

  config = lib.mkIf cfg.enable (lib.mkMerge [
    {
      environment.systemPackages = [ nix-sel-status ];
    }

    (lib.mkIf selinuxEnabled {
      # Stock NixOS kernels ship without CONFIG_SECURITY_SELINUX.
      # Without this, lsm=selinux is ignored and /sys/fs/selinux never appears.
      boot.kernelPatches = [
        {
          name = "nix-sel-selinux";
          patch = null;
          structuredExtraConfig = with lib.kernel; {
            SECURITY_SELINUX = yes;
            SECURITY_SELINUX_BOOTPARAM = yes;
            SECURITY_SELINUX_DEVELOP = yes;
            SECURITY_SELINUX_AVC_STATS = yes;
          };
        }
      ];

      boot.kernelParams = [
        "selinux=1"
        # Start permissive unless enforcing is requested; DEVELOP + this keeps Slice 0 safe.
      ] ++ lib.optionals (cfg.mode == "permissive") [ "enforcing=0" ]
        ++ lib.optionals (cfg.mode == "enforcing") [ "enforcing=1" ];

      # Prefer security.lsm (not deprecated security=).
      security.lsm = [ "selinux" ];

      # systemd must be built with SELinux to load policy early.
      systemd.package = pkgs.systemd.override { withSelinux = true; };

      # Policy store + config must exist in the system closure at first boot
      # (activationScripts alone are too late / easy to race).
      environment.etc."selinux/config".text = ''
        SELINUX=${cfg.mode}
        SELINUXTYPE=nix-sel
      '';

      environment.etc."selinux/nix-sel".source =
        "${nix-sel-policy}/etc/selinux/nix-sel";

      environment.systemPackages = with pkgs; [
        libselinux
        policycoreutils
      ];

      systemd.services.sshd.serviceConfig = {
        SELinuxContext = "system_u:system_r:nix_sel_sshd_t:s0";
      };
      systemd.services.sshd.preStart = lib.mkAfter ''
        mkdir -p /run/sshd
        chcon -R system_u:object_r:nix_sel_sshd_runtime_t:s0 /run/sshd 2>/dev/null || true
      '';

      systemd.services.nginx.serviceConfig = {
        SELinuxContext = "system_u:system_r:nix_sel_nginx_t:s0";
      };
      systemd.services.nginx.preStart = lib.mkAfter ''
        mkdir -p /run/nginx /var/log/nginx
        chcon -R system_u:object_r:nix_sel_nginx_runtime_t:s0 /run/nginx 2>/dev/null || true
        chcon -R system_u:object_r:nix_sel_nginx_var_t:s0 /var/log/nginx 2>/dev/null || true
      '';

      systemd.services.nix-sel-restorecon = {
        description = "Apply SELinux file contexts to mutable paths";
        after = [ "local-fs.target" ];
        wantedBy = [ "multi-user.target" ];
        before = [ "sshd.service" "nginx.service" ];
        serviceConfig = {
          Type = "oneshot";
          RemainAfterExit = true;
          SELinuxContext = "system_u:system_r:nix_sel_unlabeled_t:s0";
        };
        script = ''
          mkdir -p /run/nginx /run/sshd /var/log/nginx
          ${pkgs.policycoreutils}/bin/restorecon -R /run/nginx /run/sshd /var/log/nginx 2>/dev/null || true
        '';
      };
    })
  ]);
}
