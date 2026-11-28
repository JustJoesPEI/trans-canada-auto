extends SceneTree
## Drives a road vehicle (not a forklift: it can't make the speeds or the
## kerbs) down a test strip and says what the controller's motors
## were asked for along the way (DriveRumble), with no controller needed:
##
##   godot --headless --fixed-fps 60 --path . --script res://tools/rumble_drive.gd -- [--car=pony_gt] [--trace]
##
## Idles, launches flat out (wheelspin, the shifts), cruises, goes over two
## kerbs, swerves hard at speed (the tyres at their limit), runs onto
## gravel and then rough grass, throws a handbrake turn, and drives into a
## wall. For each part: the most and the average each motor got, what made
## it (grip, ground, engine, kicks, thud), and how often it went out to the
## controller (Rumble.hold sends only on a change you'd feel). It fails if
## a part that should be quiet isn't, or one that should be felt isn't, and
## says how long DriveRumble.step takes. --trace prints every step.
## --physics=30 steps the physics 30 times a second, as Low does.

var _driver := Node3D.new()
var _car: Car
var _phase := ""
var _stats := {}
var _order: Array[String] = []
var _trace := false
var _fails: Array[String] = []
var _hold := -1.0 ## km/h to hold (throttle and brake each step), or -1
var _steer := 0.0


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
	var id := "pony_gt"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--car="):
			id = a.trim_prefix("--car=")
		elif a == "--trace":
			_trace = true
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
	InputDevice.controller = true # as if a controller's in use
	AimSettings.ensure_loaded()
	AimSettings.vibration = true
	DriveRumble.record = true
	Rumble.fake_now = 0.0
	physics_frame.connect(_sample)

	_car = Car.new()
	_car.model_id = id
	root.add_child(_car)
	_car.global_transform = Transform3D(Basis.IDENTITY, Vector3(0, 0.3, 0))
	await _wait(1.2)
	_car.driver = _driver
	_phase = "idle"
	await _wait(2.0)
	_phase = "launch"
	Input.action_press("accelerate")
	await _until(func() -> bool: return _car.speed * 3.6 > 60.0, 15.0)
	_phase = "slow down"
	_hold = 45.0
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
	_phase = "to grass"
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
	# A wall just ahead, then into it.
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
	await _wait(0.6)
	_phase = "out"
	_car.driver = null
	await _wait(0.5)
	_phase = ""
	_report()
	_cost()
	if _fails.is_empty():
		print("rumble_drive: ok")
	else:
		for f in _fails:
			print("FAIL: ", f)
	quit(1 if not _fails.is_empty() else 0)


func _release() -> void:
	for a in ["accelerate", "brake_reverse", "steer_left", "steer_right"]:
		Input.action_release(a)


## Throttle and brake to hold _hold km/h, and the stick at _steer.
func _drive() -> void:
	if _hold < 0.0:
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


func _sample() -> void:
	Rumble.fake_now += 1.0 / float(Engine.physics_ticks_per_second)
	if _phase == "" or _car == null:
		return
	_drive()
	if not _stats.has(_phase):
		_order.append(_phase)
		_stats[_phase] = {"n": 0, "w": 0.0, "s": 0.0, "wmax": 0.0, "smax": 0.0, "parts": {}, "sends0": Rumble.sends, "kmh": 0.0}
	var st: Dictionary = _stats[_phase]
	var on := _car.driver != null
	var w := DriveRumble.weak if on else 0.0
	var s := DriveRumble.strong if on else 0.0
	st["n"] += 1
	st["w"] += w
	st["s"] += s
	if st["n"] > 3: # (the first steps still carry the part before)
		st["wmax"] = maxf(st["wmax"], w)
		st["smax"] = maxf(st["smax"], s)
	st["kmh"] = maxf(st["kmh"], absf(_car.speed) * 3.6)
	st["sends"] = Rumble.sends - int(st["sends0"])
	if on:
		for k in DriveRumble.parts:
			st["parts"][k] = maxf(float(st["parts"].get(k, 0.0)), float(DriveRumble.parts[k]))
	if _trace and on:
		print("%-9s %5.1f km/h  weak %.2f  strong %.2f  %s" % [_phase, _car.speed * 3.6, w, s, DriveRumble.parts])


func _report() -> void:
	print("\n%-10s %6s %11s %11s %6s  %s" % ["part", "km/h", "weak max/av", "strong max/av", "sends", "made by (most)"])
	for p in _order:
		var st: Dictionary = _stats[p]
		var n := maxf(float(st["n"]), 1.0)
		var secs := n / float(Engine.physics_ticks_per_second)
		var made := []
		for k in st["parts"]:
			if k != "slide" and float(st["parts"][k]) > 0.02:
				made.append("%s %.2f" % [k, st["parts"][k]])
		print("%-10s %6.0f   %.2f/%.2f   %.2f/%.2f  %4d (%4.1f/s)  %s" % [p, st["kmh"], st["wmax"], st["w"] / n, st["smax"], st["s"] / n,
			st.get("sends", 0), float(st.get("sends", 0)) / secs, ", ".join(made)])
	# What should be felt, and what shouldn't: still driving normally (no
	# engine, no gears, not pulling away hard or a steady cruise), a hint at
	# the steering help's limit, light off the road, kerbs and crashes the
	# strong moments.
	_expect("idle", "wmax", 0.0, 0.05, "idling should be still")
	_expect("launch", "wmax", 0.0, 0.15, "pulling away hard isn't a burnout")
	_expect("pull", "wmax", 0.0, 0.15, "speeding up should be still")
	_expect("cruise", "wmax", 0.0, 0.05, "a steady cruise should be still")
	_expect("cruise", "smax", 0.0, 0.05, "a steady cruise should be still")
	_expect("kerbs", "smax", 0.2, 0.6, "the kerbs should knock, not slam")
	_expect("swerve", "wmax", 0.0, 0.25, "full lock with the help on: a hint at most")
	_expect("gravel", "smax", 0.05, 0.35, "gravel: a light rumble")
	_expect("grass", "smax", 0.08, 0.45, "rough grass: a light rumble")
	_expect("handbrake", "wmax", 0.25, 2.0, "a handbrake slide should buzz")
	_expect("crash", "smax", 0.3, 1.0, "the crash should thud (a bus less: it hardly slows)")
	_expect("out", "wmax", 0.0, 0.001, "out of the car it should stop")
	for p in _order:
		var st: Dictionary = _stats[p]
		var secs := float(st["n"]) / float(Engine.physics_ticks_per_second)
		if secs > 0.5 and float(st.get("sends", 0)) / secs > 1.0 / Rumble.MIN_GAP + 1.0:
			_fails.append("%s: %d sends in %.1f s, more than one every %.2f s" % [p, st["sends"], secs, Rumble.MIN_GAP])


func _expect(p: String, key: String, lo: float, hi: float, why: String) -> void:
	if not _stats.has(p):
		_fails.append("%s: never got there" % p)
		return
	var v := float(_stats[p][key])
	if v < lo or v > hi:
		_fails.append("%s: %s %.2f, wanted %.2f..%.2f (%s)" % [p, key, v, lo, hi, why])


func _cost() -> void:
	_car.driver = _driver
	var u := Time.get_ticks_usec()
	for i in 2000:
		DriveRumble.step(_car, 1.0 / 60.0, 0.0)
	var per := float(Time.get_ticks_usec() - u) / 2000.0
	DriveRumble.record = false
	u = Time.get_ticks_usec()
	for i in 2000:
		DriveRumble.step(_car, 1.0 / 60.0, 0.0)
	var bare := float(Time.get_ticks_usec() - u) / 2000.0
	InputDevice.controller = false
	u = Time.get_ticks_usec()
	for i in 2000:
		DriveRumble.step(_car, 1.0 / 60.0, 0.0)
	var keyboard := float(Time.get_ticks_usec() - u) / 2000.0
	_car.driver = null
	print("\nDriveRumble.step: %.1f us a step (%.1f us recording for this tool; %.2f us on a keyboard, where it does nothing)" % [bare, per, keyboard])


func _wait(seconds: float) -> void:
	var t := 0.0
	while t < seconds:
		await physics_frame
		t += 1.0 / float(Engine.physics_ticks_per_second)


func _until(cond: Callable, limit: float) -> void:
	var t := 0.0
	while t < limit and not cond.call():
		await physics_frame
		t += 1.0 / float(Engine.physics_ticks_per_second)
