class_name LampGlow
extends RefCounted
## Brake lights, reversing lights and turn signals that light up.
##
## As a builder draws a vehicle's tail lamps it notes each red and white
## lens (`note`); `build` turns those into a thin glowing overlay just in
## front of the lenses, one mesh for the brake lights and one for the
## reversing lights. The meshes are built once per model and cached with
## its other meshes, share one material each, and the vehicle only shows or
## hides them (Car._update_lamps), so lighting up costs one draw call while
## they're on and nothing while they're off.

const BRAKE := "brake"
const REVERSE := "reverse"
## The signals: each side's amber lenses, front and back. A tail lamp with
## no amber in it flashes the outer end of its red, in amber.
const LEFT := "left"
const RIGHT := "right"
const AMBER := "amber" ## (a lens's colour; which side it's on is worked out)
const KINDS: Array[String] = [BRAKE, REVERSE, LEFT, RIGHT]
## Flashes a second.
const BLINK := 1.4


## Whether a signal that's on is lit at `t` seconds.
static func blink(t: float) -> bool:
	return fposmod(t * BLINK, 1.0) < 0.55

static var _materials := {}


## How a lens colour lights: "brake" for red, "reverse" for white, "" for
## anything else (amber, black trim).
static func kind_of(c: Color) -> String:
	if c.r > 0.45 and c.g < 0.2 and c.b < 0.2:
		return BRAKE
	if c.r > 0.85 and c.g > 0.85 and c.b > 0.8 and c.a > 0.9:
		return REVERSE
	if c.r > 0.9 and c.g > 0.45 and c.g < 0.65 and c.b < 0.15:
		return AMBER
	return ""


## A lens to light: its outline (corners in order, a convex shape) and the
## way it faces.
static func note(log: Array, kind: String, outline: Array, n: Vector3) -> void:
	if kind == "":
		return
	log.append({"kind": kind, "pts": outline, "n": n})


## A flat rectangle facing ±z or ±x (w across, h up), as an outline.
static func rect(c: Vector3, w: float, h: float, n: Vector3) -> Array:
	var u := Vector3.RIGHT if absf(n.z) > 0.5 else Vector3.BACK
	var v := Vector3.UP if absf(n.y) < 0.5 else Vector3.BACK
	if absf(n.y) > 0.5:
		u = Vector3.RIGHT
	return [c - u * w * 0.5 - v * h * 0.5, c + u * w * 0.5 - v * h * 0.5, c + u * w * 0.5 + v * h * 0.5, c - u * w * 0.5 + v * h * 0.5]


## A round lens as an outline.
static func disc(c: Vector3, r: float, n: Vector3, segs := 10) -> Array:
	var u := n.cross(Vector3.UP if absf(n.y) < 0.9 else Vector3.RIGHT).normalized()
	var v := n.cross(u).normalized()
	var out := []
	for i in segs:
		var a := TAU * i / segs
		out.append(c + (u * cos(a) + v * sin(a)) * r)
	return out


## The glowing overlay for one kind of lamp, or null if the model has none.
static func build(log: Array, kind: String) -> ArrayMesh:
	var kit := MeshKit.new()
	for e: Dictionary in (_signal_lenses(log, -1.0 if kind == LEFT else 1.0) if kind == LEFT or kind == RIGHT else log):
		if e["kind"] != kind:
			continue
		var n: Vector3 = e["n"]
		var pts: Array = e["pts"]
		# Just proud of the lens, so it draws over it without fighting.
		var lift := n * (0.007 if kind == LEFT or kind == RIGHT else 0.004)
		var a: Vector3 = pts[0] + lift
		for i in range(1, pts.size() - 1):
			var b: Vector3 = pts[i] + lift
			var c: Vector3 = pts[i + 1] + lift
			# Wound to face n.
			if (b - a).cross(c - a).dot(n) < 0.0:
				kit.tri(a, b, c, n)
			else:
				kit.tri(a, c, b, n)
	if kit.is_empty():
		return null
	return kit.commit_indexed(null, material(kind))


## The lenses on one side (-1 the left, its -x) that flash for a turn.
static func _signal_lenses(log: Array, side: float) -> Array:
	var out := []
	var back := false
	var kind := LEFT if side < 0.0 else RIGHT
	var reds := []
	for e: Dictionary in log:
		var mid := _middle(e["pts"])
		if mid.x * side < 0.2:
			continue
		var n: Vector3 = e["n"]
		if e["kind"] == AMBER:
			out.append({"kind": kind, "pts": e["pts"], "n": n})
			back = back or (n.z > 0.5 and mid.z > 0.0)
		elif e["kind"] == BRAKE and n.z > 0.5:
			reds.append(e)
	if back or reds.is_empty():
		return out
	# The outer end of the outermost red lens, and of any as far out.
	var far := 0.0
	for e: Dictionary in reds:
		for p: Vector3 in e["pts"]:
			far = maxf(far, p.x * side)
	for e: Dictionary in reds:
		var lo := INF
		var hi := 0.0
		for p: Vector3 in e["pts"]:
			lo = minf(lo, p.x * side)
			hi = maxf(hi, p.x * side)
		if hi < far - 0.06:
			continue
		var cut := maxf(lo, hi - maxf(0.08, (hi - lo) * 0.45))
		var pts := _outside(e["pts"], side, cut)
		if pts.size() >= 3:
			out.append({"kind": kind, "pts": pts, "n": e["n"]})
	return out


static func _middle(pts: Array) -> Vector3:
	var sum := Vector3.ZERO
	for p: Vector3 in pts:
		sum += p
	return sum / maxf(1.0, pts.size())


## The part of an outline further out than `cut` on one side.
static func _outside(pts: Array, side: float, cut: float) -> Array:
	var out := []
	for i in pts.size():
		var a: Vector3 = pts[i]
		var b: Vector3 = pts[(i + 1) % pts.size()]
		var da := a.x * side - cut
		var db := b.x * side - cut
		if da >= 0.0:
			out.append(a)
		if (da > 0.0 and db < 0.0) or (da < 0.0 and db > 0.0):
			out.append(a.lerp(b, da / (da - db)))
	return out


static func material(kind: String) -> Material:
	if kind == RIGHT:
		kind = LEFT # (one amber for both)
	if not _materials.has(kind):
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		var c := Color(1.0, 0.1, 0.06) if kind == BRAKE else Color(1.0, 0.97, 0.9)
		if kind == LEFT:
			c = Color(1.0, 0.56, 0.08)
		m.albedo_color = c
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = 2.5 if kind == BRAKE else 1.5
		_materials[kind] = m
	return _materials[kind]
