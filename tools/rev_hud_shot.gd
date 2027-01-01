extends SceneTree
## Pictures of the speed sign (SpeedSign) without loading
## the town, over an approved street picture: cruising, coming into the
## shift window, changing up now, and on the limiter (its lit beat). Saves
## to /tmp/tca-shots/revs_*.png (TCA_SHOT_DIR to change).
##
##   VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a -s "-screen 0 1920x1080x24" \
##       godot --rendering-driver vulkan --resolution 1920x1080 --path . --script res://tools/rev_hud_shot.gd

var _dir := OS.get_environment("TCA_SHOT_DIR") if OS.get_environment("TCA_SHOT_DIR") != "" else "/tmp/tca-shots"
var _hud: Hud
var _frame := 0
var _lit := 0
## name, km/h, gear, rpm, shift window from (0: the automatic), limiter
const STATES := [
	["revs_cruise", 54.0, "3", 2600.0, 5850.0, false],
	["revs_auto", 54.0, "3", 2600.0, 0.0, false],
	["revs_shift", 86.0, "3", 5950.0, 5850.0, false],
	["revs_limiter", 98.0, "3", 6520.0, 5850.0, true],
	["revs_fast", 134.0, "5", 5200.0, 0.0, false],
	["revs_truck", 12.0, "1 4L", 4700.0, 4600.0, false],
	["revs_reverse", 8.0, "R", 1900.0, 0.0, false],
]


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(_dir)
	var bg := TextureRect.new()
	var img := Image.load_from_file(ProjectSettings.globalize_path("res://docs/style_refs/approved/t01_downtown.jpg"))
	# (its top left: the rest has the HUD of the day it was taken in it)
	var at := AtlasTexture.new()
	at.atlas = ImageTexture.create_from_image(img)
	at.region = Rect2(0, 0, img.get_width() * 0.5, img.get_height() * 0.5)
	bg.texture = at
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(bg)
	_hud = (load("res://scenes/ui/hud.tscn") as PackedScene).instantiate() as Hud if ResourceLoader.exists("res://scenes/ui/hud.tscn") else Hud.new()
	root.add_child(_hud)


func _process(_delta: float) -> bool:
	_frame += 1
	if _frame == 1:
		var menu := root.get_node_or_null("TitleMenu")
		if menu != null:
			menu.queue_free()
	var i := (_frame - 10) / 20
	if _frame < 10:
		return false
	if i >= STATES.size():
		return true
	var st: Array = STATES[i]
	_hud.set_speed(st[1], st[2])
	_hud.set_revs(st[3], 6500.0, st[4], st[5])
	if (_frame - 10) % 20 == 19:
		if st[5]:
			# (on the pulse's lit beat, drawn a few frames already)
			if _hud._limit_lit():
				_lit += 1
			else:
				_lit = 0
			if _lit < 3:
				_frame -= 1
				return false
		var path := _dir.path_join("%s.png" % st[0])
		root.get_texture().get_image().save_png(path)
		print("saved " + path)
	return false
