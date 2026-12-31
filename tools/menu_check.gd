extends SceneTree
## Checks the title and pause menus (TitleMenu): the visitor guide's list on
## the title, the glovebox's tags paused, that a controller reaches every
## tag from Resume with the stick (up, down, left, right), the pages on the
## form with their heads, and the stamp landing only on a change.
##
##   godot --headless --path . --script res://tools/menu_check.gd

var _fails := 0


func _initialize() -> void:
	_run.call_deferred()


func _ok(what: String, good: bool) -> void:
	print(("  ok   " if good else "  FAIL ") + what)
	if not good:
		_fails += 1


func _run() -> void:
	for i in 5:
		await process_frame
	var menu: Node = root.get_node("TitleMenu")
	# The title: the guide, its list in order.
	menu.set("_started", false)
	menu.call("_show", true)
	await process_frame
	var guide: VBoxContainer = menu.get("_guide_list")
	var shown: Array[String] = []
	for c in guide.get_children():
		if (c as Control).visible:
			shown.append((c as Button).text)
	print("  the guide: ", ", ".join(shown))
	_ok("the guide starts with Play", shown.size() > 0 and shown[0] == "Play")
	_ok("no Map or Phone on the title", not shown.has("Map") and not shown.has("Phone"))
	_ok("Play is picked", (menu.get("_play") as Control).has_focus())
	# Paused: every tag up is in the glovebox and reachable with the stick.
	menu.set("_started", true)
	menu.call("_show", false)
	await process_frame
	await process_frame
	# As online (the game is online only): Players and Leave town are up too.
	(menu.get("_players_button") as Control).visible = true
	(menu.get("_online") as Control).visible = true
	await process_frame
	var box: Glovebox = menu.get("_glovebox")
	var tags: Array[Button] = []
	for c in box.get_children():
		if c is MenuItem and (c as Control).visible:
			tags.append(c)
	print("  the glovebox: ", ", ".join(tags.map(func(b: Button) -> String: return b.text)))
	_ok("Resume is in the glovebox", (menu.get("_play") as Button).get_parent() == box and (menu.get("_play") as Button).text == "Resume")
	var seen := {}
	var todo: Array[Control] = [menu.get("_play")]
	while not todo.is_empty():
		var at: Control = todo.pop_back()
		if seen.has(at):
			continue
		seen[at] = true
		for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
			var n := at.find_valid_focus_neighbor(side)
			if n != null and not seen.has(n):
				todo.append(n)
	for t in tags:
		_ok("the stick reaches %s" % t.text, seen.has(t))
	# Tags don't sit on each other.
	for i in tags.size():
		for j in range(i + 1, tags.size()):
			_ok("%s clear of %s" % [tags[i].text, tags[j].text], not tags[i].get_global_rect().intersects(tags[j].get_global_rect()))
	# A page: on the form, its head, the glovebox put away; no stamp yet.
	menu.call("_settings_page", "settings")
	await process_frame
	_ok("Settings is Form TCA-12", (menu.get("_form_number") as Label).text == "FORM TCA-12")
	_ok("the glovebox is put away under a page", not (menu.get("_pause") as Control).visible)
	_ok("no stamp just for looking", not (menu.get("_stamp") as Control).visible)
	var gs: GameSettingsPanel = menu.get("_game_settings")
	(gs.get("_fps") as Button).pressed.emit()
	(gs.get("_fps") as Button).pressed.emit() # (and back as it was)
	_ok("a change gets the stamp", (menu.get("_stamp") as Control).visible)
	menu.call("_settings_page", "")
	await process_frame
	_ok("back to the glovebox", (menu.get("_pause") as Control).visible)
	_ok("the stamp's gone with the page", not (menu.get("_stamp") as Control).visible)
	# And back to the title: the shared ones are in the guide again.
	menu.set("_started", false)
	menu.call("_show", true)
	await process_frame
	_ok("Play back in the guide", (menu.get("_play") as Button).get_parent() == guide and (menu.get("_play") as Button).text == "Play")
	_ok("Settings back in the guide", (menu.get("_page_buttons")["settings"] as Button).get_parent() == guide)
	print("menu_check: %s" % ("all pass" if _fails == 0 else "%d failed" % _fails))
	quit(1 if _fails > 0 else 0)
