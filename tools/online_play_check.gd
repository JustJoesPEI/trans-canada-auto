extends SceneTree
## Plays the online base game (OnlineFeatures, docs/online.md) through a
## real server on this machine, the way a player would meet it: someone
## coming back to town with money, a car on the street and a home. (What's
## sent between the games is tools/net_check.gd; each feature on its own,
## alone, is its own check. This is the features online.)
##
##   godot --headless --fixed-fps 60 --path . --script res://tools/online_play_check.gd -- [--port=24695] [--only=back,spud...]
##
##   back      coming in, your car's where you left it and you start at home
##   look      coming in on a computer with another look: you're as your
##             account has you; a change of clothes goes to the account
##   records   the town's boards have other players' bests on them; a go the
##             server saw is put on, one it didn't see is left off
##   challenge a drive through a speed display: clocked, and on the town's board
##   town      a car someone left on the street while they're away is there,
##             locked; one left by someone away three days was towed; ours
##             is the server's to tell; a save can't move a car across town
##   overlap   someone else in the same car on the same spot as yours: yours
##             isn't thrown, and drives off
##   waits     left across town and come back to, your car's still on the street
##   parked    someone gets out of their car: it stays where they left it
##   quiet     our game stuck for a while: we're still in town after
##   spud      a SpudDash run off the phone, paid by the server to the dollar
##   many      a dozen runs in a row are all still checked and paid
##   fare      a ride given in the middle of a run pays, and the GPS goes
##             back to the run after
##   receipt   pay and a tip close together print as that, nothing else
##   ervins    paint, a plate, a marker
##   places    a parkade pass, made home; a car stored there
##   sell      a dear car sells for all it says it does
##   climb     the phone opened while getting in: the car drives after
##   caught    caught with the phone out: the fine, the station, and the
##             car isn't left locked
##   impound   a car towed last session is free this one
##   kept      the server stopped (as a new build does): nothing's lost
##   dropped   the server gone with the map open: the title, nothing over it
##
## One "PLAY" line per check; fails (exit code 1) if any fails.

const TOKEN := "0123456789abcdef0123456789abcdef-online-play-check"
const START := 200000

var _main: Node
var _world: WorldBuilder
var _player: PlayerController
var _eco: Economy
var _gs: Node
var _on: Node
var _menu: Node
var _pids: Array[int] = []
var _fail := false
var _only: PackedStringArray = []
var _host := ""
var _log := ""
## This machine's own character.json, put back at the end (the check
## writes over it, as coming in with an account's look does).
var _own_look: Variant = null
## The town's records file as it was before the check (put back after).
var _own_records: Variant = null
var _own_houses: Variant = null
var _away_house := ""
var _tax_house := ""
var _gone_house := ""
## The made-up players' account files ("away", "gone"), and where Away's car is.
var _others := {}
var _away_at := Vector3.ZERO


func _initialize() -> void:
	_run.call_deferred()


func _check(name: String, ok: bool, detail: String) -> void:
	print("PLAY %-8s %s  %s" % [name, "ok" if ok else "FAIL", detail])
	_fail = _fail or not ok


func _want(name: String) -> bool:
	return _only.is_empty() or _only.has(name)


## Waits by the wall clock (the server's on it; this runs faster than real).
func _real(secs: float) -> void:
	var until := Time.get_ticks_msec() + int(secs * 1000.0)
	while Time.get_ticks_msec() < until:
		await physics_frame


func _until(what: Callable, secs: float) -> bool:
	var end := Time.get_ticks_msec() + int(secs * 1000.0)
	while not bool(what.call()):
		if Time.get_ticks_msec() > end:
			return false
		await physics_frame
	return true


func _account_path() -> String:
	return "user://accounts/%s.json" % TOKEN.sha256_text().substr(0, 32)


func _account() -> Dictionary:
	var j: Variant = JSON.parse_string(FileAccess.get_file_as_string(_account_path()))
	return j if j is Dictionary else {}


func _serve(port: int) -> int:
	var pid := OS.create_process(OS.get_executable_path(), ["--headless", "--log-file", _log, "--path", ProjectSettings.globalize_path("res://"),
		"res://scenes/net/server.tscn", "--", "--server", "--port=%d" % port])
	_pids.append(pid)
	return pid


func _run() -> void:
	_gs = root.get_node("GameState")
	_on = root.get_node("Online")
	_menu = root.get_node("TitleMenu")
	var port := 24695
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--port="):
			port = int(a.trim_prefix("--port="))
		elif a.begins_with("--only="):
			_only = a.trim_prefix("--only=").split(",")
	_host = "127.0.0.1:%d" % port
	_log = ProjectSettings.globalize_path("user://online_play_server.log")
	TrafficManager.autostart = false
	PedestrianManager.autostart = false
	_main = load("res://scenes/main.tscn").instantiate()
	root.add_child(_main)
	current_scene = _main
	await process_frame
	_world = _main.get_node("World")
	if not _world.is_built:
		await _world.built
	for i in 30:
		await process_frame
	_player = _main.get("player")
	_eco = Economy.find(self)
	_gs.reset_save()
	if FileAccess.file_exists(PlayerLook.SAVE_PATH):
		_own_look = FileAccess.get_file_as_string(PlayerLook.SAVE_PATH)
	# This computer's look: the plain default. The account's: someone else.
	PlayerLook.save_look(PlayerLook.default_look())
	var theirs := PlayerLook.default_look()
	theirs["skin"] = PlayerLook.SKINS[6]
	theirs["hair_style"] = 5
	theirs["body"] = "woman"

	# The account they left with last time: a car on the street outside the
	# Queen Parkade, their pass there made home, one towed.
	var start := _world.get_spawn()
	var q := Properties.desk_point(_world, "queen_parkade")
	var curb := Properties.find(self).curb_spot(q)
	DirAccess.make_dir_recursive_absolute("user://accounts")
	var f := FileAccess.open(_account_path(), FileAccess.WRITE)
	f.store_string(JSON.stringify({"version": 2, "money": START, "name": "Checker", "session": 3, "look": PlayerLook.to_data(theirs), "properties": ["queen_parkade"], "home": "queen_parkade",
		"impounded": [{"model": "pony_gt", "paint": "aa2211", "owner": "local", "session": 3, "parts": []}],
		"vehicles": [{"id": "v1", "model": "civique", "paint": "3366aa", "mods": {"paid": 24000}, "stored": "",
			"parked": {"x": curb.origin.x, "y": curb.origin.y - 0.3, "z": curb.origin.z, "yaw": curb.basis.get_euler().y}}]}))
	f.close()
	# Two players who aren't on: one left a car on the street near ours an
	# hour ago, the other four days ago.
	var now := Time.get_unix_time_from_system()
	var ahead := curb.origin + curb.basis.z * 7.0
	_others = {"away": "user://accounts/%s.json" % "away".sha256_text().substr(0, 32),
		"gone": "user://accounts/%s.json" % "gone".sha256_text().substr(0, 32),
		"moved": "user://accounts/%s.json" % "moved".sha256_text().substr(0, 32)}
	# Houses: Away owns one; Moved, away two months and more, owned another,
	# which goes to a tax sale.
	var keys: Array = OnlineHouses.all().keys()
	keys = keys.filter(func(x: String) -> bool: return not OnlineHouses.drive(x).is_empty())
	keys.sort_custom(func(x: String, y: String) -> bool: return OnlineHouses.price(x) < OnlineHouses.price(y) or (OnlineHouses.price(x) == OnlineHouses.price(y) and x < y))
	_tax_house = str(keys[0])
	_away_house = str(keys[1])
	_gone_house = str(keys[2])
	for who: String in _others:
		var g := FileAccess.open(_others[who], FileAccess.WRITE)
		var acct := {"version": 2, "money": 100, "name": who.capitalize(), "session": 2,
			"seen": now - {"away": 3600.0, "gone": 4 * 86400.0, "moved": 61 * 86400.0}[who],
			"vehicles": [] if who == "moved" else [{"id": "a1", "model": "pony_gt", "paint": "227744", "plate": "AWAY 01", "stored": "", "mods": {},
				"parked": {"x": ahead.x, "y": ahead.y, "z": ahead.z, "yaw": curb.basis.get_euler().y}}]}
		if who == "away":
			acct["house"] = {"k": _away_house, "paid": 100000, "since": now - 30 * 86400.0}
		# Gone and Moved each left a car in their driveway: Gone's stays
		# (nobody tows you off your own driveway), Moved's goes with the
		# house to the tax sale.
		var own := {"gone": _gone_house, "moved": _tax_house}
		if own.has(who):
			acct["house"] = {"k": own[who], "paid": 150000, "since": now - 400 * 86400.0}
			var sp: Array = OnlineHouses.drive(own[who])[0]
			(acct["vehicles"] as Array).append({"id": "d1", "model": "filly", "paint": "884422", "plate": "DRIVE 1", "stored": "", "mods": {},
				"parked": {"x": sp[0], "y": _world.terrain.h2(Vector2(sp[0], sp[1])) + 0.3, "z": sp[1], "yaw": sp[2]}})
		g.store_string(JSON.stringify(acct))
		g.close()
	if FileAccess.file_exists(OnlineHouses.HOUSES_PATH):
		_own_houses = FileAccess.get_file_as_string(OnlineHouses.HOUSES_PATH)
		DirAccess.remove_absolute(ProjectSettings.globalize_path(OnlineHouses.HOUSES_PATH))
	_away_at = ahead
	# The town's boards: Away holds the speed display by the university.
	if FileAccess.file_exists(OnlineTown.RECORDS_PATH):
		_own_records = FileAccess.get_file_as_string(OnlineTown.RECORDS_PATH)
	DirAccess.make_dir_recursive_absolute(OnlineTown.TOWN_DIR)
	var rf := FileAccess.open(OnlineTown.RECORDS_PATH, FileAccess.WRITE)
	rf.store_string(JSON.stringify({"trap_university": [{"o": OnlineTown.oid("away".sha256_text().substr(0, 32)), "n": "Away", "v": 140.0, "car": "Fjord Pony GT", "t": 0}]}))
	rf.close()
	_serve(port)
	await _real(2.0)
	# Another player, in a Filly exactly where ours is waiting.
	var filly: Car = null
	for c: Car in _main.get("cars"):
		if c.model_id == "filly" and c.owner_id == "local":
			filly = c
			break
	var at := filly.global_position
	var bot := OS.create_process(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"), "--script", "res://tools/net_bot.gd", "--",
		"--host=" + _host, "--name=Neighbour", "--model=filly", "--x=%f" % at.x, "--y=%f" % at.y, "--z=%f" % at.z,
		"--yaw=%f" % filly.global_basis.get_euler().y, "--park", "--out_at=30", "--secs=600"])
	_pids.append(bot)

	if not await _join():
		_finish()
		return
	await _real(1.0)
	if _want("back"):
		var mine := _eco.owned_cars.car_for("v1")
		_check("back", mine != null and mine.global_position.distance_to(curb.origin) < 2.0 and _player.global_position.distance_to(_world.get_spawn().origin) < 3.0
			and _world.get_spawn().origin.distance_to(start.origin) > 50.0,
			"your car %s; you're %.0f m from home" % ["%.1f m from where you left it" % mine.global_position.distance_to(curb.origin) if mine != null else "ISN'T IN TOWN", _player.global_position.distance_to(_world.get_spawn().origin)])
	if _want("look"):
		await _look(theirs)
	if _want("town"):
		await _town()
	if _want("records"):
		await _records()
	if _want("challenge"):
		await _challenge()
	if _want("houses"):
		await _houses()
	if _want("impound"):
		var lot := ImpoundLot.find(self)
		_check("impound", lot.fee_now() == 0, "a car towed last time costs $%d to get back" % lot.fee_now())
	if _want("overlap") or _want("parked") or _want("waits"):
		await _overlap(filly, at)
	if _want("quiet"):
		await _quiet()
	if _want("spud"):
		await _spud()
	if _want("fare"):
		await _fare()
	if _want("receipt"):
		await _receipt()
	if _want("ervins"):
		await _ervins()
	if _want("places"):
		await _places()
	if _want("many"):
		await _many()
	if _want("sell"):
		await _sell()
	if _want("climb"):
		await _climb(filly)
	if _want("caught"):
		await _caught(filly)
	if _want("kept"):
		await _kept(port)
	if _want("dropped"):
		await _dropped()
	_finish()


func _join() -> bool:
	_on.token_override = TOKEN
	var said := [""]
	var won := func() -> void: said[0] = "joined"
	var lost := func(r: String) -> void: said[0] = r
	_on.joined_session.connect(won, CONNECT_ONE_SHOT)
	_on.join_failed.connect(lost, CONNECT_ONE_SHOT)
	_on.join(_host, "Checker")
	await _until(func() -> bool: return said[0] != "", 15.0)
	if _on.joined_session.is_connected(won):
		_on.joined_session.disconnect(won)
	if _on.join_failed.is_connected(lost):
		_on.join_failed.disconnect(lost)
	if said[0] != "joined":
		_check("join", false, "couldn't join: %s" % said[0])
		return false
	await process_frame
	if not bool(_menu.get("_started")):
		_menu.call("_resume") # (past the first-time welcome)
	return true


func _look(theirs: Dictionary) -> void:
	var model: HumanoidModel = _player.model
	var here := PlayerLook.load_look()
	var skin: Color = theirs["skin"]
	var worn: bool = Vector3(model.skin.r - skin.r, model.skin.g - skin.g, model.skin.b - skin.b).length() < 0.01 and model.hair_style == 5 and here["body"] == "woman"
	# A change of clothes online: kept in the account.
	var changed := PlayerLook.copy(here)
	changed["hair_style"] = 2
	PlayerLook.save_look(changed)
	var kept := await _until(func() -> bool: return int((_account().get("look", {}) as Dictionary).get("hair_style", -1)) == 2, 5.0)
	_check("look", worn and kept, "the account's look %s; a change %s" % ["worn" if worn else "NOT WORN (skin %s, hair %d, body %s)" % [model.skin, model.hair_style, here["body"]],
		"kept in the account" if kept else "NOT KEPT"])


func _town() -> void:
	var parked := OnlineWorld.find_parked(self)
	var away_key := OnlineTown.oid("away".sha256_text().substr(0, 32)) + "/a1"
	var drawn := await _until(func() -> bool: return parked != null and parked.shown.has(away_key), 10.0)
	var car: Car = parked.shown.get(away_key) if drawn else null
	var there := car != null and car.global_position.distance_to(_away_at) < 0.5 and car.owner_id.begins_with("parked:") and car.plate == "AWAY 01"
	var gone: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(_others["gone"]))
	var towed: bool = str((gone["vehicles"] as Array)[0].get("stored", "")) == ImpoundLot.STORED and (gone.get("impounded", []) as Array).size() == 1
	var gone_key := OnlineTown.oid("gone".sha256_text().substr(0, 32)) + "/a1"
	# Ours, as the server has it.
	var mine_key := "%s/v1" % _on.my_oid
	var ours: Dictionary = _on.town_cars.get(mine_key, {})
	var mine := _eco.owned_cars.car_for("v1")
	var ours_ok := not ours.is_empty() and mine != null and Vector3(float(ours["x"]), float(ours["y"]), float(ours["z"])).distance_to(mine.global_position) < 2.0
	# A save that says our car's across town: not believed.
	var v: Dictionary = _gs.vehicle("v1")
	var real_spot: Dictionary = (v["parked"] as Dictionary).duplicate()
	_gs.set_vehicle("v1", {"parked": {"x": real_spot["x"] + 600.0, "y": real_spot["y"], "z": real_spot["z"], "yaw": 0.0}})
	await _real(1.5)
	var kept_spot: Dictionary = (_account()["vehicles"] as Array)[0].get("parked", {})
	var held := absf(float(kept_spot.get("x", 0.0)) - float(real_spot["x"])) < 0.1
	_gs.set_vehicle("v1", {"parked": real_spot})
	_check("town", drawn and there and towed and not _on.town_cars.has(gone_key) and ours_ok and held,
		"Away's car %s; Gone's %s; ours %s; a save moving it 600 m %s" % [
			("there, locked" if there else "DRAWN WRONG (%s)" % (car.global_position.distance_to(_away_at) if car != null else -1.0)) if drawn else "NOT DRAWN",
			"towed" if towed and not _on.town_cars.has(gone_key) else "NOT TOWED",
			"the server's to tell" if ours_ok else "NOT KNOWN (%s)" % ours,
			"refused" if held else "BELIEVED"])


func _records() -> void:
	var acts := Activities.find(self)
	var uni: Dictionary = acts.by_id.get("trap_university", {})
	var down: Dictionary = acts.by_id.get("trap_downtown", {})
	var top: Array = Activities.board(uni)[0] if not uni.is_empty() else []
	var theirs_on: bool = not top.is_empty() and top[0] == "Away" and is_equal_approx(float(top[1]), 140.0)
	var car := _eco.owned_cars.car_for("v1")
	if car == null or down.is_empty():
		_check("records", false, "no car, or no speed display downtown")
		return
	# Standing still, a go at 300 km/h: not seen, not on the board.
	_drive(car, car.global_position)
	await _real(1.0)
	acts.score(down, 300.0, car)
	await _real(1.5)
	var fake_off := not (_on.town_boards.get("trap_downtown", []) as Array).any(func(r: Dictionary) -> bool: return str(r["o"]) == _on.my_oid)
	# Going 25 m/s for a second and a half, then a go at 85: seen, on the board.
	_gs.records.erase("trap_downtown")
	var fwd := -car.global_basis.z
	var until := Time.get_ticks_msec() + 1500
	while Time.get_ticks_msec() < until:
		car.linear_velocity = fwd * 25.0
		await physics_frame
	acts.score(down, 85.0, car)
	car.linear_velocity = Vector3.ZERO
	var on_board := await _until(func() -> bool: return (_on.town_boards.get("trap_downtown", []) as Array).any(func(r: Dictionary) -> bool:
		return str(r["o"]) == _on.my_oid and is_equal_approx(float(r["v"]), 85.0)), 5.0)
	await _real(0.5)
	var saved: Variant = JSON.parse_string(FileAccess.get_file_as_string(OnlineTown.RECORDS_PATH))
	var kept: bool = saved is Dictionary and (saved as Dictionary).has("trap_downtown") and (saved as Dictionary).has("trap_university")
	_check("records", theirs_on and fake_off and on_board and kept, "Away's %s; 300 km/h standing still %s; 85 km/h going 90 %s; the boards %s" % [
		"on top of the board" if theirs_on else "NOT ON THE BOARD (%s)" % [top],
		"left off" if fake_off else "BELIEVED", "on the board" if on_board else "NOT ON IT", "kept" if kept else "NOT WRITTEN"])


func _challenge() -> void:
	var acts := Activities.find(self)
	var trap: Dictionary = acts.by_id.get("trap_downtown", {})
	var car := _eco.owned_cars.car_for("v1")
	if trap.is_empty() or car == null:
		_check("challenge", false, "no speed display downtown, or no car")
		return
	var offered := OnlineFeatures.on("challenges") and OnlineFeatures.app_on("records")
	_gs.records.erase("trap_downtown")
	var tat: Vector3 = trap["at"]
	var tdir: Vector2 = trap["dir"]
	var right := Vector2(-tdir.y, tdir.x)
	var start := Vector2(tat.x, tat.z) - tdir * 50.0 + right * 1.8
	var at := Vector3(start.x, _world.terrain.h2(start), start.y)
	_drive(car, at)
	car.global_basis = Basis(Vector3.UP, atan2(-tdir.x, -tdir.y))
	await _real(3.0) # (the street built round it)
	_drive(car, at)
	car.global_basis = Basis(Vector3.UP, atan2(-tdir.x, -tdir.y))
	await _real(0.5)
	var fwd := Vector3(tdir.x, 0.0, tdir.y)
	var until := Time.get_ticks_msec() + 5000
	while Time.get_ticks_msec() < until and Activities.record("trap_downtown").is_empty():
		car.linear_velocity = fwd * 25.0 + Vector3(0.0, car.linear_velocity.y, 0.0)
		await physics_frame
	car.linear_velocity = Vector3.ZERO
	var rec := Activities.record("trap_downtown")
	var on_board := not rec.is_empty() and await _until(func() -> bool: return (_on.town_boards.get("trap_downtown", []) as Array).any(func(r: Dictionary) -> bool:
		return str(r["o"]) == _on.my_oid and is_equal_approx(float(r["v"]), float(rec["best"]))), 5.0)
	_check("challenge", offered and not rec.is_empty() and on_board, "challenges on online %s; the display clocked %s; on the town's board %s" % [
		offered, "%s km/h" % rec["best"] if not rec.is_empty() else "NOTHING", on_board])


## The houses through the server (OnlineHouses): Away's is theirs and
## can't be bought; Moved's went to a tax sale and is listed cheap; we buy
## it (Moved paid for it, less the taxes, with a letter), can't buy a second,
## and sell it back.
func _houses() -> void:
	var owned: Dictionary = _on.town_houses
	var listed: Dictionary = _on.town_listed
	var away_oid := OnlineTown.oid("away".sha256_text().substr(0, 32))
	var theirs_ok := str((owned.get(_away_house, {}) as Dictionary).get("o", "")) == away_oid and not listed.has(_away_house)
	var tax: Dictionary = listed.get(_tax_house, {})
	var tax_ok := bool(tax.get("tax", false)) and int(tax.get("price", 0)) < OnlineHouses.price(_tax_house) and not owned.has(_tax_house)
	_on.ask("house_buy", {"k": _away_house})
	await _real(1.0)
	theirs_ok = theirs_ok and _gs.house.is_empty()
	# Walking up to the tax sale's lawn sign, and buying it there.
	var houses := Houses.find(self)
	var at := Houses.sign_point(_tax_house)
	_put(Vector3(at.x, _world.terrain.h2(at) + 0.5, at.y) + Vector3(1.0, 0, 1.0))
	var card := "house_" + _tax_house
	var up := func() -> bool: return str(houses.get("_signs_of").get(_tax_house, "")) == "tax" and (_eco.counters.get("_counters") as Dictionary).has(card)
	var signed := await _until(up, 5.0)
	var money: int = _gs.money
	_choose(card, "buy")
	var bought := await _until(func() -> bool: return str(_gs.house.get("k", "")) == _tax_house and _on.town_houses.has(_tax_house), 5.0)
	await _real(0.5)
	var cost := money - int(_gs.money)
	var mine_ok: bool = bought and str((_on.town_houses[_tax_house] as Dictionary).get("o", "")) == _on.my_oid and not _on.town_listed.has(_tax_house) \
		and str((_account().get("house", {}) as Dictionary).get("k", "")) == _tax_house
	var moved: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(_others["moved"]))
	var moved_paid := int(moved.get("money", 0)) - 100
	var letter_ok := (moved.get("letters", []) as Array).size() == 1 and moved_paid == OnlineHouses.tax_sale_pays(cost)
	var moved_car: Dictionary = (moved["vehicles"] as Array)[0]
	var gone: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(_others["gone"]))
	var gone_car: Dictionary = (gone["vehicles"] as Array)[1]
	var drives_ok: bool = str(moved_car.get("stored", "")) == ImpoundLot.STORED and str(gone_car.get("stored", "")) == "" \
		and _on.town_cars.has(OnlineTown.oid("gone".sha256_text().substr(0, 32)) + "/d1")
	# A second one: one house each.
	var other := ""
	for k: String in _on.town_listed:
		if not bool(_on.town_listed[k].get("tax", false)):
			other = k
			break
	_on.ask("house_buy", {"k": other})
	await _real(1.0)
	var still_one: bool = str(_gs.house.get("k", "")) == _tax_house and not _on.town_houses.has(other)
	# Home: in the driveway. Then sold back.
	_gs.set_home("house")
	await _real(0.5)
	var spawn := Properties.home_spawn(_world)
	var home_ok := not spawn.is_empty() and Vector2((spawn["xform"] as Transform3D).origin.x, (spawn["xform"] as Transform3D).origin.z).distance_to(at) < 12.0
	money = _gs.money
	_on.ask("house_sell", {})
	var sold := await _until(func() -> bool: return _gs.house.is_empty() and not _on.town_houses.has(_tax_house), 5.0)
	await _real(0.5)
	var back := int(_gs.money) - money
	var back_ok: bool = back == int(roundf(cost * OnlineHouses.SELL_BACK / 1000.0)) * 1000 and _gs.home != "house" \
		and str((_account().get("house", {}) as Dictionary).get("k", "")) == ""
	_check("houses", theirs_ok and tax_ok and signed and mine_ok and letter_ok and drives_ok and still_one and home_ok and back_ok,
		"%d owned, %d listed; Away's %s; Moved's %s, %s; bought for $%d %s, %s; Moved paid $%d %s; %s; a second %s; sold back for $%d%s" % [
			owned.size(), listed.size(), "theirs" if theirs_ok else "NOT THEIRS", "on a tax sale at $%d" % int(tax.get("price", 0)) if tax_ok else "NOT ON A TAX SALE (%s)" % tax,
			"its sign and card up" if signed else "NO SIGN OR CARD",
			cost, "and ours" if mine_ok else "BUT NOT OURS", "home in the driveway" if home_ok else "NOT HOME THERE", moved_paid, "with a letter" if letter_ok else "WRONG",
			"Moved's car in the driveway impounded, Gone's left in theirs" if drives_ok else "THE DRIVEWAY CARS WRONG (%s, %s)" % [moved_car.get("stored"), gone_car.get("stored")], "refused" if still_one else "ALLOWED",
			back, "" if back_ok else " (WRONG)"])


func _remote() -> OnlineRemote:
	var ow := OnlineWorld.find(self)
	for id: int in ow.remotes:
		return ow.remotes[id]
	return null


func _put(at: Vector3) -> void:
	if _player.vehicle != null:
		_main.call("unseat_player")
	_player.place(Transform3D(Basis(), at))


## Puts the player at the wheel of `car`, at `at`.
func _drive(car: Car, at: Vector3) -> void:
	car.resting = false
	car.freeze = false
	car.global_position = at + Vector3.UP * 0.5
	car.linear_velocity = Vector3.ZERO
	car.reset_physics_interpolation()
	if _player.vehicle != car:
		if _player.vehicle != null:
			_main.call("unseat_player")
		_main.call("seat_player", car)


func _overlap(filly: Car, at: Vector3) -> void:
	await _until(func() -> bool: return _remote() != null and _remote().car != null and _remote().visible, 15.0)
	var r := _remote()
	if r == null or r.car == null:
		_check("overlap", false, "the other player never showed up")
		return
	await _real(1.0)
	# We come over to it: near, it's awake and the two are in each other.
	_put(at + Vector3(4.0, 0.5, 0.0))
	await _world.streamer.prime(Vector2(at.x, at.z), 120.0)
	await _until(func() -> bool: return _world.streamer.is_settled() and Car.ground_below(filly), 20.0)
	filly.keep_awake(1.0)
	var worst := 0.0
	var fastest := 0.0
	for i in 150:
		await physics_frame
		worst = maxf(worst, filly.global_position.distance_to(at))
		fastest = maxf(fastest, filly.linear_velocity.length())
	_main.call("seat_player", filly)
	Input.action_press("accelerate")
	for i in 300:
		await physics_frame
		if filly.global_position.distance_to(at) > 8.0:
			break
	Input.action_release("accelerate")
	var away := filly.global_position.distance_to(at)
	if _want("overlap"):
		_check("overlap", worst < 0.5 and fastest < 2.0 and away > 8.0,
			"your car moved %.2f m (up to %.1f m/s) with theirs on the same spot, then drove %.0f m off" % [worst, fastest, away])
		# Clear of each other, theirs is solid again.
		await _until(func() -> bool: return filly._passing.is_empty(), 3.0)
		_check("solid", filly._passing.is_empty() and not theirs_in(filly), "clear of it, the two bump again")
	_main.call("unseat_player")
	if _want("waits"):
		# Just out of it, and across town at once: it waits on the street.
		await _until(func() -> bool: return filly.linear_velocity.length() < 0.2, 10.0)
		var y := filly.global_position.y
		var spot := filly.global_position
		_main.call("send_player_to", Transform3D(Basis(), spot + Vector3(1500.0, 5.0, 0.0)))
		await _until(func() -> bool: return not Car.ground_below(filly), 15.0)
		var gone := not Car.ground_below(filly)
		for i in 60:
			await physics_frame
		_put(spot + Vector3(4.0, 0.5, 0.0))
		await _world.streamer.prime(Vector2(spot.x, spot.z), 120.0)
		await _until(func() -> bool: return _world.streamer.is_settled() and Car.ground_below(filly), 20.0)
		filly.keep_awake(1.0)
		for i in 90:
			await physics_frame
		_check("waits", gone and absf(filly.global_position.y - y) < 0.2 and filly.wheels_down == 4,
			"left across town and come back to, your car's on the street (%.2f m lower, %d wheels down)" % [y - filly.global_position.y, filly.wheels_down])
	if _want("parked"):
		await _until(func() -> bool: return _remote() != null and (_remote().info.get("vehicle", {}) as Dictionary).is_empty(), 45.0)
		await _real(1.0)
		var c: Variant = _remote().get("parked")
		var there: bool = c is Car and is_instance_valid(c)
		_check("parked", there and (c as Car).global_position.distance_to(at) < 1.0 and not (c as Car).can_enter("local") and _remote().model.is_visible_in_tree(),
			"they got out: their car %s" % ("is where they left it, locked" if there else "VANISHED"))


func theirs_in(c: Car) -> bool:
	return c.get_collision_exceptions().any(func(b: Variant) -> bool: return b is Car and (b as Car).net_puppet)


## The nearest drop from its pickup, off the phone's list (no twist).
func _offer() -> Dictionary:
	var sd: SpudDash = _eco.get_node("Spuddash")
	SpudDash.twist_chance = 0.0
	var here := Vector2(_player.global_position.x, _player.global_position.z)
	sd.new_offers(here)
	var best := {}
	var d := INF
	for o: Dictionary in sd.offers:
		var l := (o["place"]["at"] as Vector2).distance_to(Vector2(o["address"]["x"], o["address"]["z"]))
		if l < d:
			d = l
			best = o
	return best


func _filly() -> Car:
	for c: Car in _main.get("cars"):
		if c.model_id == "filly":
			return c
	return null


## Does the run under way: to the window in the car, to the door on foot.
func _do_run() -> void:
	var jobs := _eco.jobs
	var t0 := Time.get_ticks_msec()
	_drive(_filly(), jobs.stop()["at"])
	_filly().freeze = true # (the streets there may not be built yet)
	await _until(func() -> bool: return jobs.index == 1 or jobs.active.is_empty(), 15.0)
	if jobs.active.is_empty() or jobs.index != 1:
		return
	var a: Vector3 = jobs.active["stops"][0]["at"]
	var b: Vector3 = jobs.stop()["at"]
	# No quicker than a car could: the server checks, by its own clock.
	await _real(maxf(0.5, a.distance_to(b) / OnlineJobs.TOP_SPEED - (Time.get_ticks_msec() - t0) / 1000.0 + 1.0))
	_player.set_physics_process(false)
	_main.call("unseat_player")
	_player.place(Transform3D(Basis(), b + Vector3.UP * 0.2))
	_player.set_physics_process(false)
	_player.velocity = Vector3.ZERO # (held there: nothing else would stop it)
	await _until(func() -> bool: return jobs.active.is_empty(), 6.0)
	_player.set_physics_process(true)


func _server_says(text: String) -> int:
	return FileAccess.get_file_as_string(_log).count(text)


func _spud() -> void:
	var sd: SpudDash = _eco.get_node("Spuddash")
	var phone := Phone.find(self)
	var o := _offer()
	phone.open("spuddash")
	var opened := phone.is_open and phone.current_app() == "spuddash"
	# The address button (the best paid) for that order, as it's pressed.
	var why := sd.take(o, "address")
	phone.close()
	var money: int = _gs.money
	var got := [0]
	var fin := func(_j: Dictionary, pay: int) -> void: got[0] = pay
	_eco.jobs.finished.connect(fin)
	await _do_run()
	var left := "" if _eco.jobs.active.is_empty() else " (still on stop %d, %s, %.0f m from it)" % [_eco.jobs.index + 1, _eco.jobs.stop().get("name", "?"), _player.global_position.distance_to(_eco.jobs.stop()["at"])]
	_eco.jobs.finished.disconnect(fin)
	await _real(1.0)
	var should: int = got[0] + int(sd.last_rating.get("tip", 0))
	_check("spud", opened and why == "" and got[0] > 0 and _gs.money - money == should and _server_says("not paid") == 0 and int(_gs.jobs_done_count("spuddash")) == 1,
		"%s to %s: $%d and a $%d tip, the server paid $%d%s" % [o.get("order", "?"), Addresses.text(o["address"]) if o.has("address") else "?", got[0], int(sd.last_rating.get("tip", 0)), _gs.money - money, (" (" + why + ")" if why != "" else "") + left])
	_eco.jobs.cancel()


## Our game stuck for twenty seconds (a slow laptop, its window dragged).
func _quiet() -> void:
	OS.delay_msec(20000)
	await _real(3.0)
	var here: bool = _on.online() and _server_says("left: Checker") == 0
	_check("quiet", here, "our game froze for twenty seconds: %s" % ("still in town" if here else "THROWN OUT"))


## Runs by the dozen, to the server: each told and claimed as the game does.
func _many() -> void:
	# The minute's limit for unchecked money used up, so only a checked job pays.
	_gs.add_money(1000000)
	await _real(0.5)
	var here := _player.global_position
	var paid := 0
	for i in 12:
		var job := {"kind": "spuddash", "pay": 100, "stops": [{"at": here, "radius": 12.0}, {"at": here + Vector3(5, 0, 0), "radius": 12.0}]}
		OnlineJobs.started(job)
		OnlineJobs.reached(job, 0, job["stops"][0])
		await _real(0.25)
		OnlineJobs.reached(job, 1, job["stops"][1])
		var was: int = _gs.money
		_gs.add_money(100, OnlineJobs.why(job))
		_gs.add_money(15, OnlineJobs.why(job))
		await _real(0.25)
		if _gs.money == was + 115:
			paid += 1
	_check("many", paid == 12, "%d of 12 runs in a row paid" % paid)


func _fare() -> void:
	# A run under way, its first stop a good way off.
	var jobs := _eco.jobs
	var home := _world.default_spawn().origin
	_put(home)
	var stop := home + Vector3(600, 0, 0)
	jobs.start({"kind": "spuddash", "title": "A long one", "pay": 100, "stops": [{"name": "Pick up", "address": "The far window", "at": stop}]})
	await _world.streamer.prime(Vector2(home.x, home.z), 150.0)
	var pm: PedestrianManager = null
	for n in _main.get_children():
		if n is PedestrianManager:
			pm = n
	pm.running = true
	await _until(func() -> bool: return pm.people.size() > 8, 15.0)
	var fares := pm.fares
	var car := _filly()
	car.freeze = false
	_drive(car, home + Vector3(0, 0.5, 0))
	await _until(func() -> bool:
		fares._hail_in = 0.0
		return fares.hailer != null, 15.0)
	var h := fares.hailer
	if h == null:
		_check("fare", false, "nobody hailed (%d people about)" % pm.people.size())
		jobs.cancel()
		return
	var door := PassengerSeat.door_point(car) - car.global_position
	car.freeze = true
	car.global_position = h.global_position - door + Vector3.UP * 0.3
	await _until(func() -> bool: return fares.rider != null, 15.0)
	var gps := Gps.find(self)
	var to_fare := gps.place.begins_with("Drop-off")
	var money: int = _gs.money
	var earned := fares.earned
	if fares.rider != null:
		var dest: Vector2 = fares.rider.fare["dest"]["street"]
		car.global_position = Vector3(dest.x, _world.terrain.h2(dest) + 1.0, dest.y)
		await _until(func() -> bool: return fares.rider == null, 10.0)
	await _real(1.0)
	_check("fare", to_fare and fares.rides > 0 and _gs.money - money == fares.earned - earned and gps.active and gps.target.distance_to(stop) < 5.0,
		"paid $%d; the GPS went to theirs (%s), then %s" % [_gs.money - money, to_fare, "back to the run" if gps.active and gps.target.distance_to(stop) < 5.0 else "NOWHERE, with a run still on"])
	jobs.cancel()
	_main.call("unseat_player")
	car.freeze = false
	pm.running = false


## Two payments in the same moment: the money only ever goes up.
func _receipt() -> void:
	var seen: Array = []
	var was := [int(_gs.money)]
	var cb := func(m: int) -> void:
		seen.append(m - was[0])
		was[0] = m
	_gs.money_changed.connect(cb)
	var before: int = _gs.money
	_gs.spend_money(40)
	await physics_frame
	_gs.spend_money(5)
	await physics_frame
	_gs.spend_money(3)
	await _real(1.0)
	_gs.money_changed.disconnect(cb)
	_check("receipt", seen == [-40, -5, -3] and _gs.money == before - 48, "$40, $5 and $3 spent: the receipt printed %s" % str(seen))


func _choose(counter: String, item_id: String) -> void:
	var c := _eco.counters
	c.open_card(counter)
	for it: Dictionary in c.menu.items:
		if str(it.get("id", "")) == item_id:
			c.call("_on_chosen", counter, it)
			break
	c.menu.close()


func _ervins() -> void:
	var id := ""
	for k: String in _eco.counters.get("_counters"):
		if k.begins_with("ervins_"):
			id = k
			break
	var money: int = _gs.money
	var plates := Stores.find(self).armour.plates()
	_choose(id, "paint")
	_choose(id, "plate")
	_choose(id, "farmhand")
	await _real(0.7)
	_check("ervins", _gs.money == money - Stores.PAINT_PRICE - Stores.PLATE_PRICE - 1500 and _gs.owns_weapon("farmhand") and Stores.find(self).armour.plates() == plates + 1,
		"paint, a plate and the Farmhand for $%d" % (money - _gs.money))


func _places() -> void:
	var money: int = _gs.money
	_choose("property_fitzroy_parkade", "buy")
	_choose("property_fitzroy_parkade", "home")
	var props := Properties.find(self)
	_put(Properties.desk_point(_world, "fitzroy_parkade"))
	var car := _eco.owned_cars.car_for("v1")
	var ok := car != null and props.store("v1", "fitzroy_parkade")
	await _real(1.0)
	_check("places", ok and _gs.owns_property("fitzroy_parkade") and _gs.home == "fitzroy_parkade" and _gs.money == money - 5500 and str(_gs.vehicle("v1").get("stored", "")) == "fitzroy_parkade",
		"a pass for $%d, home now; your car %s" % [money - _gs.money, "stored there" if ok else "NOT STORED"])


func _sell() -> void:
	# The minute's limit for unchecked money used up first, as after a good fare.
	_gs.add_money(1000000)
	await _real(0.5)
	var car := Car.new()
	car.model_id = "pony_gt"
	_main.add_child(car)
	car.global_position = _player.global_position + Vector3(6, 1, 0)
	(_main.get("cars") as Array).append(car)
	var price := CarModels.price("pony_gt")
	_gs.spend_money(price)
	var id := _eco.owned_cars.adopt(car, price)
	var value := UsedLot.sale_value(id)
	await _real(0.5)
	var money: int = _gs.money
	UsedLot.sell(_eco, car)
	await _real(1.0)
	var once: int = _gs.money - money
	# The same car again: nothing more for it.
	_gs.add_money(value, "sold:" + id, "Sold")
	await _real(1.0)
	_check("sell", once == value and _gs.vehicle(id).is_empty() and _gs.money - money == value,
		"a %s said $%d: you got $%d (and $%d for selling it twice)" % [CarModels.full_name("pony_gt"), value, once, _gs.money - money - once])


func _climb(filly: Car) -> void:
	if _player.vehicle != null:
		_main.call("unseat_player")
	var at := _world.default_spawn().origin
	await _world.streamer.prime(Vector2(at.x, at.z), 120.0)
	filly.freeze = false
	filly.resting = false
	filly.global_transform = Transform3D(Basis(Vector3.UP, 0.0), at + Vector3(4, 0.6, 0))
	filly.linear_velocity = Vector3.ZERO
	await _real(0.6)
	_player.place(Transform3D(Basis(), filly.door_point() + Vector3.UP * 0.2))
	await physics_frame
	_player.enter_vehicle(filly)
	for i in 4:
		await process_frame
	var climbing := _player.model.climbing()
	var phone := Phone.find(self)
	phone.open()
	var waits := 0
	while _player.model.climbing() and waits < 300:
		await process_frame
		waits += 1
	for i in 10:
		await process_frame
	# The phone still up: the car's still held (the keys are the phone's).
	Input.action_press("accelerate")
	for i in 40:
		await physics_frame
	var crept := filly.speed
	phone.close()
	for i in 60:
		await physics_frame
	Input.action_release("accelerate")
	_check("climb", climbing and absf(crept) < 0.3 and filly.speed > 1.0, "%.1f m/s with the phone up, %.1f m/s once it's away" % [crept, filly.speed])


func _caught(filly: Car) -> void:
	if _player.vehicle != filly:
		_drive(filly, _world.default_spawn().origin + Vector3(4, 0, 0))
	var wanted := root.get_node("Wanted")
	var police := _main.get_node("Police")
	police.set("patrols", false)
	wanted.rng.seed = 5 # (the case doesn't fall apart)
	wanted.call("debug_set_level", 2)
	var phone := Phone.find(self)
	phone.open()
	var money: int = _gs.money
	var res: Dictionary = wanted.call("caught")
	for i in 20:
		await process_frame
	phone.close()
	await _real(1.0)
	for n in root.get_children():
		if n is JailPanels:
			n.call("_finish")
	await _real(0.5)
	var st: Vector3 = wanted.call("station_xform", _world).origin
	_check("caught", not res.is_empty() and money - _gs.money == int(res["fine"]) and _player.global_position.distance_to(st) < 6.0 and _player.vehicle == null
		and _player.input_enabled and not GamePause.held() and not filly.controls_held,
		"fined $%d, let out %.0f m from the station, keys back %s, the car left %s" % [money - _gs.money, _player.global_position.distance_to(st), _player.input_enabled, "LOCKED" if filly.controls_held else "unlocked"])


func _kept(port: int) -> void:
	_gs.add_money(-7)
	await _real(1.0)
	var money: int = _gs.money
	# As systemd stops it for a new build: SIGTERM.
	OS.execute("kill", ["-TERM", str(_pids[0])])
	await _until(func() -> bool: return not _on.online(), 20.0)
	var a := _account()
	var title: bool = bool(_menu.get("_open")) and not bool(_menu.get("_started"))
	_serve(port)
	await _real(2.0)
	var back := await _join()
	_check("kept", int(a.get("money", -1)) == money and title and back and _gs.money == money, "$%d when it stopped, $%d in the account, $%d back in town" % [money, int(a.get("money", -1)), _gs.money])


func _dropped() -> void:
	var map := WorldMap.find(self)
	map.open()
	await process_frame
	var up := map.is_open
	OS.kill(_pids[-1])
	await _until(func() -> bool: return not _on.online(), 40.0)
	for i in 5:
		await process_frame
	_check("dropped", up and not map.is_open and not root.disable_3d and bool(_menu.get("_open")) and paused and not GamePause.held() and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED,
		"the map %s, the title up %s, the town stopped %s" % ["STILL OPEN" if map.is_open else "shut", _menu.get("_open"), paused])


func _finish() -> void:
	for pid in _pids:
		OS.kill(pid)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(_account_path()))
	for who: String in _others:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(_others[who]))
	if _own_records is String:
		var rf := FileAccess.open(OnlineTown.RECORDS_PATH, FileAccess.WRITE)
		rf.store_string(_own_records)
		rf.close()
	else:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(OnlineTown.RECORDS_PATH))
	if _own_houses is String:
		var hf := FileAccess.open(OnlineHouses.HOUSES_PATH, FileAccess.WRITE)
		hf.store_string(_own_houses)
		hf.close()
	else:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(OnlineHouses.HOUSES_PATH))
	if _own_look is String:
		var f := FileAccess.open(PlayerLook.SAVE_PATH, FileAccess.WRITE)
		f.store_string(_own_look)
		f.close()
	else:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(PlayerLook.SAVE_PATH))
	print("PLAY %s" % ("FAILED" if _fail else "all ok"))
	quit(1 if _fail else 0)
