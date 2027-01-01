class_name Story
extends Node
## The story after Tenner's Garage (docs/design.md section 8½, "Story
## missions"): StoryLines.STORY, one mission at a time, each from someone
## standing somewhere in town and each a turn on a system that's already
## built (a SpudDash shift, a tow, a jump, a street run, one of Vern's
## loads, a chase, a race). No new systems: a mission is a person, some
## lines, and a goal read off what the game already reports.
##
## How a mission goes (found, never phoned in: docs/voice.md):
##   1. Offered: the giver stands at their spot with a line over their head,
##      a map icon and a counter card. Talk to them: their lines (the
##      caption bar), the title card, the goal on the beat card.
##   2. On: the goal's tracked (Jobs.finished, SpudDash's shift,
##      Activities.scored, the wanted level). The phone's To Do app says
##      what it is.
##   3. Done: the beat card says so and the GPS points back to the giver.
##      Talk to them: their last lines, the pay, and the next one's giver
##      turns up.
##
## The story starts once Tenner's road test is passed (GameState.missions
## ["garage"].passed). Kept in GameState.missions["story"]: {index (the
## mission on), stage ("offered", "on", "back"), count (the goal so far),
## level (escape: the highest level reached)}.
##
## A module of Economy (Economy.MODULES), after GarageTest, ChaseJobs and
## Activities.

var economy: Economy
var giver: MissionPerson
var _ui: CanvasLayer
var caption: CaptionBar
var card: TitleCard
var _busy := false
var _bubble_t := 0.0
var _bubble_i := 0
var _giver_at := Vector3.INF
var _was_wanted := 0
var _escaping := false

const COUNTER_ID := "story_giver"
const NEAR := 26.0


static func find(tree: SceneTree) -> Story:
	for n in tree.get_nodes_in_group("story"):
		return n as Story
	return null


func _ready() -> void:
	add_to_group("story")


## How To Do looks on the phone (Phone.add_app): the fridge door.
static var APP_LOOK := {"head": Color(PhoneKit.FRIDGE, 0.0), "page": PhoneKit.FRIDGE,
	"ground": PhoneKit.fridge, "bright": true, "untitled": true}


static func _gs() -> Node:
	return (Engine.get_main_loop() as SceneTree).root.get_node("GameState")


static func saved() -> Dictionary:
	var m: Dictionary = _gs().get("missions")
	if not m.has("story"):
		m["story"] = {"index": 0, "stage": "offered", "count": 0, "level": 0}
	return m["story"]


static func _save() -> void:
	_gs().call("save_game")


## The mission on now ({} once they're all done, or before the Garage's passed).
static func current() -> Dictionary:
	var garage: Dictionary = (_gs().get("missions") as Dictionary).get("garage", {})
	if not bool(garage.get("passed", false)):
		return {}
	var i := int(saved()["index"])
	return StoryLines.STORY[i] if i < StoryLines.STORY.size() else {}


func setup(e: Economy) -> void:
	economy = e
	_ui = CanvasLayer.new()
	_ui.name = "StoryUi"
	_ui.layer = 60
	add_child(_ui)
	caption = CaptionBar.new()
	_ui.add_child(caption)
	card = TitleCard.new()
	_ui.add_child(card)
	e.jobs.finished.connect(_on_job_finished)
	var acts := Activities.find(get_tree())
	if acts != null:
		acts.scored.connect(_on_scored)
	var w := get_tree().root.get_node_or_null("Wanted")
	if w != null:
		w.connect("level_changed", _on_level)
		w.connect("arrested", func(_r: Dictionary) -> void:
			_escaping = false # caught: that wasn't an escape
			if not current().is_empty():
				saved()["level"] = 0)
	var phone := Phone.find(get_tree())
	if phone != null:
		phone.add_app("todo", StoryLines.APP_TITLE, HudStyle.PLATE, _build_app, APP_LOOK)
	_place_giver()


# --- the giver ---------------------------------------------------------------------------------

## Puts the current mission's giver at their spot (or takes them away).
func _place_giver() -> void:
	if giver != null:
		giver.queue_free()
		giver = null
	economy.counters.remove(COUNTER_ID)
	var mm := Minimap.find(get_tree())
	if mm != null:
		mm.remove_marker(COUNTER_ID)
	_giver_at = Vector3.INF
	var m := current()
	if m.is_empty():
		return
	var g: Dictionary = m["giver"]
	# Vern's missions: Vern himself, at his own spot (ChaseJobs), with the
	# mission on his card.
	if str(g.get("look", "")) == "vern":
		var cj := ChaseJobs.find(get_tree())
		if cj != null and cj.vern != null:
			_giver_at = cj.vern.global_position
			if mm != null:
				mm.set_marker(COUNTER_ID, "mission", _giver_at)
			return
	var net := economy.world.network
	var pair: Array = g.get("streets", [])
	var nid := net.find_junction(str(pair[0]), str(pair[1])) if pair.size() >= 2 else ""
	if nid == "":
		push_warning("Story: %s's corner %s isn't there" % [g.get("name"), pair])
		return
	var deg := net.degree(nid)
	var stand := net.corner_right(nid, int(g.get("corner", 0)) % maxi(deg, 1), RoadNetwork.Level.WALK)
	var at := economy.world.terrain.at(stand, RoadNetwork.SIDEWALK_HEIGHT + 0.02)
	giver = MissionPerson.new()
	giver.name = "StoryGiver"
	var look: Variant = g.get("look", {})
	if str(look) == "tenner":
		look = GarageTest.tenner_look()
	giver.setup(look as Dictionary, "story_" + str(m["id"]), Color(0.85, 1.0, 0.85))
	add_child(giver)
	giver.place(at, economy.world.terrain.at(net.nodes[nid], 0.0))
	_giver_at = at
	economy.counters.add({"id": COUNTER_ID, "title": str(g.get("name", "")), "subtitle": str(m.get("title", "")),
		"at": at, "reach": 7.0, "on_foot": true, "in_car": true, "kind": "mission",
		"map_name": str(m.get("title", "Mission")), "prompt": "Talk to %s" % g.get("name", ""), "items": func() -> Array: return items_for(""), "look": "slip"})
	if mm != null:
		mm.set_marker(COUNTER_ID, "mission", at)


## The card's items for the giver (`who`: "vern" from Vern's own card).
func items_for(who: String) -> Array:
	var m := current()
	if m.is_empty():
		return []
	var g: Dictionary = m["giver"]
	if (who == "vern") != (str(g.get("look", "")) == "vern"):
		return []
	var st := saved()
	var stage := str(st["stage"])
	var item := {"id": "story", "price": 0, "slip": str(m.get("slip", "looseleaf")), "short": str(m["title"]), "pay": int(m.get("pay", 0)),
		"written": str(m.get("card", m.get("todo", ""))), "aside": str(m.get("aside", "")), "from": str(g.get("name", "")), "done": stage == "back"}
	_times(m, item)
	match stage:
		"offered":
			item["name"] = "Listen (%s)" % m["title"]
			item["note"] = item["written"]
			item["verb"] = "Listen"
		"on":
			item["name"] = "What was it again?"
			item["note"] = item["written"]
			item["verb"] = "Say it again"
		_:
			item["name"] = "It's done"
			item["note"] = "%s pays %s." % [g.get("name", ""), CarModels.dollars(int(m.get("pay", 0)))]
			item["verb"] = "Get paid"
	item["action"] = func(_i: Dictionary) -> String:
		_talk.call_deferred()
		return ""
	return [item]


## For a mission that's a time or a distance: what there is to beat, and
## your best (the time slip).
func _times(m: Dictionary, item: Dictionary) -> void:
	var goal: Dictionary = m["goal"]
	var acts := Activities.find(get_tree())
	if str(goal["type"]) != "record" or acts == null:
		return
	for s: Dictionary in acts.spots:
		if str(s.get("id", "")) != str(goal["spot"]):
			continue
		var kind := str(s["kind"])
		item["beat"] = Activities.value_text(kind, float(Activities.board(s)[0][1]) if str(goal["value"]) == "top" else float(goal["value"]))
		var mine := Activities.record(str(s["id"]))
		if not mine.is_empty():
			item["yours"] = Activities.value_text(kind, float(mine["best"]))


func _talk() -> void:
	if _busy:
		return
	if economy.counters.menu != null:
		economy.counters.menu.close()
	var m := current()
	if m.is_empty():
		return
	var st := saved()
	_busy = true
	match str(st["stage"]):
		"offered":
			for line: Array in m.get("intro", []):
				caption.say(str(line[0]), str(line[1]))
				await caption.finished
			card.show_card("story", str(m["title"]), str(m.get("sub", "")), str(m.get("credit", "")))
			await card.done
			st["stage"] = "on"
			st["count"] = 0
			st["level"] = 0
			# A shift already going counts from here, not from before.
			var sd := _spuddash()
			st["base"] = sd.streak if sd != null else 0
			_save()
			_say_todo(m)
		"on":
			_say_todo(m)
		"back":
			for line: Array in m.get("outro", []):
				caption.say(str(line[0]), str(line[1]))
				await caption.finished
			var pay := int(m.get("pay", 0))
			if pay > 0:
				_gs().call("add_money", pay, "", str(m["title"]))
			var beat := BeatCard.find(get_tree())
			if beat != null:
				beat.show_beat({"style": "story", "company": str(m["title"]), "head": "+%s" % CarModels.dollars(pay), "stamp": "Done", "secs": 3.5})
			st["index"] = int(st["index"]) + 1
			st["stage"] = "offered"
			st["count"] = 0
			_save()
			var gps := Gps.find(get_tree())
			if gps != null and gps.has_meta("story"):
				gps.remove_meta("story")
				gps.clear()
			_place_giver()
			var next := current()
			if not next.is_empty() and beat != null:
				beat.show_beat({"style": "story", "company": "Next", "head": StoryLines.NEW_MISSION % str(next["giver"].get("name", "")),
					"body": str(next.get("title", "")), "secs": 3.5})
	_busy = false


func _say_todo(m: Dictionary) -> void:
	var beat := BeatCard.find(get_tree())
	if beat != null:
		beat.show_beat({"style": "story", "company": str(m["title"]), "head": "To do", "body": str(m.get("todo", "")), "secs": 5.0})


# --- the goal ----------------------------------------------------------------------------------

func _progress(m: Dictionary, done: bool) -> void:
	if not done:
		_save()
		return
	var st := saved()
	st["stage"] = "back"
	_save()
	var g: Dictionary = m["giver"]
	var beat := BeatCard.find(get_tree())
	if beat != null:
		beat.show_beat({"style": "story", "company": str(m["title"]), "head": StoryLines.GO_SEE % str(g.get("name", "")),
			"quote": str(m.get("done_line", "")), "stamp": "Done", "secs": 5.0})
	var gps := Gps.find(get_tree())
	# Not over a job's waypoint (a chase job in Federal Overreach, say): the
	# card says who to go and see.
	var jobs := Jobs.find(get_tree())
	var job_on := jobs != null and not jobs.active.is_empty()
	if gps != null and _giver_at != Vector3.INF and not job_on:
		gps.set_waypoint(_giver_at, str(g.get("name", "")), "route")
		gps.set_meta("story", true)


func _on_goal() -> Dictionary:
	if not OnlineFeatures.on("story"):
		return {} # not in the online game yet (OnlineFeatures)
	var m := current()
	if m.is_empty() or str(saved()["stage"]) != "on":
		return {}
	return m


func _on_job_finished(job: Dictionary, _pay: int) -> void:
	var m := _on_goal()
	if m.is_empty():
		return
	var goal: Dictionary = m["goal"]
	var kind := str(job.get("kind", ""))
	var st := saved()
	match str(goal["type"]):
		"job":
			if kind == str(goal["kind"]):
				st["count"] = int(st["count"]) + 1
				_progress(m, int(st["count"]) >= int(goal.get("count", 1)))
		"shift":
			if kind == SpudDash.KIND:
				# SpudDash has counted the run into its shift already (its
				# on_finish runs before Jobs.finished).
				var sd := _spuddash()
				var n := int(st["count"]) + 1
				if sd != null:
					# The runs since it was taken on (a new shift starts
					# from nothing).
					if sd.streak <= int(st.get("base", 0)):
						st["base"] = 0
					n = sd.streak - int(st.get("base", 0))
				st["count"] = n
				_progress(m, n >= int(goal.get("count", 1)))


func _spuddash() -> SpudDash:
	for c in economy.get_children():
		if c is SpudDash:
			return c as SpudDash
	return null


func _on_scored(spot: Dictionary, value: float, _res: Dictionary) -> void:
	var m := _on_goal()
	if m.is_empty():
		return
	var goal: Dictionary = m["goal"]
	if str(goal["type"]) != "record" or str(spot.get("id", "")) != str(goal["spot"]):
		return
	var kind := str(spot["kind"])
	var target: float
	if str(goal["value"]) == "top":
		target = float(Activities.board(spot)[0][1])
	else:
		target = float(goal["value"])
	var ok := Activities.better(kind, value, target) or is_equal_approx(value, target)
	_progress(m, ok)


func _on_level(level: int) -> void:
	var m := _on_goal()
	if m.is_empty():
		_was_wanted = level
		return
	var goal: Dictionary = m["goal"]
	if str(goal["type"]) != "escape":
		_was_wanted = level
		return
	var st := saved()
	if level > 0:
		st["level"] = maxi(int(st["level"]), level)
	elif _was_wanted > 0 and int(st["level"]) >= int(goal.get("level", 3)):
		# Back to 0: lost them, unless it's an arrest (Wanted clears the
		# level just before it says so), so wait a frame to know.
		_escaping = true
		_escaped.call_deferred(m)
	_was_wanted = level


func _escaped(m: Dictionary) -> void:
	if _escaping and str(saved()["stage"]) == "on":
		_escaping = false
		_progress(m, true)


# --- each frame, the phone ---------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if giver == null or economy.player == null:
		return
	giver.visible = OnlineFeatures.on("story")
	if not giver.visible:
		return
	var p: Node3D = economy.player
	var near := p.global_position.distance_to(giver.global_position) < NEAR
	giver.face = p.global_position if near else Vector3.INF
	_bubble_t -= delta
	if near and _bubble_t <= 0.0 and not _busy:
		var m := current()
		var board: Array = m.get("board", [])
		if not board.is_empty():
			_bubble_t = randf_range(6.0, 9.0)
			giver.say(str(board[_bubble_i % board.size()]), 4.0)
			_bubble_i += 1


## To Do: a note on the fridge. What's next, and the last thing or two
## you've done, crossed out.
func _build_app(box: VBoxContainer) -> void:
	var phone := Phone.find(get_tree())
	if phone == null:
		return
	var m := current()
	var garage: Dictionary = (_gs().get("missions") as Dictionary).get("garage", {})
	var passed := bool(garage.get("passed", false))
	var st := saved()
	var on := str(st["stage"]) == "on"
	var lines: Array = []
	if m.is_empty():
		lines.append({"text": StoryLines.APP_DONE if passed else StoryLines.APP_NONE})
	else:
		var who := str((m["giver"] as Dictionary).get("name", ""))
		lines.append({"text": str(m.get("todo", "")) if on else (StoryLines.NEW_MISSION if str(st["stage"]) == "offered" else StoryLines.GO_SEE) % who, "box": true})
		var need := int((m.get("goal", {}) as Dictionary).get("count", 1))
		if on and need > 1:
			lines[0]["tight"] = true
			lines.append({"text": StoryLines.APP_COUNT % [int(st["count"]), maxi(0, need - int(st["count"]))], "red": true})
	var was: Array = [StoryLines.APP_GARAGE] if passed else []
	for i in mini(int(st["index"]) if passed else 0, StoryLines.STORY.size()):
		was.append(str(StoryLines.STORY[i]["title"]))
	was.reverse()
	for done: String in was.slice(0, 2):
		lines.append({"text": done, "done": true})
	box.add_child(PhoneKit.fridge_note(phone, StoryLines.APP_TITLE, lines))
	box.add_child(PhoneKit.power_bill(phone))
	if not m.is_empty() and _giver_at != Vector3.INF and not on:
		var at := _giver_at
		var nm := str((m["giver"] as Dictionary).get("name", ""))
		var go := PhoneKit.button(phone, "Show me where", func() -> void:
			var gps := Gps.find(get_tree())
			if gps != null:
				gps.set_waypoint(at, nm, "route"))
		go.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		box.add_child(go)


## For the check tool: the stage and count now.
func state() -> Dictionary:
	return saved().duplicate()


## The garage just passed (GarageTest): the first giver turns up.
func refresh() -> void:
	_place_giver()
