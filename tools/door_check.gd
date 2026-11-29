extends SceneTree
## Checks the cars whose front doors open (CarBuilder._split_doors): no
## triangle, at full detail or in any automatic LOD, has corners on
## different bones (the body and a door). One that does stretches into a
## spike or a sheet when the door swings open. Headless:
##
##   godot --headless --path . --script res://tools/door_check.gd [-- --cars=civique,bucko]
##
## Fails (exit 1) if any has one.


func _initialize() -> void:
	var only := []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--cars="):
			only = a.trim_prefix("--cars=").split(",")
	var bad := 0
	var checked := 0
	for id: String in CarModels.MODELS:
		if not only.is_empty() and not only.has(id):
			continue
		var shape := CarModels.shape_for(id)
		if str(shape.get("builder", "car")) != "car":
			continue
		var b := CarBuilder.new(shape, Color.WHITE)
		var body := b.make_body()
		if b.doors.is_empty():
			continue
		checked += 1
		var line := []
		for mesh: ArrayMesh in [body, b.detail_mesh]:
			for si in mesh.get_surface_count():
				var arrays := mesh.surface_get_arrays(si)
				if arrays[Mesh.ARRAY_BONES] == null:
					continue
				var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
				var lists := [arrays[Mesh.ARRAY_INDEX]]
				for l: int in _lod_count(mesh, si):
					lists.append(_lod_indices(mesh, si, l))
				for li in lists.size():
					var idx: PackedInt32Array = lists[li]
					var mixed := 0
					for t in range(0, idx.size(), 3):
						var b0 := bones[idx[t] * 4]
						if bones[idx[t + 1] * 4] != b0 or bones[idx[t + 2] * 4] != b0:
							mixed += 1
					if mixed > 0:
						bad += mixed
						line.append("%s s%d lod%d: %d" % [mesh.surface_get_material(si).resource_name if mesh.surface_get_material(si) else "", si, li, mixed])
		print("DOORS %s: %s" % [id, "ok" if line.is_empty() else "mixed triangles " + ", ".join(line)])
	print("DOORS %d cars checked, %d triangles across a door's edge" % [checked, bad])
	quit(1 if bad > 0 else 0)


func _lod_count(mesh: ArrayMesh, si: int) -> int:
	return RenderingServer.mesh_get_surface(mesh.get_rid(), si).get("lods", []).size()


func _lod_indices(mesh: ArrayMesh, si: int, l: int) -> PackedInt32Array:
	var lod: Dictionary = RenderingServer.mesh_get_surface(mesh.get_rid(), si)["lods"][l]
	var raw: PackedByteArray = lod["index_data"]
	var out := PackedInt32Array()
	var vcount: int = RenderingServer.mesh_get_surface(mesh.get_rid(), si)["vertex_count"]
	if vcount <= 65535:
		out.resize(raw.size() / 2)
		for i in out.size():
			out[i] = raw.decode_u16(i * 2)
	else:
		out = raw.to_int32_array()
	return out
