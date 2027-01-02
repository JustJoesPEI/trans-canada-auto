class_name RoadMesher
extends RefCounted
## Turns a RoadNetwork into visible streets: asphalt, raised sidewalks with
## curbs, centre lines, lane and edge lines, crosswalks (from OSM crossing
## points), bridges with parapets, and the ground collision everything walks
## and drives on.
##
## It builds one chunk at a time: every street that comes near the chunk is
## worked out in full (so curbs and corners match their neighbours exactly)
## and only the triangles whose middle falls inside the chunk are kept.
##
## Everything follows the real terrain: each vertex takes its height from
## Terrain, long stretches are split every STEP metres so streets follow the
## grade, and roads carry a centreline row so the crown of the street is kept.
## Bridges are the exception: their deck runs straight from one end to the
## other, over whatever is underneath.
##
## Highway-style roads (the bypass, Riverside Drive, ramps) have paved
## shoulders with a white edge line and a gravel verge instead of curbs and
## sidewalks. With `lod` set it builds the light version for distant
## chunks: just the asphalt and sidewalk tops, no paint or collision.

const SW_H := RoadNetwork.SIDEWALK_HEIGHT
const MARK_Y := 0.03
const STEP := 3.0 ## metres between rows of vertices along a street
const CROSSWALK_DEPTH := 3.0
const LANE_W := 3.6
const VERGE := 2.2 ## gravel strip beside a highway shoulder
const PARAPET_H := 0.95
## How far below the street surface a roadway hidden under another one sits
## (still above the open ground, which is Terrain.GROUND_DROP down).
const SUNK := -0.03
## How far below the street the back edge of a sidewalk (and the outer edge
## of a verge) reaches down, past the ground carved away under the street.
const BACK_DEPTH := -0.45

var net: RoadNetwork
var data: StreetData
var terrain: Terrain
var rect: Rect2
var lod := false

var _asphalt := MeshKit.new()
var _brick := MeshKit.new()
var _brick_edges: Dictionary = {} ## RoadEdge -> true
var _concrete := MeshKit.new()
var _gravel := MeshKit.new()
var _yellow := MeshKit.new()
var _white := MeshKit.new()
var _red := MeshKit.new() ## the red blocks of downtown's red-and-white crosswalks
var _parapets := MeshKit.new()
var _bridge: RoadNetwork.RoadEdge = null ## the bridge being built, if any
var _paint_edge: RoadNetwork.RoadEdge = null ## the street being painted
var _island := MeshKit.new()
var _in_crosswalk := false ## painting crosswalk stripes (not stopped by crosswalks)
var _bridge_h := Vector2.ZERO ## its deck height at a and at b


func _init(network: RoadNetwork, street_data: StreetData, ground: Terrain, chunk: Rect2, low_detail := false) -> void:
	net = network
	data = street_data
	terrain = ground
	rect = chunk
	lod = low_detail
	for kit: MeshKit in [_asphalt, _brick, _concrete, _gravel, _yellow, _white, _red, _parapets, _island, apron, _apron_feel]:
		kit.clip = rect
		kit.use_clip = true


## Height of the street surface at ground point p: the terrain, or the
## straight deck of the bridge being built.
func _h(p: Vector2) -> float:
	if _bridge != null:
		var hit := Geometry2D.get_closest_point_to_segment(p, net.nodes[_bridge.a], net.nodes[_bridge.b])
		var ab: Vector2 = (net.nodes[_bridge.b] as Vector2) - (net.nodes[_bridge.a] as Vector2)
		var t := 0.0
		if ab.length_squared() > 0.01:
			t = clampf((hit - (net.nodes[_bridge.a] as Vector2)).dot(ab) / ab.length_squared(), 0.0, 1.0)
		return lerpf(_bridge_h.x, _bridge_h.y, t)
	return terrain.h2(p)


## A ground point at the street height plus `lift`.
func _v(p: Vector2, lift: float) -> Vector3:
	return Vector3(p.x, _h(p) + lift, p.y)


## Two matching lines (same point count) resampled so no step along them is
## longer than STEP, keeping them matched point for point.
static func _densify(a: PackedVector2Array, b: PackedVector2Array) -> Array:
	var na := PackedVector2Array([a[0]])
	var nb := PackedVector2Array([b[0]])
	for i in range(a.size() - 1):
		var n := maxi(1, ceili(maxf(a[i].distance_to(a[i + 1]), b[i].distance_to(b[i + 1])) / STEP))
		for k in range(1, n + 1):
			var t := float(k) / float(n)
			na.append(a[i].lerp(a[i + 1], t))
			nb.append(b[i].lerp(b[i + 1], t))
	return [na, nb]


## A vertical strip along ground points p0-p1, from `lo` to `hi` above the street.
## UV = (metres along, metres up).
func _wall(kit: MeshKit, p0: Vector2, p1: Vector2, lo: float, hi: float, n: Vector3) -> void:
	var l := p0.distance_to(p1)
	kit.quad(_v(p0, lo), _v(p1, lo), _v(p1, hi), _v(p0, hi), n, Vector2(0.0, lo), Vector2(l, lo), Vector2(l, hi), Vector2(0.0, hi))


func _set_bridge(e: RoadNetwork.RoadEdge) -> void:
	_bridge = e if e.bridge else null
	if _bridge != null:
		_bridge_h = Vector2(net.bridge_end_h.get(e.a, terrain.h2(net.nodes[e.a])), net.bridge_end_h.get(e.b, terrain.h2(net.nodes[e.b])))


## Bridge ends sit on the top of their embankments. The lidar ground is bare
## earth, with the bridge taken out, so the mapped end of a bridge usually
## lands part way down the slope into the cut or the river: a deck from
## there sagged a metre below the road it joins. Each end's deck height is
## the highest ground in the first few metres of the road beyond it: the
## ground round the end is filled up to that (so the approach, its
## sidewalks and the grass beside them meet the deck level) and the deck
## starts at the filled ground's height, so there's no lip. Run once at
## startup, after the terrain is loaded and before any chunk is built.
static func seat_bridges(net: RoadNetwork, terrain: Terrain) -> void:
	if terrain.is_flat():
		return
	for e in net.edges:
		if not e.bridge or e.points.size() < 2:
			continue
		for at_start: bool in [true, false]:
			var nid := e.a if at_start else e.b
			var node: Vector2 = net.nodes[nid]
			var inner := e.points[1] if at_start else e.points[e.points.size() - 2]
			var out := (node - inner).normalized()
			var top := terrain.h2(node)
			for s in range(1, 7):
				top = maxf(top, terrain.h2(node + out * float(s)))
			net.bridge_end_h[nid] = maxf(top, float(net.bridge_end_h.get(nid, -INF)))
			var reach := e.half_width + maxf(maxf(e.walk(1), e.walk(-1)), 2.5) + 0.5
			const BLEND := 5.0
			# From just past the end (far enough that the ground the end's
			# own height is read from is all filled) to 8 m up the road.
			var lo := -2.5
			var hi := 8.0
			var box := Rect2(node, Vector2.ZERO)
			for c: Vector2 in [node + out * lo, node + out * hi]:
				box = box.expand(c)
			box = box.grow(reach + BLEND + terrain.spacing)
			var side := Vector2(-out.y, out.x)
			for iz in range(floori((box.position.y - terrain.origin.y) / terrain.spacing), ceili((box.end.y - terrain.origin.y) / terrain.spacing) + 1):
				for ix in range(floori((box.position.x - terrain.origin.x) / terrain.spacing), ceili((box.end.x - terrain.origin.x) / terrain.spacing) + 1):
					var p := terrain.origin + Vector2(ix, iz) * terrain.spacing
					var t := (p - node).dot(out)
					if t < lo or t > hi:
						continue
					var across := absf((p - node).dot(side))
					var w := 1.0 if across <= reach else 1.0 - (across - reach) / BLEND
					if w <= 0.0:
						continue
					var old := terrain.grid_h(ix, iz)
					terrain.raise_grid(ix, iz, lerpf(old, top - 0.05, w))
	# The deck meets the street exactly: each end sits at the height of the
	# filled ground there (no lip to bump over).
	for nid: String in net.bridge_end_h.keys():
		net.bridge_end_h[nid] = terrain.h2(net.nodes[nid])


## Under the streets the ground is smoothed (smooth_streets, then
## Terrain.smooth_under). Past the edge of a sidewalk (or a highway's verge)
## the smoothing fades out over this many metres into the untouched ground.
const SMOOTH_BLEND := 4.0
## The street's surface is fitted from the middle of its roadway, this share
## of the way out to the curb either side: the map's streets are often wider
## than the real ones, and their edges lie over the real street's ditch,
## curb or lawn.
const SMOOTH_CORE := 0.6


## Smooths the ground under every street (bridges aside), sidewalks and
## verges included, so the street surface, its curbs and everything that
## stands on it follow one smooth surface instead of every bump of the
## lidar. Only the roadways are fitted from, so a ditch, a bank or the
## real curb beside the road doesn't pull it down or up; the sidewalks and
## verges follow the roadway (so the curb is the same height all along),
## and the smoothing fades out past them and round the ends of bridges.
## Run once after seat_bridges, before any chunk is built.
static func smooth_streets(net: RoadNetwork, terrain: Terrain) -> void:
	if terrain.is_flat():
		return
	var nx := terrain.nx
	var nz := terrain.nz
	var sp := terrain.spacing
	var org := terrain.origin
	# How much each grid point is smoothed (255 = fully) and whether it's
	# on a roadway (averaged from); keys lists every point touched, sorted
	# into tiles (Terrain.smooth_under).
	var wt := PackedByteArray()
	wt.resize(nx * nz)
	var src := PackedByteArray()
	src.resize(nx * nz)
	var keys := PackedInt64Array()
	# The first street smoothing each point (its place in `order`, plus
	# one), to find where streets come near each other.
	var owner := PackedInt32Array()
	owner.resize(nx * nz)
	var tiles_x := ceili(float(nx) / Terrain.SMOOTH_TILE)
	var before := {}
	for nid: String in net.bridge_end_h.keys():
		before[nid] = terrain.h2(net.nodes[nid])
	# Bridges go last: the smoothing fades out round them, so the street
	# meets the deck where seat_bridges put it, and the ground under them
	# (a river bank, the gap the lidar leaves) is never averaged in.
	var order: Array[RoadNetwork.RoadEdge] = []
	for e in net.edges:
		if not e.bridge:
			order.append(e)
	for e in net.edges:
		if e.bridge:
			order.append(e)
	var index := {}
	for j in order.size():
		index[order[j]] = j + 1
	var ei := 0
	for e in order:
		ei += 1
		if e.points.size() < 2:
			continue
		var others := _other_levels(net, e, terrain, index)
		var walk := maxf(e.walk(1), e.walk(-1))
		var on := e.half_width
		var core2 := on * on * SMOOTH_CORE * SMOOTH_CORE
		var full := e.half_width + (VERGE if e.is_highway() else walk)
		var reach := full + SMOOTH_BLEND
		var on2 := on * on
		var full2 := full * full
		var reach2 := reach * reach
		var under := _under(net, e) if e.bridge else ([] as Array[RoadNetwork.RoadEdge])
		var deck_a := not e.bridge and net.bridge_end_h.has(e.a)
		var deck_b := not e.bridge and net.bridge_end_h.has(e.b)
		for i in range(e.points.size() - 1):
			var s0 := e.points[i]
			var d := e.points[i + 1] - s0
			var l2 := maxf(d.length_squared(), 1e-6)
			var lo := (Vector2(minf(s0.x, s0.x + d.x), minf(s0.y, s0.y + d.y)) - Vector2(reach, reach) - org) / sp
			var hi := (Vector2(maxf(s0.x, s0.x + d.x), maxf(s0.y, s0.y + d.y)) + Vector2(reach, reach) - org) / sp
			for iz in range(maxi(0, ceili(lo.y)), mini(nz - 1, floori(hi.y)) + 1):
				var pz := org.y + iz * sp - s0.y
				var row := iz * nx
				var span := _capsule_row(d, l2, pz, reach)
				for ix in range(maxi(0, ceili((s0.x + span.x - org.x) / sp)), mini(nx - 1, floori((s0.x + span.y - org.x) / sp)) + 1):
					var px := org.x + ix * sp - s0.x
					var t_raw := (px * d.x + pz * d.y) / l2
					# Past the end of a street where it runs onto a bridge
					# is the bridge's (and the street under it): the round
					# end of the approach would average the embankment top
					# into the street below.
					if (t_raw < 0.0 and i == 0 and deck_a) or (t_raw > 1.0 and i == e.points.size() - 2 and deck_b):
						continue
					var t := clampf(t_raw, 0.0, 1.0)
					var qx := px - d.x * t
					var qz := pz - d.y * t
					var dd := qx * qx + qz * qz
					if dd >= reach2:
						continue
					var k := row + ix
					var w := 255
					if dd > full2:
						w = int(254.0 * (reach - sqrt(dd)) / SMOOTH_BLEND)
					if e.bridge:
						# Only round the ends, where the deck meets the ground:
						# a street passing under the middle of the span is
						# smoothed like any other (left raw, its sidewalks
						# tilted up the embankments either side).
						var pg := Vector2(org.x + ix * sp, org.y + iz * sp)
						if minf(pg.distance_squared_to(e.points[0]), pg.distance_squared_to(e.points[e.points.size() - 1])) > reach2:
							continue
						# Nor over a street passing underneath: it stays level
						# curb to curb right up to the abutments.
						var below := false
						for u in under:
							below = below or RoadNetwork.distance_across_edge(u, pg) < u.half_width + maxf(u.walk(1), u.walk(-1)) + 0.5
						if below:
							continue
						if wt[k] != 0 and 255 - w < wt[k]:
							wt[k] = 255 - w
						src[k] = 0
						continue
					if w <= 0:
						continue
					if owner[k] == 0:
						owner[k] = ei
					elif owner[k] != ei and others.has(owner[k]):
						src[k] |= 8 # near a street at another level
					if wt[k] == 0:
						var tile := (iz / Terrain.SMOOTH_TILE) * tiles_x + ix / Terrain.SMOOTH_TILE
						keys.append((tile << 32) | k)
					if w > wt[k]:
						wt[k] = w
					if dd <= on2:
						src[k] |= 4 # on a roadway
						if dd <= core2:
							src[k] |= 1
	owner = PackedInt32Array()
	# A roadway point near another street as well may be beside a road at
	# another level (Terrain.SMOOTH_KEEP).
	for key in keys:
		var k := key & 0xffffffff
		if src[k] & 12 == 12:
			src[k] |= 2
	terrain.smooth_under(keys, wt, src)
	wt = PackedByteArray()
	src = PackedByteArray()
	keys = PackedInt64Array()
	grade_banks(net, terrain)
	_level_approaches(net, terrain)
	# Bridge decks move with the street at their ends (if it moved at all).
	for nid: String in before.keys():
		net.bridge_end_h[nid] = float(net.bridge_end_h[nid]) + terrain.h2(net.nodes[nid]) - float(before[nid])


## How far along a street from a bridge's end its sidewalks are levelled
## with its roadway (_level_approaches), and how far off level they may be.
const APPROACH_LEVEL := 16.0
const APPROACH_TOL := 0.1


## Next to a bridge's end the street running onto it stands on the
## embankment seat_bridges built, often over a road the bridge crosses: the
## smoothing fits its plane to both (they share its 8 m blocks), and dragged
## the approach's sidewalks down into a trough between the embankment and
## the bank under the deck, with the grass round standing up over the
## slabs (Oak Drive's bridge over the Arterial Highway). There the ground
## under each sidewalk (and a grid step behind it) is put level with the
## roadway beside it (within APPROACH_TOL), as a sidewalk is laid. After
## grade_banks, which there would split the difference between the
## embankment and the cutting of the road below.
static func _level_approaches(net: RoadNetwork, terrain: Terrain) -> void:
	var sp := terrain.spacing
	var org := terrain.origin
	for nid: String in net.bridge_end_h:
		var c: Vector2 = net.nodes[nid]
		for inc: RoadNetwork.Incident in net.incidents.get(nid, []):
			var e := inc.edge
			if e.bridge or e.points.size() < 2:
				continue
			var walk := maxf(e.walk(1), e.walk(-1))
			if walk <= 0.0:
				continue
			var full := e.half_width + walk
			var far: Vector2 = e.points[1] if inc.at_start else e.points[e.points.size() - 2]
			var dir := (far - c).normalized()
			var reach := APPROACH_LEVEL + full
			var lo := ((c - Vector2(reach, reach)) - org) / sp
			var hi := ((c + Vector2(reach, reach)) - org) / sp
			for iz in range(maxi(0, ceili(lo.y)), mini(terrain.nz - 1, floori(hi.y)) + 1):
				for ix in range(maxi(0, ceili(lo.x)), mini(terrain.nx - 1, floori(hi.x)) + 1):
					var p := org + Vector2(ix, iz) * sp
					# Measured off the street's first stretch from the
					# bridge's end, and a couple of grid steps back onto the
					# bridge's side of it: the ground under the sidewalk's
					# last slabs is the grid points either side of the end.
					var d := p - c
					var t := d.dot(dir)
					var across := absf(d.cross(dir))
					if t < -2.0 * sp or t > APPROACH_LEVEL:
						continue
					if across <= e.half_width or across > full + sp:
						continue
					# Nor the ground beside a street the bridge crosses.
					var other := false
					for u: RoadNetwork.RoadEdge in net.edges_near(Rect2(p - Vector2(1, 1), Vector2(2, 2))):
						if u != e and not u.bridge and RoadNetwork.distance_across_edge(u, p) < u.half_width + maxf(u.walk(1), u.walk(-1)) + APRON_W + sp:
							other = true
							break
					if other:
						continue
					var along := clampf(t, 0.0, e.length) if inc.at_start else clampf(e.length - t, 0.0, e.length)
					var mid: Vector2 = RoadNetwork.sample(e.points, along)[0]
					var level := terrain.h2(mid)
					var h := terrain.grid_h(ix, iz)
					var want := clampf(h, level - APPROACH_TOL, level + APPROACH_TOL)
					if absf(want - h) > 0.01:
						terrain.set_grid(ix, iz, want)


## How the ground beside a street is graded (grade_banks): for BANK_SHELF
## metres past the street's edge (the back of the sidewalk, the edge of a
## roadway with none, or a highway's verge) it stays within BANK_TOL of the
## edge's height (BANK_CUT_SHELF above it), and past that it may fall away
## from it no steeper than
## BANK_FILL (1 in 3, the slope of a real road's embankment, one a car
## that runs off it can come back from) and rise above it no steeper than
## BANK_CUT (1 in 2, a cutting's back slope). Ground the survey has inside
## those slopes is left as it is.
const BANK_SHELF := 1.5
## Ground rising off a street stays down at the edge's level further out
## (a cutting's ditch): the ground is drawn on a 4 m grid, and a bank rising
## any sooner came up through the sidewalk between its points.
const BANK_CUT_SHELF := 3.0
const BANK_TOL := 0.1
## Next to the edge the ground stays below the apron (the grass sloping
## down off the street, APRON_DROP over APRON_W) as the ground is drawn
## (GROUND_DROP low), so it never comes up over it in a ragged edge: this
## much above the street's edge there, falling BANK_UNDER_FALL over APRON_W
## (the apron's fall less GROUND_DROP, and a couple of centimetres to spare).
const BANK_UNDER := 0.06
const BANK_UNDER_FALL := 0.08
const BANK_FILL := 1.0 / 3.0
const BANK_CUT := 0.5
## How far past the edge the grading reaches: a street on a bank up to
## about 7 m high gets its whole embankment.
const BANK_REACH := 24.0
## Graded out this far first (grade_banks), and further only where needed.
const BANK_NEAR := 6.0
## Ground below this (the harbour, a river) is never raised by the grading,
## nor lowered under it: the shore stays where it is.
const BANK_SHORE := Terrain.WATER_Y + 0.3


## Grades the ground beside every street (bridges aside) into banks a car
## can drive down and that look like a road built on the land, where the
## survey (or the smoothing under the street) leaves the street standing on
## a wall of ground above the grass beside it, or cut into a bank that rises
## straight off its edge. Without it a lawn could fall a metre in the 2 m
## past a sidewalk, and the ground rising beside a country road came up
## through the asphalt between the ground's grid points.
##
## Each grid point near a street gets the band of heights each street near
## it allows (the street's edge height there, BANK_TOL either way out to
## BANK_SHELF, widening by BANK_FILL down and BANK_CUT up with every metre
## past it); a point is moved into the band all of them allow, or, where two
## streets at different levels ask for more than they can both have (a
## ramp beside the highway, a bridge's approach above the road under it),
## onto a slope from one's height to the other's, by how near each is.
## Points on a street, its
## sidewalks or verge, or under a bridge are left alone. Run by
## smooth_streets, after the smoothing.
static func grade_banks(net: RoadNetwork, terrain: Terrain) -> void:
	if terrain.is_flat():
		return
	var nx := terrain.nx
	var nz := terrain.nz
	var sp := terrain.spacing
	var org := terrain.origin
	# Per grid point, the band allowed so far: the lowest (low 16 bits) and
	# highest (high 16 bits) height, in centimetres offset by 32768.
	const OPEN := -65536 # 0xffff0000: lowest 0 (-327 m), highest 65535 (+327 m)
	var band := PackedInt32Array()
	band.resize(nx * nz)
	band.fill(OPEN)
	# And how far past its edge the street setting each end of the band is
	# (decimetres, lowest end in the low 16 bits): where two streets ask for
	# more than they can both have, the one nearer gets nearer its way.
	var reach_of := PackedInt32Array()
	reach_of.resize(nx * nz)
	# Grid points on a street, its sidewalks or verge (or under a bridge).
	var on := PackedByteArray()
	on.resize(nx * nz)
	var touched := PackedInt32Array()
	# Junctions are street too (their corners reach past every street's edge).
	for nid: String in net.junction_polys:
		var poly: PackedVector2Array = net.junction_polys[nid]
		if poly.size() < 3:
			continue
		var box := Rect2(poly[0], Vector2.ZERO)
		for q in poly:
			box = box.expand(q)
		for iz in range(maxi(0, ceili((box.position.y - org.y) / sp)), mini(nz - 1, floori((box.end.y - org.y) / sp)) + 1):
			for ix in range(maxi(0, ceili((box.position.x - org.x) / sp)), mini(nx - 1, floori((box.end.x - org.x) / sp)) + 1):
				if Geometry2D.is_point_in_polygon(org + Vector2(ix, iz) * sp, poly):
					on[iz * nx + ix] = 1
	# Each segment is graded out to BANK_NEAR past its edge first, and
	# only where the ground out there was still outside its band (a bank
	# the grading hasn't finished) on out to BANK_REACH: most streets stand
	# on ground that's fine a few metres out.
	var work: Array = [] # [edge, segment, from, to]
	for e in net.edges:
		if e.points.size() >= 2:
			for i in e.points.size() - 1:
				work.append([e, i, 0.0, BANK_NEAR])
	var wi := 0
	while wi < work.size():
		var item: Array = work[wi]
		wi += 1
		var e: RoadNetwork.RoadEdge = item[0]
		var i: int = item[1]
		var r_in: float = item[2]
		var full := PackedFloat32Array([0.0, 0.0])
		var top := PackedFloat32Array([0.0, 0.0]) # where the apron starts, over the edge
		for k in 2:
			var side := 1 if k == 0 else -1
			var w := e.walk(side)
			if w > 0.0:
				top[k] = SW_H
			if w <= 0.0 and e.is_highway() and not e.bridge:
				w = VERGE
				top[k] = 0.5 # the verge's own slope; no apron to stay under
			full[k] = e.half_width + maxf(w, 0.0)
		var most := maxf(full[0], full[1])
		var reach := most if e.bridge else most + float(item[3])
		var reach2 := reach * reach
		var inner2 := -1.0 if r_in <= 0.0 else (most + r_in) * (most + r_in)
		var last := e.points.size() - 2
		var s0 := e.points[i]
		var d := e.points[i + 1] - s0
		var l2 := maxf(d.length_squared(), 1e-6)
		var dn := d / sqrt(l2)
		# The edge's height either side, every metre along the segment.
		var len := sqrt(l2)
		var stations := maxi(1, ceili(len))
		var edge_h := PackedFloat32Array()
		edge_h.resize((stations + 1) * 2)
		for j in stations + 1:
			var c := s0 + d * (float(j) / stations)
			edge_h[j * 2] = terrain.h2(c + Vector2(-dn.y, dn.x) * full[0])
			edge_h[j * 2 + 1] = terrain.h2(c - Vector2(-dn.y, dn.x) * full[1])
		var far := false # ground still outside its band in the outer metres
		var open_a := i == 0 and net.degree(e.a) <= 1
		var open_b := i == last and net.degree(e.b) <= 1
		var r_inner := most + r_in
		var lo := (Vector2(minf(s0.x, s0.x + d.x), minf(s0.y, s0.y + d.y)) - Vector2(reach, reach) - org) / sp
		var hi := (Vector2(maxf(s0.x, s0.x + d.x), maxf(s0.y, s0.y + d.y)) + Vector2(reach, reach) - org) / sp
		for iz in range(maxi(0, ceili(lo.y)), mini(nz - 1, floori(hi.y)) + 1):
			var pz := org.y + iz * sp - s0.y
			var row := iz * nx
			var span := _capsule_row(d, l2, pz, reach)
			var x0 := maxi(0, ceili((s0.x + span.x - org.x) / sp))
			var x1 := mini(nx - 1, floori((s0.x + span.y - org.x) / sp))
			# On a later pass, only the ring past the last one's reach.
			var gap := Vector2i(1, 0)
			if r_in > 0.0:
				var inner := _capsule_row(d, l2, pz, r_inner)
				if inner.x < inner.y:
					gap = Vector2i(ceili((s0.x + inner.x - org.x) / sp) + 1, floori((s0.x + inner.y - org.x) / sp) - 1)
			for ix in range(x0, x1 + 1):
				if ix >= gap.x and ix <= gap.y:
					continue
				var px := org.x + ix * sp - s0.x
				var t_raw := (px * d.x + pz * d.y) / l2
				# Past the ends the streets and the junction there take over,
				# save at a dead end.
				if (t_raw < 0.0 and i == 0 and not open_a) or (t_raw > 1.0 and i == last and not open_b):
					continue
				# A bridge keeps the ground under its deck as it is, but not
				# round its ends: the approach grades its embankment there.
				if e.bridge and ((t_raw < 0.0 and i == 0) or (t_raw > 1.0 and i == last)):
					continue
				var t := clampf(t_raw, 0.0, 1.0)
				var qx := px - d.x * t
				var qz := pz - d.y * t
				var dd := qx * qx + qz * qz
				if dd >= reach2 or dd < inner2:
					continue
				var k := row + ix
				var side_k := 0 if qx * -dn.y + qz * dn.x > 0.0 else 1
				var dist := sqrt(dd)
				var edge: float = full[side_k]
				if e.bridge or dist <= edge:
					on[k] = 1
					continue
				var fj := t * stations
				var j0 := mini(int(fj), stations - 1)
				var h_edge := lerpf(edge_h[j0 * 2 + side_k], edge_h[(j0 + 1) * 2 + side_k], fj - j0)
				var h_lo := h_edge - BANK_TOL - maxf(dist - edge - BANK_SHELF, 0.0) * BANK_FILL
				# Right by the edge, no higher than the apron (drawn
				# GROUND_DROP low) so the grass never comes up over it.
				var x := dist - edge
				var h_hi := h_edge + minf(BANK_TOL, top[side_k] + BANK_UNDER - BANK_UNDER_FALL * minf(x, 2.0) / APRON_W) + maxf(x - BANK_CUT_SHELF, 0.0) * BANK_CUT
				if dist > reach - 3.0 and not far:
					var h := terrain.grid_h(ix, iz)
					far = h < h_lo - 0.05 or h > h_hi + 0.05
				var b_lo := clampi(int(h_lo * 100.0) + 32768, 0, 65535)
				var b_hi := clampi(int(h_hi * 100.0) + 32768, 0, 65535)
				var v := band[k]
				if v == OPEN:
					touched.append(k)
				var c_lo := v & 0xffff
				var c_hi := (v >> 16) & 0xffff
				if b_lo > c_lo or b_hi < c_hi:
					var dm := clampi(int((dist - edge) * 10.0), 1, 65535)
					var r := reach_of[k]
					if b_lo > c_lo:
						c_lo = b_lo
						r = (r & ~0xffff) | dm
					if b_hi < c_hi:
						c_hi = b_hi
						r = (r & 0xffff) | (dm << 16)
					reach_of[k] = r
					band[k] = (c_hi << 16) | c_lo
		if far and not e.bridge and float(item[3]) < BANK_REACH:
			work.append([e, i, float(item[3]), minf(float(item[3]) * 2.0, BANK_REACH)])
	for k in touched:
		if on[k] != 0:
			continue
		var v := band[k]
		var b_lo := ((v & 0xffff) - 32768) * 0.01
		var b_hi := (((v >> 16) & 0xffff) - 32768) * 0.01
		var ix := k % nx
		var iz := k / nx
		var h := terrain.grid_h(ix, iz)
		var want := clampf(h, b_lo, b_hi)
		if b_lo > b_hi:
			# Between a street above (wanting the ground up at b_lo) and one
			# below (down at b_hi): a slope from one to the other.
			var r := reach_of[k]
			var d_lo := float(r & 0xffff)
			var d_hi := float((r >> 16) & 0xffff)
			want = (b_lo * d_hi + b_hi * d_lo) / maxf(d_lo + d_hi, 1.0)
		if h < BANK_SHORE:
			want = minf(want, h) # never raised out of the water
		elif want < BANK_SHORE:
			want = BANK_SHORE # nor lowered into it
		if absf(want - h) >= 0.01:
			terrain.set_grid(ix, iz, want)


## The streets near e (their places in `index`) whose roadway is at
## another level from e's where they come near it: further above or below
## than a street climbing at 1 in 10 from e's edge would be (a ramp beside
## the highway, a street along the foot of a bank under another).
## Streets meeting e at a junction are at its level there and left out,
## unless they climb away from it that steeply alongside.
static func _other_levels(net: RoadNetwork, e: RoadNetwork.RoadEdge, terrain: Terrain, index: Dictionary) -> Dictionary:
	var out := {}
	var reach_e := e.half_width + maxf(maxf(e.walk(1), e.walk(-1)), VERGE) + SMOOTH_BLEND
	for o in net.edges_near(e.bounds.grow(reach_e + 20.0)):
		if o == e or o.bridge or o.points.size() < 2:
			continue
		var reach := reach_e + o.half_width + maxf(maxf(o.walk(1), o.walk(-1)), VERGE) + SMOOTH_BLEND
		var ob := o.bounds.grow(reach)
		var stations := PackedVector2Array()
		for i in e.points.size() - 1:
			var a := e.points[i]
			var b := e.points[i + 1]
			var n := maxi(1, ceili(a.distance_to(b) / 4.0))
			for k in n + (1 if i == e.points.size() - 2 else 0):
				var p := a.lerp(b, float(k) / n)
				if ob.has_point(p):
					stations.append(p)
		for p in stations:
			var best := INF
			var q := p
			for i in o.points.size() - 1:
				var c := Geometry2D.get_closest_point_to_segment(p, o.points[i], o.points[i + 1])
				var dc := c.distance_squared_to(p)
				if dc < best:
					best = dc
					q = c
			var dist := sqrt(best)
			if dist >= reach:
				continue
			var gap := maxf(dist - e.half_width - o.half_width, 0.0)
			if absf(terrain.h2(p) - terrain.h2(q)) > 0.4 + 0.1 * gap:
				out[index[o]] = true
				break
	return out


## Streets passing under bridge b: ground-level streets whose centreline
## crosses its deck without meeting it.
static func _under(net: RoadNetwork, b: RoadNetwork.RoadEdge) -> Array[RoadNetwork.RoadEdge]:
	var out: Array[RoadNetwork.RoadEdge] = []
	for u in net.edges_near(b.bounds.grow(b.half_width)):
		if u.bridge or u.a == b.a or u.a == b.b or u.b == b.a or u.b == b.b:
			continue
		var hit := false
		for i in b.points.size() - 1:
			for j in u.points.size() - 1:
				hit = hit or Geometry2D.segment_intersects_segment(b.points[i], b.points[i + 1], u.points[j], u.points[j + 1]) != null
		if hit:
			out.append(u)
	return out


## Where the line z = pz crosses the capsule of radius r round the segment
## from (0, 0) to d (l2 = its length squared): (from x, to x), or an empty
## span (x > y) if it misses.
static func _capsule_row(d: Vector2, l2: float, pz: float, r: float) -> Vector2:
	var lo := INF
	var hi := -INF
	# The round ends.
	for c: Vector2 in [Vector2.ZERO, d]:
		var dz := pz - c.y
		if absf(dz) < r:
			var hx := sqrt(r * r - dz * dz)
			lo = minf(lo, c.x - hx)
			hi = maxf(hi, c.x + hx)
	# The straight part: within r of the line, and between the ends.
	var a := -INF
	var b := INF
	var rl := r * sqrt(l2)
	if absf(d.y) > 1e-9:
		var u := (pz * d.x - rl) / d.y
		var v := (pz * d.x + rl) / d.y
		a = maxf(a, minf(u, v))
		b = minf(b, maxf(u, v))
	elif absf(pz * d.x) >= rl:
		return Vector2(lo, hi)
	if absf(d.x) > 1e-9:
		var u := -pz * d.y / d.x
		var v := (l2 - pz * d.y) / d.x
		a = maxf(a, minf(u, v))
		b = minf(b, maxf(u, v))
	elif pz * d.y < 0.0 or pz * d.y > l2:
		return Vector2(lo, hi)
	if a < b:
		lo = minf(lo, a)
		hi = maxf(hi, b)
	return Vector2(lo, hi)


## Builds this chunk's streets under a new Node3D and returns it.
func build() -> Node3D:
	var root := Node3D.new()
	root.name = "Streets"
	_brick_edges = net.brick_edges
	_asphalt.use_uv2 = true
	_concrete.use_uv2 = true
	var near := net.edges_near(rect.grow(4.0))
	for e in near:
		_set_bridge(e)
		_road_strip(e)
		_sidewalks(e)
		for side: int in [1, -1]:
			_apron(e, side)
		for nid: String in [e.a, e.b]:
			if _rounds_end(e, nid):
				_round_end(e, nid == e.a)
		if not lod:
			_paint_edge = e
			_markings(e)
			_paint_edge = null
			if e.bridge:
				_bridge_sides(e)
				_abutments(e)
		if e.bridge:
			_bridge_soffit(e)
	_bridge = null
	var done := {}
	for e in near:
		for nid: String in [e.a, e.b]:
			if done.has(nid) or not net.junction_polys.has(nid):
				continue
			done[nid] = true
			_junction_fill(nid)
			_corner_rounds(nid)
	if not lod:
		_crosswalks()
	_islands()

	var mats := Materials.get_shared()
	_add_mesh(root, "Asphalt", _asphalt, mats.asphalt, false)
	_add_mesh(root, "BrickStreets", _brick, mats.brick_road, false)
	# No shadow from the sidewalks: all they'd cast is a 15 cm lip at the
	# curb, and they're the biggest street mesh to draw again per cascade.
	_add_mesh(root, "Sidewalks", _concrete, mats.concrete, false)
	_add_mesh(root, "Verges", _gravel, mats.lot_ground, false)
	_add_mesh(root, "CentreLines", _yellow, mats.paint_yellow, false)
	_add_mesh(root, "LaneLines", _white, mats.paint_white, false)
	_add_mesh(root, "RedCrosswalks", _red, mats.paint_red, false)
	_add_mesh(root, "Parapets", _parapets, mats.concrete, true)
	_add_mesh(root, "Islands", _island, mats.grass, false)
	if lod:
		return root

	var faces := PackedVector3Array()
	faces.append_array(_asphalt.faces())
	faces.append_array(_brick.faces())
	faces.append_array(_concrete.faces())
	faces.append_array(_island.faces())
	if not faces.is_empty():
		var body := StaticBody3D.new()
		body.name = "StreetCollision"
		body.collision_layer = Layers.GROUND
		body.collision_mask = 0
		# The physics engine lets the odd ray through exactly on the edge
		# between two triangles (one in a couple of thousand within half a
		# millimetre of one), down to the ground carved away below. A second
		# copy of every face, a hair lower and shifted so none of its edges
		# line up with the first's, catches those.
		var n := faces.size()
		faces.resize(n * 2)
		const UNDER := Vector3(0.011, -0.002, 0.007)
		for i in n:
			faces[n + i] = faces[i] + UNDER
		body.add_child(_local_shape(faces, body))
		root.add_child(body)
	if not apron.is_empty():
		# Driven on as the ground beside it: ChunkBuilder gives it the
		# chunk's ground map (lawn, mud, sand).
		var grass := StaticBody3D.new()
		grass.name = "ApronCollision"
		grass.collision_layer = Layers.GROUND
		grass.collision_mask = 0
		# With a second copy a hair lower, as the street's (above): a ray
		# (a wheel) exactly on the seam with the sidewalk would otherwise
		# fall through to the carved ground.
		var af := _apron_feel.faces().duplicate()
		var an := af.size()
		af.resize(an * 2)
		for i in an:
			af[an + i] = af[i] + Vector3(0.011, -0.002, 0.007)
		grass.add_child(_local_shape(af, grass))
		root.add_child(grass)
	if not _parapets.is_empty():
		var walls := StaticBody3D.new()
		walls.name = "BridgeWalls"
		walls.collision_layer = Layers.SOLID
		walls.collision_mask = 0
		walls.add_child(_local_shape(_parapets.faces(), walls))
		root.add_child(walls)
	return root


## A collision shape of `faces` (world positions) for `body`, which it puts
## in the middle of the chunk with the faces relative to it, so the physics
## engine (single precision) works with small numbers rather than positions
## kilometres from the origin.
func _local_shape(faces: PackedVector3Array, body: StaticBody3D) -> CollisionShape3D:
	var c := rect.get_center()
	var at := Vector3(c.x, 0.0, c.y)
	body.position = at
	for i in faces.size():
		faces[i] -= at
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(faces)
	var cs := CollisionShape3D.new()
	cs.shape = shape
	return cs


func _add_mesh(root: Node3D, mesh_name: String, kit: MeshKit, mat: Material, shadows: bool) -> void:
	if kit.is_empty() or ChunkBuilder.server_build():
		return
	var mi := MeshInstance3D.new()
	mi.name = mesh_name
	# Indexed: shared corners, about a third fewer vertices to transform and
	# store. Indexing doesn't move a vertex, so the layers laid on one
	# another (asphalt, paint) still line up exactly.
	mi.mesh = kit.commit_indexed(null, mat)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# A chunk with only a stub of a line (a few metres of centre line at a
	# corner) is a small mesh: give it a draw distance like any (W4).
	if mi.mesh.get_aabb().size.length() < 6.0:
		WorldLod.limit(mi)
	root.add_child(mi)


# --- asphalt -----------------------------------------------------------------------

## Worked out once at startup, after the network: brick streets and where the
## crosswalks go.
static func prepare(net: RoadNetwork, data: StreetData) -> void:
	find_brick_edges(net, data)
	find_crosswalks(net, data)
	find_signal_nodes(net, data)
	# The bus stops (their signs are built with the street furniture, on
	# the chunk threads).
	TransitStops.prepare(net, data)


## Junctions run by traffic lights: the junction (3 or more streets) nearest
## each OSM traffic-signal point, or signalled crossing, within 30 m.
static func find_signal_nodes(net: RoadNetwork, data: StreetData) -> void:
	net.signal_nodes.clear()
	var sources := data.points_of_type("highway=traffic_signals")
	for p in data.points_of_type("highway=crossing"):
		if str(p.tags.get("crossing", "")) == "traffic_signals":
			sources.append(p)
	for p in sources:
		var best := ""
		var best_d := 30.0
		for e in net.edges_near(Rect2(p.pos - Vector2(30, 30), Vector2(60, 60))):
			for nid: String in [e.a, e.b]:
				if net.degree(nid) < 3 or net.splits.has(nid):
					continue
				var d := p.pos.distance_to(net.nodes[nid])
				# A lane or lot entrance beside a crossroads doesn't take its
				# lights, unless it's the only junction there.
				if net.major_degree(nid) < 3:
					d += 15.0
				if d < best_d:
					best_d = d
					best = nid
		if best != "":
			net.signal_nodes[best] = true


## Zebra crossings from the OSM crossing points, as distances along their
## streets (net.crosswalks). Each is kept out of the junction box, and two
## that would overlap are made one.
static func find_crosswalks(net: RoadNetwork, data: StreetData) -> void:
	net.crosswalks.clear()
	for p in data.points_of_type("highway=crossing"):
		var kind := str(p.tags.get("crossing", ""))
		if kind == "unmarked" or kind == "no":
			continue
		var hit := net.nearest_on_streets(p.pos, 1.5)
		if hit.is_empty():
			continue
		var e: RoadNetwork.RoadEdge = hit["edge"]
		if e.is_highway() or e.roundabout:
			continue
		var r := _crosswalk_range(net, e)
		if r.y < r.x:
			continue
		var along := clampf(float(hit["along"]), r.x, r.y)
		if _crosswalk_overlapped(net, e, along):
			continue
		var list: Array = net.crosswalks.get(e, [])
		var clash := false
		for d: float in list:
			clash = clash or absf(d - along) < CROSSWALK_DEPTH + 1.0
		if not clash:
			list.append(along)
			net.crosswalks[e] = list
	_line_up_twins(net)


## Where along e a crosswalk can go: clear of the junction boxes at both
## ends (x to y; empty if y < x).
static func _crosswalk_range(net: RoadNetwork, e: RoadNetwork.RoadEdge) -> Vector2:
	var lo := net.mouth_distance(e.a, net.incident_index(e.a, e, true)) + CROSSWALK_DEPTH * 0.5 + 0.3
	var hi := e.length - net.mouth_distance(e.b, net.incident_index(e.b, e, false)) - CROSSWALK_DEPTH * 0.5 - 0.3
	return Vector2(lo, hi)


## How far along e the nearest point to p is.
static func _along_of(e: RoadNetwork.RoadEdge, p: Vector2) -> float:
	var best := INF
	var out := 0.0
	var run := 0.0
	for i in range(e.points.size() - 1):
		var q := Geometry2D.get_closest_point_to_segment(p, e.points[i], e.points[i + 1])
		if p.distance_to(q) < best:
			best = p.distance_to(q)
			out = run + e.points[i].distance_to(q)
		run += e.points[i].distance_to(e.points[i + 1])
	return out


## A crossing over a divided road is mapped once on each half, each placed
## on its own; left alone they land a few metres apart and square to their
## own half, and where the halves meet at an angle the stripes cross. Move
## one of the two onto the other's line, so it reads as one crossing.
static func _line_up_twins(net: RoadNetwork) -> void:
	var done := {}
	for e: RoadNetwork.RoadEdge in net.crosswalks.keys():
		if e.oneway == 0:
			continue
		var list: Array = net.crosswalks[e]
		for i in list.size():
			var s: Array = RoadNetwork.sample(e.points, list[i])
			var p: Vector2 = s[0]
			for o in net.edges_near(Rect2(p - Vector2(15, 15), Vector2(30, 30))):
				if o == e or o.oneway == 0 or done.has(o) or not net.crosswalks.has(o):
					continue
				var olist: Array = net.crosswalks[o]
				for j in olist.size():
					var t: Array = RoadNetwork.sample(o.points, olist[j])
					var q: Vector2 = t[0]
					# The other half of the same road: close by, running the other way
					# (the name can change at the junction, as Malpeque Road does).
					if p.distance_to(q) > 15.0 or (s[1] as Vector2).dot(t[1]) > -0.7:
						continue
					var ro := _crosswalk_range(net, o)
					var re := _crosswalk_range(net, e)
					var on_o := _along_of(o, p)
					var on_e := _along_of(e, q)
					if on_o >= ro.x and on_o <= ro.y:
						olist[j] = on_o
					elif on_e >= re.x and on_e <= re.y:
						list[i] = on_e
					else:
						# Both are against a junction: slide the pair along together
						# to the nearest place both fit.
						for k in range(1, 21):
							var hit := false
							for sgn: float in [1.0, -1.0]:
								var a: float = list[i] + sgn * k * 0.5
								if a < re.x or a > re.y:
									continue
								var b := _along_of(o, RoadNetwork.sample(e.points, a)[0])
								if b >= ro.x and b <= ro.y:
									list[i] = a
									olist[j] = b
									hit = true
									break
							if hit:
								break
		done[e] = true

## True if another roadway lies over the crosswalk at `along` on e, as
## where a slip road peels off beside a divided road: the stripes would be
## drawn across both at different angles, crossing each other.
static func _crosswalk_overlapped(net: RoadNetwork, e: RoadNetwork.RoadEdge, along: float) -> bool:
	for dl: float in [-CROSSWALK_DEPTH * 0.5, CROSSWALK_DEPTH * 0.5]:
		var s: Array = RoadNetwork.sample(e.points, clampf(along + dl, 0.0, e.length))
		var n := RoadNetwork._perp(s[1])
		for side: float in [-1.0, 0.0, 1.0]:
			if net.road_at(s[0] + n * side * maxf(e.half_width - 0.5, 0.0), e, 0.3, true) != null:
				return true
	return false

## Stretches of street paved in brick, from map_config.json "brick_streets":
## each entry names a street and the two cross streets it runs between.
## Worked out once at startup into net.brick_edges.
static func find_brick_edges(net: RoadNetwork, data: StreetData) -> void:
	for spec: Dictionary in data.config.get("brick_streets", []):
		var street := str(spec.get("street", ""))
		var a := net.find_junction(street, str(spec.get("from", "")))
		var b := net.find_junction(street, str(spec.get("to", "")))
		if a == "" or b == "":
			push_warning("RoadMesher: brick street %s not found" % street)
			continue
		var pa: Vector2 = net.nodes[a]
		var pb: Vector2 = net.nodes[b]
		var ab := pb - pa
		for e in net.edges_near(Rect2(pa, Vector2.ZERO).expand(pb).grow(10.0)):
			if e.name != street:
				continue
			var mid: Vector2 = RoadNetwork.sample(e.points, e.length * 0.5)[0]
			var t := (mid - pa).dot(ab) / ab.length_squared()
			if t > 0.0 and t < 1.0:
				net.brick_edges[e] = true


## The roadway between the curbs. UV2 tells the asphalt shader where across
## the street each point is: x = metres from the right-hand curb, y = the
## street's half width (negative on one-way streets), so it can wear the
## wheel paths and dirty the gutters.
func _road_strip(e: RoadNetwork.RoadEdge) -> void:
	var lines := _densify(net.side_line(e, 1, RoadNetwork.Level.CURB), net.side_line(e, -1, RoadNetwork.Level.CURB))
	var right: PackedVector2Array = lines[0]
	var left: PackedVector2Array = lines[1]
	var kit := _brick if _brick_edges.has(e) else _asphalt
	var hw := e.half_width * (-1.0 if e.oneway != 0 else 1.0)
	for i in range(right.size() - 1):
		var m0 := (right[i] + left[i]) * 0.5
		var m1 := (right[i + 1] + left[i + 1]) * 0.5
		var w0 := right[i].distance_to(left[i])
		var w1 := right[i + 1].distance_to(left[i + 1])
		# Where another roadway (or a junction box) is drawn on top, this one
		# still goes in, a little lower, so a ragged edge of the one on top
		# never leaves a hole down to the grass.
		var lr := SUNK if _roadway_covered((right[i] + right[i + 1] + m0 + m1) * 0.25, e) else 0.0
		_ground_quad2(kit, right[i], right[i + 1], m1, m0, Vector2(0.0, hw), Vector2(0.0, hw), Vector2(w1 * 0.5, hw), Vector2(w0 * 0.5, hw), lr)
		var ll := SUNK if _roadway_covered((left[i] + left[i + 1] + m0 + m1) * 0.25, e) else 0.0
		_ground_quad2(kit, m0, m1, left[i + 1], left[i], Vector2(w0 * 0.5, hw), Vector2(w1 * 0.5, hw), Vector2(w1, hw), Vector2(w0, hw), ll)


## Where two roadways overlap (a roundabout and the roads flaring into it,
## two carriageways meeting, a ramp joining a highway), only one is drawn,
## so the two surfaces don't flicker through each other.
func _roadway_covered(c: Vector2, e: RoadNetwork.RoadEdge) -> bool:
	var o := net.road_at(c, e, 0.8, true)
	if o != null and RoadNetwork.outranks(o, e):
		return true
	# Inside any junction (its own ends included) the junction's own surface
	# is the only one drawn.
	return net.in_junction(c, [], int(e.bridge))


## A stretch of sidewalk is left out where it would lie on another street,
## in a junction, on a roundabout island, or over a sidewalk that's
## already there.
func _walk_covered(c: Vector2, e: RoadNetwork.RoadEdge) -> bool:
	if net.road_at(c, e, -0.05, true) != null or net.in_junction(c, [e.a, e.b], int(e.bridge)):
		return true
	for o in net.edges_near(Rect2(c - Vector2(2, 2), Vector2(4, 4))):
		if o == e or o.bridge != e.bridge or not RoadNetwork.outranks(o, e) or _corner_neighbours(e, o):
			continue
		# The two halves of a divided road each lay their own half of the
		# median between them: it's not under the other's (outer) sidewalk.
		if e.median_side != 0 and o.median_side != 0 and RoadNetwork.side_of(o, c) == o.median_side:
			continue
		var d := RoadNetwork.distance_across_edge(o, c)
		if d < o.half_width + maxf(o.walk(1), o.walk(-1)):
			return true
	for isl in net.islands:
		if Geometry2D.is_point_in_polygon(c, isl):
			return true
	return false


## True if e and o leave a shared node at a clear angle: their sidewalks
## meet exactly at the junction's corners, so neither hides the other.
## (Streets meeting at a shallow angle, like a ramp joining a highway, do
## overlap, and are left to the overlap rules.)
func _corner_neighbours(e: RoadNetwork.RoadEdge, o: RoadNetwork.RoadEdge) -> bool:
	for nid: String in [e.a, e.b]:
		if nid != o.a and nid != o.b:
			continue
		var de: Vector2 = net.incidents[nid][net.incident_index(nid, e, nid == e.a)].dir
		var do: Vector2 = net.incidents[nid][net.incident_index(nid, o, nid == o.a)].dir
		if de.dot(do) < RoadNetwork.SHALLOW_DOT:
			return true
	return false


## A flat quad on the ground with UV = metres * 0.25 and the given UV2s.
func _ground_quad2(kit: MeshKit, a: Vector2, b: Vector2, c: Vector2, d: Vector2, u2a: Vector2, u2b: Vector2, u2c: Vector2, u2d: Vector2, lift := 0.0) -> void:
	kit.quad_uv2(_v(a, lift), _v(b, lift), _v(c, lift), _v(d, lift), Vector3.UP, a * 0.25, b * 0.25, c * 0.25, d * 0.25, u2a, u2b, u2c, u2d)


## The longest side of a piece of a junction's surface.
const JUNCTION_STEP := 4.0


func _junction_fill(nid: String) -> void:
	var c: Vector2 = net.nodes[nid]
	var poly: PackedVector2Array = net.junction_polys[nid]
	if not (net.junction_rects[nid] as Rect2).intersects(rect):
		return # another chunk's (the kits clip to this one)
	# UV2 x = -1 marks the junction box: worn all over, no wheel paths.
	var j := Vector2(-1.0, 0.0)
	# In pieces no more than JUNCTION_STEP across, so the surface follows
	# the ground under a big junction (one fan from the middle lies flat
	# over a rise, and the grass comes up through it): each slice of the fan
	# cut into bands out from the middle, and each band across. A rounded
	# corner's slices are thin, and only cut into bands.
	for k in poly.size():
		var p0 := poly[k]
		var p1 := poly[(k + 1) % poly.size()]
		var m := clampi(ceili(maxf(c.distance_to(p0), c.distance_to(p1)) / JUNCTION_STEP), 1, 8)
		var nb := clampi(ceili(p0.distance_to(p1) / JUNCTION_STEP), 1, 8)
		var pts := PackedVector2Array()
		var vs := PackedVector3Array()
		pts.resize((m + 1) * (nb + 1))
		vs.resize((m + 1) * (nb + 1))
		for a in m + 1:
			for b in nb + 1:
				var q := c + (p0.lerp(p1, float(b) / nb) - c) * (float(a) / m)
				pts[a * (nb + 1) + b] = q
				vs[a * (nb + 1) + b] = _v(q, 0.0)
		for a in m:
			for b in nb:
				var i00 := a * (nb + 1) + b
				var i01 := i00 + 1
				var i10 := i00 + nb + 1
				var i11 := i10 + 1
				if a == 0:
					_asphalt.tri_full(vs[i00], vs[i10], vs[i11], Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP, pts[i00] * 0.25, pts[i10] * 0.25, pts[i11] * 0.25, j, j, j)
				else:
					_asphalt.quad_uv2(vs[i00], vs[i10], vs[i11], vs[i01], Vector3.UP, pts[i00] * 0.25, pts[i10] * 0.25, pts[i11] * 0.25, pts[i01] * 0.25, j, j, j, j)


# --- sidewalks and curbs ---------------------------------------------------------------

func _sidewalks(e: RoadNetwork.RoadEdge) -> void:
	for side: int in [1, -1]:
		if e.walk(side) <= 0.0:
			if e.is_highway() and not e.bridge:
				_verge(e, side)
			continue
		var lines := _densify(net.side_line(e, side, RoadNetwork.Level.CURB), net.side_line(e, side, RoadNetwork.Level.BACK))
		var curb: PackedVector2Array = lines[0]
		var back: PackedVector2Array = lines[1]
		# UV2 for the sidewalk shader: x = metres along the curb (slab joints),
		# y = metres in from the curb, or -1 on the curb face, -2 on the back edge.
		var along := 0.0
		for i in range(curb.size() - 1):
			var step := curb[i].distance_to(curb[i + 1])
			var a0 := along
			var a1 := along + step
			along = a1
			# Top surface.
			var wd0 := curb[i].distance_to(back[i])
			var wd1 := curb[i + 1].distance_to(back[i + 1])
			if wd0 < 0.02 and wd1 < 0.02:
				continue # no curb here (a divided road's halves touching)
			if _walk_covered((curb[i] + curb[i + 1] + back[i] + back[i + 1]) * 0.25, e):
				continue
			_concrete.quad_uv2(_v(curb[i], SW_H), _v(curb[i + 1], SW_H), _v(back[i + 1], SW_H), _v(back[i], SW_H), Vector3.UP,
				curb[i] * 0.25, curb[i + 1] * 0.25, back[i + 1] * 0.25, back[i] * 0.25,
				Vector2(a0, 0.0), Vector2(a1, 0.0), Vector2(a1, wd1), Vector2(a0, wd0))
			if lod:
				continue
			# Curb face, looking back toward the road.
			var t := (curb[i + 1] - curb[i]).normalized()
			var right := Vector2(-t.y, t.x) * float(side)
			_concrete.uv2 = Vector2(a0, -1.0)
			_wall(_concrete, curb[i], curb[i + 1], 0.0, SW_H, Vector3(-right.x, 0.0, -right.y))
			# Back edge, down to the lot.
			var tb := (back[i + 1] - back[i]).normalized()
			var rb := Vector2(-tb.y, tb.x) * float(side)
			_concrete.uv2 = Vector2(a0, -2.0)
			_wall(_concrete, back[i], back[i + 1], BACK_DEPTH, SW_H, Vector3(rb.x, 0.0, rb.y))
		# Dead ends (where the data stops): close the end of the slab, unless
		# the street rounds off there (_round_end carries it round).
		if not lod and net.degree(e.a) == 1 and not _rounds_end(e, e.a):
			_end_cap(curb[0], back[0])
		if not lod and net.degree(e.b) == 1 and not _rounds_end(e, e.b):
			_end_cap(curb[curb.size() - 1], back[back.size() - 1])


## Gravel beside a highway: from the edge of the asphalt, sloping down
## into the ground.
func _verge(e: RoadNetwork.RoadEdge, side: int) -> void:
	var edge := net.side_line(e, side, RoadNetwork.Level.CURB)
	var n := edge.size()
	var outer := PackedVector2Array()
	outer.resize(n)
	for i in n:
		var d := (edge[mini(i + 1, n - 1)] - edge[maxi(i - 1, 0)]).normalized()
		outer[i] = edge[i] + Vector2(-d.y, d.x) * float(side) * VERGE
	var lines := _densify(edge, outer)
	var a: PackedVector2Array = lines[0]
	var b: PackedVector2Array = lines[1]
	for i in range(a.size() - 1):
		var o0 := Vector3(b[i].x, terrain.h2(b[i]) - 0.12, b[i].y)
		var o1 := Vector3(b[i + 1].x, terrain.h2(b[i + 1]) - 0.12, b[i + 1].y)
		_gravel.ground_quad(_v(a[i], -0.005), _v(a[i + 1], -0.005), o1, o0)
		# A lip down into the ground along the outer edge, so the dip where
		# the ground is carved under the road never shows a gap.
		if not lod:
			var t := (b[i + 1] - b[i]).normalized()
			var out := Vector3(-t.y, 0.0, t.x) * float(side)
			_gravel.quad(o0, o1, o1 + Vector3(0, BACK_DEPTH, 0), o0 + Vector3(0, BACK_DEPTH, 0), out)


## True if street e ends at nid with nothing beyond (a court, a lane that
## stops), and that end is rounded off rather than cut square. Not a
## highway's (its verge and the map edge end it) nor a bridge's.
func _rounds_end(e: RoadNetwork.RoadEdge, nid: String) -> bool:
	return net.degree(nid) == 1 and not e.bridge and not e.is_highway() and e.points.size() >= 2


## How many pieces a rounded end is drawn in (a half circle).
const END_STEPS := 12


## A dead end rounded off, as a real one is kerbed: the roadway finishes
## in a half circle as wide as the street, and the curb, the sidewalk (as
## wide as each side's, running from one into the other) and the grass
## behind carry on round it, instead of the map's square-cut end with the
## sidewalk slabs standing open.
func _round_end(e: RoadNetwork.RoadEdge, at_a: bool) -> void:
	var cr := net.side_line(e, 1, RoadNetwork.Level.CURB)
	var cl := net.side_line(e, -1, RoadNetwork.Level.CURB)
	var i := 0 if at_a else cr.size() - 1
	var p_r := cr[i]
	var p_l := cl[i]
	var c := (p_r + p_l) * 0.5
	var r := p_r.distance_to(c)
	if r < 0.5:
		return
	var u := (p_r - c) / r
	var inward: Vector2 = e.points[1] - e.points[0] if at_a else e.points[e.points.size() - 2] - e.points[e.points.size() - 1]
	var f := -inward.normalized()
	if absf(f.dot(u)) > 0.5:
		return # the end isn't square across the street: leave it
	# The arc goes from the right curb round through f to the left one.
	var w_r := maxf(e.walk(1), 0.0)
	var w_l := maxf(e.walk(-1), 0.0)
	var kit := _brick if _brick_edges.has(e) else _asphalt
	var j := Vector2(-1.0, 0.0)
	var curb := PackedVector2Array()
	var into := PackedVector2Array()
	var wide := PackedFloat32Array()
	for k in END_STEPS + 1:
		var a := PI * float(k) / END_STEPS
		var dir := u * cos(a) + f * sin(a)
		curb.append(c + dir * r)
		into.append(dir)
		wide.append(lerpf(w_r, w_l, float(k) / END_STEPS))
	curb[0] = p_r
	curb[END_STEPS] = p_l
	for k in END_STEPS:
		var p0 := curb[k]
		var p1 := curb[k + 1]
		var lr := SUNK if _roadway_covered((c + p0 + p1) / 3.0, e) else 0.0
		kit.quad_uv2(_v(c, lr), _v(p0, lr), _v(p1, lr), _v(p1, lr), Vector3.UP, c * 0.25, p0 * 0.25, p1 * 0.25, p1 * 0.25, j, j, j, j)
	_walk_ring(curb, into, wide, [e], [e.a, e.b], APRON_W)


## A curb laid round an arc (a rounded dead end, a rounded corner) and the
## sidewalk and grass behind it: `curb` the curb's points, `into` which way
## (a unit vector) from each the sidewalk lies, `wide` how wide it is there
## (none: just the grass, from the road's edge). Left out where it would lie
## on a street other than `own` or in a junction other than `own_nodes`;
## the grass reaches `grass` metres in (less where it would fold over
## itself, inside a tight corner).
func _walk_ring(curb: PackedVector2Array, into: PackedVector2Array, wide: PackedFloat32Array, own: Array, own_nodes: Array, grass: float) -> void:
	var n := curb.size()
	var back := PackedVector2Array()
	back.resize(n)
	for k in n:
		back[k] = curb[k] + into[k] * wide[k]
	var along := 0.0
	for k in n - 1:
		var step := curb[k].distance_to(curb[k + 1])
		var a0 := along
		var a1 := along + step
		along = a1
		if wide[k] < 0.02 and wide[k + 1] < 0.02:
			continue
		if _ring_covered((curb[k] + curb[k + 1] + back[k] + back[k + 1]) * 0.25, own, own_nodes):
			continue
		_concrete.quad_uv2(_v(curb[k], SW_H), _v(curb[k + 1], SW_H), _v(back[k + 1], SW_H), _v(back[k], SW_H), Vector3.UP,
			curb[k] * 0.25, curb[k + 1] * 0.25, back[k + 1] * 0.25, back[k] * 0.25,
			Vector2(a0, 0.0), Vector2(a1, 0.0), Vector2(a1, wide[k + 1]), Vector2(a0, wide[k]))
		if lod:
			continue
		var o := (into[k] + into[k + 1]).normalized()
		_concrete.uv2 = Vector2(a0, -1.0)
		_wall(_concrete, curb[k], curb[k + 1], 0.0, SW_H, Vector3(-o.x, 0.0, -o.y))
		_concrete.uv2 = Vector2(a0, -2.0)
		_wall(_concrete, back[k], back[k + 1], BACK_DEPTH, SW_H, Vector3(o.x, 0.0, o.y))
	if lod:
		return
	# The grass behind, sloping down from the back of the sidewalk (or the
	# road's edge) as the apron along a street's sides does.
	var toe := grass / APRON_W * APRON_TOE
	for k in n - 1:
		var b0 := back[k]
		var b1 := back[k + 1]
		var m0 := b0 + into[k] * grass
		var m1 := b1 + into[k + 1] * grass
		var t0 := m0 + into[k] * toe
		var t1 := m1 + into[k + 1] * toe
		var a := (b0 + b1) * 0.5
		var o := (into[k] + into[k + 1]).normalized()
		if _apron_blocked(a + o * grass * 0.3, own[0]) or _apron_blocked(a + o * grass * 0.8, own[0]) or _apron_blocked(a + o * grass * 1.3, own[0]):
			continue
		var top0 := SW_H if wide[k] > 0.02 else 0.0
		var top1 := SW_H if wide[k + 1] > 0.02 else 0.0
		_apron_piece(b0, b1, top0, top1, m0, m1, t0, t1)


## True if a stretch of a ring's sidewalk at c would lie on another street
## (not one of `own`), in another junction, or on a roundabout island.
func _ring_covered(c: Vector2, own: Array, own_nodes: Array) -> bool:
	for o in net.edges_near(Rect2(c - Vector2(2, 2), Vector2(4, 4))):
		if own.has(o) or o.bridge:
			continue
		if RoadNetwork.distance_across_edge(o, c) < o.half_width + 0.05:
			return true
	if net.in_junction(c, own_nodes, 0):
		return true
	for isl in net.islands:
		if Geometry2D.is_point_in_polygon(c, isl):
			return true
	return false


## A junction's rounded corners (RoadNetwork.rounds): the junction box
## already has the asphalt round to the curb; this lays the curb, the
## sidewalk round from one street's to the next (narrowing to nothing
## where one has none) and the grass behind.
func _corner_rounds(nid: String) -> void:
	var list: Array = net.incidents[nid]
	var n := list.size()
	for k in n:
		var rd := net.round_at(nid, k)
		if rd == null:
			continue
		# Built only by the chunk it's in (the kits clip to it).
		var box := Rect2(rd.p0, Vector2.ZERO).expand(rd.p1).expand(rd.p2).expand(rd.p3)
		if not box.grow(maxf(rd.walk_a, rd.walk_b) + APRON_W + APRON_TOE + 1.0).intersects(rect):
			continue
		var steps := RoadNetwork.round_steps(rd)
		var curb := PackedVector2Array()
		var into := PackedVector2Array()
		var wide := PackedFloat32Array()
		for i in steps + 1:
			var t := float(i) / steps
			curb.append(rd.at(t))
			into.append(rd.inward(t))
			wide.append(lerpf(rd.walk_a, rd.walk_b, t))
		var own: Array = [(list[k] as RoadNetwork.Incident).edge, (list[(k + 1) % n] as RoadNetwork.Incident).edge]
		var room := rd.radius - maxf(rd.walk_a, rd.walk_b)
		_walk_ring(curb, into, wide, own, [nid], clampf(room * 0.6, 0.3, APRON_W))


func _end_cap(p0: Vector2, p1: Vector2) -> void:
	_concrete.uv2 = Vector2(0.0, -2.0)
	var t := (p1 - p0).normalized()
	var n := Vector3(-t.y, 0.0, t.x)
	_wall(_concrete, p0, p1, BACK_DEPTH, SW_H, n)
	_wall(_concrete, p0, p1, BACK_DEPTH, SW_H, -n)


## Bridges: a concrete parapet along each side and the deck's edge showing
## below it.
func _bridge_sides(e: RoadNetwork.RoadEdge) -> void:
	for side: int in [1, -1]:
		var line := net.side_line(e, side, RoadNetwork.Level.BACK)
		var lines := _densify(line, line)
		var pts: PackedVector2Array = lines[0]
		var lift := SW_H if e.walk(side) > 0.0 else 0.0
		for i in range(pts.size() - 1):
			var t := (pts[i + 1] - pts[i]).normalized()
			var out := Vector2(-t.y, t.x) * float(side)
			var o3 := Vector3(out.x, 0.0, out.y)
			var inner0 := pts[i] - out * 0.3
			var inner1 := pts[i + 1] - out * 0.3
			_parapets.uv2 = Vector2.ZERO
			_wall(_parapets, inner0, inner1, lift, lift + PARAPET_H, -o3)
			_wall(_parapets, pts[i], pts[i + 1], DECK_DEPTH, lift + PARAPET_H, o3)
			_parapets.quad(_v(inner0, lift + PARAPET_H), _v(inner1, lift + PARAPET_H), _v(pts[i + 1], lift + PARAPET_H), _v(pts[i], lift + PARAPET_H), Vector3.UP)


## Where a street passes under bridge e, a concrete wall stands along the
## back of its sidewalk (or verge) on each side, from the ground up to the
## underside of the deck, holding up the bridge and the embankment behind
## instead of the grass bank running up into the deck.
func _abutments(e: RoadNetwork.RoadEdge) -> void:
	const THICK := 0.6
	var width := e.half_width + maxf(e.walk(1), e.walk(-1)) + 0.3
	for u in _under(net, e):
		for i in e.points.size() - 1:
			for j in u.points.size() - 1:
				var hit: Variant = Geometry2D.segment_intersects_segment(e.points[i], e.points[i + 1], u.points[j], u.points[j + 1])
				if hit == null:
					continue
				var x: Vector2 = hit
				var du := (u.points[j + 1] - u.points[j]).normalized()
				var n := Vector2(-du.y, du.x)
				var db := (e.points[i + 1] - e.points[i]).normalized()
				var nb := Vector2(-db.y, db.x)
				var k := du.dot(nb)
				if absf(k) < 0.2:
					continue
				for side: int in [1, -1]:
					var w := u.walk(side)
					var o := u.half_width + (w if w > 0.0 else VERGE) + 0.3
					var c := (n * o * float(side)).dot(nb)
					var s0 := (-width - c) / k
					var s1 := (width - c) / k
					if s0 > s1:
						var tmp := s0
						s0 = s1
						s1 = tmp
					var face := -n * float(side) # towards the street
					var f3 := Vector3(face.x, 0.0, face.y)
					var steps := maxi(1, ceili((s1 - s0) / STEP))
					for q in steps:
						var pa := x + n * o * float(side) + du * lerpf(s0, s1, float(q) / steps)
						var pb := x + n * o * float(side) + du * lerpf(s0, s1, float(q + 1) / steps)
						# Wound like _wall: facing the right of pa -> pb.
						if side > 0:
							var t2 := pa
							pa = pb
							pb = t2
						var ga := terrain.h2(pa) - 0.4
						var gb := terrain.h2(pb) - 0.4
						var ta := _h(pa) + DECK_DEPTH
						var tb := _h(pb) + DECK_DEPTH
						if ta - ga < 0.6 and tb - gb < 0.6:
							continue
						var ba := pa - face * THICK
						var bb := pb - face * THICK
						_parapets.uv2 = Vector2.ZERO
						var l := pa.distance_to(pb)
						_parapets.quad(Vector3(pa.x, ga, pa.y), Vector3(pb.x, gb, pb.y), Vector3(pb.x, tb, pb.y), Vector3(pa.x, ta, pa.y), f3, Vector2(0.0, ga), Vector2(l, gb), Vector2(l, tb), Vector2(0.0, ta))
						_parapets.quad(Vector3(bb.x, gb, bb.y), Vector3(ba.x, ga, ba.y), Vector3(ba.x, ta, ba.y), Vector3(bb.x, tb, bb.y), -f3, Vector2(0.0, gb), Vector2(l, ga), Vector2(l, ta), Vector2(0.0, tb))


## Bridges: the underside of the deck, across from one outer edge to the
## other at the bottom of the deck edge. The street surface is one-sided, so
## without this the deck is see-through from below and only the parapets
## show, floating over the road underneath. Built for distant chunks too.
const DECK_DEPTH := -1.2


func _bridge_soffit(e: RoadNetwork.RoadEdge) -> void:
	var lines := _densify(net.side_line(e, 1, RoadNetwork.Level.BACK), net.side_line(e, -1, RoadNetwork.Level.BACK))
	var r: PackedVector2Array = lines[0]
	var l: PackedVector2Array = lines[1]
	_parapets.uv2 = Vector2.ZERO
	for i in range(r.size() - 1):
		_parapets.quad(_v(r[i], DECK_DEPTH), _v(r[i + 1], DECK_DEPTH), _v(l[i + 1], DECK_DEPTH), _v(l[i], DECK_DEPTH), Vector3.DOWN,
			r[i], r[i + 1], l[i + 1], l[i])


## How far below the sidewalk top a roundabout island's lawn sits: its edge
## tucks in under the ring's curb strip (RoadNetwork.ISLAND_TUCK), which is
## drawn over it.
const ISLAND_Y := SW_H - 0.02


## Roundabout islands: a raised lawn with a curb round it. The lawn has a
## point every couple of metres inside its edge, so it follows the ground
## across the middle instead of spanning it in a few big flat triangles
## (which the ground came up through on a crowned or sloping roundabout).
func _islands() -> void:
	var area := rect.grow(2.0)
	for isl in net.islands:
		var box := Rect2(isl[0], Vector2.ZERO)
		for q in isl:
			box = box.expand(q)
		if not box.intersects(area):
			continue
		var pts := isl.duplicate()
		var inner := Geometry2D.offset_polygon(isl, -0.8)
		if inner.size() == 1:
			var sp := terrain.spacing
			for gz in range(ceili(box.position.y / sp), floori(box.end.y / sp) + 1):
				for gx in range(ceili(box.position.x / sp), floori(box.end.x / sp) + 1):
					var g := Vector2(gx, gz) * sp
					if Geometry2D.is_point_in_polygon(g, inner[0]):
						pts.append(g)
		var idx := Geometry2D.triangulate_delaunay(pts)
		for k in range(0, idx.size(), 3):
			var a := pts[idx[k]]
			var b := pts[idx[k + 1]]
			var c := pts[idx[k + 2]]
			if not Geometry2D.is_point_in_polygon((a + b + c) / 3.0, isl):
				continue
			_island.ground_tri(_v(a, ISLAND_Y), _v(b, ISLAND_Y), _v(c, ISLAND_Y))
		if lod:
			continue
		var centre := box.get_center()
		for k in isl.size():
			var p0 := isl[k]
			var p1 := isl[(k + 1) % isl.size()]
			var mid := (p0 + p1) * 0.5
			var out := (mid - centre).normalized()
			_concrete.uv2 = Vector2(0.0, -1.0)
			_wall(_concrete, p0, p1, -0.02, ISLAND_Y, Vector3(out.x, 0.0, out.y))


# --- the grass beside the street ---------------------------------------------------

## The grass beside a street: from its outer edge (the back of the sidewalk,
## or the edge of the roadway where there's none) it slopes gently down over
## APRON_W to just under the open ground, then steeply on down to
## BACK_DEPTH, past the ground carved away under the street. The open
## ground is a 2 m grid (4 m as drawn) and can't make a crisp edge of its
## own: without this it met the sidewalk wherever its grid points fell,
## anywhere from 20 to 40 cm below the top, a wall a car couldn't climb from
## the grass. Drawn with the ground's own material (ChunkBuilder adds it to
## the ground mesh, so it costs no draw call and matches the lawn, the mud
## or the lot it runs into), and driven on as the ground (its own body,
## with the ground map). Not on bridges, nor where it would lie on another
## street, its sidewalk, a junction or a roundabout island.
const APRON_W := 1.6
const APRON_DROP := -0.1 ## at APRON_W, from the street's height there
const APRON_TOE := 0.4 ## then this much further out down to BACK_DEPTH
const APRON_OVER := 0.02 ## how far over the drawn ground its outer line stays

## The aprons built (world positions, upward normals): ChunkBuilder adds
## them to the ground mesh. Empty for a distant chunk.
var apron := MeshKit.new()
## The same grass as driven on: its outer line on the collision's own
## ground (the 2 m grid), where `apron` is lifted to clear the drawn ground
## (4 m) and would leave a wheel a step of a few centimetres onto it.
var _apron_feel := MeshKit.new()
## The chunk's street mask (RoadNetwork.street_mask, at the terrain's
## spacing), as ChunkBuilder carves the ground with: the apron is laid onto
## the ground as it's drawn (_drawn_ground). Worked out here if not given.
var carve := PackedByteArray()


## The ground's height at p as the chunk draws it (Terrain.chunk_mesh: a
## ChunkBuilder.FULL_GROUND_STEP grid, GROUND_DROP low, carved under the
## streets), which between its grid points can stand well off the
## terrain's own (2 m) height.
func _drawn_ground(p: Vector2) -> float:
	var step := ChunkBuilder.FULL_GROUND_STEP
	var ratio := int(round(step / terrain.spacing))
	var n := int(round(rect.size.x / step))
	var mcols := n * ratio + 1
	if carve.size() != mcols * mcols:
		carve = net.street_mask(rect, terrain.spacing)
	var l := (p - rect.position) / step
	var c := clampi(floori(l.x), 0, n - 1)
	var r := clampi(floori(l.y), 0, n - 1)
	var fx := l.x - c
	var fz := l.y - r
	var h00 := _grid_drawn(c, r, ratio, mcols, step)
	var h10 := _grid_drawn(c + 1, r, ratio, mcols, step)
	var h01 := _grid_drawn(c, r + 1, ratio, mcols, step)
	# Its triangles are (c, r) (c+1, r) (c, r+1) and (c+1, r) (c+1, r+1) (c, r+1).
	if fx + fz <= 1.0:
		return h00 + (h10 - h00) * fx + (h01 - h00) * fz
	var h11 := _grid_drawn(c + 1, r + 1, ratio, mcols, step)
	return h11 + (h01 - h11) * (1.0 - fx) + (h10 - h11) * (1.0 - fz)


var _drawn_at := PackedFloat32Array()


func _grid_drawn(c: int, r: int, ratio: int, mcols: int, step: float) -> float:
	var cols := (mcols - 1) / ratio + 1
	if _drawn_at.size() != cols * cols:
		_drawn_at.resize(cols * cols)
		_drawn_at.fill(NAN)
	var h := _drawn_at[r * cols + c]
	if not is_nan(h):
		return h
	var drop := Terrain.GROUND_DROP
	if carve[r * ratio * mcols + c * ratio] != 0:
		drop += Terrain.STREET_CARVE
	h = terrain.height_at(rect.position.x + c * step, rect.position.y + r * step) - drop
	_drawn_at[r * cols + c] = h
	return h


## One piece of apron: from the street's edge (b0, b1, `top0` and `top1`
## over the street there) out to m0, m1, then steeply on down under the
## ground to t0, t1. Its outer line is APRON_DROP below the street's edge
## height, or just on the ground as it's drawn where that stands higher
## (the land rising off the street, which the ground's 4 m grid carries up
## over the apron in a ragged edge), so the grass meets the street along
## the apron's own clean line; and the whole piece stays over the drawn
## ground halfway out too.
func _apron_piece(b0: Vector2, b1: Vector2, top0: float, top1: float, m0: Vector2, m1: Vector2, t0: Vector2, t1: Vector2) -> void:
	var e0 := _v(b0, top0)
	var e1 := _v(b1, top1)
	var o0 := _v(m0, APRON_DROP)
	var o1 := _v(m1, APRON_DROP)
	o0.y = maxf(maxf(o0.y, _drawn_ground(m0) + APRON_OVER), 2.0 * (_drawn_ground((b0 + m0) * 0.5) + APRON_OVER) - e0.y)
	o1.y = maxf(maxf(o1.y, _drawn_ground(m1) + APRON_OVER), 2.0 * (_drawn_ground((b1 + m1) * 0.5) + APRON_OVER) - e1.y)
	var f0 := _v(t0, BACK_DEPTH)
	var f1 := _v(t1, BACK_DEPTH)
	f0.y = minf(f0.y, _drawn_ground(t0) - 0.1)
	f1.y = minf(f1.y, _drawn_ground(t1) - 0.1)
	apron.quad(e0, e1, o1, o0, Vector3.UP)
	apron.quad(o0, o1, f1, f0, Vector3.UP)
	var g0 := _v(m0, APRON_DROP)
	var g1 := _v(m1, APRON_DROP)
	_apron_feel.quad(e0, e1, g1, g0, Vector3.UP)
	_apron_feel.quad(g0, g1, _v(t1, BACK_DEPTH), _v(t0, BACK_DEPTH), Vector3.UP)


func _apron(e: RoadNetwork.RoadEdge, side: int) -> void:
	if lod or e.bridge:
		return
	var walk := e.walk(side) > 0.0
	if not walk and e.is_highway():
		return # the verge (_verge) slopes down there
	var top := SW_H if walk else 0.0
	var line := net.side_line(e, side, RoadNetwork.Level.BACK if walk else RoadNetwork.Level.CURB)
	var dense: PackedVector2Array = _densify(line, line)[0]
	var n := dense.size()
	if n < 2:
		return
	var mid := PackedVector2Array()
	var toe := PackedVector2Array()
	mid.resize(n)
	toe.resize(n)
	for i in n:
		var d := (dense[mini(i + 1, n - 1)] - dense[maxi(i - 1, 0)]).normalized()
		var out := Vector2(-d.y, d.x) * float(side)
		mid[i] = dense[i] + out * APRON_W
		toe[i] = dense[i] + out * (APRON_W + APRON_TOE)
	# Its outer corners too, where a lane leaves at a sharp angle (each
	# shared by two pieces: looked at once).
	# Only what's in this chunk is kept (the kits clip to it): the rest is
	# passed over before it's looked at.
	var keep := rect.grow(APRON_W + APRON_TOE + 0.5)
	var corner := PackedByteArray()
	corner.resize(n)
	for i in n:
		corner[i] = 1 if keep.grow(STEP + 1.0).has_point(dense[i]) and _apron_blocked(mid[i], e) else 0
	for i in n - 1:
		if not keep.has_point(dense[i]) and not keep.has_point(dense[i + 1]):
			continue
		if corner[i] != 0 or corner[i + 1] != 0:
			continue
		var a := (dense[i] + dense[i + 1]) * 0.5
		var o := ((mid[i] + mid[i + 1]) * 0.5 - a) / APRON_W
		if _apron_blocked(a + o * 0.3, e) or _apron_blocked(a + o * 0.8, e) or _apron_blocked(a + o * 1.3, e):
			continue
		_apron_piece(dense[i], dense[i + 1], top, top, mid[i], mid[i + 1], toe[i], toe[i + 1])


## True if the grass beside street e would come up through something lower
## at q: another roadway (or a highway's verge), or a junction. Under
## another sidewalk or a roundabout island it's left in: it's lower than
## them there, out of sight, and leaving it out would leave the wall.
func _apron_blocked(q: Vector2, e: RoadNetwork.RoadEdge) -> bool:
	for o in net.edges_near(Rect2(q - Vector2(2, 2), Vector2(4, 4))):
		if o == e or o.bridge:
			continue
		var w := VERGE if o.is_highway() and maxf(o.walk(1), o.walk(-1)) <= 0.0 else 0.0
		if RoadNetwork.distance_across_edge(o, q) < o.half_width + w:
			return true
	return net.in_junction(q, [], 0)


# --- paint ----------------------------------------------------------------------------------

## Centre lines on two-way streets; on highways and wide streets lane lines
## and edge lines too.
func _markings(e: RoadNetwork.RoadEdge) -> void:
	if _brick_edges.has(e):
		return
	var ka := net.incident_index(e.a, e, true)
	var kb := net.incident_index(e.b, e, false)
	var start := net.mouth_distance(e.a, ka) + _paint_gap(e, e.a)
	var stop := e.length - net.mouth_distance(e.b, kb) - _paint_gap(e, e.b)
	if stop <= start:
		return
	var carriage := e.half_width * 2.0 - e.shoulder * 2.0
	if e.oneway == 0 and e.half_width >= 4.0:
		if e.is_highway() or e.half_width >= 6.5:
			# Solid double yellow down the middle of a highway or main road.
			_paint_line(_yellow, e.points, start, stop, -0.12, 0.1, 0.0)
			_paint_line(_yellow, e.points, start, stop, 0.12, 0.1, 0.0)
		elif e.bike_lane > 0.0:
			# Streets with bike lanes (St Peters Road) have a solid single yellow.
			_paint_line(_yellow, e.points, start, stop, 0.0, 0.12, 0.0)
		else:
			_paint_line(_yellow, e.points, start, stop, 0.0, 0.12, 3.0)
	_stop_bars(e)
	# Lane and edge lines start once the street has tapered out to its full
	# width (the centre line carries straight on).
	start = maxf(start, net.taper_length(e, e.a, ka))
	stop = minf(stop, e.length - net.taper_length(e, e.b, kb))
	# Lanes each way.
	var lanes := e.lanes
	if lanes <= 0:
		lanes = maxi(1, int(round(carriage / LANE_W)))
	if e.oneway != 0 and lanes >= 2 and not e.roundabout:
		var lw := carriage / float(lanes)
		for k in range(1, lanes):
			_paint_line(_white, e.points, start, stop, -carriage * 0.5 + lw * k, 0.12, 3.0)
	elif e.oneway == 0 and lanes >= 4 and e.half_width >= 6.0:
		var per := lanes / 2
		# Lanes share what's left between the centre line and the bike lane.
		var lw2 := (carriage * 0.5 - e.bike_lane) / float(per)
		for k in range(1, per):
			_paint_line(_white, e.points, start, stop, lw2 * k, 0.12, 3.0)
			_paint_line(_white, e.points, start, stop, -lw2 * k, 0.12, 3.0)
	# Edge lines at the shoulders.
	if e.shoulder > 0.0:
		var off := e.half_width - e.shoulder
		_paint_line(_white, e.points, start, stop, off, 0.15, 0.0)
		_paint_line(_white, e.points, start, stop, -off, 0.15, 0.0)
	# Bike lanes: a solid white line bike_lane metres out from each curb,
	# and the bicycle with an arrow ahead of it near each end and every
	# BIKE_SYMBOL_GAP metres between.
	if e.bike_lane > 0.0 and e.half_width - e.bike_lane > 2.5:
		var off2 := e.half_width - e.bike_lane
		_paint_line(_white, e.points, start, stop, off2, 0.15, 0.0)
		_paint_line(_white, e.points, start, stop, -off2, 0.15, 0.0)
		_bike_symbols(e, start, stop)


const BIKE_SYMBOL_GAP := 80.0


func _bike_symbols(e: RoadNetwork.RoadEdge, start: float, stop: float) -> void:
	var lateral := e.half_width - e.bike_lane * 0.5
	for side: int in [1, -1]:
		var d := start + 6.0
		while d < stop - 6.0:
			# Measured from the end the riders come from, so each direction's
			# first symbol sits just past its junction.
			var along := d if side > 0 else start + stop - d
			d += BIKE_SYMBOL_GAP
			var clash := false
			for c: float in net.crosswalks.get(e, []):
				clash = clash or absf(c - along) < CROSSWALK_DEPTH + 4.0
			if clash:
				continue
			var smp: Array = RoadNetwork.sample(e.points, along)
			var dir: Vector2 = smp[1]
			var fwd := dir * float(side)
			var right := Vector2(-fwd.y, fwd.x)
			_bicycle(smp[0] + Vector2(-dir.y, dir.x) * lateral * float(side), fwd, right)


## The bike lane's bicycle (upright as the rider sees it coming, stretched
## twice its width along the lane the way road paint is) and an arrow beyond
## it, as thin painted bars. base is the middle of the lane.
func _bicycle(base: Vector2, fwd: Vector2, right: Vector2) -> void:
	var stretch := 2.0
	var w := 0.07
	var pt := func(u: float, v: float) -> Vector2:
		return base + right * u + fwd * v * stretch
	# The wheels.
	for wx: float in [-0.36, 0.36]:
		var n := 12
		for i in n:
			var a0 := TAU * float(i) / float(n)
			var a1 := TAU * float(i + 1) / float(n)
			_glyph_bar(pt.call(wx + cos(a0) * 0.24, -0.45 + sin(a0) * 0.24), pt.call(wx + cos(a1) * 0.24, -0.45 + sin(a1) * 0.24), w)
	# Frame, fork, seat and handlebars: rear hub R, crank B, seat S, head H, front hub F.
	var r := Vector2(-0.36, -0.45)
	var b := Vector2(-0.04, -0.45)
	var st := Vector2(-0.16, -0.12)
	var h := Vector2(0.26, -0.12)
	var f := Vector2(0.36, -0.45)
	for seg: Array in [[r, b], [b, st], [st, h], [h, b], [r, st], [h, f],
			[Vector2(-0.26, -0.07), Vector2(-0.07, -0.07)], [h, Vector2(0.2, -0.02)], [Vector2(0.14, -0.02), Vector2(0.27, -0.02)]]:
		_glyph_bar(pt.call(seg[0].x, seg[0].y), pt.call(seg[1].x, seg[1].y), w)
	# The arrow: a shaft and a chevron head.
	_glyph_bar(pt.call(0.0, 0.35), pt.call(0.0, 1.0), 0.12)
	_glyph_bar(pt.call(-0.24, 0.82), pt.call(0.0, 1.05), 0.12)
	_glyph_bar(pt.call(0.24, 0.82), pt.call(0.0, 1.05), 0.12)


## A painted bar from ground point a to b, w metres wide.
func _glyph_bar(a: Vector2, b: Vector2, w: float) -> void:
	var d := b - a
	if d.length_squared() < 0.0001:
		return
	var n := Vector2(-d.y, d.x).normalized() * (w * 0.5)
	# Ends pushed out a little so neighbouring bars meet without gaps.
	var ext := d.normalized() * (w * 0.4)
	a -= ext
	b += ext
	_white.paint_quad(_v(a - n, MARK_Y), _v(b - n, MARK_Y), _v(b + n, MARK_Y), _v(a + n, MARK_Y))


## A white stop bar across the lanes coming into a junction run by traffic
## lights, just short of the crosswalk (or of the junction, if there's none).
func _stop_bars(e: RoadNetwork.RoadEdge) -> void:
	for at_b: bool in [false, true]:
		var nid := e.b if at_b else e.a
		if not net.signal_nodes.has(nid):
			continue
		# Traffic comes into b driving a->b (the right half of the street), into
		# a driving b->a (the left half).
		var inbound := 1.0 if at_b else -1.0
		if e.oneway != 0 and float(e.oneway) != inbound:
			continue
		var mouth := net.mouth_distance(nid, net.incident_index(nid, e, not at_b))
		var edge_d := e.length - mouth if at_b else mouth
		var bar := edge_d - inbound * 1.5
		var own := false
		for c: float in net.crosswalks.get(e, []):
			if absf(c - edge_d) < CROSSWALK_DEPTH + 10.0:
				bar = c - inbound * (CROSSWALK_DEPTH * 0.5 + 1.2)
				own = true
		# A crosswalk mapped on the next piece of this street, just back from
		# the junction, would sit behind a bar at the mouth: leave it bare.
		if not own and _crosswalk_near(e, net.nodes[nid], mouth + CROSSWALK_DEPTH + 10.0):
			continue
		var lateral := (e.half_width * 0.5) * inbound
		var width := e.half_width - 0.3
		if e.oneway != 0:
			lateral = 0.0
			width = e.half_width * 2.0 - 0.6
		var d0 := bar - 0.45 if at_b else bar
		if d0 < 0.0 or d0 + 0.45 > e.length:
			continue
		_paint_bar(_white, e.points, d0, d0 + 0.45, lateral, width)


## How far short of node nid the paint on e stops: room for a crosswalk at
## a town junction, a little at a highway junction or a dead end, and none
## where the street just carries on into the next stretch of itself.
func _paint_gap(e: RoadNetwork.RoadEdge, nid: String) -> float:
	var deg := net.degree(nid)
	if deg == 2 or net.splits.has(nid):
		return 0.0
	if deg == 1 or e.is_highway():
		return 1.5
	return CROSSWALK_DEPTH + 1.5


## A line painted from distance d0 to d1 along a polyline, `lateral` metres
## to the right of it. dash > 0 makes dashes that long with equal gaps.
func _paint_line(kit: MeshKit, pts: PackedVector2Array, d0: float, d1: float, lateral: float, width: float, dash: float) -> void:
	if dash > 0.0:
		var d := d0
		while d + dash <= d1:
			_paint_bar(kit, pts, d, d + dash, lateral, width)
			d += dash * 2.0
		return
	# A solid line is broken exactly at each crosswalk.
	var spans := [Vector2(d0, d1)]
	if _paint_edge != null:
		for c: float in net.crosswalks.get(_paint_edge, []):
			var gap := Vector2(c - CROSSWALK_DEPTH * 0.5 - 1.0, c + CROSSWALK_DEPTH * 0.5 + 1.0)
			var cut := []
			for sp: Vector2 in spans:
				if gap.y <= sp.x or gap.x >= sp.y:
					cut.append(sp)
					continue
				if gap.x - sp.x > 0.5:
					cut.append(Vector2(sp.x, gap.x - 0.01))
				if sp.y - gap.y > 0.5:
					cut.append(Vector2(gap.y + 0.01, sp.y))
			spans = cut
	for sp: Vector2 in spans:
		var d := sp.x
		while d < sp.y:
			var nxt := minf(sp.y, d + STEP * 2.0)
			_paint_bar(kit, pts, d, nxt, lateral, width)
			d = nxt


## A painted rectangle from distance d0 to d1 along a polyline, centred
## `lateral` metres to the right of it, `width` wide.
func _paint_bar(kit: MeshKit, pts: PackedVector2Array, d0: float, d1: float, lateral: float, width: float) -> void:
	var s0: Array = RoadNetwork.sample(pts, d0)
	var s1: Array = RoadNetwork.sample(pts, d1)
	var p0: Vector2 = s0[0]
	var p1: Vector2 = s1[0]
	var r0 := Vector2(-(s0[1] as Vector2).y, (s0[1] as Vector2).x)
	var r1 := Vector2(-(s1[1] as Vector2).y, (s1[1] as Vector2).x)
	# Lines stop short of a crosswalk and start again past it.
	if _paint_edge != null and not _in_crosswalk:
		for c: float in net.crosswalks.get(_paint_edge, []):
			if d1 > c - CROSSWALK_DEPTH * 0.5 - 1.0 and d0 < c + CROSSWALK_DEPTH * 0.5 + 1.0:
				return
	# Paint stops where this street runs into another one's roadway.
	if _paint_edge != null:
		var mid := (p0 + p1) * 0.5 + (r0 + r1) * 0.5 * lateral
		if _roadway_covered(mid, _paint_edge) or net.road_at(mid, _paint_edge, 0.3, true) != null:
			return
	var hw := width * 0.5
	kit.paint_quad(_v(p0 + r0 * (lateral - hw), MARK_Y), _v(p1 + r1 * (lateral - hw), MARK_Y),
		_v(p1 + r1 * (lateral + hw), MARK_Y), _v(p0 + r0 * (lateral + hw), MARK_Y))


## True if another piece of e's street has a crosswalk within r of p.
func _crosswalk_near(e: RoadNetwork.RoadEdge, p: Vector2, r: float) -> bool:
	for o in net.edges_near(Rect2(p, Vector2.ZERO).grow(r)):
		if o == e or o.name != e.name or not net.crosswalks.has(o):
			continue
		for c: float in net.crosswalks[o]:
			if (RoadNetwork.sample(o.points, c)[0] as Vector2).distance_to(p) < r:
				return true
	return false


## True if a junction run by traffic lights is within 30 m of at.
func _near_signal(at: Vector2) -> bool:
	for nid: String in net.signal_nodes:
		if at.distance_squared_to(net.nodes[nid]) < 30.0 * 30.0:
			return true
	return false


## Zebra crosswalks wherever OSM maps a marked crossing on a street.
## Downtown (within "red_crosswalks_m" of the origin in map_config.json) they
## are Charlottetown's red-and-white ones: red blocks between the white
## stripes, edged by a thin white line each side.
func _crosswalks() -> void:
	_in_crosswalk = true
	var red_r := float(data.config.get("red_crosswalks_m", 0.0))
	for e in net.edges_near(rect.grow(20.0)):
		if not net.crosswalks.has(e):
			continue
		_set_bridge(e)
		_paint_edge = e
		for along: float in net.crosswalks[e]:
			# Stripes evenly spread across the street, the same gap at each curb.
			var stripe := 0.5
			var usable := e.half_width * 2.0 - 0.8
			var n := maxi(1, int((usable + stripe) / (stripe * 2.0)))
			var lateral := -(n * 2 - 1) * stripe * 0.5
			var a0 := along - CROSSWALK_DEPTH * 0.5
			var a1 := along + CROSSWALK_DEPTH * 0.5
			var at: Vector2 = RoadNetwork.sample(e.points, along)[0]
			var red := at.length() < red_r
			if not red and _near_signal(at):
				# At traffic lights outside downtown: two white lines across
				# the street, the walkers crossing between them.
				var span2 := e.half_width * 2.0 - 0.4
				_paint_bar(_white, e.points, a0, a0 + 0.3, 0.0, span2)
				_paint_bar(_white, e.points, a1 - 0.3, a1, 0.0, span2)
				continue
			for k in n:
				_paint_bar(_white, e.points, a0, a1, lateral + stripe * 0.5, stripe)
				if red and k < n - 1:
					_paint_bar(_red, e.points, a0 + 0.12, a1 - 0.12, lateral + stripe * 1.5, stripe)
				lateral += stripe * 2.0
			if red:
				var span := (n * 2 - 1) * stripe
				_paint_bar(_white, e.points, a0, a0 + 0.12, 0.0, span)
				_paint_bar(_white, e.points, a1 - 0.12, a1, 0.0, span)
	_in_crosswalk = false
	_bridge = null
	_paint_edge = null
