extends SceneTree
## Films the people's work animations without the town: getting in and out
## of cars, the officers' radio, notebook, phone and curb, the paramedics
## kneeling and rinsing, Kevin walking the hose out and spraying, a crew
## climbing out of the fire engine. Each clip is numbered PNG frames
## (30 fps) in OUT/CLIP/; join them with ffmpeg. Run it with a real
## renderer, with a fixed frame rate so the clips play at speed:
##
##   godot --path . --rendering-driver vulkan --resolution 640x400 --fixed-fps 30 \
##       --script res://tools/action_studio.gd -- --out=/tmp/actions [--clip=car_in_out,hose]
##
## Clips: walk, turns, waggle, car_in_out, car_over, cruiser, doors, cop_radio, cop_notepad, cop_call,
## cop_arms, cop_curb, medic, hose, crew_out.

const FPS := 30.0
const GaitWaggle := preload("res://tools/gait_waggle.gd")

var _args := {}
var _stage: Node3D
var _cam: Camera3D


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		_args[kv[0]] = kv[1] if kv.size() == 2 else "1"
	_run.call_deferred()


func _run() -> void:
	for n in ["TitleMenu", "FieldNotes"]:
		var node := root.get_node_or_null(n)
		if node != null:
			node.process_mode = Node.PROCESS_MODE_DISABLED
			for c in node.get_children():
				if c is CanvasLayer:
					(c as CanvasLayer).visible = false
	var out: String = _args.get("out", "/tmp/actions")
	var all := "walk,turns,waggle,car_in_out,car_over,cruiser,cop_radio,cop_notepad,cop_call,cop_arms,cop_curb,medic,hose,crew_out"
	for clip: String in str(_args.get("clip", all)).split(","):
		_make_stage()
		var dir := "%s/%s" % [out, clip]
		DirAccess.make_dir_recursive_absolute(dir)
		await call("_clip_" + clip, dir)
		_stage.free()
		await process_frame
		print("STUDIO done ", clip)
	quit()


func _make_stage() -> void:
	_stage = Node3D.new()
	root.add_child(_stage)
	var env := Environment.new()
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.38, 0.52, 0.72)
	sm.sky_horizon_color = Color(0.72, 0.76, 0.8)
	sky.sky_material = sm
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	_stage.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, -30, 0)
	sun.light_energy = 1.25
	sun.shadow_enabled = true
	_stage.add_child(sun)
	# The street: asphalt with a curb line, and ground to stand on.
	var ground := StaticBody3D.new()
	ground.collision_layer = Layers.GROUND | Layers.SOLID
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(60, 1, 60)
	shape.shape = box
	shape.position = Vector3(0, -0.5, 0)
	ground.add_child(shape)
	_stage.add_child(ground)
	var pad := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(60, 60)
	pad.mesh = pm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.3, 0.3, 0.31)
	pad.material_override = mat
	_stage.add_child(pad)
	for i in 12:
		var line := MeshInstance3D.new()
		var lm := PlaneMesh.new()
		lm.size = Vector2(0.12, 1.6)
		line.mesh = lm
		var lmat := StandardMaterial3D.new()
		lmat.albedo_color = Color(0.85, 0.75, 0.2)
		line.material_override = lmat
		line.position = Vector3(-3.2, 0.005, -18.0 + i * 3.2)
		_stage.add_child(line)
	_cam = Camera3D.new()
	_cam.fov = 45.0
	_cam.near = 0.05
	_stage.add_child(_cam)
	_cam.current = true


func _look(from: Vector3, at: Vector3) -> void:
	_cam.position = from
	_cam.look_at(at)


## Saves `secs` of frames, calling `each` (if given) with the time first.
func _film(dir: String, secs: float, each := Callable()) -> void:
	var n := int(secs * FPS)
	for i in n:
		if each.is_valid():
			each.call(float(i) / FPS)
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/f%04d.png" % [dir, i])


func _wait(secs: float) -> void:
	for i in int(secs * FPS):
		await process_frame


func _car(model: String, livery := "", pos := Vector3.ZERO, yaw := 0.0) -> Car:
	var c := Car.new()
	c.model_id = model
	if livery != "":
		c.livery = livery
		c.paint = Color.from_string(str(CarModels.LIVERIES[livery]["colour"]), Color.WHITE)
	else:
		c.paint = Color.from_string(str(CarModels.get_model(model)["colours"][0]), Color.WHITE)
	_stage.add_child(c)
	c.global_transform = Transform3D(Basis(Vector3.UP, yaw), pos + Vector3.UP * 0.4)
	return c


## Someone in the driver's (or the passenger's) seat of `c`, the way the
## game seats them: a holder at the hips, the model's origin below.
func _seat_holder(c: Car, m: HumanoidModel, passenger := false) -> Node3D:
	var holder := Node3D.new()
	var seat := c.seat
	if passenger:
		var p := Node3D.new()
		p.position = Vector3(-seat.position.x, seat.position.y, seat.position.z)
		seat.get_parent().add_child(p)
		seat = p
	seat.add_child(holder)
	holder.position = Vector3(0.0, -m.height / 1.75 * 0.93, 0.0)
	holder.add_child(m)
	return holder


func _person(look_seed: String) -> HumanoidModel:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(look_seed)
	var m := HumanoidModel.new()
	m.set_appearance(HumanoidModel.random_appearance(rng))
	return m


## Walking and running as the player does (speeding up and stopping as
## sharply, turning as quickly): standing, a stroll, a walk, a run, a stop,
## a sharp turn, a turn on the spot, backing up and stepping sideways with
## the marker up. Side on, following, with marks on the ground to judge
## sliding feet by. `--who=SEED` picks the person.
const WALK_PLAN := [
	# [until (s), speed, heading (deg, 0 north, 90 west), aiming]
	[1.0, 0.0, 0.0, false],
	[3.0, 1.0, 0.0, false],
	[5.0, 1.9, 0.0, false],
	[7.0, 5.8, 0.0, false],
	[8.0, 0.0, 0.0, false],
	[9.5, 1.9, 90.0, false],
	[10.5, 1.9, 0.0, false],
	[11.5, 0.0, 0.0, false],
	[13.0, 0.0, 180.0, false],
	[14.0, 0.0, 0.0, false],
	[16.0, 2.0, 180.0, true],
	[18.0, 2.6, 90.0, true],
	[19.0, 0.0, 0.0, true],
]


func _clip_walk(dir: String) -> void:
	# Marks across the ground every half metre.
	for i in 80:
		var mark := MeshInstance3D.new()
		var mm := PlaneMesh.new()
		mm.size = Vector2(1.2 if i % 2 == 0 else 0.6, 0.03)
		mark.mesh = mm
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.9, 0.9, 0.88)
		mark.material_override = mat
		mark.position = Vector3(0.0, 0.004, 4.0 - i * 0.5)
		_stage.add_child(mark)
	var m := _person(str(_args.get("who", "walker")))
	var body := Node3D.new()
	_stage.add_child(body)
	body.add_child(m)
	var st := {"vel": Vector3.ZERO, "yaw": 0.0, "yaw_v": 0.0, "last": Vector3.ZERO, "cam": Vector3(4.0, 1.3, 0.0)}
	var dt := 1.0 / FPS
	await _film(dir, float(WALK_PLAN[-1][0]), func(t: float) -> void:
		var seg: Array = WALK_PLAN[-1]
		for sg: Array in WALK_PLAN:
			if t < float(sg[0]):
				seg = sg
				break
		var sp := float(seg[1])
		var head := deg_to_rad(float(seg[2]))
		var aiming := bool(seg[3])
		var goal := Vector3(-sin(head), 0.0, -cos(head)) * sp
		var v: Vector3 = st["vel"]
		v = v.move_toward(goal, (55.0 if sp > 0.0 else 70.0) * dt)
		st["vel"] = v
		body.position += v * dt
		# Face the way they go; aiming, face north (or the way the segment
		# says, standing).
		var face := 0.0 if aiming else (atan2(-v.x, -v.z) if v.length() > 0.05 else (head if sp == 0.0 and not aiming else float(st["yaw"])))
		var yr := Smooth.spring_angle(float(st["yaw"]), float(st["yaw_v"]), face, 0.03 if aiming else (0.045 if v.length() > 0.05 else 0.25), dt)
		var turn := angle_difference(float(st["yaw"]), yr[0]) / dt
		st["yaw"] = yr[0]
		st["yaw_v"] = yr[1]
		body.rotation.y = yr[0]
		var fwd := Vector3(-sin(yr[0]), 0.0, -cos(yr[0]))
		var accel: float = (v - (st["last"] as Vector3)).dot(fwd) / dt
		st["last"] = v
		var local := body.global_basis.inverse() * v
		var angle := atan2(-local.x, -local.z) if aiming and v.length() > 0.1 else 0.0
		m.aim = 1.0 if aiming else 0.0
		m.set_motion(v.length(), accel, turn, angle)
		# Side on, following; further out at a run.
		var back := 4.0 + clampf(v.length() - 2.0, 0.0, 4.0) * 0.6
		var want := body.position + Vector3(back, 1.1, 0.6)
		st["cam"] = (st["cam"] as Vector3).lerp(want, 0.12)
		_look(st["cam"], body.position + Vector3(0.0, 0.75, 0.0)))


## Walking and turning as the player does (the body swings round to the
## stick in a few hundredths of a second): round a curve, then quarter
## turns one way and the other, seen from in front and above, where legs
## wrung round under the hips show. `gait_check.gd` measures it.
func _clip_turns(dir: String) -> void:
	var m := _person(str(_args.get("who", "walker")))
	var body := Node3D.new()
	_stage.add_child(body)
	body.add_child(m)
	var st := {"vel": Vector3.ZERO, "yaw": 0.0, "yaw_v": 0.0, "last": Vector3.ZERO}
	var dt := 1.0 / FPS
	await _film(dir, 11.0, func(t: float) -> void:
		var head := 0.0
		if t < 5.0:
			head = maxf(0.0, t - 1.0) * 0.9
		else:
			head = 3.6 + PI * 0.5 * floorf((t - 5.0) / 1.2) * (1.0 if int((t - 5.0) / 2.4) % 2 == 0 else -1.0)
		var goal := Vector3(-sin(head), 0.0, -cos(head)) * 1.9
		var v: Vector3 = st["vel"]
		v = v.move_toward(goal, 55.0 * dt)
		st["vel"] = v
		body.position += v * dt
		var yr := Smooth.spring_angle(float(st["yaw"]), float(st["yaw_v"]), head, 0.045, dt)
		var turn := angle_difference(float(st["yaw"]), yr[0]) / dt
		st["yaw"] = yr[0]
		st["yaw_v"] = yr[1]
		body.rotation.y = yr[0]
		var fwd := Vector3(-sin(yr[0]), 0.0, -cos(yr[0]))
		m.set_motion(v.length(), (v - (st["last"] as Vector3)).dot(fwd) / dt, turn, 0.0)
		st["last"] = v
		# Ahead of them and above, looking back down at the legs.
		_look(body.position + fwd * 2.6 + Vector3(0.0, 2.2, 0.0), body.position + Vector3(0.0, 0.5, 0.0)))


## The left stick thrown about as a player does (Joe: "you can make his
## body and legs do weird things, he still looks like jelly"): waggled
## side to side, doubled back, circled, tapped every which way, and a
## shaky thumb, with the body swung round to it as fast as the player's
## is. Following, from a little above. `tools/gait_check.gd` measures it.
func _clip_waggle(dir: String) -> void:
	for i in 60:
		var mark := MeshInstance3D.new()
		var mm := PlaneMesh.new()
		mm.size = Vector2(0.6, 0.03)
		mark.mesh = mm
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.9, 0.9, 0.88)
		mark.material_override = mat
		mark.position = Vector3(float(i % 6) - 2.5, 0.004, float(i / 6) - 4.5)
		_stage.add_child(mark)
	var m := _person(str(_args.get("who", "walker")))
	var body := Node3D.new()
	_stage.add_child(body)
	body.add_child(m)
	var st := {"vel": Vector3.ZERO, "yaw": 0.0, "yaw_v": 0.0, "last": Vector3.ZERO, "cam": Vector3(0.0, 2.2, 4.0)}
	var dt := 1.0 / FPS
	var from := float(_args.get("from", "0"))
	await _film(dir, GaitWaggle.LENGTH - from, func(t0: float) -> void:
		var t := t0 + from
		var r: Array = GaitWaggle.stick(t)
		var head: float = r[0]
		var sp: float = r[1]
		var goal := Vector3(-sin(head), 0.0, -cos(head)) * sp
		var v: Vector3 = st["vel"]
		v = v.move_toward(goal, (55.0 if sp > 0.0 else 70.0) * dt)
		st["vel"] = v
		body.position += v * dt
		var face := goal if goal.length_squared() > 0.0001 else v
		var yr := [float(st["yaw"]), 0.0]
		if face.length_squared() > 0.0001:
			yr = Smooth.spring_angle(float(st["yaw"]), float(st["yaw_v"]), atan2(-face.x, -face.z), 0.045, dt)
		var turn := angle_difference(float(st["yaw"]), yr[0]) / dt
		st["yaw"] = yr[0]
		st["yaw_v"] = yr[1]
		body.rotation.y = yr[0]
		var fwd := Vector3(-sin(yr[0]), 0.0, -cos(yr[0]))
		m.set_motion(v.length(), (v - (st["last"] as Vector3)).dot(fwd) / dt, turn, 0.0)
		st["last"] = v
		# From behind and above (south-east), following loosely.
		st["cam"] = (st["cam"] as Vector3).lerp(body.position + Vector3(2.2, 2.0, 3.2), 0.08)
		_look(st["cam"], body.position + Vector3(0.0, 0.7, 0.0)))


## Climbing in and out of a car: walk up to the driver's door, in, a
## moment at the wheel, out again.
func _clip_car_in_out(dir: String) -> void:
	var c := _car("civique")
	await _wait(1.5)
	c.freeze = true
	var m := _person("driver")
	var holder := _seat_holder(c, m)
	var start := c.global_transform * Vector3(-1.9, 0.0, 1.6)
	m.seated = true
	var door := c.door_point()
	var phase := [0]
	# From behind the open door, so it doesn't hide them (`--front` for
	# the old view, in front of it; `--high` down into the doorway).
	if _args.has("front"):
		_look(c.global_transform * Vector3(-3.6, 1.6, -1.9), c.global_transform * Vector3(-0.7, 0.75, 0.4))
	elif _args.has("high"):
		# Up and ahead of the open door, looking down into the doorway:
		# the legs going in over the sill.
		_look(c.global_transform * Vector3(-2.3, 2.5, -2.4), c.global_transform * Vector3(-0.6, 0.6, 0.2))
	else:
		_look(c.global_transform * Vector3(-3.0, 1.75, 2.9), c.global_transform * Vector3(-0.6, 0.75, -0.1))
	await process_frame
	m.climb_in(start, door)
	await _film(dir, 7.0, func(t: float) -> void:
		if t > 3.4 and phase[0] == 0:
			phase[0] = 1
			# Out: the holder goes to the spot by the door, the model climbs.
			var sat := m.global_transform
			holder.reparent(_stage, false)
			holder.global_transform = Transform3D(c.global_basis, c.door_stand(-1.0, 0.5))
			m.seated = false
			m.climb_out(sat, c))


## In by the passenger's door and over the console to drive (nobody
## driving: the player's way in from that side), then back across to the
## passenger's seat (switching seats).
func _clip_car_over(dir: String) -> void:
	var c := _car("civique")
	await _wait(1.5)
	c.freeze = true
	var m := _person("driver")
	var holder := _seat_holder(c, m)
	var start := c.global_transform * Vector3(1.9, 0.0, 1.6)
	m.seated = true
	# Where they'd sit in the passenger's seat.
	var pass_seat := Node3D.new()
	pass_seat.position = Vector3(-c.seat.position.x, c.seat.position.y, c.seat.position.z)
	c.seat.get_parent().add_child(pass_seat)
	var via := pass_seat.global_transform * Transform3D(Basis.IDENTITY, Vector3(0.0, -m.height / 1.75 * 0.93, 0.0))
	# From behind the passenger's door (`--front` in front of it,
	# `--windscreen` in through the windscreen for the climb across).
	if _args.has("front"):
		_look(c.global_transform * Vector3(3.6, 1.6, -1.9), c.global_transform * Vector3(0.7, 0.75, 0.4))
	elif _args.has("windscreen"):
		_look(c.global_transform * Vector3(0.0, 1.75, -3.0), c.global_transform * Vector3(0.0, 0.85, 0.2))
	else:
		_look(c.global_transform * Vector3(3.0, 1.75, 2.9), c.global_transform * Vector3(0.4, 0.75, -0.1))
	await process_frame
	m.climb_in(start, PassengerSeat.door_point(c), via)
	var phase := [0]
	await _film(dir, 7.5, func(t: float) -> void:
		if t > 5.2 and phase[0] == 0:
			phase[0] = 1
			# Switching seats: back over to the passenger's.
			var sat := m.global_transform
			holder.reparent(pass_seat, false)
			holder.position = Vector3(0.0, -m.height / 1.75 * 0.93, 0.0)
			m.climb_across(sat))


## An officer out of the cruiser's passenger side and back in.
func _clip_cruiser(dir: String) -> void:
	var c := _car("jaunt", "cps")
	await _wait(1.5)
	c.freeze = true
	var rng := RandomNumberGenerator.new()
	var m := Officer.make_model("city", 1)
	var holder := _seat_holder(c, m, true)
	m.seated = true
	_look(c.global_transform * Vector3(3.6, 1.6, -2.4), c.global_transform * Vector3(0.7, 0.8, 0.4))
	var phase := [0]
	var spot := c.door_stand(1.0, 0.55)
	await _film(dir, 6.6, func(t: float) -> void:
		if t > 0.4 and phase[0] == 0:
			phase[0] = 1
			var sat := m.global_transform
			holder.reparent(_stage, false)
			holder.global_transform = Transform3D(c.global_basis, spot)
			m.seated = false
			m.climb_out(sat, c)
		elif t > 2.4 and phase[0] == 1:
			phase[0] = 2
			m.task = "radio"
		elif t > 4.6 and phase[0] == 2:
			phase[0] = 3
			m.task = ""
			var seat := c.seat.get_parent().get_child(c.seat.get_parent().get_child_count() - 1) as Node3D
			holder.reparent(seat, false)
			holder.position = Vector3(0.0, -m.height / 1.75 * 0.93, 0.0)
			holder.rotation = Vector3.ZERO
			m.seated = true
			m.climb_in(spot, spot))


## One officer standing, with `task` coming on after a moment.
func _cop_task(dir: String, task: String, which := "city", secs := 4.0) -> HumanoidModel:
	var m := Officer.make_model(which, 2)
	_stage.add_child(m)
	m.rotation.y = 0.5
	_look(Vector3(-0.75, 1.5, -1.7), Vector3(0.0, 1.2, 0.0))
	await _film(dir, secs, func(t: float) -> void:
		m.task = task if t > 0.5 else "")
	return m


func _clip_cop_radio(dir: String) -> void:
	await _cop_task(dir, "radio")


func _clip_cop_notepad(dir: String) -> void:
	await _cop_task(dir, "notepad")


func _clip_cop_call(dir: String) -> void:
	await _cop_task(dir, "call")


func _clip_cop_arms(dir: String) -> void:
	await _cop_task(dir, "arms_crossed", "fip")


## Overtime on the curb: sat on the curb, phone in both hands.
func _clip_cop_curb(dir: String) -> void:
	var m := Officer.make_model("city", 3)
	_stage.add_child(m)
	m.rotation.y = 0.6
	m.seated = true
	m.position.y = -0.45
	var curb := MeshInstance3D.new()
	var cb := BoxMesh.new()
	cb.size = Vector3(4.0, 0.15, 0.5)
	curb.mesh = cb
	curb.position = Vector3(0.0, 0.075, 0.25)
	curb.rotation.y = 0.6
	_stage.add_child(curb)
	_look(Vector3(-1.0, 1.2, -2.2), Vector3(0.0, 0.7, 0.0))
	await _film(dir, 3.5, func(t: float) -> void:
		m.task = "phone" if t > 0.4 else "")


## The Boo-Boo Bus at work: one paramedic kneels by someone sat on the
## ground, a hand on them; the other kneels and rinses the paint off.
func _clip_medic(dir: String) -> void:
	var patient := _person("patient")
	_stage.add_child(patient)
	patient.seated = true
	patient.ground_sit = true
	await process_frame
	patient.position = Vector3(0.0, patient.ground_sit_drop(), 0.0)
	patient.rotation.y = PI * 0.5
	var lead := Responder.new()
	lead.setup("medic", 0)
	_stage.add_child(lead)
	lead.global_position = Vector3(-0.8, 0.0, 0.0)
	lead.face = Vector3.ZERO
	var kit := Responder.new()
	kit.setup("medic", 1)
	_stage.add_child(kit)
	kit.global_position = Vector3(0.0, 0.0, -0.9)
	kit.face = Vector3.ZERO
	_look(Vector3(1.0, 1.3, 1.9), Vector3(-0.35, 0.5, -0.35))
	await _film(dir, 7.0, func(t: float) -> void:
		if t > 0.3 and lead.tend == Vector3.INF:
			lead.tend = Vector3(0.0, 0.55, 0.0)
		if t > 1.6 and t < 1.7 and not kit.spraying():
			kit.spray_at(Vector3(0.0, 0.6, 0.0), 4.0, false))


## The Wee-Woo Brigade: Kevin walks the hose out from the pump panel, over
## his shoulder, stops, holds it at the ready, then gets his squirt.
func _clip_hose(dir: String) -> void:
	var c := _car("fire_engine", "", Vector3(2.5, 0.0, 4.0))
	await _wait(1.5)
	c.freeze = true
	var kev := Responder.new()
	kev.setup("kevin", 0)
	_stage.add_child(kev)
	var pump := Vector3(float(c.shape.get("width", 2.5)) * 0.5, 1.0, -1.9)
	# He starts by the pump panel (the curb side, behind the cab).
	kev.global_position = c.global_transform * Vector3(-float(c.shape.get("width", 2.5)) * 0.5 - 0.7, 0.0, -1.9)
	pump = Vector3(-pump.x, pump.y, pump.z)
	await _wait(0.3)
	kev.hold_hose(c, pump)
	var spot := Vector3(-6.5, 0.0, -5.0)
	kev.move_to(spot)
	kev.face = Vector3(-10.0, 0.0, -9.0)
	var shot := [false]
	await _film(dir, 10.0, func(t: float) -> void:
		var p := kev.global_position
		_look(p + Vector3(-3.4, 1.7, 2.6), p + Vector3(-0.6, 0.9, -0.9))
		if t > 6.0 and not shot[0]:
			shot[0] = true
			kev.spray_at(Vector3(-11.0, 0.3, -10.0), 3.6, true))


## A crew climbing out of the fire engine by their doors, the crew cab too.
func _clip_crew_out(dir: String) -> void:
	var c := _car("fire_engine")
	await _wait(1.5)
	c.freeze = true
	var crew: Array[Responder] = []
	var roles := ["captain", "kevin", "firefighter"]
	var sp := c.seat.position
	for i in roles.size():
		var r := Responder.new()
		r.setup(roles[i], i)
		_stage.add_child(r)
		var side := -1.0 if i % 2 == 0 else 1.0
		var seat := c.global_transform * Transform3D(Basis.IDENTITY, Vector3(side * absf(sp.x), sp.y - r.model.height / 1.75 * 0.93, sp.z + (i / 2) * 1.6))
		var door := c.global_transform * Vector3(side * (float(c.shape.get("width", 2.5)) * 0.5 + 0.55), 0.0, float(c.shape["seat"][2]) + (i / 2) * 1.6)
		r.climb_out_at(Vector3(door.x, 0.0, door.z), c.global_basis.get_euler().y, seat)
		r.model.process_mode = Node.PROCESS_MODE_DISABLED
		crew.append(r)
	var sz := float(c.shape["seat"][2])
	_look(c.global_transform * Vector3(-6.5, 2.2, sz - 3.5), c.global_transform * Vector3(-1.0, 1.1, sz + 0.9))
	await _film(dir, 3.2, func(t: float) -> void:
		for i in crew.size():
			# One after another.
			if t > 0.3 + i * 0.5:
				crew[i].model.process_mode = Node.PROCESS_MODE_INHERIT
		if t > 2.4:
			for r in crew:
				if not r.model.climbing() and r.goal == Vector3.INF:
					r.move_to(r.global_position + Vector3(-2.5, 0.0, -1.0)))


## The front doors swinging open and shut on a few bodies (a sedan, the
## city's cruiser, a pickup, a minivan, a coupe), one after another.
func _clip_doors(dir: String) -> void:
	var models := [["civique", ""], ["jaunt", "cps"], ["halfton", ""], ["grand_caravel", ""], ["pony_gt", ""]]
	if _args.has("models"):
		models = []
		for m: String in str(_args["models"]).split(","):
			var mp := m.split(":")
			models.append([mp[0], mp[1] if mp.size() > 1 else ""])
	var cars: Array[Car] = []
	for i in models.size():
		var c := _car(str(models[i][0]), str(models[i][1]), Vector3(i * 7.0, 0.0, 0.0))
		cars.append(c)
	await _wait(1.5)
	for c in cars:
		c.freeze = true
	var each := 2.4
	await _film(dir, each * models.size(), func(t: float) -> void:
		var i := mini(int(t / each), cars.size() - 1)
		var c := cars[i]
		var u := fmod(t, each) / each
		var amt := smoothstep(0.0, 0.3, u) * (1.0 - smoothstep(0.75, 1.0, u))
		c.set_door(-1.0, amt)
		c.set_door(1.0, amt * 0.8)
		_look(c.global_transform * Vector3(-4.2, 2.0, -3.4), c.global_transform * Vector3(0.0, 0.8, 0.2)))
