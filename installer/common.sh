# Shared by install.sh and uninstall.sh. Source it after setting -euo pipefail.
# Neither script deletes files. Whatever they replace or take away is moved to a
# dated folder in $state for you to check and bin.
# shellcheck shell=bash
# shellcheck disable=SC2034 # The scripts that source this use these.
plugin=tonydeagle.thornmere
config="$HOME/.config/omarchy"
root="$HOME/.local/state/omarchy"
state="$root/thornmere"
manifest="$state/manifest.sha256"
looknfeel="$HOME/.config/hypr/looknfeel.lua"

say() { printf '%s\n' "$*"; }
warn() { printf 'Note: %s\n' "$*" >&2; }
die() { printf 'Thornmere: %s\n' "$*" >&2; exit 1; }

active_theme() { cat "$root/current/theme.name" 2>/dev/null || true; }
is_ours() { [[ $1 == thornmere || $1 == thornmere-nocturne ]]; }
on_bar() { jq -e --arg id "$plugin" 'any(.bar.layout[]?[]?; . == $id or (type == "object" and .id == $id))' "$config/shell.json" >/dev/null 2>&1; }

# The widget can also come from the plugin marketplace, as a git checkout that
# "omarchy plugin update" looks after. Its files are then not ours to touch.
from_marketplace() { [[ -e $config/plugins/$plugin/.git ]]; }
# Likewise a single edition from "omarchy theme install".
from_registry() { [[ -e $config/themes/$1/.git ]]; }

# wait_until <command...>  The shell saves its settings in the background.
wait_until() {
  local tries
  for ((tries = 0; tries < 50; tries++)); do
    if "$@"; then return 0; fi
    sleep 0.1
  done
  return 1
}
off_bar() { ! on_bar; }

# Fills the caller's associative array "known" with path -> every hash an
# install recorded for it. During an upgrade a file can have two.
read_manifest() {
  local hash path
  while read -r hash path; do
    if [[ $path == ".config/omarchy/plugins/"* ]] && from_marketplace; then continue; fi
    if [[ $path =~ ^\.config/omarchy/themes/([^/]+)/ ]] && from_registry "${BASH_REMATCH[1]}"; then continue; fi
    if [[ $hash =~ ^[0-9a-f]{64}$ ]] && owned_path "$path"; then known[$path]="${known[$path]:-} $hash"; fi
  done <"$manifest"
}

lock_state() {
  mkdir -p "$state"
  exec 7>"$state/install.lock"
  flock -n 7 || die 'Another Thornmere install or uninstall is running.'
}

file_hash() { local sum; sum=$(sha256sum <"$1"); printf '%s' "${sum%% *}"; }

# Only paths this project could have installed are ever acted on.
owned_path() {
  [[ $1 != *..* && $1 != *$'\n'* ]] || return 1
  case $1 in
    .config/omarchy/themes/thornmere/?* | .config/omarchy/themes/thornmere-nocturne/?* | \
    .config/omarchy/backgrounds/thornmere/?* | .config/omarchy/backgrounds/thornmere-nocturne/?* | \
    .config/omarchy/icons/thornmere/?* | ".config/omarchy/plugins/$plugin/"?* | \
    .config/omarchy/hooks/theme-set.d/80-thornmere) return 0 ;;
  esac
  return 1
}

# set_aside <path relative to home> <folder>
set_aside() {
  owned_path "$1" || die "Refusing to move $1"
  mkdir -p -- "$2/$(dirname -- "$1")"
  mv -T -- "$HOME/$1" "$2/$1"
}

# Refuse to write or move through a link to somewhere else.
linked_folder() {
  local dir folders=("plugins/$plugin"{,/vigil,/i18n,/plates,/tests})
  if from_marketplace; then folders=(); fi
  for dir in "${folders[@]}" themes/thornmere{,/backgrounds,/backgrounds/intros} \
    themes/thornmere-nocturne{,/backgrounds,/backgrounds/intros} \
    backgrounds/thornmere backgrounds/thornmere-nocturne icons/thornmere; do
    if [[ -L $config/$dir ]]; then printf '%s' "$config/$dir"; return 0; fi
  done
  return 1
}

# Print a Hyprland file without the marked Thornmere block. Fails when the
# markers are unbalanced, because guessing could lose settings.
without_block() {
  awk '
    /^-- BEGIN Thornmere$/ { if (inside) { bad=1; exit }; inside=1; next }
    /^-- END Thornmere$/ { if (!inside) { bad=1; exit }; inside=0; next }
    !inside { print }
    END { if (inside || bad) exit 1 }
  ' "$1"
}

hyprland_errors() { hyprctl configerrors 2>/dev/null | sed '/^[[:space:]]*$/d;/^no errors$/d'; }

# write_looknfeel <new file> <copy of the current file>
# Keeps a dotfiles symlink intact. If Hyprland reports an error it did not have
# before, the current contents go back.
write_looknfeel() {
  local before after
  before=$(hyprland_errors || true)
  cat -- "$1" >"$looknfeel"
  if ! hyprctl reload >/dev/null 2>&1; then
    warn 'Hyprland is not reachable, so its settings apply at your next login.'
    return 0
  fi
  after=$(hyprland_errors || true)
  if [[ -n $after && $after != "$before" ]]; then
    cat -- "$2" >"$looknfeel"
    hyprctl reload >/dev/null 2>&1 || true
    return 1
  fi
}
