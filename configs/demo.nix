{ ... }:

{
  nixSel = {
    enable = true;
    mode = "permissive";
    sideMap.enable = true;
  };

  boot.loader.grub.enable = false;
  boot.loader.systemd-boot.enable = true;
  boot.loader.efi.canTouchEfiVariables = false;

  networking.hostName = "nix-sel-demo";
  networking.firewall.enable = false;

  services.openssh.enable = true;
  services.openssh.settings.PermitRootLogin = "yes";
  services.openssh.settings.PasswordAuthentication = true;

  services.nginx.enable = true;
  services.nginx.virtualHosts."localhost" = {
    root = "/var/www/localhost";
  };

  systemd.tmpfiles.rules = [
    "d /var/www/localhost 0755 root root"
    "f /var/www/localhost/index.html 0644 root root - <!DOCTYPE html>\n<html>\n<head><title>nix-sel nginx</title></head>\n<body><h1>nginx running under nix_sel_nginx_t</h1></body>\n</html>"
  ];

  users.users.root.password = "nix-sel";
  users.users.root.openssh.authorizedKeys.keys = [
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAILwAQFLSLVJAYaq2wunLX8WzELdQUucxpPREZnAXqnHm nix-sel-demo"
  ];

  system.stateVersion = "26.11";
}
