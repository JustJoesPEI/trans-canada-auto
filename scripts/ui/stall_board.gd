class_name StallBoard
extends CounterBoard
## Your stalls in a parkade or under the Gamma: the parking sign on its
## post. RESERVED in red without a pass; with one, your spaces from above
## in green, the cars you've put there in their own paint and a dashed
## outline where this one goes. An item has "spaces", "cars" ({stall:
## paint}), "goes" (the stall, -1 none), "where" and "car"
## (Properties._stall_items). (Joe, 2027-01-01.)

const W := 440.0
const PLAN := 176.0
const RED := Color("#b5322a")


func _yours() -> bool:
	return str(item().get("id", "")) != "none"


func _sign_h() -> float:
	return 352.0 + (26.0 if _yours() and _said() != "" else 0.0)


## Why not, or what just happened.
func _said() -> String:
	return message if message != "" else ("" if bool(item().get("enabled", true)) else str(item().get("why", "")))


func _design_size() -> Vector2:
	return Vector2(W, _sign_h() + 14 + MONEY_BAR_H + 90)


func _right() -> float:
	return 85.0


func _draw() -> void:
	_rows.clear()
	var tall := _sign_h()
	_rows.append(r(0, 0, W, tall))
	var it := item()
	var c := HudStyle.PLATE if _yours() else RED
	var flat := Transform2D.IDENTITY
	var mid := W * 0.5
	_batch.begin()
	_batch.draw_rect(r(mid - 10, tall - 6, 20, 900), Color("#8d9194")) # (the post, on down off the screen)
	_batch.draw_rect(r(mid - 5, tall - 6, 5, 900), Color("#bdc1c4"))
	DrawnKit.round_box(_batch, flat, r(3, 7, W, tall), 13 * k, Color(0, 0, 0, 0.32))
	DrawnKit.round_box(_batch, flat, r(0, 0, W, tall), 13 * k, Color("#f4f3ee"))
	DrawnKit.round_box(_batch, flat, r(7, 7, W - 14, tall - 14), 8 * k, c, false, 4 * k)
	_batch.flush()
	var body := HudStyle.body_font()
	words(HudStyle.heading_font(), "YOUR SPACES" if _yours() else "RESERVED", mid, 70, 62, c, HORIZONTAL_ALIGNMENT_CENTER)
	words(body, str(it.get("where", subtitle) if _yours() else it.get("note", "")).to_upper(), mid, 94, 16, HudStyle.INK_DIM, HORIZONTAL_ALIGNMENT_CENTER, W - 50)
	if _yours():
		_plan(it)
		words(body, str(it.get("note", "")), mid, 312, 16, HudStyle.INK, HORIZONTAL_ALIGNMENT_CENTER)
		if _said() != "":
			words(body, _said(), mid, 338, 15, RED, HORIZONTAL_ALIGNMENT_CENTER, W - 44)
	else:
		_batch.draw_circle(Vector2(mid, 184) * k, 60 * k, RED, false, 13 * k, true)
		_batch.flush()
		words(body, "P", mid, 218, 94, HudStyle.INK, HORIZONTAL_ALIGNMENT_CENTER)
		_batch.draw_line(Vector2(mid - 42, 142) * k, Vector2(mid + 42, 226) * k, RED, 13 * k, true)
		_batch.flush()
		words(body, str(it.get("why", "")), mid, 284, 16, HudStyle.INK, HORIZONTAL_ALIGNMENT_CENTER, W - 44)
		var small := str(it.get("small", ""))
		for n in small.get_slice_count("\n"):
			words(body, small.get_slice("\n", n), mid, 306 + n * 19, 14, HudStyle.INK_DIM, HORIZONTAL_ALIGNMENT_CENTER, W - 44)
	var can := _yours() and bool(it.get("enabled", true))
	money_bar(0, tall + 14, W, "Store it" if can else "", "Keep it out" if _yours() else "Back out", str(it.get("car", "")).to_upper())


## The stalls from above.
func _plan(it: Dictionary) -> void:
	var n := maxi(1, int(it.get("spaces", 1)))
	var cars: Dictionary = it.get("cars", {})
	var goes := int(it.get("goes", -1))
	var left := 30.0
	var wide := W - left * 2.0
	var bay := (wide - 20.0) / n
	var car := Vector2(minf(62.0, bay - 26.0), 124.0)
	DrawnKit.round_box(_batch, Transform2D.IDENTITY, r(left, 110, wide, PLAN), 4 * k, Color("#55595c"))
	for i in n + 1:
		_batch.draw_rect(r(left + 10 + bay * i - 2.5, 122, 5, PLAN - 24), HudStyle.PAPER)
	for i in n:
		var at := Vector2(left + 10 + bay * (i + 0.5), 110 + PLAN * 0.5)
		if cars.has(i):
			var paint: Color = cars[i]
			DrawnKit.round_box(_batch, Transform2D.IDENTITY, r(at.x - car.x * 0.5, at.y - car.y * 0.5, car.x, car.y), 15 * k, paint)
			DrawnKit.round_box(_batch, Transform2D.IDENTITY, r(at.x - car.x * 0.5, at.y - car.y * 0.5, car.x, car.y), 15 * k, paint.darkened(0.35), false, 2 * k)
			DrawnKit.round_box(_batch, Transform2D.IDENTITY, r(at.x - car.x * 0.38, at.y - 32, car.x * 0.76, 23), 5 * k, Color("#1d2a30"))
			DrawnKit.round_box(_batch, Transform2D.IDENTITY, r(at.x - car.x * 0.36, at.y + 28, car.x * 0.72, 17), 5 * k, Color("#1d2a30"))
		elif i == goes:
			_dashed(at, car)
	_batch.flush()
	for i in n:
		var x := left + 10 + bay * (i + 0.5)
		if i == goes and not cars.has(i):
			words(HudStyle.heading_font(), str(keys["choose"]), x, 110 + PLAN * 0.5 + 17, 48, HudStyle.GOLD, HORIZONTAL_ALIGNMENT_CENTER, car.x - 14)
		elif not cars.has(i):
			words(HudStyle.heading_font(), "EMPTY", x, 110 + PLAN * 0.5 + 12, 32, Color("#cfd2d2"), HORIZONTAL_ALIGNMENT_CENTER, bay - 20)


func _dashed(at: Vector2, car: Vector2) -> void:
	var half := car * 0.5
	for s: float in [-1.0, 1.0]:
		for n in 5:
			_batch.draw_rect(r(at.x + s * half.x - 2.5, at.y - half.y + 8 + n * (car.y - 16) / 5.0 + 4, 5, (car.y - 16) / 5.0 - 9), HudStyle.GOLD)
		for n in 2:
			_batch.draw_rect(r(at.x - half.x + 6 + n * (car.x - 12) * 0.5 + 3, at.y + s * half.y - 2.5, (car.x - 12) * 0.5 - 6, 5), HudStyle.GOLD)
