extends SceneTree
## How a wheel meets the edge of a street from the grass beside it: across
## the back of every sidewalk, and the edge of every roadway that has none
## (highways aside: their verge slopes), it casts rays down onto the
## collision the game builds, every 5 cm from 2.5 m out on the grass to
## 0.6 m in, and takes the biggest rise from one ray to the next going in.
## A slope climbs a couple of centimetres per ray; a wall climbs its whole
## height in one. Prints how many places fall in each band and the worst,
## with coordinates for tools/shot.sh.
##
##   godot --headless --path . --script res://tools/edge_steps.gd [-- --at=x,z] [--chunks=N]
##
## By default it looks at downtown and at four roundabouts; --at= looks
## round one spot instead (N chunks either way, default 1). Fails (exit 1)
## if more than FAIL_SHARE of the places rise more than WALL_CM in one step
## (a few are left where a street's grass stops short of a junction or
## another roadway, and the old wall shows in a sliver).

const STEP := 0.05
const OUT := 2.5
const IN := 0.6
const ALONG := 3.0
const WALL_CM := 15.0
const FAIL_SHARE := 0.01
const SPOTS := [Vector2(0, 0), Vector2(44, -1495), Vector2(-750, -2072), Vector2(1045, -1460), Vector2(-3818, -3993)]


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var spots: Array = SPOTS.duplicate()
	var reach := 1
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--at="):
			var v := a.trim_prefix("--at=").split(",")
			spots = [Vector2(v[0].to_float(), v[1].to_float())]
		elif a.begins_with("--chunks="):
			reach = a.trim_prefix("--chunks=").to_int()
	var data := StreetData.load_from("res://data/map_config.json")
	var net := RoadNetwork.new(data)
	RoadMesher.prepare(net, data)
	var terrain := Terrain.load_from(str(data.config.get("elevation")))
	RoadMesher.seat_bridges(net, terrain)
	RoadMesher.smooth_streets(net, terrain)
	ChunkBuilder.coarse_mask = load(str(data.config.get("ground_mask"))) as Texture2D
	var world := Node3D.new()
	root.add_child(world)
	var built := {}
	var area := Rect2()
	var first := true
	for s: Vector2 in spots:
		var c := Vector2i(floori(s.x / data.chunk_size), floori(s.y / data.chunk_size))
		for dz in range(-reach, reach + 1):
			for dx in range(-reach, reach + 1):
				var k := c + Vector2i(dx, dz)
				if built.has(k):
					continue
				built[k] = true
				world.add_child(ChunkBuilder.build_base(data, net, terrain, k.x, k.y, false))
				var r := ChunkBuilder.chunk_rect(data, k.x, k.y)
				area = r if first else area.merge(r)
				first = false
	for i in 3:
		await physics_frame
	var space := world.get_world_3d().direct_space_state
	var bands := [0, 0, 0, 0] # under 3 cm, 3-8, 8-15, over 15
	var worst: Array = []
	var profiles := 0
	for e in net.edges_near(area):
		if e.bridge:
			continue
		for side: int in [1, -1]:
			var walk := e.walk(side) > 0.0
			if not walk and e.is_highway():
				continue
			var line := net.side_line(e, side, RoadNetwork.Level.BACK if walk else RoadNetwork.Level.CURB)
			var d_along := 0.0
			for i in line.size() - 1:
				var seg := line[i + 1] - line[i]
				var l := seg.length()
				if l < 0.01:
					continue
				var t := seg / l
				var out := Vector2(-t.y, t.x) * float(side)
				var s := fposmod(-d_along, ALONG)
				while s < l:
					var p := line[i] + t * s
					s += ALONG
					if not _inside(p, built, data):
						continue
					# Only where it's grass out there (not another street,
					# its sidewalk, a junction or an island).
					if not _grass(net, p + out * 1.0, e) or not _grass(net, p + out * OUT, e):
						continue
					var rise := _profile(space, p, out, terrain)
					if rise < 0.0:
						continue
					profiles += 1
					var cm := rise * 100.0
					bands[0 if cm < 3.0 else (1 if cm < 8.0 else (2 if cm < 15.0 else 3))] += 1
					worst.append([cm, p, e.name, "sidewalk" if walk else "road edge"])
				d_along += l
	worst.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	print("STEPS %d places along street edges (every %.0f m), rise from the grass in one %.0f cm step:" % [profiles, ALONG, STEP * 100.0])
	print("STEPS   under 3 cm (a slope): %d   3-8 cm: %d   8-15 cm: %d   over 15 cm (a wall): %d" % bands)
	for w in worst.slice(0, 12):
		var p: Vector2 = w[1]
		print("STEPS   %5.1f cm at %.1f,%.1f  %s (%s)" % [w[0], p.x, p.y, w[2] if w[2] != "" else "(unnamed)", w[3]])
	var bad := worst.filter(func(w: Array) -> bool: return float(w[0]) > WALL_CM).size()
	var fail := bad > profiles * FAIL_SHARE
	print("STEPS %s: %d of %d places (%.1f%%) rise more than %.0f cm in one step (at most %.0f%%)" % ["FAIL" if fail else "OK", bad, profiles, 100.0 * bad / maxf(profiles, 1), WALL_CM, FAIL_SHARE * 100.0])
	quit(1 if fail else 0)


## True if q is open ground: no other street, sidewalk, verge, junction
## or roundabout island there.
func _grass(net: RoadNetwork, q: Vector2, e: RoadNetwork.RoadEdge) -> bool:
	for o in net.edges_near(Rect2(q - Vector2(2, 2), Vector2(4, 4))):
		if o == e or o.bridge:
			continue
		var w := maxf(maxf(o.walk(1), o.walk(-1)), 0.0)
		if o.is_highway():
			w = maxf(w, RoadMesher.VERGE)
		if RoadNetwork.distance_across_edge(o, q) < o.half_width + w:
			return false
	if net.in_junction(q, [], 0):
		return false
	for isl in net.islands:
		if Geometry2D.is_point_in_polygon(q, isl):
			return false
	return true


func _inside(p: Vector2, built: Dictionary, data: StreetData) -> bool:
	for o: Vector2 in [Vector2.ZERO, Vector2(OUT + 0.5, 0), Vector2(-OUT - 0.5, 0), Vector2(0, OUT + 0.5), Vector2(0, -OUT - 0.5)]:
		var q := p + o
		if not built.has(Vector2i(floori(q.x / data.chunk_size), floori(q.y / data.chunk_size))):
			return false
	return true


## The biggest rise from one ray to the next, walking in from OUT on the
## grass to IN on the street; -1 if a ray found nothing.
func _profile(space: PhysicsDirectSpaceState3D, p: Vector2, out: Vector2, terrain: Terrain) -> float:
	var base := terrain.h2(p)
	var q := PhysicsRayQueryParameters3D.new()
	q.collision_mask = Layers.GROUND
	var last := NAN
	var most := 0.0
	var n := int(round((OUT + IN) / STEP))
	for k in n + 1:
		var at := p + out * (OUT - k * STEP)
		# From 3 m up, under the eaves of a house by the sidewalk (its
		# roof is ground to stand on, and read as a 6 m wall).
		q.from = Vector3(at.x, base + 3.0, at.y)
		q.to = Vector3(at.x, base - 6.0, at.y)
		var hit := space.intersect_ray(q)
		if hit.is_empty():
			return -1.0
		var y: float = (hit["position"] as Vector3).y
		if not is_nan(last):
			most = maxf(most, y - last)
		last = y
	return most
