{ stdenv, fetchurl, flex, bison, libsepol }:

stdenv.mkDerivation {
  pname = "secilc";
  version = "3.11";

  src = fetchurl {
    url = "https://github.com/SELinuxProject/selinux/releases/download/3.11/selinux-3.11.tar.gz";
    hash = "sha256-a21Hqw81/hwJvaDGKCHI2XoMvn9ulASzON973gGCxPQ=";
  };

  sourceRoot = "selinux-3.11/secilc";

  buildInputs = [ libsepol ];
  nativeBuildInputs = [ flex bison ];

  makeFlags = [ "PREFIX=$(out)" ];

  buildPhase = ''
    make secilc secil2conf secil2tree secilcheck
  '';

  installPhase = ''
    mkdir -p $out/bin
    install -m 755 secilc $out/bin/
  '';

  meta = {
    description = "SELinux CIL compiler (secilc) from SELinux userspace 3.11";
    license = "GPL2";
  };
}
