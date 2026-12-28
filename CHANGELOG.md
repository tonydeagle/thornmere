# Changelog

## 0.7.2 · 28 December 2026

Thornmere and Thornmere Nocturne can now be installed on their own, for Omarchy's theme registry.

- Almanac works with either theme alone. Before, it showed an error every minute when it was time to change to a theme that wasn't there.
- Almanac finds the seasonal landscapes inside those themes, so the seasons work without the full install.
- `install.sh` moves a theme added with `omarchy theme install` to its backup folder before installing the full set. `uninstall.sh` leaves one alone.

## 0.7.1 · 26 December 2026

A security fix for Almanac's saved settings, found in the plugin marketplace review.

- Settings that another user of the computer could have changed are now ignored. Before, Almanac made them private and then trusted what they said, including permission for live weather.
- Almanac won't read or write its settings while another user can change the folders they are in.
- Live weather asks for permission once more after upgrading. Your other choices are kept.

## 0.7.0 · 25 December 2026

Almanac now works on its own, with any Omarchy theme.

- Set, change or forget your location on the card. No installer needed.
- With other themes Almanac stays on the bar. It leaves their colours and wallpaper alone, and Vigil waits to be turned on.
- Rain and snow are now large enough to see on the card.
- Live weather asks for permission again, because it now runs with any theme.
- Coordinates and city names no longer appear in the process list.
- Saved settings are checked before use, and links or oversized files in their place are refused.
- The Vigil film is 37 MB, down from 53 MB.
- `install.sh` and `uninstall.sh` leave a copy added with `omarchy plugin add` alone.

## 0.6.0 · 24 December 2026

The first public release.

- One command installs everything, upgrades it, and keeps a backup.
- One command removes it and restores the previous desktop.
- Almanac no longer assumes a location. The installer asks for one and looks it up offline.
- Tests cover installing, upgrading and removing in temporary home folders.

## 0.5 · The Seasons

- Four seasonal landscapes, each with a day and a night print.
- Season controls in Almanac.
- Seasonal sky effects, with optional live weather.

## 0.4 · Almanac & Vigil

- Automatic day and night editions at sunrise and sunset.
- A one-minute animated screensaver.

## 0.3 · Nocturne

- A night edition with four landscapes, each opening with a short animation.

## 0.2 · The Engraver's Edition

- Wallpapers rebuilt from 6880 × 2880 masters.
- The blackthorn emblem and icon set.

## 0.1

- Four landscapes, the ink and ivory palette, and the Fastfetch oak.
