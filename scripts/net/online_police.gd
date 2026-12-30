class_name OnlinePolice
extends RefCounted
## The police chasing a player, shared with everyone else (docs/online.md).
## A wanted player's own game runs their chase (PoliceDispatcher) as it
## does alone; ten times a second it sends the police cars near them, and
## every other game draws those cars (a real Car of the unit's model and
## livery on rails, its lights and siren as sent), so a chase across town
## goes by everyone it passes, and their traffic pulls over for it (traffic
## gives way to any car with its siren on: RoadUsers).
##
## Sent: [their clock, [key, model, livery, unit, pos, rot, vel, siren mode,
## brake], ...] for up to MAX of the nearest, within RANGE.

const MAX := 6
## Police cars further than this from the player they're after aren't sent (m).
const RANGE := 350.0
## Drawn only within this of this game's player (m).
const DRAW := 700.0
## A car not heard of for this long is let go (s).
const GONE := 1.5


## The police cars near `p` worth sending ([] for none).
static func pack(tree: SceneTree, p: PlayerController) -> Array:
	var dispatcher := tree.get_first_node_in_group("police_dispatcher")
	if dispatcher == null:
		return []
	var here := p.vehicle.global_position if p.vehicle != null else p.global_position
	var near: Array = []
	for u: Variant in dispatcher.get("units"):
		var unit := u as PoliceUnit
		if unit == null or unit.car == null or not is_instance_valid(unit.car) or not unit.car.is_inside_tree():
			continue
		var d := unit.car.global_position.distance_to(here)
		if d < RANGE:
			near.append([d, unit])
	if near.is_empty():
		return []
	near.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var out: Array = [Time.get_ticks_usec() / 1000000.0]
	for i in mini(MAX, near.size()):
		var unit: PoliceUnit = near[i][1]
		var c := unit.car
		var mode := 0
		if c.police != null and c.police is PoliceGear:
			mode = int((c.police as PoliceGear).mode)
		out.append([unit.get_instance_id() & 0x7fffffff, c.model_id, c.livery, c.unit, c.global_position,
			c.global_basis.orthonormalized().get_rotation_quaternion(), c.linear_velocity, mode, c.brake_applied])
	return out


## Another player's chase, as this game draws it (OnlineRemote has one).
class Cars:
	extends RefCounted

	var parent: Node
	var cars := {} ## key -> {car: Car, track: OnlineTrack, seen: msec}
	var _last_t := -1.0

	func _init(where: Node) -> void:
		parent = where

	## The latest the server passed on for them, if new.
	func take(pkt: Variant, here: Vector3) -> void:
		if not pkt is Array:
			return
		var a: Array = pkt
		if a.is_empty():
			clear()
			_last_t = -1.0
			return
		var t := float(a[0])
		if t <= _last_t:
			return
		_last_t = t
		var now := Time.get_ticks_msec()
		for i in range(1, a.size()):
			var e: Variant = a[i]
			if not e is Array or (e as Array).size() < 9:
				continue
			var key := int(e[0])
			var pos: Variant = e[4]
			var rot: Variant = e[5]
			var vel: Variant = e[6]
			if not (pos is Vector3 and rot is Quaternion and vel is Vector3) or not (pos as Vector3).is_finite():
				continue
			if not cars.has(key):
				if (pos as Vector3).distance_to(here) > DRAW:
					continue
				var made := _make(str(e[1]), str(e[2]), int(e[3]), pos, rot)
				if made == null:
					continue
				cars[key] = {"car": made, "track": OnlineTrack.new(1.0), "seen": now}
			var entry: Dictionary = cars[key]
			entry["seen"] = now
			entry["mode"] = int(e[7])
			(entry["track"] as OnlineTrack).push({"t": t, "pos": pos, "rot": (rot as Quaternion).normalized(), "vel": vel, "brake": float(e[8])})

	func _make(model: String, livery: String, unit: int, pos: Vector3, rot: Quaternion) -> Car:
		if not CarModels.has_model(model):
			return null
		var c := Car.new()
		c.model_id = model
		c.livery = livery
		c.unit = unit
		c.paint = Color.from_string(str(CarModels.LIVERIES.get(livery, {}).get("colour", "#ffffff")), Color.WHITE)
		c.name = "OnlinePolice_%d" % unit
		c.owner_id = "online:police"
		c.net_puppet = true
		parent.add_child(c)
		c.global_transform = Transform3D(Basis(rot.normalized()), pos)
		c.reset_physics_interpolation()
		c.set_rail(true)
		c.driver = parent as Node3D # (driven: lamps lit, engine running)
		var mm := Minimap.find(parent.get_tree())
		if mm != null:
			mm.track(c, "police" if livery == "cps" else "fip")
		return c

	## Each car placed for this step; ones not heard of let go.
	func step(delta: float) -> void:
		var now := Time.get_ticks_msec()
		for key: int in cars.keys():
			var entry: Dictionary = cars[key]
			var c: Car = entry["car"]
			if now - int(entry["seen"]) > GONE * 1000.0 or not is_instance_valid(c):
				if is_instance_valid(c):
					c.queue_free()
				cars.erase(key)
				continue
			var s := (entry["track"] as OnlineTrack).sample(delta)
			if s.is_empty():
				continue
			var xf := Transform3D(Basis(s.rot as Quaternion), s.pos)
			c.global_transform = xf
			c.net_velocity = s.vel
			var fwd := (s.vel as Vector3).dot(-xf.basis.z)
			c.rail_speed = fwd
			var brake := float(s.get("brake", 0.0))
			c.rail_decel = brake * 6.0
			# Revs from the speed (a chase is mostly flat out in a low gear).
			c.net_show(minf(900.0 + absf(fwd) * 90.0, 6000.0), 1 if fwd >= -0.5 else -1, 0.5, brake, 0.0, 0.0, false)
			if c.police != null and c.police is PoliceGear and int((c.police as PoliceGear).mode) != int(entry.get("mode", 0)):
				(c.police as PoliceGear).set_mode(int(entry.get("mode", 0)))

	func clear() -> void:
		for key: int in cars:
			var c: Car = cars[key]["car"]
			if is_instance_valid(c):
				c.queue_free()
		cars.clear()

	func count() -> int:
		return cars.size()
