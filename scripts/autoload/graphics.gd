extends Node
## The graphics setting: High (the default), Medium or Low, for older or
## basic graphics chips. F10 steps through them in the game (High, Medium,
## Low, High...); the choice is saved in user://graphics.cfg. Starting the
## game with `-- --graphics=low` (or medium, high) forces one.
##
## Low turns off the screen-space effects (ambient occlusion, bounced light,
## glow), uses sharper cheaper shadows over a shorter distance, and tells the
## shaders (through the `gfx_detail` global) to skip the fine detail: brick
## and slab relief, the depth in window openings and the reflections in glass.
## The town looks the same at a glance either way. Low also keeps the fully
## detailed part of town (the chunks with curbs, lamps, signs and collision)
## to a smaller circle round the player, and the simpler distant town to a
## shorter range.
##
## Low is also sized for laptop graphics that share the computer's memory
## (integrated AMD and Intel chips, which often get a fixed 512 MB of it).
## Going over that slice doesn't just slow the game down: the driver runs
## out of memory blocks and the game freezes and crashes (VkResult -10,
## "Can't create buffer"). So on Low there's no MSAA (at 1080p its buffers
## alone are about 125 MB), and the buildings have flat facades: no
## modelled window openings, trim or porches, the rooms behind the windows
## or the branchy trees (BuildingGenerator.facade_relief, as with
## --flat-facades). The wall and roof materials (brick, siding, shingle...)
## are drawn on every level, one texture read a pixel on Low.
## The close-up facades are most of the town's geometry, so this cuts its
## mesh data by about 60%. The facade part is chosen at start-up (it's
## built into shared materials and props), so switching to or from Low
## with F10 changes it at the next start. The simpler distant town reaches
## 450 m on Low (the haze hides most of it beyond that anyway).
##
## The -10 is VK_ERROR_TOO_MANY_OBJECTS: once the slice is full the
## allocator falls back to one small block per mesh until it hits the
## driver's limit of 4096 blocks. Measured on Low at 1080p (software
## renderer): about 290 MB at the spawn, of which ~60 MB are screen-sized
## buffers, ~80 MB town meshes and ~70 MB allocator slack. Windows' own
## desktop takes from the same slice, so a 512 MB chip can still run out.
## So on Windows the game draws with Direct3D 12 (project.godot,
## rendering_device/driver.windows; Godot falls back to Vulkan where it
## can't): Windows then spills over into ordinary memory instead of
## failing. On the Ryzen laptop that crashed with Vulkan it ran smoothly,
## without the broken triangles, and even High was playable.
## `--rendering-driver vulkan` still picks Vulkan.
##
## Medium sits between: High's shader detail and glow, but no ambient
## occlusion or bounced light, hard-edged shadows to 120 m, and the detailed
## town, the close-up facades and the distant town each a little closer in
## (280, 120 and 880 m). Other things scale with it too: the paint splats on
## walls and the ground are capped at 4000 on High, 2000 on Medium and 800
## on Low (PaintSplats, design section 3).
##
## Automatic resolution (both levels): the graphics card's own time for
## each frame is measured, and while it takes longer than the screen allows
## (or 60 fps, on a faster screen) the town is drawn at a lower resolution,
## down to 60%, and scaled up with AMD FSR, which sharpens as it goes (on
## Low plainly, which takes less memory); the menus and text stay sharp. When there's room again it steps back up. So a
## modest graphics card keeps the High look without the stutter, and a fast
## one never notices. Start with `-- --no-auto-res` to keep full resolution.
## Low starts at 60% (from the first frame, behind the loading screen) and,
## a second after the town is in, goes straight to the scale that fits:
## that way it never holds full-size buffers it would then let go of.
##
## A chip that can't make 60 fps even at 60% (a laptop on Low: GPU 17 ms at
## 60%, so every frame just missed the refresh and it ran at 30 anyway, at
## the blurriest scale) gets a steady 30 fps instead: the frame rate is
## capped at 30 and the resolution goes back up to what fits 33 ms. Same
## frame rate, a much sharper picture, and no see-saw between 60 and 30.
## It goes back to 60 when the drawing fits again with room to spare.
## Low also runs the physics (cars, people, traffic, the police) 30 times a
## second instead of 60: on a laptop's processor a busy step took 20 ms, and
## at 30 fps two steps a frame plus the drawing didn't fit. Once a frame ran
## late the next had three to catch up, then four, and a police fight sat at
## 13 fps (4 steps of 20 ms). Motion stays smooth (physics interpolation),
## and every car's springs are worked out for the step it runs at
## (Car._bump_k). Like the facades, it's chosen at start-up: switching to
## or from Low changes it at the next start. `-- --physics-60` keeps 60.
## Medium and High drop to 30 steps a second too while they're at the
## steady 30 fps (half_rate), and go back to 60 with the frame rate: at the
## cap, 60 steps a second is two a frame, and a laptop's processor couldn't
## fit two busy steps and the drawing in 33 ms (24 fps at the spawn).
## FXAA (Low) is only on at full resolution: a stretched-up picture is
## already soft at the edges, and FXAA on top of it blurred everything.
##
## Nothing here touches gameplay; it only finds the scene's WorldEnvironment
## and sun and adjusts how they draw.

enum Level { LOW, MEDIUM, HIGH }

## What each level is called on screen.
const NAMES := {Level.LOW: "Low", Level.MEDIUM: "Medium", Level.HIGH: "High"}

const SAVE_PATH := "user://graphics.cfg"

var level := Level.HIGH
## The player's Brightness (Settings): a multiplier on each scene's own
## exposure, saved with the level. 1 is the town as it's lit.
var brightness := 1.0
const BRIGHTNESS_MIN := 0.7
const BRIGHTNESS_MAX := 1.3

var _label: Label
var _label_time := 0.0
## F3: frame rate and frame times in the corner, to tell whether stutter is
## the graphics card falling behind (frames slower than the screen's refresh)
## or something else (a smooth frame rate, but jerky motion).
var _stats: Label
var _stats_frames := 0
var _stats_time := 0.0
var _stats_worst := 0.0
var _stats_slow := 0
var _stats_uneven := 0
var _stats_prev_ms := 0.0
var _stats_last_us := 0

const SCALE_MIN := 0.6
## The player's choice when the card falls behind (Settings): false keeps
## the frame rate and draws smaller (down to SCALE_MIN), true keeps the
## picture sharp (no lower than SHARP_SCALE_MIN) and drops to a steady
## 30 frames a second sooner (half_rate) instead.
var prefer_sharp := false
const SHARP_SCALE_MIN := 0.85


## The smallest the 3D picture may be drawn, by the player's choice.
func scale_min() -> float:
	return SHARP_SCALE_MIN if prefer_sharp else SCALE_MIN


func set_prefer_sharp(on: bool) -> void:
	prefer_sharp = on
	var cfg := ConfigFile.new()
	cfg.load(SAVE_PATH)
	cfg.set_value("graphics", "prefer_sharp", on)
	cfg.save(SAVE_PATH)
	if on and render_scale < SHARP_SCALE_MIN and auto_res:
		_set_scale(SHARP_SCALE_MIN)
	_over = 0.0
	_under = 0.0
	_pinned = 0.0
const SCALE_MAX := 1.0
var auto_res := not OS.get_cmdline_user_args().has("--no-auto-res")
## Current 3D render scale (1 = full resolution).
var render_scale := 1.0
## The graphics card's time per frame (ms), smoothed; 0 where it can't be measured.
var gpu_ms := 0.0
var _over := 0.0 ## seconds the card has been over budget
var _under := 0.0 ## seconds it has had plenty of room
var _settle := 0.0 ## seconds to wait after a change before judging again
## The screen's refresh rate, asked every few seconds (on Windows asking is a
## system call, too slow to make every frame).
var _hz := 0.0
var _hz_check := 0.0
## Seconds since the town last streamed a chunk in or a shader was compiled:
## the scale doesn't go up while it's busy (those frames say nothing about
## the drawing, and bigger buffers would land on top of the work). It may
## come down any time: that gives memory back.
var _busy_quiet := 0.0
## How long the drawing must be over (or comfortably under) the budget
## before the scale changes, and how long it holds after a change: a change
## rebuilds every screen-sized buffer (tens of ms, and memory), so going
## back up is seldom, not a see-saw between busy and quiet streets.
const DROP_AFTER := 1.5
const DROP_AFTER_LOW := 0.6
const RAISE_AFTER := 15.0
const RAISE_AFTER_LOW := 25.0
const HOLD_AFTER := 8.0
## Seconds pinned at the lowest scale and still over the 60 fps budget
## before dropping to a steady 30, and the 30 fps state itself.
const HALF_RATE_AFTER := 3.0
## The physics steps a second on Low (60 on the others: project.godot).
const LOW_PHYSICS_HZ := 30
var half_rate := false
var _pinned := 0.0
var _fits_60 := 0.0
## Low only: the first judgement once the town's in, straight to the scale
## that fits, up or down, after this many seconds of frames measured.
var _first_fit := false
var _first_fit_time := 0.0
const FIRST_FIT_AFTER := 1.0


func _ready() -> void:
	level = _load_level()
	var saved_b := ConfigFile.new()
	if saved_b.load(SAVE_PATH) == OK:
		brightness = clampf(float(saved_b.get_value("graphics", "brightness", 1.0)), BRIGHTNESS_MIN, BRIGHTNESS_MAX)
	for a in OS.get_cmdline_user_args() + OS.get_cmdline_args():
		if a == "--graphics=low":
			level = Level.LOW
		elif a == "--graphics=medium":
			level = Level.MEDIUM
		elif a == "--graphics=high":
			level = Level.HIGH
	# The Compatibility (OpenGL) renderer has no SSAO or SSIL anyway; give it
	# the Low shader detail too, since it is the fallback for weaker chips.
	if RenderingServer.get_current_rendering_method() == "gl_compatibility" and not _has_saved_level():
		level = Level.LOW
	# Before any chunk, material or prop is built (autoloads are ready before
	# the main scene): flat facades on Low (see the note at the top).
	if level == Level.LOW:
		BuildingGenerator.facade_relief = false
	# Low: the physics 30 times a second, not 60 (see the note at the top).
	# Before the main scene, so every car works out its springs for it.
	if level == Level.LOW and not OS.get_cmdline_user_args().has("--physics-60"):
		Engine.physics_ticks_per_second = LOW_PHYSICS_HZ
	# Trees cast from their leaf cards on High, from plain stand-ins below.
	StreetProps.card_shadows = level == Level.HIGH
	# How far small and big things are drawn on this setting (WorldLod),
	# applied to everything as it joins the scene (_on_node_added).
	WorldLod.near_share = RANGE_SHARE[level].x
	WorldLod.far_share = RANGE_SHARE[level].y
	# Low loads the half-size copies of the pictures it never shows big
	# (WorldLod.texture; switching to or from Low takes effect next start).
	WorldLod.half_textures = level == Level.LOW
	_msaa_default = ProjectSettings.get_setting("rendering/anti_aliasing/quality/msaa_3d", 0)
	_apply_msaa()
	_apply_mesh_lod()
	get_tree().node_added.connect(_on_node_added)
	_apply_shader_detail()
	var layer := CanvasLayer.new()
	layer.layer = 100
	add_child(layer)
	_label = Label.new()
	_label.position = Vector2(24, 24)
	_label.add_theme_font_size_override("font_size", 20)
	_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	_label.add_theme_constant_override("outline_size", 6)
	_label.visible = false
	layer.add_child(_label)
	_stats = Label.new()
	_stats.add_theme_font_size_override("font_size", 16)
	_stats.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	_stats.add_theme_constant_override("outline_size", 5)
	# Bottom right, over the money, the weapon and the speedometer: the top right is the
	# job card's (SpudDash and the rest), the top left the street name, the
	# wanted shields and the police radio, which the figures sat on.
	_stats.anchor_left = 1.0
	_stats.anchor_right = 1.0
	_stats.anchor_top = 1.0
	_stats.anchor_bottom = 1.0
	_stats.offset_left = -440.0
	_stats.offset_right = -16.0
	_stats.offset_top = -385.0
	_stats.offset_bottom = -385.0 # clear of the money, the weapon and the speedometer together
	_stats.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_stats.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	var saved := ConfigFile.new()
	_stats.visible = saved.load(SAVE_PATH) == OK and bool(saved.get_value("graphics", "stats", false))
	prefer_sharp = bool(saved.get_value("graphics", "prefer_sharp", false))
	layer.add_child(_stats)
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	var vp := get_viewport()
	# FSR 1 needs Forward+ or Mobile; the Compatibility renderer scales plainly.
	vp.fsr_sharpness = 0.3
	_apply_scaling_mode()
	# Low starts at the lowest scale, before the first 3D frame, and goes up
	# to what fits once it has measured the town (_first_fit). Starting at
	# full resolution and coming down meant a set of full-size buffers held
	# through the loading, then a change of scale on top of the town just
	# loaded: the highest the memory ever went (tools/memory_budget.gd).
	# Medium too (Dec 2026): Joe's laptop crashed on Medium driving
	# Belvedere at 117 km/h, drawn at 70%. Medium's full-size buffers with
	# MSAA then a change of scale took it from 425 to 618 MB.
	if level != Level.HIGH and auto_res:
		render_scale = SCALE_MIN
		_first_fit = true
		_apply_fxaa()
	# `-- --render-scale=0.6`: held at that scale, auto resolution off, to
	# see what a player on a slower card sees (tools/shot.sh --scale=).
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--render-scale="):
			auto_res = false
			_first_fit = false
			render_scale = clampf(float(a.get_slice("=", 1)), 0.25, 1.0)
			_apply_fxaa()
	vp.scaling_3d_scale = render_scale


func _on_node_added(node: Node) -> void:
	if node is GeometryInstance3D:
		WorldLod.apply(node as GeometryInstance3D)
	elif node is WorldEnvironment or node is DirectionalLight3D:
		# Wait until it is fully set up in the tree.
		_apply_to.call_deferred(node)


func _unhandled_input(event: InputEvent) -> void:
	var k := event as InputEventKey
	if k == null or not DevMode.on():
		return # players use Settings (TitleMenu); these are developer keys
	if k.pressed and not k.echo and k.keycode == KEY_F10:
		cycle()
		get_viewport().set_input_as_handled()
	elif k.pressed and not k.echo and k.keycode == KEY_F3:
		set_stats(not _stats.visible)
		get_viewport().set_input_as_handled()


## The frame rate figures in the corner (Settings' "Frame rate", or F3 in
## developer mode). Remembered.
func set_stats(show: bool) -> void:
	_stats.visible = show
	_stats.text = "measuring\u2026"
	_stats_frames = 0
	_stats_time = 0.0
	_stats_worst = 0.0
	_stats_slow = 0
	_stats_uneven = 0
	_stats_prev_ms = 0.0
	_stats_last_us = 0
	var cfg := ConfigFile.new()
	cfg.load(SAVE_PATH)
	cfg.set_value("graphics", "stats", show)
	cfg.save(SAVE_PATH)


func stats_shown() -> bool:
	return _stats.visible


func _process(delta: float) -> void:
	if _label.visible:
		_label_time -= delta
		if _label_time <= 0.0:
			_label.visible = false
	_auto_resolution(delta)
	_guard_memory(delta)
	_watch_hitches()
	if _stats.visible:
		_update_stats()


# --- graphics memory guard -----------------------------------------------------------------
# A graphics chip that shares the computer's memory (a laptop's built-in AMD
# or Intel graphics, often a fixed 512 MB slice of it) doesn't slow down when
# the game outgrows its slice: it crashes. Joe's laptop crashed on Medium
# driving Belvedere at 117 km/h twice (Dec 2026): tools/memory_budget.gd
# --drive measured Medium at 420-450 MB there, against the 300 or so a
# 512 MB slice has left once Windows' desktop has had its share. Low peaks
# about 290 MB.
#
# So on such a chip the graphics memory is read twice a second, and if it
# goes over MEM_LIMIT_SHARED_MB the game drops to Low at once (by way of
# the tiny scale, so dropping MSAA's buffers doesn't add a set on top),
# keeps it for the next start (where Low's flat facades, half-size pictures
# and 30 physics steps come in too), and says so. Already on Low and still
# over: the detailed town, its close-up facades and the distant town are
# drawn in a smaller circle (_mem_trim), once, and the scale held at its
# lowest. Never undone in the session: a see-saw at the edge of a crash is
# worse than a plainer town. The player can put the level back in
# Settings; if it goes over again, it drops again.
#
# `-- --memory-limit=MB` sets the limit on any card (0: off), to try it.

## MB of graphics memory a shared-memory chip may use before the drop:
## well over Low's peak (290), under Medium's settled 410-450.
const MEM_LIMIT_SHARED_MB := 380.0
## Seconds between readings.
const MEM_EVERY := 0.5
## The circles' share once Low has been squeezed.
const MEM_TRIM := 0.8
## 0: no guard (a card with memory of its own).
var mem_limit_mb := 0.0
## 1, or MEM_TRIM once Low itself went over.
var _mem_trim := 1.0
var _mem_next := 0.0
var _mem_started := false


func _start_memory_guard() -> void:
	_mem_started = true
	var shared := RenderingServer.get_rendering_device() != null \
		and RenderingServer.get_video_adapter_type() == RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU
	mem_limit_mb = MEM_LIMIT_SHARED_MB if shared else 0.0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--memory-limit="):
			mem_limit_mb = maxf(0.0, a.get_slice("=", 1).to_float())
	if mem_limit_mb > 0.0:
		print("Graphics: memory guard at %.0f MB (%s)" % [mem_limit_mb, RenderingServer.get_video_adapter_name()])


func _guard_memory(delta: float) -> void:
	if not _mem_started:
		_start_memory_guard()
	if mem_limit_mb <= 0.0:
		return
	_mem_next -= delta
	if _mem_next > 0.0:
		return
	_mem_next = MEM_EVERY
	var mb := Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0
	if mb <= mem_limit_mb:
		return
	if level != Level.LOW:
		var was := level_name()
		print("Graphics: %.0f MB of graphics memory on %s, over the %.0f MB this chip can hold: down to Low" % [mb, was, mem_limit_mb])
		_drop_to_low.call_deferred()
	elif _mem_trim > MEM_TRIM:
		print("Graphics: %.0f MB of graphics memory on Low, over the %.0f MB this chip can hold: the town drawn closer in" % [mb, mem_limit_mb])
		_mem_trim = MEM_TRIM
		if auto_res and render_scale > scale_min() + 0.001:
			_set_scale(scale_min())
	# Then wait for the freed memory to show before judging again.
	_mem_next = 10.0


## Down to Low a step at a time, so new buffers never land on top of old
## ones: the 3D picture to the tiny scale, then the sun's shadow map to
## Low's quarter size, then the rest, a few drawn frames apart (the
## renderer frees a buffer a couple of frames after its last use). Straight in one go, Medium's 381 MB
## went to 421 for a frame (Low's buffers, SMAA's and the new shadow map
## made before the old were gone) on the way down to 244.
func _drop_to_low() -> void:
	get_viewport().scaling_3d_scale = SWAP_SCALE
	for i in SWAP_FRAMES:
		await RenderingServer.frame_post_draw
	RenderingServer.directional_shadow_atlas_set_size(2048, true)
	for i in SWAP_FRAMES:
		await RenderingServer.frame_post_draw
	if auto_res:
		render_scale = scale_min() # Low's own start (the swap in set_level lands on it)
	set_level(Level.LOW)
	_say("Graphics down to Low: the graphics chip was nearly out of memory. Settings can put it back.", 8.0)


## A line in the top corner for `secs`.
func _say(text: String, secs: float) -> void:
	_label.text = text
	_label.visible = true
	_label_time = secs


# --- hitch log -----------------------------------------------------------------------------
# A frame much slower than the ones round it gets a line in the log
# (godot.log, in the game's user folder) saying what happened in it: chunks
# of town added, close-up facades swapped in, shaders compiled for the
# first time (the pipeline counts), the resolution changed, how many physics
# steps it had to catch up. One drive on a slow machine then says what its
# hitches are, instead of guessing.

## A frame this much slower than the usual (and over HITCH_MIN_MS) is a hitch.
const HITCH_FACTOR := 2.5
const HITCH_MIN_MS := 50.0
var _hitch_last_us := 0
var _hitch_avg_ms := 0.0
var _hitch_quiet := 0.0 ## seconds before the next line may be written
var _hitch_skipped := 0
var _hitch_count := 0
var _hitch_prev := {}
var _scale_changes := 0


func _hitch_counts() -> Dictionary:
	return {
		"near": ChunkStreamer.added_near, "far": ChunkStreamer.added_far, "facades": ChunkStreamer.facades_swapped,
		"dropped": ChunkStreamer.dropped,
		"shaders": int(Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_SURFACE)
			+ Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_MESH)
			+ Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_CANVAS)
			+ Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_DRAW)
			+ Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_SPECIALIZATION)),
		"physics": Engine.get_physics_frames(), "scale": _scale_changes,
	}


func _watch_hitches() -> void:
	var now := Time.get_ticks_usec()
	var counts := _hitch_counts()
	if _hitch_last_us == 0 or not _world_ready():
		_hitch_last_us = now
		_hitch_prev = counts
		return
	var ms := (now - _hitch_last_us) / 1000.0
	_hitch_last_us = now
	for k: String in ["near", "far", "facades", "shaders"]:
		if int(counts[k]) != int(_hitch_prev.get(k, counts[k])):
			_busy_quiet = 0.0
	_hitch_quiet = maxf(0.0, _hitch_quiet - ms / 1000.0)
	if _hitch_avg_ms <= 0.0:
		_hitch_avg_ms = ms
	if ms > HITCH_MIN_MS and ms > _hitch_avg_ms * HITCH_FACTOR:
		_hitch_count += 1
		if _hitch_quiet > 0.0:
			_hitch_skipped += 1
		else:
			var what: PackedStringArray = []
			for k: String in ["near", "far", "facades", "dropped", "shaders", "scale"]:
				var n := int(counts[k]) - int(_hitch_prev.get(k, counts[k]))
				if n > 0:
					what.append({"near": "%d chunk(s) added", "far": "%d distant chunk(s) added",
						"facades": "%d close-up facade(s) swapped in", "dropped": "%d chunk(s) freed", "shaders": "%d shader(s) compiled",
						"scale": "resolution changed"}[k] % n if k != "scale" else "resolution changed")
			var steps := int(counts["physics"]) - int(_hitch_prev.get("physics", counts["physics"]))
			var secs := Time.get_ticks_msec() / 1000
			print("HITCH %.0f ms (usual %.0f) at %d:%02d, %s: %s; %d physics steps%s" % [
				ms, _hitch_avg_ms, secs / 60, secs % 60, level_name(),
				", ".join(what) if not what.is_empty() else "nothing streamed or compiled", steps,
				"" if _hitch_skipped == 0 else " (%d more since the last line)" % _hitch_skipped])
			_hitch_skipped = 0
			_hitch_quiet = 0.5
	else:
		# The usual frame time, not counting hitches.
		_hitch_avg_ms = lerpf(_hitch_avg_ms, ms, 0.05)
	_hitch_prev = counts


## See the note at the top. The card's time follows the number of pixels
## (the square of the scale), so the scale that fits is worked out from the
## time measured and set in one go.
##
## Each change of scale has the renderer make a new set of screen-sized
## buffers before it lets go of the old ones: straight from one scale to
## another, for a frame the graphics memory jumps by 40-50 MB at 1080p
## (tools/memory_budget.gd), so it goes by way of a tiny scale (_set_scale).
## Even so a change is a hitch and a blur, so the scale
## changes as seldom as it can: not while the town is loading (the frame
## times then are the building, not the drawing, and the memory is at its
## fullest), straight to the scale that fits rather than a step at a time,
## and on Low only back up after a long spell with room to spare.
func _auto_resolution(delta: float) -> void:
	var ms := RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid())
	if ms <= 0.0 or delta > 0.5:
		return # not measurable here (or a load hitch, which says nothing about drawing)
	gpu_ms = ms if gpu_ms <= 0.0 else lerpf(gpu_ms, ms, 1.0 - exp(-delta / 0.4))
	if not auto_res or not _world_ready():
		return
	if _settle > 0.0:
		_settle -= delta
		return
	_busy_quiet += delta
	_hz_check -= delta
	if _hz_check <= 0.0:
		_hz_check = 5.0
		_hz = DisplayServer.screen_get_refresh_rate()
	var budget := 1000.0 / clampf(_hz if _hz > 0.0 else 60.0, 30.0, 60.0)
	if _first_fit:
		_first_fit_time += delta
		if _first_fit_time >= FIRST_FIT_AFTER:
			_first_fit = false
			var fit := clampf(floorf(_scale_for(budget * 0.8) / 0.05 + 0.001) * 0.05, scale_min(), SCALE_MAX) # a step under, not over
			if absf(fit - render_scale) >= 0.05 - 0.001:
				_set_scale(fit)
		return
	if _half_rate_check(delta, budget):
		return
	if half_rate:
		budget = 1000.0 / 30.0
	if gpu_ms > budget * 0.9 and render_scale > scale_min() + 0.001:
		_over += delta
		_under = 0.0
		if _over > (DROP_AFTER_LOW if level == Level.LOW else DROP_AFTER):
			# Straight to the scale that brings it to 80% of the time there is.
			if _time_now() - _raised_at < CEILING_IF_DROPPED_WITHIN:
				# It went up and couldn't hold it: not that high again for a while.
				_ceiling = render_scale - 0.01
				_ceiling_until = _time_now() + CEILING_FOR
			_set_scale(minf(render_scale - 0.05, _scale_for(budget * 0.8)))
	else:
		_over = 0.0
		# Room to go up a step: what the next step up would cost still fits.
		var up := minf(SCALE_MAX, render_scale + (0.1 if level == Level.LOW else 0.05))
		if _time_now() < _ceiling_until:
			up = minf(up, _ceiling)
		if up > render_scale + 0.001 and _cost_at(up) < budget * 0.8 and _busy_quiet > 3.0:
			_under += delta
			if _under > (RAISE_AFTER_LOW if level == Level.LOW else RAISE_AFTER):
				_set_scale(up)
				_raised_at = _time_now()
		else:
			_under = 0.0


## How the graphics card's time goes with the scale: not all of it is
## pixels (the shadow maps, the town's vertices and the fixed passes are
## the same at any scale), so this share of it grows with the pixel count
## and the rest stays. Counting all of it as pixels, the old guess, made
## every step up look a third dearer than it was, and a card with 40% of
## the frame to spare stayed at 60% (Joe's laptop: 9.9 ms of 16.7 there).
const PIXEL_SHARE := 0.7
## A raise followed by a drop within this many seconds sets a ceiling
## just under the scale it couldn't hold, kept CEILING_FOR seconds: one try
## up, then no see-saw.
const CEILING_IF_DROPPED_WITHIN := 60.0
const CEILING_FOR := 300.0
var _raised_at := -1000.0
var _ceiling := SCALE_MAX
var _ceiling_until := 0.0


## The card's time a frame at scale s, from what it takes at this one.
func _cost_at(s: float) -> float:
	var r := s / render_scale
	return gpu_ms * ((1.0 - PIXEL_SHARE) + PIXEL_SHARE * r * r)


## The scale whose frames would take `ms` of the card's time.
func _scale_for(ms: float) -> float:
	var r2 := (ms / maxf(gpu_ms, 0.001) - (1.0 - PIXEL_SHARE)) / PIXEL_SHARE
	return render_scale * sqrt(maxf(r2, 0.0))


func _time_now() -> float:
	return Time.get_ticks_msec() / 1000.0


## Steady 30 fps when the card can't make the screen's rate even at the
## lowest scale (see the note at the top), and back when it can. True if it
## changed something this frame.
func _half_rate_check(delta: float, budget: float) -> bool:
	if budget > 1000.0 / 45.0:
		return false # a 30-50 Hz screen: the budget is already that long
	if not half_rate:
		if render_scale <= scale_min() + 0.001 and gpu_ms > budget * 0.9 and _busy_quiet > 3.0:
			_pinned += delta
		else:
			_pinned = 0.0
		if _pinned > HALF_RATE_AFTER:
			_set_half_rate(true)
			# Straight up to the scale that fits 80% of 33 ms.
			_set_scale(_scale_for((1000.0 / 30.0) * 0.8))
			return true
		return false
	# Back to the full rate once the card would make it at the scale it's
	# drawing now, with room (well clear of where it dropped, so no see-saw).
	if gpu_ms < budget * 0.7 and _busy_quiet > 3.0:
		_fits_60 += delta
	else:
		_fits_60 = 0.0
	if _fits_60 > RAISE_AFTER_LOW:
		_set_half_rate(false)
		_settle = HOLD_AFTER
		return true
	return false


func _set_half_rate(on: bool) -> void:
	half_rate = on
	_pinned = 0.0
	_fits_60 = 0.0
	Engine.max_fps = 30 if on else 0
	print("Graphics: %s" % ("steady 30 fps (the card can't make the screen's rate)" if on else "back to the screen's rate"))
	# The physics at 30 steps a second with the frames, as Low runs it:
	# at 60, every frame at the cap ran two steps, and on a laptop's
	# processor two steps at a busy spot are 26 ms of the 33 (Medium at the
	# spawn: 12.9 ms a step, 24 fps).
	if level != Level.LOW and not OS.get_cmdline_user_args().has("--physics-60"):
		_set_physics_hz(LOW_PHYSICS_HZ if on else 60)


## The physics steps a second, changed in the middle of the game: every
## car's springs fitted to the new step (Car.physics_rate_changed).
func _set_physics_hz(hz: int) -> void:
	if Engine.physics_ticks_per_second == hz:
		return
	Engine.physics_ticks_per_second = hz
	for n in get_tree().get_nodes_in_group("vehicles"):
		if n is Car:
			(n as Car).physics_rate_changed()


## Whether the town is built (the loading screen is gone).
func _world_ready() -> bool:
	if _ready_seen:
		return true
	var scene := get_tree().current_scene
	var world := scene.get_node_or_null("World") if scene != null else null
	_ready_seen = world != null and bool(world.get("is_built"))
	return _ready_seen


var _ready_seen := false


## A change of scale goes by way of a tiny one, for a few frames: the
## renderer lets go of a buffer only a couple of frames after it was last
## drawn with, so going straight from one scale to the next holds both sets
## of screen-sized buffers at once (at 1080p on Low, 1.0 to 0.6 took the
## memory 43 MB over where it settled, and the FXAA switch along with it
## made a second set: tools/memory_budget.gd). Through 25%, the old set is
## gone before the new one is made, and what overlaps is the tiny set's
## 4 MB. Those frames are blurry, but three frames at the moment the card
## is struggling (or behind the loading screen) beat a crash. On Low and
## Medium (laptops sharing a small slice of the computer's memory play on
## both: at 1080p a straight change on Medium, with its MSAA buffers, was
## 150-190 MB on top of 425); High changes scale straight away.
const SWAP_SCALE := 0.25
const SWAP_FRAMES := 3
var _swap_frames := 0


func _set_scale(s: float) -> void:
	var old := render_scale
	render_scale = clampf(snappedf(s, 0.05), scale_min(), SCALE_MAX)
	_scale_changes += 1
	if level == Level.HIGH:
		# High (cards with memory of their own, as a rule): straight to the
		# new scale, no blurry frames. The overlap is a frame's worth.
		get_viewport().scaling_3d_scale = render_scale
		_apply_fxaa()
	else:
		# FXAA follows the scale it's going to, switched while the buffers are tiny.
		get_viewport().scaling_3d_scale = SWAP_SCALE
		_apply_fxaa()
		_swap_frames = SWAP_FRAMES
		if not RenderingServer.frame_post_draw.is_connected(_swap_step):
			RenderingServer.frame_post_draw.connect(_swap_step)
	gpu_ms *= (1.0 - PIXEL_SHARE) + PIXEL_SHARE * pow(render_scale / old, 2.0) # a guess until it's measured at the new size
	_over = 0.0
	_under = 0.0
	_settle = HOLD_AFTER


## Counted in frames drawn, not processed: the tree may be paused (the map,
## the phone) and the swap still has to finish.
func _swap_step() -> void:
	_swap_frames -= 1
	if _swap_frames <= 0:
		RenderingServer.frame_post_draw.disconnect(_swap_step)
		get_viewport().scaling_3d_scale = render_scale


## Real time between frames (not the smoothed delta), summed over a second.
## "Late" counts frames that took over 1.5 times the screen's refresh (or the
## 30 fps cap's 33 ms): each one is a frame the screen showed twice.
## "Uneven" counts frames a third of a refresh longer or shorter than the one
## before (39 ms then 27 ms, say): at the 30 fps cap the cap is a timer, not
## the screen's refresh, so frames like that land on the screen 50 and 17 ms
## apart, a judder "late" never sees. "CPU" is the slowest frame's work on
## the processor this second (scripts, physics and handing the drawing over,
## which waits for the graphics card when that's behind) and the slowest
## physics step: when the CPU figure is near the frame time, the stutter is
## the processor, not the graphics card.
func _update_stats() -> void:
	var now := Time.get_ticks_usec()
	if _stats_last_us == 0:
		_stats_last_us = now
		return
	var ms := (now - _stats_last_us) / 1000.0
	_stats_last_us = now
	_stats_frames += 1
	_stats_time += ms
	_stats_worst = maxf(_stats_worst, ms)
	var hz := DisplayServer.screen_get_refresh_rate()
	if hz <= 0.0:
		hz = 60.0
	if ms > 1500.0 / (30.0 if half_rate else hz):
		_stats_slow += 1
	if _stats_prev_ms > 0.0 and absf(ms - _stats_prev_ms) > 1000.0 / hz / 3.0:
		_stats_uneven += 1
	_stats_prev_ms = ms
	if _stats_time < 1000.0:
		return
	# Where the draw calls go: the town, cars and people (the camera's own
	# pass), the sun's shadows, and the HUD and menus (2D). The setting's
	# budget is for the worst busy street (tools/view_budget.gd).
	var vp := get_viewport().get_viewport_rid()
	var split := "town %d  ·  shadows %d  ·  HUD %d  ·  budget %d" % [
		RenderingServer.viewport_get_render_info(vp, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME),
		RenderingServer.viewport_get_render_info(vp, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME),
		RenderingServer.viewport_get_render_info(vp, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_CANVAS, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME),
		DRAW_CALL_BUDGET[level]]
	_stats.text = "%d fps  ·  avg %.1f ms  ·  worst %.0f ms\nlate frames %d  ·  uneven %d  ·  screen %.2f Hz\n%s\nCPU worst %.1f ms  ·  physics step %.1f ms\n%s\n%d draw calls  ·  %.1fM triangles\n%s" % [
		roundi(_stats_frames * 1000.0 / _stats_time), _stats_time / _stats_frames, _stats_worst,
		_stats_slow, _stats_uneven, hz, level_name() + ("  ·  30 fps cap" if half_rate else ""),
		Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0,
		Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0,
		("GPU %.1f ms  ·  drawn at %d%%%s" % [gpu_ms, roundi(render_scale * 100.0), "" if auto_res else " (auto off)"]) if gpu_ms > 0.0 else "GPU time not measurable here",
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1e6, split]
	_stats_frames = 0
	_stats_time = 0.0
	_stats_worst = 0.0
	_stats_slow = 0
	_stats_uneven = 0


## How far round the player the town is built in full detail (metres).
func detail_radius() -> float:
	return [200.0, 280.0, 330.0][level] * _mem_trim


## How far round the player buildings get their close-up facades: real
## window openings, trim, porches and chimneys (metres).
func facade_radius() -> float:
	return [90.0, 120.0, 150.0][level] * _mem_trim


## How far the simpler distant town reaches (metres), to a chunk's nearest
## edge. ChunkStreamer caps it 60 m short of the camera's far plane (900 m),
## since a chunk past that can't be seen: 840 m on High and Medium.
func distant_radius() -> float:
	return [450.0, 880.0, 1000.0][level] * _mem_trim


## The level's name ("High"), or another level's.
func level_name(l := -1) -> String:
	return str(NAMES.get(level if l < 0 else l, "High"))


## The Brightness slider (Settings): every scene's exposure times `b`, at
## once, and remembered.
func set_brightness(b: float) -> void:
	brightness = clampf(b, BRIGHTNESS_MIN, BRIGHTNESS_MAX)
	for node in get_tree().root.find_children("*", "WorldEnvironment", true, false):
		_apply_to(node)
	var cfg := ConfigFile.new()
	cfg.load(SAVE_PATH)
	cfg.set_value("graphics", "brightness", brightness)
	cfg.save(SAVE_PATH)


## The next level down, wrapping from Low back to High (F10, the menu).
func cycle() -> void:
	set_level(Level.HIGH if level == Level.LOW else ((level - 1) as Level))


func set_level(new_level: Level) -> void:
	level = new_level
	_apply_shader_detail()
	# Down to Low, MSAA's buffers go and plain ones come: by way of the tiny
	# scale (_set_scale), so the two sets never sit in memory together.
	var msaa_changes := get_viewport().msaa_3d != (Viewport.MSAA_DISABLED if level == Level.LOW else (_msaa_default as Viewport.MSAA))
	if msaa_changes and level != Level.HIGH:
		get_viewport().scaling_3d_scale = SWAP_SCALE
		_swap_frames = SWAP_FRAMES
		if not RenderingServer.frame_post_draw.is_connected(_swap_step):
			RenderingServer.frame_post_draw.connect(_swap_step)
	_apply_msaa()
	_apply_mesh_lod()
	_apply_scaling_mode()
	StreetProps.set_foliage_shadows(get_tree(), level == Level.HIGH)
	WorldLod.near_share = RANGE_SHARE[level].x
	WorldLod.far_share = RANGE_SHARE[level].y
	for node in get_tree().root.find_children("*", "GeometryInstance3D", true, false):
		WorldLod.apply(node as GeometryInstance3D)
	for node in get_tree().root.find_children("*", "WorldEnvironment", true, false):
		_apply_to(node)
	for node in get_tree().root.find_children("*", "DirectionalLight3D", true, false):
		_apply_to(node)
	var cfg := ConfigFile.new()
	cfg.load(SAVE_PATH) # keeps the frame rate switch
	cfg.set_value("graphics", "level", level_name().to_lower())
	cfg.save(SAVE_PATH)
	_label.text = ("Graphics: %s  (F10 to switch)" if DevMode.on() else "Graphics: %s") % level_name()
	_label.visible = true
	_label_time = 2.5


## How the town is scaled up when it's drawn below full resolution: AMD FSR,
## which sharpens, on High and Medium; plainly on Low, since FSR keeps its
## own full-size buffers (about 20 MB of graphics memory at 1080p), and on
## the Compatibility renderer, which has no FSR. FSR on Low, even on a card
## with memory to spare, was tried (Nov 2026) and crawled more, not less,
## by tools/flicker.py: the big lot 0.49 plain with SMAA, 0.83 with FSR
## sharpening as on High, 0.60 with no sharpening at all.
func _apply_scaling_mode() -> void:
	var plain := level == Level.LOW or RenderingServer.get_current_rendering_method() == "gl_compatibility"
	get_viewport().scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR if plain else Viewport.SCALING_3D_MODE_FSR


## The project's MSAA (High and Medium), read at start-up.
var _msaa_default := 0


## No MSAA on Low: its colour and depth buffers are the biggest single use
## of graphics memory after the town's meshes.
func _apply_msaa() -> void:
	get_viewport().msaa_3d = Viewport.MSAA_DISABLED if level == Level.LOW else (_msaa_default as Viewport.MSAA)
	_apply_fxaa()
	# Soft shadow filtering, per pixel over the whole screen: none on Low,
	# lighter on Medium (the project's setting, soft medium, on High). Low's
	# "very low" soft filter took so few samples it drew shadow edges, and
	# the shade on a car's hood, as a stipple of dots, stretched up from 60%
	# into a crawling grain; hard edges are clean, and cheaper.
	var q: RenderingServer.ShadowQuality = [RenderingServer.SHADOW_QUALITY_HARD, RenderingServer.SHADOW_QUALITY_SOFT_LOW, RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM][level]
	RenderingServer.directional_soft_shadow_filter_set_quality(q)
	RenderingServer.positional_soft_shadow_filter_set_quality(q)


## Low has no MSAA, so every edge (poles, cars, people, rooflines) stepped
## and crawled: SMAA instead, at every scale. FXAA was only on at full
## resolution, since below it, on a picture already soft from the stretch,
## it made the whole town look out of focus; SMAA finds the edges and
## smooths only those, so the lettering stays crisp. It cut the crawl a
## tenth more at every spot tools/flicker.py measured (on top of the
## thin-line fixes). Its buffers are full screen size: about 14 MB at
## 1080p, which Joe judged fair (Nov 2026; Low peaks about 250 MB of its
## 320 MB budget).
func _apply_fxaa() -> void:
	var aa := Viewport.SCREEN_SPACE_AA_DISABLED
	if level == Level.LOW:
		aa = Viewport.SCREEN_SPACE_AA_SMAA
	get_viewport().screen_space_aa = aa


## How readily the renderer switches a mesh to a simpler automatic LOD
## (ModelLod, docs/world_art.md W1): it picks the simplest level whose
## error is under this many pixels. 1 on High (Godot's default: free to
## look at), 2 on Medium, 4 on Low, where a few pixels of error on a chip
## drawing at 60% scale are lost in the upscale anyway. Every building,
## prop, tree and car has LODs, so this cuts the triangles (and shadow
## triangles) of everything a little way off, more as detail is added.
const MESH_LOD_THRESHOLD := [4.0, 2.0, 1.0]
## Each setting's share of every draw distance (WorldLod.near_share): x for
## small things (40 m), y for big ones (300 m and more). Low draws a bench
## to 25 m rather than 40, a parked car to 95 m rather than 150, a lamp to
## 240 m rather than 300; buildings and streets aren't visibility-ranged
## and don't change. High is the full look.
## Draw calls a frame each setting is built to stay under at the busiest
## spots (Low, Medium, High): what a laptop's built-in graphics, a modest
## card (GTX 1650 / RX 6500 class) and a mid-range one (RTX 3060 / RX 6600
## class) draw in time for 60 fps at 1080p. tools/view_budget.gd checks
## them, and F3 shows them.
const DRAW_CALL_BUDGET := [900, 1600, 2500]
const RANGE_SHARE := [Vector2(0.55, 0.8), Vector2(0.75, 0.95), Vector2(1.0, 1.0)]
## m: where the haze is full on Low (see _apply_to), a little past where
## Low's distant town ends (distant_radius plus most of a chunk).
const FOG_END_LOW := 640.0


func _apply_mesh_lod() -> void:
	get_viewport().mesh_lod_threshold = MESH_LOD_THRESHOLD[level]


func _apply_shader_detail() -> void:
	RenderingServer.global_shader_parameter_set("gfx_detail", 0.0 if level == Level.LOW else 1.0)
	# Without SSAO (Low and Medium) the walls shade their own feet, for
	# nothing (building_wall_body.gdshaderinc), so the town isn't flat.
	RenderingServer.global_shader_parameter_set("gfx_contact", 0.0 if level == Level.HIGH else 1.0)


func _apply_to(node: Node) -> void:
	if not is_instance_valid(node):
		return
	var high := level == Level.HIGH
	var low := level == Level.LOW
	if node is WorldEnvironment:
		var env := (node as WorldEnvironment).environment
		if env == null:
			return
		env.ssao_enabled = high
		# SSIL is Forward+ only; leaving it off in the scene file keeps the
		# Compatibility renderer from warning about it.
		env.ssil_enabled = high and RenderingServer.get_current_rendering_method() == "forward_plus"
		env.glow_enabled = not low
		# The player's Brightness, on the scene's own exposure.
		if not env.has_meta("exposure"):
			env.set_meta("exposure", env.tonemap_exposure)
		env.tonemap_exposure = float(env.get_meta("exposure")) * brightness
		# The haze is depth fog (scenes/main.tscn): clear to 200 m, then
		# thickening to the camera's far plane (fog_depth_end 0), so the town
		# from a hill is crisp and only the horizon is soft. Exponential fog
		# veiled everything past a hundred metres, the hill view most of all
		# (it looks through 250-900 m of it). Low's distant town stops at
		# 450 m (a chunk's near edge), so there the haze is full by
		# FOG_END_LOW and the town's edge melts into it as before.
		if env.fog_mode == Environment.FOG_MODE_DEPTH:
			if not env.has_meta("fog_end"):
				env.set_meta("fog_end", env.fog_depth_end)
			env.fog_depth_end = FOG_END_LOW if low else float(env.get_meta("fog_end"))
		# The sky's lighting (ambient light and reflections) is a cube map
		# with its blurred levels: 256 a side by default. On Low, 64 lights
		# the town the same (the ambient is from its blurriest levels) for a
		# sixteenth of the memory; reflections are softer, and Low draws
		# glass without them anyway.
		if env.sky != null:
			env.sky.radiance_size = Sky.RADIANCE_SIZE_64 if low else Sky.RADIANCE_SIZE_256
	elif node is DirectionalLight3D:
		var sun := node as DirectionalLight3D
		# Soft contact-hardening shadows are the costly part on High.
		sun.light_angular_distance = 0.5 if high else 0.0
		sun.directional_shadow_max_distance = [90.0, 120.0, 160.0][level]
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if low else DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
		# The first split as a share of the distance: 8% (7 m) suits four
		# splits; with two, the second would stretch one half of the map
		# over the rest, blurry and crawling, so a quarter there.
		if not sun.has_meta("split_1"):
			sun.set_meta("split_1", sun.directional_shadow_split_1)
		sun.directional_shadow_split_1 = 0.25 if low else float(sun.get_meta("split_1"))
		RenderingServer.directional_shadow_atlas_set_size(2048 if low else 4096, true)


func _has_saved_level() -> bool:
	var cfg := ConfigFile.new()
	return cfg.load(SAVE_PATH) == OK and cfg.has_section_key("graphics", "level")


func _load_level() -> Level:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) == OK:
		match str(cfg.get_value("graphics", "level", "high")):
			"low":
				return Level.LOW
			"medium":
				return Level.MEDIUM
	return Level.HIGH
