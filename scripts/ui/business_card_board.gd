class_name BusinessCardBoard
extends CounterBoard
## Tenner's card: printed when he was retired, corrected since, and what
## he wants written across the bottom. One thing to choose. (Joe,
## 2027-01-01.)

const W := 600.0
const H := 340.0
const TOP := 26.0
const TILT := -0.035
const PEN := Color("#1f3a80")


func _design_size() -> Vector2:
	return Vector2(W, TOP + H + 30 + MONEY_BAR_H)


func _right() -> float:
	return 80.0


func _draw() -> void:
	_rows.clear()
	_rows.append(r(0, TOP, W, H))
	var flat := Transform2D.IDENTITY
	var it := item()
	var on := bool(it.get("enabled", true))
	draw_set_transform(Vector2(-4, TOP) * k, TILT)
	_batch.begin()
	DrawnKit.round_box(_batch, flat, r(4, 8, W, H), 5 * k, Color(0, 0, 0, 0.3))
	DrawnKit.round_box(_batch, flat, r(0, 0, W, H), 5 * k, Color("#f4f1e8"))
	DrawnKit.round_box(_batch, flat, r(0, 0, 17, H), 4 * k, Color("#b5322a"))
	var wheel := Vector2(W - 84, 86) * k
	_batch.draw_circle(wheel, 46 * k, HudStyle.INK, false, 10 * k, true)
	_batch.draw_circle(wheel, 13 * k, HudStyle.INK)
	_batch.draw_line(wheel - Vector2(44, 3) * k, wheel + Vector2(44, -3) * k, HudStyle.INK, 10 * k, true)
	_batch.draw_line(wheel, wheel + Vector2(0, 44) * k, HudStyle.INK, 10 * k, true)
	_batch.draw_rect(r(38, H - 122, W - 66, 96), HudStyle.FORM)
	_batch.draw_rect(r(38, H - 122, W - 66, 96), HudStyle.FOCUS, false, 4 * k)
	_batch.flush()
	var body := HudStyle.body_font()
	words(HudStyle.stamp_font(), title.to_upper(), 46, 88, 62, HudStyle.INK)
	words(body, GarageLines.CARD_JOB, 46, 120, 18, HudStyle.INK)
	var x := 46.0 + body.get_string_size(GarageLines.CARD_JOB + " ", HORIZONTAL_ALIGNMENT_LEFT, -1, fs(18)).x / k
	words(body, GarageLines.CARD_WAS, x, 120, 18, HudStyle.INK)
	var w := body.get_string_size(GarageLines.CARD_WAS, HORIZONTAL_ALIGNMENT_LEFT, -1, fs(18)).x / k
	_batch.draw_line(Vector2(x - 4, 115) * k, Vector2(x + w + 4, 112) * k, PEN, 4 * k, true)
	_batch.flush()
	words(HudStyle.pen_font(), GarageLines.CARD_NOW, x + w + 12, 121, 29, PEN)
	words(body, GarageLines.CARD_ALSO, 46, 145, 14, HudStyle.INK_DIM)
	words(HudStyle.pen_font(), str(it.get("name", "")), 54, H - 83, 38, PEN if on else Color(PEN, 0.5))
	var said := message if message != "" else (str(it.get("note", "")) if on else str(it.get("why", "")))
	words(HudStyle.pen_font(), said, 54, H - 48, 26, PEN if on and message == "" else HudStyle.BARN, HORIZONTAL_ALIGNMENT_LEFT, W - 100)
	draw_set_transform(Vector2.ZERO)
	money_bar(W - 510, TOP + H + 26, 440, "Take it", "Hand it back")
