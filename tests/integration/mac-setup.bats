load ../helpers/setup

@test "Mac setup distinguishes missing plugins and SSH checks without exposing arguments" {
  rm "$HOME/guards/op" "$HOME/guards/ssh-add"
  cat > "$REPO/config/probes.conf" <<'CONF'
op plugin gh
op plugin vercel
git signing-key PRIVATE_FIXTURE
github ssh-key account PRIVATE_FIXTURE
CONF
  run isolated "$REPO/bin/dot" check probes
  [ "$status" -eq 1 ]
  [[ "$output" == *"! op plugin gh:"* && "$output" == *"! op plugin vercel:"* ]] || return 1
  [[ "$output" == *"? git signing-key"* && "$output" == *"? github ssh-key"* ]] || return 1
  [[ "$output" != *PRIVATE_FIXTURE* ]] || return 1
  printf '%s\n' "$output" > report
  run isolated awk -f "$BATS_TEST_DIRNAME/../mac-setup-report.awk" report
  [ "$status" -eq 0 ]
  [ "$output" = "Failed: op plugin gh
Failed: op plugin vercel
Unverified: git signing-key
Unverified: github ssh-key
Differences: 0. Failed or unverified checks: 4." ]
}

@test "Mac setup publishes only fixed names even for unknown errors and private details" {
  cat > report <<'REPORT'
  ✓ dot.toml backup
  ~ git name PRIVATE_FIXTURE
  ! mise isn't installed (brew formula mise)
  ! Varlock isn't installed (dot apply packages)
  ! Hammerspoon is not running. PRIVATE_FIXTURE
  ? system hostname
      PRIVATE_FIXTURE
  ! op plugin gh: cannot access /Users/PRIVATE_FIXTURE
  ! PRIVATE_FIXTURE: ::warning::PRIVATE_FIXTURE
  ? git PRIVATE_FIXTURE
REPORT
  run isolated awk -f "$BATS_TEST_DIRNAME/../mac-setup-report.awk" report
  [ "$status" -eq 0 ]
  [ "$output" = "Failed: mise tools
Failed: varlock telemetry
Failed: Hammerspoon running
Unverified: system hostname
Failed: op plugin gh
Failed: unidentified check
Unverified: unidentified check
Differences: 1. Failed or unverified checks: 7." ]
}
