extends SceneTree
## Pictures of the interface over the real town, for checking a change to
## how it looks (HudStyle and the screens that use it): the HUD on foot and
## with a waypoint set and the wanted level up, the phone's home screen and
## apps, the town map, the vehicle wheel, the paint meter, the title menu
## and its pages (Settings, Controls, Credits), the boxes it asks with, the
## character creator, and the jail page. The town loads once (a few minutes
## drawing in software), then each picture takes a few seconds.
##
##   VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a -s "-screen 0 1920x1080x24" \
##       godot --rendering-driver vulkan --resolution 1920x1080 --path . \
##       --script res://tools/ui_shot.gd -- [--dir=/tmp/tca-shots] [--only=hud,phone,...]
##
## Saves ui_<name>.png in --dir (default TCA_SHOT_DIR, else /tmp/tca-shots).
## In software each frame takes seconds at 1920 x 1080: `--graphics=low`
## (Graphics) makes it a little quicker.
## --only takes the groups: hud, phone, map, wheel, menu, online, creator, jail.

var _dir := "/tmp/tca-shots"
var _only: Array = []
var _main: Node
var _hud: Hud
var _menu: Node


func _initialize() -> void:
	if OS.get_environment("TCA_SHOT_DIR") != "":
		_dir = OS.get_environment("TCA_SHOT_DIR")
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--dir="):
			_dir = a.trim_prefix("--dir=")
		elif a.begins_with("--only="):
			_only = Array(a.trim_prefix("--only=").split(","))
	DirAccess.make_dir_recursive_absolute(_dir)
	_run.call_deferred()


func _want(group: String) -> bool:
	return _only.is_empty() or _only.has(group)


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _shot(name: String, frames := 4) -> void:
	await _frames(frames)
	var path := _dir.path_join("ui_%s.png" % name)
	root.get_texture().get_image().save_png(path)
	print("UI shot %s" % path)


func _run() -> void:
	_menu = root.get_node_or_null("TitleMenu")
	if _menu != null:
		_menu.set("_open", false)
		_menu.set("_started", true)
		(_menu.get("_layer") as CanvasLayer).visible = false
		(_menu.get("_loading") as Control).visible = false
	var notes := root.get_node_or_null("FieldNotes")
	if notes != null:
		notes.process_mode = Node.PROCESS_MODE_DISABLED
	_main = load("res://scenes/main.tscn").instantiate()
	root.add_child(_main)
	current_scene = _main
	await process_frame
	var world := _main.get_node("World")
	if not world.is_built:
		await world.built
	await _frames(30)
	var player := _main.get_node("Player") as Node3D
	# This skips the title, which holds the player till the ground under
	# them is solid: so they may have dropped through it meanwhile. Put
	# them back on the start spot and let them land.
	player.call("place", world.call("get_spawn"))
	var land := 0
	while land < 180 and not (player as CharacterBody3D).is_on_floor():
		await physics_frame
		land += 1
	# Held still, so the game doesn't set the HUD back each frame.
	player.process_mode = Node.PROCESS_MODE_DISABLED
	_hud = get_first_node_in_group("hud") as Hud

	if _want("hud"):
		_hud.set_prompt("E", "Get in")
		_hud.show_title("You've arrived", "Victoria Row")
		await _shot("hud_foot", 6)
		var gps := Gps.find(self)
		if gps != null:
			gps.set_waypoint(player.global_position + Vector3(260, 0, -380), "Confederation Centre")
		_hud.set_speed(48.0, "3")
		_hud.set_prompt("", "")
		root.get_node("Wanted").call("debug_set_level", 2)
		await _shot("hud_wanted", 10)
		_hud.set_crosshair(1.0)
		_hud.set_weapon("The Islander", 12, 200)
		_hud.set_paint(12, 200, -1.0, 2, false)
		_hud.set_armour(2)
		if _hud.combat != null:
			_hud.combat.call("_on_hit", _main.get_node_or_null("Player"), 1)
		await _shot("hud_combat", 6)
		_hud.set_crosshair(0.0)
		_hud.set_weapon("", 0, 0)
		_hud.set_speed(-1.0)
		root.get_node("Wanted").call("debug_set_level", 0)
		await _frames(4)

	var phone := Phone.find(self)
	if _want("phone") and phone != null:
		phone.open()
		await _shot("phone_home")
		for app in ["jobs", "spuddash", "garage", "kinbook", "records", "todo"]:
			phone.show_app(app)
			await _shot("phone_" + app)
		phone.close()
		await _frames(2)

	var map := WorldMap.find(self)
	if _want("map") and map != null:
		map.open()
		await _shot("map", 8)
		map.close()
		await _frames(2)

	var wheel: VehicleWheel = _main.get("vehicle_wheel")
	if _want("wheel") and wheel != null:
		wheel.entries = func() -> Array:
			return [
				{"id": "phone", "title": "Phone", "sub": "Jobs, SpudDash, Kinbook, your garage", "enabled": true},
				{"id": "wipers", "title": "Wipers", "sub": "Two sweeps clear the paint off the windscreen", "enabled": true},
				{"id": "4wd", "title": "Into 4H", "sub": "All four, locked together. Mud, snow, the field you shouldn't be in", "enabled": true},
				{"id": "hitch", "title": "Tow strap", "sub": "On another vehicle within reach, to pull it out", "enabled": false},
				{"id": "seat", "title": "Switch seat", "sub": "Over to the passenger seat, to lean out and shoot", "enabled": true},
				{"id": "map", "title": "Map", "sub": "The town map, to set a waypoint", "enabled": true},
			]
		# Held open (it closes itself when the key isn't held).
		wheel.process_mode = Node.PROCESS_MODE_DISABLED
		wheel.open()
		wheel.set("_vinyl", VehicleWheel.TAN) # the Bucko's (nobody's in a car here)
		wheel.set("_brand", "FJORD")
		wheel.queue_redraw()
		await _shot("wheel_rest")
		wheel.pointed = 1
		wheel.set("_turn", wheel.call("_target_turn"))
		wheel.queue_redraw()
		await _shot("wheel")
		wheel.close(false)
		# On foot: the weapon wheel, the tapes and the loonie.
		var ww: WeaponWheel = _main.get("weapon_wheel")
		if ww != null:
			ww.process_mode = Node.PROCESS_MODE_DISABLED
			ww.open()
			await _shot("weapons_held")
			ww.pointed = 2
			ww.set("_coin", ww.coin_target())
			ww.queue_redraw()
			await _shot("weapons")
			ww.close(false)
			ww.process_mode = Node.PROCESS_MODE_INHERIT
		wheel.process_mode = Node.PROCESS_MODE_INHERIT
		await _frames(2)

	if _want("menu") and _menu != null:
		# The title, before joining (online only: Play asks the name first).
		_menu.set("_started", false)
		_menu.call("_show", true)
		var net: Node = root.get_node("Online")
		net.status_heard.emit({"players": 5, "max": 16, "protocol": OnlineState.PROTOCOL})
		await _shot("menu_title")
		# The title with Settings open beside the guide, a change stamped.
		(_menu.get("_page_buttons")["settings"] as Button).grab_focus()
		_menu.call("_settings_page", "settings")
		_menu.call("_stamp_it")
		await _frames(10)
		await _shot("menu_title_settings")
		_menu.call("_settings_page", "")
		(_menu.get("_play") as Button).grab_focus()
		# The first time: no name yet, so Play asks for one.
		var cfg := ConfigFile.new()
		cfg.load(OnlineState.SAVE_PATH)
		var kept_name := str(cfg.get_value("player", "name", ""))
		cfg.set_value("player", "name", "")
		cfg.save(OnlineState.SAVE_PATH)
		_menu.call("_join")
		await _shot("menu_join")
		cfg.set_value("player", "name", kept_name)
		cfg.save(OnlineState.SAVE_PATH)
		for c in (_menu.get("_layer") as CanvasLayer).get_children():
			if c is ConfirmBox:
				c.queue_free()
		await _frames(2)
		_menu.set("_started", true)
		# The registration's for the car you were last in.
		if not Car.all.is_empty():
			_menu.set("_last_car", weakref(Car.all[0]))
		_menu.call("_show", false)
		await _shot("menu")
		# As online: Players and Leave town in the glovebox too.
		(_menu.get("_players_button") as Control).visible = true
		(_menu.get("_online") as Control).visible = true
		await _shot("menu_online")
		_menu.call("_refresh_online")
		for page in ["settings", "controls", "keys", "credits"]:
			_menu.call("_settings_page", page)
			await _shot("menu_" + page)
			if page == "settings":
				# And scrolled down to the driver's seat (GameSettingsPanel).
				var sc := _menu.get("_settings") as ScrollContainer
				if sc != null:
					await _frames(2)
					sc.scroll_vertical = int(sc.get_v_scroll_bar().max_value)
					await _shot("menu_settings_seat")
					sc.scroll_vertical = 0
		_menu.call("_settings_page", "")
		var layer: CanvasLayer = _menu.get("_layer")
		var box := ConfirmBox.ask(layer, "Quit the game?", "The bridge only charges on the way off.", "Quit", "Stay", func() -> void: pass, Callable(), false, "toll")
		await _shot("menu_quit")
		box.queue_free()
		box = ConfirmBox.ask(layer, "Welcome to Sand Bar", "\n".join(_menu.get("WELCOME")), "Let's go", "Controls",
			func() -> void: pass, Callable(), true, "postcard", "Joe")
		await _shot("menu_welcome")
		box.queue_free()
		await _frames(2)

	if _want("online") and _menu != null:
		# Online, made up: three others in town, a few lines of chat, the
		# list held up on O, and the pause menu's Players page.
		var net: Node = root.get_node("Online")
		net.set("_welcomed", true)
		net.set("my_id", 10)
		net.set("my_name", "Joe")
		net.players = {11: {"name": "Dana", "wanted": 2, "look": {"paint": PaintWeapons.COLOURS[2]}},
			12: {"name": "Islander 2", "wanted": 0, "look": {"paint": PaintWeapons.COLOURS[4]}},
			13: {"name": "Tenner's Nephew", "wanted": 0, "look": {"paint": PaintWeapons.COLOURS[0]}}}
		net.pings = {10: 31, 11: 44, 12: 128, 13: 52}
		_menu.call("_resume")
		await _frames(2)
		net.chat.emit(0, "", "You're in town. 3 others are here. They've all seen you.")
		net.chat.emit(11, "Dana", "anyone want to race to the bridge")
		net.chat.emit(12, "Islander 2", "where's the car wash")
		net.chat.emit(0, "", "Tenner's Nephew is in town.")
		net.chat.emit(13, "Tenner's Nephew", "who parked across two spots at the Superstore")
		await _shot("online_chat")
		var qc := OnlineChat.find(self)
		if qc != null:
			qc.call("_quick_show", 1)
			await _shot("online_quick")
			qc.call("_quick_close")
		# The receipt printing a fare.
		root.get_node("GameState").call("add_money", 12, "", "Fare")
		await _frames(3)
		await _shot("hud_paid")
		var gs_paid := root.get_node("GameState")
		gs_paid.set("money", int(gs_paid.get("money")) - 12) # (not kept in the save)
		gs_paid.call("save_game")
		var ow := OnlineWorld.find(self)
		if ow != null and ow.who != null:
			(ow.who.get_child(0) as OnlinePlayers).refresh()
			ow.who.visible = true
			ow.who.reset_size()
			ow.who.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE)
			await _shot("online_players")
			ow.who.visible = false
		var oc := OnlineChat.find(self)
		if oc != null:
			oc.call("_open")
			await _shot("online_typing")
			oc.call("_close")
		_menu.call("_show", false)
		_menu.call("_settings_page", "players")
		await _shot("online_menu_players")
		_menu.call("_settings_page", "settings")
		var sc := _menu.get("_settings") as ScrollContainer
		await _frames(2)
		sc.scroll_vertical = 560
		await _shot("online_settings")
		_menu.call("_settings_page", "")
		net.set("_welcomed", false)
		net.players = {}
		_menu.call("_resume")
		await _frames(2)

	if _want("creator") and _menu != null:
		_menu.call("_show", false)
		_menu.call("_open_creator")
		await _shot("creator", 8)
		var creator: Control = _menu.get("_creator")
		if creator != null:
			creator.call("_close", false)
		await _frames(2)

	if _want("jail"):
		if _menu != null:
			_menu.call("_resume")
		player.process_mode = Node.PROCESS_MODE_INHERIT
		root.get_node("Wanted").call("debug_set_level", 3)
		await _frames(5)
		root.get_node("Wanted").call("caught")
		await _shot("jail_1", 4)
		await _shot("jail_2", 6)
	quit(0)
