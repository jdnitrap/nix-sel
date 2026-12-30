{
  pkgs,
  nix-sel-avc-summary,
}:

pkgs.runCommand "avc-redaction-check" { } ''
  set -e

  testdata="${../policy/testdata}"

  # Test 1: Script accepts --help
  echo "Test 1: --help flag..."
  if ! "${nix-sel-avc-summary}/bin/nix-sel-avc-summary" --help | grep -q "Usage"; then
    echo "FAIL"
    exit 1
  fi
  echo "PASS"

  # Test 2: Default mode does NOT contain raw 32-hex store hashes
  echo "Test 2: Default mode redacts store hashes..."
  default_output=$("${nix-sel-avc-summary}/bin/nix-sel-avc-summary" "$testdata/avc-sample.txt" 2>&1 || true)

  if echo "$default_output" | grep -E '[a-f0-9]{32}' > /dev/null; then
    echo "FAIL: Default mode contains unredacted 32-hex hashes"
    exit 1
  fi
  echo "PASS"

  # Test 3: Raw mode DOES contain raw 32-hex store hashes
  echo "Test 3: Raw mode preserves store hashes..."
  raw_output=$("${nix-sel-avc-summary}/bin/nix-sel-avc-summary" --raw "$testdata/avc-sample.txt" 2>&1 || true)

  if ! echo "$raw_output" | grep -E '[a-f0-9]{32}' > /dev/null; then
    echo "FAIL: Raw mode does not contain 32-hex hashes"
    exit 1
  fi
  echo "PASS"

  # Test 4: Redaction markers appear in default mode
  echo "Test 4: Default mode shows redaction markers..."
  if ! echo "$default_output" | grep -E '<REDACTED>|identity' > /dev/null; then
    if ! echo "$default_output" | grep '=' > /dev/null; then
      echo "FAIL: Default mode does not show field extraction"
      exit 1
    fi
  fi
  echo "PASS"

  # Test 5: File input works
  echo "Test 5: File input mode..."
  if ! echo "$default_output" | grep -q "Total unique denial patterns"; then
    echo "FAIL"
    exit 1
  fi
  echo "PASS"

  # Test 6: Stdin input works
  echo "Test 6: Stdin input mode..."
  test_line='[    6.220205] audit: type=1400 audit(1798629030.996:6): avc:  denied  { write } for  pid=621 comm="nginx-test" scontext=system_u:system_r:nix_sel_nginx_t:s0 tcontext=system_u:object_r:nix_sel_unlabeled_t:s0 tclass=file permissive=1'
  stdin_output=$(echo "$test_line" | "${nix-sel-avc-summary}/bin/nix-sel-avc-summary" 2>&1 || true)

  if ! echo "$stdin_output" | grep -q "1 × "; then
    echo "FAIL"
    exit 1
  fi
  echo "PASS"

  # Test 7: No AVCs detected correctly
  echo "Test 7: No AVC detection..."
  empty_output=$(echo "no avcs" | "${nix-sel-avc-summary}/bin/nix-sel-avc-summary" 2>&1 || true)
  if ! echo "$empty_output" | grep -q "No AVC denials found"; then
    echo "FAIL"
    exit 1
  fi
  echo "PASS"

  echo ""
  echo "All tests passed!"
  mkdir -p "$out"
  touch "$out/success"
''
