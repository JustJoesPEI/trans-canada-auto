extends SceneTree
## Drives each car on a flat test pad with scripted inputs and prints how it
## performs, so changes to the physics or the car settings can be checked:
##
##   godot --headless --path . --script res://tools/car_test.gd -- [--car=civique] [--parts=a,b]
##
## Measures: how it settles at rest, 0-100 km/h, top speed, braking from
## 100, cornering grip at 60 km/h, a handbrake turn, and a jump (time in the
## air off a ramp at 90 km/h); then the manual gearbox (DriveSettings
## "manual"): 0-100 shifting up near the redline, a shift down refused at
## speed when it'd over-rev, and back in first once stopped. One "CARTEST"
## line per result.

var _pad: StaticBody3D
var _driver := Node3D.new()


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := {}
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	var cars: Array = [str(args["car"])] if args.has("car") else ["civique", "pony_gt", "halfton"]
	var parts: Array[String] = []
	if args.has("parts"):
		for p in str(args["parts"]).split(","):
			parts.append(p)
	_build_pad()
	root.add_child(_driver)
	for id: String in cars:
		await _test(id, parts)
		await _manual(id, parts)
	quit()


func _build_pad() -> void:
	_pad = StaticBody3D.new()
	_pad.collision_layer = Layers.GROUND
	var floor_shape := BoxShape3D.new()
	floor_shape.size = Vector3(400, 2, 6000)
	var cs := CollisionShape3D.new()
	cs.shape = floor_shape
	cs.position = Vector3(0, -1, -2900)
	_pad.add_child(cs)
	# A ramp for the jump test, off to the side of the straight: 4 m long,
	# up 0.6 m, then a sheer drop.
	var ramp := ConvexPolygonShape3D.new()
	ramp.points = PackedVector3Array([
		Vector3(-4, 0, 0), Vector3(4, 0, 0), Vector3(-4, 0, -6), Vector3(4, 0, -6),
		Vector3(-4, 0.7, -6), Vector3(4, 0.7, -6)])
	var rs := CollisionShape3D.new()
	rs.shape = ramp
	rs.position = Vector3(100, 0, -300)
	_pad.add_child(rs)
	root.add_child(_pad)


func _spawn(id: String, parts: Array[String], at: Vector3) -> Car:
	var car := Car.new()
	car.model_id = id
	car.parts = parts
	root.add_child(car)
	car.global_transform = Transform3D(Basis.IDENTITY, at)
	car.driver = _driver
	# A camera riding along, so the car draws its body's sway (Car._sway_body,
	# near the camera only): "seen" is the springs' tilt and the sway together.
	var cam := Camera3D.new()
	car.add_child(cam)
	cam.position = Vector3(0, 2.0, 6.0)
	cam.current = true
	return car


func _hold(action: String, on: bool, strength := 1.0) -> void:
	if on:
		Input.action_press(action, strength)
	else:
		Input.action_release(action)


func _release_all() -> void:
	for a in ["accelerate", "brake_reverse", "steer_left", "steer_right", "handbrake", "shift_up", "shift_down"]:
		Input.action_release(a)


func _test(id: String, parts: Array[String]) -> void:
	var name := id + ("+" + ",".join(parts) if not parts.is_empty() else "")
	# --- settling: drop it on the pad and watch it come to rest -----------------
	var car := _spawn(id, parts, Vector3(0, 0.3, 0))
	var max_bob := 0.0
	for i in 180:
		await physics_frame
		if i > 90:
			max_bob = maxf(max_bob, absf(car.linear_velocity.y))
	var rest_y := car.global_position.y
	print("CARTEST %s settle: body at %.3f m, still moving %.3f m/s after 1.5 s, wheels down %d" % [name, rest_y, max_bob, car.wheels_down])

	# --- 0-100 and top speed ---------------------------------------------------------
	_hold("accelerate", true)
	var t := 0.0
	var t100 := -1.0
	var top := 0.0
	var max_pitch := 0.0
	var seen_pitch := 0.0
	while t < 45.0:
		await physics_frame
		t += 1.0 / Engine.physics_ticks_per_second
		var kmh := car.speed * 3.6
		top = maxf(top, kmh)
		if t100 < 0.0 and kmh >= 100.0:
			t100 = t
		max_pitch = maxf(max_pitch, absf(car.global_basis.get_euler().x))
		seen_pitch = maxf(seen_pitch, absf(car.global_basis.get_euler().x + car.body_sway().y))
	print("CARTEST %s 0-100 km/h: %.1f s, top speed %.0f km/h (gear %d, %.0f rpm), most squat %.1f deg (seen %.1f)" % [name, t100, top, car.gear, car.rpm, rad_to_deg(max_pitch), rad_to_deg(seen_pitch)])

	# --- braking from 100 ------------------------------------------------------------
	_release_all()
	_hold("brake_reverse", true)
	while car.speed * 3.6 > 101.0:
		await physics_frame
	var start := car.global_position
	var dive := 0.0
	var seen_dive := 0.0
	var stopped_at := -1
	var after := 0.0
	var i_brake := 0
	var stop_dist := 0.0
	while car.speed > 0.3 or (stopped_at >= 0 and i_brake - stopped_at < 90):
		await physics_frame
		i_brake += 1
		var e := car.global_basis.get_euler().x
		if car.speed > 0.3:
			dive = maxf(dive, absf(e))
			seen_dive = maxf(seen_dive, absf(e + car.body_sway().y))
		else:
			if stopped_at < 0:
				stopped_at = i_brake
				stop_dist = start.distance_to(car.global_position)
				# Held still on the handbrake (the brake held at a stop reverses).
				_hold("brake_reverse", false)
				_hold("handbrake", true)
			# The rock back once it's stopped (nose up past level).
			after = maxf(after, e + car.body_sway().y)
	print("CARTEST %s braking 100-0: %.1f m, most dive %.1f deg (seen %.1f, rocks back %.1f once stopped)" % [name, stop_dist, rad_to_deg(dive), rad_to_deg(seen_dive), rad_to_deg(after)])
	_release_all()
	car.queue_free()
	await physics_frame

	# --- cornering: hold 60 km/h and steer full left, see what it can take ------
	car = _spawn(id, parts, Vector3(0, 0.3, 0))
	for i in 60:
		await physics_frame
	_hold("accelerate", true)
	while car.speed * 3.6 < 60.0:
		await physics_frame
	var peak_lat := 0.0
	var roll := 0.0
	var seen_roll := 0.0
	_hold("steer_left", true)
	for i in 180:
		await physics_frame
		# Keep the speed about 60 with the throttle.
		_hold("accelerate", car.speed * 3.6 < 60.0, 0.6)
		var lat := absf(car.speed * car.angular_velocity.y) / 9.81
		peak_lat = maxf(peak_lat, lat)
		roll = maxf(roll, absf(car.global_basis.get_euler().z))
		seen_roll = maxf(seen_roll, absf(car.global_basis.get_euler().z + car.body_sway().x))
	print("CARTEST %s cornering at 60 km/h: %.2f g, most lean %.1f deg (seen %.1f)" % [name, peak_lat, rad_to_deg(roll), rad_to_deg(seen_roll)])

	# --- handbrake turn from 50 ---------------------------------------------------------
	_release_all()
	for i in 120:
		await physics_frame
		_hold("accelerate", car.speed * 3.6 < 50.0)
	var yaw0 := car.global_basis.get_euler().y
	var turned := 0.0
	var last := yaw0
	_release_all()
	_hold("handbrake", true)
	_hold("steer_left", true)
	for i in 90:
		await physics_frame
		var y := car.global_basis.get_euler().y
		turned += absf(angle_difference(last, y))
		last = y
	_release_all()
	_hold("brake_reverse", true)
	for i in 120:
		await physics_frame
		var y2 := car.global_basis.get_euler().y
		turned += absf(angle_difference(last, y2))
		last = y2
	print("CARTEST %s handbrake turn from 50: swung round %.0f deg" % [name, rad_to_deg(turned)])
	_release_all()
	car.queue_free()
	await physics_frame

	# --- the jump: 90 km/h up a 0.7 m ramp ---------------------------------------------------
	car = _spawn(id, parts, Vector3(100, 0.3, -120))
	for i in 60:
		await physics_frame
	_hold("accelerate", true)
	var air := 0.0
	var longest := 0.0
	var peak_y := 0.0
	var landed_upright := true
	for i in 900:
		await physics_frame
		_hold("accelerate", car.speed * 3.6 < 90.0)
		if car.global_position.z < -260.0:
			if car.wheels_down == 0:
				air += 1.0 / Engine.physics_ticks_per_second
				longest = maxf(longest, air)
			else:
				air = 0.0
			peak_y = maxf(peak_y, car.global_position.y)
		if car.global_position.z < -420.0:
			break
	landed_upright = car.global_basis.y.y > 0.9
	print("CARTEST %s jump at 90 km/h: %.2f s in the air, %.1f m high, landed %s" % [name, longest, peak_y, "upright" if landed_upright else "badly"])
	_release_all()
	car.queue_free()
	await physics_frame


## The manual gearbox: flat out, shifting up at 95% of the redline (the way
## a player keeps it on the boil), then a shift down to second at speed
## (refused: it would over-rev), then stopped (back in first).
func _manual(id: String, parts: Array[String]) -> void:
	var name := id + ("+" + ",".join(parts) if not parts.is_empty() else "")
	var was := DriveSettings.manual_on()
	DriveSettings.manual = true
	var car := _spawn(id, parts, Vector3(-60, 0.3, 0))
	for i in 90:
		await physics_frame
	var redline := float(car.spec["engine"]["redline_rpm"])
	_hold("accelerate", true)
	var t := 0.0
	var t100 := -1.0
	var shifts: Array[String] = []
	var held := 0 # (a press is held a few steps, as a finger does)
	while t < 30.0 and car.speed * 3.6 < 160.0:
		await physics_frame
		t += 1.0 / Engine.physics_ticks_per_second
		held -= 1
		if held == 0:
			Input.action_release("shift_up")
		if held <= 0 and car.rpm > redline * 0.95 and not car.is_shifting():
			shifts.append("%d@%.0f" % [car.gear, car.speed * 3.6])
			Input.action_press("shift_up")
			held = 4
		if t100 < 0.0 and car.speed * 3.6 >= 100.0:
			t100 = t
	var top_gear := car.gear
	var kmh := car.speed * 3.6
	_release_all()
	await physics_frame
	for i in top_gear - 2:
		Input.action_press("shift_down")
		for j in 4:
			await physics_frame
		Input.action_release("shift_down")
		for j in 30:
			await physics_frame
	var down_to := car.gear
	_hold("brake_reverse", true)
	while car.speed > 0.3:
		await physics_frame
	_hold("brake_reverse", false) # (held on, stopped, it'd reverse)
	for i in 10:
		await physics_frame
	var stopped_in := car.gear
	_release_all()
	print("CARTEST %s manual: 0-100 in %.1f s, shifted up (gear@km/h) %s; at %.0f km/h in %d, shifting down to 2 stopped at %d; stopped in %d" % [name, t100, " ".join(shifts), kmh, top_gear, down_to, stopped_in])
	car.queue_free()
	DriveSettings.manual = was
