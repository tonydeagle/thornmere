#!/usr/bin/env bash
set -euo pipefail
cd -- "$(dirname -- "$0")"
bg=thornmere-nocturne/backgrounds
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
stills=("$bg"/*.png)
[[ ${#stills[@]} == 4 ]]
for still in "${stills[@]}"; do
  stem=${still##*/}; stem=${stem%.png}
  clip="$bg/intros/$stem.mp4"
  [[ $(magick identify -format '%wx%h' "$still") == 3440x1440 ]]
  [[ $(omarchy-theme-bg-boot-intro --resolve-only "$still") == "$(realpath "$clip")" ]]
  ffprobe -v error -show_streams -of json "$clip" | jq -e '
     .streams | length==1 and (.[0] | .codec_name=="h264" and .width==3440 and .height==1440 and .pix_fmt=="yuv420p" and .nb_frames=="120" and .r_frame_rate=="30/1")' >/dev/null
  ffmpeg -loglevel error -xerror -threads 4 -i "$clip" -vf 'select=eq(n\,119)' -frames:v 1 "$tmp/$stem.png"
  score=$(magick compare -metric RMSE "$still" "$tmp/$stem.png" null: 2>&1 || true)
  echo "$stem • final-frame RMSE $score"
  awk -F'[()]' 'NF<3 || $2+0>0.035{exit 1}' <<< "$score"
done
