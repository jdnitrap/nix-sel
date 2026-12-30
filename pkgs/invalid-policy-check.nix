{ stdenv, secilc }:

stdenv.mkDerivation {
  pname = "nix-sel-invalid-policy-check";
  version = "0.0.1";

  src = ../policy/testdata;

  nativeBuildInputs = [ secilc ];

  buildPhase = ''
    # Try to compile intentionally invalid CIL
    # This MUST fail for the check to pass
    if ${secilc}/bin/secilc -o policy.31 invalid.cil 2>&1; then
      echo "ERROR: Invalid policy should NOT compile"
      exit 1
    fi
    echo "PASS: Invalid policy correctly failed to compile"
  '';

  installPhase = ''
    mkdir -p $out
    touch $out/success
  '';

  meta = {
    description = "Check that invalid CIL fails to compile";
  };
}
