#!/usr/bin/env python3
"""Print ads for the reference cars, in the game's world: the Hanaka
Civique, the Fjord Halfton 150 and the Fjord Bucko, each over a picture
taken in the town (tools/shot.sh with "+ad_MODEL_COLOUR_DIST_TURN", see
tools/shot_server.gd).

    python3 tools/make_car_ads.py SHOTS_DIR OUT_DIR

SHOTS_DIR holds ad_civique.png, ad_halfton.png and ad_bucko.png. Every
word follows docs/voice.md (the copy is in its "Pending Joe" until he
says yes). Three formats, as rule 8 asks: a glossy magazine page, a farm
paper's half page, a tourism brochure.
"""
import os
import sys

from PIL import Image, ImageDraw, ImageFont, ImageFilter

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
FONTS = os.path.join(ROOT, "branding", "fonts")
SHOTS, OUT = sys.argv[1], sys.argv[2]
W, H = 1200, 1600

PAPER = (242, 239, 230)
INK = (27, 29, 31)
NEWSPRINT = (232, 226, 210)
HANAKA_RED = (204, 0, 0)
FJORD_BLUE = (19, 58, 124)
PLATE_GREEN = (31, 107, 69)
CLAY = (181, 72, 46)


def font(name, size):
	paths = {
		"anton": os.path.join(FONTS, "Anton-Regular.ttf"),
		"bebas": os.path.join(FONTS, "BebasNeue-Regular.ttf"),
		"slab": os.path.join(FONTS, "AlfaSlabOne-Regular.ttf"),
		"hand": os.path.join(FONTS, "Caveat-Variable.ttf"),
		"sans": os.path.join(FONTS, "LiberationSans-Bold.ttf"),
		"plain": "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf",
		"serif": "/usr/share/fonts/truetype/dejavu/DejaVuSerif.ttf",
		"serif_b": "/usr/share/fonts/truetype/dejavu/DejaVuSerif-Bold.ttf",
	}
	return ImageFont.truetype(paths[name], size)


def wrap(d, text, f, width):
	lines = []
	for para in text.split("\n"):
		words = para.split(" ")
		line = ""
		for w in words:
			t = (line + " " + w).strip()
			if d.textlength(t, font=f) <= width:
				line = t
			else:
				lines.append(line)
				line = w
		lines.append(line)
	return lines


def text_block(d, xy, text, f, fill, width, gap=1.25):
	x, y = xy
	asc, desc = f.getmetrics()
	step = int((asc + desc) * (gap - 0.25)) # the font's own line height
	for line in wrap(d, text, f, width):
		d.text((x, y), line, font=f, fill=fill)
		y += step
	return y


def photo(name, box, crop):
	"""The town picture, cropped to the car (crop: left, top, right, bottom
	as shares of the picture) and fitted to box (w, h)."""
	im = Image.open(os.path.join(SHOTS, name)).convert("RGB")
	w, h = im.size
	c = im.crop((int(crop[0] * w), int(crop[1] * h), int(crop[2] * w), int(crop[3] * h)))
	bw, bh = box
	s = max(bw / c.width, bh / c.height)
	c = c.resize((int(c.width * s + 0.5), int(c.height * s + 0.5)), Image.LANCZOS)
	l, t = (c.width - bw) // 2, (c.height - bh) // 2
	return c.crop((l, t, l + bw, t + bh))


def fjord_oval(img, cx, cy, w):
	"""The Fjord oval: blue, a thin light ring, the name in white."""
	h = int(w * 0.42)
	d = ImageDraw.Draw(img)
	d.ellipse((cx - w // 2, cy - h // 2, cx + w // 2, cy + h // 2), fill=(225, 228, 232))
	d.ellipse((cx - w // 2 + 5, cy - h // 2 + 5, cx + w // 2 - 5, cy + h // 2 - 5), fill=FJORD_BLUE)
	f = font("hand", int(h * 0.78))
	tw = d.textlength("Fjord", font=f)
	d.text((cx - tw / 2, cy - h * 0.52), "Fjord", font=f, fill=(255, 255, 255))


def hanaka_mark(d, x, y, size):
	f = font("slab", size)
	d.text((x, y), "HANAKA", font=f, fill=HANAKA_RED)
	return d.textlength("HANAKA", font=f)


# --- the Civique: a glossy magazine page ----------------------------------------------------

def civique():
	img = Image.new("RGB", (W, H), (255, 255, 255))
	img.paste(photo("ad_civique.png", (W, 820), (0.08, 0.12, 0.9, 0.8)), (0, 0))
	d = ImageDraw.Draw(img)
	y = 860
	f = font("anton", 92)
	y = text_block(d, (70, y), "IT GOES WHERE\nYOU POINT IT.", f, INK, W - 140, 1.0) + 14
	f = font("serif", 30)
	y = text_block(d, (70, y), "Half the Island learned to drive in a Civique. The other half learned in their father's.", f, INK, W - 140) + 24
	f = font("plain", 25)
	body = ("Front-wheel drive for February. Light steering for the mall lot in December. "
		"A hatch that swallows a hockey bag, a dog and a Saturday at Countess Auto.\n"
		"The back seat folds flat for the move to Stratford, and the move back.")
	y = text_block(d, (70, y), body, f, (60, 62, 66), W - 140, 1.4) + 30
	f = font("serif_b", 40)
	text_block(d, (70, y), "Holds everything you own. Your landlord's working on that.", f, HANAKA_RED, W - 140, 1.2)
	d.line((70, H - 120, W - 70, H - 120), fill=(210, 210, 210), width=2)
	mw = hanaka_mark(d, 70, H - 100, 54)
	d.text((80 + mw + 20, H - 84), "Civique", font=font("hand", 54), fill=INK)
	d.text((W - 520, H - 78), "Shown in Samba Green Pearl. Pearl is extra. So is everything.", font=font("plain", 15), fill=(120, 120, 120))
	img.save(os.path.join(OUT, "ad_civique.png"))


# --- the Halfton: a farm paper's half page --------------------------------------------------

def halfton():
	img = Image.new("RGB", (W, H), NEWSPRINT)
	d = ImageDraw.Draw(img)
	# The paper's furniture: a rule, the section, the page.
	d.text((60, 40), "THE ISLAND FARMER  ·  CLASSIFIED & EQUIPMENT  ·  PAGE 14", font=font("bebas", 34), fill=(90, 84, 72))
	d.line((60, 84, W - 60, 84), fill=INK, width=4)
	f = font("anton", 120)
	y = text_block(d, (60, 104), "BUILT FOR THE FIELD.", f, INK, W - 120, 1.0)
	f = font("serif", 44)
	y = text_block(d, (62, y + 22), "Bought for the grocery store.", f, (60, 54, 44), W - 120) + 20
	ph = photo("ad_halfton.png", (W - 120, 760), (0.12, 0.08, 0.92, 0.78))
	# Newsprint colour: a warm, slightly flat photo.
	ph = Image.blend(ph, Image.new("RGB", ph.size, (210, 198, 172)), 0.18)
	img.paste(ph, (60, y))
	d.rectangle((60, y, W - 61, y + 759), outline=INK, width=3)
	y += 790
	col = (W - 150) // 2
	f = font("serif", 25)
	left = ("The Fjord Halfton 150. A regular cab, four-wheel drive, and six and a half feet of box: "
		"room for forty bags of seed, a calf, or the clear bags you missed on Tuesday.")
	right = ("A V8 that idles all morning at the co-op while the news gets caught up on. "
		"Chrome step bumper, because somebody always has to stand on something.")
	text_block(d, (60, y), left, f, INK, col, 1.35)
	text_block(d, (90 + col, y), right, f, INK, col, 1.35)
	y += 230
	d.line((60, y, W - 60, y), fill=INK, width=2)
	f = font("anton", 70)
	tw = d.textlength("FOUR-WHEEL DRIVE. TWO PARKING SPACES.", font=f)
	if tw > W - 300:
		f = font("anton", int(70 * (W - 300) / tw))
	d.text((60, y + 22), "FOUR-WHEEL DRIVE. TWO PARKING SPACES.", font=f, fill=INK)
	fjord_oval(img, W - 140, H - 70, 170)
	d.text((60, H - 70), "Shown in Bright Canyon Red. Mud sold separately, mostly to men who'll wash it off.", font=font("plain", 17), fill=(90, 84, 72))
	img.save(os.path.join(OUT, "ad_halfton.png"))


# --- the Bucko: a tourism brochure ----------------------------------------------------------

def bucko():
	img = Image.new("RGB", (W, H), PAPER)
	img.paste(photo("ad_bucko.png", (W, 1080), (0.18, 0.06, 0.98, 0.86)), (0, 0))
	d = ImageDraw.Draw(img)
	# The brochure's band across the picture: "Discover", the way the
	# tourism board does it.
	band = Image.new("RGBA", (W, 230), (31, 107, 69, 235))
	img.paste(band, (0, 850), band)
	d = ImageDraw.Draw(img)
	d.text((60, 868), "Discover", font=font("hand", 76), fill=(242, 194, 48))
	d.text((60, 940), "ALL OF IT.", font=font("anton", 112), fill=(255, 255, 255))
	y = 1110
	f = font("serif", 30)
	y = text_block(d, (60, y), "The Fjord Bucko goes anywhere on the Island. Anywhere is about three hours, end to end.", f, INK, W - 120) + 16
	f = font("plain", 25)
	body = ("Four-wheel drive and a removable hardtop. A bench in the back for the cousins. "
		"Enough ground clearance for the highest point in the province, all 142 metres of it, in second gear.")
	y = text_block(d, (60, y), body, f, (60, 62, 66), W - 120, 1.4) + 26
	f = font("serif_b", 40)
	text_block(d, (60, y), "Built for off-road. The province calls it a road.", f, CLAY, W - 280, 1.2)
	fjord_oval(img, W - 150, H - 90, 190)
	d.text((60, H - 60), "Shown in Light Smoke Metallic with the XLT two-tone. The hardtop comes off. It mostly stays on.", font=font("plain", 17), fill=(100, 100, 100))
	img.save(os.path.join(OUT, "ad_bucko.png"))


if __name__ == "__main__":
	os.makedirs(OUT, exist_ok=True)
	civique()
	halfton()
	bucko()
	print("ads in", OUT)
