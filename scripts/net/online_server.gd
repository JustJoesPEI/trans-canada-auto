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
## How many seconds a player can be silent before they're taken as gone: long
## enough for a slow laptop stuck building the town, or a window being dragged.
const SILENT_DROP := 30.0
## The biggest save a game may send (bytes of JSON).
const SAVE_MAX := 256 * 1024
## Players turned away for good: one a line, the start of their account's
## hash (as the log prints it on joining: "joined: Dana (id) [3fa9c2d1e0]"),
## then anything after a # as a note. Read again at each join.
const BANS_PATH := "user://bans.txt"
## Chat: the longest line, and how many lines in CHAT_WINDOW seconds.
const CHAT_MAX := 140
const CHAT_BURST := 5
const CHAT_WINDOW := 10.0
## Standing still this long (s) with the game up, and they're sent home:
## a slot is a slot.
const IDLE_KICK := 20.0 * 60.0
## Seconds between telling everyone the town's time (GameClock): a game's
## own clock drifts a second a day, so this is plenty.
const CLOCK_EVERY := 60.0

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
var _chat_times := {} ## id -> [msec of each recent line]
var _moved := {} ## id -> [last place, msec it was last somewhere new]
var _ping_t := 0.0
## Accounts changed since they were last written (id -> true), and the time
## since: written within SAVE_EVERY seconds, so the server being stopped for
## a new build (systemd just ends it) loses nobody's pay.
var _unsaved := {}
var _save_t := 0.0
const SAVE_EVERY := 0.25
## Kept in the account by the server only, never taken from a game's save:
## what they've spent, less what they've been paid for cars (car_money).
## The look is set by its own ask ("look"), not by the save.
## The house too (OnlineHouses): bought and sold only by asking here.
const SERVER_KEYS := ["money", "name", "spent", "look", "seen", "house"]
var _clock_t := 0.0
## The town kept between sessions: everyone's cars on the street (OnlineTown).
var town := OnlineTown.new()
## Seconds between looking for cars to tow (owners away TOW_AFTER).
const TOW_EVERY := 600.0
var _tow_t := 0.0
## What each player was seen doing, for believing their records
## (OnlineTown.believe): id -> [[msec, position, speed], ...], a sample
## every TRAIL_GAP ms, TRAIL_MS of them.
var _trail := {}
const TRAIL_GAP := 250
const TRAIL_MS := 360000
## The boards changed since they were last written.
var _boards_unsaved := false
## The town's houses: who owns which, the tax sales (OnlineHouses).
var houses := OnlineHouses.new()
var _houses_unsaved := false
## The week the listings were last sent for (they change every LIST_WEEK).
var _list_week := -1
## id -> {spot: msec of their last go}: a go a spot every RECORD_GAP ms.
var _last_go := {}
const RECORD_GAP := 2000


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(ACCOUNTS_DIR)
	houses.read()
	_read_town()
	town.read_boards()
	print("ONLINE the town: %d cars on the street, %d record boards, %d of %d houses owned, %d tax sales" % [
		town.cars.size(), town.boards.size(), houses.owned.size(), OnlineHouses.all().size(), houses.tax.size()])


## Everyone's cars on the street, from every account, the ones whose owner's
## been away too long towed first (OnlineTown). At start, and every TOW_EVERY.
func _read_town() -> void:
	var here := {}
	for id: int in players:
		here[_account_key(str(players[id]["token_hash"]))] = true
	var now := Time.get_unix_time_from_system()
	for f in DirAccess.get_files_at(ACCOUNTS_DIR):
		if not f.ends_with(".json"):
			continue
		var key := f.trim_suffix(".json")
		if here.has(key):
			continue
		var path := ACCOUNTS_DIR + "/" + f
		var json := JSON.new()
		if json.parse(FileAccess.get_file_as_string(path)) != OK or not json.data is Dictionary:
			continue
		var acct: Dictionary = json.data
		# (An account from before "seen" was kept: when its file was written.)
		var seen := float(acct.get("seen", FileAccess.get_modified_time(path)))
		# (The tax sale first: the cars in its driveway go with the house.)
		var taxed := houses.tax_if_away(key, acct, seen, now)
		if taxed:
			_houses_unsaved = true
			print("ONLINE tax sale: %s's house, away %d days" % [acct.get("name", "?"), int((now - seen) / 86400.0)])
		var towed := OnlineTown.tow_if_away(acct, seen, now)
		if towed:
			print("ONLINE towed: %s's cars, away %d days" % [acct.get("name", "?"), int((now - seen) / 86400.0)])
		if towed or taxed:
			acct["seen"] = seen
			_write_account(path, acct)
		var changes := town.set_owner(OnlineTown.oid(key), acct)
		_tell_town(changes)
		if houses.set_owner(key, acct):
			_houses_unsaved = true
	_tell_houses()


## Cars on the street new, moved or gone (OnlineTown.set_owner's answer),
## told to everyone here.
func _tell_town(changes: Array, but := 0) -> void:
	if (changes[0] as Array).is_empty() and (changes[1] as Array).is_empty():
		return
	for id: int in players:
		if id != but:
			OnlineState.net()._town_cars.rpc_id(id, "", changes[0], changes[1])


func peer_connected(id: int) -> void:
	_waiting[id] = Time.get_ticks_msec()


func peer_disconnected(id: int) -> void:
	_waiting.erase(id)
	if not players.has(id):
		return
	if accounts.has(id):
		accounts[id]["seen"] = Time.get_unix_time_from_system()
	_save_account(id)
	_unsaved.erase(id)
	var info: Dictionary = players[id]
	players.erase(id)
	accounts.erase(id)
	jobs.erase(id)
	_extras.erase(id)
	_earned.erase(id)
	_chat_times.erase(id)
	_moved.erase(id)
	_trail.erase(id)
	_last_go.erase(id)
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
		_refuse(id, "This server's on %s and your game's on %s. Whichever's older needs updating. The game sees to itself: quit, open it again, and it's the new one." % [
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
	if _banned(hashed):
		_refuse(id, "You're not welcome in this town any more. It happens; usually to somebody who earned it.")
		return
	var wanted_name := OnlineState.clean_name(str(info.get("name", "")))
	if not OnlineFilter.name_ok(wanted_name):
		_refuse(id, "That name won't go on a name tag here. Pick another one in Settings.")
		return
	for other: int in players:
		if players[other].get("token_hash", "") == hashed:
			_refuse(id, "You're already in town on another window.")
			return
	var look: Variant = info.get("look", {})
	var p := {
		"name": _unique_name(wanted_name),
		"look": look if _look_ok(look) else {},
		"vehicle": {},
		"wanted": 0,
		"token_hash": hashed,
		# Who they are to the town (OnlineTown.oid): whose cars on the street
		# are theirs, for the games (OnlineParked).
		"oid": OnlineTown.oid(_account_key(hashed)),
	}
	players[id] = p
	accounts[id] = _load_account(hashed)
	accounts[id]["name"] = p["name"]
	# The look: the account's, if it has one (a new computer is the same
	# you); if not, the one their game brought becomes the account's.
	if accounts[id].get("look") is Dictionary:
		p["look"] = PlayerLook.from_data(accounts[id]["look"])
	elif _look_ok(info.get("look_data")):
		accounts[id]["look"] = info["look_data"]
	_last_heard[id] = Time.get_ticks_msec()
	_moved[id] = [Vector3.INF, Time.get_ticks_msec()]
	print("ONLINE joined: %s (%d) [%s], %d here" % [p["name"], id, hashed.substr(0, 10), players.size()])
	var everyone := {}
	for k: int in players:
		everyone[k] = _public(players[k])
	# (Their last session's over: a car towed in it is free to get back,
	# ImpoundLot, as it is after starting the game again alone.)
	accounts[id]["session"] = int(accounts[id].get("session", 0)) + 1
	_unsaved[id] = true
	accounts[id]["seen"] = Time.get_unix_time_from_system()
	var mine := str(p["oid"])
	_tell_town(town.set_owner(mine, accounts[id]), id)
	OnlineState.net()._welcome.rpc_id(id, id, everyone, accounts[id])
	_send_clock(id)
	# Everyone's cars on the street; ours among them, which our game knows
	# as its own (the first argument).
	OnlineState.net()._town_cars.rpc_id(id, mine, town.list(), [])
	OnlineState.net()._town_boards.rpc_id(id, town.boards)
	if houses.set_owner(_account_key(hashed), accounts[id]):
		_tell_houses(id)
	OnlineState.net()._town_houses.rpc_id(id, houses.public(), houses.listed(Time.get_unix_time_from_system()))
	for k: int in players:
		if k != id:
			OnlineState.net()._joined.rpc_id(k, id, _public(p))


func state(id: int, pkt: PackedByteArray) -> void:
	if not players.has(id) or pkt.size() > 256:
		return
	OnlineState.net().states[id] = pkt
	var now := Time.get_ticks_msec()
	_last_heard[id] = now
	var at := OnlineState.position_of(pkt)
	var m: Array = _moved.get(id, [Vector3.INF, now])
	if at.is_finite() and ((m[0] as Vector3) == Vector3.INF or at.distance_to(m[0]) > 2.0):
		_moved[id] = [at, now]
	var vel := OnlineState.velocity_of(pkt)
	var trail: Array = _trail.get(id, [])
	if at.is_finite() and vel.is_finite() and (trail.is_empty() or now - int(trail[-1][0]) >= TRAIL_GAP):
		trail.append([now, at, vel.length()])
		while now - int(trail[0][0]) > TRAIL_MS:
			trail.pop_front()
		_trail[id] = trail


## A line of chat from player `id`: passed on to everyone (slurs starred),
## and kept in the server's log.
func chat(id: int, text: String) -> void:
	if not players.has(id):
		return
	var line := ""
	for ch in text.strip_edges():
		if ch.unicode_at(0) >= 32:
			line += ch
	line = line.substr(0, CHAT_MAX).strip_edges()
	if line == "":
		return
	var now := Time.get_ticks_msec()
	var times: Array = _chat_times.get(id, [])
	while not times.is_empty() and now - int(times[0]) > CHAT_WINDOW * 1000.0:
		times.pop_front()
	if times.size() >= CHAT_BURST:
		OnlineState.net()._told.rpc_id(id, "chat_slow", {})
		return
	times.append(now)
	_chat_times[id] = times
	line = OnlineFilter.for_everyone(line)
	print("ONLINE chat: %s [%s]: %s" % [players[id]["name"], str(players[id]["token_hash"]).substr(0, 10), line])
	for k: int in players:
		OnlineState.net()._chat_of.rpc_id(k, id, line)


## A game on the title screen asking how the town is (before joining).
func peek(id: int) -> void:
	_waiting.erase(id)
	OnlineState.net()._status.rpc_id(id, {"players": players.size(), "max": max_players, "protocol": OnlineState.PROTOCOL})
	get_tree().create_timer(1.0).timeout.connect(func() -> void:
		if not players.has(id):
			_hang_up(id))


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
				if (data as Dictionary).has("vehicles"):
					OnlineTown.check_spots(acct.get("vehicles", []), data["vehicles"], (_moved.get(id, [Vector3.INF]) as Array)[0])
				for k: String in (data as Dictionary):
					if not k in SERVER_KEYS:
						acct[k] = data[k]
				acct["seen"] = Time.get_unix_time_from_system()
				_unsaved[id] = true
				_tell_town(town.set_owner(OnlineTown.oid(_account_key(str(players[id]["token_hash"]))), acct))
		"wanted":
			set_info(id, "wanted", clampi(int(args.get("level", 0)), 0, 4))
		"record":
			_record(id, str(args.get("spot", "")), float(args.get("value", 0.0)), str(args.get("car", "")))
		"look":
			if _look_ok(args.get("look")) and _look_ok(args.get("data")):
				accounts[id]["look"] = args["data"]
				_unsaved[id] = true
				set_info(id, "look", args["look"])
		"house_buy":
			_house_buy(id, str(args.get("k", "")))
		"house_sell":
			_house_sell(id)
		"doing":
			# What they're at, for the others' word on where everyone is
			# (OnlineArrival): a SpudDash run, a fare, or nothing.
			var doing := str(args.get("what", ""))
			set_info(id, "doing", doing if doing in ["spuddash", "fare"] else "")
		_:
			OnlineJobs.ask(self, id, what, args)


## A go at a street challenge player `id`'s game says they had: on the
## town's board if the server believes it (OnlineTown.believe) and it's good
## enough, and everyone told.
func _record(id: int, spot: String, value: float, car: String) -> void:
	if not OnlineTown.spot_ok(spot):
		return
	var now := Time.get_ticks_msec()
	var last: Dictionary = _last_go.get(id, {})
	if now - int(last.get(spot, -RECORD_GAP)) < RECORD_GAP:
		return
	last[spot] = now
	_last_go[id] = last
	var why := OnlineTown.believe(spot, value, _trail.get(id, []), now)
	if why != "":
		print("ONLINE record not believed: %s at %s, %s" % [players[id]["name"], spot, why])
		return
	if town.put_on_board(spot, str(players[id]["oid"]), str(players[id]["name"]), value, car):
		_boards_unsaved = true
		for k: int in players:
			OnlineState.net()._town_board.rpc_id(k, spot, town.boards[spot])


## Player `id` buys house `k`, if they can (OnlineHouses.why_not_buy): the
## money taken, the house theirs, and everyone told. A tax sale's old owner
## is paid what it sold for, less the taxes owed, with a letter saying so.
func _house_buy(id: int, k: String) -> void:
	var key := _account_key(str(players[id]["token_hash"]))
	var acct: Dictionary = accounts[id]
	var now := Time.get_unix_time_from_system()
	var why := houses.why_not_buy(key, acct, k, now)
	if why != "":
		OnlineState.net()._told.rpc_id(id, "house", {"ok": false, "why": why, "k": k})
		return
	var got := houses.buy(key, acct, k, now)
	acct["spent"] = _spent(acct) + int(got["cost"])
	_unsaved[id] = true
	_houses_unsaved = true
	print("ONLINE house bought: %s, %s for $%d" % [players[id]["name"], OnlineHouses.address(k), int(got["cost"])])
	var was: Dictionary = got["tax"]
	if not was.is_empty():
		_pay_away(str(was.get("from", "")), OnlineHouses.tax_sale_pays(int(got["cost"])), {"kind": "tax_sale", "k": k,
			"sold": int(got["cost"]), "when": now})
	OnlineState.net()._told.rpc_id(id, "money", {"money": acct["money"]})
	OnlineState.net()._told.rpc_id(id, "house", {"ok": true, "k": k, "house": acct["house"], "cost": got["cost"]})
	_tell_houses()


func _house_sell(id: int) -> void:
	var key := _account_key(str(players[id]["token_hash"]))
	var acct: Dictionary = accounts[id]
	var h: Variant = acct.get("house", {})
	var k := str((h as Dictionary).get("k", "")) if h is Dictionary else ""
	var got := houses.sell(key, acct)
	if k == "":
		OnlineState.net()._told.rpc_id(id, "house", {"ok": false, "why": "You don't own a house to sell."})
		return
	_unsaved[id] = true
	_houses_unsaved = true
	print("ONLINE house sold back: %s, %s for $%d" % [players[id]["name"], OnlineHouses.address(k), got])
	OnlineState.net()._told.rpc_id(id, "money", {"money": acct["money"]})
	OnlineState.net()._told.rpc_id(id, "house", {"ok": true, "k": "", "sold": k, "got": got, "home": acct.get("home", "")})
	_tell_houses()


## Money for account `key`, here or away (a tax sale's old owner), with a
## letter in their account for when they're back.
func _pay_away(key: String, amount: int, letter: Dictionary) -> void:
	letter["paid"] = amount
	for id: int in players:
		if _account_key(str(players[id]["token_hash"])) == key:
			var letters: Array = accounts[id].get("letters", []) if accounts[id].get("letters") is Array else []
			letters.append(letter)
			accounts[id]["letters"] = letters
			pay(id, amount)
			return
	var path := ACCOUNTS_DIR + "/" + key + ".json"
	var json := JSON.new()
	if key == "" or json.parse(FileAccess.get_file_as_string(path)) != OK or not json.data is Dictionary:
		return
	var acct: Dictionary = json.data
	acct["money"] = int(acct.get("money", 0)) + amount
	var letters: Array = acct.get("letters", []) if acct.get("letters") is Array else []
	letters.append(letter)
	acct["letters"] = letters
	_write_account(path, acct)


## Everyone told who owns what and what's for sale (but `only`, if given:
## just them).
func _tell_houses(only := 0) -> void:
	var pub := houses.public()
	var now := Time.get_unix_time_from_system()
	var listed := houses.listed(now)
	_list_week = int(now / OnlineHouses.LIST_WEEK)
	for id: int in players:
		if only == 0 or id == only:
			OnlineState.net()._town_houses.rpc_id(id, pub, listed)


## Changes player `id`'s money by `amount` (spent when negative), if the
## server agrees, and tells them what they have now.
func _money(id: int, amount: int, why: String) -> void:
	var acct: Dictionary = accounts[id]
	var have := int(acct.get("money", 0))
	if amount < 0:
		acct["spent"] = _spent(acct) + mini(have, -amount)
		have = maxi(0, have + amount)
	elif amount > 0 and why.begins_with("sold:"):
		var got := _car_money(acct, why.trim_prefix("sold:"), amount)
		have += got
		amount -= got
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


## What a player's spent that selling a car can give back. An account from
## before this was kept starts with what its cars cost new.
static func _spent(acct: Dictionary) -> int:
	if acct.has("spent"):
		return int(acct["spent"])
	var sum := 0
	for v: Variant in (acct["vehicles"] if acct.get("vehicles") is Array else []):
		if v is Dictionary and CarModels.has_model(str(v.get("model", ""))):
			sum += CarModels.price(str(v["model"]))
	return sum


## Pay for selling owned car `vid`: how much of `amount` the server agrees
## to (a dear car is far over EARN_PER_MINUTE). It has to be one they own,
## for no more than half its price new, and never more in all than they've
## spent here; and it's sold once. The rest falls to the earn limit.
static func _car_money(acct: Dictionary, vid: String, amount: int) -> int:
	var cars: Array = acct["vehicles"] if acct.get("vehicles") is Array else []
	for i in cars.size():
		if not cars[i] is Dictionary or str(cars[i].get("id", "")) != vid:
			continue
		var model := str(cars[i].get("model", ""))
		if not CarModels.has_model(model):
			return 0
		var spent := _spent(acct)
		# (Rounded to the nearest $50, as UsedLot.sale_value is.)
		var ok := clampi(mini(roundi(CarModels.price(model) * UsedLot.RESALE / 50.0) * 50, spent), 0, amount)
		acct["spent"] = spent - ok
		cars.remove_at(i)
		return ok
	return 0


## Pays player `id` (no checks: the server's own decision), and tells them:
## the one answer to each _money (GameState counts them).
func pay(id: int, amount: int) -> void:
	if not accounts.has(id):
		return
	var acct: Dictionary = accounts[id]
	acct["money"] = maxi(0, int(acct.get("money", 0)) + amount)
	_unsaved[id] = true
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
	# Everyone's ping, every two seconds, for the list of who's here.
	_ping_t += 1.0 / OnlineState.SEND_RATE
	if _ping_t >= 2.0:
		_ping_t = 0.0
		var pings := {}
		var peer: ENetMultiplayerPeer = OnlineState.net()._peer
		for id: int in players:
			var pp := peer.get_peer(id) if peer != null else null
			pings[id] = int(pp.get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME)) if pp != null else -1
		for id: int in players:
			OnlineState.net()._pings.rpc_id(id, pings)
	# The town's clock, every CLOCK_EVERY seconds (GameClock): the server's
	# time is the town's.
	_clock_t += 1.0 / OnlineState.SEND_RATE
	if _clock_t >= CLOCK_EVERY:
		_clock_t = 0.0
		for id: int in players:
			_send_clock(id)
	# Standing still too long: sent home.
	for id: int in players.keys():
		if now - int((_moved.get(id, [null, now]) as Array)[1]) > IDLE_KICK * 1000.0:
			_moved[id] = [Vector3.INF, now]
			print("ONLINE idle: %s sent home" % players[id]["name"])
			OnlineState.net()._kicked.rpc_id(id, "You stood still for twenty minutes, so the town gave your spot to someone else. Come back any time.")
			var gone := id
			get_tree().create_timer(1.0).timeout.connect(func() -> void:
				_hang_up(gone))
	# The silent and the ones who never said hello.
	for id: int in players.keys():
		if now - int(_last_heard.get(id, now)) > SILENT_DROP * 1000.0:
			_hang_up(id)
	for id: int in _waiting.keys():
		if now - int(_waiting[id]) > 10000:
			_waiting.erase(id)
			_hang_up(id)
	# Cars on the street whose owners have been away too long, towed.
	_tow_t += 1.0 / OnlineState.SEND_RATE
	if _tow_t >= TOW_EVERY:
		_tow_t = 0.0
		_read_town()
	# Accounts written soon after they change, as well as when each player leaves.
	_save_t += 1.0 / OnlineState.SEND_RATE
	if _save_t >= SAVE_EVERY:
		_save_t = 0.0
		for id: int in _unsaved:
			_save_account(id)
		_unsaved.clear()
		if _boards_unsaved:
			_boards_unsaved = false
			town.write_boards()
		if _houses_unsaved:
			_houses_unsaved = false
			houses.write()
	# A new week's listings.
	if int(Time.get_unix_time_from_system() / OnlineHouses.LIST_WEEK) != _list_week and _list_week >= 0:
		_tell_houses()


func _notification(what: int) -> void:
	if what == NOTIFICATION_EXIT_TREE or what == NOTIFICATION_WM_CLOSE_REQUEST:
		for id: int in players:
			_save_account(id)


## Ends a game's connection, if it hasn't gone already.
func _hang_up(id: int) -> void:
	if OnlineState.net()._peer != null and id in multiplayer.get_peers():
		OnlineState.net()._peer.disconnect_peer(id)


## The server's time, which is the town's (GameClock.set_server_time).
func _send_clock(id: int) -> void:
	OnlineState.net()._told.rpc_id(id, "clock", {"unix": Time.get_unix_time_from_system()})


func _refuse(id: int, reason: String) -> void:
	print("ONLINE refused %d: %s" % [id, reason])
	OnlineState.net()._refused.rpc_id(id, reason)
	get_tree().create_timer(1.0).timeout.connect(func() -> void:
		_hang_up(id))


## True if an account's hash starts with a line of BANS_PATH.
func _banned(hashed: String) -> bool:
	if not FileAccess.file_exists(BANS_PATH):
		return false
	for line in FileAccess.get_file_as_string(BANS_PATH).split("\n"):
		var key := line.get_slice("#", 0).strip_edges().to_lower()
		if key.length() >= 8 and hashed.begins_with(key):
			return true
	return false


## The name, or with a number after it if someone here has it already.
func _unique_name(n: String) -> String:
	var taken := {}
	for k: int in players:
		taken[str(players[k]["name"]).to_lower()] = true
	if not taken.has(n.to_lower()):
		return n
	var i := 2
	while taken.has(("%s %d" % [n.substr(0, OnlineState.NAME_MAX - 3), i]).to_lower()):
		i += 1
	return "%s %d" % [n.substr(0, OnlineState.NAME_MAX - 3), i]


## What other players are told about a player (not their token).
static func _public(p: Dictionary) -> Dictionary:
	var out := p.duplicate()
	out.erase("token_hash")
	return out


## A look a game sent is something that could be one (a Dictionary, not
## too big); PlayerLook.from_data and HumanoidModel put the rest right.
static func _look_ok(look: Variant) -> bool:
	return look is Dictionary and not (look as Dictionary).is_empty() and var_to_bytes(look).size() < 8192


static func _build_name(v: String) -> String:
	return "a dev build" if v == "dev" else "v" + v


## The name an account's file goes by (a player's token's hash, cut short).
static func _account_key(hashed: String) -> String:
	return hashed.substr(0, 32)


func _account_path(hashed: String) -> String:
	return ACCOUNTS_DIR + "/" + _account_key(hashed) + ".json"


func _load_account(hashed: String) -> Dictionary:
	var path := _account_path(hashed)
	if FileAccess.file_exists(path):
		var json := JSON.new()
		if json.parse(FileAccess.get_file_as_string(path)) == OK and json.data is Dictionary:
			return json.data
		# Damaged: kept aside to put right by hand, not written over.
		push_warning("Account %s was damaged; kept as .damaged" % path)
		DirAccess.copy_absolute(ProjectSettings.globalize_path(path), ProjectSettings.globalize_path(path + ".damaged"))
	return {"money": START_MONEY, "version": 2} # (GameState.SAVE_VERSION)


func _save_account(id: int) -> void:
	if not players.has(id) or not accounts.has(id):
		return
	_write_account(_account_path(str(players[id]["token_hash"])), accounts[id])


## Writes an account whole: a .tmp swapped in, so a stop mid-write never
## leaves half of one.
static func _write_account(path: String, acct: Dictionary) -> void:
	var f := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if f == null:
		push_warning("Couldn't write account %s" % path)
		return
	f.store_string(JSON.stringify(acct, "\t"))
	f.close()
	DirAccess.rename_absolute(ProjectSettings.globalize_path(path + ".tmp"), ProjectSettings.globalize_path(path))
