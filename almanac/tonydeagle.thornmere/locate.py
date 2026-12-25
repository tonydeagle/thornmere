#!/usr/bin/env python3
"""Turn a city, a "latitude,longitude" pair or this computer's timezone into a
location. Reads only files already on the machine; nothing is looked up online.

Prints latitude, longitude and name separated by tabs, or exits 1.
"""
import json
import os
import re
import sys
import unicodedata
from pathlib import Path

ZONES = Path("/usr/share/zoneinfo")
CITIES = Path("/usr/share/omarchy/shell/plugins/panels/elsewhen/cities.json")
LIMIT = 4 << 20


def read(path):
    """A system file, never more of it than LIMIT."""
    with open(path, "rb") as file:
        data = file.read(LIMIT + 1)
    if len(data) > LIMIT:
        raise OSError(f"{path} is too large")
    return data.decode("utf-8")


def fold(text):
    text = unicodedata.normalize("NFKD", text)
    text = "".join(c for c in text if not unicodedata.combining(c))
    return " ".join(re.split(r"[\s_-]+", text.casefold().strip()))


def degrees(text):
    """ISO 6709 as zone.tab writes it: +DDMM, +DDDMM, +DDMMSS or +DDDMMSS."""
    sign = -1 if text[0] == "-" else 1
    digits = text[1:]
    size = 3 if len(digits) in (5, 7) else 2
    seconds = digits[size + 2:] or "0"
    return round(sign * (int(digits[:size]) + int(digits[size:size + 2]) / 60 + int(seconds) / 3600), 3)


def places():
    """(name, zone, latitude, longitude), Omarchy's own cities first."""
    found = []
    try:
        for row in json.loads(read(CITIES)):
            found.append((row[0], row[1], float(row[2]), float(row[3])))
    except (OSError, ValueError, LookupError, TypeError):
        pass  # A future Omarchy may move or reshape this list.
    try:
        for line in read(ZONES / "zone.tab").splitlines():
            if line.startswith("#") or not line.strip():
                continue
            _, spot, zone = line.split("\t")[:3]
            lat, lon = re.fullmatch(r"([+-]\d+)([+-]\d+)", spot).groups()
            found.append((zone.split("/")[-1].replace("_", " "), zone, degrees(lat), degrees(lon)))
    except OSError:
        pass
    return found


def coordinates(text):
    match = re.fullmatch(r"\s*([+-]?\d+(?:\.\d+)?)(?:\s*,\s*|\s+)([+-]?\d+(?:\.\d+)?)\s*", text, re.ASCII)
    if not match:
        return None
    lat, lon = map(float, match.groups())
    return (lat, lon) if abs(lat) <= 90 and abs(lon) <= 180 else None


def timezone():
    if os.environ.get("THORNMERE_TZ"):
        return os.environ["THORNMERE_TZ"]
    try:
        target = os.path.normpath(os.path.join("/etc", os.readlink("/etc/localtime")))
    except OSError:
        return ""
    return target.split("/zoneinfo/", 1)[-1] if "/zoneinfo/" in target else ""


def canonical(zone):
    """Asia/Calcutta is an alias of Asia/Kolkata, and so on."""
    try:
        for line in read(ZONES / "tzdata.zi").splitlines():
            parts = line.split()
            if len(parts) == 3 and parts[0] == "L" and parts[2] == zone:
                return parts[1]
    except OSError:
        pass
    return zone


def find(query=None):
    if query is not None:
        if len(query) > 80:
            return None
        if pair := coordinates(query):
            return (*pair, "")
        wanted = fold(query)
        for name, _, lat, lon in places():
            if wanted and fold(name) == wanted:
                return lat, lon, name
        return None
    known = places()
    zone = timezone()
    for candidate in dict.fromkeys((zone, canonical(zone))):
        for name, place_zone, lat, lon in known:
            if place_zone == candidate:
                return lat, lon, name
    return None


if __name__ == "__main__":
    result = find(sys.argv[1] if len(sys.argv) > 1 else None)
    if result is None:
        sys.exit(1)
    print(*result, sep="\t")
