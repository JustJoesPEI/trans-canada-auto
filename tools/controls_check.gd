extends SceneTree
## Checks the Controls menu's settings: rebinding a key (InputSetup.rebind)
## moves every action in its row, keeps the arrow keys and the controller,
## is saved and put back, and reset_keys() undoes it; and the mouse settings
## (AimSettings.mouse_sensitivity, invert_y) save and load; the driving
## help; and the pad's stick (DriveSettings stick_deadzone, stick_curve,
## stick_speed): starting as the game always had it, saved and loaded, the
## deadzone a real stick's reading through the input map, the curve and
## the speed in a car's steering.
##
##   godot --headless --path . --script res://tools/controls_check.gd
##
## Puts the real controls file back as it was. Exits non-zero on failure.

var _fails := 0
var _checks := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	_checks += 1
	if not ok:
		_fails += 1
	print(("ok    " if ok else "FAIL  ") + what)


func _keys(action: String) -> Array:
	var out := []
	for ev in InputMap.action_get_events(action):
		if ev is InputEventKey:
			out.append((ev as InputEventKey).physical_keycode)
	return out


func _has_joy(action: String) -> bool:
	for ev in InputMap.action_get_events(action):
		if ev is InputEventJoypadMotion or ev is InputEventJoypadButton:
			return true
	return false


func _run() -> void:
	var setup: Node = root.get_node("InputSetup")
	var path: String = setup.SAVE_PATH
	var kept := FileAccess.get_file_as_string(path) if FileAccess.file_exists(path) else ""
	setup.call("reset_keys")

	_check(_keys("accelerate") == [KEY_W, KEY_UP], "W and Up accelerate to start with")
	var ev := InputEventKey.new()
	ev.physical_keycode = KEY_I
	ev.pressed = true
	var shared: Array = setup.call("rebind", "forward", ev)
	_check(_keys("accelerate") == [KEY_I, KEY_UP], "forward on I: accelerate is I and Up")
	_check(_keys("move_forward") == [KEY_I, KEY_UP], "forward on I: walking forward is I and Up")
	_check(_has_joy("accelerate"), "the controller's trigger still accelerates")
	_check(shared.is_empty(), "I isn't used by anything else")
	_check(str(setup.call("binding_text", "forward")) == "I", "the row shows I (%s)" % setup.call("binding_text", "forward"))

	var h := InputEventKey.new()
	h.physical_keycode = KEY_H
	h.pressed = true
	shared = setup.call("rebind", "flip", h)
	_check(shared.has("Horn"), "H for flipping says the horn shares it (%s)" % [shared])

	var m := InputEventMouseButton.new()
	m.button_index = MOUSE_BUTTON_MIDDLE
	m.pressed = true
	setup.call("rebind", "fire", m)
	var fire_mouse := false
	for e in InputMap.action_get_events("fire"):
		if e is InputEventMouseButton and (e as InputEventMouseButton).button_index == MOUSE_BUTTON_MIDDLE:
			fire_mouse = true
		if e is InputEventMouseButton and (e as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			fire_mouse = false
	_check(fire_mouse, "fire moves from the left mouse button to the middle one")

	# Saved, and put back the next time: clear the map's change, then load.
	for row: Array in setup.REBIND:
		if row[0] == "forward":
			setup.call("_apply", row, {"key": KEY_W}) # as it starts...
	setup.call("_load_keys") # ...and the saved keys come back
	_check(_keys("accelerate").has(KEY_I), "the saved key comes back when the game starts")

	setup.call("reset_keys")
	_check(_keys("accelerate") == [KEY_W, KEY_UP], "reset puts W back")
	_check(str(setup.call("binding_text", "fire")) == "Left mouse button", "reset puts fire back on the left mouse button")

	AimSettings.reset_defaults()
	AimSettings.set_number("mouse_sensitivity", 1.7)
	AimSettings.invert_y = true
	AimSettings.save()
	AimSettings.load_saved()
	_check(is_equal_approx(AimSettings.mouse_sensitivity, 1.7), "mouse sensitivity saves")
	_check(AimSettings.invert_y and AimSettings.y_sign() == -1.0, "inverted looking saves")
	AimSettings.set_number("mouse_sensitivity", 99.0)
	_check(AimSettings.mouse_sensitivity == AimSettings.MOUSE_MAX, "mouse sensitivity stays in range")

	# The driving help: saved, and with it off a player's car gets its full
	# lock at speed back; "some" sits between.
	DriveSettings.steering = DriveSettings.OFF
	DriveSettings.traction = DriveSettings.OFF
	DriveSettings.save()
	DriveSettings._loaded = false
	DriveSettings.ensure_loaded()
	_check(DriveSettings.steering_level() == DriveSettings.OFF and DriveSettings.traction_level() == DriveSettings.OFF, "driving help off saves")
	var off_lock: float = await _lock_at_speed()
	DriveSettings.steering = DriveSettings.SOME
	DriveSettings.save()
	DriveSettings._loaded = false
	DriveSettings.ensure_loaded()
	_check(DriveSettings.steering_level() == DriveSettings.SOME, "some driving help saves")
	var some_lock: float = await _lock_at_speed()
	DriveSettings.steering = DriveSettings.FULL
	DriveSettings.traction = DriveSettings.FULL
	DriveSettings.save()
	var on_lock: float = await _lock_at_speed()
	_check(off_lock > on_lock * 1.5, "steering help off: the full lock at 80 km/h (%.1f deg, against %.1f deg with it full)" % [rad_to_deg(off_lock), rad_to_deg(on_lock)])
	_check(some_lock > on_lock * 1.15 and some_lock < off_lock, "some steering help: between (%.1f deg at 80 km/h)" % rad_to_deg(some_lock))
	# A file from before the levels (on or off) still reads.
	var old := ConfigFile.new()
	old.load(DriveSettings.SAVE_PATH)
	old.set_value(DriveSettings.SECTION, "steering_help", false)
	old.set_value(DriveSettings.SECTION, "traction_help", true)
	old.save(DriveSettings.SAVE_PATH)
	DriveSettings._loaded = false
	DriveSettings.ensure_loaded()
	_check(DriveSettings.steering_level() == DriveSettings.OFF and DriveSettings.traction_level() == DriveSettings.FULL, "an old on/off setting reads as off/full")
	DriveSettings.reset_defaults()
	DriveSettings.save()

	await _check_stick()
	DriveSettings.reset_defaults()
	DriveSettings.save()

	if kept != "":
		var f := FileAccess.open(path, FileAccess.WRITE)
		f.store_string(kept)
		f.close()
	else:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("%d of %d checks passed" % [_checks - _fails, _checks])
	quit(1 if _fails > 0 else 0)


## How far a player's car (driven from the keys) turns its wheels at 80 km/h
## with the left key held a second.
func _lock_at_speed() -> float:
	var pad := StaticBody3D.new()
	pad.collision_layer = Layers.GROUND
	var box := BoxShape3D.new()
	box.size = Vector3(300, 2, 600)
	var cs := CollisionShape3D.new()
	cs.shape = box
	cs.position = Vector3(0, -1, -250)
	pad.add_child(cs)
	root.add_child(pad)
	var driver := Node3D.new()
	root.add_child(driver)
	var car := Car.new()
	car.model_id = "civique"
	root.add_child(car)
	car.global_transform = Transform3D(Basis.IDENTITY, Vector3(0, 0.4, 0))
	car.driver = driver
	for i in 20:
		await physics_frame
	car.linear_velocity = Vector3(0, 0, -80.0 / 3.6)
	Input.action_press("steer_left")
	var most := 0.0
	for i in 60:
		await physics_frame
		car.linear_velocity = -car.global_basis.z * 80.0 / 3.6 # held at 80
		most = maxf(most, absf(car.steer_angle))
	Input.action_release("steer_left")
	car.queue_free()
	driver.queue_free()
	pad.queue_free()
	await physics_frame
	return most


## The pad's stick settings.
func _check_stick() -> void:
	var setup: Node = root.get_node("InputSetup")
	# To start: the steering's deadzone 6% (the rest of the input map keeps
	# its own), the curve at Car.STICK_CURVE, the wheel at Car.STICK_RATE.
	_check(DriveSettings.deadzone_percent() == 6 and is_equal_approx(DriveSettings.deadzone(), 0.06),
		"the stick's deadzone starts at 6%% (%d%%)" % DriveSettings.deadzone_percent())
	_check(is_equal_approx(InputMap.action_get_deadzone("steer_left"), 0.06) and is_equal_approx(InputMap.action_get_deadzone("steer_right"), 0.06)
		and is_equal_approx(InputMap.action_get_deadzone("accelerate"), setup.DEADZONE),
		"the steering's deadzone in the input map is 6%, the throttle's its own")
	_check(DriveSettings.curve_scale() == 1.0 and DriveSettings.speed_scale() == 1.0, "the stick's curve and speed start as they were")
	_check(is_equal_approx(_axis_steer(-0.53), 0.5) and _axis_steer(-0.05) == 0.0, "6%%: the stick at 53%% steers half (%.3f), at 5%% nothing" % _axis_steer(-0.53))
	var car := Car.new()
	car.speed = 100.0 / 3.6
	_check(is_equal_approx(car._stick_steer(0.5), 0.3875), "some curve: half the stick at 100 km/h is %.3f of the lock" % car._stick_steer(0.5))
	_axis_steer(0.0) # the stick let go
	var normal_t: float = await _stick_wind()

	# Changed: saved, loaded, and doing what they say.
	DriveSettings.stick_deadzone = 10
	DriveSettings.stick_curve = 0
	DriveSettings.stick_speed = 2
	DriveSettings.save()
	DriveSettings.stick_deadzone = 20
	DriveSettings.stick_curve = 1
	DriveSettings.stick_speed = 1
	DriveSettings._loaded = false
	DriveSettings.ensure_loaded()
	_check(DriveSettings.deadzone_percent() == 10 and DriveSettings.stick_curve == 0 and DriveSettings.stick_speed == 2,
		"the stick's deadzone, curve and speed save (%d%%, %s, %s)" % [DriveSettings.deadzone_percent(),
			DriveSettings.CURVE_NAMES[DriveSettings.stick_curve], DriveSettings.SPEED_NAMES[DriveSettings.stick_speed]])
	DriveSettings.apply_deadzone()
	_check(is_equal_approx(InputMap.action_get_deadzone("steer_left"), 0.1), "10%: the input map's steering deadzone follows")
	_check(is_equal_approx(_axis_steer(-0.55), 0.5) and _axis_steer(-0.08) == 0.0 and is_equal_approx(_axis_steer(-1.0), 1.0),
		"10%%: the stick at 55%% steers half (%.3f), at 8%% nothing, all the way is full lock" % _axis_steer(-0.55))
	_check(is_equal_approx(_axis_steer(0.55, "steer_right"), 0.5), "10%: the same to the right")
	_check(car._stick_steer(0.5) == 0.5, "straight curve: half the stick is half the lock at 100 km/h")
	_axis_steer(0.0) # the stick let go
	var quick_t: float = await _stick_wind()
	_check(quick_t > normal_t * 1.2, "quicker: the wheel %.0f%% of the way to full lock after 3 steps, not %.0f%%" % [quick_t * 100.0, normal_t * 100.0])
	DriveSettings.stick_curve = 2
	# ("Lots" is the old "some" from before 2026-12-31: half the stick a third.)
	_check(absf(car._stick_steer(0.5) - 0.3125) < 0.001 and is_equal_approx(car._stick_steer(1.0), 1.0),
		"lots of curve: half the stick is %.3f of the lock at 100 km/h, all of it still full lock" % car._stick_steer(0.5))
	car.speed = 10.0 / 3.6
	_check(car._stick_steer(0.5) == 0.5, "lots of curve: parking, still straight across")
	DriveSettings.stick_deadzone = 0
	DriveSettings.apply_deadzone()
	_check(is_equal_approx(_axis_steer(-0.01), 0.01), "0%%: really nothing, the stick at 1%% steers 1%% (%.3f)" % _axis_steer(-0.01))
	car.free()
	# A file with a step that isn't one reads as the start.
	var odd := ConfigFile.new()
	odd.load(DriveSettings.SAVE_PATH)
	odd.set_value(DriveSettings.SECTION, "stick_deadzone", 45)
	odd.set_value(DriveSettings.SECTION, "stick_curve", 9)
	odd.save(DriveSettings.SAVE_PATH)
	DriveSettings._loaded = false
	DriveSettings.ensure_loaded()
	_check(DriveSettings.deadzone_percent() == 6 and DriveSettings.stick_curve == 2, "a deadzone that isn't a step reads as 6%, a curve past lots as lots")
	DriveSettings.reset_defaults()
	_check(is_equal_approx(InputMap.action_get_deadzone("steer_left"), 0.06), "reset: 6% back")
	Input.parse_input_event(_axis_event(0.0))
	Input.flush_buffered_events()


func _axis_event(v: float) -> InputEventJoypadMotion:
	var ev := InputEventJoypadMotion.new()
	ev.device = 0
	ev.axis = JOY_AXIS_LEFT_X
	ev.axis_value = v
	return ev


## What the game reads as steering with the left stick held at `v`, through
## the real input map.
func _axis_steer(v: float, action := "steer_left") -> float:
	Input.parse_input_event(_axis_event(v))
	Input.flush_buffered_events()
	return Input.get_action_strength(action)


## How far (0..1) a stopped player's car winds its wheel in the first three
## physics steps with the stick all the way over.
func _stick_wind() -> float:
	var pad := StaticBody3D.new()
	pad.collision_layer = Layers.GROUND
	var box := BoxShape3D.new()
	box.size = Vector3(40, 2, 40)
	var cs := CollisionShape3D.new()
	cs.shape = box
	cs.position = Vector3(0, -1, 0)
	pad.add_child(cs)
	root.add_child(pad)
	var driver := Node3D.new()
	root.add_child(driver)
	var car := Car.new()
	car.model_id = "civique"
	car.stick_steer = 1
	root.add_child(car)
	car.global_transform = Transform3D(Basis.IDENTITY, Vector3(0, 0.4, 0))
	car.driver = driver
	for i in 20:
		await physics_frame
	Input.action_press("steer_left")
	for i in 3:
		await physics_frame
	var n := car._steer_in
	Input.action_release("steer_left")
	car.queue_free()
	driver.queue_free()
	pad.queue_free()
	await physics_frame
	return n
