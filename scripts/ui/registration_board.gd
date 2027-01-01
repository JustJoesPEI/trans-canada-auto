class_name RegistrationBoard
extends CounterBoard
## The Gamma's front desk: the guest registration card on the counter,
## what you've got or want ticked, the brass bell, and your suite's key
## card once there is one. (Joe, 2027-01-01.)

const W := 540.0
const IN := 26.0 ## the counter showing round the card
const HEAD := 88.0
const FOOT := 54.0
const DESK := 110.0 ## the counter under the card, where the bell is
const STAY := 74.0 ## "Length of stay", before it's yours
const NAVY := Color("#2b3f63")
const BRASS := Color("#c9a24a")
const WOOD := Color("#6a4127")
const PEN := Color("#1f3a80")


func _owned() -> bool:
	return not items.is_empty() and str(items[0].get("id", "")) == "have"


## What's printed under an item: why it can't be picked too, when that helps.
func _note(it: Dictionary) -> String:
	if str(it.get("id", "")) == "have":
		return "%s. %s" % [str(it.get("note", "")), str(it.get("why", ""))]
	return str(it.get("note", ""))


func _note_w(it: Dictionary) -> float:
	return W - IN * 2.0 - 48.0 - 44.0 - (110.0 if int(it.get("price", 0)) > 0 else 0.0)


func _row_h(it: Dictionary) -> float:
	return 46.0 + HudStyle.body_font().get_multiline_string_size(_note(it), HORIZONTAL_ALIGNMENT_LEFT, _note_w(it), 13).y


func _card_h() -> float:
	var h := HEAD + FOOT
	for it: Dictionary in items:
		h += _row_h(it)
	return h + (34.0 if _owned() else STAY + 34.0)


func _design_size() -> Vector2:
	return Vector2(W, 24 + _card_h() + DESK + 14 + MONEY_BAR_H)


func _draw() -> void:
	_rows.clear()
	var flat := Transform2D.IDENTITY
	var tall := _card_h()
	var desk := 24 + tall + DESK
	var wide := W - IN * 2.0
	_batch.begin()
	DrawnKit.round_box(_batch, flat, r(3, 8, W, desk), 8 * k, Color(0, 0, 0, 0.32))
	DrawnKit.round_box(_batch, flat, r(0, 0, W, desk), 8 * k, WOOD)
	_batch.draw_rect(r(8, 1, W - 16, 3), WOOD.lightened(0.18))
	_batch.draw_rect(r(IN + 2, 29, wide, tall), Color(0, 0, 0, 0.3))
	_batch.draw_rect(r(IN, 24, wide, tall), Color("#f6f1e3"))
	_batch.draw_rect(r(IN + 24, 24 + HEAD - 8, wide - 48, 3), Color("#b08a3e"))
	var y := 24 + HEAD
	for i in items.size():
		var it: Dictionary = items[i]
		var h := _row_h(it)
		_rows.append(r(IN + 18, y, wide - 36, h))
		if i == selected:
			_batch.draw_rect(_rows[i], HudStyle.FORM)
		_batch.draw_rect(r(IN + 24, y + h - 1, wide - 48, 1), Color("#cfc8b4"))
		_batch.draw_rect(r(IN + 32, y + h * 0.5 - 11, 22, 22), NAVY, false, 2 * k, true)
		if not bool(it.get("enabled", true)) or str(it["id"]) == "buy": # ticked: had already, or about to be
			_batch.draw_polyline(PackedVector2Array([Vector2(IN + 35, y + h * 0.5 - 2) * k, Vector2(IN + 43, y + h * 0.5 + 8) * k, Vector2(IN + 63, y + h * 0.5 - 13) * k]), PEN, 4.5 * k, true)
		y += h
	if selected < _rows.size():
		_batch.draw_rect(_rows[selected].grow(2 * k), HudStyle.FOCUS, false, 4 * k)
	var line := 24 + tall - 34
	_batch.draw_rect(r(IN + 24, line, wide - 48, 1), Color("#77746a"))
	if not _owned():
		for s: float in [-1.0, 1.0]: # the X where you sign
			_batch.draw_line(Vector2(IN + 40, line - 14 - 9 * s) * k, Vector2(IN + 58, line - 14 + 9 * s) * k, HudStyle.CLAY, 4 * k, true)
	_bell(Vector2(IN + 84, desk - 24))
	_batch.flush()
	words(HudStyle.sign_painter_font(), title, IN + 24, 24 + 46, 34, NAVY, HORIZONTAL_ALIGNMENT_LEFT, wide - 48)
	words(HudStyle.body_font(), "GUEST REGISTRATION. WELCOME BACK. THE ELEVATOR IS AWARE." if _owned() else "GUEST REGISTRATION. PLEASE PRINT. WE WILL STILL SPELL IT WRONG.",
		IN + 24, 24 + 68, 12, HudStyle.INK_DIM, HORIZONTAL_ALIGNMENT_LEFT, wide - 48)
	for i in items.size():
		var it: Dictionary = items[i]
		var at := _rows[i].position.y / k
		var price := int(it.get("price", 0))
		var ink := HudStyle.INK if bool(it.get("enabled", true)) and price <= money else Color("#85847a")
		words(HudStyle.heading_font(), str(it.get("name", "")).to_upper(), IN + 70, at + 32, 27, ink)
		para(HudStyle.body_font(), _note(it), Vector2(IN + 70, at + 36), _note_w(it), 60, 13, HudStyle.INK_DIM if ink == HudStyle.INK else ink)
		if price > 0:
			words(HudStyle.heading_font(), CarModels.dollars(price), W - IN - 32, at + _rows[i].size.y / k * 0.5 + 11, 30, ink, HORIZONTAL_ALIGNMENT_RIGHT)
	if not _owned():
		words(HudStyle.body_font(), "Length of stay", IN + 32, y + 22, 13, HudStyle.INK_DIM)
		words(HudStyle.pen_font(), "indefinite. have you seen the rents", IN + 32, y + 50, 27, PEN)
	else:
		words(HudStyle.pen_font(), "you, apparently", IN + 44, line - 5, 30, PEN)
	words(HudStyle.body_font(), "Signature of guest", IN + 24, line + 16, 11, HudStyle.INK_DIM)
	if message != "":
		_sticky(desk)
	elif _owned():
		_key_card(desk)
	else:
		words(HudStyle.pen_font(), "bell works.", IN + 164, desk - 58, 23, HudStyle.CREAM)
		words(HudStyle.pen_font(), "we don't.", IN + 164, desk - 33, 23, HudStyle.CREAM)
	draw_set_transform(Vector2.ZERO)
	var verb: String = {"buy": "Sign for it", "clothes": "Go up", "home": "Move in"}.get(str(item().get("id", "")), "") if bool(item().get("enabled", true)) else ""
	money_bar(W - 470, desk + 14, 470, verb, "Leave" if _owned() else "Not today")


## The brass bell, standing on `at`.
func _bell(at: Vector2) -> void:
	var dome := PackedVector2Array()
	for n in 17:
		var a := PI + PI * n / 16.0
		dome.append((at + Vector2(cos(a) * 54.0, sin(a) * 52.0)) * k)
	_batch.draw_colored_polygon(Transform2D(0.0, Vector2(1.0, 0.17), 0.0, (at + Vector2(0, 3)) * k) * _ring(62.0 * k), Color("#2a1a10"))
	DrawnKit.round_box(_batch, Transform2D.IDENTITY, r(at.x - 6, at.y - 66, 12, 18), 4 * k, BRASS.darkened(0.3))
	_batch.draw_colored_polygon(dome, BRASS)
	_batch.draw_arc(at * k, 41 * k, PI * 1.08, PI * 1.42, 9, BRASS.lightened(0.55), 6 * k, true)


static func _ring(radius: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for n in 24:
		out.append(Vector2.from_angle(TAU * n / 24.0) * radius)
	return out


func _key_card(desk: float) -> void:
	draw_set_transform(Vector2(W - IN - 212, desk - 88) * k, -0.07)
	DrawnKit.round_box(_batch, Transform2D.IDENTITY, r(2, 5, 200, 84), 8 * k, Color(0, 0, 0, 0.32))
	DrawnKit.round_box(_batch, Transform2D.IDENTITY, r(0, 0, 200, 84), 8 * k, NAVY)
	_batch.flush()
	words(HudStyle.sign_painter_font(), "Gamma", 15, 34, 25, Color("#e8cf8f"))
	words(HudStyle.body_font(), "Suite key. Try it twice,", 15, 54, 12, HudStyle.PAPER)
	words(HudStyle.body_font(), "then flip it.", 15, 70, 12, HudStyle.PAPER)


## What the desk says back, on a sticky by the bell.
func _sticky(desk: float) -> void:
	draw_set_transform(Vector2(IN + 156, desk - 98) * k, -0.012)
	_batch.draw_rect(r(2, 4, 320, 86), Color(0, 0, 0, 0.25))
	_batch.draw_rect(r(0, 0, 320, 86), HudStyle.BUTTER)
	_batch.flush()
	para(HudStyle.pen_font(), message, Vector2(12, 4), 298, 78, 23, HudStyle.BARN)
