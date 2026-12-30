class_name OnlineServer
extends Node
## The dedicated server's side of Online (docs/online.md): who's here, what
## they look like and what they're in, everyone's latest place passed on to
## everyone else SEND_RATE times a second, and each player's account (their
## money and their save, kept here so a player's money is the server's word,
## not their own game's).
##
## Accounts are kept in user://accounts/, one JSON file per player, named
## by a hash of the token their game sends (Online.token), never the token
## itself.

const ACCOUNTS_DIR := "user://accounts"
## The most a player can be paid in a minute outside a job the server has
## checked (OnlineJobs): enough for anything honest the game pays (a run of
## jobs, a car sold), not for a cheat's million.
const EARN_PER_MINUTE := 4000
## Money a new online player starts with.
const START_MONEY := 500
## How many seconds a player can be silent before they're taken as gone.
const SILENT_DROP := 15.0
## The biggest save a game may send (bytes of JSON).
const SAVE_MAX := 256 * 1024

var max_players := OnlineState.MAX_PLAYERS
## Peers who've said hello: id -> {name, look, vehicle, wanted, token_hash}.
var players := {}
## Their accounts (the saved Dictionary, with "money"), by peer id.
var accounts := {}
## Jobs under way and just done, by peer id: token -> what OnlineJobs keeps.
var jobs := {}
## Money paid outside checked jobs in the last minute: id -> [[msec, amount]...].
var _earned := {}
var _send_t := 0.0
var _extras := {} ## peer id -> their latest police (Online._extras)
var _extras_turn := false
var _last_heard := {}
var _waiting := {} ## peers connected but not said hello yet: id -> msec


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(ACCOUNTS_DIR)


func peer_connected(id: int) -> void:
	_waiting[id] = Time.get_ticks_msec()


func peer_disconnected(id: int) -> void:
	_waiting.erase(id)
	if not players.has(id):
		return
	_save_account(id)
	var info: Dictionary = players[id]
	players.erase(id)
	accounts.erase(id)
	jobs.erase(id)
	_extras.erase(id)
	_earned.erase(id)
	_last_heard.erase(id)
	print("ONLINE left: %s (%d), %d here" % [info.get("name", "?"), id, players.size()])
	OnlineState.net()._left.rpc(id)


func hello(id: int, info: Dictionary) -> void:
	_waiting.erase(id)
	if players.has(id):
		return
	# Only the online code has to match (OnlineState.PROTOCOL): a new build
	# that changes a car's handling or a sign can play with the last one.
	if int(info.get("protocol", -1)) != OnlineState.PROTOCOL:
		_refuse(id, "This server's on %s and your game's on %s. Whichever's older needs updating; the itch app does the game for you." % [
			_build_name(BuildInfo.VERSION), _build_name(str(info.get("build", "?")))])
		return
	if players.size() >= max_players:
		_refuse(id, "The town's full: %d out of %d. Try again in a bit; somebody always leaves for supper." % [players.size(), max_players])
		return
	var token := str(info.get("token", ""))
	if token.length() < 32 or token.length() > 128:
		_refuse(id, "Your game didn't say who it is. Restart it and try again.")
		return
	var hashed := token.sha256_text()
	for other: int in players:
		if players[other].get("token_hash", "") == hashed:
			_refuse(id, "You're already in town on another window.")
			return
	var look: Variant = info.get("look", {})
	var p := {
		"name": OnlineState.clean_name(str(info.get("name", ""))),
		"look": look if look is Dictionary and var_to_bytes(look).size() < 8192 else {},
		"vehicle": {},
		"wanted": 0,
		"token_hash": hashed,
	}
	players[id] = p
	accounts[id] = _load_account(hashed)
	accounts[id]["name"] = p["name"]
	_last_heard[id] = Time.get_ticks_msec()
	print("ONLINE joined: %s (%d), %d here" % [p["name"], id, players.size()])
	var everyone := {}
	for k: int in players:
		everyone[k] = _public(players[k])
	OnlineState.net()._welcome.rpc_id(id, id, everyone, accounts[id])
	for k: int in players:
		if k != id:
			OnlineState.net()._joined.rpc_id(k, id, _public(p))


func state(id: int, pkt: PackedByteArray) -> void:
	if not players.has(id) or pkt.size() > 256:
		return
	OnlineState.net().states[id] = pkt
	_last_heard[id] = Time.get_ticks_msec()


func extras(id: int, pkt: Array) -> void:
	if not players.has(id) or var_to_bytes(pkt).size() > 4096:
		return
	_extras[id] = pkt


func vehicle(id: int, desc: Dictionary) -> void:
	if not players.has(id) or var_to_bytes(desc).size() > 2048:
		return
	players[id]["vehicle"] = desc
	for k: int in players:
		if k != id:
			OnlineState.net()._vehicle_of.rpc_id(k, id, desc)


## Sets something about player `id` that everyone sees, and tells them.
func set_info(id: int, key: String, value: Variant) -> void:
	if not players.has(id):
		return
	players[id][key] = value
	for k: int in players:
		if k != id:
			OnlineState.net()._info_of.rpc_id(k, id, key, value)


## Something a player's game asks of their account.
func ask(id: int, what: String, args: Dictionary) -> void:
	if not players.has(id):
		return
	match what:
		"money":
			_money(id, int(args.get("amount", 0)), str(args.get("why", "")))
		"save":
			var data: Variant = args.get("data", {})
			if data is Dictionary and JSON.stringify(data).length() <= SAVE_MAX:
				var acct: Dictionary = accounts[id]
				for k: String in (data as Dictionary):
					if k != "money" and k != "name":
						acct[k] = data[k]
		"wanted":
			set_info(id, "wanted", clampi(int(args.get("level", 0)), 0, 4))
		_:
			OnlineJobs.ask(self, id, what, args)


## Changes player `id`'s money by `amount` (spent when negative), if the
## server agrees, and tells them what they have now.
func _money(id: int, amount: int, why: String) -> void:
	var acct: Dictionary = accounts[id]
	var have := int(acct.get("money", 0))
	if amount < 0:
		have = maxi(0, have + amount)
	elif amount > 0 and why.begins_with("job:"):
		# A job the server's been told about: paid if the run checks out;
		# anything over goes to the earn limit below.
		var ok := OnlineJobs.claim(self, id, why.trim_prefix("job:"), amount)
		if ok > 0:
			have += ok
			amount -= ok
	if amount > 0:
		var now := Time.get_ticks_msec()
		var list: Array = _earned.get(id, [])
		while not list.is_empty() and now - int(list[0][0]) > 60000:
			list.pop_front()
		var recent := 0
		for e: Array in list:
			recent += int(e[1])
		var allowed := clampi(EARN_PER_MINUTE - recent, 0, amount)
		if allowed < amount:
			print("ONLINE %s asked for $%d (%s), over the minute's limit: paid $%d" % [players[id]["name"], amount, why, allowed])
		list.append([now, allowed])
		_earned[id] = list
		have += allowed
	pay(id, have - int(acct.get("money", 0)))


## Pays player `id` (no checks: the server's own decision), and tells them.
func pay(id: int, amount: int) -> void:
	if not accounts.has(id):
		return
	var acct: Dictionary = accounts[id]
	acct["money"] = maxi(0, int(acct.get("money", 0)) + amount)
	OnlineState.net()._told.rpc_id(id, "money", {"money": acct["money"]})


func _physics_process(delta: float) -> void:
	_send_t += delta
	if _send_t < 1.0 / OnlineState.SEND_RATE:
		return
	_send_t = fmod(_send_t, 1.0 / OnlineState.SEND_RATE)
	var now := Time.get_ticks_msec()
	# Everyone's latest, to everyone (16 players: about 1 KB each a send).
	var bundle: Array = []
	for id: int in players:
		if OnlineState.net().states.has(id):
			bundle.append(id)
			bundle.append(OnlineState.net().states[id])
	if not bundle.is_empty():
		for id: int in players:
			OnlineState.net()._states.rpc_id(id, bundle)
	# The police chasing anyone, every other send (they're sent at that rate).
	_extras_turn = not _extras_turn
	if _extras_turn and not _extras.is_empty():
		var police: Array = []
		for id: int in _extras.keys():
			if not players.has(id):
				_extras.erase(id)
				continue
			police.append(id)
			police.append(_extras[id])
			if (_extras[id] as Array).is_empty():
				_extras.erase(id) # (said once that there are none now)
		for id: int in players:
			OnlineState.net()._extras_of.rpc_id(id, police)
	# The silent and the ones who never said hello.
	for id: int in players.keys():
		if now - int(_last_heard.get(id, now)) > SILENT_DROP * 1000.0:
			OnlineState.net()._peer.disconnect_peer(id)
	for id: int in _waiting.keys():
		if now - int(_waiting[id]) > 10000:
			_waiting.erase(id)
			OnlineState.net()._peer.disconnect_peer(id)
	# Accounts written now and then, as well as when each player leaves.
	if Engine.get_physics_frames() % (60 * 60) == 0:
		for id: int in players:
			_save_account(id)


func _notification(what: int) -> void:
	if what == NOTIFICATION_EXIT_TREE or what == NOTIFICATION_WM_CLOSE_REQUEST:
		for id: int in players:
			_save_account(id)


func _refuse(id: int, reason: String) -> void:
	print("ONLINE refused %d: %s" % [id, reason])
	OnlineState.net()._refused.rpc_id(id, reason)
	get_tree().create_timer(1.0).timeout.connect(func() -> void:
		if OnlineState.net()._peer != null:
			OnlineState.net()._peer.disconnect_peer(id))


## What other players are told about a player (not their token).
static func _public(p: Dictionary) -> Dictionary:
	var out := p.duplicate()
	out.erase("token_hash")
	return out


static func _build_name(v: String) -> String:
	return "a dev build" if v == "dev" else "v" + v


func _account_path(hashed: String) -> String:
	return ACCOUNTS_DIR + "/" + hashed.substr(0, 32) + ".json"


func _load_account(hashed: String) -> Dictionary:
	var path := _account_path(hashed)
	if FileAccess.file_exists(path):
		var json := JSON.new()
		if json.parse(FileAccess.get_file_as_string(path)) == OK and json.data is Dictionary:
			return json.data
	return {"money": START_MONEY, "version": 2} # (GameState.SAVE_VERSION)


func _save_account(id: int) -> void:
	if not players.has(id) or not accounts.has(id):
		return
	var path := _account_path(str(players[id]["token_hash"]))
	var f := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if f == null:
		push_warning("Couldn't write account %s" % path)
		return
	f.store_string(JSON.stringify(accounts[id], "\t"))
	f.close()
	DirAccess.rename_absolute(ProjectSettings.globalize_path(path + ".tmp"), ProjectSettings.globalize_path(path))
