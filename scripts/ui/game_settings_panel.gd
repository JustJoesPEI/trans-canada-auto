class_name GameSettingsPanel
extends VBoxContainer
## The Settings page of the menu (TitleMenu): the graphics setting (Low,
## Medium or High, picked from three, with what each is for), the
## brightness (Graphics.set_brightness), the volume,
## the frame rate counter, what gives when the computer falls behind
## (Graphics.prefer_sharp: a softer picture or a lower frame rate), and, once developer mode is on (DevMode), the
## switch to turn it off. Every change is saved straight away. Works with a
## controller: up and down between rows, left and right on the slider and
## the graphics row. Same look as AimSettingsPanel beside it: on the menu's paper card
## (HudStyle).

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

var _levels: Array[Button] = []
var _level_note: Label
var _restart_note: Label
var _volume: HSlider
var _volume_value: Label
var _bright: HSlider
var _bright_value: Label
var _fps: Button
var _sharp: Button
var _sharp_note: Label
var _dev_title: Label
var _dev: Button
## The graphics level when the game started: Low's plainer buildings are
## chosen then (Graphics), so a switch to or from Low says so.
var _started_low := false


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
	_dev_title = _heading("Developer")
	add_child(_dev_title)
	_dev = _button(func() -> void:
		ConfirmBox.ask(ConfirmBox.host(self), "Turn developer mode off?",
			"The developer keys stop working. Seven clicks on the version number turn it back on.",
			"Turn off", "Leave on", func() -> void:
				DevMode.set_on(false)
				refresh()))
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
	_fps.text = "Frame rate counter: %s" % ("on" if g != null and bool(g.call("stats_shown")) else "off")
	var s := get_tree().root.get_node_or_null("Sound") if is_inside_tree() else null
	var v := float(s.get("volume")) if s != null else 1.0
	_volume.set_value_no_signal(v)
	var b := float(g.get("brightness")) if g != null else 1.0
	_bright.set_value_no_signal(b)
	_bright_value.text = _bright_text(b)
	_volume_value.text = "%d%%" % roundi(v * 100.0)
	_dev_title.visible = DevMode.on()
	_dev.visible = DevMode.on()
	_dev.text = "Developer mode: on (turn off)"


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


func _toggle_sharp() -> void:
	var g := _graphics()
	if g != null:
		g.call("set_prefer_sharp", not bool(g.get("prefer_sharp")))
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


## As a step from the middle: "0", "+2", "-3" (each 0.05 of exposure).
func _bright_text(b: float) -> String:
	var steps := roundi((b - 1.0) / 0.05)
	return "%+d" % steps if steps != 0 else "0"


## A name, a slider and its value on one row: [slider, value label].
func _slider_row(text: String, lo: float, hi: float, changed: Callable) -> Array:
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
	sl.step = 0.05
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
	return HudStyle.menu_heading(text)


func _label(text: String, size: int) -> Label:
	return HudStyle.menu_label(text, size)


## A button in the menu's style (HudStyle.sign_button: a setting, so the
## quieter paper one, filled green when it's the one chosen).
func _button(action: Callable, width := ROW_WIDTH) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(width, 40)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	HudStyle.sign_button(b, 19, true)
	b.pressed.connect(action)
	return b
