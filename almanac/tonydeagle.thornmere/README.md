# Thornmere Almanac

An [Omarchy](https://omarchy.org) bar widget that shows your next sunrise or sunset, with a card drawn in black ink and old ivory.

![The card at night in London and in the morning in Tokyo, with the Thornmere themes](preview.png)

- **A picture for the season.** Four landscapes, each by day and by night, change with your calendar and your sun.
- **Sunrise and sunset**, worked out on your computer.
- **Sky effects.** Rain, snow, mist or cloud drift over the picture. Follow the season, or allow live weather.
- **Vigil**, a one-minute animated screensaver with a clock.

It works with any Omarchy theme. With the matching [Thornmere themes](https://github.com/tonydeagle/thornmere) it also switches between the day and night editions and changes the wallpaper.

## Install

You need Omarchy 4.6 or newer. The download is about 40 MB, nearly all of it the Vigil film.

```bash
omarchy plugin add https://github.com/tonydeagle/omarchy-thornmere-almanac --enable
```

Click the sun or moon on the bar, then name a large city nearby or type coordinates. That's all the setup there is.

If you installed the full Thornmere theme with its own `install.sh`, you already have Almanac. To have Omarchy update it instead, run `omarchy plugin remove tonydeagle.thornmere` first, then the command above, and set your location again.

## Use

- **Follow year** changes the picture with the calendar. Pick a season to keep it, or **Originals**. South of the equator the seasons shift by six months.
- **Sky** chooses the weather effect: **Seasonal**, **Live…** or **Off**.
- **Vigil** turns the screensaver on or off. **Play Vigil** shows it now. Move the pointer or press a key to leave.
- **Location** changes your city or forgets it.

Vigil plays after ten idle minutes. It is off until you turn it on, unless a Thornmere theme is active, where it is on until you turn it off. It gives way to Stay Awake, apps that hold the screen on, reduced motion and Omarchy's lock. It won't start by itself if your own screensaver or lock is set to ten minutes or less. **Vigil is not a lock**, and it never changes your lock settings.

### With a Thornmere theme

While Thornmere or Thornmere Nocturne is active, the card gains **Auto**, **Day** and **Night**. Auto runs `omarchy theme set` at sunrise and sunset, and `omarchy theme bg set` when the edition or season changes. Day and Night stay put until you choose Auto again. With any other theme, Almanac never changes your theme or wallpaper.

## Privacy

Nothing uses the network until you choose **Live…** and allow it. Almanac then sends your coordinates, rounded to one decimal place, to `https://api.open-meteo.com` straight away and every 30 minutes while it is on your bar. [Open-Meteo](https://open-meteo.com) also sees your IP address. Choosing **Seasonal** or **Off** stops it, and a new location needs your permission again.

After upgrading from 0.7.0 or earlier, choose **Live…** and allow it again if you want live weather. Previous permission is not carried forward; trusted non-weather choices are kept. Legacy settings writable by other users are ignored, not migrated (a new choice replaces them). If the state directory or any directory above it inside your home is writable by another user, Almanac refuses to read or write there until the permissions are corrected.

City names are looked up in files that come with Omarchy and your timezone data.

## What it writes

| Where | What |
| --- | --- |
| Its entry in `~/.config/omarchy/shell.json` | Your location, when you set it |
| `~/.local/state/omarchy/thornmere-almanac.json` | The choices you make on the card, and the last switch it made. If you allow live weather, your rounded coordinates |
| `~/.local/state/omarchy/thornmere-almanac.lock` | An empty file that keeps two changes from overlapping |

## Dependencies

Everything it uses comes with Omarchy: Quickshell, Qt Multimedia, Python 3 and curl. There is nothing else to install, no account and no key. It reads Omarchy's own sunrise calculations and city list from `/usr/share/omarchy/shell/plugins/panels/elsewhen`.

## Remove

```bash
omarchy plugin remove tonydeagle.thornmere
```

That takes Almanac off the bar and deletes the plugin. The two small files in `~/.local/state/omarchy` listed above stay, so your choices are there if you come back. Delete them if you don't want them.

## Test

```bash
python3 -B tests/test-control.py
node tests/test-solar.cjs
```

Neither touches your desktop.

## Licence and credits

The code is under the [MIT licence](LICENSE). The pictures and film are under [CC BY 4.0](LICENSE-ARTWORK): credit "Thornmere by tonydeagle", link to this project and the licence, and say what you changed. The landscapes were generated with AI and enlarged with Real-ESRGAN, and the animation is drawn in code. The [Thornmere project](https://github.com/tonydeagle/thornmere) has the prompts, the sources and the full-size wallpapers.

Weather data by [Open-Meteo](https://open-meteo.com), under CC BY 4.0. This is a community project and isn't affiliated with Omarchy.
