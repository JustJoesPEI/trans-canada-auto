extends SceneTree
## Licence plates (LicencePlate): cars of one model each get their own,
## every kind of vehicle that has a plate shows it, a fleet's says the
## fleet and the unit, and a car of yours keeps its number through the
## save, the custom shop and a tow.
##
##   godot --headless --fixed-fps 60 --path . --script res://tools/plate_check.gd
##
## With a real renderer and -- --out=DIR it takes a picture of a row of
## them instead (DIR/plates.png).

var _fails := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	print("PLATES %s %s" % ["ok  " if ok else "FAIL", what])
	_fails += 0 if ok else 1


func _car(id: String, livery := "", unit := 0) -> Car:
	var c := Car.new()
	c.model_id = id
	c.livery = livery
	c.unit = unit
	c.paint = Color(CarModels.get_model(id)["colours"][0]) if livery == "" else Color(str(CarModels.LIVERIES[livery]["colour"]))
	root.add_child(c)
	c.freeze = true
	return c


func _shown(c: Car) -> Variant:
	var p := c.find_child("Plate", true, false) as MeshInstance3D
	return null if p == null else p.get_instance_shader_parameter("number")


func _run() -> void:
	var gs := root.get_node("GameState")
	var out := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.trim_prefix("--out=")
	if out != "":
		await _picture(out)
		quit(0)
		return
	var seen := {}
	for i in 40:
		var c := _car("civique")
		seen[c.plate] = true
		if i == 0:
			_check(_shown(c) == LicencePlate.pack(c.plate), "a Civique shows its plate (%s)" % c.plate)
		c.free()
	_check(seen.size() >= 39, "forty Civiques, %d plates" % seen.size())
	for id: String in CarModels.MODELS.keys() + TruckModels.MODELS.keys():
		if id == "forklift":
			continue # (no plate on a real one)
		var c := _car(id)
		_check(c.plate.length() == 7 and _shown(c) == LicencePlate.pack(c.plate), "%s has one (%s)" % [id, c.plate])
		c.free()
	for force: String in PoliceUnit.MODELS:
		var l := str(PoliceUnit.MODELS[force][1])
		var u := _car(str(PoliceUnit.MODELS[force][0]), l, 12)
		_check(u.plate.ends_with(" 12") and u.plate.length() == 6 and _shown(u) == LicencePlate.pack(u.plate), "%s's unit 12: %s" % [l, u.plate])
		u.free()
	_check(LicencePlate.for_id("v1_2") == LicencePlate.for_id("v1_2"), "an old save's car gets the same one every time (%s)" % LicencePlate.for_id("v1_2"))
	# One of yours.
	var own := OwnedCars.new()
	root.add_child(own)
	var mine := _car("civique")
	var was := mine.plate
	var id := own.adopt(mine)
	_check(str(gs.call("vehicle", id).get("plate", "")) == was, "bought: %s is in the save" % was)
	var again := own.refit(id)
	_check(again != null and again.plate == was, "after the custom shop it's still %s" % was)
	await process_frame
	gs.call("set_vehicle", id, {"stored": "x"}, false)
	again.free()
	own._cars.clear()
	var back := own.spawn(id, Transform3D.IDENTITY)
	_check(back.plate == was, "out of storage it's still %s" % was)
	gs.call("remove_vehicle", id)
	print("PLATES %s" % ("all good" if _fails == 0 else "%d FAILED" % _fails))
	quit(1 if _fails > 0 else 0)


func _picture(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	var menu := root.get_node_or_null("TitleMenu")
	if menu != null:
		menu.queue_free()
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.5, 0.6, 0.7)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.7, 0.75, 0.8)
	root.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-35, 30, 0)
	root.add_child(sun)
	var x := -4.2
	for who: Array in [["civique", ""], ["civique", ""], ["civique", ""], ["halfton", ""], ["fip", "x"], ["hauler", ""]]:
		var c: Car
		if who[1] == "x":
			c = _car("tahoma", "fip", 12)
		else:
			c = _car(who[0])
		c.position = Vector3(x, 0, -float(c.shape["length"]) * 0.5)
		x += 2.3
	var cam := Camera3D.new()
	cam.fov = 40
	root.add_child(cam)
	cam.look_at_from_position(Vector3(1.4, 1.7, 9.5), Vector3(1.4, 0.7, 0))
	for shot in 2:
		for i in 8:
			await process_frame
		root.get_texture().get_image().save_png("%s/plates%s.png" % [dir, "_close" if shot == 1 else ""])
		cam.look_at_from_position(Vector3(-1.9, 1.0, 2.6), Vector3(-2.2, 0.6, 0))
	print("saved")
