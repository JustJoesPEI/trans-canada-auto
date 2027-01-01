class_name FlyerBoard
extends CounterBoard
## Maple Tire's counter: the weekly flyer that comes in the paper, the thing
## you're on circled in gold marker, what it is along the bottom, and your
## Maple Money tucked in the corner. What you own or can't pay for is
## faded. (Joe, 2027-01-01.)

const W := 600.0
const H := 690.0
const SIDE := 76.0 ## the Maple Money sticks out this far on the left
const HEAD := 74.0
const CELL := Vector2(193, 152)
const TILT := -0.012
const PAGE := Color("#f3eee0")
const RED := Color("#b5322a")
const MILL := Color("#3b5a37")
const STEEL := Color("#3a3d40")
const YELLOW := Color("#e2b21c")


func columns() -> int:
	return 3


func _rows_deep() -> int:
	return maxi(3, ceili(items.size() / 3.0))


func _tall() -> float:
	return H + (_rows_deep() - 3) * CELL.y


func _design_size() -> Vector2:
	return Vector2(SIDE + W, _tall() + 16.0 + MONEY_BAR_H)


func _cell(i: int) -> Vector2:
	return Vector2(10 + (i % 3) * CELL.x, HEAD + 8 + floorf(i / 3.0) * CELL.y)


func _draw() -> void:
	_rows.clear()
	var tall := _tall()
	var flat := Transform2D.IDENTITY
	var on_page := Vector2(SIDE, 8) * k
	draw_set_transform(on_page, TILT)
	_batch.begin()
	_batch.draw_rect(r(3, 7, W, tall - 8), Color(0, 0, 0, 0.3))
	_batch.draw_rect(r(0, 0, W, tall - 8), PAGE)
	_batch.draw_rect(r(0, 0, W, HEAD), RED)
	# Where it was folded to go through the door.
	_batch.draw_rect(r(0, tall * 0.5, W, 3), Color(0, 0, 0, 0.05))
	_batch.draw_rect(r(0, tall * 0.5 + 3, W, 3), Color(1, 1, 1, 0.45))
	for i in items.size():
		var at := _cell(i)
		_rows.append(Rect2(r(at.x, at.y, CELL.x, CELL.y).position + on_page, CELL * k))
		_dashes(at + Vector2(0, CELL.y), at + CELL)
		if i % 3 != 2:
			_dashes(at + Vector2(CELL.x, 0), at + CELL)
		_picture(str(items[i].get("id", "")), at + Vector2(CELL.x * 0.5 - 54, 10), 1.0 if _can(items[i]) else 0.42)
	var foot := HEAD + 8 + _rows_deep() * CELL.y + 8
	_batch.draw_rect(r(14, foot, W - 28, 3), RED)
	_batch.flush()
	words(HudStyle.stamp_font(), title.to_upper(), 18, 57, 46, PAGE, HORIZONTAL_ALIGNMENT_LEFT, 330)
	words(HudStyle.heading_font(), "THIS WEEK'S FLYER", W - 18, 35, 22, PAGE, HORIZONTAL_ALIGNMENT_RIGHT)
	words(HudStyle.heading_font(), "SAME AS LAST WEEK'S", W - 18, 58, 22, PAGE, HORIZONTAL_ALIGNMENT_RIGHT)
	for i in items.size():
		var at := _cell(i)
		var a := 1.0 if _can(items[i]) else 0.42
		var price := price_text(items[i])
		var pw := HudStyle.stamp_font().get_string_size(price, HORIZONTAL_ALIGNMENT_LEFT, -1, fs(32)).x / k
		words(HudStyle.stamp_font(), price, at.x + CELL.x - 9, at.y + CELL.y - 13, 32, Color(RED, a), HORIZONTAL_ALIGNMENT_RIGHT)
		_name(str(items[i].get("name", "?")), at + Vector2(9, CELL.y - 13), CELL.x - pw - 26, Color(HudStyle.INK, a))
	# The space they had left over.
	var left := items.size() % 3
	if left != 0:
		var at := _cell(items.size())
		words(HudStyle.heading_font(), "WE FIT NOTHING", at.x + 18, at.y + 42, 28, HudStyle.INK)
		draw_multiline_string(HudStyle.body_font(), Vector2(at.x + 18, at.y + 64) * k, "Red Dirt Kustoms does. Bring the box.", HORIZONTAL_ALIGNMENT_LEFT, ((3 - left) * CELL.x - 30) * k, fs(14), 3, HudStyle.INK_DIM)
	if selected < items.size():
		_ring(_cell(selected))
	# What it is, or what just happened.
	var it := item()
	var x := 128.0
	words(HudStyle.heading_font(), str(it.get("name", "Nothing this week")).to_upper(), x, foot + 34, 29, HudStyle.INK, HORIZONTAL_ALIGNMENT_LEFT, W - x - 20)
	para(HudStyle.body_font(), message if message != "" else str(it.get("note", "")), Vector2(x, foot + 42), W - x - 22, 74, 15, RED if message != "" else HudStyle.INK)
	# Your Maple Money, tucked in the corner.
	draw_set_transform(Vector2(10, 8 + foot + 30) * k, -0.14)
	_batch.draw_rect(r(2, 5, 172, 96), Color(0, 0, 0, 0.28))
	_batch.draw_rect(r(0, 0, 172, 96), Color("#dfe6cf"))
	_batch.draw_rect(r(1, 1, 170, 94), MILL, false, 2.0 * k)
	_batch.draw_rect(r(6, 6, 160, 84), MILL, false, 1.5 * k)
	_batch.flush()
	words(HudStyle.heading_font(), "MAPLE MONEY", 86, 26, 17, MILL, HORIZONTAL_ALIGNMENT_CENTER)
	words(HudStyle.stamp_font(), subtitle.get_slice(". ", 0).trim_prefix("Maple Money: "), 86, 64, 37, MILL, HORIZONTAL_ALIGNMENT_CENTER, 150)
	words(HudStyle.body_font(), "%d%% back, spent like cash here" % roundi(Stores.MAPLE_BACK * 100.0), 86, 81, 10, MILL, HORIZONTAL_ALIGNMENT_CENTER, 152)
	draw_set_transform(Vector2.ZERO)
	money_bar(SIDE + W - 470, tall + 14, 470, "Buy", "Close")


func _can(it: Dictionary) -> bool:
	return bool(it.get("enabled", true)) and int(it.get("price", 0)) <= money


## A name in the corner of its square, two lines if it needs them.
func _name(text: String, foot: Vector2, room: float, c: Color) -> void:
	var f := HudStyle.body_font()
	var h := f.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, room * k, fs(13.5)).y
	draw_multiline_string(f, Vector2(foot.x * k, foot.y * k - h + f.get_height(fs(13.5))), text, HORIZONTAL_ALIGNMENT_LEFT, room * k, fs(13.5), 3, c)


func _dashes(from: Vector2, to: Vector2) -> void:
	var d := (to - from).normalized()
	var x := 0.0
	while x < from.distance_to(to):
		_batch.draw_line((from + d * x) * k, (from + d * (x + 5.0)) * k, Color("#b9b19c"), 1.3 * k)
		x += 9.0


## The gold marker round the one you're on, not quite meeting.
func _ring(at: Vector2) -> void:
	var pts := PackedVector2Array()
	var from := Vector2(20, 14)
	for seg: Array in [[Vector2(110, -8), Vector2(192, 18)], [Vector2(210, 90), Vector2(190, 158)], [Vector2(90, 180), Vector2(8, 156)], [Vector2(-8, 70), Vector2(40, 6)]]:
		for n in 13:
			var t := n / 12.0
			var p: Vector2 = from.lerp(seg[0], t).lerp((seg[0] as Vector2).lerp(seg[1], t), t)
			pts.append((at + Vector2(-3, -7) + p * Vector2(0.99, 0.97)) * k)
		from = seg[1]
	_batch.draw_polyline(pts, HudStyle.GOLD, 6.5 * k, true)
	_batch.flush()


## The thing itself, in a 108 x 64 box at `o`.
func _picture(id: String, o: Vector2, a: float) -> void:
	var dark := Color(STEEL, a)
	var red := Color(RED, a)
	var yellow := Color(YELLOW, a)
	var steel := Color(Color("#8b9094"), a)
	match id:
		"recovery_strap":
			var pts := PackedVector2Array()
			for n in 25:
				var t := n / 24.0
				pts.append((o + Vector2(13 + 82 * t, 33 - 20 * sin(TAU * t) - 6 * t)) * k)
			_batch.draw_polyline(pts, yellow, 8.0 * k, true)
			for c: Vector2 in [Vector2(8, 37), Vector2(100, 24)]:
				_batch.draw_arc((o + c) * k, 7 * k, 0, TAU, 21, dark, 5 * k, true)
		"snatch_block":
			_batch.draw_circle((o + Vector2(54, 32)) * k, 23 * k, red)
			_batch.draw_line((o + Vector2(54, -2)) * k, (o + Vector2(54, 64)) * k, dark, 8 * k, true)
			_batch.draw_circle((o + Vector2(54, 32)) * k, 8 * k, Color(Color("#dddddd"), a))
		"all_terrain_tires":
			for n in 18:
				var d := Vector2.from_angle(TAU * n / 18.0)
				_batch.draw_line((o + Vector2(54, 32) + d * 24) * k, (o + Vector2(54, 32) + d * 33) * k, Color(HudStyle.INK, a), 6 * k)
			_batch.draw_circle((o + Vector2(54, 32)) * k, 29 * k, dark)
			_batch.draw_circle((o + Vector2(54, 32)) * k, 14 * k, Color(Color("#c9ccd0"), a))
		"lift_kit":
			for x: float in [36.0, 72.0]:
				var pts := PackedVector2Array()
				for n in 31:
					var t := n / 30.0
					pts.append((o + Vector2(x + 8 * sin(t * TAU * 2.5), 6 + 52 * t)) * k)
				_batch.draw_polyline(pts, yellow, 6.5 * k, true)
			for y: float in [4.0, 60.0]:
				_batch.draw_line((o + Vector2(20, y)) * k, (o + Vector2(88, y)) * k, dark, 6 * k)
		"winch_kit":
			DrawnKit.round_box(_batch, Transform2D.IDENTITY, Rect2((o + Vector2(14, 18)) * k, Vector2(80, 30) * k), 5 * k, dark)
			_batch.draw_rect(Rect2((o + Vector2(36, 14)) * k, Vector2(36, 38) * k), steel)
			_batch.draw_polyline(PackedVector2Array([(o + Vector2(72, 44)) * k, (o + Vector2(83, 54)) * k, (o + Vector2(94, 56)) * k, (o + Vector2(104, 50)) * k]), red, 5 * k, true)
		"roof_lights":
			DrawnKit.round_box(_batch, Transform2D.IDENTITY, Rect2((o + Vector2(4, 20)) * k, Vector2(100, 23) * k), 6 * k, dark)
			for n in 5:
				_batch.draw_circle((o + Vector2(18 + n * 18, 31.5)) * k, 7 * k, Color(Color("#fdf3c4"), a))
		"roof_rack":
			for y: float in [22.0, 42.0]:
				_batch.draw_line((o + Vector2(8, y)) * k, (o + Vector2(100, y)) * k, dark, 6 * k)
			for x: float in [22.0, 54.0, 86.0]:
				_batch.draw_line((o + Vector2(x, 10)) * k, (o + Vector2(x, 54)) * k, dark, 6 * k)
		_: # (a box: whatever's in it)
			_batch.draw_rect(Rect2((o + Vector2(28, 8)) * k, Vector2(52, 48) * k), Color(Color("#b98a57"), a))
			_batch.draw_rect(Rect2((o + Vector2(49, 8)) * k, Vector2(10, 48) * k), Color(Color("#e8dcc0"), a))
