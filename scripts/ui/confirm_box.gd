class_name ConfirmBox
extends Control
## An "are you sure?" box over the menu: a title, a line, and two buttons
## (the one that does it, and the one that doesn't). The one that doesn't
## has the focus to start with, and Esc (or B) is the same as it, so a
## stray press never quits the game or throws away a setting. It's printed
## matter, as the menus are (docs/style.md, "The interface"), in one of
## three looks (`look`):
##   * "slip" (the rest): a slip off the province's form, the question
##     printed big with a rule under it;
##   * "toll": the bridge toll receipt, torn off at the bottom (Quit, Leave
##     town: the bridge only charges on the way off);
##   * "postcard": a postcard from Sand Bar, the message on the left and
##     who it's to in pen on the right (the welcome).
## The one that does it is the green sign, the one that doesn't printed in
## a ruled box (HudStyle.form_button), the one you're on highlighted.
##
##   ConfirmBox.ask(parent, "Quit the game?", "A line under it.", "Quit", "Stay", func(): ...)

var _yes_action: Callable
var _no_action: Callable
var _no: Button
var _yes: Button
var _column: VBoxContainer
## What had the focus before the box came up: it gets it back when the box
## goes, or a controller has nothing to move from.
var _was_focused: Control
## A box that's news rather than a question (focus_yes): Esc just closes it.
var _news := false
## "slip", "toll" or "postcard".
var _look := "slip"
## Who the postcard's to (the player's name), in pen.
var _to := ""


## Puts a box over `parent` (a full-screen Control or a CanvasLayer) and
## calls `on_yes` if the first button is pressed (`on_no`, if given, for
## the second). `focus_yes` starts on the first button instead, for a box
## that's news rather than a question (the welcome). Returns the box.
static func ask(parent: Node, title: String, line: String, yes_text: String, no_text: String, on_yes: Callable,
		on_no := Callable(), focus_yes := false, look := "slip", to := "") -> ConfirmBox:
	var box := ConfirmBox.new()
	box._was_focused = parent.get_viewport().gui_get_focus_owner()
	box._news = focus_yes
	box._yes_action = on_yes
	box._no_action = on_no
	box._look = look
	box._to = to
	parent.add_child(box)
	box._build(title, line, yes_text, no_text, focus_yes)
	return box


## The same with text boxes to fill in over the buttons (Play's
## name and address): `fields` is [[label, text, placeholder], ...], and
## `on_yes` gets what's in them, as an Array of Strings. Enter in the last
## one is the first button.
static func ask_fields(parent: Node, title: String, line: String, fields: Array, yes_text: String, no_text: String,
		on_yes: Callable, on_no := Callable()) -> ConfirmBox:
	var edits: Array[LineEdit] = []
	var box := ask(parent, title, line, yes_text, no_text, func() -> void:
		var out: Array[String] = []
		for e in edits:
			out.append(e.text)
		on_yes.call(out), on_no, true)
	var column := box._column
	var at := column.get_child_count() - 1 # (above the buttons)
	for f: Array in fields:
		var l := HudStyle.menu_label(str(f[0]), 17, HudStyle.INK_DIM, true)
		column.add_child(l)
		column.move_child(l, at)
		at += 1
		var e := LineEdit.new()
		e.text = str(f[1])
		e.placeholder_text = str(f[2]) if f.size() > 2 else ""
		e.custom_minimum_size = Vector2(440, 44)
		e.add_theme_font_size_override("font_size", 20)
		column.add_child(e)
		column.move_child(e, at)
		at += 1
		edits.append(e)
	if not edits.is_empty():
		edits[-1].text_submitted.connect(func(_t: String) -> void: box._yes.pressed.emit())
		edits[0].grab_focus.call_deferred()
		edits[0].caret_column = edits[0].text.length()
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
	theme = HudStyle.form_theme()
	var shade := ColorRect.new()
	shade.color = Color(HudStyle.INK, 0.5)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var centre := CenterContainer.new()
	centre.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(centre)
	var paper := VBoxContainer.new()
	paper.add_theme_constant_override("separation", 0)
	centre.add_child(paper)
	var panel := PanelContainer.new()
	var style := HudStyle.form_card(30)
	if _look == "postcard":
		style.bg_color = Color("#f8f4ea")
		style.set_content_margin_all(34)
	elif _look == "toll":
		style.shadow_size = 0 # (the torn edge under it is part of the paper)
		style.content_margin_bottom = 18
	panel.add_theme_stylebox_override("panel", style)
	paper.add_child(panel)
	if _look == "toll":
		paper.add_child(_torn_edge(style.bg_color))
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 14)
	_column = column
	var width := 560.0 if line.length() > 160 else 440.0
	if _look == "postcard":
		# The message on the left; a rule down the middle; who it's to on
		# the right, and the answers under it.
		var card := HBoxContainer.new()
		card.add_theme_constant_override("separation", 30)
		panel.add_child(card)
		card.add_child(column)
		var rule := ColorRect.new()
		rule.color = Color(HudStyle.INK, 0.35)
		rule.custom_minimum_size = Vector2(2, 0)
		card.add_child(rule)
		var side := VBoxContainer.new()
		side.custom_minimum_size = Vector2(300, 0)
		side.add_theme_constant_override("separation", 14)
		card.add_child(side)
		var gap := Control.new()
		gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
		side.add_child(gap)
		side.add_child(HudStyle.menu_label("TO", 15, HudStyle.INK_DIM, true))
		var who := HudStyle.menu_label(_to if _to != "" else "Whoever's driving", 34, HudStyle.PLATE)
		who.add_theme_font_override("font", HudStyle.pen_font())
		side.add_child(who)
		var addr := ColorRect.new()
		addr.color = Color(HudStyle.INK, 0.45)
		addr.custom_minimum_size = Vector2(0, 2)
		side.add_child(addr)
		var where := HudStyle.menu_label("Sand Bar, Prince Eddie Island", 34, HudStyle.PLATE)
		where.add_theme_font_override("font", HudStyle.pen_font())
		side.add_child(where)
		var addr2 := addr.duplicate() as ColorRect
		side.add_child(addr2)
		var gap2 := Control.new()
		gap2.size_flags_vertical = Control.SIZE_EXPAND_FILL
		side.add_child(gap2)
		column.add_child(_heading(title, HudStyle.PLATE, 46))
		width = 470.0
		_buttons(side, yes_text, no_text, focus_yes)
	else:
		panel.add_child(column)
		if _look == "toll":
			var head := HudStyle.menu_label("BRIDGE TOLL  ·  OUTBOUND", 15, HudStyle.INK_DIM, true)
			column.add_child(head)
		column.add_child(_heading(title, HudStyle.INK, 42))
		var rule := ColorRect.new()
		rule.color = HudStyle.INK
		rule.custom_minimum_size = Vector2(0, 3)
		column.add_child(rule)
	if line != "":
		var l := HudStyle.menu_label(line, 20)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size = Vector2(width, 0)
		column.add_child(l)
	if _look != "postcard":
		if _look == "toll":
			column.add_child(_dashes())
		_buttons(column, yes_text, no_text, focus_yes)


func _heading(text: String, colour: Color, size: int) -> Label:
	var l := HudStyle.menu_label(text.to_upper(), size, colour)
	l.add_theme_font_override("font", HudStyle.heading_font())
	return l


## The two answers in a row along the bottom of `into`.
func _buttons(into: Control, yes_text: String, no_text: String, focus_yes: bool) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	row.alignment = BoxContainer.ALIGNMENT_END
	into.add_child(row)
	var yes := _button(yes_text, func() -> void:
		_close()
		_yes_action.call())
	HudStyle.sign_button(yes, 21)
	row.add_child(yes)
	_yes = yes
	_no = _button(no_text, _answer_no)
	HudStyle.form_button(_no, 20)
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


## A receipt's row of dashes, printed.
func _dashes() -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, 10)
	c.draw.connect(func() -> void:
		var pts := PackedVector2Array()
		var x := 0.0
		while x < c.size.x:
			pts.append(Vector2(x, 5))
			pts.append(Vector2(minf(x + 8.0, c.size.x), 5))
			x += 14.0
		c.draw_multiline(pts, Color(HudStyle.INK, 0.5), 2.0))
	return c


## The receipt's bottom, torn off the roll.
func _torn_edge(colour: Color) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, 10)
	c.draw.connect(func() -> void:
		var pts := PackedVector2Array([Vector2(0, 0)])
		var x := 0.0
		var i := 0
		while x < c.size.x:
			x = minf(x + 9.0, c.size.x)
			i += 1
			pts.append(Vector2(x, 9.0 if i % 2 == 1 else 2.0))
		pts.append(Vector2(c.size.x, 0))
		c.draw_colored_polygon(pts, colour))
	return c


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
	b.custom_minimum_size = Vector2(140, 46)
	b.pressed.connect(action)
	return b
