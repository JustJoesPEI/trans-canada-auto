class_name CarMirrors
extends Node3D
## The mirrors working, from the driver's seat of the car you drive: the
## rear-view and both door mirrors show the street behind you. Players
## notice a mirror that's only a grey slab (the driving games people rate
## all have working ones, and sim players complain when theirs lose
## detail), and in first person it's where you look for the police.
##
## One small view behind the car, wide, drawn into a texture, feeds all
## three: each mirror shows its own part of it, flipped as a mirror
## flips it (the rear-view the middle, each door mirror its own side).
## A second view per mirror would be three extra drawings of the town;
## one is the cost, and it's kept small:
##
##   High    the view every frame, 640 x 200, out to 110 m
##   Medium  every other frame, 480 x 150, out to 70 m
##   Low     none drawn: a still picture of sky over a grey road on the
##           glass, so it reads as a mirror, not a slab (Low is for
##           laptops sharing 512 MB, docs/world_art.md); the same on any
##           setting with Settings' mirrors switch off (SeatSettings)
##
## What it adds at the busiest corner downtown (tools/view_budget.gd
## --mirrors): about 320 draw calls on Medium and 560 on High, in budget.
##
## Its own environment, the world's without the screen-space effects
## (ambient occlusion, bounced light, glow): at this size they don't show.
## Its haze starts sooner and is full at the view's far end, so the town
## fades out behind you instead of stopping. (Out to 150 and 250 m the
## view drew 500 to 900 calls at the busiest corners, nearly half the
## frame again; at a mirror's size nothing that far shows.)
## Made by CameraRig when the driver's seat view starts and freed when it
## ends; only for a car whose builder says where its glass is
## (CarBuilder.mirror_glass), or a truck whose model does (shape "mirrors").
##
## A truck's door mirrors are for watching its trailer: the one view is
## from high over the back of the cab ("mirror_eye"), looking back down
## along the trailer, narrower (TRUCK_WIDTH), and each mirror shows its own
## side of it from the middle out (TRUCK_DOOR): the trailer's flank, the
## ground beside it and, backing to a dock, the line on that side.

const SIZE_HIGH := Vector2i(640, 200)
const SIZE_MEDIUM := Vector2i(480, 150)
const FAR_HIGH := 110.0
const FAR_MEDIUM := 70.0
## The view's width across (degrees): the rear-view takes the middle
## REAR_SHARE of it, the door mirrors the outer DOOR_SHARE each side.
const WIDTH := 104.0
const REAR_SHARE := 0.34
const DOOR_SHARE := 0.3
const TRUCK_WIDTH := 64.0
const TRUCK_DOOR := 0.42
const TRUCK_LOOK_DOWN := 9.0 ## degrees
## Glass a touch dark and blue, as mirror glass is (the view is unshaded).
const TINT := Color(0.86, 0.88, 0.92)

var _car: Car
var _vp: SubViewport
var _cam: Camera3D
var _frame := 0
var _every := 1


## Mirrors for `car`, at the graphics level `level` (Graphics.Level: 0 Low).
static func make(car: Car, level: int) -> CarMirrors:
	if car == null or _glass_of(car).is_empty():
		return null
	var m := CarMirrors.new()
	m.name = "Mirrors"
	m._car = car
	m._setup(level)
	return m


## Where the mirror glass is on `car` ([middle, half across, half up], in
## its frame): from the car's builder, or a truck's model.
static func _glass_of(car: Car) -> Array:
	if car._builder != null:
		return car._builder.mirror_glass
	var out: Array = []
	for g: Array in car.shape.get("mirrors", []):
		out.append([Vector3(g[0][0], g[0][1], g[0][2]), Vector3(g[1][0], g[1][1], g[1][2]), Vector3(g[2][0], g[2][1], g[2][2])])
	return out


func _truck() -> bool:
	return _car.shape.has("mirror_eye")


func _setup(level: int) -> void:
	var body := _car.get_node_or_null("Body") as Node3D
	var parent: Node3D = body if body != null else _car
	parent.add_child(self)
	var tex: Texture2D = null
	if level > 0:
		var high := level >= 2
		_every = 1 if high else 2
		_vp = SubViewport.new()
		_vp.size = SIZE_HIGH if high else SIZE_MEDIUM
		_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		_vp.msaa_3d = Viewport.MSAA_DISABLED
		_vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
		_vp.use_taa = false
		_vp.positional_shadow_atlas_size = 0
		_vp.mesh_lod_threshold = 4.0 # as Low's: a mirror is small
		add_child(_vp)
		_cam = Camera3D.new()
		_cam.keep_aspect = Camera3D.KEEP_WIDTH
		_cam.fov = TRUCK_WIDTH if _truck() else WIDTH
		_cam.near = 0.25
		_cam.far = FAR_HIGH if high else FAR_MEDIUM
		_cam.environment = _plain_environment(_cam.far)
		_vp.add_child(_cam)
		tex = _vp.get_texture()
	else:
		tex = _still()
	var aspect := float(SIZE_HIGH.x) / float(SIZE_HIGH.y) if _vp == null else float(_vp.size.x) / float(_vp.size.y)
	for g: Array in _glass_of(_car):
		var c: Vector3 = g[0]
		var hx: Vector3 = g[1]
		var hy: Vector3 = g[2]
		var q := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(hx.length() * 2.0, hy.length() * 2.0) * 0.96
		q.mesh = qm
		q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var n := hx.cross(hy).normalized()
		if n.z < 0.0:
			n = -n # facing back, at the driver
		q.transform = Transform3D(Basis(hx.normalized(), hy.normalized(), n).orthonormalized(), c + n * 0.0015)
		# Which part of the view: the rear-view (in the middle of the car)
		# the middle, a door mirror its own side. The car's left is the
		# right of a view looking back, so the left mirror takes the right.
		var u0 := 0.5 - REAR_SHARE * 0.5
		var u1 := 0.5 + REAR_SHARE * 0.5
		if _truck():
			# From the middle out: the trailer's own side of it.
			u0 = 0.5 if c.x < 0.0 else 0.5 - TRUCK_DOOR
			u1 = u0 + TRUCK_DOOR
		elif c.x < -0.3:
			u0 = 1.0 - DOOR_SHARE
			u1 = 1.0
		elif c.x > 0.3:
			u0 = 0.0
			u1 = DOOR_SHARE
		# As tall a slice as keeps the picture's proportions, about the
		# middle (a touch below: the road matters more than the sky).
		var glass_aspect := qm.size.x / maxf(qm.size.y, 0.001)
		var v_span := clampf((u1 - u0) * aspect / glass_aspect, 0.05, 1.0)
		var v0 := clampf(0.54 - v_span * 0.5, 0.0, 1.0 - v_span)
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_texture = tex
		mat.albedo_color = TINT
		mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
		# Flipped as a mirror flips it: the glass's left shows the slice's right.
		mat.uv1_scale = Vector3(-(u1 - u0), v_span, 1.0)
		mat.uv1_offset = Vector3(u1, v0, 0.0)
		q.material_override = mat
		add_child(q)


func _process(_delta: float) -> void:
	if _vp == null or not is_instance_valid(_car):
		return
	_frame += 1
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS if _frame % _every == 0 else SubViewport.UPDATE_DISABLED
	# Just behind the roof's back edge, at the driver's eye height,
	# looking back down the road the way the car has come.
	var xf := _car.get_global_transform_interpolated()
	if _truck():
		var e: Array = _car.shape["mirror_eye"]
		var back_dir := xf.basis.z.normalized()
		back_dir.y = lerpf(back_dir.y, 0.0, 0.7)
		_cam.global_transform = Transform3D(Basis.looking_at(back_dir, Vector3.UP), xf * Vector3(e[0], e[1], e[2])) \
			* Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-TRUCK_LOOK_DOWN)), Vector3.ZERO)
		return
	var eye := _car.eye_point()
	var back := float(_car.shape.get("length", 4.4)) * 0.5 + 0.15
	var at := xf * Vector3(0.0, eye.y + 0.05, back)
	var fwd := xf.basis.z.normalized() # the car's back
	fwd.y = lerpf(fwd.y, 0.0, 0.7) # level-ish, as a mirror set for the road
	_cam.global_transform = Transform3D(Basis.looking_at(fwd, Vector3.UP), at) * Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-2.5)), Vector3.ZERO)


## The world's environment without what doesn't show in a mirror.
func _plain_environment(far: float) -> Environment:
	var we := _find_env(get_tree().root)
	if we == null or we.environment == null:
		return null
	var env := we.environment.duplicate() as Environment
	env.ssao_enabled = false
	env.ssil_enabled = false
	env.sdfgi_enabled = false
	env.ssr_enabled = false
	env.glow_enabled = false
	if env.fog_enabled and env.fog_mode == Environment.FOG_MODE_DEPTH:
		env.fog_depth_begin = far * 0.35
		env.fog_depth_end = 0.0 # (the view's far end)
	return env


static func _find_env(n: Node) -> WorldEnvironment:
	if n is WorldEnvironment:
		return n as WorldEnvironment
	for c in n.get_children():
		var f := _find_env(c)
		if f != null:
			return f
	return null


## Low's still mirror: sky fading down to a grey road with a pale line,
## soft, as a mirror out of the corner of your eye. Made once.
static var _still_tex: Texture2D
static func _still() -> Texture2D:
	if _still_tex != null:
		return _still_tex
	var img := Image.create(64, 32, false, Image.FORMAT_RGB8)
	for y in 32:
		var t := float(y) / 31.0
		for x in 64:
			var c: Color
			if t < 0.5:
				c = Color(0.62, 0.72, 0.82).lerp(Color(0.8, 0.83, 0.85), t / 0.5)
			else:
				var r := (t - 0.5) / 0.5
				c = Color(0.48, 0.5, 0.5).lerp(Color(0.32, 0.33, 0.34), r)
				# The road narrowing to the middle, its centre line.
				var half := lerpf(0.04, 0.5, r)
				if absf(float(x) / 63.0 - 0.5) > half:
					c = Color(0.36, 0.42, 0.3)
				elif absf(float(x) / 63.0 - 0.5) < 0.008 + r * 0.01:
					c = Color(0.85, 0.78, 0.45)
			img.set_pixel(x, y, c)
	_still_tex = ImageTexture.create_from_image(img)
	return _still_tex
