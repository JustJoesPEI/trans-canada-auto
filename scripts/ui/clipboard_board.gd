class_name ClipboardBoard
extends CounterBoard
## Delayed & Lost's counters: the clipboard dispatch hands out of the
## window. A job's street and what it pays are printed, what the client
## said is written in, and what your licence doesn't cover yet is stamped
## NOT YET. An item's "note" is its printed line, and after a line break
## the part that's in handwriting. (Joe, 2027-01-01.)

const W := 560.0
const IN := 22.0 ## the board showing round the paper
const TOP := 46.0
const HEAD := 86.0
const NOTE := 78.0
const LOGO := "res://textures/signs/delayed_lost_board.png"
const PEN := Color("#1f3a80")
const PAPER := Color("#f4f1e6")
const ROOM := W - IN * 2.0 - 32.0


var _logo: Texture2D ## kept: a texture let go before the frame is drawn comes out white


func _row_h(it: Dictionary) -> float:
	var parts := _parts(it)
	if parts[0] == "" and parts[1] == "":
		return 50.0
	var h := 46.0
	if parts[0] != "":
		h += HudStyle.body_font().get_multiline_string_size(parts[0], HORIZONTAL_ALIGNMENT_LEFT, ROOM - (120 if _locked(it) else 0), 14).y
	if parts[1] != "":
		h += HudStyle.pen_font().get_multiline_string_size(parts[1], HORIZONTAL_ALIGNMENT_LEFT, ROOM, 23).y
	return h


## [printed, written] under an item's name.
func _parts(it: Dictionary) -> PackedStringArray:
	var note := str(it.get("note", ""))
	return PackedStringArray([note.get_slice("\n", 0), note.get_slice("\n", 1) if note.contains("\n") else ""])


func _locked(it: Dictionary) -> bool:
	return str(it.get("id", "")).begins_with("locked_")


func _paper_h() -> float:
	var h := HEAD + NOTE
	for it: Dictionary in items:
		h += _row_h(it)
	return maxf(h, 480.0)


func _design_size() -> Vector2:
	return Vector2(W, 16 + TOP + _paper_h() + 20 + 14 + MONEY_BAR_H)


func _draw() -> void:
	_rows.clear()
	var flat := Transform2D.IDENTITY
	var tall := _paper_h()
	draw_set_transform(Vector2(0, 16) * k)
	_batch.begin()
	DrawnKit.round_box(_batch, flat, r(3, 7, W, TOP + tall + 20), 14 * k, Color(0, 0, 0, 0.32))
	DrawnKit.round_box(_batch, flat, r(0, 0, W, TOP + tall + 20), 14 * k, Color("#5d3f22"))
	DrawnKit.round_box(_batch, flat, r(2, 2, W - 4, TOP + tall + 16), 12 * k, Color("#8a6239"))
	_batch.draw_rect(r(IN + 1, TOP + 3, W - IN * 2, tall), Color(0, 0, 0, 0.25))
	_batch.draw_rect(r(IN, TOP, W - IN * 2, tall), PAPER)
	_batch.draw_rect(r(IN, TOP + HEAD - 3, W - IN * 2, 3), HudStyle.INK)
	var y := TOP + HEAD
	for i in items.size():
		var h := _row_h(items[i])
		_rows.append(r(IN, y + 16, W - IN * 2, h))
		if i == selected:
			_batch.draw_rect(r(IN, y, W - IN * 2, h), HudStyle.FORM)
		_batch.draw_rect(r(IN, y + h - 2, W - IN * 2, 2), Color("#b9b4a2"))
		y += h
	if selected < items.size():
		_batch.draw_rect(Rect2(_rows[selected].position - Vector2(-2, 15) * k, _rows[selected].size - Vector2(4, 4) * k), HudStyle.FOCUS, false, 4 * k)
	# The clip.
	DrawnKit.round_box(_batch, flat, r(W * 0.5 - 90, 8, 180, 48), 7 * k, Color(0, 0, 0, 0.25))
	DrawnKit.round_box(_batch, flat, r(W * 0.5 - 90, 5, 180, 48), 7 * k, Color("#a9aeb2"))
	DrawnKit.round_box(_batch, flat, r(W * 0.5 - 90, 5, 180, 7), 3 * k, Color("#dfe2e4"))
	DrawnKit.round_box(_batch, flat, r(W * 0.5 - 38, -14, 76, 30), 12 * k, Color("#8b9094"))
	_batch.draw_circle(Vector2(W * 0.5, 0) * k, 7 * k, Color("#4b3016"))
	_batch.flush()
	if _logo == null:
		_logo = load(LOGO) as Texture2D
	draw_texture_rect(_logo, r(IN + 16, TOP + 24, 128, 50), false)
	var right := W - IN - 16
	words(HudStyle.body_font(), title.trim_prefix("Delayed & Lost ").capitalize() + " sheet", right, TOP + 48, 13, HudStyle.INK_DIM, HORIZONTAL_ALIGNMENT_RIGHT)
	words(HudStyle.body_font(), subtitle, right, TOP + 66, 13, HudStyle.INK_DIM, HORIZONTAL_ALIGNMENT_RIGHT, 330)
	y = TOP + HEAD
	for i in items.size():
		_line(items[i], y)
		y += _row_h(items[i])
	if message != "":
		_say(TOP + tall - NOTE + 12)
	draw_set_transform(Vector2.ZERO)
	var it := item()
	var verb := "Take it"
	if str(it.get("id", "")) == "refresh":
		verb = "Ask"
	elif int(it.get("price", 0)) > 0:
		verb = "Buy"
	money_bar(0, 16 + TOP + tall + 32, 370, verb, "Leave it")


func _line(it: Dictionary, y: float) -> void:
	var x := IN + 16
	var right := W - IN - 16
	var on := bool(it.get("enabled", true)) and int(it.get("price", 0)) <= money
	var ink := HudStyle.INK if on else Color("#85847a")
	var parts := _parts(it)
	var name := str(it.get("name", "?"))
	if str(it.get("id", "")) == "refresh": # asked for, not printed
		words(HudStyle.pen_font(), name, x, y + 33, 28, PEN)
		return
	var price := "" if _locked(it) else price_text(it)
	if price == "—" or price == "Free":
		price = ""
	var pw := HudStyle.heading_font().get_string_size(price, HORIZONTAL_ALIGNMENT_LEFT, -1, fs(30)).x / k
	words(HudStyle.heading_font(), name.to_upper(), x, y + 32, 28, ink, HORIZONTAL_ALIGNMENT_LEFT, right - x - pw - 14)
	words(HudStyle.heading_font(), price, right, y + 34, 30, HudStyle.PLATE if on else ink, HORIZONTAL_ALIGNMENT_RIGHT)
	var at := y + 36
	if parts[0] != "":
		at += para(HudStyle.body_font(), parts[0], Vector2(x, at), ROOM - (120 if _locked(it) else 0), 60, 14, HudStyle.INK_DIM if on else ink)
	if parts[1] != "":
		para(HudStyle.pen_font(), parts[1], Vector2(x, at), ROOM, 64, 23, PEN if on else ink)
	if _locked(it):
		var was := Vector2(0, 16) * k
		draw_set_transform(was + Vector2(right - 120, y + 16) * k, -0.1)
		DrawnKit.round_box(_batch, Transform2D.IDENTITY, r(0, 0, 116, 34), 4 * k, Color(HudStyle.CLAY, 0.85), false, 3.5 * k)
		_batch.flush()
		words(HudStyle.heading_font(), "NOT YET", 58, 28, 29, Color(HudStyle.CLAY, 0.85), HORIZONTAL_ALIGNMENT_CENTER)
		draw_set_transform(was)


## What dispatch says back, on a sticky at the foot of the page.
func _say(y: float) -> void:
	draw_set_transform(Vector2(IN + 14, 16 + y) * k, -0.012)
	_batch.draw_rect(r(2, 4, W - IN * 2 - 28, NOTE - 16), Color(0, 0, 0, 0.22))
	_batch.draw_rect(r(0, 0, W - IN * 2 - 28, NOTE - 16), HudStyle.BUTTER)
	_batch.flush()
	para(HudStyle.pen_font(), message, Vector2(12, 2), W - IN * 2 - 52, NOTE - 20, 23, HudStyle.BARN)
