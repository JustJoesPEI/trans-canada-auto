extends SceneTree
## What the squeal (CarAudio) and the controller's motors (DriveRumble) do
## as the tyres come up to their limit and go past it (docs/feel.md, "What
## tells you"): on a flat pad, a car held at a speed while the stick is
## wound in slowly from straight to full lock, no steering help, as a
## controller player feels for the limit in a long corner.
##
##   godot --headless --fixed-fps 60 --path . --script res://tools/limit_feel.gd -- [--car=civique] [--kmh=60] [--trace]
##
## Says, at a share of the most the car pulled sideways (its peak: where
## more stick stops pulling it round any harder), how hard
## the tyres were sliding (the squeal's measure: each by its load), the
## squeal's level and the two
## motors. The aim: a hint you can hear and feel by nine tenths of the
## peak, more at the peak, and the big motor and the full squeal only once
## it's past and the grip's falling away. One "LIMIT" line per moment;
## exits 1 if there's no hint at nine tenths, the squeal or the big motor
## is in full at 95%, or past the peak there's too little of either.

var _pad: StaticBody3D
var _driver := Node3D.new()


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := {}
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	var ids := str(args.get("car", "civique")).split(",")
	var kmh := float(args.get("kmh", "60"))
	_pad = StaticBody3D.new()
	_pad.collision_layer = Layers.GROUND
	var bs := BoxShape3D.new()
	bs.size = Vector3(3000, 2, 3000)
	var cs := CollisionShape3D.new()
	cs.shape = bs
	cs.position = Vector3(0, -1, 0)
	_pad.add_child(cs)
	root.add_child(_pad)
	root.add_child(_driver)
	InputDevice.controller = true
	AimSettings.ensure_loaded()
	AimSettings.vibration = true
	DriveRumble.record = true
	var ok := true
	for id in ids:
		ok = await _try(id, kmh, args.has("trace")) and ok
	quit(0 if ok else 1)


func _try(id: String, kmh: float, trace: bool) -> bool:
	var car := Car.new()
	car.model_id = id
	root.add_child(car)
	car.global_transform = Transform3D(Basis.IDENTITY, Vector3(0, 0.3, 0))
	car.driver = _driver
	car.steer_assist = 0
	car.traction_assist = 0
	car.stick_steer = 1
	var cam := Camera3D.new()
	car.add_child(cam)
	cam.position = Vector3(0, 2.0, 6.0)
	cam.current = true
	var audio: CarAudio = null
	for c in car.get_children():
		if c is CarAudio:
			audio = c
	for i in 60:
		await physics_frame
	# Up to speed, straight.
	car.linear_velocity = -car.global_basis.z * kmh / 3.6
	var dt := 1.0 / Engine.physics_ticks_per_second
	var rows: Array[Array] = [] # [stick, g, skid, squeal, weak, strong]
	var prev_v := car.linear_velocity
	var g_s := 0.0
	var t := 0.0
	const WIND := 8.0 # s from straight to full lock
	while t < WIND + 1.0:
		await physics_frame
		t += dt
		var stick := clampf(t / WIND, 0.0, 1.0)
		Input.action_press("steer_left", stick) if stick > 0.0 else Input.action_release("steer_left")
		# Hold the speed: throttle up to it, a touch of brake over it.
		var err := kmh / 3.6 - car.speed
		Input.action_press("accelerate", clampf(err * 0.5, 0.0, 1.0)) if err > 0.0 else Input.action_release("accelerate")
		Input.action_press("brake_reverse", clampf(-err * 0.3, 0.0, 1.0)) if err < -0.5 else Input.action_release("brake_reverse")
		var v := car.linear_velocity
		var acc := (v - prev_v) / dt
		prev_v = v
		var g := absf(acc.dot(car.global_basis.x)) / 9.81
		g_s = lerpf(g_s, g, 0.15)
		var squeal := float(audio.get("_squeal_gain")) if audio != null else 0.0
		var skid := float(audio.get("_skid")) if audio != null else car.skid
		rows.append([stick, g_s, skid, squeal, DriveRumble.weak, DriveRumble.strong])
		if trace and int(t / dt) % 15 == 0:
			print("  t %.2f stick %.2f  %.2f g  skid %.2f  squeal %.2f  weak %.2f strong %.2f  %.0f km/h" % [t, stick, g_s, skid, squeal, DriveRumble.weak, DriveRumble.strong, car.speed * 3.6])
	for a in ["steer_left", "accelerate", "brake_reverse"]:
		Input.action_release(a)
	car.queue_free()
	# The peak: where it stops pulling any harder sideways for more stick
	# (the first time it's within 2% of the most it ever pulled: past there
	# winding on more lock only scrubs).
	var most := 0.0
	for r: Array in rows:
		most = maxf(most, float(r[1]))
	var peak_i := 0
	while peak_i < rows.size() - 1 and float(rows[peak_i][1]) < most * 0.98:
		peak_i += 1
	var peak_g := float(rows[peak_i][1])
	var ok := true
	var at := {}
	for share: float in [0.8, 0.9, 0.95, 1.0]:
		var i := 0
		while i < peak_i and float(rows[i][1]) < peak_g * share:
			i += 1
		at[share] = rows[i]
	# Past: the most once it's let go (after the peak).
	var past := [0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
	for i in range(peak_i, rows.size()):
		for k in range(2, 6):
			past[k] = maxf(float(past[k]), float(rows[i][k]))
	past[1] = rows[-1][1]
	for share: float in [0.8, 0.9, 0.95, 1.0]:
		var r: Array = at[share]
		print("LIMIT %s %3.0f%% of the peak (%.2f g, stick %.2f): skid %.2f, squeal %.2f, weak %.2f, strong %.2f" % [id, share * 100.0, float(r[1]), float(r[0]), float(r[2]), float(r[3]), float(r[4]), float(r[5])])
	print("LIMIT %s past the peak (down to %.2f g): skid up to %.2f, squeal %.2f, weak %.2f, strong %.2f" % [id, float(past[1]), float(past[2]), float(past[3]), float(past[4]), float(past[5])])
	var r90: Array = at[0.9]
	var r95: Array = at[0.95]
	if float(r90[3]) < 0.02 and float(r90[4]) < 0.02:
		print("LIMIT %s FAIL: nothing to hear or feel at nine tenths of the peak" % id)
		ok = false
	# (At the peak itself a front-drive car's front tyres are already
	# washing wide past their own peak, and it's fair to hear it: judged
	# just short of it.)
	if float(r95[3]) > 0.5 or float(r95[5]) > 0.1:
		print("LIMIT %s FAIL: the full squeal or the big motor before the tyres let go (at 95%% of the peak)" % id)
		ok = false
	if float(past[3]) < 0.4 or float(past[5]) < 0.05:
		print("LIMIT %s FAIL: past the peak, not enough squeal or big motor to tell it's gone" % id)
		ok = false
	return ok
