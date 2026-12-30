#!/usr/bin/env python3
"""Draw Trans-Canada Auto's branding: the wordmark, the loading screens, the
game icon and the itch.io page images.

The look is a loving send-up of the big crime-sandbox games. Each map is an
edition, titled the way their editions are, with the edition's name the
big thing; ours is stamped on a licence plate: green on white like the
Island's, "TRANS-CANADA AUTO" where the province goes, "SAND BAR" in the
middle, a made-up province along the bottom, and TCA on the renewal
sticker.

The loading screens keep that series' loading-screen grammar, so the riff
reads at a glance: tilted, overlapping pieces on a dark ground, the plate
as the centrepiece, a tall poster, and big captions in boxes. The pieces
are the tourist office's (docs/style.md, "the brochure, honestly"): glossy
prints, postcards, a clipping from the visitor guide, a corner of the
visitor map, a rack card from the stand, or the guide itself lying open,
all of the game's own screenshots (branding/screens/) in its own light,
under its own blue sky, never inked or halftoned. Brochure headings in
plate green play it straight; the gold caption under each is the honest
line (docs/voice.md). Colours are the palette in docs/style.md.

Everything is drawn from the screenshots, shapes, the free fonts in
tools/fonts/ and the map data (data/elevation.bin for the water,
data/city/roads.geojson for the streets), so it can be changed and
redrawn any time. The screenshots are retaken from the spots in SPOTS
below with tools/shot.sh (--spots prints the command). Run from the
repository root:

    python3 tools/make_branding.py          (everything)
    python3 tools/make_branding.py --itch   (just the itch.io images)
    python3 tools/make_branding.py --facebook  (just the Facebook group images)
    python3 tools/make_branding.py --no-boards  (all but the billboards in town)
    python3 tools/make_branding.py --spots  (the shot.sh line for branding/screens/)

Needs Pillow and NumPy. Writes:
    branding/logo.png             the series name and leaf on their own, transparent
    branding/logo_edition.png     the edition logo, transparent
    branding/title.png            the edition logo for the title menu, transparent
    branding/icon.png             the game's window icon, 256 x 256
    branding/splash.png           the boot splash: the first loading screen
    branding/loading/NN.jpg       the loading screens, 1920 x 1080, shown in turn
    branding/itch/cover.png       itch.io cover image, 630 x 500
    branding/itch/banner.png      itch.io page banner, 960 x 300
    branding/itch/background.png  itch.io page background, 1920 x 1080
    textures/ads/sandbar_bb_*.png the Sand Bar Tourism Board's billboards, 1536 x 480
    branding/facebook/cover.png   Facebook group cover, 1640 x 856
    branding/facebook/NN-*.png    Facebook group posts, 1080 x 1080
    branding/facebook/page_cover.png    Facebook page cover, 1640 x 624
    branding/facebook/page_profile.png  Facebook page profile picture, 720 x 720 (shown in a circle)
    branding/facebook/page_profile_plate.png  the same with the plate, for a second choice
"""

import os
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "branding")
SCREENS = os.path.join(OUT, "screens")
ADS = os.path.join(ROOT, "textures", "ads")
FONTS = os.path.join(ROOT, "tools", "fonts")

WHITE = (255, 255, 255)
BLACK = (0, 0, 0)
LEAF_RED = (213, 43, 30)

# The Canadian maple leaf (as in make_flags.py), right half from the top point
# down to the stem on a 100 x 100 box, mirrored for the left half.
LEAF_RIGHT = [(50, 0), (57, 13), (65, 9), (62, 36), (74, 22), (77, 30), (90, 27), (86, 41),
              (93, 45), (72, 62), (75, 71), (54, 68), (55, 92)]
LEAF = LEAF_RIGHT + [(100 - x, y) for x, y in reversed(LEAF_RIGHT[1:])]


def font(name, size):
    files = {"anton": "Anton-Regular.ttf",
             "bebas": "BebasNeue-Regular.ttf", "plate": "Graduate-Regular.ttf"}
    return ImageFont.truetype(os.path.join(FONTS, files[name]), int(size))


# ---------------------------------------------------------------- helpers

def _shadow(layer, off, blur, alpha=170):
    """A soft drop shadow of an RGBA layer, the same size as it."""
    a = layer.split()[3].point(lambda v: v * alpha // 255)
    sh = Image.new("RGBA", layer.size, BLACK + (0,))
    sh.putalpha(a)
    sh = sh.filter(ImageFilter.GaussianBlur(blur))
    out = Image.new("RGBA", layer.size, (0, 0, 0, 0))
    out.paste(sh, off, sh)
    return out


def _with_shadow(img, layer, off, blur, alpha=170):
    img.alpha_composite(_shadow(layer, off, blur, alpha))
    img.alpha_composite(layer)


def _outlined(layer, widths, colours):
    """An RGBA layer given solid outlines, innermost first (widths in px)."""
    a = layer.split()[3]
    out = Image.new("RGBA", layer.size, (0, 0, 0, 0))
    masks = []
    total = 0
    for w in widths:
        total += w
        # grow the shape by blurring and cutting off low: round, and fast
        grown = a.filter(ImageFilter.GaussianBlur(total / 2)).point(lambda v: 255 if v > 8 else 0)
        masks.append(grown.filter(ImageFilter.GaussianBlur(0.8)))
    for m, c in reversed(list(zip(masks, colours))):
        out.paste(Image.new("RGBA", layer.size, c + (255,)), (0, 0), m)
    out.alpha_composite(layer)
    return out


def _ramp(t, stops):
    for (t0, c0), (t1, c1) in zip(stops, stops[1:]):
        if t <= t1:
            k = (t - t0) / max(1e-6, t1 - t0)
            return tuple(int(c0[i] + (c1[i] - c0[i]) * k) for i in range(3))
    return stops[-1][1]


def _fill(img, w, h, focus=(0.5, 0.5)):
    """Scale and crop an image to fill w x h, keeping the focus point in view."""
    s = max(w / img.width, h / img.height)
    img = img.resize((int(img.width * s + 0.5), int(img.height * s + 0.5)), Image.LANCZOS)
    x = int((img.width - w) * focus[0])
    y = int((img.height - h) * focus[1])
    return img.crop((x, y, x + w, y + h))


# ---------------------------------------------------------------- wordmark

def _leaf_layer(size, x, y, s, fill=LEAF_RED, line=WHITE, line_w=0.09, outer=BLACK, outer_w=0.16):
    """A maple leaf s pixels across at (x, y), with a white then black edge."""
    layer = Image.new("RGBA", size, (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    pts = [(x + px / 100 * s, y + py / 100 * s) for px, py in LEAF]
    if outer_w:
        d.line(pts + [pts[0]], fill=outer, width=int(s * outer_w), joint="curve")
        d.polygon(pts, fill=outer)
    if line_w:
        d.line(pts + [pts[0]], fill=line, width=int(s * line_w), joint="curve")
    d.polygon(pts, fill=fill)
    return layer


# The edition this build is, stamped on its licence plate: the name big in
# the middle, and a made-up province along the bottom (same as the
# businesses in town, nothing real). A new map is a new edition, on its own
# plate: change these and redraw.
EDITION = "SAND BAR"
EDITION_LINE = "PRINCE EDDIE ISLAND"
# The plate's ink: the Island's plates are green on white.
PLATE_INK = (0, 104, 62)
PLATE_WHITE = (247, 247, 242)

_LOGOS = {}


def _text_mask(text, f, spacing=0):
    """White-on-black mask of text, cropped tight; spacing adds letter space."""
    d = ImageDraw.Draw(Image.new("L", (1, 1)))
    widths = [d.textlength(c, font=f) for c in text]
    w = int(sum(widths) + spacing * len(text)) + 60
    h = d.textbbox((0, 0), text, font=f)[3] + 60
    mk = Image.new("L", (w, h), 0)
    md = ImageDraw.Draw(mk)
    if spacing:
        x = 30
        for c, cw in zip(text, widths):
            md.text((x, 30), c, font=f, fill=255)
            x += cw + spacing
    else:
        md.text((30, 30), text, font=f, fill=255)
    return mk.crop(mk.getbbox())


def _pad(layer, p):
    out = Image.new("RGBA", (layer.width + 2 * p, layer.height + 2 * p), (0, 0, 0, 0))
    out.alpha_composite(layer, (p, p))
    return out


def _stack(layers, gap=0):
    """Layers one under the other, centred."""
    w = max(l.width for l in layers)
    h = sum(l.height for l in layers) + gap * (len(layers) - 1)
    out = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    y = 0
    for l in layers:
        out.alpha_composite(l, ((w - l.width) // 2, y))
        y += l.height + gap
    return out


def _series_name(size):
    """'trans-canada auto' in white lowercase with a black edge. The T, C and A
    are maple-leaf red: TCA, if you're looking for it."""
    f = font("anton", size)
    text = "trans-canada auto"
    d = ImageDraw.Draw(Image.new("L", (1, 1)))
    w = int(d.textlength(text, font=f)) + 60
    h = d.textbbox((0, 0), text, font=f)[3] + 60
    layer = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    ld = ImageDraw.Draw(layer)
    ld.text((30, 30), text, font=f, fill=WHITE)
    for i in (0, text.index("canada"), text.index("auto")):
        ld.text((30 + d.textlength(text[:i], font=f), 30), text[i], font=f, fill=LEAF_RED)
    layer = layer.crop(layer.getbbox())
    return _outlined(_pad(layer, int(size * 0.12)), [int(size * 0.075)], [BLACK])


def _draw_logo(edition):
    """The logo. For an edition, its licence plate: the series name where the
    province goes, the edition's name stamped big, the made-up province
    along the bottom. With no edition, the series name and a maple leaf on
    their own. Transparent."""
    if not edition:
        name = _series_name(220)
        leaf = _leaf_layer((int(name.height * 1.3), int(name.height * 1.3)), 10, 10, name.height * 1.1)
        out = Image.new("RGBA", (name.width + leaf.width, max(name.height, leaf.height)), (0, 0, 0, 0))
        out.alpha_composite(name, (0, (out.height - name.height) // 2))
        out.alpha_composite(leaf, (name.width - 20, 0))
        return _with_drop(out)
    return _with_drop(_plate(edition).rotate(-4, resample=Image.BICUBIC, expand=True))


def _stamp(plate, mask, x, y, ink, depth=5):
    """Pressed-metal letters: a light edge up and left, a dark one down and
    right, then the ink."""
    plate.paste(Image.new("RGBA", mask.size, (255, 255, 255, 255)), (x - depth // 2, y - depth // 2), mask)
    plate.paste(Image.new("RGBA", mask.size, (120, 120, 116, 255)), (x + depth, y + depth), mask)
    plate.paste(Image.new("RGBA", mask.size, ink + (255,)), (x, y), mask)


def _plate(edition):
    """The edition's licence plate, 1300 x 650, flat (tilt it after)."""
    W, H = 1300, 650
    plate = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    shape = Image.new("L", (W, H), 0)
    ImageDraw.Draw(shape).rounded_rectangle([0, 0, W - 1, H - 1], radius=56, fill=255)
    face = Image.new("RGB", (W, H))
    fd = ImageDraw.Draw(face)
    for y in range(H):
        fd.line([(0, y), (W, y)], fill=_ramp(y / H, [(0, (252, 252, 248)), (1, (232, 232, 226))]))
    # red clay road dust, thickest along the bottom edge, flecked
    rng = np.random.default_rng(7)
    t = np.linspace(0, 1, H)[:, None] * np.ones((1, W))
    dust = np.clip((t - 0.62) / 0.38, 0, 1) ** 1.6 * 0.55
    dust *= 0.65 + 0.35 * rng.random((H, W))
    dust_img = Image.fromarray((dust * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(2))
    face.paste((176, 78, 50), (0, 0, W, H), dust_img)
    plate.paste(face, (0, 0), shape)
    d = ImageDraw.Draw(plate)
    d.rounded_rectangle([0, 0, W - 1, H - 1], radius=56, outline=(40, 44, 40), width=8)
    # the pressed rim
    d.rounded_rectangle([24, 24, W - 25, H - 25], radius=40, outline=(255, 255, 255), width=4)
    d.rounded_rectangle([28, 28, W - 21, H - 21], radius=40, outline=(150, 150, 146), width=3)
    d.rounded_rectangle([26, 26, W - 23, H - 23], radius=40, outline=PLATE_INK, width=6)
    # bolt slots
    for x in (120, W - 120):
        for y in (80, H - 80):
            d.rounded_rectangle([x - 34, y - 13, x + 34, y + 13], radius=13, fill=(70, 72, 70), outline=(30, 30, 30), width=3)
            d.ellipse([x - 13, y - 13, x + 13, y + 13], fill=(196, 196, 192), outline=(90, 90, 90), width=3)
    # the series name where the province goes, with a leaf
    top = _text_mask("TRANS-CANADA AUTO", font("bebas", 92), spacing=12)
    tx = (W - top.width) // 2 - 20
    plate.paste(Image.new("RGBA", top.size, PLATE_INK + (255,)), (tx, 50), top)
    plate.alpha_composite(_leaf_layer((W, H), tx + top.width + 14, 46, 72, line_w=0.0, outer_w=0.0))
    # the edition, stamped
    big = _text_mask(edition, font("plate", 250))
    if big.width > W - 170:
        big = big.resize((W - 170, big.height), Image.LANCZOS)
    _stamp(plate, big, (W - big.width) // 2, 190, PLATE_INK)
    # the made-up province along the bottom
    low = _text_mask(EDITION_LINE, font("bebas", 66), spacing=10)
    plate.paste(Image.new("RGBA", low.size, PLATE_INK + (255,)), ((W - low.width) // 2 - 40, H - 118), low)
    # the renewal sticker in the corner: TCA, and the year
    st = Image.new("RGBA", (150, 96), (0, 0, 0, 0))
    sd = ImageDraw.Draw(st)
    sd.rounded_rectangle([0, 0, 149, 95], radius=10, fill=(255, 200, 30), outline=(150, 110, 0), width=3)
    sf = font("anton", 46)
    sd.text((14, 6), "TCA", font=sf, fill=(20, 20, 20))
    sd.text((96, 14), "26", font=font("bebas", 40), fill=(20, 20, 20))
    sd.line([(14, 66), (136, 66)], fill=(20, 20, 20), width=2)
    sd.text((14, 68), "VALID", font=font("bebas", 22), fill=(20, 20, 20))
    st = st.resize((126, 81), Image.LANCZOS)
    plate.alpha_composite(st.rotate(3, resample=Image.BICUBIC, expand=True), (W - 300, H - 128))
    return plate


def _with_drop(layer):
    layer = _pad(layer, 40)
    out = Image.new("RGBA", layer.size, (0, 0, 0, 0))
    out.alpha_composite(_shadow(layer, (10, 14), 12, 190))
    out.alpha_composite(layer)
    return out.crop(out.getbbox())


def wordmark(width, edition=EDITION):
    """The logo at the given width (drawn once, then scaled). Pass
    edition=None for the series name on its own."""
    if edition not in _LOGOS:
        _LOGOS[edition] = _draw_logo(edition)
    img = _LOGOS[edition]
    return img.resize((width, int(img.height * width / img.width)), Image.LANCZOS)


def icon():
    """The window icon: 'tca' in the black box with the leaf in its corner."""
    S = 4
    n = 256 * S
    img = Image.new("RGBA", (n, n), (0, 0, 0, 0))
    box = Image.new("RGBA", (n, n), (0, 0, 0, 0))
    d = ImageDraw.Draw(box)
    m = 10 * S
    d.rounded_rectangle([m, m, n - m, n - m], radius=34 * S, fill=(8, 8, 8, 255), outline=WHITE, width=9 * S)
    f = font("anton", 150 * S)
    bb = d.textbbox((0, 0), "tca", font=f)
    d.text(((n - (bb[2] + bb[0])) / 2, n * 0.6 - (bb[3] + bb[1]) / 2), "tca", font=f, fill=WHITE)
    img.alpha_composite(box)
    img.alpha_composite(_leaf_layer((n, n), n * 0.36, n * 0.07, n * 0.28, line_w=0.0, outer_w=0.0))
    return img.resize((256, 256), Image.LANCZOS)

# ---------------------------------------------------------------- the collage's pieces

# Where each screenshot in branding/screens/ was taken, as tools/shot.sh
# spots (x, z, yaw, pitch, lift). Retake them with the HUD hidden at full
# size (--spots prints the command), then save each PNG as NAME.jpg
# (gas-station and macdougalls are cropped in on the station and the
# drive-thru, about three quarters of the frame).
SPOTS = {
    "downtown": "100,111,42,-5,6",
    "fitzroy": "-10,-473,315,-4",
    "fitzroy-hi": "-40,-440,315,-14,12",
    "gas-station": "405,-2765,262,-3,2.5",
    "macdougalls": "-2424,-3326,180,-4,3",
    "megastore": "-1120,-1840,140,-3,3",
    "overview": "-200,350,20,-18,90",
    "peakes": "230,250,180,-6,5",
    "queen-street": "-56,171,42,-4,5",
    "roundabout": "445,-2590,0,-32,38",
    "university": "-1000,-2450,35,-15,30",
    "victoria-park": "-1050,420,200,-8,12",
}

# The palette (docs/style.md): every colour on the loading screens is one of these.
GREEN = (31, 107, 69)        # plate green: brochure headings, the brand
PAPER = (242, 239, 230)      # brochure paper, cards
INK = (27, 29, 31)           # text on paper, caption edges
CLAY = (181, 72, 46)         # red clay: map pins, the odd accent
HARBOUR = (44, 90, 122)      # harbour blue: water on the map
GOLD = (242, 194, 48)        # sticker gold: the caption cards
GLOSS = (251, 250, 245)      # the white border of a photo print
GROUND = (22, 24, 25)        # the dark ground the pieces are spread on


def _screen(name):
    """A screenshot from branding/screens/: the game in its own light, as
    it is (no ink, no halftone)."""
    return Image.open(os.path.join(SCREENS, name + ".jpg")).convert("RGB")


def _round(layer, r):
    """Round an RGBA layer's corners by r pixels."""
    m = Image.new("L", layer.size, 0)
    ImageDraw.Draw(m).rounded_rectangle([0, 0, layer.width - 1, layer.height - 1], radius=r, fill=255)
    a = np.minimum(np.asarray(layer.split()[3]), np.asarray(m))
    layer.putalpha(Image.fromarray(a))
    return layer


def _sheen(card, box, strength=20):
    """A soft diagonal band of light across a glossy print's picture."""
    x0, y0, x1, y1 = box
    w, h = x1 - x0, y1 - y0
    yy, xx = np.mgrid[0:h, 0:w]
    t = xx / w * 0.65 + yy / h * 0.35
    band = np.clip(1 - np.abs(t - 0.3) / 0.22, 0, 1) ** 1.5 * strength
    card.paste((255, 255, 255, 255), box, Image.fromarray(band.astype(np.uint8)))


def glossy(art, w, h, border=16, chin=0):
    """A glossy photo print: the picture on white stock with a border (a
    deeper one along the bottom with chin), a hairline edge and a sheen."""
    art = _fill(art, w, h)
    W, H = w + 2 * border, h + 2 * border + chin
    card = Image.new("RGBA", (W, H), GLOSS + (255,))
    card.paste(art, (border, border))
    _sheen(card, (border, border, border + w, border + h))
    ImageDraw.Draw(card).rectangle([0, 0, W - 1, H - 1], outline=(196, 192, 182, 255), width=1)
    return _round(card, 4)


def postcard(art, w, h, label):
    """A postcard: the picture nearly to the edge, its place printed in
    the corner the way the gift shop's are."""
    b = max(6, int(h * 0.03))
    card = glossy(art, w, h, border=b)
    f = font("bebas", max(15, h * 0.085))
    layer = Image.new("RGBA", card.size, (0, 0, 0, 0))
    ImageDraw.Draw(layer).text((b + h * 0.05, b + h - h * 0.05), label, font=f, fill=PAPER + (255,), anchor="ls")
    card.alpha_composite(_shadow(layer, (2, 2), 2, 220))
    card.alpha_composite(layer)
    return card


def rack_card(ad, w):
    """A tall rack card from the visitor centre's stand: the business's own
    ad (textures/ads/), printed on card stock. The collage's poster."""
    h = int(w * ad.height / ad.width)
    return glossy(ad, w, h, border=max(8, w // 32))


def _scissored(layer, seed, wobble=1.6, step=26):
    """Cut out by hand: the edges wander a pixel or two."""
    rng = np.random.default_rng(seed)
    w, h = layer.size
    pts = []
    for x in range(0, w, step):
        pts.append((x, rng.uniform(0, wobble)))
    for y in range(0, h, step):
        pts.append((w - 1 - rng.uniform(0, wobble), y))
    for x in range(w - 1, 0, -step):
        pts.append((x, h - 1 - rng.uniform(0, wobble)))
    for y in range(h - 1, 0, -step):
        pts.append((rng.uniform(0, wobble), y))
    m = Image.new("L", layer.size, 0)
    ImageDraw.Draw(m).polygon(pts, fill=255)
    a = np.minimum(np.asarray(layer.split()[3]), np.asarray(m.filter(ImageFilter.GaussianBlur(0.6))))
    layer.putalpha(Image.fromarray(a))
    return layer


def _copy_lines(d, x, y, w, n, size, seed):
    """Lines of body copy, too small to read: grey bars of word lengths."""
    rng = np.random.default_rng(seed)
    for i in range(n):
        cx = x
        end = x + (w if i < n - 1 else w * rng.uniform(0.4, 0.7))
        while cx < end - size:
            ww = min(end - cx, size * rng.uniform(1.2, 4.2))
            d.rounded_rectangle([cx, y, cx + ww, y + size * 0.42], radius=1, fill=(150, 148, 140, 255))
            cx += ww + size * 0.45
        y += size * 0.95
    return y


def clipping(art, w, kicker, heading, photo_h, lines=3, seed=0):
    """A piece cut from the visitor guide: the section in small capitals,
    a heading in plate green, the photo, and a few lines of copy."""
    pad = int(w * 0.05)
    fk = font("bebas", w * 0.05)
    fh = font("bebas", w * 0.11)
    line = w * 0.035
    h = int(pad + w * 0.05 + w * 0.11 + pad * 0.5 + photo_h + pad * 0.6 + lines * line * 0.95 + pad)
    card = Image.new("RGBA", (w, h), PAPER + (255,))
    d = ImageDraw.Draw(card)
    y = pad
    d.text((pad, y), kicker, font=fk, fill=CLAY + (255,))
    y += w * 0.055
    d.text((pad, y), heading, font=fh, fill=GREEN + (255,))
    y += w * 0.11 + pad * 0.5
    pw = w - 2 * pad
    card.paste(_fill(art, pw, photo_h), (pad, int(y)))
    y += photo_h + pad * 0.6
    _copy_lines(d, pad, y, pw, lines, line, seed)
    return _scissored(card, seed)


# The town's map, for the map corners: the lidar's sea level for the water,
# and the streets from the map data.
_MAP = {}
_LAT0, _LON0 = 46.2346406, -63.1255718
_M_LAT = 111132.92 - 559.82 * np.cos(2 * np.radians(_LAT0)) + 1.175 * np.cos(4 * np.radians(_LAT0))
_M_LON = 111412.84 * np.cos(np.radians(_LAT0)) - 93.5 * np.cos(3 * np.radians(_LAT0))
_MINOR = {"residential", "unclassified", "tertiary", "tertiary_link", "living_street"}
_MAJOR = {"primary", "primary_link", "secondary", "secondary_link", "trunk", "trunk_link"}


def _map_data():
    if not _MAP:
        import json
        import zlib
        meta = json.load(open(os.path.join(ROOT, "data", "elevation.json")))
        raw = zlib.decompress(open(os.path.join(ROOT, "data", meta["file"]), "rb").read())
        _MAP["height"] = np.frombuffer(raw, dtype="<i2").reshape(meta["nz"], meta["nx"])
        _MAP["meta"] = meta
        roads = []
        for f in json.load(open(os.path.join(ROOT, "data", "city", "roads.geojson")))["features"]:
            hw = f["properties"].get("highway")
            g = f.get("geometry")
            if g and g["type"] == "LineString" and (hw in _MINOR or hw in _MAJOR):
                pts = [((lon - _LON0) * _M_LON, -(lat - _LAT0) * _M_LAT) for lon, lat in g["coordinates"]]
                roads.append((hw in _MAJOR, pts))
        _MAP["roads"] = roads
    return _MAP


def map_corner(w, h, centre, span, title, pins=(), labels=(), seed=0):
    """A corner torn off the visitor map: the harbour in blue, the streets
    (the big roads in gold), numbered pins in red clay, the title band in
    plate green, and the creases it was folded on. centre is game metres
    (x east, z south), span how many metres across it shows; labels are
    (text, place) for the water."""
    m = _map_data()
    S = 2
    W, H = w * S, h * S
    scale = W / span
    meta = m["meta"]
    cx, cz = centre
    x0, z0 = cx - span / 2, cz - span * h / w / 2
    # water: at sea level on the lidar, sampled onto the map
    sp = meta["spacing"]
    c0 = int((x0 - meta["origin_x"]) / sp)
    r0 = int((z0 - meta["origin_z"]) / sp)
    nc, nr = int(span / sp), int(span * h / w / sp)
    hh = m["height"]
    grid = np.full((nr, nc), 500, dtype=np.int16)
    rs, cs = max(0, r0), max(0, c0)
    re, ce = min(hh.shape[0], r0 + nr), min(hh.shape[1], c0 + nc)
    if re > rs and ce > cs:
        grid[rs - r0:re - r0, cs - c0:ce - c0] = hh[rs:re, cs:ce]
    water = Image.fromarray(((grid <= 20) * 255).astype(np.uint8)).resize((W, H), Image.BILINEAR)
    water = water.filter(ImageFilter.GaussianBlur(S)).point(lambda v: 255 if v > 127 else 0)
    img = Image.new("RGBA", (W, H), (236, 230, 212, 255))
    img.paste(HARBOUR + (255,), (0, 0, W, H), water)
    d = ImageDraw.Draw(img)

    def px(p):
        return ((p[0] - x0) * scale, (p[1] - z0) * scale)
    for major in (False, True):
        for case in (True, False):
            for big, pts in m["roads"]:
                if big != major:
                    continue
                q = [px(p) for p in pts]
                if all(not (-50 < x < W + 50 and -50 < y < H + 50) for x, y in q):
                    continue
                if major:
                    wd = 9 * S if case else 6 * S
                    col = INK if case else GOLD
                else:
                    wd = 5 * S if case else 3 * S
                    col = (150, 144, 128) if case else (255, 255, 252)
                d.line(q, fill=col + (255,), width=int(wd), joint="curve")
    f = font("bebas", 22 * S)
    for n, p in enumerate(pins):
        x, y = px(p)
        r = 15 * S
        d.ellipse([x - r - 3 * S, y - r - 3 * S, x + r + 3 * S, y + r + 3 * S], fill=PAPER + (255,))
        d.ellipse([x - r, y - r, x + r, y + r], fill=CLAY + (255,))
        d.text((x, y + S), str(n + 1), font=f, fill=PAPER + (255,), anchor="mm")
    fl = font("bebas", 15 * S)
    for text, p in labels:
        x, y = px(p)
        mk = _text_mask(text, fl, spacing=4 * S)
        img.paste(PAPER + (255,), (int(x - mk.width / 2), int(y - mk.height / 2)), mk)
    img = img.resize((w, h), Image.LANCZOS)
    d = ImageDraw.Draw(img)
    band = int(h * 0.13)
    d.rectangle([0, 0, w, band], fill=GREEN + (255,))
    ft = font("bebas", band * 0.72)
    d.text((band * 0.4, band * 0.55), title, font=ft, fill=PAPER + (255,), anchor="lm")
    # the creases it was folded on: a light ridge and a dark valley
    crease = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    cd = ImageDraw.Draw(crease)
    x = int(w * 0.5)
    cd.line([(x, band), (x, h)], fill=(255, 255, 255, 70), width=2)
    cd.line([(x + 2, band), (x + 2, h)], fill=(0, 0, 0, 30), width=2)
    y = int(band + (h - band) * 0.5)
    cd.line([(0, y), (w, y)], fill=(255, 255, 255, 60), width=2)
    cd.line([(0, y + 2), (w, y + 2)], fill=(0, 0, 0, 26), width=2)
    img.alpha_composite(crease)
    # torn off along the right and bottom, cut straight along the others
    rng = np.random.default_rng(seed)
    pts = [(0, 0), (w * 0.86, 0)]
    for y in np.linspace(0, h * 0.86, 16)[1:]:
        pts.append((w - 1 - rng.uniform(0, w * 0.02) - (y / h) * w * 0.03, y))
    for x in np.linspace(w * 0.92, 0, 18)[1:]:
        pts.append((x, h - 1 - rng.uniform(0, h * 0.025) - (x / w) * h * 0.03))
    mask = Image.new("L", (w, h), 0)
    ImageDraw.Draw(mask).polygon(pts, fill=255)
    out = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    out.paste(img, (0, 0), mask)
    ImageDraw.Draw(out).line(pts[1:], fill=(250, 248, 240, 255), width=3)
    return out


def _caption(text, size, bg=GOLD, fg=INK, angle=0.0, pad=0.32):
    """The caption card: Anton capitals, ink on sticker gold, a solid ink
    edge. Bold, the way that series' loading screens shout."""
    f = font("anton", size)
    lines = text.split("\n")
    d = ImageDraw.Draw(Image.new("L", (1, 1)))
    boxes = [d.textbbox((0, 0), ln, font=f) for ln in lines]
    lh = int(size * 1.08)
    tw = max(b[2] - b[0] for b in boxes)
    p = int(size * pad)
    w, h = tw + 2 * p, lh * len(lines) + 2 * p - int(size * 0.12)
    e = max(3, size // 14)
    card = Image.new("RGBA", (w + 2 * e + 8, h + 2 * e + 8), (0, 0, 0, 0))
    cd = ImageDraw.Draw(card)
    cd.rectangle([4, 4, w + 2 * e + 3, h + 2 * e + 3], fill=INK)
    cd.rectangle([4 + e, 4 + e, w + e + 3, h + e + 3], fill=bg)
    for i, (ln, b) in enumerate(zip(lines, boxes)):
        cd.text((4 + e + p - b[0], 4 + e + p + i * lh - int(size * 0.17)), ln, font=f, fill=fg)
    if angle:
        card = card.rotate(angle, resample=Image.BICUBIC, expand=True)
    return card


def _tag(text, size):
    """A brochure heading on its own: plate-green tab, paper Bebas capitals,
    letter-spaced, the way the guide heads its sections."""
    mk = _text_mask(text, font("bebas", size), spacing=int(size * 0.06))
    px, py = int(size * 0.32), int(size * 0.2)
    card = Image.new("RGBA", (mk.width + 2 * px, mk.height + 2 * py), GREEN + (255,))
    card.paste(Image.new("RGBA", mk.size, PAPER + (255,)), (px, py), mk)
    ImageDraw.Draw(card).rectangle([3, 3, card.width - 4, card.height - 4], outline=PAPER + (255,), width=2)
    return card


def headed(heading, caption, size, angle=0.0):
    """A brochure heading over the caption card: the guide's straight face,
    then the honest line."""
    t = _tag(heading, size * 0.8)
    c = _caption(caption.upper(), size)
    w = max(t.width + int(size * 0.3), c.width)
    out = Image.new("RGBA", (w, t.height + c.height - 4), (0, 0, 0, 0))
    out.alpha_composite(c, (0, t.height - 4))
    out.alpha_composite(t, (int(size * 0.3), 0))
    if angle:
        out = out.rotate(angle, resample=Image.BICUBIC, expand=True)
    return out


def _tilt(layer, angle):
    return layer.rotate(angle, resample=Image.BICUBIC, expand=True) if angle else layer


def _place(canvas, layer, cx, cy, shadow=True):
    """Paste an RGBA layer onto the canvas centred at (cx, cy), with a shadow."""
    x, y = int(cx - layer.width / 2), int(cy - layer.height / 2)
    if shadow:
        sh = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
        sh.paste(layer, (x, y), layer)
        canvas.alpha_composite(_shadow(sh, (8, 12), 12, 190))
    canvas.alpha_composite(layer, (x, y))


def _ad(name):
    return Image.open(os.path.join(ADS, name + ".png")).convert("RGB")


def _backdrop(w, h):
    """The dark ground the pieces are spread on, a little lighter in the
    middle, the way a desk lamp falls."""
    yy, xx = np.mgrid[0:h, 0:w]
    r = np.hypot((xx - w / 2) / (w * 0.6), (yy - h / 2) / (h * 0.6))
    k = np.clip(1 - r, 0, 1)[..., None] * 14
    a = np.array(GROUND, dtype=np.float32)[None, None, :] + k
    return Image.fromarray(np.clip(a, 0, 255).astype(np.uint8)).convert("RGBA")


# ---------------------------------------------------------------- the visitor guide, lying open

def spread(art, w, h, section, folio, focus=(0.5, 0.5)):
    """The visitor guide lying open: one photo across both pages, the
    running heads in plate green along the top margin, the fold down the
    middle and the page edges stacked at the sides."""
    top = int(h * 0.045)
    card = Image.new("RGBA", (w, h), PAPER + (255,))
    card.paste(_fill(art, w, h - top, focus), (0, top))
    d = ImageDraw.Draw(card)
    f = font("bebas", top * 0.62)
    d.text((top * 0.9, top * 0.55), "SAND BAR VISITOR GUIDE 2026", font=f, fill=GREEN + (255,), anchor="lm")
    d.text((w / 2 - top * 0.9, top * 0.55), str(folio), font=f, fill=INK + (255,), anchor="rm")
    d.text((w / 2 + top * 0.9, top * 0.55), str(folio + 1), font=f, fill=INK + (255,), anchor="lm")
    d.text((w - top * 0.9, top * 0.55), section, font=f, fill=GREEN + (255,), anchor="rm")
    # the fold: shade either side of the gutter, and a bright crease on it
    xx = np.arange(w)
    g = np.clip(1 - np.abs(xx - w / 2) / (w * 0.045), 0, 1) ** 2.2 * 92
    fold = Image.fromarray(np.tile(g.astype(np.uint8), (h, 1)))
    card.paste((0, 0, 0, 255), (0, 0, w, h), fold)
    d.line([(w / 2, 0), (w / 2, h)], fill=(255, 255, 255, 70), width=2)
    _sheen(card, (0, top, w, h), 10)
    # the pages under it, at the outside edges
    out = Image.new("RGBA", (w + 12, h + 4), (0, 0, 0, 0))
    od = ImageDraw.Draw(out)
    for i in range(3):
        od.rectangle([i * 2, 2 + i, w + 11 - i * 2, h + 1 - i], fill=(214 - i * 12, 210 - i * 12, 200 - i * 12, 255))
    out.alpha_composite(card, (6, 0))
    return out


# ---------------------------------------------------------------- loading screens

def _captions_on(img, pieces, size):
    """Each piece's caption card in its corner, over everything."""
    for piece, (cx, cy), ang, cap, corner in pieces:
        if not cap:
            continue
        c = _caption(cap.upper(), size, angle=-ang * 1.2)
        w, h = piece.size
        ox = -w / 2 + c.width / 2 + 4 if corner[1] == "l" else w / 2 - c.width / 2 - 4
        oy = -h / 2 + c.height / 2 + 4 if corner[0] == "t" else h / 2 - c.height / 2 - 4
        _place(img, c, cx + ox, cy + oy, shadow=True)


def cover_screen():
    """The box-art collage, the brochure rack's version: prints, postcards,
    a guide clipping, a map corner and a rack card round the plate."""
    W, H = 1920, 1080
    img = _backdrop(W, H)
    # piece, (cx, cy), angle, caption, caption corner ("tl", "br", ...)
    pieces = [
        (glossy(_screen("downtown"), 590, 310), (340, 190), 1.4,
         "Your ex is dating\nyour other ex.", "bl"),
        (postcard(_screen("megastore"), 560, 300, "MARITIME MEGASTORE, CHARLATOWN, P.E.I."), (958, 178), -1.3,
         "Biggest lot in town.\nWindows fog up by ten.", "tr"),
        (glossy(_screen("macdougalls"), 590, 310), (1576, 190), -0.9,
         "Breakfast until 11.\nNo exceptions.", "br"),
        (clipping(_screen("victoria-park"), 450, "PARKS AND GREEN SPACES", "VICTORIA PARK", 190, 2, 3),
         (300, 528), -2.2, "Victoria Park. The\nbenches have seen things.", "bl"),
        (map_corner(540, 330, (-150, -480), 3300, "VISITOR MAP", pins=[(-33, -38), (-1000, 380), (237, 310)],
                    labels=[("CHARLATOWN HARBOUR", (-150, 750))], seed=2),
         (330, 862), 1.8, "Yield. Then yield\nagain. Then go.", "tr"),
        (glossy(_screen("gas-station"), 560, 300), (958, 850), 1.0,
         "Fill 'er up.\nSay sorry.", "br"),
        (postcard(_screen("fitzroy"), 590, 310, "FITZROY STREET, CHARLATOWN, P.E.I."), (1590, 835), 1.6,
         "Nobody locks\ntheir car here.", "tl"),
    ]
    for piece, (cx, cy), ang, cap, corner in pieces:
        _place(img, _tilt(piece, ang), cx, cy)
    # the rack card stands in for the series' character poster
    _place(img, _tilt(rack_card(_ad("tim_hardlys_sausage"), 300), 3.5), 1660, 580)
    _captions_on(img, pieces, 28)
    _place(img, wordmark(640), 950, 505)
    _place(img, _tilt(_tag("THE OFFICIAL VISITOR GUIDE", 46), -1.0), 950, 672)
    return img.convert("RGB")


def hero_screen(shot, heading, caption, section, folio, inset, inset_pos, extras=(), focus=(0.5, 0.5)):
    """The visitor guide lying open across the screen, one photo over both
    pages; a rack card tucked in on the right, a postcard, print or map
    corner or two; the plate in the corner and the heading and caption across
    the top. A long caption (more than two lines) is set smaller."""
    W, H = 1920, 1080
    img = _backdrop(W, H)
    _place(img, _tilt(spread(_screen(shot), 1840, 1010, section, folio, focus), 0.5), W / 2, H / 2 + 2)
    long = caption.count("\n") >= 2
    iw = 330 if long else 370
    _place(img, _tilt(rack_card(inset, iw), inset_pos[2]), inset_pos[0], inset_pos[1] + (70 if long else 0))
    for piece, (cx, cy, ang) in extras:
        _place(img, _tilt(piece, ang), cx, cy)
    _place(img, wordmark(480), 320, 205)
    c = headed(heading, caption, 50 if long else 60, angle=1.2)
    _place(img, c, W - c.width / 2 - 70, 60 + c.height / 2, shadow=True)
    return img.convert("RGB")


# The roundabouts north of downtown (the map's junction=roundabout rings),
# for the map on the roundabouts page.
ROUNDABOUTS = [(42, -1497), (-751, -2072), (1042, -1448), (1257, -1813), (464, -2711)]


def loading_screens():
    return [
        cover_screen(),
        hero_screen("fitzroy", "SAFE, FRIENDLY NEIGHBOURHOODS", "Nobody locks their car here.\nThe cops know.\nThey're at Tim Hardly's.",
                    "COMMUNITIES", 22, _ad("windys_greasy"), (1640, 600, -3.0),
                    extras=[(postcard(_screen("fitzroy-hi"), 420, 236, "FITZROY STREET, CHARLATOWN, P.E.I."),
                             (300, 760, -3.0))]),
        hero_screen("queen-street", "A VIBRANT DOWNTOWN",
                    "Last call downtown.\nWhoever you go home with,\nyour nan knows their nan.",
                    "NIGHTLIFE", 8, _ad("macdougalls_flurry"), (1650, 630, 2.5),
                    extras=[(postcard(_screen("peakes"), 420, 236, "PEAKE'S WHARF, CHARLATOWN, P.E.I."),
                             (300, 770, 2.0))]),
        hero_screen("university", "A WORLD-CLASS EDUCATION", "Student housing.\nThe condoms are free.\nThe rent isn't.",
                    "EDUCATION", 30, _ad("tim_hardlys_iced_capp"), (1640, 630, -2.0),
                    extras=[(clipping(_screen("downtown"), 400, "WHERE TO STAY", "HISTORIC HOMES", 200, 3, 7),
                             (290, 720, -2.5))]),
        hero_screen("roundabout", "GETTING AROUND IS EASY",
                    "We have roundabouts.\nAnd roundabouts.\nAnd roundabouts.\nAnd roundabouts.",
                    "GETTING AROUND", 4, _ad("tim_hardlys_bagel"), (1660, 650, 3.0),
                    extras=[(map_corner(480, 320, (300, -2150), 2700, "VISITOR MAP", pins=ROUNDABOUTS, seed=5),
                             (330, 770, -2.5))]),
        hero_screen("gas-station", "FRESH ISLAND AIR",
                    "That smell?\nThe pollution control plant.\nIt's controlling it\nas fast as it can.",
                    "THE OUTDOORS", 16, _ad("tim_hardlys_hiring"), (1680, 650, -2.5),
                    extras=[(glossy(_screen("victoria-park"), 400, 225, border=12), (300, 780, 2.5))]),
    ]


# ---------------------------------------------------------------- billboards in town

ADS_OUT = os.path.join(ROOT, "textures", "ads")

# The Sand Bar Tourism Board's billboards: the loading screens' look out on
# the roads, each put up where it's true (tools/place_billboards.py --near,
# see TOURISM_BOARDS there). Name: caption, screenshot.
TOURISM = {
    "sandbar_bb_roundabouts": ("We have roundabouts.\nAnd roundabouts.\nAnd roundabouts.\nAnd roundabouts.",
                               "roundabout"),
    "sandbar_bb_plant": ("That smell?\nThe pollution control plant.\nIt's controlling it\nas fast as it can.", "gas-station"),
    "sandbar_bb_recycling": ("That smoke?\nThat's your recycling.\nWe tried.", "megastore"),
    "sandbar_bb_nurse": ("Drive safe.\nThe nurse is your cousin.", "downtown"),
    "sandbar_bb_speed": ("Speed limit 50.\nOr thereabouts.", "university"),
    "sandbar_bb_mother": ("Everyone here knows\nyour mother.\nDrive accordingly.", "queen-street"),
    "sandbar_bb_locks": ("Nobody locks\ntheir car here.\nJust saying.", "fitzroy"),
    "sandbar_bb_island_time": ("Island time\nis not a speed.", "victoria-park"),
    # the ones that go round on boards anywhere in town
    "sandbar_bb_from_away": ("Come from away?\nWe can tell. You signal.\nAnd you paid 600 grand\nfor a bungalow.", "fitzroy-hi"),
    "sandbar_bb_seasons": ("Four seasons:\nAlmost winter. Winter.\nStill winter. Road work.", "university"),
    "sandbar_bb_lobster": ("Lobster used to be\nprison food.\nNow it's forty bucks.", "victoria-park"),
    "sandbar_bb_red_dirt": ("The red dirt\ndoesn't wash out.\nWe've tried.", "roundabout"),
    "sandbar_bb_aunt": ("Your aunt saw that.\nEveryone will know\nby supper.", "queen-street"),
    "sandbar_bb_potatoes": ("Potatoes.\nWe have them.\nDon't ask how many.", "megastore"),
    "sandbar_bb_bridge": ("The bridge is 13 km.\nThe gossip is faster.", "downtown"),
}


def _fit_caption(text, max_w, max_h, start=96, pad=0.32):
    size = start
    while True:
        c = _caption(text.upper(), size, angle=-1.5, pad=pad)
        if (c.width <= max_w and c.height <= max_h) or size <= 24:
            return c
        size -= 4


def tourism_billboard(caption, shot):
    """A 1536 x 480 billboard: the town in its own light across the whole
    face, the caption on its gold card, the plate, and the fine print."""
    W, H = 1536, 480
    art = _fill(_screen(shot), W, H).convert("RGBA")
    plate = wordmark(320)
    c = _fit_caption(caption, W - plate.width - 90, H - 30, start=150, pad=0.2)
    _place(art, c, 24 + c.width / 2, H / 2, shadow=True)
    _place(art, plate, W - 40 - plate.width / 2, H - 40 - plate.height / 2 - 18, shadow=False)
    fine = font("bebas", 22)
    d = ImageDraw.Draw(art)
    line = "A MESSAGE FROM THE SAND BAR TOURISM BOARD. SORRY."
    tw = d.textlength(line, font=fine)
    d.rectangle([W - 40 - tw - 16, H - 36, W - 24, H - 8], fill=GREEN)
    d.text((W - 32 - tw, H - 34), line, font=fine, fill=PAPER)
    return art.convert("RGB")


# ---------------------------------------------------------------- itch.io

def cover():
    """itch.io cover, 630 x 500: the loading screens' collage in small.
    Four pieces, the plate across the middle, the tagline below."""
    w, h = 630, 500
    img = _backdrop(w, h)
    pieces = [
        # piece, (cx, cy), angle, caption, caption corner
        (postcard(_screen("fitzroy"), 280, 152, "CHARLATOWN, P.E.I."), (160, 86), 1.4,
         "Nobody locks\ntheir car here.", "tl"),
        (glossy(_screen("macdougalls"), 272, 146, border=7), (472, 90), -1.2,
         "Breakfast until 11.\nNo exceptions.", "tr"),
        (map_corner(280, 160, (-100, -400), 3000, "VISITOR MAP", pins=[(-33, -38), (-1050, 450)], seed=4),
         (158, 412), -1.6, "Yield. Then yield\nagain. Then go.", "bl"),
        (glossy(_screen("gas-station"), 272, 146, border=7), (472, 410), 1.1,
         "Fill 'er up.\nSay sorry.", "br"),
    ]
    for piece, (cx, cy), ang, cap, corner in pieces:
        _place(img, _tilt(piece, ang), cx, cy)
    _captions_on(img, pieces, 14)
    _place(img, wordmark(410), w / 2, h / 2 - 8)
    c = _caption("DRIVE A WHOLE REAL CITY", 20, angle=1.5)
    _place(img, c, w / 2, h / 2 + 108, shadow=True)
    return img.convert("RGB")


def banner():
    """itch.io banner, 960 x 300: a print of the drive in across it, the
    plate, and a heading with its caption."""
    w, h = 960, 300
    img = _backdrop(w, h)
    _place(img, _tilt(glossy(_screen("fitzroy"), 900, 250, border=10), -0.6), w / 2, h / 2, shadow=True)
    _place(img, wordmark(380), 230, h / 2)
    c = headed("STAY A WHILE", "Island time\nis not a speed.\nTell that to the prick\nin the lifted truck.", 32, angle=-1.5)
    _place(img, c, w - c.width / 2 - 40, h - c.height / 2 - 30, shadow=True)
    return img.convert("RGB")


def background(screen):
    img = screen.filter(ImageFilter.GaussianBlur(6))
    return Image.blend(img, Image.new("RGB", img.size, GROUND), 0.6)


def _png_small(img, path):
    """Save as a 256-colour PNG, small enough for the boot splash."""
    img.convert("RGB").quantize(colors=256, method=Image.Quantize.MEDIANCUT,
                                dither=Image.Dither.FLOYDSTEINBERG).save(path, optimize=True)


def itch(screen=None):
    """Draw just the itch.io images. The background is the first loading
    screen, so it's redrawn here when main() hasn't just drawn it."""
    os.makedirs(os.path.join(OUT, "itch"), exist_ok=True)
    cover().save(os.path.join(OUT, "itch", "cover.png"))
    banner().save(os.path.join(OUT, "itch", "banner.png"))
    background(screen or cover_screen()).save(os.path.join(OUT, "itch", "background.png"))


# ---------------------------------------------------------------- the Facebook group

def fb_cover():
    """The group's cover, 1640 x 856: the box-art collage stretched wide.
    Phones crop the sides and the desktop crops a strip off the top and
    bottom, so the plate and its tab stay in the middle third, and the
    pieces round it can lose an edge."""
    W, H = 1640, 856
    img = _backdrop(W, H)
    pieces = [
        (glossy(_screen("downtown"), 520, 280), (250, 170), 1.4,
         "Your ex is dating\nyour other ex.", "bl"),
        (glossy(_screen("queen-street"), 470, 240), (820, 118), -1.0,
         "Last call downtown.\nYour nan knows their nan.", "tr"),
        (glossy(_screen("macdougalls"), 500, 270), (1390, 175), -1.2,
         "Breakfast until 11.\nNo exceptions.", "br"),
        (map_corner(480, 290, (-150, -480), 3300, "VISITOR MAP", pins=[(-33, -38), (-1000, 380), (237, 310)],
                    labels=[("CHARLATOWN HARBOUR", (-150, 750))], seed=2),
         (255, 690), 1.8, "Yield. Then yield\nagain. Then go.", "tr"),
        (glossy(_screen("gas-station"), 470, 254), (820, 735), 1.0,
         "Fill 'er up.\nSay sorry.", "tr"),
        (postcard(_screen("fitzroy"), 520, 280, "FITZROY STREET, CHARLATOWN, P.E.I."), (1390, 690), 1.6,
         "Nobody locks\ntheir car here.", "tl"),
    ]
    for piece, (cx, cy), ang, cap, corner in pieces:
        _place(img, _tilt(piece, ang), cx, cy)
    _captions_on(img, pieces, 26)
    _place(img, wordmark(600), W / 2, H / 2 - 30)
    _place(img, _tilt(_tag("THE OFFICIAL VISITOR GROUP", 42), -1.0), W / 2, H / 2 + 130)
    return img.convert("RGB")


def _fine_print(img, line, size):
    """A plate-green strip along the bottom right, paper Bebas, the way the
    billboards sign off."""
    W, H = img.size
    f = font("bebas", size)
    d = ImageDraw.Draw(img)
    tw = d.textlength(line, font=f)
    m = int(size * 1.4)
    d.rectangle([W - m - tw - size * 0.7, H - m - size * 1.2, W - m + size * 0.7, H - m + size * 0.1], fill=GREEN)
    d.text((W - m - tw, H - m - size * 1.12), line, font=f, fill=PAPER)


def fb_post(shot, heading, caption, extra=None, focus=(0.5, 0.5)):
    """A square post, 1080 x 1080: one print of the town nearly filling it,
    tilted a touch on the dark ground; the plate up top, a postcard, map or
    rack card tucked in, and the brochure heading over the honest line."""
    S = 1080
    img = _backdrop(S, S)
    _place(img, _tilt(glossy(_fill(_screen(shot), 1600, 1600, focus), 960, 960, border=20), -0.8), S / 2, S / 2)
    if extra is not None:
        piece, (cx, cy, ang) = extra
        _place(img, _tilt(piece, ang), cx, cy)
    _place(img, wordmark(470), 290, 150)
    long = caption.count("\n") >= 2
    c = headed(heading, caption, 50 if long else 58, angle=1.2)
    _place(img, c, S - c.width / 2 - 46, S - c.height / 2 - 120, shadow=True)
    _fine_print(img, "FREE ON ITCH.IO. SEARCH TRANS-CANADA AUTO.", 28)
    return img.convert("RGB")


# The group's rules, on the visitor guide's page. Plain first (they're
# rules), one dry line in each (docs/voice.md, menus).
FB_RULES = [
    ("Post your drives.", "Chases, wrecks, the cop you lost on the bridge. Especially the wrecks."),
    ("Bugs: say where you were.", "The street, the car, the version in the corner. \"It's fucked\" is not a location."),
    ("Be decent.", "It's a small island. You've either dated them or you're related. Possibly both."),
    ("No buy and sell.", "There's a group for that. There are forty. They're all selling the same hot tub."),
]


def fb_welcome():
    """The welcome post, 1080 x 1080: a page of the visitor guide with the
    group's rules, a print and a postcard beside it, the plate on top."""
    S = 1080
    img = _backdrop(S, S)
    _place(img, _tilt(glossy(_screen("peakes"), 440, 248, border=12), 3.0), 820, 250)
    _place(img, _tilt(glossy(_screen("victoria-park"), 420, 236, border=12), -2.5), 830, 900)
    # the page
    pw, ph = 640, 790
    page = Image.new("RGBA", (pw, ph), PAPER + (255,))
    d = ImageDraw.Draw(page)
    pad = 44
    d.text((pad, pad), "BEFORE YOU POST", font=font("bebas", 30), fill=CLAY + (255,))
    d.text((pad, pad + 32), "HOUSE RULES", font=font("bebas", 82), fill=GREEN + (255,))
    y = pad + 140
    body = ImageFont.truetype(os.path.join(FONTS, "LiberationSans-Bold.ttf"), 25)
    num = font("anton", 46)
    for i, (head, line) in enumerate(FB_RULES):
        d.text((pad, y - 6), str(i + 1), font=num, fill=CLAY + (255,))
        d.text((pad + 46, y), head, font=font("bebas", 40), fill=INK + (255,))
        y += 44
        words, ln = line.split(), ""
        for w in words:
            t = (ln + " " + w).strip()
            if d.textlength(t, font=body) > pw - 2 * pad - 46:
                d.text((pad + 46, y), ln, font=body, fill=(70, 72, 74, 255))
                y += 31
                ln = w
            else:
                ln = t
        d.text((pad + 46, y), ln, font=body, fill=(70, 72, 74, 255))
        y += 31 + 26
    page = _scissored(page, 11)
    _place(img, _tilt(page, -1.5), 380, 600)
    _place(img, wordmark(470), 290, 140)
    c = _caption("WELCOME TO\nTHE GROUP.\nYOUR EX IS\nALREADY IN IT.\nSO IS\nTHEIR MOTHER.", 40, angle=2.0)
    _place(img, c, 880, 585, shadow=True)
    return img.convert("RGB")


def facebook_posts():
    """name: image, in the order they'd go up."""
    return {
        "01-welcome": fb_welcome(),
        "02-now-playing": fb_post(
            "overview", "DRIVE A WHOLE REAL CITY", "Free to play.\nThe only thing on this island\nthat hasn't doubled.",
            extra=(map_corner(400, 250, (-150, -480), 3300, "VISITOR MAP", pins=[(-33, -38), (237, 310)],
                              labels=[("CHARLATOWN HARBOUR", (-150, 750))], seed=6), (250, 760, -3.0))),
        "03-locks": fb_post(
            "fitzroy", "SAFE, FRIENDLY NEIGHBOURHOODS", "Nobody locks their car here.\nThe cops know.\nThey're at Tim Hardly's.",
            extra=(postcard(_screen("fitzroy-hi"), 380, 214, "FITZROY STREET, CHARLATOWN, P.E.I."),
                   (250, 780, -3.0))),
        "04-roundabouts": fb_post(
            "roundabout", "GETTING AROUND IS EASY",
            "We have roundabouts.\nNobody yields.\nNobody signals.\nNobody's sorry.",
            extra=(map_corner(380, 250, (300, -2150), 2700, "VISITOR MAP", pins=ROUNDABOUTS, seed=5),
                   (240, 440, -2.5)), focus=(0.75, 0.5)),
        "05-from-away": fb_post(
            "queen-street", "A WARM ISLAND WELCOME", "Come from away?\nWe can tell. You signal.\nAnd you paid 600 grand\nfor a bungalow.",
            extra=(rack_card(_ad("tim_hardlys_sausage"), 230), (180, 560, -3.0))),
        "06-island-time": fb_post(
            "victoria-park", "STAY A WHILE", "Island time\nis not a speed.\nTell that to the prick\nin the lifted truck.",
            extra=(postcard(_screen("peakes"), 380, 214, "PEAKE'S WHARF, CHARLATOWN, P.E.I."), (250, 800, 2.5))),
    }


def page_cover():
    """The page's cover, 1640 x 624. Phones show only the middle 1110 or
    so, and the desktop puts the profile picture over the bottom left, so
    the plate and its tab sit dead centre and the prints round it can lose
    an edge (their captions face the middle)."""
    W, H = 1640, 624
    img = _backdrop(W, H)
    pieces = [
        (glossy(_screen("fitzroy"), 400, 220), (215, 150), 1.5, "Nobody locks\ntheir car here.", "br"),
        (map_corner(380, 230, (-150, -480), 3300, "VISITOR MAP", pins=[(-33, -38), (-1000, 380), (237, 310)],
                    labels=[("CHARLATOWN HARBOUR", (-150, 750))], seed=2), (200, 470), -2.0,
         "Yield. Then yield\nagain. Then go.", "tr"),
        (postcard(_screen("queen-street"), 400, 220, "QUEEN STREET, CHARLATOWN, P.E.I."), (1425, 150), -1.4,
         "Last call downtown.\nYour nan knows their nan.", "bl"),
        (glossy(_screen("macdougalls"), 400, 220), (1440, 470), 1.8, "Breakfast until 11.\nNo exceptions.", "tl"),
    ]
    for piece, (cx, cy), ang, cap, corner in pieces:
        _place(img, _tilt(piece, ang), cx, cy)
    _captions_on(img, pieces, 22)
    _place(img, wordmark(600), W / 2, H / 2 - 30)
    _place(img, _tilt(_tag("THE OFFICIAL PAGE. SORRY.", 40), -1.0), W / 2, H / 2 + 128)
    return img.convert("RGB")


def page_profile(plate=False):
    """The page's picture, 720 x 720, which Facebook shows in a circle and
    as small as 40 px beside a comment: the game's icon (tca and the leaf)
    on plate green, inside the circle with room to spare; or, with plate,
    the licence plate across it, tilted a touch."""
    S = 720
    img = Image.new("RGBA", (S, S), GREEN + (255,))
    yy, xx = np.mgrid[0:S, 0:S]
    k = np.clip(1 - np.hypot(xx - S / 2, yy - S / 2) / (S * 0.7), 0, 1) * 18
    lift = Image.fromarray(k.astype(np.uint8))
    img.paste((255, 255, 255, 255), (0, 0, S, S), lift)
    if plate:
        _place(img, _tilt(wordmark(600), 4.0), S / 2, S / 2)
    else:
        ic = icon_big()
        _place(img, ic, S / 2, S / 2)
    return img.convert("RGB")


def icon_big(size=470):
    """The window icon drawn large (icon() is 256 px)."""
    S = 4
    n = size * S
    img = Image.new("RGBA", (n, n), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    m = int(n * 10 / 256)
    d.rounded_rectangle([m, m, n - m, n - m], radius=int(n * 34 / 256), fill=(8, 8, 8, 255), outline=WHITE,
                        width=int(n * 9 / 256))
    f = font("anton", n * 150 / 256)
    bb = d.textbbox((0, 0), "tca", font=f)
    d.text(((n - (bb[2] + bb[0])) / 2, n * 0.6 - (bb[3] + bb[1]) / 2), "tca", font=f, fill=WHITE)
    img.alpha_composite(_leaf_layer((n, n), n * 0.36, n * 0.07, n * 0.28, line_w=0.0, outer_w=0.0))
    return img.resize((size, size), Image.LANCZOS)



def facebook():
    out = os.path.join(OUT, "facebook")
    os.makedirs(out, exist_ok=True)
    page_cover().save(os.path.join(out, "page_cover.png"), optimize=True)
    page_profile().save(os.path.join(out, "page_profile.png"), optimize=True)
    page_profile(plate=True).save(os.path.join(out, "page_profile_plate.png"), optimize=True)
    fb_cover().save(os.path.join(out, "cover.png"), optimize=True)
    for name, img in facebook_posts().items():
        img.save(os.path.join(out, name + ".png"), optimize=True)


def main():
    if "--spots" in sys.argv:
        print("TCA_SHOT_DIR=/tmp/tca-brand tools/shot.sh --size=1920x1080 --no-hud " +
              " ".join("%s:%s" % kv for kv in SPOTS.items()))
        return
    if "--facebook" in sys.argv:
        facebook()
        print("wrote branding/facebook/ (cover, posts)")
        return
    if "--itch" in sys.argv:
        itch()
        print("wrote branding/itch/ (cover, banner, background)")
        return
    os.makedirs(os.path.join(OUT, "loading"), exist_ok=True)
    wordmark(1200, edition=None).save(os.path.join(OUT, "logo.png"), optimize=True)
    wordmark(1200).save(os.path.join(OUT, "logo_edition.png"), optimize=True)
    wordmark(1000).save(os.path.join(OUT, "title.png"), optimize=True)
    icon().save(os.path.join(OUT, "icon.png"))
    screens = loading_screens()
    for old in os.listdir(os.path.join(OUT, "loading")):
        if old.endswith(".jpg"):
            os.remove(os.path.join(OUT, "loading", old))
    for i, s in enumerate(screens):
        s.save(os.path.join(OUT, "loading", "%02d.jpg" % (i + 1)), quality=88)
    _png_small(screens[0], os.path.join(OUT, "splash.png"))
    itch(screens[0])
    if "--no-boards" not in sys.argv:
        for name, spec in TOURISM.items():
            tourism_billboard(*spec).save(os.path.join(ADS_OUT, name + ".png"), optimize=True)
    print("wrote branding/ (logo, title, icon, splash, loading/) and branding/itch/ (cover, banner, background)")


if __name__ == "__main__":
    main()
