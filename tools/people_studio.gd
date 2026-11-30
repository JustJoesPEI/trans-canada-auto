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
}

## The reference pair, and the old way in the same clothes to compare.
const PEOPLE := {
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
	if bodies:
		# Every body in the same T-shirt and jeans, to compare their shapes.
		n = PeopleKit.BODIES.size()
	var people := []
	for i in n:
		var m := HumanoidModel.new()
		var look := HumanoidModel.random_appearance(rng)
		if bodies:
			look.merge({"body": PeopleKit.BODIES[i], "height": 1.75, "facial_hair": "none", "glasses": false,
				"hair_style": 0 if i % 2 == 0 else 1, "skin": Color(0.87, 0.69, 0.57),
				"outfit": {"hat": {"kind": "none"}, "top": {"kind": "tshirt", "color": Color(0.85, 0.85, 0.83)},
					"bottom": {"kind": "jeans", "color": Color(0.21, 0.25, 0.34)}, "shoes": {"kind": "sneakers", "color": Color(0.2, 0.2, 0.22)}}}, true)
		m.set_appearance(look)
		m.position = Vector3((i - (n - 1) * 0.5) * 0.72, 0.0, 0.0)
		stage.add_child(m)
		m.set_expression("neutral" if bodies else HumanoidModel.EXPRESSIONS[rng.randi() % HumanoidModel.EXPRESSIONS.size()])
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
	cam.size = 2.1
	for view: String in ["front", "back", "side"]:
		for m: HumanoidModel in people:
			m.rotation.y = 0.0 if view == "front" else PI if view == "back" else -PI * 0.5
		cam.position = Vector3(0.0, 1.0, -8.0)
		cam.look_at(Vector3(0.0, 1.0, 0.0))
		for i in 4:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/lineup_%s.png" % [out, view])
	var tris := 0
	for m: HumanoidModel in people:
		tris += m.mesh_instance.mesh.surface_get_array_index_len(0) / 3
	print("STUDIO lineup: %d people, %d triangles on average" % [n, tris / n])
