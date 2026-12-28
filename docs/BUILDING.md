# Building Thornmere

Commands run from the project folder. Nothing here is needed to use the theme.

## Layout

| Folder | Contents |
| --- | --- |
| `thornmere/`, `nocturne/thornmere-nocturne/` | The two Omarchy themes |
| `seasons/` | Seasonal wallpapers and their originals |
| `almanac/tonydeagle.thornmere/` | The Almanac widget and Vigil, exactly as published in [its own repository](https://github.com/tonydeagle/omarchy-thornmere-almanac) |
| `registry/` | READMEs and previews for the two themes' own repositories |
| `icons/`, `branding/` | Icon set, emblem and title plate |
| `extras/` | Theme hook and Hyprland snippet |
| `installer/` | Code shared by `install.sh` and `uninstall.sh` |

## Test

```bash
./tests/run.sh
```

This needs Omarchy 4.6, Node.js, Python 3 and ImageMagick. Every check runs in temporary folders or on files, and none changes the desktop. `seasons/verify.sh` also rebuilds `seasons/collection.jpg`.

## Rebuild the wallpapers

`export.sh`, `nocturne/export.sh` and `seasons/export.sh` enlarge the originals with the [Real-ESRGAN NCNN Vulkan Ubuntu package](https://github.com/xinntao/Real-ESRGAN/releases/download/v0.2.5.0/realesrgan-ncnn-vulkan-20220424-ubuntu.zip) and ImageMagick. Extract the program and its models folder together.

```bash
REALESRGAN_DIR=/path/to/package GPU_ID=0 ./export.sh
```

Two models run at 4× and are blended, 78% x4plus and 22% x4plus-anime. The result is reduced to a 6880 × 2880 master and then to the 3440 × 1440 desktop file. The masters are too large for this repository. The scripts overwrite existing output.

## Rebuild the animations

[night.cpp](../nocturne/animation/night.cpp) keeps each illustration fixed and draws light, particles and waves over it. It needs GCC with OpenMP, libpng, and FFmpeg with libx264.

```bash
./nocturne/animation/render.sh   # four-second introductions
./nocturne/verify.sh             # each must end exactly on its still
./almanac/render.sh              # the one-minute Vigil film
```

## Publish the plugin

Omarchy's plugin marketplace needs a repository with the manifest at its root. This copies the committed plugin folder into a clone of that repository, ready to review and commit.

```bash
./almanac/export.sh ../omarchy-thornmere-almanac
```

## Publish the themes

Omarchy's theme registry needs a repository for each theme. This builds one in a clean clone, with the wallpapers as WebP, ready to review and commit.

```bash
./registry/export.sh thornmere ../omarchy-thornmere-theme
./registry/export.sh thornmere-nocturne ../omarchy-thornmere-nocturne-theme
```

The registry follows each repository's default branch, so a push there updates the listing.

## Rebuild the icons

```bash
node branding/build-icons.mjs
./branding/preview.sh
```

This needs librsvg and ImageMagick. The title plate uses Liberation Serif.
