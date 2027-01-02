extends SceneTree
## Comes into town online for the first time, through a real server on this
## machine, and checks the first minute (OnlineArrival, docs/online.md):
##
##   start     you're at the Visitor Centre by your Filly, facing out to the
##             street, not the building
##   fare      someone's already at the curb nearby, waving for a ride, and
##             waits while you walk to your car
##   where     the others are named, where they are and what they're at
##             (Dana: wanted, on a SpudDash run, downtown), on the news sign
##             and in chat; the minimap points at them from its edge
##   arrived   someone coming in after you is said to be at the Visitor Centre
##   grace     their car, put on top of yours, passes through it; once the
##             grace is over and they're apart, it's solid again
##   ride      the waiting fare gets in, rides and pays
##   spud      then SpudDash is pointed out once, and its first orders have
##             the nearest kitchen in them
##
##   godot --headless --fixed-fps 60 --path . --script res://tools/arrival_check.gd -- [--port=24697] [--only=fare,where...]
##
## One "ARRIVE" line per check; fails (exit code 1) if any fails.

const TOKEN := "0123456789abcdef0123456789abcdef-arrival-check"

var _main: Node
var _world: WorldBuilder
var _player: PlayerController
var _on: Node
var _menu: Node
var _pids: Array[int] = []
var _fail := false
var _only: PackedStringArray = []
var _host := ""
var _chat: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _check(name: String, ok: bool, detail: String) -> void:
	print("ARRIVE %-8s %s  %s" % [name, "ok" if ok else "FAIL", detail])
	_fail = _fail or not ok


func _want(name: String) -> bool:
	return _only.is_empty() or _only.has(name)


## Waits by the wall clock (the server's on it; this runs faster than real).
func _real(secs: float) -> void:
	var until := Time.get_ticks_msec() + int(secs * 1000.0)
	while Time.get_ticks_msec() < until:
		await physics_frame


## Waits by the game's own clock (what the people in town are timed on).
func _game(secs: float) -> void:
	for i in roundi(secs * Engine.physics_ticks_per_second):
		await physics_frame


func _until(what: Callable, secs: float) -> bool:
	var end := Time.get_ticks_msec() + int(secs * 1000.0)
	while not bool(what.call()):
		if Time.get_ticks_msec() > end:
			return false
		await physics_frame
	return true


func _bot(args: Array[String]) -> void:
	var all: Array[String] = ["--headless", "--path", ProjectSettings.globalize_path("res://"), "--script", "res://tools/net_bot.gd", "--", "--host=" + _host]
	all.append_array(args)
	_pids.append(OS.create_process(OS.get_executable_path(), all))


func _run() -> void:
	_on = root.get_node("Online")
	_menu = root.get_node("TitleMenu")
	var port := 24697
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--port="):
			port = int(a.trim_prefix("--port="))
		elif a.begins_with("--only="):
			_only = a.trim_prefix("--only=").split(",")
	_host = "127.0.0.1:%d" % port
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
	root.get_node("GameState").reset_save()
	# A new player: no account on the server yet.
	var acct := "user://accounts/%s.json" % TOKEN.sha256_text().substr(0, 32)
	if FileAccess.file_exists(acct):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(acct))
	_pids.append(OS.create_process(OS.get_executable_path(), ["--headless", "--log-file", ProjectSettings.globalize_path("user://arrival_server.log"),
		"--path", ProjectSettings.globalize_path("res://"), "res://scenes/net/server.tscn", "--", "--server", "--port=%d" % port]))
	await _real(2.0)
	# Dana's downtown on Queen Street, wanted, on a SpudDash run.
	var queen := Vector3(-311.0, 0.0, -107.0)
	queen.y = _world.terrain.h2(Vector2(queen.x, queen.z)) + 0.5
	_bot(["--name=Dana", "--x=%f" % queen.x, "--y=%f" % queen.y, "--z=%f" % queen.z, "--radius=6", "--speed=4", "--wanted=2", "--doing=spuddash", "--secs=600"])
	await _real(4.0)
	var pm: PedestrianManager = null
	for n in _main.get_children():
		if n is PedestrianManager:
			pm = n
	var spawn := _world.default_spawn()
	await _world.streamer.prime(Vector2(spawn.origin.x, spawn.origin.z), 150.0)
	_on.chat.connect(func(_id: int, _who: String, text: String) -> void: _chat.append(text))

	if not await _join():
		_finish()
		return
	var ow := OnlineWorld.find(self)
	var arrival := ow.get_node_or_null("OnlineArrival") as OnlineArrival
	var filly := _filly()

	if _want("start"):
		var face := -_player.global_basis.z
		var to_street := _world.network.nearest_on_streets(Vector2(spawn.origin.x, spawn.origin.z), 80.0)
		_check("start", _player.global_position.distance_to(spawn.origin) < 2.0 and filly != null and filly.global_position.distance_to(_player.global_position) < 8.0
			and arrival != null and arrival.at_visitor_centre,
			"%.1f m from the start, %.1f m from the Filly, facing %.0f°, the nearest street %s" % [
				_player.global_position.distance_to(spawn.origin), filly.global_position.distance_to(_player.global_position) if filly != null else -1.0,
				fposmod(rad_to_deg(atan2(face.x, -face.z)), 360.0), str((to_street["edge"] as RoadNetwork.RoadEdge).name) if not to_street.is_empty() else "?"])

	if _want("where"):
		var said := arrival.said if arrival != null else []
		var line := str(said[0]) if not said.is_empty() else ""
		var mm := Minimap.find(self)
		var pointing := mm != null and int(mm.get("_point_players_until")) > Time.get_ticks_msec()
		_check("where", line.begins_with("Dana") and line.contains("Queen Street") and line.contains("police") and _chat.has(line) and pointing,
			"\"%s\"; in chat %s; the minimap pointing %s" % [line, _chat.has(line), pointing])

	if _want("arrived") or _want("grace"):
		# Sam comes in after, in a Filly right where ours is. (The grace's
		# clock started over: a second game joining can take longer than
		# the grace on a slow machine, CI's included, and it's what the
		# grace does that's checked here, not how long the bot took.)
		if arrival != null:
			arrival._t = 0.0
		_bot(["--name=Sam", "--model=filly", "--park", "--x=%f" % filly.global_position.x, "--y=%f" % filly.global_position.y, "--z=%f" % filly.global_position.z,
			"--yaw=%f" % filly.global_basis.get_euler().y, "--secs=600"])
		var heard := await _until(func() -> bool: return _chat.any(func(t: String) -> bool: return t.begins_with("Sam is in town")), 25.0)
		var line := ""
		for t in _chat:
			if t.begins_with("Sam is in town"):
				line = t
		_check("arrived", heard and line.contains("at the Visitor Centre"), "\"%s\"" % line)
	if _want("grace"):
		var found: Array[OnlineRemote] = []
		await _until(func() -> bool:
			for id: int in ow.remotes:
				var r: OnlineRemote = ow.remotes[id]
				if str(r.info.get("name", "")) == "Sam" and r.car != null and r.visible:
					found.append(r)
			return not found.is_empty(), 15.0)
		var sam: OnlineRemote = found[0] if not found.is_empty() else null
		# (Their car on top of ours is let through anyway, OnlineRemote._ghost_from;
		# the grace is what lets it through you and your car wherever they are.)
		await physics_frame
		var through := sam != null and sam.car in _player.get_collision_exceptions() and sam.car in filly.get_collision_exceptions()
		var in_grace := arrival != null and arrival.in_grace()
		# Past the grace, with you a few steps off their car: solid again.
		if arrival != null:
			arrival._t = OnlineArrival.GRACE + 1.0
		await _real(0.5)
		var solid := sam != null and not sam.car in _player.get_collision_exceptions()
		_check("grace", through and in_grace and solid,
			"Sam's car passes through you and yours in the grace: %s; after it, %s" % [through, "solid again" if solid else "STILL PASSING THROUGH YOU"])

	var fares := pm.fares
	if _want("fare") or _want("ride"):
		var h := fares.hailer
		var ok := h != null and bool(h.fare.get("welcome", false)) and h.state == Pedestrian.State.HAIL and h.global_position.distance_to(_player.global_position) < 95.0
		var offer := int(h.fare.get("offer", 0)) if h != null else 0
		# (Their patience's clock started over, as the grace's was: this
		# runs faster than real, and the waits above for the bots are on the
		# wall clock, so a fast machine, CI's included, used up minutes of
		# the game's time on them; a new player walking to their car doesn't.)
		if ok:
			h.fare["since"] = 0.0
		# They wait while you walk over, longer than anyone else would
		# (anyone else gives up 20 s after you're gone on foot, RideFares):
		# 25 s of the game's own time, not the wall's.
		await _game(25.0)
		_check("fare", ok and fares.hailer == h and h.state == Pedestrian.State.HAIL,
			"%s, %.0f m off, still waving after 25 s on foot: %s" % [
				"someone's waving for $%d" % offer if h != null else "NOBODY WAVING", h.global_position.distance_to(_player.global_position) if h != null else -1.0,
				fares.hailer == h and h != null and h.state == Pedestrian.State.HAIL])

	if _want("ride"):
		var h := fares.hailer
		var money: int = root.get_node("GameState").money
		if h != null and filly != null:
			filly.freeze = false
			_drive(filly, filly.global_position)
			var door := PassengerSeat.door_point(filly) - filly.global_position
			filly.freeze = true
			filly.global_position = h.global_position - door + Vector3.UP * 0.3
			await _until(func() -> bool: return fares.rider != null, 15.0)
			if fares.rider != null:
				var dest: Vector2 = fares.rider.fare["dest"]["street"]
				filly.global_position = Vector3(dest.x, _world.terrain.h2(dest) + 1.0, dest.y)
				await _until(func() -> bool: return fares.rider == null, 10.0)
		await _real(1.5)
		_check("ride", fares.rides == 1 and int(root.get_node("GameState").money) > money,
			"%d ride given, $%d paid" % [fares.rides, int(root.get_node("GameState").money) - money])

	if _want("spud"):
		var tipped := await _until(func() -> bool:
			var help: RichTextLabel = _main.get_node("HUD").get("_help")
			return help != null and help.visible and help.text.begins_with("SpudDash is on your phone"), 10.0)
		var spud: SpudDash = null
		for c in Economy.find(self).get_children():
			if c is SpudDash:
				spud = c
		_player.place(spawn)
		await physics_frame
		var here := Vector2(spawn.origin.x, spawn.origin.z)
		var nearest := ""
		var best := INF
		for p: Dictionary in spud.places:
			if here.distance_to(p["at"]) < best:
				best = here.distance_to(p["at"])
				nearest = str(p["name"])
		var offers := spud.current_offers(here)
		var first := str(offers[0]["place"]["name"]) if not offers.is_empty() else ""
		_check("spud", tipped and first == nearest, "pointed out after the fare: %s; the first order's from %s, the nearest kitchen %s (%.0f m)" % [tipped, first, nearest, best])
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
	if said[0] != "joined":
		_check("join", false, "couldn't join: %s" % said[0])
		return false
	await process_frame
	if not bool(_menu.get("_started")):
		_menu.call("_resume") # (past the first-time welcome)
	# OnlineArrival looks round LOOK_AFTER into its own time, the game's:
	# waited for, not guessed at by the wall clock, which a slow machine
	# (one busy core) gets through before the game has. (Capped, so an
	# arrival that never looks still fails "where" rather than hanging.)
	await _until(func() -> bool:
		var ow := OnlineWorld.find(self)
		var a := ow.get_node_or_null("OnlineArrival") as OnlineArrival if ow != null else null
		return a != null and a._looked, 30.0)
	await _game(0.5)
	return true


func _filly() -> Car:
	for c: Car in _main.get("cars"):
		if c.model_id == "filly" and c.owner_id == "local":
			return c
	return null


func _drive(car: Car, at: Vector3) -> void:
	car.resting = false
	car.freeze = false
	car.global_position = at + Vector3.UP * 0.5
	car.linear_velocity = Vector3.ZERO
	car.reset_physics_interpolation()
	if _player.vehicle != car:
		_main.call("seat_player", car)


func _finish() -> void:
	_on.leave("")
	for pid in _pids:
		OS.kill(pid)
	print("ARRIVE %s" % ("FAILED" if _fail else "all ok"))
	quit(1 if _fail else 0)
