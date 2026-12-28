#!/usr/bin/env bash
# Build one edition's own repository, for Omarchy's theme registry, in a clean
# clone of it. Wallpapers become WebP. Commits nothing.
set -euo pipefail
usage='Usage: export.sh <thornmere|thornmere-nocturne> <clone of its repository>'
edition=${1:?$usage} target=$(cd -- "${2:?$usage}" && pwd)
cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.."
case $edition in
  thornmere) source=thornmere suffix= ;;
  thornmere-nocturne) source=nocturne/thornmere-nocturne suffix=-night ;;
  *) echo "$usage" >&2; exit 1 ;;
esac
[[ $(git -C "$target" remote get-url origin) == *"/omarchy-$edition-theme"* ]] || { echo "$target is not a clone of omarchy-$edition-theme" >&2; exit 1; }
[[ -z $(git -C "$target" status --porcelain) ]] || { echo "$target has uncommitted changes" >&2; exit 1; }
plates=("$source"/backgrounds/[1-4]-*.png)
for plate in 5-the-millrace 6-the-longest-day 7-the-hart 8-the-homeward-light; do
  plates+=("seasons/backgrounds/$plate$suffix.png")
done
ls -- "${plates[@]}" >/dev/null
# The clone is clean, so git still has everything this replaces.
git -C "$target" ls-files -z | (cd -- "$target" && xargs -0r rm -f --)
mkdir -p "$target/backgrounds"
cp "registry/$edition/README.md" "registry/$edition/preview.png" "$source/colors.toml" LICENSE LICENSE-ARTWORK "$target/"
printf '%s\0' "${plates[@]}" | MAGICK_THREAD_LIMIT=1 xargs -0 -P4 -I{} sh -c \
  'magick "$1" -strip -quality 98 -define webp:method=6 -define webp:use-sharp-yuv=1 "$2/$(basename "$1" .png).webp"' _ {} "$target/backgrounds"
if [[ -d $source/backgrounds/intros ]]; then cp -r "$source/backgrounds/intros" "$target/backgrounds/"; fi
git -C "$target" status --short
