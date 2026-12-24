#!/usr/bin/env bash
set -euo pipefail
cd -- "$(dirname -- "$0")/.."
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
rsvg-convert -w 1024 branding/emblem.svg > branding/emblem.png
order=(omarchy folio omarchy-browser omarchy-terminal omarchy-agent omacalc omawrite cliamp omarchy-game-vibes omaview plain org.gnome.Papers omasnap btop vscode steam claude-desktop superwhisper)
files=()
for app in "${order[@]}"; do
  rsvg-convert -w 172 "icons/$app.svg" > "$tmp/$app.png"
  files+=("$tmp/$app.png")
done
magick montage "${files[@]}" -geometry '+22+22' -tile 6x3 -background '#E9E0CC' "$tmp/icons.png"
magick "$tmp/icons.png" -gravity center -background '#E9E0CC' -extent 1440x810 -depth 8 -strip branding/icons.png
rsvg-convert branding/title.svg > branding/Thornmere.png
