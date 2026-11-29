class_name StreetClutter
extends RefCounted
## Small street furniture built per chunk by StreetProps (full-detail chunks
## only): a fire hydrant at the curb every HYDRANT_SPACING metres on the
## left side of every ordinary street, and a storm drain (a cast-iron
## catch-basin grate in the gutter with its inlet in the curb) every
## DRAIN_SPACING to DRAIN_SPACING + DRAIN_SPREAD metres on one side.
## (Parked cars and power lines are StreetProps' own _curb_parking and
## _power_lines.)

const HYDRANT_SPACING := 95.0
## Hydrants are only drawn this close (metres); further off they're specks.
const DRAW_DISTANCE := 150.0

## Storm drains: metres between them, plus up to DRAIN_SPREAD more (from
## a hash, the same in every chunk), and how far past a junction's mouth
## the first one is.
const DRAIN_SPACING := 25.0
const DRAIN_SPREAD := 15.0
const DRAIN_FROM_MOUTH := 5.0
## The grate's size along the curb (m): its draw distance is from that
## (WorldLod), about 90 m on High, less on Low.
const DRAIN_LENGTH := 0.9

static var _ready_shared := false
static var _drain_mesh: ArrayMesh
static var _hydrant_mesh: ArrayMesh
static var _hydrant_shape: CylinderShape3D

var props: StreetProps


static func prepare() -> void:
	if _ready_shared:
		return
	_ready_shared = true
	_hydrant_mesh = _make_hydrant()
	ShadowProxy.for_mesh(_hydrant_mesh, ShadowProxy.Shape.ROUND)
	_hydrant_shape = CylinderShape3D.new()
	_hydrant_shape.radius = 0.18
	_hydrant_shape.height = 0.9


## The storm drain's mesh, built once while the town loads (every setting
## has drains, unlike the hydrants: a flat grate and a slot, one MultiMesh
## call per tile).
static func prepare_drains() -> void:
	if _drain_mesh == null:
		_drain_mesh = _make_drain()


func _init(owner: StreetProps) -> void:
	props = owner


func build(root: Node3D) -> void:
	var net := props.net
	var hydrants: Array = []
	var body := StaticBody3D.new()
	body.name = "Hydrants"
	body.collision_layer = Layers.SOLID
	body.collision_mask = 0
	for e in net.edges_near(props.rect):
		if e.is_highway() or e.bridge or e.roundabout or e.walk(-1) <= 0.5:
			continue
		var ka := net.incident_index(e.a, e, true)
		var kb := net.incident_index(e.b, e, false)
		var start := net.mouth_distance(e.a, ka) + 12.0
		var stop := e.length - net.mouth_distance(e.b, kb) - 8.0
		if stop <= start:
			continue
		var line := net.side_line(e, -1, RoadNetwork.Level.PROP)
		var scale := RoadNetwork.polyline_length(line) / e.length
		var d := start
		while d < stop:
			var sp: Array = RoadNetwork.sample(line, d * scale)
			# Not in another street or junction, across a driveway, or where
			# the map editor erased it.
			if props.inside_area(sp[0]) and props.net.clear_of_roads(sp[0], 0.2) \
					and not props.data.on_service_road(sp[0]) and not props.data.erased(sp[0]):
				var at := props.terrain.at(sp[0], RoadNetwork.SIDEWALK_HEIGHT)
				hydrants.append(Transform3D(Basis(Vector3.UP, d), at))
				var cs := CollisionShape3D.new()
				cs.shape = _hydrant_shape
				cs.position = at + Vector3.UP * 0.45
				body.add_child(cs)
			d += HYDRANT_SPACING
	if hydrants.is_empty():
		body.free()
		return
	# A hydrant's shadow is a short stub: an eight-sided prism within 40 m.
	ShadowProxy.add(root, "HydrantMeshes", _hydrant_mesh, hydrants, DRAW_DISTANCE,
		ShadowProxy.for_mesh(_hydrant_mesh, ShadowProxy.Shape.ROUND), 40.0)
	Breakaway.mark_shapes(body, "hydrant", root)
	root.add_child(body)


## Storm drains in the gutter, against the curb, on one side of every
## ordinary street with a sidewalk (picked per street from its index, so
## every chunk agrees), clear of junctions, other streets, driveways,
## bridges and map-editor erasures. Drawn only: no collision, nothing on a
## server, no shadow (it's flat on the road, W6).
func drains(root: Node3D) -> void:
	if ChunkBuilder.server_build() or _drain_mesh == null:
		return
	var net := props.net
	var xforms: Array[Transform3D] = []
	for e in net.edges_near(props.rect):
		if e.is_highway() or e.bridge or e.roundabout or e.minor:
			continue
		var side := 1 if _hash(e.index, -1) < 0.5 else -1
		if e.walk(side) <= 0.5:
			side = -side
			if e.walk(side) <= 0.5:
				continue
		var ka := net.incident_index(e.a, e, true)
		var kb := net.incident_index(e.b, e, false)
		var start := net.mouth_distance(e.a, ka) + DRAIN_FROM_MOUTH
		var stop := e.length - net.mouth_distance(e.b, kb) - DRAIN_FROM_MOUTH
		if stop <= start:
			continue
		var curb := net.side_line(e, side, RoadNetwork.Level.CURB)
		var walk := net.side_line(e, side, RoadNetwork.Level.PROP)
		var curb_scale := RoadNetwork.polyline_length(curb) / e.length
		var walk_scale := RoadNetwork.polyline_length(walk) / e.length
		var k := 0
		var d := start + _hash(e.index, 0) * DRAIN_SPACING
		while d < stop:
			var sp: Array = RoadNetwork.sample(curb, d * curb_scale)
			var at: Vector2 = sp[0]
			var dir: Vector2 = sp[1]
			var behind: Vector2 = RoadNetwork.sample(walk, d * walk_scale)[0]
			var to_road := -Vector2(-dir.y, dir.x) * float(side)
			var grate := at + to_road * 0.3
			# Not in a junction or another street (checked on the sidewalk
			# behind it too), across a driveway, under a bridge, or where the
			# map editor erased it.
			if props.inside_area(at) and net.clear_of_roads(behind, 0.2) and not net.in_junction(grate) \
					and net.road_at(grate, e, 0.0) == null and not props.data.on_service_road(at) \
					and not net.under_bridge(at) and not props.data.erased(at):
				xforms.append(_drain_xform(at, dir * float(side), to_road, e.half_width))
			k += 1
			d += DRAIN_SPACING + _hash(e.index, k) * DRAIN_SPREAD
	if xforms.is_empty():
		return
	TiledMulti.add(root, "Drains", _drain_mesh, xforms, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,
		WorldLod.distance_for(DRAIN_LENGTH), true, [], TiledMulti.BIG_TILE)


## A drain at curb point `at`: local +X along the curb (`along`), +Z away
## from the road, tilted to lie on the road surface as the street mesh
## does (straight from the curb's height to the crown's, half_width in).
func _drain_xform(at: Vector2, along: Vector2, to_road: Vector2, half_width: float) -> Transform3D:
	var t := props.terrain
	var o := t.at(at)
	var a0 := t.at(at - along * 0.5)
	var a1 := t.at(at + along * 0.5)
	var crown := t.at(at + to_road * half_width)
	var x := (a1 - a0).normalized()
	var z := -(crown - o)
	z = (z - x * z.dot(x)).normalized()
	return Transform3D(Basis(x, z.cross(x), z), o)


## A hash in 0..1 of a street and a count (the same in every chunk).
static func _hash(i: int, k: int) -> float:
	var v := sin(float(i) * 12.9898 + float(k) * 78.233 + 4.1) * 43758.5453
	return v - floorf(v)


## A storm drain, the city's kind: a cast-iron grate (bars across the flow
## in a frame) flush in the gutter, in a collar of concrete against the
## curb, and the inlet's slot in the curb face over it under an iron
## lintel. Local +X along the curb, +Z the curb's side (the curb face is at
## z = 0, the road at y = 0). Flat quads and the bars' lit edges, about
## 90 triangles; colours in sRGB, made linear for the shared material.
static func _make_drain() -> ArrayMesh:
	var kit := MeshKit.new()
	kit.use_color = true
	# Deeper than life: flat on the road at a low sun it catches the
	# light (docs/style.md, props: pick a little deeper than the swatch).
	var iron := Color(0.2, 0.19, 0.18)
	var iron_lit := Color(0.28, 0.26, 0.24)
	var hole := Color(0.04, 0.04, 0.04)
	var collar := Color(0.5, 0.49, 0.46)
	var hx := 0.42 # half the grate frame, along the curb
	var z0 := -0.53 # the frame's road-side edge
	var z1 := -0.05 # its curb-side edge (the collar runs on to the curb)
	# The concrete collar round it, just proud of the asphalt.
	kit.color = collar
	_flat(kit, -hx - 0.07, hx + 0.07, z0 - 0.07, -0.003, 0.003)
	# The dark of the basin under the bars.
	kit.color = hole
	_flat(kit, -hx + 0.04, hx - 0.04, z0 + 0.04, z1 - 0.04, 0.006)
	# The frame: four flat strips.
	kit.color = iron
	_flat(kit, -hx, hx, z0, z0 + 0.04, 0.012)
	_flat(kit, -hx, hx, z1 - 0.04, z1, 0.012)
	_flat(kit, -hx, -hx + 0.04, z0 + 0.04, z1 - 0.04, 0.012)
	_flat(kit, hx - 0.04, hx, z0 + 0.04, z1 - 0.04, 0.012)
	# Bars across the flow (bike-safe), each a top and two lit sides.
	var bars := 9
	var span := (hx - 0.04) * 2.0
	var bw := 0.032
	for i in bars:
		var cx := -hx + 0.04 + span * (float(i) + 0.5) / float(bars)
		kit.color = iron
		_flat(kit, cx - bw * 0.5, cx + bw * 0.5, z0 + 0.04, z1 - 0.04, 0.012)
		kit.color = iron_lit
		for s: float in [-1.0, 1.0]:
			var x := cx + bw * 0.5 * s
			kit.quad(Vector3(x, 0.006, z0 + 0.04), Vector3(x, 0.006, z1 - 0.04), Vector3(x, 0.012, z1 - 0.04), Vector3(x, 0.012, z0 + 0.04), Vector3(s, 0.0, 0.0))
	# One bar along the middle, under the cross bars.
	kit.color = iron
	var zm := (z0 + z1) * 0.5
	_flat(kit, -hx + 0.04, hx - 0.04, zm - 0.012, zm + 0.012, 0.009)
	# The inlet in the curb face: the slot, and the iron lintel over it.
	var f := -0.004
	var mx := hx + 0.03
	kit.color = hole
	kit.quad(Vector3(mx, 0.004, f), Vector3(-mx, 0.004, f), Vector3(-mx, 0.075, f), Vector3(mx, 0.075, f), Vector3.FORWARD)
	kit.color = iron_lit
	kit.quad(Vector3(mx, 0.075, f), Vector3(-mx, 0.075, f), Vector3(-mx, 0.112, f), Vector3(mx, 0.112, f), Vector3.FORWARD)
	kit.color = iron
	kit.quad(Vector3(-mx, 0.112, f), Vector3(mx, 0.112, f), Vector3(mx, 0.123, 0.04), Vector3(-mx, 0.123, 0.04), Vector3.UP)
	for k in kit.colors.size():
		kit.colors[k] = kit.colors[k].srgb_to_linear()
	# Rough, like the asphalt round it: smoother, it glared white at a
	# grazing look into the sun.
	return ModelLod.finish_kits([[kit, Materials.get_shared().vertex_colour(0.85)]])


## A flat rectangle facing up at height y, x0..x1 by z0..z1.
static func _flat(kit: MeshKit, x0: float, x1: float, z0: float, z1: float, y: float) -> void:
	kit.quad(Vector3(x0, y, z1), Vector3(x1, y, z1), Vector3(x1, y, z0), Vector3(x0, y, z0), Vector3.UP)


## A fire hydrant: a red barrel on its breakaway flange, a gold bonnet
## with the operating nut on top, two hose nozzles at the sides and the
## big pumper nozzle to the front (-Z), each under a gold cap. Colours
## in sRGB, made linear for the shared vertex-colour material.
static func _make_hydrant() -> ArrayMesh:
	var kit := MeshKit.new()
	kit.use_color = true
	var red := Color(0.66, 0.1, 0.08)
	var gold := Color(0.86, 0.68, 0.14)
	kit.color = red
	StreetProps._lathe(kit, [[0.0, 0.0], [0.16, 0.0], [0.16, 0.04], [0.125, 0.07], [0.115, 0.09], [0.115, 0.56], [0.14, 0.58], [0.14, 0.62], [0.0, 0.62]], 10)
	kit.color = gold
	StreetProps._lathe(kit, [[0.0, 0.62], [0.135, 0.62], [0.125, 0.69], [0.085, 0.76], [0.04, 0.79], [0.0, 0.79]], 10)
	StreetProps._lathe(kit, [[0.0, 0.79], [0.032, 0.79], [0.032, 0.85], [0.0, 0.85]], 5)
	for n: Array in [[Vector3.RIGHT, 0.44, 0.04], [Vector3.LEFT, 0.44, 0.04], [Vector3.FORWARD, 0.4, 0.06]]:
		var r: float = n[2]
		kit.color = red
		_nozzle(kit, n[0], n[1], [[0.0, 0.1], [r, 0.1], [r, 0.17], [0.0, 0.17]])
		kit.color = gold
		_nozzle(kit, n[0], n[1], [[0.0, 0.17], [r + 0.012, 0.17], [r + 0.012, 0.21], [r * 0.5, 0.225], [0.0, 0.225]])
	for k in kit.colors.size():
		kit.colors[k] = kit.colors[k].srgb_to_linear()
	return ModelLod.finish(kit.commit(null, Materials.get_shared().vertex_colour(0.5)))


static func _cube(kit: MeshKit, c: Vector3, h: Vector3) -> void:
	var ax := [Vector3(h.x, 0, 0), Vector3(0, h.y, 0), Vector3(0, 0, h.z)]
	for i in 3:
		for s: float in [1.0, -1.0]:
			var n: Vector3 = ax[i].normalized() * s
			var u: Vector3 = ax[(i + 1) % 3]
			var v: Vector3 = ax[(i + 2) % 3]
			var f: Vector3 = c + ax[i] * s
			kit.quad(f - u - v, f + u - v, f + u + v, f - u + v, n)


## A short lathed part on the hydrant, turned from up to `dir` at height y.
static func _nozzle(kit: MeshKit, dir: Vector3, y: float, profile: Array) -> void:
	var start := kit.verts.size()
	StreetProps._lathe(kit, profile, 8)
	var b := Basis(Quaternion(Vector3.UP, dir))
	var v := kit.verts
	var nn := kit.normals
	for i in range(start, v.size()):
		v[i] = b * v[i] + Vector3(0.0, y, 0.0)
		nn[i] = b * nn[i]
	kit.verts = v
	kit.normals = nn
