# Thornmere

An ultrawide [Omarchy](https://omarchy.org) theme in black ink and old ivory. Twelve landscapes from the same imagined book follow the sun and the seasons.

![The four seasons by day and night](seasons/collection.jpg)

- **Two editions.** Thornmere is warm paper for the day. Thornmere Nocturne is moonlit ink for the night.
- **Almanac**, a bar widget that switches edition at your local sunrise and sunset, and landscape with the season.
- **Vigil**, a one-minute animated screensaver with a clock.
- **Icons**, a matching set of 31 names, with Omarchy's Papercraft set filling in the rest.
- **3440 × 1440** wallpapers throughout. The four Nocturne originals open with a short animation.

## Install

You need Omarchy 4.6 or newer. The download is about 250 MB.

```bash
git clone --depth 1 https://github.com/tonydeagle/thornmere.git
./thornmere/install.sh
```

The installer asks for a nearby city, or coordinates, to work out sunrise and sunset. It does this on your computer and sends nothing anywhere. It then switches to Thornmere.

| Option | What it does |
| --- | --- |
| `--location "Tokyo"` or `--location "51.5,-0.13"` | Set the location without being asked |
| `--place "Home"` | Choose the name shown on the clock |
| `--no-window-style` | Keep your own Hyprland borders, gaps and corners |
| `--no-apply` | Install without switching theme |
| `--yes` | Ask nothing and use your timezone's city |

This installs everything. For a theme by itself, use `omarchy theme install` with [Thornmere](https://github.com/tonydeagle/omarchy-thornmere-theme) or [Thornmere Nocturne](https://github.com/tonydeagle/omarchy-thornmere-nocturne-theme). Each has eight of the wallpapers, and no widget or icons.

**To upgrade**, run `git pull` in the folder and then `./install.sh` again. Your location is kept. If you edited one of Thornmere's files, your copy is saved before the new one goes in.

## Uninstall

```bash
~/.local/state/omarchy/thornmere/uninstall.sh
```

This returns to the theme you used before and restores your bar, icons, About artwork and Hyprland file. Use `--theme "Tokyo Night"` to go to a different theme. Thornmere's files are moved into a dated folder in `~/.local/state/omarchy/thornmere`, not deleted. Files you changed or added stay where they are.

## Almanac

Click the sun or moon beside the clock. The time next to it is the next sunrise or sunset.

![The card at night in London and in the morning in Tokyo](docs/almanac.png)

- **Auto** follows sunrise and sunset. **Day** and **Night** stay put until you choose Auto again.
- **Follow year** changes the landscape with the calendar. Pick a season to pin it, or **Originals** for The Long Road and The Wakeful Tree.
- A wallpaper you pick through Omarchy stays until the next edition or season change.
- With any other theme, Almanac stays on the bar as a clock and never changes your theme or wallpaper.
- **Location** changes your city or forgets it.

Almanac is also available [on its own](https://github.com/tonydeagle/omarchy-thornmere-almanac) as an Omarchy plugin for any theme. If you added it that way, this installer leaves it alone and `omarchy plugin update` keeps it current.

### Sky effects and privacy

**Sky** draws rain, snow, mist or cloud over the Almanac picture and Vigil. The desktop wallpaper stays still.

- **Seasonal**, the default, picks an effect for the season and never uses the network.
- **Live…** matches the current weather. It asks first, then sends your coordinates, rounded to one decimal place, to [Open-Meteo](https://open-meteo.com) every 30 minutes while Almanac is on your bar. Open-Meteo also sees your IP address. Moving to a different location turns it off until you allow it again.
- **Off** removes the effects.

### Vigil

![Vigil beneath the hawthorn](almanac/vigil.png)

Vigil plays after ten idle minutes while Thornmere is active. With other themes it is off unless you turn it on. Move the pointer or press a key to leave. It gives way to Stay Awake, apps that hold the screen on, reduced motion and Omarchy's lock, and it never changes your lock settings. **Vigil is not a lock.** It won't start by itself if your own screensaver or lock is set to ten minutes or less.

## The landscapes

| Season | Landscape | Day | Night |
| --- | --- | --- | --- |
| March to May | The Millrace | [View](seasons/backgrounds/5-the-millrace.png) | [View](seasons/backgrounds/5-the-millrace-night.png) |
| June to August | The Longest Day | [View](seasons/backgrounds/6-the-longest-day.png) | [View](seasons/backgrounds/6-the-longest-day-night.png) |
| September to November | The Hart | [View](seasons/backgrounds/7-the-hart.png) | [View](seasons/backgrounds/7-the-hart-night.png) |
| December to February | The Homeward Light | [View](seasons/backgrounds/8-the-homeward-light.png) | [View](seasons/backgrounds/8-the-homeward-light-night.png) |

South of the equator the seasons shift by six months.

![The four original landscapes](collection.jpg)

*The Long Road, The Hollow, The Crossing and The Last Light*

![The four Nocturne landscapes](nocturne/collection.jpg)

*The Wakeful Tree, Vespers, The Ferryman and The Watchfire*

Browse them with `omarchy theme bg-switcher`.

## How it was made

The illustrations were generated with AI from the prompts in [PROMPTS.md](PROMPTS.md), [nocturne/PROMPTS.md](nocturne/PROMPTS.md) and [seasons/PROMPTS.md](seasons/PROMPTS.md), then enlarged with Real-ESRGAN. Fine detail is inferred by those models. The icons, emblem and animations are drawn in code. [Building Thornmere](docs/BUILDING.md) covers regenerating and testing everything, and the [changelog](CHANGELOG.md) covers each release.

## Licence

- **Code** is under the [MIT licence](LICENSE): scripts, the widget, tests, configuration and colour palettes.
- **Artwork** is under [CC BY 4.0](LICENSE-ARTWORK): the illustrations, wallpapers, animations, icons and emblem. You may share and adapt it, including commercially, if you credit "Thornmere by tonydeagle", link to this project and the licence, and say what you changed.

App names and logos belong to their owners. Thornmere is a community project and isn't affiliated with Omarchy.
