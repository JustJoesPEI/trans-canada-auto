extends SceneTree
## Working a winch on foot (WinchHand, TowLine's carried line and snatch
## block) on a test pad, headless:
##
##   godot --headless --fixed-fps 60 --path . --script res://tools/winch_check.gd
##
##   walk      take the hook off a Rammer's front winch, walk it out: the
##             cable pays out, and its end (WinchHand.CABLE) holds you
##   car       hook a car dug into a field 18 m from the Rammer on the road
##             and wind it in on the remote: it comes out, the Rammer stays
##   heavy     a truck dug into a bog: the Rammer's winch drags the Rammer
##             toward it (it can't hold that); through a snatch block, half
##             the line's pull at each leg, the truck comes out and the
##             Rammer holds
##   self      the Rammer bogged, its hook walked to a post: it winches
##             itself 8 m toward it
##   unhook    the hook taken back off and let go: the drum takes it in
##
## One "WINCH" line per check, "WINCH FAIL" and a non-zero exit if any fail.

var _fails := 0
var _driver := Node3D.new()
var _who: CharacterBody3D
var hand: WinchHand
var _cam := Camera3D.new()


func _initialize() -> void:
	_run.call_deferred()


func _ok(cond: bool, what: String) -> void:
	print("WINCH %s %s" % ["ok  " if cond else "FAIL", what])
	if not cond:
		_fails += 1


func _pad(kind: int, x: float, z0: float, length: float) -> void:
	var pad := StaticBody3D.new()
	pad.collision_layer = Layers.GROUND
	var box := BoxShape3D.new()
	box.size = Vector3(80, 2, length)
	var cs := CollisionShape3D.new()
	cs.shape = box
	cs.position = Vector3(x, -1, z0 - length * 0.5)
	pad.add_child(cs)
	GroundMap.uniform(kind).attach(pad)
	root.add_child(pad)


func _spawn(id: String, at: Vector3, yaw := 0.0) -> Car:
	var car := Car.new()
	car.model_id = id
	root.add_child(car)
	car.global_transform = Transform3D(Basis(Vector3.UP, yaw), at)
	return car


func _frames(n: int) -> void:
	for i in n:
		_cam.global_position = _who.global_position + Vector3(0, 10, 10)
		await physics_frame


## The stand-in on foot: a body the line can hold, walked by hand.
func _person() -> void:
	_who = CharacterBody3D.new()
	_who.collision_layer = 0
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.3
	cap.height = 1.7
	cs.shape = cap
	_who.add_child(cs)
	root.add_child(_who)
	hand = WinchHand.new(_who)


## Walks the stand-in to `to` at a walk, the hand's leash holding it.
func _walk(to: Vector3) -> void:
	for i in 1200:
		var d := to - _who.global_position
		d.y = 0.0
		if d.length() < 0.1:
			break
		_who.global_position += d.normalized() * minf(d.length(), 1.4 / 60.0)
		_who.look_at(_who.global_position + Vector3(d.x, 0.0, d.z), Vector3.UP)
		hand.step()
		await _frames(1)


## The tow eye on `b` nearest `to` (the end facing it).
func _near_eye(b: Car, to: Car) -> Vector3:
	var best := Vector3.ZERO
	var best_d := INF
	for p: Vector3 in Car.tow_points(b):
		var w := b.global_transform * p
		if w.distance_to(to.global_position) < best_d:
			best_d = w.distance_to(to.global_position)
			best = w
	return best


func _dig(car: Car, sink: float) -> void:
	for i in car._sink.size():
		car._sink[i] = sink


## Winds the remote in for up to `secs`, or until `done` says so.
func _wind(secs: float, done: Callable) -> Dictionary:
	var t := 0.0
	var most := 0.0
	var stalled := false
	Input.action_press("aux_in", 1.0)
	while t < secs and not bool(done.call()):
		hand.remote(_cars())
		await _frames(1)
		t += 1.0 / 60.0
		var l := WinchHand.line_of(WinchHand.remote_car) if WinchHand.remote_car != null else null
		if l != null:
			most = maxf(most, l.pull())
			stalled = stalled or l.stalled
			if OS.get_cmdline_user_args().has("--verbose") and int(t * 60.0) % 60 == 0:
				var rc := WinchHand.remote_car
				print("  t=%.0f tension %.0f kN len %.1f, winch truck v %.2f frozen %s brake %.1f wheels %d, hooked v %.2f" % [t, l.tension / 1000.0, l.length, rc.linear_velocity.length(), rc.freeze, rc.brake_applied, rc.wheels_down, (l.other as RigidBody3D).linear_velocity.length() if l.other is RigidBody3D else -1.0])
	Input.action_release("aux_in")
	hand.remote(_cars())
	return {"t": t, "pull": most, "stalled": stalled}


func _cars() -> Array:
	var out: Array = []
	for n in root.get_children():
		if n is Car:
			out.append(n)
	return out


func _clear() -> void:
	WinchHand.remote_car = null
	hand.drop()
	for n in root.get_children():
		if n is Car:
			n.queue_free()
	await _frames(2)


func _run() -> void:
	root.add_child(_driver)
	root.add_child(_cam)
	_cam.current = true
	# The road (z < 0) and a field beyond it (z > 0); a bog further along.
	_pad(GroundMap.PAVED, 0.0, 0.0, 400.0)
	_pad(GroundMap.FIELD, 0.0, 200.0, 200.0)
	_pad(GroundMap.PAVED, 200.0, 0.0, 400.0)
	_pad(GroundMap.WET, 200.0, 200.0, 200.0)
	_person()
	await _walk_and_car()
	await _heavy(false)
	await _heavy(true)
	await _self()
	print("WINCH %s" % ("all checks passed" if _fails == 0 else "%d FAILED" % _fails))
	quit(1 if _fails > 0 else 0)


func _walk_and_car() -> void:
	# The Rammer on the road facing the field (+z), the car 18 m into it.
	var rammer := _spawn("rammer", Vector3(0, 0.4, -6.0), PI)
	var stuck := _spawn("civique", Vector3(0, 0.4, 18.0), PI)
	_who.global_position = Vector3(1.5, 0.0, -8.0)
	await _frames(120)
	_dig(stuck, 0.15)
	stuck.stalled = true
	var at_winch := WinchHand.winch_point(rammer) + Vector3(0.0, -1.0, 1.0)
	await _walk(Vector3(at_winch.x, 0.0, at_winch.z))
	var w := hand.takeable(_cars())
	_ok(w == rammer, "standing at the Rammer's bumper, its winch hook is there to take")
	if w == null:
		return
	print("WINCH     \"%s\"" % hand.take(w))
	_ok(hand.carrying() and rammer.tow_line != null and rammer.tow_line.carried, "the hook's in hand, the line out from the drum")
	# Walk 45 m out: the cable holds you at its end.
	await _walk(Vector3(0.0, 0.0, 45.0))
	var out := Vector2(_who.global_position.x, _who.global_position.z).distance_to(Vector2(at_winch.x, at_winch.z))
	_ok(out < WinchHand.CABLE + 0.5 and out > WinchHand.CABLE - 3.0, "walked toward 45 m out, held at %.1f m (the cable's %d)" % [out, int(WinchHand.CABLE)])
	_ok(rammer.global_position.distance_to(Vector3(0, rammer.global_position.y, -6.0)) < 0.2, "carrying it pulls nothing: the Rammer hasn't moved")
	# To the car's tow eye facing the road, and hook on.
	var eye := _near_eye(stuck, rammer)
	await _walk(Vector3(eye.x, 0.0, eye.z - 0.6))
	var tg := hand.hook_target()
	_ok(not tg.is_empty() and tg["body"] == stuck, "at the car's tow eye: \"%s\"" % (str(tg.get("name", "nothing in reach"))))
	if tg.is_empty():
		return
	print("WINCH     \"%s\"" % hand.hook(tg))
	# Back to the road, out of the way, and wind it in on the remote.
	await _walk(Vector3(5.0, 0.0, -4.0))
	var start := rammer.global_position
	var r := await _wind(60.0, func() -> bool: return stuck.global_position.z < 2.0)
	_ok(stuck.global_position.z < 2.0, "wound in on the remote from 6 m off: the car's out of the field in %.1f s (pull up to %.0f kN)" % [r["t"], float(r["pull"]) / 1000.0])
	_ok(rammer.global_position.distance_to(start) < 0.5, "the Rammer held its ground (moved %.2f m)" % rammer.global_position.distance_to(start))
	# Unhook at the car, walk away and let go: the drum takes it back.
	var bp := rammer.tow_line.b_point()
	await _walk(Vector3(bp.x + 0.6, 0.0, bp.z))
	var on := hand.hooked_near(_cars())
	_ok(on != null, "by the hook again, it can come off")
	if on != null:
		print("WINCH     \"%s\"" % hand.unhook(on))
		hand.drop()
	_ok(rammer.tow_line == null and not hand.carrying(), "let go: the line's back on the drum")
	await _clear()


## A loaded truck (the Hauler, 8.8 t) dug into a bog; the Rammer on the
## road winches it, straight or through a snatch block.
func _heavy(block: bool) -> void:
	var rammer := _spawn("rammer", Vector3(200, 0.4, -8.0), PI)
	# Close enough that the line reaches out and back through a block.
	var stuck := _spawn("hauler", Vector3(200, 0.4, 7.0), PI)
	_who.global_position = Vector3(201.5, 0.0, -10.0)
	await _frames(120)
	_dig(stuck, 0.2)
	var gs := root.get_node_or_null("GameState")
	if block and gs != null and int(gs.call("item_count", WinchHand.BLOCK_ITEM)) == 0:
		gs.call("add_item", WinchHand.BLOCK_ITEM, 1)
	var wp := WinchHand.winch_point(rammer)
	await _walk(Vector3(wp.x, 0.0, wp.z + 1.0))
	hand.take(rammer)
	var eye := _near_eye(stuck, rammer)
	await _walk(Vector3(eye.x, 0.0, eye.z - 0.6))
	var tg := hand.hook_target()
	if tg.is_empty():
		_ok(false, "at the stuck truck's tow eye")
		await _clear()
		return
	print("WINCH     \"%s\"" % hand.hook(tg, block))
	await _walk(Vector3(206.0, 0.0, -6.0))
	var start := rammer.global_position
	var s0 := stuck.global_position
	var r := await _wind(20.0, func() -> bool: return false)
	var dragged := rammer.global_position.distance_to(start)
	var came := stuck.global_position.distance_to(s0)
	print("WINCH     %s: pull on the truck up to %.0f kN%s; the truck came %.1f m, the Rammer was dragged %.1f m" % [
		"through the block" if block else "straight", float(r["pull"]) / 1000.0, ", the winch stalled" if r["stalled"] else "", came, dragged])
	if block:
		_ok(came > 2.0 and dragged < 1.0, "through the snatch block the truck comes out (%.1f m) and the Rammer holds (%.1f m)" % [came, dragged])
	else:
		_ok(dragged > 0.5, "straight, the Rammer can't hold a dug-in 8.8 t truck: it's dragged %.1f m toward it" % dragged)
	if gs != null and block:
		gs.call("add_item", WinchHand.BLOCK_ITEM, -1)
	await _clear()


## The Rammer bogged; its hook walked to a post ahead: it winches itself out.
func _self() -> void:
	var rammer := _spawn("rammer", Vector3(200, 0.4, 40.0), PI)
	_who.global_position = Vector3(201.5, 0.0, 36.0)
	await _frames(120)
	_dig(rammer, 0.2)
	var post := StaticBody3D.new()
	post.name = "PostCollision"
	post.collision_layer = Layers.SOLID
	var cyl := CylinderShape3D.new()
	cyl.radius = 0.15
	cyl.height = 2.0
	var cs := CollisionShape3D.new()
	cs.shape = cyl
	post.add_child(cs)
	root.add_child(post)
	post.global_position = Vector3(200, 1.0, 62.0)
	await _frames(5)
	var wp := WinchHand.winch_point(rammer)
	await _walk(Vector3(wp.x, 0.0, wp.z + 1.0))
	hand.take(rammer)
	await _walk(Vector3(200.0, 0.0, 60.8))
	_who.look_at(Vector3(200, _who.global_position.y, 62.0), Vector3.UP)
	var tg := hand.hook_target()
	_ok(not tg.is_empty() and str(tg["name"]) == "the post", "at the post: \"%s\"" % str(tg.get("name", "nothing")))
	if tg.is_empty():
		await _clear()
		return
	hand.hook(tg)
	await _walk(Vector3(205.0, 0.0, 44.0))
	var start := rammer.global_position
	var r := await _wind(40.0, func() -> bool: return rammer.global_position.distance_to(start) > 8.0)
	_ok(rammer.global_position.distance_to(start) > 8.0, "the Rammer winched itself %.1f m toward the post in %.1f s" % [rammer.global_position.distance_to(start), r["t"]])
	post.queue_free()
	await _clear()
