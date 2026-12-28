load ../helpers/setup

@test "a failed second preference read prevents a partial write or Dock restart" {
  mock defaults
  echo 0 > "$HOME/autohide"
  touch "$HOME/denied"
  for mode in check apply; do
    dot_result 1 "autohide-delay" "" "$mode" dock
    [[ "$output" != *"PRIVATE_FIXTURE"* && "$output" != *"Run 'dot apply'"* ]]
  done
  [ "$(cat "$HOME/autohide")" = 0 ]
}

@test "currentHost needs confirmed absence for both write and unset" {
  mock defaults plutil
  touch "$HOME/denied"
  for mode in check apply; do
    for state in on off; do
      dot_result 1 "Could not verify" "" "$mode" system font-smoothing "$state"
    done
  done
  rm "$HOME/denied"
  dot_result 0 "✓ system" "" check system font-smoothing on
  dot_result 1 "(unset)" "" check system font-smoothing off
  dot_result 0 "font smoothing" write apply system font-smoothing off
  dot_result 0 "✓ system" "" apply system font-smoothing off
  : > "$HOME/font"
  dot_result 0 "font smoothing" delete apply system font-smoothing on
  dot_result 0 "✓ system" "" apply system font-smoothing on
}

@test "all computer names are checked before sudo" {
  mock scutil plutil
  for mode in check apply; do
    dot_result 1 "Could not verify HostName" "" "$mode" system hostname test-mac
    [[ "$output" != *"PRIVATE_FIXTURE"* ]]
  done
  mock sudo
  touch "$HOME/absent"
  dot_result 0 "HostName" "scutil --set ComputerName test-mac
scutil --set HostName test-mac" apply system hostname test-mac
}
