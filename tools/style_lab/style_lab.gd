extends SceneTree
## Style lab (preview only): the new "folk" people and cars beside how
## things look now, under the warm late-afternoon grade (sun (1, 0.8, 0.6)
## at 2.5, cool ambient, saturation 1.2, contrast 1.08). Nothing here is in
## the game.
##
##   godot --path . --rendering-driver vulkan --resolution 1280x720 \
##       --script res://tools/style_lab/style_lab.gd -- --out=/tmp/lab [--what=people,faces,cars,scene]
##
## Saves OUT/*.png.

const FolkPerson := preload("res://tools/style_lab/folk_person.gd")
const FolkCar := preload("res://tools/style_lab/folk_car.gd")
const Diecast := preload("res://tools/style_lab/diecast_car.gd")

var _args := {}
var _stage: Node3D
var _cam: Camera3D
var _sun: DirectionalLight3D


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
	var out: String = _args.get("out", "/tmp/lab")
	DirAccess.make_dir_recursive_absolute(out)
	_make_stage()
	var what := str(_args.get("what", "people,faces,cars,scene")).split(",")
	for w: String in what:
		await call("_" + w, out)
	quit()


# --- the set -----------------------------------------------------------------------------

func _make_stage() -> void:
	_stage = Node3D.new()
	root.add_child(_stage)
	var env := Environment.new()
	var sky := Sky.new()
	var sm := ShaderMaterial.new()
	sm.shader = load("res://shaders/sky_clouds.gdshader")
	# The light and grade from scenes/main.tscn on claude/funny-curie-cxqw6f
	# (docs/style.md rule 1: the brochure's afternoon).
	sm.set_shader_parameter("top_color", Color(0.22, 0.4, 0.68))
	sm.set_shader_parameter("horizon_color", Color(0.86, 0.8, 0.72))
	sm.set_shader_parameter("ground_bottom", Color(0.5, 0.55, 0.6))
	sm.set_shader_parameter("ground_horizon", Color(0.6, 0.66, 0.72))
	sm.set_shader_parameter("sky_curve", 0.12)
	sm.set_shader_parameter("cover", 0.58)
	sky.sky_material = sm
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_color = Color(0.62, 0.68, 0.82)
	env.ambient_light_sky_contribution = 0.55
	env.ambient_light_energy = 0.7
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_agx_contrast = 1.15
	env.ssao_enabled = true
	env.ssao_radius = 1.6
	env.ssao_intensity = 3.0
	env.ssao_power = 1.6
	env.ssao_detail = 0.6
	env.ssao_horizon = 0.05
	env.ssao_light_affect = 0.15
	env.glow_enabled = true
	env.glow_intensity = 0.5
	env.glow_strength = 0.9
	env.glow_hdr_threshold = 1.4
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.2
	env.adjustment_contrast = 1.08
	env.fog_enabled = true
	env.fog_light_color = Color(0.85, 0.78, 0.72)
	env.fog_light_energy = 0.75
	env.fog_sun_scatter = 0.12
	env.fog_density = 0.0022
	env.fog_aerial_perspective = 0.7
	var we := WorldEnvironment.new()
	we.environment = env
	_stage.add_child(we)
	_sun = DirectionalLight3D.new()
	_sun.rotation = Vector3(-0.42, -1.25, 0.0)
	_sun.light_color = Color(1.0, 0.8, 0.6)
	_sun.light_energy = 2.5
	_sun.light_angular_distance = 0.5
	_sun.shadow_enabled = true
	_sun.shadow_blur = 1.3
	_sun.directional_shadow_max_distance = 60.0
	_stage.add_child(_sun)
	# A street: asphalt, a curb and sidewalk, shopfronts (matte, in the
	# town's colours) with windows, trim and awnings.
	_box(Vector3(0, -0.05, 0), Vector3(120, 0.1, 120), Color(0.28, 0.28, 0.29), 0.95)
	_box(Vector3(0, 0.07, -4.6), Vector3(120, 0.14, 3.4), Color(0.62, 0.6, 0.56), 0.9)
	_box(Vector3(0, 0.075, -2.86), Vector3(120, 0.15, 0.16), Color(0.7, 0.69, 0.66), 0.85)
	for i in 30:
		_box(Vector3(-40 + i * 3.0, 0.004, 3.0), Vector3(1.6, 0.01, 0.12), Color(0.85, 0.82, 0.7), 0.8) # centre line
	var fronts := [[-22.0, Color(0.55, 0.26, 0.19), 8.5, Color(0.85, 0.8, 0.68)], [-14.0, Color(0.86, 0.8, 0.66), 7.0, Color(0.25, 0.32, 0.3)],
		[-6.0, Color(0.36, 0.46, 0.5), 9.5, Color(0.92, 0.88, 0.8)], [2.0, Color(0.64, 0.33, 0.24), 7.5, Color(0.9, 0.85, 0.72)],
		[10.0, Color(0.84, 0.77, 0.6), 8.0, Color(0.46, 0.2, 0.17)], [18.0, Color(0.42, 0.5, 0.38), 7.0, Color(0.92, 0.88, 0.8)],
		[26.0, Color(0.6, 0.29, 0.22), 9.0, Color(0.85, 0.8, 0.68)]]
	for f: Array in fronts:
		var x: float = f[0]
		var h: float = f[2]
		_box(Vector3(x, h * 0.5, -10.4), Vector3(7.9, h, 8.0), f[1], 0.95)
		_box(Vector3(x, h + 0.2, -6.5), Vector3(7.9, 0.4, 0.3), f[3], 0.9) # cornice
		_box(Vector3(x, 1.55, -6.36), Vector3(5.4, 2.2, 0.06), Color(0.07, 0.09, 0.11), 0.25) # shop window
		_box(Vector3(x, 0.4, -6.34), Vector3(5.6, 0.5, 0.08), f[3], 0.9) # under the window
		_box(Vector3(x, 2.85, -6.3), Vector3(6.0, 0.45, 0.12), f[3], 0.9) # sign band
		for wx: float in [-2.2, 0.0, 2.2]:
			_box(Vector3(x + wx, 4.6, -6.37), Vector3(1.1, 1.6, 0.06), Color(0.09, 0.11, 0.13), 0.25)
			_box(Vector3(x + wx, 3.75, -6.33), Vector3(1.3, 0.1, 0.12), f[3], 0.9)
	_cam = Camera3D.new()
	_cam.near = 0.03
	_cam.far = 400.0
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


func _shot(path: String, frames := 4) -> void:
	for i in frames:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(path)
	print("LAB saved ", path)


func _look_at(eye: Vector3, at: Vector3, fov: float) -> void:
	_cam.fov = fov
	_cam.position = eye
	_cam.look_at(at)


# --- people ------------------------------------------------------------------------------

## The cast: a few people from the street, an officer, a paramedic and a
## firefighter.
func _cast() -> Array:
	var looks := []
	var rng := RandomNumberGenerator.new()
	for seed: int in [7, 12, 40, 3]:
		rng.seed = seed
		looks.append(HumanoidModel.random_appearance(rng))
	looks[0]["outfit"] = {"hat": {"kind": "none"}, "top": {"kind": "jacket", "color": Color(0.7, 0.16, 0.12)},
		"bottom": {"kind": "jeans", "color": Color(0.2, 0.27, 0.4)}, "shoes": {"kind": "sneakers", "color": Color(0.9, 0.9, 0.88)}}
	looks[0]["hair_style"] = 0
	looks[1]["build"] = 1.12
	looks[2]["build"] = 0.92
	looks[3]["build"] = 1.04
	looks[1]["outfit"] = {"hat": {"kind": "toque", "color": Color(0.85, 0.62, 0.15)}, "top": {"kind": "flannel", "color": Color(0.55, 0.12, 0.1), "trim": Color(0.08, 0.08, 0.1)},
		"bottom": {"kind": "trousers", "color": Color(0.36, 0.3, 0.22)}, "shoes": {"kind": "boots", "color": Color(0.35, 0.22, 0.12)}}
	looks[2]["outfit"] = {"hat": {"kind": "none"}, "top": {"kind": "hoodie", "color": Color(0.3, 0.45, 0.55), "print": "spud_co"},
		"bottom": {"kind": "joggers", "color": Color(0.18, 0.18, 0.2)}, "shoes": {"kind": "sneakers", "color": Color(0.2, 0.2, 0.22)}}
	looks[2]["hair_style"] = 1
	looks[3]["outfit"] = {"hat": {"kind": "cap", "color": Color(0.15, 0.3, 0.22), "print": "tim_hardlys"}, "top": {"kind": "tshirt", "color": Color(0.9, 0.86, 0.72), "print": "island_time"},
		"bottom": {"kind": "shorts", "color": Color(0.5, 0.45, 0.32)}, "shoes": {"kind": "sneakers", "color": Color(0.85, 0.85, 0.85)}}
	rng.seed = hash("city")
	looks.append(Officer.uniform("city", rng))
	rng.seed = 21
	var medic := HumanoidModel.random_appearance(rng)
	medic["outfit"] = Responder.uniform("medic")
	looks.append(medic)
	rng.seed = 33
	var fire := HumanoidModel.random_appearance(rng)
	fire["outfit"] = Responder.uniform("firefighter")
	looks.append(fire)
	return looks


func _person(look: Dictionary, folk: bool, at: Vector3, yaw := PI) -> HumanoidModel:
	var m: HumanoidModel = FolkPerson.new() if folk else HumanoidModel.new()
	m.set_appearance(look)
	_stage.add_child(m)
	m.position = at
	m.rotation.y = yaw
	return m


static func _tris(mesh: Mesh) -> int:
	var n := 0
	for si in mesh.get_surface_count():
		var arr := mesh.surface_get_arrays(si)
		n += (arr[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3 if arr[Mesh.ARRAY_INDEX] != null else (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
	return n


func _people(out: String) -> void:
	var looks := _cast()
	for folk: bool in [false, true]:
		var made := []
		for i in looks.size():
			var m := _person(looks[i], folk, Vector3(-3.3 + i * 1.1, 0.14, -4.3), PI - 0.25 + 0.08 * i)
			made.append(m)
		var worst := 0
		for m: HumanoidModel in made:
			worst = maxi(worst, _tris(m.mesh_instance.mesh))
		print("LAB people %s: up to %d triangles, %d surface(s)" % ["folk" if folk else "now", worst, made[0].mesh_instance.mesh.get_surface_count()])
		var tag := "folk" if folk else "now"
		_look_at(Vector3(0.3, 1.45, 2.6), Vector3(0.0, 1.05, -4.3), 42.0)
		await _shot("%s/people_line_%s.png" % [out, tag])
		_look_at(Vector3(3.5, 2.3, 12.0), Vector3(0.0, 0.9, -4.3), 55.0)
		await _shot("%s/people_street_%s.png" % [out, tag])
		for m: HumanoidModel in made:
			m.free()


func _faces(out: String) -> void:
	var looks := _cast()
	for folk: bool in [false, true]:
		var tag := "folk" if folk else "now"
		for i in looks.size():
			var m := _person(looks[i], folk, Vector3(0.0, 0.14, -4.3), PI - 0.35)
			var top := 1.68 * float(looks[i].get("height", 1.75)) / 1.75 + 0.14
			_look_at(Vector3(0.12, top + 0.03, -4.3 + 0.85), Vector3(0.0, top - 0.02, -4.3), 30.0)
			await _shot("%s/face_%d_%s.png" % [out, i, tag])
			m.free()


# --- cars --------------------------------------------------------------------------------

func _cars(out: String) -> void:
	var rng := RandomNumberGenerator.new()
	for id: String in FolkCar.MODELS:
		var spec: Dictionary = FolkCar.MODELS[id]
		var car := FolkCar.make(id, Color.html(spec["colours"][0]))
		_stage.add_child(car)
		car.position = Vector3(0.0, 0.0, 0.0)
		car.rotation.y = -PI * 0.5
		print("LAB car %s: %s" % [id, FolkCar.stats(car)])
		rng.seed = hash(id)
		var driver: HumanoidModel = FolkPerson.new()
		driver.set_appearance(HumanoidModel.random_appearance(rng))
		car.get_node("Seat").add_child(driver)
		driver.position = Vector3(0.0, -driver.height / 1.75 * 0.93, 0.0)
		driver.seated = true
		await process_frame
		var to_model := driver.global_transform.affine_inverse() * car.global_transform
		var grips: Array = []
		for p: Vector3 in car.get_meta("grips"):
			grips.append(to_model * p)
		driver.seated_grips = grips
		var views := {
			"front": [Vector3(-3.8, 1.35, -4.9), Vector3(0, 0.72, 0.0), 42.0],
			"rear": [Vector3(3.9, 1.6, 4.7), Vector3(0, 0.72, 0.2), 42.0],
			"side": [Vector3(7.4, 1.0, 0.0), Vector3(0, 0.8, 0.0), 40.0],
		}
		for v: String in views:
			var spec_v: Array = views[v]
			_look_at(car.global_transform * (spec_v[0] as Vector3), car.global_transform * (spec_v[1] as Vector3), spec_v[2])
			await _shot("%s/car_%s_%s.png" % [out, id, v])
		car.free()


## A street scene: the new cars at the curb and in the lane, the new people
## on the sidewalk, and the same scene with the game's cars and people.
func _scene(out: String) -> void:
	var looks := _cast()
	for folk: bool in [true, false]:
		var tag := "folk" if folk else "now"
		var things := []
		var cars := ["sedan", "wagon", "pickup", "cruiser", "compact"] if folk else ["civique", "jaunt", "halfton", "crown_vista", "pony_gt"]
		var spots := [Vector3(-9.0, 0, -1.7), Vector3(-2.6, 0, -1.7), Vector3(4.6, 0, -1.7), Vector3(-5.0, 0, 1.6), Vector3(3.0, 0, 1.7)]
		var yaws := [-PI * 0.5, -PI * 0.5, -PI * 0.5, PI * 0.5 - 0.06, -PI * 0.5 + 0.04]
		for i in cars.size():
			var car: Node3D
			if folk:
				var spec: Dictionary = FolkCar.MODELS[cars[i]]
				car = FolkCar.make(cars[i], Color.html(spec["colours"][i % (spec["colours"] as Array).size()]))
			else:
				var c := Car.new()
				c.model_id = cars[i]
				var m := CarModels.get_model(cars[i])
				c.paint = Color.html(m["colours"][i % (m["colours"] as Array).size()])
				if cars[i] == "crown_vista":
					c.livery = "cps"
					c.unit = 12
					c.paint = Color.html(str(CarModels.LIVERIES["cps"]["colour"]))
				c.freeze = true
				car = c
			_stage.add_child(car)
			car.position = spots[i]
			car.rotation.y = yaws[i]
			if car is Car:
				(car as Car).set_physics_process(false)
				(car as Car)._animate(0.0)
			things.append(car)
		for i in looks.size():
			var m := _person(looks[i], folk, Vector3(-8.0 + i * 2.3 + (0.6 if i % 2 == 1 else 0.0), 0.14, -4.0 - (i % 3) * 0.5), PI - 0.6 + 0.3 * float(i % 4))
			m.set_motion(0.0)
			things.append(m)
		_look_at(Vector3(6.5, 1.75, 7.5), Vector3(-2.0, 0.9, -2.5), 55.0)
		await _shot("%s/scene_eye_%s.png" % [out, tag], 8)
		_look_at(Vector3(-1.0, 4.2, 10.5), Vector3(-1.5, 0.6, -1.5), 55.0)
		await _shot("%s/scene_chase_%s.png" % [out, tag], 4)
		for t: Node in things:
			t.free()
		await process_frame


## Close up: two people by the sedan, an officer by the cruiser.
func _hero(out: String) -> void:
	var looks := _cast()
	var things := []
	var sedan := FolkCar.make("sedan", Color.html("#7d2a2a"))
	_stage.add_child(sedan)
	sedan.position = Vector3(-1.0, 0, -1.75)
	sedan.rotation.y = -PI * 0.5
	things.append(sedan)
	var cruiser := FolkCar.make("cruiser", Color.WHITE)
	_stage.add_child(cruiser)
	cruiser.position = Vector3(5.2, 0, -1.75)
	cruiser.rotation.y = -PI * 0.5
	things.append(cruiser)
	var a := _person(looks[0], true, Vector3(-0.6, 0.14, -3.6), PI + 0.9)
	var b := _person(looks[2], true, Vector3(0.4, 0.14, -3.9), PI - 1.2)
	var c := _person(looks[4], true, Vector3(3.6, 0.0, -0.55), PI - 0.5)
	things.append_array([a, b, c])
	_look_at(Vector3(1.6, 1.5, 3.3), Vector3(1.2, 1.0, -2.4), 50.0)
	await _shot("%s/hero_folk.png" % out, 8)
	_look_at(Vector3(1.1, 1.6, 1.6), Vector3(3.6, 1.45, -0.55), 32.0)
	await _shot("%s/hero_officer.png" % out, 4)
	for t: Node in things:
		t.free()



# --- round three: real, not cute (docs/style.md) ----------------------------------------

const PEOPLE3 := {
	"a": {"head": 0.8, "hands": 0.72, "shoes": 0.82, "torso": 0.93, "limbs": 0.86, "face": "level"},
	"b": {"head": 0.8, "hands": 0.72, "shoes": 0.82, "torso": 0.93, "limbs": 0.86, "face": "level", "braced": true},
	"c": {"head": 0.8, "hands": 0.72, "shoes": 0.82, "torso": 0.93, "limbs": 0.86, "face": "graphic", "braced": true},
}
## The new cars against the game's own: [new, now].
const CARS3 := [["sedan_r", "civique"], ["minivan", "grand_caravel"], ["truck", "rammer"], ["hatch", "pious"], ["cruiser_r", "crown_vista"]]
const CAR_OPTS := {
	"a": {"round": 0.32},
}
## Option B: the game's own detailed cars, given the same treatment as
## option A: thicker pillars (preview hook), and A's satin paint and
## painted-sky glass swapped onto their surfaces.
const REFINISH := {"pillar": 2.2, "metallic": 0.12, "roughness": 0.5, "clearcoat": 0.3, "clearcoat_roughness": 0.3, "glass": 0.25}


func _people3(out: String) -> void:
	var looks := _cast()
	for opt: String in ["now", "a", "b", "c"]:
		FolkBody_opts(PEOPLE3.get(opt, {}))
		var made := []
		for i in looks.size():
			made.append(_person(looks[i], opt != "now", Vector3(-3.3 + i * 1.1, 0.14, -4.3), PI - 0.25 + 0.08 * i))
		var worst := 0
		for m: HumanoidModel in made:
			worst = maxi(worst, _tris(m.mesh_instance.mesh))
		print("LAB people3 %s: up to %d triangles" % [opt, worst])
		_look_at(Vector3(0.3, 1.45, 2.6), Vector3(0.0, 1.05, -4.3), 42.0)
		await _shot("%s/p3_line_%s.png" % [out, opt])
		_look_at(Vector3(3.5, 2.3, 12.0), Vector3(0.0, 0.9, -4.3), 55.0)
		await _shot("%s/p3_street_%s.png" % [out, opt])
		for m: HumanoidModel in made:
			m.free()
		for i in looks.size():
			var m := _person(looks[i], opt != "now", Vector3(0.0, 0.14, -4.3), PI - 0.35)
			var top := 1.68 * float(looks[i].get("height", 1.75)) / 1.75 + 0.14 - (0.04 if opt != "now" else 0.0)
			_look_at(Vector3(0.12, top + 0.03, -4.3 + 0.78), Vector3(0.0, top - 0.02, -4.3), 30.0)
			await _shot("%s/p3_face_%d_%s.png" % [out, i, opt])
			m.free()


func FolkBody_opts(o: Dictionary) -> void:
	(load("res://tools/style_lab/folk_body.gd") as GDScript).set("opts", o)


func _car3(id: String, opt: String, colour_i: int) -> Node3D:
	if opt == "now" or opt == "b":
		CarModels.preview_restyle = Callable()
		CarBuilder.preview_style = REFINISH if opt == "b" else {}
		Car._mesh_cache.clear()
		CarBuilder._materials.clear()
		var c := Car.new()
		c.model_id = id
		var m := CarModels.get_model(id)
		c.paint = Color.html(m["colours"][colour_i % (m["colours"] as Array).size()])
		if id == "crown_vista":
			c.livery = "cps"
			c.unit = 12
			c.paint = Color.html(str(CarModels.LIVERIES["cps"]["colour"]))
		c.freeze = true
		return c
	FolkCar.opts = CAR_OPTS[opt]
	var spec: Dictionary = FolkCar.REAL[id]
	return FolkCar.make(id, Color.html(spec["colours"][colour_i % (spec["colours"] as Array).size()]))


func _cars3(out: String) -> void:
	for opt: String in ["now", "a", "b"]:
		for pair: Array in CARS3:
			var id: String = pair[1] if opt in ["now", "b"] else pair[0]
			var car := _car3(id, opt, 0)
			_stage.add_child(car)
			car.rotation.y = -PI * 0.5
			if car is Car:
				(car as Car).set_physics_process(false)
				(car as Car)._animate(0.0)
				if opt == "b":
					_treat(car as Car)
			else:
				print("LAB car3 %s %s: %s" % [opt, id, FolkCar.stats(car)])
			for v: Array in [["front", Vector3(-4.2, 1.45, -5.4), Vector3(0, 0.75, 0.0)], ["side", Vector3(7.8, 1.1, 0.0), Vector3(0, 0.85, 0.0)]]:
				_look_at(car.global_transform * (v[1] as Vector3), car.global_transform * (v[2] as Vector3), 40.0)
				await _shot("%s/c3_%s_%s_%s.png" % [out, pair[0], v[0], opt])
			car.free()
			await process_frame
	CarModels.preview_restyle = Callable()
	CarBuilder.preview_style = {}


func _scene3(out: String) -> void:
	var looks := _cast()
	for opt: String in ["now", "a", "b"]:
		FolkBody_opts(PEOPLE3["b"] if opt != "now" else {})
		var things := []
		var spots := [Vector3(-9.0, 0, -1.7), Vector3(-2.4, 0, -1.7), Vector3(4.6, 0, -1.7), Vector3(-5.0, 0, 1.6), Vector3(3.0, 0, 1.7)]
		var yaws := [-PI * 0.5, -PI * 0.5, -PI * 0.5, PI * 0.5 - 0.06, -PI * 0.5 + 0.04]
		for i in CARS3.size():
			var pair: Array = CARS3[i]
			var car := _car3(pair[1] if opt in ["now", "b"] else pair[0], opt, i + 1)
			_stage.add_child(car)
			car.position = spots[i]
			car.rotation.y = yaws[i]
			if car is Car:
				(car as Car).set_physics_process(false)
				(car as Car)._animate(0.0)
				if opt == "b":
					_treat(car as Car)
			things.append(car)
		for i in looks.size():
			var m := _person(looks[i], opt != "now", Vector3(-8.0 + i * 2.3 + (0.6 if i % 2 == 1 else 0.0), 0.14, -4.0 - (i % 3) * 0.5), PI - 0.6 + 0.3 * float(i % 4))
			things.append(m)
		_look_at(Vector3(-1.0, 4.2, 10.5), Vector3(-1.5, 0.6, -1.5), 55.0)
		await _shot("%s/s3_chase_%s.png" % [out, opt], 8)
		_look_at(Vector3(6.5, 1.75, 7.5), Vector3(-2.0, 0.9, -2.5), 55.0)
		await _shot("%s/s3_eye_%s.png" % [out, opt], 4)
		for t: Node in things:
			t.free()
		await process_frame


## Option B's treatment on one of the game's cars: its paint and glass
## surfaces drawn with option A's shaders.
func _treat(car: Car) -> void:
	var glass := CarBuilder.material("glass")
	var paint := CarBuilder.paint_material(car.paint)
	for mi: MeshInstance3D in car.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null:
			continue
		for si in mi.mesh.get_surface_count():
			var m := mi.get_active_material(si)
			if m == glass:
				mi.set_surface_override_material(si, FolkCar.material("glass"))
			elif m == paint:
				mi.set_surface_override_material(si, FolkCar.paint_material(car.paint))


## Close-ups, one picture each: faces and full figures of four people, and
## each car from the front and the back, for every option, lit from the
## front three-quarters so the details show.
func _closeups(out: String) -> void:
	var sun_dir := -_sun.global_transform.basis.z
	var toward := Vector2(-sun_dir.x, -sun_dir.z).normalized() # toward the sun, on the ground
	var face_dir := toward.rotated(0.6)
	var cam_dir := toward.rotated(0.15)
	var yaw_for := func(f: Vector2) -> float: return atan2(-f.x, -f.y)
	var at := Vector3(0.0, 0.0, 2.0)
	var looks := _cast()
	var names := {0: "jacket", 1: "flannel", 4: "officer", 5: "paramedic"}
	for opt: String in ["now", "a", "b", "c"]:
		FolkBody_opts(PEOPLE3.get(opt, {}))
		for i: int in names:
			var m := _person(looks[i], opt != "now", at, yaw_for.call(face_dir))
			var h := float(looks[i].get("height", 1.75)) / 1.75
			var head := (1.68 if opt == "now" else 1.64) * h
			var cd := Vector3(cam_dir.x, 0.0, cam_dir.y)
			_look_at(at + cd * 0.62 + Vector3(0, head + 0.02, 0), at + Vector3(0, head - 0.01, 0), 30.0)
			await _shot("%s/person_%s_%s_face.png" % [out, opt, names[i]], 5)
			_look_at(at + cd * 3.1 + Vector3(0, 1.05, 0), at + Vector3(0, 0.92 * h, 0), 36.0)
			await _shot("%s/person_%s_%s_full.png" % [out, opt, names[i]], 3)
			m.free()
	for opt: String in ["now", "a", "b"]:
		for pair: Array in CARS3:
			var id: String = pair[1] if opt in ["now", "b"] else pair[0]
			var car := _car3(id, opt, 0)
			_stage.add_child(car)
			car.position = at
			car.rotation.y = yaw_for.call(face_dir)
			if car is Car:
				(car as Car).set_physics_process(false)
				(car as Car)._animate(0.0)
				if opt == "b":
					_treat(car as Car)
			var f3 := Vector3(face_dir.x, 0.0, face_dir.y)
			var side := Vector3(-face_dir.y, 0.0, face_dir.x)
			_look_at(at + f3 * 4.6 + side * 2.6 + Vector3(0, 1.35, 0), at + Vector3(0, 0.75, 0) + f3 * 0.3, 40.0)
			await _shot("%s/car_%s_%s_front.png" % [out, opt, pair[0]], 5)
			_look_at(at - f3 * 4.8 + side * 2.4 + Vector3(0, 1.5, 0), at + Vector3(0, 0.75, 0) - f3 * 0.3, 40.0)
			await _shot("%s/car_%s_%s_rear.png" % [out, opt, pair[0]], 3)
			if pair[0] == "cruiser_r":
				_look_at(at + side * 4.2 + f3 * 0.6 + Vector3(0, 1.0, 0), at + Vector3(0, 0.75, 0) + f3 * 0.4, 38.0)
				await _shot("%s/car_%s_%s_side.png" % [out, opt, pair[0]], 3)
			car.free()
			await process_frame
	CarModels.preview_restyle = Callable()
	CarBuilder.preview_style = {}



# --- round four: cars like a good diecast model -----------------------------------------

## People, round four: B's straight face and posture, a real head, a
## thinner neck, lighter hair, fingers.
const PEOPLE4 := {"head": 0.8, "hands": 0.72, "shoes": 0.82, "torso": 0.93, "limbs": 0.86, "face": "level", "braced": true,
	"real_head": true, "neck": 0.82, "light_hair": true, "fingers": true}

const DIECAST := [["sedan", "civique"], ["coupe", "pony_gt"], ["pickup", "halfton"], ["wagon", "jaunt"], ["cruiser", "crown_vista"]]


func _diecast(out: String) -> void:
	var sun_dir := -_sun.global_transform.basis.z
	var toward := Vector2(-sun_dir.x, -sun_dir.z).normalized()
	var face_dir := toward.rotated(0.6)
	var yaw := atan2(-face_dir.x, -face_dir.y)
	var at := Vector3(0.0, 0.0, 2.0)
	var only := str(_args.get("cars", ""))
	for pair: Array in DIECAST:
		if only != "" and not (pair[0] in only.split(",")):
			continue
		for opt: String in ["new", "now"]:
			if opt == "now" and _args.has("nonow"):
				continue
			var car: Node3D
			if opt == "new":
				var spec: Dictionary = Diecast.MODELS[pair[0]]
				car = Diecast.make(pair[0], Color.html(spec["colours"][0]))
			else:
				car = _car3(pair[1], "now", 0)
			_stage.add_child(car)
			car.position = at
			car.rotation.y = yaw
			if car is Car:
				(car as Car).set_physics_process(false)
				(car as Car)._animate(0.0)
			else:
				print("LAB diecast %s: %s" % [pair[0], Diecast.stats(car)])
			var f3 := Vector3(face_dir.x, 0.0, face_dir.y)
			var side := Vector3(-face_dir.y, 0.0, face_dir.x)
			var views := {
				"hero": [f3 * 4.2 + side * 2.6 + Vector3(0, 0.62, 0), Vector3(0, 0.62, 0) + f3 * 0.2, 42.0],
				"rear": [-f3 * 4.6 + side * 2.4 + Vector3(0, 1.1, 0), Vector3(0, 0.7, 0) - f3 * 0.3, 40.0],
				"side": [side * 6.2 + Vector3(0, 0.75, 0), Vector3(0, 0.72, 0), 42.0],
				"detail": [f3 * 2.6 + side * 1.6 + Vector3(0, 0.75, 0), Vector3(0, 0.55, 0) + f3 * 1.9 + side * 0.55, 34.0],
				"top": [f3 * 3.2 + side * 3.2 + Vector3(0, 3.2, 0), Vector3(0, 0.6, 0), 40.0],
			}
			for v: String in views:
				var spec_v: Array = views[v]
				_look_at(at + (spec_v[0] as Vector3), at + (spec_v[1] as Vector3), spec_v[2])
				await _shot("%s/dc_%s_%s_%s.png" % [out, pair[0], v, opt], 4)
			car.free()
			await process_frame



func _people4(out: String) -> void:
	var sun_dir := -_sun.global_transform.basis.z
	var toward := Vector2(-sun_dir.x, -sun_dir.z).normalized()
	# Turned away from the sun, so it rakes across the face and shows its shape.
	var face_dir := toward.rotated(1.05)
	var cam_dir := face_dir.rotated(-0.4)
	var yaw := atan2(-face_dir.x, -face_dir.y)
	var at := Vector3(0.0, 0.0, 2.0)
	var looks := _cast()
	var names := {0: "jacket", 1: "flannel", 2: "hoodie", 3: "tshirt", 4: "officer", 5: "paramedic", 6: "firefighter"}
	for opt: String in ["b", "new"]:
		FolkBody_opts(PEOPLE3["b"] if opt == "b" else PEOPLE4)
		for i: int in names:
			var m := _person(looks[i], true, at, yaw)
			var h := float(looks[i].get("height", 1.75)) / 1.75
			var head := 1.64 * h
			var cd := Vector3(cam_dir.x, 0.0, cam_dir.y)
			if i == 0:
				print("LAB people4 %s: %d triangles" % [opt, _tris(m.mesh_instance.mesh)])
			_look_at(at + cd * 0.62 + Vector3(0, head + 0.02, 0), at + Vector3(0, head - 0.01, 0), 30.0)
			await _shot("%s/p4_%s_%s_face.png" % [out, opt, names[i]], 5)
			_look_at(at + cd * 3.1 + Vector3(0, 1.05, 0), at + Vector3(0, 0.92 * h, 0), 36.0)
			await _shot("%s/p4_%s_%s_full.png" % [out, opt, names[i]], 3)
			if i == 0:
				var side := Vector3(-cam_dir.y, 0.0, cam_dir.x)
				_look_at(at + side * 0.55 + cd * 0.25 + Vector3(0, 0.95 * h, 0), at + Vector3(0, 0.9 * h, 0) + side * 0.2, 32.0)
				await _shot("%s/p4_%s_%s_hand.png" % [out, opt, names[i]], 3)
			m.free()


# --- the Blender test ----------------------------------------------------------------------

const BlenderPerson := preload("res://tools/style_lab/blender_person.gd")


func _blender(out: String) -> void:
	var sun_dir := -_sun.global_transform.basis.z
	var toward := Vector2(-sun_dir.x, -sun_dir.z).normalized()
	var face_dir := toward.rotated(1.05)
	var cam_dir := face_dir.rotated(-0.4)
	var yaw := atan2(-face_dir.x, -face_dir.y)
	var at := Vector3(0.0, 0.0, 2.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("city")
	var look := Officer.uniform("city", rng)
	look["height"] = 1.75
	for opt: String in ["round4", "blender"]:
		var m: HumanoidModel
		if opt == "blender":
			m = BlenderPerson.new()
			m.set_appearance(look)
			_stage.add_child(m)
		else:
			FolkBody_opts(PEOPLE4)
			m = _person(look, true, at, yaw)
		m.position = at
		m.rotation.y = yaw
		await process_frame
		print("LAB blender %s: %d triangles" % [opt, _tris(m.mesh_instance.mesh)])
		var cd := Vector3(cam_dir.x, 0.0, cam_dir.y)
		var side := Vector3(-cam_dir.y, 0.0, cam_dir.x)
		_look_at(at + cd * 0.62 + Vector3(0, 1.66, 0), at + Vector3(0, 1.63, 0), 30.0)
		await _shot("%s/bl_officer_face_%s.png" % [out, opt], 6)
		_look_at(at + cd * 3.1 + Vector3(0, 1.05, 0), at + Vector3(0, 0.92, 0), 36.0)
		await _shot("%s/bl_officer_full_%s.png" % [out, opt], 3)
		_look_at(at - cd * 2.6 + side * 0.8 + Vector3(0, 1.3, 0), at + Vector3(0, 1.1, 0), 36.0)
		await _shot("%s/bl_officer_back_%s.png" % [out, opt], 3)
		# Moving: walking, then the radio (HumanoidModel's own poses).
		m.set_motion(1.6)
		for i in 20:
			m._process(1.0 / 30.0)
			await process_frame
		_look_at(at + side * 3.0 + cd * 1.2 + Vector3(0, 1.1, 0), at + Vector3(0, 0.9, 0), 36.0)
		await _shot("%s/bl_officer_walk_%s.png" % [out, opt], 1)
		m.free()
		await process_frame
