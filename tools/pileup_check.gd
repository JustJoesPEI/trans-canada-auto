extends SceneTree
## A pile-up of stopped vehicles round the player, as at the end of a chase:
## city cruisers, the FIP's SUVs, the tactical truck, the fire engine and the
## Boo-Boo Bus, with traffic stuck behind them, parked nose to tail down both
## sides of the street the player stands on. Times the physics step with and
## without them, says how many of them are resting (held still until
## something touches them: Car._rest), then checks they wake when they should:
## a car driven into the row shoves the one it hits, and one given a driver
## backs out.
##
##   godot --headless --fixed-fps 60 --path . --script res://tools/pileup_check.gd -- [--cars=16] [--secs=15] [--no-rest] [--graphics=low]
##
## With --fixed-fps 60 every frame is one physics step. --no-rest keeps
## every car awake (as before resting), to compare. --cars=0 is the street
## with nothing parked.

## What a car reads as its driver's hands (Car.ai_controls).
class Driver:
	var throttle := 0.0
	var brake := 0.0
	var steer := 0.0
	var handbrake := false


var _main: Node
var _world: Node
var _fails := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok:
		_fails += 1


func _run() -> void:
	var n := 16
	var secs := 15.0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--cars="):
			n = int(a.trim_prefix("--cars="))
		elif a.begins_with("--secs="):
			secs = float(a.trim_prefix("--secs="))
		elif a == "--no-rest":
			Car.rest_off = true
	_main = load("res://scenes/main.tscn").instantiate()
	root.add_child(_main)
	current_scene = _main
	await process_frame
	_world = _main.get_node("World")
	if not _world.is_built:
		await _world.built
	await _world.wait_until_settled()
	# Nothing else running: the pile-up is the difference.
	var tm: TrafficManager = _main.get_node_or_null("Traffic")
	if tm != null:
		tm.running = false
		tm.process_mode = Node.PROCESS_MODE_DISABLED
	for pm in root.find_children("*", "PedestrianManager", true, false):
		pm.process_mode = Node.PROCESS_MODE_DISABLED
	var player: Node3D = _main.get_node("Player")
	var net: RoadNetwork = _world.network
	var near: Dictionary = net.nearest_on_streets(Vector2(player.global_position.x, player.global_position.z), 200.0)
	var e: RoadNetwork.RoadEdge = near["edge"]
	var models := [["jaunt", "cps"], ["tahoma", "fip"], ["paint_tank", "fip_tactical"], ["fire_engine", ""],
		["ambulance", ""], ["jaunt", "cps"], ["tahoma", "fip"], ["civique", ""]]
	var placed: Array[Car] = []
	var along := [float(near["along"]) - 6.0, float(near["along"]) - 6.0] # each side's next free spot
	for i in n:
		var side := 1 if i % 2 == 0 else -1
		var m: Array = models[i % models.size()]
		var len_m := float(CarModels.shape_for(m[0], m[1], 0)["length"])
		var k := 0 if side == 1 else 1
		var at := float(along[k]) + len_m * 0.5
		along[k] = at + len_m * 0.5 + 0.4
		var s: Array = RoadNetwork.sample(e.points, clampf(at, 0.0, e.length))
		var p: Vector2 = s[0]
		var d: Vector2 = s[1]
		var right := Vector2(-d.y, d.x)
		var q := p + right * side * maxf(e.half_width - 1.5, 1.6)
		var c := Car.new()
		c.model_id = m[0]
		c.livery = m[1]
		c.paint = Color.from_string(str(CarModels.LIVERIES[m[1]]["colour"]), Color.WHITE) if m[1] != "" else Color(0.3, 0.4, 0.5)
		_main.add_child(c)
		(_main.get("cars") as Array).append(c)
		var fwd := d if side == 1 else -d
		c.global_transform = Transform3D(Basis.looking_at(Vector3(fwd.x, 0, fwd.y), Vector3.UP), _world.terrain.at(q, 0.8))
		c.reset_physics_interpolation()
		placed.append(c)
	print("PILEUP %d vehicles on %s by (%.0f, %.0f)" % [n, e.name, player.global_position.x, player.global_position.z])
	for i in 60 * 5:
		await physics_frame
	var resting := 0
	for c in placed:
		if c.resting:
			resting += 1
	# Timed: every physics frame (one step at --fixed-fps 60) wall to wall.
	TickProfile.add_marks(root)
	TickProfile.on = true
	TickProfile.reset()
	var us: Array[int] = []
	var last := Time.get_ticks_usec()
	var t := 0.0
	while t < secs:
		await physics_frame
		t += 1.0 / Engine.physics_ticks_per_second
		var now := Time.get_ticks_usec()
		us.append(now - last)
		TickProfile.tick(now - last)
		last = now
	TickProfile.on = false
	us.sort()
	var total := 0
	for u in us:
		total += u
	print("FRAME %d vehicles, %d resting: %.2f ms a step on average, %.2f typical, %.2f at the 99th percentile" % [
		n, resting, total / 1000.0 / us.size(), us[us.size() / 2] / 1000.0, us[int(us.size() * 0.99)] / 1000.0])
	print("FRAME " + TickProfile.report())
	if n < 3 or Car.rest_off:
		_finish()
		return
	_check(resting == n, "all %d stopped vehicles rest (%d do)" % [n, resting])
	# A car driven into the row: the one it hits is shoved.
	var target := placed[0]
	var t0 := target.global_position
	var fwd3 := -target.global_basis.z
	var ram := Car.new()
	ram.model_id = "civique"
	ram.paint = Color(0.7, 0.2, 0.2)
	_main.add_child(ram)
	ram.global_transform = Transform3D(target.global_basis, target.global_position - fwd3 * 16.0 + Vector3.UP * 0.2)
	ram.reset_physics_interpolation()
	for i in 10:
		await physics_frame
	var foot := Driver.new() # (foot down all the way in)
	foot.throttle = 1.0
	ram.ai_controls = foot
	ram.linear_velocity = fwd3 * 9.0
	for i in 120:
		await physics_frame
	var moved := target.global_position.distance_to(t0)
	_check(moved > 0.3, "a car driven into a resting one shoves it (%.2f m)" % moved)
	# One given a driver backs out (it's boxed in in front).
	var go := placed[placed.size() - 1]
	var g0 := go.global_position
	var dr := Driver.new()
	go.ai_controls = dr
	dr.brake = 0.7 # (held at a standstill: reverse)
	for i in 180:
		await physics_frame
	_check(go.global_position.distance_to(g0) > 2.0, "a resting car given a driver backs out (%.1f m)" % go.global_position.distance_to(g0))
	# Left alone again, the shoved one settles back to rest.
	for i in 60 * 4:
		await physics_frame
	_check(target.resting, "the shoved car rests again once it's still")
	_finish()


func _finish() -> void:
	print("PILEUP %s" % ("all checks passed" if _fails == 0 else "%d check(s) failed" % _fails))
	quit(1 if _fails > 0 else 0)
