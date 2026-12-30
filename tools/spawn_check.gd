extends SceneTree
## Where the player stands when the game starts: their feet against the
## ground under them (a ray from above). While the title's up they're held
## a little above it (said, not judged); once let go they must stand on it,
## not in it.
##
##   godot --headless --fixed-fps 60 --path . --script res://tools/spawn_check.gd

var _fails := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	var world: Node = main.get_node("World")
	if not world.is_built:
		await world.built
	var player := main.get("player") as Node3D
	for f in [1, 30, 60, 180, 600]:
		while Engine.get_physics_frames() < f + 1:
			await physics_frame
		_report("frame %d after the town, held" % f, player, false)
	var menu := root.get_node_or_null("TitleMenu")
	if menu != null:
		menu.call("_resume")
	for i in 120:
		await physics_frame
	_report("let go, two seconds on", player, true)
	print("SPAWN %s" % ("all ok" if _fails == 0 else "FAILED"))
	quit(1 if _fails > 0 else 0)


func _report(when: String, player: Node3D, judge: bool) -> void:
	var space := player.get_world_3d().direct_space_state
	var from := player.global_position + Vector3(0, 30, 0)
	var q := PhysicsRayQueryParameters3D.create(from, player.global_position + Vector3(0, -30, 0))
	q.exclude = [(player as CollisionObject3D).get_rid()] if player is CollisionObject3D else []
	var hit := space.intersect_ray(q)
	var ground := float((hit["position"] as Vector3).y) if not hit.is_empty() else NAN
	var feet := player.global_position.y
	var gap := feet - ground
	var ok := absf(gap) < 0.25 if judge else gap > -0.05 and gap < 1.0
	if not ok:
		_fails += 1
	print("SPAWN %-3s %s: feet %.2f, ground %.2f (%s), %+.2f m" % ["ok" if ok else "BAD", when, feet, ground, str(hit.get("collider", "none")), gap])
