extends SceneTree
## Getting into a car the ways a player can, in the real game (main.tscn):
## Interact at the driver's door; at the passenger's door with nobody
## driving (in that way and over the console to drive); switching seats
## both ways (climbing across); and out again. Then a car parked on the
## street, at its passenger's door (the sidewalk side): in that way and
## over, never walking through the car to the driver's door.
##
##   godot --headless --fixed-fps 60 --path . --script res://tools/seat_check.gd
##
## Each step says where the player ended up (which seat, sat still, the
## car's controls given back) and fails if it isn't where it should be.

var _main: Node
var _fail := false


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	TrafficManager.autostart = false
	PedestrianManager.autostart = false
	_main = load("res://scenes/main.tscn").instantiate()
	root.add_child(_main)
	current_scene = _main
	await process_frame
	var world: Node = _main.get_node("World")
	if not world.is_built:
		await world.built
	var player := _main.get_node("Player") as PlayerController
	for i in 120:
		await physics_frame
	# A car beside the player, facing the way they do.
	var car := Car.new()
	car.model_id = "civique"
	car.paint = Color(0.2, 0.5, 0.45)
	car.owner_id = "local"
	_main.add_child(car)
	var at := player.global_position + player.global_basis * Vector3(3.5, 0.0, 0.0)
	car.global_transform = Transform3D(player.global_basis, at + Vector3.UP * 0.5)
	car.reset_physics_interpolation()
	(_main.get("cars") as Array).append(car)
	for i in 90:
		await physics_frame

	await _get_in(player, car, car.door_point(), "driver's door", false)
	await _get_out(player, car)
	await _get_in(player, car, PassengerSeat.door_point(car), "passenger's door, nobody driving", false)
	# Switching seats: across to the passenger's, and back.
	for want_passenger: bool in [true, false]:
		_main.call("_switch_seat")
		var crossed := player.model.climbing()
		await _settle(player)
		_check("switch to the %s seat: climbed across %s" % ["passenger's" if want_passenger else "driver's", crossed],
			crossed and player.passenger == want_passenger and _sat_still(player))
	await _get_out(player, car)
	await _parked_passenger_door(player)
	print("SEATS ", "FAIL" if _fail else "ok")
	quit(1 if _fail else 0)


## A Civique parked along the street (narrow enough that its driver's door
## is in reach from the passenger's), got into at its passenger's door: the
## body stays outside the car but for the front seats.
func _parked_passenger_door(player: PlayerController) -> void:
	var xf := Transform3D()
	var found := false
	for n: Node in get_nodes_in_group("parked_cars"):
		if found or str(n.get_meta("model_id", "")) != "civique" or bool(n.get_meta("for_sale", false)):
			continue
		for l: Variant in n.get_meta("xforms") as Array:
			if l != null:
				xf = (n as Node3D).global_transform * (l as Transform3D)
				found = true
				break
	if not found:
		_check("a Civique parked near the start", false)
		return
	var hit := {"model_id": "civique"}
	var shape: Dictionary = CarModels.get_model("civique")["shape"]
	var w := float(shape["width"]) * 0.5
	var door := xf * Vector3(w + 0.3, 0.0, float(shape["seat"][2]))
	player.place(Transform3D(xf.basis, door + Vector3.UP * 0.3))
	for i in 30:
		await physics_frame
	_interact()
	await physics_frame
	var car := player.vehicle
	var climbing := player.model.climbing()
	var through := 0
	for i in 400:
		await physics_frame
		await process_frame
		if car == null:
			break
		var hips := car.global_transform.affine_inverse() * (player.model.global_transform * player.model.skeleton.get_bone_global_pose(1).origin)
		# Inside the body, ahead of or behind the front seats, or in the
		# middle of the car at standing height (walked across it).
		if absf(hips.x) < w - 0.1 and absf(hips.z) < float(shape["length"]) * 0.5 and absf(hips.z - float(shape["seat"][2])) > 0.8 \
				or absf(hips.x) < w * 0.6 and hips.y > float(shape["seat"][1]) + 0.4:
			through += 1
		if not player.model.climbing() and i > 10:
			break
	_check("parked %s, in by the passenger's door: in the driver's seat %s, climbing %s, frames through the body %d" % [
		hit["model_id"], car != null and not player.passenger, climbing, through],
		car != null and not player.passenger and climbing and through == 0 and _sat_still(player))
	if car != null:
		await _get_out(player, car)


## Stand at `door` and press Interact.
func _get_in(player: PlayerController, car: Car, door: Vector3, how: String, want_passenger: bool) -> void:
	player.place(Transform3D(car.global_basis, door + Vector3.UP * 0.3))
	for i in 30:
		await physics_frame
	_interact()
	await physics_frame
	var climbing := player.model.climbing()
	var held := car.controls_held
	await _settle(player)
	_check("in by the %s: in %s, climbing %s, the car held while climbing %s, then given back %s" % [
		how, "the passenger's seat" if player.passenger else "the driver's seat", climbing, held, not car.controls_held],
		player.vehicle == car and player.passenger == want_passenger and climbing and held and not car.controls_held and _sat_still(player))


func _get_out(player: PlayerController, car: Car) -> void:
	_interact()
	await _settle(player)
	_check("out: on foot %s, standing %.1f m from the car" % [player.vehicle == null, player.global_position.distance_to(car.global_position)],
		player.vehicle == null and not player.model.climbing())


func _interact() -> void:
	var ev := InputEventAction.new()
	ev.action = "interact"
	ev.pressed = true
	_main.call("_unhandled_input", ev)


## Until the climb's over (at most 4 s), and a moment after.
func _settle(player: PlayerController) -> void:
	for i in 240:
		await physics_frame
		await process_frame
		if not player.model.climbing():
			break
	for i in 10:
		await process_frame


func _sat_still(player: PlayerController) -> bool:
	return not player.model.climbing() and player.model.transform.is_equal_approx(Transform3D.IDENTITY)


func _check(what: String, ok: bool) -> void:
	print("SEATS %s%s" % [what, "" if ok else "  <- FAIL"])
	_fail = _fail or not ok
