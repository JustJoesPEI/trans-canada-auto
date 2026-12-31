class_name LicenceCard
extends Control
## The character creator's preview, as the photo on an Island driver's
## licence (from Joe's photo of a real one, 2026-12-31): pale green plastic,
## the province in green outlined lettering in both languages with its tree,
## "Driver Licence / Permis de conduire", the photo on the left with your
## signature across its foot, the numbered details printed in black, the
## North Cape wind turbines faint behind them, and the small second photo
## bottom right.
##
## Laid out on the card's own 856 x 540 (the real card's 85.6 x 54 mm, in
## tenths) and scaled to whatever size it's given; keep it at that shape
## (an AspectRatioContainer of RATIO).

const CARD := Vector2(856, 540)
const RATIO := 856.0 / 540.0
const PLASTIC := Color("#e2ebd8")
const PHOTO_SIDE := Color("#dfe7e6")
const BAND := Color("#edf1ea")
const GREEN := Color("#2f7d5c")
const TURBINE := Color(0.42, 0.62, 0.55, 0.42)
const PRINT := Color("#1b1d1f")
const LABEL := Color("#2a2d2f")
## Where the photo sits on the card (it's the creator's whole-body preview,
## so taller than a real licence photo).
const PHOTO := Rect2(58, 76, 214, 292)
const GHOST := Rect2(712, 356, 84, 118)

## The details, keyed by the licence's field numbers: "4d", "4a", "4b", "3",
## "1", "2", "8a", "8b", "15", "16", "18", "9", "9a", "5", "12".
var fields := {}
## Your name, signed across the foot of the photo.
var signature := ""

var photo: SubViewportContainer
var _ghost: TextureRect
var _sign: Label


## The licence number the province gives a name.
static func number_for(who: String) -> int:
	return absi(who.hash()) % 1000000


func _init() -> void:
	clip_contents = false
	mouse_filter = Control.MOUSE_FILTER_PASS
	photo = SubViewportContainer.new()
	photo.stretch = true
	add_child(photo)
	# The small photo is the big one's head and shoulders, faded: the same
	# picture, not another camera.
	_ghost = TextureRect.new()
	_ghost.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_ghost.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_ghost.modulate = Color(1, 1, 1, 0.55)
	_ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_ghost)
	_sign = Label.new()
	_sign.add_theme_font_override("font", HudStyle.pen_font())
	_sign.add_theme_color_override("font_color", PRINT)
	_sign.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_sign)
	resized.connect(_place)


## Hands the small photo the big one's picture, once the viewport's in.
func show_photo(viewport: SubViewport) -> void:
	var head := AtlasTexture.new()
	head.atlas = viewport.get_texture()
	_ghost.texture = head
	_place()


func set_details(details: Dictionary, name_signed: String) -> void:
	fields = details
	signature = name_signed
	_sign.text = name_signed
	queue_redraw()


func _k() -> float:
	return size.x / CARD.x


func _place() -> void:
	var k := _k()
	photo.position = PHOTO.position * k
	photo.size = PHOTO.size * k
	_ghost.position = GHOST.position * k
	_ghost.size = GHOST.size * k
	var head := _ghost.texture as AtlasTexture
	if head != null:
		var vs := photo.size
		head.region = Rect2(vs.x * 0.3, vs.y * 0.02, vs.x * 0.4, vs.y * 0.3)
	_sign.add_theme_font_size_override("font_size", roundi(52.0 * k))
	_sign.position = Vector2(30, 352) * k
	_sign.rotation = -0.05
	queue_redraw()


func _draw() -> void:
	var k := _k()
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(k, k))
	var card := Rect2(Vector2.ZERO, CARD)
	_round(Rect2(Vector2(0, 6), CARD), 30.0, HudStyle.SHADOW)
	_round(card, 30.0, PLASTIC)
	# The pale side the photo's on, and the band along the foot.
	_round(Rect2(0, 0, 310, 540), 30.0, PHOTO_SIDE)
	draw_rect(Rect2(280, 0, 30, 540), PHOTO_SIDE.lerp(PLASTIC, 0.5))
	draw_rect(Rect2(0, 456, 856, 54), BAND)
	_round(Rect2(0, 470, 856, 70), 30.0, BAND)
	for i in 3:
		var wave := PackedVector2Array()
		for j in 44:
			var x := 20.0 + j * 19.0
			wave.append(Vector2(x, 466.0 + i * 7.0 + sin(x * 0.045 + i) * 2.5))
		draw_polyline(wave, Color(0.55, 0.7, 0.78, 0.22), 1.0)
	# North Cape's turbines, faint behind the details.
	_turbine(Vector2(566, 196), 452.0, 118.0, 0.25)
	_turbine(Vector2(612, 330), 452.0, 64.0, 1.4)
	_turbine(Vector2(688, 402), 452.0, 38.0, 0.8)
	_turbine(Vector2(432, 410), 452.0, 30.0, 2.1)
	# The province, outlined green, in both languages, and its tree.
	var slab := FontVariation.new()
	slab.base_font = HudStyle.body_font()
	slab.variation_transform = Transform2D(Vector2(1, 0), Vector2(-0.2, 1), Vector2.ZERO)
	_outlined(slab, Vector2(104, 34), "Prince Eddie Island", 30)
	_outlined(slab, Vector2(104, 64), "Île-du-Prince-Eddie", 30)
	_tree(Vector2(84, 58))
	# What it is.
	var bold := HudStyle.body_font()
	var plain := get_theme_font("font", "Label")
	draw_string(bold, Vector2(744, 34), "CAN", HORIZONTAL_ALIGNMENT_LEFT, -1, 19, PRINT)
	draw_string(bold, Vector2(750, 52), "PE", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, GREEN)
	_right(bold, Vector2(740, 56), "Driver Licence / Permis de conduire", 15, PRINT)
	# The details: the field's number and name, then what it says.
	var rows := [
		["4d", "No/N°", 377, 100, 23],
		["4a", "Iss/Dél", 377, 122, 15],
		["4b", "Exp", 377, 144, 15],
		["3", "DOB/DDN", 574, 144, 23],
		["1", "", 317, 172, 17],
		["2", "", 317, 198, 17],
		["8a", "", 310, 256, 17],
		["8b", "", 310, 284, 17],
		["15", "", 305, 350, 17],
		["16", "Hgt/Taille", 600, 350, 17],
		["18", "Eyes/Yeux", 412, 384, 17],
		["9", "Class/Classe", 412, 416, 17],
		["9a", "End/Mention", 412, 448, 17],
		["5", "DD/Réf", 104, 500, 15],
		["12", "Rest/Cond", 512, 500, 17],
	]
	for r: Array in rows:
		var key := str(r[0])
		var value := str(fields.get(key, ""))
		if value == "" and key != "8a":
			continue
		var at := Vector2(float(r[2]), float(r[3]))
		var num: String = {"8a": "8", "8b": ""}.get(key, key)
		var label := "%s. %s" % [num, r[1]] if str(r[1]) != "" else "%s." % num
		if num != "":
			_right(plain, at - Vector2(6, 0), label, 12, LABEL)
		draw_string(bold if int(r[4]) > 20 else plain, at, value, HORIZONTAL_ALIGNMENT_LEFT, -1, int(r[4]), PRINT)
	# The date of birth again, under the small photo.
	_centred(plain, Vector2(GHOST.get_center().x, 500), str(fields.get("3", "")), 15, PRINT)
	draw_set_transform(Vector2.ZERO)


func _round(r: Rect2, radius: float, col: Color) -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = col
	box.set_corner_radius_all(int(radius))
	box.anti_aliasing = true
	draw_style_box(box, r)


func _right(font: Font, at: Vector2, s: String, sz: int, col: Color) -> void:
	var w := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x
	draw_string(font, at - Vector2(w, 0), s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, col)


func _centred(font: Font, at: Vector2, s: String, sz: int, col: Color) -> void:
	var w := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x
	draw_string(font, at - Vector2(w * 0.5, 0), s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, col)


## Pale letters ringed in green, as the province prints its name.
func _outlined(font: Font, at: Vector2, s: String, sz: int) -> void:
	for i in 12:
		var o := Vector2.from_angle(i * TAU / 12.0) * 1.8
		draw_string(font, at + o, s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, GREEN)
	draw_string(font, at, s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, PLASTIC.lightened(0.4))


## The Island's tree: a round crown on a trunk, on a line of ground.
func _tree(at: Vector2) -> void:
	draw_line(at + Vector2(-16, 0), at + Vector2(16, 0), GREEN, 2.5)
	draw_rect(Rect2(at + Vector2(-2, -12), Vector2(4, 12)), GREEN)
	draw_circle(at + Vector2(0, -19), 11.0, GREEN)
	draw_circle(at + Vector2(-9, -14), 7.0, GREEN)
	draw_circle(at + Vector2(9, -14), 7.0, GREEN)


## A wind turbine: a tapering tower to the ground and three blades.
func _turbine(hub: Vector2, ground: float, blade: float, turn: float) -> void:
	var w := blade * 0.05
	draw_colored_polygon(PackedVector2Array([hub + Vector2(-w * 0.5, 0), hub + Vector2(w * 0.5, 0),
		Vector2(hub.x + w, ground), Vector2(hub.x - w, ground)]), TURBINE)
	for i in 3:
		var a := turn + i * TAU / 3.0
		var dir := Vector2(sin(a), -cos(a))
		var side := Vector2(-dir.y, dir.x) * w * 0.9
		draw_colored_polygon(PackedVector2Array([hub + side, hub + dir * blade, hub - side * 0.4]), TURBINE)
	draw_circle(hub, w * 1.1, TURBINE)
