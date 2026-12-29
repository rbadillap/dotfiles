# Blocks of text inside files. Sourced by dot.
# The file stays yours and other tools may edit it: only the block is managed,
# and nothing else in the file is ever rewritten.

# file_block <path> <mode> <content>: <content> appears verbatim in <path>.
# apply appends it (creating the file with <mode> if needed).
file_block() {
  label=$(printf %s "$1" | sed "s#^$HOME#~#")
  if [ -f "$1" ]; then
    # Report a missing block only after awk read the whole file successfully.
    state=$(FB_CONTENT=$3 awk '
      BEGIN { RS = "\001"; c = ENVIRON["FB_CONTENT"] }
      index($0, c) { found = 1 }
      END { print found ? "present" : "missing" }
    ' "$1" 2>/dev/null) || state=unknown
  elif file_absent "$1"; then
    state=missing
  else
    state=unknown
  fi
  case $state in
    present) return 0 ;;
    missing) ;;
    *) unverified "Cannot inspect file block in $label" "Check read access and file links." "block update"; return ;;
  esac
  if [ "$DOT_MODE" = apply ]; then
    mkdir -p "$(dirname "$1")"
    if [ -s "$1" ]; then
      last=$(tail -c 1 "$1" 2>/dev/null) || {
        unverified "Cannot inspect file block in $label" "Check read access." "block update"
        return
      }
      if [ -n "$last" ]; then echo >> "$1"; fi
    fi
    printf '%s\n' "$3" >> "$1"
    chmod "$2" "$1"
    DOT_CHANGED=1
  fi
  changed "$label" "block missing" "block added"
}

# file_managed_block <path> <mode> <content>: <content> starts with a line
# "# >>> <name>" and ends with "# <<< <name>". The block with those markers is
# kept in <path>: added if missing, replaced if different. Nothing outside it
# is ever touched.
file_managed_block() {
  begin=$(printf '%s\n' "$3" | head -1 | sed 's/:.*//') end=$(printf '%s\n' "$3" | tail -1)
  label=$(printf %s "$1" | sed "s#^$HOME#~#")
  # Find the exact lines once. Only a colon may extend the opening name.
  bounds=missing
  if [ -f "$1" ]; then
    if ! bounds=$(FB_BEGIN=$begin FB_END=$end FB_CONTENT=$3 awk '
      $0 == ENVIRON["FB_BEGIN"] || index($0, ENVIRON["FB_BEGIN"] ":") == 1 {
        if (first) bad = 1
        first = NR
      }
      first && !last { block = block (NR == first ? "" : ORS) $0 }
      $0 == ENVIRON["FB_END"] {
        if (!first || last) bad = 1
        last = NR
      }
      END {
        if (bad || (first && !last)) print "invalid"
        else if (!first) print "missing"
        else if (block == ENVIRON["FB_CONTENT"]) print "same"
        else print first, last
      }
    ' "$1"); then
      unverified "Cannot inspect $label" "Check read access." "managed block"
      return 0
    fi
  elif ! file_absent "$1"; then
    unverified "Cannot inspect $label" "Check the file and its links." "managed block"
    return 0
  fi
  case $bounds in
    same) return 0 ;;
    invalid)
      fail "$label: its \"$begin\" block is unclosed, repeated or has a stray end marker; fix it by hand"
      return 0 ;;
    missing) have="block missing" want="block added" ;;
    *) have="block outdated" want="block updated" ;;
  esac
  if [ "$DOT_MODE" = apply ]; then
    if [ "$bounds" != missing ]; then
      first=${bounds% *} last=${bounds#* }
      tmp=$(mktemp)
      if [ "$first" -gt 1 ]; then head -n "$((first - 1))" "$1" > "$tmp"; fi
      printf '%s\n' "$3" >> "$tmp"
      tail -n "+$((last + 1))" "$1" >> "$tmp"
      cat "$tmp" > "$1"   # Keep owner, permissions and links.
      rm -f "$tmp"
    elif [ -f "$1" ]; then
      if [ -s "$1" ] && [ -n "$(tail -c 1 "$1")" ]; then echo >> "$1"; fi
      printf '%s\n' "$3" >> "$1"
    else
      mkdir -p "$(dirname "$1")"
      printf '%s\n' "$3" > "$1"
      chmod "$2" "$1"
    fi
    DOT_CHANGED=1
  fi
  changed "$label" "$have" "$want"
}

# A path below an inaccessible directory or a broken link is inconclusive.
# Walk up to the nearest existing parent before treating it as missing.
file_absent() (
  [ -n "$1" ] && [ ! -e "$1" ] && [ ! -L "$1" ] || exit 1
  parent=$(dirname "$1") || exit 1
  while [ ! -e "$parent" ]; do
    [ ! -L "$parent" ] && [ "$parent" != / ] && [ "$parent" != . ] || exit 1
    parent=$(dirname "$parent") || exit 1
  done
  [ -d "$parent" ] && [ -x "$parent" ] && [ -r "$parent" ]
)
