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
    # Install binary policy
    mkdir -p $out/etc/selinux/nix-sel/policy
    install -m 644 policy.31 $out/etc/selinux/nix-sel/policy/

    # Install minimal context files required by SELinux userspace
    mkdir -p $out/etc/selinux/nix-sel/contexts/files
    mkdir -p $out/etc/selinux/nix-sel/contexts

    # File contexts with mutable path labeling
    cat > $out/etc/selinux/nix-sel/contexts/files/file_contexts <<'FILECONTEXTS'
    /run/nginx(/.*)?  system_u:object_r:nix_sel_nginx_runtime_t:s0
    /run/sshd(/.*)?  system_u:object_r:nix_sel_sshd_runtime_t:s0
    /var/log/nginx(/.*)?  system_u:object_r:nix_sel_nginx_var_t:s0
    /.*  system_u:object_r:nix_sel_unlabeled_t:s0
    FILECONTEXTS

    # Minimal default_contexts (defaults for file operations)
    cat > $out/etc/selinux/nix-sel/contexts/default_contexts <<'DEFCONTEXTS'
    system_u:system_r:nix_sel_sshd_t:s0
    system_u:system_r:nix_sel_unlabeled_t:s0
    DEFCONTEXTS

    # Minimal default_type (for unlabeled files)
    cat > $out/etc/selinux/nix-sel/contexts/default_type <<'DEFTYPE'
    nix_sel_unlabeled_t
    DEFTYPE

    # Set proper permissions
    chmod 644 $out/etc/selinux/nix-sel/contexts/files/file_contexts
    chmod 644 $out/etc/selinux/nix-sel/contexts/default_contexts
    chmod 644 $out/etc/selinux/nix-sel/contexts/default_type
  '';

  meta = {
    description = "nix-sel minimal Slice 0 SELinux policy (compiled with secilc from SELinux userspace 3.11)";
    license = "MIT";
  };
}
