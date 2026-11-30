class_name KeyBindsPanel
extends VBoxContainer
## The keyboard and mouse page of the Controls menu: every row of
## InputSetup.REBIND with its key, and a click (or A) on a row to change it:
## the next key or mouse button pressed takes its place, Esc keeps the old
## one. Saved straight away (InputSetup.rebind). A key can do more than one
## thing (H is the horn, and the winch in a tow truck), so a key already in
## use isn't taken from the other row; the page just says which rows share it.

signal closed

const ROW_WIDTH := 560.0

var _buttons := {} ## row id -> Button
var _note: Label
var _waiting := "" ## the row waiting for a key, or ""
var _back: Button
var _reset: Button


func _ready() -> void:
	add_theme_constant_override("separation", 6)
	var title := HudStyle.menu_heading("Keyboard and mouse")
	add_child(title)
	_note = _label("Pick a row, then press the new key or mouse button. Esc keeps the old one.", 16)
	_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_note.custom_minimum_size = Vector2(ROW_WIDTH, 0)
	add_child(_note)
	_back = _button("Back to the other settings", func() -> void:
		_waiting = ""
		closed.emit())
	for row: Array in InputSetup.REBIND:
		var id: String = row[0]
		var b := _button("", _start.bind(id))
		_buttons[id] = b
	_reset = _button("Put every key back the way it was", func() -> void:
		_waiting = ""
		InputSetup.reset_keys()
		_note.text = "Every key is back the way it started."
		refresh())
	refresh()
	# Left (the menu shut, or another page): no row still waiting for a key.
	visibility_changed.connect(func() -> void:
		if not is_visible_in_tree() and _waiting != "":
			_waiting = ""
			refresh())


func refresh() -> void:
	for row: Array in InputSetup.REBIND:
		var id: String = row[0]
		var shown := "press a key…" if id == _waiting else InputSetup.binding_text(id)
		(_buttons[id] as Button).text = "%s:  %s" % [str(row[1]), shown]


## The first control, for focusing from the menu.
func first() -> Control:
	return _back


func _start(id: String) -> void:
	_waiting = id
	_note.text = "Press the new key or mouse button for \"%s\". Esc keeps the old one." % _name(id)
	refresh()


func _input(event: InputEvent) -> void:
	if _waiting == "" or not is_visible_in_tree():
		return
	var key := event as InputEventKey
	var mouse := event as InputEventMouseButton
	if key != null and key.pressed and not key.echo:
		get_viewport().set_input_as_handled()
		if key.physical_keycode == KEY_ESCAPE or key.keycode == KEY_ESCAPE:
			_note.text = "Kept as it was."
			_finish()
			return
		_take(event)
	elif mouse != null and mouse.pressed and not mouse.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_LEFT, MOUSE_BUTTON_WHEEL_RIGHT]:
		# A left click on another of the page's buttons (Back, another
		# row) is that button, not the new key: the wait's off.
		if mouse.button_index == MOUSE_BUTTON_LEFT and _other_button_at(mouse.position):
			_note.text = "Kept as it was."
			_waiting = ""
			refresh()
			return
		get_viewport().set_input_as_handled()
		_take(event)


func _other_button_at(at: Vector2) -> bool:
	for b: Button in [_back] + _buttons.values() + [_reset]:
		if b != _buttons.get(_waiting) and b.is_visible_in_tree() and b.get_global_rect().has_point(at):
			return true
	return false


func _take(event: InputEvent) -> void:
	var id := _waiting
	var shared := InputSetup.rebind(id, event)
	_note.text = "%s: %s." % [_name(id), InputSetup.binding_text(id)]
	if not shared.is_empty():
		_note.text += " The same key also does: %s." % ", ".join(shared)
	_finish()


func _finish() -> void:
	var id := _waiting
	_waiting = ""
	refresh()
	# Keep the focus on the row (the click that picked it mustn't press it again).
	if _buttons.has(id):
		(_buttons[id] as Button).call_deferred("grab_focus")


func _name(id: String) -> String:
	for row: Array in InputSetup.REBIND:
		if row[0] == id:
			return str(row[1])
	return id


func _label(text: String, size: int) -> Label:
	return HudStyle.menu_label(text, size)


## A button in the menu's style, as in AimSettingsPanel, a touch smaller
## so the list fits.
func _button(text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(ROW_WIDTH, 34)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	HudStyle.sign_button(b, 17, true)
	b.pressed.connect(action)
	add_child(b)
	return b
