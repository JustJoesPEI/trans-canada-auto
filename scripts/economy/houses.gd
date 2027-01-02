class_name Houses
extends Node
## Buying a real house (docs/persistent_town.md, "Houses"): the ones for
## sale have a lawn sign out front, and the sign's a counter; the one you
## own has your name by the door, and the door's a counter (make it home,
## change clothes, sell it back). The Listings app on the phone has them
## all, with a waypoint to each.
##
## Online, the server decides (OnlineHouses: asks "house_buy" and
## "house_sell", and tells everyone Online.town_houses and town_listed);
## alone, the same rules are worked out here, with nobody else buying.
##
##   Houses.find(tree)
##   owned() -> k -> {o, n, since}   listed() -> k -> {price, tax}
##   mine() -> k of your house, or ""
##   spawn_xform(w, k)               standing in the driveway

const AGENCY := "Over Asking Realty"
## m: signs and name plates are put up this close, and taken down past HIDE.
const SHOW := 150.0
const HIDE := 190.0
## m: a sign's counter this close (a counter is a prompt, so only the near).
const COUNTER_NEAR := 40.0
## m from the driveway, in a car of yours: "Park it in the driveway".
const DRIVE_REACH := 9.0
const EVERY := 0.5
## m of lawn kept between a sign and the street's middle (the street, the
## sidewalk, the boulevard).
const FROM_STREET := 8.5

var economy: Economy
var world: WorldBuilder
var player: Node3D
var _t := 0.0
var _signs := {} ## k -> Node3D (a lawn sign or a name plate)
var _signs_of := {} ## k -> what it says, to know when to put it up again
var _counters := {} ## k -> counter id added
var _grid := {} ## Vector2i (100 m cells) -> [k...]
var _pending := "" ## a house asked for and not answered yet (online)
static var _board_mesh: BoxMesh
static var _post_mesh: BoxMesh
static var _arm_mesh: BoxMesh
static var _band_mesh: BoxMesh
static var _plate_mesh: BoxMesh


static func find(tree: SceneTree) -> Houses:
	return tree.get_first_node_in_group("houses") as Houses if tree != null else null


static func _gs() -> Node:
	return (Engine.get_main_loop() as SceneTree).root.get_node("GameState")


func _ready() -> void:
	add_to_group("houses")


func setup(e: Economy) -> void:
	economy = e
	world = e.world
	player = e.player
	for k: String in OnlineHouses.all():
		var h: Dictionary = OnlineHouses.all()[k]
		var cell := Vector2i(floori(float(h["x"]) / 100.0), floori(float(h["z"]) / 100.0))
		if not _grid.has(cell):
			_grid[cell] = []
		(_grid[cell] as Array).append(k)
	var net := OnlineState.net()
	if net != null:
		net.connect("houses_changed", _changed)
	_gs().connect("properties_changed", _changed)
	var phone := Phone.find(get_tree())
	if phone != null:
		phone.add_app("listings", "Listings", HudStyle.CLAY, _build_app, {"head": HudStyle.BARN, "page": HudStyle.PAPER})


## In the online game once it's switched on (OnlineFeatures "houses").
static func on() -> bool:
	return OnlineFeatures.on("houses")


# --- who owns what --------------------------------------------------------------------------

func owned() -> Dictionary:
	if OnlineState.online():
		return OnlineState.net().town_houses
	var k := mine()
	if k == "":
		return {}
	return {k: {"o": "", "n": _my_name(), "since": float(_gs().house.get("since", 0.0))}}


func listed() -> Dictionary:
	if OnlineState.online():
		return OnlineState.net().town_listed
	return OnlineHouses.listed_at(Time.get_unix_time_from_system(), owned(), {})


static func mine() -> String:
	var h: Dictionary = _gs().house
	var k := str(h.get("k", ""))
	return k if OnlineHouses.has(k) else ""


static func _my_name() -> String:
	var net := OnlineState.net()
	var n := str(net.get("my_name")) if net != null else ""
	return n if n != "" and n != "<null>" else "Home"


## The server's answer to a buy or a sale (OnlineAccount.told).
static func told(args: Dictionary) -> void:
	var me := find(Engine.get_main_loop() as SceneTree)
	if bool(args.get("ok", false)):
		if args.get("house") is Dictionary:
			_gs().set_house(args["house"])
		elif str(args.get("k", "x")) == "":
			_gs().set_house({})
	if me != null:
		me._answered(args)


func _answered(args: Dictionary) -> void:
	_pending = ""
	var k := str(args.get("k", ""))
	if not bool(args.get("ok", false)):
		_say("No sale", str(args.get("why", "")))
	elif k != "":
		_say(OnlineHouses.address(k), "It's yours. %s paid, and the agent's already gone." % CarModels.dollars(int(args.get("cost", 0))))
	else:
		_say("Sold", "%s back to %s for %s. They'll have it listed by supper." % [
			OnlineHouses.address(str(args.get("sold", ""))), AGENCY, CarModels.dollars(int(args.get("got", 0)))])
	_changed()


func _changed() -> void:
	_t = EVERY # (look again now)
	var phone := Phone.find(get_tree())
	if phone != null and phone.current_app() == "listings":
		phone.refresh()


# --- where things go ------------------------------------------------------------------------

## The way out from house `k`'s door to its street, and how far: [door,
## unit direction, distance].
static func _front(k: String) -> Array:
	var h: Dictionary = OnlineHouses.all()[k]
	var door := Vector2(float(h["door"][0]), float(h["door"][1]))
	var road := Vector2(float(h["road"][0]), float(h["road"][1]))
	var d := road - door
	return [door, d.normalized() if d.length() > 0.1 else Vector2(0, 1), d.length()]


## The lawn sign's spot: out front, short of the sidewalk.
static func sign_point(k: String) -> Vector2:
	var f := _front(k)
	return (f[0] as Vector2) + (f[1] as Vector2) * clampf(float(f[2]) - FROM_STREET, 2.5, 9.0)


## Standing in the driveway, facing the street: where you start with the
## house made home.
static func spawn_xform(w: WorldBuilder, k: String) -> Transform3D:
	var f := _front(k)
	var dir: Vector2 = f[1]
	var p: Vector2 = (f[0] as Vector2) + dir * clampf(float(f[2]) - FROM_STREET - 1.5, 1.5, 6.0)
	var y := w.terrain.h2(p) if w != null and w.terrain != null else 0.0
	return Transform3D(Basis(Vector3.UP, atan2(-dir.x, -dir.y)), Vector3(p.x, y + 0.9, p.y))


# --- the signs ------------------------------------------------------------------------------

func _process(delta: float) -> void:
	_t += delta
	if _t < EVERY or player == null or not player.is_inside_tree():
		return
	_t = 0.0
	var here := Vector2(player.global_position.x, player.global_position.z)
	var want := {} # k -> what it says
	if on():
		var own := owned()
		var sale := listed()
		var now := Time.get_unix_time_from_system()
		var c := Vector2i(floori(here.x / 100.0), floori(here.y / 100.0))
		for dx in range(-2, 3):
			for dz in range(-2, 3):
				for k: String in _grid.get(c + Vector2i(dx, dz), []):
					var at := sign_point(k)
					var d := at.distance_to(here)
					if d > (HIDE if _signs.has(k) else SHOW):
						continue
					if sale.has(k):
						want[k] = "tax" if bool(sale[k].get("tax", false)) else "sale"
					elif own.has(k):
						var o: Dictionary = own[k]
						want[k] = ("sold:" if now - float(o.get("since", 0.0)) < OnlineHouses.SOLD_SIGN else "plate:") + str(o.get("n", ""))
	for k: String in _signs.keys():
		if str(want.get(k, "")) != str(_signs_of.get(k, "")):
			(_signs[k] as Node).queue_free()
			_signs.erase(k)
			_signs_of.erase(k)
	for k: String in want:
		if not _signs.has(k):
			_signs[k] = _make_sign(k, str(want[k]))
			_signs_of[k] = want[k]
	_update_counters(here, want)


## A lawn sign (for sale, a tax sale, sold with the new owner's name) or a
## name plate by the door, for house `k`.
func _make_sign(k: String, says: String) -> Node3D:
	_meshes()
	var mats := Materials.get_shared()
	var f := _front(k)
	var dir: Vector2 = f[1]
	var root := Node3D.new()
	root.name = "House_" + k
	add_child(root)
	var plate := says.begins_with("plate:")
	var at := (f[0] as Vector2) + dir * 0.6 if plate else sign_point(k)
	var y := world.terrain.h2(at) if world != null and world.terrain != null else 0.0
	root.position = Vector3(at.x, y, at.y)
	# Facing the street.
	root.rotation.y = StreetProps.yaw_facing(dir)
	if plate:
		# A name on a board on a short post by the door, where the old wall
		# mailboxes are.
		var post := _part(root, _post_mesh, mats.plain(Color("#f4f1ea")), Vector3(0, 0.55, 0))
		post.scale = Vector3(1, 0.5, 1)
		var board := _part(root, _plate_mesh, mats.plain(Color("#24313b")), Vector3(0, 1.15, 0.03))
		WorldLod.limit(board, 0.4)
		_words(root, str(says.trim_prefix("plate:")), Vector3(0, 1.15, 0.055), 0.0045, Color("#f2ead2"), 0.5)
		return root
	var red := Color("#b5482e")
	var white := Color("#f4f1ea")
	_part(root, _post_mesh, mats.plain(white), Vector3(-0.55, 0.75, 0))
	_part(root, _arm_mesh, mats.plain(white), Vector3(0.0, 1.42, 0))
	var sold := says.begins_with("sold:")
	var tax := says == "tax"
	var colour := red if not tax else Color("#24313b")
	# The board hung from the arm: the agency on a white band along the top.
	var board := _part(root, _board_mesh, mats.plain(colour), Vector3(0.05, 0.98, 0))
	WorldLod.limit(board, 0.8)
	var band := _part(root, _band_mesh, mats.plain(white), Vector3(0.05, 1.295, 0))
	WorldLod.limit(band, 0.8)
	var price := OnlineHouses.price(k)
	var l: Dictionary = listed().get(k, {})
	if not l.is_empty():
		price = int(l["price"])
	var head := "SOLD" if sold else ("TAX SALE" if tax else "FOR SALE")
	var sub := str(says.trim_prefix("sold:")).to_upper() if sold else CarModels.dollars(price)
	var face := 0.045
	_words(root, AGENCY.to_upper(), Vector3(0.05, 1.295, face), 0.0016, colour, 0.6)
	_words(root, head, Vector3(0.05, 1.06, face), 0.0056, white, 0.9, true)
	_words(root, sub, Vector3(0.05, 0.84, face), 0.0034 if sold else 0.004, Color("#f2d27a") if not sold else white, 0.7)
	return root


func _part(root: Node3D, mesh: Mesh, mat: Material, at: Vector3) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = mat
	m.position = at
	WorldLod.limit(m, 0.8)
	root.add_child(m)
	return m


func _words(root: Node3D, text: String, at: Vector3, px: float, colour: Color, lod: float, heading := false) -> void:
	var label := Label3D.new()
	label.text = text
	label.font = load(HudStyle.HEADING_FONT if heading else HudStyle.BODY_FONT) as Font
	label.font_size = 64
	label.pixel_size = px
	label.outline_size = 0
	label.modulate = colour
	label.double_sided = false
	label.position = at
	label.alpha_cut = Label3D.ALPHA_CUT_OPAQUE_PREPASS
	# Each Label3D is its own draw call: only where it can be read.
	WorldLod.limit(label, lod)
	root.add_child(label)


static func _meshes() -> void:
	if _board_mesh != null:
		return
	_board_mesh = BoxMesh.new()
	_board_mesh.size = Vector3(0.95, 0.5, 0.04)
	_band_mesh = BoxMesh.new()
	_band_mesh.size = Vector3(0.95, 0.13, 0.04)
	_post_mesh = BoxMesh.new()
	_post_mesh.size = Vector3(0.08, 1.5, 0.08)
	_arm_mesh = BoxMesh.new()
	_arm_mesh.size = Vector3(1.2, 0.07, 0.07)
	_plate_mesh = BoxMesh.new()
	_plate_mesh.size = Vector3(0.62, 0.2, 0.03)


# --- the counters ---------------------------------------------------------------------------

## A counter at each near sign (buy it) and at your own door.
func _update_counters(here: Vector2, signs: Dictionary) -> void:
	var want := {}
	var k_mine := mine()
	for k: String in signs:
		if str(signs[k]) in ["sale", "tax"] and sign_point(k).distance_to(here) < COUNTER_NEAR:
			want[k] = "sale"
	if on() and k_mine != "" and (_front(k_mine)[0] as Vector2).distance_to(here) < COUNTER_NEAR:
		want[k_mine] = "door"
	var drive := OnlineHouses.drive(k_mine)
	if on() and not drive.is_empty() and Vector2(float(drive[0][0]), float(drive[0][1])).distance_to(here) < COUNTER_NEAR:
		want["drive_" + k_mine] = "drive"
	for k: String in _counters.keys():
		if str(want.get(k, "")) != str(_counters[k]):
			economy.counters.remove("house_" + k)
			_counters.erase(k)
	for k: String in want:
		if _counters.has(k):
			continue
		_counters[k] = want[k]
		if want[k] == "drive":
			var sp: Array = OnlineHouses.drive(k_mine)[0]
			economy.counters.add({"id": "house_" + k, "title": "Your driveway", "subtitle": OnlineHouses.address(k_mine),
				"at": Vector3(float(sp[0]), world.terrain.h2(Vector2(float(sp[0]), float(sp[1]))), float(sp[1])),
				"reach": DRIVE_REACH, "on_foot": false, "in_car": true, "kind": "",
				"prompt": "Park it in the driveway", "look": "stall", "items": func() -> Array: return _drive_items(k_mine)})
			continue
		var h: Dictionary = OnlineHouses.all()[k]
		if want[k] == "sale":
			var at := sign_point(k)
			economy.counters.add({"id": "house_" + k, "title": OnlineHouses.address(k),
				"subtitle": "%s  ·  %s" % [AGENCY, h["hood"]], "at": Vector3(at.x, world.terrain.h2(at), at.y), "reach": 2.5,
				"kind": "", "prompt": "For sale: %s" % OnlineHouses.address(k), "look": "flyer",
				"items": func() -> Array: return _sale_items(k)})
		else:
			var f := _front(k)
			var door: Vector2 = (f[0] as Vector2) + (f[1] as Vector2) * 0.8
			economy.counters.add({"id": "house_" + k, "title": OnlineHouses.address(k), "subtitle": "Yours",
				"at": Vector3(door.x, world.terrain.h2(door), door.y), "reach": 2.5, "kind": "",
				"prompt": "Front door", "look": "registration",
				"items": func() -> Array: return _door_items(k)})


# --- the driveway ----------------------------------------------------------------------------

## House `k`'s driveway spots as cars stand in them.
func drive_xforms(k: String) -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	for sp: Array in OnlineHouses.drive(k):
		var q := Vector2(float(sp[0]), float(sp[1]))
		var y := world.terrain.h2(q)
		if player != null and player.is_inside_tree():
			var ray := PhysicsRayQueryParameters3D.create(Vector3(q.x, y + 6.0, q.y), Vector3(q.x, y - 4.0, q.y), Layers.GROUND)
			var hit := player.get_world_3d().direct_space_state.intersect_ray(ray)
			if not hit.is_empty():
				y = float(hit["position"].y)
		out.append(Transform3D(Basis(Vector3.UP, float(sp[2])), Vector3(q.x, y + 0.4, q.y)))
	return out


## The first driveway spot of house `k` nothing's parked in (but `but`),
## or -1.
func free_spot(k: String, but: Car = null) -> int:
	var spots := drive_xforms(k)
	for i in spots.size():
		var taken := false
		for c: Car in Car.all:
			if c != but and is_instance_valid(c) and c.global_position.distance_to(spots[i].origin) < 2.5:
				taken = true
				break
		if not taken:
			return i
	return -1


func _drive_items(k: String) -> Array:
	var car: Car = player.get("vehicle") as Car
	var n := OnlineHouses.drive(k).size()
	var why := ""
	if car == null or car.garage_id == "" or _gs().vehicle(car.garage_id).is_empty():
		why = "Only a car you own."
	elif free_spot(k, car) < 0:
		why = "The driveway's full. The street's right there."
	return [{"id": "park", "name": "Park it in the driveway", "price": 0, "enabled": why == "", "why": why,
		"note": "Room for %s. Nobody tows you off your own driveway" % ("one" if n == 1 else "two"),
		"action": func(_it: Dictionary) -> String:
			economy.counters.menu.close()
			park(car, k)
			return ""}]


## Parks owned car `car` in house `k`'s first free driveway spot, getting
## you out of it. False if there's no room.
func park(car: Car, k: String) -> bool:
	var i := free_spot(k, car)
	if i < 0 or car == null or car.garage_id == "":
		return false
	var props := Properties.find(get_tree())
	if player.get("vehicle") == car and props != null:
		props.call("_get_out")
	var car2 := economy.owned_cars.spawn(car.garage_id, drive_xforms(k)[i])
	if car2 != null:
		economy.owned_cars.call("_save_spot", car2, true)
	_say("In the driveway", "Your %s is home. Nobody tows you off your own driveway." % CarModels.year_name(car.model_id))
	return true


## Whether `p` is in the driveway of your house.
static func in_my_driveway(p: Vector3) -> bool:
	return OnlineHouses.in_driveway({"house": _gs().house}, {"x": p.x, "z": p.z})


## What the size of house `k` is, in a line.
static func describe(k: String) -> String:
	var h: Dictionary = OnlineHouses.all()[k]
	var floors := float(h.get("floors", 1.0))
	var storeys := "bungalow" if floors <= 1.0 else ("storey and a half" if floors < 2.0 else "%d storeys" % int(floors))
	var n := OnlineHouses.drive(k).size()
	var parking := "street parking" if n == 0 else ("a driveway" if n == 1 else "a driveway for two")
	return "%s, %s, about %d m² of floor, %s" % [h["hood"], storeys, int(roundf(float(h["area"]) * floors / 5.0) * 5.0), parking]


func _sale_items(k: String) -> Array:
	var l: Dictionary = listed().get(k, {})
	if l.is_empty():
		return [{"id": "gone", "name": "Off the market", "price": 0, "enabled": false, "why": "Somebody beat you to it."}]
	var cost := int(l["price"])
	var note := describe(k)
	if bool(l.get("tax", false)):
		note += ". A tax sale: the last owner stopped coming round"
	var why := ""
	if mine() != "":
		why = "One house each. You'd have to sell %s first." % OnlineHouses.address(mine())
	elif _pending != "":
		why = "The offer's in. Waiting on the lawyer."
	var online := OnlineState.online()
	var it := {"id": "buy", "name": "Buy it", "note": note, "price": 0 if online else cost, "price_text": CarModels.dollars(cost),
		"enabled": why == "", "why": why, "action": func(_it: Dictionary) -> String: return _buy(k, cost)}
	if online:
		it["price_text"] = CarModels.dollars(cost)
		if int(_gs().money) < cost and why == "":
			it["enabled"] = false
			it["why"] = "Short. The bank won't look at you without a job on paper."
	else:
		it.erase("price_text")
	return [it]


func _buy(k: String, cost: int) -> String:
	if OnlineState.online():
		_pending = k
		OnlineState.net().call("ask", "house_buy", {"k": k})
		return "The offer's in."
	# (Alone: the price is taken by the counter already.)
	_gs().set_house({"k": k, "paid": cost, "since": Time.get_unix_time_from_system()})
	_changed()
	return "It's yours. The agent's already gone."


func _door_items(k: String) -> Array:
	var items: Array = []
	if str(_gs().home) == "house":
		items.append({"id": "home", "name": "This is home", "note": "You start the game in the driveway", "price": 0,
			"enabled": false, "why": "It's already home."})
	else:
		items.append({"id": "home", "name": "Make it home", "note": "Start the game in the driveway", "price": 0,
			"action": func(_it: Dictionary) -> String:
				_gs().set_home("house")
				return "Home is %s now." % OnlineHouses.address(k)})
	items.append({"id": "clothes", "name": "Change clothes", "note": "The closet upstairs", "price": 0,
		"action": func(_it: Dictionary) -> String:
			economy.counters.menu.close()
			var props := Properties.find(get_tree())
			if props != null:
				props.call_deferred("_open_wardrobe")
			return ""})
	var paid := int(_gs().house.get("paid", OnlineHouses.price(k)))
	var back := int(roundf(paid * OnlineHouses.SELL_BACK / 1000.0)) * 1000
	items.append({"id": "sell", "name": "Sell it back", "note": "%s takes it off your hands" % AGENCY, "price": 0,
		"price_text": "+" + CarModels.dollars(back),
		"action": func(_it: Dictionary) -> String: return _sell(k, back)})
	return items


func _sell(k: String, back: int) -> String:
	economy.counters.menu.close()
	if OnlineState.online():
		OnlineState.net().call("ask", "house_sell", {})
		return ""
	_gs().set_house({})
	_gs().add_money(back, "", "sold:house")
	_answered({"ok": true, "k": "", "sold": k, "got": back})
	return ""


func _say(title: String, sub: String) -> void:
	var hud := economy.hud if economy != null else null
	if hud != null and hud.has_method("show_title"):
		hud.call("show_title", title, sub, false)


# --- the phone ------------------------------------------------------------------------------

func _build_app(box: VBoxContainer) -> void:
	var phone := Phone.find(get_tree())
	var k_mine := mine()
	if k_mine != "":
		var s := PhoneKit.sheet(phone)
		box.add_child(s["panel"])
		var col: VBoxContainer = s["col"]
		col.add_child(PhoneKit.words(phone, "YOURS", 12, HudStyle.BARN))
		col.add_child(PhoneKit.words(phone, OnlineHouses.address(k_mine), 26, HudStyle.INK, HudStyle.heading_font()))
		col.add_child(PhoneKit.words(phone, describe(k_mine), 13, HudStyle.INK_DIM))
		var row := PhoneKit.flow(phone)
		col.add_child(row)
		var f := _front(k_mine)
		row.add_child(PhoneKit.button(phone, "Waypoint", _waypoint.bind(phone, f[0], OnlineHouses.address(k_mine))))
	var sale := listed()
	var keys: Array = sale.keys()
	keys.sort_custom(func(a: String, b: String) -> bool: return int(sale[a]["price"]) < int(sale[b]["price"]))
	var head := PhoneKit.words(phone, "%d FOR SALE THIS WEEK  ·  %s" % [keys.size(), AGENCY.to_upper()], 12, HudStyle.INK_DIM)
	box.add_child(head)
	for k: String in keys:
		var s := PhoneKit.sheet(phone)
		box.add_child(s["panel"])
		var col: VBoxContainer = s["col"]
		var tax := bool(sale[k].get("tax", false))
		col.add_child(PhoneKit.pair(PhoneKit.words(phone, OnlineHouses.address(k), 20, HudStyle.INK, HudStyle.heading_font()),
			PhoneKit.words(phone, CarModels.dollars(int(sale[k]["price"])), 20, HudStyle.CLAY, HudStyle.heading_font())))
		col.add_child(PhoneKit.words(phone, ("TAX SALE  ·  " if tax else "") + describe(k), 13, HudStyle.INK_DIM))
		var row := PhoneKit.flow(phone)
		col.add_child(row)
		var at := sign_point(k)
		row.add_child(PhoneKit.button(phone, "Waypoint", _waypoint.bind(phone, Vector3(at.x, 0.0, at.y), OnlineHouses.address(k))))
	box.add_child(PhoneKit.words(phone, "New listings every week. Offers reviewed Tuesday. Bring more.", 13, HudStyle.INK_DIM))


func _waypoint(phone: Phone, at: Variant, name: String) -> void:
	var p: Vector3 = Vector3(at.x, 0.0, at.y) if at is Vector2 else at
	if world != null and world.terrain != null:
		p.y = world.terrain.h2(Vector2(p.x, p.z))
	var gps := Gps.find(get_tree())
	if gps != null:
		gps.set_waypoint(p, name, "route")
	phone.refresh()
