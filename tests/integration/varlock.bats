load ../helpers/setup

telemetry() {
  mock varlock
  ln -s /usr/bin/jq "$HOME/bin/jq"
  config="$HOME/.config/varlock/config.json"
  mkdir -p "$(dirname "$config")"
  echo "varlock telemetry $1" > "$REPO/config/varlock.conf"
}

@test "Varlock distinguishes absent, disabled and explicitly enabled telemetry" {
  telemetry disable
  dot_result 1 "~ varlock telemetry" "" check varlock
  [[ ! -e "$config" ]]
  dot_result 0 "→ varlock telemetry" "telemetry disable" apply varlock
  dot_result 0 "✓ varlock telemetry" "" check varlock
  dot_result 0 "✓ varlock telemetry" "" apply varlock
  echo 'varlock telemetry enable' > "$REPO/config/varlock.conf"
  dot_result 1 "~ varlock telemetry" "" check varlock
  dot_result 0 "→ varlock telemetry" "telemetry enable" apply varlock
  dot_result 0 "✓ varlock telemetry" "" check varlock
  dot_result 0 "✓ varlock telemetry" "" apply varlock
  echo '{"unrelated":true}' > "$config"
  dot_result 0 "✓ varlock telemetry" "" apply varlock
  [[ "$(cat "$config")" == '{"unrelated":true}' ]]
}

@test "Varlock refuses invalid or ambiguous input without revealing it" {
  telemetry disable
  for value in '' 'PRIVATE_FIXTURE' '[]' '{} {}' '{"telemetryDisabled":null}' '{"telemetryDisabled":"PRIVATE_FIXTURE"}'; do
    printf '%s' "$value" > "$config"
    dot_result 1 "? varlock telemetry" "" check varlock
    [[ "$output" != *PRIVATE_FIXTURE* ]]
    dot_result 1 "Skipped telemetry" "" apply varlock
    [[ "$output" != *PRIVATE_FIXTURE* && "$(cat "$config")" == "$value" ]]
  done
}

@test "Varlock protects a broken link and a failed read even when enable is requested" {
  telemetry enable
  ln -s "$HOME/missing" "$config"
  dot_result 1 "? varlock telemetry" "" check varlock
  dot_result 1 "? varlock telemetry" "" apply varlock
  [[ -L "$config" && ! -e "$HOME/missing" ]]
  rm "$config" "$HOME/bin/jq"
  echo '{"telemetryDisabled":true}' > "$config"
  cat > "$HOME/bin/jq" <<'JQ'
#!/bin/sh
echo PRIVATE_FIXTURE >&2
exit 2
JQ
  chmod +x "$HOME/bin/jq"
  dot_result 1 "? varlock telemetry" "" check varlock
  dot_result 1 "? varlock telemetry" "" apply varlock
  [[ "$output" != *PRIVATE_FIXTURE* ]]
}
