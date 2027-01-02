extends SceneTree
## Checks online play end to end on this machine (docs/online.md): starts a
## dedicated server and two test players (tools/net_bot.gd, one driving
## round the spawn, one walking), loads the town, joins as a third, and
## checks what it sees and what they saw:
##
##   godot --headless --fixed-fps 60 --path . --script res://tools/net_check.gd -- [--port=24690] [--secs=12]
##
##   join      welcomed, the two others listed, our account the server's
##   remotes   both drawn; the driver in a real car on rails, locked to us
##   hands     the walker's weapon (the Farmhand) up in its hands, and each
##             shot they fire shown
##   smooth    the driver's car moves without jumps or stops (it's placed
##             a tenth of a second behind, between states)
##   police    the driver's chase (OnlinePolice) drawn, sirens going
##   money     paid through the server: what it says we have
##   job       a run done for real paid after the server's check; a fake not
##   pause     a menu holds us online instead of stopping the town
##   heard     the test players got our states, and our own police car
##   status    the title's look at the town before joining
##   chat      a line from another player, the server's filter, pings
##   names     the name filter
##   quick     quick chat on a controller's D-pad
##   menu      online only: the pause menu has Leave town
##   title     leaving goes back to the title
##   leave     back to this machine's own save, the others gone
##
## One "NET" line per check; fails (exit code 1) if any fails.

var _main: Node
var _fail := false
var _pids: Array[int] = []
var _gs: Node
var _on: Node


func _initialize() -> void:
	_run.call_deferred()


func _check(name: String, ok: bool, detail: String) -> void:
	print("NET %-8s %s  %s" % [name, "ok" if ok else "FAIL", detail])
	if not ok:
		_fail = true


func _run() -> void:
	_gs = root.get_node("GameState")
	_on = root.get_node("Online")
	var port := 24690
	var secs := 12.0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--port="):
			port = int(a.trim_prefix("--port="))
		elif a.begins_with("--secs="):
			secs = float(a.trim_prefix("--secs="))
	var exe := OS.get_executable_path()
	var dir := ProjectSettings.globalize_path("res://")
	_pids.append(OS.create_process(exe, ["--headless", "--path", dir, "res://scenes/net/server.tscn", "--", "--server", "--port=%d" % port]))

	TrafficManager.autostart = false
	PedestrianManager.autostart = false
	_main = load("res://scenes/main.tscn").instantiate()
	root.add_child(_main)
	current_scene = _main
	await process_frame
	var world: WorldBuilder = _main.get_node("World")
	if not world.is_built:
		await world.built
	for i in 30:
		await process_frame
	var player: PlayerController = _main.get("player")
	var spawn := player.global_position
	var local_money: int = _gs.money
	var reports := [ProjectSettings.globalize_path("user://net_bot_driver.json"), ProjectSettings.globalize_path("user://net_bot_walker.json")]
	for r in reports:
		DirAccess.remove_absolute(r)
	var host := "127.0.0.1:%d" % port
	_pids.append(OS.create_process(exe, ["--headless", "--path", dir, "--script", "res://tools/net_bot.gd", "--",
		"--host=" + host, "--name=Driver", "--x=%f" % spawn.x, "--y=%f" % (spawn.y + 0.4), "--z=%f" % spawn.z,
		"--radius=25", "--speed=12", "--police", "--say=evening all, what the fuck, you nigger", "--secs=%f" % (secs + 25.0), "--report=" + reports[0]]))
	_pids.append(OS.create_process(exe, ["--headless", "--path", dir, "--script", "res://tools/net_bot.gd", "--",
		"--host=" + host, "--name=Walker", "--foot", "--x=%f" % (spawn.x + 6.0), "--y=%f" % spawn.y, "--z=%f" % spawn.z,
		"--radius=4", "--secs=%f" % (secs + 25.0), "--report=" + reports[1]]))
	# Let the bots in first.
	await create_timer(3.0).timeout

	# status: the title asks how the town is, without joining.
	# (Asked again until both test players are in: on a busy machine they
	# take a while.)
	var heard_status := [null]
	_on.status_heard.connect(func(got: Dictionary) -> void: heard_status[0] = got)
	_on.set_name_and_address(_on.my_name, host)
	var tw := 0.0
	var st: Dictionary = {}
	while tw < 45.0 and int(st.get("players", -1)) < 2:
		heard_status[0] = null
		_on.peek()
		while heard_status[0] == null and tw < 45.0:
			await physics_frame
			tw += 1.0 / 60.0
		st = heard_status[0] if heard_status[0] != null else {}
		await create_timer(0.5).timeout
		tw += 0.5
	_check("status", int(st.get("players", -1)) == 2 and int(st.get("max", 0)) == OnlineState.MAX_PLAYERS and not _on.online() and _on._peer == null,
		"the town said %s before we joined, and we let go" % str(st))

	# join (as a name that's taken: we're "Walker 2")
	var chat_seen: Array = []
	_on.chat.connect(func(id: int, who: String, text: String) -> void: chat_seen.append([id, who, text]))
	_on.token_override = Crypto.new().generate_random_bytes(24).hex_encode()
	var result := [""]
	_on.joined_session.connect(func() -> void: result[0] = "joined", CONNECT_ONE_SHOT)
	_on.join_failed.connect(func(r: String) -> void: result[0] = "failed: " + r, CONNECT_ONE_SHOT)
	_on.join(host, "Walker")
	var t := 0.0
	while result[0] == "" and t < 15.0:
		await physics_frame
		t += 1.0 / 60.0
	_check("join", result[0] == "joined" and _on.players.size() == 2 and _gs.online and _gs.money == OnlineServer.START_MONEY and _on.my_name == "Walker 2",
		"%s as %s, %d others, online save %s, $%d" % [result[0], _on.my_name, _on.players.size(), _gs.online, _gs.money])
	if result[0] != "joined":
		_finish()
		return

	# menu: online only; in town, the pause menu has Leave town, not Play alone.
	var menu: Node = root.get_node_or_null("TitleMenu")
	if menu != null:
		await process_frame
		if not bool(menu.get("_started")):
			menu.call("_resume") # (past the first-time welcome)
		menu.call("_show", false)
		var pause_ok: bool = (menu.get("_online") as Button).visible and not (menu.get("_alone") as Button).visible and (menu.get("_play") as Button).text == "Resume"
		menu.call("_resume")
		_check("menu", pause_ok and bool(menu.get("_started")), "the pause menu offers Leave town and Resume, and play goes on")

	# remotes
	await create_timer(1.5).timeout
	var ow := OnlineWorld.find(self)
	var driver: OnlineRemote = null
	var walker: OnlineRemote = null
	if ow != null:
		for id: int in ow.remotes:
			var r: OnlineRemote = ow.remotes[id]
			if str(r.info.get("name")) == "Driver":
				driver = r
			elif str(r.info.get("name")) == "Walker":
				walker = r
	var car_ok := driver != null and driver.car != null and driver.car.net_puppet and driver.car.rail and driver.car.owner_id != "local"
	_check("remotes", driver != null and walker != null and driver.visible and walker.visible and car_ok and walker.car == null,
		"driver %s (car %s), walker %s" % [driver != null and driver.visible, car_ok, walker != null and walker.visible])
	# hands (watched for 3 s by the wall clock: the walker's states come
	# in real time, and --fixed-fps frames can run faster)
	var kicks := 0
	if walker != null:
		var last := int(walker.get("_shots"))
		var until := Time.get_ticks_msec() + 3000
		while Time.get_ticks_msec() < until:
			await process_frame
			var now := int(walker.get("_shots"))
			if now != last:
				kicks += 1
				last = now
	var in_hands := walker != null and walker.model.weapon_id == "farmhand" and walker.model.aim > 0.9
	_check("hands", in_hands and kicks >= 2, "the walker holds %s (aim %.2f), %d shots seen in 3 s (one each 0.6 s sent)" % [
		walker.model.weapon_id if walker != null else "-", walker.model.aim if walker != null else 0.0, kicks])

	# smooth: watch the driver's car for a few seconds.
	if driver != null and driver.car != null:
		# Other players move on the wall clock (their states are stamped
		# with it), not on this game's frames (--fixed-fps runs them as
		# fast as it can): measured against the time that really went by.
		var last := driver.car.global_position
		var last_us := Time.get_ticks_usec()
		var start_us := last_us
		var worst := 0.0
		var stopped := 0
		var bumps := 0
		var stalls := 0
		var steps := 0
		var dist := 0.0
		while Time.get_ticks_usec() - start_us < int(secs * 0.4 * 1000000.0):
			await process_frame
			var now := Time.get_ticks_usec()
			var dt := (now - last_us) / 1000000.0
			last_us = now
			var p := driver.car.global_position
			var step := p.distance_to(last)
			# How far off a steady 12 m/s this frame was (m), in frames that
			# came on time (a frame this machine took over 50 ms on, loading
			# the town, is its own stall, not the smoothing's).
			if dt > 0.05:
				stalls += 1
			else:
				worst = maxf(worst, absf(step - 12.0 * dt))
				if absf(step - 12.0 * dt) > 0.3:
					bumps += 1
					print("NET bump: step %.2f m in %.3f s; their latest state %.3f s old" % [step, dt, driver._track.age()])
			dist += step
			if step < 0.0005 and dt > 0.004:
				stopped += 1
			last = p
			steps += 1
		var wall := (Time.get_ticks_usec() - start_us) / 1000000.0
		var speed := dist / maxf(0.001, wall)
		# (A lost second on this busy machine is eased across, not jumped:
		# a frame or two up to a metre off steady is that easing.)
		_check("smooth", worst < 1.0 and bumps <= steps / 100 and stopped < steps / 20 and absf(speed - 12.0) < 2.5,
			"%.1f m/s over %.1f s (sent 12), worst frame %.2f m off steady (%d over 0.3 m), %d of %d frames still, %d stalls here, speed shown %.1f m/s" % [speed, wall, worst, bumps, stopped, steps, stalls, driver.car.speed])
	else:
		_check("smooth", false, "no car to watch")

	# police: the driver's chase (two cars, sirens going) drawn here, and
	# seen by this town's traffic as sirens to give way to.
	var chase := driver.police.count() if driver != null and driver.police != null else 0
	var sirens := 0
	if chase > 0:
		for key: int in driver.police.cars:
			var pc: Car = driver.police.cars[key]["car"]
			if pc.police is PoliceGear and (pc.police as PoliceGear).mode == PoliceGear.Mode.SIREN and pc.livery == "cps":
				sirens += 1
	_check("police", chase == 2 and sirens == 2, "%d police cars drawn behind the driver, %d with sirens going" % [chase, sirens])

	# chat: the driver's line came, the slur starred by the server, the
	# swearing left for each player to star or not; pings for everyone.
	var tc := 0.0
	while not chat_seen.any(func(c: Array) -> bool: return str(c[1]) == "Driver") and tc < 12.0:
		await create_timer(0.25).timeout
		tc += 0.25
	var line := ""
	for c: Array in chat_seen:
		if str(c[1]) == "Driver":
			line = str(c[2])
	_check("chat", line.begins_with("evening all, what the fuck, you ") and not line.contains("nigger") and line.ends_with("******")
		and OnlineFilter.for_me(line, true).contains("****,") and chat_seen.any(func(c: Array) -> bool: return int(c[0]) == 0),
		"heard \"%s\" (starred for those who'd rather: \"%s\"), and the game's own lines" % [line, OnlineFilter.for_me(line, true)])
	_on.say("hello from the checker")
	# Quick chat on a controller: D-pad left, then right says page one's
	# second line; the phone doesn't open on the way.
	var pad := func(b: JoyButton) -> void:
		var ev := InputEventJoypadButton.new()
		ev.button_index = b
		ev.pressed = true
		Input.parse_input_event(ev)
		await process_frame
		var up := ev.duplicate() as InputEventJoypadButton
		up.pressed = false
		Input.parse_input_event(up)
		await process_frame
	await pad.call(JOY_BUTTON_DPAD_LEFT)
	var quick_up := OnlineChat.quick_is_open()
	await pad.call(JOY_BUTTON_DPAD_LEFT)
	await pad.call(JOY_BUTTON_DPAD_LEFT)
	await pad.call(JOY_BUTTON_DPAD_LEFT) # (round the pages, back to the first)
	await pad.call(JOY_BUTTON_DPAD_UP)
	var phone := Phone.find(self)
	var phone_open := phone != null and bool(phone.get("is_open"))
	var quick_line := str(OnlineLines.QUICK[0][1])
	var tq := 0.0
	while not chat_seen.any(func(c: Array) -> bool: return str(c[2]) == quick_line) and tq < 5.0:
		await create_timer(0.25).timeout
		tq += 0.25
	_check("quick", quick_up and not OnlineChat.quick_is_open() and not phone_open and chat_seen.any(func(c: Array) -> bool: return str(c[2]) == quick_line),
		"D-pad left showed quick chat, up said \"%s\", and the phone stayed shut" % quick_line)
	# (Sent every two seconds, unreliably: on a busy machine some go missing.)
	var until := Time.get_ticks_msec() + 8000
	while _on.pings.size() != 3 and Time.get_ticks_msec() < until:
		await process_frame
	_check("pings", _on.pings.size() == 3 and int(_on.pings.get(_on.my_id, -1)) >= 0, "pings %s" % str(_on.pings))
	_check("names", OnlineFilter.name_ok("Dickson") and OnlineFilter.name_ok("Grapefruit") and not OnlineFilter.name_ok("xXfuckXx") and not OnlineFilter.name_ok("n1gger") and not OnlineFilter.name_ok("big dick"),
		"Dickson and Grapefruit fine; xXfuckXx, n1gger and big dick not")

	# money
	_gs.add_money(250, "check")
	t = 0.0
	while t < 3.0:
		await physics_frame
		t += 1.0 / 60.0
	var paid: int = _gs.money
	_gs.add_money(1000000, "a cheat")
	t = 0.0
	while t < 3.0:
		await physics_frame
		t += 1.0 / 60.0
	_check("money", paid == OnlineServer.START_MONEY + 250 and _gs.money <= OnlineServer.START_MONEY + OnlineServer.EARN_PER_MINUTE,
		"$%d after $250, $%d after asking for a million" % [paid, _gs.money])

	# job: a run done for real is paid through the server's check (the
	# minute's limit is used up by the million above, so only a checked job
	# pays now); one claimed without going is not.
	var jobs := Jobs.find(self)
	var job_ok := false
	var job_detail := "no Jobs"
	if jobs != null:
		var here := player.global_position
		var a := here + Vector3(30.0, 0.0, 0.0)
		var b := here + Vector3(30.0, 0.0, 30.0)
		# (A kind that's in the online game, OnlineFeatures: anything else is turned away.)
		var run := {"kind": SpudDash.KIND, "title": "A check run", "pay": 200, "estimate": 120.0, "gps": "route",
			"stops": [{"name": "Pick up", "at": a, "radius": 6.0, "wait": 0.6, "in_vehicle": null},
				{"name": "Drop off", "at": b, "radius": 6.0, "wait": 0.6, "in_vehicle": null}]}
		var before: int = _gs.money
		var why := jobs.start(run)
		for at: Vector3 in [a, b]:
			await _real(1.5) # (no teleporting faster than a car: the server checks, by its clock)
			player.place(Transform3D(Basis(), at))
			var waited := 0.0
			var was := jobs.index
			while jobs.index == was and not jobs.active.is_empty() and waited < 4.0:
				await _real(0.1)
				waited += 0.1
		await _real(2.0)
		var got: int = _gs.money - before
		# The cheat: a job taken, nowhere gone, the pay asked for.
		var fake := {"kind": "check", "title": "A fake", "pay": 200, "estimate": 120.0,
			"stops": [{"name": "Pick up", "at": here + Vector3(400.0, 0.0, 0.0)}, {"name": "Drop off", "at": here + Vector3(900.0, 0.0, 0.0)}]}
		OnlineJobs.started(fake)
		var before_fake: int = _gs.money
		_gs.add_money(300, OnlineJobs.why(fake))
		await _real(2.0)
		var faked: int = _gs.money - before_fake
		job_ok = why == "" and got == 240 and faked == 0
		job_detail = "a real run paid $%d (expected $240), a fake one $%d" % [got, faked]
	_check("job", job_ok, job_detail)

	# pause
	GamePause.set_paused(self, true)
	await physics_frame
	var held := not paused and GamePause.held() and not player.input_enabled
	GamePause.set_paused(self, false)
	await physics_frame
	_check("pause", held and not GamePause.held(), "town running %s, held %s" % [not paused, held])

	# Our own chase: a city unit beside us, siren going, sent to the others
	# (OnlinePolice.pack), for "heard" below.
	var dispatcher: Node = _main.get_node_or_null("Police")
	var ours: PoliceUnit = null
	if dispatcher != null:
		ours = dispatcher.new_unit("city")
		var at := player.global_position + Vector3(8.0, 0.4, 0.0)
		ours.place_physical(Transform3D(Basis(), at), _main)
		if ours.car != null and ours.car.police is PoliceGear:
			(ours.car.police as PoliceGear).set_mode(PoliceGear.Mode.SIREN)

	# heard: the bots write what they've heard every couple of seconds.
	var me: int = _on.my_id
	# (Every 120 of their frames: on a busy machine, slower than two
	# seconds, so it's asked again for up to eight, by the wall clock: the
	# bots run in real time, this at --fixed-fps 60, much faster headless,
	# and eight of its seconds were 1.4 real ones in CI, often before either
	# bot had written a report with our police in it.)
	var heard := []
	var waited := 0.0
	while waited < 8.0:
		await _real(0.5)
		waited += 0.5
		heard = []
		for r in reports:
			var got := 0
			var cops := 0
			if FileAccess.file_exists(r):
				var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(r))
				if data is Dictionary:
					got = int((data["heard"] as Dictionary).get(str(me), 0))
					cops = int((data.get("police", {}) as Dictionary).get(str(me), 0))
			heard.append(got)
			heard.append(cops)
		if heard[0] > 40 and heard[2] > 40 and heard[1] >= 1 and heard[3] >= 1 and _bot_heard_chat(reports):
			break
	_check("heard", heard[0] > 40 and heard[2] > 40 and heard[1] >= 1 and heard[3] >= 1 and _bot_heard_chat(reports),
		"the driver heard %d of our states and %d police car after us, the walker %d and %d; both our chat %s" % (heard + [_bot_heard_chat(reports)]))
	_on.leave("")
	await create_timer(0.5).timeout
	_check("leave", not _gs.online and _gs.money == local_money and (ow == null or ow.remotes.is_empty()),
		"online save %s, $%d (was $%d alone), %d others drawn" % [_gs.online, _gs.money, local_money, ow.remotes.size() if ow != null else -1])
	if menu != null:
		var back: bool = bool(menu.get("_open")) and not bool(menu.get("_started")) and (menu.get("_play") as Button).text == "Play" \
			and not (menu.get("_online") as Button).visible and paused
		_check("title", back, "leaving puts you back at the title, the town stopped, Play to join again")
	for pid in _pids.slice(1):
		OS.kill(pid)
	await create_timer(0.5).timeout
	_finish()


## Waits `secs` by the wall clock. This runs at --fixed-fps 60, so its
## own timers run on game time, faster than real time headless; the
## server and the bots go by real time.
func _real(secs: float) -> void:
	var until := Time.get_ticks_msec() + int(secs * 1000.0)
	while Time.get_ticks_msec() < until:
		await process_frame


func _bot_heard_chat(reports: Array) -> bool:
	for r: String in reports:
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(r)) if FileAccess.file_exists(r) else null
		if not data is Dictionary or not (data.get("chat", []) as Array).any(func(c: Array) -> bool: return str(c[0]) == "Walker 2" and str(c[1]) == "hello from the checker"):
			return false
	return true


func _finish() -> void:
	for pid in _pids:
		OS.kill(pid)
	print("NET %s" % ("FAILED" if _fail else "all ok"))
	quit(1 if _fail else 0)
