class_name ActivityClock
extends PanelContainer
## The clock while a street run or a race is on (ActivityRuns): an ink
## panel at the top of the screen (the HUD's look, HudStyle.panel) with the
## run's name, the time in big plate figures, how you stand against your
## best at the last checkpoint (green ahead, clay behind) and which
## checkpoint is next. Nothing else on screen changes; the GPS points at
## the next gate.

var _name: Label
var _time: Label
var _split: Label
var _next: Label
var _split_t := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_stylebox_override("panel", HudStyle.panel(HudStyle.GOLD))
	set_anchors_preset(Control.PRESET_CENTER_TOP)
	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", 0)
	add_child(box)
	_name = HudStyle.label(15, false, HudStyle.DIM, false)
	box.add_child(_name)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 14)
	box.add_child(row)
	_time = HudStyle.label(46, true, HudStyle.PAPER, false)
	row.add_child(_time)
	_split = HudStyle.label(26, true, HudStyle.GOOD, false)
	_split.size_flags_vertical = Control.SIZE_SHRINK_END
	row.add_child(_split)
	_next = HudStyle.label(15, false, HudStyle.PAPER, false)
	box.add_child(_next)
	visible = false


func _process(delta: float) -> void:
	if not visible:
		return
	# Centred under the top edge, below the HUD's titles.
	var vp := get_viewport_rect().size
	position = Vector2((vp.x - size.x) * 0.5, vp.y * 0.06)
	if _split_t > 0.0:
		_split_t -= delta
		if _split_t <= 0.0:
			_split.text = ""


## Shows the clock for `title`.
func start(title: String) -> void:
	_name.text = title.to_upper()
	_time.text = time_text(0.0)
	_split.text = ""
	_next.text = ""
	visible = true


func set_time(secs: float) -> void:
	_time.text = time_text(secs)


func set_next(text: String) -> void:
	_next.text = text


## How you stand against your best at a checkpoint: `delta` seconds
## (negative: ahead).
func show_split(delta: float) -> void:
	_split.text = ("-" if delta < 0.0 else "+") + "%.2f" % absf(delta)
	_split.add_theme_color_override("font_color", HudStyle.GOOD if delta < 0.0 else HudStyle.WARN)
	_split_t = 4.0


func stop() -> void:
	visible = false


## 1:07.42, or 47.42 under a minute.
static func time_text(secs: float) -> String:
	secs = maxf(secs, 0.0)
	var m := int(secs / 60.0)
	var s := secs - m * 60.0
	if m > 0:
		return "%d:%05.2f" % [m, s]
	return "%.2f" % s
