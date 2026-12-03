class_name ConfirmBox
extends Control
## An "are you sure?" box over the menu: a title, a line, and two buttons
## (the one that does it, and the one that doesn't). The one that doesn't
## has the focus to start with, and Esc (or B) is the same as it, so a
## stray press never quits the game or throws away a setting. Same look as
## the menu (HudStyle): a paper card, the title in plate green, the one that
## does it a road sign, the one that doesn't the quieter paper button.
##
##   ConfirmBox.ask(parent, "Quit the game?", "A line under it.", "Quit", "Stay", func(): ...)

var _yes_action: Callable
var _no_action: Callable
var _no: Button
## What had the focus before the box came up: it gets it back when the box
## goes, or a controller has nothing to move from.
var _was_focused: Control
## A box that's news rather than a question (focus_yes): Esc just closes it.
var _news := false


## Puts a box over `parent` (a full-screen Control or a CanvasLayer) and
## calls `on_yes` if the first button is pressed (`on_no`, if given, for
## the second). `focus_yes` starts on the first button instead, for a box
## that's news rather than a question (the welcome). Returns the box.
static func ask(parent: Node, title: String, line: String, yes_text: String, no_text: String, on_yes: Callable,
		on_no := Callable(), focus_yes := false) -> ConfirmBox:
	var box := ConfirmBox.new()
	box._was_focused = parent.get_viewport().gui_get_focus_owner()
	box._news = focus_yes
	box._yes_action = on_yes
	box._no_action = on_no
	parent.add_child(box)
	box._build(title, line, yes_text, no_text, focus_yes)
	return box


## Where a box over `n` goes: its CanvasLayer (so it's over the menu `n`
## is in), or the window.
static func host(n: Node) -> Node:
	var p := n
	while p != null and not p is CanvasLayer:
		p = p.get_parent()
	return p if p != null else n.get_tree().root


func _build(title: String, line: String, yes_text: String, no_text: String, focus_yes: bool) -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme = HudStyle.menu_theme()
	var shade := ColorRect.new()
	shade.color = Color(HudStyle.INK, 0.5)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var centre := CenterContainer.new()
	centre.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(centre)
	var panel := PanelContainer.new()
	var style := HudStyle.paper_card(30)
	style.border_color = HudStyle.PLATE
	style.border_width_top = 6
	panel.add_theme_stylebox_override("panel", style)
	centre.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 14)
	panel.add_child(column)
	column.add_child(HudStyle.menu_heading(title, 38))
	if line != "":
		var l := HudStyle.menu_label(line, 20)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size = Vector2(560 if line.length() > 160 else 460, 0)
		column.add_child(l)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	row.alignment = BoxContainer.ALIGNMENT_END
	column.add_child(row)
	var yes := _button(yes_text, func() -> void:
		_close()
		_yes_action.call())
	row.add_child(yes)
	_no = _button(no_text, _answer_no)
	HudStyle.sign_button(_no, 21, true)
	row.add_child(_no)
	# The focus stays in the box: left and right between the two, and
	# nowhere up or down (the menu's buttons are behind it).
	for b: Button in [yes, _no]:
		b.focus_neighbor_left = b.get_path_to(yes)
		b.focus_neighbor_right = b.get_path_to(_no)
		b.focus_neighbor_top = b.get_path_to(b)
		b.focus_neighbor_bottom = b.get_path_to(b)
		b.focus_next = b.get_path_to(_no if b == yes else yes)
		b.focus_previous = b.focus_next
	(yes if focus_yes else _no).grab_focus.call_deferred()


func _answer_no() -> void:
	_close()
	if _no_action.is_valid():
		_no_action.call()


## Gone, and the focus back where it was (an answer may move it on after).
func _close() -> void:
	queue_free()
	var back := _was_focused
	if is_instance_valid(back) and back.is_visible_in_tree():
		back.grab_focus.call_deferred()


func _input(event: InputEvent) -> void:
	# Over everything else while it's up: Esc closes the box, not the menu.
	if event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		if _news:
			_close()
		else:
			_answer_no()


func _button(text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(150, 46)
	HudStyle.sign_button(b, 21)
	b.pressed.connect(action)
	return b
