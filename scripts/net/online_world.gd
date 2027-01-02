class_name OnlineWorld
extends Node3D
## The other players in this game's town (docs/online.md): an OnlineRemote
## for each, made as they arrive and let go when they leave, with a word on
## the screen when someone comes or goes. Also tells the server what others
## should see about this player (their wanted level). Made by Main.

var hud: Hud
var remotes := {} ## peer id -> OnlineRemote
## Chat (top left of the HUD) and who's in town (held up on O).
var chat: OnlineChat
var who: PanelContainer
var _net: Node ## the Online autoload
var _wanted: Node ## the Wanted autoload
## Been into town since the game started: only the first time in do you
## start at home; after that (the server was restarted, say) you carry on
## from where you were.
var _been_in := false


func setup(main_hud: Hud) -> void:
	hud = main_hud
	if hud != null:
		chat = OnlineChat.new()
		hud.add_child(chat)
		who = PanelContainer.new()
		who.name = "WhosInTown"
		who.add_theme_stylebox_override("panel", HudStyle.paper_card(28))
		who.add_child(OnlinePlayers.new(false))
		who.visible = false
		who.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hud.add_child(who)


## Hold O: who's in town, over the game.
func _unhandled_input(event: InputEvent) -> void:
	if who == null or not OnlineState.online():
		return
	if event.is_action_pressed("players") and not event.is_echo() and not GamePause.is_paused(get_tree()):
		(who.get_child(0) as OnlinePlayers).refresh()
		who.visible = true
		who.reset_size()
		who.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE)
	elif event.is_action_released("players"):
		who.visible = false


func _ready() -> void:
	name = "OnlineWorld"
	_net = OnlineState.net()
	_wanted = get_tree().root.get_node("Wanted")
	_net.player_joined.connect(_on_joined)
	_net.player_left.connect(_on_left)
	_net.player_vehicle.connect(_on_vehicle)
	_watch_jobs.call_deferred()
	_net.player_info.connect(_on_info)
	_net.joined_session.connect(_on_joined_session)
	_net.left_session.connect(_on_left_session)
	_wanted.level_changed.connect(func(l: int) -> void: _net.ask("wanted", {"level": l}))
	for id: int in _net.players:
		_add(id)
	# Everyone's cars on the street (OnlineParked).
	add_child(OnlineParked.new())


func _on_joined_session() -> void:
	# The account's yours from the server now: your cars where you left
	# them, and you at home (the town was built before it was known).
	var owned := OwnedCars.find(get_tree())
	if owned != null:
		owned.sync()
	if not _been_in:
		_been_in = true
		var at_home := _start_at_home()
		_arrive(not at_home)
	for id: int in _net.players:
		_add(id)
	_net.ask("wanted", {"level": _wanted.level})
	if hud != null:
		var n: int = _net.players.size()
		hud.show_title(OnlineLines.arrived_title(), OnlineLines.arrived_sub(n))
	_net.chat.emit(0, "", "%s. %s" % [OnlineLines.arrived_title(), OnlineLines.arrived_sub(_net.players.size())])


## Puts you at home, if you've made a place yours: true if it did.
func _start_at_home() -> bool:
	var main := get_tree().current_scene
	var world := _world()
	if world == null or not world.is_built or not main.has_method("send_player_to"):
		return false
	var home := Properties.home_spawn(world)
	if not home.is_empty():
		main.call("send_player_to", home["xform"])
		return true
	return false


## The first minute in town (OnlineArrival): the fare waiting at the
## Visitor Centre, where everyone is, the grace, SpudDash pointed out.
func _arrive(visitor_centre: bool) -> void:
	var main := get_tree().current_scene
	var world := _world()
	var p: Variant = main.get("player") if main != null else null
	if world == null or not world.is_built or not p is PlayerController:
		return
	var a := OnlineArrival.new()
	a.setup(world, p as PlayerController, hud, self, visitor_centre)
	add_child(a)


## The cars others left on the street, drawn here (OnlineParked).
static func find_parked(tree: SceneTree) -> OnlineParked:
	var ow := find(tree) if tree != null else null
	return ow.get_node_or_null("OnlineParked") as OnlineParked if ow != null else null


func _world() -> WorldBuilder:
	var main := get_tree().current_scene
	return main.get_node_or_null("World") as WorldBuilder if main != null else null


## What this player's at, for the others (OnlineArrival's word on where
## everyone is): "spuddash", "fare" or "".
static func tell_doing(what: String) -> void:
	if OnlineState.online():
		OnlineState.net().call("ask", "doing", {"what": what})


func _watch_jobs() -> void:
	var jobs := Jobs.find(get_tree())
	if jobs == null:
		return
	jobs.started.connect(func(job: Dictionary) -> void: tell_doing("spuddash" if str(job.get("kind", "")) == "spuddash" else ""))
	jobs.finished.connect(func(_job: Dictionary, _pay: int) -> void: tell_doing(""))
	jobs.cancelled.connect(func(_job: Dictionary) -> void: tell_doing(""))


func _on_left_session(reason: String) -> void:
	if who != null:
		who.visible = false
	for id: int in remotes.keys():
		_remove(id)
	if hud != null and reason != "":
		hud.show_title(OnlineLines.lost_title(), reason)


func _on_joined(id: int) -> void:
	if remotes.has(id):
		return
	_add(id)
	if hud == null or not OnlineState.online():
		return
	# Where they've come in: wait a moment for their first state.
	var t := 0.0
	while t < 3.0 and remotes.has(id) and not (remotes[id] as OnlineRemote).visible:
		await get_tree().create_timer(0.25).timeout
		if not is_instance_valid(self) or not is_inside_tree():
			return
		t += 0.25
	if not _net.players.has(id) or not OnlineState.online():
		return
	var who := str(_net.players[id].get("name", ""))
	var where_ := ""
	var r: OnlineRemote = remotes.get(id)
	if r != null and r.visible:
		where_ = OnlineArrival.where_arrived(_world(), r.global_position if r.car == null else r.car.global_position)
	hud.show_title(OnlineLines.joined(who), (where_.left(1).to_upper() + where_.substr(1) + ". " if where_ != "" else "") + OnlineLines.joined_sub(id))
	_net.chat.emit(0, "", OnlineLines.joined_at(who, where_) + ".")


func _on_left(id: int, info: Dictionary) -> void:
	_remove(id)
	if hud != null and OnlineState.online():
		hud.show_title(OnlineLines.left(str(info.get("name", ""))), OnlineLines.left_sub(id))
		_net.chat.emit(0, "", OnlineLines.left(str(info.get("name", ""))) + ".")


func _on_vehicle(id: int) -> void:
	var r: OnlineRemote = remotes.get(id)
	if r != null:
		r.info = _net.players[id]
		r.refresh_vehicle()


func _on_info(id: int) -> void:
	var r: OnlineRemote = remotes.get(id)
	if r != null:
		r.refresh_info(_net.players[id])


func _add(id: int) -> void:
	if remotes.has(id) or not _net.players.has(id):
		return
	var r := OnlineRemote.new()
	r.setup(id, _net.players[id])
	add_child(r)
	r.refresh_info(_net.players[id])
	remotes[id] = r
	var mm := Minimap.find(get_tree())
	if mm != null:
		mm.track(r, "player")


func _remove(id: int) -> void:
	var r: OnlineRemote = remotes.get(id)
	remotes.erase(id)
	if r != null and is_instance_valid(r):
		r.queue_free()


## Where the other players are, for the map and minimap: [[name, position], ...].
func positions() -> Array:
	var out: Array = []
	for id: int in remotes:
		var r: OnlineRemote = remotes[id]
		if r.visible:
			var p := r.car.global_position if r.car != null else r.global_position
			out.append([str(r.info.get("name", "")), p])
	return out


static func find(tree: SceneTree) -> OnlineWorld:
	var scene := tree.current_scene
	return scene.get_node_or_null("OnlineWorld") as OnlineWorld if scene != null else null
