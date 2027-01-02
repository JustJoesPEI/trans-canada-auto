class_name ChunkBuilder
extends RefCounted
## Builds one square chunk of the town as a detached Node3D, ready to be
## added to the scene. Safe to run on a worker thread: it reads the shared
## map data but never touches the scene tree.
##
## Full detail (near the player): ground at 4 m with its fine ground mask
## and collision, streets with curbs, paint and collision, buildings with
## cornices and awnings and one collision body each, signs, signals, lamps
## and trees.
##
## Low detail (further off): ground at 10 m with the coarse ground mask,
## asphalt and sidewalk tops, plain buildings (windows still drawn), trees,
## no collision and no shadows.

const FULL_GROUND_STEP := 4.0
const LOD_GROUND_STEP := 10.0

static var coarse_mask: Texture2D


## A dedicated server (TrafficDensity.server) draws nothing: its chunks are
## built for the simulation only, with the collision, the street data and
## what the game logic reads (building bodies and their names, garages,
## parking spots, the parked cars' places), and none of the meshes,
## materials, labels or LODs. Read wherever a builder would make something
## only for drawing.
static func server_build() -> bool:
	return TrafficDensity.server


static var _coarse_mat: ShaderMaterial
static var _coarse_lock := Mutex.new()


static func _coarse_material(origin: Vector2, size: Vector2) -> ShaderMaterial:
	_coarse_lock.lock()
	if _coarse_mat == null:
		_coarse_mat = Terrain.ground_material(coarse_mask, origin, size)
	var m := _coarse_mat
	_coarse_lock.unlock()
	return m


static func chunk_rect(data: StreetData, cx: int, cz: int) -> Rect2:
	return Rect2(cx * data.chunk_size, cz * data.chunk_size, data.chunk_size, data.chunk_size)


static func build(data: StreetData, net: RoadNetwork, terrain: Terrain, cx: int, cz: int, lod: bool) -> Node3D:
	var root := build_base(data, net, terrain, cx, cz, lod)
	build_props(root, data, net, terrain, cx, cz, lod)
	return root


## A chunk's own ground mask (tools/make_ground_mask.py: two bytes a pixel,
## the packed ground and how far it is to its edge), or null if it has
## none. Read raw, not through Godot's importer, which would change the
## ground under a pixel with little alpha. Safe on a worker thread.
static func fine_mask(city_dir: String, key: String) -> Texture2D:
	var path := city_dir.path_join("masks/%s.bin" % key)
	if not FileAccess.file_exists(path):
		return null
	var raw := FileAccess.get_file_as_bytes(path).decompress_dynamic(-1, FileAccess.COMPRESSION_DEFLATE)
	var n := int(round(sqrt(raw.size() / 2.0)))
	if n < 2 or n * n * 2 != raw.size():
		return null
	return ImageTexture.create_from_image(Image.create_from_data(n, n, false, Image.FORMAT_RG8, raw))


## The first part of `build`: the ground, the streets and the buildings.
## On a server that makes nothing for drawing, so it's safe on a worker
## even where nothing that draws may be made off the main thread (the
## stand-in renderer of a headless run: ChunkStreamer.on_main_thread);
## build_props is left for the main thread there.
static func build_base(data: StreetData, net: RoadNetwork, terrain: Terrain, cx: int, cz: int, lod: bool) -> Node3D:
	var rect := chunk_rect(data, cx, cz)
	var root := Node3D.new()
	root.name = "%s_%d_%d" % ["Far" if lod else "Near", cx, cz]
	var chunk := data.load_chunk(cx, cz)

	# --- ground ---------------------------------------------------------------
	var mask: Texture2D = null
	var mask_origin := rect.position
	var mask_size := rect.size
	if not lod and not server_build():
		mask = fine_mask(data.city_dir, StreetData.chunk_key(cx, cz))
	if mask == null and coarse_mask != null:
		mask = coarse_mask
		mask_origin = terrain.origin
		mask_size = Vector2((terrain.nx - 1) * terrain.spacing, (terrain.nz - 1) * terrain.spacing)
	# The ground is carved down a little under the streets (a 2 m grid,
	# which both the 4 m and 10 m ground and the 2 m collision sample).
	var carve := net.street_mask(rect, terrain.spacing)
	# The streets first: the grass sloping up to their edges (RoadMesher
	# apron) goes into the ground mesh.
	var mesher := RoadMesher.new(net, data, terrain, rect, lod)
	mesher.carve = carve
	var streets := mesher.build()
	if not server_build():
		# A chunk with its own fine mask needs its own material; every other
		# one shares the coarse mask's (one material, not one per chunk).
		var mat := Terrain.ground_material(mask, mask_origin, mask_size, true) if mask != coarse_mask else _coarse_material(mask_origin, mask_size)
		var ground := MeshInstance3D.new()
		ground.name = "Ground"
		ground.mesh = terrain.chunk_mesh(rect, LOD_GROUND_STEP if lod else FULL_GROUND_STEP, mat, carve, terrain.spacing, mesher.apron)
		ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(ground)
	if not lod:
		var body := StaticBody3D.new()
		body.name = "GroundCollision"
		body.collision_layer = Layers.GROUND
		body.collision_mask = 0
		body.add_child(terrain.chunk_collision(rect, carve))
		# What it is to drive on: lawn, a field's mud, sand (GroundMap).
		var ground_map := GroundMap.load_chunk(data.city_dir, StreetData.chunk_key(cx, cz), rect)
		ground_map.attach(body)
		root.add_child(body)
		var aprons := streets.get_node_or_null("ApronCollision") as CollisionObject3D
		if aprons != null:
			ground_map.attach(aprons)

	# --- streets, buildings, props ---------------------------------------------
	root.add_child(streets)
	var buildings := Node3D.new()
	buildings.name = "Buildings"
	root.add_child(buildings)
	var gen := BuildingGenerator.new(data, net, terrain)
	var count := gen.build_chunk(chunk.buildings, buildings, lod, chunk.areas, Vector2i(cx, cz))
	root.set_meta("_for_props", [gen.dealers, gen.parking, count, chunk])
	return root


## The rest of `build`, on a chunk from build_base: the street props (signs,
## signals, lamps, parked cars, trees, placed props), and on a server the
## last of what's only for drawing taken off. Returns the props' node.
static func build_props(root: Node3D, data: StreetData, net: RoadNetwork, terrain: Terrain, cx: int, cz: int, lod: bool) -> Node3D:
	var rect := chunk_rect(data, cx, cz)
	var got: Array = root.get_meta("_for_props")
	root.remove_meta("_for_props")
	var chunk: StreetData.Chunk = got[3]
	var props := StreetProps.new(net, data, terrain, rect, chunk, lod)
	props.dealers = got[0]
	props.dealer_lots = got[1]
	var node := props.build()
	root.add_child(node)
	root.set_meta("buildings", got[2])

	if lod:
		_no_shadows(root)
	if server_build():
		_strip_drawing(root)
	return node


## On a server, what's left that's only for drawing (meshes nothing reads)
## goes, so it takes no memory and costs nothing to add to the scene. Kept:
## the parked cars (getting into one reads them), the building tiles
## (their bodies name them), and anything with something under it.
static func _strip_drawing(node: Node) -> void:
	for c in node.get_children():
		_strip_drawing(c)
		if c is GeometryInstance3D and c.get_child_count() == 0 and not c.is_in_group("parked_cars") \
				and str(node.name) != "Buildings": # (the tiles the buildings' camera fades name)
			node.remove_child(c)
			c.free()


## The close-up building meshes for a chunk, by tile (see BuildingGenerator.build_detail_mesh).
static func build_detail(data: StreetData, net: RoadNetwork, terrain: Terrain, cx: int, cz: int) -> Dictionary:
	var chunk := data.load_chunk(cx, cz)
	return BuildingGenerator.new(data, net, terrain).build_detail_mesh(chunk.buildings, chunk.areas, Vector2i(cx, cz))


static func _no_shadows(node: Node) -> void:
	for c in node.get_children():
		if c is GeometryInstance3D:
			(c as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_no_shadows(c)
