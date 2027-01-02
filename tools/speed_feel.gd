extends SceneTree
## A fast corner on a pad's stick, as you'd take one racing: what a car does
## when you lean on it at speed, with the player's stick shaping, steering
## weight and help as the game sets them (Joe, 2027-01-02: "the vehicles
## are still a bit hard to control at high speeds. I want racing and driving
## to be rewarding but not too hard"). On a flat pad.
##
##   godot --headless --fixed-fps 60 --path . --script res://tools/speed_feel.gd -- [--car=civique,pony_gt,halfton] [--kmh=100,140] [--help=0,2,1] [--only=hold,lift,brake] [--physics=30] [--trace]
##
## (--help: 1 full, the start; 2 some; 0 off. --physics=30 steps the physics
## as Low does.)
##
## The moves, each with the stick over in a tenth of a second:
##   hold 60   60% of the stick for 3 s on the foot that held the speed
##             straight (a fast sweeper, not a cruise control flooring it
##             as the corner scrubs the speed off)
##   hold 100  all of the stick the same way
##   lift      60% of the stick on that foot for 1.5 s, then right off the
##             throttle for 2 s, still turning (lifting in a fast corner)
##   brake     40% of the stick, then half the brake for 1.5 s, still
##             turning (braking late into a bend)
##   swerve    all of the stick one way for 0.6 s, then the other, then
##             straight (dodging something)
## Each: the sideways g held, the most the tail stepped out, whether it spun
## (the tail past 30 degrees), and how much speed it lost.
## One "SPEED" line per run; "SPEED-SUMMARY" per car and help: the spins.

const THUMB_S := 0.1
const SPUN := 30.0

var _driver := Node3D.new()
var _pilot := Pilot.new()
var _trace := false


class Pilot:
	extends RefCounted
	var throttle := 0.0
	var brake := 0.0
	var steer := 0.0
	var handbrake := false


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := {}
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	_trace = args.has("trace")
	if args.has("physics"):
		Engine.physics_ticks_per_second = int(args["physics"])
	var pad := StaticBody3D.new()
	pad.collision_layer = Layers.GROUND
	var box := BoxShape3D.new()
	box.size = Vector3(3000, 2, 6000)
	var cs := CollisionShape3D.new()
	cs.shape = box
	cs.position = Vector3(0, -1, -2900)
	pad.add_child(cs)
	root.add_child(pad)
	root.add_child(_driver)
	var speeds: Array = [100.0, 140.0]
	if args.has("kmh"):
		speeds = Array(str(args["kmh"]).split(",")).map(func(k: String) -> float: return float(k))
	var helps: Array = [0, 2, 1]
	if args.has("help"):
		helps = Array(str(args["help"]).split(",")).map(func(h: String) -> int: return int(h))
	# [seconds, stick, foot ("hold", "off" or a brake), ...]
	var moves := {
		"hold 60": [[3.0, 0.6, "hold"]],
		"hold 100": [[3.0, 1.0, "hold"]],
		"lift": [[1.5, 0.6, "hold"], [2.0, 0.6, "off"]],
		"brake": [[0.6, 0.4, "hold"], [1.5, 0.4, 0.5]],
		"swerve": [[0.6, 1.0, "hold"], [0.6, -1.0, "hold"], [2.0, 0.0, "hold"]],
	}
	if args.has("only"):
		var keep := {}
		for m: String in str(args["only"]).split(","):
			for k: String in moves:
				if k.begins_with(m):
					keep[k] = moves[k]
		moves = keep
	for id: String in str(args.get("car", "civique,pony_gt,halfton")).split(","):
		for help: int in helps:
			var spins: Array[String] = []
			var worst_tail := 0.0
			var g_sum := 0.0
			var g_n := 0
			for kmh: float in speeds:
				for what: String in moves:
					var r: Dictionary = await _try(id, kmh, help, what, moves[what])
					worst_tail = maxf(worst_tail, r["tail"])
					if r["tail"] > SPUN:
						spins.append("%s at %d" % [what, kmh])
					if what.begins_with("hold"):
						g_sum += r["g"]
						g_n += 1
			print("SPEED-SUMMARY %-8s %-9s spins %d%s, tail out up to %.1f deg, holds %.2f g on average" % [
				id, _help_name(help), spins.size(), (" (" + ", ".join(spins) + ")") if spins.size() > 0 else "",
				worst_tail, g_sum / maxf(g_n, 1)])
	quit()


func _help_name(help: int) -> String:
	return ["help off", "help full", "help some"][help]


func _try(id: String, kmh: float, help: int, what: String, steps: Array) -> Dictionary:
	var car := Car.new()
	car.model_id = id
	root.add_child(car)
	car.global_transform = Transform3D(Basis.IDENTITY, Vector3(0, 0.4, 0))
	car.driver = _driver
	car.ai_controls = _pilot
	car.steer_assist = help
	car.traction_assist = help
	car.stick_steer = 1
	car.steer_weight = 1
	var hz := float(Engine.physics_ticks_per_second)
	var dt := 1.0 / hz
	for i in 30:
		await physics_frame
	car.linear_velocity = Vector3(0, 0, -kmh / 3.6 * 0.95)
	_pilot.steer = 0.0
	_pilot.brake = 0.0
	var n := 0
	while car.speed * 3.6 < kmh and n < 60 * 15:
		_pilot.throttle = 1.0
		await physics_frame
		n += 1
	# The foot that holds the speed straight, found over a second.
	var foot := 0.4
	for i in roundi(hz):
		foot = clampf(foot + (kmh - car.speed * 3.6) * 0.02, 0.0, 1.0)
		_pilot.throttle = foot
		await physics_frame
	var start := car.speed * 3.6
	var thumb := 0.0
	var tail := 0.0
	var t := 0.0
	var g_held := 0.0
	var spun_at := -1.0
	for s: Array in steps:
		var goal := float(s[1])
		var frames := roundi(float(s[0]) * hz)
		var g_acc := 0.0
		var g_cnt := 0
		for f in frames:
			thumb = move_toward(thumb, goal, dt / THUMB_S)
			_pilot.steer = thumb
			if s[2] is String:
				_pilot.throttle = foot if s[2] == "hold" else 0.0
				_pilot.brake = 0.0
			else:
				_pilot.throttle = 0.0
				_pilot.brake = float(s[2])
			await physics_frame
			t += dt
			var v := car.linear_velocity
			var fw := -car.global_basis.z
			var flat := Vector2(v.x, v.z)
			if flat.length() > 3.0:
				var a := rad_to_deg(absf(Vector2(fw.x, fw.z).angle_to(flat)))
				tail = maxf(tail, a)
				if a > SPUN and spun_at < 0.0:
					spun_at = t
			var lat := flat.length() * car.angular_velocity.y / 9.81
			if f > frames / 2:
				g_acc += absf(lat)
				g_cnt += 1
			if _trace and roundi(t * hz) % roundi(hz / 10.0) == 0:
				print("  t %.1f stick %+.2f steer %+.1f deg yaw %+.1f deg/s lat %+.2f g tail %.1f km/h %.0f" % [
					t, thumb, rad_to_deg(car.steer_angle), rad_to_deg(car.angular_velocity.y), lat,
					rad_to_deg(Vector2(fw.x, fw.z).angle_to(flat)) if flat.length() > 3.0 else 0.0, car.speed * 3.6])
		if g_cnt > 0:
			g_held = maxf(g_held, g_acc / g_cnt)
	_pilot.steer = 0.0
	_pilot.throttle = 0.0
	_pilot.brake = 0.0
	var lost := start - car.speed * 3.6
	print("SPEED %-8s %3.0f km/h %-8s %-9s: holds %.2f g, tail out %5.1f deg%s, lost %3.0f km/h" % [
		id, kmh, what, _help_name(help), g_held, tail,
		(" SPUN at %.1f s" % spun_at) if spun_at >= 0.0 else "", lost])
	car.queue_free()
	await physics_frame
	return {"tail": tail, "g": g_held}
