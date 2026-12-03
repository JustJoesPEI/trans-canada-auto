extends SceneTree
## How many draw calls the HUD's drawn shapes cost, with the real renderer:
## the wanted level's four shields at level 4, the paint meter with hits
## taken and arrows to whoever hit you (CombatHud), and the crosshair with a
## hit tick, each alone on an empty screen, as the overlay's "HUD" figure
## counts them (Graphics: the 2D draw calls).
##
##   VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a -s "-screen 0 1920x1080x24" \
##       godot --rendering-driver vulkan --path . --script res://tools/hud_draw_calls.gd
##
## Prints "HUDCALLS <part> <draw calls>" for each and in all.


func _initialize() -> void:
	_run.call_deferred()


func _calls() -> int:
	for i in 4:
		await process_frame
	return RenderingServer.viewport_get_render_info(root.get_viewport_rid(),
		RenderingServer.VIEWPORT_RENDER_INFO_TYPE_CANVAS, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)


func _run() -> void:
	root.size = Vector2i(1600, 900)
	var layer := CanvasLayer.new()
	layer.layer = 128 # (over the title screen's loading art)
	root.add_child(layer)
	var base: int = await _calls()
	print("HUDCALLS empty screen %d" % base)
	var total := 0
	# The wanted level, 4.
	var wanted := root.get_node("Wanted")
	var wh := WantedHud.new()
	layer.add_child(wh)
	wh.set_process(false) # (its status asks the police, not here)
	wanted.call("debug_set_level", 4)
	wh._name.visible = false # (the shapes, not the text)
	wh._pill.visible = false
	wh._wash_note.visible = false
	var n: int = await _calls()
	print("HUDCALLS wanted shields %d" % (n - base))
	total += n - base
	wh.visible = false
	# The paint meter: 6 of 8 taken, the last flashing, two arrows.
	var holder := GDScript.new()
	holder.source_code = "extends Node3D\nvar body_paint: BodyPaint\n"
	holder.reload()
	var me: Node3D = holder.new()
	var bp := BodyPaint.new()
	me.add_child(bp)
	me.set("body_paint", bp)
	root.add_child(me)
	var ch := CombatHud.new()
	layer.add_child(ch)
	ch.setup(me)
	bp.hits = 6
	ch._arrows.append({"from": Vector3(20, 0, 0), "colour": Color.ORANGE, "t": 1.0})
	ch._arrows.append({"from": Vector3(-20, 0, 5), "colour": Color.CYAN, "t": 1.0})
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.make_current()
	ch.queue_redraw()
	n = await _calls()
	print("HUDCALLS paint meter and arrows %d" % (n - base))
	total += n - base
	ch.visible = false
	# The crosshair with a hit tick.
	var cross := Control.new()
	layer.add_child(cross)
	cross.position = Vector2(800, 450)
	var cb := ShapeBatch.new(cross)
	cross.draw.connect(func() -> void:
		cb.begin()
		Hud.draw_crosshair(cb, 14.0, true, HudStyle.PAPER)
		cb.flush())
	cross.queue_redraw()
	n = await _calls()
	print("HUDCALLS crosshair with a hit tick %d" % (n - base))
	total += n - base
	print("HUDCALLS all %d" % total)
	# A picture of all three together (--shot=path.png), to see they look
	# as they did.
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot="):
			wh.visible = true
			ch.visible = true
			for i in 4:
				await process_frame
			root.get_texture().get_image().save_png(a.trim_prefix("--shot="))
	quit()
