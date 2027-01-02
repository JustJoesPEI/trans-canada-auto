extends SceneTree
## Where grass shows on a street: slivers and patches of lawn on the
## concrete or the asphalt. Builds each chunk's streets as the game does
## (RoadMesher) and looks at points across
##
## * every street top (asphalt, brick, sidewalk and junction triangles
##   facing up): a point counts where the ground mesh the game draws there
##   (Terrain.chunk_mesh: a 4 m grid, carved down under the roadways) is
##   above it ("ground");
## * every triangle of the grass sloping up to a street's edge
##   (RoadMesher._apron): a point counts where it lies over a roadway, a
##   sidewalk or a junction and the grass is above that street's surface
##   ("apron");
## * and where the ground comes up over that grass's strip next to the
##   street (a ragged edge, the ground's 4 m grid showing): counted and
##   listed, not failed.
##
##   godot --headless --path . --script res://tools/grass_over.gd [-- --at=x,z --chunks=N]
##
## By default every chunk with streets in it (a few minutes); --at= looks
## round one spot (N chunks either way, default 1). Prints the worst
## places with coordinates for tools/shot.sh. Fails (exit 1) if the grass
## comes through more than FAIL_CM anywhere.

const FAIL_CM := 3.0

const SAMPLES := [Vector3(1.0 / 3.0, 1.0 / 3.0, 1.0 / 3.0), Vector3(0.7, 0.15, 0.15), Vector3(0.15, 0.7, 0.15), Vector3(0.15, 0.15, 0.7)]


func _initialize() -> void:
	var at := Vector2.INF
	var reach := 1
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--at="):
			var v := a.trim_prefix("--at=").split(",")
			at = Vector2(v[0].to_float(), v[1].to_float())
		elif a.begins_with("--chunks="):
			reach = a.trim_prefix("--chunks=").to_int()
	var data := StreetData.load_from("res://data/map_config.json")
	var net := RoadNetwork.new(data)
	RoadMesher.prepare(net, data)
	var terrain := Terrain.load_from(str(data.config.get("elevation")))
	RoadMesher.seat_bridges(net, terrain)
	RoadMesher.smooth_streets(net, terrain)
	var chunks := {}
	if at != Vector2.INF:
		var c := Vector2i(floori(at.x / data.chunk_size), floori(at.y / data.chunk_size))
		for dz in range(-reach, reach + 1):
			for dx in range(-reach, reach + 1):
				chunks[c + Vector2i(dx, dz)] = true
	else:
		for e in net.edges:
			var b := e.bounds
			for cz in range(floori(b.position.y / data.chunk_size), floori(b.end.y / data.chunk_size) + 1):
				for cx in range(floori(b.position.x / data.chunk_size), floori(b.end.x / data.chunk_size) + 1):
					chunks[Vector2i(cx, cz)] = true
	var tris := 0
	var found: Array = []
	var edging: Array = [] # the ground over the grass edging: a ragged edge
	for k: Vector2i in chunks:
		var rect := ChunkBuilder.chunk_rect(data, k.x, k.y)
		var mesher := RoadMesher.new(net, data, terrain, rect, false)
		mesher.build().free()
		var carve := net.street_mask(rect, terrain.spacing)
		var v := mesher.apron.verts
		for i in range(0, v.size() - 2, 3):
			tris += 1
			# The strip next to the street (it falls a few centimetres; the
			# toe past it dives steeply under the ground, as it should).
			var upper := maxf(maxf(v[i].y, v[i + 1].y), v[i + 2].y) - minf(minf(v[i].y, v[i + 1].y), v[i + 2].y) < 0.3
			for s: Vector3 in SAMPLES:
				var p3: Vector3 = v[i] * s.x + v[i + 1] * s.y + v[i + 2] * s.z
				var p := Vector2(p3.x, p3.z)
				var top := _surface(net, terrain, p)
				if not is_nan(top) and p3.y > top + 0.005:
					found.append([(p3.y - top) * 100.0, p, "apron", ""])
				elif upper and rect.has_point(p) and is_nan(top):
					var g := _drawn(terrain, rect, carve, p)
					if g > p3.y + 0.01:
						edging.append([(g - p3.y) * 100.0, p])
		var kit_names := ["asphalt", "brick", "sidewalk"]
		var ki := -1
		for kit: MeshKit in [mesher._asphalt, mesher._brick, mesher._concrete]:
			ki += 1
			var tv := kit.verts
			var tn := kit.normals
			for i in range(0, tv.size() - 2, 3):
				if tn[i].y < 0.7:
					continue # a curb face or a back edge
				tris += 1
				for s: Vector3 in SAMPLES:
					var p3: Vector3 = tv[i] * s.x + tv[i + 1] * s.y + tv[i + 2] * s.z
					var p := Vector2(p3.x, p3.z)
					if not rect.has_point(p) or net.under_bridge(p, 0.5):
						continue
					var g := _drawn(terrain, rect, carve, p)
					if g > p3.y + 0.005:
						found.append([(g - p3.y) * 100.0, p, "ground", kit_names[ki]])
	found.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	var shown: Array = []
	for f in found:
		var near := false
		for s in shown:
			near = near or (s[1] as Vector2).distance_to(f[1]) < 10.0
		if not near:
			shown.append(f)
	var kinds := {"ground": 0, "apron": 0}
	for f in found:
		kinds[f[2]] += 1
	print("GRASS %d street and grass triangles in %d chunks; grass over the street at %d points (%d the ground, %d aprons), in %d places" % [tris, chunks.size(), found.size(), kinds["ground"], kinds["apron"], shown.size()])
	for s in shown.slice(0, 25):
		var p: Vector2 = s[1]
		var e := net.nearest_on_streets(p, 30.0).get("edge") as RoadNetwork.RoadEdge
		print("GRASS   %5.1f cm above (%s) at %.1f,%.1f  %s" % [s[0], s[2] if s[3] == "" else "ground over the %s" % s[3], p.x, p.y, (e.name if e.name != "" else e.highway) if e != null else ""])
	edging.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	var edge_shown: Array = []
	for f in edging:
		var near := false
		for s in edge_shown:
			near = near or (s[1] as Vector2).distance_to(f[1]) < 10.0
		if not near:
			edge_shown.append(f)
	var over5 := 0
	for f in edging:
		over5 += 1 if f[0] > 5.0 else 0
	print("GRASS ragged edges: the ground up over the grass edging beside a street at %d points (%d by over 5 cm), in %d places" % [edging.size(), over5, edge_shown.size()])
	for s in edge_shown.slice(0, 12):
		var p: Vector2 = s[1]
		var e := net.nearest_on_streets(p, 30.0).get("edge") as RoadNetwork.RoadEdge
		print("GRASS   %5.1f cm over the edging at %.1f,%.1f  %s" % [s[0], p.x, p.y, (e.name if e.name != "" else e.highway) if e != null else ""])
	var most: float = found[0][0] if not found.is_empty() else 0.0
	var fail := most > FAIL_CM
	print("GRASS %s: at most %.1f cm through (at most %.0f)" % ["FAIL" if fail else "OK", most, FAIL_CM])
	quit(1 if fail else 0)


## The top of the street at p (the roadway, a junction or a sidewalk), or
## NAN if p isn't on one (or is on a bridge, or under one).
func _surface(net: RoadNetwork, terrain: Terrain, p: Vector2) -> float:
	if net.under_bridge(p, 0.5):
		return NAN
	var road := net.road_at(p, null, 0.05)
	if road != null:
		return NAN if road.bridge else terrain.h2(p)
	if net.in_junction(p, [], 0):
		return terrain.h2(p)
	for e in net.edges_near(Rect2(p - Vector2(2, 2), Vector2(4, 4))):
		if e.bridge:
			continue
		var d := RoadNetwork.distance_across_edge(e, p)
		if d > e.half_width + 0.05 and d < e.half_width + e.walk(RoadNetwork.side_of(e, p)) - 0.05:
			return terrain.h2(p) + RoadNetwork.SIDEWALK_HEIGHT
	return NAN


## The drawn ground's height at p, as Terrain.chunk_mesh builds it for the
## chunk `rect` with the street mask `carve`.
func _drawn(terrain: Terrain, rect: Rect2, carve: PackedByteArray, p: Vector2) -> float:
	var step := ChunkBuilder.FULL_GROUND_STEP
	var ratio := int(round(step / terrain.spacing))
	var n := int(round(rect.size.x / step))
	var mcols := n * ratio + 1
	var l := (p - rect.position) / step
	var c := clampi(floori(l.x), 0, n - 1)
	var r := clampi(floori(l.y), 0, n - 1)
	var fx := l.x - c
	var fz := l.y - r
	var h := func(cc: int, rr: int) -> float:
		var drop := Terrain.GROUND_DROP
		if carve[rr * ratio * mcols + cc * ratio] != 0:
			drop += Terrain.STREET_CARVE
		return terrain.height_at(rect.position.x + cc * step, rect.position.y + rr * step) - drop
	# Triangles (i, i+1, i+cols) and (i+1, i+cols+1, i+cols).
	if fx + fz <= 1.0:
		var h0: float = h.call(c, r)
		return h0 + (float(h.call(c + 1, r)) - h0) * fx + (float(h.call(c, r + 1)) - h0) * fz
	var h3: float = h.call(c + 1, r + 1)
	return h3 + (float(h.call(c, r + 1)) - h3) * (1.0 - fx) + (float(h.call(c + 1, r)) - h3) * (1.0 - fz)
