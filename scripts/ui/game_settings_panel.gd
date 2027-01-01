class_name GameSettingsPanel
extends VBoxContainer
## The Settings page of the menu (TitleMenu): the graphics setting (Low,
## Medium or High, picked from three, with what each is for), the
## brightness (Graphics.set_brightness), the time of day (DayLight.set_pin:
## the town's clock, or one light kept), the volume,
## the frame rate counter, what gives when the computer falls behind
## (Graphics.prefer_sharp: a softer picture or a lower frame rate), the
## driver's seat (SeatSettings: how much the head moves, where the seat
## is, how wide the view is, the wheel and hands shown), and, once developer mode is on (DevMode), the
## switch to turn it off. Every change is saved straight away. Works with a
## controller: up and down between rows, left and right on the slider and
## the graphics row. Same look as AimSettingsPanel beside it: on the menu's paper card
## (HudStyle).

## A change the menu can't see go by (the graphics level, once it's
## agreed): TitleMenu stamps the form.
signal saved

const ROW_WIDTH := 560.0
## What each setting is for, under the three buttons (Graphics.Level order).
const LEVEL_NOTES := [
	"For laptops and older computers. Plainer buildings, a shorter view. Still the Island.",
	"For a modest graphics card. Most of the look, a little less far.",
	"Everything, as far as it goes. Your fan will let you know.",
]

## Under the "when it falls behind" switch: smooth (the default), sharp.
const SHARP_NOTES := [
	"Draws the town a little softer to hold the frame rate. Best for chases.",
	"Keeps the town crisp and drops to 30 frames a second when it has to. Best for sightseeing, which is most of the Island.",
]

## "Time of day" (DayLight.PINS order): the button's words, and the note under it.
const LIGHT_NAMES := {
	"clock": "the town's clock",
	"morning": "always morning",
	"noon": "always noon",
	"afternoon": "always late afternoon",
	"evening": "always suppertime",
}
const LIGHT_NOTE := "The town's clock goes from a bright morning to the gold light at suppertime and back, forty minutes each way, the same for everyone in town. It never gets dark. We checked with the tourism board."

var _levels: Array[Button] = []
var _level_note: Label
var _restart_note: Label
var _volume: HSlider
var _volume_value: Label
var _bright: HSlider
var _bright_value: Label
var _fps: Button
var _light: Button
var _sharp: Button
var _sharp_note: Label
var _head: HSlider
var _head_value: Label
var _seat_up: HSlider
var _seat_up_value: Label
var _seat_fwd: HSlider
var _seat_fwd_value: Label
var _seat_fov: HSlider
var _seat_fov_value: Label
var _wheel: Button
var _mirrors: Button
var _dev_title: Label
var _dev: Button
## The graphics level when the game started: Low's plainer buildings are
## chosen then (Graphics), so a switch to or from Low says so.
var _started_low := false


var _name: LineEdit
var _server_row: HBoxContainer
var _server_note: Label
var _tags: Button
var _chat: Button
var _swearing: Button


func _ready() -> void:
	add_theme_constant_override("separation", 8)
	var g := _graphics()
	_started_low = g != null and int(g.get("level")) == 0
	add_child(_heading("Graphics"))
	var row := HBoxContainer.new()
	row.custom_minimum_size = Vector2(ROW_WIDTH, 44)
	row.add_theme_constant_override("separation", 10)
	add_child(row)
	for l in 3:
		var b := _button(_set_level.bind(l), (ROW_WIDTH - 20.0) / 3.0)
		b.alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.text = ["Low", "Medium", "High"][l]
		b.toggle_mode = true
		b.set_meta("no_stamp", true) # Low asks first; _apply_level says
		# The one chosen is filled green; the one the mouse or controller is
		# on gets a gold edge, so the two never look alike (HudStyle).
		row.add_child(b)
		_levels.append(b)
	_level_note = _label("", 18)
	_level_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_level_note.custom_minimum_size = Vector2(ROW_WIDTH, 0)
	add_child(_level_note)
	_restart_note = _label("The plainer buildings, the pictures and the car physics come and go the next time you start the game.", 18)
	_restart_note.add_theme_color_override("font_color", HudStyle.CLAY)
	_restart_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_restart_note.custom_minimum_size = Vector2(ROW_WIDTH, 0)
	add_child(_restart_note)
	var brow := _slider_row("Brightness", Graphics.BRIGHTNESS_MIN, Graphics.BRIGHTNESS_MAX, _set_brightness)
	_bright = brow[0]
	_bright_value = brow[1]
	var bnote := _label("Middle is the Island as it's lit. Down for a bright screen or a long drive.", 18)
	bnote.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bnote.custom_minimum_size = Vector2(ROW_WIDTH, 0)
	add_child(bnote)
	_light = _button(_next_light)
	add_child(_light)
	add_child(_note(LIGHT_NOTE))
	_sharp = _button(_toggle_sharp)
	add_child(_sharp)
	_sharp_note = _label("", 18)
	_sharp_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_sharp_note.custom_minimum_size = Vector2(ROW_WIDTH, 0)
	add_child(_sharp_note)
	_fps = _button(_toggle_fps)
	add_child(_fps)
	add_child(_heading("Sound"))
	var vrow := _slider_row("Volume", 0.0, 1.0, _set_volume)
	_volume = vrow[0]
	_volume_value = vrow[1]
	add_child(_heading("Online"))
	_name = _field_row("Your name", OnlineLines.NAME_HINT, func(t: String) -> void:
		var net := OnlineState.net()
		net.set_name_and_address(t, net.address)
		refresh())
	add_child(_note(OnlineLines.NAME_NOTE))
	_server_row = _field_row("Server", OnlineState.DEFAULT_HOST, func(t: String) -> void:
		var net := OnlineState.net()
		net.set_name_and_address(net.my_name, t)
		refresh())
	_server_note = _note(OnlineLines.SERVER_NOTE)
	add_child(_server_note)
	_tags = _button(func() -> void: _flip_online("name_tags"))
	add_child(_tags)
	_chat = _button(func() -> void: _flip_online("chat"))
	add_child(_chat)
	_swearing = _button(func() -> void: _flip_online("hide_swearing"))
	add_child(_swearing)
	add_child(_heading("Driver's seat"))
	var hrow := _slider_row("Head movement", 0.0, SeatSettings.HEAD_MAX, _set_head)
	_head = hrow[0]
	_head_value = hrow[1]
	add_child(_note("Your head going with the car: leaning in corners, nodding under the brakes, the bumps through the seat. Down to nothing if it makes you queasy. The potholes stay."))
	var urow := _slider_row("Seat height", SeatSettings.HEIGHT_MIN, SeatSettings.HEIGHT_MAX, _set_seat_up, 0.01)
	_seat_up = urow[0]
	_seat_up_value = urow[1]
	var frow := _slider_row("Seat forward", SeatSettings.FORWARD_MIN, SeatSettings.FORWARD_MAX, _set_seat_fwd, 0.01)
	_seat_fwd = frow[0]
	_seat_fwd_value = frow[1]
	add_child(_note("Nudged from where each car puts you, the same in every car."))
	var vrow2 := _slider_row("Field of view", SeatSettings.FOV_MIN, SeatSettings.FOV_MAX, _set_seat_fov, 1.0)
	_seat_fov = vrow2[0]
	_seat_fov_value = vrow2[1]
	add_child(_note("Wider shows more of the dash and makes the road look longer."))
	_wheel = _button(_toggle_wheel)
	add_child(_wheel)
	_mirrors = _button(_toggle_mirrors)
	add_child(_mirrors)
	add_child(_note("Working mirrors draw the street a second time, behind you. Still is quicker, and the police are still there."))
	var seat_reset := _button(func() -> void:
		SeatSettings.reset()
		refresh())
	seat_reset.text = "Put the seat back how it came"
	add_child(seat_reset)
	_dev_title = _heading("Developer")
	add_child(_dev_title)
	_dev = _button(func() -> void:
		ConfirmBox.ask(ConfirmBox.host(self), "Turn developer mode off?",
			"The developer keys stop working. Seven clicks on the version number turn it back on.",
			"Turn off", "Leave on", func() -> void:
				DevMode.set_on(false)
				refresh()))
	_dev.set_meta("no_stamp", true)
	add_child(_dev)
	refresh()


## Show the current values.
func refresh() -> void:
	var g := _graphics()
	var level := int(g.get("level")) if g != null else 2
	for l in _levels.size():
		_levels[l].set_pressed_no_signal(l == level)
	_level_note.text = LEVEL_NOTES[level]
	_restart_note.visible = (level == 0) != _started_low
	var sharp := g != null and bool(g.get("prefer_sharp"))
	_sharp.text = "When it falls behind: %s" % ("keep it sharp" if sharp else "keep it moving")
	_sharp_note.text = SHARP_NOTES[1 if sharp else 0]
	_light.text = "Time of day: %s" % LIGHT_NAMES[DayLight.current_pin()]
	_fps.text = "Frame rate counter: %s" % ("on" if g != null and bool(g.call("stats_shown")) else "off")
	var s := get_tree().root.get_node_or_null("Sound") if is_inside_tree() else null
	var v := float(s.get("volume")) if s != null else 1.0
	_volume.set_value_no_signal(v)
	var b := float(g.get("brightness")) if g != null else 1.0
	_bright.set_value_no_signal(b)
	_bright_value.text = _bright_text(b)
	_volume_value.text = "%d%%" % roundi(v * 100.0)
	SeatSettings.ensure_loaded()
	_head.set_value_no_signal(SeatSettings.head)
	_head_value.text = "%d%%" % roundi(SeatSettings.head * 100.0)
	_seat_up.set_value_no_signal(SeatSettings.height)
	_seat_up_value.text = _cm(SeatSettings.height)
	_seat_fwd.set_value_no_signal(SeatSettings.forward)
	_seat_fwd_value.text = _cm(SeatSettings.forward)
	_seat_fov.set_value_no_signal(SeatSettings.fov)
	_seat_fov_value.text = "%d°" % roundi(SeatSettings.fov)
	_wheel.text = "Steering wheel and hands: %s" % ("shown" if SeatSettings.wheel_shown else "hidden")
	_mirrors.text = "Mirrors: %s" % ("working" if SeatSettings.mirrors else "still")
	var net := OnlineState.net()
	if net != null and not _name.has_focus():
		_name.text = str(net.my_name)
	if net != null and not (_server_row.get_child(1) as LineEdit).has_focus():
		(_server_row.get_child(1) as LineEdit).text = str(net.address)
	# Another server is for trying one out: developer mode.
	_server_row.visible = DevMode.on()
	_server_note.visible = DevMode.on()
	_tags.text = "Name tags over other players: %s" % ("shown" if OnlineSettings.get_value("name_tags") else "hidden")
	_chat.text = "Chat: %s" % ("shown" if OnlineSettings.get_value("chat") else "hidden")
	_swearing.text = "Swearing in chat: %s" % ("starred out" if OnlineSettings.get_value("hide_swearing") else "as typed")
	_dev_title.visible = DevMode.on()
	_dev.visible = DevMode.on()
	_dev.text = "Developer mode: on (turn off)"


func _flip_online(key: String) -> void:
	OnlineSettings.set_value(key, not OnlineSettings.get_value(key))
	refresh()


## A name, a text box (saved on Enter or leaving it): the row's [label,
## box]; returns the box for the name row, the row for the rest.
func _field_row(text: String, hint: String, changed: Callable) -> Variant:
	var row := HBoxContainer.new()
	row.custom_minimum_size = Vector2(ROW_WIDTH, 40)
	row.add_theme_constant_override("separation", 12)
	add_child(row)
	var name_l := _label(text, 20)
	name_l.custom_minimum_size = Vector2(200, 0)
	row.add_child(name_l)
	var box := LineEdit.new()
	box.placeholder_text = hint
	box.max_length = OnlineState.NAME_MAX if text == "Your name" else 80
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_font_override("font", HudStyle.body_font())
	box.add_theme_font_size_override("font_size", 19)
	box.text_submitted.connect(func(t: String) -> void:
		changed.call(t)
		box.release_focus())
	box.focus_exited.connect(func() -> void: changed.call(box.text))
	row.add_child(box)
	return box if text == "Your name" else row


## The first control, for focusing from the menu.
func first() -> Control:
	return _levels[0]


func _graphics() -> Node:
	return get_tree().root.get_node_or_null("Graphics") if is_inside_tree() else null


func _set_level(l: int) -> void:
	var g := _graphics()
	if g == null or int(g.get("level")) == l:
		refresh()
		return
	if (l == 0) == (int(g.get("level")) == 0):
		_apply_level(l) # Medium and High: all at once, nothing to warn about
		return
	refresh() # the old one stays lit until it's agreed
	var to: String = ["Low", "Medium", "High"][l]
	ConfirmBox.ask(ConfirmBox.host(self), "Switch to %s?" % to,
		"Most of it changes now. The %s buildings, the pictures and the car physics change the next time you start the game." % ("plainer" if l == 0 else "detailed"),
		"Switch", "Cancel", _apply_level.bind(l))


func _apply_level(l: int) -> void:
	var g := _graphics()
	if g != null:
		g.call("set_level", l)
	refresh()
	saved.emit()


func _toggle_sharp() -> void:
	var g := _graphics()
	if g != null:
		g.call("set_prefer_sharp", not bool(g.get("prefer_sharp")))
	refresh()


func _next_light() -> void:
	var i := DayLight.PINS.find(DayLight.current_pin())
	DayLight.set_pin(DayLight.PINS[(i + 1) % DayLight.PINS.size()])
	refresh()


func _toggle_fps() -> void:
	var g := _graphics()
	if g != null:
		g.call("set_stats", not bool(g.call("stats_shown")))
	refresh()


func _set_volume(v: float) -> void:
	var s := get_tree().root.get_node_or_null("Sound")
	if s != null:
		s.call("set_volume", v)
	_volume_value.text = "%d%%" % roundi(v * 100.0)


func _set_brightness(b: float) -> void:
	var g := _graphics()
	if g != null:
		g.call("set_brightness", b)
	_bright_value.text = _bright_text(b)


func _set_head(v: float) -> void:
	SeatSettings.head = v
	SeatSettings.save()
	_head_value.text = "%d%%" % roundi(v * 100.0)


func _set_seat_up(v: float) -> void:
	SeatSettings.height = v
	SeatSettings.save()
	_seat_up_value.text = _cm(v)


func _set_seat_fwd(v: float) -> void:
	SeatSettings.forward = v
	SeatSettings.save()
	_seat_fwd_value.text = _cm(v)


func _set_seat_fov(v: float) -> void:
	SeatSettings.fov = v
	SeatSettings.save()
	_seat_fov_value.text = "%d°" % roundi(v)


func _toggle_mirrors() -> void:
	SeatSettings.mirrors = not SeatSettings.mirrors
	SeatSettings.save()
	refresh()


func _toggle_wheel() -> void:
	SeatSettings.wheel_shown = not SeatSettings.wheel_shown
	SeatSettings.save()
	refresh()


## Metres as centimetres from where the car puts it: "0", "+3 cm".
func _cm(m: float) -> String:
	var c := roundi(m * 100.0)
	return "%+d cm" % c if c != 0 else "0"


## A note under a row, in the menu's small type.
func _note(text: String) -> Label:
	var l := _label(text, 18)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(ROW_WIDTH, 0)
	return l


## As a step from the middle: "0", "+2", "-3" (each 0.05 of exposure).
func _bright_text(b: float) -> String:
	var steps := roundi((b - 1.0) / 0.05)
	return "%+d" % steps if steps != 0 else "0"


## A name, a slider and its value on one row: [slider, value label].
func _slider_row(text: String, lo: float, hi: float, changed: Callable, step := 0.05) -> Array:
	var row := HBoxContainer.new()
	row.custom_minimum_size = Vector2(ROW_WIDTH, 36)
	row.add_theme_constant_override("separation", 12)
	add_child(row)
	var name_l := _label(text, 20)
	name_l.custom_minimum_size = Vector2(200, 0)
	row.add_child(name_l)
	var sl := HSlider.new()
	sl.min_value = lo
	sl.max_value = hi
	sl.step = step
	sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sl.custom_minimum_size = Vector2(240, 24)
	sl.focus_mode = Control.FOCUS_ALL
	sl.value_changed.connect(changed)
	row.add_child(sl)
	var value := _label("", 20)
	value.custom_minimum_size = Vector2(64, 0)
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(value)
	return [sl, value]


func _heading(text: String) -> Label:
	return HudStyle.form_section(text)


func _label(text: String, size: int) -> Label:
	return HudStyle.menu_label(text, size)


## A button in the menu's style (HudStyle.sign_button: a setting, so the
## quieter paper one, filled green when it's the one chosen).
func _button(action: Callable, width := ROW_WIDTH) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(width, 40)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	HudStyle.form_button(b, 19)
	b.pressed.connect(action)
	return b
