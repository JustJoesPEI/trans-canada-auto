extends SceneTree
## Lifting off: how hard each vehicle slows in gear with no brake (the
## engine holding it back, the air and the tyres), the way you feel it
## lifting for a corner or a long hill (docs/feel.md, "The weight" and
## "Hauling"). On a flat pad: held at a speed on the throttle for two
## seconds (so the automatic picks its gear), then off the throttle for
## three. Says the slowing in g over those three seconds, the gear and revs
## as it lifted, and the speed lost.
##
##   godot --headless --fixed-fps 60 --path . --script res://tools/coast_check.gd -- [--car=civique,pony_gt,halfton,hauler] [--kmh=90] [--foot=0.25,0.5]
##
## For scale: a car lifting in a middle gear at 90 slows at about 0.08 to
## 0.12 g, most of it the engine; a heavy truck at 80, about 0.03 g on the
## engine alone, two or three times that with an engine brake on.
## Then "CRUISE": pulling away on a light throttle (a quarter, or --foot),
## the gear, revs and time at 30, 50, 70 and 90 km/h and how many shifts, as a gentle drive through town has it
## (a real automatic is up a gear or two by then, at about 2,000 rpm).
## One "COAST" and one "CRUISE" line per vehicle.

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
	box.size = Vector3(200, 2, 4000)
	var cs := CollisionShape3D.new()
	cs.shape = box
	cs.position = Vector3(0, -1, -1900)
	pad.add_child(cs)
	root.add_child(pad)
	root.add_child(_driver)
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.current = true
	for id in str(args.get("car", "civique,pony_gt,halfton,rammer,hauler,rollback")).split(","):
		var kmh := float(args.get("kmh", "80" if id in ["hauler", "rollback"] else "90"))
		await _coast(id, kmh)
		for foot in str(args.get("foot", "0.25")).split(","):
			await _cruise(id, float(foot))
	quit()


func _coast(id: String, kmh: float) -> void:
	var car := Car.new()
	car.model_id = id
	root.add_child(car)
	car.global_transform = Transform3D(Basis.IDENTITY, Vector3(0, 0.4, 0))
	car.driver = _driver
	for i in 60:
		await physics_frame
	var dt := 1.0 / Engine.physics_ticks_per_second
	# Held at the speed: put there, then the throttle as much as holds it.
	car.linear_velocity = Vector3(0, 0, -kmh / 3.6)
	var throttle := 0.4
	for i in 120:
		throttle = clampf(throttle + (kmh / 3.6 - car.speed) * 0.05, 0.05, 1.0)
		Input.action_press("accelerate", throttle)
		await physics_frame
	Input.action_release("accelerate")
	var v0 := car.speed
	var gear := car.gear
	var rpm := car.rpm
	for i in int(3.0 / dt):
		await physics_frame
	var g := (v0 - car.speed) / 3.0 / 9.81
	print("COAST %-9s lifting at %3.0f km/h in gear %d at %4.0f rpm: %.3f g over 3 s, down to %3.0f km/h" % [
		id, v0 * 3.6, gear, rpm, g, car.speed * 3.6])
	car.queue_free()
	await physics_frame


func _cruise(id: String, foot: float) -> void:
	var car := Car.new()
	car.model_id = id
	root.add_child(car)
	car.global_transform = Transform3D(Basis.IDENTITY, Vector3(0, 0.4, 0))
	car.driver = _driver
	for i in 60:
		await physics_frame
	var marks := [30.0, 50.0, 70.0, 90.0]
	var said: Array[String] = []
	var t := 0.0
	Input.action_press("accelerate", foot)
	var shifts := 0
	var g := car.gear
	while not marks.is_empty() and t < 90.0:
		await physics_frame
		t += 1.0 / Engine.physics_ticks_per_second
		if car.gear != g:
			shifts += 1
			g = car.gear
		if car.speed * 3.6 >= marks[0]:
			said.append("%.0f km/h gear %d %4.0f rpm %.0f s" % [marks[0], car.gear, car.rpm, t])
			marks.pop_front()
	Input.action_release("accelerate")
	print("CRUISE %-9s at %2.0f%% throttle: %s; %d shifts" % [id, foot * 100.0, ", ".join(said), shifts])
	car.queue_free()
	await physics_frame
