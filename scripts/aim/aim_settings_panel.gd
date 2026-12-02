class_name AimSettingsPanel
extends VBoxContainer
## The settings in the Controls menu: the mouse (sensitivity, inverted
## looking), the way to the keyboard page (KeyBindsPanel), the driving
## help (DriveSettings: steering and traction, full, some or off), the gearbox
## (automatic or manual) and its shift chime, and the
## controller: aim assist, response curve, vibration, look and aim sensitivity, and the
## deadzones (AimSettings). Every change is saved straight away. Works with
## a controller: up and down move between rows, left and right move a slider.

## The "Change keys" button: the menu swaps this page for the keyboard one.
signal keys_requested

const ROW_WIDTH := 560.0

var _invert: Button
var _steer_help: Button
var _traction_help: Button
var _gearbox: Button
var _chime: Button
var _keys: Button
var _assist: Button
var _curve: Button
var _vibration: Button
var _sliders := {} ## setting name -> HSlider
var _values := {} ## setting name -> Label


func _ready() -> void:
	AimSettings.ensure_loaded()
	add_theme_constant_override("separation", 8)
	var mouse := HudStyle.menu_heading("Mouse and keyboard")
	add_child(mouse)
	_slider("mouse_sensitivity", "Mouse sensitivity", AimSettings.MOUSE_MIN, AimSettings.MOUSE_MAX, 0.05)
	_invert = _button(_toggle_invert)
	_keys = _button(func() -> void: keys_requested.emit())
	_keys.text = "Change keys\u2026"
	var driving := HudStyle.menu_heading("Driving")
	add_child(driving)
	_steer_help = _button(func() -> void:
		DriveSettings.steering = DriveSettings.next_level(DriveSettings.steering_level())
		DriveSettings.save()
		refresh())
	_traction_help = _button(func() -> void:
		DriveSettings.traction = DriveSettings.next_level(DriveSettings.traction_level())
		DriveSettings.save()
		refresh())
	_gearbox = _button(func() -> void:
		DriveSettings.manual = not DriveSettings.manual_on()
		DriveSettings.save()
		DriveSettings.apply_buttons()
		refresh())
	_chime = _button(func() -> void:
		DriveSettings.shift_chime = not DriveSettings.chime_on()
		DriveSettings.save()
		refresh())
	var title := HudStyle.menu_heading("Controller")
	add_child(title)
	_assist = _button(_next_assist)
	_curve = _button(_next_curve)
	_vibration = _button(func() -> void:
		AimSettings.vibration = not AimSettings.vibration
		AimSettings.save()
		refresh())
	_slider("look_sensitivity", "Look sensitivity", AimSettings.SENSITIVITY_MIN, AimSettings.SENSITIVITY_MAX, 0.05)
	_slider("aim_sensitivity", "Aim sensitivity", AimSettings.SENSITIVITY_MIN, AimSettings.SENSITIVITY_MAX, 0.05)
	_slider("inner_deadzone", "Inner deadzone", 0.0, AimSettings.INNER_MAX, 0.01)
	_slider("outer_deadzone", "Outer deadzone", 0.0, AimSettings.OUTER_MAX, 0.01)
	_button(_reset).text = "Reset mouse and controller settings"
	refresh()


## Show the current values.
func refresh() -> void:
	_invert.text = "Look up and down: %s" % ("inverted" if AimSettings.invert_y else "normal")
	_steer_help.text = "Steering help: " + ["off (the car's full lock)", "some (room to overdo it)", "full (lock matched to the grip)"][DriveSettings.steering_level()]
	_traction_help.text = "Traction help: " + ["off (all the power, all the time)", "some (a little slide is your business)", "full (eases off when the tail steps out)"][DriveSettings.traction_level()]
	_gearbox.text = "Gearbox: %s" % ("manual (you shift; the clutch is on us)" if DriveSettings.manual_on() else "automatic (it shifts, you take the credit)")
	_chime.text = "Shift chime: %s" % ("on (one ding when it's time; manual only)" if DriveSettings.chime_on() else "off (the limiter will tell you)")
	_assist.text = "Aim assist: %s" % AimSettings.assist_label()
	_curve.text = "Response curve: %s" % AimSettings.curve_label()
	_vibration.text = "Vibration: %s" % ("on" if AimSettings.vibration else "off")
	for key: String in _sliders:
		(_sliders[key] as HSlider).set_value_no_signal(AimSettings.get_number(key))
		_show_value(key)


## The first control, for focusing from the menu.
func first() -> Control:
	return _invert


func _toggle_invert() -> void:
	AimSettings.invert_y = not AimSettings.invert_y
	AimSettings.save()
	refresh()


func _next_assist() -> void:
	AimSettings.assist = ((AimSettings.assist + 1) % 3) as AimSettings.Assist
	AimSettings.save()
	refresh()


func _next_curve() -> void:
	AimSettings.curve = AimSettings.Response.LINEAR if AimSettings.curve == AimSettings.Response.EXPONENTIAL else AimSettings.Response.EXPONENTIAL
	AimSettings.save()
	refresh()


func _reset() -> void:
	ConfirmBox.ask(ConfirmBox.host(self), "Reset the mouse and controller?",
		"Sensitivity, aim assist, the curve, the deadzones, inverted look and vibration go back to how they came. Your keys stay as they are.",
		"Reset", "Keep mine", _do_reset)


func _do_reset() -> void:
	AimSettings.reset_defaults()
	AimSettings.save()
	refresh()


func _changed(v: float, key: String) -> void:
	AimSettings.set_number(key, v)
	AimSettings.save()
	_show_value(key)


func _show_value(key: String) -> void:
	var v := AimSettings.get_number(key)
	(_values[key] as Label).text = ("%d%%" % roundi(v * 100.0)) if key.ends_with("deadzone") else ("%.2f" % v)


func _slider(key: String, text: String, lo: float, hi: float, step: float) -> void:
	var row := HBoxContainer.new()
	row.custom_minimum_size = Vector2(ROW_WIDTH, 36)
	row.add_theme_constant_override("separation", 12)
	var name_label := _label(text, 20)
	name_label.custom_minimum_size = Vector2(200, 0)
	row.add_child(name_label)
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = step
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s.custom_minimum_size = Vector2(240, 24)
	s.focus_mode = Control.FOCUS_ALL
	s.value_changed.connect(_changed.bind(key))
	row.add_child(s)
	var value := _label("", 20)
	value.custom_minimum_size = Vector2(64, 0)
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(value)
	add_child(row)
	_sliders[key] = s
	_values[key] = value


func _label(text: String, size: int) -> Label:
	return HudStyle.menu_label(text, size)


## A button in the menu's style (HudStyle.sign_button: a setting, so the
## quieter paper one), a size down.
func _button(action: Callable) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(ROW_WIDTH, 40)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	HudStyle.sign_button(b, 19, true)
	b.pressed.connect(action)
	add_child(b)
	return b
