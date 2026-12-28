#!/usr/bin/env python3
"""Exercise install.sh and uninstall.sh in throwaway home folders.

Omarchy and Hyprland are replaced by small stand-ins, and artwork by stubs, so
nothing here touches the real desktop.
"""
import json
import os
import shutil
import subprocess
import tempfile
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent
ID = "tonydeagle.thornmere"
OMARCHY = r'''#!/usr/bin/env bash
set -euo pipefail
echo "$*" >>"$HOME/commands"
on_bar() { jq -e --arg id "$1" 'any(.bar.layout[][]; .id==$id)' "$shell" >/dev/null; }
shell="$HOME/.config/omarchy/shell.json" cur="$HOME/.local/state/omarchy/current"
edit() { jq "$@" "$shell" >"$shell.tmp"; mv "$shell.tmp" "$shell"; }
case "$1 $2" in
  "plugin validate") [[ -f $3/manifest.json ]] ;;
  # Like Omarchy, a plugin is unknown until a background scan has found it.
  "bar put") 
    if on_bar "$3"; then exit 0; fi
    [[ -f $HOME/scan ]] && (($(date +%s%N) - $(cat "$HOME/scan") > 300000000)) || { echo unknown >&2; exit 1; }
    [[ $4 == --after && $5 == omarchy.clock ]] || exit 2
    edit --arg id "$3" '.bar.layout.center += [{id:$id}]' ;;
  "plugin disable") [[ ! -f $HOME/shell-down ]] || exit 1
    edit --arg id "$3" '.bar.layout.center |= map(select(.id != $id))' ;;
  "bar get") jq -er --arg id "$3" --arg k "$4" 'first(.bar.layout[][]|select(.id==$id)|.[$k]|select(.!=null))' "$shell" ;;
  "bar set") on_bar "$3" || { echo "could not find widget $3" >&2; exit 1; }
    if [[ ${6:-} == --json ]]; then v=$5; else v=$(jq -n --arg v "$5" '$v'); fi
    edit --arg id "$3" --arg k "$4" --argjson v "$v" '(.bar.layout[][]|select(.id==$id))[$k]=$v' ;;
  "bar background") if (($# == 2)); then cat "$HOME/bar"; else echo "$3" >"$HOME/bar"; fi ;;
  "icons current") cat "$HOME/icons" ;;
  "icons set") echo "$3" >"$HOME/icons" ;;
  "theme set") mkdir -p "$cur/theme"
    if [[ -f $HOME/.config/omarchy/themes/$3/about.txt ]]; then cp "$HOME/.config/omarchy/themes/$3/about.txt" "$cur/theme/"; else mv "$cur/theme/about.txt" "$HOME/old-about" 2>/dev/null || true; fi
    echo "$3" >"$cur/theme.name"
    [[ ${OMARCHY_THEME_WAIT:-} == 1 ]] || { echo "hooks would run late" >&2; exit 1; }
    [[ ! -f $HOME/skip-hooks ]] || exit 0
    for hook in "$HOME"/.config/omarchy/hooks/theme-set.d/*; do bash "$hook" "$3" || exit 1; done ;;
  "restart shell") ;;
  *) echo "unexpected: $*" >&2; exit 2 ;;
esac
'''
SHELL = r'''#!/usr/bin/env bash
[[ ! -f $HOME/shell-stopped ]] || { echo "omarchy-shell is not running" >&2; exit 1; }
[[ "$*" != "shell rescanPlugins" ]] || date +%s%N >"$HOME/scan"
'''
HYPRCTL = r'''#!/usr/bin/env bash
if [[ $1 == configerrors && -f $HOME/reject ]] && grep -q 'BEGIN Thornmere' "$HOME/.config/hypr/looknfeel.lua"; then echo "bad config"; fi
'''


def fixture(where):
    """The project, with artwork cut down to stubs."""
    def copy(src, dst):
        if Path(src).suffix in (".png", ".mp4", ".jpg"):
            Path(dst).write_text("stub " + Path(src).name)
        else:
            shutil.copy2(src, dst)
    for name in ("install.sh", "uninstall.sh"):
        shutil.copy2(REPO / name, where / name)
    for name in ("installer", "thornmere", "icons", "branding", "extras", "almanac",
                 "nocturne/thornmere-nocturne", "seasons/backgrounds"):
        shutil.copytree(REPO / name, where / name, copy_function=copy,
                        ignore=shutil.ignore_patterns("__pycache__"))


class Desktop:
    def __init__(self, temp):
        self.home = Path(temp) / "home"
        self.repo = Path(temp) / "repo"
        self.repo.mkdir()
        fixture(self.repo)
        self.config = self.home / ".config/omarchy"
        self.state = self.home / ".local/state/omarchy"
        self.hypr = self.home / ".config/hypr/looknfeel.lua"
        for folder in (self.config / "themes/my-theme", self.config / "branding", self.config / "hooks/theme-set.d",
                       self.state / "current", self.hypr.parent, self.home / "bin"):
            folder.mkdir(parents=True)
        (self.config / "shell.json").write_text(json.dumps(
            {"bar": {"layout": {"center": [{"id": "omarchy.clock"}], "right": []}}}, indent=2) + "\n")
        (self.config / "branding/about.txt").write_text("my logo\n")
        (self.config / "hooks/theme-set.d/10-mine").write_text("true\n")
        (self.state / "current/theme.name").write_text("my-theme\n")
        self.hypr.write_text("-- my settings\nhl.config({})\n")
        (self.home / "bar").write_text("glassy\n")
        (self.home / "icons").write_text("arcade\n")
        for name, body in (("omarchy", OMARCHY), ("omarchy-shell", SHELL), ("hyprctl", HYPRCTL)):
            tool = self.home / "bin" / name
            tool.write_text(body)
            tool.chmod(0o755)

    def run(self, script, *args, ok=True, zone="Asia/Tokyo"):
        env = dict(os.environ, HOME=str(self.home), PATH=f"{self.home}/bin:{os.environ['PATH']}",
                   THORNMERE_TZ=zone)
        done = subprocess.run([str(script if isinstance(script, Path) else self.repo / script), *args], env=env,
                              stdin=subprocess.DEVNULL, capture_output=True, text=True, timeout=30)
        assert (done.returncode == 0) == ok, (args, done.returncode, done.stdout, done.stderr)
        return done.stdout + done.stderr

    def theme(self):
        return (self.state / "current/theme.name").read_text().strip()

    def settings(self):
        layout = json.loads((self.config / "shell.json").read_text())["bar"]["layout"]
        return next((w for w in layout["center"] if w["id"] == ID), None)

    def snapshot(self):
        """Every file, link and folder in .config, plus the bar and icon choices."""
        found = {}
        for path in sorted((self.home / ".config").rglob("*")):
            key = str(path.relative_to(self.home))
            found[key] = os.readlink(path) if path.is_symlink() else path.read_bytes() if path.is_file() else None
        found["shell"] = json.loads(found.pop(".config/omarchy/shell.json"))
        return found, (self.home / "bar").read_text(), (self.home / "icons").read_text()


def round_trip(d):
    before = d.snapshot()
    out = d.run("install.sh", "--yes")
    assert d.theme() == "thornmere" and "Tokyo" in out
    assert d.settings() == {"id": ID, "latitude": 35.69, "longitude": 139.69, "place": "Tokyo"}
    assert (d.home / "bar").read_text() == "opaque\n" and (d.home / "icons").read_text() == "thornmere\n"
    assert len(list((d.config / "backgrounds").rglob("*.png"))) == 8
    assert (d.config / "branding/about.txt").read_bytes() == (REPO / "thornmere/about.txt").read_bytes()
    installed = d.snapshot()
    # Again: same result, no second block, no restart and no location reset.
    (d.home / "commands").write_text("")
    d.run("install.sh", "--yes")
    assert d.snapshot() == installed and d.hypr.read_text().count("BEGIN Thornmere") == 1
    assert "restart shell" not in (d.home / "commands").read_text()
    (d.state / "thornmere-almanac.json").write_text("{}")
    (d.state / "theme-backgrounds").mkdir()
    (d.state / "theme-backgrounds/thornmere").write_text("x")
    # The copy left in the state folder works without the download.
    d.run(d.state / "thornmere/uninstall.sh", "--yes")
    after = d.snapshot()
    extra = set(after[0]) - set(before[0])
    assert extra <= {".config/omarchy/" + p for p in ("themes", "backgrounds", "icons", "plugins")}, extra
    # Only a trailing blank line may differ in the Hyprland file.
    hypr = ".config/hypr/looknfeel.lua"
    assert after[0].pop(hypr).rstrip() == before[0].pop(hypr).rstrip()
    for key, value in before[0].items():
        assert after[0][key] == value, key
    assert after[1:] == before[1:] and d.theme() == "my-theme"
    assert not (d.state / "thornmere-almanac.json").exists() and not (d.state / "theme-backgrounds/thornmere").exists()
    left = {p.name.split("-")[0] for p in (d.state / "thornmere").iterdir()}
    assert left <= {"backup", "removed", "lock", "install.lock"}, left
    # And it can come back.
    d.run("install.sh", "--yes")
    assert d.theme() == "thornmere"


def upgrade(d):
    d.run("install.sh", "--location", "51.5,-0.13", "--place", "Home", "--yes")
    theme = d.config / "themes/thornmere"
    (theme / "colors.toml").write_text("my colours")
    (theme / "backgrounds/mine.png").write_text("my photo")
    # Pretend the previous version shipped a file this one dropped.
    manifest = d.state / "thornmere/manifest.sha256"
    (theme / "old.txt").write_text("")
    empty = "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855"
    manifest.write_text(manifest.read_text() + f"{empty}  .config/omarchy/themes/thornmere/old.txt\n")
    out = d.run("install.sh", "--yes")
    assert "1 file(s)" in out and not (theme / "old.txt").exists()
    kept = list((d.state / "thornmere").glob("backup-*/edited/.config/omarchy/themes/thornmere/colors.toml"))
    assert [k.read_text() for k in kept] == ["my colours"]
    assert d.settings()["place"] == "Home" and d.settings()["latitude"] == 51.5
    # Changed and added files survive removal. A tampered manifest can't reach others.
    (theme / "colors.toml").write_text("mine again")
    victim = d.config / "branding/precious.txt"
    victim.write_text("")
    manifest.write_text(manifest.read_text() + f"{empty}  .config/omarchy/branding/precious.txt\n"
                        f"{empty}  .config/omarchy/themes/thornmere/../../branding/precious.txt\n")
    out = d.run("uninstall.sh", "--yes")
    assert victim.exists() and (theme / "backgrounds/mine.png").exists()
    assert (theme / "colors.toml").read_text() == "mine again" and "Kept" in out
    assert not (d.config / "plugins" / ID).exists()


def refusals(d):
    before = d.snapshot()
    d.run("install.sh", "--location", "Nowhere At All", ok=False)
    d.run("install.sh", "--bogus", ok=False)
    d.run("uninstall.sh", "--yes", ok=False)
    assert d.snapshot() == before
    outside = d.home / "elsewhere"
    outside.mkdir()
    link = d.config / "themes/thornmere"
    link.symlink_to(outside)
    assert "symlink" in d.run("install.sh", "--yes", ok=False)
    assert not list(outside.iterdir())
    link.unlink()
    asset = d.repo / "seasons/backgrounds/7-the-hart.png"
    asset.unlink()
    d.run("install.sh", "--yes", ok=False)
    assert d.snapshot() == before
    asset.write_text("stub")
    (d.repo / "thornmere").rename(d.repo / "away")
    assert "incomplete" in d.run("install.sh", "--yes", ok=False) and d.snapshot() == before
    (d.repo / "away").rename(d.repo / "thornmere")
    (d.home / "shell-stopped").touch()
    assert "not running" in d.run("install.sh", "--yes", ok=False) and d.snapshot() == before
    (d.home / "shell-stopped").unlink()
    # A rejected or damaged Hyprland file ends up exactly as it was.
    (d.home / "reject").touch()
    mine = d.hypr.read_text()
    assert "rejected" in d.run("install.sh", "--yes") and d.hypr.read_text() == mine
    d.hypr.write_text(mine + "-- BEGIN Thornmere\nmine = 1\n")
    assert "incomplete" in d.run("install.sh", "--yes") and "mine = 1" in d.hypr.read_text()
    # Removal needs consent, a real theme and a working shell.
    d.run("uninstall.sh", ok=False)
    d.run("uninstall.sh", "--yes", "--theme", "missing", ok=False)
    d.run("uninstall.sh", "--yes", "--theme", "thornmere", ok=False)
    (d.home / "shell-down").touch()
    installed = d.snapshot()
    d.run("uninstall.sh", "--yes", ok=False)
    assert d.snapshot() == installed and d.theme() == "thornmere"


def options(d):
    real = d.home / "dotfiles.lua"
    real.write_text(d.hypr.read_text())
    d.hypr.unlink()
    d.hypr.symlink_to(real)
    d.run("install.sh", "--yes", "--no-apply", "--no-window-style")
    assert d.theme() == "my-theme" and "Thornmere" not in real.read_text()
    d.run("install.sh", "--yes", "--location", "são paulo")
    assert d.theme() == "thornmere" and d.settings()["latitude"] == -23.55
    assert d.hypr.is_symlink() and "BEGIN Thornmere" in real.read_text()
    # Omarchy may have skipped the hook on the way out. Removal still restores.
    (d.home / "skip-hooks").touch()
    d.run("uninstall.sh", "--yes")
    assert d.theme() == "my-theme" and d.hypr.is_symlink() and "Thornmere" not in real.read_text()
    assert (d.home / "bar").read_text() == "glassy\n" and (d.home / "icons").read_text() == "arcade\n"
    assert (d.config / "branding/about.txt").read_text() == "my logo\n"


def from_0_5(d):
    """0.5 left no manifest, and may be the active theme with a plain-mode hook."""
    d.run("install.sh", "--yes")
    (d.state / "thornmere/manifest.sha256").unlink()
    hook = d.config / "hooks/theme-set.d/80-thornmere"
    hook.chmod(0o644)
    widget = d.config / "plugins" / ID / "Solar.js"
    widget.write_text("older version")
    icon = d.config / "icons/thornmere/btop.svg"
    icon.unlink()
    icon.symlink_to(d.home / "bar")
    stand_in = icon.with_name("btop.svg.tpl")
    stand_in.symlink_to("/usr/share/omarchy/icons/papercraft/btop.svg.tpl")
    d.run("install.sh", "--yes")
    assert os.access(hook, os.X_OK) and "older" not in widget.read_text()
    assert not icon.is_symlink() and not stand_in.is_symlink() and (d.home / "bar").read_text() == "opaque\n"
    assert d.theme() == "thornmere" and d.settings()["place"] == "Tokyo"
    d.run("uninstall.sh", "--yes")
    assert not (d.config / "themes/thornmere").exists() and d.theme() == "my-theme"


def interrupted(d):
    """Stop an upgrade halfway: both a repeat and a removal still work."""
    d.run("install.sh", "--yes")
    old = d.config / "themes/thornmere/colors.toml"
    # A new release changes every file, but the copy stops at the widget.
    for path in d.repo.joinpath("thornmere").rglob("*.*"):
        if path.is_file():
            path.write_text(path.read_text() + "\n# newer")
    broken = d.home / "bin/install"
    broken.write_text('#!/bin/bash\n[[ $* != *backgrounds* ]] || exit 1\nexec /usr/bin/install "$@"\n')
    broken.chmod(0o755)
    d.run("install.sh", "--yes", ok=False)
    broken.unlink()
    # Nothing untouched may be mistaken for the user's own edit.
    assert "differed" not in d.run("install.sh", "--yes") and "# newer" in old.read_text()
    broken.write_text('#!/bin/bash\n[[ $* != *backgrounds* ]] || exit 1\nexec /usr/bin/install "$@"\n')
    broken.chmod(0o755)
    for path in d.repo.joinpath("thornmere").rglob("*.*"):
        if path.is_file():
            path.write_text(path.read_text() + "\n# newest")
    d.run("install.sh", "--yes", ok=False)
    assert "Kept" not in d.run("uninstall.sh", "--yes") and not old.exists()
    assert not list(d.config.glob(".thornmere.*"))


def marketplace(d):
    """A copy "omarchy plugin add" put there belongs to git, not to us."""
    d.run("install.sh", "--yes")  # First ours, so the manifest lists it too.
    widget = d.config / "plugins" / ID
    (widget / ".git").mkdir()
    before = sorted(p.name for p in widget.rglob("*"))
    (widget / "BarWidget.qml").write_text("newer")
    (d.state / "thornmere-almanac.json").write_text("{}")
    out = d.run("install.sh", "--yes")
    assert "plugin update" in out and "differed" not in out
    assert "plugins/" not in (d.state / "thornmere/manifest.sha256").read_text()
    out = d.run("uninstall.sh", "--yes")
    assert "plugin remove" in out and "Kept" not in out
    assert (widget / "BarWidget.qml").read_text() == "newer" and sorted(p.name for p in widget.rglob("*")) == before
    assert d.settings()["place"] == "Tokyo" and (d.state / "thornmere-almanac.json").exists()
    assert d.theme() == "my-theme" and not (d.config / "themes/thornmere").exists()


def registry(d):
    """An edition from "omarchy theme install" makes way for the installer, but not for the uninstaller."""
    def clone(name):
        folder = d.config / "themes" / name
        shutil.rmtree(folder, ignore_errors=True)  # As Omarchy does.
        (folder / ".git").mkdir(parents=True)
        shutil.copy2(d.repo / "thornmere/colors.toml", folder)
        (folder / "README.md").write_text("registry")
        return folder
    clone("thornmere")
    assert "was moved to" in d.run("install.sh", "--yes")
    theme = d.config / "themes/thornmere"
    assert not (theme / ".git").exists() and (theme / "about.txt").exists()
    assert list((d.state / "thornmere").glob("backup-*/registry/thornmere/README.md"))
    clone("thornmere")
    assert "Kept" not in d.run("uninstall.sh", "--yes")
    assert sorted(p.name for p in theme.iterdir()) == [".git", "README.md", "colors.toml"]
    assert not (d.config / "themes/thornmere-nocturne").exists()


def nowhere(d):
    out = d.run("install.sh", "--yes", zone="Etc/UTC")
    assert "No location is set" in out and d.settings() == {"id": ID}
    # Half a location counts as none.
    shell = d.config / "shell.json"
    shell.write_text(shell.read_text().replace(f'"{ID}"', f'"{ID}", "latitude": 5'))
    d.run("install.sh", "--yes")
    assert d.settings()["place"] == "Tokyo" and d.settings()["latitude"] == 35.69


def check(case):
    with tempfile.TemporaryDirectory() as temp:
        case(Desktop(temp))
    return case.__name__


if __name__ == "__main__":
    with ThreadPoolExecutor(4) as pool:
        for name in pool.map(check, (round_trip, upgrade, refusals, options, from_0_5, interrupted, marketplace, registry, nowhere)):
            print(name.replace("_", " "), "passed")
