extends SceneTree
## Does the throttle steer a drift? (docs/feel.md, "The tyres": a slide
## you hold and catch with the throttle.) On a flat pad, the help off: in
## at 40 km/h, turn in and floor it to get the tail out, hold the slide
## for two seconds the way drift_check.gd does, then hold the throttle at
## one amount for four seconds while the same hands keep countersteering by
## the slide (as a player's do: steering by what the tail does, the
## throttle where they put it). Says the slide angle it settles at, or
## that it spun or gripped up and straightened, for each throttle. Throttle steering works when more
## throttle means more angle, smoothly, with a band in the middle that holds.
##
##   godot --headless --fixed-fps 60 --path . --script res://tools/drift_throttle.gd -- [--car=pony_gt,halfton] [--throttles=0.2,0.3,0.4,0.5,0.6,0.7,0.85,1]
##
## One "THROTTLE" line per run, then a "THROTTLE verdict" line per car:
## the angles in order, the band of throttle that held a slide, and
## whether the angle climbs with the throttle through it.

var _driver := Node3D.new()


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := {}
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	var pad := StaticBody3D.new()
	pad.collision_layer = Layers.GROUND
	var box := BoxShape3D.new()
	box.size = Vector3(800, 2, 800)
	var cs := CollisionShape3D.new()
	cs.shape = box
	cs.position = Vector3(0, -1, 0)
	pad.add_child(cs)
	root.add_child(pad)
	root.add_child(_driver)
	var throttles: Array[float] = []
	for s in str(args.get("throttles", "0.2,0.3,0.4,0.5,0.6,0.7,0.85,1")).split(","):
		throttles.append(float(s))
	for model in str(args.get("car", "pony_gt,halfton")).split(","):
		var angles: Array[float] = []
		var notes: Array[String] = []
		for th in throttles:
			var r: Dictionary = await _one(model, th)
			angles.append(r["angle"])
			notes.append(r["how"])
			print("THROTTLE %s at %3.0f%%: slide %4.0f deg (%s), %4.1f km/h, tyres %4.1f m/s ahead, gear %d" % [
				model, th * 100.0, r["angle"], r["how"], r["kmh"], r["spin"], r["gear"]])
		# The band where the throttle steers: the run of throttles that held a
		# slide, and whether the angle climbs through it. Past it the hands'
		# countersteer can't keep up (a player adds lock, or lifts).
		var band: Array[int] = []
		for i in notes.size():
			if notes[i] == "held":
				band.append(i)
		var climbs := band.size() >= 2
		for k in range(1, band.size()):
			if angles[band[k]] < angles[band[k - 1]] + 1.0:
				climbs = false
		var where := "no throttle held a slide" if band.is_empty() else "held from %.0f%% to %.0f%%" % [throttles[band[0]] * 100.0, throttles[band[band.size() - 1]] * 100.0]
		print("THROTTLE verdict %s: %s; %s, %s" % [model,
			", ".join(angles.map(func(a: float) -> String: return "%.0f" % a)), where,
			"more throttle, more angle" if climbs else "the angle doesn't follow the throttle"])
	quit()


func _one(model: String, hold: float) -> Dictionary:
	var car := Car.new()
	car.model_id = model
	root.add_child(car)
	car.global_transform = Transform3D(Basis.IDENTITY, Vector3(0, 0.3, 0))
	car.driver = _driver
	car.traction_assist = 0
	car.steer_assist = 0
	for i in 90:
		await physics_frame
	car.linear_velocity = Vector3(0, 0, -40.0 / 3.6)
	for i in 5:
		await physics_frame
	var dt := 1.0 / Engine.physics_ticks_per_second
	var t := 0.0
	var spun := false
	var angle_sum := 0.0
	var angle_n := 0
	while t < 6.0:
		var beta := _beta(car)
		var steer := 0.0
		var throttle := 1.0
		if t < 0.6:
			steer = 1.0
		elif t < 2.0:
			steer = clampf(0.6 - 2.6 * beta - 0.25 * car.angular_velocity.y, -1.0, 1.0)
			throttle = clampf(1.0 - (beta - deg_to_rad(28.0)) * 6.0, 0.0, 1.0)
		else:
			steer = clampf(0.6 - 2.6 * beta - 0.25 * car.angular_velocity.y, -1.0, 1.0)
			throttle = hold
			if absf(beta) > deg_to_rad(90.0):
				spun = true
			if t > 4.5:
				angle_sum += rad_to_deg(beta)
				angle_n += 1
		_press("steer_left", maxf(steer, 0.0))
		_press("steer_right", maxf(-steer, 0.0))
		_press("accelerate", throttle)
		await physics_frame
		t += dt
	var angle := angle_sum / maxf(angle_n, 1)
	var how := "spun" if spun else ("gripped up" if angle < 6.0 else "held")
	var r := {"angle": angle, "how": how, "kmh": car.speed * 3.6, "spin": car._driven_spin(), "gear": car.gear}
	for a: String in ["steer_left", "steer_right", "accelerate"]:
		Input.action_release(a)
	car.queue_free()
	await physics_frame
	return r


## The slide angle (radians): + with the tail out to the right in a left turn.
func _beta(car: Car) -> float:
	var fwd := -car.global_transform.basis.z
	var v := car.linear_velocity
	var flat := Vector2(v.x, v.z)
	if flat.length() < 1.0:
		return 0.0
	return -flat.angle_to(Vector2(fwd.x, fwd.z))


func _press(action: String, strength: float) -> void:
	if strength > 0.0:
		Input.action_press(action, strength)
	else:
		Input.action_release(action)
