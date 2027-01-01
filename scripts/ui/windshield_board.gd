class_name WindshieldBoard
extends CounterBoard
## Gerald's used lot: what he'll give you, in yellow marker across a
## windshield, the way every car on the lot has its price. The lot's card
## over the glass, the wipers along the bottom. One thing to choose, so
## it's the offer and the two keys. (Joe, 2027-01-01.)

const W := 600.0
const H := 530.0
const GLASS_Y := 84.0
const YELLOW := Color("#e6f24a")
const RUBBER := Color("#15181a")


func _design_size() -> Vector2:
	return Vector2(W, H)


func _right() -> float:
	return 48.0


## The windshield's outline: curved along the top and bottom. `i` px in.
func _pane(i: float) -> PackedVector2Array:
	var tl := Vector2(70 + i, GLASS_Y + 10 + i)
	var tr := Vector2(W - 70 - i, GLASS_Y + 10 + i)
	var br := Vector2(W - 4 - i * 1.25, GLASS_Y + 346 - i)
	var bl := Vector2(4 + i * 1.25, GLASS_Y + 346 - i)
	var out := PackedVector2Array()
	for n in 17:
		var t := n / 16.0
		out.append((tl.lerp(tr, t) + Vector2(0, -12.0 * sin(PI * t))) * k)
	for n in 17:
		var t := n / 16.0
		out.append((br.lerp(bl, t) + Vector2(0, 18.0 * sin(PI * t))) * k)
	return out


func _draw() -> void:
	_rows.clear()
	_rows.append(r(0, GLASS_Y, W, 370))
	_batch.begin()
	_batch.draw_colored_polygon(_pane(0.0), RUBBER)
	_batch.flush()
	# The glass, lighter where the sky's in it (the top left).
	var pane := _pane(13.0)
	var cols := PackedColorArray()
	for p in pane:
		var t := clampf((p.x / (W * k)) * 0.45 + ((p.y / k - GLASS_Y) / 350.0) * 0.7, 0.0, 1.0)
		cols.append(Color("#5d7f90").lerp(Color("#22323a"), t))
	draw_polygon(pane, cols)
	_batch.draw_colored_polygon(PackedVector2Array([Vector2(118, GLASS_Y + 18) * k, Vector2(222, GLASS_Y + 13) * k, Vector2(116, GLASS_Y + 342) * k, Vector2(40, GLASS_Y + 336) * k]), Color(1, 1, 1, 0.07))
	# The wipers, parked.
	for a: Array in [[Vector2(58, 361), Vector2(308, 330)], [Vector2(304, 363), Vector2(552, 328)]]:
		_batch.draw_line(((a[0] as Vector2) + Vector2(0, GLASS_Y)) * k, ((a[1] as Vector2) + Vector2(0, GLASS_Y)) * k, Color("#0c0e0f"), 6.0 * k, true)
	_batch.flush()
	var it := item()
	var mark := HudStyle.marker_font()
	var mid := W * 0.5
	var offer := int(it.get("offer", 0))
	draw_set_transform(Vector2.ZERO, 0.0)
	_tilted(mark, str(it.get("short", it.get("name", "Nothing today"))).to_upper(), Vector2(mid, GLASS_Y + (92 if offer > 0 else 160)), 35, YELLOW, -0.03, W - 190.0)
	if offer > 0:
		_tilted(mark, CarModels.dollars(offer), Vector2(mid, GLASS_Y + 204), 106, YELLOW, -0.045, W - 130.0)
		var under := PackedVector2Array()
		for n in 13:
			var t := n / 12.0
			under.append(Vector2(lerpf(110, W - 110, t), GLASS_Y + 236 - 12.0 * sin(PI * t * 0.8)) * k)
		_batch.draw_polyline(under, YELLOW, 6.5 * k, true)
		_batch.flush()
	# What he says about it, or what just happened.
	var said := message
	if said == "":
		said = str(it.get("note", "")) if bool(it.get("enabled", true)) else str(it.get("why", ""))
	if said != "":
		var room := W - 150.0
		draw_multiline_string(mark, Vector2((mid - room * 0.5) * k, (GLASS_Y + 272) * k), said, HORIZONTAL_ALIGNMENT_CENTER, room * k, fs(21), 3, HudStyle.PAPER)
	# The lot's card.
	draw_set_transform(Vector2(mid - 200, 12) * k, -0.022)
	DrawnKit.round_box(_batch, Transform2D.IDENTITY, r(2, 5, 400, 74), 6.0 * k, Color(0, 0, 0, 0.3))
	DrawnKit.round_box(_batch, Transform2D.IDENTITY, r(0, 0, 400, 74), 6.0 * k, HudStyle.BARN)
	DrawnKit.round_box(_batch, Transform2D.IDENTITY, r(3, 3, 394, 68), 4.0 * k, HudStyle.PAPER)
	_batch.flush()
	words(HudStyle.heading_font(), title.to_upper(), 200, 41, 33, HudStyle.BARN, HORIZONTAL_ALIGNMENT_CENTER, 370)
	words(HudStyle.body_font(), subtitle.get_slice(". ", 0).trim_suffix(".") + ".", 200, 61, 14, HudStyle.INK_DIM, HORIZONTAL_ALIGNMENT_CENTER, 370)
	draw_set_transform(Vector2.ZERO)
	money_bar(mid - 220, H - MONEY_BAR_H - 2.0, 440, "Sell it", "Keep it")


func _tilted(f: Font, text: String, at: Vector2, px: float, c: Color, tilt: float, room: float) -> void:
	draw_set_transform(at * k, tilt)
	words(f, text, 0, 0, px, c, HORIZONTAL_ALIGNMENT_CENTER, room)
	draw_set_transform(Vector2.ZERO)
