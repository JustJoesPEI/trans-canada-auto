class_name HudReceipt
extends Control
## The money, bottom right, as a till receipt (Joe, Dec 2026: the ideas of
## the first mock, "but quieter"). At rest it's a stub: the total on a
## torn-off strip, about the size the plain "$0" was. Paid or charged, it
## prints the line (what it was for, and how much in green or clay) over
## the total for a few seconds, then tears back to the stub.
##
## Shapes in a ShapeBatch (one draw call), then its two or three strings.

const STUB := Vector2(124, 46)
const PRINTED := Vector2(196, 96)
## How long a printed line stays up (s).
const HOLD := 4.0
const PAPER := Color("#faf8f1")
const RULE := Color("#9c988d")
const IN := Color("#1f6b45")
const OUT := Color("#b5482e")

var _total := 0
var _note := ""
var _delta := 0
var _hold := 0.0
var _batch: ShapeBatch


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_horizontal = Control.SIZE_SHRINK_END
	custom_minimum_size = STUB
	_batch = ShapeBatch.new(self)


## The total shown (it counts up to what it is: HUD).
func set_total(amount: int) -> void:
	if amount != _total:
		_total = amount
		queue_redraw()


## Prints a line: `delta` in or out, and what for ("" says which).
func print_line(delta: int, note: String) -> void:
	_delta = delta
	_note = (note if note != "" else ("PAID" if delta > 0 else "SPENT")).to_upper()
	_hold = HOLD
	custom_minimum_size = PRINTED
	queue_redraw()


func _process(delta: float) -> void:
	if _hold > 0.0:
		_hold -= delta
		if _hold <= 0.0:
			custom_minimum_size = STUB
			queue_redraw()


func _draw() -> void:
	var s := custom_minimum_size
	var w := size.x
	var x0 := w - s.x
	_batch.begin()
	# The paper, torn along the foot.
	var pts := PackedVector2Array([Vector2(x0, 0), Vector2(w, 0)])
	var teeth := int(s.x / 12.0)
	for i in range(teeth, -1, -1):
		pts.append(Vector2(x0 + s.x * i / teeth, s.y - (5.0 if i % 2 == 0 else 0.0)))
	_batch.draw_colored_polygon(PackedVector2Array([Vector2(x0 + 3, 4), Vector2(w + 3, 4), Vector2(w + 3, s.y), Vector2(x0 + 3, s.y)]), Color(0, 0, 0, 0.28))
	_batch.draw_colored_polygon(pts, PAPER)
	var printed := _hold > 0.0
	if printed:
		var y := 30.0
		var x := x0 + 10.0
		while x < w - 10.0:
			_batch.draw_rect(Rect2(x, y, 2, 1), RULE)
			x += 6.0
	_batch.flush()
	var bold := HudStyle.body_font()
	var head := HudStyle.heading_font()
	if printed:
		var amount := ("+" if _delta > 0 else "-") + CarModels.dollars(absi(_delta)).trim_prefix("-")
		var aw := bold.get_string_size(amount, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
		draw_string(bold, Vector2(x0 + 10, 22), _note, HORIZONTAL_ALIGNMENT_LEFT, s.x - 30 - aw, 12, HudStyle.INK)
		draw_string(bold, Vector2(w - 10 - aw, 22), amount, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, IN if _delta > 0 else OUT)
	var total := CarModels.dollars(_total)
	var size_t := 42 if printed else 34
	var tw := head.get_string_size(total, HORIZONTAL_ALIGNMENT_LEFT, -1, size_t).x
	draw_string(head, Vector2(x0 + (s.x - tw) * 0.5, s.y - (16.0 if printed else 12.0)), total, HORIZONTAL_ALIGNMENT_LEFT, -1, size_t, HudStyle.INK)
