class_name BagBoard
extends CounterBoard
## Vern: what he has going, in marker on a torn-open Tim Hardly's bag,
## what each pays beside it and what he'd say about it in pen. A story
## mission of his is the first line. (Joe, 2027-01-01.)

const W := 560.0
const IN := 78.0
const HEAD := 108.0
const FOOT := 148.0
const ROOM := W - IN * 2.0
const PAY := 112.0 ## kept clear for what it pays
const KRAFT := Color("#b98d5c")
const PEN := Color("#1f3a80")


static func _name(it: Dictionary) -> String:
	return str(it.get("short", it.get("name", "")))


func _name_h(it: Dictionary) -> float:
	return HudStyle.marker_font().get_multiline_string_size(_name(it), HORIZONTAL_ALIGNMENT_LEFT, ROOM - PAY, 24).y


func _row_h(it: Dictionary) -> float:
	return 22.0 + _name_h(it) + HudStyle.pen_font().get_multiline_string_size(str(it.get("note", "")), HORIZONTAL_ALIGNMENT_LEFT, ROOM, 23).y


func _bag_h() -> float:
	var h := HEAD + FOOT
	for it: Dictionary in items:
		h += _row_h(it)
	return h


func _design_size() -> Vector2:
	return Vector2(W, _bag_h() + 14 + MONEY_BAR_H)


func _torn(at: Vector2, tall: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for n in 15: # the torn top edge
		out.append((at + Vector2(8 + n * (W - 16) / 14.0, 20.0 if n % 2 == 0 else 7.0 + 4.0 * (n % 3))) * k)
	out.append((at + Vector2(W - 12, tall - 4)) * k)
	out.append((at + Vector2(14, tall)) * k)
	return out


func _draw() -> void:
	_rows.clear()
	var tall := _bag_h()
	_batch.begin()
	_batch.draw_colored_polygon(_torn(Vector2(3, 7), tall), Color(0, 0, 0, 0.3))
	_batch.draw_colored_polygon(_torn(Vector2.ZERO, tall), KRAFT)
	for x: float in [62.0, W - 62.0]: # the folds
		_batch.draw_rect(r(x - 1.5, 24, 3, tall - 30), KRAFT.darkened(0.13))
	_batch.draw_line(Vector2(14, tall - 78) * k, Vector2(W - 11, tall - 84) * k, KRAFT.darkened(0.11), 3 * k, true)
	# What was in it.
	var spot := RegistrationBoard._ring(1.0)
	_batch.draw_colored_polygon(Transform2D(0.0, Vector2(62, 40) * k, 0.0, Vector2(W - 108, tall - 54) * k) * spot, Color(0.35, 0.2, 0.08, 0.28))
	_batch.draw_colored_polygon(Transform2D(0.0, Vector2(32, 20) * k, 0.0, Vector2(W - 122, tall - 44) * k) * spot, Color(0.35, 0.2, 0.08, 0.2))
	var y := HEAD
	for i in items.size():
		var h := _row_h(items[i])
		_rows.append(r(IN - 12, y, ROOM + 24, h))
		y += h
	if selected < _rows.size():
		DrawnKit.round_box(_batch, Transform2D.IDENTITY, _rows[selected], 4 * k, KRAFT.lightened(0.14))
		DrawnKit.round_box(_batch, Transform2D.IDENTITY, _rows[selected], 4 * k, HudStyle.FOCUS, false, 4 * k)
	_batch.flush()
	var mark := HudStyle.marker_font()
	draw_set_transform(Vector2(IN, 66) * k, -0.035)
	words(mark, title.to_upper(), 0, 0, 33, HudStyle.INK)
	draw_set_transform(Vector2.ZERO)
	words(mark, subtitle, IN, 94, 17, Color(HudStyle.INK, 0.8), HORIZONTAL_ALIGNMENT_LEFT, ROOM)
	for i in items.size():
		_line(items[i], _rows[i].position.y / k)
	# Under it all: what he says back, or why not, or the usual.
	var it := item()
	var said := message if message != "" else ("" if bool(it.get("enabled", true)) else str(it.get("why", "")))
	if said == "":
		draw_set_transform(Vector2(W * 0.5, y + 38) * k, 0.018)
		words(mark, "EAT THIS WHEN YOU'RE DONE", 0, 0, 19, HudStyle.INK, HORIZONTAL_ALIGNMENT_CENTER)
		draw_set_transform(Vector2.ZERO)
	else:
		para(mark, said, Vector2(IN, y + 8), ROOM, 54, 19, Color("#7d1c14"))
	# The bag's own print.
	draw_set_transform(Vector2(IN - 8, tall - 52) * k, -0.14)
	DrawnKit.round_box(_batch, Transform2D.IDENTITY, r(0, 0, 150, 42), 21 * k, Color("#9c2338", 0.62), false, 3 * k)
	_batch.flush()
	words(HudStyle.pen_font(), "Tim Hardly's", 75, 29, 27, Color("#9c2338", 0.72), HORIZONTAL_ALIGNMENT_CENTER)
	draw_set_transform(Vector2.ZERO)
	money_bar(W - 500, tall + 14, 440, str(it.get("verb", "Take it")), "Never met him")


func _line(it: Dictionary, y: float) -> void:
	var on := bool(it.get("enabled", true))
	var a := 1.0 if on else 0.5
	var mark := HudStyle.marker_font()
	var h := _name_h(it)
	para(mark, _name(it), Vector2(IN, y + 8), ROOM - PAY, h + 2, 24, Color(HudStyle.INK, a))
	if int(it.get("pay", 0)) > 0:
		words(mark, CarModels.dollars(int(it["pay"])), W - IN, y + 42, 33, Color(Color("#0f4a30"), a), HORIZONTAL_ALIGNMENT_RIGHT, PAY)
	para(HudStyle.pen_font(), str(it.get("note", "")), Vector2(IN, y + 10 + h), ROOM, 120, 23, Color(PEN, a))
