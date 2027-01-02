extends SceneTree
## Measures every vehicle and load model for drawing cost and checks it
## against the budgets (docs/models.md has the rules behind them):
##
##   godot --headless --path . --script res://tools/model_budget.gd [-- --verbose]
##
## For each model: draw calls (one per mesh surface on each visible mesh
## instance), triangles drawn up close and far away (past every
## visibility range), triangles drawn into the shadow map, and how long it
## takes to build (first time, and again once its meshes are cached).
## One "BUDGET" line per model; "BUDGET FAIL" lines and a non-zero exit code
## for anything over budget.
##
## Painted: paint on a car or a person is a material overlay on its body
## (PaintCoverage, BodyPaint), which draws every surface of the body mesh
## once more. Each vehicle is measured again painted ("ID (painted)"), and
## a person clean and painted, with those extra passes counted in the
## totals and on their own ("paint calls" and "paint tris"), against the
## same budgets and a cap on the extra pass itself. Far away it isn't
## counted: the overlay is only drawn within PaintCoverage.OVERLAY_RANGE
## (150 m) or BodyPaint.OVERLAY_RANGE (60 m) of the camera.

const NEAR := 5.0 ## m: "up close"
const LOD_MIN := 1000 ## a mesh with more triangles than this must have automatic LODs
const FAR := 200.0 ## m: "far away" for the far triangle count

## Budgets: draw calls up close, triangles up close, triangles far away,
## shadow-casting triangles up close, milliseconds to build again (cached).
const BUDGETS := {
	"car": {"no_lods": 0, "calls": 40, "tris": 70000, "far_tris": 20000, "shadow_tris": 45000, "rebuild_ms": 15.0},
	"truck": {"no_lods": 0, "calls": 60, "tris": 110000, "far_tris": 30000, "shadow_tris": 60000, "rebuild_ms": 15.0},
	# Parked cars are drawn by the dozen through MultiMeshes, so their
	# simplest LOD matters most.
	"parked": {"no_lods": 0, "calls": 2, "tris": 10000, "low_tris": 2500},
	"cargo": {"no_lods": 0, "calls": 4, "tris": 6000, "rebuild_ms": 3.0},
	# A truck's stand-in past Car.DISTANT_FROM (TruckBuilder._distant): one
	# surface, seen from 100 m on, so its simplest LOD is what's drawn.
	"distant": {"no_lods": 0, "calls": 1, "low_tris": 5000},
	# Held in the hands (the paintball marker): small, one surface.
	"held": {"calls": 1, "tris": 1000, "rebuild_ms": 0.5},
	# Police props (scripts/police/PoliceProps): the OUT vest, paint strips,
	# the harvester roadblock, the Paint Tank's cannon, the impound machine.
	"prop": {"no_lods": 0, "calls": 3, "tris": 12000, "rebuild_ms": 0.5},
	# A person (the player, an officer): one skinned mesh (PeopleKit),
	# its draw calls and triangles; painted, one more pass over the body.
	# Measured when it came in: 1 call, 4,746 triangles; painted, 2 and 9,492.
	"person": {"calls": 2, "tris": 10000, "paint_calls": 1, "paint_tris": 5000},
}
## The extra pass painting adds to a vehicle (on top of its own budget,
## which the painted totals must still fit): every surface of the body
## mesh drawn again by the paint overlay, all of it discarded outside the
## splats. Measured when this came in: 5 calls and 5,300 to 12,900
## triangles on the cars (the Roadmeister the most), 5 or 6 calls and up to
## 10,100 on the trucks.
const PAINT_PASS := {"car": {"paint_calls": 6, "paint_tris": 15000}, "truck": {"paint_calls": 7, "paint_tris": 14000}}

## Fleet vehicles measured in their livery too (the light bar, the band,
## the crest and the words are extra geometry and draw calls): [model,
## livery, budget]. The Paint Tank is a seven-tonne armoured truck, measured
## with its roof cannon on, against the truck budget.
const FLEETS := [["jaunt", "cps", "car"], ["tahoma", "fip", "car"], ["paint_tank", "fip_tactical", "truck"]]

var _fails := 0
var _verbose := false


func _initialize() -> void:
	_verbose = "--verbose" in OS.get_cmdline_user_args()
	_run.call_deferred()


func _run() -> void:
	for n in ["TitleMenu", "FieldNotes"]:
		var node := root.get_node_or_null(n)
		if node != null:
			node.process_mode = Node.PROCESS_MODE_DISABLED
	var ids: Array = CarModels.MODELS.keys() + TruckModels.MODELS.keys()
	for id: String in ids:
		var m := CarModels.get_model(id)
		var truck := str(m["shape"].get("builder", "car")) == "truck"
		var times: Array[float] = []
		var car: Car
		for i in 2:
			var t0 := Time.get_ticks_usec()
			car = Car.new()
			car.model_id = id
			car.paint = Color.html(m["colours"][0])
			root.add_child(car)
			times.append((Time.get_ticks_usec() - t0) / 1000.0)
			if i == 0:
				car.free()
		car.freeze = true
		var r := _measure(car)
		r["ms"] = times[0]
		r["rebuild_ms"] = times[1]
		_report(id, "truck" if truck else "car", r)
		var dm := car.get_node_or_null("Distant") as MeshInstance3D
		if dm != null and dm.mesh != null:
			var dlt := _lowest_lod_tris(dm.mesh)
			_report(id + " (distant)", "distant", {"calls": dm.mesh.get_surface_count(), "tris": _tris(dm.mesh), "low_tris": dlt, "no_lods": 1 if dlt < 0 else 0})
		_paint_car(car)
		_report(id + " (painted)", "truck" if truck else "car", _measure(car), PAINT_PASS["truck" if truck else "car"])
		car.free()
		if not truck:
			var t1 := Time.get_ticks_usec()
			var pk := CarBuilder.new(m["shape"], Color.WHITE).make_parked()
			var lt := _lowest_lod_tris(pk)
			var pr := {"calls": pk.get_surface_count(), "tris": _tris(pk), "low_tris": lt, "no_lods": 1 if lt < 0 else 0, "ms": (Time.get_ticks_usec() - t1) / 1000.0}
			_report(id + " (parked)", "parked", pr)
	for fl: Array in FLEETS:
		var times3: Array[float] = []
		var pc: Car
		for i in 2:
			var t0 := Time.get_ticks_usec()
			pc = Car.new()
			pc.model_id = fl[0]
			pc.livery = fl[1]
			pc.unit = 12
			pc.paint = Color.html(str(CarModels.LIVERIES[fl[1]]["colour"]))
			root.add_child(pc)
			if fl[0] == "paint_tank":
				pc.add_child(PaintTank.new())
			times3.append((Time.get_ticks_usec() - t0) / 1000.0)
			if i == 0:
				pc.free()
		pc.freeze = true
		var fr := _measure(pc)
		fr["ms"] = times3[0]
		fr["rebuild_ms"] = times3[1]
		_report("%s (%s)" % [fl[0], fl[1]], fl[2], fr)
		pc.free()
	for pname: String in PoliceProps.budget_meshes():
		var t4 := Time.get_ticks_usec()
		var pm: ArrayMesh = PoliceProps.budget_meshes()[pname]
		var again := (Time.get_ticks_usec() - t4) / 1000.0
		var lt := _lowest_lod_tris(pm)
		_report(pname, "prop", {"calls": pm.get_surface_count(), "tris": _tris(pm), "no_lods": 1 if lt < 0 and _tris(pm) > LOD_MIN else 0, "rebuild_ms": again})
	for kind: String in Cargo.KINDS:
		var times2: Array[float] = []
		var c: Cargo
		for i in 2:
			var t0 := Time.get_ticks_usec()
			c = Cargo.new()
			c.kind = kind
			root.add_child(c)
			times2.append((Time.get_ticks_usec() - t0) / 1000.0)
			if i == 0:
				c.free()
		c.freeze = true
		var cr := _measure(c)
		cr["ms"] = times2[0]
		cr["rebuild_ms"] = times2[1]
		_report(kind, "cargo", cr)
		c.free()
	# Every weapon held up, and what a reload puts in one (MarkerModel).
	var t2 := Time.get_ticks_usec()
	var marker := MarkerModel.mesh_for("islander")
	var ms := (Time.get_ticks_usec() - t2) / 1000.0
	var t3 := Time.get_ticks_usec()
	MarkerModel.mesh_for("islander")
	_report("paintball marker", "held", {"calls": marker.get_surface_count(), "tris": _tris(marker), "ms": ms, "rebuild_ms": (Time.get_ticks_usec() - t3) / 1000.0})
	var held: Dictionary = MarkerModel.budget_meshes()
	for hname: String in held:
		if hname == "islander":
			continue
		var hm: ArrayMesh = held[hname]
		_report("held: %s" % hname, "held", {"calls": hm.get_surface_count(), "tris": _tris(hm), "ms": 0.0, "rebuild_ms": 0.0})
	# What people hold while they work (HumanoidModel.task).
	for pname: String in HandProps.budget_meshes():
		var t5 := Time.get_ticks_usec()
		var pm: ArrayMesh = HandProps.budget_meshes()[pname]
		_report("hand prop: %s" % pname, "held", {"calls": pm.get_surface_count(), "tris": _tris(pm), "ms": (Time.get_ticks_usec() - t5) / 1000.0, "rebuild_ms": 0.0})
	# A person from the kit (PeopleKit) wearing the most: the biggest body,
	# a puffer and a toque over long hair, a beard, a moustache and glasses.
	var person := HumanoidModel.new()
	person.set_appearance({"body": "big_man", "hair_style": PeopleKit.HAIR.find("long"), "facial_hair": "both", "glasses": true,
		"outfit": {"hat": {"kind": "toque", "color": Color(0.5, 0.12, 0.12)}, "top": {"kind": "puffer", "color": Color(0.1, 0.1, 0.12)},
			"bottom": {"kind": "jeans", "color": Color(0.21, 0.25, 0.34)}, "shoes": {"kind": "boots", "color": Color(0.42, 0.29, 0.17)}}})
	root.add_child(person)
	_report("person", "person", _measure(person))
	var bp := BodyPaint.new()
	bp.model = person
	person.add_child(bp)
	for i in BodyPaint.MAX_SPLATS:
		bp.add_splat(person.global_transform * Vector3(sin(i) * 0.2, 0.4 + i * 0.07, -0.2), PaintWeapons.COLOURS[i % 12])
	_report("person (painted)", "person", _measure(person))
	person.free()
	# The same pushing a stroller, the biggest thing anyone carries.
	var pushing := HumanoidModel.new()
	pushing.set_appearance({"body": "big_man", "hair_style": PeopleKit.HAIR.find("long"), "facial_hair": "both", "glasses": true,
		"carry": "stroller", "outfit": {"hat": {"kind": "toque", "color": Color(0.5, 0.12, 0.12)}, "top": {"kind": "puffer", "color": Color(0.1, 0.1, 0.12)},
			"bottom": {"kind": "jeans", "color": Color(0.21, 0.25, 0.34)}, "shoes": {"kind": "boots", "color": Color(0.42, 0.29, 0.17)}}})
	root.add_child(pushing)
	_report("person (with a stroller)", "person", _measure(pushing))
	pushing.free()
	# The officers in uniform (vest, duty belt, forage cap: the most a person wears).
	for which: String in ["city", "fip"]:
		var officer := Officer.make_model(which, 0)
		root.add_child(officer)
		_report("officer (%s)" % which, "person", _measure(officer))
		officer.free()
	# The emergency crews: a paramedic, a firefighter in turnout gear.
	for role: String in ["medic", "firefighter"]:
		var crew := Responder.make_model(role, 0)
		root.add_child(crew)
		_report("responder (%s)" % role, "person", _measure(crew))
		crew.free()
	print("BUDGET %s" % ("all within budget" if _fails == 0 else "%d over budget" % _fails))
	quit(1 if _fails > 0 else 0)


## Draw calls and triangles of everything visible under a node.
func _measure(n: Node) -> Dictionary:
	var calls := 0
	var tris := 0
	var far_tris := 0
	var far_calls := 0
	var shadow_tris := 0
	var meshes := {}
	var no_lods := 0
	var low_tris := 0
	var paint_calls := 0
	var paint_tris := 0
	for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null or not _visible(mi):
			continue
		if str(mi.name) == "Distant":
			continue # a truck's stand-in: drawn instead of the rest, past 100 m (reported on its own)
		var t := _tris(mi.mesh)
		var sc := mi.mesh.get_surface_count()
		if mi.material_overlay != null and mi.visibility_range_begin <= NEAR:
			# Paint: every surface drawn once more with the overlay.
			paint_calls += sc
			paint_tris += t
		meshes[mi.mesh.get_rid()] = true
		var lt := _lowest_lod_tris(mi.mesh)
		if lt < 0 and t > LOD_MIN:
			no_lods += 1
		var begin := mi.visibility_range_begin
		var end := mi.visibility_range_end
		if begin <= NEAR and (end <= 0.0 or end > NEAR):
			calls += sc
			tris += t
			if mi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
				for si in sc:
					var mat := mi.get_active_material(si)
					var see_through := mat is BaseMaterial3D and (mat as BaseMaterial3D).transparency != BaseMaterial3D.TRANSPARENCY_DISABLED
					if not see_through:
						shadow_tris += _surface_tris(mi.mesh, si)
		if begin <= FAR and (end <= 0.0 or end > FAR):
			far_tris += t
			far_calls += sc
			low_tris += lt if lt >= 0 else t
			if mi.material_overlay != null and float(mi.get_meta("paint_range", INF)) > FAR:
				far_tris += t
				far_calls += sc
				low_tris += lt if lt >= 0 else t
	return {"calls": calls + paint_calls, "tris": tris + paint_tris, "far_tris": far_tris, "far_calls": far_calls, "shadow_tris": shadow_tris,
		"meshes": meshes.size(), "no_lods": no_lods, "low_tris": low_tris, "paint_calls": paint_calls, "paint_tris": paint_tris}


## Paint a car the way a chase does: the full 32 hits round its body.
static func _paint_car(car: Car) -> void:
	var pc := PaintCoverage.of(car)
	var box := car.body_mesh.get_aabb() if car.body_mesh != null and car.body_mesh.mesh != null else AABB(Vector3(-1, 0, -2), Vector3(2, 1.5, 4))
	for i in PaintCoverage.MAX_HITS:
		var a := TAU * float(i) / float(PaintCoverage.MAX_HITS)
		var c := box.get_center()
		var p := Vector3(c.x + cos(a) * box.size.x * 0.5, c.y + box.size.y * 0.2, c.z + sin(a) * box.size.z * 0.5)
		pc.add_hit(p, PaintWeapons.COLOURS[i % 12], PaintCoverage.BALL_SIZE, false)


func _visible(n: Node3D) -> bool:
	while n != null:
		if not n.visible:
			return false
		n = n.get_parent() as Node3D
	return true


## Triangles in the simplest automatic LOD of every surface, or -1 if the
## mesh has none.
static func _lowest_lod_tris(mesh: Mesh) -> int:
	var t := 0
	var any := false
	for si in mesh.get_surface_count():
		var surf := RenderingServer.mesh_get_surface(mesh.get_rid(), si)
		var lods: Array = surf.get("lods", [])
		if lods.is_empty():
			t += _surface_tris(mesh, si)
			continue
		any = true
		var last: Dictionary = lods[lods.size() - 1]
		var bytes: PackedByteArray = last["index_data"]
		var wide := int(surf.get("vertex_count", 0)) > 65535 # 32-bit indices past that
		t += bytes.size() / (4 if wide else 2) / 3
	return t if any else -1


static func _tris(mesh: Mesh) -> int:
	var t := 0
	for si in mesh.get_surface_count():
		t += _surface_tris(mesh, si)
	return t


static func _surface_tris(mesh: Mesh, si: int) -> int:
	var a := mesh.surface_get_arrays(si)
	var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
	if idx.size() > 0:
		return idx.size() / 3
	return (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3


func _report(id: String, kind: String, r: Dictionary, extra := {}) -> void:
	var b: Dictionary = (BUDGETS[kind] as Dictionary).merged(extra)
	var over: Array[String] = []
	for key: String in b:
		if r.has(key) and float(r[key]) > float(b[key]):
			over.append("%s %s > %s" % [key, str(r[key]), str(b[key])])
	var line := "%-26s calls %3d  tris %6d" % [id, r["calls"], r["tris"]]
	if r.has("far_tris"):
		line += "  far %6d (%d calls, simplest LODs %d)  shadow %6d  meshes %d" % [r["far_tris"], r["far_calls"], r["low_tris"], r["shadow_tris"], r["meshes"]]
	if not r.has("far_tris") and r.has("low_tris"):
		line += "  simplest LOD %d" % r["low_tris"]
	if int(r.get("paint_calls", 0)) > 0:
		line += "  paint calls %d tris %d" % [r["paint_calls"], r["paint_tris"]]
	if r.has("ms"):
		line += "  build %.1f ms" % r["ms"]
	if r.has("rebuild_ms"):
		line += ", again %.1f ms" % r["rebuild_ms"]
	if over.is_empty():
		print("BUDGET " + line)
	else:
		_fails += 1
		print("BUDGET FAIL " + line + "  [" + ", ".join(over) + "]")
