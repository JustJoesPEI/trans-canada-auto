class_name LetterBoard
extends CounterBoard
## Ervin's counter: the changeable letter board a gas station has, black
## letters and red prices slid into the tracks by hand, so none of them
## quite straight. Only the thing you're on says what it is, on a note
## taped up under the board; what just happened is written there too. What
## you own, are full of or can't pay for is faded. (Joe, 2027-01-01.)

const W := 470.0
const HEAD := 82.0
const ROW := 46.0
const FRAME := 10.0
const NOTE_X := 54.0
const NOTE_W := 398.0
const PEN := Color("#1f3a80")
const RED := Color("#b5322a")
const TRACK := Color("#f4f2ea")
const STEEL := Color("#8d9193")
const NOTE := Color("#f2e7b8")


func _design_size() -> Vector2:
	return Vector2(W, HEAD + FRAME * 2.0 + ROW * maxi(1, items.size()) + 142.0 + MONEY_BAR_H)


## "Sniper rifle, "The Farmhand"" as what it is and what it's called.
static func split_name(full: String) -> PackedStringArray:
	var cut := full.find(", \"")
	if cut < 0:
		return PackedStringArray([full, ""])
	return PackedStringArray([full.left(cut), full.substr(cut + 2)])


func _draw() -> void:
	_rows.clear()
	_batch.begin()
	var flat := Transform2D.IDENTITY
	var tall := FRAME * 2.0 + ROW * maxi(1, items.size())
	DrawnKit.round_box(_batch, flat, r(3, 6, W, HEAD + tall), 5.0 * k, Color(0, 0, 0, 0.35))
	# The sign over it.
	DrawnKit.round_box(_batch, flat, r(0, 0, W, HEAD + 6), 5.0 * k, Color("#d9d6cc"))
	DrawnKit.round_box(_batch, flat, r(3, 3, W - 6, HEAD), 3.0 * k, RED)
	# The steel frame, and the white board with a track under each row.
	DrawnKit.round_box(_batch, flat, r(0, HEAD, W, tall), 4.0 * k, STEEL)
	_batch.draw_rect(r(0, HEAD, W, 2), STEEL.lightened(0.35))
	_batch.draw_rect(r(FRAME - 1, HEAD + FRAME - 1, W - FRAME * 2 + 2, tall - FRAME * 2 + 2), STEEL.darkened(0.3))
	_batch.draw_rect(r(FRAME, HEAD + FRAME, W - FRAME * 2, tall - FRAME * 2), TRACK)
	_batch.draw_rect(r(FRAME, HEAD + FRAME, W - FRAME * 2, 4), Color(0, 0, 0, 0.12)) # the frame's shade
	for i in items.size():
		var y := HEAD + FRAME + ROW * i
		_rows.append(r(FRAME, y, W - FRAME * 2, ROW))
		if i == selected:
			_batch.draw_rect(r(FRAME, y, W - FRAME * 2, ROW), HudStyle.FORM)
		if i < items.size() - 1:
			_batch.draw_rect(r(FRAME, y + ROW - 2, W - FRAME * 2, 2), Color("#d3d0c6"))
			_batch.draw_rect(r(FRAME, y + ROW, W - FRAME * 2, 1), Color.WHITE)
	if selected < items.size():
		_batch.draw_rect(r(FRAME - 1, HEAD + FRAME + ROW * selected - 1, W - FRAME * 2 + 2, ROW + 1), HudStyle.FOCUS, false, 4.0 * k)
	_batch.flush()
	words(HudStyle.stamp_font(), title.to_upper(), W * 0.5, 49, 42, HudStyle.PAPER, HORIZONTAL_ALIGNMENT_CENTER, W - 40)
	words(HudStyle.body_font(), subtitle, W * 0.5, 72, 14, HudStyle.PAPER, HORIZONTAL_ALIGNMENT_CENTER, W - 30)
	for i in items.size():
		var it: Dictionary = items[i]
		var on := bool(it.get("enabled", true)) and int(it.get("price", 0)) <= money
		var base := HEAD + FRAME + ROW * i + 35.0
		var price := price_text(it).to_upper()
		var pw := _slid(price, W - FRAME - 13, base, Color(RED, 1.0 if on else 0.38), i * 31 + 7, true, 200.0)
		_slid(split_name(str(it.get("name", "?")))[0].to_upper(), FRAME + 13, base, Color(HudStyle.INK, 1.0 if on else 0.38), i * 17, false, W - FRAME * 2 - 40.0 - pw)
	if items.is_empty():
		_slid("NOTHING IN TODAY", FRAME + 13, HEAD + FRAME + 35.0, Color(HudStyle.INK, 0.5), 3, false, W - 60.0)
	_draw_note(HEAD + tall + 16.0)
	money_bar(0, size.y / k - MONEY_BAR_H - 2.0, W, "Buy", "Close")


## Letters slid along the track, each a hair off. Returns how wide (at 900).
func _slid(text: String, x: float, base: float, c: Color, seed: int, from_right: bool, room: float) -> float:
	var f := HudStyle.heading_font()
	var gap := 1.8 * k
	var s := fs(34)
	var w := _wide(f, text, s, gap)
	if w > room * k:
		s = maxi(8, int(s * room * k / w))
		w = _wide(f, text, s, gap)
	var at := x * k - (w if from_right else 0.0)
	for n in text.length():
		var ch := text[n]
		var cw := f.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, s).x
		var wob := sin(float(seed * 7 + n * 13) * 1.7)
		draw_set_transform(Vector2(at, base * k + wob * 1.1 * k), sin(float(seed + n * 5) * 2.3) * 0.022)
		draw_char(f, Vector2.ZERO, ch, s, c)
		at += cw + gap
	draw_set_transform(Vector2.ZERO)
	return w / k


static func _wide(f: Font, text: String, s: int, gap: float) -> float:
	var w := 0.0
	for ch in text:
		w += f.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, s).x + gap
	return w


## The note under the board: what the thing is, or what just happened.
func _draw_note(y: float) -> void:
	var it := item()
	var said := message
	var called := ""
	if said == "":
		said = str(it.get("note", ""))
		var nick := split_name(str(it.get("name", "")))[1]
		if nick != "":
			called = "It's %s." % nick
	if said == "":
		return
	var pen := HudStyle.pen_font()
	# Written smaller when there's more to say, to stay on the note.
	var px := 25.0
	var room := (NOTE_W - 34.0) * k
	var h := 0.0
	while true:
		h = pen.get_multiline_string_size(said, HORIZONTAL_ALIGNMENT_LEFT, room, fs(px)).y / k
		if h <= (62.0 if called != "" else 88.0) or px <= 17.0:
			break
		px -= 1.0
	var tall := clampf(h + 20.0 + (24.0 if called != "" else 0.0), 54.0, 116.0)
	draw_set_transform(Vector2(NOTE_X, y) * k, -0.016)
	DrawnKit.round_box(_batch, Transform2D.IDENTITY, r(2, 4, NOTE_W, tall), 1.0, Color(0, 0, 0, 0.3))
	DrawnKit.round_box(_batch, Transform2D.IDENTITY, r(0, 0, NOTE_W, tall), 1.0, NOTE)
	_batch.draw_colored_polygon(PackedVector2Array([Vector2(150, -10) * k, Vector2(243, -12) * k, Vector2(244, 9) * k, Vector2(151, 11) * k]), Color(0.93, 0.91, 0.83, 0.85))
	_batch.flush()
	var ascent := pen.get_ascent(fs(px))
	draw_multiline_string(pen, Vector2(17 * k, 9 * k + ascent), said, HORIZONTAL_ALIGNMENT_LEFT, room, fs(px), -1, HudStyle.BARN if message != "" else PEN)
	if called != "":
		words(pen, called, 17, tall - 11, 22, HudStyle.BARN, HORIZONTAL_ALIGNMENT_LEFT, NOTE_W - 34.0)
	draw_set_transform(Vector2.ZERO)
