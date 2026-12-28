# Let /bin/sh expand the unit scripts inside the isolated environment.
# shellcheck disable=SC2016
load ../helpers/setup

@test "table lookups preserve spaces and embedded equals signs" {
  run isolated /bin/sh -eu -c '
    . "$1/src/lib/conf.sh"
    DOT_CONF=$(conf_parse "$1/dot.toml")
    conf_get desktop.name
  ' sh "$REPO"
  [ "$status" -eq 0 ]
  [ "$output" = "Example = Desktop" ]
}

@test "a missing reference fails without returning a partial match" {
  run isolated /bin/sh -eu -c '
    DOT_ROOT=$1
    . "$1/src/lib/run.sh"
    resolve "\$desktop.vis"
  ' sh "$REPO"
  [ "$status" -eq 1 ]
  [[ "$output" == *"desktop.vis is not set in dot.toml"* ]]
}
