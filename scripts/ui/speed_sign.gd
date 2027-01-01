class_name SpeedSign
extends Control
## The speedometer: a white speed limit sign as the province puts them up,
## except it says what you're doing (Joe's pick of three, 2027-01-01). The
## revs run along its foot, with the shift window in sticker gold and the
## red past the redline, and the tab hung under it is the gear: gold with
## an arrow to the next one when it's time to change up, the same in red,
## pulsing, on the limiter. ("EASE UP" was tried there: confusing.)
##
## Hud.set_speed and set_revs say what it shows. Redrawn only when that
## changes, its shapes in one draw call.

const SIZE := Vector2(122, 180)
const SIGN := Rect2(2, 2, 116, 126)
const TAB := Rect2(13, 133, 94, 42)
const BAR := Rect2(15, 107, 90, 9)
const WHITE := Color("#fbfaf5")

var kmh := -1
var gear := ""
var rpm := 0.0
var redline := 0.0
## Where the shift window starts (Car.shift_rpm), 0 for none (the automatic).
var shift_at := 0.0
## On the limiter, and this is the pulse's lit beat.
var limit_lit := false
var limiting := false
var _batch: ShapeBatch
var _shown := []


func _init() -> void:
	custom_minimum_size = SIZE
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_batch = ShapeBatch.new(self)


## Time to change up: into the window (or on the limiter in it), and there's
## a gear to go to.
func shift_up() -> bool:
	return redline > 0.0 and shift_at > 0.0 and rpm >= shift_at


## What the tab says.
func tab_text() -> String:
	if gear == "":
		return ""
	if shift_up():
		var parts := gear.split(" ")
		parts[0] = str(int(parts[0]) + 1)
		return " ".join(parts)
	return "GEAR " + gear


## The rev bar's end: a little past the redline.
func _top() -> float:
	return ceilf((redline + 300.0) / 500.0) * 500.0


func update() -> void:
	var now := [kmh, tab_text(), shift_up(), limit_lit, redline, shift_at, roundi(rpm / _top() * BAR.size.x) if redline > 0.0 else 0]
	if now != _shown:
		_shown = now
		queue_redraw()


func _draw() -> void:
	var flat := Transform2D.IDENTITY
	var ink := HudStyle.INK
	var tab := tab_text()
	_batch.begin()
	DrawnKit.round_box(_batch, flat, Rect2(SIGN.position + Vector2(2, 3), SIGN.size), 8, Color(0, 0, 0, 0.35))
	DrawnKit.round_box(_batch, flat, SIGN, 8, WHITE)
	DrawnKit.round_box(_batch, flat, SIGN.grow(-4.5), 5, ink, false, 2.5)
	if redline > 0.0:
		var top := _top()
		var at := func(v: float) -> float: return BAR.size.x * clampf(v / top, 0.0, 1.0)
		_batch.draw_rect(BAR, Color("#dedbd0"))
		if shift_at > 0.0:
			_batch.draw_rect(Rect2(BAR.position + Vector2(at.call(shift_at), 0), Vector2(at.call(redline) - at.call(shift_at), BAR.size.y)), HudStyle.GOLD)
		_batch.draw_rect(Rect2(BAR.position + Vector2(at.call(redline), 0), Vector2(BAR.size.x - at.call(redline), BAR.size.y)), HudStyle.CLAY)
		_batch.draw_rect(Rect2(BAR.position, Vector2(at.call(rpm), BAR.size.y)), HudStyle.CLAY if limit_lit else ink)
	var up := shift_up()
	var face := HudStyle.CLAY if limit_lit else (HudStyle.GOLD if up else WHITE)
	var letter := WHITE if limit_lit else ink
	var font := HudStyle.body_font()
	var size_px := 19 if not up else 24
	var w := font.get_string_size(tab, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x
	var arrow := 24.0 if up else 0.0
	while w + arrow > TAB.size.x - 14.0:
		size_px -= 1
		w = font.get_string_size(tab, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x
	var x := TAB.get_center().x - (w + arrow) * 0.5
	if tab != "":
		DrawnKit.round_box(_batch, flat, Rect2(TAB.position + Vector2(2, 3), TAB.size), 6, Color(0, 0, 0, 0.35))
		DrawnKit.round_box(_batch, flat, TAB, 6, face)
		DrawnKit.round_box(_batch, flat, TAB.grow(-3.5), 4, letter, false, 2.0)
		if up:
			var c := TAB.get_center().y
			_batch.draw_colored_polygon(PackedVector2Array([Vector2(x, c + 7), Vector2(x + 9, c - 8), Vector2(x + 18, c + 7)]), letter)
	_batch.flush()
	draw_string(font, Vector2(SIGN.position.x, 28), "DOING", HORIZONTAL_ALIGNMENT_CENTER, SIGN.size.x, 15, ink)
	var n := str(maxi(kmh, 0))
	var px := 74 if n.length() < 3 else 52
	var mid := 66.0 if redline > 0.0 else 74.0
	draw_string(font, Vector2(SIGN.position.x, mid + px * 0.36), n, HORIZONTAL_ALIGNMENT_CENTER, SIGN.size.x, px, ink)
	if tab != "":
		draw_string(font, Vector2(x + arrow, TAB.get_center().y + size_px * 0.36), tab, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, letter)
