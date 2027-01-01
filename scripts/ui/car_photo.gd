class_name CarPhoto
extends TextureRect
## A picture of one of your cars from the side, in its own paint (the
## phone's Garage): taken once per look with a camera of its own, then kept
## as a plain picture, and the camera put away. Nothing's drawn for it
## after that.

const SHOT := Vector2i(660, 260)
## Pictures taken this run, by look; the oldest goes past KEEP.
const KEEP := 12
static var _taken := {}


static func of(model_id: String, paint: Color) -> CarPhoto:
	var p := CarPhoto.new()
	p.process_mode = Node.PROCESS_MODE_ALWAYS
	p.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	p.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	p.ready.connect(p._take.bind(model_id, paint), CONNECT_ONE_SHOT)
	return p


func _take(model_id: String, paint: Color) -> void:
	var key := "%s|%s" % [model_id, paint.to_html(false)]
	if _taken.has(key):
		texture = _taken[key]
		return
	if DisplayServer.get_name() == "headless":
		return
	var vp := SubViewport.new()
	vp.size = SHOT
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	_stage(vp)
	var car := Car.photo_model(model_id, paint)
	vp.add_child(car)
	# Square on from the left, the whole car in with a little room.
	var aabb := AABB()
	for mi: MeshInstance3D in car.find_children("*", "MeshInstance3D", true, false):
		var at := mi.transform
		if mi.get_parent() != car:
			at = (mi.get_parent() as Node3D).transform * at
		aabb = at * mi.get_aabb() if aabb.size == Vector3.ZERO else aabb.merge(at * mi.get_aabb())
	var cam := Camera3D.new()
	cam.fov = 16.0
	var mid := aabb.get_center()
	var tall := maxf(aabb.size.y * 1.45, aabb.size.z * 1.14 * SHOT.y / SHOT.x)
	var away := tall * 0.5 / tan(deg_to_rad(cam.fov * 0.5)) + aabb.size.x * 0.5
	cam.position = Vector3(mid.x - away, mid.y + away * 0.06, mid.z)
	vp.add_child(cam)
	add_child(vp)
	cam.look_at(mid + Vector3(0, aabb.size.y * 0.02, 0))
	cam.current = true
	await RenderingServer.frame_post_draw
	if not is_instance_valid(self) or not is_inside_tree():
		return
	var tex := ImageTexture.create_from_image(vp.get_texture().get_image())
	vp.queue_free()
	if _taken.size() >= KEEP:
		_taken.erase(_taken.keys()[0])
	_taken[key] = tex
	texture = tex


## Overcast, on asphalt: how every car's photo in the classifieds is taken.
static func _stage(vp: SubViewport) -> void:
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color("#a9bccb")
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.72, 0.77, 0.83)
	e.ambient_light_energy = 0.7
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = e
	vp.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, -65, 0)
	sun.light_energy = 1.3
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 60.0
	vp.add_child(sun)
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(60, 200)
	ground.mesh = pm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("#7c7d7c")
	mat.roughness = 0.95
	ground.material_override = mat
	ground.position = Vector3(25, 0, 0)
	vp.add_child(ground)
