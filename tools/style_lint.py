#!/usr/bin/env python3
"""The style checker: catches the mistakes Joe has already had fixed once,
so nobody has to be told twice (docs/style.md, "Fix once").

    python3 tools/style_lint.py            (errors fail, warnings listed)
    python3 tools/style_lint.py --quiet    (errors only)

Each rule here is a line in docs/style.md's "Fix once" table. When Joe
corrects something that a script can spot, add the rule in both places.
Errors fail the build (.github/workflows/build.yml); warnings are for the
person doing a style pass to look at.

A line can opt out of one rule with a comment naming it and saying why:
    # style-ok: real-name (the welcome claims the real map)
"""

import json
import os
import re
import sys

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))

# --- what we've been told ------------------------------------------------------------

# Real businesses, brands and products that must never be in front of a
# player (docs/voice.md rule 6; the voice pass of 2026-11-29). Whole words,
# any case. A stand-in that only sounds like one is fine (Tim Hardly's).
REAL_NAMES = [
    "Facebook", "Pepsi", "Coca-Cola", "Coke", "Sharpie", "Kleenex", "Disney",
    "Google", "Interac", "Hemi", "Corvette", "Burger Baron", "Budget Lodge",
    "Tim Hortons", "McDonald's", "Walmart", "Canadian Tire", "Princess Auto",
    "Sobeys", "Superstore", "Esso", "Irving", "Petro-Canada", "Shoppers Drug Mart",
    "Winners", "Dollarama", "Starbucks", "Subway", "Wendy's", "A&W", "Dairy Queen",
    "Instagram", "TikTok", "Twitter", "Uber", "DoorDash", "SkipTheDishes",
    "Red Shores", "The Garden Home", "Maritime Electric", "Eastlink", "Bell Aliant",
]
# Real but still waiting on Joe's call (docs/voice.md "Pending Joe"): warn.
PENDING_NAMES = ["Airbnb", "Advil"]

# Fonts a picture may use, and where they may be loaded from.
FONT_HOMES = ["scripts/ui/hud_style.gd", "scripts/world/placed_signs.gd", "tools/"]

# Materials that read vertex colours as sRGB themselves (vertex_color_is_srgb),
# so a kit coloured in sRGB is right on them without converting.
SRGB_MATERIALS = ["CarBuilder.material(", "TruckBuilder.surface_material(", "_lens_mat"]

# --- the checks ----------------------------------------------------------------------

errors: list = []
warnings: list = []


def rel(p: str) -> str:
    return os.path.relpath(p, ROOT)


def opted_out(line: str, rule: str) -> bool:
    return ("style-ok: " + rule) in line


def say(kind: list, path: str, n: int, rule: str, msg: str) -> None:
    kind.append("%s:%d  [%s] %s" % (rel(path), n, rule, msg))


def gd_files():
    for d in ["scripts"]:
        for base, _, files in os.walk(os.path.join(ROOT, d)):
            for f in files:
                if f.endswith(".gd"):
                    yield os.path.join(base, f)


STRING = re.compile(r'"((?:[^"\\]|\\.)*)"')


def strings_in(line: str):
    """The string literals on a line of GDScript, outside its comment."""
    code = line
    # Drop a trailing comment that isn't inside a string.
    in_str = False
    for i, ch in enumerate(line):
        if ch == '"' and (i == 0 or line[i - 1] != "\\"):
            in_str = not in_str
        elif ch == "#" and not in_str:
            code = line[:i]
            break
    if code.lstrip().startswith("##"):
        return []
    return STRING.findall(code)


def name_re(name: str):
    return re.compile(r"(?<![A-Za-z])" + re.escape(name) + r"(?![A-Za-z])", re.IGNORECASE)


REAL_RES = [(n, name_re(n)) for n in REAL_NAMES]
PENDING_RES = [(n, name_re(n)) for n in PENDING_NAMES]
# Strings that are code, not words: paths, node names, keys.
NOT_WORDS = re.compile(r"^(res://|user://|[a-z0-9_./:-]+$)")


def check_text(path: str, n: int, text: str, line: str) -> None:
    if NOT_WORDS.match(text):
        return
    for name, rx in REAL_RES:
        if rx.search(text) and not opted_out(line, "real-name"):
            say(errors, path, n, "real-name", "a real name in player-facing text: %r in %r" % (name, text[:70]))
    for name, rx in PENDING_RES:
        if rx.search(text) and not opted_out(line, "real-name"):
            say(warnings, path, n, "real-name-pending", "%r is waiting on Joe (docs/voice.md, Pending Joe)" % name)
    if re.search(r"Charlottetown", text) and not opted_out(line, "charlatown"):
        say(warnings, path, n, "charlatown", "the town is Charlatown on signs and in the world: %r" % text[:70])


def check_gd(path: str) -> None:
    r = rel(path)
    with open(path, encoding="utf-8") as fh:
        lines = fh.read().split("\n")
    src = "\n".join(lines)
    # sRGB: a kit coloured per vertex must convert, or sit on a material that
    # reads sRGB itself (pale props and signs, 2026-11-29).
    if "use_color = true" in src:
        converts = "srgb_to_linear" in src or "vertex_color_is_srgb" in src
        srgb_mat = any(m in src for m in SRGB_MATERIALS)
        if not converts and not srgb_mat and "style-ok: srgb" not in src:
            n = next(i for i, l in enumerate(lines, 1) if "use_color = true" in l)
            say(errors, path, n, "srgb", "vertex colours with no srgb_to_linear() and no sRGB-reading material: they'll come out pale")
    for n, line in enumerate(lines, 1):
        # Words a player sees.
        if (not r.startswith("scripts/autoload/dev_mode") and "print(" not in line and "push_" not in line
                and '"_comment"' not in line and '"note"' not in line):
            for s in strings_in(line):
                check_text(path, n, s, line)
        # One sign face, one heading face: fonts are loaded in their homes only.
        if re.search(r'load\("res://branding/fonts/', line) and not any(r.startswith(h) for h in FONT_HOMES):
            if not opted_out(line, "font"):
                say(warnings, path, n, "font", "a font loaded outside HudStyle/PlacedSigns: use HudStyle.heading_font() or PlacedSigns.SIGN_FONT")
        # Shared materials in the world (docs/world_art.md W2).
        if "StandardMaterial3D.new()" in line and r.startswith("scripts/world/") and r not in (
                "scripts/world/materials.gd", "scripts/world/terrain.gd", "scripts/world/ads.gd"):
            if not opted_out(line, "material"):
                say(warnings, path, n, "material", "StandardMaterial3D.new() in the world: use Materials.get_shared()")
        # A synthwave sunset is the other series' look (Joe, 2026-11-27).
        if re.search(r"synthwave|neon sunset|striped sun", line, re.IGNORECASE) and not line.lstrip().startswith("#"):
            say(warnings, path, n, "sunset", "the synthwave sunset is the other series' look")


def check_edits() -> None:
    path = os.path.join(ROOT, "data", "edits.json")
    with open(path, encoding="utf-8") as fh:
        raw = fh.read()
    data = json.loads(raw)
    lines = raw.split("\n")

    def line_of(needle: str) -> int:
        for i, l in enumerate(lines, 1):
            if needle in l:
                return i
        return 0

    for f in data.get("new_features", []):
        tags = f.get("tags", {})
        for key, val in tags.items():
            if not (key == "text" or re.match(r"text\d+$", key)):
                continue
            text = str(val)
            n = line_of(json.dumps(text, ensure_ascii=False)[1:-1][:40]) or line_of(f.get("id", ""))
            line = lines[n - 1] if n else ""
            for name, rx in REAL_RES:
                if rx.search(text) and "style-ok" not in str(tags.get("note", "")):
                    say(errors, path, n, "real-name", "%s: a real name on a sign: %r" % (f.get("id"), name))
            if "Charlottetown" in text and "style-ok" not in str(tags.get("note", "")):
                say(errors, path, n, "charlatown", "%s: the sign says Charlottetown; it's Charlatown" % f.get("id"))


def check_blender() -> None:
    """Models built in Blender (tools/blender/): no triangles spent where
    they can't be seen (docs/models.md, rule 10)."""
    folder = os.path.join(ROOT, "tools", "blender")
    if not os.path.isdir(folder):
        return
    for name in sorted(os.listdir(folder)):
        if not name.endswith(".py"):
            continue
        path = os.path.join(folder, name)
        with open(path, encoding="utf-8") as fh:
            for n, line in enumerate(fh, 1):
                code = line.split("#")[0]
                m = re.search(r"\.extrude\s*=\s*([0-9.]+)", code)
                if m and float(m.group(1)) > 0.0 and not opted_out(line, "flat-text"):
                    say(errors, path, n, "flat-text", "lettering with depth: its sides are never seen; flat letters just off the surface (models.md rule 10)")
                if re.match(r"\s*two_sided\(", code) and not opted_out(line, "one-sided"):
                    say(errors, path, n, "one-sided", "a double-sided sheet: only the face seen from outside the car (models.md rule 10)")


def main() -> int:
    quiet = "--quiet" in sys.argv
    for p in gd_files():
        check_gd(p)
    check_edits()
    check_blender()
    if not quiet:
        for w in warnings:
            print("warning  " + w)
    for e in errors:
        print("ERROR    " + e)
    print("STYLE %d error(s), %d warning(s) (docs/style.md, Fix once)" % (len(errors), len(warnings)))
    return 1 if errors else 0


if __name__ == "__main__":
    sys.exit(main())
