extends SceneTree
## How each car takes a town corner on a pad with the help on, the way the
## Civique does (docs/feel.md, "Steering"): on a flat pad, held at a speed
## (the throttle working to hold it, as a player's foot does round a
## corner), the stick pushed right over and held. Says how tight it turned
## (the radius and the g), how quickly it got there (the time to nine tenths
## of its turning), and how far it ran wide of what the wheels asked for
## (the radius over the one the front wheels point at: 1 is on the line,
## more is pushing wide).
##
##   godot --headless --fixed-fps 60 --path . --script res://tools/turn_check.gd -- [--car=civique,halfton] [--kmh=30,45] [--help=2]
##
## `--help` is the steering help, 2 full (the default, as most players
## have it), 1 some, 0 off. One "TURN" line per car and speed.

var _driver := Node3D.new()
var _pilot := Pilot.new()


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
	var help := int(args.get("help", "2"))
	var cars: Array = Array(str(args.get("car", "civique,pony_gt,halfton")).split(","))
	var speeds: Array = Array(str(args.get("kmh", "30,45")).split(",")).map(func(k: String) -> float: return float(k))
	for id: String in cars:
		for kmh: float in speeds:
			await _turn(id, kmh, help)
	quit()


func _turn(id: String, kmh: float, help: int) -> void:
	var car := Car.new()
	car.model_id = id
	root.add_child(car)
	car.global_transform = Transform3D(Basis.IDENTITY, Vector3(0, 0.4, 300))
	car.driver = _driver
	car.ai_controls = _pilot
	car.steer_assist = [0, 2, 1][help] if help >= 0 and help <= 2 else -1
	car.traction_assist = car.steer_assist
	car.stick_steer = 1
	car.steer_weight = 1
	for i in 30:
		await physics_frame
	car.linear_velocity = Vector3(0, 0, -kmh / 3.6 * 0.95)
	_pilot.steer = 0.0
	var n := 0
	while car.speed * 3.6 < kmh and n < 600:
		_pilot.throttle = 1.0
		await physics_frame
		n += 1
	_pilot.steer = 1.0
	var t := 0.0
	var yaws: Array[float] = []
	var lat: Array[float] = []
	var wide: Array[float] = []
	var vs: Array[float] = []
	var slides: Array[float] = []
	while t < 4.0:
		# Hold the speed: on below it, off above it, braking well above.
		var v := car.speed * 3.6
		_pilot.throttle = 1.0 if v < kmh - 1.0 else (0.3 if v < kmh + 1.0 else 0.0)
		_pilot.brake = 1.0 if v > kmh + 4.0 else 0.0
		await physics_frame
		t += 1.0 / 60.0
		var w := absf(car.angular_velocity.y)
		var sp := Vector2(car.linear_velocity.x, car.linear_velocity.z).length()
		yaws.append(w)
		vs.append(sp)
		lat.append(w * sp / 9.81)
		var wb := absf(float(car.shape.get("rear_axle", 1.3)) - float(car.shape.get("front_axle", -1.3)))
		var asked := wb / maxf(tan(absf(car.steer_angle)), 0.001)
		wide.append((sp / maxf(w, 0.01)) / asked)
		var f := -car.global_basis.z
		slides.append(rad_to_deg(absf(Vector2(f.x, f.z).angle_to(Vector2(car.linear_velocity.x, car.linear_velocity.z)))) if sp > 2.0 else 0.0)
	# Steady: the last second and a half.
	var from := yaws.size() - 90
	var y := _mean(yaws, from)
	var g := _mean(lat, from)
	var r := _mean(vs, from) / maxf(y, 0.01)
	var to90 := -1.0
	for i in yaws.size():
		if yaws[i] >= 0.9 * y:
			to90 = i / 60.0
			break
	var peak := 0.0
	for x in yaws:
		peak = maxf(peak, x)
	print("TURN %-13s %2.0f km/h help %s: %4.1f m radius, %.2f g, %2.0f deg/s (peak %2.0f), there in %.2f s, %.2f wide of the wheels, tail %2.0f deg, at %.0f km/h" % [
		id, kmh, ["off", "some", "full"][clampi(help, 0, 2)], r, g, rad_to_deg(y), rad_to_deg(peak), to90,
		_mean(wide, from), _mean(slides, from), _mean(vs, from) * 3.6])
	_pilot.throttle = 0.0
	_pilot.brake = 0.0
	_pilot.steer = 0.0
	car.queue_free()
	await physics_frame


func _mean(a: Array[float], from: int) -> float:
	var s := 0.0
	var k := 0
	for i in range(maxi(from, 0), a.size()):
		s += a[i]
		k += 1
	return s / maxf(k, 1)
