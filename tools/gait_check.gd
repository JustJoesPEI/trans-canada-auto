extends SceneTree
## Measures how people walk and run (HumanoidModel's step), without the
## town: a person moved along the ground at a steady pace, and through a
## start and a stop, and for each the feet are followed.
##
##   godot --headless --fixed-fps 60 --path . --script res://tools/gait_check.gd [-- --only=walk,run]
##
## For each pace it prints:
##   slide   how far a planted foot skates along the ground per step (cm):
##           the foot that's lowest, while it's within 2 cm of the ground,
##           should stay put while the body goes over it.
##   sink    how far the lowest sole goes below the ground (cm)
##   float   at a stand, how far the lowest sole is above it (cm)
##   steps/s and stride (m), against what people do at that speed.
## It fails if a planted foot skates more than SLIDE_MAX.

const SLIDE_MAX := 4.0 # cm per step
const SINK_MAX := 2.5 # cm
const FLOAT_MAX := 2.0 # cm

## name: [speed m/s, seconds, start from a stand]
const PACES := {
	"stroll": [1.0, 4.0],
	"walk": [1.3, 4.0],
	"brisk": [1.9, 4.0],
	"jog": [3.8, 3.0],
	"run": [5.8, 3.0],
}

var _args := {}
var _fail := false


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		_args[kv[0]] = kv[1] if kv.size() == 2 else "1"
	_run.call_deferred()


func _run() -> void:
	var only: Array = str(_args.get("only", "")).split(",", false)
	for name: String in PACES:
		if only.is_empty() or only.has(name):
			await _pace(name, float(PACES[name][0]), float(PACES[name][1]))
	if only.is_empty() or only.has("stop"):
		await _stop()
	print("GAIT ", "FAIL" if _fail else "ok")
	quit(1 if _fail else 0)


func _model() -> HumanoidModel:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var m := HumanoidModel.new()
	var look := HumanoidModel.random_appearance(rng)
	look["height"] = 1.75
	m.set_appearance(look)
	root.add_child(m)
	return m


## The soles, world space: heel and toe of each foot.
static func soles(m: HumanoidModel) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var k := m.height / 1.75
	for f in [BodyBuilder.FOOT_L, BodyBuilder.FOOT_R]:
		var xf := m.skeleton.global_transform * m.skeleton.get_bone_global_pose(f)
		out.append(xf * (Vector3(0.0, -0.085, 0.05) * k)) # heel
		out.append(xf * (Vector3(0.0, -0.085, -0.115) * k)) # ball of the foot
	return out


func _pace(name: String, speed: float, secs: float) -> void:
	var m := _model()
	var dt := 1.0 / 60.0
	# Get going first.
	for i in 90:
		m.position.z -= speed * dt
		m.set_motion(speed)
		await process_frame
	var slide := 0.0
	var sink := 0.0
	var plants := 0
	var up := [true, true]
	var last := soles(m)
	var n := int(secs * 60.0)
	for i in n:
		m.position.z -= speed * dt
		m.set_motion(speed)
		await process_frame
		var now := soles(m)
		for f in 2:
			var low := minf(now[f * 2].y, now[f * 2 + 1].y)
			sink = maxf(sink, -low)
			# A heel or ball on the ground last frame and this one hasn't moved.
			for pt in [f * 2, f * 2 + 1]:
				if now[pt].y < 0.005 and last[pt].y < 0.005:
					slide += Vector2(now[pt].x - last[pt].x, now[pt].z - last[pt].z).length()
			if up[f] and low < 0.005:
				plants += 1
				up[f] = false
			elif low > 0.02:
				up[f] = true
		last = now
	var steps_s := float(plants) / secs
	var per_step := slide * 100.0 / maxf(1.0, float(plants))
	var stride := speed / maxf(0.1, steps_s)
	var bad := per_step > SLIDE_MAX or sink * 100.0 > SINK_MAX
	_fail = _fail or bad
	print("GAIT %-6s %.1f m/s  slide %5.1f cm/step  sink %4.1f cm  %.2f steps/s  step %.2f m%s" % [
		name, speed, per_step, sink * 100.0, steps_s, stride, "  <- FAIL" if bad else ""])
	m.free()


## Walking, then stopped: the feet should finish together, flat on the
## ground, and stay still.
func _stop() -> void:
	var m := _model()
	var dt := 1.0 / 60.0
	var speed := 1.9
	for i in 120:
		m.position.z -= speed * dt
		m.set_motion(speed)
		await process_frame
	var v := speed
	var settle := 0.0
	var moved := 0.0
	var last := soles(m)
	for i in 120:
		v = move_toward(v, 0.0, 14.0 * dt)
		m.position.z -= v * dt
		m.set_motion(v, -14.0 if v > 0.0 else 0.0)
		await process_frame
		var now := soles(m)
		if i > 60:
			for p in 4:
				moved += Vector2(now[p].x - last[p].x, now[p].z - last[p].z).length()
		last = now
		settle = maxf(minf(now[0].y, now[1].y), minf(now[2].y, now[3].y))
	var gap := absf(last[0].z - last[2].z)
	var bad := settle * 100.0 > FLOAT_MAX or moved * 100.0 > 3.0
	_fail = _fail or bad
	print("GAIT stop   feet %.0f cm apart front to back, higher foot %.1f cm up, %.1f cm of shuffling after a second%s" % [
		gap * 100.0, settle * 100.0, moved * 100.0, "  <- FAIL" if bad else ""])
	m.free()
