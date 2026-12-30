class_name OnlineWorld
extends Node3D
## The other players in this game's town (docs/online.md): an OnlineRemote
## for each, made as they arrive and let go when they leave, with a word on
## the screen when someone comes or goes. Also tells the server what others
## should see about this player (their wanted level). Made by Main.

var hud: Hud
var remotes := {} ## peer id -> OnlineRemote
var _net: Node ## the Online autoload
var _wanted: Node ## the Wanted autoload


func setup(main_hud: Hud) -> void:
	hud = main_hud


func _ready() -> void:
	name = "OnlineWorld"
	_net = OnlineState.net()
	_wanted = get_tree().root.get_node("Wanted")
	_net.player_joined.connect(_on_joined)
	_net.player_left.connect(_on_left)
	_net.player_vehicle.connect(_on_vehicle)
	_net.player_info.connect(_on_info)
	_net.joined_session.connect(_on_joined_session)
	_net.left_session.connect(_on_left_session)
	_wanted.level_changed.connect(func(l: int) -> void: _net.ask("wanted", {"level": l}))
	for id: int in _net.players:
		_add(id)


func _on_joined_session() -> void:
	for id: int in _net.players:
		_add(id)
	_net.ask("wanted", {"level": _wanted.level})
	if hud != null:
		var n: int = _net.players.size()
		hud.show_title(OnlineLines.arrived_title(), OnlineLines.arrived_sub(n))


func _on_left_session(reason: String) -> void:
	for id: int in remotes.keys():
		_remove(id)
	if hud != null and reason != "":
		hud.show_title(OnlineLines.lost_title(), reason)


func _on_joined(id: int) -> void:
	if remotes.has(id):
		return
	_add(id)
	if hud != null and OnlineState.online():
		hud.show_title(OnlineLines.joined(str(_net.players[id].get("name", ""))), OnlineLines.joined_sub(id))


func _on_left(id: int, info: Dictionary) -> void:
	_remove(id)
	if hud != null and OnlineState.online():
		hud.show_title(OnlineLines.left(str(info.get("name", ""))), OnlineLines.left_sub(id))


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
