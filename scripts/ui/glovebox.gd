class_name Glovebox
extends Control
## The pause menu (TitleMenu): the glovebox, open, and what's in it, each
## with a paper tag that's the button (MenuItem in its "tag" mode): the
## road map (Map), the registration (Character), the owner's manual
## (Settings and Controls), the phone, a notepad of who's in town
## (Players), the bridge toll stub (Leave town), the keys (Quit), and on
## the door's latch, Resume. Everything in it is something to pick: no
## props for the look (docs/style.md, "every mark means something").
##
## Drawn at a fixed size (SIZE) and scaled down to fit a small window. The
## shapes are a ShapeBatch (a draw call for each thing with print on it);
## the print on the things is text, a call a line.

const SIZE := Vector2(1320, 760)
## Where each tag sits (its middle), by what it's for.
const TAGS := {
	"map": Vector2(250, 118),
	"character": Vector2(640, 76),
	"settings": Vector2(985, 86),
	"controls": Vector2(985, 432),
	"phone": Vector2(880, 612),
	"players": Vector2(1150, 580),
	"leave": Vector2(440, 612),
	"quit": Vector2(215, 610),
	"resume": Vector2(660, 712),
}

const DASH := Color("#34322f")
const DASH_TOP := Color("#46433f")
const BOX := Color("#222120")
const BOX_IN := Color("#161616")
const DOOR := Color("#3e3b38")
const LATCH := Color("#2a2826")
const PAPER := HudStyle.PAPER
const CARD := Color("#fffdf8")
const INK := HudStyle.INK
const INK_DIM := HudStyle.INK_DIM
const ROAD := Color("#fffdf7")
const ROUTE := Color("#f2d27a")
const MANUAL := Color("#283c5c")
const PERMIT_PAPER := Color("#eeede6")
const NAVY := Color("#23336b")
const PERMIT_INK := Color("#2b2d33")
const PAD := Color("#f2e27a")
const STEEL := Color("#bfc0c4")

## Whose car it is, in pen on the registration.
var owner_name := ""
## The registration: the car you're in (or were last in), as a PEI vehicle
## permit prints it (Joe's photo of one, 2026-12-31): "plate", "year",
## "make", "model", "colour", "kg". Empty on foot before any car.
var permit := {}
## Your look, for the photo on the licence lying on the registration.
var look := {}
var _tags := {} ## kind -> MenuItem
var _batch: ShapeBatch
## The transform the shapes are drawn through now (each thing lies at its
## own angle).
var _xf := Transform2D.IDENTITY


func _init() -> void:
	custom_minimum_size = SIZE
	size = SIZE
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_batch = ShapeBatch.new(self)


## Put a tag (a MenuItem) on the thing it's for.
func hold(kind: String, item: MenuItem) -> void:
	_tags[kind] = item
	if item.get_parent() != self:
		if item.get_parent() != null:
			item.get_parent().remove_child(item)
		add_child(item)
	item.mode = "tag"
	if not item.resized.is_connected(_place):
		item.resized.connect(_place)
		item.visibility_changed.connect(queue_redraw)
	_place()


func _place() -> void:
	for kind: String in _tags:
		var item: MenuItem = _tags[kind]
		if item.get_parent() == self:
			item.position = (TAGS[kind] as Vector2) - item.size * 0.5


## Scale it to fit `room` (and keep it in the middle).
func fit(room: Vector2) -> void:
	var k := minf(1.0, minf(room.x / SIZE.x, room.y / SIZE.y))
	scale = Vector2(k, k)
	position = Vector2((room.x - SIZE.x * k) * 0.5, maxf(0.0, room.y - SIZE.y * k))


func _draw() -> void:
	_batch.begin()
	_xf = Transform2D.IDENTITY
	# The dash, right across, and the glovebox open in it.
	_rect(Rect2(-1400, 470, SIZE.x + 2800, 900), DASH)
	_rect(Rect2(-1400, 452, SIZE.x + 2800, 26), DASH_TOP)
	_round(Rect2(40, 20, 1240, 540), 30.0, BOX)
	_round(Rect2(60, 38, 1200, 512), 22.0, BOX_IN)
	# The door, let down on its hinge, and the latch.
	_poly([Vector2(20, 560), Vector2(1300, 560), Vector2(1380, 800), Vector2(-60, 800)], DOOR)
	_round(Rect2(600, 740, 120, 30), 10.0, LATCH)
	# Only what there's a tag on: offline there's no toll stub or notepad.
	# Each thing's print goes on straight after it, so what lies on top of
	# it covers its print too.
	var texts: Array = [] # [transform, font, pos, text, size, colour]
	if _up("map"):
		_road_map(Vector2(250, 260), 5.0, texts)
		_settle(texts)
	if _up("character"):
		_registration(Vector2(640, 264), -3.0, texts)
		_settle(texts)
		_licence(Vector2(590, 412), -7.0, texts)
		_settle(texts)
	if _up("settings") or _up("controls"):
		_manual(Vector2(985, 262), 3.0, texts)
		_settle(texts)
	if _up("leave"):
		_toll(Vector2(385, 555), -7.0, texts)
		_settle(texts)
	if _up("players"):
		_notepad(Vector2(1150, 455), 6.0, texts)
		_settle(texts)
	if _up("phone"):
		_phone(Vector2(880, 470), -14.0)
	if _up("quit"):
		_keys(Vector2(235, 470), 10.0)
	_batch.flush()


## What's gathered drawn, then the print on it.
func _settle(texts: Array) -> void:
	_batch.flush()
	for t: Array in texts:
		draw_set_transform_matrix(t[0])
		draw_string(t[1], t[2], t[3], HORIZONTAL_ALIGNMENT_LEFT, -1, t[4], t[5])
	draw_set_transform_matrix(Transform2D.IDENTITY)
	texts.clear()


func _up(kind: String) -> bool:
	var item: MenuItem = _tags.get(kind)
	return item != null and item.visible and item.get_parent() == self


# --- the things in it ------------------------------------------------------------------------------

func _road_map(at: Vector2, deg: float, texts: Array) -> void:
	_lie(at, deg)
	var w := 360.0
	var h := 250.0
	_shadow(Rect2(-w * 0.5, -h * 0.5, w, h))
	_rect(Rect2(-w * 0.5, -h * 0.5, w, h), Color("#eee7d3"))
	# Streets, a highway with the route along it, the folds.
	for i in 8:
		var x := -w * 0.5 + 24.0 + i * 44.0
		_line(Vector2(x, -h * 0.5 + 60.0), Vector2(x + 34.0, h * 0.5 - 8.0), ROAD, 6.0)
	_line(Vector2(-w * 0.5 + 10.0, 30.0), Vector2(w * 0.5 - 10.0, -16.0), ROUTE, 10.0)
	for x in [-w / 6.0, w / 6.0]:
		_line(Vector2(x, -h * 0.5), Vector2(x, h * 0.5), Color(0, 0, 0, 0.12), 3.0)
	_line(Vector2(-w * 0.5, 6.0), Vector2(w * 0.5, 6.0), Color(0, 0, 0, 0.12), 3.0)
	_rect(Rect2(-w * 0.5, -h * 0.5, w, 54), HudStyle.PLATE)
	_text(texts, HudStyle.heading_font(), Vector2(-w * 0.5 + 20.0, -h * 0.5 + 40.0), "ISLAND ROAD MAP", 34, PAPER)


## The registration, as the province's vehicle permit (Joe's photo of a
## real one): the province across the top, VEHICLE PERMIT in a navy pill,
## small navy labels with the car's details typed after them, the owner
## typed, the registrar's signature, and yours in pen on the line.
func _registration(at: Vector2, deg: float, texts: Array) -> void:
	_lie(at, deg)
	var r := Rect2(-190, -140, 380, 280)
	_shadow(r)
	_rect(r, PERMIT_PAPER)
	var sans := HudStyle.body_font()
	var typed := HudStyle.map_print_font()
	_centred(texts, sans, -112, "PROVINCE OF PRINCE EDDIE ISLAND", 16, NAVY)
	_round(Rect2(-78, -104, 156, 21), 10.0, NAVY)
	_centred(texts, sans, -88, "VEHICLE PERMIT", 13, PERMIT_PAPER)
	_centred(texts, sans, -68, "ISSUED UNDER THE HIGHWAY TRAFFIC ACT", 10, NAVY)
	var dash := "-"
	var rows := [
		[-40.0, [["PLATE", str(permit.get("plate", dash))], ["YEAR", str(permit.get("year", dash))]]],
		[-12.0, [["MAKE", str(permit.get("make", dash)).to_upper()], ["MODEL", str(permit.get("model", dash)).to_upper()]]],
		[16.0, [["COLOR", str(permit.get("colour", dash))], ["MASS (KG)", str(permit.get("kg", dash))]]],
	]
	for row: Array in rows:
		var x := -172.0
		for f: Array in row[1]:
			var lw := sans.get_string_size(str(f[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
			_text(texts, sans, Vector2(x, float(row[0])), str(f[0]), 10, NAVY)
			_text(texts, typed, Vector2(x + lw + 6.0, float(row[0]) + 1.0), str(f[1]), 17, PERMIT_INK)
			x += 178.0
	var who := owner_name.to_upper() if owner_name != "" else "YOU, APPARENTLY"
	_text(texts, typed, Vector2(-172, 52), "VEH OWN  " + who, 16, PERMIT_INK)
	# The registrar's signature, and what it's over.
	var sig := PackedVector2Array()
	for i in 22:
		var t := float(i) / 21.0
		sig.append(Vector2(92.0 + t * 80.0, 82.0 - 10.0 * sin(t * 17.0) * (1.0 - t * 0.5) - t * 8.0))
	for i in sig.size() - 1:
		_line(sig[i], sig[i + 1], PERMIT_INK, 1.6)
	_text(texts, sans, Vector2(104, 100), "REGISTRAR", 8, NAVY)
	_text(texts, sans, Vector2(96, 110), "MOTOR VEHICLES", 8, NAVY)
	# The owner's line, signed in pen.
	_line(Vector2(-172, 114), Vector2(70, 114), PERMIT_INK, 1.2)
	_text(texts, sans, Vector2(-120, 126), "OWNER'S SIGNATURE", 8, PERMIT_INK)
	if owner_name != "":
		_text(texts, HudStyle.pen_font(), Vector2(-160, 108), owner_name, 28, Color("#1d2a5a"))


## Your driver's licence, lying on the registration as it does in the
## glovebox: the creator's card (LicenceCard) small, your photo drawn.
func _licence(at: Vector2, deg: float, texts: Array) -> void:
	_lie(at, deg)
	var r := Rect2(-120, -76, 240, 152)
	_shadow(r)
	_round(r, 14.0, LicenceCard.PLASTIC)
	_round(Rect2(r.position, Vector2(92, r.size.y)), 14.0, LicenceCard.PHOTO_SIDE)
	_rect(Rect2(-40, -76, 12, 152), LicenceCard.PHOTO_SIDE)
	_rect(Rect2(-120, 50, 240, 12), LicenceCard.BAND)
	_round(Rect2(-120, 50, 240, 26), 14.0, LicenceCard.BAND)
	# A turbine, faint behind the details.
	_line(Vector2(40, -20), Vector2(41, 50), LicenceCard.TURBINE, 3.0)
	for i in 3:
		var a := 0.3 + i * TAU / 3.0
		_line(Vector2(40, -20), Vector2(40, -20) + Vector2(sin(a), -cos(a)) * 30.0, LicenceCard.TURBINE, 2.5)
	# Your photo: shoulders in your top, your face and hair.
	var outfit: Dictionary = look.get("outfit", Outfit.default_outfit())
	var top: Color = (outfit.get("top", {}) as Dictionary).get("color", Color(0.66, 0.16, 0.13))
	var skin: Color = look.get("skin", Color(0.87, 0.69, 0.57))
	var hair: Color = look.get("hair", Color(0.23, 0.16, 0.11))
	var c := Vector2(-74, -14)
	_rect(Rect2(c + Vector2(-26, -36), Vector2(52, 72)), Color("#d3dde0"))
	_round(Rect2(c + Vector2(-22, 14), Vector2(44, 30)), 9.0, top)
	_rect(Rect2(c + Vector2(-22, 26), Vector2(44, 10)), top)
	_rect(Rect2(c + Vector2(-5, 4), Vector2(10, 12)), skin.darkened(0.1))
	_round(Rect2(c + Vector2(-13, -26), Vector2(26, 26)), 10.0, hair)
	_round(Rect2(c + Vector2(-11, -20), Vector2(22, 28)), 10.0, skin)
	_rect(Rect2(c + Vector2(-12, -27), Vector2(24, 8)), hair)
	var who := owner_name if owner_name != "" else "Islander"
	var body := HudStyle.body_font()
	var green := LicenceCard.GREEN
	_text(texts, body, Vector2(-112, -56), "Prince Eddie Island", 13, green)
	_text(texts, body, Vector2(28, -58), "Driver Licence", 9, LicenceCard.PRINT)
	_text(texts, body, Vector2(-24, -32), "%06d" % LicenceCard.number_for(who), 14, LicenceCard.PRINT)
	_text(texts, body, Vector2(-24, -12), who.to_upper(), 11, LicenceCard.PRINT)
	_text(texts, body, Vector2(-24, 6), "SAND BAR, PE", 9, LicenceCard.PRINT)
	_text(texts, body, Vector2(-24, 24), "CLASS 5", 9, LicenceCard.PRINT)
	_text(texts, HudStyle.pen_font(), Vector2(-112, 44), who, 20, LicenceCard.PRINT)


func _centred(texts: Array, font: Font, y: float, s: String, sz: int, col: Color) -> void:
	var w := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x
	_text(texts, font, Vector2(-w * 0.5, y), s, sz, col)


func _manual(at: Vector2, deg: float, texts: Array) -> void:
	_lie(at, deg)
	var r := Rect2(-120, -150, 240, 300)
	_shadow(r)
	_rect(r, MANUAL)
	_rect(Rect2(-120, -150, 14, 300), MANUAL.darkened(0.25))
	_rect(Rect2(-86, -6, 180, 3), PAPER)
	_text(texts, HudStyle.heading_font(), Vector2(-84, -62), "OWNER'S", 48, PAPER)
	_text(texts, HudStyle.heading_font(), Vector2(-84, -16), "MANUAL", 48, PAPER)


func _toll(at: Vector2, deg: float, texts: Array) -> void:
	_lie(at, deg)
	var r := Rect2(-62, -110, 124, 220)
	_shadow(r)
	_rect(r, CARD)
	# The torn bottom edge.
	var teeth: Array[Vector2] = []
	for i in 9:
		teeth.append(Vector2(-62 + i * 15.5, 110.0 + (6.0 if i % 2 == 1 else 0.0)))
	_poly([Vector2(-62, 104)] + teeth + [Vector2(62, 104)], CARD)
	_text(texts, HudStyle.heading_font(), Vector2(-48, -76), "BRIDGE", 30, INK)
	_text(texts, HudStyle.heading_font(), Vector2(-48, -46), "TOLL", 30, INK)
	for i in 5:
		_line(Vector2(-48, -20 + i * 22.0), Vector2(48 - (i % 2) * 22.0, -20 + i * 22.0), Color("#bdb6a6"), 3.0)


func _notepad(at: Vector2, deg: float, texts: Array) -> void:
	_lie(at, deg)
	var r := Rect2(-95, -80, 190, 160)
	_shadow(r)
	_rect(r, PAD)
	_rect(Rect2(-95, -80, 190, 14), Color("#c9b54e"))
	_text(texts, HudStyle.pen_font(), Vector2(-80, -30), "who's about", 30, INK)
	for i in 3:
		_line(Vector2(-80, -8 + i * 26.0), Vector2(70 - i * 30.0, -8 + i * 26.0), Color(INK, 0.55), 2.5)


func _phone(at: Vector2, deg: float) -> void:
	_lie(at, deg)
	_shadow(Rect2(-62, -118, 124, 236))
	_round(Rect2(-62, -118, 124, 236), 18.0, Color("#1c1c1e"))
	_round(Rect2(-52, -104, 104, 208), 10.0, Color("#26425a"))
	_line(Vector2(-30, -90), Vector2(40, 60), Color(1, 1, 1, 0.07), 26.0)


func _keys(at: Vector2, deg: float) -> void:
	_lie(at, deg)
	_ring(Vector2(-60, 0), 30.0, 9.0, STEEL)
	_rect(Rect2(-32, -7, 120, 14), STEEL)
	for x in [56.0, 72.0, 88.0]:
		_rect(Rect2(x - 4.0, 7, 8, 14), STEEL)
	_round(Rect2(-110, -46, 44, 34), 8.0, Color("#2b2b2d"))


# --- drawing through the thing's own angle ------------------------------------------------------------

func _lie(at: Vector2, deg: float) -> void:
	_xf = Transform2D(deg_to_rad(deg), at)


func _poly(pts: Array, col: Color) -> void:
	var out := PackedVector2Array()
	for p: Vector2 in pts:
		out.append(_xf * p)
	_batch.draw_colored_polygon(out, col)


func _rect(r: Rect2, col: Color) -> void:
	_poly([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)], col)


func _round(r: Rect2, rad: float, col: Color) -> void:
	var pts: Array = []
	var corners := [[r.end - Vector2(rad, rad), 0.0], [Vector2(r.position.x + rad, r.end.y - rad), 0.5 * PI],
		[r.position + Vector2(rad, rad), PI], [Vector2(r.end.x - rad, r.position.y + rad), 1.5 * PI]]
	for c: Array in corners:
		for i in 7:
			var a: float = c[1] + 0.5 * PI * i / 6.0
			pts.append((c[0] as Vector2) + Vector2(cos(a), sin(a)) * rad)
	_poly(pts, col)


func _shadow(r: Rect2) -> void:
	_rect(Rect2(r.position + Vector2(5, 9), r.size), Color(0, 0, 0, 0.4))


func _line(a: Vector2, b: Vector2, col: Color, width: float) -> void:
	var n := (b - a).orthogonal().normalized() * width * 0.5
	_poly([a + n, b + n, b - n, a - n], col)


func _ring(c: Vector2, r: float, width: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 33:
		var a := TAU * i / 32.0
		pts.append(_xf * (c + Vector2(cos(a), sin(a)) * r))
	_batch.draw_polyline(pts, col, width, true)


func _text(texts: Array, font: Font, pos: Vector2, s: String, sz: int, col: Color) -> void:
	texts.append([_xf, font, pos, s, sz, col])
