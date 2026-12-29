load ../helpers/setup

packages() {
  mock brew
  cat > "$REPO/config/packages.conf" <<'CONF'
brew formula gh
brew cask zed
containers runtime docker-desktop
brew tap dmno-dev/tap
brew formula dmno-dev/tap/varlock
CONF
}

@test "Homebrew installs only confirmed gaps and leaves matching packages alone" {
  packages
  echo zed > "$HOME/cask"
  dot_result 1 "~ containers runtime" "" check packages
  [[ "$output" == *"✓ brew cask zed"* ]]
  dot_result 0 "Open the container runtime" "install --quiet --formula gh
install --quiet --cask --adopt docker-desktop
tap dmno-dev/tap
install --quiet --formula dmno-dev/tap/varlock" apply packages
  dot_result 0 "✓ brew formula dmno-dev/tap/varlock" "" check packages
  dot_result 0 "✓ containers runtime" "" apply packages
  [[ "$output" != *"Open the container runtime"* ]]
  [[ "$(grep -c 'brew list --formula' "$HOME/calls")" == 4 ]]
}

@test "Homebrew failed formula reads protect formulas and allow independent casks" {
  packages
  touch "$HOME/fail-formula"
  echo dmno-dev/tap > "$HOME/tap"
  dot_result 1 "? brew formula" "" check packages
  [[ "$output" != *PRIVATE_FIXTURE* && "$output" != *"~ brew formula"* ]]
  dot_result 1 "? brew formula" "install --quiet --cask --adopt zed
install --quiet --cask --adopt docker-desktop" apply packages
  [[ "$output" != *PRIVATE_FIXTURE* ]]
  dot_result 1 "✓ brew cask zed" "" apply packages
}

@test "Homebrew failed cask reads protect apps and the container runtime" {
  packages
  touch "$HOME/fail-cask"
  echo dmno-dev/tap > "$HOME/tap"
  echo varlock > "$HOME/formula"
  dot_result 1 "? brew cask" "" check packages
  dot_result 1 "? brew cask" "install --quiet --formula gh" apply packages
  [[ "$output" != *"Open the container runtime"* ]]
}

@test "Homebrew refuses a dependent install when tap inspection or addition fails" {
  packages
  printf '%s\n' zed docker-desktop > "$HOME/cask"
  touch "$HOME/fail-tap"
  dot_result 1 "? brew tap" "" check packages
  dot_result 1 "? brew tap" "install --quiet --formula gh" apply packages
  [[ "$output" != *PRIVATE_FIXTURE* ]]
  rm "$HOME/fail-tap"
  touch "$HOME/refuse"
  dot_result 1 "brew tap dmno-dev/tap failed" "tap dmno-dev/tap" apply packages
  [[ "$output" != *PRIVATE_FIXTURE* ]]
}
