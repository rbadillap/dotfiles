# The input can contain paths, values and arbitrary command output.
# Only print fixed labels. Never copy a field from the installer log.
function check_name() {
  if (/^  [!?] op plugin gh:/) return "op plugin gh"
  if (/^  [!?] op plugin vercel:/) return "op plugin vercel"
  if (/^  [!?] git signing-key(:|$)/) return "git signing-key"
  if (/^  [!?] github ssh-key(:|$)/) return "github ssh-key"
  if (/^  [!?] (mise tools$|mise isn't installed )/) return "mise tools"
  if (/^  [!?] (varlock telemetry$|Varlock isn't installed )/) return "varlock telemetry"
  if (/^  [!?] (Hammerspoon is not running\.|Cannot check Hammerspoon in this session$)/) return "Hammerspoon running"
  if (/^  [!?] system hostname$/) return "system hostname"
  if (/^  [!?] dot\.toml backup$/) return "dot.toml backup"
  return "unidentified check"
}

/^  ~ / { drift++ }
/^  [!?] / {
  errors++
  print ($1 == "!" ? "Failed: " : "Unverified: ") check_name()
}
END { printf "Differences: %d. Failed or unverified checks: %d.\n", drift, errors }
