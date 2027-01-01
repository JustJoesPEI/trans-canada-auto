class_name SlipBoard
extends CounterBoard
## Somebody with a story mission hands you something of their own with it
## written on: Pam a SpudDash receipt, Doreen a WHILE YOU WERE OUT slip,
## Kayleigh a photo of the jump, Priya looseleaf, Darren's boy a time
## slip. Which, and what's on it, is in StoryLines ("slip", "card"), so
## the words are changed there. (Joe, 2027-01-01.)
##
## The item (Story.items_for): slip, short (the mission), written, aside,
## from, pay, verb, done, and for a time slip beat and yours.

const W := 450.0
const PEN := Color("#1f3a80")
const TOP := 20.0

var _slip := "looseleaf"


func show_state(state: Dictionary) -> void:
	super(state)
	_slip = str(item().get("slip", "looseleaf"))


func _slip_h() -> float:
	return 312.0 if _slip == "timeslip" else 390.0


func _design_size() -> Vector2:
	return Vector2(W, TOP + _slip_h() + 26 + MONEY_BAR_H)


func _right() -> float:
	return 90.0


func _draw() -> void:
	_rows.clear()
	var tall := _slip_h()
	_rows.append(r(0, TOP, W, tall))
	var it := item()
	draw_set_transform(Vector2(0, TOP) * k, {"message": -0.018, "timeslip": -0.018, "looseleaf": 0.016}.get(_slip, 0.0))
	_batch.begin()
	match _slip:
		"receipt":
			_receipt(it, tall)
		"message":
			_message_slip(it, tall)
		"photo":
			_photo(it, tall)
		"timeslip":
			_time_slip(it, tall)
		_:
			_looseleaf(it, tall)
	if bool(it.get("done", false)):
		draw_set_transform(Vector2(W * 0.5 - 92, TOP + tall - 104) * k, -0.16)
		DrawnKit.round_box(_batch, Transform2D.IDENTITY, r(0, 0, 184, 66), 7 * k, Color(HudStyle.CLAY, 0.8), false, 5 * k)
		_batch.flush()
		words(HudStyle.stamp_font(), "DONE", 92, 51, 46, Color(HudStyle.CLAY, 0.8), HORIZONTAL_ALIGNMENT_CENTER)
	draw_set_transform(Vector2.ZERO)
	money_bar(0, TOP + tall + 22, W, str(it.get("verb", "Listen")), "Later")


func _sheet(c: Color, tall: float) -> void:
	_batch.draw_rect(r(3, 7, W, tall), Color(0, 0, 0, 0.3))
	_batch.draw_rect(r(0, 0, W, tall), c)


func _dashes(y: float) -> void:
	for n in 31:
		_batch.draw_rect(r(26 + n * 13, y, 8, 2), Color("#aaa79d"))


func _pays(it: Dictionary) -> String:
	return CarModels.dollars(int(it.get("pay", 0)))


func _receipt(it: Dictionary, tall: float) -> void:
	for lay: Array in [[Vector2(3, 7), Color(0, 0, 0, 0.3)], [Vector2.ZERO, Color("#faf8f2")]]:
		var pts := PackedVector2Array([(lay[0] as Vector2) * k, ((lay[0] as Vector2) + Vector2(W, 0)) * k])
		for n in 31: # torn off the roll
			pts.append(((lay[0] as Vector2) + Vector2(W - n * W / 30.0, tall - (12.0 if n % 2 == 0 else 0.0))) * k)
		_batch.draw_colored_polygon(pts, lay[1])
	_dashes(90)
	_dashes(262)
	_batch.flush()
	var body := HudStyle.body_font()
	words(HudStyle.stamp_font(), "SPUDDASH", W * 0.5, 56, 40, HudStyle.BARN, HORIZONTAL_ALIGNMENT_CENTER)
	words(body, "DRIVER COPY. YOU ARE A PARTNER.", W * 0.5, 78, 13, HudStyle.INK_DIM, HORIZONTAL_ALIGNMENT_CENTER)
	words(HudStyle.heading_font(), _pays(it), W - 26, 132, 31, HudStyle.INK, HORIZONTAL_ALIGNMENT_RIGHT)
	words(HudStyle.heading_font(), str(it.get("short", "")).to_upper(), 26, 132, 31, HudStyle.INK, HORIZONTAL_ALIGNMENT_LEFT, 300)
	para(HudStyle.pen_font(), str(it.get("written", "")), Vector2(26, 144), W - 52, 110, 28, PEN)
	words(body, "TIP", 26, 290, 14, HudStyle.INK_DIM)
	words(body, "LOL", W - 26, 290, 14, HudStyle.INK_DIM, HORIZONTAL_ALIGNMENT_RIGHT)
	words(HudStyle.pen_font(), str(it.get("from", "")), W - 26, 338, 33, PEN, HORIZONTAL_ALIGNMENT_RIGHT)


func _message_slip(it: Dictionary, tall: float) -> void:
	_sheet(Color("#f0b8bd"), tall)
	_batch.draw_rect(r(24, 60, W - 48, 3), HudStyle.INK)
	_batch.draw_rect(r(24, 102, W - 48, 1), Color(0, 0, 0, 0.45))
	_batch.draw_rect(r(24, 140, W - 48, 1), Color(0, 0, 0, 0.45))
	for x: float in [26.0, 118.0, 286.0]:
		_batch.draw_rect(r(x, 153, 11, 11), HudStyle.INK, false, 1.5 * k)
	for s: float in [-1.0, 1.0]:
		_batch.draw_line(Vector2(283, 158.5 - 8 * s) * k, Vector2(300, 158.5 + 8 * s) * k, PEN, 2 * k, true)
	_batch.flush()
	var body := HudStyle.body_font()
	words(HudStyle.heading_font(), "WHILE YOU WERE OUT", W * 0.5, 50, 38, HudStyle.INK, HORIZONTAL_ALIGNMENT_CENTER)
	words(body, "TO", 24, 96, 14, HudStyle.INK)
	words(HudStyle.pen_font(), "you", 60, 97, 27, PEN)
	words(body, "FROM", 24, 134, 14, HudStyle.INK)
	words(HudStyle.pen_font(), str(it.get("from", "")), 80, 135, 27, PEN)
	words(body, "PHONED", 43, 164, 13, HudStyle.INK)
	words(body, "WILL CALL AGAIN", 135, 164, 13, HudStyle.INK)
	words(body, "URGENT", 303, 164, 13, HudStyle.INK)
	var h := para(HudStyle.pen_font(), "%s. %s" % [it.get("short", ""), it.get("written", "")], Vector2(24, 176), W - 48, 104, 28, PEN)
	para(HudStyle.pen_font(), str(it.get("aside", "")), Vector2(24, 182 + h), W - 150, 62, 24, HudStyle.BARN)
	words(HudStyle.heading_font(), _pays(it), W - 24, tall - 22, 35, HudStyle.INK, HORIZONTAL_ALIGNMENT_RIGHT)


func _photo(it: Dictionary, tall: float) -> void:
	DrawnKit.round_box(_batch, Transform2D.IDENTITY, r(3, 7, W, tall), 3 * k, Color(0, 0, 0, 0.3))
	DrawnKit.round_box(_batch, Transform2D.IDENTITY, r(0, 0, W, tall), 3 * k, Color("#fdfcf9"))
	_batch.flush()
	var up := Color("#8fb6cf")
	var low := Color("#d9e5e8")
	draw_polygon(PackedVector2Array([Vector2(18, 18) * k, Vector2(W - 18, 18) * k, Vector2(W - 18, 243) * k, Vector2(18, 243) * k]), PackedColorArray([up, up, low, low]))
	_batch.draw_rect(r(18, 114, 170, 129), Color("#8b8579")) # the parkade
	for y: float in [134.0, 171.0, 208.0]:
		_batch.draw_rect(r(18, y, 170, 14), Color("#4a4740"))
	for n in 11: # the way down, in white pen
		var a := _arc(n / 11.0)
		var b := _arc((n + 0.55) / 11.0)
		_batch.draw_line(a * k, b * k, Color.WHITE, 4 * k, true)
	var xf := Transform2D(0.2, Vector2(k, k), 0.0, (_arc(0.42) - Vector2(0, 19)) * k)
	_batch.draw_colored_polygon(xf * PackedVector2Array([Vector2(-42, 12), Vector2(-42, 0), Vector2(-22, -4), Vector2(-10, -18), Vector2(16, -18), Vector2(29, -3), Vector2(42, 2), Vector2(42, 12)]), Color("#c2334e"))
	_batch.draw_colored_polygon(xf * PackedVector2Array([Vector2(-16, -4), Vector2(-7, -14), Vector2(13, -14), Vector2(22, -4)]), Color("#27343a"))
	for x: float in [-24.0, 25.0]:
		_batch.draw_circle(xf * Vector2(x, 13), 9 * k, HudStyle.INK)
	_batch.flush()
	var mark := HudStyle.marker_font()
	var pink := Color("#b02a55")
	words(mark, str(it.get("short", "")).to_upper(), 24, 285, 27, pink, HORIZONTAL_ALIGNMENT_LEFT, 300)
	words(mark, _pays(it), W - 24, 285, 27, pink, HORIZONTAL_ALIGNMENT_RIGHT)
	para(mark, str(it.get("written", "")), Vector2(24, 294), W - 48, 84, 19, HudStyle.INK)


## The jump's line through the picture, 0 to 1.
static func _arc(t: float) -> Vector2:
	return Vector2(190, 110).bezier_interpolate(Vector2(250, 40), Vector2(330, 60), Vector2(392, 170), t)


func _looseleaf(it: Dictionary, tall: float) -> void:
	_sheet(Color("#fbfaf5"), tall)
	for n in 10:
		_batch.draw_rect(r(0, 34 + n * 35, W, 2), Color("#b9cbe0"))
	_batch.draw_rect(r(58, 0, 2, tall), Color("#d98a8a"))
	for y: float in [50.0, 195.0, 340.0]:
		_batch.draw_circle(Vector2(30, y) * k, 10 * k, Color("#3d4244"))
	_batch.flush()
	var pen := HudStyle.pen_font()
	words(pen, _pays(it), W - 22, 65, 33, PEN, HORIZONTAL_ALIGNMENT_RIGHT)
	words(pen, str(it.get("short", "")), 74, 65, 34, PEN, HORIZONTAL_ALIGNMENT_LEFT, 280)
	var y := _on_lines(pen, str(it.get("written", "")), 100.0, PEN)
	_on_lines(pen, str(it.get("aside", "")), y + 35.0, HudStyle.BARN)


## Words written on the ruled lines, a line each. Returns the next line's y.
func _on_lines(f: Font, text: String, y: float, c: Color) -> float:
	var line := ""
	for word in (text + " \n").split(" ", false):
		var longer := word if line == "" else line + " " + word
		if word == "\n" or f.get_string_size(longer, HORIZONTAL_ALIGNMENT_LEFT, -1, fs(28)).x > (W - 96) * k:
			words(f, line, 74, y, 28, c)
			y += 35.0
			line = word
		else:
			line = longer
	return y


func _time_slip(it: Dictionary, tall: float) -> void:
	_sheet(Color("#f3dd7c"), tall)
	_batch.draw_rect(r(26, 56, W - 52, 3), HudStyle.INK)
	_batch.draw_rect(r(26, 148, W - 52, 1), Color(0, 0, 0, 0.45))
	_batch.draw_rect(r(26, 204, W - 52, 1), Color(0, 0, 0, 0.45))
	_batch.flush()
	var body := HudStyle.body_font()
	var mark := HudStyle.marker_font()
	words(HudStyle.heading_font(), str(it.get("short", "")).to_upper(), W * 0.5, 47, 37, HudStyle.INK, HORIZONTAL_ALIGNMENT_CENTER, W - 52)
	words(body, "TIME SLIP. NOT AN OFFICIAL TRACK. NOT A TRACK.", W * 0.5, 78, 13, HudStyle.INK, HORIZONTAL_ALIGNMENT_CENTER)
	words(body, str(it.get("from", "")).to_upper(), 26, 138, 16, HudStyle.INK)
	words(mark, str(it.get("beat", "?")), W - 26, 138, 48, Color("#8a1f18"), HORIZONTAL_ALIGNMENT_RIGHT, 240)
	words(body, "YOU", 26, 194, 16, HudStyle.INK)
	var yours := str(it.get("yours", ""))
	words(mark, yours if yours != "" else "no", W - 26, 195, 36, HudStyle.INK if yours != "" else Color(HudStyle.INK, 0.45), HORIZONTAL_ALIGNMENT_RIGHT, 240)
	para(mark, str(it.get("written", "")), Vector2(26, 214), 262, 84, 19, HudStyle.INK)
	words(HudStyle.heading_font(), _pays(it), W - 26, tall - 32, 42, HudStyle.INK, HORIZONTAL_ALIGNMENT_RIGHT)
