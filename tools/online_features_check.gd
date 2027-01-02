extends SceneTree
## Checks what's in the online game (OnlineFeatures): loads the town, lists
## everything the game offers (job kinds, counters, phone apps, map
## markers) with the feature it belongs to and whether that's on online,
## then plays online (without a server) and checks the off ones are gone:
##
##   godot --headless --fixed-fps 60 --path . --script res://tools/online_features_check.gd
##
##   owned     everything offered belongs to a feature in OnlineFeatures
##             (a new one isn't online till it's put there)
##   alone     playing alone, everything's there
##   jobs      online, off kinds aren't offered and can't be started
##   counters  online, off counters give no prompt, no card, no map icon
##   apps      online, off apps aren't on the phone
##   markers   online, off markers aren't on the map
##   people    online, Tenner, the story's giver and Vern aren't about
##
## One "FEAT" line per check; fails (exit code 1) if any fails.

var _fail := false


func _initialize() -> void:
	_run.call_deferred()


func _check(name: String, ok: bool, detail: String) -> void:
	print("FEAT %-8s %s  %s" % [name, "ok" if ok else "FAIL", detail])
	if not ok:
		_fail = true


func _run() -> void:
	var menu := root.get_node_or_null("TitleMenu")
	if menu != null:
		menu.set("_open", false)
		menu.set("_started", true)
	TrafficManager.autostart = false
	PedestrianManager.autostart = false
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	await process_frame
	var world: WorldBuilder = main.get_node("World")
	if not world.is_built:
		await world.built
	for i in 10:
		await process_frame
	var eco := Economy.find(self)
	var counters := Counters.find(self)
	var phone := Phone.find(self)
	var mm := Minimap.find(self)

	var parts := {
		"jobs": (eco.jobs.get("_sources") as Dictionary).keys(),
		"counters": (counters.get("_counters") as Dictionary).keys(),
		"apps": phone.get("_order"),
		"markers": mm.markers.keys(),
	}
	# What's offered, and whose it is.
	var unowned: Array[String] = []
	print("What's offered, and whether it's in the online game:")
	for kind: String in parts:
		var seen := {}
		for id: String in parts[kind]:
			var f := OnlineFeatures.owner_of(kind, id)
			if f == "":
				unowned.append("%s %s" % [kind, id])
			var key := "%s %s" % [kind, f]
			if seen.has(key):
				continue # one line for ervins_1, ervins_2...
			seen[key] = true
			print("  %-9s %-26s %-14s %s" % [kind, id, f if f != "" else "(nobody's)", "on" if f != "" and bool(OnlineFeatures.FEATURES[f]["on"]) else "OFF"])
	_check("owned", unowned.is_empty(), "everything belongs to a feature" if unowned.is_empty() else "not in OnlineFeatures: " + ", ".join(unowned))

	var all_on := true
	for kind: String in parts:
		for id: String in parts[kind]:
			if not _part_on(kind, id):
				all_on = false
	_check("alone", all_on and OnlineFeatures.on("garage_test"), "everything's there playing alone")

	# Online, without a server: as Online says once it's welcomed us.
	var net := root.get_node("Online")
	net.set("_welcomed", true)
	_check("online", OnlineFeatures.online(), "playing online (pretend)")

	var offered := eco.jobs.offers([], Vector3.ZERO, 2)
	var bad_jobs: Array[String] = []
	for j: Dictionary in offered:
		if not OnlineFeatures.job_on(str(j.get("kind", ""))):
			bad_jobs.append(str(j.get("kind", "")))
	var refused := eco.jobs.start({"kind": "recovery", "stops": [{"at": Vector3.ZERO}]})
	_check("jobs", bad_jobs.is_empty() and refused == OnlineLines.NOT_YET,
		"%d offered, none off; a recovery refused: \"%s\"" % [offered.size(), refused] if bad_jobs.is_empty() else "offered anyway: %s" % [bad_jobs])

	var shown: Array[String] = []
	for pl: Dictionary in counters.map_places():
		shown.append(str(pl["name"]))
	var bad_counters: Array[String] = []
	for id: String in parts["counters"]:
		var on := OnlineFeatures.counter_on(id)
		counters.open_card(id)
		if counters.menu.visible and not on:
			bad_counters.append(id)
		counters.menu.close()
	var garage_on_map := "The Garage" in shown
	_check("counters", bad_counters.is_empty() and not garage_on_map,
		"off ones won't open, %d on the map" % shown.size() if bad_counters.is_empty() and not garage_on_map else "open anyway: %s, the Garage on the map: %s" % [bad_counters, garage_on_map])

	phone.open()
	var icons := 0
	for c in phone.get("_home").get_children():
		if not c.is_queued_for_deletion():
			icons += 1
	var want := 0
	for id: String in parts["apps"]:
		if OnlineFeatures.app_on(id):
			want += 1
	# (To Do is the story's, off online: it won't open even asked for.)
	phone.show_app("todo")
	var off_shut: bool = phone.current_app() == ""
	phone.close()
	_check("apps", icons == want and off_shut, "%d of %d apps on the phone; To Do won't open" % [icons, parts["apps"].size()])

	var acts := Activities.find(self)
	var act_places := acts.map_places().size() if acts != null else 0
	# Every marker as its feature has it, and the street challenges (on
	# online since 2027-01-02) all on the map.
	var bad_markers: Array[String] = []
	for id: String in parts["markers"]:
		var f := OnlineFeatures.owner_of("markers", id)
		if OnlineFeatures.marker_on(id) != (f != "" and OnlineFeatures.on(f)):
			bad_markers.append(id)
	var want_places := acts.spots.size() if acts != null and OnlineFeatures.on("challenges") else 0
	_check("markers", act_places == want_places and bad_markers.is_empty(), "%d of %d street challenges on the map%s" % [act_places, want_places,
		"" if bad_markers.is_empty() else "; markers not as their features say: %s" % [bad_markers]])

	for i in 3:
		await physics_frame
	var about: Array[String] = []
	for c in eco.get_children():
		for who in ["tenner", "giver", "vern"]:
			var n: Variant = c.get(who)
			if n is Node3D and (n as Node3D).visible:
				about.append(who)
	_check("people", about.is_empty(), "nobody waiting with a mission" if about.is_empty() else "still about: %s" % [about])

	net.set("_welcomed", false)
	print("FEAT %s" % ("FAIL" if _fail else "all ok"))
	quit(1 if _fail else 0)


func _part_on(kind: String, id: String) -> bool:
	match kind:
		"jobs": return OnlineFeatures.job_on(id)
		"counters": return OnlineFeatures.counter_on(id)
		"apps": return OnlineFeatures.app_on(id)
	return OnlineFeatures.marker_on(id)
