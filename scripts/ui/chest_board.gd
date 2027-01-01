class_name ChestBoard
extends CounterBoard
## Red Dirt Kustoms: the shop's red tool chest, a drawer for each kind of
## work, named in marker on masking tape. The one you're on is pulled out a
## little. Inside a drawer it's the same chest, a drawer a part, with its
## price; what it does is on the work order under it. (Joe, 2027-01-01.)

const W := 520.0
const OUT := 26.0 ## how far a picked drawer comes out
const LID := 84.0
const SLIP := 92.0
const RED := Color("#98301f")
const TAPE := Color("#efe9d6")


func _step() -> float:
	return clampf(560.0 / maxi(1, items.size()), 43.0, 69.0)


func _chest_h() -> float:
	return LID + 11 + _step() * maxi(1, items.size()) + 5


func _design_size() -> Vector2:
	return Vector2(OUT + W, _chest_h() + 12 + SLIP + 12 + MONEY_BAR_H)


func _draw() -> void:
	_rows.clear()
	var flat := Transform2D.IDENTITY
	var step := _step()
	var dh := step - 6.0
	var tall := _chest_h()
	_batch.begin()
	DrawnKit.round_box(_batch, flat, r(OUT + 3, 6, W, tall), 9 * k, Color(0, 0, 0, 0.3))
	DrawnKit.round_box(_batch, flat, r(OUT, 0, W, tall), 9 * k, Color("#3a100b"))
	_batch.draw_rect(r(OUT + 3, LID, W - 6, tall - LID - 3), Color("#571710"))
	DrawnKit.round_box(_batch, flat, r(OUT + 3, 3, W - 6, LID - 6), 7 * k, Color("#842719"))
	_batch.draw_rect(r(OUT + 10, 4, W - 20, 2), Color("#b04a3b"))
	for n in 2: # (the picked drawer last, over its neighbours)
		for i in items.size():
			if (i == selected) == (n == 1):
				_drawer(i, LID + 8 + step * i, dh)
	_batch.flush()
	words(HudStyle.stamp_font(), title.to_upper(), OUT + W * 0.5, 60, 44, HudStyle.GOLD, HORIZONTAL_ALIGNMENT_CENTER, W - 50)
	for i in items.size():
		_rows.append(r(OUT + 11, LID + 8 + step * i, W - 22, step))
		_label(i, LID + 8 + step * i, dh)
	_work_order(tall + 12)
	var id := str(item().get("id", ""))
	var verb := "Fit it"
	if id.begins_with("page_"):
		verb = "Open the drawer"
	elif id == "back":
		verb = "Shut it"
	elif id == "sell":
		verb = "Sell it"
	elif id.begins_with("paint_"):
		verb = "Paint it"
	money_bar(OUT + W - 470, tall + 12 + SLIP + 10, 470, verb, "Drive out")


func _drawer(i: int, y: float, dh: float) -> void:
	var on := i == selected
	var x := OUT + 11.0 - (OUT if on else 0.0)
	var w := W - 22.0 + (OUT if on else 0.0)
	var flat := Transform2D.IDENTITY
	DrawnKit.round_box(_batch, flat, r(x, y + (5 if on else 2), w, dh), 3 * k, Color(0, 0, 0, 0.45))
	DrawnKit.round_box(_batch, flat, r(x, y, w, dh), 3 * k, RED.lightened(0.06) if on else RED)
	_batch.draw_rect(r(x + 2, y, w - 4, 2), Color("#c8584b"))
	_batch.draw_rect(r(x + 2, y + dh - 2, w - 4, 2), Color("#5a1710"))
	# The pull along the bottom.
	DrawnKit.round_box(_batch, flat, r(x + 12, y + dh - 14, w - 24, 9), 3 * k, Color("#8b8f90"))
	_batch.draw_rect(r(x + 14, y + dh - 14, w - 28, 3), Color("#e6e7e6"))
	_batch.draw_rect(r(x + 14, y + dh - 7, w - 28, 2), Color("#5c6061"))
	if items[i].has("hex"): # a dab of the paint
		DrawnKit.round_box(_batch, flat, r(OUT + W - 122, y + 4, 30, dh - 22), 3 * k, Color.html(str(items[i]["hex"])))
		DrawnKit.round_box(_batch, flat, r(OUT + W - 122, y + 4, 30, dh - 22), 3 * k, Color("#3a100b"), false, 1.5 * k)
	if on:
		DrawnKit.round_box(_batch, flat, r(x - 1, y - 1, w + 2, dh + 2), 4 * k, HudStyle.FOCUS, false, 4 * k)


## The drawer's tape, and what's in it (or its price) at the right.
func _label(i: int, y: float, dh: float) -> void:
	var it: Dictionary = items[i]
	var x := OUT + 25.0 - (OUT if i == selected else 0.0)
	var on := bool(it.get("enabled", true)) and int(it.get("price", 0)) <= money
	var f := HudStyle.marker_font()
	var px := clampf(dh - 22.0, 17.0, 23.0)
	var right := OUT + W - 25.0
	var said := price_text(it)
	var priced := said != ""
	if not priced and not str(it.get("id", "")) in ["back", "sell"]:
		said = str(it.get("note", ""))
	var name := str(it.get("name", "?"))
	var tw := minf(f.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, fs(px)).x / k, 360.0 if priced else 440.0)
	draw_set_transform(Vector2(x, y + 4) * k, -0.011)
	_batch.draw_rect(r(1, 2, tw + 22, px + 7), Color(0, 0, 0, 0.3))
	_batch.draw_rect(r(0, 0, tw + 22, px + 7), TAPE if on else TAPE.darkened(0.22))
	_batch.flush()
	words(f, name, 11, px + 0.5, px, Color(HudStyle.INK, 1.0 if on else 0.6), HORIZONTAL_ALIGNMENT_LEFT, tw + 1)
	draw_set_transform(Vector2.ZERO)
	if priced:
		words(HudStyle.heading_font(), said, right, y + 4 + px * 0.95, clampf(dh - 15.0, 20.0, 25.0), Color(HudStyle.PAPER, 1.0 if on else 0.6), HORIZONTAL_ALIGNMENT_RIGHT, 60 if it.has("hex") else 150)
	else:
		words(HudStyle.body_font(), said, right, y + 22, 14, Color("#f2dcd4"), HORIZONTAL_ALIGNMENT_RIGHT, maxf(60.0, right - x - tw - 36))


## The shop's work order under the chest: what it does, or what was done.
func _work_order(y: float) -> void:
	var it := item()
	var said := message
	if said == "" and not str(it.get("id", "")).begins_with("page_"): # (a drawer says it on its front)
		said = str(it.get("note", ""))
		if said == "" and not bool(it.get("enabled", true)):
			said = str(it.get("why", ""))
	if said == "":
		said = subtitle
	_batch.draw_rect(r(OUT + 2, y + 4, W, SLIP), Color(0, 0, 0, 0.28))
	_batch.draw_rect(r(OUT, y, W, SLIP), Color("#f4f1e6"))
	_batch.draw_rect(r(OUT, y, W, 21), Color("#2c5a7a"))
	_batch.flush()
	words(HudStyle.heading_font(), "WORK ORDER", OUT + 12, y + 17, 17, HudStyle.PAPER)
	para(HudStyle.pen_font(), said, Vector2(OUT + 14, y + 24), W - 28, SLIP - 27, 23, HudStyle.BARN if message != "" else Color("#1f3a80"))
