extends SceneTree
## How a car takes a pad's stick at highway speed, on a flat pad, with the
## player's stick shaping, steering weight and help as the game sets them
## (Joe, 2026-12-31: "a little hard to control at high speeds ... the
## turning or adjusting on the roads is a little jarring", on a pad).
##
##   godot --headless --fixed-fps 60 --path . --script res://tools/pad_feel.gd -- [--car=civique,pony_gt,halfton] [--kmh=100,140] [--help=1] [--only=s-bend] [--holds] [--trace]
##
## (--help: 1 full, the start; 2 some; 0 off. --holds instead holds a
## quarter, half, three quarters and all of the stick for 3 s each: the
## sideways g says how even the stick's response is across its travel.)
##
## The thumb is a person's, not a key: it moves the stick over about a
## tenth of a second (THUMB_S), and every move is one a driver makes on a
## highway:
##   nudge        a 15% touch for 0.4 s, a correction in the lane
##   lane change  40% one way, 40% back
##   bend         25% held, then straight
##   s-bend       30% one way, straight across to 30% the other
##   sweeper      a long bend at 55%, then the stick let go
## For each: the most it yawed (deg/s), the most sideways g, the sharpest
## change in sideways g (the jolt, g/s), the tail out, how far over its
## settled yaw it went, and the yaw a second after the stick's let go (it
## should be still). `--trace` prints every tenth of a second.
##
## One "PAD" line per run; "PAD-SUMMARY" per car: the worst jolt, the most
## the corrections overshoot, any tail out over 3 degrees.

const THUMB_S := 0.1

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
	var pad := StaticBody3D.new()
	pad.collision_layer = Layers.GROUND
	var box := BoxShape3D.new()
	box.size = Vector3(1200, 2, 6000)
	var cs := CollisionShape3D.new()
	cs.shape = box
	cs.position = Vector3(0, -1, -2900)
	pad.add_child(cs)
	root.add_child(pad)
	root.add_child(_driver)
	var speeds: Array = [100.0, 140.0]
	if args.has("kmh"):
		speeds = Array(str(args["kmh"]).split(",")).map(func(k: String) -> float: return float(k))
	var help := int(args.get("help", "1")) # 1 full (the start), 2 some, 0 off
	var moves := {
		"nudge": [[0.4, 0.15], [1.2, 0.0]],
		"lane change": [[0.5, 0.4], [0.5, -0.4], [1.2, 0.0]],
		"bend": [[1.5, 0.25], [1.2, 0.0]],
		"s-bend": [[1.2, 0.3], [1.2, -0.3], [1.2, 0.0]],
		"sweeper": [[2.0, 0.55], [1.2, 0.0]],
	}
	if args.has("holds"):
		# Held at each share of the stick for 3 s: the steady sideways g.
		moves = {}
		for h in [0.25, 0.5, 0.75, 1.0]:
			moves["held %d%%" % roundi(h * 100.0)] = [[3.0, h], [0.5, 0.0]]
	if args.has("only"):
		var keep := {}
		for m: String in str(args["only"]).split(","):
			keep[m] = moves[m]
		moves = keep
	for id: String in str(args.get("car", "civique,pony_gt,halfton")).split(","):
		var worst_jolt := 0.0
		var worst_over := 0.0
		var worst_tail := 0.0
		for kmh: float in speeds:
			for what: String in moves:
				var r: Dictionary = await _try(id, kmh, help, what, moves[what])
				worst_jolt = maxf(worst_jolt, r["jolt"])
				worst_over = maxf(worst_over, r["over"])
				worst_tail = maxf(worst_tail, r["tail"])
		print("PAD-SUMMARY %-8s worst jolt %.1f g/s, corrections overshoot up to %.0f%%, tail out up to %.1f deg" % [
			id, worst_jolt, worst_over * 100.0, worst_tail])
	quit()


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
	for i in 30:
		await physics_frame
	car.linear_velocity = Vector3(0, 0, -kmh / 3.6 * 0.95)
	_pilot.steer = 0.0
	var n := 0
	while car.speed * 3.6 < kmh and n < 900:
		_pilot.throttle = 1.0
		await physics_frame
		n += 1
	# Hold the speed: a part throttle a cruise control would pick.
	var dt := 1.0 / 60.0
	var most_yaw := 0.0
	var most_g := 0.0
	var jolt := 0.0
	var tail := 0.0
	var last_g := 0.0
	var thumb := 0.0
	var t := 0.0
	var over := 0.0 # the yaw past the held step's settled yaw, a share of it
	var after_yaw := 0.0
	var g_smooth := 0.0
	for si in steps.size():
		var s: Array = steps[si]
		var goal := float(s[1])
		var frames := roundi(float(s[0]) * 60.0)
		var peak := 0.0
		var settled := 0.0
		for f in frames:
			thumb = move_toward(thumb, goal, dt / THUMB_S)
			_pilot.steer = thumb
			_pilot.throttle = clampf(0.35 + (kmh - car.speed * 3.6) * 0.1, 0.0, 1.0)
			await physics_frame
			t += dt
			var yr := car.angular_velocity.y
			var v := car.linear_velocity
			var lat := (Vector3(v.x, 0, v.z).length() * yr) / 9.81 # sideways g, speed x yaw
			g_smooth = lerpf(g_smooth, lat, 0.5)
			if t > 0.1:
				jolt = maxf(jolt, absf(g_smooth - last_g) / dt)
			last_g = g_smooth
			var spd := car.linear_velocity
			most_g = maxf(most_g, absf(lat))
			most_yaw = maxf(most_yaw, absf(yr))
			var fw := -car.global_basis.z
			if Vector2(spd.x, spd.z).length() > 3.0:
				tail = maxf(tail, rad_to_deg(absf(Vector2(fw.x, fw.z).angle_to(Vector2(spd.x, spd.z)))))
			if goal != 0.0:
				if absf(yr) > absf(peak) and signf(yr) == signf(goal):
					peak = yr
				if f >= frames - 6:
					settled = yr
			if si == steps.size() - 1 and f == mini(59, frames - 1):
				after_yaw = absf(yr)
			if _trace and int(round(t * 60.0)) % 6 == 0:
				print("  t %.1f stick %+.2f wheel %+.3f steer %+.2f deg yaw %+.1f deg/s lat %+.2f g" % [
					t, thumb, car._steer_in, rad_to_deg(car.steer_angle), rad_to_deg(yr), lat])
		if goal != 0.0 and frames >= 60 and absf(settled) > 0.01:
			over = maxf(over, absf(peak) / absf(settled) - 1.0)
	_pilot.steer = 0.0
	_pilot.throttle = 0.0
	print("PAD %-8s %3.0f km/h %-11s %s: yaw up to %4.1f deg/s, up to %.2f g, jolt up to %4.1f g/s, tail out %.1f deg, overshoot %2.0f%%, still turning %.1f deg/s a second after" % [
		id, kmh, what, ["help off", "help full", "help some"][help], rad_to_deg(most_yaw), most_g, jolt, tail,
		over * 100.0, rad_to_deg(after_yaw)])
	car.queue_free()
	await physics_frame
	return {"jolt": jolt, "over": over, "tail": tail}
