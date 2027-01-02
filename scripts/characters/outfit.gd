class_name Outfit
extends RefCounted
## What a person is wearing: one garment in each slot (hat, top, bottom,
## shoes), each a kind from the lists below and its colours.
##
## An outfit is plain data, a Dictionary, so it can be saved, sent over the
## network or edited in a menu. PeopleKit makes the clothes part of the
## person's single mesh, so whatever they wear they're still one draw call,
## nothing pokes through, and the clothes move with the body.
##
##   {
##     "hat":    {"kind": "toque", "color": Color(...)},
##     "top":    {"kind": "hoodie", "color": Color(...), "trim": Color(...),
##                "print": "gentle_island", "back": "", "patch": ""},
##     "bottom": {"kind": "jeans", "color": Color(...)},
##     "shoes":  {"kind": "boots", "color": Color(...), "trim": Color(...)},
##   }
##
## "trim" is the second colour: a T-shirt's collar, a hoodie's cuffs, a
## bomber's knit bands, a varsity jacket's sleeves, a flannel's plaid, a
## shoe's sole. Leave it out to get a shade that goes with the main colour.
##
## Tops and hats can carry prints from PRINTS (names, "" for none): "print"
## on the front (big on a T-shirt or hoodie, a small logo on the chest of a
## jacket, on the front of a cap or toque), "back" across the back, and
## "patch" on the left sleeve.

## Kinds for each slot, in menu order, with the names shown to players.
const KINDS := {
	"hat": {"none": "No hat", "toque": "Toque", "cap": "Ball cap"},
	"top": {"tshirt": "T-shirt", "longsleeve": "Long-sleeve shirt", "hoodie": "Hoodie", "flannel": "Flannel shirt",
		"jacket": "Fall jacket", "bomber": "Bomber jacket", "denim": "Jean jacket", "varsity": "Varsity jacket",
		"puffer": "Puffer jacket", "polo": "Polo shirt", "jersey": "Hockey jersey", "hivis": "Hi-vis vest", "scrubs": "Scrubs",
		"slicker": "Rain slicker"},
	"bottom": {"jeans": "Jeans", "trousers": "Trousers", "joggers": "Joggers", "shorts": "Shorts", "leggings": "Leggings",
		"skirt": "Skirt", "scrubs": "Scrub pants"},
	"shoes": {"sneakers": "Sneakers", "boots": "Boots", "dress": "Dress shoes", "workboots": "Work boots", "rubber": "Rubber boots"},
}

const SLOTS := ["hat", "top", "bottom", "shoes"]

## Graphics that can go on clothes, in the order of their tiles on
## textures/clothing/prints.png (drawn by tools/make_clothing_prints.py).
## All made-up Island brands and sayings.
const PRINTS := {
	"spud_co": "Red Clay Spud Co.",
	"canada_gull": "Canada Gull",
	"gentle_island": "The Rowdy Island",
	"from_away": "From Away (inspected)",
	"whos_your_father": "Who's Your Father?",
	"pay_to_leave": "Free to Come. Pay to Leave.",
	"spud_kings": "Spud Kings hockey",
	"varsity_s": "Varsity S",
	"mussel_beach": "Mussel Beach Gym",
	"potholes": "University Ave. Pothole Society",
	"tim_hardlys": "Tim Hardly's",
	"lobster_supper": "Lobster Supper",
	"island_time": "Island Time",
	"mainlanders": "Mainlanders Go Home",
	"red_mud": "Red Mud Racing",
	"tca": "Trans-Canada Auto",
}

## Uniform pieces: built like the rest but never offered in the character
## menu. "duty" is an officer's duty shirt under a vest carrier, with a duty
## belt (its "trim" is the vest's colour; "force" says whose: "city" or
## "fip"); "forage_cap" a peaked cap ("trim" the band, "band": "check" for
## the city's black and white or "plain"). Trousers can carry a "stripe"
## colour down the outside of each leg.
## "turnout" is a firefighter's coat (and, as a bottom, the bunker pants)
## in tan with lime and silver reflective bands ("trim" the band); "medic"
## a paramedic's uniform top with a reflective band and a belt
## ("trim" the band); "fire_helmet" the traditional helmet ("trim" its
## front shield). Trousers can carry reflective "bands" round the shins.
const UNIFORM_KINDS := {"hat": ["forage_cap", "fire_helmet"], "top": ["duty", "turnout", "medic"], "bottom": ["turnout"], "shoes": []}

## Lettering and patches for uniforms, on their own sheet
## (textures/clothing/uniform_prints.png, drawn by
## tools/make_uniform_prints.py), numbered after PRINTS'.
const UNIFORM_PRINTS := {
	"police_back": "POLICE (back of a vest)",
	"fip_back": "POLICE / PIF FIP (back of a vest)",
	"cps_patch": "Charlatown Police shoulder patch",
	"fip_patch": "FIP shoulder flash",
	"iwwb_back": "IWWB / WEE-WOO BRIGADE (back of a turnout coat)",
	"paramedic_back": "PARAMEDIC / ISLAND BOO-BOO BUS (back)",
	"ibbb_patch": "Island Boo-Boo Bus shoulder patch",
	"iwwb_patch": "Island Wee-Woo Brigade shoulder patch",
}

## Everyday prints on the uniforms' sheet's spare tiles, numbered after
## UNIFORM_PRINTS' (tools/make_uniform_prints.py draws them).
const EXTRA_PRINTS := {
	"doctor_list": "Still On The List",
	"rent_once": "Rent Was $650 Once",
	"public_works": "Charlatown Public Works (back)",
	"minor_hockey": "Charlatown Minor Hockey",
	"mussel_co": "Two-Tide Mussel Co.",
	"spuddash": "SpudDash courier",
}

## The ink that carries each print, where it's a colour a garment could be
## (sRGB): the crowd's colourways keep a print off a garment near it (red
## clay on a red tee vanished; the 2027-01-02 clothing pass). Prints in
## cream are left out: on a pale garment they print dark (the shader).
const PRINT_INK := {
	"spud_co": Color(0.69, 0.25, 0.15), "from_away": Color(0.77, 0.13, 0.15), "mainlanders": Color(0.77, 0.13, 0.15),
	"red_mud": Color(0.77, 0.13, 0.15), "lobster_supper": Color(0.77, 0.13, 0.15), "tim_hardlys": Color(0.77, 0.13, 0.15),
	"canada_gull": Color(0.1, 0.16, 0.3), "spud_kings": Color(0.1, 0.16, 0.3),
}


## The first of `colours`, from `at` on, that `print` reads on; `at`'s own
## if none does (no draws from the crowd's random numbers, so everyone's
## town still dresses its people alike).
static func colour_for_print(print: String, colours: Array, at: int) -> Color:
	var c: Color = colours[at % colours.size()]
	if not PRINT_INK.has(print):
		return c
	var ink: Color = PRINT_INK[print]
	var lum := func(c: Color) -> float: return c.r * 0.3 + c.g * 0.59 + c.b * 0.11
	for k in colours.size():
		var o: Color = colours[(at + k) % colours.size()]
		# Apart in colour and in lightness: red on black or green is far off
		# in hue and still sank into the shirt.
		if Vector3(o.r - ink.r, o.g - ink.g, o.b - ink.b).length() > 0.3 and absf(lum.call(o) - lum.call(ink)) > 0.22:
			return o
	return c


## Prints that carry their own ground (a badge, a patch, a sign): their
## pale inks are on that, not the garment, so they never print dark on a
## pale one (Tim Hardly's lettering went dark on its own red badge).
const OWN_GROUND := ["canada_gull", "spud_kings", "tim_hardlys", "tca", "minor_hockey", "cps_patch", "fip_patch",
	"ibbb_patch", "iwwb_patch"]


## What the shader's print_tiles takes for a print: its tile + 1 (0 for
## none), plus 100 for one with its own ground (OWN_GROUND).
static func print_slot(name: String) -> float:
	return print_tile(name) + 1 + (100 if name in OWN_GROUND else 0)


## Which kinds of top take which prints.
const FRONT_BIG := ["tshirt", "longsleeve", "hoodie"] # "print" is the big chest graphic
const HAS_PATCH := ["bomber", "puffer", "jacket", "denim"] # can have a sleeve patch


## Tile number on the prints sheet, or -1 for none.
static func print_tile(name: String) -> int:
	var i := PRINTS.keys().find(name)
	if i < 0 and UNIFORM_PRINTS.has(name):
		return PRINTS.size() + UNIFORM_PRINTS.keys().find(name)
	if i < 0 and EXTRA_PRINTS.has(name):
		return PRINTS.size() + UNIFORM_PRINTS.size() + EXTRA_PRINTS.keys().find(name)
	return i


static func has_print(name: String) -> bool:
	return PRINTS.has(name) or UNIFORM_PRINTS.has(name) or EXTRA_PRINTS.has(name)


## The player's starting look: red fall jacket, jeans, sneakers.
static func default_outfit() -> Dictionary:
	return {
		"hat": {"kind": "none", "color": Color(0.15, 0.2, 0.32)},
		"top": {"kind": "jacket", "color": Color(0.66, 0.16, 0.13), "trim": Color(0.82, 0.8, 0.74)},
		"bottom": {"kind": "jeans", "color": Color(0.21, 0.25, 0.34)},
		"shoes": {"kind": "sneakers", "color": Color(0.16, 0.12, 0.1), "trim": Color(0.86, 0.84, 0.8)},
	}


## Fills in anything missing (a slot, a kind, a colour) so the builder can
## rely on every field being there. Unknown kinds fall back to the default.
static func complete(outfit: Dictionary) -> Dictionary:
	var base := default_outfit()
	var out := {}
	for slot: String in SLOTS:
		var g: Dictionary = (base[slot] as Dictionary).duplicate()
		var given: Dictionary = outfit.get(slot, {})
		for key: String in given:
			g[key] = given[key]
		if not (KINDS[slot] as Dictionary).has(g["kind"]) and not g["kind"] in UNIFORM_KINDS[slot]:
			g["kind"] = base[slot]["kind"]
		if not given.has("trim"):
			g["trim"] = default_trim(slot, g["kind"], g["color"])
		for key: String in ["print", "back", "patch"]:
			if not g.has(key) or not has_print(g[key]):
				g[key] = ""
		out[slot] = g
	return out


## A second colour that suits the first, for garments given only one.
static func default_trim(slot: String, kind: String, color: Color) -> Color:
	match slot:
		"top":
			match kind:
				"hoodie", "puffer":
					return color.darkened(0.25)
				"bomber":
					return color.darkened(0.55) # the knit bands
				"varsity":
					return Color(0.92, 0.89, 0.82) # cream leather sleeves
				"jersey":
					return Color(0.93, 0.91, 0.86) # the stripes
				"hivis":
					return Color(0.82, 0.9, 0.12) # the vest, lime
				"polo", "scrubs", "slicker":
					return color.darkened(0.2)
				"flannel":
					return Color(0.1, 0.1, 0.12) # buffalo check
				"denim":
					return Color(0.72, 0.45, 0.2) # copper buttons, orange stitching
			return color.lightened(0.15)
		"shoes":
			match kind:
				"sneakers":
					return Color(0.86, 0.84, 0.8)
				"workboots":
					return Color(0.86, 0.66, 0.16) # the yellow stitching
			return Color(0.08, 0.07, 0.06)
	return color.darkened(0.2)


## Older looks gave only colours (top, under, bottom, shoes, hat): a jacket,
## jeans, sneakers and, if the hat colour isn't clear, a toque.
static func from_colours(look: Dictionary) -> Dictionary:
	var hat: Color = look.get("hat", Color(0, 0, 0, 0))
	var o := {
		"hat": {"kind": "toque" if hat.a > 0.0 else "none", "color": Color(hat.r, hat.g, hat.b)},
		"top": {"kind": "jacket", "color": look.get("top", Color(0.66, 0.16, 0.13)), "trim": look.get("under", Color(0.82, 0.8, 0.74))},
		"bottom": {"kind": "jeans", "color": look.get("bottom", Color(0.21, 0.25, 0.34))},
		"shoes": {"kind": "sneakers", "color": look.get("shoes", Color(0.16, 0.12, 0.1))},
	}
	return complete(o)


## Everyday clothes for a pedestrian in Charlottetown in late fall: mostly
## jackets and hoodies, jeans, a fair few toques and ball caps, and plenty
## of local brands.
static func random(rng: RandomNumberGenerator) -> Dictionary:
	var tops := [Color(0.2, 0.33, 0.45), Color(0.55, 0.18, 0.16), Color(0.25, 0.38, 0.28), Color(0.78, 0.74, 0.66),
		Color(0.25, 0.25, 0.27), Color(0.7, 0.52, 0.22), Color(0.4, 0.28, 0.42), Color(0.85, 0.85, 0.83), Color(0.12, 0.13, 0.15)]
	var denim := [Color(0.21, 0.25, 0.34), Color(0.17, 0.2, 0.3), Color(0.3, 0.38, 0.5), Color(0.12, 0.12, 0.13)]
	var cloth := [Color(0.4, 0.35, 0.28), Color(0.33, 0.33, 0.3), Color(0.15, 0.15, 0.17), Color(0.45, 0.42, 0.36)]
	var hats := [Color(0.15, 0.2, 0.32), Color(0.5, 0.12, 0.12), Color(0.82, 0.8, 0.74), Color(0.2, 0.3, 0.22), Color(0.12, 0.12, 0.13)]
	var top_kind: String = _pick(rng, {"jacket": 2.5, "hoodie": 3.0, "puffer": 1.5, "bomber": 1.0, "denim": 1.0,
		"flannel": 1.2, "varsity": 0.4, "longsleeve": 1.0, "tshirt": 0.8, "polo": 0.6, "jersey": 0.5, "hivis": 0.4,
		"scrubs": 0.3, "slicker": 0.4})
	var bottom_kind: String = _pick(rng, {"jeans": 5.0, "trousers": 2.0, "joggers": 1.5, "shorts": 0.4})
	var shoe_kind: String = _pick(rng, {"sneakers": 5.0, "boots": 2.0, "dress": 1.0, "workboots": 1.2,
		"rubber": 1.5 if top_kind == "slicker" else 0.15})
	var hat_kind: String = _pick(rng, {"none": 5.0, "toque": 2.5, "cap": 1.5})
	var bottoms: Array = denim if bottom_kind == "jeans" else cloth
	var shoe_colours := [Color(0.1, 0.1, 0.1), Color(0.45, 0.33, 0.22), Color(0.86, 0.85, 0.82), Color(0.25, 0.2, 0.16)]
	var top_at := rng.randi() % tops.size()
	var top := {"kind": top_kind, "color": tops[top_at]}
	var sayings := ["spud_co", "canada_gull", "gentle_island", "from_away", "whos_your_father", "pay_to_leave", "spud_kings",
		"mussel_beach", "potholes", "tim_hardlys", "lobster_supper", "island_time", "mainlanders", "red_mud", "tca",
		"doctor_list", "rent_once"]
	match top_kind:
		"tshirt", "longsleeve", "hoodie":
			if rng.randf() < 0.7:
				top["print"] = sayings[rng.randi() % sayings.size()]
				top["color"] = colour_for_print(top["print"], tops, top_at)
		"varsity":
			top["color"] = [Color(0.12, 0.16, 0.32), Color(0.45, 0.1, 0.12), Color(0.1, 0.25, 0.15)][rng.randi() % 3]
			top["print"] = "varsity_s"
			top["back"] = "spud_kings"
		"puffer":
			top["patch"] = "canada_gull"
		"bomber":
			top["color"] = [Color(0.29, 0.33, 0.22), Color(0.1, 0.12, 0.16), Color(0.12, 0.12, 0.12)][rng.randi() % 3]
			if rng.randf() < 0.5:
				top["patch"] = "canada_gull"
			if rng.randf() < 0.25:
				top["back"] = ["spud_kings", "tca", "red_mud", "spud_co"][rng.randi() % 4]
		"denim":
			top["color"] = [Color(0.3, 0.42, 0.6), Color(0.22, 0.3, 0.45), Color(0.5, 0.6, 0.72)][rng.randi() % 3]
			if rng.randf() < 0.3:
				top["back"] = ["spud_co", "red_mud", "mainlanders", "lobster_supper"][rng.randi() % 4]
		"flannel":
			top["color"] = [Color(0.6, 0.12, 0.12), Color(0.15, 0.3, 0.2), Color(0.2, 0.3, 0.5), Color(0.75, 0.6, 0.2)][rng.randi() % 4]
		"polo":
			# Work polos: the coffee shop's, the courier's, the game's own.
			if rng.randf() < 0.55:
				top["print"] = ["spuddash", "tim_hardlys", "tca"][rng.randi() % 3]
				if top["print"] == "spuddash":
					top["color"] = Color(0.12, 0.13, 0.16)
				elif top["print"] == "tim_hardlys":
					top["color"] = Color(0.55, 0.11, 0.1)
		"jersey":
			top["color"] = [Color(0.12, 0.16, 0.32), Color(0.5, 0.1, 0.12), Color(0.1, 0.25, 0.15), Color(0.85, 0.85, 0.83)][rng.randi() % 4]
			top["trim"] = Color(0.93, 0.91, 0.86) if top["color"].v < 0.6 else Color(0.12, 0.16, 0.32)
			top["print"] = ["minor_hockey", "spud_kings"][rng.randi() % 2]
		"hivis":
			# A city crew or a contractor: the vest over a work shirt.
			top["color"] = [Color(0.2, 0.22, 0.26), Color(0.33, 0.33, 0.3), Color(0.12, 0.13, 0.15)][rng.randi() % 3]
			top["trim"] = [Color(0.82, 0.9, 0.12), Color(0.95, 0.45, 0.1)][rng.randi() % 2]
			if rng.randf() < 0.6:
				top["back"] = "public_works"
		"scrubs":
			top["color"] = [Color(0.2, 0.5, 0.55), Color(0.16, 0.22, 0.4), Color(0.42, 0.3, 0.52), Color(0.3, 0.5, 0.35)][rng.randi() % 4]
		"slicker":
			# Oilskins: fisherman's yellow, or the orange.
			top["color"] = [Color(0.92, 0.72, 0.12), Color(0.9, 0.42, 0.12), Color(0.2, 0.3, 0.22)][rng.randi() % 3]
			if rng.randf() < 0.4:
				top["back"] = "mussel_co"
	var hat_at := rng.randi() % hats.size()
	var hat := {"kind": hat_kind, "color": hats[hat_at]}
	if hat_kind == "cap" and rng.randf() < 0.6:
		hat["print"] = ["spud_kings", "spud_co", "tca", "red_mud", "canada_gull", "tim_hardlys"][rng.randi() % 6]
		hat["color"] = colour_for_print(hat["print"], hats, hat_at)
	var bottom := {"kind": bottom_kind, "color": bottoms[rng.randi() % bottoms.size()]}
	if top_kind == "scrubs":
		bottom = {"kind": "scrubs", "color": top["color"]} # scrubs come as a set
	return complete({
		"hat": hat,
		"top": top,
		"bottom": bottom,
		"shoes": {"kind": shoe_kind, "color": shoe_colours[rng.randi() % shoe_colours.size()]},
	})


static func _pick(rng: RandomNumberGenerator, weights: Dictionary) -> String:
	var total := 0.0
	for w: float in weights.values():
		total += w
	var r := rng.randf() * total
	for key: String in weights:
		r -= float(weights[key])
		if r <= 0.0:
			return key
	return weights.keys()[0]
