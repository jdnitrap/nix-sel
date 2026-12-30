{ stdenv, secilc }:

stdenv.mkDerivation {
  pname = "nix-sel-policy";
  version = "0.0.1";

  src = ../policy;

  nativeBuildInputs = [ secilc ];

  buildPhase = ''
    # Compile CIL policy with secilc
    # Unconditional compilation; non-zero exit fails the build.
    # Produces binary policy.31 (not text).
    ${secilc}/bin/secilc -o policy.31 slice-0.cil
  '';

  installPhase = ''
    mkdir -p $out/etc/selinux/nix-sel/policy
    install -m 644 policy.31 $out/etc/selinux/nix-sel/policy/
  '';

  meta = {
    description = "nix-sel minimal Slice 0 SELinux policy (compiled with secilc from SELinux userspace 3.11)";
    license = "MIT";
  };
}
