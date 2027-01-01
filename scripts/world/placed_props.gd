class_name PlacedProps
extends RefCounted
## Street furniture placed by hand with the map editor (tools/map_editor.html):
## points of type "prop=<name>" in a chunk, each at its spot and turned to
## its "direction" tag (compass degrees, clockwise from north: the way the
## front of a bench faces, the way a street light's arm reaches). Built by
## StreetProps in full-detail chunks; one MultiMesh per kind, all solid.
##
## Trees, stop signs and traffic signals placed in the editor aren't props:
## they're ordinary natural=tree, highway=stop and highway=traffic_signals
## points and are built with the mapped ones.

## Every kind the editor offers: mesh, collision box half-size and centre
## height, and a turn (degrees) to add so the mesh's front lines up with
## "direction".
const KINDS := ["bench", "picnic_table", "waste_basket", "post_box", "fire_hydrant",
	"heritage_lamp", "street_light", "bollard", "planter", "boulder", "jersey_barrier", "traffic_cone",
	"drive_thru_menu", "drive_thru_speaker", "height_bar",
	"dumpster", "propane_cage", "ice_machine", "transformer", "loading_bumper", "loading_dock",
	"bus_shelter", "bike_rack", "newspaper_box", "community_mailbox", "mailbox", "utility_pole",
	"gas_pump", "ev_charger", "atm", "cart_corral", "lot_light",
	"playground", "swing_set", "flagpole", "fire_pit", "shed", "trampoline", "lawn_chair",
	"car_wash", "tyre_stack", "oil_drums",
	"cannon", "cow_statue", "bronze_statue", "judges_stand", "gangway_tower",
	"waste_carts", "compost_cart", "patio_set", "patio_table", "plaza_table", "soccer_goal", "basketball_hoop", "tennis_net",
	"headstone", "headstone_dark", "marble_tablet", "iron_arch", "swan_lamp", "sandwich_board", "flowers", "pallet_stack", "sailboat", "motorboat", "lobster_boat", "lobster_traps", "stratford_sign", "red_portal",
	"shrub", "fern", "fallen_tree", "sapling", "log_crossing", "log_pile", "trail_stake"]
## Kinds a car drives over rather than into (a mud run's log crossing):
## their shapes are ground, which the wheels ride up on, as a jump's ramp
## is, and rough to the tyres (a wet log isn't pavement).
const DRIVE_OVER := ["log_crossing"]
## Kinds a car knocks over (Breakaway's kind for each): their shapes go in
## a body of their own per kind.
const BREAKAWAY := {"waste_carts": "black_cart", "compost_cart": "green_cart"}
## Props are drawn this close (metres); further off they're specks.
const DRAW_DISTANCE := 220.0
## A car wash is building-sized: drawn as far as the full-detail chunks it's
## built in reach (Graphics' detail radius on High).
const BUILDING_DISTANCE := 330.0

static var _ready_shared := false
static var _meshes: Dictionary = {} ## kind -> Mesh
static var _shapes: Dictionary = {} ## kind -> Array of [BoxShape3D, local centre]
static var _turn: Dictionary = {} ## kind -> extra yaw in degrees
static var _reach: Dictionary = {} ## kind -> draw distance (m), by its size
static var _shadows: Dictionary = {} ## kind -> shadows-only stand-in (ShadowProxy)

## The stand-in each kind casts its shadow with (docs/world_art.md, W6):
## solid things a box or a prism, posts and lamps a post with a head, open
## frames (benches, swings, racks) their own shape in one plain surface. A
## kind not listed gets a BOX.
const SHADOW_SHAPES := {
	"bench": ShadowProxy.Shape.SELF, "picnic_table": ShadowProxy.Shape.SELF,
	"waste_basket": ShadowProxy.Shape.ROUND, "fire_hydrant": ShadowProxy.Shape.ROUND,
	"bollard": ShadowProxy.Shape.ROUND, "traffic_cone": ShadowProxy.Shape.ROUND,
	"oil_drums": ShadowProxy.Shape.SELF, "tyre_stack": ShadowProxy.Shape.ROUND,
	"heritage_lamp": ShadowProxy.Shape.POST, "street_light": ShadowProxy.Shape.POST,
	"lot_light": ShadowProxy.Shape.POST, "flagpole": ShadowProxy.Shape.POST,
	"utility_pole": ShadowProxy.Shape.SELF, "drive_thru_speaker": ShadowProxy.Shape.POST,
	"height_bar": ShadowProxy.Shape.SELF, "bus_shelter": ShadowProxy.Shape.SELF,
	"bike_rack": ShadowProxy.Shape.SELF, "propane_cage": ShadowProxy.Shape.SELF,
	"cart_corral": ShadowProxy.Shape.SELF, "playground": ShadowProxy.Shape.SELF,
	"swing_set": ShadowProxy.Shape.SELF, "trampoline": ShadowProxy.Shape.SELF,
	"lawn_chair": ShadowProxy.Shape.SELF, "fire_pit": ShadowProxy.Shape.ROUND,
	"ev_charger": ShadowProxy.Shape.SELF, "gas_pump": ShadowProxy.Shape.SELF,
	"car_wash": ShadowProxy.Shape.SELF, "boulder": ShadowProxy.Shape.SELF,
	"jersey_barrier": ShadowProxy.Shape.SELF, "planter": ShadowProxy.Shape.SELF,
	"mailbox": ShadowProxy.Shape.SELF, "drive_thru_menu": ShadowProxy.Shape.SELF,
	"cannon": ShadowProxy.Shape.SELF, "cow_statue": ShadowProxy.Shape.SELF, "bronze_statue": ShadowProxy.Shape.SELF,
	"judges_stand": ShadowProxy.Shape.BOX, "gangway_tower": ShadowProxy.Shape.SELF,
	"waste_carts": ShadowProxy.Shape.BOX, "compost_cart": ShadowProxy.Shape.BOX, "patio_set": ShadowProxy.Shape.SELF, "patio_table": ShadowProxy.Shape.SELF, "plaza_table": ShadowProxy.Shape.SELF,
	"soccer_goal": ShadowProxy.Shape.SELF, "basketball_hoop": ShadowProxy.Shape.SELF, "tennis_net": ShadowProxy.Shape.SELF,
	"headstone": ShadowProxy.Shape.BOX, "headstone_dark": ShadowProxy.Shape.BOX, "marble_tablet": ShadowProxy.Shape.BOX,
	"iron_arch": ShadowProxy.Shape.SELF, "swan_lamp": ShadowProxy.Shape.POST,
	"sandwich_board": ShadowProxy.Shape.BOX, "flowers": ShadowProxy.Shape.BOX, "pallet_stack": ShadowProxy.Shape.BOX,
	"sailboat": ShadowProxy.Shape.BOX, "motorboat": ShadowProxy.Shape.BOX, "lobster_boat": ShadowProxy.Shape.BOX, "lobster_traps": ShadowProxy.Shape.BOX,
	"stratford_sign": ShadowProxy.Shape.BOX, "red_portal": ShadowProxy.Shape.SELF,
	"shrub": ShadowProxy.Shape.ROUND, "fern": ShadowProxy.Shape.ROUND,
	"fallen_tree": ShadowProxy.Shape.SELF, "sapling": ShadowProxy.Shape.POST,
	"log_crossing": ShadowProxy.Shape.BOX, "log_pile": ShadowProxy.Shape.BOX, "trail_stake": ShadowProxy.Shape.POST,
}
## Shadows of props this size and up (m, tallest side) are drawn as far as
## the props themselves; smaller ones only within ShadowProxy.DISTANCE.
const SHADOW_FULL_SIZE := 3.0

## The style's palette (docs/style.md "The palette"), in sRGB like every
## colour here (_col makes them linear).
const PLATE_GREEN := Color(0.122, 0.42, 0.271) ## #1f6b45
const RED_CLAY := Color(0.71, 0.282, 0.18) ## #b5482e
const HARBOUR := Color(0.173, 0.353, 0.478) ## #2c5a7a
const GOLD := Color(0.949, 0.761, 0.188) ## #f2c230
const PAPER := Color(0.949, 0.937, 0.902) ## #f2efe6
const INK := Color(0.106, 0.114, 0.122) ## #1b1d1f
const BARN := Color(0.541, 0.227, 0.18) ## #8a3a2e
## And the plain materials everything else is made of: black-painted iron,
## galvanised steel, cast concrete, stained and weathered wood, the post
## office's red.
const IRON := Color(0.11, 0.11, 0.115)
const GALV := Color(0.63, 0.64, 0.63)
const CONCRETE := Color(0.68, 0.66, 0.62)
const STAIN := Color(0.42, 0.33, 0.26)
const WEATHERED := Color(0.57, 0.5, 0.41)
const MAIL_RED := Color(0.66, 0.1, 0.08)
const FLAG_RED := Color(0.72, 0.09, 0.08)

## The bus shelter's frame without its glass: what casts its shadow.
static var _shelter_frame: ArrayMesh

var props: StreetProps


static func prepare() -> void:
	if _ready_shared:
		return
	_ready_shared = true
	StreetClutter.prepare()
	var mats := Materials.get_shared()
	_meshes["bench"] = _bench()
	_meshes["picnic_table"] = _picnic_table()
	_meshes["waste_basket"] = _bin()
	_meshes["post_box"] = _post_box()
	_meshes["fire_hydrant"] = StreetClutter._hydrant_mesh
	_meshes["heritage_lamp"] = StreetProps._heritage_lamp if StreetProps._heritage_lamp != null else StreetProps._lamp_mesh(mats)
	_meshes["street_light"] = StreetProps._street_light if StreetProps._street_light != null else StreetProps._street_light_mesh(mats)
	_meshes["bollard"] = _bollard()
	_meshes["planter"] = _planter()
	_meshes["boulder"] = StreetProps._rock if StreetProps._rock != null else StreetProps._rock_mesh(mats)
	_meshes["jersey_barrier"] = _jersey_barrier()
	_meshes["traffic_cone"] = _cone()
	_meshes["drive_thru_menu"] = _menu_board(mats)
	_meshes["drive_thru_speaker"] = _speaker_post(mats)
	_meshes["height_bar"] = _height_bar()
	_shape("bench", Vector3(0.85, 0.45, 0.3), 0.45)
	_shape("picnic_table", Vector3(0.95, 0.38, 0.8), 0.38)
	_shape("waste_basket", Vector3(0.28, 0.5, 0.28), 0.5)
	_shape("post_box", Vector3(0.3, 0.62, 0.3), 0.62)
	_shape("fire_hydrant", Vector3(0.17, 0.43, 0.17), 0.43)
	_shape("heritage_lamp", Vector3(0.12, 2.1, 0.12), 2.1)
	_shape("street_light", Vector3(0.14, 4.0, 0.14), 4.0)
	_shape("bollard", Vector3(0.1, 0.5, 0.1), 0.5)
	_shape("planter", Vector3(0.6, 0.35, 0.6), 0.35)
	_shape("boulder", Vector3(0.5, 0.35, 0.5), 0.2)
	_shape("jersey_barrier", Vector3(1.5, 0.41, 0.3), 0.41)
	_shape("traffic_cone", Vector3(0.15, 0.35, 0.15), 0.35)
	_shape("drive_thru_menu", Vector3(1.2, 1.1, 0.2), 1.1)
	_shape("drive_thru_speaker", Vector3(0.35, 0.8, 0.3), 0.8)
	_shape("height_bar", Vector3(0.1, 1.5, 0.1), 1.5, -1.9)
	_shape("height_bar", Vector3(0.1, 1.5, 0.1), 1.5, 1.9)
	_more(mats)
	# The drive-through car wash (scripts/wanted/car_wash_model.gd): solid
	# walls, open ends. Driving through it is CarWashes' job.
	_meshes["car_wash"] = CarWashModel.mesh()
	for w: Array in CarWashModel.walls():
		var at: Vector3 = w[1]
		_shape("car_wash", w[0], at.y, at.x, at.z)
	# The street light's arm runs along local X.
	_turn["street_light"] = -90.0
	# Every prop mesh is built once and drawn by the dozen: indexed, with
	# automatic LODs (docs/world_art.md, rule W1). The ones borrowed from
	# StreetProps and StreetClutter are finished there already.
	for kind: String in _meshes:
		var m: Mesh = _meshes[kind]
		if m is ArrayMesh and not _finished(m as ArrayMesh):
			_meshes[kind] = ModelLod.finish(m as ArrayMesh)
	for kind: String in _meshes:
		_reach[kind] = WorldLod.draw_distance(_meshes[kind], DRAW_DISTANCE)
		_shadows[kind] = ShadowProxy.for_mesh(_meshes[kind], SHADOW_SHAPES.get(kind, ShadowProxy.Shape.BOX))
	# The dock's painted lines cast none: the dock alone stands in.
	_shadows["loading_dock"] = ShadowProxy.for_mesh(_loading_dock(false), ShadowProxy.Shape.BOX)
	# The shelter's glass casts no shadow: its frame alone stands in.
	_shadows["bus_shelter"] = ShadowProxy.for_mesh(_shelter_frame, ShadowProxy.Shape.SELF)
	_reach["car_wash"] = WorldLod.draw_distance(_meshes["car_wash"], BUILDING_DISTANCE)
	# The woods' undergrowth only near: a far line of small bushes between
	# the trunks only shimmers (flicker.py), and the trunks hide it anyway.
	_reach["shrub"] = minf(float(_reach["shrub"]), 70.0)
	_reach["fern"] = minf(float(_reach["fern"]), 35.0)


## True if the mesh already has automatic LODs.
static func _finished(m: ArrayMesh) -> bool:
	return not (RenderingServer.mesh_get_surface(m.get_rid(), 0).get("lods", []) as Array).is_empty() \
		or m.get_surface_count() == 0


static func _shape(kind: String, half: Vector3, y: float, x := 0.0, z := 0.0) -> void:
	var box := BoxShape3D.new()
	box.size = half * 2.0
	if not _shapes.has(kind):
		_shapes[kind] = []
	_shapes[kind].append([box, Vector3(x, y, z), Basis.IDENTITY])


## A log lying along local X (radius r, length l) at `at`: a cylinder, so a
## wheel rolls up it rather than hitting a step.
static func _log_shape(kind: String, r: float, l: float, at: Vector3) -> void:
	var cyl := CylinderShape3D.new()
	cyl.radius = r
	cyl.height = l
	if not _shapes.has(kind):
		_shapes[kind] = []
	_shapes[kind].append([cyl, at, Basis(Vector3.BACK, PI * 0.5)])


func _init(owner: StreetProps) -> void:
	props = owner


## Builds the chunk's placed props, and `extra` beside them: what
## TownDressing worked out (kind -> Array of [Transform3D, solid]).
func build(root: Node3D, extra: Dictionary = {}) -> void:
	var by_kind: Dictionary = {}
	var body := StaticBody3D.new()
	body.name = "PlacedProps"
	body.collision_layer = Layers.SOLID
	body.collision_mask = 0
	var loose: Dictionary = {} ## Breakaway kind -> its own StaticBody3D
	var ground_body: StaticBody3D = null
	var body_for := func(kind: String) -> StaticBody3D:
		if kind in DRIVE_OVER:
			if ground_body == null:
				ground_body = StaticBody3D.new()
				ground_body.name = "PlacedProps_ground"
				ground_body.collision_layer = Layers.GROUND
				ground_body.collision_mask = 0
				GroundMap.uniform(GroundMap.ROUGH).attach(ground_body)
			return ground_body
		if not BREAKAWAY.has(kind):
			return body
		var bk: String = BREAKAWAY[kind]
		if not loose.has(bk):
			var b := StaticBody3D.new()
			b.name = "PlacedProps_" + bk
			b.collision_mask = 0
			loose[bk] = b
		return loose[bk]
	for kind: String in extra:
		if not _meshes.has(kind):
			continue
		if not by_kind.has(kind):
			by_kind[kind] = []
		for it: Array in extra[kind]:
			var xf: Transform3D = it[0]
			by_kind[kind].append(xf)
			if it[1]:
				for sh: Array in _shapes.get(kind, []):
					var cs := CollisionShape3D.new()
					cs.shape = sh[0]
					cs.transform = Transform3D(xf.basis.orthonormalized() * (sh[2] as Basis), xf * (sh[1] as Vector3))
					(body_for.call(kind) as StaticBody3D).add_child(cs)
	for p in props.chunk.points:
		if not p.type.begins_with("prop="):
			continue
		var kind := p.type.substr(5)
		if not _meshes.has(kind):
			continue
		var yaw := -deg_to_rad(str(p.tags.get("direction", "0")).to_float() + float(_turn.get(kind, 0.0)))
		var at := props.terrain.at(p.pos, 0.0)
		var lift := str(p.tags.get("lift", "0")).to_float()
		var xf := Transform3D(Basis(Vector3.UP, yaw), at + Vector3.UP * lift)
		if not by_kind.has(kind):
			by_kind[kind] = []
		by_kind[kind].append(xf)
		for sh: Array in _shapes.get(kind, []):
			var cs := CollisionShape3D.new()
			cs.shape = sh[0]
			cs.transform = Transform3D(xf.basis * (sh[2] as Basis), xf * (sh[1] as Vector3))
			(body_for.call(kind) as StaticBody3D).add_child(cs)
	if by_kind.is_empty():
		body.free()
		for b: StaticBody3D in loose.values():
			b.free()
		if ground_body != null:
			ground_body.free()
		return
	for kind: String in by_kind:
		var reach := float(_reach.get(kind, DRAW_DISTANCE))
		var s: Vector3 = (_meshes[kind] as Mesh).get_aabb().size
		var big := maxf(s.x, maxf(s.y, s.z)) >= SHADOW_FULL_SIZE
		ShadowProxy.add(root, "Placed_" + kind, _meshes[kind], by_kind[kind], reach, _shadows[kind],
			reach if big else ShadowProxy.DISTANCE)
	root.add_child(body)
	if ground_body != null:
		root.add_child(ground_body)
	# After the MultiMeshes: one knocked over earlier is built down again.
	for bk: String in loose:
		Breakaway.mark_shapes(loose[bk], bk, root)
		root.add_child(loose[bk])


# --- meshes (front faces -Z, standing on y = 0) ---------------------------------------------

static func _kit() -> MeshKit:
	var kit := MeshKit.new()
	kit.use_color = true
	return kit


## Each roughness is a shared material of its own, and a chunk with a
## dozen kinds of prop would count a dozen (docs/world_art.md W2): so there
## are two, shiny (painted metal, plastic) and matt (wood, stone, fabric),
## the matt one the same as the fences' and hedges' (EditLines).
static func _commit(kit: MeshKit, roughness := 0.7) -> ArrayMesh:
	return kit.commit(null, Materials.get_shared().vertex_colour(0.5 if roughness < 0.65 else 0.85))


static func _col(kit: MeshKit, c: Color) -> void:
	kit.color = c.srgb_to_linear()


## Box between two corners.
static func _box(kit: MeshKit, lo: Vector3, hi: Vector3) -> void:
	StreetClutter._cube(kit, (lo + hi) * 0.5, (hi - lo) * 0.5)


## A park bench as downtown has them: black cast-iron ends (a front leg, a
## back leg rising into a raked back post, a seat rail, and an arm on its
## bracket), four stained wooden seat slats and three back slats leaning
## with the posts.
static func _bench() -> ArrayMesh:
	var kit := _kit()
	var rake := Vector3(0.0, 0.975, 0.222)
	var front := Vector3(0.0, 0.222, -0.975)
	_col(kit, IRON)
	for x: float in [-0.76, 0.76]:
		_box(kit, Vector3(x - 0.03, 0.0, -0.25), Vector3(x + 0.03, 0.42, -0.2))
		StreetProps._bar(kit, Vector3(x, 0.0, 0.17), Vector3(x, 0.42, 0.19), 0.026)
		StreetProps._bar(kit, Vector3(x, 0.42, 0.19), Vector3(x, 0.42, 0.19) + rake * 0.46, 0.024)
		_box(kit, Vector3(x - 0.03, 0.37, -0.26), Vector3(x + 0.03, 0.42, 0.21))
		StreetProps._bar(kit, Vector3(x, 0.42, -0.225), Vector3(x, 0.63, -0.215), 0.02)
		_box(kit, Vector3(x - 0.035, 0.63, -0.28), Vector3(x + 0.035, 0.66, 0.25))
	_col(kit, STAIN)
	for k in 4:
		var z := -0.27 + k * 0.115
		_box(kit, Vector3(-0.9, 0.42, z), Vector3(0.9, 0.455, z + 0.095))
	for k in 3:
		var c := Vector3(0.0, 0.42, 0.19) + rake * (0.14 + k * 0.12) + front * 0.04
		_obox(kit, c, Vector3(0.9, 0.0, 0.0), rake * 0.048, front * 0.016)
	return _commit(kit)


## A picnic table in weathered pressure-treated wood: five top boards and
## two boards to each bench, with gaps between, on A-frame legs.
static func _picnic_table() -> ArrayMesh:
	var kit := _kit()
	_col(kit, WEATHERED)
	for k in 5:
		var z := -0.38 + k * 0.154
		_box(kit, Vector3(-0.95, 0.72, z), Vector3(0.95, 0.765, z + 0.14))
	for z: float in [-0.75, 0.55]:
		for k in 2:
			var z0 := z + k * 0.1
			_box(kit, Vector3(-0.95, 0.43, z0), Vector3(0.95, 0.47, z0 + 0.09))
	_col(kit, WEATHERED.darkened(0.1))
	for x: float in [-0.7, 0.7]:
		_box(kit, Vector3(x - 0.04, 0.39, -0.75), Vector3(x + 0.04, 0.43, 0.75))
		_box(kit, Vector3(x - 0.04, 0.68, -0.38), Vector3(x + 0.04, 0.72, 0.39))
		for s: float in [-1.0, 1.0]:
			_plank(kit, Vector3(x, 0.0, s * 0.68), Vector3(x, 0.7, s * 0.2), Vector3.RIGHT, 0.05, 0.09)
	return _commit(kit, 0.9)


## A litter bin in the town's green: a slatted steel drum on a dark foot,
## a dark mouth all round under a domed lid.
static func _bin() -> ArrayMesh:
	var kit := _kit()
	_col(kit, INK)
	StreetProps._lathe(kit, [[0.0, 0.0], [0.25, 0.0], [0.25, 0.06], [0.0, 0.06]], 12)
	_col(kit, PLATE_GREEN)
	StreetProps._lathe(kit, [[0.0, 0.06], [0.24, 0.06], [0.262, 0.8], [0.275, 0.8], [0.275, 0.86], [0.0, 0.86]], 12)
	# The slats: flat straps down the drum (two triangles a face).
	_col(kit, PLATE_GREEN.darkened(0.28))
	for k in 12:
		var a := TAU * (float(k) + 0.5) / 12.0
		var d := Vector3(cos(a), 0.0, sin(a))
		var t := Vector3(-d.z, 0.0, d.x) * 0.018
		var lo := d * 0.245 + Vector3(0, 0.1, 0)
		var hi := d * 0.266 + Vector3(0, 0.78, 0)
		kit.quad(lo - t, lo + t, hi + t, hi - t, (d + Vector3(0, 0.03, 0)).normalized())
	_col(kit, INK)
	StreetProps._lathe(kit, [[0.21, 0.86], [0.21, 0.95]], 12)
	_col(kit, PLATE_GREEN)
	StreetProps._lathe(kit, [[0.0, 0.95], [0.29, 0.95], [0.29, 0.98], [0.23, 1.03], [0.12, 1.06], [0.0, 1.07]], 12)
	return _commit(kit, 0.5)


## A Canada Post street letter box: a red steel box with a top rounded front
## to back, the slot under its hood near the top of the front (-Z), a white
## collection-times plate below, on a dark plinth.
static func _post_box() -> ArrayMesh:
	var kit := _kit()
	_col(kit, INK)
	_box(kit, Vector3(-0.26, 0.0, -0.21), Vector3(0.26, 0.1, 0.21))
	_col(kit, MAIL_RED)
	_box(kit, Vector3(-0.28, 0.1, -0.23), Vector3(0.28, 1.04, 0.23))
	var top: Array = []
	for k in 9:
		var a := PI * k / 8.0
		top.append(Vector2(-cos(a) * 0.23, 1.04 + sin(a) * 0.13))
	_prism_x(kit, top, -0.28, 0.28)
	_col(kit, MAIL_RED.darkened(0.18))
	_box(kit, Vector3(-0.17, 0.86, -0.27), Vector3(0.17, 0.95, -0.23))
	_box(kit, Vector3(-0.285, 0.1, -0.235), Vector3(0.285, 0.14, 0.235))
	_col(kit, INK)
	_box(kit, Vector3(-0.15, 0.84, -0.245), Vector3(0.15, 0.865, -0.23))
	_col(kit, PAPER)
	_box(kit, Vector3(-0.1, 0.58, -0.235), Vector3(0.1, 0.72, -0.23))
	return _commit(kit, 0.45)


## A black steel bollard with a gold reflective band.
static func _bollard() -> ArrayMesh:
	var kit := _kit()
	_col(kit, IRON)
	StreetProps._lathe(kit, [[0.0, 0.0], [0.09, 0.0], [0.09, 0.78], [0.08, 0.84], [0.05, 0.9], [0.0, 0.92]], 10)
	_col(kit, GOLD)
	StreetProps._lathe(kit, [[0.0921, 0.62], [0.0921, 0.7]], 10)
	return _commit(kit, 0.4)


## A square cast-concrete planter: a lip round the top, dark soil, a
## clipped shrub, and bedding plants in flower at the corners.
static func _planter() -> ArrayMesh:
	var kit := _kit()
	_col(kit, CONCRETE)
	_box(kit, Vector3(-0.56, 0.0, -0.56), Vector3(0.56, 0.52, 0.56))
	_col(kit, CONCRETE.lightened(0.05))
	for s: float in [-1.0, 1.0]:
		_box(kit, Vector3(-0.6, 0.52, s * 0.6 - 0.05), Vector3(0.6, 0.6, s * 0.6 + 0.05))
		_box(kit, Vector3(s * 0.6 - 0.05, 0.52, -0.55), Vector3(s * 0.6 + 0.05, 0.6, 0.55))
	_col(kit, Color(0.24, 0.17, 0.12))
	kit.quad(Vector3(-0.55, 0.56, -0.55), Vector3(0.55, 0.56, -0.55), Vector3(0.55, 0.56, 0.55), Vector3(-0.55, 0.56, 0.55), Vector3.UP)
	_col(kit, Color(0.22, 0.36, 0.16))
	StreetProps._lathe(kit, [[0.0, 0.56], [0.33, 0.56], [0.39, 0.7], [0.36, 0.86], [0.22, 0.97], [0.0, 1.0]], 9)
	var cols := [Color(0.8, 0.2, 0.45), Color(0.95, 0.93, 0.88), Color(0.75, 0.12, 0.15)]
	for k in 12:
		var corner := Vector3(signf(float(k % 4) - 1.5) * 0.43, 0.0, (1.0 if (k % 4) % 3 == 0 else -1.0) * 0.43)
		var j := floorf(k / 4.0)
		var c := corner + Vector3(cos(j * 2.1) * 0.06, 0.6 + 0.02 * j, sin(j * 2.1) * 0.06)
		_col(kit, cols[(k + int(j)) % cols.size()])
		kit.quad(c + Vector3(-0.045, 0, -0.045), c + Vector3(0.045, 0, -0.045), c + Vector3(0.045, 0, 0.045), c + Vector3(-0.045, 0, 0.045), Vector3.UP)
	return _commit(kit, 0.9)


## A concrete jersey barrier, 3 m long along local X.
static func _jersey_barrier() -> ArrayMesh:
	var kit := _kit()
	_col(kit, Color(0.7, 0.69, 0.66))
	var prof := [Vector2(-0.3, 0.0), Vector2(0.3, 0.0), Vector2(0.28, 0.08), Vector2(0.2, 0.25), Vector2(0.08, 0.82), Vector2(-0.08, 0.82), Vector2(-0.2, 0.25), Vector2(-0.28, 0.08)]
	for i in prof.size():
		var a: Vector2 = prof[i]
		var b: Vector2 = prof[(i + 1) % prof.size()]
		var mid := (a + b) * 0.5 - Vector2(0.0, 0.35)
		var nz := b.y - a.y
		var ny := -(b.x - a.x)
		if nz * mid.x + ny * mid.y < 0.0:
			nz = -nz
			ny = -ny
		var n := Vector3(0.0, ny, nz).normalized()
		kit.quad(Vector3(-1.5, a.y, a.x), Vector3(1.5, a.y, a.x), Vector3(1.5, b.y, b.x), Vector3(-1.5, b.y, b.x), n)
	for x: float in [-1.5, 1.5]:
		for i in range(1, prof.size() - 1):
			var p0: Vector2 = prof[0]
			var p1: Vector2 = prof[i]
			var p2: Vector2 = prof[i + 1]
			kit.tri(Vector3(x, p0.y, p0.x), Vector3(x, p1.y, p1.x), Vector3(x, p2.y, p2.x), Vector3(signf(x), 0, 0))
	return _commit(kit, 0.95)


## A 70 cm traffic cone: orange on a black square base, two white
## reflective collars.
static func _cone() -> ArrayMesh:
	var kit := _kit()
	_col(kit, INK)
	_box(kit, Vector3(-0.19, 0.0, -0.19), Vector3(0.19, 0.03, 0.19))
	var orange := Color(0.93, 0.42, 0.1)
	var bands := [[0.03, 0.36, orange], [0.36, 0.46, PAPER], [0.46, 0.52, orange], [0.52, 0.59, PAPER], [0.59, 0.72, orange]]
	for b: Array in bands:
		var y0: float = b[0]
		var y1: float = b[1]
		_col(kit, b[2])
		var prof := [[0.16 - 0.125 * (y0 - 0.03) / 0.69, y0], [0.16 - 0.125 * (y1 - 0.03) / 0.69, y1]]
		if y1 >= 0.72:
			prof.append([0.0, 0.72])
		StreetProps._lathe(kit, prof, 12)
	return _commit(kit, 0.6)


## A drive-thru menu board: a dark cabinet on two posts with a lit face
## toward the driver (front, -Z) and a small topper.
static func _menu_board(mats: Materials) -> ArrayMesh:
	var kit := _kit()
	_col(kit, Color(0.12, 0.12, 0.13))
	for x: float in [-0.8, 0.8]:
		_box(kit, Vector3(x - 0.06, 0.0, -0.06), Vector3(x + 0.06, 0.7, 0.06))
	_box(kit, Vector3(-1.2, 0.7, -0.15), Vector3(1.2, 2.25, 0.15))
	_col(kit, Color(0.6, 0.1, 0.08))
	_box(kit, Vector3(-1.2, 2.25, -0.15), Vector3(1.2, 2.45, 0.15))
	var mesh := _commit(kit, 0.5)
	var face := MeshKit.new()
	face.quad(Vector3(-1.1, 0.8, -0.16), Vector3(1.1, 0.8, -0.16), Vector3(1.1, 2.15, -0.16), Vector3(-1.1, 2.15, -0.16), Vector3(0, 0, -1))
	face.commit(mesh, mats.glow(Color(0.95, 0.9, 0.78), 1.2))
	return mesh


## A drive-thru order post: a pedestal with the speaker box at window
## height and a little canopy, the grille toward the driver (front, -Z).
static func _speaker_post(mats: Materials) -> ArrayMesh:
	var kit := _kit()
	_col(kit, Color(0.15, 0.15, 0.16))
	_box(kit, Vector3(-0.08, 0.0, -0.08), Vector3(0.08, 1.05, 0.08))
	_box(kit, Vector3(-0.28, 1.05, -0.2), Vector3(0.28, 1.5, 0.2))
	_col(kit, Color(0.6, 0.1, 0.08))
	_box(kit, Vector3(-0.35, 1.5, -0.3), Vector3(0.35, 1.58, 0.25))
	_col(kit, Color(0.05, 0.05, 0.05))
	_box(kit, Vector3(-0.15, 1.2, -0.22), Vector3(0.15, 1.38, -0.2))
	var mesh := _commit(kit, 0.5)
	var lit := MeshKit.new()
	lit.quad(Vector3(-0.2, 1.4, -0.205), Vector3(0.2, 1.4, -0.205), Vector3(0.2, 1.46, -0.205), Vector3(-0.2, 1.46, -0.205), Vector3(0, 0, -1))
	lit.commit(mesh, mats.glow(Color(0.4, 0.8, 1.0), 1.0))
	return mesh


## A clearance bar over a drive-thru lane: two posts 3.8 m apart along local
## X with a gold and black striped bar at 2.7 m. Its "direction" is the
## way cars drive under it.
static func _height_bar() -> ArrayMesh:
	var kit := _kit()
	_col(kit, Color(0.2, 0.2, 0.22))
	for x: float in [-1.9, 1.9]:
		_box(kit, Vector3(x - 0.08, 0.0, -0.08), Vector3(x + 0.08, 3.0, 0.08))
	for k in 12:
		_col(kit, GOLD if k % 2 == 0 else INK)
		var x0 := -1.8 + k * 0.3
		_box(kit, Vector3(x0, 2.6, -0.07), Vector3(x0 + 0.3, 2.8, 0.07))
	return _commit(kit, 0.6)


# --- the bigger props pack -------------------------------------------------------------------

static func _more(mats: Materials) -> void:
	_meshes["dumpster"] = _dumpster()
	_shape("dumpster", Vector3(0.95, 0.62, 0.65), 0.62)
	_meshes["propane_cage"] = _propane_cage()
	_shape("propane_cage", Vector3(0.6, 0.9, 0.4), 0.9)
	_meshes["ice_machine"] = _ice_machine()
	_shape("ice_machine", Vector3(0.65, 1.0, 0.4), 1.0)
	_meshes["transformer"] = _transformer()
	_shape("transformer", Vector3(0.6, 0.55, 0.6), 0.55)
	_meshes["loading_bumper"] = _loading_bumper()
	_shape("loading_bumper", Vector3(0.15, 0.3, 0.1), 0.9)
	_meshes["loading_dock"] = _loading_dock()
	_shape("loading_dock", Vector3(DOCK_HALF_W, DOCK_H * 0.5, 1.5), DOCK_H * 0.5) # the platform
	_shape("loading_dock", Vector3(1.15, 0.225, 0.06), 0.975, 0.0, -DOCK_FACE + 0.06) # the bumpers
	_shape("loading_dock", Vector3(DOCK_HALF_W + 0.2, 2.2, 0.1), 2.2, 0.0, 1.6) # the wall behind
	_meshes["bus_shelter"] = _bus_shelter()
	_shape("bus_shelter", Vector3(1.5, 1.2, 0.05), 1.2, 0.0, 0.65)
	_shape("bus_shelter", Vector3(0.05, 1.2, 0.6), 1.2, -1.5, 0.05)
	_shape("bus_shelter", Vector3(0.05, 1.2, 0.6), 1.2, 1.5, 0.05)
	_meshes["bike_rack"] = _bike_rack()
	_shape("bike_rack", Vector3(1.1, 0.42, 0.04), 0.42)
	_meshes["newspaper_box"] = _newspaper_box()
	_shape("newspaper_box", Vector3(0.25, 0.55, 0.23), 0.55)
	_meshes["community_mailbox"] = _community_mailbox()
	_shape("community_mailbox", Vector3(1.2, 0.85, 0.3), 0.85)
	_meshes["mailbox"] = _mailbox()
	_shape("mailbox", Vector3(0.05, 0.6, 0.05), 0.6)
	_meshes["utility_pole"] = StreetProps._utility_pole if StreetProps._utility_pole != null else StreetProps._utility_pole_mesh(mats, true)
	_shape("utility_pole", Vector3(0.15, 5.0, 0.15), 5.0)
	_meshes["gas_pump"] = _gas_pump()
	_shape("gas_pump", Vector3(0.55, 0.95, 0.35), 0.95)
	_meshes["ev_charger"] = _ev_charger()
	_shape("ev_charger", Vector3(0.22, 0.8, 0.18), 0.8)
	_meshes["atm"] = _atm(mats)
	_shape("atm", Vector3(0.42, 0.9, 0.38), 0.9)
	_meshes["cart_corral"] = _cart_corral()
	_shape("cart_corral", Vector3(2.0, 0.55, 0.04), 0.55, 0.0, -0.65)
	_shape("cart_corral", Vector3(2.0, 0.55, 0.04), 0.55, 0.0, 0.65)
	_meshes["lot_light"] = _lot_light(mats)
	_shape("lot_light", Vector3(0.3, 4.5, 0.3), 4.5)
	_meshes["playground"] = _playground()
	_shape("playground", Vector3(0.8, 1.3, 0.8), 1.3)
	_meshes["swing_set"] = _swing_set()
	_shape("swing_set", Vector3(0.1, 1.2, 0.8), 1.2, -1.8)
	_shape("swing_set", Vector3(0.1, 1.2, 0.8), 1.2, 1.8)
	_meshes["flagpole"] = _flagpole()
	_shape("flagpole", Vector3(0.07, 4.5, 0.07), 4.5)
	_meshes["fire_pit"] = _fire_pit()
	_shape("fire_pit", Vector3(0.6, 0.15, 0.6), 0.15)
	_meshes["shed"] = _shed()
	_shape("shed", Vector3(1.2, 1.1, 1.0), 1.1)
	_meshes["trampoline"] = _trampoline()
	_shape("trampoline", Vector3(1.8, 0.45, 1.8), 0.45)
	_meshes["lawn_chair"] = _lawn_chair()
	_shape("lawn_chair", Vector3(0.38, 0.45, 0.45), 0.45)
	_meshes["tyre_stack"] = _tyre_stack()
	_shape("tyre_stack", Vector3(0.36, 0.5, 0.36), 0.5)
	_shape("tyre_stack", Vector3(0.36, 0.25, 0.36), 0.25, 0.78, 0.1)
	_meshes["cannon"] = _cannon()
	_shape("cannon", Vector3(0.55, 0.5, 1.2), 0.5)
	_meshes["cow_statue"] = _cow_statue()
	_shape("cow_statue", Vector3(0.45, 0.75, 1.25), 0.75)
	_meshes["bronze_statue"] = _bronze_statue()
	_shape("bronze_statue", Vector3(0.6, 1.4, 0.6), 1.4)
	_meshes["judges_stand"] = _judges_stand()
	_shape("judges_stand", Vector3(1.6, 3.6, 1.6), 3.6)
	_meshes["gangway_tower"] = _gangway_tower()
	_shape("gangway_tower", Vector3(1.6, 5.0, 1.6), 5.0)
	_meshes["oil_drums"] = _oil_drums()
	_shape("oil_drums", Vector3(0.6, 0.5, 0.6), 0.5)
	_yard_and_park_props()


static func _cyl(kit: MeshKit, r: float, y0: float, y1: float, segs := 12) -> void:
	StreetProps._lathe(kit, [[0.0, y0], [r, y0], [r, y1], [0.0, y1]], segs)


## Moves the vertices added since `start` by `off` (a lathed part off the axis).
static func _shift(kit: MeshKit, start: int, off: Vector3) -> void:
	var v := kit.verts
	for i in range(start, v.size()):
		v[i] += off
	kit.verts = v


## Turns the vertices (and normals) added since `start` by `basis`, then
## moves them by `off`: a lathed part laid on its side (a wheel, a barrel).
static func _turn_part(kit: MeshKit, start: int, basis: Basis, off: Vector3) -> void:
	var v := kit.verts
	var n := kit.normals
	for i in range(start, v.size()):
		v[i] = basis * v[i] + off
		n[i] = (basis * n[i]).normalized()
	kit.verts = v
	kit.normals = n


## A Prince Edward Battery gun on a wooden garrison carriage, muzzle to -Z:
## a black iron barrel with a swell at the muzzle and rings at the breech,
## a brown carriage of two cheeks and an axle, four small iron-rimmed trucks.
static func _cannon() -> ArrayMesh:
	var kit := _kit()
	_col(kit, Color(0.33, 0.22, 0.14))
	for x: float in [-0.24, 0.24]:
		_box(kit, Vector3(x - 0.06, 0.18, -0.35), Vector3(x + 0.06, 0.62, 1.05))
	_box(kit, Vector3(-0.3, 0.18, 0.75), Vector3(0.3, 0.34, 1.1))
	_box(kit, Vector3(-0.3, 0.18, -0.4), Vector3(0.3, 0.3, -0.2))
	for z: float in [-0.3, 0.85]:
		_col(kit, Color(0.12, 0.12, 0.12))
		_box(kit, Vector3(-0.42, 0.16, z - 0.04), Vector3(0.42, 0.22, z + 0.04))
		for x: float in [-0.36, 0.36]:
			_col(kit, Color(0.3, 0.2, 0.13))
			var start := kit.verts.size()
			StreetProps._lathe(kit, [[0.0, -0.05], [0.19, -0.05], [0.19, 0.05], [0.0, 0.05]], 10)
			_turn_part(kit, start, Basis(Vector3.BACK, PI / 2.0), Vector3(x, 0.19, z))
	# The barrel along -Z, breech at +Z, resting on the cheeks.
	_col(kit, Color(0.09, 0.09, 0.1))
	var b := kit.verts.size()
	StreetProps._lathe(kit, [[0.0, -0.1], [0.2, -0.1], [0.23, 0.0], [0.23, 0.15], [0.2, 0.2], [0.19, 0.9], [0.15, 1.85], [0.17, 1.9], [0.17, 2.05], [0.11, 2.05], [0.11, 1.95]], 12)
	_turn_part(kit, b, Basis(Vector3.RIGHT, -PI / 2.0), Vector3(0.0, 0.72, 0.95))
	# The knob at the breech.
	b = kit.verts.size()
	StreetProps._lathe(kit, [[0.0, 0.0], [0.07, 0.0], [0.08, 0.1], [0.0, 0.16]], 8)
	_turn_part(kit, b, Basis(Vector3.RIGHT, PI / 2.0), Vector3(0.0, 0.72, 1.05))
	return _commit(kit, 0.6)


## A life-size fibreglass Holstein on a low plinth, head to -Z: white with
## black patches, a pink nose and udder, black hooves (the creamery's cow).
static func _cow_statue() -> ArrayMesh:
	var kit := _kit()
	_col(kit, Color(0.55, 0.55, 0.53))
	_box(kit, Vector3(-0.55, 0.0, -1.35), Vector3(0.55, 0.15, 1.35))
	var white := Color(0.95, 0.95, 0.93)
	var black := Color(0.07, 0.07, 0.08)
	# The barrel of the body: a lathe laid along Z.
	_col(kit, white)
	var b := kit.verts.size()
	StreetProps._lathe(kit, [[0.0, -0.95], [0.25, -0.93], [0.36, -0.7], [0.4, -0.2], [0.4, 0.4], [0.36, 0.8], [0.26, 0.95], [0.0, 0.98]], 10)
	_turn_part(kit, b, Basis(Vector3.RIGHT, PI / 2.0) * Basis.from_scale(Vector3(0.95, 1.0, 1.15)), Vector3(0.0, 1.08, 0.0))
	# Legs, hooves.
	for x: float in [-0.22, 0.22]:
		for z: float in [-0.65, 0.7]:
			_col(kit, white)
			_box(kit, Vector3(x - 0.07, 0.25, z - 0.07), Vector3(x + 0.07, 0.9, z + 0.07))
			_col(kit, black)
			_box(kit, Vector3(x - 0.08, 0.15, z - 0.08), Vector3(x + 0.08, 0.27, z + 0.08))
	# Black patches standing a little proud of the body.
	_col(kit, black)
	for pt: Array in [[Vector3(0.36, 1.15, 0.25), Vector3(0.06, 0.28, 0.32)], [Vector3(-0.36, 1.05, -0.3), Vector3(0.06, 0.25, 0.28)],
			[Vector3(0.0, 1.5, 0.55), Vector3(0.25, 0.04, 0.22)], [Vector3(-0.34, 1.25, 0.6), Vector3(0.07, 0.18, 0.2)], [Vector3(0.33, 0.95, -0.6), Vector3(0.07, 0.2, 0.18)]]:
		StreetClutter._cube(kit, pt[0], pt[1])
	# Neck and head, the nose pink, ears and horns.
	_col(kit, white)
	_box(kit, Vector3(-0.17, 1.05, -1.25), Vector3(0.17, 1.45, -0.85))
	_col(kit, black)
	_box(kit, Vector3(-0.15, 1.25, -1.55), Vector3(0.15, 1.6, -1.15))
	_col(kit, Color(0.9, 0.62, 0.66))
	_box(kit, Vector3(-0.12, 1.12, -1.68), Vector3(0.12, 1.32, -1.45))
	_col(kit, black)
	for x: float in [-0.25, 0.25]:
		_box(kit, Vector3(x - 0.07, 1.48, -1.3), Vector3(x + 0.07, 1.55, -1.22))
	_col(kit, Color(0.88, 0.86, 0.78))
	for x: float in [-0.12, 0.12]:
		_box(kit, Vector3(x - 0.025, 1.6, -1.32), Vector3(x + 0.025, 1.7, -1.28))
	# The udder and the tail.
	_col(kit, Color(0.9, 0.62, 0.66))
	_box(kit, Vector3(-0.15, 0.62, 0.35), Vector3(0.15, 0.78, 0.65))
	_col(kit, white)
	StreetProps._bar(kit, Vector3(0.0, 1.35, 1.08), Vector3(0.0, 0.55, 1.12), 0.03)
	_col(kit, black)
	_box(kit, Vector3(-0.05, 0.42, 1.08), Vector3(0.05, 0.58, 1.16))
	return _commit(kit, 0.35)


## A bronze girl on a granite plinth, holding wheat stalks to her chest
## (the Holodomor memorial at Confederation Landing), facing -Z.
static func _bronze_statue() -> ArrayMesh:
	var kit := _kit()
	_col(kit, Color(0.5, 0.5, 0.49))
	_box(kit, Vector3(-0.5, 0.0, -0.5), Vector3(0.5, 0.75, 0.5))
	_col(kit, Color(0.58, 0.58, 0.56))
	_box(kit, Vector3(-0.56, 0.75, -0.56), Vector3(0.56, 0.82, 0.56))
	var bronze := Color(0.27, 0.22, 0.15)
	_col(kit, bronze)
	# A thin child's figure: dress, shoulders, head, scarf knot.
	StreetProps._lathe(kit, [[0.0, 0.82], [0.17, 0.82], [0.2, 1.05], [0.15, 1.45], [0.11, 1.75], [0.13, 1.82], [0.0, 1.84]], 10)
	for x: float in [-0.06, 0.06]:
		_box(kit, Vector3(x - 0.035, 0.82, -0.04), Vector3(x + 0.035, 1.0, 0.04))
	StreetProps._lathe(kit, [[0.0, 1.84], [0.08, 1.88], [0.1, 1.98], [0.08, 2.08], [0.0, 2.1]], 8)
	# Arms folded, holding the wheat.
	StreetProps._bar(kit, Vector3(-0.13, 1.72, 0.0), Vector3(-0.07, 1.55, -0.12), 0.03)
	StreetProps._bar(kit, Vector3(0.13, 1.72, 0.0), Vector3(0.07, 1.55, -0.12), 0.03)
	_col(kit, Color(0.42, 0.34, 0.18))
	for k in 5:
		var a := float(k - 2) * 0.05
		StreetProps._bar(kit, Vector3(a * 0.4, 1.35, -0.14), Vector3(a, 1.95, -0.16), 0.008)
		_box(kit, Vector3(a - 0.015, 1.92, -0.175), Vector3(a + 0.015, 2.02, -0.145))
	return _commit(kit, 0.45)


## The racetrack's judges' stand, facing -Z (the track): a white two-storey
## box on posts with green bands, a band of dark glass up top, a green
## pyramid roof and a weathervane.
static func _judges_stand() -> ArrayMesh:
	var kit := _kit()
	var white := Color(0.94, 0.94, 0.92)
	var green := Color(0.13, 0.36, 0.22)
	_col(kit, white)
	for x: float in [-1.3, 1.3]:
		for z: float in [-1.3, 1.3]:
			_box(kit, Vector3(x - 0.1, 0.0, z - 0.1), Vector3(x + 0.1, 2.4, z + 0.1))
	_box(kit, Vector3(-1.5, 2.4, -1.5), Vector3(1.5, 4.6, 1.5))
	_col(kit, green)
	_box(kit, Vector3(-1.53, 2.4, -1.53), Vector3(1.53, 2.6, 1.53))
	_box(kit, Vector3(-1.53, 4.4, -1.53), Vector3(1.53, 4.6, 1.53))
	_col(kit, Color(0.12, 0.15, 0.17))
	_box(kit, Vector3(-1.4, 3.1, -1.52), Vector3(1.4, 4.2, -1.5))
	_box(kit, Vector3(-1.52, 3.1, -1.2), Vector3(-1.5, 4.2, 1.2))
	_box(kit, Vector3(1.5, 3.1, -1.2), Vector3(1.52, 4.2, 1.2))
	# The stair up the back.
	_col(kit, white)
	for k in 10:
		var y := 0.24 * k
		_box(kit, Vector3(0.6, y, 1.5 + 0.25 * (9 - k)), Vector3(1.3, y + 0.06, 1.75 + 0.25 * (9 - k)))
	# The pyramid roof.
	_col(kit, green)
	for k in 4:
		var a := Vector3(-1.8, 4.6, -1.8).rotated(Vector3.UP, k * PI / 2.0)
		var b := Vector3(-1.8, 4.6, -1.8).rotated(Vector3.UP, (k + 1) * PI / 2.0)
		var n := ((a + b) * 0.5 * Vector3(1, 0, 1)).normalized() * 0.8 + Vector3.UP * 0.6
		kit.tri(a, b, Vector3(0, 6.2, 0), n.normalized())
	# The weathervane: a rod and a little horse in black.
	_col(kit, Color(0.08, 0.08, 0.08))
	StreetProps._bar(kit, Vector3(0, 6.2, 0), Vector3(0, 7.1, 0), 0.02)
	_box(kit, Vector3(-0.3, 6.9, -0.01), Vector3(0.25, 7.05, 0.01))
	_box(kit, Vector3(0.18, 7.05, -0.01), Vector3(0.28, 7.2, 0.01))
	return _commit(kit, 0.6)


## A cruise berth's passenger gangway tower, facing -Z (the ship): a green
## steel frame tower with a stair, a cab on top and a covered ramp reaching
## out over the wharf edge.
static func _gangway_tower() -> ArrayMesh:
	var kit := _kit()
	var green := Color(0.18, 0.42, 0.3)
	_col(kit, Color(0.6, 0.6, 0.58))
	_box(kit, Vector3(-1.8, 0.0, -1.8), Vector3(1.8, 0.25, 1.8))
	_col(kit, green)
	for x: float in [-1.4, 1.4]:
		for z: float in [-1.4, 1.4]:
			_box(kit, Vector3(x - 0.12, 0.25, z - 0.12), Vector3(x + 0.12, 9.0, z + 0.12))
	for y: float in [2.5, 5.0, 7.5]:
		for s: float in [-1.4, 1.4]:
			StreetProps._bar(kit, Vector3(-1.4, y, s), Vector3(1.4, y, s), 0.06)
			StreetProps._bar(kit, Vector3(s, y, -1.4), Vector3(s, y, 1.4), 0.06)
	for k in 3:
		var y := 2.5 * k
		StreetProps._bar(kit, Vector3(-1.4, y + 0.25, -1.4), Vector3(1.4, y + 2.5, 1.4), 0.05)
	# The cab and the ramp out to the ship's door, with yellow edges.
	_col(kit, Color(0.92, 0.92, 0.9))
	_box(kit, Vector3(-1.6, 9.0, -1.6), Vector3(1.6, 11.4, 1.6))
	_col(kit, green)
	_box(kit, Vector3(-1.7, 11.4, -1.7), Vector3(1.7, 11.6, 1.7))
	_box(kit, Vector3(-0.8, 9.2, -8.5), Vector3(0.8, 9.35, -1.6))
	_col(kit, Color(0.92, 0.92, 0.9))
	for x: float in [-0.8, 0.8]:
		_box(kit, Vector3(x - 0.05, 9.35, -8.5), Vector3(x + 0.05, 11.2, -1.6))
	_box(kit, Vector3(-0.85, 11.2, -8.5), Vector3(0.85, 11.3, -1.6))
	_col(kit, Color(0.95, 0.78, 0.08))
	_box(kit, Vector3(-0.82, 9.1, -8.55), Vector3(0.82, 9.2, -8.4))
	return _commit(kit, 0.55)


## Used tyres outside a garage: a stack of four and a pair beside it, worn
## black rubber with grey wheels showing in the middle of the top one.
static func _tyre_stack() -> ArrayMesh:
	var kit := _kit()
	var tyre := [[0.17, 0.0], [0.33, 0.0], [0.355, 0.04], [0.36, 0.1], [0.355, 0.16], [0.33, 0.2], [0.17, 0.2]]
	for spot: Vector3 in [Vector3(0.0, 0.0, 0.0), Vector3(0.0, 0.2, 0.0), Vector3(0.01, 0.4, -0.01), Vector3(-0.01, 0.6, 0.01), Vector3(0.78, 0.0, 0.1), Vector3(0.77, 0.2, 0.11)]:
		_col(kit, Color(0.07, 0.07, 0.075))
		var prof: Array = []
		for q: Array in tyre:
			prof.append([q[0], float(q[1]) + spot.y])
		var start := kit.verts.size()
		StreetProps._lathe(kit, prof, 12)
		_shift(kit, start, Vector3(spot.x, 0.0, spot.z))
		# The hole: the inside of the tread, dark grey.
		_col(kit, Color(0.2, 0.2, 0.21))
		start = kit.verts.size()
		StreetProps._lathe(kit, [[0.171, spot.y + 0.2], [0.171, spot.y + 0.01]], 12)
		_shift(kit, start, Vector3(spot.x, 0.0, spot.z))
	return _commit(kit, 0.9)


## Three steel drums on a wooden pallet: oil and coolant, one red, one
## blue, one black, rings round them and a bung on top.
static func _oil_drums() -> ArrayMesh:
	var kit := _kit()
	_col(kit, Color(0.55, 0.45, 0.32))
	_box(kit, Vector3(-0.6, 0.0, -0.6), Vector3(0.6, 0.13, 0.6))
	var drum := [[0.0, 0.13], [0.28, 0.13], [0.29, 0.16], [0.29, 0.4], [0.3, 0.42], [0.29, 0.44], [0.29, 0.66], [0.3, 0.68], [0.29, 0.7], [0.29, 0.97], [0.27, 1.0], [0.0, 1.0]]
	var spots := [Vector2(-0.29, -0.29), Vector2(0.29, -0.29), Vector2(-0.29, 0.29)]
	var colours := [Color(0.62, 0.1, 0.07), Color(0.1, 0.25, 0.55), Color(0.1, 0.1, 0.11)]
	for k in spots.size():
		_col(kit, colours[k])
		var start := kit.verts.size()
		StreetProps._lathe(kit, drum, 12)
		var at: Vector2 = spots[k]
		_shift(kit, start, Vector3(at.x, 0.0, at.y))
		_col(kit, Color(0.6, 0.6, 0.6))
		_box(kit, Vector3(at.x + 0.1, 1.0, at.y - 0.04), Vector3(at.x + 0.16, 1.03, at.y + 0.02))
	return _commit(kit, 0.6)


## A green front-load dumpster: the body square at the back and sloped in
## at the foot of the front, fork pockets along the sides, two black
## plastic lids sloping up to the back, on casters.
static func _dumpster() -> ArrayMesh:
	var kit := _kit()
	var green := Color(0.17, 0.36, 0.24)
	_col(kit, green)
	_prism_x(kit, [Vector2(-0.38, 0.12), Vector2(0.6, 0.12), Vector2(0.6, 1.22), Vector2(-0.62, 1.15), Vector2(-0.62, 0.55)], -0.95, 0.95)
	_col(kit, green.darkened(0.15))
	_box(kit, Vector3(0.95, 0.72, -0.55), Vector3(1.03, 0.88, 0.5))
	_box(kit, Vector3(-1.03, 0.72, -0.55), Vector3(-0.95, 0.88, 0.5))
	_box(kit, Vector3(-0.97, 1.08, -0.66), Vector3(0.97, 1.14, -0.6))
	_col(kit, Color(0.07, 0.07, 0.075))
	var along := Vector3(0.0, 0.04, 0.63)
	var up := Vector3(0.0, 0.998, -0.063) * 0.02
	for x: float in [-0.475, 0.475]:
		_obox(kit, Vector3(x, 1.22, -0.01), Vector3(0.465, 0.0, 0.0), along, up)
	for x: float in [-0.8, 0.8]:
		for z: float in [-0.25, 0.45]:
			_box(kit, Vector3(x - 0.06, 0.0, z - 0.06), Vector3(x + 0.06, 0.12, z + 0.06))
	return _commit(kit, 0.6)


## A steel cage of propane tanks, as outside a gas station or hardware store.
static func _propane_cage() -> ArrayMesh:
	var kit := _kit()
	_col(kit, Color(0.92, 0.92, 0.9))
	for x: float in [-0.35, 0.0, 0.35]:
		for y: float in [0.05, 0.95]:
			StreetProps._lathe(kit, [[0.0, y], [0.15, y], [0.15, y + 0.5], [0.08, y + 0.6], [0.0, y + 0.62]], 10)
	_col(kit, Color(0.2, 0.3, 0.55))
	for x: float in [-0.6, 0.6]:
		for z: float in [-0.4, 0.4]:
			_box(kit, Vector3(x - 0.025, 0.0, z - 0.025), Vector3(x + 0.025, 1.8, z + 0.025))
	_box(kit, Vector3(-0.6, 1.78, -0.4), Vector3(0.6, 1.82, 0.4))
	_box(kit, Vector3(-0.6, 0.88, -0.4), Vector3(0.6, 0.92, 0.4))
	for k in 13:
		var x := -0.6 + k * 0.1
		StreetProps._bar(kit, Vector3(x, 0.0, -0.4), Vector3(x, 1.8, -0.4), 0.008)
	_col(kit, Color(0.85, 0.15, 0.1))
	_box(kit, Vector3(-0.4, 1.4, -0.42), Vector3(0.4, 1.65, -0.41))
	return _commit(kit, 0.5)


## A white ice merchandiser with a blue band, front to -Z.
static func _ice_machine() -> ArrayMesh:
	var kit := _kit()
	_col(kit, Color(0.92, 0.93, 0.94))
	_box(kit, Vector3(-0.65, 0.0, -0.4), Vector3(0.65, 2.0, 0.4))
	_col(kit, HARBOUR)
	_box(kit, Vector3(-0.66, 1.5, -0.41), Vector3(0.66, 1.85, 0.41))
	_col(kit, Color(0.7, 0.72, 0.74))
	_box(kit, Vector3(-0.5, 0.25, -0.42), Vector3(0.5, 1.35, -0.4))
	return _commit(kit, 0.4)


## A green pad-mounted transformer on its concrete pad, louvres at the foot
## of the front doors and the utility's yellow warning label.
static func _transformer() -> ArrayMesh:
	var kit := _kit()
	_col(kit, CONCRETE)
	_box(kit, Vector3(-0.7, 0.0, -0.7), Vector3(0.7, 0.1, 0.7))
	var green := Color(0.3, 0.41, 0.33)
	_col(kit, green)
	_box(kit, Vector3(-0.6, 0.1, -0.55), Vector3(0.6, 1.1, 0.55))
	kit.quad(Vector3(-0.6, 1.1, -0.55), Vector3(0.6, 1.1, -0.55), Vector3(0.6, 1.15, 0.55), Vector3(-0.6, 1.15, 0.55), Vector3.UP)
	_col(kit, green.darkened(0.35))
	kit.quad(Vector3(-0.005, 0.15, -0.556), Vector3(0.005, 0.15, -0.556), Vector3(0.005, 1.05, -0.556), Vector3(-0.005, 1.05, -0.556), Vector3.FORWARD)
	for k in 3:
		var y := 0.2 + k * 0.06
		for x: float in [-0.45, 0.15]:
			kit.quad(Vector3(x, y, -0.556), Vector3(x + 0.3, y, -0.556), Vector3(x + 0.3, y + 0.025, -0.556), Vector3(x, y + 0.025, -0.556), Vector3.FORWARD)
	_col(kit, GOLD)
	kit.quad(Vector3(0.2, 0.8, -0.557), Vector3(0.42, 0.8, -0.557), Vector3(0.42, 0.95, -0.557), Vector3(0.2, 0.95, -0.557), Vector3.FORWARD)
	_col(kit, INK)
	kit.quad(Vector3(0.23, 0.88, -0.558), Vector3(0.39, 0.88, -0.558), Vector3(0.39, 0.92, -0.558), Vector3(0.23, 0.92, -0.558), Vector3.FORWARD)
	return _commit(kit, 0.6)


## A black rubber loading-dock bumper, set on a wall at dock height.
static func _loading_bumper() -> ArrayMesh:
	var kit := _kit()
	_col(kit, Color(0.06, 0.06, 0.06))
	_box(kit, Vector3(-0.13, 0.6, -0.1), Vector3(0.13, 1.2, 0.0))
	_col(kit, Color(0.85, 0.7, 0.1))
	_box(kit, Vector3(-0.3, 1.25, -0.02), Vector3(0.3, 1.35, 0.0))
	return _commit(kit, 0.8)


## A truck loading dock a trailer backs up to (DelayedLost's freight drops,
## data/edits.json "prop=loading_dock" with a "site"): a concrete platform
## at deck height with its safety edge, a steel leveller plate, two black
## rubber bumpers standing proud of the face (what the trailer's tail
## touches: DOCK_FACE in front of the middle), a wall behind with the
## roll-up door and its lamp, and two yellow lines painted out in front
## for backing between. Free-standing, so it reads as a dock in a lot as
## well as against a building.
const DOCK_HALF_W := 2.2
const DOCK_H := 1.25
const DOCK_FACE := 1.62 ## the bumpers' face, in front of the middle (m)
const DOCK_LINES := 18.0 ## how far out the guide lines run


static func _loading_dock(lines := true) -> ArrayMesh:
	var kit := _kit()
	var hw := DOCK_HALF_W
	# The platform, and its face weathered darker toward the ground.
	_col(kit, CONCRETE)
	_box(kit, Vector3(-hw, 0.0, -1.5), Vector3(hw, DOCK_H, 1.5))
	_col(kit, CONCRETE * 0.78)
	_box(kit, Vector3(-hw, 0.0, -1.505), Vector3(hw, 0.35, -1.5))
	# Safety edge along the front, and the leveller plate.
	_col(kit, GOLD)
	_box(kit, Vector3(-hw, DOCK_H - 0.06, -1.51), Vector3(hw, DOCK_H + 0.005, -1.38))
	_col(kit, Color(0.3, 0.31, 0.32))
	_box(kit, Vector3(-1.0, DOCK_H, -1.5), Vector3(1.0, DOCK_H + 0.02, -0.4))
	# Bumpers: thick black rubber, a step in at the middle of each.
	_col(kit, Color(0.05, 0.05, 0.05))
	for x: float in [-1.0, 1.0]:
		_box(kit, Vector3(x - 0.15, 0.75, -DOCK_FACE), Vector3(x + 0.15, 1.2, -1.5))
		_box(kit, Vector3(x - 0.18, 0.72, -1.53), Vector3(x + 0.18, 1.23, -1.5))
	# Black and yellow stripes down each end of the face.
	for x: float in [-hw + 0.25, hw - 0.25]:
		for k in 4:
			_col(kit, GOLD if k % 2 == 0 else INK)
			_box(kit, Vector3(x - 0.2, 0.15 + k * 0.25, -1.512), Vector3(x + 0.2, 0.4 + k * 0.25, -1.505))
	# The wall behind, the door in it and the lamp over the door.
	_col(kit, PAPER * 0.86)
	_box(kit, Vector3(-hw - 0.2, 0.0, 1.5), Vector3(hw + 0.2, 4.4, 1.7))
	_col(kit, Color(0.72, 0.73, 0.71))
	_box(kit, Vector3(-1.5, DOCK_H, 1.48), Vector3(1.5, 3.9, 1.5))
	_col(kit, Color(0.55, 0.56, 0.55))
	var y := DOCK_H + 0.3
	while y < 3.85:
		_box(kit, Vector3(-1.5, y, 1.475), Vector3(1.5, y + 0.025, 1.48))
		y += 0.3
	_col(kit, RED_CLAY)
	_box(kit, Vector3(-1.6, 3.9, 1.45), Vector3(1.6, 4.05, 1.5))
	_col(kit, IRON)
	_box(kit, Vector3(-0.2, 4.1, 1.2), Vector3(0.2, 4.2, 1.5))
	_col(kit, PAPER)
	_box(kit, Vector3(-0.15, 4.08, 1.22), Vector3(0.15, 4.1, 1.45))
	# The guide lines painted out in front (not in the shadow's stand-in).
	_col(kit, GOLD * 0.9)
	for x: float in ([-1.85, 1.85] if lines else []):
		kit.quad(Vector3(x - 0.06, 0.025, -DOCK_LINES), Vector3(x + 0.06, 0.025, -DOCK_LINES),
			Vector3(x + 0.06, 0.025, -1.55), Vector3(x - 0.06, 0.025, -1.55), Vector3.UP)
	return _commit(kit, 0.8)


## A bus shelter, open to the front (-Z): dark posts and glazing rails,
## glass back and ends with a frosted band at eye height, a flat roof
## with a fascia, and a wooden bench along the back.
static func _bus_shelter() -> ArrayMesh:
	var kit := _kit()
	_col(kit, Color(0.17, 0.17, 0.18))
	for x: float in [-1.5, 1.5]:
		for z: float in [-0.6, 0.65]:
			_box(kit, Vector3(x - 0.04, 0.0, z - 0.04), Vector3(x + 0.04, 2.4, z + 0.04))
	for y: float in [0.12, 2.28]:
		_box(kit, Vector3(-1.5, y - 0.03, 0.62), Vector3(1.5, y + 0.03, 0.68))
		for x: float in [-1.5, 1.5]:
			_box(kit, Vector3(x - 0.03, y - 0.03, -0.56), Vector3(x + 0.03, y + 0.03, 0.61))
	_box(kit, Vector3(-1.65, 2.4, -0.8), Vector3(1.65, 2.48, 0.75))
	_box(kit, Vector3(-1.66, 2.36, -0.83), Vector3(1.66, 2.52, -0.77))
	for x: float in [-0.8, 0.8]:
		_box(kit, Vector3(x - 0.03, 0.4, 0.38), Vector3(x + 0.03, 0.44, 0.62))
		_box(kit, Vector3(x - 0.03, 0.0, 0.52), Vector3(x + 0.03, 0.4, 0.58))
	_col(kit, STAIN)
	_box(kit, Vector3(-1.0, 0.44, 0.36), Vector3(1.0, 0.48, 0.6))
	_shelter_frame = _commit(kit, 0.4)
	var mesh := _commit(kit, 0.4)
	# The glass: the cars' shared glass material, which reads its vertex
	# colours as sRGB (alpha is how clear it is).
	var glass := MeshKit.new()
	glass.use_color = true
	glass.color = Color(0.72, 0.8, 0.82, 0.22)
	_box(glass, Vector3(-1.46, 0.15, 0.64), Vector3(1.46, 2.25, 0.66))
	for x: float in [-1.5, 1.5]:
		_box(glass, Vector3(x - 0.01, 0.15, -0.55), Vector3(x + 0.01, 2.25, 0.6))
	glass.color = Color(0.93, 0.94, 0.94, 0.55)
	_box(glass, Vector3(-1.46, 1.38, 0.637), Vector3(1.46, 1.46, 0.663))
	for x: float in [-1.5, 1.5]:
		_box(glass, Vector3(x - 0.013, 1.38, -0.55), Vector3(x + 0.013, 1.46, 0.6))
	glass.commit(mesh, CarBuilder.material("glass"))
	return mesh


## A row of five inverted-U bike hoops along local X.
static func _bike_rack() -> ArrayMesh:
	var kit := _kit()
	_col(kit, Color(0.55, 0.57, 0.58))
	for k in 5:
		var x := -1.0 + k * 0.5
		StreetProps._bar(kit, Vector3(x, 0.0, 0.3), Vector3(x, 0.55, 0.3), 0.025)
		StreetProps._bar(kit, Vector3(x, 0.0, -0.3), Vector3(x, 0.55, -0.3), 0.025)
		for j in 8:
			var a0 := PI * j / 8.0
			var a1 := PI * (j + 1) / 8.0
			StreetProps._bar(kit, Vector3(x, 0.55 + sin(a0) * 0.3, cos(a0) * 0.3), Vector3(x, 0.55 + sin(a1) * 0.3, cos(a1) * 0.3), 0.025)
	return _commit(kit, 0.35)


## A newspaper vending box on its pedestal: a blue cabinet under a hood,
## the window in its frame showing the day's front page, the coin box and
## the door's handle.
static func _newspaper_box() -> ArrayMesh:
	var kit := _kit()
	_col(kit, IRON)
	_box(kit, Vector3(-0.04, 0.0, -0.04), Vector3(0.04, 0.32, 0.04))
	_box(kit, Vector3(-0.2, 0.0, -0.16), Vector3(0.2, 0.03, 0.16))
	_col(kit, HARBOUR)
	_box(kit, Vector3(-0.25, 0.32, -0.22), Vector3(0.25, 1.02, 0.22))
	_col(kit, HARBOUR.darkened(0.25))
	_box(kit, Vector3(-0.27, 1.02, -0.25), Vector3(0.27, 1.07, 0.24))
	_box(kit, Vector3(-0.21, 0.56, -0.235), Vector3(0.21, 0.98, -0.22))
	_col(kit, Color(0.84, 0.83, 0.79))
	_box(kit, Vector3(-0.18, 0.59, -0.24), Vector3(0.18, 0.95, -0.235))
	_col(kit, INK)
	kit.quad(Vector3(-0.15, 0.89, -0.241), Vector3(0.15, 0.89, -0.241), Vector3(0.15, 0.92, -0.241), Vector3(-0.15, 0.92, -0.241), Vector3.FORWARD)
	_col(kit, Color(0.45, 0.46, 0.46))
	for y: float in [0.82, 0.78, 0.74]:
		kit.quad(Vector3(-0.15, y, -0.241), Vector3(0.12, y, -0.241), Vector3(0.12, y + 0.012, -0.241), Vector3(-0.15, y + 0.012, -0.241), Vector3.FORWARD)
	_col(kit, GALV)
	_box(kit, Vector3(0.08, 0.44, -0.25), Vector3(0.2, 0.52, -0.22))
	_box(kit, Vector3(-0.1, 0.5, -0.25), Vector3(0.02, 0.52, -0.235))
	return _commit(kit, 0.4)


## A community mailbox: a grey bank of locked boxes on a pedestal.
static func _community_mailbox() -> ArrayMesh:
	# A Canada Post bank, as every one on the Island has been since the
	# 2015 switch: three grey modules side by side on a concrete pad, a red
	# band across the top, the little doors flat on the front (cheap repeats).
	var kit := _kit()
	_col(kit, Color(0.66, 0.65, 0.62))
	_box(kit, Vector3(-1.35, 0.0, -0.6), Vector3(1.35, 0.1, 0.5))
	for m in 3:
		var x0 := -1.2 + m * 0.8
		_col(kit, Color(0.35, 0.36, 0.38))
		_box(kit, Vector3(x0 + 0.1, 0.1, -0.2), Vector3(x0 + 0.7, 0.45, 0.2))
		_col(kit, Color(0.79, 0.8, 0.8))
		_box(kit, Vector3(x0, 0.45, -0.3), Vector3(x0 + 0.78, 1.6, 0.3))
		_col(kit, Color(0.62, 0.64, 0.65))
		for r in 4:
			for c in 3:
				var x := x0 + 0.06 + c * 0.24
				var y := 0.55 + r * 0.25
				kit.quad(Vector3(x, y, -0.302), Vector3(x + 0.2, y, -0.302), Vector3(x + 0.2, y + 0.21, -0.302), Vector3(x, y + 0.21, -0.302), Vector3(0, 0, -1))
		_col(kit, MAIL_RED)
		_box(kit, Vector3(x0 - 0.005, 1.6, -0.31), Vector3(x0 + 0.785, 1.7, 0.31))
	return _commit(kit, 0.45)


## A rural-style mailbox on a wooden post, door to the front.
static func _mailbox() -> ArrayMesh:
	var kit := _kit()
	_col(kit, Color(0.42, 0.33, 0.24))
	_box(kit, Vector3(-0.05, 0.0, -0.05), Vector3(0.05, 1.05, 0.05))
	_col(kit, Color(0.1, 0.1, 0.1))
	_box(kit, Vector3(-0.12, 1.05, -0.25), Vector3(0.12, 1.25, 0.25))
	StreetProps._lathe(kit, [[0.0, 1.25], [0.12, 1.25], [0.0, 1.32]], 8)
	_col(kit, Color(0.75, 0.1, 0.08))
	_box(kit, Vector3(0.12, 1.15, 0.05), Vector3(0.14, 1.4, 0.09))
	return _commit(kit, 0.5)


## A gas pump on its concrete island, faces to the front and back.
static func _gas_pump() -> ArrayMesh:
	var kit := _kit()
	_col(kit, Color(0.7, 0.7, 0.68))
	_box(kit, Vector3(-0.6, 0.0, -0.4), Vector3(0.6, 0.18, 0.4))
	_col(kit, Color(0.93, 0.93, 0.93))
	_box(kit, Vector3(-0.45, 0.18, -0.25), Vector3(0.45, 1.85, 0.25))
	_col(kit, MAIL_RED)
	_box(kit, Vector3(-0.46, 1.6, -0.26), Vector3(0.46, 1.9, 0.26))
	_col(kit, Color(0.1, 0.1, 0.12))
	for z: float in [-0.26, 0.255]:
		_box(kit, Vector3(-0.25, 1.15, z), Vector3(0.25, 1.45, z + 0.005))
		_box(kit, Vector3(-0.38, 0.55, z), Vector3(-0.3, 0.95, z + 0.005))
		_box(kit, Vector3(0.3, 0.55, z), Vector3(0.38, 0.95, z + 0.005))
	return _commit(kit, 0.45)


## An electric car charger: a slim white post with a green band.
static func _ev_charger() -> ArrayMesh:
	var kit := _kit()
	_col(kit, Color(0.6, 0.6, 0.58))
	_box(kit, Vector3(-0.3, 0.0, -0.25), Vector3(0.3, 0.1, 0.25))
	_col(kit, Color(0.94, 0.94, 0.94))
	_box(kit, Vector3(-0.2, 0.1, -0.15), Vector3(0.2, 1.6, 0.15))
	_col(kit, Color(0.31, 0.541, 0.227))
	_box(kit, Vector3(-0.205, 1.3, -0.155), Vector3(0.205, 1.4, 0.155))
	_col(kit, Color(0.08, 0.08, 0.08))
	_box(kit, Vector3(-0.12, 0.9, -0.16), Vector3(0.12, 1.15, -0.15))
	_box(kit, Vector3(0.2, 0.7, -0.05), Vector3(0.26, 0.85, 0.05))
	return _commit(kit, 0.4)


## A free-standing ATM with a lit screen to the front.
static func _atm(mats: Materials) -> ArrayMesh:
	var kit := _kit()
	_col(kit, Color(0.35, 0.37, 0.4))
	_box(kit, Vector3(-0.4, 0.0, -0.35), Vector3(0.4, 1.75, 0.35))
	_col(kit, HARBOUR)
	_box(kit, Vector3(-0.42, 1.75, -0.37), Vector3(0.42, 1.95, 0.37))
	_col(kit, Color(0.2, 0.2, 0.22))
	_box(kit, Vector3(-0.3, 0.95, -0.45), Vector3(0.3, 1.05, -0.35))
	var mesh := _commit(kit, 0.4)
	var lit := MeshKit.new()
	lit.quad(Vector3(-0.22, 1.2, -0.355), Vector3(0.22, 1.2, -0.355), Vector3(0.22, 1.5, -0.355), Vector3(-0.22, 1.5, -0.355), Vector3(0, 0, -1))
	lit.commit(mesh, mats.glow(Color(0.5, 0.8, 1.0), 0.8))
	return mesh


## A shopping-cart corral: two rails along local X, open at both ends.
static func _cart_corral() -> ArrayMesh:
	var kit := _kit()
	_col(kit, Color(0.6, 0.62, 0.62))
	for z: float in [-0.65, 0.65]:
		for y: float in [0.45, 1.05]:
			StreetProps._bar(kit, Vector3(-2.0, y, z), Vector3(2.0, y, z), 0.025)
		for x: float in [-2.0, 0.0, 2.0]:
			StreetProps._bar(kit, Vector3(x, 0.0, z), Vector3(x, 1.1, z), 0.03)
	StreetProps._bar(kit, Vector3(-2.0, 1.1, -0.65), Vector3(-2.0, 1.1, 0.65), 0.03)
	_col(kit, HARBOUR)
	_box(kit, Vector3(-2.05, 1.15, -0.4), Vector3(-1.95, 1.6, 0.4))
	return _commit(kit, 0.4)


## A parking-lot light: a tall galvanised pole on a concrete base with two
## dark bronze shoebox heads.
static func _lot_light(mats: Materials) -> ArrayMesh:
	var kit := _kit()
	_col(kit, CONCRETE)
	_cyl(kit, 0.3, 0.0, 0.7, 10)
	_col(kit, GALV.darkened(0.15))
	StreetProps._lathe(kit, [[0.0, 0.7], [0.1, 0.7], [0.07, 9.0], [0.0, 9.0]], 8)
	_col(kit, Color(0.22, 0.21, 0.2))
	for s: float in [-1.0, 1.0]:
		_box(kit, Vector3(minf(0.0, s * 0.9), 8.85, -0.05), Vector3(maxf(0.0, s * 0.9), 8.95, 0.05))
		_box(kit, Vector3(s * 0.9 - 0.35, 8.8, -0.25), Vector3(s * 0.9 + 0.35, 9.0, 0.25))
	var mesh := _commit(kit, 0.5)
	var lit := MeshKit.new()
	for s: float in [-1.0, 1.0]:
		lit.quad(Vector3(s * 0.9 - 0.3, 8.79, -0.2), Vector3(s * 0.9 + 0.3, 8.79, -0.2), Vector3(s * 0.9 + 0.3, 8.79, 0.2), Vector3(s * 0.9 - 0.3, 8.79, 0.2), Vector3.DOWN)
	lit.commit(mesh, mats.glow(Color(1.0, 0.95, 0.85), 1.2))
	return mesh


## A small play structure: a deck on four posts, a roof, a ladder at the
## back and a yellow slide down to the front.
static func _playground() -> ArrayMesh:
	var kit := _kit()
	_col(kit, PLATE_GREEN)
	for x: float in [-0.75, 0.75]:
		for z: float in [-0.75, 0.75]:
			_box(kit, Vector3(x - 0.05, 0.0, z - 0.05), Vector3(x + 0.05, 2.6, z + 0.05))
	_col(kit, WEATHERED)
	_box(kit, Vector3(-0.8, 1.2, -0.8), Vector3(0.8, 1.28, 0.8))
	_col(kit, RED_CLAY)
	for k in 4:
		var a := Vector3(-0.9, 2.6, -0.9).rotated(Vector3.UP, k * PI / 2.0)
		var b := Vector3(-0.9, 2.6, -0.9).rotated(Vector3.UP, (k + 1) * PI / 2.0)
		var n := ((a + b) * 0.5 * Vector3(1, 0, 1)).normalized() + Vector3.UP
		kit.tri(a, b, Vector3(0, 3.2, 0), n.normalized())
	_col(kit, GOLD)
	var s0 := Vector3(0, 1.28, -0.8)
	var s1 := Vector3(0, 0.25, -2.6)
	kit.quad(s0 + Vector3(-0.25, 0, 0), s0 + Vector3(0.25, 0, 0), s1 + Vector3(0.25, 0, 0), s1 + Vector3(-0.25, 0, 0), Vector3(0, 0.87, -0.5))
	for x: float in [-0.25, 0.25]:
		kit.quad(s0 + Vector3(x, 0, 0), s1 + Vector3(x, 0, 0), s1 + Vector3(x, 0.15, 0), s0 + Vector3(x, 0.15, 0), Vector3(signf(x), 0, 0))
	_col(kit, PLATE_GREEN)
	for k in 5:
		var y := 0.25 + k * 0.24
		_box(kit, Vector3(-0.3, y, 0.78), Vector3(0.3, y + 0.04, 0.84))
	return _commit(kit, 0.5)


## A swing set: two A-frames joined by a top bar along local X, two seats.
static func _swing_set() -> ArrayMesh:
	var kit := _kit()
	_col(kit, PLATE_GREEN)
	for x: float in [-1.8, 1.8]:
		for z: float in [-0.8, 0.8]:
			StreetProps._bar(kit, Vector3(x, 0.0, z), Vector3(x, 2.4, 0.0), 0.04)
	StreetProps._bar(kit, Vector3(-1.8, 2.4, 0.0), Vector3(1.8, 2.4, 0.0), 0.045)
	for x: float in [-0.7, 0.7]:
		_col(kit, Color(0.3, 0.3, 0.3))
		for dx: float in [-0.2, 0.2]:
			StreetProps._bar(kit, Vector3(x + dx, 2.4, 0.0), Vector3(x + dx, 0.5, 0.0), 0.008)
		_col(kit, Color(0.08, 0.08, 0.08))
		_box(kit, Vector3(x - 0.24, 0.47, -0.1), Vector3(x + 0.24, 0.52, 0.1))
	return _commit(kit, 0.5)


## A flagpole: a white pole with its ball on a concrete base, the Maple Leaf
## flying to local +X (red bands, the white square, the leaf on both faces).
static func _flagpole() -> ArrayMesh:
	var kit := _kit()
	_col(kit, CONCRETE)
	_cyl(kit, 0.3, 0.0, 0.15, 10)
	_col(kit, Color(0.92, 0.92, 0.9))
	StreetProps._lathe(kit, [[0.0, 0.15], [0.07, 0.15], [0.035, 9.0], [0.06, 9.05], [0.0, 9.12]], 8)
	_col(kit, FLAG_RED)
	_box(kit, Vector3(0.05, 7.85, -0.01), Vector3(0.55, 8.85, 0.01))
	_box(kit, Vector3(1.55, 7.85, -0.01), Vector3(2.05, 8.85, 0.01))
	_col(kit, PAPER)
	_box(kit, Vector3(0.55, 7.85, -0.01), Vector3(1.55, 8.85, 0.01))
	_col(kit, FLAG_RED)
	_maple_leaf(kit, Vector3(1.05, 8.33, 0.0), 0.8, 0.0105)
	return _commit(kit, 0.6)


## A backyard fire pit: a ring of rounded fieldstones, grey granite and
## Island sandstone, round a bed of ash with two charred logs.
static func _fire_pit() -> ArrayMesh:
	var kit := _kit()
	_col(kit, Color(0.22, 0.21, 0.2))
	_cyl(kit, 0.47, 0.0, 0.04, 12)
	_col(kit, Color(0.13, 0.1, 0.08))
	StreetProps._bar(kit, Vector3(-0.28, 0.08, -0.1), Vector3(0.25, 0.06, 0.12), 0.045)
	StreetProps._bar(kit, Vector3(-0.15, 0.07, 0.22), Vector3(0.18, 0.09, -0.24), 0.04)
	var tones := [Color(0.52, 0.5, 0.47), Color(0.5, 0.37, 0.31), Color(0.44, 0.43, 0.41)]
	for k in 11:
		var a := TAU * k / 11.0
		_col(kit, tones[(k * 2) % 3])
		var start := kit.verts.size()
		StreetProps._lathe(kit, [[0.0, 0.0], [0.13, 0.0], [0.14, 0.07], [0.11, 0.15], [0.05, 0.19], [0.0, 0.2]], 6)
		var shape := Basis(Vector3.UP, a + 0.4 * k).scaled(Vector3(1.0 + 0.15 * (k % 3), 0.85 + 0.12 * ((k * 2) % 3), 0.85))
		_turn_part(kit, start, shape, Vector3(cos(a) * 0.57, 0.0, sin(a) * 0.57))
	return _commit(kit, 0.9)


## A small garden shed with a gable roof, door to the front: barn red
## with white corner boards, door trim and a window on the side, the
## Island's usual (CBC photos after Fiona: red sheds with white trim
## behind every other house).
static func _shed() -> ArrayMesh:
	var kit := _kit()
	_col(kit, BARN)
	_box(kit, Vector3(-1.2, 0.0, -1.0), Vector3(1.2, 2.0, 1.0))
	for z: float in [-1.0, 1.0]:
		kit.tri(Vector3(-1.2, 2.0, z), Vector3(1.2, 2.0, z), Vector3(0.0, 2.7, z), Vector3(0, 0, signf(z)))
	_col(kit, Color(0.3, 0.29, 0.28))
	for s: float in [-1.0, 1.0]:
		var n := Vector3(s * 0.7, 1.2, 0.0).normalized()
		kit.quad(Vector3(s * 1.35, 1.92, -1.1), Vector3(0.0, 2.75, -1.1), Vector3(0.0, 2.75, 1.1), Vector3(s * 1.35, 1.92, 1.1), n)
	_col(kit, PAPER)
	for x: float in [-1.2, 1.2]:
		for z: float in [-1.0, 1.0]:
			_box(kit, Vector3(x - 0.06, 0.0, z - 0.06), Vector3(x + 0.06, 2.0, z + 0.06))
	_box(kit, Vector3(-0.55, 0.0, -1.03), Vector3(0.55, 1.95, -1.01))
	_box(kit, Vector3(1.2, 0.95, -0.38), Vector3(1.23, 1.6, 0.38))
	_col(kit, BARN)
	_box(kit, Vector3(-0.45, 0.0, -1.04), Vector3(0.45, 1.85, -1.03))
	_col(kit, Color(0.16, 0.19, 0.21))
	_box(kit, Vector3(1.23, 1.01, -0.32), Vector3(1.235, 1.54, 0.32))
	_col(kit, PAPER)
	StreetProps._bar(kit, Vector3(-0.42, 0.1, -1.05), Vector3(0.42, 1.8, -1.05), 0.03)
	StreetProps._bar(kit, Vector3(0.42, 0.1, -1.05), Vector3(-0.42, 1.8, -1.05), 0.03)
	_box(kit, Vector3(1.235, 1.26, -0.32), Vector3(1.245, 1.29, 0.32))
	_box(kit, Vector3(1.235, 1.01, -0.015), Vector3(1.245, 1.54, 0.015))
	return _commit(kit, 0.8)


## A round backyard trampoline: black mat, green pad, legs.
static func _trampoline() -> ArrayMesh:
	var kit := _kit()
	_col(kit, Color(0.4, 0.42, 0.44))
	for k in 6:
		var a := TAU * k / 6.0
		var c := Vector3(cos(a) * 1.7, 0.0, sin(a) * 1.7)
		StreetProps._bar(kit, c, c + Vector3(0, 0.9, 0), 0.03)
	_col(kit, Color(0.1, 0.1, 0.1))
	_cyl(kit, 1.5, 0.86, 0.88, 20)
	_col(kit, Color(0.2, 0.45, 0.33))
	StreetProps._lathe(kit, [[1.5, 0.88], [1.82, 0.88], [1.82, 0.95], [1.5, 0.95]], 20)
	return _commit(kit, 0.7)


## An Adirondack chair facing the front, in the red of the park chairs:
## slatted seat sloping back on its side stringers, five back slats
## fanning out, wide flat arms on the front legs.
static func _lawn_chair() -> ArrayMesh:
	var kit := _kit()
	_col(kit, RED_CLAY)
	for x: float in [-0.3, 0.3]:
		_plank(kit, Vector3(x, 0.36, -0.42), Vector3(x, 0.04, 0.46), Vector3.RIGHT, 0.035, 0.09)
		var lx := x * 1.1
		_box(kit, Vector3(lx - 0.025, 0.0, -0.42), Vector3(lx + 0.025, 0.6, -0.34))
		_box(kit, Vector3(x * 1.2 - 0.07, 0.6, -0.45), Vector3(x * 1.2 + 0.07, 0.625, 0.32))
	for k in 5:
		var z := -0.4 + k * 0.11
		var y := 0.4 - (z + 0.4) * 0.17
		_box(kit, Vector3(-0.3, y, z), Vector3(0.3, y + 0.025, z + 0.085))
	var lean := Vector3(0.0, 0.906, 0.423)
	var behind := Vector3(0.0, -0.423, 0.906)
	for k in 5:
		var f := float(k - 2) / 2.0
		var foot := Vector3(f * 0.2, 0.3, 0.22)
		var top := foot + lean * (0.8 - absf(f) * 0.1) + Vector3(f * 0.06, 0.0, 0.0)
		_plank(kit, foot, top, Vector3.RIGHT, 0.085, 0.02)
	_obox(kit, Vector3(0.0, 0.3, 0.22) + lean * 0.34 + behind * 0.025, Vector3(0.3, 0.0, 0.0), lean * 0.03, behind * 0.012)
	return _commit(kit, 0.7)


# --- yards, parks, pitches, patios and cemeteries (TownDressing places most of these) ---

static func _yard_and_park_props() -> void:
	_meshes["waste_carts"] = _waste_carts()
	_shape("waste_carts", Vector3(0.3, 0.55, 0.38), 0.55)
	_meshes["compost_cart"] = _waste_carts(true)
	_shape("compost_cart", Vector3(0.3, 0.55, 0.38), 0.55)
	_meshes["patio_set"] = _patio(true)
	_shape("patio_set", Vector3(0.5, 0.37, 0.5), 0.37)
	_meshes["patio_table"] = _patio(false)
	_shape("patio_table", Vector3(0.5, 0.37, 0.5), 0.37)
	_meshes["plaza_table"] = _plaza_table()
	_shape("plaza_table", Vector3(0.55, 0.38, 0.55), 0.38)
	_meshes["soccer_goal"] = _soccer_goal()
	_shape("soccer_goal", Vector3(0.06, 1.05, 0.06), 1.05, -3.2)
	_shape("soccer_goal", Vector3(0.06, 1.05, 0.06), 1.05, 3.2)
	_meshes["basketball_hoop"] = _basketball_hoop()
	_shape("basketball_hoop", Vector3(0.1, 1.6, 0.1), 1.6, 0.0, 0.9)
	_meshes["tennis_net"] = _tennis_net()
	_shape("tennis_net", Vector3(6.4, 0.5, 0.05), 0.5)
	_meshes["headstone"] = _headstone(Color(0.55, 0.55, 0.54), false)
	_meshes["headstone_dark"] = _headstone(Color(0.17, 0.17, 0.18), false)
	_meshes["marble_tablet"] = _headstone(Color(0.78, 0.77, 0.73), true)
	for k: String in ["headstone", "headstone_dark", "marble_tablet"]:
		_shape(k, Vector3(0.32, 0.4, 0.1), 0.4)
	_meshes["iron_arch"] = _iron_arch(Materials.get_shared())
	for x: float in [-ARCH_HALF, ARCH_HALF]:
		_shape("iron_arch", Vector3(0.32, 1.1, 0.32), 1.1, x)
	_meshes["sandwich_board"] = sandwich_board()
	_shape("sandwich_board", Vector3(0.32, 0.5, 0.3), 0.5)
	_meshes["flowers"] = _flowers()
	_meshes["pallet_stack"] = _pallet_stack()
	_meshes["sailboat"] = _sailboat()
	_shape("sailboat", Vector3(1.4, 0.8, 4.5), 0.5)
	_meshes["motorboat"] = _motorboat()
	_shape("motorboat", Vector3(1.3, 1.0, 4.0), 0.7)
	_meshes["lobster_boat"] = _lobster_boat()
	_shape("lobster_boat", Vector3(2.0, 1.2, 6.0), 0.8)
	_meshes["lobster_traps"] = _lobster_traps()
	_meshes["stratford_sign"] = _stratford_sign()
	_shape("stratford_sign", Vector3(2.6, 0.8, 0.45), 0.8)
	_meshes["red_portal"] = _red_portal()
	for x: float in [-2.5, 2.5]:
		_shape("red_portal", Vector3(0.15, 3.0, 1.5), 3.0, x, 0.0)
	_shape("lobster_traps", Vector3(0.65, 0.8, 0.65), 0.8)
	_shape("pallet_stack", Vector3(0.6, 0.55, 0.5), 0.55)
	_meshes["swan_lamp"] = _swan_lamp(Materials.get_shared())
	_shape("swan_lamp", Vector3(0.1, 1.9, 0.1), 1.9)
	# The woods (TownDressing._woods): undergrowth, ferns, what Fiona
	# blew down, and the city's replanting. Only the fallen trees are solid.
	_meshes["shrub"] = _shrub()
	_meshes["fern"] = _fern()
	_meshes["fallen_tree"] = _fallen_tree()
	_shape("fallen_tree", Vector3(0.2, 0.2, 3.6), 0.18, 0.0, -0.4)
	_shape("fallen_tree", Vector3(1.0, 0.85, 0.22), 0.65, 0.0, 3.55)
	_meshes["sapling"] = _sapling()
	# A mud run's course (data/activities.json "mud_runs", the map edits).
	_meshes["log_crossing"] = _log_crossing()
	for z: float in LOG_ROWS:
		_log_shape("log_crossing", 0.18, 5.6, Vector3(0.0, 0.18 * 0.55, z))
	_meshes["log_pile"] = _log_pile()
	_shape("log_pile", Vector3(2.1, 0.55, 0.75), 0.55)
	_meshes["trail_stake"] = _trail_stake()


## Waste Watch at the end of the driveway: the black cart (waste) or, with
## `compost`, the green one, lid shut, handles to the back. Pickup is
## weekly and alternates, so a whole neighbourhood has the same colour out
## (TownDressing._cart_week): drive across town and the street goes from
## black to green. A car knocks one flying (Breakaway "cart").
static func _waste_carts(compost := false) -> ArrayMesh:
	var kit := _kit()
	_col(kit, Color(0.18, 0.42, 0.2) if compost else Color(0.07, 0.07, 0.08))
	_box(kit, Vector3(-0.29, 0.06, -0.36), Vector3(0.29, 1.0, 0.34))
	_box(kit, Vector3(-0.31, 1.0, -0.4), Vector3(0.31, 1.06, 0.37))
	_box(kit, Vector3(-0.27, 0.98, 0.34), Vector3(0.27, 1.02, 0.42))
	_col(kit, Color(0.05, 0.05, 0.05))
	for sx: float in [-0.25, 0.25]:
		_box(kit, Vector3(sx - 0.04, 0.0, 0.22), Vector3(sx + 0.04, 0.16, 0.38))
	return _commit(kit, 0.6)


## A café table on a pedestal with four chairs, and with `umbrella` a
## cream market umbrella over it on a pole.
static func _patio(umbrella: bool) -> ArrayMesh:
	var kit := _kit()
	_col(kit, Color(0.12, 0.12, 0.12))
	_cyl(kit, 0.04, 0.0, 0.72, 6)
	_cyl(kit, 0.25, 0.0, 0.03, 8)
	_cyl(kit, 0.42, 0.72, 0.75, 12)
	for k in 4:
		var a := TAU * k / 4.0 + PI / 4.0
		var c := Vector3(cos(a), 0.0, sin(a)) * 0.72
		var back := Vector3(cos(a), 0.0, sin(a)) * 0.2
		var side := Vector3(-sin(a), 0.0, cos(a)) * 0.2
		_col(kit, Color(0.12, 0.12, 0.12))
		for corner: Vector3 in [back + side, back - side, -back + side, -back - side]:
			StreetProps._bar(kit, c + corner, c + corner + Vector3.UP * 0.45, 0.015)
		_col(kit, Color(0.22, 0.22, 0.22))
		kit.quad(c - back - side + Vector3.UP * 0.45, c - back + side + Vector3.UP * 0.45, c + back + side + Vector3.UP * 0.45, c + back - side + Vector3.UP * 0.45, Vector3.UP)
		kit.quad(c + back - side + Vector3.UP * 0.45, c + back + side + Vector3.UP * 0.45, c + back * 1.1 + side + Vector3.UP * 0.85, c + back * 1.1 - side + Vector3.UP * 0.85, -back.normalized())
	if umbrella:
		_col(kit, Color(0.85, 0.85, 0.82))
		_cyl(kit, 0.02, 0.75, 2.35, 6)
		_col(kit, Color(0.9, 0.86, 0.74))
		for k in 8:
			var a0 := TAU * k / 8.0
			var a1 := TAU * (k + 1) / 8.0
			var p0 := Vector3(cos(a0), 0.0, sin(a0)) * 1.25 + Vector3.UP * 1.95
			var p1 := Vector3(cos(a1), 0.0, sin(a1)) * 1.25 + Vector3.UP * 1.95
			var top := Vector3.UP * 2.35
			var nn := (p0 - top).cross(p1 - top).normalized()
			if nn.y < 0.0:
				nn = -nn
			kit.tri(p0, top, p1, nn)
			kit.tri(p1, top, p0, -nn)
	return _commit(kit, 0.7)


## A plaza's table as on Peake's Wharf (CBC, 2021): a round top of
## weathered planks on a white steel frame, and four round stools on arms
## off the same frame, all of a piece, bolted to the pavers.
static func _plaza_table() -> ArrayMesh:
	var kit := _kit()
	var white := Color(0.9, 0.9, 0.88)
	_col(kit, white)
	_cyl(kit, 0.05, 0.0, 0.7, 8)
	for k in 4:
		var a := TAU * k / 4.0 + PI / 4.0
		var d := Vector3(cos(a), 0.0, sin(a))
		_col(kit, white)
		# The arm out along the ground and up to the stool.
		StreetProps._bar(kit, d * 0.05 + Vector3.UP * 0.12, d * 0.66 + Vector3.UP * 0.12, 0.022)
		StreetProps._bar(kit, d * 0.66 + Vector3.UP * 0.12, d * 0.72 + Vector3.UP * 0.42, 0.022)
		_cyl_at(kit, d * 0.72 + Vector3.UP * 0.42, 0.17, 0.04)
	_col(kit, Color(0.42, 0.38, 0.33))
	_cyl(kit, 0.5, 0.7, 0.75, 12)
	_col(kit, white)
	_cyl(kit, 0.52, 0.67, 0.7, 12)
	return _commit(kit, 0.75)


## A white soccer goal, mouth to the front: posts, crossbar and the frame
## the net hangs from (the net itself is too fine to draw).
static func _soccer_goal() -> ArrayMesh:
	var kit := _kit()
	_col(kit, Color(0.93, 0.93, 0.92))
	for x: float in [-3.2, 3.2]:
		StreetProps._bar(kit, Vector3(x, 0.0, 0.0), Vector3(x, 2.15, 0.0), 0.06)
		StreetProps._bar(kit, Vector3(x, 2.1, 0.0), Vector3(x, 0.0, 1.6), 0.025)
		StreetProps._bar(kit, Vector3(x, 0.03, 0.0), Vector3(x, 0.03, 1.6), 0.025)
	StreetProps._bar(kit, Vector3(-3.25, 2.12, 0.0), Vector3(3.25, 2.12, 0.0), 0.06)
	StreetProps._bar(kit, Vector3(-3.2, 0.03, 1.6), Vector3(3.2, 0.03, 1.6), 0.025)
	_col(kit, Color(0.8, 0.8, 0.8))
	for k in 9:
		var x := -3.2 + k * 0.8
		StreetProps._bar(kit, Vector3(x, 2.1, 0.0), Vector3(x, 0.03, 1.6), 0.006)
	return _commit(kit, 0.6)


## A park basketball hoop: a steel pole set back behind the baseline with
## an arm out to a white backboard and an orange rim, facing the court.
static func _basketball_hoop() -> ArrayMesh:
	var kit := _kit()
	_col(kit, Color(0.3, 0.32, 0.33))
	StreetProps._bar(kit, Vector3(0, 0, 0.9), Vector3(0, 3.35, 0.9), 0.06)
	StreetProps._bar(kit, Vector3(0, 3.3, 0.9), Vector3(0, 3.3, 0.05), 0.05)
	_col(kit, Color(0.93, 0.93, 0.92))
	_box(kit, Vector3(-0.9, 2.9, -0.02), Vector3(0.9, 3.95, 0.02))
	_col(kit, Color(0.1, 0.1, 0.1))
	_box(kit, Vector3(-0.3, 3.05, -0.03), Vector3(0.3, 3.5, -0.021))
	_col(kit, Color(0.9, 0.4, 0.08))
	for k in 10:
		var a0 := TAU * k / 10.0
		var a1 := TAU * (k + 1) / 10.0
		var c := Vector3(0, 3.05, -0.25)
		StreetProps._bar(kit, c + Vector3(cos(a0), 0, sin(a0)) * 0.23, c + Vector3(cos(a1), 0, sin(a1)) * 0.23, 0.012)
	return _commit(kit, 0.5)


## A tennis net across a court along local X: two green posts, the dark net
## (both faces) and its white tape.
static func _tennis_net() -> ArrayMesh:
	var kit := _kit()
	_col(kit, Color(0.12, 0.3, 0.18))
	for x: float in [-6.4, 6.4]:
		var start := kit.verts.size()
		_cyl(kit, 0.04, 0.0, 1.07, 6)
		_shift(kit, start, Vector3(x, 0, 0))
	_col(kit, Color(0.1, 0.1, 0.1))
	kit.quad(Vector3(-6.35, 0.05, 0), Vector3(6.35, 0.05, 0), Vector3(6.35, 0.93, 0), Vector3(-6.35, 0.93, 0), Vector3(0, 0, 1))
	kit.quad(Vector3(6.35, 0.05, 0), Vector3(-6.35, 0.05, 0), Vector3(-6.35, 0.93, 0), Vector3(6.35, 0.93, 0), Vector3(0, 0, -1))
	_col(kit, Color(0.95, 0.95, 0.94))
	_box(kit, Vector3(-6.35, 0.93, -0.02), Vector3(6.35, 1.0, 0.02))
	return _commit(kit, 0.8)


## A headstone, inscription to the front: a granite slab with a rounded
## top on a low base, or (`tablet`) an old thin marble tablet, taller and
## plain. Scaled per stone where it's placed.
static func _headstone(c: Color, tablet: bool) -> ArrayMesh:
	var kit := _kit()
	_col(kit, c)
	if tablet:
		_box(kit, Vector3(-0.24, -0.1, -0.035), Vector3(0.24, 0.72, 0.035))
		kit.quad(Vector3(-0.24, 0.72, -0.035), Vector3(0.24, 0.72, -0.035), Vector3(0.12, 0.8, -0.035), Vector3(-0.12, 0.8, -0.035), Vector3(0, 0, -1))
		kit.quad(Vector3(0.24, 0.72, 0.035), Vector3(-0.24, 0.72, 0.035), Vector3(-0.12, 0.8, 0.035), Vector3(0.12, 0.8, 0.035), Vector3(0, 0, 1))
		kit.quad(Vector3(-0.12, 0.8, -0.035), Vector3(0.12, 0.8, -0.035), Vector3(0.12, 0.8, 0.035), Vector3(-0.12, 0.8, 0.035), Vector3.UP)
		return _commit(kit, 0.8)
	_box(kit, Vector3(-0.36, -0.1, -0.13), Vector3(0.36, 0.1, 0.13))
	_box(kit, Vector3(-0.3, 0.1, -0.08), Vector3(0.3, 0.62, 0.08))
	# The rounded top: a half-octagon, front and back, and its edge.
	var prev := Vector3(-0.3, 0.62, 0)
	for k in range(1, 5):
		var a := PI - PI * k / 4.0
		var p := Vector3(cos(a) * 0.3, 0.62 + sin(a) * 0.14, 0)
		kit.tri(Vector3(0, 0.62, -0.08), prev + Vector3(0, 0, -0.08), p + Vector3(0, 0, -0.08), Vector3(0, 0, -1))
		kit.tri(Vector3(0, 0.62, 0.08), p + Vector3(0, 0, 0.08), prev + Vector3(0, 0, 0.08), Vector3(0, 0, 1))
		var up := ((prev + p) * 0.5 - Vector3(0, 0.62, 0)).normalized()
		kit.quad(prev + Vector3(0, 0, 0.08), p + Vector3(0, 0, 0.08), p + Vector3(0, 0, -0.08), prev + Vector3(0, 0, -0.08), up)
		prev = p
	return _commit(kit, 0.8)


## Half the span between an iron arch's piers (m).
const ARCH_HALF := 4.75

## The black iron arch over each end of Victoria Row (CBC photos): two grey
## stone piers 9.5 m apart, an iron post up from each, and two curved
## bands between them with upright bars, a row of bulbs along the top
## (lit). Spans local X; the name board is a wall_sign placed on its crown
## (6.1 m up), so the words stay text. Faces -Z, though it reads the same
## from both sides.
static func _iron_arch(mats: Materials) -> ArrayMesh:
	var kit := _kit()
	for x: float in [-ARCH_HALF, ARCH_HALF]:
		_col(kit, Color(0.54, 0.52, 0.47))
		_box(kit, Vector3(x - 0.32, 0.0, -0.32), Vector3(x + 0.32, 2.1, 0.32))
		_col(kit, Color(0.6, 0.58, 0.53))
		_box(kit, Vector3(x - 0.38, 2.1, -0.38), Vector3(x + 0.38, 2.25, 0.38))
		_col(kit, Color(0.05, 0.05, 0.05))
		StreetProps._bar(kit, Vector3(x, 2.25, 0), Vector3(x, 4.6, 0), 0.07)
		_cyl_at(kit, Vector3(x, 4.6, 0), 0.11, 0.22)
	_col(kit, Color(0.05, 0.05, 0.05))
	var bulbs: Array[Vector3] = []
	var steps := 16
	for band: float in [0.0, 0.45]:
		for k in steps:
			var a := _arch_pt(float(k) / steps, band)
			var b := _arch_pt(float(k + 1) / steps, band)
			StreetProps._bar(kit, a, b, 0.045)
	for k in range(1, steps):
		var lo := _arch_pt(float(k) / steps, 0.0)
		var hi := _arch_pt(float(k) / steps, 0.45)
		StreetProps._bar(kit, lo, hi, 0.018)
		if k % 2 == 0:
			bulbs.append(hi + Vector3.UP * 0.08)
	var mesh := _commit(kit, 0.5)
	var lit := MeshKit.new()
	for c: Vector3 in bulbs:
		for f: Vector3 in [Vector3(0, 0, -1), Vector3(0, 0, 1)]:
			lit.quad(c + Vector3(-0.06, -0.06, f.z * 0.05), c + Vector3(0.06, -0.06, f.z * 0.05), c + Vector3(0.06, 0.06, f.z * 0.05), c + Vector3(-0.06, 0.06, f.z * 0.05), f)
	lit.commit(mesh, mats.glow(Color(1.0, 0.9, 0.7), 1.2))
	return mesh


## A point on the arch: t from 0 (west post top) to 1 (east), `up` above
## the lower band. A flat curve, 4.6 m at the posts and 5.6 in the middle.
static func _arch_pt(t: float, up: float) -> Vector3:
	var x := lerpf(-ARCH_HALF, ARCH_HALF, t)
	return Vector3(x, 4.6 + sin(t * PI) * 1.0 + up, 0.0)


static func _cyl_at(kit: MeshKit, c: Vector3, r: float, h: float) -> void:
	var start := kit.verts.size()
	_cyl(kit, r, 0.0, h, 8)
	_shift(kit, start, c)


## The white swan-neck lamp of Confederation Landing and the marina
## promenade (CBC photos): a white post that curves over at the top into a
## neck, with a white globe hanging from its end (lit). The neck reaches
## to local -Z.
static func _swan_lamp(mats: Materials) -> ArrayMesh:
	var kit := _kit()
	_col(kit, Color(0.92, 0.92, 0.9))
	StreetProps._lathe(kit, [[0.0, 0.0], [0.14, 0.0], [0.14, 0.35], [0.08, 0.45], [0.065, 3.6], [0.0, 3.6]], 10)
	var prev := Vector3(0, 3.55, 0)
	for k in range(1, 8):
		var a := PI * 0.5 * k / 7.0
		var p := Vector3(0, 3.55 + sin(a) * 0.55, -(1.0 - cos(a)) * 0.55 - k * 0.04)
		StreetProps._bar(kit, prev, p, 0.05)
		prev = p
	var tip := prev + Vector3(0, -0.05, -0.12)
	StreetProps._bar(kit, prev, tip, 0.045)
	var mesh := _commit(kit, 0.5)
	var glass := MeshKit.new()
	var start := glass.verts.size()
	StreetProps._lathe(glass, [[0.0, -0.36], [0.12, -0.33], [0.18, -0.2], [0.17, -0.08], [0.06, 0.0], [0.0, 0.0]], 10)
	_shift(glass, start, tip)
	glass.commit(mesh, mats.glow(Color(1.0, 0.95, 0.85), 1.0))
	return mesh


## A sidewalk sandwich board, front to -Z: two blackboards leaning on each
## other in a wooden frame, a few chalk lines on the front (a placed
## sign=sandwich_board writes real words on it instead).
static func sandwich_board() -> ArrayMesh:
	var kit := _kit()
	for side: float in [-1.0, 1.0]:
		var foot := Vector3(0, 0, side * 0.28)
		var top := Vector3(0, 0.95, side * 0.03)
		var n := Vector3(0, 0.28, side * 0.95).normalized()
		_col(kit, STAIN)
		kit.quad(foot + Vector3(-0.31, 0, 0), foot + Vector3(0.31, 0, 0), top + Vector3(0.31, 0, 0), top + Vector3(-0.31, 0, 0), n)
		kit.quad(foot + Vector3(0.31, 0, 0), foot + Vector3(-0.31, 0, 0), top + Vector3(-0.31, 0, 0), top + Vector3(0.31, 0, 0), -n)
		_col(kit, Color(0.1, 0.11, 0.1))
		var o := n * 0.006
		var f0 := foot.lerp(top, 0.12) + o
		var f1 := foot.lerp(top, 0.92) + o
		kit.quad(f0 + Vector3(-0.26, 0, 0), f0 + Vector3(0.26, 0, 0), f1 + Vector3(0.26, 0, 0), f1 + Vector3(-0.26, 0, 0), n)
		_col(kit, Color(0.9, 0.9, 0.86))
		for k in 4:
			var t := 0.3 + k * 0.15
			var w := 0.18 - (k % 2) * 0.06
			var c := foot.lerp(top, t) + o * 2.0
			kit.quad(c + Vector3(-w, -0.012, 0), c + Vector3(w, -0.012, 0), c + Vector3(w, 0.012, 0), c + Vector3(-w, 0.012, 0), n)
	return _commit(kit, 0.8)


## A clump of bedding plants for a flower bed: a low green mound with
## red, yellow, white and purple flowers on top. Scattered close together
## where OSM maps a flower bed or a small garden; no collision.
static func _flowers() -> ArrayMesh:
	var kit := _kit()
	_col(kit, Color(0.22, 0.38, 0.16))
	StreetProps._lathe(kit, [[0.0, 0.0], [0.42, 0.0], [0.3, 0.2], [0.0, 0.27]], 5)
	# The flowers: flat petals facing up (two triangles each, docs/models.md 7).
	var cols := [Color(0.82, 0.12, 0.15), Color(0.95, 0.78, 0.15), Color(0.95, 0.95, 0.92), Color(0.5, 0.25, 0.7), Color(0.9, 0.45, 0.6)]
	for k in 9:
		var ang := TAU * k / 9.0 + 0.3
		var r := 0.1 + 0.17 * float(k % 3) / 2.0
		var c := Vector3(cos(ang) * r, 0.29 - r * 0.4, sin(ang) * r)
		_col(kit, cols[k % cols.size()])
		kit.quad(c + Vector3(-0.06, 0, -0.06), c + Vector3(0.06, 0, -0.06), c + Vector3(0.06, 0, 0.06), c + Vector3(-0.06, 0, 0.06), Vector3.UP)
	return _commit(kit, 0.8)


## A summer pallet outside a hardware store's garden centre: a wooden
## pallet stacked with bags of soil, red mulch and lawn seed, the top row
## a different bag from the rest.
static func _pallet_stack() -> ArrayMesh:
	var kit := _kit()
	_col(kit, Color(0.62, 0.5, 0.34))
	_box(kit, Vector3(-0.6, 0.0, -0.5), Vector3(0.6, 0.14, 0.5))
	var bags := [Color(0.3, 0.2, 0.13), Color(0.55, 0.15, 0.12), Color(0.85, 0.82, 0.62)]
	for row in 4:
		_col(kit, bags[0] if row < 2 else bags[1 + row % 2])
		var y := 0.14 + row * 0.22
		for k in 2:
			var z := -0.47 + k * 0.48
			_box(kit, Vector3(-0.57, y, z), Vector3(0.57, y + 0.2, z + 0.45))
	return _commit(kit, 0.8)


# --- boats (TownDressing moors them in the marinas; bow to -Z, waterline at y = 0) ---------

## A hull from stern (z = +length/2, a square transom) to bow (z = -length/2,
## a point): `beam` wide at the deck, the deck `free` above the waterline
## rising by `sheer` to the bow, the keel `draft` below. The sides, the
## deck and the transom; the colour below `stripe` (m above the water) is
## the bottom paint.
static func _hull(kit: MeshKit, length: float, beam: float, free: float, sheer: float, draft: float,
		hull_c: Color, bottom_c: Color, deck_c: Color, stripe := 0.15) -> void:
	var n := 8
	var st: Array = [] ## [z, half width at deck, deck height]
	for i in n + 1:
		var t := float(i) / n # 0 stern .. 1 bow
		var z := lerpf(length * 0.5, -length * 0.5, t)
		var w := beam * 0.5 * (1.0 if t < 0.45 else sqrt(maxf(0.0, 1.0 - pow((t - 0.45) / 0.55, 2.0))))
		st.append([z, maxf(w, 0.02), free + sheer * t * t])
	for i in n:
		var a: Array = st[i]
		var b: Array = st[i + 1]
		for side: float in [-1.0, 1.0]:
			var ta := Vector3(side * a[1], a[2], a[0])
			var tb := Vector3(side * b[1], b[2], b[0])
			var ma := Vector3(side * a[1] * 0.92, stripe, a[0])
			var mb := Vector3(side * b[1] * 0.92, stripe, b[0])
			var ka := Vector3(side * a[1] * 0.35, -draft, a[0])
			var kb := Vector3(side * b[1] * 0.35, -draft, b[0])
			var out := Vector3(side, 0.15, 0.0).normalized()
			_col(kit, hull_c)
			kit.quad(ta, tb, mb, ma, out)
			_col(kit, bottom_c)
			kit.quad(ma, mb, kb, ka, Vector3(side, -0.6, 0.0).normalized())
		_col(kit, deck_c)
		kit.quad(Vector3(-a[1], a[2], a[0]), Vector3(a[1], a[2], a[0]), Vector3(b[1], b[2], b[0]), Vector3(-b[1], b[2], b[0]), Vector3.UP)
	var s0: Array = st[0]
	_col(kit, hull_c)
	kit.quad(Vector3(-s0[1], s0[2], s0[0]), Vector3(s0[1], s0[2], s0[0]), Vector3(s0[1] * 0.35, -draft, s0[0]), Vector3(-s0[1] * 0.35, -draft, s0[0]), Vector3(0, 0, 1))


## A cruising sailboat, about 9 m: white hull, navy stripe, cream deck, a
## low cabin, the mast and boom, sail furled on the boom under a blue cover.
static func _sailboat() -> ArrayMesh:
	var kit := _kit()
	_hull(kit, 9.0, 2.8, 0.75, 0.35, 0.5, Color(0.95, 0.95, 0.93), Color(0.12, 0.17, 0.32), Color(0.86, 0.83, 0.74))
	_col(kit, Color(0.93, 0.93, 0.9))
	_box(kit, Vector3(-0.9, 0.75, -1.6), Vector3(0.9, 1.3, 1.4))
	_col(kit, Color(0.15, 0.2, 0.25))
	for x: float in [-0.91, 0.91]:
		_box(kit, Vector3(x - 0.005, 0.95, -1.2), Vector3(x + 0.005, 1.15, 0.9))
	_col(kit, Color(0.82, 0.83, 0.84))
	StreetProps._bar(kit, Vector3(0, 1.3, -1.3), Vector3(0, 13.0, -1.3), 0.06)
	StreetProps._bar(kit, Vector3(0, 2.3, -1.3), Vector3(0, 2.3, 2.6), 0.05)
	StreetProps._bar(kit, Vector3(0, 13.0, -1.3), Vector3(0, 1.1, -4.4), 0.008)
	StreetProps._bar(kit, Vector3(0, 13.0, -1.3), Vector3(0, 1.0, 4.4), 0.008)
	_col(kit, Color(0.12, 0.3, 0.55))
	_box(kit, Vector3(-0.14, 2.3, -1.2), Vector3(0.14, 2.6, 2.5))
	return _commit(kit, 0.5)


## A motor cruiser, about 8 m: white hull, a cabin with a dark windshield
## and a flybridge with its rail.
static func _motorboat() -> ArrayMesh:
	var kit := _kit()
	_hull(kit, 8.0, 2.7, 0.95, 0.4, 0.45, Color(0.96, 0.96, 0.95), Color(0.55, 0.12, 0.1), Color(0.9, 0.88, 0.82))
	_col(kit, Color(0.96, 0.96, 0.95))
	_box(kit, Vector3(-1.05, 0.95, -1.8), Vector3(1.05, 2.0, 1.0))
	_col(kit, Color(0.1, 0.13, 0.16))
	kit.quad(Vector3(-1.0, 1.25, -1.81), Vector3(1.0, 1.25, -1.81), Vector3(0.95, 1.9, -1.81), Vector3(-0.95, 1.9, -1.81), Vector3(0, 0, -1))
	for x: float in [-1.06, 1.06]:
		_box(kit, Vector3(x - 0.005, 1.35, -1.5), Vector3(x + 0.005, 1.8, 0.6))
	_col(kit, Color(0.9, 0.9, 0.88))
	for x: float in [-0.9, 0.9]:
		StreetProps._bar(kit, Vector3(x, 2.0, -1.4), Vector3(x, 2.7, -1.4), 0.02)
		StreetProps._bar(kit, Vector3(x, 2.0, 0.8), Vector3(x, 2.7, 0.8), 0.02)
		StreetProps._bar(kit, Vector3(x, 2.7, -1.4), Vector3(x, 2.7, 0.8), 0.02)
	return _commit(kit, 0.5)


## An Island lobster boat, about 12 m: a high flared bow, the wheelhouse
## well forward with its dark windows, a long low working deck aft, a
## short mast with a radar and the hauler's davit on the starboard side.
static func _lobster_boat() -> ArrayMesh:
	var kit := _kit()
	_hull(kit, 12.0, 4.0, 1.1, 0.9, 0.9, Color(0.95, 0.95, 0.93), Color(0.62, 0.13, 0.11), Color(0.78, 0.76, 0.7), 0.3)
	_col(kit, Color(0.95, 0.95, 0.93))
	_box(kit, Vector3(-1.5, 1.2, -3.6), Vector3(1.5, 3.3, -0.6))
	_col(kit, Color(0.1, 0.12, 0.14))
	kit.quad(Vector3(-1.45, 2.4, -3.61), Vector3(1.45, 2.4, -3.61), Vector3(1.45, 3.1, -3.61), Vector3(-1.45, 3.1, -3.61), Vector3(0, 0, -1))
	for x: float in [-1.51, 1.51]:
		_box(kit, Vector3(x - 0.005, 2.4, -3.3), Vector3(x + 0.005, 3.0, -1.0))
	_col(kit, Color(0.25, 0.27, 0.3))
	_box(kit, Vector3(-1.6, 3.3, -3.7), Vector3(1.6, 3.4, -0.5))
	StreetProps._bar(kit, Vector3(0, 3.4, -1.2), Vector3(0, 5.6, -1.2), 0.05)
	_box(kit, Vector3(-0.5, 4.6, -1.25), Vector3(0.5, 4.7, -1.15))
	_col(kit, Color(0.85, 0.55, 0.1))
	StreetProps._bar(kit, Vector3(1.6, 1.2, 0.0), Vector3(1.6, 2.4, 0.0), 0.05)
	StreetProps._bar(kit, Vector3(1.6, 2.4, 0.0), Vector3(2.0, 2.4, 0.0), 0.04)
	return _commit(kit, 0.6)


## A stack of lobster traps on a wharf: square vinyl-coated wire traps,
## gold and green, three high and not quite square on each other (the
## mesh reads darker than the frame, the inside in shade), a couple of
## spindle buoys with their sticks hung on the side.
static func _lobster_traps() -> ArrayMesh:
	var kit := _kit()
	var cols := [GOLD.darkened(0.08), Color(0.2, 0.42, 0.3), GOLD.darkened(0.08)]
	for k in 3:
		var o := Vector3(0.03 * float(k % 2) - 0.015, k * 0.42, 0.04 * float(k - 1))
		var c: Color = cols[k]
		_col(kit, c.darkened(0.45))
		_box(kit, o + Vector3(-0.58, 0.02, -0.3), o + Vector3(0.58, 0.38, 0.3))
		_col(kit, c)
		for y: float in [0.0, 0.38]:
			for z: float in [-0.32, 0.3]:
				_box(kit, o + Vector3(-0.6, y, z), o + Vector3(0.6, y + 0.025, z + 0.025))
			for x: float in [-0.6, 0.0, 0.575]:
				_box(kit, o + Vector3(x, y, -0.32), o + Vector3(x + 0.025, y + 0.025, 0.325))
		for x: float in [-0.6, 0.0, 0.575]:
			for z: float in [-0.32, 0.3]:
				_box(kit, o + Vector3(x, 0.0, z), o + Vector3(x + 0.025, 0.4, z + 0.025))
	for b: Array in [[Vector3(0.68, 0.55, -0.12), Color(0.85, 0.2, 0.12)], [Vector3(0.68, 0.1, 0.18), PAPER]]:
		var at: Vector3 = b[0]
		var bands := [[b[1], [[0.0, 0.0], [0.06, 0.02], [0.11, 0.1], [0.12, 0.17]]], [GOLD, [[0.12, 0.17], [0.12, 0.25]]],
			[b[1], [[0.12, 0.25], [0.1, 0.31], [0.05, 0.36], [0.0, 0.37]]]]
		for band: Array in bands:
			_col(kit, band[0])
			var start := kit.verts.size()
			StreetProps._lathe(kit, band[1], 8)
			_shift(kit, start, at)
		_col(kit, Color(0.55, 0.45, 0.32))
		StreetProps._bar(kit, at + Vector3(0, 0.36, 0), at + Vector3(0, 0.72, 0), 0.012)
	return _commit(kit, 0.8)


## Stratford's welcome sign at the end of the bridge (CBC photo): a navy
## panel with a light-blue edge whose top swells into a leaf (round on the
## left, a peak on the right), a light-blue wave band near its foot, a gold
## and green leaf mark, between two red-brick piers with concrete caps on a
## low brick wall, flowers in front. Faces -Z; the words are placed signs
## (wall_sign, lifted) on its face.
static func _stratford_sign() -> ArrayMesh:
	var kit := _kit()
	var brick := Color(0.6, 0.29, 0.23)
	_col(kit, brick)
	_box(kit, Vector3(-2.6, 0.0, -0.25), Vector3(2.6, 0.6, 0.25))
	for x: float in [-1.6, 1.6]:
		_col(kit, brick)
		_box(kit, Vector3(x - 0.35, 0.0, -0.35), Vector3(x + 0.35, 1.6, 0.35))
		_col(kit, Color(0.7, 0.69, 0.66))
		_box(kit, Vector3(x - 0.4, 1.6, -0.4), Vector3(x + 0.4, 1.7, 0.4))
	# The panel's outline, left to right along the top: up the left side to
	# the leaf's round shoulder, over to the peak on the right, down.
	var outline: Array[Vector2] = [Vector2(-1.2, 0.6), Vector2(1.2, 0.6), Vector2(1.2, 2.5), Vector2(0.9, 3.0), Vector2(0.55, 3.25)]
	for k in range(1, 7):
		var ang := PI * 0.5 + PI * 0.5 * k / 6.0
		outline.append(Vector2(-0.35 + cos(ang) * 0.85, 2.4 + sin(ang) * 0.85))
	outline.append(Vector2(-1.2, 2.4))
	var tri := Geometry2D.triangulate_polygon(PackedVector2Array(outline))
	for face: float in [-1.0, 1.0]:
		var z := 0.09 * face
		_col(kit, Color(0.43, 0.7, 0.88))
		for i in range(0, tri.size(), 3):
			var a := outline[tri[i]] * 1.04 + Vector2(0, -0.03)
			var b := outline[tri[i + 1]] * 1.04 + Vector2(0, -0.03)
			var c := outline[tri[i + 2]] * 1.04 + Vector2(0, -0.03)
			kit.tri(Vector3(a.x, a.y, z), Vector3(b.x, b.y, z), Vector3(c.x, c.y, z), Vector3(0, 0, face))
		_col(kit, Color(0.11, 0.18, 0.42))
		for i in range(0, tri.size(), 3):
			var a := outline[tri[i]]
			var b := outline[tri[i + 1]]
			var c := outline[tri[i + 2]]
			kit.tri(Vector3(a.x, a.y, z * 1.12), Vector3(b.x, b.y, z * 1.12), Vector3(c.x, c.y, z * 1.12), Vector3(0, 0, face))
		# The wave band, and the leaf mark up in the round of the leaf.
		_col(kit, Color(0.43, 0.7, 0.88))
		kit.quad(Vector3(-1.2, 0.75, z * 1.25), Vector3(1.2, 0.9, z * 1.25), Vector3(1.2, 1.15, z * 1.25), Vector3(-1.2, 1.05, z * 1.25), Vector3(0, 0, face))
		_col(kit, Color(0.85, 0.7, 0.29))
		kit.quad(Vector3(-0.75, 2.75, z * 1.25), Vector3(-0.35, 2.55, z * 1.25), Vector3(-0.2, 3.0, z * 1.25), Vector3(-0.6, 3.1, z * 1.25), Vector3(0, 0, face))
		_col(kit, Color(0.42, 0.66, 0.31))
		kit.quad(Vector3(-0.35, 2.55, z * 1.25), Vector3(0.05, 2.65, z * 1.25), Vector3(0.0, 2.95, z * 1.25), Vector3(-0.2, 3.0, z * 1.25), Vector3(0, 0, face))
	_col(kit, Color(0.22, 0.38, 0.16))
	_box(kit, Vector3(-2.5, 0.0, -1.1), Vector3(2.5, 0.25, -0.3))
	var cols := [Color(0.82, 0.12, 0.15), Color(0.95, 0.78, 0.15), Color(0.95, 0.95, 0.92), Color(0.5, 0.25, 0.7)]
	for k in 16:
		_col(kit, cols[k % 4])
		var x := -2.3 + k * 0.3
		var zz := -0.5 - float(k % 3) * 0.2
		kit.quad(Vector3(x - 0.08, 0.27, zz - 0.08), Vector3(x + 0.08, 0.27, zz - 0.08), Vector3(x + 0.08, 0.27, zz + 0.08), Vector3(x - 0.08, 0.27, zz + 0.08), Vector3.UP)
	return _commit(kit, 0.8)


## The red steel frame over the Eastlink Centre's arena doors (CBC photos):
## two pairs of square red columns 5 m apart joined at the top and half way
## up, and a grid of thinner red tubes across the face. Spans local X,
## its face to -Z, about 6 m tall and 3 deep.
static func _red_portal() -> ArrayMesh:
	var kit := _kit()
	_col(kit, Color(0.78, 0.06, 0.18))
	for x: float in [-2.5, 2.5]:
		for z: float in [-1.4, 1.4]:
			_box(kit, Vector3(x - 0.15, 0.0, z - 0.15), Vector3(x + 0.15, 6.0, z + 0.15))
		_box(kit, Vector3(x - 0.12, 5.7, -1.4), Vector3(x + 0.12, 6.0, 1.4))
		_box(kit, Vector3(x - 0.1, 3.0, -1.4), Vector3(x + 0.1, 3.2, 1.4))
	for z: float in [-1.4, 1.4]:
		_box(kit, Vector3(-2.65, 5.7, z - 0.15), Vector3(2.65, 6.0, z + 0.15))
	for k in range(1, 6):
		var x := -2.5 + k * (5.0 / 6.0)
		_box(kit, Vector3(x - 0.05, 3.2, -1.48), Vector3(x + 0.05, 5.7, -1.38))
	for y: float in [3.9, 4.7]:
		_box(kit, Vector3(-2.5, y - 0.05, -1.48), Vector3(2.5, y + 0.05, -1.38))
	return _commit(kit, 0.5)


## A box at `c` with half-axes ax, ay, az (any directions: a raked slat).
static func _obox(kit: MeshKit, c: Vector3, ax: Vector3, ay: Vector3, az: Vector3) -> void:
	var axes := [ax, ay, az]
	for i in 3:
		var u: Vector3 = axes[(i + 1) % 3]
		var v: Vector3 = axes[(i + 2) % 3]
		for s: float in [1.0, -1.0]:
			var f: Vector3 = c + (axes[i] as Vector3) * s
			kit.quad(f - u - v, f + u - v, f + u + v, f - u + v, (axes[i] as Vector3).normalized() * s)


## A board from a to b (the middle of its ends), `w` wide along `across`
## and `t` thick the third way.
static func _plank(kit: MeshKit, a: Vector3, b: Vector3, across: Vector3, w: float, t: float) -> void:
	var along := (b - a) * 0.5
	var side := across.normalized() * w * 0.5
	_obox(kit, (a + b) * 0.5, along, side, along.cross(side).normalized() * t * 0.5)


## A shape drawn in (z, y) run along X from x0 to x1, ends capped: a
## dumpster's sloped body, a letter box's rounded top.
static func _prism_x(kit: MeshKit, prof: Array, x0: float, x1: float) -> void:
	var n := prof.size()
	var mid := Vector2.ZERO
	for p: Vector2 in prof:
		mid += p
	mid /= float(n)
	for i in n:
		var a: Vector2 = prof[i]
		var b: Vector2 = prof[(i + 1) % n]
		var out := Vector2(b.y - a.y, -(b.x - a.x))
		if out.dot((a + b) * 0.5 - mid) < 0.0:
			out = -out
		kit.quad(Vector3(x0, a.y, a.x), Vector3(x1, a.y, a.x), Vector3(x1, b.y, b.x), Vector3(x0, b.y, b.x), Vector3(0.0, out.y, out.x).normalized())
	var tri := Geometry2D.triangulate_polygon(PackedVector2Array(prof))
	for x: float in [x0, x1]:
		var face := Vector3(signf(x - (x0 + x1) * 0.5), 0.0, 0.0)
		for i in range(0, tri.size(), 3):
			var p0: Vector2 = prof[tri[i]]
			var p1: Vector2 = prof[tri[i + 1]]
			var p2: Vector2 = prof[tri[i + 2]]
			kit.tri(Vector3(x, p0.y, p0.x), Vector3(x, p1.y, p1.x), Vector3(x, p2.y, p2.x), face)


## The flag's eleven-point maple leaf, `size` tall, flat on both faces of
## a flag at `c`, `off` out from its middle.
static func _maple_leaf(kit: MeshKit, c: Vector3, size: float, off: float) -> void:
	var right := [Vector2(0.0, -0.28), Vector2(0.37, -0.37), Vector2(0.3, -0.22), Vector2(0.5, -0.06),
		Vector2(0.4, -0.01), Vector2(0.46, 0.17), Vector2(0.3, 0.12), Vector2(0.26, 0.2), Vector2(0.14, 0.1),
		Vector2(0.2, 0.38), Vector2(0.08, 0.32), Vector2(0.0, 0.5)]
	var pts := PackedVector2Array()
	for p: Vector2 in right:
		pts.append(p)
	for i in range(right.size() - 2, 0, -1):
		pts.append(Vector2(-(right[i] as Vector2).x, (right[i] as Vector2).y))
	var tri := Geometry2D.triangulate_polygon(pts)
	for f: float in [-1.0, 1.0]:
		var z := Vector3(0.0, 0.0, off * f)
		for i in range(0, tri.size(), 3):
			var a := pts[tri[i]] * size
			var b := pts[tri[i + 1]] * size
			var d := pts[tri[i + 2]] * size
			kit.tri(c + z + Vector3(a.x, a.y, 0.0), c + z + Vector3(b.x, b.y, 0.0), c + z + Vector3(d.x, d.y, 0.0), Vector3(0.0, 0.0, f))
		var s0 := c + z + Vector3(-0.025, -0.48, 0.0) * size
		var s1 := c + z + Vector3(0.025, -0.27, 0.0) * size
		kit.quad(s0, Vector3(s1.x, s0.y, s0.z), s1, Vector3(s0.x, s1.y, s0.z), Vector3(0.0, 0.0, f))


# --- the woods (TownDressing._woods) ---------------------------------------------------------

## Leaves in the woods' understory: a little lighter and yellower than the
## crowns overhead, as the shade-grown leaves of hazel and young maple are.
const UNDERSTOREY := Color(0.27, 0.4, 0.15)


## A lumpy ball of leaves (centre c, radii r), smooth-shaded so it reads as
## a mass of leaves and not a cut stone, shaded darker low down and
## underneath, as a bush is in the shade of its own leaves.
static func _leaf_blob(kit: MeshKit, c: Vector3, r: Vector3, col: Color, rng: RandomNumberGenerator) -> void:
	var rings := 4
	var segs := 7
	var grid: Array[PackedVector3Array] = []
	var nrm: Array[PackedVector3Array] = []
	for i in rings + 1:
		var lat := PI * float(i) / float(rings)
		var row := PackedVector3Array()
		var nrow := PackedVector3Array()
		for j in segs:
			var lon := TAU * (float(j) + 0.5 * float(i % 2)) / float(segs)
			var d := Vector3(sin(lat) * cos(lon), cos(lat), sin(lat) * sin(lon))
			row.append(c + d * r * (rng.randf_range(0.88, 1.1) if i > 0 and i < rings else 1.0))
			nrow.append((d * 0.8 + Vector3.UP * 0.25).normalized())
		grid.append(row)
		nrm.append(nrow)
	for i in rings:
		for j in segs:
			var j1 := (j + 1) % segs
			var mid := (grid[i][j] + grid[i][j1] + grid[i + 1][j1] + grid[i + 1][j]) * 0.25
			var shade := 0.5 + 0.5 * clampf((mid.y - (c.y - r.y)) / (2.0 * r.y), 0.0, 1.0)
			_col(kit, col * shade * rng.randf_range(0.95, 1.05))
			kit.quad_smooth(grid[i][j], grid[i][j1], grid[i + 1][j1], grid[i + 1][j],
				nrm[i][j], nrm[i][j1], nrm[i + 1][j1], nrm[i + 1][j], (mid - c).normalized())


## Undergrowth: a clump of hazel, alder and young maple about 1.5 m high,
## a few bare stems at its foot. In a wood's understorey and thick along
## its edge, where the light gets in. Many small lumps, so its outline is
## ragged like leaves, not one rounded boulder.
static func _shrub() -> ArrayMesh:
	var kit := _kit()
	var rng := RandomNumberGenerator.new()
	rng.seed = 8128
	_col(kit, Color(0.3, 0.24, 0.18))
	for k in 4:
		var a := TAU * k / 4.0 + 0.4
		StreetProps._bar(kit, Vector3(cos(a) * 0.08, 0.0, sin(a) * 0.08), Vector3(cos(a) * 0.45, 0.7, sin(a) * 0.45), 0.02)
	for k in 10:
		var a := TAU * k / 10.0 + rng.randf_range(-0.3, 0.3)
		var out := rng.randf_range(0.25, 0.7) if k < 8 else 0.1
		var y := rng.randf_range(0.55, 1.0) if k < 8 else rng.randf_range(1.15, 1.4)
		var rr := rng.randf_range(0.32, 0.48)
		_leaf_blob(kit, Vector3(cos(a) * out, y, sin(a) * out), Vector3(rr, rr * 0.85, rr), UNDERSTOREY * rng.randf_range(0.88, 1.12), rng)
	return _commit(kit, 0.9)


## A clump of ferns (bracken and lady fern), nine fronds rising and arching
## out, about 0.55 m high: each frond a strip tapering to its tip with a
## notched edge for its leaflets, both faces drawn, lighter at the tips
## where the sun gets them.
static func _fern() -> ArrayMesh:
	var kit := _kit()
	var rng := RandomNumberGenerator.new()
	rng.seed = 1597
	var green := Color(0.3, 0.46, 0.16)
	var steps := 6
	for f in 9:
		var a := TAU * f / 9.0 + rng.randf_range(-0.2, 0.2)
		var out := Vector3(cos(a), 0.0, sin(a))
		var side := Vector3(-out.z, 0.0, out.x)
		var reach := rng.randf_range(0.45, 0.65)
		var rise := rng.randf_range(0.4, 0.6)
		var pts: Array[Vector3] = []
		var widths: Array[float] = []
		for k in steps + 1:
			var t := float(k) / float(steps)
			pts.append(out * reach * sin(t * PI * 0.5) + Vector3.UP * (rise * sin(t * PI * 0.8) + 0.02))
			# Widest a third of the way out, notched at every other step.
			var w := 0.12 * sin(minf(t * 1.6, 1.0) * PI * 0.5) * (1.0 - t) * 1.5
			widths.append(w * (1.0 if k % 2 == 1 else 0.55))
		for k in steps:
			var p0 := pts[k]
			var p1 := pts[k + 1]
			var w0 := side * widths[k]
			var w1 := side * maxf(widths[k + 1], 0.004)
			var n := (p1 - p0).cross(side).normalized()
			if n.y < 0.0:
				n = -n
			_col(kit, green * lerpf(0.65, 1.15, float(k) / float(steps - 1)))
			kit.quad(p0 - w0, p0 + w0, p1 + w1, p1 - w1, n)
			kit.quad(p0 + w0, p0 - w0, p1 - w1, p1 + w1, -n)
	return _commit(kit, 0.9)


## What Fiona left (September 2022: more than a quarter of Victoria Park's
## trees down, white birch the most): a birch lying where it fell, about
## 8 m, its top to -Z, and at its foot the root plate torn up on end, a
## disc of the Island's red soil with the roots sticking out of it.
## Origin at the middle of the log's length, on the ground.
static func _fallen_tree() -> ArrayMesh:
	var kit := _kit()
	var rng := RandomNumberGenerator.new()
	rng.seed = 2022
	var white := Color(0.8, 0.79, 0.74)
	var scar := Color(0.2, 0.19, 0.17)
	# The trunk in lengths, white with a few dark scars of uneven length,
	# sinking a little into the leaves.
	var r_foot := 0.18
	var r_top := 0.06
	var z0 := 3.4
	var z1 := -4.2
	var cuts := [0.0, 0.09, 0.12, 0.3, 0.34, 0.52, 0.55, 0.68, 0.7, 1.0]
	for k in cuts.size() - 1:
		var t0: float = cuts[k]
		var t1: float = cuts[k + 1]
		var ra := lerpf(r_foot, r_top, t0)
		var rb := lerpf(r_foot, r_top, t1)
		_col(kit, scar if k % 2 == 1 else white * rng.randf_range(0.93, 1.02))
		StreetProps._limb(kit, Vector3(0, ra - 0.03, lerpf(z0, z1, t0)), Vector3(0, rb - 0.03, lerpf(z0, z1, t1)), ra, rb)
	# Broken limbs, grey and bare, reaching up and out; the ones underneath
	# snapped off when it landed.
	_col(kit, Color(0.45, 0.42, 0.38))
	for k in 4:
		var z := lerpf(-1.0, -3.8, float(k) / 3.0)
		var sgn := 1.0 if k % 2 == 0 else -1.0
		var base := Vector3(sgn * 0.05, 0.14, z)
		StreetProps._limb(kit, base, base + Vector3(sgn * rng.randf_range(0.4, 0.8), rng.randf_range(0.5, 0.9), -rng.randf_range(0.3, 0.6)), 0.04, 0.012)
	# The root plate: on end at the foot, facing the log, its bottom edge in
	# the ground (the hole it came out of is behind it). Dark earth with
	# the Island's red in it, its edge ragged, roots out all round.
	var soil := Color(0.26, 0.18, 0.13)
	var red := Color(0.35, 0.2, 0.14)
	var c := Vector3(0, 0.7, z0 + 0.15)
	var n_rim := 13
	for layer in 2:
		var lc := c + Vector3(rng.randf_range(-0.15, 0.15), rng.randf_range(-0.1, 0.1), -0.08 * layer)
		var size := 1.0 - 0.25 * layer
		var ring_out: Array[Vector3] = []
		var ring_back: Array[Vector3] = []
		for k in n_rim:
			var a := TAU * k / n_rim
			var rr := rng.randf_range(0.7, 1.15) * size
			var off := Vector3(cos(a) * rr * 1.05, sin(a) * rr * 0.9, 0.0)
			ring_out.append(lc + off + Vector3(0, 0, -0.14 - rng.randf_range(0.0, 0.1)))
			ring_back.append(lc + off * 0.85 + Vector3(0, 0, 0.2))
		for k in n_rim:
			var k1 := (k + 1) % n_rim
			_col(kit, (red if (k + layer) % 3 == 0 else soil) * rng.randf_range(0.9, 1.0))
			kit.tri(lc + Vector3(0, 0, -0.25), ring_out[k1], ring_out[k], Vector3(0, 0, -1))
			_col(kit, soil * 0.7)
			kit.tri(lc + Vector3(0, 0, 0.24), ring_back[k], ring_back[k1], Vector3(0, 0, 1))
			var nrm := ((ring_out[k] + ring_out[k1]) * 0.5 - lc).normalized()
			kit.quad(ring_out[k], ring_out[k1], ring_back[k1], ring_back[k], nrm)
	# Roots out of the rim and the face, dark, thick at the plate.
	_col(kit, Color(0.22, 0.17, 0.13))
	for k in 12:
		var a := TAU * k / 12.0 + rng.randf_range(-0.2, 0.2)
		var from := c + Vector3(cos(a) * 0.6, sin(a) * 0.55, -0.15)
		var to := from + Vector3(cos(a) * rng.randf_range(0.35, 0.8), sin(a) * rng.randf_range(0.25, 0.6), rng.randf_range(-0.4, 0.05))
		StreetProps._limb(kit, from, to, 0.05, 0.012)
	return _commit(kit, 0.9)


## The city's replanting (the Victoria Park forest restoration, after Fiona
## and again after the invasive Norway maple came out, 2025): a young red
## oak or red maple about 2.4 m, tied to a pale wooden stake, in a ring of
## fresh brown mulch.
static func _sapling() -> ArrayMesh:
	var kit := _kit()
	var rng := RandomNumberGenerator.new()
	rng.seed = 2025
	_col(kit, MULCH_BROWN)
	StreetProps._lathe(kit, [[0.0, 0.0], [0.55, 0.0], [0.5, 0.05], [0.0, 0.07]], 8)
	_col(kit, Color(0.78, 0.68, 0.5))
	StreetProps._bar(kit, Vector3(0.12, 0.0, 0.0), Vector3(0.12, 1.45, 0.0), 0.025)
	_col(kit, Color(0.35, 0.27, 0.2))
	StreetProps._limb(kit, Vector3(0, 0.0, 0), Vector3(0.02, 1.9, 0.0), 0.025, 0.012)
	_col(kit, Color(0.15, 0.15, 0.15))
	StreetProps._bar(kit, Vector3(0.0, 1.1, 0.0), Vector3(0.12, 1.1, 0.0), 0.012)
	for b: Array in [[Vector3(0.0, 2.0, 0.0), Vector3(0.38, 0.3, 0.38)], [Vector3(0.18, 1.75, 0.1), Vector3(0.28, 0.22, 0.28)],
			[Vector3(-0.18, 1.7, -0.08), Vector3(0.26, 0.2, 0.26)], [Vector3(0.02, 2.3, 0.0), Vector3(0.22, 0.2, 0.22)]]:
		_leaf_blob(kit, b[0], b[1], Color(0.32, 0.46, 0.16), rng)
	return _commit(kit, 0.9)


const MULCH_BROWN := Color(0.33, 0.21, 0.13)


# --- a mud run's course ------------------------------------------------------------------------

## Where a log crossing's logs lie, front to back (m along local Z).
const LOG_ROWS := [-0.6, 0.0, 0.6]
const BARK := Color(0.29, 0.26, 0.23) ## spruce, grey-brown
const CUT_END := Color(0.78, 0.64, 0.46)


## A log along local X, radius r and length l, centre at `at`: bark, and the
## sawn ends pale.
static func _log(kit: MeshKit, at: Vector3, r: float, l: float, shade: float) -> void:
	_col(kit, BARK * shade)
	StreetProps._limb(kit, at - Vector3(l * 0.5, 0, 0), at + Vector3(l * 0.5, 0, 0), r, r * 0.92)
	_col(kit, CUT_END * shade)
	for sx: float in [-1.0, 1.0]:
		var c := at + Vector3(sx * l * 0.5, 0, 0)
		var rr := r if sx < 0.0 else r * 0.92
		for k in 6:
			var a0 := TAU * k / 6.0
			var a1 := TAU * (k + 1) / 6.0
			var p0 := c + Vector3(0, cos(a0), sin(a0)) * rr
			var p1 := c + Vector3(0, cos(a1), sin(a1)) * rr
			kit.tri(c, p0, p1, Vector3(sx, 0, 0))


## Logs laid across a mud run's trail to drive over: three spruce logs
## side by side, a third sunk in the mud, 5.6 m long (wider than the trail).
static func _log_crossing() -> ArrayMesh:
	var kit := _kit()
	var k := 0
	for z: float in LOG_ROWS:
		_log(kit, Vector3(0.0, 0.18 * 0.55, z), 0.18, 5.6, [1.0, 0.9, 1.05][k])
		k += 1
	return _commit(kit, 0.9)


## A woodlot's log pile, cut to length and stacked beside the trail: rows
## of 4 m logs, six at the bottom up to three on top, about a metre high.
## Solid, and something to hook a winch to.
static func _log_pile() -> ArrayMesh:
	var kit := _kit()
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	var r := 0.15
	for row in 4:
		var count := 6 - row
		for i in count:
			var z := (float(i) - float(count - 1) * 0.5) * r * 2.05
			var y := r + float(row) * r * 1.75
			_log(kit, Vector3(rng.randf_range(-0.15, 0.15), y, z), r * rng.randf_range(0.9, 1.08), 4.0, rng.randf_range(0.88, 1.06))
	return _commit(kit, 0.9)


## A trail marker: a pale wooden stake with orange flagging tape tied at
## the top, a pair every so often to show the way.
static func _trail_stake() -> ArrayMesh:
	var kit := _kit()
	_col(kit, Color(0.72, 0.62, 0.46))
	StreetProps._bar(kit, Vector3(0, -0.2, 0), Vector3(0, 1.25, 0), 0.025)
	_col(kit, Color(0.98, 0.42, 0.08))
	for side: float in [-1.0, 1.0]:
		# The tape's two tails hanging from the knot, both faces drawn.
		var top := Vector3(0.03 * side, 1.18, 0.0)
		var tip := top + Vector3(0.08 * side, -0.45, 0.03)
		var w := Vector3(0, 0, 0.035)
		kit.quad(top - w, top + w, tip + w, tip - w, Vector3(side, 0, 0))
		kit.quad(top + w, top - w, tip - w, tip + w, Vector3(-side, 0, 0))
	return _commit(kit, 0.7)
