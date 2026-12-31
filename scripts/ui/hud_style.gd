class_name HudStyle
extends RefCounted
## The interface's look in one place (docs/style.md, "The interface"), so
## every panel matches. It's made of real Island things played straight:
##   * a road sign: plate green with a thin paper border (navigation, the
##     map's frame, prompts, the menu's buttons): sign_panel, sign_button;
##   * a paper card with ink text (the menu's pages, the boxes it asks
##     with, results): paper_card, menu_label, menu_heading;
##   * an ink panel at 88% only where the world must show through (the HUD
##     over the road): panel.
## Small radius, a flat edge, a soft shadow; no gradients, no glow. Text
## over the world is paper with an ink outline. Bebas Neue (the plate's
## lettering) for headings and big numbers, Liberation Sans Bold for the
## buttons, prompts and keys, the body face for reading.
##
## Colour means one thing: plate green for navigation and the brand,
## sticker gold for the key to press and the one number that matters, red
## clay for warnings and the wanted level, field green for money in. On an
## ink panel the clay and field green are lifted a step (WARN, GOOD) so
## they read at a glance; on paper they're used as they are.
##
## Used by the HUD, the minimap and map, the phone and its apps, the menus
## and the settings, the creator, the wanted level and the missions.

# The palette (docs/style.md), sRGB.
const PLATE := Color("#1f6b45")
const PAPER := Color("#f2efe6")
const INK := Color("#1b1d1f")
const CLAY := Color("#b5482e")
const HARBOUR := Color("#2c5a7a")
const FIELD := Color("#4f8a3a")
const GOLD := Color("#f2c230")
# The clapboard set: houses, and the odd accent (an app's icon, a kind of place).
const BUTTER := Color("#f2d27a")
const SEA_GLASS := Color("#8cc3a0")
const SLATE := Color("#6e8fb5")
const BARN := Color("#8a3a2e")
const CREAM := Color("#f2ead2")

const TEXT := PAPER
const DIM := Color("#c4c0b5") ## paper, a step back: units, hints, distances
const ACCENT := GOLD ## keys, the gear, your arrow
const WARN := Color("#e0714f") ## red clay, lifted to read on ink
const GOOD := Color("#86c16a") ## field green, lifted to read on ink
const PANEL := Color(INK, 0.88)
const EDGE := Color(PAPER, 0.14)
const OUTLINE := Color(INK, 0.9)
const SHADOW := Color(0, 0, 0, 0.28)
## Ink on paper, a step back (secondary lines on a card).
const INK_DIM := Color("#5d5f5c")
## Paper's own edge and the rule between things on it.
const PAPER_EDGE := Color("#c9c3b4")
## The waypoint and the route to it (on the minimap, the map and the
## screen): navigation, so plate green, with a paper edge like a sign's.
const WAYPOINT := PLATE
const WAYPOINT_EDGE := PAPER
## A button picked (focus): a sticker gold edge.
const FOCUS := GOLD
const RADIUS := 5
const HEADING_FONT := "res://branding/fonts/BebasNeue-Regular.ttf"
const BODY_FONT := "res://branding/fonts/LiberationSans-Bold.ttf"
const PEN_FONT := "res://branding/fonts/Caveat-Variable.ttf"

static var _bebas: Font
static var _body: Font
static var _pen: Font
static var _print: Font
static var _menu_theme: Theme
static var _grabber: Texture2D
static var _grabber_hot: Texture2D


## Bebas Neue with a little letter spacing (shared, made once).
static func heading_font() -> Font:
	if _bebas == null:
		var f := FontVariation.new()
		f.base_font = load(HEADING_FONT) as Font
		f.spacing_glyph = 1
		_bebas = f
	return _bebas


## Liberation Sans Bold: the sign shop's face, for the HUD and buttons.
static func body_font() -> Font:
	if _body == null:
		_body = load(BODY_FONT) as Font
	return _body


## Caveat: a pen on paper (what someone wrote on the map or the notepad).
static func pen_font() -> Font:
	if _pen == null:
		var f := FontVariation.new()
		f.base_font = load(PEN_FONT) as Font
		f.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): 600}
		_pen = f
	return _pen


## Liberation Sans Bold drawn from a distance field, for print that's
## scaled with a map (street names on the minimap): sharp at any zoom.
static func map_print_font() -> Font:
	if _print == null:
		var src := load(BODY_FONT) as FontFile
		if src != null:
			var f := src.duplicate() as FontFile
			f.multichannel_signed_distance_field = true
			f.msdf_pixel_range = 8
			f.msdf_size = 48
			_print = f
		else:
			_print = body_font()
	return _print


static func _box(bg: Color, radius := RADIUS) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(radius)
	sb.anti_aliasing = true
	return sb


static func _shadow(sb: StyleBoxFlat, size := 6) -> StyleBoxFlat:
	sb.shadow_color = SHADOW
	sb.shadow_size = size
	sb.shadow_offset = Vector2(0, 2)
	return sb


## An ink panel over the world: 88%, a hairline edge, a soft shadow.
## `accent` adds a coloured bar down the left side.
static func panel(accent := Color(0, 0, 0, 0)) -> StyleBoxFlat:
	var sb := _shadow(_box(PANEL), 4)
	sb.border_color = EDGE
	sb.set_border_width_all(1)
	if accent.a > 0.0:
		sb.border_color = accent
		sb.border_width_left = 4
		sb.border_width_top = 0
		sb.border_width_right = 0
		sb.border_width_bottom = 0
	sb.content_margin_left = 14
	sb.content_margin_right = 16
	sb.content_margin_top = 7
	sb.content_margin_bottom = 7
	return sb


## A road sign: plate green, a thin paper border.
static func sign_panel(border := 2) -> StyleBoxFlat:
	var sb := _shadow(_box(PLATE), 5)
	sb.border_color = PAPER
	sb.set_border_width_all(border)
	sb.content_margin_left = 14
	sb.content_margin_right = 16
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	return sb


## A paper card: ink text goes on it.
static func paper_card(margin := 24) -> StyleBoxFlat:
	var sb := _shadow(_box(PAPER), 10)
	sb.border_color = PAPER_EDGE
	sb.set_border_width_all(1)
	sb.set_content_margin_all(margin)
	return sb


## A key cap: the sticker, gold with ink letters ("E", "RB").
static func keycap() -> StyleBoxFlat:
	var sb := _box(GOLD, 4)
	sb.border_color = Color("#b88f14")
	sb.border_width_bottom = 2
	sb.content_margin_left = 8
	sb.content_margin_right = 8
	sb.content_margin_top = 0
	sb.content_margin_bottom = 1
	return sb


## A label over the world (or on an ink panel): `heading` uses Bebas
## Neue, the rest the body face (body_font() where a sign's bold is wanted).
static func label(size: int, heading := false, colour := TEXT, outline := true) -> Label:
	var l := Label.new()
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if heading:
		l.add_theme_font_override("font", heading_font())
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", colour)
	if outline:
		l.add_theme_color_override("font_outline_color", OUTLINE)
		l.add_theme_constant_override("outline_size", 5)
	return l


## A key cap label ("E").
static func key_label(text: String, size := 17) -> Label:
	var k := Label.new()
	k.text = text
	k.mouse_filter = Control.MOUSE_FILTER_IGNORE
	k.add_theme_stylebox_override("normal", keycap())
	k.add_theme_font_override("font", body_font())
	k.add_theme_color_override("font_color", INK)
	k.add_theme_font_size_override("font_size", size)
	k.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	k.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return k


# --- the menus: paper cards and sign buttons ---------------------------------------------------

## Text on a paper card: ink, no outline. `bold` is Liberation Sans Bold,
## otherwise the body face.
static func menu_label(text: String, size := 19, colour := INK, bold := false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", colour)
	l.add_theme_constant_override("outline_size", 0)
	if bold:
		l.add_theme_font_override("font", body_font())
	return l


## A heading on a paper card: Bebas Neue in plate green.
static func menu_heading(text: String, size := 30) -> Label:
	var l := menu_label(text, size, PLATE)
	l.add_theme_font_override("font", heading_font())
	return l


## A button made a road sign: plate green with a paper border and paper
## letters; picked (focus) it gets a sticker gold edge, and a toggle that's
## on turns paper with green letters (so chosen and picked never look
## alike). `secondary` is the quieter one (Cancel, Stay, a setting): paper
## with a green edge, turning green when it's on.
static func sign_button(b: Button, size := 22, secondary := false) -> Button:
	b.add_theme_font_override("font", body_font())
	b.add_theme_font_size_override("font_size", size)
	var normal := _shadow(_box(PAPER if secondary else PLATE), 3)
	normal.border_color = PLATE if secondary else PAPER
	normal.set_border_width_all(2)
	normal.content_margin_left = 16
	normal.content_margin_right = 16
	normal.content_margin_top = 4
	normal.content_margin_bottom = 4
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color("#e4dfd1") if secondary else PLATE.lightened(0.14)
	# On (a toggle, or held down): the other way round.
	var on := normal.duplicate() as StyleBoxFlat
	on.bg_color = PLATE if secondary else PAPER
	on.border_color = PLATE
	var on_hover := on.duplicate() as StyleBoxFlat
	on_hover.bg_color = PLATE.lightened(0.14) if secondary else Color("#e4dfd1")
	var focus := StyleBoxFlat.new()
	focus.draw_center = false
	focus.border_color = FOCUS
	focus.set_border_width_all(3)
	focus.set_corner_radius_all(RADIUS + 1)
	focus.set_expand_margin_all(2)
	focus.anti_aliasing = true
	var off := normal.duplicate() as StyleBoxFlat
	off.bg_color = Color(normal.bg_color, 0.45)
	off.shadow_size = 0
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", on)
	b.add_theme_stylebox_override("hover_pressed", on_hover)
	b.add_theme_stylebox_override("focus", focus)
	b.add_theme_stylebox_override("disabled", off)
	var fg := PLATE if secondary else PAPER
	for s in ["font_color", "font_hover_color", "font_focus_color"]:
		b.add_theme_color_override(s, fg)
	for s in ["font_pressed_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(s, PAPER if secondary else PLATE)
	b.add_theme_color_override("font_disabled_color", Color(fg, 0.6))
	return b


## A circle for a slider's grabber (made once).
static func _dot(fill: Color, ring: Color) -> Texture2D:
	var n := 22
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var c := Vector2(n, n) * 0.5
	for y in n:
		for x in n:
			var d := Vector2(x + 0.5, y + 0.5).distance_to(c)
			var a := clampf(n * 0.5 - 0.5 - d, 0.0, 1.0)
			var col := fill if d < n * 0.5 - 3.0 else ring
			img.set_pixel(x, y, Color(col, a))
	return ImageTexture.create_from_image(img)


## The look of a menu's controls on paper: ink labels, sign buttons,
## green sliders, quiet scroll bars. Set on the root Control of a menu page.
static func menu_theme() -> Theme:
	if _menu_theme != null:
		return _menu_theme
	var t := Theme.new()
	t.default_font_size = 19
	t.set_color("font_color", "Label", INK)
	t.set_constant("outline_size", "Label", 0)
	var b := sign_button(Button.new(), 20)
	for s in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
		t.set_stylebox(s, "Button", b.get_theme_stylebox(s))
	for s in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color", "font_disabled_color"]:
		t.set_color(s, "Button", b.get_theme_color(s))
	t.set_font("font", "Button", body_font())
	b.free()
	# Sliders: an ink track, plate green up to the grabber.
	var track := _box(Color(INK, 0.16), 3)
	track.content_margin_top = 3
	track.content_margin_bottom = 3
	var fill := _box(PLATE, 3)
	fill.content_margin_top = 3
	fill.content_margin_bottom = 3
	t.set_stylebox("slider", "HSlider", track)
	t.set_stylebox("grabber_area", "HSlider", fill)
	t.set_stylebox("grabber_area_highlight", "HSlider", fill)
	var focus := StyleBoxFlat.new()
	focus.draw_center = false
	focus.border_color = FOCUS
	focus.set_border_width_all(3)
	focus.set_corner_radius_all(RADIUS)
	focus.set_expand_margin_all(4)
	t.set_stylebox("focus", "HSlider", focus)
	if _grabber == null:
		_grabber = _dot(PAPER, PLATE)
		_grabber_hot = _dot(GOLD, PLATE)
	t.set_icon("grabber", "HSlider", _grabber)
	t.set_icon("grabber_highlight", "HSlider", _grabber_hot)
	# Scroll bars: a thin ink grabber on nothing.
	for bar in ["VScrollBar", "HScrollBar"]:
		var g := _box(Color(INK, 0.3), 4)
		g.set_content_margin_all(4)
		var gh := _box(Color(INK, 0.5), 4)
		gh.set_content_margin_all(4)
		var empty := StyleBoxFlat.new()
		empty.bg_color = Color(INK, 0.06)
		empty.set_corner_radius_all(4)
		empty.set_content_margin_all(4)
		t.set_stylebox("scroll", bar, empty)
		t.set_stylebox("grabber", bar, g)
		t.set_stylebox("grabber_highlight", bar, gh)
		t.set_stylebox("grabber_pressed", bar, gh)
	# Tooltips and pop-ups: paper.
	t.set_stylebox("panel", "TooltipPanel", paper_card(8))
	t.set_color("font_color", "TooltipLabel", INK)
	_menu_theme = t
	return t


## "450 m", "1.2 km".
static func distance_text(m: float) -> String:
	if m < 950.0:
		return "%d m" % (roundi(m / 10.0) * 10)
	return "%.1f km" % (m / 1000.0)


## The compass point for a heading in the world's x,z plane (-z north).
static func compass(dir: Vector2) -> String:
	if dir.length_squared() < 1e-6:
		return ""
	# Bearing: 0 north, 90 east.
	var bearing := fposmod(rad_to_deg(atan2(dir.x, -dir.y)), 360.0)
	const POINTS := ["N", "NE", "E", "SE", "S", "SW", "W", "NW"]
	return POINTS[int(round(bearing / 45.0)) % 8]
