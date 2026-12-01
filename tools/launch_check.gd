extends SceneTree
## Pulling away flat out on a flat pad, the way a player does: the speed,
## gear, revs and how far the driven tyres spin ahead of the road, every
## quarter second, and how long each gear lasted. With the help off a
## strong rear-driver lights its tyres (a burnout) and a small car chirps;
## `--handbrake=2` holds the handbrake for that long first (a front-driver
## spins its fronts where it stands; let go and it launches).
##
##   godot --headless --fixed-fps 60 --path . --script res://tools/launch_check.gd -- [--car=pony_gt] [--help=0] [--handbrake=2] [--secs=6] [--corner]
##
## `--help` as Car.traction_assist: 0 off, 1 full, 2 some (default: off).
## `--corner` steers full left from 30 km/h instead (power out of a corner).
## One "LAUNCH" line per quarter second, "GEAR" when it shifts.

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
	box.size = Vector3(400, 2, 4000)
	var cs := CollisionShape3D.new()
	cs.shape = box
	cs.position = Vector3(0, -1, -1900)
	pad.add_child(cs)
	root.add_child(pad)
	root.add_child(_driver)
	var car := Car.new()
	car.model_id = str(args.get("car", "pony_gt"))
	root.add_child(car)
	car.global_transform = Transform3D(Basis.IDENTITY, Vector3(0, 0.3, 0))
	car.driver = _driver
	var help := int(args.get("help", "0"))
	car.traction_assist = help
	car.steer_assist = help
	for i in 90:
		await physics_frame
	var held := float(args.get("handbrake", "0"))
	if held > 0.0:
		Input.action_press("handbrake")
	if args.has("corner"):
		car.linear_velocity = Vector3(0, 0, -30.0 / 3.6)
		for i in 5:
			await physics_frame
		Input.action_press("steer_left", 1.0)
	Input.action_press("accelerate", 1.0)
	var t := 0.0
	var g := car.gear
	var since := 0.0
	var secs := float(args.get("secs", "6"))
	var step := 0
	while t < secs:
		await physics_frame
		t += 1.0 / Engine.physics_ticks_per_second
		step += 1
		if held > 0.0 and t >= held:
			Input.action_release("handbrake")
			print("LAUNCH handbrake off at %.2f s" % t)
			held = 0.0
		if car.gear != g:
			print("GEAR %d lasted %.2f s, up at %.0f km/h" % [g, t - since, car.speed * 3.6])
			since = t
			g = car.gear
		if step % 15 == 0:
			print("LAUNCH %s %5.2f s %5.1f km/h gear %d %4.0f rpm, tyres spinning %4.1f m/s ahead, skid %.2f" % [
				car.model_id, t, car.speed * 3.6, car.gear, car.rpm, car._driven_spin(), car.skid])
	Input.action_release("accelerate")
	Input.action_release("steer_left")
	Input.action_release("handbrake")
	quit()
