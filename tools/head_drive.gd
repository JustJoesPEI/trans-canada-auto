extends SceneTree
## Drives a car down a test strip (as tools/rumble_drive.gd: idle, a
## launch, braking, two kerbs, a cruise, a hard swerve, gravel, rough
## grass, a handbrake turn, a wall) with the driver's-seat head on it
## (DriverHead) and says what the head did in each part: how far it leaned
## and which way (cm: + right, + up, + back), how far it looked into the
## turn, the kicks through the seat, the steadied horizon (how much of the
## car's quick tilt it left out) and how jerky the view was (the biggest
## change in how fast it turned, frame to frame). Fails if a part that
## should be still isn't, one that should be felt isn't, or anything runs
## away. No screen needed:
##
##   godot --headless --fixed-fps 60 --path . --script res://tools/head_drive.gd -- [--car=civique] [--trace] [--head=1.0]
##
## --head is SeatSettings.head (0 bolted to the car, 1 as tuned).

var _driver := Node3D.new()
var _car: Car
var _head := DriverHead.new()
var _phase := ""
var _stats := {}
var _order: Array[String] = []
var _trace := false
var _fails: Array[String] = []
var _hold := -1.0
var _steer := 0.0
var _prev_basis := Basis.IDENTITY
var _prev_w := Vector3.ZERO
var _have_prev := 0


func _initialize() -> void:
	_run.call_deferred()


func _pad(kind: int, z0: float, z1: float) -> void:
	var b := StaticBody3D.new()
	b.collision_layer = Layers.GROUND
	var box := BoxShape3D.new()
	box.size = Vector3(600, 2, z0 - z1)
	var cs := CollisionShape3D.new()
	cs.shape = box
	cs.position = Vector3(0, -1, (z0 + z1) * 0.5)
	b.add_child(cs)
	if kind != GroundMap.PAVED:
		GroundMap.uniform(kind).attach(b)
	root.add_child(b)


func _kerb(z: float) -> void:
	var b := StaticBody3D.new()
	b.collision_layer = Layers.GROUND
	var box := BoxShape3D.new()
	box.size = Vector3(600, 0.12, 0.35)
	var cs := CollisionShape3D.new()
	cs.shape = box
	cs.position = Vector3(0, 0.06, z)
	b.add_child(cs)
	root.add_child(b)


func _run() -> void:
	var id := "civique"
	SeatSettings.ensure_loaded()
	SeatSettings.head = 1.0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--car="):
			id = a.trim_prefix("--car=")
		elif a == "--trace":
			_trace = true
		elif a.begins_with("--head="):
			SeatSettings.head = float(a.trim_prefix("--head="))
		elif a.begins_with("--physics="):
			Engine.physics_ticks_per_second = int(a.trim_prefix("--physics="))
	_pad(GroundMap.PAVED, 50.0, -600.0)
	_pad(GroundMap.GRAVEL, -600.0, -760.0)
	_pad(GroundMap.ROUGH, -760.0, -1400.0)
	_kerb(-140.0)
	_kerb(-152.0)
	var cam := Camera3D.new()
	root.add_child(cam)
	root.add_child(_driver)
	physics_frame.connect(_drive)
	process_frame.connect(_sample)

	_car = Car.new()
	_car.model_id = id
	root.add_child(_car)
	_car.global_transform = Transform3D(Basis.IDENTITY, Vector3(0, 0.3, 0))
	await _wait(1.2)
	_car.driver = _driver
	_head.reset(_car)
	_phase = "idle"
	await _wait(2.0)
	_phase = "launch"
	Input.action_press("accelerate")
	await _until(func() -> bool: return _car.speed * 3.6 > 60.0, 15.0)
	_phase = "brake"
	Input.action_release("accelerate")
	Input.action_press("brake_reverse", 0.8)
	await _until(func() -> bool: return _car.speed * 3.6 < 40.0, 6.0)
	Input.action_release("brake_reverse")
	_hold = 45.0
	_phase = "roll on"
	await _until(func() -> bool: return _car.global_position.z < -130.0, 15.0)
	_phase = "kerbs"
	await _until(func() -> bool: return _car.global_position.z < -160.0, 5.0)
	_phase = "pull"
	_hold = 70.0
	await _until(func() -> bool: return _car.speed * 3.6 > 66.0, 15.0)
	_phase = "cruise"
	await _until(func() -> bool: return _car.global_position.z < -380.0, 15.0)
	_phase = "swerve"
	_hold = 80.0
	for side in [1.0, -1.0, 1.0]:
		_steer = side
		await _wait(0.6)
	_steer = 0.0
	await _wait(0.6)
	_phase = "coast"
	_hold = 50.0
	await _until(func() -> bool: return _car.global_position.z < -610.0, 15.0)
	_phase = "gravel"
	await _until(func() -> bool: return _car.global_position.z < -750.0, 15.0)
	_hold = 40.0
	await _until(func() -> bool: return _car.global_position.z < -790.0, 15.0)
	_phase = "grass"
	await _until(func() -> bool: return _car.global_position.z < -900.0, 15.0)
	_hold = -1.0
	_release()
	_phase = "handbrake"
	Input.action_press("accelerate", 0.5)
	Input.action_press("steer_left")
	Input.action_press("handbrake")
	await _wait(1.0)
	Input.action_release("handbrake")
	Input.action_release("steer_left")
	Input.action_release("accelerate")
	_phase = "settle"
	await _wait(2.5)
	var fwd := -_car.global_basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	var wall := StaticBody3D.new()
	wall.collision_layer = Layers.SOLID
	var wb := BoxShape3D.new()
	wb.size = Vector3(40, 3, 1)
	var ws := CollisionShape3D.new()
	ws.shape = wb
	wall.add_child(ws)
	root.add_child(wall)
	var at := _car.global_position + fwd * 30.0
	wall.global_transform = Transform3D(Basis.looking_at(fwd, Vector3.UP), Vector3(at.x, 1.5, at.z))
	_phase = "crash"
	Input.action_press("accelerate")
	await _until(func() -> bool: return _car.speed < 1.0 and _car.global_position.distance_to(at) < 6.0, 8.0)
	Input.action_release("accelerate")
	await _wait(1.0)
	_phase = ""
	_report()
	if _fails.is_empty():
		print("head_drive: ok")
	else:
		for f in _fails:
			print("FAIL: ", f)
	quit(1 if not _fails.is_empty() else 0)


func _release() -> void:
	for a in ["accelerate", "brake_reverse", "steer_left", "steer_right"]:
		Input.action_release(a)


func _drive() -> void:
	if _hold < 0.0 or _car == null:
		return
	var err := _hold - _car.speed * 3.6
	Input.action_release("accelerate")
	Input.action_release("brake_reverse")
	if err > 0.0:
		Input.action_press("accelerate", clampf(err / 10.0, 0.15, 1.0))
	elif err < -3.0:
		Input.action_press("brake_reverse", clampf(-err / 20.0, 0.1, 0.8))
	Input.action_release("steer_left")
	Input.action_release("steer_right")
	if _steer > 0.0:
		Input.action_press("steer_left", _steer)
	elif _steer < 0.0:
		Input.action_press("steer_right", -_steer)


## The head each frame, as CameraRig places it, and what it did.
func _sample() -> void:
	if _phase == "" or _car == null or _car.driver == null:
		return
	var dt := root.get_process_delta_time() # the real frame: at 30 fps, 1/30 s
	var xf := _car.get_global_transform_interpolated()
	var body := _car.seat.get_parent() as Node3D
	var t := _head.place(_car, xf, body.transform * _car.eye_point(), Vector2.ZERO, dt)
	if not t.origin.is_finite() or not t.basis.x.is_finite():
		_fails.append("%s: the head went to NaN" % _phase)
		return
	if not _stats.has(_phase):
		_order.append(_phase)
		_stats[_phase] = {"n": 0, "lean": Vector3.ZERO, "leanmin": Vector3.ZERO, "turn": 0.0, "kick": 0.0, "steady": 0.0, "jerk": 0.0, "hum": 0.0, "kmh": 0.0}
	var st: Dictionary = _stats[_phase]
	st["n"] += 1
	var l := _head._lean * 100.0
	st["lean"] = Vector3(maxf(st["lean"].x, l.x), maxf(st["lean"].y, l.y), maxf(st["lean"].z, l.z))
	st["leanmin"] = Vector3(minf(st["leanmin"].x, l.x), minf(st["leanmin"].y, l.y), minf(st["leanmin"].z, l.z))
	st["turn"] = maxf(st["turn"], absf(rad_to_deg(_head._turn)))
	st["kick"] = maxf(st["kick"], absf(_head._bump.x) * 100.0)
	st["hum"] = maxf(st["hum"], _head._hum(_car) * 1000.0)
	st["kmh"] = maxf(st["kmh"], absf(_car.speed) * 3.6)
	# How much of the car's tilt (relative to its heading) the view left out.
	var car_tilt := rad_to_deg(DriverHead._split(xf.basis.get_rotation_quaternion())[1].get_angle())
	var view_tilt := rad_to_deg(DriverHead._split(t.basis.get_rotation_quaternion())[1].get_angle())
	st["steady"] = maxf(st["steady"], car_tilt - view_tilt)
	# Jerk: the change in turn rate (deg/s) frame to frame, past the first frames.
	if _have_prev > 0:
		var d := (_prev_basis.inverse() * t.basis).get_rotation_quaternion()
		var w := d.get_axis() * d.get_angle() / dt if d.get_angle() > 1e-6 else Vector3.ZERO
		if _have_prev > 2 and st["n"] > 3:
			st["jerk"] = maxf(st["jerk"], rad_to_deg((w - _prev_w).length()))
		_prev_w = w
	_prev_basis = t.basis
	_have_prev += 1
	if _trace:
		print("%-9s %5.1f km/h lean %s cm turn %.1f° kick %.2f cm" % [_phase, _car.speed * 3.6, l.snappedf(0.1), rad_to_deg(_head._turn), _head._bump.x * 100.0])


func _report() -> void:
	print("\n%-10s %5s  %-24s %-24s %6s %6s %7s %6s %8s" % ["part", "km/h", "lean max (cm)", "lean min (cm)", "turn°", "kick", "steady°", "hum mm", "jerk°/s"])
	for p in _order:
		var st: Dictionary = _stats[p]
		print("%-10s %5.0f  %-24s %-24s %6.1f %6.2f %7.2f %6.2f %8.1f" % [p, st["kmh"], str(st["lean"].snappedf(0.1)), str(st["leanmin"].snappedf(0.1)), st["turn"], st["kick"], st["steady"], st["hum"], st["jerk"]])
	var k := SeatSettings.head
	if k <= 0.0:
		for p in _order:
			_expect_le(p, "turn", 0.01, "head movement off: no turn-in")
			if (_stats[p]["lean"] as Vector3).length() > 0.01:
				_fails.append("%s: head movement off, but it leaned" % p)
		return
	_expect_le("idle", "kick", 0.05, "idling should be still")
	_expect_range("launch", "lean", 2, 0.8, 5.0, "pulling away should sink the head back")
	_expect_range("brake", "leanmin", 2, -5.0, -0.8, "braking should nod the head forward")
	_expect_range("kerbs", "kick", -1, 0.3, 3.5, "the kerbs should come up through the seat")
	_expect_le("cruise", "kick", 0.1, "a steady cruise should be still")
	_expect_le("cruise", "turn", 0.5, "straight ahead, no turn-in")
	_expect_range("swerve", "turn", -1, 3.0, 12.0, "the eyes should go into the swerve")
	_expect_range("swerve", "lean", 0, 0.8, 6.0, "the head should sway out in the swerve")
	_expect_range("grass", "hum", -1, 0.5, 3.0, "rough grass should hum")
	_expect_le("crash", "jerk", 20000.0, "a crash is a knock, not a teleport")
	for p in _order:
		if float(_stats[p]["jerk"]) > 4000.0 and p != "crash" and p != "kerbs":
			_fails.append("%s: the view jerked (%.0f deg/s change in a frame)" % [p, _stats[p]["jerk"]])


func _expect_le(p: String, key: String, hi: float, why: String) -> void:
	if not _stats.has(p):
		_fails.append("%s: never got there" % p)
		return
	var v := float(_stats[p][key])
	if v > hi:
		_fails.append("%s: %s %.2f, wanted at most %.2f (%s)" % [p, key, v, hi, why])


func _expect_range(p: String, key: String, axis: int, lo: float, hi: float, why: String) -> void:
	if not _stats.has(p):
		_fails.append("%s: never got there" % p)
		return
	var v: float = float(_stats[p][key]) if axis < 0 else float((_stats[p][key] as Vector3)[axis])
	if v < lo or v > hi:
		_fails.append("%s: %s %.2f, wanted %.2f..%.2f (%s)" % [p, key, v, lo, hi, why])


func _wait(seconds: float) -> void:
	await create_timer(seconds, true, true).timeout


func _until(cond: Callable, limit: float) -> void:
	var t := 0.0
	while not cond.call() and t < limit:
		await physics_frame
		t += 1.0 / float(Engine.physics_ticks_per_second)
