class_name ControlsList
extends VBoxContainer
## The list of controls at the top of the menu's Controls page: what each
## does, its key and its controller button, read from the input map
## (InputSetup), so a key changed on the keyboard page shows here as it is.
## The developer keys are listed only in developer mode (DevMode).

## The key names (InputSetup's, by its script: the autoload's name isn't
## known yet when the tools compile this).
const _Keys := preload("res://scripts/autoload/input_setup.gd")

## On the menu's paper card (HudStyle): ink, the section headings in
## plate green Bebas, the column heads a step back.

const TEXT := HudStyle.INK
const DIM := HudStyle.INK_DIM
## [heading] or [what it does, keyboard, controller]: a keyboard or
## controller entry starting with "@" is an action (or several, joined by
## "+"), named from its first binding; anything else is said as it is.
const ROWS := [
	["On foot"],
	["Walk", "@move_forward+move_left+move_back+move_right", "Left stick"],
	["Run", "@run", "@run"],
	["Look", "Mouse", "Right stick"],
	["Aim, fire", "@aim+fire", "@aim+fire"],
	["Reload", "@reload", "@reload"],
	["Dodge roll", "@dodge", "@dodge"],
	["Crouch behind something", "@crouch", "@crouch"],
	["Weapons (hold)", "@weapon_wheel", "@weapon_wheel"],
	["Get in a car, get out", "@interact", "@interact"],
	["Driving"],
	["Go, brake and reverse", "@accelerate+brake_reverse", "@accelerate+brake_reverse"],
	["Steer", "@steer_left+steer_right", "Left stick"],
	["Handbrake", "@handbrake", "@handbrake"],
	["Shift up, down (manual gearbox, in Controls)", "@shift_up+shift_down", "@shift_up+shift_down"],
	["Horn", "@horn", "@horn"],
	["Lights, wipers, 4x4, seats (hold)", "@weapon_wheel", "@weapon_wheel"],
	["Driver's seat or chase view", "@camera_view", "@camera_view"],
	["Put the car back on its wheels (hold)", "@flip_car", "@flip_car"],
	["Look round (stays put until you drive off)", "Mouse", "Right stick"],
	["Forklift and crane truck"],
	["Forks up, down", "@work_up+work_down", "RB + right stick"],
	["Mast tilt (it mostly tilts itself)", "@aux_in+aux_out", "RB + right stick"],
	["Crane: legs down, hook on, let go", "@hitch", "@hitch"],
	["Crane: swing, reach out and in", "@steer_left+steer_right+move_forward+move_back", "Left stick"],
	["Crane: hook up, down", "@work_up+work_down", "@hook_up+hook_down"],
	["Crane: boom higher, lower", "@aux_in+aux_out", "RB + right stick"],
	["Crane: fold up, legs up (hold)", "@handbrake", "B"],
	["Anywhere"],
	["Phone: jobs, SpudDash, the garage", "@phone", "@phone"],
	["Town map", "@map", "@map"],
	["Say something (online; quick chat on a controller)", "@chat", "D-pad left"],
	["Who's in town (hold)", "@players", "Menu, Players"],
	["Zoom the camera", "Mouse wheel", "@camera_view"],
	["Reset the camera", "@camera_reset", "@camera_reset"],
	["This menu", "@pause", "@pause"],
]
## Shown in developer mode only (DevMode has what each does).
const DEV_ROWS := [
	["Developer keys"],
	["Fly camera (T map view, G drop here)", "F2", ""],
	["Frame rate and draw calls", "F3", ""],
	["Every weapon, hoppers full", "F11", ""],
	["Wanted level up, down (Shift)", "F5", ""],
	["A cop watching, getting caught", "F7, F4", ""],
	["Aim practice dummy (Ctrl clears)", "F6", ""],
	["Note about this spot, notes folder", "N, F9", ""],
	["Graphics, step through", "F10", ""],
	["Map editor (from Godot)", "F8", ""],
]

var _grid: GridContainer


func _ready() -> void:
	add_theme_constant_override("separation", 4)
	refresh()


## Rebuilds the list from the bindings as they are now: one grid, so the
## columns line up from section to section.
func refresh() -> void:
	for c in get_children():
		c.queue_free()
	_grid = GridContainer.new()
	_grid.columns = 3
	_grid.add_theme_constant_override("h_separation", 24)
	_grid.add_theme_constant_override("v_separation", 3)
	add_child(_grid)
	_cells("", "Keyboard", "Controller", 16, DIM)
	for r: Array in ROWS + (DEV_ROWS if DevMode.on() else []):
		if r.size() == 1:
			_cells(str(r[0]), "", "", 28, TEXT, true)
			continue
		_cells(str(r[0]), _say(str(r[1]), false), _say(str(r[2]), true), 18, TEXT)


func _cells(a: String, b: String, c: String, size: int, colour: Color, heading := false) -> void:
	var widths := [300.0, 200.0, 150.0]
	var texts := [a, b, c]
	for i in 3:
		var l := HudStyle.menu_heading(texts[i], size) if heading else _label(texts[i], size, colour)
		l.custom_minimum_size = Vector2(widths[i], 0)
		if heading:
			l.size_flags_vertical = Control.SIZE_SHRINK_END
			l.custom_minimum_size.y = 42
		elif i > 0 and texts[i] != "" and colour != DIM:
			# The key itself, in bold (gold doesn't read on paper).
			l.add_theme_font_override("font", HudStyle.body_font())
		_grid.add_child(l)


## An entry as words: actions by their first key or button, else as it is.
static func _say(entry: String, pad: bool) -> String:
	if not entry.begins_with("@"):
		return entry
	var names: Array[String] = []
	for action in entry.substr(1).split("+"):
		var n := _name(action, pad)
		if n != "" and not names.has(n):
			names.append(n)
	return (" " if names.size() == 4 and not pad else ", ").join(names)


## The first keyboard or mouse binding of `action` (or controller one, for
## `pad`), in words.
static func _name(action: String, pad: bool) -> String:
	if not InputMap.has_action(action):
		return ""
	for ev in InputMap.action_get_events(action):
		if pad:
			if ev is InputEventJoypadButton:
				return Hud.PAD_BUTTONS.get((ev as InputEventJoypadButton).button_index, "")
			if ev is InputEventJoypadMotion:
				var axis := (ev as InputEventJoypadMotion).axis
				if Hud.PAD_AXES.has(axis):
					return Hud.PAD_AXES[axis]
		elif ev is InputEventKey:
			var k := ev as InputEventKey
			if k.physical_keycode == KEY_NONE:
				return OS.get_keycode_string(k.keycode)
			# On this keyboard's layout, as the keyboard page says it.
			return _Keys.text_for({"key": k.physical_keycode})
		elif ev is InputEventMouseButton:
			return Hud.MOUSE_BUTTONS.get((ev as InputEventMouseButton).button_index, "Mouse wheel")
	return ""


func _label(text: String, size: int, colour: Color) -> Label:
	return HudStyle.menu_label(text, size, colour)
