#!/usr/bin/env python3
"""Local state and process boundary for the Thornmere bar widget."""
import fcntl
import json
import os
import subprocess
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = Path.home() / ".local/state/omarchy"
STATE = ROOT / "thornmere-almanac.json"
DAY, NIGHT = "thornmere", "thornmere-nocturne"


def theme():
    return (ROOT / "current/theme.name").read_text().strip()


def prefs():
    try:
        data = json.loads(STATE.read_text())
        if isinstance(data, dict):
            return data
    except FileNotFoundError:
        return {}
    raise ValueError("Bad almanac settings")


def save(data):
    tmp = STATE.with_suffix(".tmp")
    tmp.write_text(json.dumps(data) + "\n")
    tmp.replace(STATE)


def decide(data, action, active, phase, event):
    if active not in (DAY, NIGHT) or phase not in (DAY, NIGHT):
        return None
    if action == "saver":
        data["saver"] = not data.get("saver", True)
        return None
    if action == "auto":
        data["auto"] = True
    elif action in ("day", "night"):
        data["auto"] = False
        phase = DAY if action == "day" else NIGHT
    elif action != "tick" or not data.get("auto", True) or data.get("event") == event:
        return None
    data["event"] = event
    return phase if phase != active else None


def ipc(*args):
    return subprocess.check_output(["omarchy-shell", *args], timeout=2, text=True).strip()


def allowed(manual=False):
    if theme() not in (DAY, NIGHT) or ipc("lock", "isLocked") != "false":
        return False
    if manual:
        return True
    if (ROOT / "toggles/screensaver-off").exists() or not prefs().get("saver", True):
        return False
    info = json.loads(ipc("idle", "status"))
    return (info.get("enabled") is True and not info.get("inIdleCycle", True)
            and not info.get("stayAwake") and not info.get("appInhibitors")
            and info.get("screensaver", 0) > 600
            and (info.get("lock") == 0 or info.get("lock", 0) > 600))



PLATES = dict(spring="5-the-millrace", summer="6-the-longest-day",
              autumn="7-the-hart", winter="8-the-homeward-light")
MODES = (*PLATES, "year", "classic")
BACKGROUNDS = Path.home() / ".config/omarchy/backgrounds"


def wallpaper(edition, season):
    if season == "classic":
        file = "1-the-long-road.png" if edition == DAY else "1-the-wakeful-tree.png"
        return ROOT / "current/theme/backgrounds" / file
    suffix = "-night.png" if edition == NIGHT else ".png"
    return BACKGROUNDS / edition / (PLATES[season] + suffix)


def available():
    # Never queue behind a theme that is already being staged. Omarchy takes
    # this same lock internally, so drop the probe before starting its command.
    runtime = Path(os.environ.get("XDG_RUNTIME_DIR") or "/tmp")
    try:
        with (runtime / "omarchy-theme-set.lock").open("r") as lock:
            fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
    except FileNotFoundError:
        pass
    except BlockingIOError:
        return False
    return True


def update(args):
    action, phase, timestamp = args[:3]
    calendar = args[3] if len(args) > 3 else None
    if calendar is not None and calendar not in PLATES:
        raise ValueError("Invalid season")
    if action in ("live", "seasonal", "still"):
        data = prefs()
        data["weather"] = action != "still"
        data["live"] = args[4] if action == "live" else ""
        save(data)
        return 0
    if not available():
        return 1
    active = theme()
    if active not in (DAY, NIGHT) or phase not in (DAY, NIGHT):
        return 0
    previous = prefs()
    data = previous.copy()
    if calendar and "mode" not in data:
        data["mode"] = "keep" if previous.get("auto") is False and not previous.get("applied") else "year"
    target = decide(data, action, active, phase, int(timestamp))
    if action in MODES:
        data["mode"] = action
    mode = data.get("mode", "year")
    season = calendar if mode == "year" else mode
    edition = target or active
    # Remember the applied edition as well as the season. A manual background
    # change persists until a new edition, season, or explicit selection.
    key = edition + "/" + season if calendar else None
    apply = calendar and (action in MODES or target or
                          (action == "tick" and previous.get("applied") != key))
    if apply and season == "keep":
        data["applied"] = key
        apply = False
    if apply:
        path = wallpaper(edition, season)
        if season != "classic" and not path.is_file():
            if action in MODES:
                return 1
            # A missing plate must not prevent the palette from changing.
            data["applied"] = key
            apply = False
    if target:
        if not available() or theme() != active:
            return 1
        # Avoid a flash of the remembered landscape between paired plates.
        options = {"env": dict(os.environ, OMARCHY_THEME_SKIP_BACKGROUND="1")} if apply else {}
        subprocess.run(["omarchy", "theme", "set", target], check=True, **options)
        if theme() != target:
            return 1
        if apply and action in ("day", "night", "auto"):
            # Keep the edition decision even if its wallpaper must be retried.
            save(data)
    if apply:
        if not path.is_file() or not available() or theme() != edition:
            return 1
        if (ROOT / "current/background").resolve() != path.resolve():
            subprocess.run(["omarchy", "theme", "bg", "set", str(path)], check=True)
        data["applied"] = key
    if data != previous:
        save(data)
    return 0


def main(args):
    action = args[0]
    if action in ("start", "check", "preview", "preview-check"):
        manual = action.startswith("preview")
        try:
            permitted = allowed(manual)
        except (OSError, ValueError, subprocess.SubprocessError):
            return 1  # Close the overlay if the shell cannot confirm lock state.
        if not permitted:
            return 1
        if action in ("preview", "start"):
            os.environ["THORNMERE_PREVIEW"] = "1" if manual else "0"
            if len(args) > 1 and args[1] in ("snow", "rain", "mist", "cloud", "clear", "none"):
                os.environ["THORNMERE_WEATHER"] = args[1]
            os.execvp("quickshell", ["quickshell", "-n", "-p", str(HERE / "vigil/Vigil.qml")])
        return 0
    if action not in ("tick", "auto", "day", "night", "saver", "live", "seasonal", "still", *MODES):
        raise ValueError("Unknown control")
    # One transaction even when a widget is present on several screens.
    with (ROOT / "thornmere-almanac.lock").open("a") as lock:
        fcntl.flock(lock, fcntl.LOCK_EX)
        return update(args)


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
