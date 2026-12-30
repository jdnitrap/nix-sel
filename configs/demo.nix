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

  users.users.root.password = "nix-sel";
  users.users.root.openssh.authorizedKeys.keys = [
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAILwAQFLSLVJAYaq2wunLX8WzELdQUucxpPREZnAXqnHm nix-sel-demo"
  ];

  system.stateVersion = "26.11";
}
