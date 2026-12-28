#!/usr/bin/env bash
# Install or upgrade Thornmere for the current user. See README.md.
set -euo pipefail
cd -- "$(dirname -- "${BASH_SOURCE[0]}")"
source installer/common.sh

usage() {
  cat <<'USAGE'
Usage: ./install.sh [options]

Installs both Thornmere editions, their icons, the Almanac bar widget and the
Vigil screensaver, then switches to Thornmere. Run it again to upgrade.

  --location <place>   A city, or "latitude,longitude". Used offline to work out
                       sunrise and sunset. Asked for on a first install.
  --place <name>       The name shown on the clock
  --no-window-style    Leave Hyprland borders, gaps and corners alone
  --no-apply           Install without switching theme
  -y, --yes            Don't ask questions; use the timezone's city
  -h, --help           Show this help
USAGE
}

location='' place='' place_given=0 yes=0 style=1 apply=1
while (($#)); do
  case $1 in
    --location | --place)
      (($# > 1)) && [[ -n $2 ]] || die "$1 needs a value"
      if [[ $1 == --location ]]; then location=$2; else place=$2 place_given=1; fi
      shift ;;
    --no-window-style) style=0 ;;
    --no-apply) apply=0 ;;
    -y | --yes) yes=1 ;;
    -h | --help) usage; exit 0 ;;
    *) usage >&2; die "unknown option: $1" ;;
  esac
  shift
done

# --- Check everything before changing anything ------------------------------
((EUID != 0)) || die 'Run this as your normal user, not with sudo.'
for tool in omarchy omarchy-shell jq python3 sha256sum flock awk hyprctl; do
  command -v "$tool" >/dev/null || die "$tool is required. Thornmere is made for Omarchy 4.6 or newer."
done
[[ -f /usr/share/omarchy/shell/plugins/panels/elsewhen/Sun.js ]] || die 'Omarchy’s solar calculations are missing. Update Omarchy first.'
if folder=$(linked_folder); then die "$folder is a symlink, so it was left alone. Move it and try again."; fi
omarchy-shell shell ping >/dev/null 2>&1 || die 'The Omarchy shell is not running. Run this from a terminal on your Omarchy desktop.'
omarchy plugin validate "$PWD/almanac/$plugin" || die 'The widget failed validation.'

# Pairs of source and destination (relative to home).
sources=() targets=()
add() { sources+=("$1"); targets+=("$2"); }
add_tree() {
  local file before=${#sources[@]}
  [[ -d $1 ]] || die "The download is incomplete: $1 is missing."
  while IFS= read -r -d '' file; do
    add "$1/$file" "$2/$file"
  done < <(find "$1" -type f ! -path '*/__pycache__/*' -printf '%P\0' | sort -z)
  ((${#sources[@]} > before)) || die "The download is incomplete: $1 is empty."
}
add_tree thornmere .config/omarchy/themes/thornmere
add_tree nocturne/thornmere-nocturne .config/omarchy/themes/thornmere-nocturne
for plate in 5-the-millrace 6-the-longest-day 7-the-hart 8-the-homeward-light; do
  add "seasons/backgrounds/$plate.png" ".config/omarchy/backgrounds/thornmere/$plate.png"
  add "seasons/backgrounds/$plate-night.png" ".config/omarchy/backgrounds/thornmere-nocturne/$plate-night.png"
done
add_tree icons .config/omarchy/icons/thornmere
add branding/icons.png .config/omarchy/icons/thornmere/preview.png
add extras/80-thornmere .config/omarchy/hooks/theme-set.d/80-thornmere
from_marketplace || add_tree "almanac/$plugin" ".config/omarchy/plugins/$plugin"

declare -A new_hash=() known=()
for i in "${!sources[@]}"; do
  [[ -s ${sources[i]} ]] || die "The download is incomplete: ${sources[i]} is missing."
  owned_path "${targets[i]}" || die "Unexpected destination: ${targets[i]}"
  [[ ! -d $HOME/${targets[i]} ]] || die "$HOME/${targets[i]} is a folder; expected a file."
  new_hash[${targets[i]}]=$(file_hash "${sources[i]}")
done

# --- Location ----------------------------------------------------------------
has_location=0
if omarchy bar get "$plugin" latitude >/dev/null 2>&1 && omarchy bar get "$plugin" longitude >/dev/null 2>&1; then has_location=1; fi
found=''
if [[ -n $location ]]; then
  found=$(python3 -B "almanac/$plugin/locate.py" "$location") || die "\"$location\" is not in the offline city list. Use coordinates instead, such as --location \"51.5,-0.13\" --place \"Home\"."
elif ((!has_location)); then
  found=$(python3 -B "almanac/$plugin/locate.py") || found=''
  if ((!yes)) && [[ -t 0 ]]; then
    suggestion=${found##*$'\t'}
    say 'Thornmere changes with your local sunrise and sunset. It works these out on'
    say 'this computer; your location is not sent anywhere.'
    while true; do
      read -rp "Nearest big city, or latitude,longitude [${suggestion:-skip for now}]: " answer || die 'Cancelled.'
      [[ -n $answer ]] || break
      if match=$(python3 -B "almanac/$plugin/locate.py" "$answer"); then found=$match; break; fi
      say "\"$answer\" isn't in the offline list. Try a larger city nearby, or coordinates like 51.5,-0.13."
    done
  fi
fi
latitude='' longitude=''
if [[ -n $found ]]; then
  IFS=$'\t' read -r latitude longitude found_name <<<"$found"
  if ((!place_given)); then place=${found_name:-Home}; fi
fi

# --- Install -----------------------------------------------------------------
lock_state
mkdir -p "$config"
backup=$(mktemp -d "$state/backup-$(date +%Y%m%d).XXXXXX")
staging=$(mktemp -d "$config/.thornmere.XXXXXX")
finish() {
  # Only a half-copied file can be left here, after an interruption.
  [[ ! -f $staging/next ]] || mv -- "$staging/next" "$backup/unfinished"
  rmdir -- "$staging" 2>/dev/null || true
}
trap finish EXIT
for file in "$config/shell.json" "$root/thornmere-almanac.json" "$looknfeel" "$manifest"; do
  [[ ! -f $file ]] || cp -L -- "$file" "$backup/"
done

previous=$(active_theme)
if [[ -n $previous ]] && ! is_ours "$previous"; then
  printf '%s\n' "$previous" >"$state/previous-theme"
fi

# This installs both editions whole, so a single one from "omarchy theme
# install" makes way for it.
for edition in thornmere thornmere-nocturne; do
  if from_registry "$edition"; then
    mkdir -p -- "$backup/registry"
    mv -T -- "$config/themes/$edition" "$backup/registry/$edition"
    say "Your copy of $edition from \"omarchy theme install\" was moved to $backup/registry."
  fi
done

if [[ -f $manifest ]]; then read_manifest; fi
write_manifest() { mv -fT -- "$backup/manifest.new" "$manifest"; }

changed=0 saved=0
# Files an earlier version installed and this one no longer has.
for path in "${!known[@]}"; do
  if [[ -z ${new_hash[$path]:-} && -f $HOME/$path && ! -L $HOME/$path ]] &&
    [[ ${known[$path]} == *"$(file_hash "$HOME/$path")"* ]]; then
    set_aside "$path" "$backup/retired"
    changed=1
  fi
done

# Until every file is in place, record the old and new version of each one, so
# an interrupted install can be repeated or removed.
install -m 755 uninstall.sh "$state/uninstall.sh"
install -m 644 installer/common.sh "$state/common.sh"
for path in "${targets[@]}"; do
  for hash in ${known[$path]:-} "${new_hash[$path]}"; do printf '%s  %s\n' "$hash" "$path"; done
done | sort -u >"$backup/manifest.new"
write_manifest

for i in "${!sources[@]}"; do
  path=${targets[i]} dest="$HOME/${targets[i]}"
  mode=644
  [[ $path != */hooks/* ]] || mode=755
  # A custom icon replaces the Papercraft template that stood in for it.
  if [[ $path == .config/omarchy/icons/* && -L $dest.tpl ]]; then set_aside "$path.tpl" "$backup/retired"; fi
  if [[ -L $dest ]]; then
    set_aside "$path" "$backup/edited"
    saved=$((saved + 1))
  elif [[ -f $dest ]]; then
    hash=$(file_hash "$dest")
    if [[ $hash == "${new_hash[$path]}" ]]; then
      chmod "$mode" -- "$dest"
      continue
    fi
    # Keep a copy of a file that isn't what an earlier install put there.
    if [[ ${known[$path]:-} != *"$hash"* ]]; then
      mkdir -p -- "$backup/edited/$(dirname -- "$path")"
      cp -- "$dest" "$backup/edited/$path"
      saved=$((saved + 1))
    fi
  fi
  mkdir -p -- "$(dirname -- "$dest")"
  install -m "$mode" -- "${sources[i]}" "$staging/next"
  mv -fT -- "$staging/next" "$dest"
  changed=1
done
for path in "${targets[@]}"; do printf '%s  %s\n' "${new_hash[$path]}" "$path"; done >"$backup/manifest.new"
write_manifest

# Everything Thornmere doesn't draw uses this machine's Papercraft icons.
for icon in "${OMARCHY_PATH:-/usr/share/omarchy}"/icons/papercraft/*.svg{,.tpl}; do
  [[ -f $icon ]] || continue
  name=${icon##*/} dest="$config/icons/thornmere"
  [[ -e $dest/${name%.tpl} || -e $dest/$name || -L $dest/$name ]] || ln -s -- "$icon" "$dest/$name"
done

if ((style)); then
  if [[ ! -f $looknfeel ]]; then
    warn "$looknfeel doesn't exist, so window borders and gaps were left alone."
  elif ! without_block "$looknfeel" >"$backup/looknfeel.without"; then
    warn "The Thornmere markers in $looknfeel are incomplete, so it was left alone."
  else
    # Drop trailing blank lines so repeated installs don't add more.
    {
      awk 'NF { for (; blank > 0; blank--) print ""; print; next } { blank++ }' "$backup/looknfeel.without"
      printf '\n'
      sed '/./,$!d' extras/looknfeel.lua
    } >"$backup/looknfeel.new"
    if ! cmp -s "$backup/looknfeel.new" "$looknfeel"; then
      write_looknfeel "$backup/looknfeel.new" "$backup/looknfeel.lua" || warn 'Hyprland rejected the window style, so your settings were put back.'
    fi
  fi
fi

# The shell looks for new plugins in the background. "bar put" waits for that
# and leaves a widget that is already there where it is.
omarchy-shell shell rescanPlugins >/dev/null || true
for ((attempt = 0; attempt < 8; attempt++)); do
  if omarchy bar put "$plugin" --after omarchy.clock >/dev/null 2>&1 && wait_until on_bar; then break; fi
  sleep 1
done
on_bar || die "Couldn't put Almanac on the bar. Everything else is in place. Run ./install.sh again to retry."

saved_setting() { [[ $(omarchy bar get "$plugin" "$1" 2>/dev/null) == "$2" ]]; }
save_setting() { omarchy bar set "$plugin" "$@" >/dev/null && wait_until saved_setting "$1" "$2"; }
location_saved=0
if [[ -n $latitude ]]; then
  if save_setting latitude "$latitude" --json && save_setting longitude "$longitude" --json; then
    location_saved=1
  else
    warn "Couldn't save the location. Run ./install.sh --location again."
  fi
fi
if ((location_saved || place_given)); then
  save_setting place "$place" || warn "Couldn't save the place name."
fi

# The shell keeps old widget code in memory until it restarts.
if ((changed)); then omarchy restart shell >/dev/null 2>&1 || warn 'Restart the shell to finish: omarchy restart shell'; fi

if is_ours "$previous"; then
  # Refresh the staged copy of the active edition, keeping its wallpaper.
  if ((changed)); then OMARCHY_THEME_WAIT=1 OMARCHY_THEME_SKIP_BACKGROUND=1 omarchy theme set "$previous" || warn "Couldn't refresh the theme. Run: omarchy theme refresh"; fi
elif ((apply)); then
  OMARCHY_THEME_WAIT=1 omarchy theme set thornmere || die 'Everything is installed, but Omarchy could not switch theme. Try: omarchy theme set Thornmere'
fi

say "Thornmere $(jq -r .version "almanac/$plugin/manifest.json") is installed."
if ((location_saved)); then
  say "Sunrise and sunset follow $place ($latitude, $longitude)."
elif ((!has_location)); then
  say 'No location is set, so day and night will not switch by themselves. Click the sun or moon on the bar to set one.'
fi
if ((saved)); then say "$saved file(s) differed from what Thornmere installed and were replaced. Copies: $backup/edited"; fi
if from_marketplace; then say "Almanac came from the plugin marketplace, so it was left as it is. Update it with: omarchy plugin update $plugin"; fi
say "Backup: $backup"
say "Remove it any time with: $state/uninstall.sh"
