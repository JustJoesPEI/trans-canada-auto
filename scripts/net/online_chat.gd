class_name OnlineChat
extends Control
## Chat, on the left under the street sign and its hints (docs/online.md): the last few lines said in
## town, fading after a while; Enter to say something (the box takes the
## keys, and the player's held where they are while typing), Enter again to
## send, Esc to think better of it. The game's own lines (someone arriving,
## leaving) are in it too, in the paper colour; a player's name in plate
## green. Hidden with the HUD, and by Settings, Online ("Show chat").
##
## On a controller there's no typing, so there's quick chat: D-pad left
## shows three lines on the other three D-pad directions; a direction says
## it, left again turns the page, B (or a few seconds) puts it away. The
## car keeps going: it's a glance, not a menu. Not where the D-pad works
## something (a working vehicle's tool, a winch's remote in reach).

## Lines kept, lines shown at once, and how long a line stays up (s) when
## the box isn't open.
const KEEP := 40
const SHOWN := 8
const STAY := 12.0
const FADE := 1.5
const WIDTH := 480.0

var _lines: Array = [] ## [[bbcode text, msec said]]
var _log: RichTextLabel
var _box: LineEdit
var _back: PanelContainer
var _typing := false
var _net: Node
## Quick chat: the card, and which page is up (-1: put away).
var _quick: PanelContainer
var _quick_rows: VBoxContainer
var _quick_page := -1
var _quick_time := 0.0
## How long quick chat stays up untouched (s).
const QUICK_STAY := 5.0

static var _quick_up := false
static var _quick_closed_frame := -1


func _ready() -> void:
	name = "OnlineChat"
	add_to_group("online_settings")
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	position = Vector2(24, 170) # (under the street sign, its heading and the key hints)
	size = Vector2(WIDTH, 300)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	col.size = size
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(col)
	_back = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(HudStyle.INK, 0.55)
	sb.set_corner_radius_all(HudStyle.RADIUS)
	sb.set_content_margin_all(10)
	_back.add_theme_stylebox_override("panel", sb)
	_back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_back.self_modulate = Color(1, 1, 1, 0)
	col.add_child(_back)
	_log = RichTextLabel.new()
	_log.bbcode_enabled = true
	_log.fit_content = true
	_log.scroll_active = false
	_log.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_log.custom_minimum_size = Vector2(WIDTH - 20, 0)
	_log.add_theme_font_override("normal_font", HudStyle.body_font())
	_log.add_theme_font_override("bold_font", HudStyle.heading_font())
	_log.add_theme_font_size_override("normal_font_size", 17)
	_log.add_theme_font_size_override("bold_font_size", 19)
	_log.add_theme_color_override("default_color", HudStyle.PAPER)
	_log.add_theme_color_override("font_outline_color", HudStyle.OUTLINE)
	_log.add_theme_constant_override("outline_size", 5)
	_back.add_child(_log)
	_box = LineEdit.new()
	_box.max_length = OnlineServer.CHAT_MAX
	_box.placeholder_text = OnlineLines.CHAT_HINT
	_box.add_theme_font_override("font", HudStyle.body_font())
	_box.add_theme_font_size_override("font_size", 17)
	_box.add_theme_color_override("font_color", HudStyle.PAPER)
	_box.add_theme_color_override("font_placeholder_color", Color(HudStyle.PAPER, 0.5))
	var field := StyleBoxFlat.new()
	field.bg_color = Color(HudStyle.INK, 0.75)
	field.border_color = HudStyle.PAPER
	field.set_border_width_all(1)
	field.set_corner_radius_all(HudStyle.RADIUS)
	field.content_margin_left = 10
	field.content_margin_top = 5
	field.content_margin_bottom = 5
	_box.add_theme_stylebox_override("normal", field)
	_box.add_theme_stylebox_override("focus", field)
	_box.visible = false
	_box.text_submitted.connect(_send)
	col.add_child(_box)
	_quick = PanelContainer.new()
	var qsb := StyleBoxFlat.new()
	qsb.bg_color = Color(HudStyle.INK, 0.78)
	qsb.set_corner_radius_all(HudStyle.RADIUS)
	qsb.set_content_margin_all(12)
	_quick.add_theme_stylebox_override("panel", qsb)
	_quick.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_quick.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_quick.visible = false
	_quick_rows = VBoxContainer.new()
	_quick_rows.add_theme_constant_override("separation", 4)
	_quick.add_child(_quick_rows)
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
	var line := ""
	if id == 0:
		line = "[i]%s[/i]" % _escape(shown)
	else:
		line = "[b][color=#%s]%s[/color][/b]  %s" % [HudStyle.PLATE.lightened(0.35).to_html(false), _escape(who), _escape(shown)]
	_lines.append([line, Time.get_ticks_msec()])
	while _lines.size() > KEEP:
		_lines.pop_front()
	_refresh()


static func _escape(t: String) -> String:
	return t.replace("[", "[lb]")


func _refresh() -> void:
	var now := Time.get_ticks_msec()
	var out: Array[String] = []
	for l: Array in _lines.slice(maxi(0, _lines.size() - SHOWN)):
		if _typing or now - int(l[1]) < (STAY + FADE) * 1000.0:
			out.append(str(l[0]))
	_log.text = "\n".join(out)
	_back.visible = not out.is_empty()


func _process(delta: float) -> void:
	if _quick_page >= 0:
		_quick_time -= delta
		if _quick_time <= 0.0 or not OnlineState.online() or GamePause.is_paused(get_tree()):
			_quick_close()
	if not visible or _lines.is_empty():
		return
	# Lines fade out together after the newest has been up a while.
	var age := (Time.get_ticks_msec() - int(_lines[-1][1])) / 1000.0
	var a := 1.0 if _typing else clampf((STAY + FADE - age) / FADE, 0.0, 1.0)
	_log.modulate.a = a
	_back.self_modulate.a = a * (1.0 if _typing else 0.6)
	if a <= 0.0 and _back.visible:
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
	for c in _quick_rows.get_children():
		c.queue_free()
	var lines: Array = OnlineLines.QUICK[page]
	_quick_rows.add_child(_quick_line("", "%s  ·  %d of %d" % [str(lines[0]).to_upper(), page + 1, OnlineLines.QUICK.size()], HudStyle.GOLD, true))
	var arrows := ["▲", "▶", "▼"]
	for i in 3:
		_quick_rows.add_child(_quick_line(arrows[i], str(lines[i + 1]), HudStyle.PAPER, false))
	_quick_rows.add_child(_quick_line("◀", OnlineLines.QUICK_MORE, Color(HudStyle.PAPER, 0.6), false))
	_quick.visible = true
	_refresh()


func _quick_line(arrow: String, text: String, colour: Color, heading: bool) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	if arrow != "":
		var a := HudStyle.label(15, true, HudStyle.GOLD, false)
		a.text = arrow
		a.custom_minimum_size = Vector2(18, 0)
		row.add_child(a)
	var l := HudStyle.label(19 if heading else 17, heading, colour, false)
	l.text = text
	row.add_child(l)
	return row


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
