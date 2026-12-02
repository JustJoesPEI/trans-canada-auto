extends SceneTree
## Checks the cues for changing gear with the manual gearbox (docs/feel.md,
## "The engine and the gearbox"):
##
##   godot --headless --fixed-fps 60 --path . --script res://tools/shift_check.gd -- [--car=civique,pony_gt]
##
## For each car: where its shift window starts in each gear
## (Car.shift_rpm), then flat out in first with no shift until it's on the
## limiter (Car.at_limiter, what the HUD's rev strip and CarAudio's stutter
## follow), then a shift up, watching the revs as seen and heard
## (Car.shown_rpm) fall to the new gear's over the shift rather than
## snapping, then a shift down and the blip up. One "SHIFT" line per
## result; "SHIFT FAIL" lines if something's off.

var _driver := Node3D.new()
var _fails := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var cars: Array = ["civique", "pony_gt", "halfton", "imprezzo", "bucko"]
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--car="):
			cars = Array(a.trim_prefix("--car=").split(","))
	var pad := StaticBody3D.new()
	pad.collision_layer = Layers.GROUND
	var box := BoxShape3D.new()
	box.size = Vector3(400, 2, 6000)
	var cs := CollisionShape3D.new()
	cs.shape = box
	cs.position = Vector3(0, -1, -2900)
	pad.add_child(cs)
	root.add_child(pad)
	root.add_child(_driver)
	DriveSettings.manual = true
	for id: String in cars:
		await _check(id)
	print("SHIFT %s" % ("all fine" if _fails == 0 else "%d failed" % _fails))
	quit(1 if _fails > 0 else 0)


func _fail(msg: String) -> void:
	_fails += 1
	print("SHIFT FAIL " + msg)


func _check(id: String) -> void:
	var car := Car.new()
	car.model_id = id
	root.add_child(car)
	car.global_transform = Transform3D(Basis.IDENTITY, Vector3(0, 0.3, 0))
	car.driver = _driver
	for i in 60:
		await physics_frame
	var ratios: Array = car.spec["gearbox"]["ratios"]
	var redline := float(car.spec["engine"]["redline_rpm"])
	var windows: Array[String] = []
	for g in range(1, ratios.size()):
		var at := car.shift_rpm(g)
		windows.append("%d:%.0f" % [g, at])
		if at < redline * 0.5 or at > redline * Car.SHIFT_WINDOW_MAX + 1.0:
			_fail("%s gear %d shift point %.0f rpm, redline %.0f" % [id, g, at, redline])
	print("SHIFT %s redline %.0f, shift windows from %s" % [id, redline, ", ".join(windows)])

	# Flat out in first until the limiter.
	Input.action_press("accelerate")
	var t := 0.0
	while t < 12.0 and not car.at_limiter():
		await physics_frame
		t += 1.0 / Engine.physics_ticks_per_second
	if not car.at_limiter():
		_fail("%s never reached the limiter in first (%.0f rpm)" % [id, car.rpm])
	else:
		print("SHIFT %s on the limiter in first after %.1f s at %.0f km/h" % [id, t, car.speed * 3.6])
	# Up a gear: the shown revs fall over the shift, not in one step.
	var before := car.shown_rpm
	Input.action_press("shift_up")
	var trace: Array[String] = []
	var drops: Array[float] = []
	var last := before
	for i in 24:
		await physics_frame
		if i == 3:
			Input.action_release("shift_up")
		drops.append(last - car.shown_rpm)
		last = car.shown_rpm
		if i % 3 == 0:
			trace.append("%.0f" % car.shown_rpm)
	var biggest := 0.0
	for d in drops:
		biggest = maxf(biggest, d)
	var fall := before - car.shown_rpm
	print("SHIFT %s up to %d: %.0f -> %s rpm (biggest step %.0f of a %.0f fall)" % [id, car.gear, before, " ".join(trace), biggest, fall])
	if car.gear != 2:
		_fail("%s didn't change up" % id)
	elif biggest > fall * 0.45:
		_fail("%s revs snapped on the upshift (%.0f of %.0f in one step)" % [id, biggest, fall])
	if car.at_limiter():
		_fail("%s still on the limiter after changing up" % id)
	# Let it pull, then down a gear: the revs blip up to first's.
	for i in 30:
		await physics_frame
	Input.action_release("accelerate")
	# Slow enough that first won't over-rev (Car refuses that shift down).
	Input.action_press("brake_reverse")
	var r1 := float(ratios[0]) / float(ratios[1])
	while car.rpm * r1 > redline * 0.8 and car.speed > 1.0:
		await physics_frame
	Input.action_release("brake_reverse")
	for i in 10:
		await physics_frame
	before = car.shown_rpm
	Input.action_press("shift_down")
	trace.clear()
	for i in 15:
		await physics_frame
		if i == 3:
			Input.action_release("shift_down")
		if i % 3 == 0:
			trace.append("%.0f" % car.shown_rpm)
	print("SHIFT %s down to %d: %.0f -> %s rpm" % [id, car.gear, before, " ".join(trace)])
	if car.gear != 1:
		_fail("%s didn't change down" % id)
	elif car.shown_rpm < before:
		_fail("%s revs didn't come up on the downshift" % id)
	car.queue_free()
	await physics_frame
