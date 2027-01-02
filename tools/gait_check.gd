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
##
## Then turning, as the player does (the body swings round to the stick in
## a few hundredths of a second): a walk round a curve, and sharp turns.
##   twist   how far each foot points from the way the hips face, on
##           average and at worst (degrees): a leg wrung round under hips
##           that have turned without it reads as "a jello man" (Joe).
## It fails over TWIST_MEAN or TWIST_MAX, or a planted foot skating.
##
## Then the stick thrown about (tools/gait_waggle.gd: side to side,
## doubled back, circled, tapped, a shaky thumb), for each part:
##   whip    how fast a thigh turns at worst (degrees a second): a leg
##           flung round, or a foot jumping, in a frame or two. Walking
##           it's about 400; it was 6,000 (Joe: "he still looks like jelly").
##   split   how far a planted foot is left from under the body at worst
##           (m): the body walked off it, the leg stretched out.
##   cross   how far the feet cross over at worst (cm): one foot on the
##           other's side of the hips, seen from behind, the legs in an X
##           (Joe, turning round: "the legs still cross over funny").
##   twist   as above.
## It fails over WHIP_MAX, SPLIT_MAX or CROSS_MAX.

const SLIDE_MAX := 4.0 # cm per step
const SINK_MAX := 2.5 # cm
const FLOAT_MAX := 2.0 # cm
const TWIST_MEAN := 14.0 # degrees
const TWIST_MAX := 50.0 # degrees (only for a moment, in a quarter-turn snap)
const WHIP_MAX := 2400.0 # degrees a second
const SPLIT_MAX := 0.85 # m
const CROSS_MAX := 25.0 # cm
const GaitWaggle := preload("res://tools/gait_waggle.gd")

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
	for turn: String in ["curve", "sharp", "runturn"]:
		if only.is_empty() or only.has(turn):
			await _turning(turn)
	if only.is_empty() or only.has("waggle"):
		await _waggle()
	print("GAIT ", "FAIL" if _fail else "ok")
	quit(1 if _fail else 0)


func _model() -> HumanoidModel:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var m := HumanoidModel.new()
	var look := HumanoidModel.random_appearance(rng)
	look["height"] = 1.75
	m.set_appearance(look)
	# Moved here each frame, not in physics steps: drawn where it is (with
	# physics interpolation the legs would be placed against a body a
	# frame behind this one, which a quick turn reads as skating).
	m.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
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


## Walking and turning as the player does: the stick's heading changes
## (slowly round a curve, or a quarter turn at a time; runturn is the curve
## at a run), the velocity cuts
## across to it, the body springs round to face it.
func _turning(name: String) -> void:
	var m := _model()
	var dt := 1.0 / 60.0
	var speed := 5.8 if name == "runturn" else 1.9
	var vel := Vector3.ZERO
	var yaw := 0.0
	var yaw_v := 0.0
	var last_v := Vector3.ZERO
	var twist_sum := 0.0
	var twist_max := 0.0
	var n := 0
	var slide := 0.0
	var plants := 0
	var up := [true, true]
	var last := soles(m)
	for i in 540:
		var t := i * dt
		var head := 0.0
		if name == "curve" or name == "runturn":
			head = maxf(0.0, t - 1.5) * 0.8
		else:
			head = PI * 0.5 * floorf(maxf(0.0, t - 1.5) / 1.5) * (1.0 if int(t / 3.0) % 2 == 0 else -1.0)
		var goal := Vector3(-sin(head), 0.0, -cos(head)) * speed
		vel = vel.move_toward(goal, 55.0 * dt)
		m.position += vel * dt
		var yr := Smooth.spring_angle(yaw, yaw_v, head, 0.045, dt)
		var turn := angle_difference(yaw, yr[0]) / dt
		yaw = yr[0]
		yaw_v = yr[1]
		m.rotation.y = yaw
		var fwd := Vector3(-sin(yaw), 0.0, -cos(yaw))
		m.set_motion(vel.length(), (vel - last_v).dot(fwd) / dt, turn, 0.0)
		last_v = vel
		await process_frame
		if t < 1.5:
			last = soles(m)
			continue
		var sk := m.skeleton
		var hips := sk.global_transform.basis * sk.get_bone_global_pose(BodyBuilder.HIPS).basis
		var hips_yaw := atan2(hips.z.x, hips.z.z)
		for f in 2:
			var foot := sk.global_transform.basis * sk.get_bone_global_pose(BodyBuilder.FOOT_L if f == 0 else BodyBuilder.FOOT_R).basis
			var tw := absf(rad_to_deg(angle_difference(hips_yaw, atan2(foot.z.x, foot.z.z))))
			twist_sum += tw
			twist_max = maxf(twist_max, tw)
			n += 1
		var now := soles(m)
		for f in 2:
			var low := minf(now[f * 2].y, now[f * 2 + 1].y)
			for pt in [f * 2, f * 2 + 1]:
				if now[pt].y < 0.005 and last[pt].y < 0.005:
					slide += Vector2(now[pt].x - last[pt].x, now[pt].z - last[pt].z).length()
			if up[f] and low < 0.005:
				plants += 1
				up[f] = false
			elif low > 0.02:
				up[f] = true
		last = now
	var mean := twist_sum / maxf(1.0, float(n))
	var per_step := slide * 100.0 / maxf(1.0, float(plants))
	var bad := mean > TWIST_MEAN or twist_max > TWIST_MAX or per_step > SLIDE_MAX
	_fail = _fail or bad
	print("GAIT %-6s %.1f m/s  twist %4.1f deg on average, %4.1f at worst  slide %4.1f cm/step%s" % [
		name, speed, mean, twist_max, per_step, "  <- FAIL" if bad else ""])
	m.free()


## The stick thrown about, as the player's controller takes it (the
## velocity cuts across to the stick at 55 m/s², the body springs round to
## face it in 0.045 s).
func _waggle() -> void:
	var m := _model()
	var dt := 1.0 / 60.0
	var vel := Vector3.ZERO
	var yaw := 0.0
	var yaw_v := 0.0
	var last_v := Vector3.ZERO
	var sk := m.skeleton
	var last_th: Array[Basis] = [Basis.IDENTITY, Basis.IDENTITY]
	var parts := {} # name: [whip, split, twist sum, n, cross]
	var n := int(GaitWaggle.LENGTH * 60.0)
	for i in n:
		var t := i * dt
		var st: Array = GaitWaggle.stick(t)
		var goal := Vector3(-sin(float(st[0])), 0.0, -cos(float(st[0]))) * float(st[1])
		vel = vel.move_toward(goal, (55.0 if float(st[1]) > 0.0 else 70.0) * dt)
		m.position += vel * dt
		var face := goal if goal.length_squared() > 0.0001 else vel
		var turn := 0.0
		if face.length_squared() > 0.0001:
			var yr := Smooth.spring_angle(yaw, yaw_v, atan2(-face.x, -face.z), 0.045, dt)
			turn = angle_difference(yaw, yr[0]) / dt
			yaw = yr[0]
			yaw_v = yr[1]
		m.rotation.y = yaw
		var fwd := Vector3(-sin(yaw), 0.0, -cos(yaw))
		m.set_motion(vel.length(), (vel - last_v).dot(fwd) / dt, turn, 0.0)
		last_v = vel
		await process_frame
		var g := sk.global_transform.basis
		var first := i == 0
		var name := GaitWaggle.part(t)
		if not parts.has(name):
			parts[name] = [0.0, 0.0, 0.0, 0, 0.0]
		var p: Array = parts[name]
		var hips := g * sk.get_bone_global_pose(BodyBuilder.HIPS).basis
		var hips_yaw := atan2(hips.z.x, hips.z.z)
		var body := Vector2(m.global_position.x, m.global_position.z)
		var hips_right := Vector3(hips.x.x, 0.0, hips.x.z).normalized()
		var lat := [0.0, 0.0]
		for f in 2:
			var th := g * sk.get_bone_global_pose(BodyBuilder.UPPER_LEG_L if f == 0 else BodyBuilder.UPPER_LEG_R).basis
			if not first:
				p[0] = maxf(p[0], rad_to_deg((last_th[f].inverse() * th).get_rotation_quaternion().get_angle()) / dt)
			last_th[f] = th
			var fb := BodyBuilder.FOOT_L if f == 0 else BodyBuilder.FOOT_R
			var foot := sk.global_transform * sk.get_bone_global_pose(fb)
			lat[f] = (foot.origin - m.global_position).dot(hips_right)
			# (Where it's planted, not where the leg got to: stretched past
			# its reach, the leg lifts the foot off the ground.)
			if m._swing[f] < 0.0:
				p[1] = maxf(p[1], Vector2(m._foot_at[f].x, m._foot_at[f].z).distance_to(body))
			p[2] += absf(rad_to_deg(angle_difference(hips_yaw, atan2(foot.basis.z.x, foot.basis.z.z))))
			p[3] += 1
		# (The left foot's on the hips' -x side.)
		p[4] = maxf(p[4], float(lat[0]) - float(lat[1]))
	for name: String in parts:
		var p: Array = parts[name]
		var bad := float(p[0]) > WHIP_MAX or float(p[1]) > SPLIT_MAX or float(p[4]) * 100.0 > CROSS_MAX
		_fail = _fail or bad
		print("GAIT waggle %-8s whip %5.0f deg/s  split %.2f m  cross %3.0f cm  twist %4.1f deg on average%s" % [
			name, p[0], p[1], maxf(0.0, float(p[4]) * 100.0), float(p[2]) / maxf(1.0, float(p[3])), "  <- FAIL" if bad else ""])
	m.free()
