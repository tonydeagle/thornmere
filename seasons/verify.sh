#!/usr/bin/env bash
set -euo pipefail
cd -- "$(dirname -- "$0")"
images=()
for plate in 5-the-millrace 6-the-longest-day 7-the-hart 8-the-homeward-light; do
  for suffix in '' -night; do
    file="$plate$suffix.png"
    test -s "originals/$file"
    test "$(magick identify -format '%wx%h' "backgrounds/$file")" = 3440x1440
    if [[ -d masters ]]; then
      test "$(magick identify -format '%wx%h' "masters/$file")" = 6880x2880
    fi
    images+=("backgrounds/$file")
  done
done
magick montage "${images[@]}" -tile 2x4 -geometry 1000x419+4+4 -background '#171510' -quality 94 collection.jpg
echo 'Four seasonal pairs verified'
