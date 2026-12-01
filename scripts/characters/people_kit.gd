class_name PeopleKit
extends RefCounted
## People put together from a kit of parts modelled in Blender
## (tools/blender/people_kit.py; docs/style.md rule 7, docs/models.md):
## eight bodies, and for each every garment, hair style (cut to sit under
## each hat), beard, moustache, glasses and armour. A person is the parts
## they wear joined into one mesh, one draw call.
##
## The mesh holds no colours: each vertex names a palette slot, and the
## person's colours, prints and face are set on their MeshInstance3D
## (instance uniforms of shaders/person_kit.gdshader; dress()). So the mesh
## depends only on the body and what kinds of things they wear, and a
## crowd dressed alike in any colours shares a handful of meshes. It's
## built at 1.75 m and scaled to the person by their skin (skin()).
##
## A look asks for the kit with "body" (one of BODIES); "facial_hair"
## ("beard", "moustache", "both") and "glasses" (true) add those.

const BODIES := ["man", "woman", "older_man", "older_woman", "teen_boy", "teen_girl", "big_man", "big_woman", "boy", "girl"]
## HumanoidModel.hair_style indexes this (the first three are the styles
## people had before the kit, in the same order).
const HAIR := ["short", "bob", "crop", "long", "ponytail", "afro", "bald", "mullet", "bun"]
## Kinds the kit has; anything else falls back to the first.
const TOPS := ["jacket", "tshirt", "longsleeve", "hoodie", "flannel", "bomber", "denim", "varsity", "puffer", "duty", "turnout", "medic",
	"polo", "jersey", "hivis", "scrubs", "slicker"]
const BOTTOMS := ["jeans", "trousers", "joggers", "shorts", "leggings", "skirt", "turnout", "scrubs"]
const SHOES := ["sneakers", "boots", "dress", "workboots", "rubber"]
## What people carry (a look's "carry"; HumanoidModel holds the arm for it).
const CARRY := ["coffee", "phone", "bag", "hockey", "stroller"]
const HATS := ["cap", "toque", "forage_cap", "fire_helmet"]

## Bytes a vertex takes in the file (see people_kit.py, write()).
const VERTEX_BYTES := 12 + 12 + 8 + 4 + 4 + 4 + 4
## The levels of detail: each part's own vertices drawn with fewer
## triangles (every other point round its rings; further off every other
## ring, and no small trim; people_kit.py, lod_indices()), so they cost no
## memory. These are the errors, in metres, each may show (Godot picks one
## by how big that is on screen: the first from about 15 m, the second
## 40 m).
const LOD_SIZES := [0.015, 0.04]

static var _info := {}
static var _parts := {}
static var _meshes := {}
static var _material: ShaderMaterial
static var _lock := Mutex.new()


## What's in a body's file: its build, sex and parts (with where each is).
static func info(body: String) -> Dictionary:
	_lock.lock()
	if not _info.has(body):
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/people/%s.json" % body))
		var out: Dictionary = d if d is Dictionary else {"parts": [], "build": 1.0, "sex": "m"}
		var at := {}
		var offset := 0
		for p: Dictionary in out["parts"]:
			var n := int(p["verts"])
			var m := int(p["indices"])
			var lods: Array = p.get("lods", [])
			at[p["name"]] = {"offset": offset, "verts": n, "indices": m, "lods": lods}
			offset += n * VERTEX_BYTES + m * 4
			for l: Variant in lods:
				offset += int(l) * 4
		out["at"] = at
		_info[body] = out
	var r: Dictionary = _info[body]
	_lock.unlock()
	return r


static func has_part(body: String, name: String) -> bool:
	return (info(body)["at"] as Dictionary).has(name)


## One part's arrays, read once and kept.
static func _part(body: String, name: String) -> Dictionary:
	var key := body + "/" + name
	_lock.lock()
	var cached: Dictionary = _parts.get(key, {})
	_lock.unlock()
	if not cached.is_empty():
		return cached
	var at: Dictionary = (info(body)["at"] as Dictionary).get(name, {})
	if at.is_empty():
		return {}
	var n: int = at["verts"]
	var m: int = at["indices"]
	var lod_sizes: Array = at["lods"]
	var lod_bytes := 0
	for l: Variant in lod_sizes:
		lod_bytes += int(l) * 4
	# Written compressed (people_kit.py, godot_compressed()).
	var f := FileAccess.open_compressed("res://data/people/%s.bin" % body, FileAccess.READ, FileAccess.COMPRESSION_DEFLATE)
	f.seek(int(at["offset"]))
	var b := f.get_buffer(n * VERTEX_BYTES + m * 4 + lod_bytes)
	# Blocks one after another (people_kit.py, write()).
	var sizes := [n * 12, n * 12, n * 8, n * 4, n * 4, n * 4, n * 4, m * 4]
	for l: Variant in lod_sizes:
		sizes.append(int(l) * 4)
	var blocks := []
	var o := 0
	for size: int in sizes:
		blocks.append(b.slice(o, o + size))
		o += size
	var pos := (blocks[0] as PackedByteArray).to_vector3_array()
	var bone_bytes: PackedByteArray = blocks[5]
	var weight_bytes: PackedByteArray = blocks[6]
	# The rest position's x and y in UV (its z is in CUSTOM2: the paint and
	# the patterns go by it); bones and weights from bytes.
	var uv := PackedVector2Array()
	var bones := PackedInt32Array()
	var weights := PackedFloat32Array()
	uv.resize(n)
	bones.resize(n * 4)
	weights.resize(n * 4)
	for i in n:
		var p := pos[i]
		uv[i] = Vector2(p.x, p.y)
	for i in n * 4:
		bones[i] = bone_bytes[i]
		weights[i] = weight_bytes[i] / 255.0
	var out := {
		"pos": pos,
		"nor": (blocks[1] as PackedByteArray).to_vector3_array(),
		"uv": uv,
		"c0": blocks[2],
		"c1": blocks[3],
		"c2": blocks[4],
		"bones": bones,
		"weights": weights,
		"idx": (blocks[7] as PackedByteArray).to_int32_array(),
		"lods": [],
	}
	for k in lod_sizes.size():
		(out["lods"] as Array).append((blocks[8 + k] as PackedByteArray).to_int32_array())
	_lock.lock()
	_parts[key] = out
	_lock.unlock()
	return out


## The parts a look wears.
static func parts_for(look: Dictionary, outfit: Dictionary, armour := 0) -> PackedStringArray:
	var body: String = look["body"]
	var carry := str(look.get("carry", ""))
	# Carrying something, the hands are closed round it.
	var hands: String = {"coffee": "hands_grip_r", "phone": "hands_grip_r", "bag": "hands_grip_l", "hockey": "hands_grip_l",
		"stroller": "hands_grip"}.get(carry, "hands")
	if look.get("wheel", false):
		hands = "hands_grip" # both hands on a steering wheel (HumanoidModel.set_wheel_hands)
	var out := PackedStringArray(["head", hands])
	var top: String = outfit["top"]["kind"]
	out.append("top_" + (top if top in TOPS else TOPS[0]))
	var b: Dictionary = outfit["bottom"]
	var bottom: String = b["kind"] if b["kind"] in BOTTOMS else BOTTOMS[0]
	if bottom == "trousers" and b.has("stripe"):
		bottom = "trousers_stripe"
	elif bottom == "trousers" and b.has("bands"):
		bottom = "trousers_bands"
	out.append("bottom_" + bottom)
	var shoes: String = outfit["shoes"]["kind"]
	out.append("shoes_" + (shoes if shoes in SHOES else SHOES[0]))
	var hat: String = outfit["hat"]["kind"]
	var line := "none"
	if hat in HATS:
		out.append("hat_" + hat)
		line = hat if hat in ["cap", "toque"] else "helmet"
	var style: Variant = look.get("hair_style", 0)
	var hair: String = HAIR[clampi(int(style), 0, HAIR.size() - 1)] if not (style is String) else str(style)
	out.append("hair_%s_%s" % [hair, line])
	var fh := str(look.get("facial_hair", "none"))
	for p: String in (["beard", "moustache"] if fh == "both" else [fh]):
		if has_part(body, p):
			out.append(p)
	if look.has("shades"):
		out.append("aviators")
	elif bool(look.get("glasses", false)):
		out.append("glasses")
	if bool(look.get("sideburns", false)) and has_part(body, "sideburns"):
		out.append("sideburns")
	if armour > 0:
		out.append("armour_%d" % clampi(armour, 1, 3))
	if carry in CARRY and has_part(body, "carry_" + carry):
		out.append("carry_" + carry)
	return out


## The one material every kit person shares.
static func material() -> ShaderMaterial:
	if _material == null:
		_material = ShaderMaterial.new()
		_material.shader = load("res://shaders/person_kit.gdshader")
		_material.set_shader_parameter("prints", WorldLod.texture("res://textures/clothing/prints.png"))
		_material.set_shader_parameter("uniform_prints", WorldLod.texture("res://textures/clothing/uniform_prints.png"))
		_material.set_shader_parameter("faces", WorldLod.texture("res://textures/people/faces.png"))
	return _material


## The mesh for a body in these parts (built once, then shared).
static func mesh(body: String, parts: PackedStringArray) -> ArrayMesh:
	var key := body + ":" + ",".join(parts)
	_lock.lock()
	var known: ArrayMesh = _meshes.get(key)
	_lock.unlock()
	if known != null:
		return known
	var pos := PackedVector3Array()
	var nor := PackedVector3Array()
	var uv := PackedVector2Array()
	var c0 := PackedByteArray()
	var c1 := PackedByteArray()
	var c2 := PackedByteArray()
	var bones := PackedInt32Array()
	var weights := PackedFloat32Array()
	var idx := PackedInt32Array()
	var lods := []
	for k in LOD_SIZES.size():
		lods.append(PackedInt32Array())
	for name in parts:
		var p := _part(body, name)
		if p.is_empty():
			continue
		var base := pos.size()
		pos.append_array(p["pos"])
		nor.append_array(p["nor"])
		uv.append_array(p["uv"])
		c0.append_array(p["c0"])
		c1.append_array(p["c1"])
		c2.append_array(p["c2"])
		bones.append_array(p["bones"])
		weights.append_array(p["weights"])
		_append_offset(idx, p["idx"], base)
		var pl: Array = p["lods"]
		for k in mini(lods.size(), pl.size()):
			_append_offset(lods[k], pl[k], base)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = pos
	arrays[Mesh.ARRAY_NORMAL] = nor
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_CUSTOM0] = c0
	arrays[Mesh.ARRAY_CUSTOM1] = c1
	arrays[Mesh.ARRAY_CUSTOM2] = c2
	arrays[Mesh.ARRAY_BONES] = bones
	arrays[Mesh.ARRAY_WEIGHTS] = weights
	arrays[Mesh.ARRAY_INDEX] = idx
	# Not ARRAY_FLAG_COMPRESS_ATTRIBUTES: with this skin it tore people
	# across the screen (2026-11-30).
	var fmt := (Mesh.ARRAY_CUSTOM_RGBA_HALF << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) \
		| (Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT) \
		| (Mesh.ARRAY_CUSTOM_RG_HALF << Mesh.ARRAY_FORMAT_CUSTOM2_SHIFT)
	var m := ArrayMesh.new()
	var lod_dict := {}
	for k in lods.size():
		lod_dict[LOD_SIZES[k]] = lods[k]
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], lod_dict, fmt)
	m.surface_set_material(0, material())
	# Skinned and scaled to the person: never cull it by the 1.75 m box.
	m.custom_aabb = AABB(Vector3(-1.2, -0.3, -1.2), Vector3(2.4, 2.8, 2.4))
	_lock.lock()
	_meshes[key] = m
	_lock.unlock()
	return m


## Appends `more` to `to`, every index moved on by `base`.
static func _append_offset(to: PackedInt32Array, more: PackedInt32Array, base: int) -> void:
	var at := to.size()
	to.append_array(more)
	if base > 0:
		for i in more.size():
			to[at + i] += base


## A skin that binds the 1.75 m mesh to a skeleton built `k` times that
## size: each bone takes the mesh round its joint and scales it by k.
static func skin(skeleton: Skeleton3D, k: float) -> Skin:
	var s := Skin.new()
	for i in skeleton.get_bone_count():
		var joint := skeleton.get_bone_global_rest(i).origin
		s.add_bind(i, Transform3D(Basis.from_scale(Vector3(k, k, k)), Vector3.ZERO) * Transform3D(Basis.IDENTITY, -joint / k))
	return s


## The person's colours, prints and face on their mesh instance.
static func dress(mi: MeshInstance3D, look: Dictionary, outfit: Dictionary) -> void:
	var o := Outfit.complete(outfit)
	var top: Dictionary = o["top"]
	var bottom: Dictionary = o["bottom"]
	var shoes: Dictionary = o["shoes"]
	var hat: Dictionary = o["hat"]
	var c := func(name: String, col: Color) -> void:
		mi.set_instance_shader_parameter(name, Vector3(col.r, col.g, col.b))
	c.call("c_skin", look.get("skin", Color(0.87, 0.69, 0.57)))
	c.call("c_hair", look.get("hair", Color(0.23, 0.16, 0.11)))
	c.call("c_top", top["color"])
	c.call("c_top2", top["trim"])
	c.call("c_bottom", bottom["color"])
	c.call("c_bottom2", bottom.get("stripe", bottom.get("bands", bottom["trim"])))
	c.call("c_shoes", shoes["color"])
	c.call("c_shoes2", shoes["trim"])
	c.call("c_hat", hat["color"])
	c.call("c_hat2", hat["trim"])
	mi.set_instance_shader_parameter("print_tiles", Vector4(
		Outfit.print_tile(top["print"]) + 1, Outfit.print_tile(top["back"]) + 1,
		Outfit.print_tile(top["patch"]) + 1, Outfit.print_tile(hat["print"]) + 1))


## A random body, hair and face for an everyday person: every age, sex and
## build the kit has, the hair styles each tends to wear, some beards
## and glasses, and what they're carrying. `working` leaves out the
## children and teens and the shopping (an officer, a paramedic).
static func random_body(rng: RandomNumberGenerator, working := false) -> Dictionary:
	var young := 0.0 if working else 1.0
	var body: String = Outfit._pick(rng, {"man": 3.0, "woman": 3.0, "older_man": 1.6, "older_woman": 1.6,
		"teen_boy": 0.9 * young, "teen_girl": 0.9 * young, "big_man": 1.3, "big_woman": 1.3, "boy": 0.6 * young, "girl": 0.6 * young})
	var her := str(info(body)["sex"]) == "f"
	var older := body.begins_with("older")
	var kid := body in ["boy", "girl"]
	var hair: String
	if her:
		hair = Outfit._pick(rng, {"bob": 3.0, "long": 3.0, "ponytail": 2.5, "short": 1.0, "afro": 1.0, "crop": 0.4,
			"bun": 1.5 if not kid else 0.6, "mullet": 0.2})
	else:
		hair = Outfit._pick(rng, {"short": 4.0, "crop": 2.5, "bald": 1.5 if older or body == "big_man" else (0.0 if kid else 0.4),
			"afro": 0.8, "long": 0.4, "ponytail": 0.2, "mullet": 0.9 if not kid else 0.3, "bun": 0.2})
	var look := {"body": body, "hair_style": HAIR.find(hair)}
	if has_part(body, "beard"):
		look["facial_hair"] = Outfit._pick(rng, {"none": 5.0, "beard": 2.0, "moustache": 0.8, "both": 1.2})
	look["glasses"] = rng.randf() < (0.4 if older else 0.15)
	if not working:
		var carry: String = Outfit._pick(rng, {"": 6.0, "coffee": 1.6 if not kid else 0.0, "phone": 2.0 if not older else 0.6,
			"bag": 1.8 if older else 0.8, "hockey": 1.2 if kid or body.begins_with("teen") else 0.25,
			"stroller": 0.0 if kid or body.begins_with("teen") or older else 0.4})
		if carry != "":
			look["carry"] = carry
	var heights := {"man": Vector2(1.68, 1.9), "woman": Vector2(1.56, 1.76), "older_man": Vector2(1.65, 1.84),
		"older_woman": Vector2(1.52, 1.7), "teen_boy": Vector2(1.55, 1.78), "teen_girl": Vector2(1.5, 1.68),
		"big_man": Vector2(1.7, 1.92), "big_woman": Vector2(1.58, 1.76), "boy": Vector2(1.1, 1.45), "girl": Vector2(1.08, 1.42)}
	var h: Vector2 = heights[body]
	look["height"] = rng.randf_range(h.x, h.y)
	return look
