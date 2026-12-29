# Check the canonical XML produced by plutil. Preference keys here are
# literal ASCII names, including dots. A nested match is inconclusive too.
plist_lacks_key() {
  case $1 in ''|*[!a-zA-Z0-9_.-]*) return 1 ;; esac
  case $2 in
    *'<plist'*'<dict/>'*'</plist>'*|*'<plist'*'<dict>'*'</dict>'*'</plist>'*) ;;
    *) return 1 ;;
  esac
  case $2 in *"<key>$1</key>"*) return 1 ;; esac
}

# A failed read alone cannot prove absence. Require a successful export
# of the same domain and scope, then validate it without printing any data.
default_absent() (
  xml=$(defaults ${host:+"$host"} export "$domain" - 2>/dev/null) || exit 1
  xml=$(printf '%s' "$xml" | plutil -convert xml1 -o - - 2>/dev/null) || exit 1
  plist_lacks_key "$key" "$xml"
)

# default [-currentHost] <domain> <key> <type> <value> [ ... ]
# Read all related keys first. Append only pending changes to the argument
# list, keeping each value intact without evaluating it as shell code.
default() {
  remaining=$#
  while [ "$remaining" -gt 0 ]; do
    host=
    if [ "$1" = -currentHost ]; then
      host=-currentHost; shift; remaining=$((remaining - 1))
    fi
    domain=$1 key=$2 type=$3 want=$4
    shift 4
    remaining=$((remaining - 4))
    if have=$(defaults ${host:+"$host"} read "$domain" "$key" 2>/dev/null); then
      case $type in
        -unset) ;;
        -bool)
          case $want in true|yes|1) bool=1 ;; *) bool=0 ;; esac
          [ "$have" != "$bool" ] || continue ;;
        -float)
          if awk -v a="$have" -v b="$want" 'BEGIN { exit !(a != "" && a == b) }'; then continue; fi ;;
        *) [ "$have" != "$want" ] || continue ;;
      esac
    elif [ "$?" = 1 ] && default_absent; then
      [ "$type" != -unset ] || continue
      have='(unset)'
    else
      unverified "$domain $key" "Could not verify this preference. Check access to the domain in your terminal." "related preferences"
      return
    fi
    set -- "$@" "$host" "$domain" "$key" "$type" "$want" "$have"
  done

  while [ "$#" -gt 0 ]; do
    host=$1 domain=$2 key=$3 type=$4 want=$5 have=$6
    shift 6
    if [ "$DOT_MODE" = apply ]; then
      if [ "$type" = -unset ]; then
        defaults ${host:+"$host"} delete "$domain" "$key" 2>/dev/null || { fail "Cannot delete $domain $key"; return; }
      else
        defaults ${host:+"$host"} write "$domain" "$key" "$type" "$want" 2>/dev/null || { fail "Cannot write $domain $key"; return; }
      fi
      DOT_CHANGED=1
    fi
    case $type in
      -bool) case $want in true|yes|1) want=1 ;; *) want=0 ;; esac ;;
    esac
    changed "${host:+$host }$domain $key" "$have" "$want"
  done
}

default_unset() {
  default "$@" -unset '(unset)'
}
