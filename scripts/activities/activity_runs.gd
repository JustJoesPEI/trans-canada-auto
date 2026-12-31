class_name ActivityRuns
extends Node
## Street runs and races (docs/design.md section 8½): a start line on a
## real street, checkpoints at junctions, a finish. Drive through the start
## going the right way and the clock starts; the GPS points at the next
## gate; your best comes back as a ghost car (ActivityGhost) and the clock
## shows how you stand against it at each checkpoint. Any way between the
## gates is allowed: knowing the town is the point.
##
## A street run is two gates (a start and a finish, 30-90 s); a race has
## checkpoints between (2-6 km). Both are spots in Activities (kind
## "street_run" or "race"), with a record board like the rest. The start
## is marked by flag posts both sides of the road and a sandwich board
## with the run's name; the checkpoints' and finish's posts stand only
## while you're running it.
##
## A race with "laps" and its finish at its start is a practice loop
## (docs/feel.md): over the line it scores the lap and goes straight on
## into the next, your best lap the ghost, until you stop it (the phone),
## get out or drive off.
##
## A run doesn't start while you're on a job (Jobs.active), and stops if
## you get out, wander far off, take a job, or take so long the town's
## slowest would have done it twice.
##
## A mud run (kind "mud_run", the data's "mud_runs") is off the streets: its
## gates are map editor spots ({"pos": [longitude, latitude], "direction",
## "half"}), the way between them is straight across the ground (through
## the gate's "via" spots, if it has any), the GPS points straight at the
## next gate, and getting out doesn't stop it while you stay within
## ON_FOOT of the truck: winching yourself out is part of the run, and the
## clock keeps going while you do.

## How fast a run's par is driven, on average, unless the run says ("pace",
## m/s): the third of the town's five (Activities.BOARD_SHARE).
const PACE := 16.0
## A gate counts within this of its middle (m), or the road's half width
## and a bit, whichever's more.
const GATE_MIN := 9.0
const GATE_SLACK := 4.0
## A mud run's gates are tighter (its "half" and this): one in a mud hole
## takes you through the mud, not round it on the grass.
const MUD_SLACK := 1.0
## Starting: through the start going at least this (m/s) the right way.
const START_FROM := 4.0
## Off: this much further from the next gate than the last gate was.
const OFF_BY := 450.0
## A mud run carries on while you're on foot this close to its truck (m):
## out with the winch hook (30 m of cable) and a bit.
const ON_FOOT := 45.0
## How far the start's posts and board show (they're the only ones always up).
const START_SEEN := 220.0
## How much of the course past the next gate the GPS shows (m): enough to
## see which way it goes from there before you reach it.
const BEYOND := 700.0

var acts: Activities
var runs: Array[Dictionary] = []
var running := {} ## the spot being run ({} for none)
var _t := 0.0
var _next := 0 ## the gate being driven to
var _lap := 1 ## which lap, on a practice loop
var _splits: Array[float] = []
var _gate_nodes: Array[Node3D] = []
var _clock: ActivityClock
var _ghost: ActivityGhost
var _cool := {} ## id -> true while you're still in its start after a run
var _told_job := ""
var _car: Car ## the car the run started in
var _ui: CanvasLayer


func is_running() -> bool:
	return not running.is_empty()


func setup(a: Activities, data: Dictionary) -> void:
	acts = a
	_ui = CanvasLayer.new()
	_ui.name = "RunUi"
	_ui.layer = 55
	add_child(_ui)
	_clock = ActivityClock.new()
	_ui.add_child(_clock)
	_ghost = ActivityGhost.new()
	_ghost.name = "Ghost"
	add_child(_ghost)
	for d: Dictionary in data.get("street_runs", []):
		_add(d, "street_run")
	for d: Dictionary in data.get("races", []):
		_add(d, "race")
	for d: Dictionary in data.get("mud_runs", []):
		_add(d, "mud_run")


func _add(d: Dictionary, kind: String) -> void:
	var specs: Array = [d.get("start", {})]
	specs.append_array(d.get("checkpoints", []))
	specs.append(d.get("finish", {}))
	var gates: Array[Dictionary] = []
	for spec: Variant in specs:
		var sp := {}
		if spec is Dictionary and (spec as Dictionary).has("pos"):
			var xf := acts.world.edit_xform(spec, 0.0)
			var fwd := -xf.basis.z
			sp = {"at": Vector2(xf.origin.x, xf.origin.z), "dir": Vector2(fwd.x, fwd.z).normalized(),
				"half": float((spec as Dictionary).get("half", 3.0)), "via": _via(spec)}
		elif spec is Dictionary:
			sp = acts.street_point(spec)
		elif spec is Array:
			sp = acts.street_point({"streets": spec})
		elif spec is String and str(spec) == "start" and not gates.is_empty():
			sp = {"at": gates[0]["at"], "dir": gates[0]["dir"], "half": float(gates[0]["half"])}
		if sp.is_empty():
			push_warning("Activities: %s %s: a gate's streets weren't found (%s)" % [kind, d.get("id"), spec])
			return
		var r := float(sp["half"]) + MUD_SLACK if kind == "mud_run" else maxf(GATE_MIN, float(sp["half"]) + GATE_SLACK)
		gates.append({"at": sp["at"], "dir": sp["dir"], "r": r, "half": r - (MUD_SLACK if kind == "mud_run" else GATE_SLACK),
			"via": sp.get("via", PackedVector2Array())})
	# The way between gates, as the GPS finds it: its length sets the par,
	# and its heading at each gate which way the posts stand.
	var net := acts.world.network
	var length := 0.0
	for i in range(1, gates.size()):
		var a: Vector2 = gates[i - 1]["at"]
		var b: Vector2 = gates[i]["at"]
		var way := PackedVector2Array()
		if kind == "mud_run":
			# Straight across the ground, through the gate's via spots.
			way.append(a)
			way.append_array(gates[i]["via"])
			way.append(b)
		else:
			way = Gps.find_route(net, a, b, true)
		var l := 0.0
		for k in range(1, way.size()):
			l += way[k - 1].distance_to(way[k])
		length += l if l > 0.0 else a.distance_to(b) * 1.3
		gates[i]["way"] = way if way.size() >= 2 else PackedVector2Array([a, b])
		# Posts square to the way you arrive.
		var tail := (way[-1] - way[-2]).normalized() if way.size() >= 2 else Vector2.ZERO
		if kind != "mud_run":
			gates[i]["dir"] = tail if tail != Vector2.ZERO else (b - a).normalized()
	if (gates[0]["dir"] as Vector2) == Vector2.ZERO:
		gates[0]["dir"] = ((gates[1]["at"] as Vector2) - (gates[0]["at"] as Vector2)).normalized()
	var s := d.duplicate()
	var at0: Vector2 = gates[0]["at"]
	var par := float(d.get("par", length / float(d.get("pace", PACE))))
	s.merge({"kind": kind, "at": acts.ground(at0), "dir": gates[0]["dir"], "half": float(gates[0]["half"]),
		"gates": gates, "length": length, "par": snappedf(par, 0.1)}, true)
	acts._register(s)
	runs.append(s)
	_place_start(s)


## A mud run gate's "via" spots ([[longitude, latitude], ...]), on the ground.
func _via(spec: Dictionary) -> PackedVector2Array:
	var out := PackedVector2Array()
	for ll: Variant in spec.get("via", []):
		var xf := acts.world.edit_xform({"pos": ll}, 0.0)
		out.append(Vector2(xf.origin.x, xf.origin.z))
	return out


## The start: flag posts either side and a sandwich board on the right
## with the run's name and the town's best.
func _place_start(s: Dictionary) -> void:
	var g: Dictionary = s["gates"][0]
	var holder := Node3D.new()
	holder.name = "Start_" + str(s["id"])
	acts._root.add_child(holder)
	_posts(holder, g)
	var at: Vector2 = g["at"]
	var dir: Vector2 = g["dir"]
	var right := Vector2(-dir.y, dir.x)
	var p := at + right * (float(g["half"]) + 1.6) - dir * 2.0
	PlacedProps.prepare()
	var board := MeshInstance3D.new()
	board.mesh = PlacedProps._meshes.get("sandwich_board")
	board.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(board)
	board.global_transform = Transform3D(Basis(Vector3.UP, StreetProps.yaw_facing(-dir)), acts.ground(p, 0.0))
	WorldLod.limit(board, 1.0)
	var b := Activities.board(s)
	var text := "%s\n%s\nTOWN BEST\n%s" % [str(ActivityLines.KIND_NAMES[s["kind"]]).to_upper(), str(s.get("name", "")).to_upper(),
		Activities.value_text(str(s["kind"]), float(b[0][1]))]
	var label := ActivityProps.words(board, text, Vector3(0, 0.55, 0.17), Vector2(0.46, 0.6), Color(0.95, 0.95, 0.9), true)
	label.outline_size = 18
	label.outline_modulate = Color(0.16, 0.15, 0.14)
	label.rotation.x = -deg_to_rad(16.5)
	label.visibility_range_end = 60.0


## A flag post each side of a gate.
func _posts(holder: Node3D, g: Dictionary) -> void:
	var at: Vector2 = g["at"]
	var dir: Vector2 = g["dir"]
	var right := Vector2(-dir.y, dir.x)
	var w := float(g["half"]) + 0.8
	for side: float in [1.0, -1.0]:
		var p := at + right * side * w
		# The flag hangs into the road from each side.
		var face := -right * side
		var b := Basis(Vector3.UP, StreetProps.yaw_facing(Vector2(-face.y, face.x)))
		ActivityProps.place(holder, "flag_post", Transform3D(b, acts.ground(p, 0.0)))


# --- running -----------------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	var car := acts.player_car()
	if running.is_empty():
		_idle(car)
		return
	if car == null:
		if not _on_foot_by_truck():
			abandon("left")
			return
		car = _car
	var jobs := acts.economy.jobs
	if jobs != null and not jobs.active.is_empty():
		abandon("job")
		return
	_t += delta
	_clock.set_time(_t)
	if car == acts.player_car():
		_ghost.record(car, _t)
	_ghost.at(_t)
	var gates: Array = running["gates"]
	var g: Dictionary = gates[_next]
	var p := Vector2(car.global_position.x, car.global_position.z)
	var at: Vector2 = g["at"]
	if p.distance_to(at) <= float(g["r"]):
		_reached(car)
		return
	var prev: Vector2 = gates[_next - 1]["at"]
	if p.distance_to(at) > prev.distance_to(at) + OFF_BY:
		abandon("far")
		return
	var worst := float(Activities.board(running)[-1][1])
	# A mud run allows for digging out and winching.
	if _t > worst * (4.0 if str(running.get("kind", "")) == "mud_run" else 2.0):
		abandon("slow")


func _idle(car: Car) -> void:
	if car == null or not OnlineFeatures.on("challenges"):
		return
	var p := Vector2(car.global_position.x, car.global_position.z)
	var v := Vector2(car.linear_velocity.x, car.linear_velocity.z)
	for s in runs:
		var g: Dictionary = s["gates"][0]
		var id := str(s["id"])
		var inside := p.distance_to(g["at"]) <= float(g["r"])
		if not inside:
			_cool.erase(id)
			continue
		if _cool.has(id):
			continue
		if v.dot(g["dir"]) < START_FROM:
			continue
		var jobs := acts.economy.jobs
		if jobs != null and not jobs.active.is_empty():
			if _told_job != id:
				_told_job = id
				var hud := acts.economy.hud
				if hud != null and hud.has_method("show_tip"):
					hud.show_tip(ActivityLines.RUN_ON_JOB)
			continue
		start(s, car)
		return


## On a mud run, out of the truck but within ON_FOOT of it (the winch).
func _on_foot_by_truck() -> bool:
	if str(running.get("kind", "")) != "mud_run" or not is_instance_valid(_car):
		return false
	var p: Node = acts.economy.player
	if p == null or not (p is Node3D) or p.get("vehicle") != null:
		return false
	return (p as Node3D).global_position.distance_to(_car.global_position) <= ON_FOOT


## Starts running `s` now, from its start line (`lap` past the first on
## a practice loop, with no card: the last lap's is up).
func start(s: Dictionary, car: Car, lap := 1) -> void:
	running = s
	_car = car
	_lap = lap
	_t = 0.0
	_next = 1
	_splits.clear()
	_cool[str(s["id"])] = true
	_clock.start(str(s.get("name", "")) if lap == 1 else ActivityLines.LOOP_LAP % [str(s.get("name", "")), lap])
	_ghost.begin_recording()
	_ghost.record(car, 0.0)
	_ghost.play(str(s["id"]))
	var holder := Node3D.new()
	holder.name = "Gates"
	acts._root.add_child(holder)
	_gate_nodes.append(holder)
	var gates: Array = s["gates"]
	for i in range(1, gates.size()):
		_posts(holder, gates[i])
	_point_gps()
	var card := BeatCard.find(get_tree())
	if card != null and lap == 1:
		var b := Activities.board(s)
		card.show_beat({"style": "challenge", "company": str(ActivityLines.KIND_NAMES[s["kind"]]), "head": ActivityLines.RUN_START,
			"sub": str(s.get("name", "")), "body": "Town best %s, %s." % [Activities.value_text(str(s["kind"]), float(b[0][1])), str(b[0][0])],
			"quote": (ActivityLines.LOOP_START if bool(s.get("laps", false)) else ActivityLines.RUN_GHOST if _ghost.is_playing() else ""), "secs": 2.5})


func _reached(car: Car) -> void:
	var gates: Array = running["gates"]
	_splits.append(snappedf(_t, 0.01))
	var rec := Activities.record(str(running["id"]))
	var best_splits: Array = rec.get("splits", [])
	if _splits.size() <= best_splits.size():
		_clock.show_split(_t - float(best_splits[_splits.size() - 1]))
	MissionSounds.play(_ui, MissionSounds.coin(), -10.0)
	if _next >= gates.size() - 1:
		_finish(car)
		return
	_next += 1
	_point_gps()


func _point_gps() -> void:
	var gates: Array = running["gates"]
	var last := _next >= gates.size() - 1
	_clock.set_next(ActivityLines.RUN_FINISH if last else ActivityLines.RUN_CHECKPOINT % [_next, gates.size() - 2])
	var gps := Gps.find(get_tree())
	if gps != null:
		gps.set_waypoint(acts.ground(gates[_next]["at"]), ActivityLines.RUN_FINISH if last else ActivityLines.RUN_CHECKPOINT % [_next, gates.size() - 2], "route")
		gps.set_meta("run", true)
		gps.set_beyond(_beyond())
		if str(running.get("kind", "")) == "mud_run":
			gps.set_meta("trail", true) # straight at the gate, not round the streets
			gps.call("reroute_now")


## The course past the gate being driven to, BEYOND metres of it: the next
## legs, and on a practice loop on round into the next lap.
func _beyond() -> PackedVector2Array:
	var gates: Array = running["gates"]
	var loop := bool(running.get("laps", false))
	var out := PackedVector2Array()
	var left := BEYOND
	var i := _next + 1
	while left > 0.0:
		if i >= gates.size():
			if not loop:
				break
			i = 1
		if i == _next:
			break
		var way: PackedVector2Array = gates[i]["way"]
		for k in way.size():
			if k > 0:
				left -= way[k - 1].distance_to(way[k])
			if out.is_empty() or out[-1].distance_to(way[k]) > 0.5:
				out.append(way[k])
			if left <= 0.0:
				break
		i += 1
	return out


func _finish(car: Car) -> void:
	var s := running
	var t := _t
	var splits := _splits.duplicate()
	var lap := _lap
	_end()
	var res := acts.score(s, t, car, str(ActivityLines.LOOP_DONE[mini(lap, ActivityLines.LOOP_DONE.size()) - 1]) % lap if bool(s.get("laps", false)) else "")
	if bool(res["best"]):
		_ghost.save(str(s["id"]), car.model_id, car.paint)
		var recs: Dictionary = Activities._gs().get("records")
		var r: Dictionary = recs.get(str(s["id"]), {})
		r["splits"] = splits
		Activities._gs().call("save_game")
	if bool(s.get("laps", false)) and is_instance_valid(car):
		# Straight on into the next lap, from the line you just crossed.
		start(s, car, lap + 1)


## Gives up the run under way (`why`: a key of ActivityLines.RUN_ABANDONED).
func abandon(why: String) -> void:
	if running.is_empty():
		return
	var s := running
	_end()
	var card := BeatCard.find(get_tree())
	if card != null:
		card.show_beat({"style": "challenge", "company": str(ActivityLines.KIND_NAMES[s["kind"]]), "head": str(s.get("name", "")),
			"body": str(ActivityLines.RUN_ABANDONED.get(why, ActivityLines.RUN_ABANDONED["cancel"])), "secs": 3.0})


func _end() -> void:
	running = {}
	_clock.stop()
	_ghost.stop()
	for n in _gate_nodes:
		if is_instance_valid(n):
			n.queue_free()
	_gate_nodes.clear()
	var gps := Gps.find(get_tree())
	if gps != null and gps.has_meta("run"):
		gps.remove_meta("run")
	if gps != null and gps.has_meta("trail"):
		gps.remove_meta("trail")
		gps.clear()


## For the check tool: where you are in the run.
func next_gate() -> int:
	return _next


func elapsed() -> float:
	return _t


func lap() -> int:
	return _lap
