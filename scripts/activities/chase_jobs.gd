class_name ChaseJobs
extends Node
## Chase jobs (docs/design.md section 8½): the police chase with somewhere
## to be. A fixer on the waterfront has loads nobody's meant to see (the
## words: ChaseLines). Take one, pick it up at a real address, and the
## moment it's in the car somebody's called it in: wanted level 2, the
## whole chase (section 7) as it already is. Get it to the drop, but the
## drop won't open with the police watching: lose them first, then pull
## in. Caught, and the load's seized and there's no pay (the fine is the
## arrest's own). Section 7's rules don't change.
##
## With a friend, one drives and the other shoots from the passenger seat:
## the co-op combat before there's any PvP (online, the level is scaled to
## the car). Alone, it's the chase as a job.
##
## A module of Economy (Economy.MODULES): a Jobs source of kind "chase",
## counted in GameState.jobs_done like the rest.

const KIND := "chase"
const COUNTER_ID := "chase_vern"
## Where the fixer stands: the sidewalk at this junction.
const STREETS := ["Water Street", "Great George Street"]
## The pickup this far from him, the drop this far from the pickup (m).
const PICKUP_MIN := 350.0
const PICKUP_MAX := 1100.0
const DROP_MIN := 1400.0
const DROP_MAX := 2800.0
## The crime the pickup reports (Wanted.CRIMES): straight to level 2.
const CRIME := "smuggling"
## Unseen this long before the drop will take it (s).
const UNSEEN := 4.0
## Pay: base plus this a metre of the way, before the time factor: about
## $650-850 a load, for a job of four or five minutes when it goes well.
## Near trucking's hour (design.md 6½, "what an hour pays") once the
## arrests are counted in: the risk is the cost, not a bonus on top.
const PAY_BASE := 400.0
const PAY_PER_M := 0.15
const NEAR := 26.0

var economy: Economy
var vern: MissionPerson
var offers: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()
var _bubble_t := 0.0
var _bubble_i := 0
var _seen_said := -INF


static func find(tree: SceneTree) -> ChaseJobs:
	for n in tree.get_nodes_in_group("chase_jobs"):
		return n as ChaseJobs
	return null


func _ready() -> void:
	add_to_group("chase_jobs")


static func _wanted(tree: SceneTree) -> Node:
	return tree.root.get_node_or_null("Wanted")


func setup(e: Economy) -> void:
	economy = e
	_rng.randomize()
	if e.world == null or e.world.network == null or e.addresses == null:
		return
	var net := e.world.network
	var nid := net.find_junction(STREETS[0], STREETS[1])
	if nid == "":
		push_warning("ChaseJobs: the junction %s isn't there" % [STREETS])
		return
	var stand := net.corner_right(nid, 0, RoadNetwork.Level.WALK)
	var at := e.world.terrain.at(stand, RoadNetwork.SIDEWALK_HEIGHT + 0.02)
	vern = MissionPerson.new()
	vern.name = "Vern"
	vern.setup(vern_look(), "mission_vern", Color(0.85, 0.95, 1.0))
	add_child(vern)
	var middle: Vector2 = net.nodes[nid]
	vern.place(at, e.world.terrain.at(middle, 0.0))
	economy.counters.add({"id": COUNTER_ID, "title": ChaseLines.CARD_TITLE, "subtitle": ChaseLines.CARD_SUB,
		"at": at, "reach": 7.0, "on_foot": true, "in_car": true, "kind": "mission",
		"map_name": ChaseLines.MAP_NAME, "prompt": ChaseLines.PROMPT, "items": _items, "look": "bag"})
	var mm := Minimap.find(get_tree())
	if mm != null:
		mm.set_marker(COUNTER_ID, "mission", at)
	var w := _wanted(get_tree())
	if w != null and w.has_signal("arrested"):
		w.connect("arrested", _on_arrested)
	economy.jobs.add_source(KIND, func(near: Vector3, n: int) -> Array:
		var out: Array = []
		for o in _offers().slice(0, n):
			out.append(make_job(o))
		return out)


## Vern: a windbreaker, a ball cap, a moustache he's had since 1988.
static func vern_look() -> Dictionary:
	return {
		"body": "man", "facial_hair": "moustache",
		"skin": Color(0.84, 0.66, 0.55), "hair": Color(0.35, 0.3, 0.26), "hair_style": 1,
		"height": 1.74, "build": 1.1,
		"outfit": {
			"hat": {"kind": "cap", "color": Color(0.12, 0.22, 0.16)},
			"top": {"kind": "jacket", "color": Color(0.16, 0.2, 0.32)},
			"bottom": {"kind": "jeans", "color": Color(0.2, 0.24, 0.32)},
			"shoes": {"kind": "boots", "color": Color(0.2, 0.14, 0.09)},
		},
	}


# --- offers ------------------------------------------------------------------------------------

func _offers() -> Array[Dictionary]:
	while offers.size() < 2:
		var o := make_offer()
		if o.is_empty():
			break
		offers.append(o)
	return offers


func make_offer() -> Dictionary:
	var from := Vector2(vern.global_position.x, vern.global_position.z) if vern != null else Vector2.ZERO
	var pick := economy.addresses.pick(from, PICKUP_MIN, PICKUP_MAX, ["business", "home"])
	if pick.is_empty():
		return {}
	var p := Vector2(float(pick["x"]), float(pick["z"]))
	var drop := economy.addresses.pick(p, DROP_MIN, DROP_MAX, ["home", "business"])
	if drop.is_empty():
		return {}
	var load: Array = ChaseLines.LOADS[_rng.randi() % ChaseLines.LOADS.size()]
	for o in offers:
		if o["load"] == load:
			load = ChaseLines.LOADS[(ChaseLines.LOADS.find(load) + 1) % ChaseLines.LOADS.size()]
	var dist := from.distance_to(p) + p.distance_to(Vector2(float(drop["x"]), float(drop["z"])))
	return {"load": load, "pickup": pick, "drop": drop, "distance": dist,
		"pay": int(snappedf(PAY_BASE + dist * PAY_PER_M, 25.0)),
		# A chase takes its time: getting away is most of it.
		"estimate": roundf(120.0 + dist * 1.35 / 11.0 + 120.0)}


func _items() -> Array:
	var p: Node3D = economy.player
	var car: Variant = p.get("vehicle") if p != null else null
	var w := _wanted(get_tree())
	var out: Array = []
	# A story mission of Vern's goes first (Story).
	var story := Story.find(get_tree())
	if story != null:
		out.append_array(story.items_for("vern"))
	for o in _offers():
		var load: Array = o["load"]
		var item := {"id": "chase_%d" % out.size(), "name": ChaseLines.TAKE % str(load[0]), "short": str(load[0]), "note": str(load[2]), "price": 0,
			"pay": int(o["pay"])}
		if car == null or bool(p.get("passenger")):
			item["enabled"] = false
			item["why"] = ChaseLines.NEED_CAR
		elif not economy.jobs.active.is_empty():
			item["enabled"] = false
			item["why"] = ChaseLines.ON_JOB
		elif w != null and int(w.get("level")) > 0:
			item["enabled"] = false
			item["why"] = ChaseLines.WANTED
		else:
			var offer := o
			item["action"] = func(_i: Dictionary) -> String:
				var why := economy.jobs.start(make_job(offer))
				if why == "":
					offers.erase(offer)
				return why
		out.append(item)
	return out


func make_job(o: Dictionary) -> Dictionary:
	var load: Array = o["load"]
	var pick: Dictionary = o["pickup"]
	var drop: Dictionary = o["drop"]
	var t := economy.world.terrain
	var pick_at := t.at(Addresses.lawn(pick, 0.15), 0.0)
	var drop_at := t.at(Addresses.lawn(drop, 0.35), 0.0)
	return {
		"kind": KIND,
		"company": ChaseLines.NAME,
		"style": "chase",
		"title": "%s to %s" % [load[0], Addresses.text(drop)],
		"client": ChaseLines.NAME,
		"line": "\"%s\"" % load[2],
		"pay": int(o["pay"]),
		"estimate": float(o["estimate"]),
		"gps": "route",
		"cargo": str(load[1]),
		"stops": [
			{"name": "Pick up", "address": Addresses.text(pick), "at": pick_at, "radius": 12.0, "wait": 2.5,
				"title": "Pick up at %s" % Addresses.text(pick), "holding_title": "Loading",
				"holding": "Loading it in. Quickly. Quietly. Neither, as it turns out.",
				"stamp": "Loaded", "done_line": str(load[3]), "hint": "Pull up out front",
				"on_reach": _picked_up},
			{"name": "Drop off", "address": Addresses.text(drop), "at": drop_at, "radius": 12.0, "wait": 2.0,
				"title": "Drop off at %s" % Addresses.text(drop), "holding_title": "Unloading",
				"holding": str(load[4]), "hint": ChaseLines.DROP_HINT, "stamp": "Gone",
				"check": _drop_ok},
		],
		"cancel_line": ChaseLines.CANCEL,
		"done_stamp": "Paid",
		"on_finish": func(_job: Dictionary, _pay: int) -> void:
			economy.jobs.beat({"head": ChaseLines.NAME, "steps": 0, "quote": ChaseLines.DONE, "secs": 4.0}),
		"data": {},
	}


func _picked_up(_s: Dictionary, _job: Dictionary) -> void:
	var w := _wanted(get_tree())
	if w != null:
		w.call("report_crime", CRIME, economy.player.global_position)


## The drop opens once the police haven't seen you for a moment (and says
## so, now and then, while they can).
func _drop_ok(_s: Dictionary, _job: Dictionary) -> bool:
	var w := _wanted(get_tree())
	var ok := w == null or int(w.get("level")) == 0 or not bool(w.call("seen_recently", UNSEEN))
	var now := Time.get_ticks_msec() / 1000.0
	if not ok and now > _seen_said + 8.0:
		_seen_said = now
		economy.jobs.beat({"head": ChaseLines.NAME, "body": ChaseLines.DROP_SEEN, "warn": true, "steps": 0})
	return ok


func _on_arrested(_r: Dictionary) -> void:
	if str(economy.jobs.active.get("kind", "")) != KIND:
		return
	var job := economy.jobs.active
	job["cancel_line"] = ChaseLines.SEIZED
	economy.jobs.cancel()


func _physics_process(delta: float) -> void:
	if vern == null:
		return
	vern.visible = OnlineFeatures.on("chase_jobs")
	if not vern.visible:
		return
	var p: Node3D = economy.player
	if p == null:
		return
	var near := p.global_position.distance_to(vern.global_position) < NEAR
	vern.face = p.global_position if near else Vector3.INF
	_bubble_t -= delta
	if near and _bubble_t <= 0.0:
		_bubble_t = randf_range(6.0, 9.0)
		vern.say(ChaseLines.WAITING[_bubble_i % ChaseLines.WAITING.size()], 4.0)
		_bubble_i += 1
