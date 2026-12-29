# A setting for exercising the file library without setting up a live checkout.
example_block() {
  file_managed_block "$HOME/shared" 644 "# >>> example
$1
# <<< example"
}

example_marker() {
  file_managed_block "$HOME/shared" 644 "# >>> $1$2
$3
# <<< $1"
}
