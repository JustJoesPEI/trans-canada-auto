class_name Jobs
extends Node
## Paid work (docs/design.md sections 6 and 6½): one job at a time, a list
## of stops to get to, paid at the end. Food runs, tows, hauls and supply
## drops are all one of these; what differs is where the stops are and
## what has to be true at each, which the code offering the job says.
##
##   Jobs.find(tree)           the one in the game (Economy's)
##   add_source(kind, fn)      fn(near: Vector3, count: int) -> Array of jobs
##                             on offer of that kind near a point
##   offers(kinds, near, n)    jobs on offer, from the sources of `kinds`
##   start(job) -> String      takes a job: "" if it started, else why not
##   cancel()                  gives it up (no pay)
##   active                    the job under way ({} for none)
##   stop()                    its current stop ({} for none)
##
## A job:
##   kind      "spuddash", "tow", "supplies", "freight"... (counted in
##             GameState.jobs_done when finished)
##   company   who it's for, shown over the title ("SpudDash",
##             "Delayed & Lost")
##   title     "Two dozen eggs to 45 Kent Street"
##   client, line   who wants it and their line of text (optional)
##   pay       base pay ($), before the time, condition and GPS factors
##   estimate  seconds it should take (the time factor's reference)
##   gps       the GPS help: "route", "directions" or "address" (Gps modes;
##             less help pays more: GPS_PAY)
##   needs     Callable(player) -> String: "" if the player can do it now,
##             else why not ("You need a tow truck"); checked at the start
##             (a stop's own `check` holds it there after; optional)
##   condition Callable(job) -> float 0..1 (the pay's condition factor;
##             optional)
##   cargo     what's carried, named on the job panel ("Food"; optional)
##   cargo_state  Callable(job) -> float 0..1, shown beside it as a percent
##   stops     [{name ("Pick up", "Drop off"), address (text, optional),
##              at: Vector3, radius (m, default 12), wait (s held still in
##              it, default 1.5), in_vehicle (default true: you, in a
##              vehicle; false: on foot; null: either), wrong_way (said
##              once if you're in the zone the other way, optional),
##              near + near_radius (a second spot that counts too, such as
##              the building itself; optional), holding (said once when
##              you're in and it starts counting, optional), check: Callable(stop, job) -> bool
##              (optional, more that must be true), hint (what to do there,
##              shown on the HUD: "Back the trailer up to the dock"),
##              on_reach: Callable(stop, job) (optional: load the order,
##              drop the car...)}]
##             and for the beat card (BeatCard, all optional): title (the
##             headline while you head there: "Pick up at Wren's Donuts";
##             default the name), holding_title (while you hold still:
##             "At the window"), arrive + arrive_radius (said once when
##             you get that near the wrong way: still in the car for a
##             stop on foot; default radius + 30 m), stamp (when it's
##             done: "ORDER UP"; default BeatLines.STOP_STAMP), done_line
##             (a note in pen when it's done: "The bag's on the seat")
##   style     the beat card's look (BeatCard.STYLES; default the kind,
##             then the company)
##   done_stamp, cancel_line   the last beat's stamp ("DELIVERED") and
##             what cancelling costs you, in its words (optional)
##   on_finish Callable(job, pay: int) (optional)
##   on_cancel Callable(job) (optional)
##   data      anything the job's own code wants to keep
##
## Pay: pay × time × condition × GPS factor, rounded to the dollar. Time:
## 1.2 at half the estimate or less, 1.0 at it, down to 0.6 at twice it.
## The job's code can add a tip in on_finish (add_money).

signal started(job: Dictionary)
signal stop_reached(job: Dictionary, index: int)
signal finished(job: Dictionary, pay: int)
signal cancelled(job: Dictionary)

const GPS_PAY := {"route": 1.0, "directions": 1.15, "address": 1.35}
const STILL_SPEED := 1.5 ## m/s that counts as stopped in a stop's zone

var player: Node3D
var hud: Node
var active := {}
var index := 0
var _sources := {} ## kind -> Callable
var _t0 := 0.0
var _still := 0.0
var _told := -1 ## the stop whose wrong_way line was said
var _held := -1 ## the stop whose holding line was said
var _timer := 0.0
var _panel: JobPanel
var _card: BeatCard
var _arrived := -1 ## the stop whose arrive line was said


static func find(tree: SceneTree) -> Jobs:
	return tree.get_first_node_in_group("jobs") as Jobs if tree != null else null


## What a job's pay says on the HUD's receipt: who paid it.
static func receipt_note(job: Dictionary) -> String:
	return str(job.get("company", str(job.get("kind", "job")).capitalize()))


func _ready() -> void:
	add_to_group("jobs")


func setup(who: Node3D, h: Node) -> void:
	player = who
	hud = h
	_panel = JobPanel.new()
	_panel.name = "JobPanel"
	_card = BeatCard.new()
	_card.name = "BeatCard"
	if h != null:
		h.add_child(_panel)
		h.add_child(_card)
	else:
		add_child(_panel)
		add_child(_card)


func add_source(kind: String, fn: Callable) -> void:
	_sources[kind] = fn


func offers(kinds: Array, near: Vector3, n := 4) -> Array:
	var out: Array = []
	for k: String in (kinds if not kinds.is_empty() else _sources.keys()):
		if not OnlineFeatures.job_on(k):
			continue # not in the online game yet (OnlineFeatures)
		var fn: Variant = _sources.get(k)
		if fn is Callable and (fn as Callable).is_valid():
			var got: Variant = (fn as Callable).call(near, n)
			if got is Array:
				out.append_array(got)
	return out


func stop() -> Dictionary:
	if active.is_empty() or index >= (active["stops"] as Array).size():
		return {}
	return active["stops"][index]


## Seconds since the job started.
func elapsed() -> float:
	return Time.get_ticks_msec() / 1000.0 - _t0 if not active.is_empty() else 0.0


func start(job: Dictionary) -> String:
	if not active.is_empty():
		return "You're already on a job: %s. Finish it, or cancel it on your phone (Jobs or SpudDash)." % active.get("title", "")
	if (job.get("stops", []) as Array).is_empty():
		return "That job has nowhere to go."
	if not OnlineFeatures.job_on(str(job.get("kind", ""))):
		return OnlineLines.NOT_YET
	var why := _needs(job)
	if why != "":
		return why
	active = job
	index = 0
	_t0 = Time.get_ticks_msec() / 1000.0
	OnlineJobs.started(job) # online, the server's told (it checks before it pays)
	_still = 0.0
	_told = -1
	_held = -1
	_arrived = -1
	point_gps()
	started.emit(job)
	var first := stop()
	var b := _heading(first)
	b["quote"] = str(job.get("client_line", ""))
	if str(b["quote"]) == "" and str(job.get("line", "")) != "":
		b["quote"] = str(job["line"])
	beat(b)
	return ""


func cancel() -> void:
	if active.is_empty():
		return
	var job := active
	# A stop's "hold still" bar goes with it (nothing else would end it now).
	_still = 0.0
	if _card != null:
		_card.end_progress("stop%d" % index)
	active = {}
	_clear_gps(job)
	OnlineJobs.ended(job)
	var cb: Variant = job.get("on_cancel")
	if cb is Callable and (cb as Callable).is_valid():
		(cb as Callable).call(job)
	cancelled.emit(job)
	beat({"head": BeatLines.CANCEL_HEAD, "sub": str(job.get("title", "")), "body": str(job.get("cancel_line", BeatLines.CANCEL_LINE)),
		"stamp": BeatLines.CANCEL_STAMP, "bad": true}, job)


## What the job pays if finished now, and its parts:
## {pay, base, time, condition, gps}.
func pay_now() -> Dictionary:
	if active.is_empty():
		return {}
	var est := maxf(1.0, float(active.get("estimate", 300.0)))
	var r := elapsed() / est
	var time := 1.2 if r <= 0.5 else (lerpf(1.2, 1.0, (r - 0.5) / 0.5) if r <= 1.0 else maxf(0.6, lerpf(1.0, 0.6, (r - 1.0))))
	var cond := 1.0
	var cb: Variant = active.get("condition")
	if cb is Callable and (cb as Callable).is_valid():
		cond = clampf(float((cb as Callable).call(active)), 0.0, 1.0)
	var gps := float(GPS_PAY.get(str(active.get("gps", "route")), 1.0))
	var base := float(active.get("pay", 0))
	return {"pay": roundi(base * time * cond * gps), "base": int(base), "time": time, "condition": cond, "gps": gps}


func _needs(job: Dictionary) -> String:
	var cb: Variant = job.get("needs")
	if cb is Callable and (cb as Callable).is_valid():
		return str((cb as Callable).call(player))
	return ""


func _process(delta: float) -> void:
	if active.is_empty() or player == null or not is_instance_valid(player):
		return
	_timer -= delta
	if _timer > 0.0:
		return
	var step := 0.2
	_timer = step
	var s := stop()
	if s.is_empty():
		return
	var vehicle: Variant = player.get("vehicle")
	var want: Variant = s.get("in_vehicle", true)
	var either := want == null
	var in_vehicle := (vehicle != null) if either else bool(want)
	var body: Node3D = (vehicle as Node3D) if in_vehicle and vehicle is Node3D else player
	var right_way := either or (vehicle != null) == in_vehicle
	var at: Vector3 = s["at"]
	var flat := Vector2(body.global_position.x - at.x, body.global_position.z - at.z).length()
	var near := flat <= float(s.get("radius", 12.0))
	if not near and s.get("near") is Vector3:
		var n: Vector3 = s["near"]
		near = Vector2(body.global_position.x - n.x, body.global_position.z - n.z).length() <= float(s.get("near_radius", 0.0))
	if near and not right_way and _told != index and str(s.get("wrong_way", "")) != "":
		_told = index
		_arrived = index
		beat({"head": BeatLines.WRONG_WAY_HEAD, "sub": str(s.get("name", "")), "body": str(s["wrong_way"]), "warn": true})
	if not right_way and _arrived != index and str(s.get("arrive", "")) != "" \
			and flat <= float(s.get("arrive_radius", float(s.get("radius", 12.0)) + 30.0)):
		_arrived = index
		beat({"head": str(s.get("arrive_title", BeatLines.ARRIVE_HEAD)), "sub": str(s.get("address", s.get("name", ""))), "body": str(s["arrive"]), "warn": true})
	var speed := (body as RigidBody3D).linear_velocity.length() if body is RigidBody3D else (player.get("velocity") as Vector3).length() if player.get("velocity") is Vector3 else 0.0
	var inside := right_way and near and speed < STILL_SPEED
	if inside:
		var cb: Variant = s.get("check")
		if cb is Callable and (cb as Callable).is_valid() and not bool((cb as Callable).call(s, active)):
			inside = false
	_still = _still + step if inside else 0.0
	var wait := float(s.get("wait", 1.5))
	if inside:
		_held = index
		# A bar filling while you hold still, so you know it's counting.
		if _card != null:
			_card.progress("stop%d" % index, _still / wait, _stamped({"head": str(s.get("holding_title", s.get("name", ""))),
				"sub": str(s.get("address", "")), "body": str(s.get("holding", BeatLines.HOLDING))}))
	elif _card != null:
		_card.end_progress("stop%d" % index)
	if _still >= wait:
		_reach()


func _reach() -> void:
	_still = 0.0
	if _card != null:
		_card.end_progress("stop%d" % index)
	var s := stop()
	s["done"] = true
	var cb: Variant = s.get("on_reach")
	if cb is Callable and (cb as Callable).is_valid():
		(cb as Callable).call(s, active)
	if active.is_empty():
		return # on_reach cancelled it
	OnlineJobs.reached(active, index, s)
	stop_reached.emit(active, index)
	index += 1
	if index >= (active["stops"] as Array).size():
		_finish()
		return
	point_gps()
	var b := _heading(stop())
	b["stamp"] = str(s.get("stamp", BeatLines.STOP_STAMP))
	b["quote"] = str(s.get("done_line", ""))
	beat(b)


func _finish() -> void:
	var p := pay_now()
	var pay := int(p.get("pay", 0))
	var job := active
	active = {}
	_clear_gps(job)
	var gs := get_tree().root.get_node("GameState")
	gs.call("add_money", pay, OnlineJobs.why(job), Jobs.receipt_note(job))
	gs.call("add_job_done", str(job.get("kind", "job")))
	var how := BeatLines.ON_TIME
	if float(p.get("time", 1.0)) >= 1.1:
		how = BeatLines.QUICK
	elif float(p.get("time", 1.0)) < 0.9:
		how = BeatLines.SLOW
	var n := (job["stops"] as Array).size()
	var b := _stamped({"head": "+%s" % CarModels.dollars(pay), "sub": str(job.get("title", "")), "body": how,
		"step": n, "steps": n, "_all_done": true}, job)
	b["stamp"] = str(job.get("done_stamp", BeatCard.style(str(b["style"])).get("done_stamp", BeatLines.DONE_STAMP)))
	beat(b, job)
	var cb: Variant = job.get("on_finish")
	if cb is Callable and (cb as Callable).is_valid():
		(cb as Callable).call(job, pay)
	finished.emit(job, pay)


## The GPS to the stop the job under way is at (nothing without one).
func point_gps() -> void:
	var gps := Gps.find(get_tree())
	var s := stop()
	if gps == null or s.is_empty():
		return
	var label := str(s.get("address", ""))
	if label == "":
		label = str(s.get("name", "Job"))
	gps.set_waypoint(s["at"], label, str(active.get("gps", "route")))
	gps.set_meta("job", true)


func _clear_gps(_job: Dictionary) -> void:
	var gps := Gps.find(get_tree())
	if gps != null and gps.has_meta("job"):
		gps.remove_meta("job")
		gps.clear()


## Says a beat of the job on the beat card, in the job's look, with the
## stop you're on (`job`: the job it's about, default the one under way).
func beat(b: Dictionary, job := {}) -> void:
	if job.is_empty():
		job = active
	b = _stamped(b, job)
	if _card != null:
		_card.show_beat(b)
	elif hud != null and hud.has_method("show_title"):
		hud.call("show_title", str(b.get("head", "")), str(b.get("body", "")))


## The job's look and the stop count on a beat.
func _stamped(b: Dictionary, job := {}) -> Dictionary:
	if job.is_empty():
		job = active
	var kind := str(job.get("kind", ""))
	var company := str(job.get("company", kind.capitalize()))
	var st := str(job.get("style", ""))
	if st == "":
		st = kind if BeatCard.STYLES.has(kind) else (company if BeatCard.STYLES.has(company) else "job")
	b["style"] = st
	if not b.has("company"):
		b["company"] = company
	if not b.has("steps"):
		b["steps"] = (job.get("stops", []) as Array).size()
		b["step"] = index + 1
	return b


## The beat for heading to a stop: where, and what to do there.
func _heading(s: Dictionary) -> Dictionary:
	var head := str(s.get("title", s.get("name", BeatLines.NEXT_HEAD)))
	var addr := str(s.get("address", ""))
	return _stamped({"head": head, "sub": addr if addr != "" and not head.contains(addr) else "", "body": str(s.get("hint", ""))})
