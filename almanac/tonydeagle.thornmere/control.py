#!/usr/bin/env python3
"""Everything the Almanac does outside QML: its saved choices, theme and
wallpaper changes, the offline city lookup, the optional weather request and
starting Vigil. The widget runs it as /usr/bin/python3 -I -S -B control.py.

Usage: control.py <action> [phase event season]. Coordinates and city names
arrive as one line on standard input, so they never show in a process list.
"""
import fcntl
import json
import math
import os
import pwd
import re
import secrets
import select
import signal
import stat
import subprocess
import sys
import time
from pathlib import Path

HERE = Path(__file__).resolve().parent
HOME = Path(pwd.getpwuid(os.geteuid()).pw_dir)
ROOT = HOME / ".local/state/omarchy"
BACKGROUNDS = HOME / ".config/omarchy/backgrounds"
THEMES = HOME / ".config/omarchy/themes"
STATE, LOCK = "thornmere-almanac.json", "thornmere-almanac.lock"
OMARCHY, SHELL = "/usr/bin/omarchy", "/usr/bin/omarchy-shell"
QUICKSHELL, CURL = "/usr/bin/quickshell", "/usr/bin/curl"
FORECAST = "https://api.open-meteo.com/v1/forecast"

DAY, NIGHT = "thornmere", "thornmere-nocturne"
PLATES = dict(spring="5-the-millrace", summer="6-the-longest-day",
              autumn="7-the-hart", winter="8-the-homeward-light")
MODES = (*PLATES, "year", "classic")
SKIES = ("snow", "rain", "mist", "cloud", "clear", "none")

STATE_MAX = 4096
WEATHER_MAX = 32768
COORDS = re.compile(r"-?\d{1,2}\.\d,-?\d{1,3}\.\d", re.ASCII)
FLAGS = os.O_NOFOLLOW | os.O_CLOEXEC


# --- Files. Each is opened once, checked through that descriptor, then used. ---

def trusted(fd):
    info = os.fstat(fd)
    if info.st_uid != os.geteuid() or info.st_mode & 0o022:
        raise PermissionError("Someone else can change this folder")


def folder(*parts):
    """A descriptor for a folder under ROOT, reached without following links."""
    base = HOME if ROOT.is_relative_to(HOME) else ROOT
    walk = (*ROOT.relative_to(base).parts, *parts)
    fd = os.open(base, os.O_RDONLY | os.O_DIRECTORY | os.O_CLOEXEC)
    try:
        trusted(fd)
        for name in walk:
            inner = os.open(name, os.O_RDONLY | os.O_DIRECTORY | FLAGS, dir_fd=fd)
            os.close(fd)
            fd = inner
            trusted(fd)
        return fd
    except BaseException:
        os.close(fd)
        raise


class WritableSettings(PermissionError):
    """Legacy settings may have been changed by someone else."""


def ours(fd, private=False, settings=False):
    info = os.fstat(fd)
    if (not stat.S_ISREG(info.st_mode) or info.st_uid != os.geteuid()
            or info.st_nlink != 1):
        raise PermissionError("Not a plain file of ours")
    # Never tighten permissions and then trust a file others could edit.
    if info.st_mode & 0o022:
        if settings:
            raise WritableSettings("Settings could have been changed by someone else")
        raise PermissionError("Not a plain file of ours")
    if private and info.st_mode & 0o077:
        os.fchmod(fd, 0o600)  # 0.6 left its settings readable by others.
    return info


def read(directory, name, limit, private=False, settings=False):
    """The whole file, None if there isn't one, or an error past the limit."""
    try:
        fd = os.open(name, os.O_RDONLY | os.O_NONBLOCK | FLAGS, dir_fd=directory)
    except FileNotFoundError:
        return None
    with open(fd, "rb") as file:
        ours(fd, private, settings)
        data = file.read(limit + 1)
    if len(data) > limit:
        raise ValueError(f"{name} is too large")
    return data.decode("utf-8")


def theme():
    directory = folder("current")
    try:
        name = read(directory, "theme.name", 256)
    finally:
        os.close(directory)
    if name is None:
        raise FileNotFoundError("theme.name")
    return name.strip()


def on_earth(coords):
    if not COORDS.fullmatch(coords):
        return False
    latitude, longitude = map(float, coords.split(","))
    return abs(latitude) <= 90 and abs(longitude) <= 180


def valid(data):
    """The known settings, if every one of them has the right shape."""
    if not isinstance(data, dict):
        raise ValueError("Bad almanac settings")
    checks = dict(
        auto=lambda v: isinstance(v, bool),
        saver=lambda v: isinstance(v, bool),
        weather=lambda v: isinstance(v, bool),
        mode=lambda v: v in (*MODES, "keep"),
        event=lambda v: type(v) is int and 0 <= v < 1 << 53,
        applied=lambda v: v is None or isinstance(v, str) and re.fullmatch(r"[a-z-]{1,40}/[a-z]{1,10}", v),
        liveSky=lambda v: isinstance(v, str) and (v == "" or on_earth(v)),
        liveSkyConsent=lambda v: type(v) is int and v == 1,
    )
    for key, check in checks.items():
        if key in data and not check(data[key]):
            raise ValueError(f"Bad almanac setting: {key}")
    return {key: data[key] for key in checks if key in data}


def prefs():
    directory = folder()
    try:
        try:
            text = read(directory, STATE, STATE_MAX, private=True, settings=True)
        except WritableSettings:
            # Read no content and do not chmod. The next settings write can
            # atomically replace this file, but never inherit its choices.
            return {}
    finally:
        os.close(directory)
    data = {} if text is None else valid(json.loads(text))
    # Earlier releases could tighten unsafe settings in place: mode 0600
    # alone cannot establish the provenance of their saved weather grant.
    if not data.get("liveSky") or data.get("liveSkyConsent") != 1:
        data.pop("liveSkyConsent", None)
        if "liveSky" in data:
            data["liveSky"] = ""
    return data


def save(data):
    payload = (json.dumps(valid(data)) + "\n").encode()
    directory = folder()
    spare = f".{STATE}.{secrets.token_hex(8)}"
    try:
        fd = os.open(spare, os.O_WRONLY | os.O_CREAT | os.O_EXCL | FLAGS, 0o600, dir_fd=directory)
        try:
            with open(fd, "wb") as file:
                os.fchmod(fd, 0o600)
                file.write(payload)
                file.flush()
                os.fsync(fd)
            os.rename(spare, STATE, src_dir_fd=directory, dst_dir_fd=directory)
        except BaseException:
            os.unlink(spare, dir_fd=directory)
            raise
        os.fsync(directory)
    finally:
        os.close(directory)


def exists(directory, name):
    try:
        fd = folder(directory)
    except FileNotFoundError:
        return False
    try:
        os.stat(name, dir_fd=fd, follow_symlinks=False)
        return True
    except FileNotFoundError:
        return False
    finally:
        os.close(fd)


# --- Other programs. Each has a deadline, and its output a limit. ---

def stop(process):
    """End a program and anything it started. It leads its own group."""
    if process.returncode is None:
        os.killpg(process.pid, signal.SIGTERM)
        # Look without collecting it: until then its number can't be reused.
        for _ in range(20):
            if os.waitid(os.P_PID, process.pid, os.WEXITED | os.WNOHANG | os.WNOWAIT):
                break
            time.sleep(0.05)
        os.killpg(process.pid, signal.SIGKILL)
    process.wait()


def interrupted(*_):
    # Lets capture() clear up when the widget cancels a request.
    sys.exit(143)


def capture(command, limit, seconds, text=""):
    deadline = time.monotonic() + seconds
    process = subprocess.Popen(command, stdin=subprocess.PIPE, stdout=subprocess.PIPE,
                               stderr=subprocess.DEVNULL, start_new_session=True)
    finished = False
    try:
        try:
            process.stdin.write(text.encode())
            process.stdin.close()
        except BrokenPipeError:
            pass
        data = b""
        while True:
            left = deadline - time.monotonic()
            if left <= 0 or not select.select([process.stdout], [], [], left)[0]:
                raise TimeoutError(command[0])
            chunk = os.read(process.stdout.fileno(), limit + 1 - len(data))
            if not chunk:
                break
            data += chunk
            if len(data) > limit:
                raise ValueError(f"{command[0]} said too much")
        code = process.wait(max(0.1, deadline - time.monotonic()))
        finished = True
    finally:
        if not finished:
            stop(process)
        process.stdout.close()
    if code:
        raise subprocess.CalledProcessError(code, command[0])
    return data.decode("utf-8")


def omarchy(*args, env=None):
    """Theme and wallpaper changes, which Omarchy itself makes."""
    process = subprocess.Popen([OMARCHY, *args], env=env, stdin=subprocess.DEVNULL,
                               stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, start_new_session=True)
    try:
        code = process.wait(120)
    except subprocess.TimeoutExpired:
        stop(process)
        raise
    # If this helper is stopped instead, Omarchy finishes the change it began.
    if code:
        raise subprocess.CalledProcessError(code, args[0])


def ipc(*args):
    return capture([SHELL, *args], 65536, 2).strip()


# --- The Almanac ---

def decide(data, action, active, phase, event):
    if active not in (DAY, NIGHT) or phase not in (DAY, NIGHT):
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


def saver_on(data, active):
    """Vigil is part of the Thornmere themes. With any other, it's a choice."""
    return data.get("saver", active in (DAY, NIGHT))


def allowed(manual=False):
    if ipc("lock", "isLocked") != "false":
        return False
    if manual:
        return True
    if exists("toggles", "screensaver-off") or not saver_on(prefs(), theme()):
        return False
    info = json.loads(ipc("idle", "status"))
    return (info.get("enabled") is True and not info.get("inIdleCycle", True)
            and not info.get("stayAwake") and not info.get("appInhibitors")
            and info.get("screensaver", 0) > 600
            and (info.get("lock") == 0 or info.get("lock", 0) > 600))


def wallpaper(edition, season):
    """The picture for a season. install.sh puts the seasons in the user's own
    backgrounds as PNG; the themes from Omarchy's registry carry them as WebP."""
    if season == "classic":
        name = "1-the-long-road" if edition == DAY else "1-the-wakeful-tree"
        places = [ROOT / "current/theme/backgrounds"]
    else:
        name = PLATES[season] + ("-night" if edition == NIGHT else "")
        places = [BACKGROUNDS / edition, THEMES / edition / "backgrounds"]
    paths = [place / (name + kind) for place in places for kind in (".png", ".webp")]
    return next((path for path in paths if path.is_file()), paths[0])


def installed(edition):
    """The editions can be installed separately, so one may be missing."""
    return (THEMES / edition / "colors.toml").is_file()


def available():
    # Never queue behind a theme that is already being staged. Omarchy takes
    # this same lock internally, so drop the probe before starting its command.
    runtime = os.open(os.environ.get("XDG_RUNTIME_DIR") or f"/run/user/{os.geteuid()}",
                      os.O_RDONLY | os.O_DIRECTORY | FLAGS)
    try:
        trusted(runtime)
        fd = os.open("omarchy-theme-set.lock", os.O_RDONLY | os.O_NONBLOCK | FLAGS, dir_fd=runtime)
    except FileNotFoundError:
        return True
    finally:
        os.close(runtime)
    try:
        ours(fd)
        fcntl.flock(fd, fcntl.LOCK_EX | fcntl.LOCK_NB)
    except BlockingIOError:
        return False
    finally:
        os.close(fd)
    return True


def update(args, coords=""):
    action, phase, timestamp = args[:3]
    calendar = args[3] if len(args) > 3 else None
    if calendar is not None and calendar not in PLATES:
        raise ValueError("Invalid season")
    if action == "leave":
        # The place changed or was forgotten, and its consent goes with it.
        data = prefs()
        data["liveSky"] = ""
        data.pop("liveSkyConsent", None)
        save(data)
        return 0
    if action in ("live", "seasonal", "still"):
        data = prefs()
        data["weather"] = action != "still"
        data["liveSky"] = coords if action == "live" else ""
        if action == "live":
            data["liveSkyConsent"] = 1
        else:
            data.pop("liveSkyConsent", None)
        save(data)
        return 0
    active = theme()
    if action == "saver":
        data = prefs()
        data["saver"] = not saver_on(data, active)
        save(data)
        return 0
    if active not in (DAY, NIGHT):
        # Any other theme keeps its own colours and wallpaper. Choosing a
        # season only changes the picture on the card.
        if action in MODES:
            data = prefs()
            data["mode"] = action
            save(data)
        return 0
    if phase not in (DAY, NIGHT):
        return 0
    if not available():
        return 1
    previous = prefs()
    data = previous.copy()
    if calendar and "mode" not in data:
        data["mode"] = "keep" if previous.get("auto") is False and not previous.get("applied") else "year"
    target = decide(data, action, active, phase, int(timestamp))
    if target and not installed(target):
        if action in ("day", "night"):
            return 1
        target = None  # Stay with the edition there is, without retrying.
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
        omarchy("theme", "set", target, **options)
        if theme() != target:
            return 1
        if apply and action in ("day", "night", "auto"):
            # Keep the edition decision even if its wallpaper must be retried.
            save(data)
    if apply:
        path = wallpaper(edition, season)  # The originals moved with the theme.
        if not path.is_file() or not available() or theme() != edition:
            return 1
        if (ROOT / "current/background").resolve() != path.resolve():
            omarchy("theme", "bg", "set", str(path))
        data["applied"] = key
    if data != previous:
        save(data)
    return 0


def transaction(args, coords):
    """One change at a time, even with a widget on several screens."""
    directory = folder()
    try:
        fd = os.open(LOCK, os.O_RDWR | os.O_CREAT | os.O_NONBLOCK | FLAGS, 0o600, dir_fd=directory)
    finally:
        os.close(directory)
    try:
        ours(fd, private=True)
        deadline = time.monotonic() + 30
        while True:
            try:
                fcntl.flock(fd, fcntl.LOCK_EX | fcntl.LOCK_NB)
                break
            except BlockingIOError:
                if time.monotonic() > deadline:
                    return 1
                time.sleep(0.1)
        return update(args, coords)
    finally:
        os.close(fd)


# --- Location and weather ---

def locate(query):
    sys.path.insert(0, str(HERE))
    from locate import find
    found = find(query or None)
    if not found or not all(math.isfinite(value) for value in found[:2]):
        return None
    return dict(latitude=found[0], longitude=found[1], place=found[2])


def condition(text):
    """One word for a WMO weather code, or "none" for anything unexpected."""
    try:
        code = json.loads(text)["current"]["weather_code"]
    except (ValueError, LookupError, TypeError, RecursionError):
        return "none"
    if type(code) is not int:
        return "none"
    if code in (71, 73, 75, 77, 85, 86):
        return "snow"
    if code in (45, 48):
        return "mist"
    if code in (51, 53, 55, 56, 57, 61, 63, 65, 66, 67, 80, 81, 82, 95, 96, 99):
        return "rain"
    return {0: "clear", 1: "clear", 2: "cloud", 3: "cloud"}.get(code, "none")


def sky(coords):
    # The consent lives in the saved settings, not in the caller's word for it.
    if not on_earth(coords) or prefs().get("liveSky") != coords:
        raise PermissionError("Live weather is not allowed for this place")
    latitude, longitude = coords.split(",")
    # The URL goes in on standard input. It holds only digits, dots and signs.
    url = f"{FORECAST}?latitude={latitude}&longitude={longitude}&current=weather_code"
    return condition(capture(
        [CURL, "-q", "-fsS", "--proto", "=https", "--max-time", "7",
         "--max-filesize", str(WEATHER_MAX), "--config", "-"],
        WEATHER_MAX, 9, f'url = "{url}"\n'))


def line():
    data = sys.stdin.buffer.readline(257)
    if len(data) > 256:
        raise ValueError("Too much input")
    return data.decode("utf-8").strip()


def main(args):
    action = args[0] if args else ""
    if action == "state":
        active = theme()
        data = prefs()
        print(json.dumps(data | dict(theme=active, saver=saver_on(data, active))))
        return 0
    if action == "locate":
        found = locate(line())
        if found:
            print(json.dumps(found))
        return 0 if found else 3
    if action == "sky":
        print(sky(line()))
        return 0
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
            os.environ["THORNMERE_WEATHER"] = args[1] if len(args) > 1 and args[1] in SKIES else "none"
            os.execv(QUICKSHELL, [QUICKSHELL, "-n", "-p", str(HERE / "vigil/Vigil.qml")])
        return 0
    if action not in ("tick", "auto", "day", "night", "saver", "live", "seasonal", "still", "leave", *MODES):
        raise ValueError("Unknown control")
    coords = line() if action == "live" else ""
    if action == "live" and not on_earth(coords):
        raise ValueError("Bad coordinates")
    return transaction(args, coords)


if __name__ == "__main__":
    signal.signal(signal.SIGTERM, interrupted)
    try:
        sys.exit(main(sys.argv[1:]))
    except (OSError, ValueError, RecursionError, subprocess.SubprocessError) as error:
        sys.exit(f"Thornmere Almanac: {error}"[:300])
