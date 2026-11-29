extends BodyBuilder
## Style lab (preview only): people in the faceted look Joe picked. Hard
## flat facets, no smoothing, believable adult proportions, clothes as
## crisp blocks of colour, and one deadpan face drawn the same way on
## everyone, so a TCA person is recognisable from across the street.
##
## Built on the game's own BodyBuilder (same skeleton, bones, outfits,
## uniforms and prints), so every pose still works: it only draws the
## shapes with far fewer sides, drops rings that don't change the
## silhouette, and gives every triangle its own flat normal. The head and
## face are its own: an eight-sided skull with a jaw, a wedge nose, small
## dark eyes under a straight brow, a flat mouth; beards, moustaches and
## glasses as separate faceted pieces.
##
## Extra look keys: "figure" ("f" for a woman's figure: narrower shoulders
## and waist, hips and a bust), "beard" ("full", "chin", "stubble"),
## "moustache" (true), "glasses" (frame colour), "talking" (mouth a little
## open), "mohawk" (true).

## Sides for each part, by what BodyBuilder asked for.
static func _sides(segs: int) -> int:
	if segs >= 18:
		return 8
	if segs >= 12:
		return 6
	if segs >= 8:
		return 5
	return 4


var _keep := false # draw the next lofts with the sides asked for


func make_mesh() -> ArrayMesh:
	_st.set_skin_weight_count(SurfaceTool.SKIN_4_WEIGHTS)
	_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_st.set_custom_format(0, SurfaceTool.CUSTOM_RGBA_FLOAT)
	_st.set_custom_format(1, SurfaceTool.CUSTOM_RGBA_FLOAT)
	# Every face its own normal: the hard facets are the look.
	_st.set_smooth_group(0xFFFFFFFF)
	_torso()
	for side: float in [-1.0, 1.0]:
		_leg(side)
		_shoe(side)
		_arm(side)
	_head()
	_st.deindex()
	_st.generate_normals()
	var mesh := _st.commit()
	if _flat == null:
		_flat = material().duplicate()
		_flat.shader = load("res://tools/style_lab/facet_person.gdshader")
	mesh.surface_set_material(0, _flat)
	return mesh


static var _flat: ShaderMaterial


func _woman() -> bool:
	return str(look.get("figure", "")) == "f"


## A woman's figure over the same bones: the waist in, the hips out, a
## bust, the shoulders a little narrower (the build does the rest).
func _figure(p: Vector3) -> Vector3:
	var y := p.y / k
	if y < 0.8 or y > 1.5:
		return p
	var waist := exp(-pow((y - 1.1) / 0.07, 2.0))
	var hips := exp(-pow((y - 0.95) / 0.08, 2.0))
	p.x *= 1.0 - 0.07 * waist + 0.07 * hips
	if p.z < 0.0:
		var bust := exp(-pow((y - 1.3) / 0.055, 2.0)) * exp(-pow((absf(p.x) / k - 0.075) / 0.06, 2.0))
		p.z -= 0.028 * k * bust
	var sh := smoothstep(1.36, 1.46, y)
	p.x *= 1.0 - 0.06 * sh
	return p


func _loft(rings: Array, segs: int, cap_start: bool, cap_end: bool, paint: Callable = Callable(), shape: Callable = Callable()) -> void:
	if _keep:
		super(rings, segs, cap_start, cap_end, paint, _shaped(shape))
		return
	# Only the rings that change something: the ends, hems and cuffs
	# (a change of colour or a step in size) and one every so far.
	var kept := []
	var step := 0.075 * k
	for i in rings.size():
		var r: Dictionary = rings[i]
		if kept.is_empty() or i == rings.size() - 1:
			kept.append(r)
			continue
		var last: Dictionary = kept[kept.size() - 1]
		var nxt: Dictionary = rings[i + 1]
		var far := ((r["c"] as Vector3) - (last["c"] as Vector3)).length() >= step
		var hem := (r["col"] as Color) != (last["col"] as Color) or (r["col"] as Color) != (nxt["col"] as Color)
		var size := absf(float(r["ru"]) - float(last["ru"])) > 0.18 * float(r["ru"])
		if far or hem or size:
			kept.append(r)
	super(kept, _sides(segs), cap_start, cap_end, paint, _shaped(shape))


func _shaped(shape: Callable) -> Callable:
	if not _woman():
		return shape
	if shape.is_valid():
		return func(p: Vector3) -> Vector3: return _figure(shape.call(p))
	return _figure


## A faceted piece: a blob with few sides.
func _gem(c: Vector3, r: Vector3, col: Color, segs := 4, n := 3) -> void:
	_keep = true
	_blob(c / k, r / k, HEAD, col, 2.0, {}, segs, n) # _blob scales by k itself
	_keep = false


func _head() -> void:
	var skin := _c("skin", Color(0.87, 0.69, 0.57))
	var hair := _c("hair", Color(0.23, 0.16, 0.11))
	var style: int = look.get("hair_style", 0)
	var hat := _g("hat")
	var hat_kind: String = hat["kind"]
	var hat_col: Color = hat["color"]
	# y, half width, half depth, z offset: the neck, a square jaw, flat
	# cheeks, a broad brow, the skull. Eight sides round.
	var rows := [
		[1.535, 0.05, 0.05, 0.02],
		[1.56, 0.066, 0.08, -0.006],
		[1.59, 0.08, 0.097, -0.014],
		[1.64, 0.089, 0.103, -0.008],
		[1.69, 0.093, 0.106, 0.0],
		[1.74, 0.087, 0.1, 0.006],
		[1.772, 0.06, 0.074, 0.01],
		[1.786, 0.026, 0.03, 0.012],
	]
	var kk := k
	var hairline := func(p: Vector3) -> float:
		var around := atan2(absf(p.x), -p.z)
		var line := 1.715
		if around > 0.55:
			line = lerpf(1.715, 1.672, smoothstep(0.55, 1.15, around))
		if around > 1.15:
			line = lerpf(1.672, 1.6, smoothstep(1.15, 2.3, around))
		if style == 2:
			line += 0.015
		return line
	var hat_line := func(p: Vector3) -> float:
		var z := p.z / kk
		match hat_kind:
			"toque":
				return 1.69 - maxf(0.0, z) * 0.3
			"cap":
				return 1.712 - maxf(0.0, z) * 0.12
			"forage_cap":
				return 1.7 - maxf(0.0, z) * 0.04
			"fire_helmet":
				return 1.695 - maxf(0.0, z) * 0.06
		return INF
	var paint := func(p: Vector3, c: Color) -> Color:
		var y := p.y / kk
		var hl: float = hat_line.call(p)
		if y > hl:
			return hat_col.darkened(0.15) if hat_kind == "toque" and y < hl + 0.03 else hat_col
		if bool(look.get("mohawk", false)) and absf(p.x) / kk > 0.03 and y > 1.69:
			return c
		return hair if y > hairline.call(p) else c
	var centre := Vector3(0.0, 1.66, 0.004) * k
	var shape := func(p: Vector3) -> Vector3:
		var y := p.y / kk
		var hl: float = hat_line.call(p)
		if y > hl:
			var d := 0.016 if hat_kind == "toque" else 0.009
			if hat_kind == "toque" and y < hl + 0.03:
				d += 0.006
			return p + (p - centre).normalized() * d * kk
		if y <= float(hairline.call(p)):
			return p
		var depth := 0.006 if style == 2 else 0.014
		if hat_kind != "none":
			depth = 0.006
		return p + (p - centre).normalized() * depth * kk
	if hat_kind != "none":
		var knit := _fab(PAT_RIBBED if hat_kind == "toque" else PAT_NONE, Color.BLACK, 1.0, true)
		_style = func(p: Vector3) -> Dictionary:
			return knit if p.y / kk > float(hat_line.call(p)) else {}
		var tile := Outfit.print_tile(hat["print"])
		if tile >= 0:
			_spots = [{"tile": tile, "plane": "front", "c": Vector3(0.0, 1.745 if hat_kind == "cap" else 1.738, 0.0), "w": 0.09, "h": 0.065}]
	var rings := []
	for r: Array in rows:
		# Turned an eighth so a flat plane faces forward: the face is a
		# front, two cheeks and the sides.
		var u := Vector3.RIGHT.rotated(Vector3.UP, PI / 8.0)
		var v := Vector3.BACK.rotated(Vector3.UP, PI / 8.0)
		var rr := _ring(Vector3(0.0, r[0], r[3]) * k, u, v, float(r[1]) * k, float(r[2]) * k, HEAD, HEAD, 0.0, skin)
		rr["sq"] = 2.6
		rings.append(rr)
	_keep = true
	_loft(rings, 8, false, true, paint, shape)
	_keep = false
	_style = Callable()
	_spots = []
	# The face, the same on everyone: a front plane about z = -0.1.
	var fz := func(y: float) -> float:
		for i in rows.size() - 1:
			var a: Array = rows[i]
			var b: Array = rows[i + 1]
			if y >= float(a[0]) and y <= float(b[0]):
				var f := (y - float(a[0])) / (float(b[0]) - float(a[0]))
				return (lerpf(a[3], b[3], f) - lerpf(a[2], b[2], f) * 0.95) * kk
		return -0.1 * kk
	var on := func(x: float, y: float, out: float) -> Vector3:
		return Vector3(x * kk, y * kk, float(fz.call(y)) - out * kk)
	var dark := skin.darkened(0.55)
	var brow := hair.darkened(0.2) if hair.get_luminance() < 0.5 else hair.darkened(0.45)
	# The nose: a wedge down the middle of the face.
	_gem(on.call(0.0, 1.648, 0.012), Vector3(0.011, 0.024, 0.014) * k, skin.darkened(0.04), 4, 3)
	for s: float in [-1.0, 1.0]:
		# Small dark eyes, a straight brow over each, an ear.
		_gem(on.call(0.031 * s, 1.672, 0.0), Vector3(0.008, 0.0055, 0.004) * k, Color(0.07, 0.06, 0.06), 4, 3)
		_gem(on.call(0.032 * s, 1.69, 0.002), Vector3(0.019, 0.0045, 0.005) * k, brow, 4, 3)
		_gem(Vector3(0.092 * s, 1.655, 0.006) * k, Vector3(0.012, 0.026, 0.017) * k, skin.darkened(0.08), 4, 3)
		if bool(look.get("sideburns", false)):
			_gem(Vector3(0.088 * s, 1.652, -0.024) * k, Vector3(0.008, 0.034, 0.015) * k, hair, 4, 3)
	# The mouth: a flat line, or a little open, mid-sentence.
	if bool(look.get("talking", false)):
		_gem(on.call(0.0, 1.608, 0.0), Vector3(0.015, 0.006, 0.004) * k, skin.darkened(0.7), 4, 3)
	else:
		_gem(on.call(0.0, 1.61, 0.0), Vector3(0.017, 0.0025, 0.004) * k, dark, 4, 3)
	match str(look.get("beard", "")):
		"full":
			# Jaw, chin and cheeks, as one faceted shell under the face.
			var bring := []
			for r: Array in [[1.545, 0.058, 0.07, -0.012], [1.575, 0.084, 0.1, -0.018], [1.615, 0.093, 0.108, -0.012], [1.645, 0.093, 0.108, -0.004]]:
				var rr := _ring(Vector3(0.0, r[0], r[3]) * k, Vector3.RIGHT.rotated(Vector3.UP, PI / 8.0), Vector3.BACK.rotated(Vector3.UP, PI / 8.0),
					float(r[1]) * k, float(r[2]) * k, HEAD, HEAD, 0.0, hair)
				rr["sq"] = 2.6
				bring.append(rr)
			_keep = true
			_loft(bring, 8, true, false, Callable(), func(p: Vector3) -> Vector3:
				# Only the front half and the sides; the back of it tucks into the neck.
				return p if p.z < 0.02 * kk else Vector3(p.x * 0.7, p.y, p.z * 0.5))
			_keep = false
			_gem(on.call(0.0, 1.613, 0.004), Vector3(0.02, 0.004, 0.006) * k, skin.darkened(0.6), 4, 3)
		"chin":
			_gem(on.call(0.0, 1.578, 0.006), Vector3(0.026, 0.024, 0.016) * k, hair, 5, 3)
		"stubble":
			_gem(on.call(0.0, 1.585, -0.004), Vector3(0.07, 0.032, 0.02) * k, skin.lerp(hair, 0.35), 6, 3)
	if bool(look.get("moustache", false)) or str(look.get("beard", "")) == "full":
		_gem(on.call(0.0, 1.622, 0.006), Vector3(0.024, 0.006, 0.007) * k, hair, 4, 3)
	if look.has("shades"):
		var lens: Color = look["shades"]
		for s: float in [-1.0, 1.0]:
			_gem(on.call(0.031 * s, 1.67, 0.006), Vector3(0.019, 0.013, 0.003) * k, lens, 5, 3)
			_gem(Vector3(0.094 * s, 1.674, -0.045) * k, Vector3(0.003, 0.003, 0.04) * k, Color(0.75, 0.66, 0.4), 4, 3)
		_gem(on.call(0.0, 1.676, 0.006), Vector3(0.012, 0.0025, 0.003) * k, Color(0.75, 0.66, 0.4), 4, 3)
	elif look.has("glasses"):
		var frame: Color = look["glasses"]
		for s: float in [-1.0, 1.0]:
			# A dark rim (a flat frame round a lighter lens), the arm to the ear.
			_gem(on.call(0.031 * s, 1.671, 0.007), Vector3(0.019, 0.013, 0.002) * k, frame, 5, 3)
			_gem(on.call(0.031 * s, 1.671, 0.009), Vector3(0.015, 0.009, 0.002) * k, Color(0.55, 0.6, 0.62), 5, 3)
			_gem(Vector3(0.094 * s, 1.674, -0.045) * k, Vector3(0.003, 0.003, 0.04) * k, frame, 4, 3)
		_gem(on.call(0.0, 1.675, 0.008), Vector3(0.011, 0.0028, 0.003) * k, frame, 4, 3)
	if bool(look.get("mohawk", false)):
		_gem(Vector3(0.0, 1.775, 0.01) * k, Vector3(0.016, 0.04, 0.1) * k, hair, 4, 4)
	if style == 1 and hat_kind != "toque":
		var back := []
		for r: Array in [[1.73, 0.094, 0.082, 0.03], [1.64, 0.102, 0.086, 0.04], [1.53, 0.1, 0.07, 0.05], [1.44, 0.09, 0.05, 0.055]]:
			back.append(_ring(Vector3(0.0, r[0], r[3]) * k, Vector3.RIGHT, Vector3.BACK,
				float(r[1]) * k, float(r[2]) * k, HEAD, HEAD, 0.0, hair))
		_keep = true
		_loft(back, 7, true, true)
		_keep = false
	match hat_kind:
		"toque":
			_gem(Vector3(0.0, 1.812, 0.012) * k, Vector3(0.028, 0.026, 0.028) * k, hat_col.lightened(0.15), 6, 4)
		"cap":
			_gem(Vector3(0.0, 1.716, -0.122) * k, Vector3(0.072, 0.006, 0.058) * k, hat_col.darkened(0.08), 6, 3)
		"forage_cap":
			_forage_cap(hat)
		"fire_helmet":
			_fire_helmet(hat)
