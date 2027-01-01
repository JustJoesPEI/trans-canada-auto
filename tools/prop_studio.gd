extends SceneTree
## Photographs the town's props (PlacedProps.KINDS and the street props
## StreetProps builds: lamps, poles, hydrants, the bus stop sign) in rows
## on a plain pad, under the game's own light and grade (the sun and
## environment of scenes/main.tscn, the sun turned to light their fronts),
## for checking how they look:
##
##   VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a -s "-screen 0 1600x900x24" \
##       godot --rendering-driver vulkan --resolution 1600x900 --path . \
##       --script res://tools/prop_studio.gd -- --out=/tmp/props [--only=street,yard]
##
## Saves OUT/props_<page>.png, one per page below, each prop named under it.

const PAGES := {
	"lights": ["heritage_lamp", "swan_lamp", "street_light", "twin_light", "utility_pole", "lot_light", "flagpole"],
	"lamps": ["heritage_lamp", "swan_lamp", "street_light"],
	"flag": ["flagpole", "lot_light"],
	"street": ["fire_hydrant", "bench", "waste_basket", "post_box", "newspaper_box", "bollard"],
	"street1": ["planter", "bus_stop_sign", "traffic_cone", "sandwich_board", "flowers", "boulder"],
	"street2": ["bus_shelter", "bike_rack", "community_mailbox", "mailbox", "jersey_barrier"],
	"lots": ["dumpster", "propane_cage", "ice_machine", "transformer", "gas_pump", "ev_charger", "atm"],
	"lots1": ["cart_corral", "loading_bumper", "drive_thru_menu", "drive_thru_speaker", "height_bar"],
	"lots2": ["oil_drums", "tyre_stack", "pallet_stack", "lobster_traps", "waste_carts", "compost_cart"],
	"yard": ["shed", "trampoline", "lawn_chair", "fire_pit", "picnic_table"],
	"yard1": ["swing_set", "playground", "patio_set", "patio_table", "plaza_table"],
	"park": ["cannon", "cow_statue", "bronze_statue", "headstone", "headstone_dark", "marble_tablet"],
	"park1": ["soccer_goal", "basketball_hoop", "swan_lamp"],
	"big": ["iron_arch", "car_wash", "judges_stand", "red_portal", "stratford_sign"],
	"water": ["sailboat", "motorboat", "lobster_boat", "gangway_tower", "tennis_net"],
	"woods": ["shrub", "fern", "sapling", "fallen_tree"],
	"course": ["log_crossing", "log_pile", "trail_stake"],
}
## Pages framed on their tops (lamp heads, the flag) rather than whole.
const TOPS := {"lamps": 0.5, "flag": 0.85}
const GAP := 0.9


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var out := "/tmp/props"
	var only: PackedStringArray = []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.trim_prefix("--out=")
		elif a.begins_with("--only="):
			only = a.trim_prefix("--only=").split(",")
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
	_light(stage)
	var pad := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(1200, 1200)
	pad.mesh = pm
	pad.position.z = 400.0
	pad.material_override = Materials.get_shared().plain(Color(0.46, 0.46, 0.45), 0.95)
	stage.add_child(pad)
	var cam := Camera3D.new()
	cam.fov = 34.0
	cam.far = 800.0
	stage.add_child(cam)
	cam.current = true
	StreetProps.prepare()
	var meshes := PlacedProps._meshes.duplicate()
	meshes["twin_light"] = StreetProps._twin_light
	meshes["bus_stop_sign"] = BusStopSigns._mesh
	meshes["utility_pole"] = StreetProps._utility_pole
	var z := 0.0
	for page: String in PAGES:
		var kinds: Array = PAGES[page]
		var row := Node3D.new()
		row.position.z = z
		stage.add_child(row)
		var x := 0.0
		var tall := 1.0
		var labels: Array[Label3D] = []
		for kind: String in kinds:
			var m: Mesh = meshes.get(kind)
			if m == null:
				push_warning("prop_studio: no mesh for " + kind)
				continue
			var box := m.get_aabb()
			var mi := MeshInstance3D.new()
			mi.mesh = m
			mi.position = Vector3(x - box.position.x, 0, 0)
			row.add_child(mi)
			var label := Label3D.new()
			label.text = kind
			label.font_size = 48
			label.outline_size = 10
			label.position = Vector3(x + box.size.x * 0.5, 0.05, box.position.z - 0.3)
			label.rotation_degrees = Vector3(-70, 180, 0)
			row.add_child(label)
			labels.append(label)
			x += box.size.x + GAP
			tall = maxf(tall, box.size.y)
		var width := x - GAP
		for l in labels:
			l.pixel_size = width / (48.0 * 70.0)
		z += 60.0
		if not only.is_empty() and not page in only:
			continue
		# Frame the row: fronts face -Z, so look from -Z (the label side), a
		# little above, far enough back for the row's width.
		var reach := maxf(width * 0.62 / tan(deg_to_rad(cam.fov * 0.5)) * 0.5, tall * 2.2)
		var mid := row.global_position + Vector3(width * 0.5, tall * 0.4, 0)
		var lift := reach * 0.2 + 0.5
		if TOPS.has(page):
			mid.y = tall * float(TOPS[page])
			reach *= 0.45
			lift = 0.0
		cam.global_position = mid + Vector3(0, lift, -reach)
		cam.look_at(mid, Vector3.UP)
		for i in 6:
			await process_frame
		await RenderingServer.frame_post_draw
		var path := "%s/props_%s.png" % [out, page]
		root.get_texture().get_image().save_png(path)
		print("STUDIO saved ", path)
	quit()


## The game's sun and environment from scenes/main.tscn, the sun turned
## round to light the props' fronts (they face -Z, toward the camera).
func _light(stage: Node3D) -> void:
	var state := (load("res://scenes/main.tscn") as PackedScene).get_state()
	for i in state.get_node_count():
		var nm := str(state.get_node_name(i))
		if nm != "WorldEnvironment" and nm != "Sun":
			continue
		var node: Node = WorldEnvironment.new() if nm == "WorldEnvironment" else DirectionalLight3D.new()
		for p in state.get_node_property_count(i):
			node.set(state.get_node_property_name(i, p), state.get_node_property_value(i, p))
		if node is DirectionalLight3D:
			(node as DirectionalLight3D).rotation.y = -2.75
		stage.add_child(node)
