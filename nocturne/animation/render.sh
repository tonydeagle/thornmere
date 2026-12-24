#!/usr/bin/env bash
set -euo pipefail
cd -- "$(dirname -- "$0")/.."
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
g++ -O3 -std=c++17 -fopenmp -ffast-math -Wall -Wextra animation/night.cpp -lpng -o "$tmp/night"
export OMP_NUM_THREADS=5
bg=thornmere-nocturne/backgrounds
mkdir -p "$bg/intros"
for still in "$bg"/"${PLATE:-}"*.png; do
  stem=${still##*/}; stem=${stem%.png}
  echo "Rendering $stem"
  "$tmp/night" "${stem%%-*}" "$still" | ffmpeg -y -hide_banner -loglevel error \
    -f rawvideo -framerate 30 -video_size 3440x1440 -pixel_format rgb24 -i - \
    -an -vf 'scale=out_color_matrix=bt709:out_range=tv,format=yuv420p' \
    -colorspace bt709 -color_primaries bt709 -color_trc bt709 \
    -c:v libx264 -threads 7 -preset fast -crf 14 -tune stillimage \
    -movflags +faststart "$tmp/$stem.mp4"
  mv "$tmp/$stem.mp4" "$bg/intros/"
done
