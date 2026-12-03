extends SceneTree
## Holds a power slide round a big circle on a flat pad, the way a player
## drifts a roundabout with the help off: in at 40 km/h, turn in, floor it,
## countersteer to hold the tail out at about 25 degrees and ease the
## throttle when it's past 40. Prints every quarter second the speed, the
## slide angle, the gear and revs, and whether it's on the limiter, then
## how long it spent on the limiter and how far it got round.
##
##   godot --headless --fixed-fps 60 --path . --script res://tools/drift_check.gd -- [--car=pony_gt] [--secs=10] [--manual=2]
##
## `--manual=2` holds second by hand instead of the automatic. A rear-driver
## should hold the slide in second or third without sitting on the limiter
## (the automatic shifts on the spinning tyres, Car.SHAFT_KMH, LIT_HOLD).
## One "DRIFT" line per quarter second and a "DRIFT done" line.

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
	box.size = Vector3(600, 2, 600)
	var cs := CollisionShape3D.new()
	cs.shape = box
	cs.position = Vector3(0, -1, 0)
	pad.add_child(cs)
	root.add_child(pad)
	root.add_child(_driver)
	var car := Car.new()
	car.model_id = str(args.get("car", "pony_gt"))
	root.add_child(car)
	car.global_transform = Transform3D(Basis.IDENTITY, Vector3(0, 0.3, 0))
	car.driver = _driver
	car.traction_assist = 0
	car.steer_assist = 0
	var manual := int(args.get("manual", "0"))
	for i in 90:
		await physics_frame
	car.linear_velocity = Vector3(0, 0, -40.0 / 3.6)
	for i in 5:
		await physics_frame
	if manual > 0:
		car.manual_gears = true
		car.gear = manual
	var t := 0.0
	var secs := float(args.get("secs", "10"))
	var step := 0
	var limiter := 0.0
	var yaw0 := car.global_rotation.y
	var turned := 0.0
	var last_yaw := yaw0
	var shifts := 0
	var g := car.gear
	while t < secs:
		var fwd := -car.global_transform.basis.z
		var v := car.linear_velocity
		var flat := Vector2(v.x, v.z)
		# The slide angle: + with the nose pointing in (left) of the way it's going.
		var beta := 0.0
		if flat.length() > 1.0:
			beta = Vector2(flat).angle_to(Vector2(fwd.x, fwd.z))
		var steer := 0.0
		var throttle := 1.0
		if t < 0.6:
			steer = 1.0 # turn in
		else:
			# Countersteer by the slide: at 25 degrees the wheels about straight.
			var slide := -beta
			steer = clampf(0.6 - 2.6 * slide - 0.25 * car.angular_velocity.y, -1.0, 1.0)
			throttle = clampf(1.0 - (slide - deg_to_rad(28.0)) * 6.0, 0.0, 1.0)
		_press("steer_left", maxf(steer, 0.0))
		_press("steer_right", maxf(-steer, 0.0))
		_press("accelerate", throttle)
		await physics_frame
		t += 1.0 / Engine.physics_ticks_per_second
		step += 1
		if car.at_limiter():
			limiter += 1.0 / Engine.physics_ticks_per_second
		var y := car.global_rotation.y
		turned += absf(wrapf(y - last_yaw, -PI, PI))
		last_yaw = y
		if car.gear != g:
			shifts += 1
			g = car.gear
		if step % 15 == 0:
			print("DRIFT %s %5.2f s %5.1f km/h slide %4.0f deg gear %d %4.0f rpm%s, tyres %4.1f m/s ahead" % [
				car.model_id, t, car.speed * 3.6, rad_to_deg(-beta), car.gear, car.rpm, " LIMITER" if car.at_limiter() else "",
				car._driven_spin()])
	print("DRIFT done %s: on the limiter %.1f s of %.0f, %d shifts, turned %.0f degrees, %.1f km/h at the end" % [
		car.model_id, limiter, secs, shifts, rad_to_deg(turned), car.speed * 3.6])
	for a: String in ["steer_left", "steer_right", "accelerate"]:
		Input.action_release(a)
	quit()


func _press(action: String, strength: float) -> void:
	if strength > 0.0:
		Input.action_press(action, strength)
	else:
		Input.action_release(action)
