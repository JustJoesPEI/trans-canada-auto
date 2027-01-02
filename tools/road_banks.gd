extends SceneTree
## How streets sit on the ground beside them, over the whole town: beside
## every street (bridges aside), every 4 m along each side, it reads the
## ground as the game shapes it (Terrain after smooth_streets, drawn
## GROUND_DROP under the true surface) on a line straight out from the
## edge of the street (the back of the sidewalk, or the edge of a roadway
## or a highway's verge that has none) and says:
##
## * "perched": how far the street's edge stands above the ground 4 m out
##   (a street on a bank, the grass falling away from it);
## * "steep": the steepest slope of that ground in the first 8 m, from one
##   metre to the next (a slope that doesn't feel like the ground, driven
##   off the street);
## * "raw": the same 4 m drop in the survey's heights before the streets
##   were smoothed in, so what the smoothing did is plain.
##
##   godot --headless --path . --script res://tools/road_banks.gd [-- --at=x,z --r=300] [--list=20]
##
## Only where the ground out there is open (no other street, sidewalk,
## verge, junction or island). Prints bands and the worst places with
## coordinates for tools/shot.sh.

const ALONG := 4.0
const OUT := 8.0


func _initialize() -> void:
	var at := Vector2.INF
	var r := 0.0
	var list := 20
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--at="):
			var v := a.trim_prefix("--at=").split(",")
			at = Vector2(v[0].to_float(), v[1].to_float())
		elif a.begins_with("--r="):
			r = a.trim_prefix("--r=").to_float()
		elif a.begins_with("--list="):
			list = a.trim_prefix("--list=").to_int()
	if at != Vector2.INF and r <= 0.0:
		r = 300.0
	var data := StreetData.load_from("res://data/map_config.json")
	var net := RoadNetwork.new(data)
	RoadMesher.prepare(net, data)
	var terrain := Terrain.load_from(str(data.config.get("elevation")))
	terrain.keep_raw()
	var raw := terrain.raw_copy()
	RoadMesher.seat_bridges(net, terrain)
	RoadMesher.smooth_streets(net, terrain)
	var perched := [0, 0, 0, 0] # under 0.3 m, 0.3-0.6, 0.6-1.0, over 1.0
	var steep := [0, 0, 0, 0] # under 15 degrees, 15-25, 25-35, over 35
	var worst_p: Array = []
	var worst_s: Array = []
	var n := 0
	var by_kind := {} # "sidewalk"/"curb"/"verge" -> [count, over 0.6 m]
	var raw_sum := 0.0
	var now_sum := 0.0
	for e in net.edges:
		if e.bridge or e.points.size() < 2:
			continue
		if at != Vector2.INF and e.bounds.grow(r).has_point(at) == false:
			continue
		for side: int in [1, -1]:
			var walk := e.walk(side) > 0.0
			var line := net.side_line(e, side, RoadNetwork.Level.BACK if walk else RoadNetwork.Level.CURB)
			var extra := 0.0
			if not walk and e.is_highway():
				extra = RoadMesher.VERGE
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
					var p := line[i] + t * s + out * extra
					s += ALONG
					if at != Vector2.INF and p.distance_to(at) > r:
						continue
					var open := true
					for k in [1.0, 4.0, OUT]:
						open = open and _open(net, p + out * k, e)
					if not open:
						continue
					var top := terrain.h2(p - out * extra) + (RoadNetwork.SIDEWALK_HEIGHT if walk else 0.0)
					var g4 := terrain.h2(p + out * 4.0) - Terrain.GROUND_DROP
					var drop := top - g4
					var raw_drop := raw.h2(p - out * extra) + (RoadNetwork.SIDEWALK_HEIGHT if walk else 0.0) - (raw.h2(p + out * 4.0) - Terrain.GROUND_DROP)
					var most := 0.0
					for k in range(1, int(OUT)):
						most = maxf(most, absf(terrain.h2(p + out * (k + 1)) - terrain.h2(p + out * k)))
					var deg := rad_to_deg(atan(most))
					n += 1
					var kind := "sidewalk" if walk else ("verge" if extra > 0.0 else "bare edge")
					if not by_kind.has(kind):
						by_kind[kind] = [0, 0, 0]
					by_kind[kind][0] += 1
					if drop > 0.6:
						by_kind[kind][1] += 1
					if raw_drop > 0.6:
						by_kind[kind][2] += 1
					raw_sum += absf(raw_drop)
					now_sum += absf(drop)
					perched[0 if drop < 0.3 else (1 if drop < 0.6 else (2 if drop < 1.0 else 3))] += 1
					steep[0 if deg < 15.0 else (1 if deg < 25.0 else (2 if deg < 35.0 else 3))] += 1
					var nm := e.name if e.name != "" else "(unnamed %s)" % e.highway
					worst_p.append([drop, p, nm, raw_drop, e.highway])
					worst_s.append([deg, p, nm, raw_drop, e.highway])
				d_along += l
	print("BANKS %d places beside streets (every %.0f m each side)" % [n, ALONG])
	print("BANKS perched, edge above the ground 4 m out:  under 0.3 m: %d   0.3-0.6: %d   0.6-1.0: %d   over 1 m: %d" % perched)
	print("BANKS steep, in the first 8 m:                 under 15 deg: %d   15-25: %d   25-35: %d   over 35: %d" % steep)
	for kind: String in by_kind:
		print("BANKS   beside a %s: %d places, %d (%.1f%%) over 0.6 m (survey: %d)" % [kind, by_kind[kind][0], by_kind[kind][1], 100.0 * by_kind[kind][1] / by_kind[kind][0], by_kind[kind][2]])
	print("BANKS mean |drop| at 4 m: %.2f m now, %.2f m in the survey before smoothing" % [now_sum / maxf(n, 1), raw_sum / maxf(n, 1)])
	worst_p.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	worst_s.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	print("BANKS most perched:")
	for w in _spread(worst_p, list):
		print("BANKS   %5.2f m (survey %5.2f) at %.0f,%.0f  %s (%s)" % [w[0], w[3], w[1].x, w[1].y, w[2], w[4]])
	print("BANKS steepest:")
	for w in _spread(worst_s, list):
		print("BANKS   %4.0f deg (survey drop %5.2f) at %.0f,%.0f  %s (%s)" % [w[0], w[3], w[1].x, w[1].y, w[2], w[4]])
	quit(0)


## The first `count` of a sorted list, no two within 40 m of each other.
func _spread(sorted: Array, count: int) -> Array:
	var out: Array = []
	for w in sorted:
		var near := false
		for o in out:
			near = near or (o[1] as Vector2).distance_to(w[1]) < 40.0
		if not near:
			out.append(w)
		if out.size() >= count:
			break
	return out


## True if q is open ground: no other street, sidewalk, verge, junction
## or roundabout island there.
func _open(net: RoadNetwork, q: Vector2, e: RoadNetwork.RoadEdge) -> bool:
	for o in net.edges_near(Rect2(q - Vector2(3, 3), Vector2(6, 6))):
		if o == e:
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
