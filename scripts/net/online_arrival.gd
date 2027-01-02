class_name OnlineArrival
extends Node
## The first minute in town, online (OnlineWorld makes one on coming in).
## Before, you stood facing your car's bumper with nothing to do and
## nobody in sight; now:
##
##   * At the Visitor Centre (no home of your own yet), someone's already
##     at the curb waving for a ride (RideFares.wave_near), and a tip says
##     which car's yours. Money inside the first minute.
##   * The others: once their states are in (LOOK_AFTER), where each one is
##     and what they're at ("Dana is on Water Street, and so are the
##     police."), the best on the news sign and the lot in chat; and for
##     POINT_FOR they wait at the minimap's edge, pointing the way
##     (Minimap.point_players). The first reason to drive is to find them.
##   * A grace: other players' cars pass through you and yours until you've
##     left the lot (LOT) or GRACE is up, so nobody waits at the Visitor
##     Centre to ram whoever comes in. (Paint isn't shared online yet.)
##     Anything still overlapping when it ends is let go once it's apart.
##   * SpudDash, pointed out once (the Jobs app's own line): after your
##     first fare's paid, or after SPUD_TIP_AFTER if you've not had one. On
##     the screen, never a phone ringing (docs/voice.md: missions are found).
##     The first orders you see have the nearest kitchen in them
##     (SpudDash.nearest_first).
## The words are OnlineLines'.

## s after coming in before saying where the others are (their states in).
const LOOK_AFTER := 2.5
## s the others are pointed at from the minimap's edge.
const POINT_FOR := 60.0
## The grace: this long at most (s), or till you're this far from where
## you came in (m).
const GRACE := 45.0
const LOT := 60.0
## s in town with no fare before SpudDash is pointed out anyway.
const SPUD_TIP_AFTER := 120.0
## Named one by one in chat; the rest are counted.
const MOST_NAMED := 4
## m from the start: "at the Visitor Centre" rather than a street.
const AT_START := 80.0

var world: WorldBuilder
var player: PlayerController
var hud: Hud
var online_world: OnlineWorld
var at_visitor_centre := false
## For tests: the lines said about the others, the fare put out.
var said: Array[String] = []
var waved := false

var _t := 0.0
var _came_in := Vector3.ZERO
var _looked := false
var _grace := true
var _spud_tipped := false
var _fares: RideFares = null
## [our Car or the player's body, their Car]: let through each other.
var _through: Array[Array] = []


func setup(w: WorldBuilder, p: PlayerController, h: Hud, ow: OnlineWorld, visitor_centre: bool) -> void:
	world = w
	player = p
	hud = h
	online_world = ow
	at_visitor_centre = visitor_centre


func _ready() -> void:
	name = "OnlineArrival"
	_came_in = player.global_position if player != null else Vector3.ZERO
	var pm := _pedestrians()
	if pm != null:
		_fares = pm.fares
	if at_visitor_centre:
		_put_out_fare()
	var spud := _spuddash()
	if spud != null:
		spud.nearest_first = true
		spud.offers.clear() # (made afresh the next time anyone looks)


func _process(delta: float) -> void:
	_t += delta
	if not _looked and _t >= LOOK_AFTER:
		_looked = true
		_say_where_everyone_is()
	if not _spud_tipped and _t > 8.0:
		var rode := _fares != null and _fares.rides > 0 and _fares.rider == null
		var idle := _t > SPUD_TIP_AFTER and (_fares == null or (_fares.rider == null and _fares.hailer == null))
		if rode or idle:
			_spud_tipped = true
			if hud != null and not _on_a_job():
				hud.show_tip(OnlineLines.spuddash_tip(hud.key_for("phone")))
	if _spud_tipped and not _grace and _through.is_empty():
		queue_free()


func _physics_process(_delta: float) -> void:
	if _grace and player != null:
		var left := player.global_position.distance_to(_came_in) > LOT
		if _t > GRACE or left:
			_grace = false
		else:
			_keep_apart()
	if not _grace:
		_let_go_when_apart()


# --- the fare ----------------------------------------------------------------------------------

func _put_out_fare() -> void:
	if _fares == null or player == null:
		return
	var at := Vector2(player.global_position.x, player.global_position.z)
	waved = _fares.wave_near(at)
	if waved and hud != null:
		var car := _your_car()
		hud.show_tip(OnlineLines.fare_tip(car.display_name() if car != null else ""))


## The car waiting for you at the start (the nearest of yours).
func _your_car() -> Car:
	var main := get_tree().current_scene
	var best: Car = null
	var best_d := 40.0
	for c: Variant in main.get("cars") if main != null and main.get("cars") is Array else []:
		if c is Car and is_instance_valid(c) and (c as Car).owner_id == "local":
			var d := (c as Car).global_position.distance_to(player.global_position)
			if d < best_d:
				best_d = d
				best = c
	return best


# --- where everyone is -------------------------------------------------------------------------

func _say_where_everyone_is() -> void:
	if online_world == null:
		return
	var others: Array[Array] = [] # [interest, distance, line]
	for id: int in online_world.remotes:
		var r: OnlineRemote = online_world.remotes[id]
		if not is_instance_valid(r) or not r.visible:
			continue
		var at := r.car.global_position if r.car != null else r.global_position
		var d := at.distance_to(player.global_position) if player != null else 0.0
		var line := where_is(r.info, at, r.car, d)
		var interest := 0
		if int(r.info.get("wanted", 0)) > 0:
			interest = 3
		elif str(r.info.get("doing", "")) != "":
			interest = 2
		elif d < AT_START:
			interest = 1
		others.append([interest, d, line])
	if others.is_empty():
		return
	others.sort_custom(func(a: Array, b: Array) -> bool:
		return a[0] > b[0] or (a[0] == b[0] and a[1] < b[1]))
	for i in mini(others.size(), MOST_NAMED):
		said.append(str(others[i][2]))
	if others.size() > MOST_NAMED:
		said.append(OnlineLines.and_more(others.size() - MOST_NAMED))
	var net := OnlineState.net()
	if net != null:
		for line in said:
			net.chat.emit(0, "", line)
	if hud != null:
		hud.show_title(OnlineLines.arrived_title(), OnlineLines.arrived_where(online_world.remotes.size(), said[0]))
	var mm := Minimap.find(get_tree())
	if mm != null:
		mm.point_players(POINT_FOR)


## A line about another player: where they are and what they're at.
func where_is(info: Dictionary, at: Vector3, car: Car, d: float) -> String:
	var who := str(info.get("name", "Someone"))
	var street := street_at(world, Vector2(at.x, at.z))
	if d < AT_START:
		return OnlineLines.here(who)
	var vehicle := car.display_name() if car != null and is_instance_valid(car) else ""
	return OnlineLines.where(who, street, int(info.get("wanted", 0)), str(info.get("doing", "")), vehicle)


## The name of the proper street nearest `p` (m), or "".
static func street_at(w: WorldBuilder, p: Vector2, reach := 60.0) -> String:
	if w == null or w.network == null:
		return ""
	var best := ""
	var best_d := reach
	for e in w.network.edges_near(Rect2(p - Vector2.ONE * reach, Vector2.ONE * reach * 2.0)):
		if e.name == "" or e.minor:
			continue
		for i in range(e.points.size() - 1):
			var d := p.distance_to(Geometry2D.get_closest_point_to_segment(p, e.points[i], e.points[i + 1]))
			if d < best_d:
				best_d = d
				best = e.name
	return best


## Where someone coming into town turned up, for the others' word on it:
## "at the Visitor Centre", "on Water Street", or "".
static func where_arrived(w: WorldBuilder, at: Vector3) -> String:
	if w == null or not w.is_built:
		return ""
	if w.default_spawn().origin.distance_to(at) < AT_START:
		return OnlineLines.AT_VISITOR_CENTRE
	var street := street_at(w, Vector2(at.x, at.z))
	return OnlineLines.on_street(street) if street != "" else ""


# --- the grace ---------------------------------------------------------------------------------

## Theirs and ours let through each other while the grace lasts.
func _keep_apart() -> void:
	var ours: Array[PhysicsBody3D] = [player]
	if player.vehicle is Car:
		ours.append(player.vehicle as Car)
	var yours := _your_car()
	if yours != null and not ours.has(yours):
		ours.append(yours)
	for id: int in online_world.remotes:
		var r: OnlineRemote = online_world.remotes[id]
		if not is_instance_valid(r):
			continue
		for theirs: Car in [r.car, r.parked]:
			if theirs == null or not is_instance_valid(theirs):
				continue
			for o: PhysicsBody3D in ours:
				if not theirs in o.get_collision_exceptions():
					if o is Car:
						(o as Car).pass_through(theirs, true)
					else:
						o.add_collision_exception_with(theirs)
					_through.append([o, theirs])


## After the grace: each pair let go once it's apart.
func _let_go_when_apart() -> void:
	for i in range(_through.size() - 1, -1, -1):
		var o: Variant = _through[i][0]
		var theirs: Variant = _through[i][1]
		if not is_instance_valid(o) or not is_instance_valid(theirs):
			_through.remove_at(i)
			continue
		var apart := false
		if o is Car:
			apart = not OnlineRemote._touching(o as Car, theirs as Car)
		else:
			apart = _clear_of((o as Node3D).global_position, theirs as Car)
		if apart:
			if o is Car:
				(o as Car).pass_through(theirs as Car, false)
			else:
				(o as PhysicsBody3D).remove_collision_exception_with(theirs as Car)
			_through.remove_at(i)


## Someone on foot at `at` is clear of car `c`: outside its plan by a step.
static func _clear_of(at: Vector3, c: Car) -> bool:
	if absf(at.y - c.global_position.y) > 3.0:
		return true
	var plan := OnlineRemote._plan(c)
	var p := Vector2(at.x, at.z)
	if Geometry2D.is_point_in_polygon(p, plan):
		return false
	for i in plan.size():
		if p.distance_to(Geometry2D.get_closest_point_to_segment(p, plan[i], plan[(i + 1) % plan.size()])) < 0.8:
			return false
	return true


func in_grace() -> bool:
	return _grace


# --- finding things ----------------------------------------------------------------------------

func _pedestrians() -> PedestrianManager:
	var main := get_tree().current_scene
	if main == null:
		return null
	for c in main.get_children():
		if c is PedestrianManager:
			return c
	return null


func _spuddash() -> SpudDash:
	var eco := get_tree().current_scene.get_node_or_null("Economy") if get_tree().current_scene != null else null
	if eco == null:
		return null
	for c in eco.get_children():
		if c is SpudDash:
			return c
	return null


func _on_a_job() -> bool:
	var jobs := Jobs.find(get_tree())
	return jobs != null and not jobs.active.is_empty()
