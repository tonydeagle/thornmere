#!/usr/bin/env bash
# Real-ESRGAN NCNN Vulkan, 20220424 Ubuntu release. See README.md.
set -euo pipefail
cd -- "$(dirname -- "$0")"
sr=$(realpath "${REALESRGAN_DIR:-../.work/sr}")
mkdir -p masters backgrounds
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
for original in originals/"${PLATE:-}"*.png; do
  [[ ${NIGHT_ONLY:-0} != 1 || "$original" == *-night.png ]] || continue
  file=${original##*/}
  echo "Reconstructing $file"
  for model in realesrgan-x4plus realesrgan-x4plus-anime; do
    "$sr/realesrgan-ncnn-vulkan" -i "$original" -o "$tmp/$model.png" \
      -g "${GPU_ID:-0}" -s 4 -t "${TILE:-320}" -j 1:1:1 -m "$sr/models" -n "$model" > "$tmp/inference.log" 2>&1 || { cat "$tmp/inference.log" >&2; exit 1; }
    if grep -Ei "failed|recovery|error|lost" "$tmp/inference.log" >&2; then exit 1; fi
  done
  # Preserve the paper grain from the general model and a lighter line-art pass.
  magick -limit thread 6 "$tmp/realesrgan-x4plus.png" "$tmp/realesrgan-x4plus-anime.png" \
    -define compose:args=22 -compose blend -composite +define compose:args -compose over -filter Lanczos \
    -resize '6880x2880^' -gravity center -extent 6880x2880 -depth 8 -strip "$tmp/master.png"
  magick -limit thread 6 "$tmp/master.png" -filter Lanczos -resize 3440x1440 -depth 8 -strip "$tmp/desktop.png"
  magick -limit thread 6 "$tmp/desktop.png" -format "%[fx:standard_deviation]\n" info: | awk '{exit !($1 > 0.10)}'
  mv "$tmp/master.png" "masters/$file"
  mv "$tmp/desktop.png" "backgrounds/$file"
done
