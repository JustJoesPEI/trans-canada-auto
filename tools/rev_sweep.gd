extends SceneTree
## Records an engine alone, sweeping its revs slowly from idle to the
## redline on the throttle and back down off it, with the car held still
## on a pad (no road, wind or tyres: the revs and throttle are set after
## each physics step, so the car itself sits still in first), to hear the engine's own clips and how they
## hand over from one to the next (CarAudio):
##
##   VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a -s "-screen 0 640x360x24" \
##       godot --rendering-driver vulkan --resolution 320x180 --path . --fixed-fps 60 \
##       --write-movie /tmp/sweep.avi --script res://tools/rev_sweep.gd -- --car=civique [--secs=20]
##
## Prints "SWEEP t rpm" every half second, to line the recording up with.

var _car: Car
var _cam := Camera3D.new()
var _driver := Node3D.new()
var _phases := false # --phases: where in the engine's turn each playing clip is


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var id := "civique"
	var secs := 20.0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--car="):
			id = a.trim_prefix("--car=")
		elif a == "--phases":
			_phases = true
		elif a.begins_with("--secs="):
			secs = float(a.trim_prefix("--secs="))
	root.add_child(_driver)
	var pad := StaticBody3D.new()
	pad.collision_layer = Layers.GROUND
	var box := BoxShape3D.new()
	box.size = Vector3(60, 2, 60)
	var cs := CollisionShape3D.new()
	cs.shape = box
	cs.position = Vector3(0, -1, 0)
	pad.add_child(cs)
	root.add_child(pad)
	root.add_child(_cam)
	_cam.position = Vector3(0, 2, 7)
	_cam.current = true
	_car = Car.new()
	_car.model_id = id
	root.add_child(_car)
	_car.global_transform = Transform3D(Basis.IDENTITY, Vector3(0, 0.5, 0))
	_cam.look_at(Vector3(0, 0.8, 0))
	var idle := float(_car.spec["engine"]["idle_rpm"])
	var redline := float(_car.spec["engine"]["redline_rpm"])
	_car.driver = _driver
	await _hold(idle, 0.0, 4.0)
	# Up on the throttle, then down off it.
	await _sweep(idle, redline, 1.0, secs)
	await _sweep(redline, idle, 0.0, secs * 0.6)
	_car.driver = null
	await _hold(idle, 0.0, 1.5)
	quit()


func _sweep(from: float, to: float, throttle: float, secs: float) -> void:
	var t := 0.0
	var next := 0.0
	while t < secs:
		var r := from * pow(to / from, t / secs)
		_put(r, throttle)
		if t >= next:
			print("SWEEP %.1f %.0f" % [Engine.get_process_frames() / 60.0, r])
			next += 0.5
		if _phases and Engine.get_process_frames() % 6 == 0:
			_print_phases(r)
		await process_frame
		t += 1.0 / 60.0


func _hold(r: float, throttle: float, secs: float) -> void:
	var t := 0.0
	while t < secs:
		_put(r, throttle)
		await process_frame
		t += 1.0 / 60.0


func _put(r: float, throttle: float) -> void:
	_car.rpm = r
	_car.shown_rpm = r
	_car._throttle = throttle


func _print_phases(r: float) -> void:
	var au := _car.get_node_or_null("CarAudio")
	if au == null:
		for c in _car.get_children():
			if c is CarAudio:
				au = c
	var parts: Array[String] = []
	for p: AudioStreamPlayer3D in au._rung_of:
		if p.playing:
			var rung := float(au._rung_of[p])
			var cyc := 120.0 / rung
			parts.append("%d:%.2f@%.1fdB" % [int(rung), fposmod(p.get_playback_position(), cyc) / cyc, p.volume_db])
	print("PHASE %.2f %.0f %s" % [Engine.get_process_frames() / 60.0, r, " ".join(parts)])
