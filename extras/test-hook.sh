#!/usr/bin/env bash
set -euo pipefail
cd -- "$(dirname -- "$0")/.."
h=$(mktemp -d)
trap 'rm -rf "$h"' EXIT
export HOME="$h"
root="$HOME/.local/state/omarchy/current"
mkdir -p "$root/theme" "$HOME/.config/omarchy/branding"
mkdir -p "$HOME/.config/omarchy/icons/thornmere"
cp thornmere/about.txt "$root/theme/"
echo old > "$HOME/.config/omarchy/branding/about.txt"
echo papercraft > "$HOME/selected"
echo none > "$HOME/bar"
omarchy() {
 case "$1 $2" in
 "icons current") cat "$HOME/selected";;
 "icons set") echo "$3" > "$HOME/selected";;
 "bar background") if [[ $# == 2 ]]; then cat "$HOME/bar"; else echo "$3" > "$HOME/bar"; fi;;
 *) exit 2;;
 esac
}
export -f omarchy
change() { echo "$1" > "$root/theme.name"; extras/80-thornmere "$1"; }
change thornmere; change thornmere
[[ $(cat "$HOME/selected") == thornmere && $(cat "$HOME/bar") == opaque ]]
cmp thornmere/about.txt "$HOME/.config/omarchy/branding/about.txt"
cp nocturne/thornmere-nocturne/about.txt "$root/theme/"
change thornmere-nocturne
cmp nocturne/thornmere-nocturne/about.txt "$HOME/.config/omarchy/branding/about.txt"
[[ $(cat "$HOME/selected") == thornmere && $(cat "$HOME/bar") == opaque ]]
cp thornmere/about.txt "$root/theme/"
change thornmere
cmp thornmere/about.txt "$HOME/.config/omarchy/branding/about.txt"
change some-other-theme
[[ $(cat "$HOME/selected") == papercraft && $(cat "$HOME/bar") == none ]]
grep -q old "$HOME/.config/omarchy/branding/about.txt"
change thornmere
echo arcade > "$HOME/selected"
echo customised > "$HOME/.config/omarchy/branding/about.txt"
change thornmere-nocturne
change other
grep -q customised "$HOME/.config/omarchy/branding/about.txt"
[[ $(cat "$HOME/selected") == arcade ]]
echo 'Icon activation, restoration and manual override passed'
