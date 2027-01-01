class_name MachineBoard
extends CounterBoard
## A parkade's pay machine: what it sells on its little green screen, a
## button beside each, and the month's ticket out of the slot once you've
## a pass. (Joe, 2027-01-01.)

const W := 440.0
const H := 720.0
const BLUE := Color("#2b5777")
const DARK := Color("#1b3346")
const LCD := Color("#a9b98f")
const LCD_INK := Color("#1e2a18")
const LCD_AT := Vector2(27, 103)
const LCD_SIZE := Vector2(310, 236)
const LINE := 24.0
const COLS := 28


func _design_size() -> Vector2:
	return Vector2(W, H)


func _right() -> float:
	return 100.0


func _draw() -> void:
	_rows.clear()
	var flat := Transform2D.IDENTITY
	_batch.begin()
	DrawnKit.round_box(_batch, flat, r(3, 7, W, H), 16 * k, Color(0, 0, 0, 0.32))
	DrawnKit.round_box(_batch, flat, r(0, 0, W, H), 16 * k, DARK)
	DrawnKit.round_box(_batch, flat, r(4, 4, W - 8, H - 8), 12 * k, BLUE)
	_batch.draw_rect(r(16, 5, W - 32, 2), BLUE.lightened(0.25))
	DrawnKit.round_box(_batch, flat, r(20, 20, 62, 62), 10 * k, HudStyle.PAPER)
	DrawnKit.round_box(_batch, flat, Rect2((LCD_AT - Vector2(9, 9)) * k, (LCD_SIZE + Vector2(18, 18)) * k), 6 * k, Color("#15181a"))
	_batch.draw_rect(Rect2(LCD_AT * k, LCD_SIZE * k), LCD)
	# The card slot, and the ticket's.
	for x: float in [20.0, 230.0]:
		DrawnKit.round_box(_batch, flat, r(x, 372, 190, 66), 8 * k, DARK)
		DrawnKit.round_box(_batch, flat, r(x + 14, 386, 162, 15), 4 * k, Color("#7d8890"))
		DrawnKit.round_box(_batch, flat, r(x + 16, 388, 158, 11), 3 * k, Color("#050607"))
	_batch.flush()
	words(HudStyle.body_font(), "P", 51, 69, 52, BLUE, HORIZONTAL_ALIGNMENT_CENTER)
	words(HudStyle.heading_font(), title.to_upper(), 96, 52, 38, HudStyle.PAPER, HORIZONTAL_ALIGNMENT_LEFT, W - 116)
	words(HudStyle.body_font(), "Monthly passes. No cash, no change, no refunds.", 96, 74, 14, HudStyle.PAPER, HORIZONTAL_ALIGNMENT_LEFT, W - 116)
	words(HudStyle.body_font(), "Card: chip, tap or argue", 115, 425, 13, HudStyle.PAPER, HORIZONTAL_ALIGNMENT_CENTER)
	words(HudStyle.body_font(), "Your ticket", 325, 425, 13, HudStyle.PAPER, HORIZONTAL_ALIGNMENT_CENTER)
	_screen()
	# Somebody's note, and the ticket if you've a pass.
	draw_set_transform(Vector2(24, 478) * k, -0.044)
	_batch.draw_rect(r(2, 4, 190, 96), Color(0, 0, 0, 0.25))
	_batch.draw_rect(r(0, 0, 190, 96), HudStyle.BUTTER)
	_batch.flush()
	para(HudStyle.pen_font(), "Machine on level 1 works. This one also works.", Vector2(12, 6), 168, 86, 23, HudStyle.INK)
	if not items.is_empty() and str(items[0].get("id", "")) == "have":
		draw_set_transform(Vector2(257, 395) * k, 0.01)
		_batch.draw_rect(r(2, 5, 136, 172), Color(0, 0, 0, 0.28))
		_batch.draw_rect(r(0, 0, 136, 172), Color("#f4f1e6"))
		_batch.draw_rect(r(0, 0, 136, 5), Color(0, 0, 0, 0.35)) # (still in the slot)
		_batch.draw_rect(r(12, 108, 112, 1.5), HudStyle.INK)
		_batch.flush()
		words(HudStyle.heading_font(), "MONTHLY PASS", 68, 34, 24, HudStyle.INK, HORIZONTAL_ALIGNMENT_CENTER, 116)
		words(HudStyle.body_font(), title, 68, 54, 12, HudStyle.INK, HORIZONTAL_ALIGNMENT_CENTER, 116)
		words(HudStyle.body_font(), str(items[0].get("name", "")).trim_prefix("Yours: ").capitalize(), 68, 74, 12, HudStyle.INK, HORIZONTAL_ALIGNMENT_CENTER, 116)
		words(HudStyle.heading_font(), "ON DISPLAY", 68, 134, 21, HudStyle.INK, HORIZONTAL_ALIGNMENT_CENTER)
		words(HudStyle.heading_font(), "AT ALL TIMES", 68, 155, 21, HudStyle.INK, HORIZONTAL_ALIGNMENT_CENTER)
	draw_set_transform(Vector2.ZERO)
	money_bar(18, H - 18 - MONEY_BAR_H, W - 36, "Press", "Walk away")


## The screen: each thing it does and its note, a button beside each.
func _screen() -> void:
	var y := 0
	_row(title.to_upper(), "", y)
	_row("-".repeat(COLS), "", y + 1)
	y = 2
	for i in items.size():
		var it: Dictionary = items[i]
		var at := Rect2(r(LCD_AT.x, LCD_AT.y + 5 + y * LINE, LCD_SIZE.x + 76, LINE * 2).position, Vector2(LCD_SIZE.x + 76, LINE * 2) * k)
		_rows.append(at)
		var by := LCD_AT.y + 5 + y * LINE
		if i == selected:
			_batch.draw_rect(r(LCD_AT.x + 5, by + 1, LCD_SIZE.x - 10, LINE - 1), LCD_INK)
		DrawnKit.round_box(_batch, Transform2D.IDENTITY, r(366, by + 5, 46, 30), 5 * k, Color("#a5831a") if i == selected else Color("#767b80"))
		DrawnKit.round_box(_batch, Transform2D.IDENTITY, r(366, by + 2, 46, 30), 5 * k, HudStyle.GOLD if i == selected else Color("#c9ccd0"))
		_batch.flush()
		var price := "" if not bool(it.get("enabled", true)) or int(it.get("price", 0)) <= 0 else CarModels.dollars(int(it["price"]))
		_row((">" if i == selected else " ") + str(it.get("name", "")).to_upper(), price, y, LCD if i == selected else LCD_INK)
		_row(" " + str(it.get("note", "")).to_upper(), "", y + 1)
		y += 2
	# What it says back, at the foot.
	var said := message.to_upper() if message != "" else ("YOU HAVE " + CarModels.dollars(money))
	var lines := _wrap(said)
	for n in lines.size():
		_row(lines[n], "", 9 - lines.size() + n)


## A line of the screen, a letter to a square, as those screens have it.
func _row(text: String, right: String, line: int, c := LCD_INK) -> void:
	var f := HudStyle.heading_font()
	var w := (LCD_SIZE.x - 16) / COLS
	var s := fs(22)
	var base := (LCD_AT.y + 5 + line * LINE + 20) * k
	var full := text.left(COLS - right.length()).rpad(COLS - right.length()) + right
	for n in full.length():
		if full[n] != " ":
			var cw := f.get_string_size(full[n], HORIZONTAL_ALIGNMENT_LEFT, -1, s).x
			draw_char(f, Vector2((LCD_AT.x + 8 + (n + 0.5) * w) * k - cw * 0.5, base), full[n], s, c)


func _wrap(text: String) -> PackedStringArray:
	var out := PackedStringArray()
	var line := ""
	for word in text.split(" ", false):
		if line != "" and line.length() + 1 + word.length() > COLS:
			out.append(line)
			line = ""
		line += ("" if line == "" else " ") + word
	if line != "":
		out.append(line)
	return out.slice(0, 7 if items.is_empty() else maxi(1, 7 - items.size() * 2 + 1))
