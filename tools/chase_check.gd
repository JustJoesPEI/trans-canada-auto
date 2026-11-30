extends SceneTree
## Checks Vern's chase jobs (scripts/activities/chase_jobs.gd):
##
##   godot --headless --path . --script res://tools/chase_check.gd
##
## Loads the town; Vern's on Water Street with two loads on his card. Takes
## one in a car: the pickup is a real address, and once the load's in the
## car the police are on you (level 2). At the drop, with an officer
## watching, it won't take it; once they've lost sight of you it does, and
## pays. Then another: caught with it, the load's seized and the job's
## gone, no pay. "CHASE" lines; exits 1 on any failure. The real save is
## put back afterwards.

var _main: Node
var _fails := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	if not ok:
		_fails += 1
	print("CHASE %s %s" % ["ok  " if ok else "FAIL", what])


func _run() -> void:
	TrafficManager.autostart = false
	PedestrianManager.autostart = false
	var gs: Node = root.get_node("GameState")
	var kept_money: int = gs.get("money")
	var kept_done: Dictionary = (gs.get("jobs_done") as Dictionary).duplicate(true)
	_main = load("res://scenes/main.tscn").instantiate()
	root.add_child(_main)
	current_scene = _main
	await process_frame
	var world: WorldBuilder = _main.get_node("World")
	if not world.is_built:
		await world.built
	var cj: ChaseJobs = null
	for i in 900:
		cj = ChaseJobs.find(self)
		if cj != null and cj.vern != null:
			break
		await process_frame
	_check(cj != null and cj.vern != null, "Vern is on Water Street, at %s" % (cj.vern.global_position if cj != null and cj.vern != null else Vector3.ZERO))
	if cj == null or cj.vern == null:
		_finish(gs, kept_money, kept_done)
		return
	var wanted := root.get_node("Wanted")
	wanted.set("play_panels", false)
	var player: Node3D = _main.get_node("Player")
	var jobs := cj.economy.jobs
	var items := cj._items()
	_check(items.size() == 2 and not bool(items[0].get("enabled", true)), "two loads on his card, but not on foot (\"%s\")" % items[0].get("why", ""))
	var car := Car.new()
	car.model_id = "civique"
	car.owner_id = "local"
	_main.add_child(car)
	await process_frame
	car.freeze = true
	car.global_position = cj.vern.global_position + Vector3(4, 0.6, 0)
	player.call("enter_vehicle", car)
	await process_frame
	items = cj._items()
	_check(bool(items[0].get("enabled", true)) and items[0].has("action"), "in a car he'll give you one: %s" % items[0]["name"])
	var money0: int = gs.get("money")
	var why := str((items[0]["action"] as Callable).call(items[0]))
	_check(why == "" and str(jobs.active.get("kind", "")) == ChaseJobs.KIND, "taken: %s" % jobs.active.get("title", why))
	# The pickup.
	car.global_position = jobs.stop()["at"] + Vector3(1, 0.6, 0)
	await _until(func() -> bool: return jobs.index >= 1, 60.0)
	_check(jobs.index == 1 and int(wanted.get("level")) >= 2, "picked up at %s: the police are on you (level %d)" % [jobs.active["stops"][0]["address"], int(wanted.get("level"))])
	# The drop, watched.
	wanted.call("debug_watch", true)
	car.global_position = jobs.stop()["at"] + Vector3(1, 0.6, 0)
	await create_timer(4.0).timeout
	_check(not jobs.active.is_empty() and jobs.index == 1, "at the drop with an officer watching: nobody opens the door")
	# Lost them.
	wanted.call("debug_watch", false)
	await _until(func() -> bool: return jobs.active.is_empty(), 90.0)
	var paid: int = int(gs.get("money")) - money0
	_check(jobs.active.is_empty() and paid > 0, "lost them, and it's taken: paid %s" % CarModels.dollars(paid))
	wanted.call("clear")
	# Caught with one.
	items = cj._items()
	why = str((items[0]["action"] as Callable).call(items[0])) if items[0].has("action") else "no action: %s" % items[0].get("why", "")
	car.global_position = jobs.stop()["at"] + Vector3(1, 0.6, 0)
	await _until(func() -> bool: return jobs.index >= 1, 60.0)
	var money1: int = gs.get("money")
	wanted.call("caught")
	await process_frame
	_check(why == "" and jobs.active.is_empty() and int(gs.get("money")) <= money1, "caught with the second: seized, no pay")
	_finish(gs, kept_money, kept_done)


## Waits until `ok` is true, or `secs` have gone (the game slows right
## down with the police out, drawn in software, and a job's hold counts
## its own steps).
func _until(ok: Callable, secs: float) -> void:
	var t0 := Time.get_ticks_msec()
	while not bool(ok.call()) and Time.get_ticks_msec() - t0 < secs * 1000.0:
		await process_frame


func _finish(gs: Node, money: int, done: Dictionary) -> void:
	gs.set("money", money)
	gs.set("jobs_done", done)
	gs.call("save_game")
	print("CHASE %s" % ("FAIL (%d)" % _fails if _fails > 0 else "OK"))
	quit(1 if _fails > 0 else 0)
