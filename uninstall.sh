#!/usr/bin/env bash
# Take Thornmere off this desktop and restore what it replaced. See README.md.
# Files are moved to a dated folder, never deleted.
set -euo pipefail
here=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
if [[ -f $here/installer/common.sh ]]; then source "$here/installer/common.sh"; else source "$here/common.sh"; fi

theme_exists() {
  [[ $1 =~ ^[A-Za-z0-9_][A-Za-z0-9._+-]*$ ]] &&
    [[ -d $config/themes/$1 || -d ${OMARCHY_PATH:-/usr/share/omarchy}/themes/$1 ]]
}

main() {
  local theme='' yes=0 next kept=0 path dir link current removed answer file
  local -A known=()
  local -a folders
  while (($#)); do
    case $1 in
      --theme) (($# > 1)) && [[ -n $2 ]] || die '--theme needs a name'; theme=$2; shift ;;
      -y | --yes) yes=1 ;;
      -h | --help)
        say 'Usage: uninstall.sh [--theme <name>] [--yes]'
        say ''
        say 'Switches to the theme you used before (or --theme), restores the bar, icons and'
        say 'About artwork, and moves the files Thornmere installed into one folder for you'
        say 'to delete. Files you changed or added stay where they are.'
        return 0 ;;
      *) die "unknown option: $1" ;;
    esac
    shift
  done
  ((EUID != 0)) || die 'Run this as your normal user, not with sudo.'
  [[ -f $manifest ]] || die "Nothing to remove: $manifest is missing. If you have 0.5 or older, run ./install.sh first."
  if dir=$(linked_folder); then die "$dir is a symlink, so nothing was changed."; fi

  # Where to go if a Thornmere edition is showing.
  if [[ -n $theme ]]; then
    next=$theme
    if ! theme_exists "$next"; then next=${theme,,} next=${next// /-}; fi
    if is_ours "$next" || ! theme_exists "$next"; then die "There is no other theme called \"$theme\"."; fi
  else
    next=$(cat "$state/previous-theme" 2>/dev/null || true)
    if is_ours "$next" || ! theme_exists "$next"; then next=tokyo-night; fi
    theme_exists "$next" || die 'Choose a theme to switch to with --theme.'
  fi
  if ((!yes)); then
    [[ -t 0 ]] || die 'Add --yes to remove Thornmere without a prompt.'
    if is_ours "$(active_theme)"; then say "Your theme will change to $next."; fi
    read -rp 'Remove Thornmere? [y/N] ' answer || answer=''
    [[ $answer == [yY]* ]] || die 'Nothing was changed.'
  fi
  lock_state
  removed=$(mktemp -d "$state/removed-$(date +%Y%m%d).XXXXXX")
  for file in "$config/shell.json" "$looknfeel"; do
    [[ ! -f $file ]] || cp -L -- "$file" "$removed/"
  done

  # Stop the widget first so a sunrise can't switch the theme back.
  if on_bar && ! from_marketplace; then
    omarchy plugin disable "$plugin" >/dev/null || die "Couldn't turn off Almanac, so nothing was removed. Is the Omarchy shell running?"
  fi
  from_marketplace || wait_until off_bar || die "Almanac is still on the bar, so no files were removed. Run this again."
  # Asked only now, because a sunrise may have switched edition at the prompt.
  if is_ours "$(active_theme)"; then
    OMARCHY_THEME_WAIT=1 omarchy theme set "$next" || die "Couldn't switch to $next, so no files were removed. Run this again."
    [[ $(active_theme) == "$next" ]] || die 'The theme changed during removal. Run this again.'
  fi
  # Leaving a Thornmere edition runs the hook that restores the bar, icons and
  # About artwork. Run it here too in case that was skipped; it does nothing
  # when all is restored.
  if [[ -f $config/hooks/theme-set.d/80-thornmere ]]; then
    bash "$config/hooks/theme-set.d/80-thornmere" "$(active_theme)" || warn 'Some desktop settings may need restoring by hand.'
  fi
  current=$(omarchy icons current --id 2>/dev/null || true)
  if [[ $current == thornmere ]]; then omarchy icons set papercraft || die "Couldn't change the icon set, so its files were not removed."; fi

  if [[ -f $looknfeel ]] && grep -q '^-- BEGIN Thornmere$' "$looknfeel"; then
    if without_block "$looknfeel" >"$removed/looknfeel.without"; then
      write_looknfeel "$removed/looknfeel.without" "$removed/looknfeel.lua" || warn "Hyprland reported an error, so $looknfeel was left alone."
    else
      warn "The Thornmere markers in $looknfeel are incomplete. Take that block out by hand."
    fi
  fi

  read_manifest
  for path in "${!known[@]}"; do
    [[ -e $HOME/$path || -L $HOME/$path ]] || continue
    if [[ ! -L $HOME/$path && -f $HOME/$path && ${known[$path]} == *"$(file_hash "$HOME/$path")"* ]]; then
      set_aside "$path" "$removed/files"
    else
      say "Kept (changed since install): $HOME/$path"
      kept=$((kept + 1))
    fi
  done
  if [[ -d $config/icons/thornmere ]]; then
    while IFS= read -r -d '' link; do
      [[ $(readlink -- "$link") != */icons/papercraft/* ]] || set_aside "${link#"$HOME/"}" "$removed/files"
    done < <(find "$config/icons/thornmere" -maxdepth 1 -type l -print0)
  fi
  # rmdir only takes empty folders. Anything you added keeps its folder.
  folders=(backgrounds/thornmere backgrounds/thornmere-nocturne icons/thornmere)
  for edition in thornmere thornmere-nocturne; do from_registry "$edition" || folders+=("themes/$edition"); done
  from_marketplace || folders+=("plugins/$plugin")
  for dir in "${folders[@]}"; do
    [[ -d $config/$dir ]] || continue
    while IFS= read -r -d '' path; do rmdir -- "$path" 2>/dev/null || true; done < <(find "$config/$dir" -depth -type d -print0)
    [[ ! -d $config/$dir ]] || say "Kept (has files of yours): $config/$dir"
  done

  mkdir -p "$removed/state"
  for file in "$root"/thornmere-almanac.{json,lock} "$root"/theme-backgrounds/thornmere{,-nocturne} \
    "$state"/{previous-theme,common.sh,uninstall.sh,manifest.sha256}; do
    # A marketplace Almanac stays, so it keeps its settings.
    if [[ $file == */thornmere-almanac.* ]] && from_marketplace; then continue; fi
    [[ ! -f $file ]] || mv -- "$file" "$removed/state/"
  done
  omarchy-shell shell rescanPlugins >/dev/null 2>&1 || true
  omarchy restart shell >/dev/null 2>&1 || true

  if ((kept)); then say "Thornmere is off your desktop, apart from the $kept changed file(s) listed above."; else say 'Thornmere is off your desktop.'; fi
  if from_marketplace; then say "Almanac came from the plugin marketplace and is still on your bar. Remove it with: omarchy plugin remove $plugin"; fi
  say "Its files are in $removed"
  say "Earlier backups are in $state. Delete that folder whenever you like."
}
main "$@"
exit
