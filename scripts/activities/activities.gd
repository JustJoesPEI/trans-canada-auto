class_name Activities
extends Node
## Things to do round town (docs/design.md section 8½, "Single player
## first"): the street challenges. Speed displays, jumps, street runs and
## races, each a spot on real streets (data/activities.json), each with a
## record board: your best, and the town's (the Kinbook regulars, from an
## easy one to a proper brag). No menus: drive past a speed display, off a
## ramp or through a start line and you're doing it.
##
## Single player first, kept as plain data so a server can take it over:
## a go is {spot, value, car}, and a best is GameState.records[spot id]
## {best, car, beat}. Online, each board has everyone else's bests on it
## too, with the locals (docs/persistent_town.md, step 4): a new best is
## sent to the server (ask "record"), which keeps the town's boards
## (OnlineTown) if it believes it, and tells everyone (Online.town_boards).
##
## A module of Economy (Economy.MODULES). This file has the spots, the
## records and boards, speed displays, jumps, the phone's Records app and
## the map; runs and races (gates, the clock, the ghost) are ActivityRuns.
## The words are ActivityLines'; what stands in the town, ActivityProps'.
##
## A spot in data/activities.json is placed like everything else in the
## map config: by the streets that meet there (WorldBuilder.get_car_spawn's
## way), never by coordinates, except a ramp in a lot ("pos", "direction",
## as a map editor spot), where there's no street to name.

const DATA := "res://data/activities.json"
const SPEEDO_SCALE := 1.0 ## main.gd's: what the dial says (the true speed)

## A go at a speed display counts within this of the sign's line across
## the road, either way (m, past the curb).
const TRAP_SLACK := 4.0
## How long the display shows your number (s).
const TRAP_SHOW := 4.0
## Under this on the dial it isn't a go (km/h): a crawl past isn't news.
const TRAP_FROM := 20.0
## A jump: taking off within this of the lip (m), going at least
## JUMP_FROM m/s up the ramp; a landing more than JUMP_MIN out counts,
## if you're the right way up a second later.
const JUMP_REACH := 5.0
const JUMP_FROM := 6.0
const JUMP_MIN := 6.0
const JUMP_SETTLE := 1.0

## The town's board for each spot: what each local did, as a share of the
## spot's par (its "par" in the data: km/h, metres, or seconds for a run).
## Best first. A higher number wins on speed and jumps; a lower on runs.
const BOARD_SHARE := {
	"up": [1.22, 1.1, 1.0, 0.9, 0.78],
	"down": [0.86, 0.94, 1.0, 1.12, 1.4],
}

## A go was scored at a spot (the story's goals listen): the spot, the
## value, and how it went ({best, top, prev}).
signal scored(spot: Dictionary, value: float, result: Dictionary)

var economy: Economy
var world: WorldBuilder
## Every spot that placed: {id, kind, name, street, at: Vector3, dir:
## Vector2, half (m, the road's half width), par, limit, node: Node3D,
## display: [Label3D, Label3D], ...the data's own keys}.
var spots: Array[Dictionary] = []
var by_id := {}
var runs: ActivityRuns

var _root: Node3D
var _trap_side := {} ## id -> which side of the line the car was last frame
var _trap_shown := {} ## id -> seconds left on the display
var _jump := {} ## the jump under way: {spot, from: Vector3, t, landed: Vector3, settle}
var _was_down := true


static func find(tree: SceneTree) -> Activities:
	return tree.get_first_node_in_group("activities") as Activities if tree != null else null


func _ready() -> void:
	add_to_group("activities")


func setup(e: Economy) -> void:
	economy = e
	world = e.world
	if world == null or world.network == null:
		return
	_root = Node3D.new()
	_root.name = "ActivitySpots"
	add_child(_root)
	var data := load_data()
	for d: Dictionary in data.get("speed_traps", []):
		_add_trap(d)
	for d: Dictionary in data.get("jumps", []):
		_add_jump(d)
	runs = ActivityRuns.new()
	runs.name = "Runs"
	add_child(runs)
	runs.setup(self, data)
	_add_app()
	var mm := Minimap.find(get_tree())
	if mm != null:
		for s in spots:
			mm.set_marker("activity_" + str(s["id"]), str(s["kind"]), s["at"])


static func load_data() -> Dictionary:
	var text := FileAccess.get_file_as_string(DATA)
	var json := JSON.new()
	if text == "" or json.parse(text) != OK or not json.data is Dictionary:
		push_warning("Activities: can't read %s" % DATA)
		return {}
	return json.data


# --- placing -----------------------------------------------------------------------------------

## A point on a street: {at: Vector2, dir: Vector2 (along the street, the
## way `toward` is), edge, half} from {street, from, toward, distance_m},
## or from {streets: [a, b]} (the junction itself; dir from `toward` if
## given). {} if the streets aren't there.
func street_point(d: Dictionary) -> Dictionary:
	var net := world.network
	if d.has("streets"):
		var pair: Array = d["streets"]
		var nid := net.find_junction(str(pair[0]), str(pair[1]))
		if nid == "":
			return {}
		var at: Vector2 = net.nodes[nid]
		var half := 6.0
		var dir := Vector2.ZERO
		for inc: RoadNetwork.Incident in net.incidents[nid]:
			half = maxf(half, inc.edge.half_width)
			if inc.edge.name == str(pair[0]) and dir == Vector2.ZERO:
				dir = inc.dir
		return {"at": at, "dir": dir, "edge": null, "half": half}
	var street := str(d.get("street", ""))
	var nid := net.find_junction(street, str(d.get("from", "")))
	if nid == "":
		return {}
	var toward := net.find_junction(street, str(d.get("toward", "")))
	var choice: RoadNetwork.Incident = null
	var best := -INF
	for inc: RoadNetwork.Incident in net.incidents[nid]:
		if inc.edge.name != street:
			continue
		var score := 0.0
		if toward != "":
			score = inc.dir.dot(((net.nodes[toward] as Vector2) - (net.nodes[nid] as Vector2)).normalized())
		if score > best:
			best = score
			choice = inc
	if choice == null:
		return {}
	var e := choice.edge
	var pts := e.points if choice.at_start else _reversed(e.points)
	var dist := float(d.get("distance_m", 60.0))
	# Past this edge's end: carry on along the street's next edges.
	while dist > e.length - 3.0:
		var end_id := e.b if choice.at_start else e.a
		var next: RoadNetwork.Incident = null
		for inc: RoadNetwork.Incident in net.incidents.get(end_id, []):
			if inc.edge != e and inc.edge.name == street:
				next = inc
				break
		if next == null:
			dist = e.length - 3.0
			break
		dist -= e.length
		choice = next
		e = next.edge
		pts = e.points if choice.at_start else _reversed(e.points)
	var sp: Array = RoadNetwork.sample(pts, maxf(dist, 1.0))
	return {"at": sp[0], "dir": sp[1], "edge": e, "half": e.half_width}


static func _reversed(pts: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in range(pts.size() - 1, -1, -1):
		out.append(pts[i])
	return out


func ground(p: Vector2, lift := 0.0) -> Vector3:
	return world.terrain.at(p, lift)


func _register(s: Dictionary) -> void:
	spots.append(s)
	by_id[s["id"]] = s


func _add_trap(d: Dictionary) -> void:
	var sp := street_point(d)
	if sp.is_empty():
		push_warning("Activities: speed display %s: street not found" % d.get("id"))
		return
	var at: Vector2 = sp["at"]
	var dir: Vector2 = sp["dir"]
	var right := Vector2(-dir.y, dir.x)
	var e: RoadNetwork.RoadEdge = sp["edge"]
	var side := -1.0 if str(d.get("side", "right")) == "left" else 1.0
	var off := world.network.offset_for(e, RoadNetwork.Level.PROP, int(side)) if e != null else float(sp["half"]) + 1.0
	var p := at + right * side * off
	# Faces the drivers coming toward it on its side of the road.
	var xf := Transform3D(Basis(Vector3.UP, StreetProps.yaw_facing(-dir)), ground(p, 0.0))
	var node := ActivityProps.place(_root, "speed_sign", xf, "SpeedDisplay_" + str(d["id"]))
	var body := StaticBody3D.new()
	body.collision_layer = Layers.SOLID
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.12, 3.6, 0.12)
	cs.shape = box
	cs.position = Vector3(0, 1.8, 0)
	body.add_child(cs)
	node.add_child(body)
	ActivityProps.words(node, ActivityLines.SIGN_BOARD, Vector3(0, ActivityProps.BOARD_Y, -0.075), ActivityProps.BOARD_SIZE * 0.86, ActivityProps.SIGN_BLACK)
	ActivityProps.words(node, ActivityLines.SIGN_BOARD, Vector3(0, ActivityProps.BOARD_Y, 0.075), ActivityProps.BOARD_SIZE * 0.86, ActivityProps.SIGN_BLACK, true)
	var shows: Array[Label3D] = []
	for back: bool in [false, true]:
		var l := ActivityProps.words(node, "", Vector3(0, ActivityProps.DISPLAY_Y, 0.125 if back else -0.125), ActivityProps.DISPLAY_SIZE * 0.86, ActivityProps.AMBER, back)
		l.font_size = 64
		l.pixel_size = ActivityProps.DISPLAY_SIZE.y * 0.8 / (64 * 1.15)
		shows.append(l)
	var s := d.duplicate()
	s.merge({"kind": "speed_trap", "at": ground(at), "dir": dir, "half": float(sp["half"]), "node": node, "display": shows,
		"limit": int(d.get("limit", 50)), "par": float(d.get("par", 100.0))}, true)
	_register(s)


func _add_jump(d: Dictionary) -> void:
	var lip := Vector3.INF
	var dir := Vector2.ZERO
	var node: Node3D = null
	match str(d.get("kind", "ramp")):
		"parkade":
			var lay := Parkade.find(world.data, world.network, world.terrain, str(d.get("parkade", "")))
			if lay.is_empty() or (lay.get("jump", {}) as Dictionary).is_empty():
				push_warning("Activities: jump %s: no parkade roof ramp" % d.get("id"))
				return
			var l := Parkade.jump_lip(lay)
			var j: Dictionary = lay["jump"]
			var ang := deg_to_rad(float(j["angle"]))
			var ax := Vector2(cos(ang), float(j["corner"]) * sin(ang))
			var g := (lay["u"] as Vector2) * ax.x + (lay["v"] as Vector2) * ax.y
			dir = g.normalized()
			lip = Parkade.world_point(lay, l.x, l.y, int(lay["levels"]) - 1, Parkade.JUMP_LIP)
		_:
			var xf := Transform3D()
			if d.has("street"):
				# On the verge beside a street, pointing along it.
				var sp := street_point(d)
				if sp.is_empty():
					push_warning("Activities: jump %s: street not found" % d.get("id"))
					return
				var sdir: Vector2 = sp["dir"]
				var side := -1.0 if str(d.get("side", "right")) == "left" else 1.0
				var p := (sp["at"] as Vector2) + Vector2(-sdir.y, sdir.x) * side * (float(sp["half"]) + float(d.get("offset_m", 7.0)))
				var turn := deg_to_rad(float(d.get("turn", 0.0))) * side
				var fwd2 := sdir.rotated(turn)
				xf = Transform3D(Basis.looking_at(Vector3(fwd2.x, 0.0, fwd2.y), Vector3.UP), ground(p, 0.0))
			elif d.has("pos"):
				xf = world.edit_xform(d, 0.0)
			else:
				return
			var fwd := -xf.basis.z
			dir = Vector2(fwd.x, fwd.z).normalized()
			node = ActivityProps.place(_root, "ramp", xf, "Ramp_" + str(d["id"]))
			var body := StaticBody3D.new()
			body.collision_layer = Layers.GROUND | Layers.SOLID
			body.collision_mask = 0
			var cs := CollisionShape3D.new()
			cs.shape = ActivityProps.ramp_shape()
			body.add_child(cs)
			node.add_child(body)
			lip = xf * Vector3(0, ActivityProps.RAMP_LIP, -ActivityProps.RAMP_LENGTH)
	var s := d.duplicate()
	s.merge({"kind": "jump", "at": lip, "dir": dir, "half": 3.0, "node": node, "par": float(d.get("par", 30.0))}, true)
	_register(s)


# --- records -----------------------------------------------------------------------------------

static func _gs() -> Node:
	return (Engine.get_main_loop() as SceneTree).root.get_node("GameState")


## Your best at a spot: {best, car, beat} or {}.
static func record(id: String) -> Dictionary:
	var r: Dictionary = _gs().get("records")
	return r.get(id, {})


## True if a higher value is better at this kind of spot.
static func higher_wins(kind: String) -> bool:
	return kind == "speed_trap" or kind == "jump"


static func better(kind: String, a: float, b: float) -> bool:
	return a > b if higher_wins(kind) else a < b


## The town's board for a spot: [[name, value], ...], best first. Online,
## the best of everyone else who's had a go there (Online.town_boards) are
## on it with the locals, as many as it holds; yours are your own record.
static func board(s: Dictionary) -> Array:
	var kind := str(s["kind"])
	var names: Array = ActivityLines.LOCALS.get(kind, ["Lorne P."])
	var shares: Array = BOARD_SHARE["up" if higher_wins(kind) else "down"]
	var par := float(s.get("par", 1.0))
	var out: Array = []
	# The top name stays the kind's champion; the middle ones turn by the spot.
	var h := absi(hash(str(s["id"])))
	for i in shares.size():
		var n: String
		if i == 0:
			n = names[0]
		elif i == shares.size() - 1:
			n = names[-1]
		else:
			n = names[1 + (h + i * 3) % (names.size() - 2)]
			while _has_name(out, n):
				n = names[1 + (names.find(n)) % (names.size() - 2)]
		var v := par * float(shares[i])
		out.append([n, snappedf(v, 0.01) if kind != "speed_trap" else roundf(v)])
	var net := OnlineState.net()
	if net != null and OnlineState.online():
		var rows: Variant = (net.get("town_boards") as Dictionary).get(str(s["id"]), [])
		var mine := str(net.get("my_oid"))
		for r: Variant in rows if rows is Array else []:
			if r is Dictionary and str(r.get("o", "")) != mine:
				out.append([str(r.get("n", "")), float(r.get("v", 0.0))])
		out.sort_custom(func(a: Array, b: Array) -> bool: return better(kind, float(a[1]), float(b[1])))
		out.resize(mini(out.size(), shares.size()))
	return out


static func _has_name(list: Array, n: String) -> bool:
	for r: Array in list:
		if r[0] == n:
			return true
	return false


## A value as it reads on a card: "112 km/h", "41.2 m", "1:07.42".
static func value_text(kind: String, v: float) -> String:
	match kind:
		"speed_trap":
			return "%d km/h" % roundi(v)
		"jump":
			return "%.1f m" % v
		_:
			return ActivityClock.time_text(v)


## Takes a go at spot `s` (`value` in its units, in `car`): keeps a new
## best, says how it went on the beat card, and posts to Kinbook the first
## time you take the top of the town's board. Returns {best, top, prev}.
func score(s: Dictionary, value: float, car: Car, extra_line := "") -> Dictionary:
	var kind := str(s["kind"])
	var id := str(s["id"])
	value = snappedf(value, 0.01)
	var prev := record(id)
	var is_best := prev.is_empty() or better(kind, value, float(prev["best"]))
	var b := board(s)
	var top := better(kind, value, float(b[0][1])) or is_equal_approx(value, float(b[0][1]))
	var lines: Array[String] = []
	# Where you'd be on the town's board.
	var ahead_of := ""
	var next_up: Array = []
	for row: Array in b:
		if better(kind, value, float(row[1])):
			if ahead_of == "":
				ahead_of = str(row[0])
		else:
			next_up = row
	if top:
		lines.append(ActivityLines.TOP_OF_TOWN % str(b[0][0]))
	elif not next_up.is_empty():
		lines.append(ActivityLines.BEHIND % [str(next_up[0]), value_text(kind, float(next_up[1]))])
	if ahead_of != "" and not top:
		lines.append(ActivityLines.BEAT_SOMEONE % ahead_of)
	var gs := _gs()
	var recs: Dictionary = gs.get("records")
	if is_best:
		var r := {"best": value, "car": car.display_name() if car != null else ""}
		r["beat"] = top or bool(prev.get("beat", false))
		recs[id] = r
		gs.call("save_game")
		# Online: on the town's board, if the server believes it.
		if OnlineState.online():
			OnlineState.net().call("ask", "record", {"spot": id, "value": value, "car": str(r["car"])})
	var first_top := top and not bool(prev.get("beat", false))
	var quote := ActivityLines.FIRST_GO if prev.is_empty() else (ActivityLines.NEW_BEST if is_best else ActivityLines.NOT_BEST % value_text(kind, float(prev["best"])))
	var card := BeatCard.find(get_tree())
	if card != null:
		var body := " ".join(lines)
		if extra_line != "":
			body = extra_line + " " + body
		card.show_beat({"style": "challenge", "company": str(ActivityLines.KIND_NAMES.get(kind, "")), "head": value_text(kind, value),
			"sub": str(s.get("name", "")), "body": body, "quote": quote, "stamp": "Town best" if first_top else ("Your best" if is_best else ""),
			"secs": 5.0})
	if first_top:
		_kinbook(s, value)
	var res := {"best": is_best, "top": top, "prev": prev}
	scored.emit(s, value, res)
	return res


func _kinbook(s: Dictionary, value: float) -> void:
	var kb := economy.main.get_node_or_null("Kinbook") if economy.main != null else null
	if kb != null and kb.has_method("post_custom"):
		kb.call("post_custom", ActivityLines.KINBOOK, {"what": str(s.get("name", "")), "value": value_text(str(s["kind"]), value)})


# --- each frame --------------------------------------------------------------------------------

## The car the player's driving, or null.
func player_car() -> Car:
	var p := economy.player
	if p == null:
		return null
	var c: Variant = p.get("vehicle")
	if c is Car and not bool(p.get("passenger")):
		return c as Car
	return null


func _physics_process(delta: float) -> void:
	if world == null:
		return
	_tick_displays(delta)
	var car := player_car()
	if car == null or not OnlineFeatures.on("challenges"):
		_trap_side.clear()
		_jump = {}
		return
	_check_traps(car)
	_check_jumps(car, delta)


func _tick_displays(delta: float) -> void:
	for id: String in _trap_shown.keys():
		var t := float(_trap_shown[id]) - delta
		var s: Dictionary = by_id.get(id, {})
		if t <= 0.0:
			_trap_shown.erase(id)
			for l: Label3D in s.get("display", []):
				l.text = ""
			continue
		_trap_shown[id] = t
		# The number, then the word under it, a second each.
		var shows: Array = s.get("display", [])
		if s.has("_word") and not shows.is_empty():
			var text := str(s["_num"]) if fmod(t, 2.0) > 1.0 else str(s["_word"])
			for l: Label3D in shows:
				l.text = text


func _check_traps(car: Car) -> void:
	var p := Vector2(car.global_position.x, car.global_position.z)
	for s in spots:
		if s["kind"] != "speed_trap":
			continue
		var at3: Vector3 = s["at"]
		var at := Vector2(at3.x, at3.z)
		var id := str(s["id"])
		if p.distance_squared_to(at) > 80.0 * 80.0:
			_trap_side.erase(id)
			continue
		var dir: Vector2 = s["dir"]
		var along := (p - at).dot(dir)
		var across := absf((p - at).cross(dir))
		var side := signf(along)
		var was: float = _trap_side.get(id, side)
		_trap_side[id] = side
		if side != was and across < float(s["half"]) + TRAP_SLACK:
			var kmh := absf(car.speed) * 3.6 * SPEEDO_SCALE
			if kmh >= TRAP_FROM:
				_clocked(s, kmh, car)


## A car went past the display at `kmh` on the dial.
func _clocked(s: Dictionary, kmh: float, car: Car) -> void:
	var limit := int(s.get("limit", 50))
	var n := roundi(kmh)
	s["_num"] = str(n)
	s["_word"] = ActivityLines.UNDER if n <= limit else (ActivityLines.OVER if n <= limit + 30 else ActivityLines.WAY_OVER)
	for l: Label3D in s.get("display", []):
		l.text = str(n)
	_trap_shown[str(s["id"])] = TRAP_SHOW
	score(s, kmh, car)


func _check_jumps(car: Car, delta: float) -> void:
	var down := car.wheels_down > 0
	if _jump.is_empty():
		if _was_down and not down:
			# Just left the ground: off one of the ramps?
			var v := car.linear_velocity
			for s in spots:
				if s["kind"] != "jump":
					continue
				var lip: Vector3 = s["at"]
				var dir: Vector2 = s["dir"]
				if car.global_position.distance_to(lip) < JUMP_REACH + 1.5 and Vector2(v.x, v.z).dot(dir) > JUMP_FROM:
					_jump = {"spot": s, "from": car.global_position, "settle": -1.0}
					break
	else:
		var s: Dictionary = _jump["spot"]
		if float(_jump["settle"]) < 0.0:
			if car.wheels_down >= 2:
				_jump["landed"] = car.global_position
				_jump["settle"] = 0.0
			elif car.global_position.distance_to(_jump["from"]) > 400.0:
				_jump = {}
		else:
			_jump["settle"] = float(_jump["settle"]) + delta
			if float(_jump["settle"]) >= JUMP_SETTLE:
				var a: Vector3 = _jump["from"]
				var b: Vector3 = _jump["landed"]
				var dist := Vector2(b.x - a.x, b.z - a.z).length()
				var upright := car.global_basis.y.dot(Vector3.UP) > 0.6
				_jump = {}
				var card := BeatCard.find(get_tree())
				if not upright:
					if card != null:
						card.show_beat({"style": "challenge", "company": str(ActivityLines.KIND_NAMES["jump"]), "head": value_text("jump", dist),
							"sub": str(s.get("name", "")), "body": ActivityLines.JUMP_LANDED_WRONG, "stamp": "Void", "bad": true})
				elif dist < JUMP_MIN:
					if card != null:
						card.show_beat({"style": "challenge", "company": str(ActivityLines.KIND_NAMES["jump"]), "head": value_text("jump", dist),
							"sub": str(s.get("name", "")), "body": ActivityLines.JUMP_TOO_SHORT})
				else:
					score(s, dist, car)
	_was_down = down


# --- the phone and the map ---------------------------------------------------------------------

## The places for the town map (WorldMap._add_game_places).
func map_places() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not OnlineFeatures.on("challenges"):
		return out
	for s in spots:
		var at: Vector3 = s["at"]
		out.append({"name": str(s.get("name", "")), "kind": str(s["kind"]), "at": Vector2(at.x, at.z), "game": true})
	return out


func _add_app() -> void:
	var phone := Phone.find(get_tree())
	if phone == null:
		return
	phone.add_app("records", ActivityLines.APP_TITLE, HudStyle.GOLD, _build_records.bind(phone), {"head": PhoneKit.WOOD_DARK, "page": PhoneKit.WOOD,
		"ground": PhoneKit.boards, "dark": true, "font": HudStyle.sign_painter_font(), "ink": PhoneKit.GILT, "centre": true, "caps": true,
		"rule": Color("#c99a3a"), "line": ActivityLines.APP_NOTE, "gap": 0.0})


## Records: the honour board at the rink. Picking a line opens "Show me
## where" under it.
func _build_records(box: VBoxContainer, phone: Phone) -> void:
	if runs != null and runs.is_running():
		box.add_child(PhoneKit.button(phone, ActivityLines.APP_STOP, func() -> void:
			runs.abandon("cancel")
			phone.refresh(), false, true))
	var first := true
	for kind: String in ["speed_trap", "jump", "street_run", "race", "mud_run"]:
		var head := str(ActivityLines.KIND_NAMES[kind]) + "s"
		box.add_child(PhoneKit.board_head(phone, head, first))
		first = false
		for s in spots:
			if s["kind"] != kind:
				continue
			var r := record(str(s["id"]))
			var top: Array = board(s)[0]
			var best := value_text(kind, float(top[1]))
			var whose := str(top[0])
			var taped := ActivityLines.APP_NOT_TRIED
			if not r.is_empty():
				taped = value_text(kind, float(r["best"]))
				if better(kind, float(r["best"]), float(top[1])) or is_equal_approx(float(r["best"]), float(top[1])):
					var theirs := best
					best = taped
					whose = ActivityLines.APP_YOU
					taped = theirs
			var at: Vector3 = s["at"]
			var nm := str(s.get("name", ""))
			var show := HBoxContainer.new()
			show.alignment = BoxContainer.ALIGNMENT_CENTER
			show.visible = false
			show.add_to_group("records_show")
			var go := PhoneKit.button(phone, ActivityLines.APP_SHOW, func() -> void:
				var gps := Gps.find(get_tree())
				if gps != null:
					gps.set_waypoint(at, nm, "route"))
			show.custom_minimum_size.y = phone.u(44)
			go.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			show.add_child(go)
			box.add_child(PhoneKit.board_row(phone, nm, best, whose, taped, func() -> void:
				var open := not show.visible
				for other in get_tree().get_nodes_in_group("records_show"):
					(other as Control).visible = false
				show.visible = open
				if open and phone.pad:
					go.grab_focus.call_deferred()))
			box.add_child(show)
