# 1Password shell plugins: CLIs such as gh get their tokens from 1Password
# (docs/04-your-projects/03-accounts/).

# op plugin <gh|vercel>   check the CLI and its 1Password setup files.
# Run op plugin init <cli> yourself if prompted. Neither check nor apply
# loads the shell script, signs in or changes your credentials.
# Apply removes the matching legacy link once plugin setup files are present.
op_plugin() {
  case "$# ${1:-}" in
    '1 gh'|'1 vercel') op_plugin_setup "$1" ;;
    *) fail "op plugin: expected gh or vercel" ;;
  esac
}
