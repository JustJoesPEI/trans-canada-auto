extends SceneTree
## Checks the houses in the game (Houses; docs/persistent_town.md,
## "Houses"), playing alone, in the real town:
##
##   godot --headless --fixed-fps 60 --path . --script res://tools/houses_check.gd
##
##   list     the houses and this week's listings (OnlineHouses)
##   sign     walking up to a listed house: its lawn sign, and the sign's card
##   buy      buying it from the sign: the money, yours, the sign gone, your
##            name by the door, the door's card
##   home     made home: you start in the driveway
##   drive    the driveway: more room for cars, and parking a car of yours
##            in it from the driver's seat
##   one      a second house refused (one each)
##   app      the Listings app lists the week's houses, and yours
##   sell     sold back: the money, and it's on the market again
##
## Through a real server: online_play_check.gd -- --only=houses.

var _fail := false
var _gs: Node
var _main: Node
var _world: WorldBuilder
var _player: Node3D
var _eco: Economy


func _initialize() -> void:
	_run.call_deferred()


func _check(name: String, ok: bool, detail: String) -> void:
	print("HOUSE %-7s %s  %s" % [name, "ok  " if ok else "FAIL", detail])
	if not ok:
		_fail = true


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _run() -> void:
	_gs = root.get_node("GameState")
	TrafficManager.autostart = false
	PedestrianManager.autostart = false
	_main = load("res://scenes/main.tscn").instantiate()
	root.add_child(_main)
	current_scene = _main
	await process_frame
	_world = _main.get_node("World")
	if not _world.is_built:
		await _world.built
	await _frames(30)
	_player = _main.get("player")
	_eco = Economy.find(self)
	_gs.reset_save()
	var houses := Houses.find(self)

	var listed := houses.listed()
	_check("list", OnlineHouses.all().size() > 900 and listed.size() == OnlineHouses.LISTED and houses.owned().is_empty(),
		"%d houses, %d for sale this week" % [OnlineHouses.all().size(), listed.size()])

	# The cheapest listed one.
	var keys: Array = listed.keys().filter(func(x: String) -> bool: return not OnlineHouses.drive(x).is_empty())
	keys.sort_custom(func(a: String, b: String) -> bool: return int(listed[a]["price"]) < int(listed[b]["price"]))
	var k := str(keys[0])
	var cost := int(listed[k]["price"])
	var at := Houses.sign_point(k)
	_put(Vector3(at.x, _world.terrain.h2(at), at.y) + Vector3(1.0, 0, 1.0))
	await _frames(40)
	var sign: Node3D = houses.get("_signs").get(k)
	var card_id := "house_" + k
	var counters: Dictionary = _eco.counters.get("_counters")
	_check("sign", sign != null and counters.has(card_id) and str(houses.get("_signs_of")[k]) == "sale",
		"%s for %s: %s, %s" % [OnlineHouses.address(k), CarModels.dollars(cost), "a sign up" if sign != null else "NO SIGN", "a card" if counters.has(card_id) else "NO CARD"])

	_gs.add_money(cost + 5000)
	var spaces: int = _gs.storage_spaces()
	var money: int = _gs.money
	_choose(card_id, "buy")
	await _frames(40)
	var plate: String = str(houses.get("_signs_of").get(k, ""))
	counters = _eco.counters.get("_counters")
	var door_items: Array = houses.call("_door_items", k)
	_check("buy", Houses.mine() == k and _gs.money == money - cost and plate.begins_with("sold:") and counters.has(card_id)
		and door_items.size() == 3,
		"paid %s; yours %s; the sign says %s; the door's card has %d" % [CarModels.dollars(money - _gs.money), Houses.mine() == k, plate, door_items.size()])

	_gs.set_home("house")
	var spawn := Properties.home_spawn(_world)
	var front: Array = Houses._front(k)
	var d: float = (Vector2(spawn["xform"].origin.x, spawn["xform"].origin.z) - (front[0] as Vector2)).length() if not spawn.is_empty() else -1.0
	_check("home", not spawn.is_empty() and d > 1.0 and d < 7.0 and _world.get_spawn().origin.distance_to(spawn["xform"].origin) < 0.1,
		"you start %.1f m out from the door" % d)

	# A car of ours, driven up to the driveway and parked in it.
	var car := Car.new()
	car.model_id = "civique"
	_main.add_child(car)
	(_main.get("cars") as Array).append(car)
	var vid := _eco.owned_cars.adopt(car, 0)
	var drive_at: Transform3D = houses.drive_xforms(k)[0]
	var road: Vector2 = front[0] as Vector2 + (front[1] as Vector2) * float(front[2])
	car.global_position = Vector3(road.x, _world.terrain.h2(road) + 1.0, road.y)
	car.reset_physics_interpolation()
	_main.call("seat_player", car)
	_put_car_near(car, drive_at.origin + drive_at.basis.z * 6.0)
	await _frames(40)
	counters = _eco.counters.get("_counters")
	var drive_card := "house_drive_" + k
	var offered := counters.has(drive_card)
	if offered:
		_choose(drive_card, "park")
	await _frames(60)
	var where: String = Properties.find(self).where_text(vid)
	_check("drive", _gs.storage_spaces() == spaces + OnlineHouses.drive(k).size() and offered and _player.get("vehicle") == null
		and car.global_position.distance_to(drive_at.origin) < 1.0 and where.begins_with("In your driveway"),
		"%d more spaces; the card %s; the car %.1f m from the spot, \"%s\"" % [_gs.storage_spaces() - spaces, "offered" if offered else "NOT OFFERED",
			car.global_position.distance_to(drive_at.origin), where])

	var other := str(keys[1])
	var items: Array = houses.call("_sale_items", other)
	_check("one", not bool(items[0].get("enabled", true)), "a second: %s" % str(items[0].get("why", "ALLOWED")))

	var phone := Phone.find(self)
	phone.open()
	phone.show_app("listings")
	await _frames(3)
	var shown := phone.current_app() == "listings"
	var text := _all_text(phone)
	phone.close()
	_check("app", shown and text.contains(OnlineHouses.address(k)) and text.contains(OnlineHouses.address(other)) and text.contains("YOURS"),
		"open %s; yours and the others on it" % shown)

	money = _gs.money
	_choose(card_id, "sell")
	await _frames(40)
	var back: int = _gs.money - money
	_check("sell", Houses.mine() == "" and back == int(roundf(cost * OnlineHouses.SELL_BACK / 1000.0)) * 1000 and _gs.home != "house",
		"sold back for %s; home %s" % [CarModels.dollars(back), "\"%s\"" % _gs.home])
	_gs.reset_save() # (nothing of the check's left in this computer's save)
	print("HOUSE %s" % ("FAILED" if _fail else "all ok"))
	quit(1 if _fail else 0)


func _put(p: Vector3) -> void:
	_player.global_position = p + Vector3.UP
	if _player is CharacterBody3D:
		(_player as CharacterBody3D).velocity = Vector3.ZERO


func _put_car_near(car: Car, at: Vector3) -> void:
	car.resting = false
	car.freeze = false
	car.global_position = Vector3(at.x, _world.terrain.h2(Vector2(at.x, at.z)) + 0.8, at.z)
	car.linear_velocity = Vector3.ZERO
	car.reset_physics_interpolation()


func _choose(counter: String, item_id: String) -> void:
	var c := _eco.counters
	c.open_card(counter)
	for it: Dictionary in c.menu.items:
		if str(it.get("id", "")) == item_id:
			c.call("_on_chosen", counter, it)
			break
	c.menu.close()


func _all_text(n: Node) -> String:
	var out := ""
	if n is Label:
		out += (n as Label).text + "\n"
	elif n is RichTextLabel:
		out += (n as RichTextLabel).get_parsed_text() + "\n"
	for c in n.get_children():
		out += _all_text(c)
	return out
