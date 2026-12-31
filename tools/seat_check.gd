extends SceneTree
## Getting into a car the ways a player can, in the real game (main.tscn):
## Interact at the driver's door; at the passenger's door with nobody
## driving (in that way and over the console to drive); switching seats
## both ways (climbing across); and out again.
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
	print("SEATS ", "FAIL" if _fail else "ok")
	quit(1 if _fail else 0)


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
