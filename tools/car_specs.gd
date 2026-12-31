extends SceneTree
## Checks every car against the real car it is (CarModels "real"):
##
##   godot --headless --fixed-fps 60 --path . --script res://tools/car_specs.gd -- [--drive] [--car=civique]
##
## Always: the weight is the real kerb weight, the air drag is worked out
## from the real drag coefficient and frontal area, the rolling resistance
## from the weight, and the torque curve's peak torque and peak power are
## the real ones, and the tyres' stiffness is in step with the weight on
## them (STIFF_PER_N). With --drive it also drives each car flat out down a long
## flat pad and compares its 0-100 km/h and top speed with the published
## ones. One "CARSPEC" line per car; exits 1 if anything is off.

const TORQUE_OFF := 0.03 ## peak torque and power within 3% of the real
const ZERO_100_OFF := 0.25 ## 0-100 within 25% of the published (a real launch and hand shifts lose time the game doesn't)
const TOP_OFF := 0.07 ## top speed within 7%
## The tyres' stiffness per newton on the front pair (CarModels, "tyres"):
## under this they bite so late the car turns in lazily, over it they snap.
## (Not the heavy trucks', over STIFF_UP_TO kg: theirs are their own.)
const STIFF_PER_N := Vector2(9.0, 15.0)
const STIFF_UP_TO := 4500.0

var _pad: StaticBody3D
var _driver := Node3D.new()
var _bad := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := {}
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	var ids: Array = [str(args["car"])] if args.has("car") else CarModels.MODELS.keys()
	var drive := args.has("drive")
	if drive:
		_build_pad()
		root.add_child(_driver)
	for id: String in ids:
		var m: Dictionary = CarModels.MODELS[id]
		if not m.has("real"):
			print("CARSPEC %s: no \"real\" (which real car is it?)" % id)
			_bad += 1
			continue
		_static_check(id, m)
		if drive:
			await _drive_check(id, m["real"])
	print("CARSPEC %s" % ("all match their real cars" if _bad == 0 else "%d off" % _bad))
	quit(1 if _bad > 0 else 0)


func _off(what: String, id: String, got: float, want: float, within: float) -> String:
	if absf(got - want) > want * within:
		_bad += 1
		return "  OFF %s %.3f, real %.3f" % [what, got, want]
	return ""


func _static_check(id: String, m: Dictionary) -> void:
	var real: Dictionary = m["real"]
	var body: Dictionary = m["drive"]["body"]
	var eng: Dictionary = m["drive"]["engine"]
	var notes := ""
	notes += _off("mass", id, float(body["mass"]), float(real["kg"]), 0.001)
	notes += _off("drag", id, float(body["drag"]), 0.6125 * float(real["cd"]) * float(real["area"]), 0.01)
	notes += _off("rolling", id, float(body["rolling"]), 0.012 * 9.81 / 20.0 * float(real["kg"]), 0.02)
	# Peak torque and power off the curve, every 25 rpm.
	var peak_nm := 0.0
	var peak_kw := 0.0
	var curve: Array = eng["torque"]
	var top_rpm := float(curve[curve.size() - 1][0])
	var r := float(curve[0][0])
	while r <= top_rpm:
		var t := _torque(curve, r)
		peak_nm = maxf(peak_nm, t)
		peak_kw = maxf(peak_kw, t * r / 9549.3)
		r += 25.0
	notes += _year_off(m)
	var tyres: Dictionary = m["drive"]["tyres"]
	var per_n := float(tyres["stiffness"]) / (float(body["mass"]) * float(body.get("weight_front", 0.5)) * 9.81)
	if float(body["mass"]) <= STIFF_UP_TO and (per_n < STIFF_PER_N.x or per_n > STIFF_PER_N.y):
		_bad += 1
		notes += "  OFF tyre stiffness %.1f per N on the front tyres, keep it %.0f to %.0f" % [per_n, STIFF_PER_N.x, STIFF_PER_N.y]
	notes += _off("peak torque (N m)", id, peak_nm, float(real["nm"]), TORQUE_OFF)
	notes += _off("peak power (hp)", id, peak_kw / 0.7457, float(real["hp"]), TORQUE_OFF)
	print("CARSPEC %s: %s, %d hp, %d N m, %d kg%s" % [id, real["car"], roundi(peak_kw / 0.7457), roundi(peak_nm), roundi(float(body["mass"])), notes])


## The "year" said when you get in falls in the real car's run, the years
## its "car" starts with ("1988-91", "2021-", "1985").
func _year_off(m: Dictionary) -> String:
	if not m.has("year"):
		_bad += 1
		return "  OFF no \"year\""
	var run := str(m["real"]["car"]).get_slice(" ", 0)
	var from := run.get_slice("-", 0).to_int()
	var to := from
	if run.contains("-"):
		var end := run.get_slice("-", 1)
		to = 9999 if end == "" else (end.to_int() + (from / 100) * 100 if end.length() == 2 else end.to_int())
		if to < from:
			to += 100
	var year := int(m["year"])
	if from < 1900 or year < from or year > to:
		_bad += 1
		return "  OFF year %d, real run %s" % [year, run]
	return ""


func _torque(curve: Array, at: float) -> float:
	if at <= float(curve[0][0]):
		return float(curve[0][1])
	for i in range(1, curve.size()):
		if at <= float(curve[i][0]):
			var a: Array = curve[i - 1]
			var b: Array = curve[i]
			return lerpf(float(a[1]), float(b[1]), (at - float(a[0])) / (float(b[0]) - float(a[0])))
	return float(curve[curve.size() - 1][1])


func _drive_check(id: String, real: Dictionary) -> void:
	var car := Car.new()
	car.model_id = id
	root.add_child(car)
	car.global_transform = Transform3D(Basis.IDENTITY, Vector3(0, 0.3, 0))
	car.driver = _driver
	for i in 90:
		await physics_frame
	Input.action_press("accelerate", 1.0)
	var t := 0.0
	var t100 := -1.0
	var top := 0.0
	var top_at := 0.0
	# Flat out until it stops gaining (or 70 s), for the true top speed.
	while t < 70.0 and (t - top_at < 6.0 or t < 20.0):
		await physics_frame
		t += 1.0 / Engine.physics_ticks_per_second
		var kmh := car.speed * 3.6
		if kmh > top + 0.2:
			top = kmh
			top_at = t
		if t100 < 0.0 and kmh >= 100.0:
			t100 = t
	Input.action_release("accelerate")
	var notes := ""
	if real.get("traction_limited", false):
		notes += "  (0-100 not checked: the real one's launch control and tyres aren't modelled)"
	elif t100 > 0.0:
		notes += _off("0-100 (s)", id, t100, float(real["zero_100"]), ZERO_100_OFF)
	else:
		_bad += 1
		notes += "  OFF never reached 100"
	notes += _off("top speed (km/h)", id, top, float(real["top_kmh"]), TOP_OFF)
	print("CARSPEC %s driven: 0-100 %.1f s (real %.1f), top %.0f km/h (real %.0f) in gear %d at %.0f rpm%s" % [
		id, t100, float(real["zero_100"]), top, float(real["top_kmh"]), car.gear, car.rpm, notes])
	car.queue_free()
	await physics_frame


func _build_pad() -> void:
	_pad = StaticBody3D.new()
	_pad.collision_layer = Layers.GROUND
	var floor_shape := BoxShape3D.new()
	floor_shape.size = Vector3(400, 2, 8000)
	var cs := CollisionShape3D.new()
	cs.shape = floor_shape
	cs.position = Vector3(0, -1, -3900)
	_pad.add_child(cs)
	root.add_child(_pad)
