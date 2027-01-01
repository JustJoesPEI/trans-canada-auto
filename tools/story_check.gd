extends SceneTree
## Checks the story after the Garage (scripts/missions/story.gd,
## StoryLines.STORY):
##
##   godot --headless --path . --script res://tools/story_check.gd
##
## Loads the town, passes Tenner's test in the save, and takes every
## mission from offered to paid: each giver stands where their streets
## meet (or Vern's card carries it), talking to them starts it (the lines
## skipped as a player would), the goal is met the way the game reports it
## (a job finished, a shift, a score at a spot, a chase escaped), the GPS
## points back, and talking again pays and brings the next giver. Also:
## being caught mid-chase doesn't count as an escape. "STORY" lines; exits
## 1 on any failure. The real save is put back afterwards.

var _main: Node
var _fails := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	if not ok:
		_fails += 1
	print("STORY %s %s" % ["ok  " if ok else "FAIL", what])


func _run() -> void:
	TrafficManager.autostart = false
	PedestrianManager.autostart = false
	var gs: Node = root.get_node("GameState")
	var kept_missions: Dictionary = (gs.get("missions") as Dictionary).duplicate(true)
	var kept_money: int = gs.get("money")
	var m: Dictionary = gs.get("missions")
	m.erase("story")
	m["garage"] = {"passed": true, "best": 50.0, "tries": 1}
	_main = load("res://scenes/main.tscn").instantiate()
	root.add_child(_main)
	current_scene = _main
	await process_frame
	var world: WorldBuilder = _main.get_node("World")
	if not world.is_built:
		await world.built
	var story: Story = null
	for i in 900:
		story = Story.find(self)
		if story != null and story.economy != null:
			break
		await process_frame
	if story == null:
		_check(false, "the Story module is there")
		_finish(gs, kept_missions, kept_money)
		return
	await process_frame
	var acts := Activities.find(self)
	var wanted := root.get_node("Wanted")
	wanted.set("play_panels", false)
	for i in StoryLines.STORY.size():
		var mission: Dictionary = StoryLines.STORY[i]
		var st := story.state()
		_check(int(st["index"]) == i and str(st["stage"]) == "offered", "%d %s: offered (%s)" % [i + 1, mission["title"], st])
		var vern := str(mission["giver"].get("look", "")) == "vern"
		var items := story.items_for("vern" if vern else "")
		_check(items.size() == 1, "  %s has it on their card%s" % [mission["giver"]["name"], " (Vern's own)" if vern else ""])
		var slip: Dictionary = items[0] if not items.is_empty() else {}
		_check(str(slip.get("written", "")) != "" and slip.get("verb") == "Listen" and not bool(slip.get("done")) and (str(mission.get("slip", "")) != "timeslip" or str(slip.get("beat", "")) != ""),
			"  what they hand you has it written on (%s)" % str(slip.get("written", "")))
		_check(story._giver_at != Vector3.INF and world.is_in_play_area(Vector2(story._giver_at.x, story._giver_at.z)),
			"  they stand at %s" % story._giver_at)
		await _talk(story)
		_check(str(story.state()["stage"]) == "on", "  talking starts it")
		await _meet(story, acts, wanted, mission)
		_check(str(story.state()["stage"]) == "back", "  the goal (%s) counts" % mission["goal"])
		var gps := Gps.find(self)
		_check(gps != null and gps.has_meta("story"), "  the GPS points back to them")
		var money0: int = gs.get("money")
		await _talk(story)
		var paid := int(gs.get("money")) - money0
		_check(paid == int(mission.get("pay", 0)), "  going back pays %d" % paid)
	_check(Story.current().is_empty() and story.giver == null, "all done: nobody waiting")
	_finish(gs, kept_missions, kept_money)


## Talks to the giver, skipping every line and the title card as a player would.
func _talk(story: Story) -> void:
	story._talk()
	for i in 600:
		await process_frame
		if story.caption.is_waiting():
			story.caption._waiting = false
			story.caption.visible = false
			story.caption.finished.emit()
		if story.card.is_showing():
			story.card.skip()
		if not story._busy:
			return


## Meets the mission's goal the way the game reports it.
func _meet(story: Story, acts: Activities, wanted: Node, mission: Dictionary) -> void:
	var goal: Dictionary = mission["goal"]
	var jobs := story.economy.jobs
	match str(goal["type"]):
		"job":
			for k in int(goal.get("count", 1)):
				jobs.finished.emit({"kind": str(goal["kind"])}, 100)
		"shift":
			var sd := story._spuddash()
			for k in int(goal.get("count", 1)):
				sd.streak = k + 1
				jobs.finished.emit({"kind": SpudDash.KIND}, 100)
		"record":
			var spot: Dictionary = acts.by_id.get(str(goal["spot"]), {})
			_check(not spot.is_empty(), "  its spot %s is in the town" % goal["spot"])
			var kind := str(spot.get("kind", ""))
			var target := float(Activities.board(spot)[0][1]) if str(goal["value"]) == "top" else float(goal["value"])
			# Just short first (doesn't count), then good enough.
			var short := target * (0.9 if Activities.higher_wins(kind) else 1.1)
			acts.scored.emit(spot, short, {})
			_check(str(story.state()["stage"]) == "on", "  not good enough doesn't count")
			var good := target * (1.05 if Activities.higher_wins(kind) else 0.95)
			acts.scored.emit(spot, good, {})
		"escape":
			# Caught first: no.
			wanted.call("debug_set_level", int(goal.get("level", 3)))
			wanted.call("caught")
			await process_frame
			_check(str(story.state()["stage"]) == "on", "  caught doesn't count")
			wanted.call("debug_set_level", int(goal.get("level", 3)))
			wanted.call("clear")
	await process_frame


func _finish(gs: Node, kept: Dictionary, money: int) -> void:
	gs.set("missions", kept)
	gs.set("money", money)
	gs.call("save_game")
	print("STORY %s" % ("FAIL (%d)" % _fails if _fails > 0 else "OK"))
	quit(1 if _fails > 0 else 0)
