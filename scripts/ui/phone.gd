class_name Phone
extends CanvasLayer
## Your phone: P or the controller's D-pad up (or Phone in the pause menu,
## or the vehicle wheel; in a working vehicle the D-pad works the tool)
## brings it up in the bottom right of the screen, and P, Esc or the
## controller's B puts it away (B in an app goes back to the home screen
## first; with it out, the D-pad moves between its buttons). The home screen is a grid of
## apps: the Map (opens the town map), and whatever the money side adds
## with add_app (Jobs, SpudDash, Garage...). An app is a builder: `build`
## is called with an empty VBoxContainer each time the app is shown, and
## again on refresh(), to fill it. Use make_button for buttons in it, so
## they work with the mouse and, on a controller, with the D-pad and A.
##
## Each app looks like itself, not like the phone: `look` is its header's
## colour and words ("head", "font", "line", "spud"), its page ("page", a
## colour; "cork") and the words in the header's right corner ("corner", a
## Callable). Without one it's the plain ink page; "untitled" leaves the
## name off (Kinbook has its own across the top). "ground" (a Callable
## given the screen, where the page starts and its corners' radius) draws
## something on the page (Records' boards); "bright" puts ink words over a
## pale head, "dark" paper ones under a dark page; "ink", "centre", "caps"
## and "rule" are the name's colour, place, capitals and the line under it. What they're drawn with
## is PhoneKit.
##
## The game is paused while it's out, like the map.

## The key names (InputSetup's, by its script: the autoload's name isn't
## known yet when the tools compile this).
const _Keys := preload("res://scripts/autoload/input_setup.gd")

const LAYER := 71 ## over the map (70), under the pause menu (80)
const SIZE := Vector2(380, 720) ## px at 1600 x 900
const MARGIN := 28.0
## The phone stays a phone; its screen is in the palette (HudStyle): ink,
## paper letters, the apps' icons in the clapboard colours, its buttons
## small road signs.
const BODY := Color("#101113")
const SCREEN := HudStyle.INK
const WALLPAPER := "res://branding/phone/wallpaper.jpg"

var is_open := false
var pad := false ## last input from a controller

var _apps := {} ## id -> {title, colour, build: Callable(VBoxContainer)}
var _order: Array[String] = []
var _app := "" ## the app shown, "" for the home screen
var _was_paused := false
var _was_captured := false

var _fresh := 0 ## counts refreshes (_to_top)
var _k := 1.0 ## the phone's size against 900 high (u)
var _root: Control
var _body: PanelContainer
var _screen: Control
var _head: PanelContainer
var _logo: Control
var _line: Label
var _corner: Label
var _page: MarginContainer
var _wallpaper: Texture2D
var _clock: Label
var _money: Label
var _title: Label
var _back: Button
var _home: GridContainer
var _scroll: ScrollContainer
var _box: VBoxContainer
var _hint: Label


static func find(tree: SceneTree) -> Phone:
	return tree.get_first_node_in_group("phone") as Phone if tree != null else null


func _ready() -> void:
	add_to_group("phone")
	layer = LAYER
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()
	add_app("map", "Map", HudStyle.HARBOUR, Callable())
	visible = false


# --- apps --------------------------------------------------------------------------------------

## An app on the home screen. `colour` is its icon's; `build` fills the app
## and `look` how it looks (see the top). An app with an id already there
## is replaced.
func add_app(id: String, title: String, colour: Color, build: Callable, look := {}) -> void:
	_apps[id] = {"title": title, "colour": colour, "build": build, "look": look}
	if not id in _order:
		_order.append(id)
	_fill_home()


func remove_app(id: String) -> void:
	_apps.erase(id)
	_order.erase(id)
	if _app == id:
		show_app("")
	_fill_home()


## The app shown now ("" for the home screen).
func current_app() -> String:
	return _app


## Shows an app ("" for the home screen). The Map app opens the town map.
func show_app(id: String) -> void:
	if id == "map":
		var map := WorldMap.find(get_tree())
		if map != null:
			close()
			map.open()
		return
	if id != "" and (not _apps.has(id) or not OnlineFeatures.app_on(id)):
		id = ""
	_app = id
	_home.visible = id == ""
	_scroll.visible = id != ""
	_dress()
	refresh()


## Builds the shown app again (after something in it changed).
func refresh() -> void:
	_update_status()
	_update_hint()
	if _app == "":
		if pad and is_open:
			_focus_first(_home)
		return
	var corner: Variant = _look().get("corner")
	_corner.text = str((corner as Callable).call()) if corner is Callable and (corner as Callable).is_valid() else ""
	for c in _box.get_children():
		_box.remove_child(c)
		c.queue_free()
	var build: Variant = _apps.get(_app, {}).get("build")
	if build is Callable and (build as Callable).is_valid():
		(build as Callable).call(_box)
	_scroll.scroll_vertical = 0
	_to_top()


## The app's first button picked (on a controller) and the page at its top,
## once the words have wrapped: before that the list would follow the button
## to where it isn't.
func _to_top() -> void:
	_fresh += 1
	var mine := _fresh
	for i in 2:
		await get_tree().process_frame
		if mine != _fresh or not is_open or _app == "":
			return
	_scroll.scroll_vertical = 0
	if pad:
		_focus_first(_box)
		await get_tree().process_frame
		if mine == _fresh:
			_scroll.scroll_vertical = 0


func _focus_first(in_node: Node) -> void:
	for c in in_node.find_children("*", "Button", true, false):
		if (c as Button).visible:
			# Never open on a button that costs you something: a second press
			# of A would do it. On the way home instead.
			((_back if c.has_meta(&"careful") else c) as Button).grab_focus.call_deferred()
			return


## A button for an app, in the phone's style.
func make_button(text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_ALL
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	# A small road sign (HudStyle.sign_button), Bebas on it.
	HudStyle.sign_button(b, 18)
	b.add_theme_font_override("font", HudStyle.heading_font())
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var sb := b.get_theme_stylebox(state) as StyleBoxFlat
		sb.content_margin_left = 12
		sb.content_margin_right = 12
		sb.content_margin_top = 3
		sb.content_margin_bottom = 2
		sb.border_width_left = 1
		sb.border_width_top = 1
		sb.border_width_right = 1
		sb.border_width_bottom = 1
		sb.shadow_size = 0
	b.pressed.connect(action)
	return b


# --- opening and closing -----------------------------------------------------------------------

## Something else has the screen (the pause menu, the note box, the
## character creator, the loading screen, the map): the phone stays away.
func _blocked() -> bool:
	var tree := get_tree()
	if OnlineChat.quick_is_open():
		return true # (online quick chat has the D-pad)
	var menu := tree.root.get_node_or_null("TitleMenu")
	if menu != null and (bool(menu.get("_open")) or (menu.get("_loading") is Control and (menu.get("_loading") as Control).visible)):
		return true
	var notes := tree.root.get_node_or_null("FieldNotes")
	if notes != null and notes.get("_panel") is Control and (notes.get("_panel") as Control).visible:
		return true
	for card in tree.get_nodes_in_group("counter_menu"):
		if (card as CanvasLayer).visible:
			return true
	var map := WorldMap.find(tree)
	if map != null and map.is_open:
		return true
	return GamePause.is_paused(tree) and not is_open


## Brings the phone out, on the home screen or straight into an app.
func open(app := "") -> void:
	if is_open or _blocked():
		return
	is_open = true
	visible = true
	_was_paused = GamePause.is_paused(get_tree())
	GamePause.set_paused(get_tree(), true)
	_was_captured = Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_layout()
	_fill_home() # online or not may have changed since (OnlineFeatures)
	show_app(app)


func close() -> void:
	if not is_open:
		return
	is_open = false
	visible = false
	GamePause.set_paused(get_tree(), _was_paused)
	if _was_captured:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func toggle() -> void:
	if is_open:
		close()
	else:
		open()


func _input(event: InputEvent) -> void:
	if event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf((event as InputEventJoypadMotion).axis_value) > 0.5):
		if not pad:
			pad = true
			_update_hint()
	elif event is InputEventKey or event is InputEventMouseButton:
		if pad:
			pad = false
			_update_hint()
	if not is_open:
		if event.is_action_pressed("phone") and not _blocked() and not (event is InputEventJoypadButton and dpad_works_tool(get_tree())):
			open()
			get_viewport().set_input_as_handled()
		return
	var back := event is InputEventJoypadButton and event.is_pressed() and (event as InputEventJoypadButton).button_index == JOY_BUTTON_B
	if back and _app != "":
		show_app("")
		get_viewport().set_input_as_handled()
	elif back or (event.is_action_pressed("phone") and not event is InputEventJoypadButton) or event.is_action_pressed("pause"):
		close()
		get_viewport().set_input_as_handled()


func _process(_delta: float) -> void:
	if is_open:
		_update_status()


## In the driver's seat of a working vehicle (a forklift, a tow truck, the
## crane), the D-pad works its tool: the phone and the map are on the
## vehicle wheel instead.
static func dpad_works_tool(tree: SceneTree) -> bool:
	var scene := tree.current_scene if tree != null else null
	var who: Variant = scene.get("player") if scene != null else null
	if not who is Node or not is_instance_valid(who):
		return false
	var car: Variant = (who as Node).get("vehicle")
	return car is Car and (car as Car).tool != null and not bool((who as Node).get("passenger"))


# --- the look ----------------------------------------------------------------------------------

func _build_ui() -> void:
	_root = Control.new()
	_root.name = "Root"
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.35)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	shade.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and (e as InputEventMouseButton).pressed:
			close())
	_root.add_child(shade)

	# The body (the bezel) and the screen inside it.
	_body = PanelContainer.new()
	_body.name = "Body"
	var bezel := _round(BODY, 38)
	bezel.set_content_margin_all(12)
	bezel.border_color = Color("#3a3d40")
	bezel.set_border_width_all(2)
	bezel.shadow_color = Color(0, 0, 0, 0.5)
	bezel.shadow_size = 18
	_body.add_theme_stylebox_override("panel", bezel)
	_root.add_child(_body)
	_screen = Control.new()
	_screen.draw.connect(_draw_screen)
	_body.add_child(_screen)
	var col := VBoxContainer.new()
	col.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	col.add_theme_constant_override("separation", 0)
	_screen.add_child(col)

	# The top, in the app's colour: the time, the notch and your money, then
	# back, and the app's name.
	_head = PanelContainer.new()
	col.add_child(_head)
	var top := VBoxContainer.new()
	_head.add_child(top)
	var status := HBoxContainer.new()
	top.add_child(status)
	_clock = HudStyle.label(17, true, HudStyle.PAPER, false)
	_clock.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	status.add_child(_clock)
	var notch := Panel.new()
	notch.name = "Notch"
	notch.add_theme_stylebox_override("panel", _round(BODY, 8))
	status.add_child(notch)
	_money = HudStyle.label(17, true, HudStyle.PAPER, false)
	_money.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_money.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	status.add_child(_money)
	_back = Button.new()
	_back.text = "‹ Home"
	_back.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_back.add_theme_font_override("font", HudStyle.body_font())
	for s in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		_back.add_theme_color_override(s, HudStyle.PAPER)
	_back.pressed.connect(func() -> void: show_app(""))
	top.add_child(_back)
	var row := HBoxContainer.new()
	row.name = "Name"
	row.add_theme_constant_override("separation", 10)
	top.add_child(row)
	_logo = Control.new()
	_logo.draw.connect(func() -> void:
		var b := PhoneKit.batch(_logo)
		b.begin()
		PhoneKit.spud(b, Vector2.ZERO, _logo.size.x / 92.0)
		b.flush())
	_logo.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_logo)
	var names := VBoxContainer.new()
	names.add_theme_constant_override("separation", -2)
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(names)
	_title = HudStyle.label(35, true, HudStyle.PAPER, false)
	names.add_child(_title)
	_line = HudStyle.label(13, false, Color(HudStyle.PAPER, 0.85), false)
	names.add_child(_line)
	_corner = HudStyle.label(21, true, HudStyle.PAPER, false)
	_corner.size_flags_vertical = Control.SIZE_SHRINK_END
	row.add_child(_corner)

	_page = MarginContainer.new()
	_page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(_page)

	# The home screen.
	_home = GridContainer.new()
	_home.columns = 3
	_page.add_child(_home)

	# An app. The list follows the D-pad.
	_scroll = ScrollContainer.new()
	_scroll.follow_focus = true
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.visible = false
	_page.add_child(_scroll)
	var inner := MarginContainer.new() # (room for a picked button's edge, and a crooked slip)
	inner.name = "Inner"
	inner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(inner)
	_box = VBoxContainer.new()
	_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inner.add_child(_box)

	var foot := MarginContainer.new()
	foot.name = "Foot"
	foot.add_theme_constant_override("margin_top", 5)
	foot.add_theme_constant_override("margin_bottom", 9)
	col.add_child(foot)
	_hint = HudStyle.label(13, false, HudStyle.DIM, false)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	foot.add_child(_hint)
	get_viewport().size_changed.connect(_layout)
	_layout()


## px at 900 high, in this screen's px: every size in an app goes through
## it, so the phone's the same phone at any resolution.
func u(px: float) -> int:
	return maxi(1, roundi(px * _k))


func scale_k() -> float:
	return _k


func _look() -> Dictionary:
	return _apps.get(_app, {}).get("look", {})


## The phone dressed as the app that's up (or the home screen).
func _dress() -> void:
	var look := _look()
	var home := _app == ""
	var own_head := look.has("head")
	var hs := StyleBoxFlat.new()
	hs.bg_color = look.get("head", Color(0, 0, 0, 0))
	hs.corner_radius_top_left = u(28)
	hs.corner_radius_top_right = u(28)
	hs.content_margin_left = u(20)
	hs.content_margin_right = u(20)
	hs.content_margin_top = u(9)
	hs.content_margin_bottom = u(0 if home else 9)
	if look.has("rule"):
		hs.border_color = look["rule"]
		hs.border_width_bottom = u(4)
	_head.add_theme_stylebox_override("panel", hs)
	var over := HudStyle.INK if look.has("bright") else HudStyle.PAPER
	for l: Label in [_clock, _money]:
		l.add_theme_color_override("font_color", over)
	for s in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		_back.add_theme_color_override(s, over)
	_title.add_theme_color_override("font_color", look.get("ink", HudStyle.PAPER))
	_line.add_theme_color_override("font_color", Color(look.get("ink", HudStyle.PAPER), 0.85))
	for l: Label in [_title, _line]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if look.has("centre") else HORIZONTAL_ALIGNMENT_LEFT
	for l: Array in [[_clock, 17], [_money, 17], [_line, 13], [_corner, 21], [_hint, 12.5]]:
		(l[0] as Label).add_theme_font_size_override("font_size", u(l[1]))
	(_head.find_child("Notch", true, false) as Control).custom_minimum_size = Vector2(u(70), u(17))
	_back.visible = not home
	_back.add_theme_font_size_override("font_size", u(13.5))
	for state in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
		var sb := PhoneKit.box(Color(1, 1, 1, 0.14 if state == "hover" or state == "pressed" else 0.0), u(4), Vector2(u(5), u(2)))
		sb.expand_margin_left = 0
		if state == "focus":
			sb.border_color = HudStyle.FOCUS
			sb.set_border_width_all(3)
		_back.add_theme_stylebox_override(state, sb)
	_title.get_parent().get_parent().set("visible", not home and not look.has("untitled"))
	_title.text = "" if home else str(_apps[_app]["title"])
	var own := look.has("font")
	_title.uppercase = (own_head and not own) or look.has("caps")
	_title.add_theme_font_override("font", look["font"] if own else HudStyle.heading_font())
	_title.add_theme_font_size_override("font_size", u(31 if own else 35))
	_line.text = str(look.get("line", ""))
	_line.visible = _line.text != ""
	_logo.visible = bool(look.get("spud", false))
	_logo.custom_minimum_size = Vector2(u(50), u(39))
	_hint.add_theme_color_override("font_color", HudStyle.PAPER if home or not own_head or look.has("cork") or look.has("dark") else HudStyle.INK_DIM)
	var side := u(16 if home or not own_head else 7)
	_page.add_theme_constant_override("margin_left", side)
	_page.add_theme_constant_override("margin_right", side)
	_page.add_theme_constant_override("margin_top", u(20) if home else 0)
	var inner := _box.get_parent() as MarginContainer
	for m in ["margin_left", "margin_right"]:
		inner.add_theme_constant_override(m, 0 if not own_head else u(5))
	inner.add_theme_constant_override("margin_top", u(4 if not own_head else 12))
	inner.add_theme_constant_override("margin_bottom", u(6))
	_box.add_theme_constant_override("separation", u(float(look.get("gap", 10.0))) if own_head else 8)
	_home.add_theme_constant_override("h_separation", u(10))
	_home.add_theme_constant_override("v_separation", u(18))
	_screen.queue_redraw()


## The screen behind everything, with the phone's round corners: the
## wallpaper (Joe's town, Peake's Quay), or the app's page.
func _draw_screen() -> void:
	var s := _screen.size
	var rad := float(u(28))
	var pts := PackedVector2Array()
	var corners := [Vector2(s.x - rad, rad), s - Vector2(rad, rad), Vector2(rad, s.y - rad), Vector2(rad, rad)]
	for c in 4:
		for n in 9:
			pts.append(corners[c] + Vector2.from_angle(-PI * 0.5 + c * PI * 0.5 + n * PI / 16.0) * rad)
	var look := _look()
	if _app != "":
		_screen.draw_colored_polygon(pts, look.get("page", PhoneKit.CORK if look.has("cork") else SCREEN))
		if look.has("cork"):
			var top := _head.size.y
			PhoneKit.cork(_screen, Rect2(4, top, s.x - 10, s.y - top - rad))
		if look.has("ground"):
			(look["ground"] as Callable).call(_screen, _head.size.y, rad)
		return
	if _wallpaper == null:
		_wallpaper = load(WALLPAPER) as Texture2D
	if _wallpaper == null:
		_screen.draw_colored_polygon(pts, SCREEN)
		return
	# Cut to fill, its middle kept, a little darker so the names read.
	var t := _wallpaper.get_size()
	var cut := s / maxf(s.x / t.x, s.y / t.y)
	var uvs := PackedVector2Array()
	for p in pts:
		uvs.append(((t - cut) * 0.5 + p / s * cut) / t)
	_screen.draw_colored_polygon(pts, Color(0.8, 0.8, 0.8), uvs, _wallpaper)


## The home screen: each app's icon a picture of the thing (PhoneKit), its
## name under it.
func _fill_home() -> void:
	if _home == null:
		return
	for c in _home.get_children():
		_home.remove_child(c)
		c.queue_free()
	for id: String in _order:
		if not OnlineFeatures.app_on(id):
			continue # not in the online game yet (OnlineFeatures)
		var app: Dictionary = _apps[id]
		var cell := VBoxContainer.new()
		cell.add_theme_constant_override("separation", u(5))
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_home.add_child(cell)
		var icon := Button.new()
		icon.custom_minimum_size = Vector2(u(78), u(78))
		icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		icon.focus_mode = Control.FOCUS_ALL
		for state in ["normal", "hover", "pressed", "hover_pressed"]:
			icon.add_theme_stylebox_override(state, StyleBoxEmpty.new())
		var focus := StyleBoxFlat.new()
		focus.draw_center = false
		focus.set_corner_radius_all(u(22))
		focus.border_color = HudStyle.FOCUS
		focus.set_border_width_all(maxi(3, u(4)))
		focus.set_expand_margin_all(u(6))
		focus.anti_aliasing = true
		icon.add_theme_stylebox_override("focus", focus)
		icon.draw.connect(func() -> void:
			PhoneKit.draw_icon(icon, id, str(app["title"]), app["colour"], icon.size.x, 0.08 if icon.is_hovered() else 0.0))
		icon.pressed.connect(func() -> void: show_app(id))
		cell.add_child(icon)
		var caption := HudStyle.label(u(14), false, HudStyle.PAPER, false)
		caption.text = str(app["title"])
		caption.add_theme_font_override("font", HudStyle.body_font())
		caption.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.75))
		caption.add_theme_constant_override("shadow_offset_x", 0)
		caption.add_theme_constant_override("shadow_offset_y", 1)
		caption.add_theme_constant_override("shadow_outline_size", 3)
		caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cell.add_child(caption)


func _layout() -> void:
	if _root == null or not is_inside_tree():
		return
	var vp := get_viewport().get_visible_rect().size
	var k := minf(vp.y / 900.0, vp.x / 1600.0 * 1.6)
	var s := SIZE * clampf(k, 0.6, 2.0)
	s.y = minf(s.y, vp.y - MARGIN * 2.0)
	_body.size = s
	_body.position = vp - s - Vector2(MARGIN, MARGIN) * clampf(k, 0.6, 2.0)
	var was := _k
	_k = clampf(k, 0.6, 2.0)
	_dress()
	if _k != was:
		_fill_home()
		if is_open and _app != "":
			refresh()


func _update_status() -> void:
	var t := Time.get_time_dict_from_system()
	_clock.text = "%d:%02d" % [int(t["hour"]), int(t["minute"])]
	var gs := get_tree().root.get_node_or_null("GameState") if is_inside_tree() else null
	_money.text = CarModels.dollars(int(gs.get("money"))) if gs != null else ""


func _update_hint() -> void:
	if _hint == null:
		return
	if pad:
		_hint.text = "D-pad and A to pick  ·  B back" if _app != "" else "D-pad and A to pick  ·  B put away"
	else:
		_hint.text = "%s or Esc to put away" % _Keys.key_text("phone")


static func _round(colour: Color, radius: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = colour
	sb.set_corner_radius_all(radius)
	sb.anti_aliasing = true
	return sb
