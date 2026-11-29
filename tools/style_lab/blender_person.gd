extends HumanoidModel
## Style lab (preview only): a person whose body was made in Blender
## (tools/style_lab/blender/*.py: the MakeHuman CC0 base body, fitted to
## our skeleton, dressed and shaded there) and exported as JSON. The
## skeleton and every pose are still HumanoidModel's own.

static var _meshes := {}
var source := "res://tools/style_lab/blender/officer.json"


func _ready() -> void:
	height = 1.75
	super()
	mesh_instance.mesh = load_mesh(source)
	mesh_instance.skin = skeleton.create_skin_from_rest_transforms()


static func load_mesh(path: String) -> ArrayMesh:
	if _meshes.has(path):
		return _meshes[path]
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var fv: Array = d["verts"]
	var fn: Array = d["normals"]
	var fc: Array = d["colors"]
	for i in fv.size() / 3:
		v.append(Vector3(fv[i * 3], fv[i * 3 + 1], fv[i * 3 + 2]))
		n.append(Vector3(fn[i * 3], fn[i * 3 + 1], fn[i * 3 + 2]))
		c.append(Color(fc[i * 3], fc[i * 3 + 1], fc[i * 3 + 2]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_NORMAL] = n
	arrays[Mesh.ARRAY_COLOR] = c
	arrays[Mesh.ARRAY_BONES] = PackedInt32Array(d["bones"])
	arrays[Mesh.ARRAY_WEIGHTS] = PackedFloat32Array(d["weights"])
	arrays[Mesh.ARRAY_INDEX] = PackedInt32Array(d["indices"])
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.roughness = 0.78
	m.metallic_specular = 0.3
	m.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT_WRAP
	m.rim_enabled = true
	m.rim = 0.3
	m.rim_tint = 0.4
	mesh.surface_set_material(0, m)
	_meshes[path] = mesh
	return mesh
