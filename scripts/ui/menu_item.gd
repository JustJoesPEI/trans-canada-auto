class_name MenuItem
extends Button
## One thing to pick on the title or the pause menu (TitleMenu), drawn as
## what it's printed on (docs/style.md, "The interface"):
##   * on the title, a line in the visitor guide's contents: the name big
##     in the plate's lettering, dotted leaders, what it is, plain, at the
##     end; the one you're on circled in green pen (the same pen as the
##     waypoint on the minimap);
##   * paused, a paper tag on a thing in the glovebox (the road map, the
##     registration, the owner's manual, the keys): the name, and under it
##     what it's for; the one you're on with the sticker-gold edge.
## The button's own text is the name (TitleMenu sets "Play" or "Resume"),
## drawn here, not by the Button, which draws nothing of its own.

const GUIDE_SIZE := 40
const GUIDE_HEIGHT := 54.0
const TAG_SIZE := 34
const TAG_SUB_SIZE := 15
const PEN := HudStyle.PLATE
const LEADER := Color("#9b968a")

## "guide" or "tag".
var mode := "guide":
	set(m):
		mode = m
		_fit()
		queue_redraw()
## What it is, at the end of the guide's line ("Into town").
var desc := ""
## Under the name on the glovebox's tag ("Graphics, sound"); none if "".
var sub := ""


func _init(name_text := "", guide_desc := "", tag_sub := "") -> void:
	text = name_text
	desc = guide_desc
	sub = tag_sub
	focus_mode = Control.FOCUS_ALL
	var none := StyleBoxEmpty.new()
	for s in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
		add_theme_stylebox_override(s, none)
	for s in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color", "font_disabled_color"]:
		add_theme_color_override(s, Color(0, 0, 0, 0))
	# The mouse and the pad pick the same way: on it is picked.
	mouse_entered.connect(func() -> void:
		if not disabled and is_visible_in_tree():
			grab_focus())
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)
	_fit()


func _fit() -> void:
	if mode == "guide":
		custom_minimum_size = Vector2(0, GUIDE_HEIGHT)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		return
	var f := HudStyle.heading_font()
	var w := f.get_string_size(text.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, TAG_SIZE).x
	if sub != "":
		w = maxf(w, HudStyle.body_font().get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, TAG_SUB_SIZE).x)
	custom_minimum_size = Vector2(w + 52.0, 76.0 if sub != "" else 52.0)
	size = custom_minimum_size


func _draw() -> void:
	if mode == "guide":
		_draw_guide()
	else:
		_draw_tag()


func _draw_guide() -> void:
	var f := HudStyle.heading_font()
	var b := HudStyle.body_font()
	var ink := Color(HudStyle.INK, 0.4 if disabled else 1.0)
	var title := text.to_upper()
	var nw := f.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, GUIDE_SIZE).x
	var base := size.y * 0.5 + GUIDE_SIZE * 0.36
	draw_string(f, Vector2(10, base), title, HORIZONTAL_ALIGNMENT_LEFT, -1, GUIDE_SIZE, ink)
	var dw := b.get_string_size(desc, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
	draw_string(b, Vector2(size.x - dw - 4.0, base - 2.0), desc, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(HudStyle.INK_DIM, ink.a))
	# The leaders: dots from the name to what it is (one call for the lot).
	var x := 10.0 + nw + 12.0
	var end := size.x - dw - 14.0
	var dots := PackedVector2Array()
	while x < end:
		dots.append(Vector2(x, base - 3.0))
		dots.append(Vector2(x + 3.0, base - 3.0))
		x += 11.0
	if dots.size() >= 2:
		draw_multiline(dots, Color(LEADER, ink.a), 3.0)
	if has_focus():
		draw_polyline(pen_loop(Rect2(10, base - GUIDE_SIZE * 0.78, nw, GUIDE_SIZE * 0.86), text.hash()), PEN, 3.0, true)


func _draw_tag() -> void:
	# A new name ("Resume") makes the tag a new size.
	var want := size
	_fit()
	if size != want:
		return
	var r := Rect2(Vector2.ZERO, size)
	draw_rect(Rect2(r.position + Vector2(3, 5), r.size), Color(0, 0, 0, 0.32))
	draw_rect(r, HudStyle.PAPER)
	# The string hole, punched at the left end.
	draw_arc(Vector2(16, size.y * 0.5), 5.0, 0.0, TAU, 16, HudStyle.INK_DIM, 2.0, true)
	var ink := Color(HudStyle.INK, 0.4 if disabled else 1.0)
	var mid := 26.0 + (size.x - 26.0) * 0.5
	var f := HudStyle.heading_font()
	var title := text.to_upper()
	var nw := f.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, TAG_SIZE).x
	draw_string(f, Vector2(mid - nw * 0.5, 40), title, HORIZONTAL_ALIGNMENT_LEFT, -1, TAG_SIZE, ink)
	if sub != "":
		var b := HudStyle.body_font()
		var sw := b.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, TAG_SUB_SIZE).x
		draw_string(b, Vector2(mid - sw * 0.5, 64), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, TAG_SUB_SIZE, Color(HudStyle.INK_DIM, ink.a))
	if has_focus():
		draw_rect(r.grow(-2.0), HudStyle.FOCUS, false, 4.0)


## A loop of pen round `r`, a hand's: a little lopsided, and the end runs
## past the start. `seed` keeps each one's wobble the same every frame.
## `pad` is how far it goes round the outside.
static func pen_loop(r: Rect2, seed: int, pad := Vector2(16, 9)) -> PackedVector2Array:
	var c := r.get_center()
	var rx := r.size.x * 0.5 + pad.x
	var ry := r.size.y * 0.5 + pad.y
	var ph := float(seed % 97) * 0.13
	var pts := PackedVector2Array()
	var n := 56
	for i in n + 7:
		var a := -2.3 + TAU * float(i) / n
		var k := 1.0 + 0.05 * sin(a * 3.0 + ph) + 0.045 * float(i) / n
		pts.append(c + Vector2(cos(a) * rx * k, sin(a) * ry * k))
	return pts
