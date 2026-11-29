extends SceneTree
## Pictures of the beat card (BeatCard) without the town: a SpudDash run
## from the order to the rating, a wrong-way warning, and a Delayed & Lost
## delivery, over a stand-in street. Saves /tmp/tca-shots/beat_*.png.
##
##   VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a -s "-screen 0 1920x1080x24" \
##       godot --rendering-driver vulkan --resolution 1920x1080 --path . --script res://tools/beat_shot.gd

const BEATS := [
	["beat_1_order", {"style": "spuddash", "company": "SpudDash", "step": 1, "steps": 2, "head": "Pick up at Wren's Donuts",
		"body": "Stop at the drive-thru window", "quote": "\"Mind the pothole at the end of my driveway. It's the province's, not mine.\" (Gord)"}],
	["beat_2_window", {"style": "spuddash", "company": "SpudDash", "step": 1, "steps": 2, "head": "At the window", "sub": "Wren's Donuts",
		"body": "Hold at the window. They're counting the napkins", "_progress": "x", "_f": 0.6}],
	["beat_3_order_up", {"style": "spuddash", "company": "SpudDash", "step": 2, "steps": 2, "head": "Drop off at 45 Kent Street",
		"body": "Park and walk it to the door", "stamp": "Order up", "quote": "It's on the passenger seat. Every pothole comes off the tip."}],
	["beat_4_get_out", {"style": "spuddash", "company": "SpudDash", "step": 2, "steps": 2, "head": "You're here", "sub": "45 Kent Street",
		"body": "Park it and get out. The last bit's on foot.", "warn": true}],
	["beat_5_delivered", {"style": "spuddash", "company": "SpudDash", "step": 2, "steps": 2, "_all_done": true, "head": "+$212",
		"sub": "A dozen maple glazed to 45 Kent Street", "body": "Quick. There's a bonus in that.", "stamp": "Delivered"}],
	["beat_6_rating", {"style": "spuddash", "company": "SpudDash", "head": "From Gord", "stars": 4, "sub": "Tip $38", "sub_good": true,
		"quote": "Perfect. I'll tell my mother, and she'll tell yours."}],
	["beat_7_cancelled", {"style": "spuddash", "company": "SpudDash", "step": 1, "steps": 2, "head": "Job cancelled",
		"sub": "A dozen maple glazed to 45 Kent Street", "body": "No pay. The food's yours now, technically.", "stamp": "Cancelled", "bad": true}],
	["beat_8_freight", {"style": "Delayed & Lost", "company": "Delayed & Lost", "step": 3, "steps": 3, "_all_done": true, "head": "+$640",
		"sub": "Eight pallets of shingles to the Maritime Megastore", "body": "On time. Nobody's writing home about it.", "stamp": "Signed for"}],
]

## Where the pictures go (TCA_SHOT_DIR, else /tmp/tca-shots).
var _dir := OS.get_environment("TCA_SHOT_DIR") if OS.get_environment("TCA_SHOT_DIR") != "" else "/tmp/tca-shots"
var _card: BeatCard
var _frame := 0
var _i := 0


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(_dir)
	var sky := ColorRect.new()
	sky.color = Color(0.55, 0.7, 0.86)
	sky.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(sky)
	var road := ColorRect.new()
	road.color = Color(0.3, 0.31, 0.32)
	road.position = Vector2(0, 600)
	road.size = Vector2(1920, 480)
	sky.add_child(road)
	for x: float in [120.0, 1400.0]:
		var b := ColorRect.new()
		b.color = Color(0.62, 0.45, 0.36)
		b.position = Vector2(x, 260)
		b.size = Vector2(420, 340)
		sky.add_child(b)
	var layer := CanvasLayer.new()
	root.add_child(layer)
	_card = BeatCard.new()
	layer.add_child(_card)


func _process(_delta: float) -> bool:
	_frame += 1
	if _frame == 2:
		var menu := root.get_node_or_null("TitleMenu")
		if menu != null:
			menu.queue_free()
	if _frame < 4:
		return false
	var f := (_frame - 4) % 40
	if _card.current().has("_progress"):
		_card._t = minf(_card._t, 0.5) # as Jobs keeps it up while you hold still
	if f == 0:
		if _i >= BEATS.size():
			return true
		var b: Dictionary = (BEATS[_i][1] as Dictionary).duplicate()
		_card._cur = {}
		_card._queue.clear()
		_card._begin(b, false)
	elif f == 36:
		var img := root.get_texture().get_image()
		var path := _dir.path_join("%s.png" % BEATS[_i][0])
		img.save_png(path)
		print("saved ", path)
		_i += 1
	return false
