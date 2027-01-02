extends SceneTree
## A made-up player for testing online play (docs/online.md): joins a server
## with no town at all and drives (or walks) round in a circle, sending
## states as a real game would. tools/net_check.gd starts two; run more by
## hand to fill a server.
##
##   godot --headless --path . --script res://tools/net_bot.gd -- [--host=127.0.0.1:24680]
##       [--name=Bot] [--x=0 --y=0 --z=0] [--radius=30] [--speed=14] [--foot] [--secs=60]
##       [--report=user://net_bot_report.json] [--police] [--say=text]
##       [--model=civique] [--park --yaw=1.57 --out_at=14] [--wanted=2] [--doing=spuddash]
##
## --police: two city police cars on its tail, sirens going (as a wanted
## player's game sends its chase, OnlinePolice).
## --wanted: tells the server it's wanted at that level (its name tag's
## shields); --doing: what it says it's at ("spuddash", "fare"), as a
## player's game does (OnlineWorld.tell_doing).
## --park: stopped at x, y, z facing --yaw, not driving round; --out_at: gets
## out after this long (s) and stands beside the car.
##
## Writes what it heard from the others to --report when it leaves.

var _host := "127.0.0.1"
var _name := "Bot"
var _centre := Vector3.ZERO
var _radius := 30.0
var _speed := 14.0
var _foot := false
var _police := false
var _wanted := 0
var _doing := ""
var _say := ""
var _model := "civique"
var _park := false
var _yaw := 0.0
var _out_at := INF
var _said := false
var _chat_heard := [] ## [who, text] of each line of chat heard
var _police_turn := false
var _secs := 60.0
var _report := "user://net_bot_report.json"
var _t := 0.0
var _send := 0.0
var _joined := false
var _heard := {} ## peer id -> states heard
var _police_heard := {} ## peer id -> the most police cars heard chasing them at once
var _ended := false
var _last := {}
var _t0 := Time.get_ticks_usec() / 1000000.0


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var v := a.get_slice("=", 1)
		if a.begins_with("--host="):
			_host = v
		elif a.begins_with("--name="):
			_name = v
		elif a.begins_with("--x="):
			_centre.x = float(v)
		elif a.begins_with("--y="):
			_centre.y = float(v)
		elif a.begins_with("--z="):
			_centre.z = float(v)
		elif a.begins_with("--radius="):
			_radius = float(v)
		elif a.begins_with("--speed="):
			_speed = float(v)
		elif a.begins_with("--say="):
			_say = a.trim_prefix("--say=")
		elif a.begins_with("--model="):
			_model = v
		elif a.begins_with("--yaw="):
			_yaw = float(v)
		elif a.begins_with("--out_at="):
			_out_at = float(v)
		elif a == "--park":
			_park = true
		elif a == "--police":
			_police = true
		elif a.begins_with("--wanted="):
			_wanted = int(v)
		elif a.begins_with("--doing="):
			_doing = v
		elif a == "--foot":
			_foot = true
			_speed = minf(_speed, 3.0)
		elif a.begins_with("--secs="):
			_secs = float(v)
		elif a.begins_with("--report="):
			_report = v
	_start.call_deferred()


func _start() -> void:
	var online: Node = root.get_node("Online")
	online.token_override = Crypto.new().generate_random_bytes(24).hex_encode()
	online.joined_session.connect(func() -> void:
		_joined = true
		print("BOT %s joined as %d with %d others" % [_name, online.my_id, online.players.size()])
		if not _foot:
			online.say_vehicle({"model": _model, "paint": Color(0.75, 0.2, 0.15), "livery": "", "unit": 0, "parts": [], "seat": "drive"})
		if _wanted > 0:
			online.ask("wanted", {"level": _wanted})
		if _doing != "":
			online.ask("doing", {"what": _doing}))
	online.chat.connect(func(_id: int, who: String, text: String) -> void: _chat_heard.append([who, text]))
	online.join_failed.connect(func(r: String) -> void:
		print("BOT %s couldn't join: %s" % [_name, r])
		_end())
	online.left_session.connect(func(r: String) -> void:
		print("BOT %s left: %s" % [_name, r])
		_end())
	online.join(_host, _name)


func _physics_process(delta: float) -> bool:
	_t += delta
	if _t > _secs:
		_end()
		return true
	var online: Node = root.get_node("Online")
	if not _joined:
		return _ended
	if _say != "" and not _said and _t > 6.0:
		_said = true
		online.say(_say)
	for id: int in online.extras:
		var e: Variant = online.extras[id]
		if e is Array:
			_police_heard[id] = maxi(int(_police_heard.get(id, 0)), maxi(0, (e as Array).size() - 1))
	for id: int in online.states:
		if online.states[id] != _last.get(id):
			_last[id] = online.states[id]
			_heard[id] = int(_heard.get(id, 0)) + 1
	if Engine.get_physics_frames() % 120 == 0:
		_write_report()
	_send += delta
	if _send < 1.0 / 20.0:
		return false
	_send = 0.0
	# Where it is by the wall clock, as the states are stamped (its own
	# frames can come late when the machine's busy).
	var w := _speed / maxf(1.0, _radius)
	var a := (Time.get_ticks_usec() / 1000000.0 - _t0) * w
	var pos := _centre + Vector3(cos(a), 0.0, sin(a)) * _radius
	var vel := Vector3(-sin(a), 0.0, cos(a)) * _speed
	var xf := Transform3D(Basis.looking_at(vel.normalized(), Vector3.UP), pos)
	if _park:
		vel = Vector3.ZERO
		xf = Transform3D(Basis(Vector3.UP, _yaw), _centre)
		if not _foot and _t > _out_at:
			_foot = true
			online.say_vehicle({})
		if _foot:
			xf.origin += xf.basis.x * -1.6
	var mode := OnlineState.FOOT if _foot else OnlineState.DRIVE
	var steer := atan(2.6 / _radius) * -1.0
	var s := {"rpm": 2600.0, "gear": 3, "throttle": 0.35, "steer": steer} if not _park else {"rpm": 800.0, "gear": 1, "throttle": 0.0}
	if mode == OnlineState.FOOT:
		# On foot it walks with the Farmhand up, a shot every 0.6 s
		# (net_check "hands").
		s = {"aim": 1.0, "weapon": "farmhand", "shots": int(_t / 0.6)}
	online._state.rpc_id(1, OnlineState.pack_values(mode, xf, vel, s))
	_police_turn = not _police_turn
	if _police and _police_turn:
		var chase: Array = [Time.get_ticks_usec() / 1000000.0]
		for i in 2:
			var pa := a - (0.35 + 0.3 * i)
			var pp := _centre + Vector3(cos(pa), 0.0, sin(pa)) * _radius
			var pv := Vector3(-sin(pa), 0.0, cos(pa)) * _speed
			var pq := Basis.looking_at(pv.normalized(), Vector3.UP).get_rotation_quaternion()
			chase.append([100 + i, "jaunt", "cps", 11 + i, pp, pq, pv, 2, 0.0])
		online._extras.rpc_id(1, chase)
	return false


func _end() -> void:
	if _ended:
		return
	_ended = true
	_write_report()
	var online: Node = root.get_node("Online")
	online.leave("")
	quit()


func _write_report() -> void:
	var f := FileAccess.open(_report, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify({"name": _name, "joined": _joined, "heard": _heard, "police": _police_heard, "chat": _chat_heard}))
		f.close()
