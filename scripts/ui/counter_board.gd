class_name CounterBoard
extends Control
## A counter's card drawn as the thing that shop would really have up
## (docs/style.md, the interface), in place of CounterMenu's plain card:
## LetterBoard (Ervin's), WindshieldBoard (Gerald's used lot), FlyerBoard
## (Maple Tire), ChestBoard (Red Dirt Kustoms), MachineBoard (the parkades),
## ClipboardBoard (Delayed & Lost), RegistrationBoard (the Gamma),
## StallBoard (your parking), BagBoard (Vern), BusinessCardBoard (Tenner),
## SlipBoard (everyone with a story mission). CounterMenu
## still does the choosing, the paying and the keys; a board is given what
## to show (`show_state`) and only draws it, and says what the mouse is on.
##
## Laid out in px at 900 high and drawn `k` times that size. Redrawn only
## when something on it changes, never every frame.

signal hovered(index: int)
signal picked(index: int)

const MONEY_BAR_H := 42.0
## px the HUD's receipt and hopper take up the bottom right corner (theirs
## don't grow with the screen).
const RECEIPT := 190.0

var k := 1.0
var title := ""
var subtitle := ""
var items: Array = []
var selected := 0
var money := 0
## What just happened ("Every hopper's full."), "" for nothing.
var message := ""
## The keys' names: {"choose", "close"}.
var keys := {"choose": "E", "close": "Esc"}
## Where each item is, for the mouse (px on this Control).
var _rows: Array[Rect2] = []
var _batch: ShapeBatch


## A board by its name in a counter's "look" (null for the plain card).
static func make(look: String) -> CounterBoard:
	match look:
		"letters":
			return LetterBoard.new()
		"windshield":
			return WindshieldBoard.new()
		"flyer":
			return FlyerBoard.new()
		"chest":
			return ChestBoard.new()
		"machine":
			return MachineBoard.new()
		"clipboard":
			return ClipboardBoard.new()
		"registration":
			return RegistrationBoard.new()
		"stall":
			return StallBoard.new()
		"bag":
			return BagBoard.new()
		"business_card":
			return BusinessCardBoard.new()
		"slip":
			return SlipBoard.new()
	return null


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_batch = ShapeBatch.new(self)


func show_state(state: Dictionary) -> void:
	for key: String in state:
		set(key, state[key])
	queue_redraw()


## Its size at 900 high, for what's on it now.
func _design_size() -> Vector2:
	return Vector2(400, 400)


## How many items are side by side: more than one, and left and right pick too.
func columns() -> int:
	return 1


## The item one step that way from the one picked (round the ends).
func step(way: Vector2i) -> int:
	var n := maxi(1, items.size())
	var c := columns()
	if way.x != 0 or c <= 1:
		return posmod(selected + way.x + way.y, n)
	var to := selected + way.y * c
	if to >= n:
		return selected % c
	if to < 0: # the lowest one in this column
		to = selected % c + ((n - 1 - selected % c) / c) * c
	return to


## px from the screen's right edge, at 900 high.
func _right() -> float:
	return 60.0


## As big as the screen's height says, on the right, centred up and down.
func fit(vp: Vector2) -> void:
	var d := _design_size()
	k = minf(clampf(vp.y / 900.0, 0.4, 2.4), (vp.y - 32.0) / d.y)
	size = d * k
	# A little over the middle, clear of the till receipt in the corner.
	position = Vector2(vp.x - size.x - _right() * k, maxf(12.0, minf((vp.y - size.y) * 0.5 - 48.0 * k, vp.y - RECEIPT - size.y))).round()
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if not event is InputEventMouse:
		return
	var at := (event as InputEventMouse).position
	for i in _rows.size():
		if _rows[i].has_point(at):
			if event is InputEventMouseButton and (event as InputEventMouseButton).pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
				picked.emit(i)
			elif event is InputEventMouseMotion and i != selected:
				hovered.emit(i)
			accept_event()
			return


func item() -> Dictionary:
	return items[selected] if selected >= 0 and selected < items.size() else {}


## What an item costs, or why it can't be had ("Owned").
static func price_text(it: Dictionary) -> String:
	if not bool(it.get("enabled", true)):
		return str(it.get("why_short", "—"))
	if it.has("price_text"):
		return str(it["price_text"])
	var p := int(it.get("price", 0))
	return CarModels.dollars(p) if p > 0 else ("Free" if p == 0 else "")


# --- drawing, in px at 900 high ----------------------------------------------------------------

func r(x: float, y: float, w: float, h: float) -> Rect2:
	return Rect2(Vector2(x, y) * k, Vector2(w, h) * k)


func fs(px: float) -> int:
	return maxi(8, roundi(px * k))


## Text with its left end (or middle, or right end) at x, its baseline at y.
func words(font: Font, text: String, x: float, y: float, px: float, c: Color, align := HORIZONTAL_ALIGNMENT_LEFT, fit_w := 0.0) -> void:
	var s := fs(px)
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, s).x
	if fit_w > 0.0 and w > fit_w * k:
		s = maxi(8, int(s * fit_w * k / w))
		w = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, s).x
	var left := x * k
	if align == HORIZONTAL_ALIGNMENT_CENTER:
		left -= w * 0.5
	elif align == HORIZONTAL_ALIGNMENT_RIGHT:
		left -= w
	draw_string(font, Vector2(left, y * k), text, HORIZONTAL_ALIGNMENT_LEFT, -1, s, c)


## Words wrapped in a box from `at` (its top left), written smaller when
## there's more of them than fits in `tall`. Returns how tall they came out.
func para(font: Font, text: String, at: Vector2, wide: float, tall: float, px: float, c: Color) -> float:
	var h := 0.0
	while true:
		h = font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, wide * k, fs(px)).y / k
		if h <= tall or px <= 11.0:
			break
		px -= 1.0
	draw_multiline_string(font, Vector2(at.x * k, at.y * k + font.get_ascent(fs(px))), text, HORIZONTAL_ALIGNMENT_LEFT, wide * k, fs(px), -1, c)
	return h


## The paper strip under a board: your money (or `left` instead), and the
## two keys (no `choose`, only the one that closes it).
func money_bar(x: float, y: float, w: float, choose: String, close: String, left := "") -> void:
	var xf := Transform2D(0.0, Vector2.ZERO)
	DrawnKit.round_box(_batch, xf, Rect2(r(x, y, w, MONEY_BAR_H).position + Vector2(0, 2) * k, Vector2(w, MONEY_BAR_H) * k), 4.0 * k, Color(0, 0, 0, 0.28))
	DrawnKit.round_box(_batch, xf, r(x, y, w, MONEY_BAR_H), 4.0 * k, HudStyle.PAPER)
	_batch.flush()
	var f := HudStyle.body_font()
	var right := x + w - 13.0
	for pair: Array in [[str(keys["close"]), close], [str(keys["choose"]), choose]]:
		if str(pair[1]) == "":
			continue
		var tw := f.get_string_size(str(pair[1]), HORIZONTAL_ALIGNMENT_LEFT, -1, fs(14)).x / k
		words(f, str(pair[1]), right - tw, y + 26, 14, HudStyle.INK)
		var kw := maxf(24.0, f.get_string_size(str(pair[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, fs(14)).x / k + 14.0)
		var cap := r(right - tw - 7.0 - kw, y + 9, kw, 24)
		HudStyle.keycap().draw(get_canvas_item(), cap)
		words(f, str(pair[0]), right - tw - 7.0 - kw * 0.5, y + 26, 14, HudStyle.INK, HORIZONTAL_ALIGNMENT_CENTER)
		right -= tw + kw + 7.0 + 16.0
	words(HudStyle.heading_font(), left if left != "" else CarModels.dollars(money), x + 13, y + 31, 27, HudStyle.INK, HORIZONTAL_ALIGNMENT_LEFT, right - x - 13.0)
