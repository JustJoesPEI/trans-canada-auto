class_name OnlinePlayers
extends VBoxContainer
## Who's in town (docs/online.md): how full the town is, then each
## player with their wanted stars and their ping. Drawn on a paper card:
## held up over the game on O (`buttons` off), and as the pause menu's
## Players page, where each row has Find (the waypoint on them) and Mute
## (their chat hidden, this session).

## Emitted when Find set a waypoint (the menu closes, to go there).
signal found

var buttons := false
var _net: Node
var _rows: VBoxContainer
var _head: Label
var _count: Label


func _init(with_buttons := false) -> void:
	buttons = with_buttons


func _ready() -> void:
	add_theme_constant_override("separation", 10)
	custom_minimum_size = Vector2(560, 0)
	_net = OnlineState.net()
	_head = _text("", 34, true)
	add_child(_head)
	_count = _text("", 18, false, HudStyle.INK_DIM)
	add_child(_count)
	_rows = VBoxContainer.new()
	_rows.add_theme_constant_override("separation", 6)
	add_child(_rows)
	_net.player_joined.connect(func(_id: int) -> void: refresh())
	_net.player_left.connect(func(_id: int, _i: Dictionary) -> void: refresh())
	_net.player_info.connect(func(_id: int) -> void: refresh())
	_net.pings_heard.connect(_update_pings)
	refresh()


func refresh() -> void:
	if _rows == null:
		return
	for c in _rows.get_children():
		c.queue_free()
	_head.text = "Who's in town"
	if not OnlineState.online():
		_count.text = OnlineLines.PLAYERS_OFFLINE
		return
	var n: int = _net.players.size() + 1
	_count.text = "%d of %d" % [n, OnlineState.MAX_PLAYERS]
	if DevMode.on(): # (which server: nobody else needs its address)
		_count.text = "%s  ·  %s" % [_net.host_label(), _count.text]
	_row(_net.my_id, _net.my_name, int(_wanted_level()), true)
	var ids: Array = _net.players.keys()
	ids.sort_custom(func(a: int, b: int) -> bool: return str(_net.players[a].get("name", "")).naturalnocasecmp_to(str(_net.players[b].get("name", ""))) < 0)
	for id: int in ids:
		_row(id, str(_net.players[id].get("name", "")), int(_net.players[id].get("wanted", 0)), false)
	if ids.is_empty():
		_rows.add_child(_text(OnlineLines.PLAYERS_ALONE, 18, false, HudStyle.INK_DIM))


func _wanted_level() -> int:
	var w := get_tree().root.get_node_or_null("Wanted")
	return int(w.get("level")) if w != null else 0


func _row(id: int, who: String, wanted: int, me: bool) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.set_meta("id", id)
	var name_label := _text(who + ("  (you)" if me else ""), 24, true)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.clip_text = true
	row.add_child(name_label)
	# Wanted: the police shields, red clay, as on the HUD (never stars).
	var shields := Control.new()
	shields.custom_minimum_size = Vector2(70, 0)
	shields.draw.connect(func() -> void:
		var h := 18.0
		var w := 14.0
		for i in wanted:
			var o := Vector2(i * (w + 3.0), (shields.size.y - h) * 0.5)
			shields.draw_colored_polygon(PackedVector2Array([o, o + Vector2(w, 0),
				o + Vector2(w, h * 0.55), o + Vector2(w * 0.5, h), o + Vector2(0, h * 0.55)]), HudStyle.CLAY))
	row.add_child(shields)
	var ping := _text("", 17, false, HudStyle.INK_DIM)
	ping.name = "Ping"
	ping.custom_minimum_size = Vector2(70, 0)
	ping.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(ping)
	if buttons and not me:
		var find := Button.new()
		find.text = "Find"
		find.tooltip_text = OnlineLines.FIND_TIP
		HudStyle.form_button(find, 18)
		find.alignment = HORIZONTAL_ALIGNMENT_CENTER
		find.custom_minimum_size = Vector2(80, 36)
		find.pressed.connect(func() -> void: _find(id, who))
		row.add_child(find)
		var mute := Button.new()
		mute.toggle_mode = true
		mute.button_pressed = _net.muted.has(who.to_lower())
		mute.text = "Mute"
		mute.tooltip_text = OnlineLines.MUTE_TIP
		HudStyle.form_button(mute, 18)
		mute.custom_minimum_size = Vector2(110, 36)
		mute.toggled.connect(func(on: bool) -> void:
			_net.set_muted(who, on))
		row.add_child(mute)
	elif buttons:
		# As wide as Find and Mute: your ping under everyone else's.
		var gap := Control.new()
		gap.custom_minimum_size = Vector2(80 + 12 + 110, 0)
		row.add_child(gap)
	_rows.add_child(row)
	_update_pings()


func _update_pings() -> void:
	if _rows == null:
		return
	for row in _rows.get_children():
		if not row.has_meta("id"):
			continue
		var ms := int(_net.pings.get(int(row.get_meta("id")), -1))
		var label := row.get_node_or_null("Ping") as Label
		if label != null:
			label.text = "%d ms" % ms if ms >= 0 else ""


## The waypoint on a player, where they are now.
func _find(id: int, who: String) -> void:
	var ow := OnlineWorld.find(get_tree())
	var gps := Gps.find(get_tree())
	if ow == null or gps == null or not ow.remotes.has(id):
		return
	var r: OnlineRemote = ow.remotes[id]
	var at := r.car.global_position if r.car != null else r.global_position
	gps.set_waypoint(at, who)
	found.emit()


func _text(t: String, size: int, heading: bool, colour := HudStyle.INK) -> Label:
	var l := HudStyle.label(size, heading, colour, false)
	l.text = t
	return l


func first() -> Control:
	for row in _rows.get_children():
		for c in row.get_children():
			if c is Button:
				return c
	return null
