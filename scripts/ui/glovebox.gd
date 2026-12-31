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
## shapes are one ShapeBatch (one draw call); the print on the things is
## text, a call a line.

const SIZE := Vector2(1320, 760)
## Where each tag sits (its middle), by what it's for.
const TAGS := {
	"map": Vector2(250, 118),
	"character": Vector2(640, 104),
	"settings": Vector2(985, 86),
	"controls": Vector2(985, 432),
	"phone": Vector2(790, 560),
	"players": Vector2(1150, 580),
	"leave": Vector2(540, 610),
	"quit": Vector2(250, 610),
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
const PAD := Color("#f2e27a")
const STEEL := Color("#bfc0c4")

## Whose car it is, in pen on the registration.
var owner_name := ""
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
	var texts: Array = [] # [transform, font, pos, text, size, colour]
	if _up("map"):
		_road_map(Vector2(250, 260), 5.0, texts)
	if _up("character"):
		_registration(Vector2(640, 238), -4.0, texts)
	if _up("settings") or _up("controls"):
		_manual(Vector2(985, 262), 3.0, texts)
	if _up("leave"):
		_toll(Vector2(540, 455), -7.0, texts)
	if _up("players"):
		_notepad(Vector2(1150, 455), 6.0, texts)
	if _up("phone"):
		_phone(Vector2(790, 410), -14.0)
	if _up("quit"):
		_keys(Vector2(270, 470), 10.0)
	_batch.flush()
	for t: Array in texts:
		draw_set_transform_matrix(t[0])
		draw_string(t[1], t[2], t[3], HORIZONTAL_ALIGNMENT_LEFT, -1, t[4], t[5])
	draw_set_transform_matrix(Transform2D.IDENTITY)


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


func _registration(at: Vector2, deg: float, texts: Array) -> void:
	_lie(at, deg)
	var r := Rect2(-160, -100, 320, 200)
	_shadow(r)
	_rect(r, CARD)
	_rect(Rect2(r.position, Vector2(r.size.x, 8)), HudStyle.PLATE)
	for i in 4:
		_line(Vector2(-140, -14 + i * 30.0), Vector2(140, -14 + i * 30.0), Color("#d4cec0"), 2.0)
	_text(texts, HudStyle.heading_font(), Vector2(-140, -54), "VEHICLE REGISTRATION", 30, INK)
	_text(texts, HudStyle.body_font(), Vector2(-140, -22), "OWNER", 13, INK_DIM)
	_text(texts, HudStyle.pen_font(), Vector2(-136, 12), owner_name if owner_name != "" else "you, apparently", 30, HudStyle.PLATE)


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
