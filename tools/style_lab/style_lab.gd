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

const DIECAST := [["hatchhand", "pious"], ["hatch", "pious"], ["civique", "civique"], ["sedan", "civique"], ["coupe", "pony_gt"], ["pickup", "halfton"], ["wagon", "jaunt"], ["cruiser", "crown_vista"]]


func _diecast(out: String) -> void:
	if _args.has("bodies"):
		Diecast.body_dir = str(_args["bodies"])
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
				await process_frame
				if _args.has("dump"):
					_dump(car, "%s/in_%s.json" % [out, pair[0]])
					car.free()
					continue
				var ao_path := "%s/ao_%s.json" % [out, pair[0]]
				if FileAccess.file_exists(ao_path):
					_apply_ao(car, ao_path)
			var f3 := Vector3(face_dir.x, 0.0, face_dir.y)
			var side := Vector3(-face_dir.y, 0.0, face_dir.x)
			var views := {
				"hero": [f3 * 4.2 + side * 2.6 + Vector3(0, 0.62, 0), Vector3(0, 0.62, 0) + f3 * 0.2, 42.0],
				"rear": [-f3 * 4.6 + side * 2.4 + Vector3(0, 1.1, 0), Vector3(0, 0.7, 0) - f3 * 0.3, 40.0],
				"side": [side * 6.2 + Vector3(0, 0.75, 0), Vector3(0, 0.72, 0), 42.0],
				"detail": [f3 * 2.6 + side * 1.6 + Vector3(0, 0.75, 0), Vector3(0, 0.55, 0) + f3 * 1.9 + side * 0.55, 34.0],
				"top": [f3 * 3.2 + side * 3.2 + Vector3(0, 3.2, 0), Vector3(0, 0.6, 0), 40.0],
				"play": [-f3 * 7.5 + side * 1.5 + Vector3(0, 2.7, 0), Vector3(0, 0.8, 0) + f3 * 2.0, 65.0],
				# As Joe's reference photo of the real car: front three-quarters,
				# its left side, from about chest height.
				# As Joe's second reference: high, from behind on the left.
				"ref2": [-f3 * 5.8 - side * 3.6 + Vector3(0, 1.7, 0), Vector3(0, 0.62, 0) - f3 * 0.25, 30.0],
				"ref": [f3 * 5.4 - side * 6.6 + Vector3(0, 1.45, 0), Vector3(0, 0.66, 0) + f3 * 0.2, 24.0],
				# The front wheel up close, a little from the front; the
				# glasshouse from the side and a little high (the pillars).
				"wheel": [f3 * 1.75 + side * 1.75 + Vector3(0, 0.42, 0), f3 * 1.2 + side * 0.8 + Vector3(0, 0.3, 0), 30.0],
				"pillars": [f3 * 1.6 + side * 3.6 + Vector3(0, 1.55, 0), Vector3(0, 1.0, 0) + f3 * 0.2, 36.0],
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


# --- the prototype round: a person, a car, a prop; now vs new --------------------------------
#
#   1. --what=protodump --out=DIR   writes DIR/in_*.json (the new models' meshes)
#   2. python3 -I tools/style_lab/blender/bake_ao.py DIR/in_X.json DIR/ao_X.json [distance]
#   3. --what=proto --out=DIR       renders now / new / new with the bake

func _islander() -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var look := HumanoidModel.random_appearance(rng)
	look["height"] = 1.75
	look["hair_style"] = 0
	look["outfit"] = {"hat": {"kind": "cap", "color": Color(0.13, 0.22, 0.36), "print": ""},
		"top": {"kind": "jacket", "color": Color(0.52, 0.17, 0.12)},
		"bottom": {"kind": "jeans", "color": Color(0.2, 0.27, 0.4)},
		"shoes": {"kind": "sneakers", "color": Color(0.88, 0.88, 0.86)}}
	return look


func _officer() -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("city")
	var look := Officer.uniform("city", rng)
	look["height"] = 1.75
	return look


## Every mesh surface under `root`, in a fixed order: [MeshInstance3D, surface].
static func _surfaces(root: Node) -> Array:
	var out := []
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null or mi.visibility_range_begin > 0.0:
			continue
		for si in mi.mesh.get_surface_count():
			out.append([mi, si])
	return out


func _dump(root: Node3D, path: String) -> void:
	var meshes := []
	for e: Array in _surfaces(root):
		var mi: MeshInstance3D = e[0]
		var arr := mi.mesh.surface_get_arrays(e[1])
		var xf := root.global_transform.affine_inverse() * mi.global_transform
		var v := []
		for p: Vector3 in arr[Mesh.ARRAY_VERTEX]:
			var q := xf * p
			v.append_array([q.x, q.y, q.z])
		meshes.append({"verts": v, "indices": Array(arr[Mesh.ARRAY_INDEX])})
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(JSON.stringify({"meshes": meshes}))
	f.close()
	print("LAB dumped ", path, " (", meshes.size(), " surfaces)")


## Multiplies a bake's occlusion into the vertex colours of every surface
## under `root` (each mesh rebuilt once, its surfaces and materials kept).
func _apply_ao(root: Node3D, path: String) -> void:
	var ao: Array = (JSON.parse_string(FileAccess.get_file_as_string(path)) as Dictionary)["ao"]
	var list := _surfaces(root)
	var done := {}
	for i in list.size():
		var mi: MeshInstance3D = list[i][0]
		if done.has(mi):
			continue
		done[mi] = true
		var old: Mesh = mi.mesh
		var nm := ArrayMesh.new()
		for si in old.get_surface_count():
			var k := list.find([mi, si])
			var arr := old.surface_get_arrays(si)
			var vals: Array = ao[k] if k >= 0 else []
			var cols: PackedColorArray = arr[Mesh.ARRAY_COLOR] if arr[Mesh.ARRAY_COLOR] != null else PackedColorArray()
			if cols.is_empty():
				cols.resize((arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size())
				cols.fill(Color.WHITE)
			for j in mini(cols.size(), vals.size()):
				# Only the deep spots: open surfaces stay their colour.
				var m := lerpf(0.62, 1.0, clampf(float(vals[j]) / 0.82, 0.0, 1.0))
				cols[j] = Color(cols[j].r * m, cols[j].g * m, cols[j].b * m, cols[j].a)
			arr[Mesh.ARRAY_COLOR] = cols
			var fmt: int = (old as ArrayMesh).surface_get_format(si)
			var flags := 0
			for sh: int in [Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT, Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT, Mesh.ARRAY_FORMAT_CUSTOM2_SHIFT, Mesh.ARRAY_FORMAT_CUSTOM3_SHIFT]:
				flags |= fmt & (Mesh.ARRAY_FORMAT_CUSTOM_MASK << sh)
			flags |= fmt & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
			nm.add_surface_from_arrays(old.surface_get_primitive_type(si), arr, [], {}, flags)
			nm.surface_set_material(si, old.surface_get_material(si))
		mi.mesh = nm


func _proto_person(which: String, version: String) -> HumanoidModel:
	var look := _officer() if which == "officer" else _islander()
	var m: HumanoidModel
	if version == "now":
		m = HumanoidModel.new()
	else:
		FolkBody_opts(PEOPLE4)
		m = FolkPerson.new()
	m.set_appearance(look)
	_stage.add_child(m)
	return m


func _protodump(out: String) -> void:
	DirAccess.make_dir_recursive_absolute(out)
	for which: String in ["officer", "islander"]:
		var m := _proto_person(which, "new")
		await process_frame
		_dump(m, "%s/in_%s.json" % [out, which])
		m.free()
	var car := Diecast.make("sedan", Color.html("#6e1e23"))
	_stage.add_child(car)
	await process_frame
	_dump(car, "%s/in_sedan.json" % out)
	car.free()


func _hydrant(version: String) -> Node3D:
	var mi := MeshInstance3D.new()
	if version == "now":
		mi.mesh = StreetClutter._make_hydrant()
	else:
		var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tools/style_lab/blender/hydrant.json"))
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		var v := PackedVector3Array()
		var n := PackedVector3Array()
		var c := PackedColorArray()
		var fv: Array = d["verts"]
		var fn: Array = d["normals"]
		var fc: Array = d["colors"]
		for i in fv.size() / 3:
			v.append(Vector3(fv[i * 3], fv[i * 3 + 1], fv[i * 3 + 2]))
			n.append(Vector3(fn[i * 3], fn[i * 3 + 1], fn[i * 3 + 2]))
			# Picked in sRGB: to linear, as docs/style.md asks.
			c.append(Color(fc[i * 3], fc[i * 3 + 1], fc[i * 3 + 2]).srgb_to_linear())
		arrays[Mesh.ARRAY_VERTEX] = v
		arrays[Mesh.ARRAY_NORMAL] = n
		arrays[Mesh.ARRAY_COLOR] = c
		arrays[Mesh.ARRAY_INDEX] = PackedInt32Array(d["indices"])
		var am := ArrayMesh.new()
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mi.mesh = ModelLod.finish(am)
		mi.material_override = Materials.get_shared().vertex_colour(0.5)
	return mi


func _proto(out: String) -> void:
	var sun_dir := -_sun.global_transform.basis.z
	var toward := Vector2(-sun_dir.x, -sun_dir.z).normalized()
	var face_dir := toward.rotated(0.75)
	var cam_dir := face_dir.rotated(-0.3)
	var yaw := atan2(-face_dir.x, -face_dir.y)
	var at := Vector3(0.0, 0.0, 2.0)
	var f3 := Vector3(face_dir.x, 0.0, face_dir.y)
	var cd := Vector3(cam_dir.x, 0.0, cam_dir.y)
	var side := Vector3(-cam_dir.y, 0.0, cam_dir.x)
	# People.
	for which: String in ["officer", "islander"]:
		for version: String in ["now", "new", "baked"]:
			var m := _proto_person(which, version)
			m.position = at
			m.rotation.y = yaw
			await process_frame
			if version == "baked":
				_apply_ao(m, "%s/ao_%s.json" % [out, which])
			print("LAB proto %s %s: %d triangles, %d surface(s)" % [which, version, _tris(m.mesh_instance.mesh), m.mesh_instance.mesh.get_surface_count()])
			_look_at(at + cd * 0.7 + Vector3(0, 1.64, 0), at + Vector3(0, 1.6, 0), 30.0)
			await _shot("%s/p_%s_face_%s.png" % [out, which, version], 5)
			_look_at(at + cd * 3.0 + Vector3(0, 1.1, 0), at + Vector3(0, 0.92, 0), 36.0)
			await _shot("%s/p_%s_full_%s.png" % [out, which, version], 3)
			_look_at(at - cd * 2.6 + side * 1.2 + Vector3(0, 1.35, 0), at + Vector3(0, 1.0, 0), 36.0)
			await _shot("%s/p_%s_back_%s.png" % [out, which, version], 3)
			# Play distance: the chase camera's view of someone on the sidewalk.
			_look_at(at + cd * 11.0 + side * 3.0 + Vector3(0, 2.6, 0), at + Vector3(0, 0.9, 0), 60.0)
			await _shot("%s/p_%s_play_%s.png" % [out, which, version], 3)
			m.set_motion(1.5)
			for i in 24:
				m._process(1.0 / 30.0)
				await process_frame
			_look_at(at + side * 3.2 + cd * 0.8 + Vector3(0, 1.1, 0), at + Vector3(0, 0.9, 0), 36.0)
			await _shot("%s/p_%s_walk_%s.png" % [out, which, version], 1)
			m.free()
			await process_frame
	# The car.
	for version: String in ["now", "new", "baked"]:
		var car: Node3D
		if version == "now":
			car = _car3("civique", "now", 0)
			(car as Car).paint = Color.html("#6e1e23")
		else:
			car = Diecast.make("sedan", Color.html("#6e1e23"))
		_stage.add_child(car)
		car.position = at
		car.rotation.y = yaw
		if car is Car:
			(car as Car).set_physics_process(false)
			(car as Car)._animate(0.0)
		await process_frame
		if version == "baked":
			_apply_ao(car, "%s/ao_sedan.json" % out)
		var tris := 0
		var calls := 0
		for e: Array in _surfaces(car):
			calls += 1
			var arr := (e[0] as MeshInstance3D).mesh.surface_get_arrays(e[1])
			tris += (arr[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3 if arr[Mesh.ARRAY_INDEX] != null else (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
		print("LAB proto car %s: %d triangles up close, %d draw calls" % [version, tris, calls])
		var sd := Vector3(-face_dir.y, 0.0, face_dir.x)
		_look_at(at + f3 * 4.4 + sd * 2.8 + Vector3(0, 1.0, 0), at + Vector3(0, 0.65, 0) + f3 * 0.2, 42.0)
		await _shot("%s/c_front_%s.png" % [out, version], 5)
		_look_at(at - f3 * 4.8 + sd * 2.4 + Vector3(0, 1.4, 0), at + Vector3(0, 0.7, 0) - f3 * 0.3, 40.0)
		await _shot("%s/c_rear_%s.png" % [out, version], 3)
		_look_at(at + f3 * 2.4 + sd * 1.5 + Vector3(0, 0.8, 0), at + Vector3(0, 0.55, 0) + f3 * 1.7 + sd * 0.5, 34.0)
		await _shot("%s/c_close_%s.png" % [out, version], 3)
		# Play distance: from behind and above, as the chase camera follows.
		_look_at(at - f3 * 7.5 + Vector3(0, 2.7, 0), at + Vector3(0, 0.8, 0) + f3 * 2.0, 65.0)
		await _shot("%s/c_play_%s.png" % [out, version], 3)
		car.free()
		await process_frame
	# The prop.
	for version: String in ["now", "new"]:
		var h := _hydrant(version)
		_stage.add_child(h)
		h.position = Vector3(0.0, 0.14, -3.3)
		h.rotation.y = yaw + PI
		await process_frame
		print("LAB proto hydrant %s: %d triangles" % [version, _tris(h.mesh)])
		var hp := h.position
		_look_at(hp + cd * 1.3 + Vector3(0, 0.8, 0), hp + Vector3(0, 0.45, 0), 40.0)
		await _shot("%s/h_close_%s.png" % [out, version], 4)
		_look_at(hp + cd * 9.0 + side * 2.0 + Vector3(0, 2.4, 0), hp + Vector3(0, 0.5, 0), 55.0)
		await _shot("%s/h_play_%s.png" % [out, version], 3)
		h.free()



# --- the character sheet: the TCA Islander ---------------------------------------------------

## The brand Islander: a plate-green work jacket with the game's own print,
## a red clay toque, jeans, work boots, and the straight face.
func _brand_look() -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var look := HumanoidModel.random_appearance(rng)
	look["height"] = 1.78
	look["build"] = 1.04
	look["hair_style"] = 0
	look["skin"] = Color(0.86, 0.66, 0.53)
	look["hair"] = Color(0.3, 0.2, 0.12)
	look["outfit"] = {"hat": {"kind": "toque", "color": Color.html("#b5482e")},
		"top": {"kind": "jacket", "color": Color.html("#1f6b45"), "print": "tca"},
		"bottom": {"kind": "jeans", "color": Color.html("#2c4a6e")},
		"shoes": {"kind": "boots", "color": Color(0.27, 0.18, 0.11)}}
	look["under"] = Color.html("#f2efe6")
	return look


func _sheetdump(out: String) -> void:
	DirAccess.make_dir_recursive_absolute(out)
	FolkBody_opts(PEOPLE4)
	var m: HumanoidModel = FolkPerson.new()
	m.set_appearance(_brand_look())
	_stage.add_child(m)
	await process_frame
	_dump(m, "%s/in_brand.json" % out)
	m.free()


## A photo studio: a paper-coloured sweep under the same sun and sky.
func _studio() -> void:
	for c in _stage.get_children():
		if c is MeshInstance3D:
			c.free()
	var paper := Color.html("#f2efe6")
	_box(Vector3(0, -0.05, 0), Vector3(60, 0.1, 60), paper.darkened(0.06), 0.95)
	_box(Vector3(0, 6.0, -6.0), Vector3(60, 12.0, 0.2), paper.darkened(0.02), 0.95)


func _sheet(out: String) -> void:
	_studio()
	var sun_dir := -_sun.global_transform.basis.z
	var toward := Vector2(-sun_dir.x, -sun_dir.z).normalized()
	var at := Vector3(0.0, 0.0, 0.0)
	FolkBody_opts(PEOPLE4)
	var m: HumanoidModel = FolkPerson.new()
	m.set_appearance(_brand_look())
	_stage.add_child(m)
	m.position = at
	await process_frame
	_apply_ao(m, "%s/ao_brand.json" % out)
	print("LAB sheet brand: %d triangles" % _tris(m.mesh_instance.mesh))
	# The hero: three-quarters, lit from the front side, camera a little low.
	# People face -z; the camera is on +z, so PI is a straight front view.
	var turns := {"hero": PI - 0.55, "front": PI, "three": PI - 0.75, "side": PI * 0.5, "back": 0.0}
	for v: String in turns:
		m.rotation.y = float(turns[v])
		var cam := Vector3(0.0, 1.0, 4.2) if v != "hero" else Vector3(0.6, 0.85, 3.6)
		_look_at(cam, Vector3(0.0, 0.92, 0.0), 30.0 if v != "hero" else 34.0)
		await _shot("%s/sheet_%s.png" % [out, v], 5)
	m.rotation.y = PI - 0.45
	_look_at(Vector3(0.18, 1.66, 0.8), Vector3(0.0, 1.62, 0.0), 26.0)
	await _shot("%s/sheet_face.png" % out, 4)
	# Walking, mid-stride.
	m.rotation.y = PI * 0.5 + 0.35
	m.set_motion(1.6)
	for i in 28:
		m._process(1.0 / 30.0)
		await process_frame
	_look_at(Vector3(0.2, 1.0, 4.0), Vector3(0.0, 0.92, 0.0), 30.0)
	await _shot("%s/sheet_walk.png" % out, 1)
	m.free()
	# The cast in silhouette: flat ink on paper.
	var env: Environment = (_stage.get_child(0) as WorldEnvironment).environment
	var ink := StandardMaterial3D.new()
	ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ink.albedo_color = Color.html("#1b1d1f")
	var looks := _cast()
	looks.insert(0, _brand_look())
	var cast := []
	for i in looks.size():
		var p: HumanoidModel = FolkPerson.new()
		p.set_appearance(looks[i])
		_stage.add_child(p)
		p.position = Vector3(-3.6 + i * 0.95, 0.0, 0.0)
		p.rotation.y = PI - 0.35
		cast.append(p)
	await process_frame
	for p: HumanoidModel in cast:
		p.mesh_instance.material_override = ink
	for c in _stage.get_children():
		if c is MeshInstance3D:
			(c as MeshInstance3D).visible = false
	var bg := env.background_mode
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color.html("#f2efe6")
	env.adjustment_enabled = false
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	_look_at(Vector3(-0.3, 1.0, 7.5), Vector3(-0.3, 0.92, 0.0), 32.0)
	await _shot("%s/sheet_cast_ink.png" % out, 4)
	# And in colour.
	env.background_mode = bg
	env.adjustment_enabled = true
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	for c in _stage.get_children():
		if c is MeshInstance3D:
			(c as MeshInstance3D).visible = true
	for p: HumanoidModel in cast:
		p.mesh_instance.material_override = null
	await _shot("%s/sheet_cast.png" % out, 4)


## Dumps each diecast car's body cage for subd_body.py.
func _cagedump(out: String) -> void:
	DirAccess.make_dir_recursive_absolute(out)
	for id: String in Diecast.MODELS:
		var b = Diecast.new()
		b.spec = Diecast.MODELS[id].duplicate()
		b.spec["_id"] = id
		b.cab = b.spec["cab"]
		var f := FileAccess.open("%s/cage_%s.json" % [out, id], FileAccess.WRITE)
		f.store_string(JSON.stringify(b.cage(id)))
		f.close()
		print("LAB cage ", id)


# --- the faceted people (Joe's pick: flat facets, adult, deadpan) ------------------------------

const FacetPerson := preload("res://tools/style_lab/facet_person.gd")


## Everyone, not just men: the cast plus women, an older man, a teenager,
## Tenner and the FIP, with the faceted-only keys (figure, beard, glasses).
func _facet_cast() -> Dictionary:
	var c := _cast()
	var rng := RandomNumberGenerator.new()
	var civ := [c[0], c[1], c[2], c[3]]
	c[1]["beard"] = "full"
	c[0]["talking"] = true
	c[3]["moustache"] = true
	var w1 := {"skin": Color(0.58, 0.4, 0.28), "hair": Color(0.1, 0.08, 0.07), "height": 1.66, "build": 0.9, "hair_style": 1, "figure": "f", "talking": true,
		"outfit": {"hat": {"kind": "none"}, "top": {"kind": "jacket", "color": Color.html("#2c5a7a")},
			"bottom": {"kind": "jeans", "color": Color(0.16, 0.2, 0.3)}, "shoes": {"kind": "boots", "color": Color(0.2, 0.13, 0.08)}}}
	var w2 := {"skin": Color(0.95, 0.8, 0.69), "hair": Color(0.72, 0.58, 0.36), "height": 1.63, "build": 0.88, "hair_style": 1, "figure": "f",
		"outfit": {"hat": {"kind": "toque", "color": Color.html("#f2c230")}, "top": {"kind": "hoodie", "color": Color.html("#1f6b45"), "print": "spud_co"},
			"bottom": {"kind": "joggers", "color": Color(0.2, 0.2, 0.22)}, "shoes": {"kind": "sneakers", "color": Color(0.92, 0.92, 0.9)}}}
	var w3 := {"skin": Color(0.76, 0.57, 0.43), "hair": Color(0.62, 0.6, 0.58), "height": 1.6, "build": 0.95, "hair_style": 1, "figure": "f", "glasses": Color(0.1, 0.08, 0.08),
		"outfit": {"hat": {"kind": "none"}, "top": {"kind": "flannel", "color": Color.html("#b5482e"), "trim": Color(0.1, 0.08, 0.08)},
			"bottom": {"kind": "trousers", "color": Color(0.3, 0.28, 0.24)}, "shoes": {"kind": "boots", "color": Color(0.12, 0.1, 0.09)}}}
	var old := {"skin": Color(0.87, 0.69, 0.57), "hair": Color(0.8, 0.79, 0.76), "height": 1.72, "build": 1.08, "hair_style": 2, "beard": "full", "glasses": Color(0.3, 0.22, 0.12),
		"outfit": {"hat": {"kind": "cap", "color": Color.html("#1f6b45"), "print": "tim_hardlys"}, "top": {"kind": "jacket", "color": Color(0.45, 0.36, 0.2)},
			"bottom": {"kind": "trousers", "color": Color(0.25, 0.25, 0.27)}, "shoes": {"kind": "boots", "color": Color(0.1, 0.09, 0.08)}}}
	var teen := {"skin": Color(0.4, 0.27, 0.19), "hair": Color(0.1, 0.08, 0.07), "height": 1.62, "build": 0.9, "hair_style": 0, "mohawk": true,
		"outfit": {"hat": {"kind": "none"}, "top": {"kind": "tshirt", "color": Color.html("#f2efe6"), "print": "island_time"},
			"bottom": {"kind": "shorts", "color": Color(0.2, 0.22, 0.26)}, "shoes": {"kind": "sneakers", "color": Color.html("#b5482e")}}}
	rng.seed = hash("fip")
	var fip := Officer.uniform("fip", rng)
	var tenner := {
		"skin": Color(0.87, 0.69, 0.57), "hair": Color(0.2, 0.13, 0.08), "hair_style": 0,
		"height": 1.8, "build": 1.06, "sideburns": true, "shades": Color(0.1, 0.07, 0.04), "moustache": true,
		"outfit": {"hat": {"kind": "none", "color": Color(0.1, 0.1, 0.1)}, "top": {"kind": "jacket", "color": Color(0.29, 0.16, 0.07)},
			"bottom": {"kind": "trousers", "color": Color(0.24, 0.19, 0.14)}, "shoes": {"kind": "boots", "color": Color(0.16, 0.1, 0.06)}}}
	var cop: Dictionary = c[4]
	cop["figure"] = "f"
	cop["hair_style"] = 1
	return {"civ": [civ[0], w1, civ[1], w2, old, w3, civ[2], teen, civ[3]], "uni": [tenner, cop, fip, c[5], c[6]]}


func _facet(out: String) -> void:
	_studio()
	var sets := _facet_cast()
	for which: String in ["now", "facet"]:
		for row: String in ["civ", "uni"]:
			var looks: Array = sets[row]
			var people := []
			var w := (looks.size() - 1) * 0.82
			for i in looks.size():
				var m: HumanoidModel = FacetPerson.new() if which == "facet" else HumanoidModel.new()
				m.set_appearance(looks[i])
				_stage.add_child(m)
				m.position = Vector3(-w * 0.5 + i * 0.82, 0.0, 0.0)
				m.rotation.y = PI - 0.3
				people.append(m)
			await process_frame
			var tri := 0
			for m: HumanoidModel in people:
				tri = maxi(tri, _tris(m.mesh_instance.mesh))
			print("LAB facet %s %s: up to %d triangles a person" % [which, row, tri])
			_look_at(Vector3(0.0, 1.0, w * 0.62 + 2.6), Vector3(0.0, 0.9, 0.0), 34.0)
			await _shot("%s/facet_%s_%s.png" % [out, which, row], 4)
			# Faces, four of them up close.
			for i: int in ([0, 1, 4, 5] if row == "civ" else [0, 1, 3, 4]):
				var m: HumanoidModel = people[i]
				var h := float(looks[i].get("height", 1.75)) / 1.75
				var p := m.position
				var dir := Vector3(sin(PI - 0.3 + PI), 0.0, cos(PI - 0.3 + PI))
				dir = Vector3(-sin(m.rotation.y), 0.0, -cos(m.rotation.y))
				_look_at(p + dir * 0.75 + Vector3(0.12, 1.66 * h + 0.03, 0), p + Vector3(0, 1.64 * h, 0), 26.0)
				# Hide the neighbours behind.
				await _shot("%s/facet_%s_%s_face%d.png" % [out, which, row, i], 3)
			for m: HumanoidModel in people:
				m.free()


# --- what a lab car costs, measured as tools/model_budget.gd does ---------------------------

const ModelBudget := preload("res://tools/model_budget.gd")


func _budget(_out: String) -> void:
	for id: String in str(_args.get("cars", "hatchhand")).split(","):
		var car := Diecast.make(id, Color(0.8, 0.8, 0.8))
		_stage.add_child(car)
		await process_frame
		var near := 0
		var far := 0
		var low := 0
		var calls := 0
		var shadow := 0
		for mi: MeshInstance3D in car.find_children("*", "MeshInstance3D", true, false):
			var t := _tris(mi.mesh)
			var lt := ModelBudget._lowest_lod_tris(mi.mesh)
			var end := mi.visibility_range_end
			var begin := mi.visibility_range_begin
			print("LAB budget %s %-8s tris %6d  simplest LOD %6d  shown %s-%s m" % [id, mi.name, t, lt, begin, end if end > 0.0 else INF])
			if begin <= 0.0:
				near += t
				calls += mi.mesh.get_surface_count()
				if mi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
					shadow += t
			if end <= 0.0 or end > 200.0:
				far += t
				low += lt if lt >= 0 else t
		print("LAB budget %s: calls %d  tris %d  far %d (simplest LODs %d)  shadow %d   (car budget: 40 calls, 70000, far 20000, shadow 45000)" % [id, calls, near, far, low, shadow])
		car.free()
