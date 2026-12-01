extends SceneTree
## Checks looking round from a vehicle (CameraRig's free look), headless and
## without the town:
##
##   godot --headless --fixed-fps 60 --path . --script res://tools/look_check.gd
##
## Stopped, the right stick turns the view and it stays there; crawling
## along it still stays; driving off it comes round behind; a crane with
## its legs down keeps it however it's driven; RB on a forklift's levers
## leaves the view still. One "LOOK" line per check; exits non-zero with
## "LOOK FAIL" lines if any fail.

var _failures := 0
var _rig: CameraRig
var _car: Node3D


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	print("LOOK %s %s" % ["ok  " if ok else "FAIL", what])
	if not ok:
		_failures += 1


func _seconds(s: float, speed := 0.0) -> void:
	var n := roundi(s * 60.0)
	for i in n:
		_car.set("speed", speed)
		_car.global_position += Vector3(0.0, 0.0, -speed / 60.0)
		_rig.follow_yaw = 0.0
		await process_frame


## How far the view sits round from straight behind (degrees).
func _off() -> float:
	return absf(rad_to_deg(angle_difference(_rig.yaw, 0.0)))


func _look(s: float) -> void:
	Input.action_press("camera_right")
	await _seconds(s)
	Input.action_release("camera_right")


func _run() -> void:
	var w := Node3D.new()
	root.add_child(w)
	var s := GDScript.new()
	s.source_code = "extends Node3D\nvar speed := 0.0\n"
	s.reload()
	_car = Node3D.new()
	_car.set_script(s)
	w.add_child(_car)
	_rig = (load("res://scenes/camera/camera_rig.tscn") as PackedScene).instantiate() as CameraRig
	w.add_child(_rig)
	_rig.target = _car
	_rig.set_vehicle_mode(true)
	_rig.snap_to_target()
	await _seconds(0.5)

	await _look(0.6)
	var turned := _off()
	await _seconds(4.0)
	_check(turned > 30.0 and _off() > turned - 5.0, "stopped, looked %.0f° round, still %.0f° round 4 s later" % [turned, _off()])
	await _seconds(3.0, 2.0)
	_check(_off() > turned - 5.0, "crawling at 7 km/h it stays (%.0f°)" % _off())
	await _seconds(4.0, 8.0)
	_check(_off() < 10.0, "driving off at 29 km/h it comes round behind (%.0f°)" % _off())

	await _seconds(1.0)
	await _look(0.6)
	await _seconds(1.0)
	await _seconds(4.0, 8.0)
	_check(_off() < 10.0, "looking round while driving, it comes back behind as before (%.0f°)" % _off())

	_car.set("speed", 0.0)
	await _seconds(1.0)
	_rig.hold_look = true
	await _look(0.6)
	turned = _off()
	await _seconds(4.0, 8.0)
	_check(turned > 30.0 and _off() > turned - 5.0, "held (a crane's legs down), it stays at any speed (%.0f°)" % _off())
	_rig.hold_look = false
	await _seconds(3.0, 8.0)
	_check(_off() < 10.0, "let go and driving, it comes round (%.0f°)" % _off())

	await _seconds(2.0)
	var before := _rig.yaw
	_rig.stick_taken = true
	await _look(0.6)
	var moved := absf(rad_to_deg(angle_difference(_rig.yaw, before)))
	_check(moved < 1.0, "the right stick on a forklift's levers leaves the view (moved %.1f°)" % moved)
	_rig.stick_taken = false

	print("LOOK %s" % ("all ok" if _failures == 0 else "%d FAILED" % _failures))
	quit(1 if _failures > 0 else 0)
