class_name OnlineChat
extends Control
## Chat, on the left under the street sign and its hints (docs/online.md),
## as Kinbook, small (Joe, Dec 2026: the Kinbook idea, but quiet): its blue
## tab, then a paper bubble a line with the player's initial and name in
## their paint colour, and the game's own lines (someone arriving, leaving)
## as grey pills with Kinbook's pin. The last few, fading after a while;
## Enter to say something (the box takes the keys, and the player's held
## where they are while typing), Enter again to send, Esc to think better
## of it. Hidden with the HUD, and by Settings, Online ("Show chat").
##
## On a controller there's no typing, so there's quick chat: D-pad left
## holds up a cardboard sign with three lines in marker, a D-pad drawn
## beside each; a direction says it, left again turns the page, B (or a
## few seconds) puts it away. The car keeps going: it's a glance, not a
## menu. Not where the D-pad works something (a working vehicle's tool, a
## winch's remote in reach).

## Lines kept, lines shown at once, and how long a line stays up (s) when
## the box isn't open.
const KEEP := 40
const SHOWN := 8
## Lines shown when the box isn't open.
const SHOWN_IDLE := 4
const STAY := 12.0
const FADE := 1.5
const WIDTH := 480.0

var _lines: Array = [] ## [{id, who, text, colour}, msec said]
var _shown: Array = [] ## the lines up now, oldest first
var _feed: Control
var _feed_batch: ShapeBatch
var _box: LineEdit
var _typing := false
var _net: Node
## Quick chat: the card, and which page is up (-1: put away).
var _quick: Control
var _quick_batch: ShapeBatch
var _quick_page := -1
var _quick_time := 0.0
## How long quick chat stays up untouched (s).
const QUICK_STAY := 5.0

static var _quick_up := false
const TOP := 170.0 ## px down the screen, lower when something over it needs the room
static var _quick_closed_frame := -1


func _ready() -> void:
	name = "OnlineChat"
	add_to_group("online_settings")
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	position = Vector2(24, TOP) # (under the street sign, its heading and the key hints)
	size = Vector2(WIDTH, 300)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	col.size = size
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(col)
	_feed = Control.new()
	_feed.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_feed.custom_minimum_size = Vector2(WIDTH, 0)
	_feed_batch = ShapeBatch.new(_feed)
	_feed.draw.connect(_draw_feed)
	col.add_child(_feed)
	_box = LineEdit.new()
	_box.max_length = OnlineServer.CHAT_MAX
	_box.placeholder_text = OnlineLines.CHAT_HINT
	_box.add_theme_font_size_override("font_size", 16)
	_box.add_theme_color_override("font_color", HudStyle.INK)
	_box.add_theme_color_override("font_placeholder_color", Color(HudStyle.INK, 0.5))
	_box.add_theme_color_override("caret_color", HudStyle.INK)
	# Kinbook's "Write a comment" box.
	var field := StyleBoxFlat.new()
	field.bg_color = HudStyle.PAPER
	field.border_color = HudStyle.HARBOUR
	field.set_border_width_all(2)
	field.set_corner_radius_all(16)
	field.content_margin_left = 14
	field.content_margin_top = 5
	field.content_margin_bottom = 5
	_box.add_theme_stylebox_override("normal", field)
	_box.add_theme_stylebox_override("focus", field)
	_box.visible = false
	_box.text_submitted.connect(_send)
	col.add_child(_box)
	_quick = Control.new()
	_quick.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_quick.custom_minimum_size = SIGN
	_quick.visible = false
	_quick_batch = ShapeBatch.new(_quick)
	_quick.draw.connect(_draw_sign)
	col.add_child(_quick)
	_net = OnlineState.net()
	_net.chat.connect(_heard)
	_net.left_session.connect(func(_r: String) -> void:
		_close()
		_quick_close()
		_lines.clear()
		_refresh())
	visible = OnlineSettings.get_value("chat")


func online_settings_changed() -> void:
	visible = OnlineSettings.get_value("chat")
	if not visible:
		_close()
		_quick_close()
	_refresh()


## Adds a line: a player's (`id`, `who`) or the game's own (id 0).
func _heard(id: int, who: String, text: String) -> void:
	var shown := OnlineFilter.for_me(text, OnlineSettings.get_value("hide_swearing"))
	_lines.append([{"id": id, "who": who, "text": shown, "colour": _colour_of(id)}, Time.get_ticks_msec()])
	while _lines.size() > KEEP:
		_lines.pop_front()
	_refresh()


## A player's paint colour (their look's), for their bubble.
func _colour_of(id: int) -> Color:
	var look: Variant = {}
	if id == int(_net.get("my_id")):
		look = PlayerLook.load_look()
	else:
		var players: Variant = _net.get("players")
		if players is Dictionary and (players as Dictionary).has(id):
			look = ((players as Dictionary)[id] as Dictionary).get("look", {})
	var c: Variant = (look as Dictionary).get("paint") if look is Dictionary else null
	return c if c is Color else HudStyle.PLATE


static func _escape(t: String) -> String:
	return t.replace("[", "[lb]")


func _refresh() -> void:
	var now := Time.get_ticks_msec()
	_shown = []
	for l: Array in _lines.slice(maxi(0, _lines.size() - (SHOWN if _typing else SHOWN_IDLE))):
		if _typing or now - int(l[1]) < (STAY + FADE) * 1000.0:
			_shown.append(l[0])
	_feed.custom_minimum_size.y = _feed_height()
	_feed.visible = not _shown.is_empty() or _typing
	_feed.queue_redraw()


# --- the feed, as Kinbook ------------------------------------------------------------

const TAB_H := 22.0
const ROW := 30.0
const PILL := 26.0
const NAME_SIZE := 13
const TEXT_SIZE := 15
const LINE_H := 19.0


func _text_font() -> Font:
	return _feed.get_theme_default_font()


## A line's words in rows that fit `width`.
func _wrap(text: String, width: float) -> PackedStringArray:
	var f := _text_font()
	var out := PackedStringArray()
	var cur := ""
	for word in text.split(" ", false):
		var t := word if cur == "" else cur + " " + word
		if cur != "" and f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, TEXT_SIZE).x > width:
			out.append(cur)
			cur = word
		else:
			cur = t
	out.append(cur)
	return out


## A player's line in rows: beside the name if it fits, else under it.
func _rows_of(l: Dictionary) -> PackedStringArray:
	if int(l["id"]) == 0:
		return PackedStringArray([str(l["text"])])
	var name_w := HudStyle.body_font().get_string_size(str(l["who"]), HORIZONTAL_ALIGNMENT_LEFT, -1, NAME_SIZE).x
	var first := _wrap(str(l["text"]), WIDTH - 60.0 - name_w)
	if first.size() <= 1:
		return first
	var rows := PackedStringArray([""])
	rows.append_array(_wrap(str(l["text"]), WIDTH - 60.0))
	return rows


func _feed_height() -> float:
	var h := TAB_H + 4.0
	for l: Dictionary in _shown:
		h += (PILL + 5.0) if int(l["id"]) == 0 else (ROW - 4.0 + (_rows_of(l).size() - 1) * LINE_H + 9.0)
	return h


func _draw_feed() -> void:
	var bold := HudStyle.body_font()
	var f := _text_font()
	var texts: Array = [] # [font, pos, text, size, colour]
	_feed_batch.begin()
	# Kinbook's tab.
	_round(_feed_batch, Rect2(0, 0, 72, TAB_H - 2), 6.0, HudStyle.HARBOUR)
	texts.append([bold, Vector2(9, 15), "kinbook", 12, HudStyle.PAPER])
	var y := TAB_H + 4.0
	for l: Dictionary in _shown:
		if int(l["id"]) == 0:
			# The game's own line: a grey pill and the pin.
			var w := f.get_string_size(str(l["text"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x + 40.0
			_round(_feed_batch, Rect2(0, y, minf(w, WIDTH), PILL - 4.0), 11.0, Color(0.9, 0.88, 0.83, 0.88))
			_feed_batch.draw_circle(Vector2(13, y + 9), 5.0, HudStyle.PLATE)
			_feed_batch.draw_colored_polygon(PackedVector2Array([Vector2(8.5, y + 11), Vector2(17.5, y + 11), Vector2(13, y + 18)]), HudStyle.PLATE)
			_feed_batch.draw_circle(Vector2(13, y + 9), 1.8, HudStyle.PAPER)
			texts.append([f, Vector2(26, y + 16), str(l["text"]), 13, HudStyle.INK_DIM])
			y += PILL + 5.0
			continue
		var who := str(l["who"])
		var col: Color = l["colour"]
		var name_col := col.darkened(0.45) if col.get_luminance() > 0.5 else col
		var rows := _rows_of(l)
		var name_w := bold.get_string_size(who, HORIZONTAL_ALIGNMENT_LEFT, -1, NAME_SIZE).x
		var widest := name_w
		for i in rows.size():
			var rw := f.get_string_size(rows[i], HORIZONTAL_ALIGNMENT_LEFT, -1, TEXT_SIZE).x
			widest = maxf(widest, rw + (name_w + 8.0 if i == 0 and rows[0] != "" else 0.0))
		var h := ROW - 4.0 + (rows.size() - 1) * LINE_H
		_round(_feed_batch, Rect2(0, y, minf(widest + 46.0, WIDTH), h), 13.0, HudStyle.PAPER)
		_feed_batch.draw_circle(Vector2(14, y + 13), 10.0, col)
		texts.append([bold, Vector2(10, y + 17), who.left(1).to_upper(), 11, HudStyle.INK if col.get_luminance() > 0.6 else Color.WHITE])
		texts.append([bold, Vector2(32, y + 18), who, NAME_SIZE, name_col])
		for i in rows.size():
			var x := 32.0 + (name_w + 8.0 if i == 0 else 0.0)
			texts.append([f, Vector2(x, y + 18 + i * LINE_H), rows[i], TEXT_SIZE, HudStyle.INK])
		y += h + 9.0
	_feed_batch.flush()
	for t: Array in texts:
		_feed.draw_string(t[0], t[1], t[2], HORIZONTAL_ALIGNMENT_LEFT, -1, t[3], t[4])


static func _round(b: ShapeBatch, r: Rect2, rad: float, col: Color) -> void:
	rad = minf(rad, minf(r.size.x, r.size.y) * 0.5)
	var pts := PackedVector2Array()
	var corners := [[r.end - Vector2(rad, rad), 0.0], [Vector2(r.position.x + rad, r.end.y - rad), 0.5 * PI],
		[r.position + Vector2(rad, rad), PI], [Vector2(r.end.x - rad, r.position.y + rad), 1.5 * PI]]
	for c: Array in corners:
		for i in 6:
			var a: float = c[1] + 0.5 * PI * i / 5.0
			pts.append((c[0] as Vector2) + Vector2(cos(a), sin(a)) * rad)
	b.draw_colored_polygon(pts, col)


func _process(delta: float) -> void:
	if _quick_page >= 0:
		_quick_time -= delta
		if _quick_time <= 0.0 or not OnlineState.online() or GamePause.is_paused(get_tree()):
			_quick_close()
	# Under the police radio while it's talking, and a long set of key hints.
	var hud := get_parent() as Hud
	if hud != null:
		position.y = maxf(TOP, maxf(hud.radio_bottom + 8.0, hud.left_below()))
	if not visible or _lines.is_empty():
		return
	# Lines fade out together after the newest has been up a while.
	var age := (Time.get_ticks_msec() - int(_lines[-1][1])) / 1000.0
	var a := 1.0 if _typing else clampf((STAY + FADE - age) / FADE, 0.0, 1.0) * 0.92
	_feed.modulate.a = a
	if a <= 0.0 and _feed.visible:
		_refresh()


func _input(event: InputEvent) -> void:
	if not visible or not OnlineState.online() or not is_visible_in_tree():
		return
	if _typing:
		if event.is_action_pressed("pause") or (event is InputEventKey and (event as InputEventKey).keycode == KEY_ESCAPE and event.is_pressed()):
			_close()
			get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("chat") and not event.is_echo() and not GamePause.is_paused(get_tree()):
		_open()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventJoypadButton and event.is_pressed():
		var bi := (event as InputEventJoypadButton).button_index
		if _quick_page >= 0:
			match bi:
				JOY_BUTTON_DPAD_LEFT:
					_quick_show((_quick_page + 1) % OnlineLines.QUICK.size())
				JOY_BUTTON_DPAD_UP:
					_quick_say(0)
				JOY_BUTTON_DPAD_RIGHT:
					_quick_say(1)
				JOY_BUTTON_DPAD_DOWN:
					_quick_say(2)
				JOY_BUTTON_B:
					_quick_close()
				_:
					return
			get_viewport().set_input_as_handled()
		elif bi == JOY_BUTTON_DPAD_LEFT and _quick_allowed():
			_quick_show(0)
			get_viewport().set_input_as_handled()


## Quick chat isn't for where the D-pad works something already.
func _quick_allowed() -> bool:
	var tree := get_tree()
	if GamePause.is_paused(tree) or Phone.dpad_works_tool(tree):
		return false
	var scene := tree.current_scene
	var p: Variant = scene.get("player") if scene != null else null
	if p is Node:
		var car: Variant = (p as Node).get("vehicle")
		if car is Car and (car as Car).winch_line() != null and not bool((p as Node).get("passenger")):
			return false
	var wh: Variant = scene.get("winch_hand") if scene != null else null
	if WinchHand.remote_car != null or (wh is WinchHand and (wh as WinchHand).carrying()):
		return false
	return true


func _quick_show(page: int) -> void:
	_quick_page = page
	_quick_up = true
	_quick_time = QUICK_STAY
	_quick.visible = true
	_quick.queue_redraw()
	_refresh()


# --- quick chat, as a cardboard sign ----------------------------------------------------

const SIGN := Vector2(300, 196)
const KRAFT := Color("#c4a06c")
const FLUTE := Color("#b8965f")


func _draw_sign() -> void:
	if _quick_page < 0:
		return
	var lines: Array = OnlineLines.QUICK[_quick_page]
	var b := _quick_batch
	b.begin()
	var w := SIGN.x
	var h := SIGN.y
	b.draw_colored_polygon(PackedVector2Array([Vector2(4, 7), Vector2(w + 4, 7), Vector2(w + 4, h + 5), Vector2(4, h + 5)]), Color(0, 0, 0, 0.3))
	b.draw_colored_polygon(PackedVector2Array([Vector2(0, 2), Vector2(w * 0.3, 0), Vector2(w * 0.7, 3), Vector2(w, 1),
		Vector2(w - 1, h - 2), Vector2(w * 0.55, h), Vector2(1, h - 1)]), KRAFT)
	# The fluting, showing through.
	var x := 10.0
	while x < w - 4.0:
		b.draw_rect(Rect2(x, 6, 2, h - 12), FLUTE)
		x += 14.0
	var dirs := ["up", "right", "down", "left"]
	for i in 4:
		_dpad(b, Vector2(26, 64 + i * 35), dirs[i])
	b.flush()
	_quick.draw_string(HudStyle.pen_font(), Vector2(16, 32), "%s  ·  %d of %d" % [str(lines[0]), _quick_page + 1, OnlineLines.QUICK.size()], HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color("#3c2d1e"))
	var marker := HudStyle.marker_font()
	for i in 4:
		var text := str(lines[i + 1]) if i < 3 else OnlineLines.QUICK_MORE.capitalize()
		_quick.draw_string(marker, Vector2(50, 72 + i * 35), text, HORIZONTAL_ALIGNMENT_LEFT, SIGN.x - 60, 19, HudStyle.INK if i < 3 else Color("#5a4630"))


## A D-pad drawn in marker, the direction that says the line filled in.
static func _dpad(b: ShapeBatch, c: Vector2, arm: String) -> void:
	var s := 6.0
	var arms := {"up": Vector2(0, -1), "right": Vector2(1, 0), "down": Vector2(0, 1), "left": Vector2(-1, 0)}
	for k: String in arms:
		var r := Rect2(c + (arms[k] as Vector2) * s * 1.4 - Vector2(s, s) * 0.7, Vector2(s, s) * 1.4)
		if k == arm:
			b.draw_rect(r, HudStyle.INK)
		else:
			b.draw_rect(r, HudStyle.INK, false, 2.0)
	b.draw_rect(Rect2(c - Vector2(s, s) * 0.7, Vector2(s, s) * 1.4), HudStyle.INK, false, 2.0)


func _quick_say(i: int) -> void:
	_net.say(str(OnlineLines.QUICK[_quick_page][i + 1]))
	_quick_close()


func _quick_close() -> void:
	if _quick_up:
		_quick_closed_frame = Engine.get_process_frames()
	_quick_page = -1
	_quick_up = false
	if _quick != null:
		_quick.visible = false


## True while quick chat is up: the D-pad is its, not the phone's or the map's.
## (And for the rest of the frame it was put away in: the press that said
## a line mustn't then open the phone.)
static func quick_is_open() -> bool:
	return _quick_up or _quick_closed_frame == Engine.get_process_frames()


func _open() -> void:
	_typing = true
	_box.visible = true
	_box.text = ""
	_box.grab_focus()
	GamePause.set_paused(get_tree(), true) # (online: holds this player only)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_refresh()


func _close() -> void:
	if not _typing:
		return
	_typing = false
	_box.release_focus()
	_box.visible = false
	GamePause.set_paused(get_tree(), false)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_refresh()


func _send(text: String) -> void:
	_net.say(text)
	_close()


## True while the box is open (the game's own keys wait).
func typing() -> bool:
	return _typing


static func find(tree: SceneTree) -> OnlineChat:
	var scene := tree.current_scene
	var hud := scene.get_node_or_null("HUD") if scene != null else null
	return hud.get_node_or_null("OnlineChat") as OnlineChat if hud != null else null
