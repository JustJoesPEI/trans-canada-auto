class_name CharacterCreator
extends Control
## The character creator: choose the player's skin, hair, height, build,
## clothes (every kind, colour and print in Outfit) and paint colour (the
## twelve in PaintWeapons), with a turning preview of the result. Opened from the title menu; Done saves the look
## (PlayerLook) and puts it on the player, Cancel or Esc leaves it as it was.
##
## It's the province's form for a photo ID (docs/style.md, "The
## interface"), as the settings are: the choices printed down the left with
## the answers in green pen, the one chosen of a colour circled in pen, and
## the preview the photo on the driver's licence it's for (pale green, the
## province across the top, your name, height, class and conditions). The choices are rows down the left (arrows for a kind, swatches for a
## colour, sliders for height and build), built in code like the rest of
## the menus so it works with a mouse, keyboard or controller. The preview
## is a small world of its own on the right: drag it to turn the person,
## Walk to see the clothes move.

signal closed(saved: bool)


## What a top's second colour is, by kind (tops not listed don't use one).
const TRIM_NAMES := {"tshirt": "Collar", "hoodie": "Cuffs", "flannel": "Check", "bomber": "Knit bands",
	"varsity": "Sleeves", "denim": "Buttons"}

var look: Dictionary

var _list: VBoxContainer
var _scroll: ScrollContainer
var _preview: HumanoidModel
var _viewport: SubViewport
var _camera: Camera3D
var _walk := false
var _walk_button: Button
var _turn := 0.5
var _dragging := false
var _focus_key := ""
var _rng := RandomNumberGenerator.new()
## The licence's details and the signature under its photo.
var _fields: VBoxContainer
var _signature: Label

## The licence's plastic, pale green, and its green lettering.
const LICENCE := Color("#e4eee0")
const LICENCE_GREEN := Color("#2f7a5a")


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	process_mode = Node.PROCESS_MODE_ALWAYS


## Open with the player's current look.
func open(current: Dictionary) -> void:
	look = PlayerLook.copy(current)
	if _list == null:
		_build()
	visible = true
	# Its picture full size again (shrunk to nothing while it's shut).
	var holder := _viewport.get_parent() as SubViewportContainer
	if holder != null:
		holder.stretch = true
	var gfx := get_node_or_null("/root/Graphics")
	_viewport.msaa_3d = Viewport.MSAA_DISABLED if gfx != null and int(gfx.get("level")) == 0 else Viewport.MSAA_4X
	_preview.set_look(PlayerLook.copy(look))
	_frame_camera()
	_refresh()
	_update_licence()


func _process(delta: float) -> void:
	if not visible or _preview == null:
		return
	if not _dragging:
		_turn += delta * 0.35
	_preview.rotation.y = _turn
	_preview.set_motion(1.5 if _walk else 0.0)


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel"):
		_close(false)
		get_viewport().set_input_as_handled()


# --- layout ---------------------------------------------------------------------------

func _build() -> void:
	var shade := ColorRect.new()
	shade.color = Color(HudStyle.INK, 0.55)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(shade)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "top", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 40)
	# The province's form, as the settings are (docs/style.md, "The
	# interface"): printed questions, the answers in green pen.
	margin.theme = HudStyle.form_theme()
	add_child(margin)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 32)
	margin.add_child(row)

	# Left: the application, its choices, and the buttons along its foot.
	var form := PanelContainer.new()
	form.custom_minimum_size = Vector2(600, 0)
	form.add_theme_stylebox_override("panel", HudStyle.form_card(26))
	row.add_child(form)
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 12)
	form.add_child(left)
	left.add_child(_form_head("Province of Prince Eddie Island", "Your character", "Form TCA-9", "Photo ID, please print"))
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.follow_focus = true
	left.add_child(_scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 6)
	_scroll.add_child(_list)
	var rule := ColorRect.new()
	rule.color = HudStyle.INK
	rule.custom_minimum_size = Vector2(0, 2)
	left.add_child(rule)
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 10)
	left.add_child(bar)
	bar.add_child(HudStyle.form_button(_button("Randomize", _randomize, Vector2(128, 44)), 19))
	bar.add_child(HudStyle.form_button(_button("Reset", _reset, Vector2(96, 44)), 19))
	bar.add_child(HudStyle.form_button(_button("Cancel", func() -> void: _close(false), Vector2(104, 44)), 19))
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_child(gap)
	bar.add_child(HudStyle.sign_button(_button("Done", func() -> void: _close(true), Vector2(150, 44)), 20))

	# Right: the driver's licence (Joe's photo of a real Island one), the
	# preview its photo, a little world of its own.
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 14)
	row.add_child(right)
	var card := PanelContainer.new()
	var plastic := StyleBoxFlat.new()
	plastic.bg_color = LICENCE
	plastic.set_corner_radius_all(22)
	plastic.shadow_color = HudStyle.SHADOW
	plastic.shadow_size = 10
	plastic.shadow_offset = Vector2(0, 3)
	plastic.set_content_margin_all(26)
	plastic.anti_aliasing = true
	card.add_theme_stylebox_override("panel", plastic)
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(card)
	var face := VBoxContainer.new()
	face.add_theme_constant_override("separation", 10)
	card.add_child(face)
	var top := HBoxContainer.new()
	face.add_child(top)
	var island := HudStyle.menu_label("Prince Eddie Island", 40, LICENCE_GREEN)
	var slant := FontVariation.new()
	slant.base_font = HudStyle.body_font()
	slant.variation_transform = Transform2D(Vector2(1, 0), Vector2(-0.22, 1), Vector2.ZERO)
	island.add_theme_font_override("font", slant)
	island.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(island)
	var kind := VBoxContainer.new()
	kind.add_theme_constant_override("separation", -2)
	top.add_child(kind)
	var can := HudStyle.menu_label("CAN  PE", 18, HudStyle.INK, true)
	can.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	kind.add_child(can)
	kind.add_child(HudStyle.menu_label("Driver Licence", 20, HudStyle.INK, true))
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 28)
	face.add_child(body)
	var photo := VBoxContainer.new()
	photo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	photo.size_flags_stretch_ratio = 0.9
	body.add_child(photo)
	var holder := SubViewportContainer.new()
	holder.stretch = true
	holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	holder.gui_input.connect(_on_preview_input)
	photo.add_child(holder)
	_viewport = SubViewport.new()
	_viewport.own_world_3d = true
	_viewport.msaa_3d = Viewport.MSAA_4X
	holder.add_child(_viewport)
	_build_stage()
	_signature = HudStyle.menu_label("", 40, HudStyle.INK)
	_signature.add_theme_font_override("font", HudStyle.pen_font())
	photo.add_child(_signature)
	# The details, as the card prints them: a number, then what it is.
	_fields = VBoxContainer.new()
	_fields.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_fields.add_theme_constant_override("separation", 10)
	body.add_child(_fields)
	var under := HBoxContainer.new()
	under.add_theme_constant_override("separation", 16)
	right.add_child(under)
	_walk_button = HudStyle.sign_button(_button("Walk", _toggle_walk, Vector2(120, 40)), 19, true)
	under.add_child(_walk_button)
	var drag := HudStyle.label(17)
	drag.text = "Drag the photo to turn. Hold still; it's for the province."
	under.add_child(drag)


## The licence's details, from the look as it is now and your name.
func _update_licence() -> void:
	if _fields == null:
		return
	for c in _fields.get_children():
		_fields.remove_child(c)
		c.queue_free()
	var net := OnlineState.net()
	var who := str(net.my_name) if net != null else ""
	var body_i := maxi(0, PeopleKit.BODIES.find(str(look.get("body", "man"))))
	var body_name: String = PlayerLook.BODIES[mini(body_i, PlayerLook.BODIES.size() - 1)]
	var sex := "F" if body_name.contains("oman") or body_name.contains("girl") else "M"
	_field("4d. No/N°", "%06d" % (absi(who.hash()) % 1000000), 26)
	_field("1.", who.to_upper() if who != "" else "ISLANDER", 26)
	_field("8.", "SAND BAR, PE", 22)
	_field("15.", sex, 22)
	_field("16. Hgt/Taille", "%d cm" % roundi(float(look.get("height", 1.75)) * 100.0), 22)
	_field("9. Class/Classe", "5", 22)
	_field("12. Rest/Cond", "CORRECTIVE LENSES" if bool(look.get("glasses", false)) else "NONE", 22)
	_signature.text = who if who != "" else "Islander"


func _field(label: String, value: String, size: int) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var l := HudStyle.menu_label(label, 15, Color(HudStyle.INK, 0.75))
	l.size_flags_vertical = Control.SIZE_SHRINK_END
	row.add_child(l)
	var v := HudStyle.menu_label(value, size, HudStyle.INK, true)
	row.add_child(v)
	_fields.add_child(row)


## The top of the form: who it's from, what it is, its number, a rule.
func _form_head(from: String, title: String, number: String, note: String) -> Control:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	var head := HBoxContainer.new()
	box.add_child(head)
	var l := VBoxContainer.new()
	l.add_theme_constant_override("separation", -4)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(l)
	l.add_child(HudStyle.menu_label(from.to_upper(), 15, HudStyle.INK_DIM, true))
	var t := HudStyle.menu_label(title.to_upper(), 52, HudStyle.INK)
	t.add_theme_font_override("font", HudStyle.heading_font())
	l.add_child(t)
	var r := VBoxContainer.new()
	r.add_theme_constant_override("separation", -2)
	head.add_child(r)
	var n := HudStyle.menu_label(number.to_upper(), 26, HudStyle.INK)
	n.add_theme_font_override("font", HudStyle.heading_font())
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	r.add_child(n)
	var w := HudStyle.menu_label(note, 15, HudStyle.INK_DIM)
	w.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	r.add_child(w)
	var rule := ColorRect.new()
	rule.color = HudStyle.INK
	rule.custom_minimum_size = Vector2(0, 3)
	box.add_child(rule)
	return box


func _build_stage() -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	# The licence photo's pale backdrop.
	e.background_color = Color(0.7, 0.75, 0.79)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.62, 0.65, 0.7)
	e.ambient_light_energy = 0.75
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.environment = e
	_viewport.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.75, 0.55, 0.0)
	sun.light_energy = 1.3
	sun.shadow_enabled = true
	_viewport.add_child(sun)
	var fill := DirectionalLight3D.new()
	fill.rotation = Vector3(-0.3, 2.8, 0.0)
	fill.light_energy = 0.35
	_viewport.add_child(fill)
	# A pedestal of red clay to stand on.
	var base := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.55
	cyl.bottom_radius = 0.6
	cyl.height = 0.12
	base.mesh = cyl
	var bm := StandardMaterial3D.new()
	bm.albedo_color = Color(0.55, 0.24, 0.15)
	bm.roughness = 0.9
	base.material_override = bm
	base.position.y = -0.06
	_viewport.add_child(base)
	_preview = HumanoidModel.new()
	_viewport.add_child(_preview)
	_camera = Camera3D.new()
	_camera.fov = 32.0
	_viewport.add_child(_camera)


func _frame_camera() -> void:
	var h: float = look.get("height", 1.75)
	var target := Vector3(0.0, h * 0.5, 0.0)
	_camera.position = target + Vector3(0.0, 0.2, -h * 2.05)
	_camera.look_at(target)


# --- the rows -------------------------------------------------------------------------

## Rebuilds the rows (some depend on others: a cap has a print, a T-shirt a
## collar colour), keeping focus on the same choice.
func _refresh() -> void:
	var focus := get_viewport().gui_get_focus_owner()
	if focus != null and focus.has_meta("key"):
		_focus_key = str(focus.get_meta("key"))
	var scroll := _scroll.scroll_vertical
	for c in _list.get_children():
		_list.remove_child(c)
		c.queue_free()
	var outfit: Dictionary = look["outfit"]

	_section("Body")
	var body_i := maxi(0, PeopleKit.BODIES.find(str(look.get("body", "man"))))
	_choice("Body", "body", PlayerLook.BODIES, mini(body_i, PlayerLook.BODIES.size() - 1), func(i: int) -> void: look["body"] = PeopleKit.BODIES[i], true)
	_swatches("Skin", "skin", PlayerLook.SKINS, look["skin"], func(c: Color) -> void: look["skin"] = c)
	var cm := func(v: float) -> String: return "%d cm" % roundi(v * 100.0)
	var set_height := func(v: float) -> void:
		look["height"] = v
		_frame_camera()
	_slider("Height", "height", PlayerLook.HEIGHT_RANGE, look["height"], cm, set_height)

	_section("Hair")
	_choice("Style", "hair_style", PlayerLook.HAIR_STYLES, int(look["hair_style"]), func(i: int) -> void: look["hair_style"] = i)
	_swatches("Colour", "hair", PlayerLook.HAIRS, look["hair"], func(c: Color) -> void: look["hair"] = c)
	if PeopleKit.has_part(str(look.get("body", "man")), "beard"):
		var fh_i := maxi(0, PlayerLook.FACIAL_HAIR.find(str(look.get("facial_hair", "none"))))
		_choice("Facial hair", "facial_hair", PlayerLook.FACIAL_HAIR_NAMES, fh_i, func(i: int) -> void: look["facial_hair"] = PlayerLook.FACIAL_HAIR[i])
	_choice("Glasses", "glasses", ["No", "Yes"], 1 if bool(look.get("glasses", false)) else 0, func(i: int) -> void: look["glasses"] = i == 1)

	var hat: Dictionary = outfit["hat"]
	_section("Hat")
	_kind("hat")
	if hat["kind"] != "none":
		_swatches("Colour", "hat_color", PlayerLook.CLOTHS, hat["color"], func(c: Color) -> void: hat["color"] = c)
		_print_choice("Logo", "hat_print", hat, "print")

	var top: Dictionary = outfit["top"]
	_section("Top")
	_kind("top")
	_swatches("Colour", "top_color", PlayerLook.CLOTHS, top["color"], func(c: Color) -> void: top["color"] = c)
	if TRIM_NAMES.has(top["kind"]):
		_swatches(TRIM_NAMES[top["kind"]], "top_trim", PlayerLook.CLOTHS, top["trim"], func(c: Color) -> void: top["trim"] = c)
	_print_choice("Chest" if top["kind"] in Outfit.FRONT_BIG else "Chest logo", "top_print", top, "print")
	_print_choice("Back", "top_back", top, "back")
	if top["kind"] in Outfit.HAS_PATCH:
		_print_choice("Sleeve patch", "top_patch", top, "patch")

	var bottom: Dictionary = outfit["bottom"]
	_section("Bottoms")
	_kind("bottom")
	_swatches("Colour", "bottom_color", PlayerLook.CLOTHS, bottom["color"], func(c: Color) -> void: bottom["color"] = c)

	var shoes: Dictionary = outfit["shoes"]
	_section("Shoes")
	_kind("shoes")
	_swatches("Colour", "shoes_color", PlayerLook.CLOTHS, shoes["color"], func(c: Color) -> void: shoes["color"] = c)
	_swatches("Sole", "shoes_trim", PlayerLook.CLOTHS, shoes["trim"], func(c: Color) -> void: shoes["trim"] = c)

	# Your paintballs (design section 3, "Colours"): your splats on walls,
	# cars and people are this colour.
	var paint: Color = look.get("paint", PaintWeapons.COLOURS[PaintWeapons.DEFAULT_COLOUR])
	_section("Paint  ·  %s" % PaintWeapons.colour_name(paint))
	_swatches("Paintballs", "paint", PaintWeapons.COLOURS, paint, func(c: Color) -> void: look["paint"] = c)

	_restore_focus.call_deferred(scroll)


func _restore_focus(scroll: int) -> void:
	_scroll.scroll_vertical = scroll
	for c in _all_controls(_list):
		if c.has_meta("key") and str(c.get_meta("key")) == _focus_key:
			c.grab_focus()
			return
	var first := _first_focusable(_list)
	if first != null:
		first.grab_focus()


func _changed(rebuild := false) -> void:
	_preview.set_look(PlayerLook.copy(look))
	_update_licence()
	if rebuild:
		_refresh()


func _section(title: String) -> void:
	_list.add_child(HudStyle.form_section(title, 26))


func _row(title: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var l := _label(title, 18)
	l.custom_minimum_size = Vector2(130, 0)
	row.add_child(l)
	_list.add_child(row)
	return row


## Arrows through a list of names; `set_index` gets the new index.
func _choice(title: String, key: String, names: Array, index: int, set_index: Callable, rebuild := false) -> void:
	var row := _row(title)
	# The answer, written in green pen between the printed arrows.
	var value := _label(str(names[index]), 27)
	value.add_theme_font_override("font", HudStyle.pen_font())
	value.add_theme_color_override("font_color", HudStyle.PLATE)
	value.custom_minimum_size = Vector2(230, 0)
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var step := func(d: int) -> void:
		var i := posmod(index + d, names.size())
		set_index.call(i)
		_focus_key = key + ("<" if d < 0 else ">")
		_changed(rebuild)
		if not rebuild:
			index = i
			value.text = str(names[i])
	var prev := HudStyle.form_button(_button("<", func() -> void: step.call(-1), Vector2(40, 36)), 19)
	prev.set_meta("key", key + "<")
	var next := HudStyle.form_button(_button(">", func() -> void: step.call(1), Vector2(40, 36)), 19)
	next.set_meta("key", key + ">")
	row.add_child(prev)
	row.add_child(value)
	row.add_child(next)


## The kind of garment in a slot (changing it can change the rows below).
func _kind(slot: String) -> void:
	var g: Dictionary = (look["outfit"] as Dictionary)[slot]
	var kinds: Dictionary = Outfit.KINDS[slot]
	var keys: Array = kinds.keys()
	var pick := func(i: int) -> void:
		g["kind"] = keys[i]
		g["trim"] = Outfit.default_trim(slot, g["kind"], g["color"])
		if g["kind"] == "varsity" and str(g.get("print", "")) == "":
			g["print"] = "varsity_s"
	_choice("Kind", slot + "_kind", kinds.values(), keys.find(g["kind"]), pick, true)


## A print from Outfit.PRINTS (or none) for one place on a garment.
func _print_choice(title: String, key: String, g: Dictionary, field: String) -> void:
	var names: Array = ["None"]
	var ids: Array = [""]
	for d: Dictionary in [Outfit.PRINTS, Outfit.EXTRA_PRINTS]:
		for id: String in d:
			ids.append(id)
			names.append(d[id])
	_choice(title, key, names, maxi(0, ids.find(str(g.get(field, "")))), func(i: int) -> void: g[field] = ids[i])


func _swatches(title: String, key: String, colours: Array, current: Color, set_colour: Callable) -> void:
	var row := _row(title)
	var flow := HFlowContainer.new()
	flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	flow.add_theme_constant_override("h_separation", 8)
	flow.add_theme_constant_override("v_separation", 8)
	row.add_child(flow)
	var best := 0
	for i in colours.size():
		if _colour_distance(colours[i], current) < _colour_distance(colours[best], current):
			best = i
	for i in colours.size():
		var c: Color = colours[i]
		var b := Button.new()
		b.custom_minimum_size = Vector2(30, 30)
		b.focus_mode = Control.FOCUS_ALL
		b.set_meta("key", "%s%d" % [key, i])
		b.tooltip_text = ""
		# A printed chip; the one chosen circled in pen, the one you're on
		# in highlighter, as on the rest of the form.
		var chip := StyleBoxFlat.new()
		chip.bg_color = c
		chip.set_border_width_all(1)
		chip.border_color = Color(HudStyle.INK, 0.35)
		var hot := chip.duplicate() as StyleBoxFlat
		hot.border_color = Color(HudStyle.HIGHLIGHTER, 1.0)
		hot.set_border_width_all(4)
		hot.set_expand_margin_all(4)
		for state in ["normal", "pressed"]:
			b.add_theme_stylebox_override(state, chip)
		for state in ["hover", "focus"]:
			b.add_theme_stylebox_override(state, hot)
		if i == best:
			b.draw.connect(func() -> void:
				b.draw_polyline(MenuItem.pen_loop(Rect2(Vector2.ZERO, b.size), i * 7, Vector2(5, 5)), HudStyle.PLATE, 2.5, true))
		b.pressed.connect(func() -> void:
			set_colour.call(c)
			_focus_key = "%s%d" % [key, i]
			_changed(true))
		flow.add_child(b)


func _slider(title: String, key: String, range_: Vector2, current: float, text: Callable, set_value: Callable) -> void:
	var row := _row(title)
	var s := HSlider.new()
	s.min_value = range_.x
	s.max_value = range_.y
	s.step = 0.01
	s.value = current
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.custom_minimum_size = Vector2(200, 30)
	s.set_meta("key", key)
	var value := _label(str(text.call(current)), 18)
	value.custom_minimum_size = Vector2(90, 0)
	s.value_changed.connect(func(v: float) -> void:
		set_value.call(v)
		value.text = str(text.call(v))
		_changed())
	row.add_child(s)
	row.add_child(value)


static func _colour_distance(a: Color, b: Color) -> float:
	return absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b)


# --- buttons --------------------------------------------------------------------------

func _randomize() -> void:
	_rng.randomize()
	look = PlayerLook.random_look(_rng)
	_frame_camera()
	_changed(true)


func _reset() -> void:
	look = PlayerLook.default_look()
	_frame_camera()
	_changed(true)


func _toggle_walk() -> void:
	_walk = not _walk
	_walk_button.text = "Stand" if _walk else "Walk"


func _close(saved: bool) -> void:
	visible = false
	# The preview's screen-sized buffers (4x MSAA) let go while it's shut:
	# it's kept for next time, but graphics memory is short on some chips.
	var holder := _viewport.get_parent() as SubViewportContainer
	if holder != null:
		holder.stretch = false
	_viewport.size = Vector2i(2, 2)
	if saved:
		PlayerLook.save_look(look)
	closed.emit(saved)


func _on_preview_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		_dragging = (event as InputEventMouseButton).pressed
	elif event is InputEventMouseMotion and _dragging:
		_turn += (event as InputEventMouseMotion).relative.x * 0.012


# --- widgets ---------------------------------------------------------------------------

func _label(text: String, size: int) -> Label:
	var l := HudStyle.menu_label(text, size)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return l


## A button: the caller prints it on the form (HudStyle.form_button) or
## makes it the green sign (Done).
func _button(text: String, action: Callable, min_size: Vector2) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = min_size
	b.pressed.connect(action)
	return b


static func _all_controls(n: Node) -> Array[Control]:
	var out: Array[Control] = []
	for c in n.get_children():
		if c is Control:
			out.append(c)
		out.append_array(_all_controls(c))
	return out


static func _first_focusable(n: Node) -> Control:
	for c in _all_controls(n):
		if c.focus_mode != Control.FOCUS_NONE and c is BaseButton:
			return c
	return null
