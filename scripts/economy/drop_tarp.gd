class_name DropTarp
extends RefCounted
## The blue tarp a supply order goes on at a house (SupplyJobs), held down
## with a brick on each corner (Joe's pick of three, 2027-01-01; it was a
## glowing ring). A load counts anywhere on it, corners included. Made for
## each drop, since it lies on that lawn: one surface, no textures, the
## folds and the hem in the vertex colours.

const HALF := 2.2 ## m: half a side (the area the ring had)
const BLUE := Color("#2c68b0")
const LIFT := 0.06
const SHOWN := 250.0


## Whether `p` (world x, z) is on a tarp laid at `zone`, square to `facing`.
static func holds(zone: Vector2, facing: Vector2, p: Vector2) -> bool:
	var q := (p - zone).rotated(-facing.angle())
	return absf(q.x) <= HALF and absf(q.y) <= HALF


## The tarp at `zone`, square to `facing`; `ground` is Callable(Vector2) ->
## the ground there (Vector3).
static func make(zone: Vector2, facing: Vector2, ground: Callable) -> MeshInstance3D:
	var turn := facing.angle()
	var mid: Vector3 = ground.call(zone)
	var k := MeshKit.new()
	k.use_color = true
	# A point on it, from its own middle: along, across, and up off the lawn.
	var at := func(q: Vector2, up: float) -> Vector3:
		return (ground.call(zone + q.rotated(turn)) as Vector3) - mid + Vector3.UP * (LIFT + up)
	# The lines it's cut on: the hem, and the creases it came out of the
	# package with, each a thin light strip, with a cell or two between.
	var cuts: Array[float] = [-HALF, -HALF + 0.09]
	for f: float in [-0.5, 0.0, 0.5]:
		var last: float = cuts[cuts.size() - 1]
		cuts.append_array([lerpf(last, f * HALF * 2.0 * 0.5 - 0.02, 0.5), f * HALF - 0.02, f * HALF + 0.02])
	cuts.append_array([lerpf(HALF * 0.5, HALF - 0.09, 0.5), HALF - 0.09, HALF])
	# Its edges lie down on the grass; the middle's got its wrinkles.
	var wrinkle := func(q: Vector2) -> float:
		if maxf(absf(q.x), absf(q.y)) > HALF - 0.01:
			return 0.02 - LIFT
		return 0.014 * (1.0 + sin(q.x * 5.1 + q.y * 2.3) * sin(q.y * 4.3 - q.x * 1.7))
	var n := cuts.size()
	for i in n - 1:
		for j in n - 1:
			var a := Vector2(cuts[i], cuts[j])
			var c := Vector2(cuts[i + 1], cuts[j + 1])
			var hem := i == 0 or j == 0 or i == n - 2 or j == n - 2
			var fold := c.x - a.x < 0.05 or c.y - a.y < 0.05
			k.color = (BLUE.darkened(0.25) if hem else (BLUE.lightened(0.28) if fold else BLUE.darkened(0.05 * float((i * 7 + j * 3) % 3)))).srgb_to_linear()
			var ps: Array[Vector3] = []
			for q: Vector2 in [a, Vector2(c.x, a.y), c, Vector2(a.x, c.y)]:
				ps.append(at.call(q, wrinkle.call(q)))
			k.quad(ps[0], ps[1], ps[2], ps[3], (ps[3] - ps[0]).cross(ps[1] - ps[0]).normalized())
	# Grommets down the hem.
	k.color = Color("#c9c8c0").srgb_to_linear()
	for s in 7:
		var t := lerpf(-HALF + 0.3, HALF - 0.3, s / 6.0)
		for q: Vector2 in [Vector2(t, -HALF + 0.045), Vector2(t, HALF - 0.045), Vector2(-HALF + 0.045, t), Vector2(HALF - 0.045, t)]:
			var g := 0.025
			k.quad(at.call(q + Vector2(-g, -g), 0.034), at.call(q + Vector2(g, -g), 0.034), at.call(q + Vector2(g, g), 0.034), at.call(q + Vector2(-g, g), 0.034), Vector3.UP)
	# The bricks, each dropped where it landed.
	k.color = Color("#9a4a34").srgb_to_linear()
	var b := 0
	for q: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		var spin := Basis(Vector3.UP, -turn + 0.5 * b + 0.3)
		_brick(k, at.call(q * (HALF - 0.16), 0.02), spin)
		b += 1
	var m := MeshInstance3D.new()
	m.name = "DropTarp"
	m.mesh = k.commit_indexed(null, Materials.get_shared().vertex_colour(0.55))
	m.visibility_range_end = SHOWN
	m.position = mid
	return m


static func _brick(k: MeshKit, at: Vector3, spin: Basis) -> void:
	var h := Vector3(0.105, 0.065, 0.05)
	var c := at + Vector3.UP * h.y
	for side: Array in [[Vector3.UP, Vector3.RIGHT, Vector3.BACK], [Vector3.RIGHT, Vector3.BACK, Vector3.UP], [Vector3.LEFT, Vector3.BACK, Vector3.UP],
			[Vector3.BACK, Vector3.RIGHT, Vector3.UP], [Vector3.FORWARD, Vector3.RIGHT, Vector3.UP]]:
		var nrm: Vector3 = side[0]
		var u: Vector3 = side[1] * h
		var v: Vector3 = side[2] * h
		var o := nrm * h
		k.quad(c + spin * (o - u - v), c + spin * (o + u - v), c + spin * (o + u + v), c + spin * (o - u + v), spin * nrm)
