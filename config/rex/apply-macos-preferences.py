"""Apply the Rex 1.0 macOS preference keys owned by modules/rex.nix."""

import itertools
import json
import plistlib
import subprocess
import sys
from pathlib import Path

DOMAIN = "com.superlogical.rex"
DEFAULTS = "/usr/bin/defaults"
THEMES = "Workspace.customThemes"
ACTIVITY = "Workspace.programActivityStatusPreferences"


def srgb(rgb):
    red, green, blue = (value / 255 for value in rgb)
    return dict(red=red, green=green, blue=blue, alpha=1, colorSpace="srgb")


def color(hex_color):
    return srgb(bytes.fromhex(hex_color.removeprefix("#")))


def theme_record(theme, created_at):
    # Rex's Ghostty importer stores the xterm cube and grayscale separately
    # from the ANSI palette, encoded as JSON data in the UserDefaults plist.
    cube = itertools.product((0, 95, 135, 175, 215, 255), repeat=3)
    gray = ((value,) * 3 for value in range(8, 239, 10))
    base = {str(i): srgb(rgb) for i, rgb in enumerate(itertools.chain(cube, gray), 16)}
    background = color(theme["background"])
    accent_text = color(theme["accentText"])
    cursor = color(theme["cursor"])
    return {
        "id": theme["id"],
        "name": theme["name"],
        "appearance": "dark",
        "createdAt": created_at,
        "source": {"ghosttyFile": {"fileName": theme["name"]}},
        "palette": {
            "ansi": [color(value) for value in theme["ansi"]],
            "background": background,
            "foreground": color(theme["foreground"]),
            "cursor": cursor,
            "cursorText": accent_text,
            "selectionBackground": cursor,
            "selectionForeground": accent_text,
            "paletteBase": base,
            "paletteOverrides": {},
            "paletteHarmonious": False,
            "paletteGenerate": False,
        },
    }


def preference_updates(current, config):
    # Replace managed theme IDs in place and preserve any local themes.
    themes = {entry["id"]: entry for entry in json.loads(current.get(THEMES, b"[]"))}
    for theme in config["themes"]:
        theme_id = theme["id"]
        themes[theme_id] = theme_record(theme, themes.get(theme_id, {}).get("createdAt", 0))
    activity = json.loads(current.get(ACTIVITY, b"{}"))
    activity.update(config["activity"])

    # Write theme records before referencing them from the dark-theme setting.
    for key, value in ((THEMES, list(themes.values())), (ACTIVITY, activity)):
        if key not in current or json.loads(current[key]) != value:
            yield key, "-data", json.dumps(value, separators=(",", ":")).encode().hex()

    for key, value in config["settings"].items():
        if type(current.get(key)) is type(value) and current[key] == value:
            continue
        if isinstance(value, bool):
            yield key, "-bool", "true" if value else "false"
        elif isinstance(value, int):
            yield key, "-int", str(value)
        elif isinstance(value, float):
            # defaults -float rounds to single precision, breaking idempotence.
            yield key, f"<real>{value}</real>"
        else:
            yield key, "-string", value


def main():
    config = json.loads(Path(sys.argv[1]).read_text())
    current = plistlib.loads(subprocess.check_output([DEFAULTS, "export", DOMAIN, "-"]))
    for update in preference_updates(current, config):
        subprocess.run([DEFAULTS, "write", DOMAIN, *update], check=True)
    print("Rex preferences are up to date. Reopen Rex to use them.")


if __name__ == "__main__":
    main()
