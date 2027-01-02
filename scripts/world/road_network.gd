class_name RoadNetwork
extends RefCounted
## The drivable street network as a graph, plus the geometry helpers that
## turn it into curbs and sidewalks.
##
## Nodes are OSM junctions and road ends; edges are the stretches of street
## between them (OSM polylines, unchanged). Everything that needs to know
## "where is the curb" or "where is the sidewalk" asks this class, so roads,
## sidewalks, markings, props, pedestrians and the minimap all line up.
##
## Conventions (ground plane Vector2(x, z), +x east, +z south):
##   * At a node, each incident edge has a unit direction `dir` pointing away
##     from the node. Incidents are sorted by angle.
##   * perp(d) = Vector2(-d.y, d.x) is the RIGHT-hand side when travelling
##     along d. Side +1 of an edge means the right side driving from a to b.
##
## Each side of a street has its own sidewalk width: highways have none, and
## the inner side of a divided road (two one-way carriageways side by side,
## like University Avenue or the Arterial Highway) has only a median curb.

enum Level { CURB, WALK, PROP, BACK }

## Height of the sidewalk top above the road surface.
const SIDEWALK_HEIGHT := 0.12


## Two streets leaving a node closer together than this (the cosine of the
## angle between them, about 45 degrees) are a shallow fork: see line_corner.
const SHALLOW_DOT := 0.7

## Width of the median curb on the inner side of a divided road.
const MEDIAN_CURB := 0.6
## A divided road's median narrower than twice this is paved all the way
## across instead of being two curbs with a strip of grass between (wider,
## a paved median reads from above as a sidewalk down the middle).
## Past it the curbs are MEDIAN_CURB, leaving at least 2 * (MEDIAN_FILL -
## MEDIAN_CURB) of grass: where one gives way to the other the curb line
## tapers between two of the profile's steps, like a median's nose.
const MEDIAN_FILL := 1.2


class RoadEdge:
	var index: int
	var name: String
	var highway: String
	var oneway: int ## 0 two-way, 1 one-way a->b, -1 one-way b->a
	var a: String
	var b: String
	var points: PackedVector2Array
	var half_width: float
	var sidewalk: float ## the usual sidewalk width (both sides unless set below)
	var sidewalk_right := -1.0 ## right side driving a->b; -1 = same as sidewalk
	var sidewalk_left := -1.0
	var shoulder := 0.0 ## paved strip outside the edge line (highway style)
	var length: float
	var bridge := false
	var roundabout := false
	var lanes := 0
	## Painted bike lane each side, metres from the curb to its line (0 = none):
	## OSM cycleway=lane or cycleway:both=lane, width tca:bike_lane or 1.6 m.
	var bike_lane := 0.0
	var bounds: Rect2 ## centreline bounds, for quick area tests
	## Width before any fit to the buildings beside it (street_fit.json):
	## half width, sidewalk right (a->b) and left.
	var base: Vector3
	## Lane, campus road or track (see map_config.json "minor_roads"): no
	## curbs, sidewalks or paint, and drawn under the streets it meets.
	var minor := false
	## Width or sidewalk set by hand in the map editor (tca:width,
	## tca:sidewalk): never fitted.
	var hand_set := false
	## A street across a divided road's median, kept a street of its own
	## between the two crossings (tca:across_median=yes, set in the map
	## editor): see _close_pairs.
	var across_median := false
	## The side (+1 right a->b, -1 left) facing its twin on a divided road,
	## 0 if none, and the median curb's width along the edge there:
	## Vector2(metres along, width), every MEDIAN_STEP (see _find_medians).
	## A width below 0 is where the two roadways all but touch: no curb, and
	## the asphalt reaches that much past its usual edge to meet the twin's.
	## The two carriageways wander closer and further apart, so one width
	## for the whole edge left grass slits in some places and curbs lying on
	## the other roadway in others.
	var median_side := 0
	var median_profile := PackedVector2Array()

	## The median curb's width at `along` metres from a (median_side only).
	func median_at(along: float) -> float:
		var n := median_profile.size()
		if n == 0:
			return walk(median_side)
		if along <= median_profile[0].x:
			return median_profile[0].y
		for i in range(1, n):
			if along <= median_profile[i].x:
				var p := median_profile[i - 1]
				var q := median_profile[i]
				var t := (along - p.x) / maxf(q.x - p.x, 0.001)
				if p.y * q.y < 0.0:
					return p.y if t < 0.5 else q.y # asphalt to curb: a step, no gap
				return lerpf(p.y, q.y, t)
		return median_profile[n - 1].y

	## Sidewalk width on side +1 (right, a->b) or -1.
	func walk(side: int) -> float:
		var w := sidewalk_right if side > 0 else sidewalk_left
		return sidewalk if w < 0.0 else w

	## Highways and ramps: shoulders, no sidewalks, edge lines.
	func is_highway() -> bool:
		return shoulder > 0.0


class Incident:
	var edge: RoadEdge
	var at_start: bool
	var dir: Vector2
	var angle: float


var nodes: Dictionary = {} ## node id -> Vector2
var incidents: Dictionary = {} ## node id -> Array[Incident], sorted by angle
var edges: Array[RoadEdge] = []
## Edges paved in brick (Victoria Row), set by RoadMesher.find_brick_edges.
var brick_edges: Dictionary = {}
## Where the zebra crossings are: RoadEdge -> Array of distances along it
## (their middles), set by RoadMesher.find_crosswalks.
var crosswalks: Dictionary = {}
## Junctions run by traffic lights (node id -> true), set by
## RoadMesher.find_signal_nodes.
var signal_nodes: Dictionary = {}
## Curb polygon of every junction of three or more streets (node id -> poly),
## worked out once so worker threads only ever read it.
var junction_polys: Dictionary = {}
## Each junction polygon's bounds, to pass over most quickly (in_junction).
var junction_rects: Dictionary = {}
## Rounded curb corners: node id -> Array (one per sector k, between
## incident k's right and incident k+1's left), each a Round or null (left
## sharp). See _find_rounds.
var rounds: Dictionary = {}
## Deck height at each end of a bridge (node id -> metres), set by
## RoadMesher.seat_bridges from the top of the embankment it stands on.
var bridge_end_h: Dictionary = {}
## Raised islands in the middle of roundabouts (polygons).
var islands: Array[PackedVector2Array] = []
## Where a two-way street divides into two one-way carriageways (or two
## join back into one), node id -> Split. No junction box: the outer curbs
## carry straight on and the median starts from a point (see _find_splits).
var splits: Dictionary = {}

## Half width of the tip of the median where a divided road begins.
const NOSE := 0.15


class Split:
	var t: Incident ## the two-way street
	var pair: Array[Incident] = [] ## the two carriageways
	var taper: Dictionary = {} ## Incident -> metres the carriageway takes to reach its own width

## Edges by grid cell, for nearest-street and area queries.
const GRID := 100.0
var _grid: Dictionary = {} ## Vector2i -> Array[RoadEdge]


## How many pairs of junctions were merged because they were too close to
## fit both (see _close_pairs).
var merged_junctions := 0

## Widths fitted to the buildings along each stretch of street, from
## map_config.json "street_fit" (written by tools/fit_streets.gd): edge key
## ("a>b") -> {"base": [half width, walk right, walk left], "fit": [...]}.
## A fit is only used while the street's own width is still the one it was
## worked out from, so changing a width by hand (tca:width) drops it.
var _fit: Dictionary = {}


func _init(data: StreetData, fit: Variant = null) -> void:
	_fit = data.street_fit if fit == null else fit
	var usable := _usable(data)
	_build(data, usable)
	# Junctions too close together to fit both are merged into one, and the
	# network built again.
	var groups := _close_pairs()
	if not groups.is_empty():
		merged_junctions = groups.size()
		var roads := _merge_roads(usable, groups)
		nodes.clear()
		incidents.clear()
		edges.clear()
		_grid.clear()
		junction_polys.clear()
		junction_rects.clear()
		rounds.clear()
		islands.clear()
		splits.clear()
		_build(data, roads)


# --- construction -------------------------------------------------------------

func _usable(data: StreetData) -> Array[StreetData.Road]:
	var usable: Array[StreetData.Road] = []
	for r in data.roads:
		if builds(data, r):
			usable.append(r)
	return usable


## True if the game builds road r: a street in "drivable_classes", or a
## lane, campus road or named track listed in "minor_roads".
static func builds(data: StreetData, r: StreetData.Road) -> bool:
	if (data.config.get("drivable_classes", []) as Array).has(r.highway):
		return true
	return is_minor(data, r)


static func is_minor(data: StreetData, r: StreetData.Road) -> bool:
	var minor: Dictionary = data.config.get("minor_roads", {})
	if str(r.tags.get("layer", "0")).to_int() < 0 or str(r.tags.get("tunnel", "no")) not in ["no", ""]:
		return false
	if r.highway == "service":
		return (minor.get("service", []) as Array).has(str(r.tags.get("service", "")))
	if r.highway == "track":
		return bool(minor.get("named_track", false)) and r.name != ""
	return false


## Junction pairs joined by a stretch of street too short to hold both
## junction boxes (the curbs would cross). Roundabouts are left alone: their
## shape matters more. Returns {node id: id of the node it merges into}.
func _close_pairs() -> Dictionary:
	var parent := {}
	var find := func(x: String) -> String:
		while parent.has(x) and parent[x] != x:
			x = parent[x]
		return x
	for e in edges:
		if e.roundabout or degree(e.a) < 3 or degree(e.b) < 3:
			continue
		if _touches_roundabout(e.a) or _touches_roundabout(e.b):
			continue
		# A street marked as crossing a divided road's wide median: merged,
		# the two carriageways would be pinched into one point and jog
		# through it. (Not done for every street between two halves: where
		# they close in, as at most interchanges, one junction is right.)
		if e.across_median and _crosses_median(e):
			continue
		var need := mouth_distance(e.a, incident_index(e.a, e, true), false) + mouth_distance(e.b, incident_index(e.b, e, false), false)
		if need > e.length + 0.5:
			var ra: String = find.call(e.a)
			var rb: String = find.call(e.b)
			if ra != rb:
				parent[rb] = ra
				parent[ra] = ra
	var out := {}
	for x: String in parent:
		var r: String = find.call(x)
		if r != x:
			out[x] = r
	return out


## True if e runs across a divided road's median: from a junction on one
## half to a junction on the other.
func _crosses_median(e: RoadEdge) -> bool:
	if e.median_side != 0:
		return false
	for ia: Incident in incidents.get(e.a, []):
		if ia.edge == e or ia.edge.median_side == 0:
			continue
		for ib: Incident in incidents.get(e.b, []):
			if ib.edge != e and ib.edge != ia.edge and ib.edge.median_side != 0 and _same_street(ia.edge, ib.edge):
				return true
	return false


## True if node nid is only where a lane or campus road meets a street (at
## most two of the streets through it are proper streets).
func _minor_only(nid: String) -> bool:
	return major_degree(nid) < 3


## How many proper streets (not lanes, campus roads or tracks) meet at nid.
func major_degree(nid: String) -> int:
	var n := 0
	for inc: Incident in incidents.get(nid, []):
		if not inc.edge.minor:
			n += 1
	return n


func _touches_roundabout(nid: String) -> bool:
	for inc: Incident in incidents.get(nid, []):
		if inc.edge.roundabout:
			return true
	return false


## Copies of the roads with merged junctions moved to their shared middle.
func _merge_roads(usable: Array[StreetData.Road], merge_into: Dictionary) -> Array[StreetData.Road]:
	var members := {}
	for nid: String in merge_into:
		var rep: String = merge_into[nid]
		if not members.has(rep):
			members[rep] = [rep]
		members[rep].append(nid)
	var where := {}
	for rep: String in members:
		# A lane or campus road joining a street right by a junction is
		# pulled onto it; the street junction itself doesn't move.
		var keep: Array = (members[rep] as Array).filter(func(m: String) -> bool: return not _minor_only(m))
		if keep.is_empty():
			keep = members[rep]
		var sum := Vector2.ZERO
		for m: String in keep:
			sum += nodes[m]
		where[rep] = sum / float(keep.size())
	var out: Array[StreetData.Road] = []
	for r in usable:
		var c := StreetData.Road.new()
		c.id = r.id
		c.name = r.name
		c.highway = r.highway
		c.oneway = r.oneway
		c.tags = r.tags
		for i in r.nodes.size():
			var nid := r.nodes[i]
			var p := r.points[i]
			if merge_into.has(nid):
				nid = merge_into[nid]
			if where.has(nid):
				p = where[nid]
			if c.nodes.size() > 0 and c.nodes[c.nodes.size() - 1] == nid:
				continue
			c.nodes.append(nid)
			c.points.append(p)
		if c.nodes.size() >= 2:
			out.append(c)
	return out


func _build(data: StreetData, usable: Array[StreetData.Road]) -> void:
	var use_count: Dictionary = {}
	for r in usable:
		var last := r.nodes.size() - 1
		for i in r.nodes.size():
			var bump := 2 if (i == 0 or i == last) else 1
			use_count[r.nodes[i]] = int(use_count.get(r.nodes[i], 0)) + bump

	var pieces: Array[Piece] = []
	for r in usable:
		var style := data.road_style(r.name, r.highway, r.tags)
		var start := 0
		for i in range(1, r.nodes.size()):
			var is_split := int(use_count.get(r.nodes[i], 0)) >= 2 or i == r.nodes.size() - 1
			if not is_split:
				continue
			var pc := Piece.new()
			pc.road = r
			pc.a = r.nodes[start]
			pc.b = r.nodes[i]
			pc.pts = r.points.slice(start, i + 1)
			pc.style = style
			pc.oneway = r.oneway
			pieces.append(pc)
			start = i
	pieces = _join_pieces(pieces)
	_round_joins(pieces, data)
	pieces = _drop_stubs(pieces)
	_detach_splits(pieces)
	_true_rings(pieces)
	for pc in pieces:
		_add_edge(pc.road, pc.a, pc.b, pc.pts, pc.style, pc.oneway, pc.flipped)

	for nid: String in incidents:
		var list: Array = incidents[nid]
		list.sort_custom(func(x: Incident, y: Incident) -> bool: return x.angle < y.angle)
	for e in edges:
		_index_edge(e)
	_find_medians()
	_find_roundabouts()
	_find_splits()
	_find_rounds()
	for nid: String in incidents:
		if degree(nid) >= 3 and not splits.has(nid):
			junction_polys[nid] = junction_polygon(nid)
	for nid: String in junction_polys:
		var poly: PackedVector2Array = junction_polys[nid]
		var r := Rect2(poly[0], Vector2.ZERO)
		for q in poly:
			r = r.expand(q)
		junction_rects[nid] = r.grow(0.01)


## A stretch of one OSM way between two split points, before it becomes an edge.
class Piece:
	var road: StreetData.Road
	var a: String
	var b: String
	var pts: PackedVector2Array
	var style: Vector3
	var oneway: int
	## Reversed from the way's own drawing order (OSM's left and right swap).
	var flipped := false


## OSM splits a street into several ways wherever a tag changes (a bus
## route, a speed limit, a bridge), and every split would otherwise be a
## node where two edges meet end to end: a break in the paint, a seam in the
## curb and a place where each roadway hides the other. Where exactly two
## pieces meet and they would be built the same, they are joined into one.
func _join_pieces(pieces: Array[Piece]) -> Array[Piece]:
	var at := {} ## node id -> Array[Piece]
	for pc in pieces:
		for nid: String in [pc.a, pc.b]:
			if not at.has(nid):
				at[nid] = []
			at[nid].append(pc)
	var alive := {}
	for pc in pieces:
		alive[pc] = true
	for nid: String in at:
		var list: Array = at[nid]
		if list.size() != 2:
			continue
		var p: Piece = list[0]
		var q: Piece = list[1]
		if p == q or not alive.has(p) or not alive.has(q) or not _same_build(p, q):
			continue
		# Orient p to end at nid and q to start there.
		if p.a == nid:
			_flip(p)
		if q.b == nid:
			_flip(q)
		if p.b != nid or q.a != nid or p.a == q.b:
			continue # a closed loop (a whole roundabout) stays in two pieces
		if p.oneway != q.oneway:
			continue # one-way in opposite directions: not one street
		if p.flipped != q.flipped and str(p.road.tags.get("sidewalk", "")) in ["left", "right"]:
			continue # mapped in opposite directions: their sidewalks are on opposite sides
		var bend := (p.pts[p.pts.size() - 1] - p.pts[p.pts.size() - 2]).normalized().dot((q.pts[1] - q.pts[0]).normalized())
		if bend < 0.0:
			continue # doubles back on itself: leave the node in
		var joined := p.pts.duplicate()
		joined.append_array(q.pts.slice(1))
		p.pts = joined
		p.b = q.b
		alive.erase(q)
		# q's far end now belongs to p.
		var far: Array = at[q.b]
		far[far.find(q)] = p
	var out: Array[Piece] = []
	for pc in pieces:
		if alive.has(pc):
			out.append(pc)
	return out


## Where a street carries on into another way round a corner (two ways that
## couldn't be joined, being built differently), the corner is rounded off
## like any bend (round_bends) and the node moved to the middle of the arc,
## half of it going to each. A lane or lot entrance meeting the street on
## the corner moves with it.
func _round_joins(pieces: Array[Piece], data: StreetData) -> void:
	var at := {} ## node id -> Array[Piece]
	for pc in pieces:
		for nid: String in [pc.a, pc.b]:
			if not at.has(nid):
				at[nid] = []
			at[nid].append(pc)
	for nid: String in at:
		var list: Array = []
		var lanes: Array = []
		for pc: Piece in at[nid]:
			if is_minor(data, pc.road):
				lanes.append(pc)
			else:
				list.append(pc)
		if list.size() != 2 or list[0] == list[1]:
			continue
		var p: Piece = list[0]
		var q: Piece = list[1]
		var skip := false
		for pc: Piece in [p, q]:
			skip = skip or pc.pts.size() < 2 or str(pc.road.tags.get("junction", "")) in ["roundabout", "circular"] or str(pc.road.tags.get("bridge", "no")) not in ["no", ""]
		if skip:
			continue
		var pp := p.pts if p.b == nid else _reversed(p.pts)
		var qq := q.pts if q.a == nid else _reversed(q.pts)
		var radius := maxf(_class_radius(p.road.highway), _class_radius(q.road.highway))
		var offset := maxf(p.style.x * 0.5 + maxf(p.style.y, 0.0), q.style.x * 0.5 + maxf(q.style.y, 0.0))
		var arc := _fillet(pp[pp.size() - 2], pp[pp.size() - 1], qq[1], radius, offset)
		if arc.size() < 3:
			continue
		var mid := arc.size() / 2
		var np := pp.slice(0, pp.size() - 1)
		np.append_array(arc.slice(0, mid + 1))
		var nq := arc.slice(mid)
		nq.append_array(qq.slice(1))
		p.pts = np if p.b == nid else _reversed(np)
		q.pts = nq if q.a == nid else _reversed(nq)
		for pc: Piece in lanes:
			if pc.a == nid:
				pc.pts[0] = arc[mid]
			if pc.b == nid:
				pc.pts[pc.pts.size() - 1] = arc[mid]


## A dead end shorter than this sticking out of a junction is a scrap of
## the map (the end of a lot aisle, a way drawn a touch past the street it
## joins), not a street: a stub of curb and paint going nowhere.
const STUB := 8.0


func _drop_stubs(pieces: Array[Piece]) -> Array[Piece]:
	var count := {}
	for pc in pieces:
		for nid: String in [pc.a, pc.b]:
			count[nid] = int(count.get(nid, 0)) + 1
	var out: Array[Piece] = []
	for pc in pieces:
		var dead_a := int(count[pc.a]) == 1
		var dead_b := int(count[pc.b]) == 1
		var stub := (dead_a and int(count[pc.b]) >= 3) or (dead_b and int(count[pc.a]) >= 3)
		if stub and polyline_length(pc.pts) < STUB:
			continue
		out.append(pc)
	return out


## Furthest a mapped roundabout point may lie off the circle fitted through
## them all (metres, or this share of the radius if more) for the ring to be
## drawn as that circle. An oval or a teardrop ring stays as mapped.
const RING_FIT := 1.2
const RING_FIT_SHARE := 0.12
## Longest step along a ring once it's a circle (metres, and degrees).
const RING_STEP := 2.0
const RING_STEP_DEG := 8.0


## A roundabout is mapped as a handful of points, drawn straight between:
## a polygon, with its curbs and lane lines kinked at every point and where
## each street joins. A ring whose points all lie near one circle is drawn
## as that circle instead: every ring point, the nodes where streets join
## included, moved onto it, and the arcs between them sampled finely. The
## streets joining it move their end to the node's new place.
func _true_rings(pieces: Array[Piece]) -> void:
	var ring: Array[Piece] = []
	for pc in pieces:
		if str(pc.road.tags.get("junction", "")) in ["roundabout", "circular"] and str(pc.road.tags.get("bridge", "no")) in ["no", ""]:
			ring.append(pc)
	if ring.is_empty():
		return
	# Group the ring pieces sharing nodes into whole roundabouts.
	var root := {}
	var find := func(n: String) -> String:
		while root[n] != n:
			n = root[n]
		return n
	for pc in ring:
		for nid: String in [pc.a, pc.b]:
			if not root.has(nid):
				root[nid] = nid
		var ra: String = find.call(pc.a)
		var rb: String = find.call(pc.b)
		if ra != rb:
			root[rb] = ra
	var groups := {}
	for pc in ring:
		var g: String = find.call(pc.a)
		if not groups.has(g):
			groups[g] = []
		groups[g].append(pc)
	for g: String in groups:
		var list: Array = groups[g]
		# A closed loop: every node on it ends exactly two of its pieces.
		var ends := {}
		var pts := PackedVector2Array()
		for pc: Piece in list:
			ends[pc.a] = int(ends.get(pc.a, 0)) + 1
			ends[pc.b] = int(ends.get(pc.b, 0)) + 1
			pts.append_array(pc.pts)
		var closed := true
		for nid: String in ends:
			closed = closed and int(ends[nid]) == 2
		if not closed or pts.size() < 6:
			continue
		var fit := _fit_circle(pts)
		if fit.z <= 0.0:
			continue
		var c := Vector2(fit.x, fit.y)
		var r := fit.z
		var worst := 0.0
		for p in pts:
			worst = maxf(worst, absf(p.distance_to(c) - r))
		if r < 4.0 or r > 80.0 or worst > maxf(RING_FIT, r * RING_FIT_SHARE):
			continue
		var moved := {}
		for pc: Piece in list:
			# Which way round this piece goes, and how far: the turn from
			# point to point, each taken the short way.
			var sweep := 0.0
			for i in range(1, pc.pts.size()):
				sweep += wrapf((pc.pts[i] - c).angle() - (pc.pts[i - 1] - c).angle(), -PI, PI)
			var a0 := (pc.pts[0] - c).angle()
			var n := maxi(2, maxi(ceili(absf(sweep) * r / RING_STEP), ceili(rad_to_deg(absf(sweep)) / RING_STEP_DEG)))
			var arc := PackedVector2Array()
			for k in n + 1:
				arc.append(c + Vector2.from_angle(a0 + sweep * float(k) / float(n)) * r)
			pc.pts = arc
			moved[pc.a] = arc[0]
			moved[pc.b] = arc[arc.size() - 1]
		# The streets joining the ring follow their node onto it.
		for pc in pieces:
			if list.has(pc):
				continue
			if moved.has(pc.a):
				pc.pts[0] = moved[pc.a]
			if moved.has(pc.b):
				pc.pts[pc.pts.size() - 1] = moved[pc.b]


## The circle through `pts` that fits them best (least squares, Kasa's
## method): Vector3(centre x, centre z, radius), radius 0 if there's none.
static func _fit_circle(pts: PackedVector2Array) -> Vector3:
	var m := Vector2.ZERO
	for p in pts:
		m += p
	m /= float(pts.size())
	# Solve for x² + z² + D x + E z + F = 0 about the mean (small numbers).
	var sxx := 0.0
	var sxy := 0.0
	var syy := 0.0
	var sx := 0.0
	var sy := 0.0
	var sxz := 0.0
	var syz := 0.0
	var sz := 0.0
	for p0 in pts:
		var p := p0 - m
		var z := p.length_squared()
		sxx += p.x * p.x
		sxy += p.x * p.y
		syy += p.y * p.y
		sx += p.x
		sy += p.y
		sxz += p.x * z
		syz += p.y * z
		sz += z
	var nn := float(pts.size())
	var a := Basis(Vector3(sxx, sxy, sx), Vector3(sxy, syy, sy), Vector3(sx, sy, nn))
	if absf(a.determinant()) < 1e-9:
		return Vector3.ZERO
	var s := a.inverse() * Vector3(-sxz, -syz, -sz)
	var c := Vector2(-s.x * 0.5, -s.y * 0.5)
	var r2 := c.length_squared() - s.z
	if r2 <= 0.0:
		return Vector3.ZERO
	return Vector3(c.x + m.x, c.y + m.y, sqrt(r2))


## Where a divided road begins at a junction (the two carriageways and the
## two-way street meeting a side street at one point), the carriageways
## would meet the junction box side by side with blunt ends. Instead the
## two-way street carries on through the junction a little way to a node of
## its own where the carriageways split (see _find_splits), clear of the box.
func _detach_splits(pieces: Array[Piece]) -> void:
	var at := {}
	for pc in pieces:
		for nid: String in [pc.a, pc.b]:
			if not at.has(nid):
				at[nid] = []
			at[nid].append(pc)
	for nid: String in at:
		var list: Array = at[nid]
		if list.size() < 4:
			continue
		var t: Piece = null
		var pair: Array[Piece] = []
		var dirs := {}
		for pc: Piece in list:
			if pc.a == pc.b:
				continue
			dirs[pc] = _leaving_dir(pc.pts, pc.a == nid)
		for i in list.size():
			for j in range(i + 1, list.size()):
				var p: Piece = list[i]
				var q: Piece = list[j]
				if p.oneway == 0 or q.oneway == 0 or not dirs.has(p) or not dirs.has(q):
					continue
				if (dirs[p] as Vector2).dot(dirs[q]) < 0.5:
					continue
				# One leaves the node, the other comes into it.
				if ((p.oneway == 1) == (p.a == nid)) == ((q.oneway == 1) == (q.a == nid)):
					continue
				var mid := ((dirs[p] as Vector2) + (dirs[q] as Vector2)).normalized()
				for o: Piece in list:
					if o.oneway == 0 and dirs.has(o) and (dirs[o] as Vector2).dot(mid) < -0.85:
						t = o
				if t != null:
					pair = [p, q]
					break
			if t != null:
				break
		if t == null:
			continue
		# Past the junction box: about the width of the widest street there.
		var reach := 0.0
		for pc: Piece in list:
			reach = maxf(reach, pc.style.x * 0.5 + maxf(pc.style.y, 0.0))
		var d := reach * 1.6 + 4.0
		var ok := true
		for pc in pair:
			ok = ok and polyline_length(pc.pts) > d * 2.5
		if not ok:
			continue
		var split_id := nid + "~split"
		var ends: Array[Vector2] = []
		for pc in pair:
			var from_here := pc.a == nid
			var pts := pc.pts if from_here else _reversed(pc.pts)
			var cut := _cut(pts, d)
			ends.append(cut[0])
		var mid_pt := (ends[0] + ends[1]) * 0.5
		for pc in pair:
			var from_here := pc.a == nid
			var pts := pc.pts if from_here else _reversed(pc.pts)
			var rest: PackedVector2Array = _cut(pts, d)
			rest[0] = mid_pt
			if from_here:
				pc.pts = rest
				pc.a = split_id
			else:
				pc.pts = _reversed(rest)
				pc.b = split_id
		var x := Piece.new()
		x.road = t.road
		x.a = nid
		x.b = split_id
		x.pts = PackedVector2Array([at_point(pieces, nid), mid_pt])
		x.style = t.style
		x.oneway = 0
		pieces.append(x)


## Where node nid lies, from the pieces ending there.
static func at_point(pieces: Array[Piece], nid: String) -> Vector2:
	for pc in pieces:
		if pc.a == nid:
			return pc.pts[0]
		if pc.b == nid:
			return pc.pts[pc.pts.size() - 1]
	return Vector2.ZERO


## The polyline from `dist` along it to its end (its first point the cut).
static func _cut(pts: PackedVector2Array, dist: float) -> PackedVector2Array:
	var remaining := dist
	for i in range(pts.size() - 1):
		var seg := pts[i].distance_to(pts[i + 1])
		if remaining < seg:
			var out := PackedVector2Array([pts[i].lerp(pts[i + 1], remaining / seg)])
			out.append_array(pts.slice(i + 1))
			return out
		remaining -= seg
	return PackedVector2Array([pts[pts.size() - 1]])


static func _reversed(pts: PackedVector2Array) -> PackedVector2Array:
	var r := pts.duplicate()
	r.reverse()
	return r


static func _flip(pc: Piece) -> void:
	var t := pc.a
	pc.a = pc.b
	pc.b = t
	pc.flipped = not pc.flipped
	var r := pc.pts.duplicate()
	r.reverse()
	pc.pts = r
	pc.oneway = -pc.oneway


static func _same_build(p: Piece, q: Piece) -> bool:
	if p.road.name != q.road.name or p.road.highway != q.road.highway or not p.style.is_equal_approx(q.style):
		return false
	if (p.oneway == 0) != (q.oneway == 0):
		return false
	for tag: String in ["bridge", "junction", "lanes", "sidewalk", "service", "cycleway", "cycleway:both"]:
		if str(p.road.tags.get(tag, "")) != str(q.road.tags.get(tag, "")):
			return false
	return true


func _add_edge(r: StreetData.Road, a: String, b: String, pts: PackedVector2Array, style: Vector3, oneway: int, flipped := false) -> void:
	if a == b or pts.size() < 2:
		return
	var e := RoadEdge.new()
	e.index = edges.size()
	e.name = r.name
	e.highway = r.highway
	e.oneway = oneway
	e.a = a
	e.b = b
	e.points = pts
	e.half_width = style.x * 0.5
	e.sidewalk = maxf(style.y, 0.0)
	e.shoulder = style.z
	e.bridge = str(r.tags.get("bridge", "no")) not in ["no", ""]
	e.roundabout = str(r.tags.get("junction", "")) in ["roundabout", "circular"]
	e.lanes = str(r.tags.get("lanes", "")).to_int()
	if oneway == 0 and (str(r.tags.get("cycleway", "")) == "lane" or str(r.tags.get("cycleway:both", "")) == "lane"):
		e.bike_lane = str(r.tags.get("tca:bike_lane", "1.6")).to_float()
	e.minor = r.highway in ["service", "track"]
	e.hand_set = r.tags.has("tca:width") or r.tags.has("tca:sidewalk")
	e.across_median = str(r.tags.get("tca:across_median", "")) == "yes"
	e.base = Vector3(e.half_width, e.sidewalk, e.sidewalk)
	_apply_fit(e)
	# OSM sidewalk=left or right: a sidewalk on that side of the way as it's
	# drawn (University Avenue beside the Experimental Farm has none on the
	# farm's side), the other side grass to the curb.
	var only := str(r.tags.get("sidewalk", ""))
	if only in ["left", "right"] and not e.hand_set:
		if (only == "right") != flipped:
			e.sidewalk_left = 0.0
		else:
			e.sidewalk_right = 0.0
	if not e.roundabout and not e.bridge:
		pts = round_bends(pts, _bend_radius(e), e.half_width + maxf(e.walk(1), e.walk(-1)))
		e.points = pts
	e.length = polyline_length(pts)
	e.bounds = Rect2(pts[0], Vector2.ZERO)
	for p in pts:
		e.bounds = e.bounds.expand(p)
	if e.length < 0.5:
		return
	edges.append(e)
	nodes[a] = pts[0]
	nodes[b] = pts[pts.size() - 1]
	_add_incident(a, e, true)
	_add_incident(b, e, false)


## How tight a bend a street of e's class takes: OSM draws a corner as a
## single point, where the real street sweeps round.
static func _bend_radius(e: RoadEdge) -> float:
	return _class_radius(e.highway)


static func _class_radius(highway: String) -> float:
	match highway:
		"motorway", "trunk":
			return 80.0
		"primary":
			return 40.0
		"secondary":
			return 25.0
		"tertiary":
			return 15.0
		"motorway_link", "trunk_link", "primary_link", "secondary_link", "tertiary_link":
			return 30.0
	return 10.0


## Furthest a rounded bend moves the street off the mapped corner.
const BEND_SHIFT := 3.0
## A mapped point turning less than this (degrees) is taken as straight on,
## in telling a curve (points turning the same way one after another) from
## a corner.
const CURVE_MIN_TURN := 2.0


## The polyline with every bend in it rounded off into an arc of the given
## radius (or, along a curve, as wide as the points allow: _fillet), kept to
## within BEND_SHIFT of the mapped corner, but never
## tighter than `offset` plus a metre (the inside of the sidewalk would fold
## back on itself) and only as far as the straights either side allow (half
## of each, so neighbouring bends don't overlap); a bend that can't be
## rounded keeps its corner. The ends stay put.
static func round_bends(pts: PackedVector2Array, radius: float, offset: float) -> PackedVector2Array:
	if pts.size() < 3:
		return pts
	# Points OSM puts along a straight (a crossing, a driveway, where a way
	# was split) would leave only a short straight either side of a corner.
	pts = simplify(pts, 0.25)
	if pts.size() < 3:
		return pts
	# Which way each point turns (OSM draws a curve as a run of points all
	# turning the same way; a corner is one point turning alone).
	var turn := PackedFloat32Array()
	turn.resize(pts.size())
	for i in range(1, pts.size() - 1):
		var t := (pts[i] - pts[i - 1]).angle_to(pts[i + 1] - pts[i])
		turn[i] = t if absf(t) > deg_to_rad(CURVE_MIN_TURN) else 0.0
	var out := PackedVector2Array([pts[0]])
	var i := 1
	while i < pts.size() - 1:
		var curve := turn[i] != 0.0 and (turn[i] * turn[i - 1] > 0.0 or turn[i] * turn[i + 1] > 0.0)
		var arc := _fillet(pts[i - 1], pts[i], pts[i + 1], radius, offset, curve)
		if arc.is_empty() and i + 2 < pts.size() and turn[i] * turn[i + 1] > 0.0:
			# Two corners turning the same way with too short a straight
			# between them to round either (the end of a crescent, a street
			# doubling back round a block): one arc round both, from the
			# corner the straights either side would meet at.
			arc = _merged_fillet(pts, turn, i, radius, offset)
			if not arc.is_empty():
				i += 1
		if arc.is_empty():
			arc.append(pts[i])
		i += 1
		for q in arc:
			# Two bends sharing a short straight meet at its middle.
			if q.distance_to(out[out.size() - 1]) > 0.05:
				out.append(q)
	if pts[pts.size() - 1].distance_to(out[out.size() - 1]) > 0.05:
		out.append(pts[pts.size() - 1])
	else:
		out[out.size() - 1] = pts[pts.size() - 1]
	return out


## One arc round the corners at pts[i] and pts[i + 1] (see round_bends):
## the straights before and after them carried on to where they meet, and
## that corner rounded, using as much of each straight as the bends
## beyond it leave. Empty if they don't meet ahead of both corners or it
## can't be rounded.
static func _merged_fillet(pts: PackedVector2Array, turn: PackedFloat32Array, i: int, radius: float, offset: float) -> PackedVector2Array:
	var a := pts[i - 1]
	var b := pts[i + 2]
	var d0 := (pts[i] - a).normalized()
	var d2 := (b - pts[i + 1]).normalized()
	var meet: Variant = Geometry2D.line_intersects_line(a, d0, pts[i + 1], d2)
	if meet == null:
		return PackedVector2Array()
	var v: Vector2 = meet
	if (v - pts[i]).dot(d0) < 0.0 or (pts[i + 1] - v).dot(d2) < 0.0:
		return PackedVector2Array()
	# Where the straights are free from: their far ends, or halfway along
	# them if there's a bend there too.
	var from := a if i - 1 == 0 or turn[i - 1] == 0.0 else a.lerp(pts[i], 0.5)
	var to := b if i + 2 == pts.size() - 1 or turn[i + 2] == 0.0 else b.lerp(pts[i + 1], 0.5)
	var arc := _fillet(from, v, to, radius, offset, true, 0.95)
	# Kept near the mapped street, as any bend (BEND_SHIFT): a street that
	# really turns two corners round a building keeps them.
	for q in arc:
		var off := INF
		for j in range(i - 1, i + 2):
			off = minf(off, q.distance_to(Geometry2D.get_closest_point_to_segment(q, pts[j], pts[j + 1])))
		if off > BEND_SHIFT:
			return PackedVector2Array()
	return arc


## The polyline with the points that lie within `tolerance` of the line
## through their neighbours left out (Douglas-Peucker). The ends stay.
static func simplify(pts: PackedVector2Array, tolerance: float) -> PackedVector2Array:
	var keep := PackedByteArray()
	keep.resize(pts.size())
	keep[0] = 1
	keep[pts.size() - 1] = 1
	var stack: Array[Vector2i] = [Vector2i(0, pts.size() - 1)]
	while not stack.is_empty():
		var span: Vector2i = stack.pop_back()
		var worst := -1.0
		var at := -1
		for i in range(span.x + 1, span.y):
			var d := pts[i].distance_to(Geometry2D.get_closest_point_to_segment(pts[i], pts[span.x], pts[span.y]))
			if d > worst:
				worst = d
				at = i
		if at >= 0 and worst > tolerance:
			keep[at] = 1
			stack.append(Vector2i(span.x, at))
			stack.append(Vector2i(at, span.y))
	var out := PackedVector2Array()
	for i in pts.size():
		if keep[i] != 0:
			out.append(pts[i])
	return out


## The arc rounding off corner p between prev and next (see round_bends),
## from where it leaves the straight before to where it joins the one
## after, using at most `share` of the shorter straight; empty if the
## corner stays sharp.
static func _fillet(prev: Vector2, p: Vector2, next: Vector2, radius: float, offset: float, curve := false, share := 0.5) -> PackedVector2Array:
	var out := PackedVector2Array()
	var d0 := p - prev
	var d1 := next - p
	var l0 := d0.length()
	var l1 := d1.length()
	if l0 < 0.05 or l1 < 0.05:
		return out
	d0 /= l0
	d1 /= l1
	var turn := absf(d0.angle_to(d1))
	if turn < deg_to_rad(4.0) or turn > deg_to_rad(150.0):
		return out
	var half := turn * 0.5
	# Tighter than the offset and the inside curb would fold back: a
	# bend that can't be rounded that wide keeps its sharp corner.
	var least := offset + 1.0
	# A point along a curve rounds as wide as the straights either side
	# allow, so the curve's arcs meet halfway along each straight and it
	# sweeps round in one, as the real street does, instead of running
	# straight between mapped points with a tight bend at each.
	var widest := radius
	if curve:
		widest = maxf(radius, minf(l0, l1) * share / tan(half))
	var r := maxf(minf(widest, BEND_SHIFT / (1.0 / cos(half) - 1.0)), least)
	var tl := minf(r * tan(half), minf(l0, l1) * share)
	r = tl / tan(half)
	if r < least:
		return out
	var a := p - d0 * tl
	var steps := maxi(2, ceili(rad_to_deg(turn) / 10.0))
	# The arc's centre is r to the inside of both straights.
	var side := signf(d0.cross(d1))
	var c := a + Vector2(-d0.y, d0.x) * side * r
	var a0 := (a - c).angle()
	for k in steps + 1:
		out.append(c + Vector2.from_angle(a0 + turn * side * float(k) / float(steps)) * r)
	return out


## Narrows e to the width tools/fit_streets.gd fitted between the buildings
## along it, if there is one and it was fitted from e's present width.
func _apply_fit(e: RoadEdge) -> void:
	var f: Variant = _fit.get(edge_key(e.a, e.b))
	var flip := false
	if f == null:
		f = _fit.get(edge_key(e.b, e.a))
		flip = true
	if not (f is Dictionary):
		return
	var b: Array = f.get("base", [])
	var w: Array = f.get("fit", [])
	if b.size() != 3 or w.size() != 3:
		return
	var r := 2 if flip else 1
	var l := 1 if flip else 2
	if absf(float(b[0]) - e.base.x) > 0.01 or absf(float(b[r]) - e.base.y) > 0.01 or absf(float(b[l]) - e.base.z) > 0.01:
		return
	e.half_width = float(w[0])
	e.sidewalk_right = float(w[r])
	e.sidewalk_left = float(w[l])


static func edge_key(a: String, b: String) -> String:
	return "%s>%s" % [a, b]


func _add_incident(nid: String, e: RoadEdge, at_start: bool) -> void:
	var inc := Incident.new()
	inc.edge = e
	inc.at_start = at_start
	inc.dir = _leaving_dir(e.points, at_start)
	inc.angle = atan2(inc.dir.y, inc.dir.x)
	if not incidents.has(nid):
		incidents[nid] = []
	incidents[nid].append(inc)


## Direction leaving the end of a polyline, measured over the first few metres
## so a tiny kink in the OSM line does not swing the whole intersection.
static func _leaving_dir(pts: PackedVector2Array, from_start: bool) -> Vector2:
	var n := pts.size()
	var origin := pts[0] if from_start else pts[n - 1]
	for k in range(1, n):
		var q := pts[k] if from_start else pts[n - 1 - k]
		if origin.distance_to(q) >= 4.0 or k == n - 1:
			return (q - origin).normalized()
	return Vector2.RIGHT


# --- queries -------------------------------------------------------------------

func degree(nid: String) -> int:
	return (incidents.get(nid, []) as Array).size()


## Offset from the road centreline (metres) for a given level along edge e,
## on side +1 (right, driving a->b) or -1.
func offset_for(e: RoadEdge, level: int, side: int = 1) -> float:
	return _offset_with(e, level, e.walk(side))


## offset_for with the sidewalk (or median curb) width given.
static func _offset_with(e: RoadEdge, level: int, w: float) -> float:
	match level:
		Level.CURB:
			return e.half_width
		Level.WALK:
			return e.half_width + w * 0.6
		Level.PROP:
			if w <= 0.0:
				return e.half_width + 1.2 # on the verge beside a highway
			return e.half_width + minf(0.55, w * 0.3)
		_:
			return e.half_width + w


## Which side of its edge (+1 right / -1 left, driving a->b) is on the
## right of an incident (looking out from the junction along it).
static func _right_side(inc: Incident) -> int:
	return 1 if inc.at_start else -1


func incident_index(nid: String, e: RoadEdge, at_start: bool) -> int:
	var list: Array = incidents.get(nid, [])
	for k in list.size():
		var inc: Incident = list[k]
		if inc.edge == e and inc.at_start == at_start:
			return k
	return -1


## The corner point in the sector between incident k and incident k+1 at
## node nid: `offset_for(level)` metres from each of the two streets.
## This is the right-hand side of incident k.
##
## Where the corner is rounded (rounds), the point on the round at that
## level's depth in from the curb, half way round: where a pole or a person
## waiting at the corner stands. sharp_corner is the corner as drawn square.
func corner_right(nid: String, k: int, level: int) -> Vector2:
	var rd := round_at(nid, k)
	if rd != null:
		var list: Array = incidents[nid]
		var inc_i: Incident = list[k]
		var inc_j: Incident = list[(k + 1) % list.size()]
		var x := (offset_for(inc_i.edge, level, _right_side(inc_i)) - inc_i.edge.half_width
			+ offset_for(inc_j.edge, level, -_right_side(inc_j)) - inc_j.edge.half_width) * 0.5
		return rd.at(0.5, x)
	return sharp_corner(nid, k, level)


## corner_right as the two streets' lines meet, square.
func sharp_corner(nid: String, k: int, level: int) -> Vector2:
	var list: Array = incidents[nid]
	var center: Vector2 = nodes[nid]
	var inc_i: Incident = list[k]
	var hi := offset_for(inc_i.edge, level, _right_side(inc_i))
	if list.size() == 1:
		return center + _perp(inc_i.dir) * hi
	var inc_j: Incident = list[(k + 1) % list.size()]
	return center + _solve_corner(inc_i.dir, hi, inc_j.dir, offset_for(inc_j.edge, level, -_right_side(inc_j)))


## The left-hand side of incident k (= the right-hand corner of incident k-1).
func corner_left(nid: String, k: int, level: int) -> Vector2:
	var list: Array = incidents[nid]
	if list.size() == 1:
		var inc: Incident = list[0]
		return (nodes[nid] as Vector2) - _perp(inc.dir) * offset_for(inc.edge, level, -_right_side(inc))
	return corner_right(nid, (k - 1 + list.size()) % list.size(), level)


## Offset v from the node such that v is hi to the right of street i and hj to
## the left of street j (j is the next street counter-clockwise... in angle order).
static func _solve_corner(di: Vector2, hi: float, dj: Vector2, hj: float) -> Vector2:
	var p_i := _perp(di)
	var pj := _perp(dj)
	# dot(v, p_i) = hi and dot(v, pj) = -hj
	var det := p_i.x * pj.y - p_i.y * pj.x
	if absf(det) < 0.08:
		# The two streets are (nearly) in line: the corner just sits beside them.
		return p_i * (hi + hj) * 0.5
	var v := Vector2((hi * pj.y + p_i.y * hj) / det, (-p_i.x * hj - pj.x * hi) / det)
	# Very shallow angles (a ramp joining a highway) would put the corner far
	# down the road; keep it within a couple of road widths and let the two
	# roadways themselves cover the rest.
	var limit := maxf(hi, hj) * 2.5
	if v.length() > limit:
		v = v.normalized() * limit
	return v


static func _perp(d: Vector2) -> Vector2:
	return Vector2(-d.y, d.x)


## A line running alongside edge e at the given level, from node a to node b.
## side = +1 for the right-hand side driving a->b, -1 for the left. The ends
## are the junction corners, so lines from neighbouring streets meet exactly.
## Where the street carries straight on into a wider or narrower one, the
## wider of the two tapers to meet the narrower instead of stepping out.
func side_line(e: RoadEdge, side: int, level: int) -> PackedVector2Array:
	var ka := incident_index(e.a, e, true)
	var kb := incident_index(e.b, e, false)
	var own := offset_for(e, level, side)
	# At b the edge points back towards a, so its right/left are swapped.
	var seam_a := _seam(e.a, ka, level, side > 0)
	var seam_b := _seam(e.b, kb, level, side < 0)
	var la := taper_length(e, e.a, ka)
	var lb := taper_length(e, e.b, kb)
	var median := side == e.median_side and not e.median_profile.is_empty()
	var out := PackedVector2Array()
	out.append(line_corner(e.a, ka, level, side > 0))
	for st in stations(e):
		var along := st.x
		var here := own
		if median:
			var w := e.median_at(along)
			here = _offset_with(e, level, maxf(w, 0.0)) + maxf(-w, 0.0)
		var o := here
		if seam_a >= 0.0 and along < la:
			o = lerpf(seam_a, here, along / la)
		if seam_b >= 0.0 and e.length - along < lb:
			o = lerpf(seam_b, here, (e.length - along) / lb)
		var i := int(st.y)
		if i > 0:
			out.append(_miter(e.points[i - 1], e.points[i], e.points[i + 1], o * float(side)))
		else:
			var sp := sample(e.points, along)
			out.append((sp[0] as Vector2) + _perp(sp[1]) * o * float(side))
	out.append(line_corner(e.b, kb, level, side < 0))
	_unfold(out)
	return out


## On the inside of a bend tighter than the line's offset, the offset line
## loops back on itself (a bow tie of curb or sidewalk standing out of the
## corner). Each loop is pinched shut: the points on it all move to where
## the line crosses itself, so the line keeps its point count and still
## pairs up with the street's other side lines.
static func _unfold(line: PackedVector2Array) -> void:
	var n := line.size()
	var i := 0
	while i < n - 3:
		var cut := -1
		var at := Vector2.ZERO
		for j in range(mini(n - 2, i + 16), i + 1, -1):
			var x: Variant = Geometry2D.segment_intersects_segment(line[i], line[i + 1], line[j], line[j + 1])
			if x != null:
				cut = j
				at = x
				break
		if cut < 0:
			i += 1
			continue
		for k in range(i + 1, cut + 1):
			line[k] = at
		i = cut


## Where a side line of incident k starts: the junction corner it shares
## with the next street round (right) or the one before (left). Two streets
## leaving at a shallow angle (a ramp, a road forking) have no sensible
## shared corner: their curbs only cross far down the road. There each
## street starts square across its own end and the two roadways overlap.
func line_corner(nid: String, k: int, level: int, right: bool) -> Vector2:
	var list: Array = incidents[nid]
	var n := list.size()
	if splits.has(nid):
		return _split_corner(nid, list[k], level, right)
	# At a rounded corner the street's lines start square across it where
	# the round meets its curb.
	var rd := round_at(nid, k if right else (k - 1 + n) % n)
	if rd != null:
		var inc: Incident = list[k]
		var side := _right_side(inc) if right else -_right_side(inc)
		var s := rd.along_a if right else rd.along_b
		return _out_along(inc, s, offset_for(inc.edge, level, side), right)[0]
	if n >= 2:
		var inc: Incident = list[k]
		var center: Vector2 = nodes[nid]
		var seam := _seam(nid, k, level, right)
		if seam >= 0.0:
			return center + _perp(inc.dir) * seam * (1.0 if right else -1.0)
		var other: Incident = list[(k + 1) % n] if right else list[(k - 1 + n) % n]
		if inc.dir.dot(other.dir) > SHALLOW_DOT:
			var side := _right_side(inc) if right else -_right_side(inc)
			return center + _perp(inc.dir) * offset_for(inc.edge, level, side) * (1.0 if right else -1.0)
	return corner_right(nid, k, level) if right else corner_left(nid, k, level)


## Where incident k carries straight on through node nid into another street
## (with nothing crossing on that side, though a ramp may fork off), the
## offset both streets' side lines share at the node: the narrower of the
## two, so the wider one tapers in to meet it. -1 if there is no such street.
func _seam(nid: String, k: int, level: int, right: bool) -> float:
	var list: Array = incidents.get(nid, [])
	var n := list.size()
	if n < 2:
		return -1.0
	var inc: Incident = list[k]
	if splits.has(nid):
		var sp: Split = splits[nid]
		if inc == sp.t:
			return -1.0
		var c := _split_corner(nid, inc, level, right) - (nodes[nid] as Vector2)
		return absf(c.dot(_perp(inc.dir)))
	var t := _through(nid, k)
	if t < 0 or _through(nid, t) != k:
		return -1.0
	var thru: Incident = list[t]
	var step := 1 if right else -1
	var m := (k + step + n) % n
	while m != t:
		var mid: Incident = list[m]
		if mid.dir.dot(inc.dir) <= SHALLOW_DOT and mid.dir.dot(thru.dir) <= SHALLOW_DOT:
			return -1.0 # a street crosses on this side: a real corner
		m = (m + step + n) % n
	var own := offset_for(inc.edge, level, _right_side(inc) if right else -_right_side(inc))
	var other := offset_for(thru.edge, level, -_right_side(thru) if right else _right_side(thru))
	return minf(own, other)


## The incident at node nid that incident k carries straight on into: one
## heading the opposite way (within about 20 degrees), the same street by
## preference (so a highway carries on into the highway, not a ramp beside
## it), else the most nearly straight. -1 if none.
func _through(nid: String, k: int) -> int:
	var list: Array = incidents[nid]
	var inc: Incident = list[k]
	var t := -1
	var best := INF
	for j in list.size():
		if j == k:
			continue
		var o: Incident = list[j]
		var d := inc.dir.dot(o.dir)
		if d > -0.94:
			continue
		var score := d - (1.0 if o.edge.name == inc.edge.name and o.edge.highway == inc.edge.highway else 0.0)
		if score < best:
			best = score
			t = j
	return t


## How long the taper is at the end of e at node nid (0 if it doesn't
## narrow there): longer for a bigger change, never more than half the street.
func taper_length(e: RoadEdge, nid: String, k: int) -> float:
	if splits.has(nid):
		return float((splits[nid] as Split).taper.get(incidents[nid][k], 0.0))
	var delta := 0.0
	for level: int in [Level.CURB, Level.BACK]:
		for right: bool in [true, false]:
			var seam := _seam(nid, k, level, right)
			if seam >= 0.0:
				var side := _right_side(incidents[nid][k]) if right else -_right_side(incidents[nid][k])
				delta = maxf(delta, offset_for(e, level, side) - seam)
	if delta < 0.05:
		return 0.0
	return minf(clampf(delta * 10.0, 6.0, 40.0), e.length * 0.45)


## The points along edge e that its side lines bend at, as (distance along,
## point index), or index 0 for an extra point where a taper ends. Points
## that lie inside a junction's corners (OSM often puts a crossing a few
## metres from the junction) are left out: the curb would run out to the
## corner and then fold back to them. Every side line of an edge uses the
## same stations, so the lines still pair up point for point.
func stations(e: RoadEdge) -> Array[Vector2]:
	var ka := incident_index(e.a, e, true)
	var kb := incident_index(e.b, e, false)
	var reach_a := _corner_reach(e.a, ka)
	var reach_b := _corner_reach(e.b, kb)
	var out: Array[Vector2] = []
	var along := 0.0
	for i in range(1, e.points.size() - 1):
		along += e.points[i - 1].distance_to(e.points[i])
		if along > reach_a + 0.5 and e.length - along > reach_b + 0.5:
			out.append(Vector2(along, i))
	var extra: Array[float] = [taper_length(e, e.a, ka), e.length - taper_length(e, e.b, kb)]
	# A row square across the street where its mouth is squared off beside a
	# rounded corner (junction_polygon).
	var sq_a := mouth_square(e.a, ka) if ka >= 0 and rounds.has(e.a) else -1.0
	var sq_b := mouth_square(e.b, kb) if kb >= 0 and rounds.has(e.b) else -1.0
	if sq_a > 0.0:
		extra.append(sq_a)
	if sq_b > 0.0:
		extra.append(e.length - sq_b)
	# Where the median curb's width changes along a divided road.
	for q in e.median_profile:
		if q.x > reach_a + 0.5 and e.length - q.x > reach_b + 0.5:
			extra.append(q.x)
	for s: float in extra:
		if s <= 0.5 or s >= e.length - 0.5:
			continue
		var clash := false
		for st in out:
			clash = clash or absf(st.x - s) < 0.5
		if not clash:
			out.append(Vector2(s, 0))
	out.sort()
	return out


## How far along incident k the corners of node nid reach (the furthest of
## the curb and back-of-sidewalk corners on both sides).
func _corner_reach(nid: String, k: int) -> float:
	if degree(nid) < 2:
		return 0.0
	var inc: Incident = incidents[nid][k]
	var center: Vector2 = nodes[nid]
	var reach := 0.0
	for level: int in [Level.CURB, Level.BACK]:
		reach = maxf(reach, (line_corner(nid, k, level, false) - center).dot(inc.dir))
		reach = maxf(reach, (line_corner(nid, k, level, true) - center).dot(inc.dir))
	return reach


static func _miter(prev: Vector2, cur: Vector2, next: Vector2, off: float) -> Vector2:
	var n1 := _perp((cur - prev).normalized())
	var n2 := _perp((next - cur).normalized())
	var m := (n1 + n2)
	if m.length() < 0.001:
		return cur + n1 * off
	m = m.normalized()
	return cur + m * (off / maxf(m.dot(n1), 0.3))


## How far from the node, along incident k, the road leaves the junction box.
##
## With `rounded`, past a rounded corner's curb (where the street's own curb
## starts); without, to its square corners (which decide which junctions are
## too close together to keep apart, before any rounding).
func mouth_distance(nid: String, k: int, rounded := true) -> float:
	var n := degree(nid)
	if n < 3 or splits.has(nid):
		return 0.0
	var inc: Incident = incidents[nid][k]
	var center: Vector2 = nodes[nid]
	var l := sharp_corner(nid, (k - 1 + n) % n, Level.CURB) - center
	var r := sharp_corner(nid, k, Level.CURB) - center
	var out := maxf(0.0, maxf(l.dot(inc.dir), r.dot(inc.dir)))
	if rounded:
		var ra := round_at(nid, k)
		var rb := round_at(nid, (k - 1 + n) % n)
		if ra != null:
			out = maxf(out, ra.along_a)
		if rb != null:
			out = maxf(out, rb.along_b)
	return out


## Curb corners around a junction, in angle order.
func junction_polygon(nid: String, level: int = Level.CURB) -> PackedVector2Array:
	# The same corners the streets' side lines start from, so the box meets
	# every street exactly. Between two streets that each start square across
	# their own end (a shallow fork, or one carrying straight on) the two
	# corners differ and both go in.
	# A rounded corner goes in as its round, from one street's curb to the
	# next.
	# Next to one, the street's mouth is squared off across it (mouth_square)
	# so the box ends in a straight line across the roadway, as the street's
	# own surface starts.
	var out := PackedVector2Array()
	var n := degree(nid)
	var curb := level == Level.CURB
	for k in n:
		var r := line_corner(nid, k, level, true)
		var l := line_corner(nid, (k + 1) % n, level, false)
		if curb:
			var sq := _square_point(nid, k, true)
			if sq != Vector2.INF:
				out.append(sq)
		var rd := round_at(nid, k) if curb else null
		if rd != null:
			out.append_array(round_line(rd))
		else:
			out.append(r)
			if l.distance_to(r) > 0.05:
				out.append(l)
		if curb:
			var sq := _square_point(nid, (k + 1) % n, false)
			if sq != Vector2.INF:
				out.append(sq)
	return out


## How far out from node nid incident k's mouth is squared off across the
## street: where its curb on the far side of a rounded corner starts (the
## further, if both sides are rounded). -1 if neither side is rounded.
func mouth_square(nid: String, k: int) -> float:
	var n := degree(nid)
	var rr := round_at(nid, k)
	var rl := round_at(nid, (k - 1 + n) % n)
	if rr == null and rl == null:
		return -1.0
	var inc: Incident = incidents[nid][k]
	var center: Vector2 = nodes[nid]
	var a_r := rr.along_a if rr != null else (line_corner(nid, k, Level.CURB, true) - center).dot(inc.dir)
	var a_l := rl.along_b if rl != null else (line_corner(nid, k, Level.CURB, false) - center).dot(inc.dir)
	return maxf(a_r, a_l)


## The point on incident k's curb (its right side, or left) where its mouth
## is squared off, if that's further out than the curb starts; else INF.
func _square_point(nid: String, k: int, right: bool) -> Vector2:
	var s := mouth_square(nid, k)
	if s < 0.0:
		return Vector2.INF
	var inc: Incident = incidents[nid][k]
	var center: Vector2 = nodes[nid]
	var start := line_corner(nid, k, Level.CURB, right) - center
	if s - start.dot(inc.dir) < 0.2:
		return Vector2.INF
	return center + inc.dir * s + _perp(inc.dir) * start.dot(_perp(inc.dir))


# --- rounded corners --------------------------------------------------------------

## A junction corner rounded off as a curb is laid: a curve (a cubic, as
## near a circle's arc as makes no odds) from incident k's curb, `along_a`
## metres out from the node, round to incident k+1's, `along_b` out,
## leaving each curb the way it runs there (so a street that bends away
## from the junction still meets its round smoothly). walk_a and walk_b
## are the sidewalks on the two sides that meet there (either may be none:
## the sidewalk then narrows round the corner to nothing).
class Round:
	var p0: Vector2
	var p1: Vector2
	var p2: Vector2
	var p3: Vector2
	var side := 1.0 ## which way from the curve the sidewalk lies
	var radius: float ## about how tight it is
	var sweep: float ## radians it turns through
	var along_a: float
	var along_b: float
	var walk_a: float
	var walk_b: float

	func point(t: float) -> Vector2:
		var u := 1.0 - t
		return p0 * (u * u * u) + p1 * (3.0 * u * u * t) + p2 * (3.0 * u * t * t) + p3 * (t * t * t)

	## The way into the sidewalk (away from the road) at t.
	func inward(t: float) -> Vector2:
		var u := 1.0 - t
		var d := (p1 - p0) * (3.0 * u * u) + (p2 - p1) * (6.0 * u * t) + (p3 - p2) * (3.0 * t * t)
		d = d.normalized()
		return Vector2(-d.y, d.x) * side

	## The point `depth` metres in from the curb, `t` (0 to 1) of the way
	## round.
	func at(t: float, depth := 0.0) -> Vector2:
		return point(t) + inward(t) * depth


## How many pieces a round is drawn in: one every 7.5 degrees, at least 3.
static func round_steps(rd: Round) -> int:
	return maxi(3, ceili(absf(rd.sweep) / deg_to_rad(7.5)))


## The curb of a round, from incident k's curb to incident k+1's.
func round_line(rd: Round, depth_a := 0.0, depth_b := 0.0) -> PackedVector2Array:
	var n := round_steps(rd)
	var out := PackedVector2Array()
	for i in n + 1:
		var t := float(i) / n
		out.append(rd.at(t, lerpf(depth_a, depth_b, t)))
	return out


## The round at sector k of node nid, or null if that corner is square.
func round_at(nid: String, k: int) -> Round:
	var list: Array = rounds.get(nid, [])
	return list[k] if k >= 0 and k < list.size() else null


## The curb radius a street's corners are laid to: a lane's tight, a
## residential street's as a car turns in, wider on the busier streets.
static func corner_radius(e: RoadEdge) -> float:
	if e.minor:
		return 3.0
	match e.highway:
		"primary", "primary_link":
			return 10.0
		"secondary", "secondary_link":
			return 9.0
		"tertiary", "tertiary_link":
			return 7.0
		"service", "track", "pedestrian":
			return 3.5
	return 5.5


## How far along an incident's street from its node a corner's round may
## reach before it would meet the junction at the far end (as drawn square).
func _room_before_far_end(inc: Incident) -> float:
	var e := inc.edge
	var far_node := e.b if inc.at_start else e.a
	var k := incident_index(far_node, e, not inc.at_start)
	if k < 0:
		return e.length
	return e.length - mouth_distance(far_node, k, false) - 1.0


## The point `offset` metres to the right (or left) of an incident's
## street, `along` metres out from its node along the street's own line,
## and the way out along the street there: [point, direction].
func _out_along(inc: Incident, along: float, offset: float, right: bool) -> Array:
	var e := inc.edge
	var sp := sample(e.points, along if inc.at_start else e.length - along)
	var d: Vector2 = sp[1] if inc.at_start else -(sp[1] as Vector2)
	return [(sp[0] as Vector2) + _perp(d) * offset * (1.0 if right else -1.0), d]


## The least share of a street's length a corner's round may take at one end.
const ROUND_SHARE := 0.4
## The furthest along a street a round may reach from its corner.
const ROUND_MAX := 14.0


## The map's streets meet in sharp points, as lines drawn on a map do: a
## real curb comes round the corner in an arc. Every corner of a junction
## (three streets or more) between two streets at a clear angle is rounded
## to the smaller of the two streets' corner_radius (no tighter than the
## sidewalk is wide, and no further along either street than it has room
## for). Not at divided-road splits, roundabouts, bridges or highways, a
## median's side, or where a street carries straight on or forks off at a
## shallow angle: those keep their own shapes.
func _find_rounds() -> void:
	for nid: String in incidents:
		var list: Array = incidents[nid]
		var n := list.size()
		if n < 3 or splits.has(nid) or _touches_roundabout(nid):
			continue
		var out: Array = []
		out.resize(n)
		var any := false
		for k in n:
			var rd := _round_for(nid, k)
			out[k] = rd
			any = any or rd != null
		if any:
			rounds[nid] = out


func _round_for(nid: String, k: int) -> Round:
	var list: Array = incidents[nid]
	var n := list.size()
	var ii: Incident = list[k]
	var ij: Incident = list[(k + 1) % n]
	var ei := ii.edge
	var ej := ij.edge
	if ei == ej or ei.bridge or ej.bridge or ei.is_highway() or ej.is_highway():
		return null
	var side_i := _right_side(ii)
	var side_j := -_right_side(ij)
	if (ei.median_side != 0 and ei.median_side == side_i) or (ej.median_side != 0 and ej.median_side == side_j):
		return null
	var cos_phi := ii.dir.dot(ij.dir)
	if cos_phi > SHALLOW_DOT or cos_phi < -0.87:
		return null
	# Only where both streets' lines would meet at the square corner.
	if (ii.dir.cross(ij.dir)) <= 0.0:
		return null # the sector is the reflex side (more than 180 degrees)
	for level: int in [Level.CURB, Level.BACK]:
		if _seam(nid, k, level, true) >= 0.0 or _seam(nid, (k + 1) % n, level, false) >= 0.0:
			return null
	var center: Vector2 = nodes[nid]
	var c := sharp_corner(nid, k, Level.CURB)
	var phi := acos(clampf(cos_phi, -1.0, 1.0))
	var half_tan := tan(phi * 0.5)
	var wa := maxf(ei.walk(side_i), 0.0)
	var wb := maxf(ej.walk(side_j), 0.0)
	var need := maxf(wa, wb) + 0.6
	var r := maxf(minf(corner_radius(ei), corner_radius(ej)), need)
	var ca := (c - center).dot(ii.dir)
	var cb := (c - center).dot(ij.dir)
	# Not so far out that the junction reaches well past its streets' width.
	var far := 3.0 * maxf(ei.half_width, ej.half_width) + 2.0
	var room := minf(minf(ei.length * ROUND_SHARE - ca, ej.length * ROUND_SHARE - cb), ROUND_MAX)
	room = minf(room, minf(far - ca, far - cb))
	# Nor into the junction at the street's other end.
	room = minf(room, minf(_room_before_far_end(ii) - ca, _room_before_far_end(ij) - cb))
	var tl := r / half_tan
	if tl > room:
		tl = room
		r = tl * half_tan
	if r < need or r < 1.5 or tl < 0.5:
		return null
	var rd := Round.new()
	rd.along_a = ca + tl
	rd.along_b = cb + tl
	var qa := _out_along(ii, rd.along_a, ei.half_width, true)
	var qb := _out_along(ij, rd.along_b, ej.half_width, false)
	var ta: Vector2 = qa[0]
	var tb: Vector2 = qb[0]
	var da: Vector2 = qa[1]
	var db: Vector2 = qb[1]
	# Where the two curbs, carried on straight back towards the junction,
	# would meet: the corner the round cuts off.
	var den := da.cross(db)
	if absf(den) < 0.05:
		return null
	var u := (tb - ta).cross(db) / den
	var v := (tb - ta).cross(da) / den
	if u >= 0.0 or v >= 0.0:
		return null # the curbs don't close in on a corner
	var corner := ta + da * u
	var turn := PI - acos(clampf(da.dot(db), -1.0, 1.0))
	var kk := 4.0 / 3.0 * tan(turn * 0.25) / maxf(tan(turn * 0.5), 1e-3)
	rd.p0 = ta
	rd.p3 = tb
	rd.p1 = ta + (corner - ta) * kk
	rd.p2 = tb + (corner - tb) * kk
	rd.sweep = turn
	rd.radius = minf(-u, -v) / maxf(tan(turn * 0.5), 1e-3)
	if rd.radius < need:
		return null
	var mid := rd.point(0.5)
	rd.side = 1.0 if (mid - corner).dot(rd.inward(0.5)) > 0.0 else -1.0
	rd.walk_a = wa
	rd.walk_b = wb
	return rd


## Junction where two named streets meet (the busiest one if several match).
func find_junction(street_a: String, street_b: String) -> String:
	var best := ""
	var best_deg := 0
	for nid: String in incidents:
		var has_a := false
		var has_b := false
		for inc: Incident in incidents[nid]:
			has_a = has_a or inc.edge.name == street_a
			has_b = has_b or inc.edge.name == street_b
		if has_a and has_b and degree(nid) > best_deg:
			best = nid
			best_deg = degree(nid)
	return best


## Closest point on any street centreline. Returns {edge, pos, dist, along, dir}.
## Only looks in the grid cells within max_dist (or 200 m if unlimited).
func nearest_on_streets(p: Vector2, max_dist: float = INF) -> Dictionary:
	var best := {}
	var best_d := max_dist
	var reach := minf(max_dist, 200.0)
	for e in edges_near(Rect2(p - Vector2(reach, reach), Vector2(reach, reach) * 2.0)):
		var along := 0.0
		for i in range(e.points.size() - 1):
			var s0 := e.points[i]
			var s1 := e.points[i + 1]
			var q := Geometry2D.get_closest_point_to_segment(p, s0, s1)
			var d := p.distance_to(q)
			if d < best_d:
				best_d = d
				best = {"edge": e, "pos": q, "dist": d, "along": along + s0.distance_to(q), "dir": (s1 - s0).normalized()}
			along += s0.distance_to(s1)
	return best


## Edges whose centreline bounds come within `area` (each edge once).
func edges_near(area: Rect2) -> Array[RoadEdge]:
	var out: Array[RoadEdge] = []
	var seen := {}
	var c0 := Vector2i(floori(area.position.x / GRID), floori(area.position.y / GRID))
	var c1 := Vector2i(floori(area.end.x / GRID), floori(area.end.y / GRID))
	for cx in range(c0.x, c1.x + 1):
		for cz in range(c0.y, c1.y + 1):
			for e: RoadEdge in _grid.get(Vector2i(cx, cz), []):
				if seen.has(e):
					continue
				seen[e] = true
				if e.bounds.grow(e.half_width + e.walk(1) + e.walk(-1) + 2.0).intersects(area):
					out.append(e)
	return out


func _index_edge(e: RoadEdge) -> void:
	var r := e.bounds.grow(e.half_width + e.sidewalk + 2.0)
	for cx in range(floori(r.position.x / GRID), floori(r.end.x / GRID) + 1):
		for cz in range(floori(r.position.y / GRID), floori(r.end.y / GRID) + 1):
			var key := Vector2i(cx, cz)
			if not _grid.has(key):
				_grid[key] = []
			_grid[key].append(e)


## Where a side line of incident inc starts at split node nid. The two-way
## street ends square across; each carriageway's outer side starts at the
## two-way street's corner on that side, its inner side at the median's tip.
func _split_corner(nid: String, inc: Incident, level: int, right: bool) -> Vector2:
	var sp: Split = splits[nid]
	var center: Vector2 = nodes[nid]
	if inc == sp.t:
		var side := _right_side(inc) if right else -_right_side(inc)
		return center + _perp(inc.dir) * offset_for(inc.edge, level, side) * (1.0 if right else -1.0)
	var twin: Incident = sp.pair[1] if inc == sp.pair[0] else sp.pair[0]
	var twin_right := twin.dir.dot(_perp(inc.dir)) > 0.0
	if right == twin_right:
		return center + _perp(inc.dir) * NOSE * (1.0 if right else -1.0)
	# Looking out along the carriageway its right is the two-way street's left.
	return _split_corner(nid, sp.t, level, not right)


## Divided roads beginning or ending: a node where exactly a two-way street
## and two one-way carriageways meet, the carriageways leaving side by side
## (less than 60 degrees apart) in the opposite direction to the street,
## one carrying traffic away and the other towards it. OSM joins the three
## centrelines at one point, which as an ordinary junction would draw two
## blunt ends overlapping a junction box. Instead each carriageway flares
## out of the street: its outer curb carries on from the street's curb, and
## its inner curb starts at the median's tip and widens to its own width
## over the distance the two carriageways take to get clear of each other.
func _find_splits() -> void:
	for nid: String in incidents:
		var list: Array = incidents[nid]
		if list.size() != 3:
			continue
		var t: Incident = null
		var pair: Array[Incident] = []
		for inc: Incident in list:
			if inc.edge.roundabout or inc.edge.minor:
				t = null
				pair.clear()
				break
			if inc.edge.oneway == 0:
				t = inc
			else:
				pair.append(inc)
		if t == null or pair.size() != 2:
			continue
		var a := pair[0]
		var b := pair[1]
		if a.edge.bridge != b.edge.bridge or a.edge.bridge != t.edge.bridge:
			continue
		if a.dir.dot(b.dir) < 0.5 or t.dir.dot((a.dir + b.dir).normalized()) > -0.85:
			continue
		# One carries traffic away from the node, the other towards it.
		if ((a.edge.oneway == 1) == a.at_start) == ((b.edge.oneway == 1) == b.at_start):
			continue
		var sp := Split.new()
		sp.t = t
		sp.pair = pair
		var clear := maxf(_clear_of(a, b), _clear_of(b, a))
		for inc: Incident in pair:
			sp.taper[inc] = clampf(clear, 8.0, inc.edge.length * 0.5)
		splits[nid] = sp


## How far along carriageway a (from the split) it gets clear of b: its
## centreline far enough from b's for both roadways and a median.
func _clear_of(a: Incident, b: Incident) -> float:
	var need := a.edge.half_width + b.edge.half_width + MEDIAN_CURB * 2.0
	var pts := a.edge.points
	if not a.at_start:
		pts = pts.duplicate()
		pts.reverse()
	var along := 2.0
	while along < a.edge.length:
		var p: Vector2 = sample(pts, along)[0]
		var best := INF
		var q := b.edge.points
		for i in q.size() - 1:
			best = minf(best, p.distance_to(Geometry2D.get_closest_point_to_segment(p, q[i], q[i + 1])))
		if best >= need:
			return along
		along += 2.0
	return a.edge.length


## Divided roads: a one-way edge with a one-way edge of the same street
## (same name, or both unnamed and of the same kind) running the other way
## close beside it. The side facing its twin gets a median curb instead of
## a sidewalk, its width worked out along the edge from how far apart the
## two really are (median_profile): a narrow median is paved over curb to
## curb, a wider one is a curb each side with grass between, and where the
## two roadways close up and overlap there's no curb at all.
func _find_medians() -> void:
	var pairs: Array = [] ## [edge, its nearest twin]
	for e in edges:
		if e.oneway == 0 or e.roundabout or e.length < 8.0:
			continue
		var sp: Array = sample(e.points, e.length * 0.5)
		var mid: Vector2 = sp[0]
		var dir: Vector2 = sp[1] * float(e.oneway)
		var best: RoadEdge = null
		var best_d := INF
		var hit := Vector2.ZERO
		for o in edges_near(Rect2(mid - Vector2(45, 45), Vector2(90, 90))):
			if o == e or o.oneway == 0 or o.roundabout or not _same_street(e, o):
				continue
			var d := INF
			var q_at := Vector2.ZERO
			var odir := Vector2.ZERO
			for i in range(o.points.size() - 1):
				var q := Geometry2D.get_closest_point_to_segment(mid, o.points[i], o.points[i + 1])
				if mid.distance_to(q) < d:
					d = mid.distance_to(q)
					q_at = q
					odir = (o.points[i + 1] - o.points[i]).normalized() * float(o.oneway)
			if d > 40.0 or dir.dot(odir) > -0.8:
				continue
			if d < best_d:
				best_d = d
				best = o
				hit = q_at
		if best == null:
			continue
		# Which side of e (a->b) the twin is on.
		e.median_side = 1 if (hit - mid).dot(_perp(sp[1])) > 0.0 else -1
		pairs.append([e, best])
		# A divided highway mapped tighter than its full width first gives
		# up shoulder (see _fit_beside_twin).
		if e.is_highway():
			_fit_beside_twin(e, best)
	# Every half's width is settled now: measure the medians.
	for pair: Array in pairs:
		var e: RoadEdge = pair[0]
		e.median_profile = _median_profile(e, _twins_along(e, pair[1]), e.median_side)
		var side_ab := e.median_side
		# What everything that asks one width for the side gets (street
		# lights, drains, hydrants): the median curb, as before.
		var w_mid := maxf(e.median_at(e.length * 0.5), MEDIAN_CURB) if not e.median_profile.is_empty() else MEDIAN_CURB
		if side_ab > 0:
			e.sidewalk_right = w_mid
		else:
			e.sidewalk_left = w_mid


## Two one-way edges that could be the halves of one divided street.
static func _same_street(e: RoadEdge, o: RoadEdge) -> bool:
	if e.name != "" or o.name != "":
		return e.name == o.name
	return e.highway == o.highway and e.highway != "service" and not e.minor and not o.minor


## Every piece of e's twin street beside it, running the other way: a
## long divided road is split into several edges at its junctions, and
## the two halves' splits don't line up.
func _twins_along(e: RoadEdge, best: RoadEdge) -> Array[RoadEdge]:
	var out: Array[RoadEdge] = [best]
	for o in edges_near(e.bounds.grow(40.0)):
		if o == e or o == best or o.oneway == 0 or o.roundabout or not _same_street(e, o):
			continue
		var sp: Array = sample(o.points, o.length * 0.5)
		var omid: Vector2 = sp[0]
		var odir: Vector2 = sp[1] * float(o.oneway)
		var d := INF
		var edir := Vector2.ZERO
		for i in range(e.points.size() - 1):
			var q := Geometry2D.get_closest_point_to_segment(omid, e.points[i], e.points[i + 1])
			if omid.distance_to(q) < d:
				d = omid.distance_to(q)
				edir = (e.points[i + 1] - e.points[i]).normalized() * float(e.oneway)
		if d <= 40.0 and edir.dot(odir) < -0.8:
			out.append(o)
	return out


## How far apart samples of the median profile are.
const MEDIAN_STEP := 4.0
## Grass shorter than this between paved stretches of a median is paved.
const MEDIAN_SHORT := 16.0
## A median narrower than twice this is no median: the two roadways' asphalt
## meets across it (a sliver of curb there would be covered by the twin's
## roadway and leave a crack).
const MEDIAN_TOUCH := 0.25

## The median curb's width along e, on side `side`, from the gap to the
## nearest of its twins at each step (see RoadEdge.median_profile). Steps
## where the width carries on in a straight line are left out.
func _median_profile(e: RoadEdge, twins: Array[RoadEdge], side: int) -> PackedVector2Array:
	var raw := PackedVector2Array()
	var halves: Array[float] = []
	var grass: Array[bool] = [] # a curbed grass median here (raw is 32-bit, so not compared to MEDIAN_CURB)
	var steps := maxi(2, int(ceil(e.length / MEDIAN_STEP)) + 1)
	for k in steps:
		var along := e.length * float(k) / float(steps - 1)
		var sp := sample(e.points, along)
		var p: Vector2 = sp[0]
		var gap := INF
		for o in twins:
			# The nearest piece of the twin (a long divided road is split
			# into several edges at its junctions).
			var d := distance_to_edge(o, p) - o.half_width
			if d < gap:
				gap = d
		gap -= e.half_width
		var w := MEDIAN_CURB
		var half := gap * 0.5
		if half < MEDIAN_TOUCH:
			w = -(maxf(half, 0.0) + 0.1) # all but touching: asphalt across
		elif half <= MEDIAN_FILL:
			w = half + 0.15 # paved across, meeting the twin's half
		raw.append(Vector2(along, w))
		halves.append(half)
		grass.append(half > MEDIAN_FILL)
	# A short run of grass between paved stretches (a median wandering
	# about the width where one gives way to the other) is paved too, so
	# the curb doesn't zigzag in and out.
	var r := 0
	while r < raw.size():
		if not grass[r]:
			r += 1
			continue
		var j := r
		while j + 1 < raw.size() and grass[j + 1]:
			j += 1
		var paved_before := r > 0 and not grass[r - 1]
		var paved_after := j + 1 < raw.size() and not grass[j + 1]
		if paved_before and paved_after and raw[j].x - raw[r].x < MEDIAN_SHORT:
			for k in range(r, j + 1):
				raw[k] = Vector2(raw[k].x, halves[k] + 0.15)
		r = j + 1
	# Drop steps the line through their neighbours already gives.
	var out := PackedVector2Array([raw[0]])
	for i in range(1, raw.size() - 1):
		var p := out[out.size() - 1]
		var n := raw[i + 1]
		var t := (raw[i].x - p.x) / maxf(n.x - p.x, 0.001)
		if absf(lerpf(p.y, n.y, t) - raw[i].y) > 0.05:
			out.append(raw[i])
	out.append(raw[raw.size() - 1])
	if out.size() == 2 and absf(out[0].y - out[1].y) < 0.05 and absf(out[0].y - MEDIAN_CURB) < 0.05:
		return PackedVector2Array() # a curb all along: no profile needed
	return out


## A divided highway whose two carriageways OSM maps closer together than
## their full width (lanes and a shoulder each side): the shoulders are
## trimmed, never the lanes, until there is MEDIAN_GAP of median between
## them at the usual spacing along the edge, so the two don't overlap in a
## sliver of doubled asphalt.
const MEDIAN_GAP := 2.0

func _fit_beside_twin(e: RoadEdge, o: RoadEdge) -> void:
	var gaps: Array[float] = []
	for k in 5:
		var p: Vector2 = sample(e.points, e.length * (0.1 + 0.2 * k))[0]
		gaps.append(distance_to_edge(o, p))
	gaps.sort()
	var apart: float = gaps[2] # the usual spacing, not where they meet
	var lanes_half := e.half_width - e.shoulder
	var want := (apart - MEDIAN_GAP) * 0.5
	if want >= e.half_width:
		return
	var trimmed := maxf(want, lanes_half + 0.3)
	e.shoulder = maxf(0.3, e.shoulder - (e.half_width - trimmed))
	e.half_width = trimmed


## How far a roundabout's island reaches in under the curb strip round it.
const ISLAND_TUCK := 0.3


## Roundabouts: the inner side of the ring gets a curb, and the middle a
## raised island. Traffic goes round counter-clockwise, so the inner side
## is on the driver's left.
func _find_roundabouts() -> void:
	var ring_edges: Array[RoadEdge] = []
	for e in edges:
		if e.roundabout:
			ring_edges.append(e)
			if e.oneway > 0:
				e.sidewalk_left = MEDIAN_CURB
			elif e.oneway < 0:
				e.sidewalk_right = MEDIAN_CURB
	# Group the ring pieces that share nodes into whole roundabouts.
	var group := {}
	var next := 0
	for e in ring_edges:
		var ga: int = group.get(e.a, -1)
		var gb: int = group.get(e.b, -1)
		if ga < 0 and gb < 0:
			group[e.a] = next
			group[e.b] = next
			next += 1
		elif ga < 0:
			group[e.a] = gb
		elif gb < 0:
			group[e.b] = ga
		elif ga != gb:
			for k: String in group.keys():
				if int(group[k]) == gb:
					group[k] = ga
	var pts := {}
	for e in ring_edges:
		var g: int = group[e.a]
		if not pts.has(g):
			pts[g] = [PackedVector2Array(), 0.0]
		# (A packed array is a value: appending to pts[g][0] through a cast
		# would append to a copy and leave the ring empty, with no island.)
		var all: PackedVector2Array = pts[g][0]
		all.append_array(e.points)
		pts[g][0] = all
		pts[g][1] = maxf(float(pts[g][1]), e.half_width)
	for g: int in pts:
		var hull := Geometry2D.convex_hull(pts[g][0])
		if hull.size() < 4:
			continue
		# The island reaches a little under the curb strip round it, so no
		# sliver of open ground is left between the two.
		var inset := float(pts[g][1]) + MEDIAN_CURB - ISLAND_TUCK
		for d: float in [-inset, inset]:
			var shrunk := Geometry2D.offset_polygon(hull, d)
			if shrunk.size() == 1 and absf(_poly_area(shrunk[0])) < absf(_poly_area(hull)) and absf(_poly_area(shrunk[0])) > 12.0:
				islands.append(shrunk[0])
				break


static func _poly_area(poly: PackedVector2Array) -> float:
	var a := 0.0
	for i in poly.size():
		var p := poly[i]
		var q := poly[(i + 1) % poly.size()]
		a += p.x * q.y - q.x * p.y
	return a * 0.5


## Distance from p to an edge's centreline.
static func distance_to_edge(e: RoadEdge, p: Vector2) -> float:
	var best := INF
	for i in range(e.points.size() - 1):
		best = minf(best, p.distance_to(Geometry2D.get_closest_point_to_segment(p, e.points[i], e.points[i + 1])))
	return best


## Distance from p to an edge's centreline, measured square across it: a
## point past either end of the street (beyond the junction it ends at, or
## on the next street along) is not beside it at all, so it's INF there.
## The roadway is a flat-ended strip, not one with round caps.
## Which side of e (+1 right driving a->b, -1 left) p is on, by the
## stretch of centreline nearest it.
static func side_of(e: RoadEdge, p: Vector2) -> int:
	var best := INF
	var side := 1
	for i in range(e.points.size() - 1):
		var s0 := e.points[i]
		var s1 := e.points[i + 1]
		var q := Geometry2D.get_closest_point_to_segment(p, s0, s1)
		var d := p.distance_squared_to(q)
		if d < best:
			best = d
			side = 1 if (p - s0).dot(_perp(s1 - s0)) > 0.0 else -1
	return side


static func distance_across_edge(e: RoadEdge, p: Vector2) -> float:
	var best := INF
	var last := e.points.size() - 2
	for i in range(last + 1):
		var s0 := e.points[i]
		var s1 := e.points[i + 1]
		var d := s1 - s0
		var l2 := d.length_squared()
		if l2 < 0.0001:
			continue
		var t := (p - s0).dot(d) / l2
		if (i == 0 and t < 0.0) or (i == last and t > 1.0):
			continue
		best = minf(best, p.distance_to(s0 + d * clampf(t, 0.0, 1.0)))
	return best


## A street whose roadway covers p: within its half width less `inset`
## (a negative inset reaches past the curb). `skip` is left out. Null if none.
## With `same_level`, only roads on skip's own level count: a bridge and the
## road passing under it never cover each other.
func road_at(p: Vector2, skip: RoadEdge = null, inset := 0.0, same_level := false) -> RoadEdge:
	for o in edges_near(Rect2(p - Vector2(2, 2), Vector2(4, 4))):
		if o == skip or (skip != null and same_split(o, skip)):
			continue
		if same_level and skip != null and o.bridge != skip.bridge:
			continue
		if distance_across_edge(o, p) < o.half_width - inset:
			return o
	return null


## True if e and o meet at a split (see _find_splits): their roadways are
## shaped to meet edge to edge there, so neither covers the other.
func same_split(e: RoadEdge, o: RoadEdge) -> bool:
	for nid: String in [e.a, e.b]:
		if (nid == o.a or nid == o.b) and splits.has(nid):
			return true
	return false


## True if p is under a bridge deck (parapets and deck edge included, plus
## `pad` metres): nothing tall stands there, it would come up through it.
func under_bridge(p: Vector2, pad := 1.0) -> bool:
	for o in edges_near(Rect2(p - Vector2(2, 2), Vector2(4, 4)).grow(pad)):
		if o.bridge and distance_across_edge(o, p) < o.half_width + maxf(maxf(o.walk(1), o.walk(-1)), 0.5) + pad:
			return true
	return false


## True if p is inside the curb polygon of a junction (other than the ones
## in `except`, e.g. the ends of the street being built). With `level`
## (0 on the ground, 1 on a bridge) only junctions of streets on that level
## count.
func in_junction(p: Vector2, except: Array = [], level := -1) -> bool:
	for o in edges_near(Rect2(p - Vector2(2, 2), Vector2(4, 4))):
		if level >= 0 and int(o.bridge) != level:
			continue
		for nid: String in [o.a, o.b]:
			if except.has(nid) or not junction_polys.has(nid):
				continue
			if not (junction_rects[nid] as Rect2).has_point(p):
				continue
			if Geometry2D.is_point_in_polygon(p, junction_polys[nid]):
				return true
	return false


## Which points of a grid over `rect` (every `spacing` metres, row by row,
## (n+1) x (n+1) of them) lie under a roadway (or a highway's verge), with
## `margin` metres kept clear inside its open edge. 1 = covered. The ground
## is carved down there so it never pokes up through the street.
##
## Only the roadway, reaching CARVE_UNDER_WALK under a sidewalk: a sidewalk
## stands well clear of the ground already, and carving out to its back
## edge left the grass beside it dipping down to a wall up to 40 cm high
## (in steps, as the grid points fell), where it should meet the sidewalk
## (RoadMesher._apron).
const CARVE_UNDER_WALK := 0.3


func street_mask(rect: Rect2, spacing: float, margin := 0.4) -> PackedByteArray:
	var n := int(round(rect.size.x / spacing))
	var cols := n + 1
	var mask := PackedByteArray()
	mask.resize(cols * cols)
	for e in edges_near(rect.grow(30.0)):
		var walk := maxf(e.walk(1), e.walk(-1))
		var reach := e.half_width - margin
		if e.is_highway():
			reach = e.half_width + maxf(walk, 1.8) - margin
		elif walk > 0.0:
			reach = e.half_width + minf(walk, CARVE_UNDER_WALK)
		if e.bridge or reach <= 0.0:
			continue
		for i in range(e.points.size() - 1):
			var s0 := e.points[i]
			var s1 := e.points[i + 1]
			var lo := Vector2(minf(s0.x, s1.x), minf(s0.y, s1.y)) - Vector2(reach, reach) - rect.position
			var hi := Vector2(maxf(s0.x, s1.x), maxf(s0.y, s1.y)) + Vector2(reach, reach) - rect.position
			for r in range(maxi(0, ceili(lo.y / spacing)), mini(n, floori(hi.y / spacing)) + 1):
				for c in range(maxi(0, ceili(lo.x / spacing)), mini(n, floori(hi.x / spacing)) + 1):
					if mask[r * cols + c] != 0:
						continue
					var p := rect.position + Vector2(c, r) * spacing
					if p.distance_to(Geometry2D.get_closest_point_to_segment(p, s0, s1)) < reach:
						mask[r * cols + c] = 1
	return mask


## True if a post or tree at p would stand clear of every street and
## junction (at least `clearance` metres past the curb).
func clear_of_roads(p: Vector2, clearance := 0.35) -> bool:
	return road_at(p, null, -clearance) == null and not in_junction(p)


## Which of two overlapping roadways is drawn: roundabouts first, then
## highways, then town streets, then ramps; lower index on a tie.
static func outranks(o: RoadEdge, e: RoadEdge) -> bool:
	var ro := _rank(o)
	var re := _rank(e)
	return ro < re or (ro == re and o.index < e.index)


static func _rank(e: RoadEdge) -> int:
	if e.minor:
		return 4
	if e.roundabout:
		return 0
	if e.highway.ends_with("_link"):
		return 3
	if e.is_highway():
		return 1
	return 2


## Shortest route between two junctions along streets whose names are in
## `names` (or any street if empty), as a polyline. Empty if there is none.
func route(from_id: String, to_id: String, names: Array = []) -> PackedVector2Array:
	var dist := {from_id: 0.0}
	var prev := {}
	var open := [from_id]
	var done := {}
	while not open.is_empty():
		var bi := 0
		for i in open.size():
			if float(dist[open[i]]) < float(dist[open[bi]]):
				bi = i
		var cur: String = open[bi]
		open.remove_at(bi)
		if cur == to_id:
			break
		if done.has(cur):
			continue
		done[cur] = true
		for inc: Incident in incidents.get(cur, []):
			var e := inc.edge
			if not names.is_empty() and not names.has(e.name):
				continue
			var nxt := e.b if inc.at_start else e.a
			var d := float(dist[cur]) + e.length
			if d < float(dist.get(nxt, INF)):
				dist[nxt] = d
				prev[nxt] = inc
				open.append(nxt)
	var out := PackedVector2Array()
	if not prev.has(to_id) and from_id != to_id:
		return out
	var at := to_id
	var parts: Array[PackedVector2Array] = []
	while at != from_id:
		var inc: Incident = prev[at]
		var pts := inc.edge.points.duplicate()
		if not inc.at_start:
			pts.reverse()
		parts.push_front(pts)
		at = inc.edge.a if inc.at_start else inc.edge.b
	for pts in parts:
		out.append_array(pts)
	return out


# --- polyline helpers -----------------------------------------------------------

static func polyline_length(pts: PackedVector2Array) -> float:
	var total := 0.0
	for i in range(pts.size() - 1):
		total += pts[i].distance_to(pts[i + 1])
	return total


## Position and direction at a distance along a polyline.
static func sample(pts: PackedVector2Array, dist: float) -> Array:
	var remaining := dist
	for i in range(pts.size() - 1):
		var seg := pts[i].distance_to(pts[i + 1])
		if remaining <= seg or i == pts.size() - 2:
			var d := (pts[i + 1] - pts[i]).normalized()
			return [pts[i] + d * clampf(remaining, 0.0, seg), d]
		remaining -= seg
	return [pts[0], Vector2.RIGHT]
