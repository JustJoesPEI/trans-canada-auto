class_name WinchHand
extends RefCounted
## Working a winch on foot: walk the hook out from the drum, hook it on
## something, and wind it in on the remote, standing back to watch.
##
##   take      at a vehicle's winch (a four-by-four's front bumper, a
##             rollback's deck), the hitch key takes the hook; the drum
##             free-spools as you walk (TowLine.carried), up to its cable
##             (CABLE: you're held at the end of it)
##   hook      by a vehicle's or a load's tow eye (Car.tow_points), or a
##             tree, a pole or a post in front of you, the hitch key hooks
##             on; with a snatch block (a Maple Tire item, and every
##             rollback carries one) the strap key runs it through the
##             block on what you're at and back to your truck's front: twice
##             the pull at half the speed (TowLine.return_local)
##   drop      anywhere else, the hitch key lets the hook go and the drum
##             takes the slack back in
##   remote    within REMOTE_RANGE of a winch that's hooked on, its keys
##             (winch in / out) work it from outside, on the cord
##
## What a winch can pull is its motor's (TowLine.max_force: it stalls past
## it), and your truck only stays put while its brakes and tyres hold it:
## a light truck pulling something heavy and dug in gets dragged toward it
## instead. Turn it to face the pull, put it on something firm, or use a
## block (the doubled pull's on what's stuck; your truck takes both legs).

## Metres of cable on each kind of winch.
const CABLE := 30.0
const ROLLBACK_CABLE := 30.0
## How close to the drum you take the hook, and to a tow eye or a tree you
## hook it on (m).
const TAKE_REACH := 2.2
const HOOK_REACH := 1.9
## How far from the winch the remote's cord reaches (m).
const REMOTE_RANGE := 10.0
## The hook in your hand, above your feet (m).
const HAND := Vector3(0.0, 1.0, 0.0)
const BLOCK_ITEM := "snatch_block"

## The winch the remote is on now, and how it's being worked (-1 out .. 1 in):
## Car and RollbackTool read it with nobody in the cab.
static var remote_car: Car = null
static var remote_lever := 0.0

var player: Node3D
## What you're carrying: the line out from a winch to your hand (null: nothing).
var line: TowLine = null
var _said_end := false


func _init(who: Node3D) -> void:
	player = who


## What the remote is doing to `car`'s winch (0 unless it's that one).
static func lever_for(car: Car) -> float:
	return remote_lever if remote_car == car else 0.0


## Every vehicle with a winch that's near, and where its drum is.
static func winch_point(car: Car) -> Vector3:
	if car.tool is RollbackTool:
		return (car.tool as RollbackTool).winch_point()
	return car.global_transform * (Car.tow_points(car)[0] + Vector3(0.0, 0.25, 0.0))


static func has_winch(car: Car) -> bool:
	return car.tool is RollbackTool or car.has_winch()


## The line now on `car`'s winch (null if none).
static func line_of(car: Car) -> TowLine:
	if car.tool is RollbackTool:
		return (car.tool as RollbackTool).line
	return car.tow_line if car.tow_line != null and car.tow_line.reel_speed > 0.0 else null


func carrying() -> bool:
	return line != null and is_instance_valid(line) and line.valid() and line.carried


## The winch whose hook you could take (in reach, nothing on it), or null.
func takeable(cars: Array) -> Car:
	if carrying():
		return null
	var best: Car = null
	var best_d := TAKE_REACH
	for c: Variant in cars:
		var car := c as Car
		if car == null or not is_instance_valid(car) or car.driver != null or not has_winch(car):
			continue
		if line_of(car) != null or (not (car.tool is RollbackTool) and car.tow_line != null):
			continue
		var d := winch_point(car).distance_to(player.global_position + HAND)
		if d < best_d:
			best_d = d
			best = car
	return best


## Takes the hook off `car`'s winch.
func take(car: Car) -> String:
	var wp := winch_point(car)
	var local := car.global_transform.affine_inverse() * wp
	var l := TowLine.make(car, local, player as CollisionObject3D, player.global_position + HAND)
	l.carried = true
	l.cable = ROLLBACK_CABLE if car.tool is RollbackTool else CABLE
	if car.tool is RollbackTool:
		l.max_force = RollbackTool.WINCH_FORCE
		l.reel_speed = RollbackTool.WINCH_SPEED
		l.payout_speed = RollbackTool.PAYOUT_SPEED
		(car.tool as RollbackTool).line = l
	else:
		l.max_force = Car.WINCH_FORCE
		l.reel_speed = Car.WINCH_SPEED
		l.payout_speed = 0.8
		car.tow_line = l
	line = l
	_said_end = false
	return "Hook in hand: walk it out (%d m of cable)" % int(l.cable)


## Each physics step: the hook stays in your hand, and the cable's end
## holds you. Returns a line for the HUD the first time you reach it.
func step() -> String:
	if not carrying():
		line = null
		return ""
	if player.get("vehicle") != null:
		drop()
		return "You left the hook on the ground"
	var a := line.a_point()
	var p := player.global_position + HAND
	var flat := Vector2(p.x - a.x, p.z - a.z)
	var reach := line.cable - 0.3
	if flat.length() > reach:
		# The end of the cable: you're held at it.
		var held := Vector2(a.x, a.z) + flat.normalized() * reach
		player.global_position = Vector3(held.x, player.global_position.y, held.y)
		if not _said_end:
			_said_end = true
			return "That's all the cable"
	elif flat.length() < reach - 1.0:
		_said_end = false
	return ""


## What's in reach to hook onto: {"body", "at" (world point), "name",
## "block" (a snatch block can go on it)} or {}.
func hook_target() -> Dictionary:
	if not carrying():
		return {}
	var p := player.global_position + HAND
	var best := {}
	var best_d := HOOK_REACH
	for n in player.get_tree().get_nodes_in_group("vehicles") + player.get_tree().get_nodes_in_group("cargo"):
		var b := n as RigidBody3D
		if b == null or b == line.car or Car.held(b) or (b is Car and (b as Car).driver != null):
			continue
		var pts := Car.tow_points(b)
		for i in pts.size():
			var at := b.global_transform * pts[i]
			var d := at.distance_to(p)
			if d < best_d:
				best_d = d
				var what := (b as Car).display_name() if b is Car else ((b as Cargo).display_name() if b is Cargo else "load")
				best = {"body": b, "at": at, "name": "the %s's %s tow eye" % [what, "front" if i == 0 else "back"], "block": true}
	if not best.is_empty():
		return best
	# A tree, a pole or a post just in front of you.
	var space := player.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.new()
	q.collision_mask = Layers.SOLID
	var fwd := -player.global_basis.z
	for k in 7:
		var dir := fwd.rotated(Vector3.UP, deg_to_rad(-45.0 + k * 15.0))
		q.from = p
		q.to = p + dir * HOOK_REACH
		var h := space.intersect_ray(q)
		if h.is_empty() or h["collider"] is RigidBody3D:
			continue
		var body := h["collider"] as CollisionObject3D
		if not body.has_meta("anchor_name"):
			body.set_meta("anchor_name", Car._anchor_name(body))
		var what := str(body.get_meta("anchor_name"))
		if what == "building":
			continue
		return {"body": body, "at": h["position"], "name": "the " + what, "block": false}
	return {}


## Hooks the hook on `t` (hook_target), straight or (`block`) through a
## snatch block back to the winch's own vehicle.
func hook(t: Dictionary, block := false) -> String:
	if not carrying() or t.is_empty():
		return ""
	var body: CollisionObject3D = t["body"]
	var at: Vector3 = t["at"]
	var l := line
	l.carried = false
	l.other = body
	l.b_local = body.global_transform.affine_inverse() * at
	var total := l.a_point().distance_to(at)
	if block:
		# Back to the truck's own front tow eye, beside the drum.
		var back := Car.tow_points(l.car)[0] + Vector3(0.45, 0.0, 0.0)
		l.return_local = back
		total += (l.car.global_transform * back).distance_to(at)
	if total > l.cable:
		l.carried = true
		l.other = player as CollisionObject3D
		l.b_local = HAND
		l.return_local = Vector3.INF
		return "Not enough cable for the block: get the truck closer"
	l.length = total + 0.2
	if body is Car and (body as Car).driver == null:
		(body as Car).free_rolling = true
	line = null
	return "Hooked %s" % ("through the snatch block on %s" % t["name"] if block else "on %s" % t["name"])


## Lets go of the hook: the drum takes the slack back in.
func drop() -> void:
	if line == null or not is_instance_valid(line):
		line = null
		return
	var car := line.car as Car
	if car != null and is_instance_valid(car):
		if car.tool is RollbackTool and (car.tool as RollbackTool).line == line:
			(car.tool as RollbackTool).line = null
		elif car.tow_line == line:
			car.tow_line = null
	line.queue_free()
	line = null


## You own a snatch block (Maple Tire), or the winch is a rollback's (the
## company keeps one in every truck).
func has_block() -> bool:
	if line != null and line.car is Car and (line.car as Car).tool is RollbackTool:
		return true
	var gs := player.get_tree().root.get_node_or_null("GameState")
	return gs != null and int(gs.call("item_count", BLOCK_ITEM)) > 0


## The remote: within reach of a winch that's hooked on (not carried), its
## keys work it. Call each frame on foot; returns the car it's working.
func remote(cars: Array) -> Car:
	remote_car = null
	remote_lever = 0.0
	if carrying() or player.get("vehicle") != null:
		return null
	var best_d := REMOTE_RANGE
	for c: Variant in cars:
		var car := c as Car
		if car == null or not is_instance_valid(car) or car.driver != null:
			continue
		var l := line_of(car)
		if l == null or l.carried:
			continue
		var d := winch_point(car).distance_to(player.global_position)
		if d < best_d:
			best_d = d
			remote_car = car
	if remote_car != null:
		remote_lever = 0.0 if GamePause.held() else Input.get_action_strength("aux_in") - Input.get_action_strength("aux_out")
	return remote_car


## A winch line hooked on something within reach of you (to take it off
## again), or null.
func hooked_near(cars: Array) -> TowLine:
	if carrying():
		return null
	var p := player.global_position + HAND
	for c: Variant in cars:
		var car := c as Car
		if car == null or not is_instance_valid(car):
			continue
		var l := line_of(car)
		if l != null and not l.carried and l.valid() and l.b_point().distance_to(p) < HOOK_REACH + 0.4:
			return l
	return null


## Takes the hook back off what it's on, into your hand.
func unhook(l: TowLine) -> String:
	var what := l.other_name()
	if l.other is Car and (l.other as Car).driver == null:
		(l.other as Car).free_rolling = false
	l.other = player as CollisionObject3D
	l.b_local = HAND
	l.return_local = Vector3.INF
	l.carried = true
	line = l
	_said_end = false
	return "Unhooked the %s: walk it back, or let go (the drum takes it in)" % what
