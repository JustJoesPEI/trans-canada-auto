extends SceneTree
## Preview only: style directions for the people and the cars, side by
## side with how they look now, under the warmer late-afternoon light Joe
## picked (sun (1, 0.8, 0.6) at 2.5, cool ambient, saturation 1.2,
## contrast 1.08). Nothing here changes the game: the people are rebuilt by
## style_body.gd on their own skeletons, the cars through the preview-only
## hooks (CarModels.preview_restyle, CarBuilder.preview_style).
##
##   godot --path . --rendering-driver vulkan --resolution 1280x720 \
##       --script res://tools/style_preview/style_preview.gd -- --out=/tmp/style [--what=people,cars]
##
## Saves OUT/people_*.png and OUT/cars_*.png, one picture per style per view.

const StyleBody := preload("res://tools/style_preview/style_body.gd")

## People: proportions on the same skeleton (see style_body.gd).
const PEOPLE := {
	"now": {},
	"a": {"head": 1.12, "hands": 1.18, "feet": 1.12, "limbs": 1.18, "torso": 1.1, "eyes": 1.2, "brows": 1.4, "nose": 0.95, "build": 1.04},
	"b": {"head": 1.24, "hands": 1.3, "feet": 1.22, "limbs": 1.32, "torso": 1.18, "eyes": 1.38, "brows": 1.7, "nose": 0.9, "build": 1.07},
	"c": {"head": 1.36, "hands": 1.42, "feet": 1.3, "limbs": 1.45, "torso": 1.26, "eyes": 1.55, "brows": 2.0, "nose": 0.85, "build": 1.1},
}

## Cars: dt raises the body's sides, db the belt line (bottom of the glass),
## dr the roof, dw brings the roof's sides out (a more upright glasshouse);
## pillar widens the pillars, wheel and tyre scale the wheels; the paint
## settings and darker glass take the gloss down.
const CARS := {
	"now": {},
	"a": {"dt": 0.02, "db": 0.03, "dr": 0.05, "dw": 0.04, "pillar": 1.8, "wheel": 1.05, "tyre": 1.05, "glass": 0.12,
		"metallic": 0.25, "roughness": 0.42, "clearcoat": 0.5, "clearcoat_roughness": 0.2},
	"b": {"dt": 0.05, "db": 0.05, "dr": 0.09, "dw": 0.07, "pillar": 2.6, "wheel": 1.1, "tyre": 1.12, "glass": 0.3,
		"metallic": 0.12, "roughness": 0.5, "clearcoat": 0.3, "clearcoat_roughness": 0.3},
	"c": {"dt": 0.07, "db": 0.07, "dr": 0.12, "dw": 0.1, "pillar": 3.2, "wheel": 1.14, "tyre": 1.18, "glass": 0.45,
		"metallic": 0.0, "roughness": 0.62, "clearcoat": 0.15, "clearcoat_roughness": 0.45},
}

var _args := {}
var _stage: Node3D
var _cam: Camera3D


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		_args[kv[0]] = kv[1] if kv.size() == 2 else "1"
	_run.call_deferred()


func _run() -> void:
	for n in ["TitleMenu", "FieldNotes"]:
		var node := root.get_node_or_null(n)
		if node != null:
			node.process_mode = Node.PROCESS_MODE_DISABLED
			for c in node.get_children():
				if c is CanvasLayer:
					(c as CanvasLayer).visible = false
	var out: String = _args.get("out", "/tmp/style")
	DirAccess.make_dir_recursive_absolute(out)
	_make_stage()
	var what := str(_args.get("what", "people,cars")).split(",")
	if "people" in what:
		await _people(out)
	if "cars" in what:
		await _cars(out)
	quit()


func _make_stage() -> void:
	_stage = Node3D.new()
	root.add_child(_stage)
	var env := Environment.new()
	var sky := Sky.new()
	var sm := ShaderMaterial.new()
	sm.shader = load("res://shaders/sky_clouds.gdshader")
	sm.set_shader_parameter("top_color", Color(0.27, 0.43, 0.65))
	sm.set_shader_parameter("horizon_color", Color(0.72, 0.72, 0.74))
	sm.set_shader_parameter("ground_bottom", Color(0.5, 0.55, 0.6))
	sm.set_shader_parameter("ground_horizon", Color(0.6, 0.66, 0.72))
	sm.set_shader_parameter("cover", 0.45)
	sky.sky_material = sm
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.58, 0.66, 0.82) # cool blue fill
	env.ambient_light_sky_contribution = 0.4
	env.ambient_light_energy = 0.75
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_agx_contrast = 1.15
	env.ssao_enabled = true
	env.ssao_radius = 1.6
	env.ssao_intensity = 2.4
	env.ssao_power = 1.6
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.2
	env.adjustment_contrast = 1.08
	var we := WorldEnvironment.new()
	we.environment = env
	_stage.add_child(we)
	var sun := DirectionalLight3D.new()
	# Late afternoon: low in the west, warm.
	sun.rotation = Vector3(-0.42, -0.95, 0.0)
	sun.light_color = Color(1.0, 0.8, 0.6)
	sun.light_energy = 2.5
	sun.light_angular_distance = 0.5
	sun.shadow_enabled = true
	sun.shadow_blur = 1.3
	sun.directional_shadow_max_distance = 60.0
	_stage.add_child(sun)
	# Asphalt underfoot, and a row of plain shopfronts behind, matte, in the
	# town's colours (brick, cream clapboard, a painted block), for judging
	# the people and cars against something like the street.
	_box(Vector3(0, -0.05, 0), Vector3(80, 0.1, 80), Color(0.3, 0.3, 0.3), 0.92)
	_box(Vector3(0, 0.07, -3.6), Vector3(80, 0.14, 3.0), Color(0.6, 0.58, 0.55), 0.9) # the sidewalk
	var fronts := [[-14.0, Color(0.55, 0.27, 0.2), 7.5], [-6.0, Color(0.86, 0.8, 0.66), 6.0], [2.0, Color(0.38, 0.47, 0.5), 8.5], [10.0, Color(0.62, 0.32, 0.24), 6.5], [18.0, Color(0.84, 0.78, 0.62), 7.0]]
	for f: Array in fronts:
		_box(Vector3(f[0], float(f[2]) * 0.5, -9.0), Vector3(7.8, f[2], 6.0), f[1], 0.95)
		_box(Vector3(f[0], 1.6, -5.98), Vector3(5.0, 2.2, 0.05), Color(0.08, 0.1, 0.12), 0.3) # shop window
	_cam = Camera3D.new()
	_cam.near = 0.03
	_stage.add_child(_cam)
	_cam.current = true


func _box(at: Vector3, size: Vector3, col: Color, rough: float) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	mi.material_override = m
	mi.position = at
	_stage.add_child(mi)


func _shot(path: String) -> void:
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(path)
	print("STYLE saved ", path)


## A person in a style, standing at `at` facing +z (the camera).
func _person(look: Dictionary, style: Dictionary, at: Vector3) -> HumanoidModel:
	var m := HumanoidModel.new()
	var l := look.duplicate(true)
	l["build"] = float(l.get("build", 1.0)) * float(style.get("build", 1.0))
	m.set_appearance(l)
	_stage.add_child(m)
	m.position = at
	m.rotation.y = PI
	if not style.is_empty():
		var b := m._builder()
		var sb = StyleBody.new(b.look, m.height, m.build, style)
		m.mesh_instance.mesh = sb.make_mesh()
	var tris := 0
	for si in m.mesh_instance.mesh.get_surface_count():
		tris += m.mesh_instance.mesh.surface_get_array_len(si)
	return m


func _people(out: String) -> void:
	# Three people: a pedestrian, an officer, a paramedic.
	var looks := []
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var walker := HumanoidModel.random_appearance(rng)
	walker["height"] = 1.74
	looks.append(walker)
	rng.seed = hash("city")
	var cop := Officer.uniform("city", rng)
	cop["height"] = 1.8
	looks.append(cop)
	rng.seed = 21
	var medic := HumanoidModel.random_appearance(rng)
	medic["outfit"] = Responder.uniform("medic")
	medic["height"] = 1.66
	looks.append(medic)
	for style_id: String in PEOPLE:
		var style: Dictionary = PEOPLE[style_id]
		var made := []
		for i in looks.size():
			made.append(_person(looks[i], style, Vector3(-1.0 + i * 1.0, 0.0, 0.0)))
		var m0: HumanoidModel = made[0]
		var tri := 0
		for si in m0.mesh_instance.mesh.get_surface_count():
			var arr := m0.mesh_instance.mesh.surface_get_arrays(si)
			tri += (arr[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3 if arr[Mesh.ARRAY_INDEX] != null else 0
		print("STYLE people %s: %d triangles" % [style_id, tri])
		# Close: the three together, a little off the front.
		_cam.fov = 38.0
		_cam.position = Vector3(1.4, 1.35, 5.0)
		_cam.look_at(Vector3(0.0, 0.95, 0.0))
		await _shot("%s/people_close_%s.png" % [out, style_id])
		# The faces.
		_cam.fov = 30.0
		_cam.position = Vector3(-1.0 + 0.25, 1.68, 0.95)
		_cam.look_at(Vector3(-1.0, 1.66, 0.0))
		await _shot("%s/people_face_%s.png" % [out, style_id])
		_cam.position = Vector3(0.0 + 0.25, 1.73, 0.95)
		_cam.look_at(Vector3(0.0, 1.71, 0.0))
		await _shot("%s/people_face2_%s.png" % [out, style_id])
		# From across the street, as the chase camera sees people on the sidewalk.
		_cam.fov = 60.0
		_cam.position = Vector3(5.0, 2.4, 14.0)
		_cam.look_at(Vector3(0.0, 0.9, 0.0))
		await _shot("%s/people_street_%s.png" % [out, style_id])
		for m: HumanoidModel in made:
			m.free()


func _restyle(st: Dictionary) -> Callable:
	return func(shape: Dictionary) -> Dictionary:
		if st.is_empty() or str(shape.get("builder", "car")) == "truck":
			return shape
		var dt := float(st["dt"])
		for s: Array in shape["stations"]:
			s[3] = float(s[3]) + dt
		var cab: Dictionary = shape["cabin"]
		cab["belt"] = float(cab["belt"]) + dt + float(st["db"])
		cab["roof"] = float(cab["roof"]) + dt + float(st["dr"])
		cab["wr"] = minf(float(cab["wr"]) + float(st["dw"]), float(cab["wb"]) - 0.05)
		if cab.has("c_pillar"):
			cab["c_pillar"] = float(cab["c_pillar"])
		shape["height"] = float(shape["height"]) + dt + float(st["dr"])
		for key: String in ["lights_y", "tail_y"]:
			if shape.has(key):
				shape[key] = float(shape[key]) + dt
		if shape.has("bed"):
			shape["bed"]["floor"] = float(shape["bed"]["floor"]) + dt
			shape["bed"]["top"] = float(shape["bed"]["top"]) + dt
		shape["wheel_radius"] = float(shape["wheel_radius"]) * float(st["wheel"])
		shape["wheel_width"] = float(shape["wheel_width"]) * float(st["tyre"])
		shape["glass_alpha"] = minf(0.85, float(shape.get("glass_alpha", CarBuilder.GLASS.a)) + float(st["glass"]))
		return shape


func _cars(out: String) -> void:
	var ids := str(_args.get("cars", "civique,halfton,jaunt,crown_vista")).split(",")
	var rng := RandomNumberGenerator.new()
	for style_id: String in CARS:
		var st: Dictionary = CARS[style_id]
		CarModels.preview_restyle = _restyle(st)
		CarBuilder.preview_style = st
		Car._mesh_cache.clear()
		CarBuilder._materials.clear()
		for id: String in ids:
			var m := CarModels.get_model(id)
			var car := Car.new()
			car.model_id = id
			car.paint = Color.html(m["colours"][0])
			_stage.add_child(car)
			car.rotation.y = PI
			car.freeze = true
			var driver := HumanoidModel.new()
			rng.seed = 3
			driver.set_appearance(HumanoidModel.random_appearance(rng))
			car.seat.add_child(driver)
			driver.position = Vector3(0.0, -driver.height / 1.75 * 0.93, 0.0)
			driver.seated = true
			car.set_physics_process(false)
			car._animate(0.0)
			await process_frame
			var to_model := driver.global_transform.affine_inverse() * car.global_transform
			var grips: Array = []
			for p: Vector3 in car.steering_grips():
				grips.append(to_model * p)
			driver.seated_grips = grips
			var tris := 0
			for mi: MeshInstance3D in car.find_children("*", "MeshInstance3D", true, false):
				if mi.visibility_range_begin > 0.0 or mi.mesh == null:
					continue
				for si in mi.mesh.get_surface_count():
					var arr := mi.mesh.surface_get_arrays(si)
					tris += (arr[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3 if arr[Mesh.ARRAY_INDEX] != null else (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
			print("STYLE car %s %s: %d triangles" % [style_id, id, tris])
			var views := {
				"front": [Vector3(-3.9, 1.4, -4.9), Vector3(0, 0.75, 0)],
				"side": [Vector3(-6.6, 1.0, 0.0), Vector3(0, 0.75, 0)],
				"street": [Vector3(-9.0, 3.2, -14.0), Vector3(0, 0.7, 0)],
			}
			for v: String in views:
				_cam.fov = 45.0 if v != "street" else 50.0
				_cam.global_position = car.global_transform * (views[v][0] as Vector3)
				_cam.look_at(car.global_transform * (views[v][1] as Vector3))
				await _shot("%s/cars_%s_%s_%s.png" % [out, id, v, style_id])
			car.free()
	CarModels.preview_restyle = Callable()
	CarBuilder.preview_style = {}
