extends Node
## Online play (autoload "Online"): the same script on the server and in
## every player's game, so the calls between them (RPCs) find each other at
## /root/Online.
##
## How it's split (docs/online.md): each player's own game runs their car,
## their body and the town round them (traffic, people, their own police
## chase) exactly as single player does, so driving online feels the same
## as driving alone. The server is the meeting place and the bank: it keeps
## who's here and what they look like, passes on where everyone is, and
## (OnlineServer) keeps each player's money and pays their jobs.
##
## A dedicated server is the game run headless with `-- --server`
## (scenes/server.tscn, tools/run_server.sh); a player joins from the menu's
## Play (the title menu). Twenty times a second each game sends where its player is
## (OnlineState), the server bundles everyone's latest and sends each
## player the others, and OnlineWorld draws them (OnlinePerson, OnlineCar).

signal joined_session ## connected and welcomed: playing online
signal join_failed(reason: String)
signal left_session(reason: String)
signal player_joined(id: int)
signal player_left(id: int, info: Dictionary)
## A player got into or out of a vehicle (their `vehicle` in players[id]).
signal player_vehicle(id: int)
## Something else others see about a player changed (their wanted level).
signal player_info(id: int)
## The cars on the street changed (town_cars).
signal town_changed
## A street challenge's board changed (town_boards), or all of them ("").
signal board_changed(spot: String)
## Who owns which house, or what's for sale, changed (town_houses).
signal houses_changed
## A line of chat (id 0: the game's own word, such as someone arriving).
signal chat(id: int, who: String, text: String)
## Everyone's ping came in (pings).
signal pings_heard
## How the town is, asked from the title (peek): {players, max} or {} if
## it didn't answer.
signal status_heard(status: Dictionary)

const PORT := OnlineState.PORT
const DEFAULT_HOST := OnlineState.DEFAULT_HOST
const MAX_PLAYERS := OnlineState.MAX_PLAYERS
const SEND_RATE := OnlineState.SEND_RATE
const PROTOCOL := OnlineState.PROTOCOL
## Where this machine keeps its player token (who it is to the server, for
## its money) and the last name and address used.
const SAVE_PATH := OnlineState.SAVE_PATH

## True on the dedicated server.
var is_server := false
## Everyone here but this machine's player: peer id -> {name, look,
## vehicle, wanted, ...}. On the server, everyone.
var players := {}
## Everyone's cars on the street, as the server keeps them (OnlineTown):
## key -> {k, o, n, m, p, pl, parts, x, y, z, yaw}; drawn near you by
## OnlineParked. my_oid: which of them are ours (OnlineTown.oid).
var town_cars := {}
var my_oid := ""
## The street challenges' boards, everyone's bests online (OnlineTown):
## spot id -> [{o, n, v, car, t}], best first (Activities.board).
var town_boards := {}
## The town's houses (OnlineHouses): k -> {o, n, since} for the owned ones,
## and k -> {price, tax} for the ones for sale now.
var town_houses := {}
var town_listed := {}
## This machine's peer id once welcomed (1 is the server), or 0.
var my_id := 0
## Each player's latest OnlineState, as sent (peer id -> PackedByteArray).
var states := {}
## When each player's latest state came in (msec, this machine's clock).
var state_times := {}
## The police chasing each player, as their game sends it (OnlinePolice):
## peer id -> [their clock, [key, model, livery, unit, pos, rot, vel, mode]...].
var extras := {}
## The server's side (on the server only).
var server: OnlineServer = null
## This player's name, as others see it.
var my_name := ""
## A token to use in place of this machine's (the test players, each their own).
var token_override := ""
## Each player's round trip to the server (ms), peer id -> ms (this one's too).
var pings := {}
## Names muted this session: their chat isn't shown.
var muted := {}
## The address joined (or peeked), as typed; "" for the town's own.
var address := ""

var _peer: ENetMultiplayerPeer = null
var _send_t := 0.0
var _welcomed := false
var _vehicle_sent: Dictionary = {}
var _extras_turn := false
var _extras_sent := false
var _peeking := false
## When an unanswered status question gives up (ms; ENet itself would wait
## about thirty seconds, with the title saying "Checking on the town..."
## all the while).
var _peek_until := 0
const PEEK_WAIT_MS := 5000
var _resolving := -1 ## the background name lookup under way, or -1
var _resolving_default := false ## that lookup is the town's own name (DEFAULT_IP if it fails)
var _port := PORT


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS # the menu pauses the game, not the town's company
	is_server = OS.get_cmdline_user_args().has("--server") or OS.has_feature("dedicated_server")
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_gone)
	var cfg := ConfigFile.new()
	cfg.load(SAVE_PATH)
	my_name = str(cfg.get_value("player", "name", ""))
	address = str(cfg.get_value("player", "address", ""))


## True while this game is playing online (connected and welcomed).
func online() -> bool:
	return _welcomed and not is_server


# --- the server ------------------------------------------------------------------------

## Starts the server listening. Returns an error code (OK when listening).
func host(port := PORT, max_players := MAX_PLAYERS) -> int:
	is_server = true
	_peer = ENetMultiplayerPeer.new()
	var err := _peer.create_server(port, max_players + 2) # (room to say "full" to the next two)
	if err != OK:
		return err
	multiplayer.multiplayer_peer = _peer
	server = OnlineServer.new()
	server.name = "Server"
	server.max_players = max_players
	add_child(server)
	print("ONLINE server listening on UDP %d for %d players (protocol %d, build %s), town clock %s" % [port, max_players, PROTOCOL, BuildInfo.VERSION, GameClock.clock_text(GameClock.hour())])
	return OK


## Left alone, ENet can drop a connection after five seconds without an
## answer, and a game can go quiet longer than that and be fine (a slow
## laptop building the town, its window being dragged). At least this long
## (ms), at both ends; the same as OnlineServer.SILENT_DROP.
const QUIET_MS := 30000


## The other way round, a server that's stopped is told from a game that was
## stuck: how long it's said nothing (it sends where everyone is twenty
## times a second, and the pings) while this game was running, a stuck frame counting for little.
const SERVER_QUIET_MS := 8000
var _server_quiet := 0
var _frame_at := 0


func _listen_for_server() -> void:
	var now := Time.get_ticks_msec()
	_server_quiet += mini(now - _frame_at, 250)
	_frame_at = now
	if _peer != null and _welcomed and not is_server and _server_quiet > SERVER_QUIET_MS:
		_on_server_gone()


func _be_patient(id: int) -> void:
	var p := _peer.get_peer(id) if _peer != null else null
	if p != null:
		p.set_timeout(0, QUIET_MS, QUIET_MS + 5000)


func _on_peer_connected(id: int) -> void:
	_be_patient(id)
	if is_server:
		server.peer_connected(id)


func _on_peer_disconnected(id: int) -> void:
	if is_server:
		server.peer_disconnected(id)
		return
	_drop_player(id)


# --- joining ---------------------------------------------------------------------------

## Connects to `address` (a host name or IP, with or without ":port").
## joined_session or join_failed follows.
func join(to: String, player_name: String) -> void:
	leave("")
	set_name_and_address(player_name, to)
	_connect()


## Keeps the name and the address for next time.
func set_name_and_address(player_name: String, to: String) -> void:
	my_name = clean_name(player_name)
	address = to.strip_edges()
	var cfg := ConfigFile.new()
	cfg.load(SAVE_PATH)
	cfg.set_value("player", "name", my_name)
	cfg.set_value("player", "address", address)
	cfg.save(SAVE_PATH)


## The server's name as a player would know it.
func host_label() -> String:
	return address.get_slice(":", 0) if address != "" else DEFAULT_HOST


## Asks the server how the town is without joining (the title's line):
## status_heard follows.
func peek() -> void:
	if online() or (not _peeking and (_peer != null or _resolving >= 0)):
		return # (joining, or in: not to be cut off for a status line)
	if _peeking:
		leave("") # (a question still out, maybe to another address: this one instead)
	_peeking = true
	_peek_until = Time.get_ticks_msec() + PEEK_WAIT_MS
	_connect()


## Finds the server's address (in the background: a name lookup can take
## seconds, and the game mustn't stop for it), then connects (_on_resolved).
func _connect() -> void:
	var host_name := address
	_port = PORT
	if host_name.contains(":"):
		_port = int(host_name.get_slice(":", 1))
		host_name = host_name.get_slice(":", 0)
	if host_name == "":
		host_name = DEFAULT_HOST
	if host_name.is_valid_ip_address():
		_open(host_name)
		return
	_resolving_default = host_name == DEFAULT_HOST
	_resolving = IP.resolve_hostname_queue_item(host_name, IP.TYPE_IPV4)


func _poll_resolve() -> void:
	match IP.get_resolve_item_status(_resolving):
		IP.RESOLVER_STATUS_WAITING:
			return
		IP.RESOLVER_STATUS_DONE:
			var ip := IP.get_resolve_item_address(_resolving)
			IP.erase_resolve_item(_resolving)
			_resolving = -1
			if ip != "":
				_open(ip)
				return
		_:
			IP.erase_resolve_item(_resolving)
			_resolving = -1
	if _resolving_default:
		_open(OnlineState.DEFAULT_IP) # (the town's own name didn't resolve: where it points)
		return
	_failed("Couldn't find %s. Check your internet, or the address in Settings." % host_label())


func _open(ip: String) -> void:
	_peer = ENetMultiplayerPeer.new()
	if _peer.create_client(ip, _port) != OK:
		_peer = null
		_failed("Couldn't reach %s." % host_label())
		return
	multiplayer.multiplayer_peer = _peer


func _failed(reason: String) -> void:
	if _peeking:
		_peeking = false
		status_heard.emit({})
	else:
		join_failed.emit(reason)


func _process(_delta: float) -> void:
	_listen_for_server()
	if _resolving >= 0:
		_poll_resolve()
	if _peeking and Time.get_ticks_msec() > _peek_until:
		leave("")
		status_heard.emit({})


## Leaves the session (with `reason` said to whoever's listening, or
## nothing for a quiet leave).
func leave(reason := "") -> void:
	var was := _welcomed
	_welcomed = false
	_peeking = false
	pings.clear()
	if _resolving >= 0:
		IP.erase_resolve_item(_resolving)
		_resolving = -1
	my_id = 0
	if _peer != null:
		_peer.close()
		_peer = null
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	for id: int in players.keys():
		_drop_player(id)
	players.clear()
	states.clear()
	state_times.clear()
	extras.clear()
	town_cars.clear()
	my_oid = ""
	town_changed.emit()
	town_boards.clear()
	board_changed.emit("")
	town_houses.clear()
	town_listed.clear()
	houses_changed.emit()
	_vehicle_sent = {}
	if was:
		OnlineAccount.left()
		left_session.emit(reason)


## The name and address used last time (for the join box).
func last_join() -> Dictionary:
	var cfg := ConfigFile.new()
	cfg.load(SAVE_PATH)
	return {"name": str(cfg.get_value("player", "name", "")), "address": str(cfg.get_value("player", "address", ""))}


## This machine's token: who it is to the server, so its money is its own
## next time. Made once, kept in SAVE_PATH.
func token() -> String:
	if token_override != "":
		return token_override
	var cfg := ConfigFile.new()
	cfg.load(SAVE_PATH)
	var t := str(cfg.get_value("player", "token", ""))
	if t.length() < 32:
		var c := Crypto.new()
		t = c.generate_random_bytes(24).hex_encode()
		cfg.set_value("player", "token", t)
		cfg.save(SAVE_PATH)
	return t


static func clean_name(n: String) -> String:
	return OnlineState.clean_name(n)


func _on_connected() -> void:
	if _peeking:
		_peek.rpc_id(1)
		return
	var look := PlayerLook.load_look()
	_hello.rpc_id(1, {
		"protocol": PROTOCOL,
		"build": BuildInfo.VERSION,
		"name": my_name,
		"look": look,
		"look_data": PlayerLook.to_data(look),
		"token": token(),
	})


func _on_connection_failed() -> void:
	if _peeking:
		leave("")
		status_heard.emit({})
		return
	leave("")
	join_failed.emit("Nobody answered. The server may be down, or the address is wrong.")


func _on_server_gone() -> void:
	if _peeking:
		leave("")
		return
	var was := _welcomed
	leave("The server hung up.")
	if not was:
		join_failed.emit("The server hung up.")


# --- calls from the players to the server ------------------------------------------------

@rpc("any_peer", "call_remote", "reliable")
func _hello(info: Dictionary) -> void:
	if is_server:
		server.hello(multiplayer.get_remote_sender_id(), info)


## How's the town? (The title's line, before joining.)
@rpc("any_peer", "call_remote", "reliable")
func _peek() -> void:
	if is_server:
		server.peek(multiplayer.get_remote_sender_id())


## A line of chat from this player.
@rpc("any_peer", "call_remote", "reliable")
func _chat(text: String) -> void:
	if is_server:
		server.chat(multiplayer.get_remote_sender_id(), text)


## Where this player is now (OnlineState), sent SEND_RATE times a second.
@rpc("any_peer", "call_remote", "unreliable_ordered", 1)
func _state(pkt: PackedByteArray) -> void:
	if is_server:
		server.state(multiplayer.get_remote_sender_id(), pkt)


## The police chasing this player, ten times a second while there are any
## (OnlinePolice.pack).
@rpc("any_peer", "call_remote", "unreliable_ordered", 2)
func _extras(pkt: Array) -> void:
	if is_server:
		server.extras(multiplayer.get_remote_sender_id(), pkt)


## Got into a vehicle ({model, paint, livery, unit, parts, seat}) or out ({}).
@rpc("any_peer", "call_remote", "reliable")
func _vehicle(desc: Dictionary) -> void:
	if is_server:
		server.vehicle(multiplayer.get_remote_sender_id(), desc)


## Asks the server for something on this player's account (OnlineServer.ask).
@rpc("any_peer", "call_remote", "reliable")
func _ask(what: String, args: Dictionary) -> void:
	if is_server:
		server.ask(multiplayer.get_remote_sender_id(), what, args)


# --- calls from the server to the players ------------------------------------------------

## Welcome: who you are, and everyone already here.
@rpc("authority", "call_remote", "reliable")
func _welcome(id: int, everyone: Dictionary, account: Dictionary) -> void:
	_server_quiet = 0
	my_id = id
	_welcomed = true
	players.clear()
	for k: int in everyone:
		if k != id:
			players[k] = everyone[k]
		else:
			my_name = str(everyone[k].get("name", my_name)) # (with a number, if the name was taken)
	_vehicle_sent = {}
	OnlineAccount.welcome(account)
	joined_session.emit()
	for k: int in players:
		player_joined.emit(k)


## Cars on the street: all of them (with `me`, who we are to the town) on
## joining, then the ones new, moved (`changed`) and gone as they change.
@rpc("authority", "call_remote", "reliable")
func _town_cars(me: String, changed: Array, gone: Array) -> void:
	if me != "":
		my_oid = me
		town_cars.clear()
	for e: Variant in changed:
		if e is Dictionary and (e as Dictionary).has("k"):
			town_cars[str(e["k"])] = e
	for k: Variant in gone:
		town_cars.erase(str(k))
	town_changed.emit()


## Every board, on joining.
@rpc("authority", "call_remote", "reliable")
func _town_boards(all: Dictionary) -> void:
	town_boards = {}
	for spot: Variant in all:
		if all[spot] is Array:
			town_boards[str(spot)] = all[spot]
	board_changed.emit("")


## One board, as it is now.
@rpc("authority", "call_remote", "reliable")
func _town_board(spot: String, rows: Array) -> void:
	town_boards[spot] = rows
	board_changed.emit(spot)


## The houses: every owned one, and the ones for sale (the whole lot each
## time: it's small).
@rpc("authority", "call_remote", "reliable")
func _town_houses(owned: Dictionary, listed: Dictionary) -> void:
	town_houses = owned
	town_listed = listed
	houses_changed.emit()


## Turned away (a different build, or full).
@rpc("authority", "call_remote", "reliable")
func _refused(reason: String) -> void:
	leave("")
	join_failed.emit(reason)


@rpc("authority", "call_remote", "reliable")
func _joined(id: int, info: Dictionary) -> void:
	if id == my_id:
		return
	players[id] = info
	player_joined.emit(id)


@rpc("authority", "call_remote", "reliable")
func _left(id: int) -> void:
	_drop_player(id)


@rpc("authority", "call_remote", "reliable")
func _vehicle_of(id: int, desc: Dictionary) -> void:
	if players.has(id):
		players[id]["vehicle"] = desc
		player_vehicle.emit(id)


## Something about a player others see changed (their wanted level...).
@rpc("authority", "call_remote", "reliable")
func _info_of(id: int, key: String, value: Variant) -> void:
	if players.has(id):
		players[id][key] = value
		if key == "vehicle":
			player_vehicle.emit(id)
		else:
			player_info.emit(id)


## Everyone's latest place, bundled: [id, state, id, state...].
@rpc("authority", "call_remote", "unreliable_ordered", 1)
func _states(bundle: Array) -> void:
	_server_quiet = 0
	var now := Time.get_ticks_msec()
	for i in range(0, bundle.size() - 1, 2):
		var id := int(bundle[i])
		if id == my_id or not players.has(id):
			continue
		states[id] = bundle[i + 1]
		state_times[id] = now


## The police chasing each player, bundled: [id, extras, id, extras...].
@rpc("authority", "call_remote", "unreliable_ordered", 2)
func _extras_of(bundle: Array) -> void:
	for i in range(0, bundle.size() - 1, 2):
		var id := int(bundle[i])
		if id != my_id and players.has(id) and bundle[i + 1] is Array:
			extras[id] = bundle[i + 1]


## The answer to a peek.
@rpc("authority", "call_remote", "reliable")
func _status(status: Dictionary) -> void:
	if _peeking:
		leave("")
		status_heard.emit(status)


## A line of chat from someone (this player's own too, as everyone saw it).
@rpc("authority", "call_remote", "reliable")
func _chat_of(id: int, text: String) -> void:
	var who := my_name if id == my_id else str(players.get(id, {}).get("name", ""))
	if who == "" or muted.has(who.to_lower()):
		return
	chat.emit(id, who, text)


## Everyone's ping (ms).
@rpc("authority", "call_remote", "unreliable")
func _pings(all: Dictionary) -> void:
	_server_quiet = 0
	pings = all
	pings_heard.emit()


## Sent home by the server (stood still too long), with why.
@rpc("authority", "call_remote", "reliable")
func _kicked(reason: String) -> void:
	leave(reason)


## The answer to an _ask, or news about this player's account.
@rpc("authority", "call_remote", "reliable")
func _told(what: String, args: Dictionary) -> void:
	OnlineAccount.told(what, args)


func _drop_player(id: int) -> void:
	if not players.has(id):
		return
	var info: Dictionary = players[id]
	players.erase(id)
	states.erase(id)
	state_times.erase(id)
	extras.erase(id)
	player_left.emit(id, info)


# --- this player's side ------------------------------------------------------------------

## Asks the server for something on this player's account.
func ask(what: String, args := {}) -> void:
	if online():
		_ask.rpc_id(1, what, args)


## Our look changed (the wardrobe, the creator): kept in the account and
## shown to everyone (PlayerLook.save_look). The look as HumanoidModel
## takes it, and its saved form for the account.
func send_look(look: Dictionary) -> void:
	ask("look", {"look": look, "data": PlayerLook.to_data(look)})


## Says something to everyone in town.
func say(text: String) -> void:
	if online() and text.strip_edges() != "":
		_chat.rpc_id(1, text.substr(0, OnlineServer.CHAT_MAX))


## Mutes (or unmutes) a player's chat, by name, for this session.
func set_muted(who: String, on: bool) -> void:
	if on:
		muted[who.to_lower()] = true
	else:
		muted.erase(who.to_lower())


## Tells the server something about this player that others see.
func say_vehicle(desc: Dictionary) -> void:
	if online() and desc != _vehicle_sent:
		_vehicle_sent = desc.duplicate()
		_vehicle.rpc_id(1, desc)


func _physics_process(delta: float) -> void:
	if is_server or not _welcomed:
		return
	_send_t += delta
	if _send_t < 1.0 / SEND_RATE:
		return
	_send_t = fmod(_send_t, 1.0 / SEND_RATE)
	var scene := get_tree().current_scene
	var p := scene.get("player") as PlayerController if scene != null else null
	if p == null or not p.is_inside_tree():
		return
	say_vehicle(OnlineState.vehicle_desc(p))
	_state.rpc_id(1, OnlineState.pack(p))
	# The police after us, every other send, while there are any near.
	_extras_turn = not _extras_turn
	if _extras_turn:
		var police := OnlinePolice.pack(get_tree(), p)
		if not police.is_empty() or _extras_sent:
			_extras.rpc_id(1, police)
		_extras_sent = not police.is_empty()
