class_name SignSpots
extends RefCounted
## Where the painted signs go (SignArt, data/sign_art.json "where"), worked
## out per full-detail chunk for TownDressing as sign=art points, each spot
## seeded by its street, building or area, so the same corner has the same
## sign every time. No two of a sign in one chunk while there's another to
## pick, and never more than MAX_PER_CHUNK.
##
## * Streets out of downtown: a warning sign with its line on the tab
##   ("road"; "road_major" on the main roads; "road_edge" out where the
##   foxes and tractors are), on the verge facing the traffic on its side,
##   and a roundabout sign on the way into each roundabout.
## * Downtown streets: parking, loading, idling and snow-route signs at
##   the curb ("downtown"), and posters on the walls ("poster").
## * Buildings by what they are: the fire hall's letter board, the rink's,
##   the hall's, the church's, the motel's, the car wash's, the long-term
##   care home's, the dealer's (Dodgy's own), a gas station's prices by its
##   brand, Tim Hardly's drive-thru board, the hospital's signs on the
##   roads by it; posters in the windows of the pharmacy, grocery, bank,
##   corner store and garage; a takeout's board or its "closed for the
##   season".
## * Fields: a farm stand's sign by the road ("farm"). Empty lots by a main
##   road: a development notice or a condo board ("lot"). Front lawns:
##   election, real estate and yard sale signs ("lawn").
## Downtown's sandwich boards are TownDressing._sidewalk_boards (board()).

## Most painted signs in one chunk (a chunk is 200 m).
const MAX_PER_CHUNK := 14
const ROAD_ODDS := 0.22
const DOWNTOWN_ODDS := 0.3
const ROUNDABOUT_ODDS := 0.75
const LAWN_ODDS := 0.04
const POSTER_ODDS := 0.03
const FARM_ODDS := 0.6
const SHOPFRONT_ODDS := 0.12
const LOT_ODDS := 0.3
const MAJOR := ["trunk", "primary", "secondary", "trunk_link", "primary_link", "secondary_link"]
const ROADS := ["trunk", "primary", "secondary", "tertiary", "trunk_link", "primary_link", "secondary_link", "tertiary_link"]
## Out this far from the middle of town, the road signs are the country's.
const EDGE_OF_TOWN := 2600.0

var d: TownDressing
var props: StreetProps
var heritage: float
var _used := {}
var _count := 0

static var _brand_for: Dictionary = {}
static var _brand_lock := Mutex.new()


func _init(dressing: TownDressing) -> void:
	d = dressing
	props = dressing.props
	heritage = float(props.data.config.get("heritage_district_m", 900.0))


func build() -> void:
	if SignArt.catalogue().is_empty():
		return
	_buildings()
	_roads()
	_areas()
	_houses()


## A sandwich board for a downtown building of this kind, or "" (then it
## gets the plain one). `rng` is the building's.
func board(b: StreetData.Building, rng: RandomNumberGenerator) -> String:
	var amen := str(b.tags.get("amenity", ""))
	var shop := str(b.tags.get("shop", ""))
	var where := "board:shop"
	match amen:
		"restaurant", "fast_food", "food_court":
			where = "board:restaurant"
		"cafe", "ice_cream":
			where = "board:cafe"
		"bar", "pub":
			where = "board:bar"
		"pharmacy":
			where = "board:pharmacy"
	match shop:
		"hairdresser", "barber", "beauty":
			where = "board:hairdresser"
		"convenience":
			where = "board:convenience"
		"car_repair", "tyres", "car_parts":
			where = "board:garage"
		"seafood", "bakery", "deli":
			where = "board:restaurant"
	if _count >= MAX_PER_CHUNK or rng.randf() > 0.85:
		return ""
	var id := _pick(where, rng)
	if id != "":
		_used[id] = true
		_count += 1
	return id


# --- picking -------------------------------------------------------------------------

func _pick(where: String, rng: RandomNumberGenerator) -> String:
	var ids := SignArt.ids_for(where)
	if ids.is_empty():
		return ""
	var start := rng.randi() % ids.size()
	for k in ids.size():
		var id := ids[(start + k) % ids.size()]
		if not _used.has(id):
			return id
	return ids[start]


## Puts sign `id` at p (ground), its face looking along `facing`.
func _put(id: String, p: Vector2, facing: Vector2) -> void:
	d._sign_point("art", p, facing, {"art": id})
	_used[id] = true
	_count += 1


# --- streets -------------------------------------------------------------------------

func _roads() -> void:
	var rural := false
	for a in props.chunk.areas:
		if a.type in ["landuse=farmland", "landuse=meadow"]:
			rural = true
	for e in props.net.edges_near(props.rect):
		if _count >= MAX_PER_CHUNK:
			return
		if e.minor or e.bridge or e.roundabout or e.length < 60.0:
			continue
		var mid: Vector2 = RoadNetwork.sample(e.points, e.length * 0.5)[0]
		if not props._inside(mid):
			continue
		var rng := RandomNumberGenerator.new()
		rng.seed = hash("sign:%s:%s" % [e.a, e.b])
		_roundabouts(e, rng)
		var downtown := mid.length() < heritage
		var where := ""
		if downtown:
			if e.walk(1) + e.walk(-1) < 2.0 or rng.randf() > DOWNTOWN_ODDS:
				continue
			where = "downtown"
		else:
			var road := e.highway in ROADS or (rural and e.highway in ["unclassified", "residential"])
			if not road or e.length < 100.0 or rng.randf() > ROAD_ODDS:
				continue
			var far := mid.length() > EDGE_OF_TOWN or rural
			var roll := rng.randf()
			if far and roll < 0.45:
				where = "farm_road" if rural and roll < 0.2 else "road_edge"
			elif e.highway in MAJOR and roll < 0.7:
				where = "road_major"
			else:
				where = "road"
		var id := _pick(where, rng)
		if id == "":
			continue
		var side := 1
		if e.oneway != 0:
			side = e.oneway
		elif rng.randf() < 0.5:
			side = -1
		var spot := _roadside(e, side, rng.randf_range(0.3, 0.7) * e.length, downtown)
		if not spot.is_empty():
			_put(id, spot["pos"], spot["facing"])


## A roundabout sign on the way into a roundabout at either end of e.
func _roundabouts(e: RoadNetwork.RoadEdge, rng: RandomNumberGenerator) -> void:
	for at_b: bool in [true, false]:
		var nid := e.b if at_b else e.a
		var into := false
		for inc: RoadNetwork.Incident in props.net.incidents.get(nid, []):
			if inc.edge.roundabout:
				into = true
		if not into or rng.randf() > ROUNDABOUT_ODDS or e.length < 90.0:
			continue
		var side := 1 if at_b else -1
		if e.oneway != 0 and e.oneway != side:
			continue
		var id := _pick("roundabout", rng)
		var dist := e.length - 55.0 if at_b else 55.0
		var spot := _roadside(e, side, dist, false)
		if id != "" and not spot.is_empty() and props._inside(spot["pos"]):
			_put(id, spot["pos"], spot["facing"])


## A spot `dist` along e on side (1: the right going a to b), facing the
## traffic coming on that side: on the verge, or downtown at the curb.
## {} if it's not clear there.
func _roadside(e: RoadNetwork.RoadEdge, side: int, dist: float, at_curb: bool) -> Dictionary:
	var ka := props.net.incident_index(e.a, e, true)
	var kb := props.net.incident_index(e.b, e, false)
	var lo := props.net.mouth_distance(e.a, ka) + 12.0
	var hi := e.length - props.net.mouth_distance(e.b, kb) - 12.0
	if hi < lo:
		return {}
	dist = clampf(dist, lo, hi)
	var sp: Array = RoadNetwork.sample(e.points, dist)
	var dir: Vector2 = sp[1]
	var right := Vector2(-dir.y, dir.x) * float(side)
	var walk := e.walk(side)
	var out := e.half_width + (0.45 if at_curb and walk > 1.0 else maxf(walk, e.shoulder) + 1.0)
	var p: Vector2 = sp[0] + right * out
	if not props._inside(p) or props.net.under_bridge(p) or props.data.erased(p):
		return {}
	if not props.net.clear_of_roads(p, 0.3) or d._near_building(p, 0.6) or d._near_lot_car(p, 2.0):
		return {}
	return {"pos": p, "facing": -dir * float(side)}


# --- buildings -----------------------------------------------------------------------

## The world brand a building is, by its landmark entry, OSM brand or name.
func _brand(b: StreetData.Building) -> String:
	var lm: Dictionary = (props.data.config.get("landmarks", {}) as Dictionary).get(b.id, {})
	if lm.has("brand"):
		return str(lm["brand"])
	_brand_lock.lock()
	if _brand_for.is_empty():
		var brands: Dictionary = props.data.config.get("brands", {})
		for name: String in brands:
			if brands[name] is Dictionary:
				_brand_for[name] = name
				for real: Variant in (brands[name] as Dictionary).get("replaces", []):
					_brand_for[str(real)] = name
	_brand_lock.unlock()
	for key: String in [str(b.tags.get("brand", "")), str(b.tags.get("name", ""))]:
		if key != "" and _brand_for.has(key):
			return str(_brand_for[key])
	return ""


## The kinds of spot a building makes, best first.
func _kinds(b: StreetData.Building, downtown: bool) -> Array[String]:
	var out: Array[String] = []
	var brand := _brand(b)
	if brand != "":
		out.append("brand:" + brand)
	var lm_name := str(((props.data.config.get("landmarks", {}) as Dictionary).get(b.id, {}) as Dictionary).get("name", ""))
	if lm_name.contains("Hospital") and not lm_name.contains("Animal"):
		out.append("hospital")
	var amen := str(b.tags.get("amenity", ""))
	var shop := str(b.tags.get("shop", ""))
	var tour := str(b.tags.get("tourism", ""))
	var leis := str(b.tags.get("leisure", ""))
	match amen:
		"fire_station":
			out.append("fire_station")
		"community_centre", "social_centre":
			out.append("hall")
		"place_of_worship":
			out.append("church")
		"nursing_home":
			out.append("nursing_home")
		"car_wash":
			out.append("car_wash")
		"hospital":
			out.append("hospital")
		"pharmacy":
			out.append("pharmacy_wall")
		"bank":
			out.append("bank_wall")
		"restaurant", "fast_food", "ice_cream":
			if not downtown:
				out.append("takeout")
				out.append("takeout_wall")
	match shop:
		"car":
			out.append("dealer")
		"supermarket", "grocery":
			out.append("grocery_wall")
		"convenience":
			out.append("convenience_wall")
		"car_repair", "tyres", "car_parts":
			out.append("garage_wall")
	if shop != "" and out.is_empty():
		out.append("shopfront")
	if tour in ["motel", "hotel", "guest_house"] and not downtown:
		out.append("motel")
	if leis in ["sports_centre", "ice_rink"]:
		out.append("rink")
	return out


func _buildings() -> void:
	for b in props.chunk.buildings:
		if _count >= MAX_PER_CHUNK or b.ring.size() < 3:
			return
		var c := BuildingGenerator._centre(b.ring)
		if not props._inside(c):
			continue
		var downtown := c.length() < heritage
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(b.id) + 31
		var kinds := _kinds(b, downtown)
		if kinds == ["shopfront"] and rng.randf() > SHOPFRONT_ODDS:
			continue
		if kinds.is_empty():
			if downtown and rng.randf() < POSTER_ODDS:
				kinds.append("poster")
			else:
				continue
		for where in kinds:
			if where == "hospital":
				_hospital_roads(c, rng)
				break
			var id := _pick(where, rng)
			if id == "":
				continue
			if _at_building(b, c, id, rng):
				break


## Puts sign id by building b: on its front wall (a poster, a banner), or
## out by the street in front of it (a letter board, a gas price sign).
func _at_building(b: StreetData.Building, c: Vector2, id: String, rng: RandomNumberGenerator) -> bool:
	var hit := props.net.nearest_on_streets(c, 90.0)
	if hit.is_empty():
		return false
	var e: RoadNetwork.RoadEdge = hit["edge"]
	var pos: Vector2 = hit["pos"]
	var dir: Vector2 = hit["dir"]
	if SignArt.mount(id) == "wall":
		# The wall facing the street: the footprint's nearest point to it.
		var best := INF
		var at := Vector2.ZERO
		var normal := Vector2.ZERO
		for i in b.ring.size():
			var q0 := b.ring[i]
			var q1 := b.ring[(i + 1) % b.ring.size()]
			if q0.distance_to(q1) < 2.0:
				continue
			var cp := Geometry2D.get_closest_point_to_segment(pos, q0, q1)
			var dd := cp.distance_to(pos)
			if dd < best:
				best = dd
				var s := (q1 - q0).normalized()
				# Along the wall a little, off its corners.
				var t := clampf((cp - q0).dot(s) + rng.randf_range(-1.5, 1.5), 1.2, q0.distance_to(q1) - 1.2)
				at = q0 + s * t
				normal = Vector2(-s.y, s.x)
				if normal.dot(pos - cp) < 0.0:
					normal = -normal
		if best == INF or best > 60.0:
			return false
		_put(id, at + normal * 0.03, normal)
		return true
	# Out by the street: between the sidewalk and the building, read from
	# both ways along the street (one-sided ones face it).
	var n: Vector2 = (c - pos).normalized()
	var front := INF
	for q in b.ring:
		front = minf(front, (q - pos).dot(n))
	var walk := maxf(maxf(e.walk(1), e.walk(-1)), e.shoulder)
	var out := e.half_width + walk + 1.6
	if front - out < 1.6:
		return false
	# Along the frontage until there's room (a dealer's lot is full of cars).
	var p := Vector2.INF
	var shift := rng.randf_range(-4.0, 4.0)
	for along: float in [0.0, 8.0, -8.0, 16.0, -16.0, 24.0, -24.0]:
		var q := pos + n * out + dir * (shift + along)
		# A building in this chunk can have its sign just over the line.
		if props.rect.grow(30.0).has_point(q) and props.net.clear_of_roads(q, 0.6) and not d._near_building(q, 0.8) and not d._near_lot_car(q, 2.5):
			p = q
			break
	if p == Vector2.INF:
		return false
	var two_sided := SignArt.mount(id) in ["cabinet", "pylon", "realty", "banner2", "lawn"]
	_put(id, p, dir if two_sided else -n)
	return true


## The hospital's signs along the roads in its chunk (its own drive too),
## pointing the way in: up to two a road, 80 m or more apart.
func _hospital_roads(_c: Vector2, rng: RandomNumberGenerator) -> void:
	for e in props.net.edges_near(props.rect):
		if e.roundabout or e.highway in ["footway", "path", "cycleway", "pedestrian"]:
			continue
		var side := 1 if rng.randf() < 0.5 else -1
		if e.oneway != 0:
			side = e.oneway
		var last := -INF
		var n := 0
		var dist := 20.0
		while dist < e.length - 20.0 and n < 2:
			var spot := _roadside(e, side, dist, false)
			if not spot.is_empty() and dist - last >= 80.0:
				var id := _pick("hospital", rng)
				if id == "":
					return
				_put(id, spot["pos"], spot["facing"])
				last = dist
				n += 1
			dist += 20.0


# --- fields, lots and lawns ----------------------------------------------------------

func _areas() -> void:
	for a in props.chunk.areas:
		if _count >= MAX_PER_CHUNK:
			return
		var where := ""
		var odds := 0.0
		match a.type:
			"landuse=farmland", "landuse=meadow":
				where = "farm"
				odds = FARM_ODDS
			"leisure=sports_centre":
				where = "rink"
				odds = 0.5
			"landuse=grass", "landuse=brownfield", "landuse=construction", "landuse=greenfield":
				where = "lot"
				odds = LOT_ODDS
		if where == "":
			continue
		var c := BuildingGenerator._centre(a.ring)
		if not props._inside(c) and where != "farm":
			continue
		var rng := RandomNumberGenerator.new()
		# A field runs through several chunks: each gets its own roll.
		rng.seed = hash(a.id) + 17 + (hash(props.rect.position) if where == "farm" else 0)
		if rng.randf() > odds:
			continue
		# The street nearest the field or lot's edge, not its middle (a
		# field runs a long way back from the road).
		var hit := {}
		var best := INF
		var step := maxi(1, a.ring.size() / 12)
		for i in range(0, a.ring.size(), step):
			var h := props.net.nearest_on_streets(a.ring[i], 40.0)
			if not h.is_empty() and props._inside(h["pos"]):
				var dd := (h["pos"] as Vector2).distance_to(a.ring[i])
				if dd < best:
					best = dd
					hit = h
		if hit.is_empty():
			continue
		var e: RoadNetwork.RoadEdge = hit["edge"]
		if where == "lot" and (absf(BuildingGenerator._signed_area(a.ring)) < 800.0 or e.minor):
			continue
		var pos: Vector2 = hit["pos"]
		# Square off the street, on the field or lot's side of it.
		var dir: Vector2 = hit["dir"]
		var n := Vector2(-dir.y, dir.x)
		if n.dot(c - pos) < 0.0:
			n = -n
		var p := pos + n * (e.half_width + maxf(maxf(e.walk(1), e.walk(-1)), e.shoulder) + 2.0)
		if where == "lot" and not Geometry2D.is_point_in_polygon(p, a.ring):
			continue
		if not props._inside(p) or not props.net.clear_of_roads(p, 0.6) or d._near_building(p, 1.0) or d._near_lot_car(p, 3.0):
			continue
		var id := _pick(where, rng)
		if id != "":
			var two_sided := SignArt.mount(id) in ["cabinet", "pylon", "realty"]
			_put(id, p, hit["dir"] if two_sided else -n)


## Lawn signs: a few front yards out of downtown, between the house and
## the street.
func _houses() -> void:
	for b in props.chunk.buildings:
		if _count >= MAX_PER_CHUNK:
			return
		if b.ring.size() < 3:
			continue
		var c := BuildingGenerator._centre(b.ring)
		if not props._inside(c) or c.length() < heritage:
			continue
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(b.id) + 53
		if rng.randf() > LAWN_ODDS or not d._is_house(b):
			continue
		var hit := props.net.nearest_on_streets(c, 45.0)
		if hit.is_empty():
			continue
		var e: RoadNetwork.RoadEdge = hit["edge"]
		var pos: Vector2 = hit["pos"]
		var n: Vector2 = (c - pos).normalized()
		var front := INF
		for q in b.ring:
			front = minf(front, (q - pos).dot(n))
		var edge := e.half_width + maxf(e.walk(1), e.walk(-1))
		var yard := front - edge
		if yard < 4.0:
			continue
		var p := pos + n * (edge + minf(2.5, yard * 0.4)) + (hit["dir"] as Vector2) * rng.randf_range(-3.0, 3.0)
		if not props._inside(p) or not d._clear(p, 0.6):
			continue
		var id := _pick("lawn", rng)
		if id != "":
			_put(id, p, -n)
