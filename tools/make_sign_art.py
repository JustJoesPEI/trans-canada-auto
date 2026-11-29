#!/usr/bin/env python3
"""Draw the town's painted signs: road signs with a line on the tab plate,
notices, letter boards, chalkboards, hand-painted farm signs, lawn signs,
real estate signs, gas prices, shop posters and posters on walls. Each is
drawn as SVG here and rendered by Inkscape to textures/signs/art/<id>.png;
data/sign_art.json says how big each is in the world, what it stands on
and where it goes. scripts/world/sign_art.gd builds them,
scripts/world/sign_spots.gd puts them round town. Every word follows
docs/voice.md.

Run from the repository root (needs Inkscape, Pillow and the Liberation
fonts; the display faces come from tools/fonts/):

    python3 tools/make_sign_art.py            # draw them all
    python3 tools/make_sign_art.py --sheet DIR # also a gallery page in DIR

The faces, about 320 px a metre (at most 768 px), are packed onto a few
sheets by kind (PAGES: road.png, boards.png, gas.png, street.png,
yards.png), each with an opaque white square in a corner: the posts and
frames are drawn from it, tinted per vertex, so a whole sign is one draw
call, and a chunk's signs a material per sheet (sign_art.gd).
"""
import json
import math
import os
import random
import re
import shutil
import subprocess
import sys
import tempfile
from xml.sax.saxutils import escape

from PIL import Image, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TOOLS_FONTS = os.path.join(ROOT, "tools", "fonts")
OUT = os.path.join(ROOT, "textures", "signs", "art")
CATALOGUE = os.path.join(ROOT, "data", "sign_art.json")
CONFIG = os.path.join(ROOT, "data", "map_config.json")

PX_PER_M = 320
MAX_PX = 768
PAGE_W = 2048
PAD = 16 # px of clear round each face on its sheet (mipmaps blend neighbours)
WHITE_PX = 32 # the opaque white square the posts are drawn from
## Which sheet each group of signs is packed onto. A chunk draws each
## sheet it uses with one material, so a busy street's signs cost a few
## materials, not one each (docs/world_art.md W2).
PAGES = {"Road signs": "road", "Notices": "road", "Letter boards": "boards", "Gas prices": "gas",
         "Shops": "street", "Posters": "street", "Chalkboards": "street",
         "Hand-painted": "yards", "Lawn signs": "yards", "Real estate": "yards"}

SYS = "/usr/share/fonts/truetype/liberation/"
FONTS = {
    "sans": ("Liberation Sans", "bold", os.path.join(TOOLS_FONTS, "LiberationSans-Bold.ttf")),
    "sansr": ("Liberation Sans", "normal", SYS + "LiberationSans-Regular.ttf"),
    "anton": ("Anton", "normal", os.path.join(TOOLS_FONTS, "Anton-Regular.ttf")),
    "bebas": ("Bebas Neue", "normal", os.path.join(TOOLS_FONTS, "BebasNeue-Regular.ttf")),
    "marker": ("Permanent Marker", "normal", os.path.join(TOOLS_FONTS, "PermanentMarker-Regular.ttf")),
    "type": ("Special Elite", "normal", os.path.join(TOOLS_FONTS, "SpecialElite-Regular.ttf")),
    "slab": ("Alfa Slab One", "normal", os.path.join(TOOLS_FONTS, "AlfaSlabOne-Regular.ttf")),
    "serif": ("Liberation Serif", "bold", SYS + "LiberationSerif-Bold.ttf"),
}
_fc = {}


def width(s, font, size, ls=0.0):
    if font not in _fc:
        _fc[font] = ImageFont.truetype(FONTS[font][2], 200)
    return _fc[font].getlength(s) * size / 200.0 + ls * max(0, len(s) - 1)


def T(x, y, s, font="sans", size=40, fill="#000", anchor="middle", maxw=None, ls=0.0, extra=""):
    """One line of text, shrunk to fit maxw."""
    if maxw:
        w = width(s, font, size, ls)
        if w > maxw:
            size = size * maxw / w
            ls = ls * maxw / w
    fam, wt, _ = FONTS[font]
    return (f'<text x="{x:.1f}" y="{y:.1f}" font-family="{fam}" font-weight="{wt}" font-size="{size:.1f}" '
            f'fill="{fill}" text-anchor="{anchor}" letter-spacing="{ls:.1f}" {extra}>{escape(s)}</text>')


def stack(cx, top, rows, maxw, gap=1.18):
    """rows: (text, font, size, fill). Baselines stacked from top."""
    out, y = [], top
    for text, font, size, fill in rows:
        y += size * 0.82
        if text:
            out.append(T(cx, y, text, font, size, fill, maxw=maxw))
        y += size * (gap - 0.82)
    return "\n".join(out), y


def rrect(x, y, w, h, r, fill, stroke=None, sw=0, extra=""):
    s = f' stroke="{stroke}" stroke-width="{sw}"' if stroke else ""
    return f'<rect x="{x}" y="{y}" width="{w}" height="{h}" rx="{r}" fill="{fill}"{s} {extra}/>'


def svg(w, h, body):
    return (f'<svg xmlns="http://www.w3.org/2000/svg" width="{w}" height="{h}" viewBox="0 0 {w} {h}">'
            f'{body}</svg>')


# ---------------------------------------------------------------- the catalogue

SIGNS = []


def sign(group, name, mount, metres, where, base=None):
    """Registers a sign: `mount` is what it stands on (sign_art.gd), `metres`
    its face's width in the world, `where` the spots it can go (sign_spots.gd)."""
    def deco(fn):
        SIGNS.append({"id": fn.__name__, "group": group, "name": name, "mount": mount, "w": metres,
                      "where": where, "base": base, "fn": fn})
        return fn
    return deco


def add(id_, group, name, mount, metres, where, fn, base=None):
    SIGNS.append({"id": id_, "group": group, "name": name, "mount": mount, "w": metres, "where": where,
                  "base": base, "fn": fn})


YEL = "#ffd200"
ORA = "#f47b20"
GRN = "#1f6b45"
BLU = "#1d4f91"
RED = "#c8102e"
INK = "#1b1d1f"
WHITE = "#f7f7f3"


# ---------------------------------------------------------------- road sign parts

def diamond(cx, cy, s, fill, inner=""):
    h = s / 2
    r = s * 0.06
    pts = lambda k: f"M {cx} {cy-h+k} L {cx+h-k} {cy} L {cx} {cy+h-k} L {cx-h+k} {cy} Z"
    return (f'<path d="{pts(0)}" fill="{INK}" stroke="{INK}" stroke-width="{r}" stroke-linejoin="round"/>'
            f'<path d="{pts(s*0.035)}" fill="{fill}" stroke="{fill}" stroke-width="{r*0.6}" stroke-linejoin="round"/>'
            f'<path d="{pts(s*0.062)}" fill="none" stroke="{INK}" stroke-width="{s*0.012}" stroke-linejoin="round"/>' + inner)


def tab(cx, top, w, lines, fill, fg=INK, size=44, border=INK):
    h = len(lines) * size * 1.22 + size * 0.55
    body, _ = stack(cx, top + size * 0.32, [(l, "sans", size, fg) for l in lines], w - 40)
    return (rrect(cx - w / 2, top, w, h, 10, border) + rrect(cx - w / 2 + 5, top + 5, w - 10, h - 10, 7, fill) +
            rrect(cx - w / 2 + 11, top + 11, w - 22, h - 22, 5, "none", fg, 3) + body), top + h


def place(cx, cy, scale, inner):
    return f'<g transform="translate({cx},{cy}) scale({scale})">{inner}</g>'


SYM_POTHOLE = f'''
<path d="M -95 55 L 95 55" stroke="{INK}" stroke-width="7"/>
<path d="M 10 55 Q 35 92 62 55 Z" fill="{INK}"/>
<path d="M 4 55 L -8 66 M 66 55 L 80 64 M 40 80 L 44 92" stroke="{INK}" stroke-width="5" stroke-linecap="round"/>
<g transform="rotate(-9 0 20)">
 <path d="M -82 32 L -78 8 Q -70 0 -48 -2 L -30 -26 Q -24 -32 -10 -32 L 30 -32 Q 42 -32 50 -22 L 64 -4 Q 84 -2 88 10 L 90 32 Z" fill="{INK}"/>
 <circle cx="-48" cy="36" r="17" fill="{INK}" stroke="#ffd200" stroke-width="5"/>
 <circle cx="56" cy="36" r="17" fill="{INK}" stroke="#ffd200" stroke-width="5"/>
</g>
<path d="M -30 -60 l 8 -14 M -6 -66 l 0 -16 M 18 -60 l -8 -14" stroke="{INK}" stroke-width="6" stroke-linecap="round"/>
'''

SYM_FOX = f'''
<path transform="translate(-130,-70)" fill="{INK}" d="
M 8 62 L 34 50 Q 40 44 44 40 L 50 10 L 62 38 L 70 14 L 78 42 Q 92 52 108 56
L 168 54 Q 182 54 190 60 Q 216 36 248 34 Q 262 36 258 48 Q 250 70 214 78 Q 200 82 192 84
L 188 96 L 196 134 L 184 134 L 176 102 L 168 100 L 170 134 L 158 134 L 152 98
L 118 98 L 112 134 L 100 134 L 100 100 L 92 98 L 90 134 L 78 134 L 76 92 Q 66 82 56 76 L 30 70 Z"/>
<path transform="translate(-130,-70)" fill="#ffd200" d="M 236 42 Q 250 40 252 46 Q 246 58 232 60 Q 240 50 236 42 Z"/>
'''

SYM_ROUND = f'''
<g fill="none" stroke="{INK}" stroke-width="18">
 <path d="M 46 -48 A 66 66 0 0 0 -62 -22"/>
 <path d="M -58 32 A 66 66 0 0 0 30 60"/>
 <path d="M 64 22 A 66 66 0 0 0 58 -32"/>
</g>
<g fill="{INK}">
 <path d="M -62 -22 l -24 -6 l 28 34 l 18 -38 Z" transform="translate(4,4)"/>
 <path d="M 30 60 l 18 18 l 8 -44 l -40 10 Z" transform="translate(-4,-4)"/>
 <path d="M 58 -32 l 22 -10 l -46 -12 l 14 40 Z" transform="translate(-2,4)"/>
</g>
'''

SYM_TRACTOR = f'''
<g fill="{INK}">
 <circle cx="-42" cy="38" r="46"/>
 <circle cx="-42" cy="38" r="20" fill="#ffd200"/>
 <circle cx="-42" cy="38" r="8"/>
 <circle cx="62" cy="62" r="24"/>
 <circle cx="62" cy="62" r="9" fill="#ffd200"/>
 <path d="M -20 -8 L 84 -8 L 92 30 L 30 30 L 10 20 Z"/>
 <path d="M -78 -10 L -78 -78 L -6 -78 L -6 -10 Z M -68 -68 L -68 -24 L -16 -24 L -16 -68 Z" fill-rule="evenodd"/>
 <rect x="54" y="-46" width="10" height="40"/>
</g>
'''


def warning_sign(sym=None, text=None, tabs=(), fill=YEL, tab_fill=None):
    s = 520
    cx, cy = 320, 300
    inner = ""
    if sym:
        inner = place(cx, cy + 6, 1.32, sym)
    if text:
        size = 96 if len(text) == 1 else 62
        body, _ = stack(cx, cy - len(text) * size * 0.62, [(t, "sans", size, INK) for t in text], 300)
        inner += body
    parts = [diamond(cx, cy, s, fill, inner)]
    y = cy + s / 2 + 26
    for lines in tabs:
        t, y = tab(cx, y, 470, lines, tab_fill or fill)
        parts.append(t)
        y += 14
    return svg(640, y + 10, "".join(parts))


def plate(w, h, fill=WHITE, border=INK, inner_col=None):
    """A rectangular sign plate with a border line."""
    return (rrect(10, 10, w - 20, h - 20, 18, border) + rrect(17, 17, w - 34, h - 34, 12, fill) +
            rrect(28, 28, w - 56, h - 56, 8, "none", inner_col or border, 5))


def with_tabs(body, w, h, tabs, tab_w=None):
    y = h + 14
    for lines, fill in tabs:
        t, y = tab(w / 2, y, tab_w or (w - 40), lines, fill)
        body += t
        y += 14
    return svg(w, y, body)


# ---------------------------------------------------------------- road signs

@sign("Road signs", "Pothole ahead", "post", 0.75, ["road"])
def pothole():
    return warning_sign(SYM_POTHOLE, tabs=[["SINCE APRIL"]])


@sign("Road signs", "Foxes", "post", 0.75, ["road_edge"])
def foxes():
    return warning_sign(SYM_FOX, tabs=[["PLEASE STOP", "FEEDING THEM"], ["THEY'RE NOT HUNGRY.", "THEY'RE FAMOUS."]])


@sign("Road signs", "Roundabout", "post", 0.75, ["roundabout"])
def roundabout():
    return warning_sign(SYM_ROUND, tabs=[["YIELD TO TRAFFIC", "IN THE CIRCLE"], ["YES, STILL"]])


@sign("Road signs", "Tractors", "post", 0.75, ["road_edge", "farm_road"])
def tractors():
    return warning_sign(SYM_TRACTOR, tabs=[["THEY HAD THE", "ROAD FIRST"]])


@sign("Road signs", "Road work ahead", "post", 0.75, ["road"])
def roadwork():
    return warning_sign(text=["ROAD", "WORK", "AHEAD"], fill=ORA, tabs=[["SEE YOU IN", "NOVEMBER"]])


@sign("Road signs", "Bump", "post", 0.75, ["road"])
def bump():
    return warning_sign(text=["BUMP"], tabs=[["CHEAPER THAN", "FIXING IT"]])


@sign("Road signs", "Uneven pavement", "post", 0.75, ["road"])
def uneven():
    return warning_sign(text=["UNEVEN", "PAVEMENT"], fill=ORA, tabs=[["AND THE REST", "OF IT"]])


@sign("Road signs", "Lane closed", "post", 0.75, ["road_major"])
def lane_closed():
    return warning_sign(text=["LANE", "CLOSED", "AHEAD"], fill=ORA, tabs=[["SINCE THE LAST", "ELECTION"]])


@sign("Road signs", "Local traffic only", "post2", 1.1, ["road"])
def local_only():
    w, h = 640, 400
    body = (rrect(60, 40, 520, 330, 18, INK) + rrect(68, 48, 504, 314, 12, ORA) +
            rrect(80, 60, 480, 290, 8, "none", INK, 5))
    t, _ = stack(320, 84, [("LOCAL", "sans", 76, INK), ("TRAFFIC", "sans", 76, INK), ("ONLY", "sans", 76, INK)], 420)
    return with_tabs(body + t, w, 372, [(["EVERYONE SAYS", "THEY'RE LOCAL"], ORA)], 520)


@sign("Road signs", "Speed limit, work zone", "post", 0.6, ["road_major"])
def max50():
    w = 500
    body = plate(w, 460)
    t = T(250, 110, "MAXIMUM", "sans", 52, INK, maxw=360) + T(250, 370, "50", "sans", 250, INK, ls=-8) + T(250, 420, "km/h", "sans", 34, INK)
    return with_tabs(body + t, w, 460, [(["FINES DOUBLE", "IN WORK ZONES"], WHITE), (["WORK ZONES:", "MAY TO NOVEMBER"], ORA)])


@sign("Road signs", "Weight restrictions", "post", 0.75, ["road_edge", "farm_road"])
def weight():
    w = 640
    t, y = stack(320, 56, [("SEASONAL", "sans", 58, INK), ("WEIGHT", "sans", 58, INK), ("RESTRICTIONS", "sans", 58, INK),
                           ("MARCH 1 – MAY 15", "sans", 46, RED)], 540)
    h = y + 50
    body = plate(w, h)
    return with_tabs(body + t, w, h, [(["THE ROAD", "IS RESTING"], WHITE)])


def guide_sign(rows, footer):
    w, h = 900, 420
    body = rrect(10, 10, 880, 400, 30, GRN) + rrect(24, 24, 852, 372, 20, "none", "#fff", 6)
    t = ""
    for i, (place_, km) in enumerate(rows):
        y = 122 + i * 96
        t += T(70, y, place_, "sans", 76, "#fff", anchor="start", maxw=560) + T(830, y, km, "sans", 76, "#fff", anchor="end")
    t += T(450, 372, footer, "sans", 30, "#d9e8df", ls=3, maxw=740)
    return svg(w, h, body + t)


@sign("Road signs", "Highway guide, east", "post2", 2.4, ["road_major"], base=2.0)
def guide():
    return guide_sign([("Cavendish", "38"), ("Summerside", "62"), ("Toronto", "1620")], "WHERE THE OFFERS COME FROM")


@sign("Road signs", "Highway guide, west", "post2", 2.4, ["road_major"], base=2.0)
def guide_west():
    return guide_sign([("Stratford", "3"), ("Cornwall", "12"), ("Fort McMurray", "5410")], "WHERE THE PAYCHEQUES COME FROM")


@sign("Road signs", "Hospital", "post", 0.75, ["hospital"])
def hospital():
    w = 640
    body = rrect(110, 10, 420, 420, 26, BLU) + rrect(122, 22, 396, 396, 18, "none", "#fff", 6)
    hsym = (rrect(230, 90, 50, 220, 4, "#fff") + rrect(360, 90, 50, 220, 4, "#fff") + rrect(230, 175, 180, 50, 4, "#fff"))
    t = T(320, 380, "EMERGENCY  →", "sans", 44, "#fff", maxw=340)
    tb, y = tab(320, 452, 470, ["BRING A CHARGER"], BLU, "#fff", border="#fff")
    return svg(w, y + 10, body + hsym + t + rrect(130, 452, 380, y - 452, 12, "none", BLU, 6) + tb)


SYM_SERVICES = '''
<g fill="#fff">
 <rect x="-190" y="-60" width="70" height="110" rx="6"/><rect x="-178" y="-48" width="46" height="34" fill="#1d4f91"/>
 <path d="M -120 -30 L -100 -30 L -100 40 Q -100 52 -90 52 Q -80 52 -80 40 L -80 -20" fill="none" stroke="#fff" stroke-width="8"/>
 <rect x="-200" y="50" width="90" height="12"/>
 <rect x="-28" y="-60" width="12" height="122"/><rect x="-46" y="-60" width="8" height="50"/><rect x="-6" y="-60" width="8" height="50"/>
 <rect x="-46" y="-14" width="48" height="12"/>
 <path d="M 30 -60 Q 58 -60 58 -10 L 46 -10 L 46 62 L 34 62 Z"/>
 <rect x="110" y="0" width="110" height="34" rx="4"/><rect x="104" y="-40" width="14" height="102"/><rect x="212" y="20" width="14" height="42"/>
 <circle cx="140" cy="-14" r="14"/>
</g>'''


@sign("Road signs", "Gas, food, lodging", "post", 0.9, ["road_major"])
def services():
    w, h = 640, 400
    body = rrect(10, 10, 620, 380, 24, BLU) + rrect(22, 22, 596, 356, 16, "none", "#fff", 6)
    body += place(300, 160, 1.0, SYM_SERVICES)
    body += T(320, 330, "GAS · FOOD · LODGING", "sans", 50, "#fff", maxw=540)
    tb, y = tab(320, h + 14, 520, ["LODGING: FULL"], BLU, "#fff", border="#fff")
    return svg(w, y + 10, body + tb)


@sign("Road signs", "Two-hour parking", "post", 0.45, ["downtown"])
def parking():
    w = 400
    body = plate(w, 600, WHITE, INK, GRN)
    p = (f'<circle cx="200" cy="140" r="96" fill="none" stroke="{GRN}" stroke-width="16"/>' + T(200, 185, "P", "sans", 136, GRN))
    t, _ = stack(200, 266, [("2 HOUR", "sans", 66, GRN), ("8 AM – 6 PM", "sans", 46, GRN), ("MON – SAT", "sans", 46, GRN)], 320)
    t += T(200, 520, "ENFORCED WITH", "sans", 34, INK, maxw=320) + T(200, 558, "ENTHUSIASM", "sans", 34, INK, maxw=320)
    return svg(w, 600, body + p + t)


@sign("Road signs", "No parking", "post", 0.45, ["downtown"])
def noparking():
    w = 400
    body = plate(w, 600, WHITE, INK, RED)
    p = (T(200, 185, "P", "sans", 136, INK) + f'<circle cx="200" cy="140" r="96" fill="none" stroke="{RED}" stroke-width="16"/>' +
         f'<path d="M 132 72 L 268 208" stroke="{RED}" stroke-width="16"/>')
    t, _ = stack(200, 270, [("ANY TIME", "sans", 60, RED), ("TOW-AWAY", "sans", 50, INK), ("ZONE", "sans", 50, INK)], 320)
    t += T(200, 520, "YES, THE LIFTED", "sans", 36, RED, maxw=320) + T(200, 560, "ONE TOO", "sans", 36, RED, maxw=320)
    return svg(w, 600, body + p + t)


@sign("Road signs", "Snow route", "post", 0.5, ["downtown"])
def snowroute():
    w = 440
    body = rrect(10, 10, 420, 450, 16, INK) + rrect(16, 16, 408, 438, 12, WHITE)
    band = rrect(16, 16, 408, 150, 12, BLU) + rrect(16, 130, 408, 36, 0, BLU)
    flake = "".join(f'<path d="M 80 52 L 80 136" stroke="#fff" stroke-width="9" stroke-linecap="round" transform="rotate({a} 80 94)"/>' for a in (0, 60, 120))
    t = T(260, 116, "SNOW ROUTE", "sans", 60, "#fff", maxw=290)
    t2, _ = stack(220, 194, [("NO PARKING", "sans", 52, INK), ("DURING SNOW", "sans", 44, INK), ("CLEARING", "sans", 44, INK)], 380)
    t2 += T(220, 426, "WE'LL GET TO IT", "sans", 38, BLU, maxw=380)
    return svg(w, 470, body + band + flake + t + t2)


def reg_sign(rows, w=440, border=INK):
    t, y = stack(w / 2, 50, rows, w - 90)
    h = y + 50
    return svg(w, h, plate(w, h, WHITE, INK, border) + t)


@sign("Road signs", "Pay by app", "post", 0.45, ["downtown"])
def payapp():
    return reg_sign([("P", "sans", 110, GRN), ("PAY BY APP", "sans", 54, INK), ("ParkIsle  ·  Zone 4021", "sansr", 30, INK),
                     ("", "sans", 20, INK), ("App down?", "sans", 38, RED), ("Pay anyway.", "sans", 38, RED)])


@sign("Road signs", "Loading zone", "post", 0.45, ["downtown"])
def loading():
    return reg_sign([("LOADING", "sans", 70, INK), ("ZONE", "sans", 70, INK), ("15 MIN  ·  7 AM – 6 PM", "sans", 32, INK),
                     ("", "sans", 24, INK), ("HAZARDS DON'T", "sans", 38, RED), ("MAKE IT LEGAL", "sans", 38, RED)], border=RED)


@sign("Road signs", "No idling", "post", 0.45, ["downtown", "brand:Tim Hardly's"])
def idling():
    return reg_sign([("NO", "sans", 80, GRN), ("IDLING", "sans", 80, GRN), ("Engine off, please.", "sansr", 34, INK),
                     ("", "sans", 30, INK), ("THIS MEANS YOU,", "sans", 34, INK), ("DRIVE-THRU LINE", "sans", 34, INK)], border=GRN)


# ---------------------------------------------------------------- notices

@sign("Notices", "Development notice", "wood2", 2.0, ["lot"], base=0.9)
def devnotice():
    w, h = 900, 560
    body = rrect(0, 0, 900, 560, 6, "#fff", "#c9ccc8", 3) + rrect(0, 0, 900, 110, 6, GRN) + rrect(0, 80, 900, 30, 0, GRN)
    t = T(40, 74, "NOTICE OF DEVELOPMENT", "sans", 58, "#fff", anchor="start", maxw=800)
    rows = [("Proposed:", "Six-storey condominium, 48 units"), ("Units from:", "$649,900"),
            ("Affordable units:", "Under discussion"), ("Heritage house:", "Discussed"),
            ("Public meeting:", "Tuesday, 2:00 p.m."), ("", "(You're at work.)")]
    for i, (k, v) in enumerate(rows):
        y = 180 + i * 62
        t += T(40, y, k, "sans", 36, INK, anchor="start") + T(360, y, v, "sansr", 36, INK, anchor="start", maxw=500)
    t += T(450, 536, "City Planning  ·  Comments by mail only", "sansr", 26, "#555", maxw=800)
    return svg(w, h, body + t)


@sign("Notices", "Future walk-in clinic", "wood2", 2.0, ["lot"], base=0.9)
def clinicsite():
    w, h = 900, 520
    body = rrect(0, 0, 900, 520, 6, "#fff") + rrect(0, 0, 900, 24, 0, BLU) + rrect(0, 480, 900, 40, 0, BLU)
    t, _ = stack(450, 64, [("FUTURE SITE OF THE", "sans", 44, BLU), ("ISLAND 24-HOUR", "sans", 92, INK),
                           ("WALK-IN CLINIC", "sans", 92, INK)], 800)
    t += T(450, 400, "Hours: 9 a.m. to 4 p.m.", "sansr", 50, INK, maxw=780)
    t += T(450, 508, "BUILDING A HEALTHIER ISLAND, ANNOUNCED AGAIN THIS SPRING", "sans", 22, "#fff", ls=2, maxw=820)
    return svg(w, h, body + t)


@sign("Notices", "Infrastructure dollars at work", "post2", 3.0, ["road_major"], base=1.2)
def funding():
    w, h = 1060, 520
    body = rrect(0, 0, 1060, 520, 4, "#fff", "#c9ccc8", 3) + rrect(0, 0, 1060, 140, 4, BLU)
    t, _ = stack(530, 26, [("YOUR INFRASTRUCTURE", "sans", 54, "#fff"), ("DOLLARS AT WORK", "sans", 54, "#fff")], 980)
    t += T(530, 210, "Route 2 Resurfacing  ·  Phase 1 of 1", "sans", 46, INK, maxw=980)
    rows = [("Federal contribution", "$1,200,000"), ("Provincial contribution", "$1,200,000"), ("This sign", "$8,400")]
    for i, (k, v) in enumerate(rows):
        y = 290 + i * 66
        col = RED if i == 2 else INK
        t += T(90, y, k, "sansr", 42, col, anchor="start") + T(970, y, v, "sans", 42, col, anchor="end")
        t += f'<path d="M 90 {y+18} L 970 {y+18}" stroke="#d7dad6" stroke-width="2"/>'
    t += T(530, 496, "Completion: when it's done", "sansr", 28, "#666")
    return svg(w, h, body + t)


@sign("Notices", "Tree removal", "wood2", 1.6, ["lot"], base=0.9)
def treeremoval():
    w, h = 800, 600
    body = rrect(0, 0, 800, 600, 6, "#fff", "#c9ccc8", 3) + rrect(0, 0, 800, 100, 6, ORA) + rrect(0, 70, 800, 30, 0, ORA)
    t = T(400, 70, "PUBLIC NOTICE: TREE REMOVAL", "sans", 50, INK, maxw=740)
    rows = [("Why:", "Road widening"), ("Why widen:", "Traffic"), ("Why traffic:", "The new subdivision"),
            ("Where's that:", "Where the trees were")]
    for i, (k, v) in enumerate(rows):
        y = 190 + i * 88
        t += T(50, y, k, "sans", 42, INK, anchor="start") + T(330, y, v, "sansr", 42, INK, anchor="start", maxw=430)
    t += T(400, 572, "Public Works  ·  Thank you for your patience", "sansr", 26, "#555", maxw=740)
    return svg(w, h, body + t)


def paper(w, h, rot, inner, colour="#fdfdf8", extra=""):
    return svg(w, h, f'<g transform="rotate({rot} {w/2} {h/2})">' + rrect(20, 20, w - 40, h - 40, 2, colour, "#ddd", 2) + inner + "</g>" + extra)


def tear_tabs(phone, y=600, col="#fdfdf8"):
    return "".join(f'<g><rect x="{40+i*56}" y="{y}" width="50" height="116" fill="{col}" stroke="#ccc" stroke-width="1.5"/>'
                   f'<text x="{70+i*56}" y="{y+110}" font-family="Special Elite" font-size="17" fill="#333" transform="rotate(-90 {70+i*56} {y+110})">{phone}</text></g>'
                   for i in range(8))


@sign("Posters", "Have your say", "wall", 0.43, ["poster"], base=1.3)
def consult():
    w, h = 520, 700
    inner = rrect(20, 20, 480, 90, 2, GRN) + T(260, 82, "HAVE YOUR SAY", "sans", 46, "#fff", maxw=400)
    t, _ = stack(260, 140, [("on the new bike lanes", "sansr", 34, INK), ("for Grafton Street", "sansr", 34, INK)], 400)
    t2, _ = stack(260, 270, [("Open house", "sans", 30, INK), ("Thursday, 4 to 6 p.m.", "sansr", 30, INK),
                             ("City Hall, Room 2", "sansr", 30, INK)], 400)
    t3, _ = stack(260, 450, [("Decision made:", "sans", 30, RED), ("March", "sans", 54, RED)], 400)
    return paper(w, h, -1.5, inner + t + t2 + t3 + '<rect x="245" y="30" width="30" height="5" fill="#999"/>')


# ---------------------------------------------------------------- letter boards

def letterboard(header, hcol, hfg, lines, hfont="sans", w=900, lh=78, panel="#f4f4ee", letter=INK, seed=1, frame_col="#5b5247"):
    rnd = random.Random(seed)
    hh = 130
    bh = lh * len(lines) + 40
    x0, y0 = 22, 22
    H = y0 + hh + bh + 22
    frame = rrect(x0 - 18, y0 - 18, w - 2 * x0 + 36, hh + bh + 36, 10, frame_col)
    head = rrect(x0, y0, w - 2 * x0, hh, 4, hcol) + T(w / 2, y0 + hh * 0.68, header, hfont, 70, hfg, maxw=w - 2 * x0 - 60)
    panel_ = rrect(x0, y0 + hh + 10, w - 2 * x0, bh - 10, 2, panel)
    grooves = "".join(f'<path d="M {x0} {y0+hh+10+k*lh/3:.1f} L {w-x0} {y0+hh+10+k*lh/3:.1f}" stroke="#dcdcd3" stroke-width="2"/>'
                      for k in range(1, int((bh - 10) / (lh / 3)) + 1))
    letters = ""
    for i, line in enumerate(lines):
        size = lh * 0.78
        tw = sum(width(c, "sans", size) * 0.9 + 6 for c in line)
        maxw = w - 2 * x0 - 50
        if tw > maxw:
            size *= maxw / tw
            tw = maxw
        x = w / 2 - tw / 2
        base = y0 + hh + 10 + 20 + (i + 1) * lh - lh * 0.16
        for c in line:
            adv = width(c, "sans", size) * 0.9 + 6
            if c != " ":
                rot = rnd.uniform(-1.6, 1.6)
                dy = rnd.uniform(-2.0, 2.0)
                cx = x + adv / 2
                letters += (f'<text x="{cx:.1f}" y="{base+dy:.1f}" font-family="Liberation Sans" font-weight="bold" '
                            f'font-size="{size:.1f}" fill="{letter}" text-anchor="middle" transform="rotate({rot:.2f} {cx:.1f} {base:.1f})">{escape(c)}</text>')
            x += adv
    return svg(w, H, frame + head + panel_ + grooves + letters)


LB = [
    ("legion", "Veterans' hall", ["hall"], ("VETERANS' HALL  ·  BRANCH 9", "#123a6b", "#f2c230",
        ["FISH & CHIPS FRI 5-7", "CRIB TUESDAYS", "ROOF FUND $4,120", "OF $90,000"], "sans")),
    ("rink", "Community rink", ["rink"], ("COMMUNITY RINK", "#2c5a7a", "#fff",
        ["PUBLIC SKATE SUN 1-3", "ICE TIME AVAILABLE", "WEDNESDAYS 6 AM", "ONLY WEDNESDAYS 6 AM"], "sans")),
    ("firehall", "Wee-Woo Brigade fire hall", ["fire_station"], ("WEE-WOO BRIGADE  ·  STATION 3", "#b5482e", "#fff",
        ["CHICKEN BBQ SAT 4 PM", "VOLUNTEERS WANTED", "WE ALSO DO FIRES"], "sans")),
    ("makedo", "Make-Do Lodge", ["brand:Make-Do Lodge"], ("Make-Do Lodge", "#00754a", "#ffd200",
        ["VACANCY", "MONTHLY RATES", "MOSTLY LOCALS NOW"], "slab")),
    ("takeout", "Seasonal takeout", ["takeout"], ("FRIED CLAMS · FISH · CHIPS", "#f2ead2", "#8a3a2e",
        ["OPEN FOR THE SEASON", "CLOSED MONDAYS", "AND TUESDAYS", "AND WHEN IT'S NICE OUT"], "slab")),
    ("bingo", "Bingo hall", ["hall"], ("BINGO", "#f2c230", "#1b1d1f",
        ["WEDNESDAYS 7 PM", "JACKPOT $2,400", "DOORS OPEN 5", "LINE STARTS 4:30"], "anton")),
    ("truckmonth", "Dodgy truck month", ["brand:Dodgy"], ("DODGY", "#c8102e", "#fff",
        ["TRUCK MONTH", "96 MONTHS TO PAY", "YOU'LL BE 61"], "anton")),
    ("novacancy", "Motel, no vacancy", ["motel"], ("MOTEL", "#2c5a7a", "#f2c230",
        ["NO VACANCY", "HOCKEY TOURNAMENT", "KEEP THE HALLWAY", "HOCKEY DOWN"], "slab")),
    ("carwash", "Car wash", ["car_wash"], ("CAR WASH", "#1d4f91", "#fff",
        ["WINTER SALT SPECIAL", "UNDERCARRIAGE $9", "THE ROADS DID THIS"], "anton")),
    ("nursing", "Long-term care", ["nursing_home"], ("LONG-TERM CARE", "#4f8a3a", "#fff",
        ["VISITING 10 - 8", "WAITLIST: 2 YEARS", "BOOK YOUR PARENTS", "NOW"], "sans")),
    ("meeting", "Community hall meeting", ["hall"], ("COMMUNITY HALL", "#8a3a2e", "#fff",
        ["PUBLIC MEETING 7 PM", "THE NEW SUBDIVISION", "DEVELOPER ATTENDING", "BY ZOOM"], "sans")),
    ("church", "Strawberry social", ["church"], ("ALL WELCOME", "#123a6b", "#fff",
        ["SUNDAY 10:30", "STRAWBERRY SOCIAL JULY 9", "OUR LOT IS NOT FOR", "THE DRIVE-THRU LINE"], "serif")),
    ("burnpermit", "Burn permits", ["fire_station"], ("WEE-WOO BRIGADE  ·  STATION 3", "#b5482e", "#fff",
        ["BURN PERMITS REQUIRED", "YES, FOR THE FIRE PIT", "TEST YOUR SMOKE ALARM", "NOT WITH TOAST"], "sans")),
    ("minorhockey", "Minor hockey sign-up", ["rink"], ("COMMUNITY RINK", "#2c5a7a", "#fff",
        ["MINOR HOCKEY SIGN-UP", "FEES $650", "EQUIPMENT $1,400", "GOOD LUCK"], "sans")),
    ("tradeins", "Used car trade-ins", ["dealer"], ("USED CARS", "#1b1d1f", "#f2c230",
        ["TRADE-INS WELCOME", "EVEN THAT ONE", "WE SAW YOU PULL IN"], "anton")),
]
for _i, (_id, _name, _where, (_h, _hc, _hf, _lines, _font)) in enumerate(LB):
    add(_id, "Letter boards", _name, "cabinet", 2.0, _where,
        (lambda h=_h, hc=_hc, hf=_hf, lines=_lines, font=_font, seed=_i: letterboard(h, hc, hf, lines, hfont=font, seed=seed)))


# ---------------------------------------------------------------- chalkboards

CH = "#f4f1e8"
CY = "#f6dc7a"
CP = "#f2a7b4"
CB = "#9fd0e6"
CG = "#b9e0a4"


def chalkboard(lines, seed=1):
    rnd = random.Random(seed)
    w, h = 560, 860
    frame = (f'<path d="M 70 840 L 100 40 L 460 40 L 490 840" fill="none" stroke="#6b4a2e" stroke-width="10"/>' +
             rrect(80, 40, 400, 640, 8, "#7a5434") + rrect(100, 60, 360, 600, 4, "#2a3330"))
    smudge = '<clipPath id="b"><rect x="100" y="60" width="360" height="600"/></clipPath><g clip-path="url(#b)">' + "".join(f'<ellipse cx="{rnd.uniform(140,420):.0f}" cy="{rnd.uniform(100,620):.0f}" rx="{rnd.uniform(60,140):.0f}" '
                     f'ry="{rnd.uniform(20,50):.0f}" fill="#fff" opacity="0.035"/>' for _ in range(7)) + "</g>"
    k = 1.4
    total = sum((s_ * k if t_ == "" else s_ * k * 1.25) for t_, s_, _ in lines)
    t, y = "", 60 + (600 - total) / 2 - 10
    for text, size, col in lines:
        size *= k
        if text == "":
            y += size
            continue
        y += size * 0.95
        rot = rnd.uniform(-2.5, 2.5)
        t += T(280, y, text, "marker", size, col, maxw=330, extra=f'transform="rotate({rot:.1f} 280 {y:.0f})" opacity="0.93"')
        y += size * 0.3
    legs = '<path d="M 70 840 L 90 700 M 490 840 L 470 700" stroke="#6b4a2e" stroke-width="16"/>'
    return svg(w, h, legs + frame + smudge + t)


CHALK = [
    ("oysters", "Oyster bar", ["board:restaurant"], [("OYSTERS", 64, CY), ("$3.50 each", 46, CH), ("", 20, CH), ("shucked to order", 34, CH),
        ("from the bay", 36, CB), ("you can see", 36, CB), ("and can't afford", 36, CP), ("to live on", 36, CP)]),
    ("barber", "Barber", ["board:hairdresser", "board:shop"], [("WALK-INS", 60, CY), ("WELCOME", 60, CY), ("", 30, CH), ("we've already", 38, CH),
        ("heard where you", 38, CH), ("were Saturday", 38, CP)]),
    ("tires", "Tire swaps", ["board:garage"], [("WINTER TIRE", 54, CY), ("SWAPS", 64, CY), ("booking now", 40, CH), ("", 30, CH),
        ("next opening:", 38, CB), ("after the", 42, CH), ("first storm", 46, CP)]),
    ("trivia", "Pub trivia", ["board:bar"], [("TRIVIA", 70, CY), ("TUESDAY 8 PM", 44, CH), ("", 30, CH), ("Question 1:", 40, CB),
        ("Who's your", 50, CH), ("father?", 56, CP)]),
    ("chowder", "Soup of the day", ["board:cafe", "board:restaurant"], [("TODAY'S SOUP", 50, CY), ("Seafood", 46, CH), ("Chowder", 46, CH),
        ("", 30, CH), ("TOMORROW'S SOUP", 44, CB), ("Seafood", 46, CH), ("Chowder", 46, CH)]),
    ("lobstersupper", "Lobster supper", ["board:restaurant"], [("LOBSTER", 62, CY), ("SUPPER", 62, CY), ("", 24, CH),
        ("all-you-can-eat", 38, CH), ("mussels", 44, CB), ("", 14, CH), ("all-you-can-afford", 34, CH), ("lobster", 44, CP)]),
    ("karaoke", "Karaoke night", ["board:bar"], [("KARAOKE", 64, CY), ("THURSDAY 9 PM", 40, CH), ("", 26, CH),
        ("Somebody will sing", 34, CH), ("Barrett's Privateers.", 34, CB), ("", 12, CH), ("It'll be your uncle.", 36, CP)]),
    ("atm", "ATM inside", ["board:convenience"], [("ATM", 76, CY), ("INSIDE", 56, CY), ("Fee: $4.50", 44, CH), ("", 30, CH),
        ("Your bank's fee:", 38, CB), ("also $4.50", 44, CP)]),
    ("inspection", "Inspection stickers", ["board:garage"], [("INSPECTION", 54, CY), ("STICKER DUE?", 48, CH), ("", 30, CH),
        ("Bring it in.", 44, CB), ("We'll find", 46, CP), ("something.", 46, CP)]),
    ("flushot", "Flu shots", ["board:pharmacy"], [("FLU SHOTS", 60, CY), ("TODAY", 52, CY), ("no doctor needed", 36, CH), ("", 30, CH),
        ("the Province", 40, CB), ("is counting", 40, CB), ("on it", 44, CP)]),
    ("fudge", "Potato fudge", ["board:shop", "board:cafe"], [("POTATO", 66, CY), ("FUDGE", 66, CY), ("", 40, CH),
        ("It's real.", 50, CH), ("We're sorry.", 50, CP)]),
]
for _i, (_id, _name, _where, _lines) in enumerate(CHALK):
    add(_id, "Chalkboards", _name, "aframe", 0.6, _where, (lambda lines=_lines, seed=11 + _i: chalkboard(lines, seed)))


# ---------------------------------------------------------------- hand-painted roadside

def plywood(lines, w=760, seed=1, paint_col="#b5482e"):
    rnd = random.Random(seed)
    h_board = sum(s * 1.2 for _, s, _ in lines) + 70
    board = rrect(0, 0, w, h_board, 3, "#d9bd8e")
    patches = "".join(f'<rect x="0" y="{k*h_board/6:.0f}" width="{w}" height="{h_board/6+1:.0f}" fill="#{rnd.choice(["c9ab7a","e2c89c","d4b684"])}" opacity="0.5"/>'
                      for k in range(6))
    knots = "".join(f'<ellipse cx="{rnd.uniform(50,w-50):.0f}" cy="{rnd.uniform(30,h_board-30):.0f}" rx="14" ry="7" fill="#a98652" opacity="0.6"/>' for _ in range(3))
    t, y = "", 10
    for text, size, col in lines:
        y += size * 0.95
        rot = rnd.uniform(-2.0, 2.0)
        t += T(w / 2, y, text, "marker", size, col or paint_col, maxw=w - 80, extra=f'transform="rotate({rot:.1f} {w/2} {y:.0f})"')
        y += size * 0.25
    return svg(w, h_board, board + patches + knots + t)


HAND = [
    ("strawberries", "Strawberries", ["farm"], 760, "#b5482e", [("STRAWBERRIES", 92, None), ("$9 QUART", 70, INK), ("U-PICK $9 QUART", 62, INK), ("YOU PICK", 74, None)]),
    ("potatoes", "Potatoes, honour box", ["farm"], 760, "#b5482e", [("NEW POTATOES", 88, None), ("10 LB  $8", 70, INK), ("HONOUR BOX", 62, INK), ("WE KNOW YOUR CAR", 58, None)]),
    ("yardsale", "Yard sale", ["lawn"], 700, "#2c5a7a", [("YARD SALE", 96, None), ("SAT 7 AM", 72, INK), ("NO EARLY BIRDS", 60, INK), ("THAT MEANS 6:15 TOO", 54, None)]),
    ("firewood", "Firewood", ["farm"], 660, "#1f6b45", [("FIREWOOD", 100, None), ("$140 A CORD", 70, INK), ("DRY", 70, INK), ("ENOUGH", 56, None)]),
    ("hay", "Hay for sale", ["farm"], 720, "#8a3a2e", [("HAY FOR SALE", 90, None), ("SQUARE · ROUND", 64, INK), ("NO TO THE", 60, INK), ("SUBDIVISION", 66, None)]),
    ("eggs", "Fresh eggs", ["farm"], 660, "#1f6b45", [("FRESH EGGS", 92, None), ("$7 DOZEN", 72, INK), ("STILL CHEAPER", 56, INK), ("THAN SOBUYS", 60, None)]),
    ("corn", "Sweet corn", ["farm"], 700, "#b5482e", [("SWEET CORN", 96, None), ("PICKED", 64, INK), ("THIS MORNING", 64, INK), ("SOME MORNING", 54, None)]),
    ("lobster", "Lobster off the boat", ["farm"], 720, "#b5482e", [("LOBSTER", 100, None), ("OFF THE BOAT", 64, INK), ("PRICE: ASK", 62, INK), ("THEN SIT DOWN", 56, None)]),
]
for _i, (_id, _name, _where, _w, _paint, _lines) in enumerate(HAND):
    add(_id, "Hand-painted", _name, "lawn" if "lawn" in _where else "wood2", 1.2, _where,
        (lambda lines=_lines, w=_w, seed=21 + _i, paint=_paint: plywood(lines, w, seed, paint)), base=0.55)


# ---------------------------------------------------------------- lawn signs

def lawn(inner, bg="#fff", w=580, h=380):
    return svg(w, h, rrect(0, 0, w, h, 6, bg) + inner)


@sign("Lawn signs", "Vote Blue", "lawn", 0.6, ["lawn"])
def blue():
    t, _ = stack(290, 50, [("STEADY.", "sans", 110, "#fff"), ("VOTE BLUE", "sans", 76, "#f2c230")], 520)
    t += T(290, 316, "Ask for your premier by name. Ask quickly.", "sansr", 26, "#dce6f2", maxw=520)
    return lawn(t, bg="#1d3f7a")


@sign("Lawn signs", "Vote Red", "lawn", 0.6, ["lawn"])
def red():
    t, _ = stack(290, 50, [("WE'VE", "sans", 96, "#fff"), ("CHANGED.", "sans", 96, "#fff")], 520)
    t += T(290, 300, "VOTE RED", "sans", 50, "#fff") + T(290, 340, "Our cousins haven't.", "sansr", 28, "#f6d0d0")
    return lawn(t, bg="#b31b1b")


@sign("Lawn signs", "Vote Orange", "lawn", 0.6, ["lawn"])
def orange():
    t = (T(290, 120, "VOTE ORANGE", "marker", 84, "#e26a13", maxw=520, extra='transform="rotate(-3 290 120)"') +
         T(290, 220, "one candidate", "marker", 54, INK, maxw=480, extra='transform="rotate(2 290 220)"') +
         T(290, 300, "he moves around", "marker", 48, INK, maxw=480, extra='transform="rotate(-1 290 300)"'))
    return lawn(t, bg="#c9a77a")


@sign("Lawn signs", "Whoever fixes the road", "lawn", 0.6, ["lawn"])
def fixroad():
    t, _ = stack(290, 50, [("PROUD SUPPORTER OF", "sans", 40, INK), ("WHOEVER FIXES", "sans", 82, GRN), ("THE ROAD", "sans", 82, GRN)], 520)
    return lawn(t)


@sign("Lawn signs", "Drive like your kids live here", "lawn", 0.6, ["lawn"])
def kids():
    t, _ = stack(290, 44, [("DRIVE LIKE YOUR", "sans", 58, "#fff"), ("KIDS LIVE HERE", "sans", 58, "#fff")], 520)
    t += T(290, 258, "They do. They're 37.", "sansr", 40, "#ffe7a6", maxw=520) + T(290, 310, "In the basement.", "sansr", 40, "#ffe7a6", maxw=520)
    return lawn(t, bg="#2f7d45")


@sign("Lawn signs", "No to the six-storey", "lawn", 0.6, ["lawn"])
def nosixstorey():
    t, _ = stack(290, 40, [("NO TO THE", "sans", 70, "#fff"), ("SIX-STOREY", "sans", 92, "#fff")], 520)
    t += T(290, 280, "Save our street", "sans", 40, "#fff") + T(290, 330, "(built 2006)", "sansr", 34, "#f6d0d0")
    return lawn(t, bg="#b5482e")


@sign("Lawn signs", "We support our nurses", "lawn", 0.6, ["lawn"])
def nurses():
    t, _ = stack(290, 46, [("WE SUPPORT", "sans", 74, BLU), ("OUR NURSES", "sans", 74, BLU)], 520)
    t += T(290, 300, "Please come back.", "sansr", 48, INK, maxw=500)
    return lawn(t)


@sign("Lawn signs", "Graduation", "lawn", 0.6, ["lawn"])
def grad():
    t, _ = stack(290, 40, [("CONGRATS KAYLEE", "sans", 66, "#f2c230"), ("CLASS OF 2026", "sans", 66, "#fff")], 520)
    t += T(290, 290, "Moving to Calgary Monday", "sansr", 40, "#dce6f2", maxw=520)
    return lawn(t, bg="#14284b")


@sign("Lawn signs", "Not for sale", "lawn", 0.6, ["lawn"])
def notforsale():
    t, _ = stack(290, 44, [("THIS HOUSE IS", "sans", 64, INK), ("NOT FOR SALE", "sans", 78, GRN)], 520)
    t += T(290, 300, "Stop calling.", "sans", 52, RED)
    return lawn(t)


# ---------------------------------------------------------------- real estate

def realty(lines, rider=None, rider_col=RED):
    w, top = 560, 0
    if rider:
        top = 100
    panel = rrect(20, top, 520, 420, 6, "#fff", "#c7c7c2", 2) + rrect(20, top, 520, 80, 6, GRN) + rrect(20, top + 60, 520, 20, 0, GRN)
    t = T(280, top + 58, "ISLAND DREAM HOMES", "sans", 40, "#fff", maxw=480, ls=2)
    body, _ = stack(280, top + 110, lines, 470)
    out = panel + t + body
    if rider:
        out += rrect(40, 0, 480, 70, 4, rider_col) + T(280, 50, rider, "sans", 46, "#fff", maxw=440)
        out += '<path d="M 80 70 L 80 100 M 480 70 L 480 100" stroke="#555" stroke-width="4"/>'
    return svg(w, top + 420, out)


@sign("Real estate", "Sold, sight unseen", "realty", 0.75, ["lawn"])
def sold():
    return realty([("FOR SALE", "sans", 92, INK), ("3 bed bungalow", "sansr", 44, INK), ("$589,000", "sans", 64, GRN),
                   ("902-555-0148", "sansr", 36, "#555")], rider="SOLD · SIGHT UNSEEN")


@sign("Real estate", "For rent", "realty", 0.75, ["lawn"])
def forrent():
    return realty([("FOR RENT", "sans", 92, INK), ("1 bed basement", "sansr", 44, INK), ("$1,950 + power", "sans", 56, RED),
                   ("214 people asked before you", "sansr", 32, "#555")])


@sign("Real estate", "Open house", "realty", 0.75, ["lawn"])
def openhouse():
    return realty([("OPEN HOUSE", "sans", 80, INK), ("Sunday 2 – 4", "sansr", 48, INK), ("", "sans", 10, INK),
                   ("Bring your parents", "sans", 48, GRN)], rider="TODAY", rider_col=GRN)


@sign("Real estate", "Building lot", "realty", 0.75, ["lot", "farm"])
def buildinglot():
    return realty([("BUILDING LOT", "sans", 72, INK), ("0.4 acre", "sansr", 44, INK), ("$289,000", "sans", 64, GRN),
                   ("Potato field until May", "sansr", 34, "#555")])


@sign("Real estate", "Studio for rent", "realty", 0.75, ["lawn"])
def studio():
    return realty([("FOR RENT", "sans", 92, INK), ("Studio, furnished", "sansr", 44, INK), ("$1,650", "sans", 64, RED),
                   ("Furnished: a bed", "sansr", 34, "#555")])


@sign("Real estate", "Coming soon, condos", "post2", 2.6, ["lot"], base=1.0)
def condos():
    w, h = 1000, 560
    body = rrect(0, 0, w, h, 4, "#f2efe6") + rrect(0, 0, w, 90, 4, GRN) + T(500, 64, "COMING SOON", "sans", 56, "#fff", ls=6)
    t, _ = stack(500, 130, [("48 LUXURY", "sans", 84, INK), ("CONDOMINIUMS", "sans", 84, INK), ("From the low $600s", "sansr", 52, GRN)], 900)
    t += T(500, 470, "Low is relative.", "sans", 38, RED) + T(500, 530, "ISLAND DREAM HOMES", "sans", 30, GRN, ls=3)
    return svg(w, h, body + t)


# ---------------------------------------------------------------- shops

def gas_prices(brand, bg, fg, footer, regular, diesel):
    w, h = 540, 690
    font = "slab" if len(brand) < 9 else "sans"
    top = rrect(0, 0, 540, 190, 14, bg, "#ccc" if bg.lower() in ("#ffffff", "#fff") else None, 3) + T(270, 130, brand, font, 120, fg, maxw=480)
    panel = rrect(0, 200, 540, 330, 10, "#1b1d1f")
    t = ""
    for i, (k, v) in enumerate([("REGULAR", regular), ("DIESEL", diesel)]):
        y = 310 + i * 150
        t += T(40, y - 62, k, "sans", 30, "#fff", anchor="start")
        t += T(500, y + 52, v, "bebas", 130, "#ff5a36", anchor="end", ls=6)
    foot = rrect(0, 540, 540, 150, 10, bg if bg.lower() not in ("#ffffff", "#fff") else "#1b1d1f")
    fcol = fg if bg.lower() not in ("#ffffff", "#fff") else "#fff"
    f, _ = stack(270, 560, [(footer[0], "sans", 40, fcol), (footer[1], "sans", 40, fcol)], 500)
    return svg(w, h, top + panel + t + foot + f)


GAS_FOOT = [("NEW PRICES FRIDAY", "LINE STARTS THURSDAY"), ("PRICES SET BY", "THE COMMISSION"), ("CHEAPEST IN TOWN", "BY A TENTH OF A CENT")]


def _gas_brands():
    cfg = json.load(open(CONFIG))
    out = []
    for k, v in cfg.get("brands", {}).items():
        if isinstance(v, dict) and v.get("kind") == "gas":
            out.append((k, v.get("sign_colour", "#ffffff"), v.get("sign_text", "#000000")))
    return out


for _i, (_b, _bg, _fg) in enumerate(_gas_brands()):
    _slug = re.sub(r"[^a-z]+", "_", _b.lower()).strip("_")
    _reg = 175.9 + (_i * 0.7) % 3.0
    add("gas_" + _slug, "Gas prices", _b + " prices", "pylon", 1.8, ["brand:" + _b],
        (lambda b=_b, bg=_bg, fg=_fg, foot=GAS_FOOT[_i % 3], reg=_reg: gas_prices(b, bg, fg, foot, f"{reg:.1f}", f"{reg + 20.0:.1f}")),
        base=2.2)


@sign("Shops", "Tim Hardly's drive-thru", "pylon", 1.3, ["brand:Tim Hardly's"], base=1.0)
def timhardly():
    w, h = 480, 560
    head = rrect(0, 0, 480, 160, 12, "#a6192e") + T(240, 80, "Tim Hardly's", "serif", 68, "#fff", maxw=420) + T(240, 132, "close enough", "sansr", 30, "#f3d4d8")
    panel = rrect(0, 170, 480, 380, 12, "#fff", "#ccc", 2)
    t, _ = stack(240, 200, [("DRIVE-THRU", "sans", 60, "#a6192e"), ("WAIT FROM HERE", "sans", 34, INK), ("9 MIN", "sans", 76, INK),
                            ("FROM RIVERSIDE DRIVE", "sans", 30, INK), ("22 MIN", "sans", 56, INK)], 420)
    return svg(w, h, head + panel + t)


def banner(lines, bg, w=1060, h=320):
    grom = "".join(f'<circle cx="{x}" cy="{y}" r="10" fill="#ddd" stroke="#888" stroke-width="3"/>' for x in (26, w - 26) for y in (26, h - 26))
    t, _ = stack(w / 2, 40, lines, w - 120)
    return svg(w, h, rrect(0, 0, w, h, 4, bg) + grom + t)


@sign("Shops", "Closing sale banner", "wall", 3.0, ["shopfront"], base=3.0)
def closing():
    return banner([("CLOSING SALE", "anton", 130, "#fff"), ("EVERYTHING MUST GO", "sans", 60, "#ffd200"),
                   ("Lease not renewed  ·  Condos coming 2027", "sansr", 38, "#fff")], "#c8102e")


@sign("Shops", "Under new management", "wall", 2.6, ["shopfront"], base=3.0)
def newmgmt():
    return banner([("UNDER NEW", "anton", 110, "#1b1d1f"), ("MANAGEMENT", "anton", 110, "#1b1d1f"), ("Same cousin", "sansr", 46, "#1b1d1f")],
                  "#f2c230", h=360)


@sign("Shops", "Pothole damage", "wall", 2.6, ["garage_wall"], base=3.0)
def potholerepair():
    return banner([("POTHOLE DAMAGE?", "anton", 100, "#fff"), ("Rims  ·  Tires  ·  Alignment", "sans", 50, "#fff"),
                   ("Busy season: always", "sansr", 44, "#f2c230")], "#1d4f91")


@sign("Shops", "Walk-in clinic door", "wall", 0.95, ["pharmacy_wall"], base=0.0)
def walkin():
    w, h = 600, 820
    door = rrect(0, 0, 600, 820, 6, "#4a5a5f") + rrect(30, 30, 540, 760, 4, "#2b3a40")
    glare = '<path d="M 40 40 L 240 40 L 100 780 L 40 780 Z" fill="#fff" opacity="0.05"/>'
    t, _ = stack(300, 120, [("WALK-IN", "sans", 80, "#fff"), ("CLINIC", "sans", 80, "#fff")], 420)
    t2 = ""
    for i, (k, v) in enumerate([("Opens", "9:00 a.m."), ("Full by", "9:04 a.m."), ("Line starts", "7:30 a.m.")]):
        y = 400 + i * 70
        t2 += T(110, y, k, "sansr", 38, "#e8eef0", anchor="start") + T(490, y, v, "sans", 38, "#fff", anchor="end")
    t2 += T(300, 680, "Family doctors:", "sansr", 30, "#e8eef0") + T(300, 720, "not accepting new patients", "sansr", 30, "#e8eef0", maxw=440)
    handle = rrect(50, 360, 16, 160, 6, "#9aa3a6")
    return svg(w, h, door + glare + t + t2 + handle)


@sign("Shops", "Dodgy 0% financing", "banner2", 3.0, ["brand:Dodgy"], base=0.9)
def financing():
    w, h = 1060, 340
    ban = rrect(0, 0, w, h, 4, "#fff", "#ccc", 2) + rrect(0, 0, w, 40, 0, "#c8102e") + rrect(0, 300, w, 40, 0, "#c8102e")
    grom = "".join(f'<circle cx="{x}" cy="{y}" r="10" fill="#ddd" stroke="#888" stroke-width="3"/>' for x in (26, w - 26) for y in (20, 320))
    t = T(530, 190, "0% FINANCING*", "anton", 150, "#c8102e", maxw=960, ls=2)
    t += T(530, 270, "*On approved credit. Nobody has been approved.", "sansr", 36, INK, maxw=900)
    return svg(w, h, ban + grom + t)


def window_poster(head, head_bg, head_fg, rows, foot=None, w=620, bg="#fff", hfont="anton", hsize=130):
    t, y = stack(w / 2, 250, rows, w - 70)
    h = max(y + 50, w * 1.2) + (70 if foot else 0)
    p = rrect(0, 0, w, h, 4, bg) + rrect(0, 0, w, 210, 4, head_bg) + T(w / 2, 160, head, hfont, hsize, head_fg, ls=4, maxw=w - 60)
    if foot:
        t += T(w / 2, h - 40, foot[0], foot[1], 46, foot[2])
    return svg(w, h, p + t)


@sign("Shops", "Maple Tire flyer sale", "wall", 0.9, ["brand:Maple Tire"], base=1.0)
def mapletire():
    return window_poster("SALE", "#d6001c", "#fff", [("ENDS SUNDAY", "sans", 76, INK), ("", "sans", 30, INK), ("NEXT SALE", "sans", 54, "#d6001c"),
                         ("STARTS SUNDAY", "sans", 54, "#d6001c")], ("Maple Tire", "slab", "#d6001c"))


@sign("Shops", "Tim Hardly's now hiring", "wall", 0.9, ["brand:Tim Hardly's"], base=1.0)
def timhiring():
    return window_poster("NOW HIRING", "#a6192e", "#fff", [("$16.50 an hour", "sans", 60, INK), ("", "sans", 30, INK),
                         ("Rent nearby:", "sansr", 48, INK), ("$1,950", "sans", 64, "#a6192e"), ("Do the math.", "sans", 50, INK)],
                         ("Tim Hardly's", "serif", "#a6192e"), hsize=100)


@sign("Shops", "Local potatoes", "wall", 0.9, ["grocery_wall"], base=1.0)
def grocerypotatoes():
    return window_poster("LOCAL", "#4f8a3a", "#fff", [("POTATOES", "anton", 96, INK), ("10 lb $8.99", "sans", 64, "#b5482e"), ("", "sans", 30, INK),
                         ("The farm stand", "sansr", 44, INK), ("down the road: $8", "sansr", 44, INK)])


@sign("Shops", "Mortgage rates", "wall", 0.9, ["bank_wall"], base=1.0)
def bankrates():
    return window_poster("MORTGAGE", "#123a6b", "#fff", [("RATES", "anton", 110, "#123a6b"), ("Ask us.", "sans", 64, INK), ("", "sans", 50, INK),
                         ("Sit down first.", "sansr", 54, INK)], hsize=110)


@sign("Shops", "Lotto Most", "wall", 0.9, ["convenience_wall"], base=1.0)
def lotto():
    return window_poster("LOTTO MOST", "#5a2d82", "#f2c230", [("$70 MILLION", "anton", 96, "#5a2d82"), ("", "sans", 30, INK),
                         ("Enough for a house", "sansr", 44, INK), ("in Charlottetown.", "sansr", 44, INK), ("Probably.", "sans", 50, INK)], hsize=100)


@sign("Shops", "Closed for the season", "wall", 0.9, ["takeout_wall"], base=1.0)
def closedseason():
    return window_poster("CLOSED", "#2c5a7a", "#fff", [("FOR THE SEASON", "sans", 56, INK), ("", "sans", 30, INK),
                         ("See you May 24.", "sansr", 54, INK), ("That's the plan.", "sans", 50, "#b5482e")])


# ---------------------------------------------------------------- posters

@sign("Posters", "Missing cat", "wall", 0.43, ["poster"], base=1.3)
def cat():
    w, h = 520, 740
    tape = '<rect x="210" y="4" width="100" height="34" fill="#f1e9c8" opacity="0.85" transform="rotate(-4 260 21)"/>'
    t = T(260, 100, "MISSING CAT", "sans", 66, INK, maxw=420)
    photo = rrect(110, 130, 300, 230, 2, "#cfd4d6")
    catsym = ('<g fill="#2a2a2a"><ellipse cx="260" cy="300" rx="70" ry="52"/><circle cx="260" cy="216" r="40"/>'
              '<path d="M 228 194 L 232 160 L 252 184 Z M 292 194 L 288 160 L 268 184 Z"/>'
              '<path d="M 324 320 Q 380 310 372 250" stroke="#2a2a2a" stroke-width="14" fill="none" stroke-linecap="round"/></g>')
    t2, _ = stack(260, 390, [("Answers to \"Buster\"", "type", 36, INK), ("He doesn't, actually.", "type", 36, INK),
                             ("Last seen on Kinbook", "type", 36, RED)], 420)
    return paper(w, h, 1.2, t + photo + catsym + t2 + tear_tabs("902-555-0177"), extra=tape)


@sign("Posters", "Room for rent", "wall", 0.43, ["poster", "grocery_wall"], base=1.3)
def room():
    w, h = 520, 740
    pin = '<circle cx="260" cy="34" r="12" fill="#c8102e"/>'
    t, _ = stack(260, 56, [("ROOM FOR RENT", "sans", 56, INK), ("$1,100 all in", "type", 46, INK)], 420)
    rows = ["Shared kitchen", "Shared bathroom", "Shared with the landlord", "Parking: no.", "The boat is."]
    t2, _ = stack(260, 230, [(r, "type", 36, RED if i == 4 else INK) for i, r in enumerate(rows)], 420)
    return paper(w, h, -1.0, t + t2 + tear_tabs("902-555-0102", col="#fffdf2"), colour="#fffdf2", extra=pin)


@sign("Posters", "Kitchen party", "wall", 0.43, ["poster"], base=1.3)
def kitchen():
    w, h = 520, 740
    g = rrect(20, 20, 480, 700, 2, "#f2d27a")
    t = T(260, 130, "KITCHEN", "slab", 92, "#8a3a2e", maxw=420) + T(260, 230, "PARTY", "slab", 104, "#8a3a2e", maxw=420)
    t2, _ = stack(260, 280, [("Saturday 8 p.m.", "sans", 40, INK), ("Parish Hall", "sans", 40, INK), ("Bring a dish", "sansr", 36, INK),
                             ("Bring a fiddle", "sansr", 36, INK), ("Everyone's related.", "sans", 38, "#8a3a2e"), ("Behave.", "sans", 52, "#8a3a2e")], 420)
    return svg(w, h, g + t + t2)


@sign("Posters", "Lost wedding ring", "wall", 0.43, ["poster"], base=1.3)
def ring():
    w, h = 520, 740
    t, _ = stack(260, 60, [("LOST:", "sans", 70, RED), ("WEDDING RING", "sans", 60, INK)], 420)
    t2, _ = stack(260, 250, [("Victoria Park,", "type", 38, INK), ("Saturday night.", "type", 38, INK), ("", "type", 30, INK),
                             ("Reward.", "type", 44, INK), ("Call Dale.", "type", 44, INK), ("Not the house phone.", "type", 38, RED)], 420)
    tape = '<rect x="210" y="4" width="100" height="34" fill="#f1e9c8" opacity="0.85" transform="rotate(3 260 21)"/>'
    return paper(w, h, -0.8, t + t2 + tear_tabs("902-555-0163"), extra=tape)


@sign("Posters", "Daycare spaces", "wall", 0.43, ["poster"], base=1.3)
def daycare():
    w, h = 520, 740
    g = rrect(20, 20, 480, 700, 2, "#eaf3fb")
    t, _ = stack(260, 70, [("DAYCARE", "slab", 84, BLU), ("SPACES", "slab", 84, BLU), ("", "sans", 30, INK),
                           ("Register now", "sans", 50, INK), ("for", "sansr", 44, INK), ("September 2029", "sans", 54, RED)], 420)
    t += T(260, 640, "Twenty-four spaces  ·  Waitlist 310", "sansr", 26, INK, maxw=420)
    return svg(w, h, g + t)


# ---------------------------------------------------------------- render

def fonts_conf(tmp):
    conf = os.path.join(tmp, "fonts.conf")
    open(conf, "w").write(f'<?xml version="1.0"?><!DOCTYPE fontconfig SYSTEM "fonts.dtd"><fontconfig>'
                          f'<dir>{TOOLS_FONTS}</dir><dir>/usr/share/fonts</dir><cachedir>{tmp}/cache</cachedir></fontconfig>')
    return conf


def main():
    sheet = None
    if "--sheet" in sys.argv:
        sheet = sys.argv[sys.argv.index("--sheet") + 1]
    os.makedirs(OUT, exist_ok=True)
    tmp = tempfile.mkdtemp(prefix="signart")
    env = dict(os.environ, FONTCONFIG_FILE=fonts_conf(tmp))
    actions = []
    jobs = []
    for s in SIGNS:
        src = s["fn"]()
        sw, sh = map(float, re.search(r'width="([\d.]+)" height="([\d.]+)"', src).groups())
        # The face in pixels: about PX_PER_M a metre, at most MAX_PX.
        k = min(PX_PER_M * s["w"] / sw, MAX_PX / max(sw, sh))
        p = os.path.join(tmp, s["id"] + ".svg")
        open(p, "w").write(src)
        png = os.path.join(tmp, s["id"] + ".png")
        actions.append(f"file-open:{p};export-filename:{png};export-width:{max(4, round(sw * k))};export-do;file-close")
        jobs.append((s, png))
    subprocess.run(["inkscape", "--actions=" + ";".join(actions)], check=True, capture_output=True, env=env)
    cat = {"_comment": "Drawn by tools/make_sign_art.py: don't edit by hand. w, h: the face in metres; base: its bottom above the "
           "ground; page: the sheet it's on (textures/signs/art/<page>.png); uv: its face there (left, top, right, bottom); "
           "white: the sheet's white square the posts are drawn from; where: the spots it goes (scripts/world/sign_spots.gd)."}
    seen = set()
    faces = {}
    for s, png in jobs:
        assert s["id"] not in seen, s["id"]
        seen.add(s["id"])
        faces[s["id"]] = Image.open(png).convert("RGBA")
    # Shelf-pack each sheet, tallest first, the white square first of all.
    sheets = {}
    for page in sorted(set(PAGES.values())):
        items = [(s["id"], faces[s["id"]]) for s, _ in jobs if PAGES[s["group"]] == page]
        items.sort(key=lambda it: (-it[1].size[1], it[0]))
        items.insert(0, ("_white", Image.new("RGBA", (WHITE_PX, WHITE_PX), (255, 255, 255, 255))))
        x = y = shelf = 0
        spots = {}
        for id_, im in items:
            w, h = im.size[0] + PAD * 2, im.size[1] + PAD * 2
            if x + w > PAGE_W:
                x, y, shelf = 0, y + shelf, 0
            spots[id_] = (x + PAD, y + PAD)
            x += w
            shelf = max(shelf, h)
        H = (y + shelf + 3) // 4 * 4
        img = Image.new("RGBA", (PAGE_W, H), (255, 255, 255, 0))
        for id_, im in items:
            img.paste(im, spots[id_])
        img.save(os.path.join(OUT, page + ".png"), optimize=True)
        imp = os.path.join(OUT, page + ".png.import")
        if not os.path.exists(imp):
            open(imp, "w").write(IMPORT)
        wx, wy = spots["_white"]
        sheets[page] = {"size": (PAGE_W, H), "spots": spots, "white": [round((wx + WHITE_PX / 2) / PAGE_W, 5), round((wy + WHITE_PX / 2) / H, 5)]}
        print(f"{page}.png  {PAGE_W} x {H}  {len(items) - 1} signs")
    for s, _ in jobs:
        page = PAGES[s["group"]]
        sh = sheets[page]
        fw, fh = faces[s["id"]].size
        x, y = sh["spots"][s["id"]]
        W, H = sh["size"]
        cat[s["id"]] = {
            "name": s["name"], "group": s["group"], "mount": s["mount"], "where": s["where"],
            "w": round(s["w"], 3), "h": round(s["w"] * fh / fw, 3),
            "base": s["base"] if s["base"] is not None else {"post": 1.5, "post2": 1.5, "lawn": 0.25, "realty": 0.55,
                                                             "aframe": 0.0, "cabinet": 1.0, "pylon": 2.0, "wood2": 0.9,
                                                             "wall": 1.3, "banner2": 0.9}[s["mount"]],
            "page": page,
            "uv": [round(x / W, 5), round(y / H, 5), round((x + fw) / W, 5), round((y + fh) / H, 5)],
            "white": sh["white"],
        }
    pages = set(PAGES.values())
    for f in os.listdir(OUT):
        stem = f.split(".")[0]
        if stem not in pages:
            os.remove(os.path.join(OUT, f))
    json.dump(cat, open(CATALOGUE, "w"), indent=1, ensure_ascii=False)
    open(CATALOGUE, "a").write("\n")
    print(len(seen), "signs in", OUT)
    if sheet:
        os.makedirs(os.path.join(sheet, "png"), exist_ok=True)
        rows = []
        for i, (s, png) in enumerate(jobs, 1):
            shutil.copy(png, os.path.join(sheet, "png", s["id"] + ".png"))
            w, h = Image.open(png).size
            rows.append([i, s["group"], s["name"], ", ".join(s["where"]), "png/" + s["id"] + ".png", w, h])
        json.dump(rows, open(os.path.join(sheet, "rows.json"), "w"), ensure_ascii=False)
    shutil.rmtree(tmp)


IMPORT = """[remap]

importer="texture"
type="CompressedTexture2D"

[params]

compress/mode=2
compress/high_quality=false
compress/lossy_quality=0.7
compress/hdr_compression=1
compress/normal_map=0
compress/channel_pack=0
mipmaps/generate=true
mipmaps/limit=-1
roughness/mode=0
process/fix_alpha_border=true
process/premult_alpha=false
process/size_limit=0
detect_3d/compress_to=0
"""

if __name__ == "__main__":
    main()
