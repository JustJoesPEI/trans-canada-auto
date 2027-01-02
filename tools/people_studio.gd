extends SceneTree
## A photo studio for people, like car_studio.gd for cars: the reference
## pair modelled in Blender (tools/blender/person_body.py, the man and the
## woman) beside a person built the old way in the same clothes, in the
## game's light, from the front three-quarter, the side, the back and close
## up on the face. Run it with a real renderer:
##
##   godot --path . --rendering-driver vulkan --resolution 1280x720 \
##       --script res://tools/people_studio.gd -- --out=/tmp/people [--who=man,woman,old_man]
##       [--walk=0.3] (posed mid-stride, seconds into the walk)
##       (who: man@smile wears that expression, HumanoidModel.EXPRESSIONS)
##       [--lod_bias=0.01] (a crowd at its farthest level of detail)
##
## Saves OUT/WHO_VIEW.png (views: front, side, back, face) and prints each
## person's triangle count.

const VIEWS := {
	# camera, look-at, in the person's space (facing -z)
	"front": [Vector3(-1.1, 1.3, -2.6), Vector3(0, 0.95, 0)],
	"side": [Vector3(2.9, 1.1, 0.0), Vector3(0, 0.92, 0)],
	"back": [Vector3(1.0, 1.35, 2.6), Vector3(0, 0.98, 0)],
	"face": [Vector3(-0.22, 1.7, -0.62), Vector3(0, 1.67, 0)],
	"arm": [Vector3(-0.9, 1.25, -0.9), Vector3(0.2, 1.15, 0)],
	"arm2": [Vector3(-0.75, 1.2, 0.1), Vector3(-0.2, 1.2, 0)],
	"hand": [Vector3(0.75, 1.2, -0.75), Vector3(0.22, 1.08, -0.35)],
	"hand2": [Vector3(-0.55, 0.95, -0.3), Vector3(-0.23, 0.85, 0)],
	# Close on the trousers: the stitching, pockets and hems.
	"legs": [Vector3(-0.55, 0.95, -1.5), Vector3(0, 0.7, 0)],
	"seat": [Vector3(0.55, 0.95, 1.5), Vector3(0, 0.7, 0)],
}

## The reference pair, and the old way in the same clothes to compare.
const PEOPLE := {
	"tee": {"body": "man", "carry": "coffee", "skin": Color(0.87, 0.69, 0.57), "hair": Color(0.3, 0.22, 0.15), "height": 1.78,
		"outfit": {"hat": {"kind": "none"}, "top": {"kind": "tshirt", "color": Color(0.85, 0.85, 0.83), "print": "doctor_list"},
			"bottom": {"kind": "jeans", "color": Color(0.21, 0.25, 0.34)}, "shoes": {"kind": "workboots", "color": Color(0.42, 0.29, 0.17)}}},
	"man": {"body": "man", "skin": Color(0.87, 0.69, 0.57), "hair": Color(0.3, 0.22, 0.15), "height": 1.78,
		"outfit": {"hat": {"kind": "cap", "color": Color(0.2, 0.3, 0.22), "print": "red_mud"},
			"top": {"kind": "flannel", "color": Color(0.6, 0.12, 0.12), "trim": Color(0.1, 0.1, 0.1)},
			"bottom": {"kind": "jeans", "color": Color(0.21, 0.25, 0.34)},
			"shoes": {"kind": "boots", "color": Color(0.42, 0.29, 0.17)}}},
	"woman": {"body": "woman", "hair_style": 1, "skin": Color(0.76, 0.57, 0.43), "hair": Color(0.12, 0.09, 0.07), "height": 1.65,
		"outfit": {"hat": {"kind": "none"},
			"top": {"kind": "puffer", "color": Color(0.2, 0.33, 0.36), "patch": "canada_gull"},
			"bottom": {"kind": "joggers", "color": Color(0.1, 0.1, 0.11)},
			"shoes": {"kind": "sneakers", "color": Color(0.86, 0.85, 0.82), "trim": Color(0.93, 0.92, 0.9)}}},
}

## --lineup=island: the Island's work and weekend clothes, prints, hair and
## what people carry, one of each.
const ISLAND := [
	{"body": "man", "hair_style": 7, "carry": "coffee", "outfit": {"hat": {"kind": "none"},
		"top": {"kind": "polo", "color": Color(0.12, 0.13, 0.16), "print": "spuddash"}, "bottom": {"kind": "trousers", "color": Color(0.33, 0.3, 0.25)},
		"shoes": {"kind": "sneakers", "color": Color(0.1, 0.1, 0.1)}}},
	{"body": "teen_boy", "hair_style": 0, "carry": "hockey", "outfit": {"hat": {"kind": "cap", "color": Color(0.12, 0.16, 0.32)},
		"top": {"kind": "jersey", "color": Color(0.12, 0.16, 0.32), "trim": Color(0.93, 0.91, 0.86), "print": "minor_hockey"},
		"bottom": {"kind": "joggers", "color": Color(0.12, 0.12, 0.13)}, "shoes": {"kind": "sneakers", "color": Color(0.86, 0.85, 0.82)}}},
	{"body": "big_man", "hair_style": 2, "facial_hair": "beard", "outfit": {"hat": {"kind": "toque", "color": Color(0.95, 0.45, 0.1)},
		"top": {"kind": "hivis", "color": Color(0.2, 0.22, 0.26), "trim": Color(0.82, 0.9, 0.12), "back": "public_works"},
		"bottom": {"kind": "jeans", "color": Color(0.17, 0.2, 0.3)}, "shoes": {"kind": "workboots", "color": Color(0.45, 0.3, 0.16)}}},
	{"body": "woman", "hair_style": 8, "carry": "phone", "outfit": {"hat": {"kind": "none"},
		"top": {"kind": "scrubs", "color": Color(0.2, 0.5, 0.55)}, "bottom": {"kind": "scrubs", "color": Color(0.2, 0.5, 0.55)},
		"shoes": {"kind": "sneakers", "color": Color(0.86, 0.85, 0.82)}}},
	{"body": "older_man", "hair_style": 6, "facial_hair": "both", "outfit": {"hat": {"kind": "cap", "color": Color(0.2, 0.3, 0.22)},
		"top": {"kind": "slicker", "color": Color(0.92, 0.72, 0.12), "back": "mussel_co"}, "bottom": {"kind": "trousers", "color": Color(0.2, 0.2, 0.22)},
		"shoes": {"kind": "rubber", "color": Color(0.1, 0.1, 0.11)}}},
	{"body": "older_woman", "hair_style": 1, "carry": "bag", "glasses": true, "outfit": {"hat": {"kind": "none"},
		"top": {"kind": "puffer", "color": Color(0.4, 0.28, 0.42)}, "bottom": {"kind": "trousers", "color": Color(0.15, 0.15, 0.17)},
		"shoes": {"kind": "boots", "color": Color(0.25, 0.2, 0.16)}}},
	{"body": "woman", "hair_style": 4, "carry": "stroller", "outfit": {"hat": {"kind": "none"},
		"top": {"kind": "tshirt", "color": Color(0.25, 0.38, 0.28), "print": "rent_once"}, "bottom": {"kind": "leggings", "color": Color(0.1, 0.1, 0.11)},
		"shoes": {"kind": "sneakers", "color": Color(0.86, 0.85, 0.82)}}},
	{"body": "girl", "hair_style": 4, "carry": "hockey", "outfit": {"hat": {"kind": "toque", "color": Color(0.5, 0.12, 0.12)},
		"top": {"kind": "puffer", "color": Color(0.2, 0.33, 0.45)}, "bottom": {"kind": "leggings", "color": Color(0.12, 0.12, 0.13)},
		"shoes": {"kind": "rubber", "color": Color(0.55, 0.12, 0.25)}}},
	{"body": "boy", "hair_style": 0, "outfit": {"hat": {"kind": "cap", "color": Color(0.6, 0.12, 0.12)},
		"top": {"kind": "tshirt", "color": Color(0.85, 0.85, 0.83), "print": "spud_kings"}, "bottom": {"kind": "shorts", "color": Color(0.21, 0.25, 0.34)},
		"shoes": {"kind": "sneakers", "color": Color(0.2, 0.2, 0.22)}}},
	{"body": "man", "hair_style": 0, "outfit": {"hat": {"kind": "none"},
		"top": {"kind": "tshirt", "color": Color(0.85, 0.85, 0.83), "print": "doctor_list"}, "bottom": {"kind": "jeans", "color": Color(0.21, 0.25, 0.34)},
		"shoes": {"kind": "workboots", "color": Color(0.45, 0.3, 0.16)}}},
]

var _args := {}


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		_args[kv[0]] = kv[1] if kv.size() == 2 else "1"
	_run.call_deferred()


func _look(who: String) -> Dictionary:
	# "old_man" is the man's look built the old way; "man@smile" wears that
	# expression (HumanoidModel.EXPRESSIONS).
	var parts := who.split("@")
	var base := parts[0].trim_prefix("old_")
	var look: Dictionary = (PEOPLE[base] as Dictionary).duplicate(true)
	if parts.size() > 1:
		look["expression"] = parts[1]
	if who.begins_with("old_"):
		look.erase("body")
	return look


func _run() -> void:
	var out: String = _args.get("out", "/tmp/people")
	DirAccess.make_dir_recursive_absolute(out)
	for n in ["TitleMenu", "FieldNotes"]:
		var node := root.get_node_or_null(n)
		if node != null:
			node.process_mode = Node.PROCESS_MODE_DISABLED
			for c in node.get_children():
				if c is CanvasLayer:
					(c as CanvasLayer).visible = false
	var stage := Node3D.new()
	root.add_child(stage)
	# The game's light (scenes/main.tscn): a warm afternoon sun, blue shade.
	var env := Environment.new()
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.38, 0.52, 0.72)
	sm.sky_horizon_color = Color(0.72, 0.76, 0.8)
	sky.sky_material = sm
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.12
	var we := WorldEnvironment.new()
	we.environment = env
	stage.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, -35, 0)
	sun.light_energy = 1.25
	sun.light_color = Color(1.0, 0.96, 0.9)
	sun.shadow_enabled = true
	stage.add_child(sun)
	var pad := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(20, 20)
	pad.mesh = pm
	var pmat := StandardMaterial3D.new()
	pmat.albedo_color = Color(0.42, 0.41, 0.39)
	pad.material_override = pmat
	stage.add_child(pad)
	var cam := Camera3D.new()
	cam.fov = 34.0
	cam.near = 0.03
	stage.add_child(cam)
	cam.current = true
	if _args.has("lineup"):
		await _lineup(stage, cam, out)
		quit()
		return
	var views: Array = (str(_args.get("views", "front,side,back,face"))).split(",")
	for w: String in (str(_args.get("who", "man,woman,old_man,old_woman"))).split(","):
		var m := HumanoidModel.new()
		var look := _look(w)
		m.set_appearance(look)
		m.set_expression(look.get("expression", "neutral"))
		stage.add_child(m)
		if _args.has("walk"):
			m.set_motion(1.4)
			for i in int(float(_args["walk"]) * 60.0):
				await process_frame
		var tris := 0
		for mi: MeshInstance3D in m.find_children("*", "MeshInstance3D", true, false):
			tris += mi.mesh.surface_get_array_index_len(0) / 3
		print("STUDIO %s: %d triangles" % [w, tris])
		var hk := m.height / 1.75
		for v: String in views:
			cam.position = (VIEWS[v][0] as Vector3) * Vector3(1, hk, 1)
			cam.look_at((VIEWS[v][1] as Vector3) * Vector3(1, hk, 1))
			for i in 3:
				await process_frame
			await RenderingServer.frame_post_draw
			var path := "%s/%s_%s.png" % [out, w, v]
			root.get_texture().get_image().save_png(path)
		m.free()
	quit()


## A crowd: random everyday people (HumanoidModel.random_appearance) in a
## row, from the front and behind, seeded by --lineup, --count of them.
## Saves OUT/lineup_front.png and lineup_back.png.
func _lineup(stage: Node3D, cam: Camera3D, out: String) -> void:
	var n := int(_args.get("count", "10"))
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(_args["lineup"]))
	var bodies := str(_args["lineup"]) == "bodies"
	var island := str(_args["lineup"]) == "island"
	# --lineup=hair: every hair style bare-headed, close on the heads.
	var hair := str(_args["lineup"]) == "hair"
	# --styles=1,3 only those (PeopleKit.HAIR's order), bigger.
	var styles: Array = []
	for st: String in str(_args.get("styles", "0,1,2,3,4,5,6,7,8")).split(","):
		styles.append(int(st))
	if hair:
		n = styles.size()
	# --lineup=tees: every saying on a T-shirt, in the crowd's colours;
	# --lineup=tops: every kind of top, as the crowd dresses it.
	var tees := str(_args["lineup"]) == "tees"
	var tops := str(_args["lineup"]) == "tops"
	var sayings := ["spud_co", "canada_gull", "gentle_island", "from_away", "whos_your_father", "pay_to_leave", "spud_kings",
		"mussel_beach", "potholes", "tim_hardlys", "lobster_supper", "island_time", "mainlanders", "red_mud", "tca",
		"doctor_list", "rent_once"]
	var top_kinds := ["jacket", "tshirt", "longsleeve", "hoodie", "flannel", "bomber", "denim", "varsity", "puffer", "polo",
		"jersey", "hivis", "scrubs", "slicker"]
	if _args.has("only"):
		var pick: Array = str(_args["only"]).split(",")
		sayings = sayings.filter(func(x: String) -> bool: return x in pick)
		top_kinds = top_kinds.filter(func(x: String) -> bool: return x in pick)
	if tees:
		n = sayings.size()
	if tops:
		n = top_kinds.size()
	var tee_colours := [Color(0.85, 0.85, 0.83), Color(0.12, 0.13, 0.15), Color(0.2, 0.33, 0.45), Color(0.55, 0.18, 0.16),
		Color(0.25, 0.38, 0.28), Color(0.78, 0.74, 0.66), Color(0.25, 0.25, 0.27), Color(0.4, 0.28, 0.42)]
	if island:
		n = ISLAND.size()
	if bodies:
		# Every body in the same T-shirt and jeans, to compare their shapes.
		n = PeopleKit.BODIES.size()
	var people := []
	for i in n:
		var m := HumanoidModel.new()
		var look := HumanoidModel.random_appearance(rng)
		if bodies:
			look.merge({"body": PeopleKit.BODIES[i], "height": 1.75 if i < 8 else 1.3, "facial_hair": "none", "glasses": false,
				"carry": ["", "coffee", "bag", "phone", "hockey", "", "stroller", "bag", "hockey", ""][i],
				"hair_style": 0 if i % 2 == 0 else 1, "skin": Color(0.87, 0.69, 0.57),
				"outfit": {"hat": {"kind": "none"}, "top": {"kind": "tshirt", "color": Color(0.85, 0.85, 0.83)},
					"bottom": {"kind": "jeans", "color": Color(0.21, 0.25, 0.34)}, "shoes": {"kind": "sneakers", "color": Color(0.2, 0.2, 0.22)}}}, true)
		if island:
			look.merge(ISLAND[i], true)
		if tees or tops:
			var o := Outfit.random(rng)
			if tees:
				o["top"] = {"kind": "tshirt", "color": Outfit.colour_for_print(sayings[i], tee_colours, i), "print": sayings[i]}
			else:
				# Dressed as the crowd would be: random until that kind comes up.
				for tries in 400:
					var r := Outfit.random(rng)
					if r["top"]["kind"] == top_kinds[i]:
						o = r
						break
				o["top"]["kind"] = top_kinds[i]
			o["hat"] = {"kind": "none"}
			look.merge({"body": "woman" if i % 2 else "man", "height": 1.72, "carry": "", "glasses": false, "facial_hair": "none",
				"outfit": o}, true)
		if hair:
			look.merge({"body": "woman" if styles[i] in [1, 3, 4, 8] else "man", "hair_style": styles[i], "height": 1.72, "facial_hair": "none", "glasses": false,
				"carry": "", "skin": Color(0.87, 0.69, 0.57), "hair": Color(0.3, 0.2, 0.12),
				"outfit": {"hat": {"kind": "none"}, "top": {"kind": "tshirt", "color": Color(0.85, 0.85, 0.83)},
					"bottom": {"kind": "jeans", "color": Color(0.21, 0.25, 0.34)}, "shoes": {"kind": "sneakers", "color": Color(0.2, 0.2, 0.22)}}}, true)
		m.set_appearance(look)
		m.position = Vector3((i - (n - 1) * 0.5) * 0.72, 0.0, 0.0)
		stage.add_child(m)
		m.set_expression("neutral" if bodies or hair or tees or tops else HumanoidModel.EXPRESSIONS[rng.randi() % HumanoidModel.EXPRESSIONS.size()])
		if _args.has("paint"):
			# Splattered: the paint overlay, kept on the clothes in rest space.
			var bp := BodyPaint.new()
			bp.model = m
			m.add_child(bp)
			for k in 10:
				bp.add_splat(m.global_transform * Vector3(sin(k * 1.7) * 0.18, 0.5 + k * 0.1, -0.25), PaintWeapons.COLOURS[(i + k) % 12])
		if _args.has("lod_bias"):
			# Below 1 draws the levels of detail closer: 0.01 shows the farthest.
			m.mesh_instance.lod_bias = float(_args["lod_bias"])
		people.append(m)
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 2.4 if island else (0.3 + 0.24 * n) if hair else (0.35 + 0.27 * n) if tees or tops else 2.1
	var eye_h := 1.45 if hair else 1.2 if tees or tops else 1.0
	for view: String in ["front", "back", "side"] + (["three"] if hair else []):
		for m: HumanoidModel in people:
			m.rotation.y = 0.0 if view == "front" else PI if view == "back" else -PI * 0.5 if view == "side" else -PI * 0.25
		cam.position = Vector3(0.0, eye_h + (1.2 if hair else 0.0), -8.0)
		cam.look_at(Vector3(0.0, eye_h, 0.0))
		for i in 4:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/lineup_%s.png" % [out, view])
	var tris := 0
	for m: HumanoidModel in people:
		tris += m.mesh_instance.mesh.surface_get_array_index_len(0) / 3
	print("STUDIO lineup: %d people, %d triangles on average" % [n, tris / n])
