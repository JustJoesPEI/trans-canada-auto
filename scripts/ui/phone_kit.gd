class_name PhoneKit
extends RefCounted
## What the phone's own apps are drawn with (docs/style.md, the interface):
## the home screen's icons, SpudDash's order cards and pay boxes, the cork
## and pinned slips of Jobs, the Garage's bays. Sizes are px at 900 high;
## Phone.u() makes them this screen's. (Joe, 2027-01-01.)

const CORK := Color("#b98a57")
const CORK_EDGE := Color("#6b4526")
const CREAM := Color("#ece8dc")
const PEN := Color("#1f3a80")
const DIM := HudStyle.INK_DIM


## The batch a control draws its shapes with, kept on it: a ShapeBatch owns
## its mesh, and one made inside a draw callback is gone before the frame
## it was for is drawn.
static func batch(ci: CanvasItem) -> ShapeBatch:
	if not ci.has_meta(&"shapes"):
		ci.set_meta(&"shapes", ShapeBatch.new(ci))
	return ci.get_meta(&"shapes") as ShapeBatch


# --- cards and buttons ---------------------------------------------------------------------------

static func box(c: Color, radius := 8, pad := Vector2(13, 11)) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = c
	sb.set_corner_radius_all(radius)
	sb.anti_aliasing = true
	sb.content_margin_left = pad.x
	sb.content_margin_right = pad.x
	sb.content_margin_top = pad.y
	sb.content_margin_bottom = pad.y
	return sb


## A column in a panel: {"panel", "col"}.
static func card(sb: StyleBox, gap := 4) -> Dictionary:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", sb)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", gap)
	panel.add_child(col)
	return {"panel": panel, "col": col}


## A white card on the app's page.
static func sheet(phone: Phone, pad := Vector2(13, 11)) -> Dictionary:
	var sb := box(Color.WHITE, phone.u(8), pad * phone.scale_k())
	sb.shadow_color = Color(0, 0, 0, 0.2)
	sb.shadow_size = 3
	sb.shadow_offset = Vector2(0, 1)
	return card(sb, phone.u(5))


static func words(phone: Phone, text: String, px: float, c: Color, font: Font = null) -> Label:
	var l := HudStyle.menu_label(text, phone.u(px), c)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_override("font", font if font != null else HudStyle.body_font())
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l


## Two lines' worth side by side: the left one takes the room.
static func pair(left: Label, right: Label) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_child(left)
	right.autowrap_mode = TextServer.AUTOWRAP_OFF
	right.size_flags_horizontal = Control.SIZE_SHRINK_END
	row.add_child(right)
	return row


static func flow(phone: Phone) -> HFlowContainer:
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", phone.u(8))
	row.add_theme_constant_override("v_separation", phone.u(7))
	return row


## A small sign: green to go, `quiet` paper with a green edge, `stop` red.
static func button(phone: Phone, text: String, action: Callable, quiet := false, stop := false) -> Button:
	var b := HudStyle.sign_button(Button.new(), phone.u(13.5), quiet)
	b.text = text
	b.focus_mode = Control.FOCUS_ALL
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	for state in ["normal", "hover", "pressed", "hover_pressed"]:
		var sb := b.get_theme_stylebox(state) as StyleBoxFlat
		sb.content_margin_left = phone.u(11)
		sb.content_margin_right = phone.u(11)
		sb.content_margin_top = phone.u(6)
		sb.content_margin_bottom = phone.u(6)
		sb.set_border_width_all(1 if quiet else 0)
		sb.shadow_size = 0
		if stop:
			sb.bg_color = HudStyle.BARN if state == "normal" else HudStyle.BARN.lightened(0.1)
	if stop:
		for s in ["font_pressed_color", "font_hover_pressed_color"]:
			b.add_theme_color_override(s, HudStyle.PAPER)
	if action.is_valid():
		b.pressed.connect(action)
	return b


## A red button that asks first, where it stands: pressed, it turns into
## the one that leaves things alone (picked) and the one that does it.
static func asking(phone: Phone, text: String, keep: String, sure: String, action: Callable) -> Control:
	var row := flow(phone)
	var first := button(phone, text, Callable(), false, true)
	first.set_meta(&"careful", true) # (never what an app opens on: Phone._focus_first)
	row.add_child(first)
	first.pressed.connect(func() -> void:
		row.remove_child(first)
		first.queue_free()
		var stay := button(phone, keep, phone.refresh, true)
		row.add_child(stay)
		row.add_child(button(phone, sure, action, false, true))
		stay.grab_focus())
	return row


## One way of taking an order: what help you get, and what it pays.
static func pay_box(phone: Phone, help: String, pay: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = "%s %s" % [help, pay]
	b.clip_text = true
	b.focus_mode = Control.FOCUS_ALL
	b.custom_minimum_size.y = phone.u(47)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.add_theme_font_size_override("font_size", phone.u(10))
	for s in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(s, Color(0, 0, 0, 0)) # (drawn below, in two lines)
	for state in ["normal", "hover", "pressed", "focus"]:
		var sb := box(Color.WHITE if state == "normal" else Color("#fffbe9"), phone.u(6), Vector2.ZERO)
		sb.border_color = HudStyle.FOCUS if state == "focus" else Color("#c9c3b4")
		sb.set_border_width_all(3 if state == "focus" else 1)
		b.add_theme_stylebox_override(state, sb)
	b.draw.connect(func() -> void:
		b.draw_string(HudStyle.body_font(), Vector2(0, b.size.y * 0.37), help, HORIZONTAL_ALIGNMENT_CENTER, b.size.x, phone.u(12), DIM)
		b.draw_string(HudStyle.heading_font(), Vector2(0, b.size.y * 0.86), pay, HORIZONTAL_ALIGNMENT_CENTER, b.size.x, phone.u(24), HudStyle.INK))
	b.pressed.connect(action)
	return b


## A slip pinned on the cork, a little crooked: {"panel", "col"}. Put
## "panel" in the page. `tabs` are torn off along the foot, the numbers in
## `gone` already taken.
static func slip(phone: Phone, paper: Color, pin: Color, tilt: float, tabs := "", gone: Array = []) -> Dictionary:
	var k := phone.scale_k()
	var tab_h := 44.0 * k if tabs != "" else 0.0
	var sb := box(paper, 1, Vector2(16, 12) * k)
	sb.content_margin_top = 20.0 * k
	sb.content_margin_bottom = 12.0 * k + tab_h
	sb.shadow_color = Color(0, 0, 0, 0.35)
	sb.shadow_size = 4
	sb.shadow_offset = Vector2(0, 3)
	var out := card(sb, phone.u(5))
	var p := out["panel"] as PanelContainer
	p.offset_transform_enabled = true
	p.offset_transform_pivot_ratio = Vector2(0.5, 0.5)
	p.offset_transform_rotation = tilt
	p.draw.connect(func() -> void:
		var b := batch(p)
		b.begin()
		if tabs != "":
			const N := 7
			var w := p.size.x / N
			var top := p.size.y - tab_h
			_dashes(b, Vector2(0, top), Vector2(p.size.x, top), k)
			for i in N:
				if i in gone: # torn off: the cork shows through
					b.draw_rect(Rect2(w * i + 1, top + 1, w - 1, tab_h + 5), CORK)
				elif i < N - 1:
					_dashes(b, Vector2(w * (i + 1), top), Vector2(w * (i + 1), p.size.y), k)
		var at := Vector2(p.size.x * 0.5, 2.0 * k)
		b.draw_circle(at + Vector2(2, 3) * k, 7.0 * k, Color(0, 0, 0, 0.3))
		b.draw_circle(at, 7.5 * k, pin.darkened(0.2))
		b.draw_circle(at - Vector2(0.8, 0.8) * k, 6.2 * k, pin)
		b.draw_circle(at - Vector2(2.6, 2.6) * k, 1.9 * k, pin.lightened(0.45))
		b.flush()
		if tabs != "":
			var f := HudStyle.heading_font()
			var s := phone.u(15)
			var w := p.size.x / 7
			var tw := f.get_string_size(tabs, HORIZONTAL_ALIGNMENT_LEFT, -1, s).x
			for i in 7:
				if not i in gone:
					p.draw_set_transform(Vector2(w * (i + 0.5) - s * 0.36, p.size.y - tab_h * 0.5 - tw * 0.5), PI * 0.5)
					p.draw_string(f, Vector2.ZERO, tabs, HORIZONTAL_ALIGNMENT_LEFT, -1, s, HudStyle.INK)
			p.draw_set_transform(Vector2.ZERO))
	return out


static func _dashes(b: ShapeBatch, from: Vector2, to: Vector2, k: float) -> void:
	var d := (to - from).normalized()
	var x := 0.0
	while x < from.distance_to(to):
		b.draw_line(from + d * x, from + d * minf(x + 4.0 * k, from.distance_to(to)), Color(0, 0, 0, 0.45), 1.5 * k)
		x += 8.0 * k


## Cork: specks over the brown, the same ones every time.
static func cork(ci: CanvasItem, rect: Rect2) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1905
	var b := batch(ci)
	b.begin()
	for i in int(rect.get_area() / 190.0):
		var at := rect.position + Vector2(rng.randf(), rng.randf()) * rect.size
		var s := Vector2(rng.randf_range(1.5, 5.0), rng.randf_range(1.0, 3.0))
		b.draw_rect(Rect2(at, s), CORK.darkened(rng.randf_range(0.06, 0.24)) if rng.randf() < 0.65 else CORK.lightened(rng.randf_range(0.05, 0.16)))
	b.flush()


## An empty parking space, seen from above: the painted lines, and words.
static func bay(phone: Phone, text: String) -> Control:
	var c := Control.new()
	c.custom_minimum_size.y = phone.u(70)
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.draw.connect(func() -> void:
		var k := phone.scale_k()
		c.draw_rect(Rect2(Vector2.ZERO, c.size), Color("#c4c3bc"))
		c.draw_polyline(PackedVector2Array([Vector2(1.5 * k, c.size.y), Vector2(1.5 * k, 1.5 * k), Vector2(c.size.x - 1.5 * k, 1.5 * k), Vector2(c.size.x - 1.5 * k, c.size.y)]), Color.WHITE, 3.0 * k)
		c.draw_string(HudStyle.heading_font(), Vector2(0, c.size.y * 0.5 + phone.u(8)), text, HORIZONTAL_ALIGNMENT_CENTER, c.size.x, phone.u(22), Color("#77766f")))
	return c


# --- Records: the honour board at the rink ---------------------------------------------------------

const WOOD := Color("#5a3619")
const WOOD_DARK := Color("#3a200e")
const GILT := Color("#e9c765")
const MASKING := Color("#efe9d6")
## px of a row's right side: the town's best, and yours.
const BOARD_COLS := Vector2(86, 84)


## Varnished boards down the page, the same ones every time.
static func boards(ci: Control, top: float, rad: float) -> void:
	var b := batch(ci)
	b.begin()
	var rng := RandomNumberGenerator.new()
	rng.seed = 1948
	var x := 0.0
	while x < ci.size.x:
		var w := minf(ci.size.x * rng.randf_range(0.09, 0.15), ci.size.x - x)
		# (not past the screen's round corners)
		var into := maxf(0.0, rad - minf(x, ci.size.x - x - w))
		var foot := ci.size.y - (rad - sqrt(maxf(0.0, rad * rad - into * into)))
		b.draw_rect(Rect2(x, top, w, foot - top), WOOD.lightened(rng.randf_range(0.0, 0.05)) if rng.randf() < 0.5 else WOOD.darkened(rng.randf_range(0.02, 0.1)))
		b.draw_rect(Rect2(x, top, maxf(1.0, rad * 0.05), foot - top), WOOD.darkened(0.25))
		x += w
	b.flush()


## A kind's heading, painted white; the first has the columns' names.
static func board_head(phone: Phone, text: String, cols: bool) -> Control:
	var c := Control.new()
	c.custom_minimum_size.y = phone.u(34)
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.draw.connect(func() -> void:
		var f := HudStyle.heading_font()
		var k := phone.scale_k()
		c.draw_string(f, Vector2(9 * k, c.size.y - 5 * k), text.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, phone.u(23), HudStyle.PAPER)
		if cols:
			c.draw_string(f, Vector2(c.size.x - (BOARD_COLS.x + BOARD_COLS.y + 6) * k, c.size.y - 5 * k), "TOWN", HORIZONTAL_ALIGNMENT_CENTER, BOARD_COLS.x * k, phone.u(17), HudStyle.PAPER)
			c.draw_string(f, Vector2(c.size.x - (BOARD_COLS.y + 6) * k, c.size.y - 5 * k), "YOU", HORIZONTAL_ALIGNMENT_CENTER, BOARD_COLS.y * k, phone.u(17), HudStyle.PAPER))
	return c


## A line of the board: the place, the best there painted in gold with
## whose it is, and the other one on masking tape. Yours is on tape till
## it's the best; then it's yours in gold and theirs on tape.
static func board_row(phone: Phone, place: String, best: String, whose: String, taped: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = "%s %s %s %s" % [place, best, whose, taped]
	b.clip_text = true
	b.focus_mode = Control.FOCUS_ALL
	b.custom_minimum_size.y = phone.u(47)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.add_theme_font_size_override("font_size", phone.u(10))
	for s in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(s, Color(0, 0, 0, 0)) # (drawn below)
	for state in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
		var sb := box(Color(1, 1, 1, 0.07 if state in ["hover", "pressed", "hover_pressed"] else 0.0), phone.u(3), Vector2.ZERO)
		if state == "focus":
			sb.border_color = HudStyle.FOCUS
			sb.set_border_width_all(3)
		b.add_theme_stylebox_override(state, sb)
	b.pressed.connect(action)
	b.draw.connect(func() -> void:
		var k := phone.scale_k()
		var w := b.size.x
		var h := b.size.y
		var bt := batch(b)
		bt.begin()
		bt.draw_rect(Rect2(0, h - 2 * k, w, k), WOOD_DARK)
		bt.draw_rect(Rect2(0, h - k, w, k), WOOD.lightened(0.14))
		var tape := Transform2D(-0.026, Vector2(w - (BOARD_COLS.y + 6) * k, 12 * k))
		bt.draw_colored_polygon(tape * PackedVector2Array([Vector2(0, 2) * k, Vector2(BOARD_COLS.y, 2) * k, Vector2(BOARD_COLS.y, 27) * k, Vector2(0, 27) * k]), Color(0, 0, 0, 0.3))
		bt.draw_colored_polygon(tape * PackedVector2Array([Vector2.ZERO, Vector2(BOARD_COLS.y, 0) * k, Vector2(BOARD_COLS.y, 25) * k, Vector2(0, 25) * k]), MASKING)
		bt.flush()
		var gilt := HudStyle.sign_painter_font()
		var room := w - (BOARD_COLS.x + BOARD_COLS.y + 20) * k
		var s := phone.u(16)
		while s > 9 and gilt.get_multiline_string_size(place, HORIZONTAL_ALIGNMENT_LEFT, room, s).y > h - 5 * k:
			s -= 1
		var ph := gilt.get_multiline_string_size(place, HORIZONTAL_ALIGNMENT_LEFT, room, s).y
		b.draw_multiline_string(gilt, Vector2(9 * k, (h - ph) * 0.5 + gilt.get_ascent(s) - k), place, HORIZONTAL_ALIGNMENT_LEFT, room, s, -1, GILT)
		var x := w - (BOARD_COLS.x + BOARD_COLS.y + 8) * k
		_fitted(b, gilt, best, Vector2(x, 23 * k), BOARD_COLS.x * k - 4, phone.u(19), GILT)
		_fitted(b, HudStyle.body_font(), whose, Vector2(x, 38 * k), BOARD_COLS.x * k - 4, phone.u(12), Color("#cdb282"))
		b.draw_set_transform_matrix(tape)
		_fitted(b, HudStyle.marker_font(), taped, Vector2(3, 19.5) * k, (BOARD_COLS.y - 6) * k, phone.u(18), HudStyle.INK)
		b.draw_set_transform(Vector2.ZERO))
	return b


## Words centred in `w` from `at` (its baseline), smaller if they have to be.
static func _fitted(ci: CanvasItem, f: Font, text: String, at: Vector2, w: float, s: int, c: Color) -> void:
	while s > 8 and f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, s).x > w:
		s -= 1
	ci.draw_string(f, at, text, HORIZONTAL_ALIGNMENT_CENTER, w, s, c)


# --- To Do: the fridge door --------------------------------------------------------------------------

const FRIDGE := Color("#e4e7e5")


## The door's sheen, top to bottom.
static func fridge(ci: Control, _top: float, _rad: float) -> void:
	var top := 0.0
	var w := ci.size.x
	var h := ci.size.y
	ci.draw_polygon(PackedVector2Array([Vector2(w * 0.12, top), Vector2(w * 0.3, top), Vector2(w * 0.3, h), Vector2(w * 0.12, h)]),
		PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 0.5), Color(1, 1, 1, 0.5), Color(1, 1, 1, 0)]))
	ci.draw_polygon(PackedVector2Array([Vector2(w * 0.3, top), Vector2(w * 0.55, top), Vector2(w * 0.55, h), Vector2(w * 0.3, h)]),
		PackedColorArray([Color(1, 1, 1, 0.5), Color(1, 1, 1, 0), Color(1, 1, 1, 0), Color(1, 1, 1, 0.5)]))


## The list under the potato magnet. Each line is {"text", "box" (to tick),
## "done" (crossed out), "red", "tight" (the next is part of it)}.
static func fridge_note(phone: Phone, title: String, lines: Array) -> Control:
	var c := Control.new()
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var pen := HudStyle.pen_font()
	var k := phone.scale_k()
	var s := phone.u(25)
	var step := pen.get_height(s)
	var wide := 274.0 * k ## the words' room, a line's box taken off
	var rows: Array = []
	for l: Dictionary in lines:
		var at := PackedStringArray()
		var now := ""
		for word in str(l["text"]).split(" ", false):
			if now != "" and pen.get_string_size(now + " " + word, HORIZONTAL_ALIGNMENT_LEFT, -1, s).x > wide - 30 * k:
				at.append(now)
				now = ""
			now += ("" if now == "" else " ") + word
		at.append(now)
		for i in at.size():
			rows.append([at[i], l, i == 0])
		if not l.has("tight"): # (what goes with it is on the next line)
			rows.append(["", {}, false])
	c.custom_minimum_size.y = (64 * k) + step * maxf(6.0, rows.size() + 1.0) + 10 * k
	c.draw.connect(func() -> void:
		var w := 318.0 * k
		var h := c.size.y - 30 * k
		c.draw_set_transform(Vector2((c.size.x - w) * 0.5, 26 * k), -0.022)
		var b := batch(c)
		b.begin()
		b.draw_rect(Rect2(2 * k, 5 * k, w, h), Color(0, 0, 0, 0.2))
		b.draw_rect(Rect2(0, 0, w, h), Color("#fbf6d8"))
		var base := 62.0 * k
		var y := base + 5 * k
		while y < h - 4 * k:
			b.draw_rect(Rect2(0, y, w, maxf(1.0, k)), Color("#9fc0d0", 0.55))
			y += step
		for i in rows.size():
			var l: Dictionary = rows[i][1]
			if bool(rows[i][2]) and l.has("box"):
				b.draw_rect(Rect2(20 * k, base + step * (i + 1) - 18 * k, 18 * k, 18 * k), PEN, false, 2.5 * k)
		b.flush()
		c.draw_string(pen, Vector2(20 * k, base), title, HORIZONTAL_ALIGNMENT_LEFT, -1, phone.u(34), PEN)
		for i in rows.size():
			var l: Dictionary = rows[i][1]
			var text := str(rows[i][0])
			if text == "":
				continue
			var x := (48.0 if l.has("box") or l.has("red") else 20.0) * k
			var at := Vector2(x, base + step * (i + 1))
			var ink := HudStyle.BARN if l.has("red") else Color(PEN, 0.6 if l.has("done") else 1.0)
			c.draw_string(pen, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, s, ink)
			if l.has("done"):
				var tw := pen.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, s).x
				c.draw_line(at + Vector2(-4, -6) * k, at + Vector2(tw + 4 * k, -9 * k), ink, 2.2 * k, true)
		# The magnet.
		c.draw_set_transform(Vector2(c.size.x * 0.5 - 42 * k, 0))
		var flat := Transform2D(0.0, Vector2(1.18, 0.78), 0.0, Vector2(-10, 2) * k)
		b.draw_colored_polygon(Transform2D(0.0, Vector2(3, 5) * k) * (flat * _spud_ring(0.82 * k)), Color(0, 0, 0, 0.25))
		b.draw_colored_polygon(flat * _spud_ring(0.82 * k), Color("#a97b45"))
		b.draw_line(Vector2(28, 17) * k, Vector2(46, 12) * k, Color("#c79b63"), 5 * k, true)
		for eye in [Vector2(58, 20), Vector2(34, 31), Vector2(58, 34)]:
			b.draw_circle(eye * k, 2.4 * k, Color("#6b4526"))
		b.flush()
		c.draw_set_transform(Vector2.ZERO))
	return c


## The power bill, there for company. It never asks for money.
static func power_bill(phone: Phone) -> Control:
	var c := Control.new()
	c.custom_minimum_size.y = phone.u(140)
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.draw.connect(func() -> void:
		var k := phone.scale_k()
		c.draw_set_transform(Vector2(c.size.x - 206 * k, 12 * k), 0.05)
		var b := batch(c)
		b.begin()
		b.draw_rect(Rect2(k, 4 * k, 184 * k, 108 * k), Color(0, 0, 0, 0.2))
		b.draw_rect(Rect2(0, 0, 184 * k, 108 * k), Color.WHITE)
		b.draw_circle(Vector2(93, 3) * k, 12 * k, Color(0, 0, 0, 0.25))
		b.draw_circle(Vector2(92, 0) * k, 12 * k, HudStyle.BARN)
		b.draw_circle(Vector2(88, -4) * k, 3 * k, HudStyle.BARN.lightened(0.4))
		b.flush()
		c.draw_string(HudStyle.heading_font(), Vector2(13, 35) * k, "POWER BILL", HORIZONTAL_ALIGNMENT_LEFT, -1, phone.u(23), HudStyle.HARBOUR)
		c.draw_string(HudStyle.body_font(), Vector2(13, 52) * k, "Estimated reading.", HORIZONTAL_ALIGNMENT_LEFT, -1, phone.u(12), DIM)
		c.draw_string(HudStyle.body_font(), Vector2(13, 67) * k, "Actual amount.", HORIZONTAL_ALIGNMENT_LEFT, -1, phone.u(12), DIM)
		c.draw_string(HudStyle.heading_font(), Vector2(13, 96) * k, "$612.18", HORIZONTAL_ALIGNMENT_LEFT, -1, phone.u(29), HudStyle.CLAY)
		c.draw_set_transform(Vector2.ZERO))
	return c


# --- the home screen's icons ---------------------------------------------------------------------

## What each app's icon is drawn on.
const GROUNDS := {"map": Color("#8cc3a0"), "jobs": CORK, "spuddash": Color("#8a3a2e"), "garage": Color("#6e8fb5"),
	"kinbook": Color("#2c5a7a"), "records": HudStyle.PAPER, "todo": HudStyle.PLATE}


## An app's icon, filling `ci` (px): a picture of the thing itself. An app
## with no picture yet gets its first letter on its colour.
static func draw_icon(ci: CanvasItem, id: String, title: String, colour: Color, px: float, lift := 0.0) -> void:
	var k := px / 76.0
	var ground: Color = GROUNDS.get(id, colour)
	var b := batch(ci)
	b.begin()
	var flat := Transform2D.IDENTITY
	DrawnKit.round_box(b, flat, Rect2(0, 2.5 * k, px, px), 17 * k, Color(0, 0, 0, 0.3))
	DrawnKit.round_box(b, flat, Rect2(0, 0, px, px), 17 * k, ground.lightened(lift))
	var paper := HudStyle.PAPER
	var ink := HudStyle.INK
	match id:
		"map":
			b.draw_colored_polygon(_at([10, 18, 28, 11, 48, 18, 66, 11, 66, 58, 48, 65, 28, 58, 10, 65], k), paper)
			b.draw_colored_polygon(_at([28, 11, 48, 18, 48, 65, 28, 58], k), paper.darkened(0.07))
			b.draw_polyline(_at([14, 52, 30, 38, 44, 44, 60, 26], k), Color("#e5d52f"), 6 * k, true)
			b.draw_arc(Vector2(60, 25) * k, 7.5 * k, 0, TAU, 25, HudStyle.PLATE, 3 * k, true)
		"jobs":
			DrawnKit.round_box(b, flat, Rect2(3 * k, 3 * k, px - 6 * k, px - 6 * k), 14 * k, CORK_EDGE, false, 6 * k)
			var t := Transform2D(-0.09, Vector2(38, 42) * k).scaled_local(Vector2(k, k))
			b.draw_colored_polygon(t * PackedVector2Array([Vector2(-19, -22), Vector2(19, -22), Vector2(19, 20), Vector2(-19, 20)]), paper)
			for line: Array in [[-8, 13], [0, 13], [8, 4]]:
				b.draw_line(t * Vector2(-13, line[0]), t * Vector2(line[1], line[0]), DIM, 3 * k, true)
			b.draw_circle(Vector2(37, 21) * k, 6 * k, HudStyle.BARN)
			b.draw_circle(Vector2(35.5, 19.5) * k, 1.7 * k, HudStyle.BARN.lightened(0.5))
		"spuddash":
			spud(b, Vector2(5, 12) * k, 0.72 * k)
		"garage":
			b.draw_colored_polygon(_at([8, 32, 38, 12, 68, 32, 68, 66, 8, 66], k), paper)
			b.draw_rect(Rect2(17 * k, 36 * k, 42 * k, 30 * k), Color("#2e4a3c"))
			b.draw_line(Vector2(17, 43) * k, Vector2(59, 43) * k, paper, 2 * k)
			b.draw_line(Vector2(17, 50) * k, Vector2(59, 50) * k, paper, 2 * k)
			b.draw_colored_polygon(_at([22, 66, 22, 60, 27, 54, 49, 54, 54, 60, 54, 66], k), ink)
			b.draw_circle(Vector2(28, 61) * k, 2.5 * k, HudStyle.BUTTER)
			b.draw_circle(Vector2(48, 61) * k, 2.5 * k, HudStyle.BUTTER)
		"records":
			b.draw_rect(Rect2(35 * k, 44 * k, 6 * k, 32 * k), Color("#8d9193"))
			DrawnKit.round_box(b, flat, Rect2(16 * k, 10 * k, 44 * k, 36 * k), 3 * k, ink)
			b.flush()
			ci.draw_string(HudStyle.heading_font(), Vector2(16, 38.5) * k, "87", HORIZONTAL_ALIGNMENT_CENTER, 44 * k, int(32 * k), Color("#f2a01f"))
		"todo":
			var t := Transform2D(0.07, Vector2(38, 38) * k).scaled_local(Vector2(k, k))
			b.draw_colored_polygon(t * PackedVector2Array([Vector2(-21, -26), Vector2(21, -26), Vector2(21, 28), Vector2(-21, 28)]), Color("#f7efb8"))
			b.draw_line(t * Vector2(-21, -18), t * Vector2(21, -18), HudStyle.BARN, 2 * k, true)
			for y: float in [-6.0, 8.0]:
				b.draw_polyline(t * PackedVector2Array([Vector2(-15, y), Vector2(-11, y + 4), Vector2(-5, y - 4)]), PEN, 3 * k, true)
				b.draw_line(t * Vector2(-1, y + 1), t * Vector2(15, y + 1), PEN, 2.5 * k, true)
			b.draw_line(t * Vector2(-1, 21), t * Vector2(10, 21), PEN, 2.5 * k, true)
		"kinbook":
			b.flush()
			ci.draw_string(HudStyle.body_font(), Vector2(0, 60) * k, "k", HORIZONTAL_ALIGNMENT_CENTER, px, int(62 * k), paper)
		_:
			b.flush()
			ci.draw_string(HudStyle.heading_font(), Vector2(0, 54) * k, title.left(1), HORIZONTAL_ALIGNMENT_CENTER, px, int(46 * k), ink if ground.get_luminance() > 0.55 else paper)
	b.flush()


static func _at(xy: Array, k: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in range(0, xy.size(), 2):
		out.append(Vector2(float(xy[i]), float(xy[i + 1])) * k)
	return out


## SpudDash's potato, making its best time (92 x 72 at s 1).
static func spud(b: ShapeBatch, at: Vector2, s: float) -> void:
	var ring := Transform2D(0.0, at) * _spud_ring(s, true)
	b.draw_colored_polygon(ring.slice(0, ring.size() - 1), Color("#d9a860"))
	b.draw_polyline(ring, HudStyle.INK, 3.0 * s, true)
	for eye in [Vector2(46, 27), Vector2(68, 33), Vector2(54, 50)]:
		b.draw_circle(at + eye * s, 3.2 * s, Color("#9a6a30"))
	for l: Array in [[2, 20, 26], [8, 19, 40], [2, 24, 54]]:
		b.draw_line(at + Vector2(l[0], l[2]) * s, at + Vector2(l[1], l[2]) * s, HudStyle.PAPER, 5.0 * s, true)


## A potato's outline at `s` (closed: its first point again at the end).
static func _spud_ring(s: float, closed := false) -> PackedVector2Array:
	var c := Curve2D.new()
	var pts := [Vector2(26, 40), Vector2(34, 17), Vector2(60, 10), Vector2(82, 25), Vector2(83, 48), Vector2(68, 64), Vector2(46, 64), Vector2(30, 54)]
	for i in pts.size() + 1:
		var along: Vector2 = (pts[(i + 1) % pts.size()] - pts[(i - 1 + pts.size()) % pts.size()]) / 6.0
		c.add_point(pts[i % pts.size()], -along, along)
	var ring := PackedVector2Array()
	for p in c.tessellate(4, 3.0):
		ring.append(p * s)
	return ring if closed else ring.slice(0, ring.size() - 1)
