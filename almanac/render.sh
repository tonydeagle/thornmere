#!/usr/bin/env bash
set -euo pipefail
cd -- "$(dirname -- "$0")/.."
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
g++ -O3 -Wall -Wextra -ffast-math -fopenmp -std=c++17 -DVIGIL nocturne/animation/night.cpp -lpng -o "$tmp/engrave"
export OMP_NUM_THREADS=5
for plate in nocturne/thornmere-nocturne/backgrounds/*.png; do
  name=${plate##*/}
  echo "$name" >&2
  "$tmp/engrave" "${name%%-*}" "$plate"
done | ffmpeg -nostdin -y -loglevel error -f rawvideo -pixel_format rgb24 -framerate 24 -video_size 3440x1440 -i - \
  -an -vf 'scale=out_color_matrix=bt709:out_range=tv,format=yuv420p' -colorspace bt709 -color_primaries bt709 -color_trc bt709 \
  -c:v libx264 -preset fast -threads 7 -crf 16 -tune stillimage -movflags +faststart "$tmp/vigil.mp4"
[[ $(ffprobe -v error -select_streams v:0 -show_entries stream=nb_frames -of csv=p=0 "$tmp/vigil.mp4") == 1440 ]]
mv "$tmp/vigil.mp4" almanac/tonydeagle.thornmere/vigil/vigil.mp4
