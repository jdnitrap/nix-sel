{
  description = "Nix-native SELinux for NixOS";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.11";
    flake-utils.url = "github:numtide/flake-utils";
  };

  outputs = { self, nixpkgs, flake-utils }:
    flake-utils.lib.eachDefaultSystem (system:
      let
        pkgs = nixpkgs.legacyPackages.${system};
      in
      {
        packages = {
          secilc = pkgs.callPackage ./pkgs/secilc.nix { };
          selinux-policy = pkgs.callPackage ./pkgs/selinux-policy.nix {
            secilc = pkgs.callPackage ./pkgs/secilc.nix { };
          };
          nix-sel-status = pkgs.writeShellScriptBin "nix-sel-status" (builtins.readFile ./pkgs/nix-sel-status.sh);
          nix-sel-label-map = pkgs.callPackage ./pkgs/side-map-tools.nix { };
        };

        checks = {
          invalid-policy = pkgs.callPackage ./pkgs/invalid-policy-check.nix {
            secilc = pkgs.callPackage ./pkgs/secilc.nix { };
          };
        };

        devShells.default = pkgs.mkShell {
          buildInputs = with pkgs; [
            nix
            git
          ];
        };
      }
    ) // {
      nixosModules = {
        nix-sel = import ./modules/nix-sel.nix;
      };

      nixosConfigurations.demo = nixpkgs.lib.nixosSystem {
        system = "x86_64-linux";
        modules = [
          self.nixosModules.nix-sel
          ./configs/demo.nix
        ];
      };
    };
}
