# Packages via Homebrew. Sourced by dot.

# Homebrew may not be on PATH yet in a shell opened before it was installed.
brew_bin() {
  command -v brew 2>/dev/null || { [ -x /opt/homebrew/bin/brew ] && echo /opt/homebrew/bin/brew; }
}

# brew_name <name>: true for a package name, optionally from a tap
# (owner/tap/name).
brew_name() {
  case $1 in
    ''|/*|*/|*//*|*[!a-z0-9@._+/-]*) return 1 ;;
    .*|-*|*/.*|*/-*) return 1 ;;   # no path segments like .. or flags
    */*/*/*) return 1 ;;
    */*) case $1 in */*/*) return 0 ;; *) return 1 ;; esac ;;
  esac
}

# Cache each query separately for this run. An empty list is valid. A
# question mark cannot be a Homebrew name and marks a failed inspection.
unset DOT_FORMULAS DOT_CASKS DOT_TAPS
brew_inventory() {
  case $1 in
    formula)
      if [ -z "${DOT_FORMULAS+x}" ]; then
        DOT_FORMULAS=$("$brew" list --formula -1 2>/dev/null) || DOT_FORMULAS='?'
      fi
      inventory=$DOT_FORMULAS ;;
    cask)
      if [ -z "${DOT_CASKS+x}" ]; then
        DOT_CASKS=$("$brew" list --cask -1 2>/dev/null) || DOT_CASKS='?'
      fi
      inventory=$DOT_CASKS ;;
    tap)
      if [ -z "${DOT_TAPS+x}" ]; then
        DOT_TAPS=$("$brew" tap 2>/dev/null) || DOT_TAPS='?'
      fi
      inventory=$DOT_TAPS ;;
  esac
  [ "$inventory" != '?' ]
}

# Match a whole line literally, even when the name contains dots.
brew_has() {
  case "
$inventory
" in *"
$1
"*) return 0 ;; *) return 1 ;; esac
}

# brewpkg <formula|cask> <name>: installed, or installed on apply.
brewpkg() {
  brew=$(brew_bin) || { fail "Homebrew isn't installed; run install.sh first"; return; }
  brew_inventory "$1" || {
    unverified "brew $1 $2" "Check brew list --$1 in your terminal." "installation"
    return
  }
  # Homebrew lists a tap's packages by short name.
  brew_has "${2##*/}" && return 0
  case $2 in
    */*/*)
      brew_inventory tap || {
        unverified "brew $1 $2" "Could not verify the tap. Check brew tap." "installation"
        return
      }
      if [ "$DOT_MODE" = apply ] && ! brew_has "${2%/*}"; then
        fail "brew $1 $2 needs the tap ${2%/*} first"
        return
      fi ;;
  esac
  if [ "$DOT_MODE" = apply ]; then
    # --adopt: an app already installed by hand (same version) becomes managed
    # by Homebrew instead of failing with "already an App".
    adopt=; [ "$1" = cask ] && adopt=--adopt
    if ! HOMEBREW_NO_ENV_HINTS=1 "$brew" install --quiet "--$1" $adopt "$2" </dev/null >/dev/null 2>&1; then
      fail "brew install --$1 $2 failed"
      return
    fi
    case $1 in
      formula) DOT_FORMULAS="$DOT_FORMULAS
${2##*/}" ;;
      cask) DOT_CASKS="$DOT_CASKS
${2##*/}" ;;
    esac
    DOT_CHANGED=1
  fi
  changed "brew $1 $2" "not installed" "installed"
}

# brewtap <owner/repo>: a third-party Homebrew tap is added, so its formulae
# and casks can be installed. Tapping means trusting that repository's code.
brewtap() {
  brew=$(brew_bin) || { fail "Homebrew isn't installed; run install.sh first"; return; }
  brew_inventory tap || {
    unverified "brew tap $1" "Check brew tap in your terminal." "tap setup"
    return
  }
  brew_has "$1" && return 0
  if [ "$DOT_MODE" = apply ]; then
    HOMEBREW_NO_ENV_HINTS=1 "$brew" tap "$1" >/dev/null 2>&1 || { fail "brew tap $1 failed"; return; }
    DOT_TAPS="$DOT_TAPS
$1"
    DOT_CHANGED=1
  fi
  changed "brew tap $1" "not tapped" "tapped"
}

# explain_brew_formula <name>, explain_brew_cask <name>: what the package is,
# for dot explain. Reads Homebrew's local metadata; changes nothing.
explain_brew_formula() { brew_explain formula "$1"; }
explain_brew_cask() { brew_explain cask "$1"; }
brew_explain() {
  brew=$(brew_bin) || return 0
  [ -x /usr/bin/jq ] || return 0
  HOMEBREW_NO_AUTO_UPDATE=1 "$brew" info --json=v2 "--$1" "$2" 2>/dev/null | /usr/bin/jq -r '
    (.formulae[0] // empty | [.name, .desc, .homepage, .versions.stable, ([.installed[].version] | first)]),
    (.casks[0] // empty | [.token, .desc, .homepage, .version, .installed])
    | "\(.[0]): \(.[1] // "no description")", "\(.[2])",
      "version \(.[3])" + (if .[4] then ", installed \(.[4])" else ", not installed" end)'
}
