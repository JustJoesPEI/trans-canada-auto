extends SceneTree
## Pictures of the shops' boards (CounterBoard), Records and To Do on the
## phone, and the HUD's news sign, with the real items in them but without
## the town, so it takes seconds:
##
##   VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a -s "-screen 0 1920x1080x24" \
##       godot --rendering-driver vulkan --resolution 1600x900 --path . \
##       --script res://tools/board_shot.gd -- [--dir=/tmp/tca-shots] [--only=flyer,chest,...]
##
## Saves board_<name>.png. Groups: flyer, chest, machine, clipboard, desk,
## stall, vern, tenner, slips, phone, news. The save file is put back exactly as it was.

class FakePlayer extends Node3D:
	var marker: PaintMarker
	var body_paint: BodyPaint
	var vehicle: Car = null

const KIND := {"speed_traps": ["speed_trap", 90.0], "jumps": ["jump", 40.0], "street_runs": ["street_run", 95.0], "races": ["race", 190.0], "mud_runs": ["mud_run", 80.0]}

var _dir := "/tmp/tca-shots"
var _only: Array = []
var _saved := PackedByteArray()
var _had := false
var gs: Node
var eco: Economy
var hud: Hud


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--dir="):
			_dir = a.trim_prefix("--dir=")
		elif a.begins_with("--only="):
			_only = Array(a.trim_prefix("--only=").split(","))
	DirAccess.make_dir_recursive_absolute(_dir)
	_run.call_deferred()


func _want(group: String) -> bool:
	return _only.is_empty() or group in _only


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _shot(name: String) -> void:
	await _frames(5)
	root.get_texture().get_image().save_png(_dir.path_join("board_%s.png" % name))
	print("BOARD %s" % name)


func _run() -> void:
	for n in ["TitleMenu", "FieldNotes"]:
		var node := root.get_node_or_null(n)
		if node != null:
			node.set("_open", false) # (the phone stays shut while it's up)
			node.process_mode = Node.PROCESS_MODE_DISABLED
			for c in node.find_children("*", "CanvasLayer", true, false):
				(c as CanvasLayer).visible = false
			for c in node.find_children("*", "Control", true, false):
				(c as Control).visible = false
	gs = root.get_node("GameState")
	_had = FileAccess.file_exists("user://savegame.json")
	if _had:
		_saved = FileAccess.get_file_as_bytes("user://savegame.json")
	gs.call("reset_save")
	(gs.get_script() as GDScript).set("property_spaces", {"test_garage": 6, "queen_parkade": 3})
	gs.call("add_property", "test_garage")
	gs.call("add_money", 6140 - int(gs.get("money")))
	var back := CanvasLayer.new()
	back.layer = -10
	root.add_child(back)
	var pic := TextureRect.new()
	pic.texture = load("res://branding/loading/01.jpg")
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	pic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	back.add_child(pic)
	hud = Hud.new()
	root.add_child(hud)
	var who := FakePlayer.new()
	root.add_child(who)
	eco = Economy.new()
	eco.name = "Economy"
	eco.player = who
	eco.hud = hud
	root.add_child(eco)
	eco.owned_cars = OwnedCars.new()
	eco.add_child(eco.owned_cars)
	eco.owned_cars.setup(eco, who)
	eco.counters = Counters.new()
	eco.add_child(eco.counters)
	eco.counters.setup(who, hud)
	eco.jobs = Jobs.new()
	eco.add_child(eco.jobs)
	await _frames(3)
	var menu := eco.counters.menu

	if _want("flyer"):
		var stores := Stores.new()
		eco.add_child(stores)
		stores.setup(eco)
		stores.add_counters({"brand": Stores.MAPLE_TIRE, "door": Vector3.ZERO}, 1)
		gs.call("add_item", Stores.MAPLE_ITEM, 1240)
		gs.call("add_item", "lift_kit", 1)
		gs.call("add_money", -4300)
		eco.counters.open_card("maple_tire_1")
		menu._pick(1)
		await _shot("flyer")
		menu._choose()
		await _shot("flyer_bought")
		menu.close()
		gs.call("add_money", 6140 - int(gs.get("money")))
	if _want("chest"):
		var shop := CustomShop.new()
		eco.add_child(shop)
		shop.setup(eco)
		var car := Car.new()
		car.model_id = "civique"
		car.paint = Color("#4f6b2a")
		root.add_child(car)
		car.freeze = true
		await _frames(2)
		eco.owned_cars.adopt(car)
		who.vehicle = car
		who.vehicle = shop.fit(car, "stage1", 0)
		eco.counters.open_card(CustomShop.COUNTER_ID)
		menu._pick(1)
		await _shot("chest")
		for page: String in ["engine", "paint", "sell"]:
			shop.page = page
			menu.set_items(shop.items())
			menu._pick(menu.items.size() - 1 if page == "sell" else 2)
			await _shot("chest_" + page)
		menu.say("Stage 2: engine tune fitted. Power 118 → 140 hp, Weight 900 → 905 kg.")
		await _shot("chest_said")
		menu.close()
		who.vehicle = null
	if _want("machine"):
		var homes := Properties.new()
		eco.add_child(homes)
		homes.economy = eco
		eco.counters.add({"id": "pass", "title": "Queen Parkade", "subtitle": "Pay machine: monthly passes", "at": Vector3.ZERO, "look": "machine",
			"items": func() -> Array: return homes._desk_items("queen_parkade")})
		eco.counters.open_card("pass")
		await _shot("machine")
		menu._choose()
		menu._pick(1)
		await _shot("machine_owned")
		menu.say("Not enough money: that's $5,000, you have $1,140.")
		await _shot("machine_said")
		menu.close()
	if _want("clipboard"):
		var dl := DelayedLost.new()
		root.add_child(dl)
		dl.economy = eco
		dl.jobs = eco.jobs
		dl.counters = eco.counters
		dl._board = [
			{"kind": "tow", "title": "Civique off Grafton Street", "pay": 420, "estimate": 360.0, "truck": "rollback", "line": "It was parked there when I left it. Mostly.", "client": "Gallant"},
			{"kind": "tow", "title": "Bluenoser off the North River Road causeway", "pay": 1610, "estimate": 540.0, "truck": "hauler", "line": "I'd have moved it myself but it's not where I can see it, and I was told to stay with the sign until somebody came.", "client": "MacPhee"}]
		eco.counters.add({"id": "disp", "title": "Delayed & Lost dispatch", "subtitle": "Tows, supply drops and freight. Trucks lent.", "at": Vector3.ZERO, "look": "clipboard", "items": dl._dispatch_items})
		eco.counters.add({"id": "surp", "title": "Delayed & Lost Surplus", "subtitle": "Retired fleet. As described, mostly.", "at": Vector3.ZERO, "look": "clipboard", "items": dl._surplus_items})
		gs.set("jobs_done", {"spuddash": 3})
		eco.counters.open_card("disp")
		await _frames(1)
		for i in menu.items.size():
			if menu.items[i].has("job"):
				menu._pick(i)
				break
		await _shot("clipboard")
		menu.say("You're already on a job: Bricks to 11 Beach Street. Finish it or cancel it in the Jobs app on your phone first.")
		await _shot("clipboard_said")
		menu.close()
		eco.counters.open_card("surp")
		await _shot("surplus")
		menu.close()
	if _want("desk") or _want("stall"):
		var homes := Properties.new()
		eco.add_child(homes)
		homes.economy = eco
		homes.player = who
		(gs.get_script() as GDScript).set("property_spaces", {"test_garage": 6, "gamma_suite": 4, "queen_parkade": 3})
		gs.call("add_money", 41140 - int(gs.get("money")))
		eco.counters.add({"id": "desk", "title": "Gamma Prince Edward", "subtitle": "Front desk", "at": Vector3.ZERO, "look": "registration",
			"items": func() -> Array: return homes._desk_items("gamma_suite")})
		eco.counters.add({"id": "stall", "title": "Your spaces", "subtitle": "Queen Parkade", "at": Vector3.ZERO, "look": "stall",
			"items": func() -> Array: return homes._stall_items("queen_parkade")})
		eco.counters.add({"id": "stall4", "title": "Your spaces", "subtitle": "Suite at the Gamma Prince Edward", "at": Vector3.ZERO, "look": "stall",
			"items": func() -> Array: return homes._stall_items("gamma_suite")})
		eco.counters.open_card("desk")
		await _shot("desk")
		menu.say("Not enough money: that's $40,000, you have $1,140.")
		await _shot("desk_broke")
		menu._choose()
		await _shot("desk_bought")
		menu._pick(2)
		await _shot("desk_owned")
		menu.close()
		eco.counters.open_card("stall")
		await _shot("stall_reserved")
		menu.close()
		gs.call("add_property", "queen_parkade")
		for v: Array in [["civique", Color("#3f7d4a"), "queen_parkade"], ["bucko", Color("#b5482e"), "gamma_suite"], ["halfton", Color("#2c5a7a"), "gamma_suite"]]:
			var vid: String = gs.call("add_vehicle", v[0], v[1])
			gs.call("set_vehicle", vid, {"stored": v[2], "stall": Properties._free_stall(v[2])}, false)
		var car := Car.new()
		car.model_id = "civique"
		root.add_child(car)
		car.freeze = true
		await _frames(2)
		car.garage_id = gs.call("add_vehicle", "civique", Color.WHITE)
		who.vehicle = car
		eco.counters.open_card("stall")
		await _shot("stall_yours")
		menu.close()
		eco.counters.open_card("stall4")
		await _shot("stall_gamma")
		menu.close()
		car.garage_id = ""
		eco.counters.open_card("stall")
		await _shot("stall_not_yours")
		menu.close()
		who.vehicle = null
		car.queue_free()
	if _want("vern") or _want("tenner"):
		var load: Array = ChaseLines.LOADS
		var on := [true]
		var jobs := func() -> Array:
			var out: Array = []
			for i: int in [1, 0]:
				out.append({"id": "chase_%d" % i, "name": ChaseLines.TAKE % load[i][0], "short": load[i][0], "note": load[i][2], "price": 0, "pay": 840 - i * 130, "enabled": on[0], "why": ChaseLines.NEED_CAR})
			return out
		eco.counters.add({"id": "vern", "title": ChaseLines.CARD_TITLE, "subtitle": ChaseLines.CARD_SUB, "at": Vector3.ZERO, "look": "bag", "items": jobs})
		eco.counters.open_card("vern")
		await _shot("vern")
		on[0] = false
		menu.set_items(jobs.call())
		await _shot("vern_on_foot")
		menu.close()
		eco.counters.add({"id": "tenner", "title": GarageLines.CARD_TITLE, "subtitle": GarageLines.CARD_SUB, "at": Vector3.ZERO, "look": "business_card",
			"items": func() -> Array: return [{"id": "take", "name": GarageLines.TAKE, "note": GarageLines.TAKE_NOTE, "price": 0, "enabled": on[0], "why": GarageLines.NEED_CAR}]})
		eco.counters.open_card("tenner")
		await _shot("tenner_on_foot")
		on[0] = true
		menu.close()
		eco.counters.open_card("tenner")
		await _shot("tenner")
		menu.close()
	if _want("slips"):
		var acts := Activities.new()
		acts.add_to_group("activities")
		acts.economy = eco
		acts.spots.append({"id": "race_mt_edwards", "name": "The Mt Edwards Run", "kind": "race", "par": 190.0, "at": Vector3.ZERO})
		root.add_child(acts)
		var tale := Story.new()
		root.add_child(tale)
		var ms: Dictionary = gs.get("missions")
		ms["garage"] = {"passed": true}
		for i in StoryLines.STORY.size():
			var m: Dictionary = StoryLines.STORY[i]
			var vern := str(m["giver"]["name"]) == "Vern"
			for stage: String in ["offered", "back"]:
				if stage == "back" and i != 1 and i != 6:
					continue
				ms["story"] = {"index": i, "stage": stage, "count": 0, "level": 0}
				eco.counters.add({"id": "slip", "title": str(m["giver"]["name"]), "subtitle": str(m["title"]) if not vern else ChaseLines.CARD_SUB, "at": Vector3.ZERO, "look": "bag" if vern else "slip",
					"items": func() -> Array:
						var out := tale.items_for("vern" if vern else "")
						if vern:
							for n: int in [1, 2]:
								out.append({"id": "chase_%d" % n, "name": "", "short": ChaseLines.LOADS[n][0], "note": ChaseLines.LOADS[n][2], "price": 0, "pay": 700 + n * 70})
						return out})
				eco.counters.open_card("slip")
				await _shot("slip_%d_%s" % [i, stage])
				menu.close()
	if _want("phone"):
		var phone := Phone.find(self)
		var act := Activities.new()
		act.economy = eco
		var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/activities.json"))
		for list: String in KIND:
			for s: Dictionary in data[list]:
				act.spots.append({"id": str(s.get("id", s["name"])), "name": s["name"], "kind": KIND[list][0], "par": KIND[list][1], "at": Vector3.ZERO})
		root.add_child(act)
		act._add_app()
		var recs: Dictionary = gs.get("records")
		recs[act.spots[0]["id"]] = {"best": 71.0}
		recs[act.spots[1]["id"]] = {"best": 188.0}
		recs[act.spots[6]["id"]] = {"best": 33.4}
		recs[act.spots[9]["id"]] = {"best": 103.42}
		phone.open()
		phone.show_app("records")
		await _shot("records")
		for b in phone.find_children("*", "Button", true, false):
			if (b as Button).text.contains(str(act.spots[1]["name"])):
				(b as Button).pressed.emit()
		await _shot("records_open")
		phone._scroll.scroll_vertical = 9999
		await _shot("records_foot")
		var story := Story.new()
		root.add_child(story)
		phone.add_app("todo", "To Do", HudStyle.PLATE, story._build_app, Story.APP_LOOK)
		phone.show_app("todo")
		await _shot("todo_none")
		var m: Dictionary = gs.get("missions")
		m["garage"] = {"passed": true}
		m["story"] = {"index": 0, "stage": "on", "count": 1, "level": 0}
		phone.show_app("todo")
		await _shot("todo")
		m["story"] = {"index": 2, "stage": "offered", "count": 0, "level": 0}
		story._giver_at = Vector3.ZERO
		phone.show_app("todo")
		await _shot("todo_go")
		phone.show_app("")
		phone.close()
	if _want("news"):
		hud._street.text = "BELVEDERE AVENUE"
		hud._street_sign.visible = true
		for n: Array in [["arrived", "You've arrived", "11 Beach Street", false], ["money", "Not enough money", "Civique is $14,700; you have $1,840", true],
				["wanted", "", WantedHud.RISING[2], true], ["long", "The Wee-Woo Brigade hosed down your 1998 Civique DX", "It'll start now. They'd like that noted.", false]]:
			hud.show_title(n[1], n[2], n[3])
			hud._news_out = 1.0
			await _shot("news_" + str(n[0]))
	if _had:
		var f := FileAccess.open("user://savegame.json", FileAccess.WRITE)
		f.store_buffer(_saved)
		f.close()
	else:
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://savegame.json"))
	quit()
