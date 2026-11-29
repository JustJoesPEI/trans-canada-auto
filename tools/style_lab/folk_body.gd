extends BodyBuilder
## Style lab (preview only): people drawn a new way, on the SAME skeleton
## and bones as BodyBuilder, so every pose the game has (seats, doors, the
## police, the paramedics, the hose) still works on them.
##
## The idea: people carved out of a few big, soft, readable masses, the way
## a woodcarver or a good illustrator simplifies a figure, painted in flat
## matte colour and lit warm. About six heads tall instead of seven and a
## half: a bigger head with a face you can read across the street, a solid
## torso, limbs with weight, broad hands and big shoes that plant the feet.
## Hair is sculpted as a mass with a fringe, not painted on. Clothes still
## come from the same outfits (Outfit), layer for layer, with thicker hems
## and collars that catch the light.
##
## Everything is still one skinned mesh and one draw call.

static var _mat: ShaderMaterial
## The style being tried (style_lab.gd sets it): head, hands, shoes,
## torso, limbs (scales on the drawn shapes), face ("warm", "level",
## "graphic"), braced (shoulders up and rounded against the wind).
static var opts := {}


static func _o(key: String, fallback: Variant) -> Variant:
	return opts.get(key, fallback)


func make_mesh() -> ArrayMesh:
	var mesh := super()
	if _mat == null:
		_mat = material().duplicate()
		_mat.shader = load("res://tools/style_lab/folk_figure.gdshader")
	mesh.surface_set_material(0, _mat)
	return mesh


# --- marking skin for the shader ----------------------------------------------------------

## BodyBuilder._add_vertex, with bare skin marked in UV2.y (smooth skin in
## folk_figure.gdshader) and, in UV2.y = 2, the face's own paint (lips,
## lash lines: no shading noise, a touch of sheen).
var _mark := 0.0


## Where a point of the head goes: hats grown to fit, the whole head
## scaled about the top of the neck (opts "head").
func _xf(q: Vector3, b0: int, b1: int, w: float) -> Vector3:
	if _grow != 1.0:
		var pivot := Vector3(0.0, 1.66, 0.0) * k
		q = pivot + (q - pivot) * _grow
	var hw := 0.0
	if b0 == HEAD:
		hw = 1.0 if (b1 == b0 or w <= 0.0) else 1.0 - w
	elif b1 == HEAD:
		hw = w
	if hw > 0.0:
		var hp := Vector3(0.0, 1.52, 0.0) * k
		q = q.lerp(hp + (q - hp) * float(_o("head", 1.08)), hw)
	return q


## BodyBuilder._loft, with the middle between rings (which decides which
## way each triangle faces) moved the way the points are, so a feature on
## a scaled head isn't turned inside out.
func _loft(rings: Array, segs: int, cap_start: bool, cap_end: bool, paint: Callable = Callable(), shape: Callable = Callable()) -> void:
	var first := _count
	for r: Dictionary in rings:
		var e: float = 2.0 / float(r.get("sq", 2.0))
		for si in segs:
			var t := TAU * float(si) / float(segs)
			var cu := cos(t)
			var sv := sin(t)
			if e != 1.0:
				cu = signf(cu) * pow(absf(cu), e)
				sv = signf(sv) * pow(absf(sv), e)
			var p: Vector3 = r["c"] + (r["u"] as Vector3) * cu * float(r["ru"]) + (r["v"] as Vector3) * sv * float(r["rv"])
			var col: Color = r["col"]
			if paint.is_valid():
				col = paint.call(p, col)
			var fabric: Dictionary = r
			if _style.is_valid():
				var st: Dictionary = _style.call(p)
				if not st.is_empty():
					fabric = st
			var pr := Color(0, 0, 0, 0)
			if fabric.get("print", false) and not _spots.is_empty():
				pr = _print_at(p, r["c"])
			var pat: Color = fabric.get("pat", Color(0, 0, 0, 0))
			var matte: float = fabric.get("matte", 1.0)
			if shape.is_valid():
				p = shape.call(p)
			_add_vertex(p, col, r["b0"], r["b1"], r["w"], matte, pr, pat)
	for i in range(rings.size() - 1):
		var ra: Dictionary = rings[i]
		var rb: Dictionary = rings[i + 1]
		var ca := _xf(ra["c"], ra["b0"], ra["b1"], ra["w"])
		var cb := _xf(rb["c"], rb["b0"], rb["b1"], rb["w"])
		for si in segs:
			var a0 := first + i * segs + si
			var a1 := first + i * segs + (si + 1) % segs
			var b0 := a0 + segs
			var b1 := a1 + segs
			var mid := (ca + cb) * 0.5
			_tri(a0, b0, a1, _verts[a0] - mid)
			_tri(a1, b0, b1, _verts[a1] - mid)
	if cap_start:
		_cap(rings[0], rings[1], first, segs)
	if cap_end:
		var n := rings.size()
		_cap(rings[n - 1], rings[n - 2], first + (n - 1) * segs, segs)


func _add_vertex(q: Vector3, col: Color, b0: int, b1: int, w: float, matte := 1.0, print_uv := Color(0, 0, 0, 0), pattern := Color(0, 0, 0, 0)) -> void:
	var skin_col: Color = look.get("skin", Color(0.87, 0.69, 0.57))
	var mark := _mark
	q = _xf(q, b0, b1, w)
	if mark == 0.0 and pattern.r == 0.0 and col.is_equal_approx(skin_col):
		mark = 1.0
	_st.set_color(Color(col.r, col.g, col.b, matte))
	_st.set_uv(Vector2(q.x, q.y))
	_st.set_uv2(Vector2(q.z, mark))
	_st.set_custom(0, print_uv)
	_st.set_custom(1, pattern)
	if b0 == b1 or w <= 0.0:
		_st.set_bones(PackedInt32Array([b0, 0, 0, 0]))
		_st.set_weights(PackedFloat32Array([1.0, 0.0, 0.0, 0.0]))
	else:
		_st.set_bones(PackedInt32Array([b0, b1, 0, 0]))
		_st.set_weights(PackedFloat32Array([1.0 - w, w, 0.0, 0.0]))
	_st.add_vertex(q)
	_verts.append(q)
	_colors.append(col)
	_pats.append(pattern)
	_matte.append(matte)
	_count += 1


# --- torso -------------------------------------------------------------------------------

func _torso() -> void:
	var skin := _c("skin", Color(0.87, 0.69, 0.57))
	var b := build
	# Heavier builds carry it in front: a belly, from nothing at 0.95 to
	# 4 cm at the heaviest.
	var belly := clampf((b - 0.97) / 0.15, 0.0, 1.0) * 0.04
	var nk := float(_o("neck", 1.0))
	# A solid, soft-cornered trunk: hips as wide as the chest, a little
	# belly, a deep chest, shoulders that round over into the arms. Same
	# heights as BodyBuilder (the joints are the same).
	# y, half width, half depth, z offset (+ is the back), bone a, bone b, weight on b
	var spec := [
		[0.8, 0.12, 0.09, 0.0, HIPS, HIPS, 0.0],
		[0.86, 0.185, 0.122, 0.006, HIPS, HIPS, 0.0],
		[0.91, 0.198, 0.128, 0.006, HIPS, HIPS, 0.0],
		[0.96, 0.192, 0.128, 0.0, HIPS, SPINE, 0.25],
		[1.04, 0.178 * lerpf(1.0, b, 0.2) + belly * 0.6, 0.126 + belly, -0.008 - belly * 0.8, HIPS, SPINE, 0.6],
		[1.12, 0.174 * lerpf(1.0, b, 0.3) + belly * 0.5, 0.124 + belly * 0.9, -0.01 - belly * 0.7, SPINE, SPINE, 0.0],
		[1.21, 0.18 * lerpf(1.0, b, 0.6) + belly * 0.2, 0.126 + belly * 0.4, -0.012 - belly * 0.3, SPINE, CHEST, 0.5],
		[1.3, 0.19 * b, 0.13, -0.014, CHEST, CHEST, 0.0],
		[1.37, 0.192 * b, 0.124, -0.01, CHEST, CHEST, 0.0],
		[1.42, 0.184 * b, 0.112, -0.004, CHEST, CHEST, 0.0],
		[1.455, 0.162 * b, 0.096, 0.002, CHEST, CHEST, 0.0],
		[1.475, 0.12 * b, 0.08, 0.008, CHEST, CHEST, 0.0],
		[1.488, 0.088 * nk, 0.072 * nk, 0.01, CHEST, NECK, 0.3],
		[1.5, 0.074 * nk, 0.07 * nk, 0.012, CHEST, NECK, 0.6],
		[1.54, 0.068 * nk, 0.068 * nk, 0.014, NECK, HEAD, 0.5],
	]
	var rows := []
	var tg := float(_o("torso", 1.0))
	var braced := bool(_o("braced", false))
	for r: Array in spec:
		var y := float(r[0])
		var zo := float(r[3])
		var rw := float(r[1]) * tg
		var rd := float(r[2]) * tg
		if braced:
			# Shoulders up and rounded forward, against the wind off the water.
			var sh := smoothstep(1.3, 1.45, y) * (1.0 - smoothstep(1.48, 1.54, y))
			y += 0.016 * sh
			zo += 0.022 * smoothstep(1.25, 1.42, y) - 0.012 * sh
		var row := _row(y, Vector3(0.0, y, zo) * k, Vector3.RIGHT, Vector3.BACK, rw, rd, r[4], r[5], r[6])
		row["sq"] = 2.9 if float(r[0]) > 0.84 and float(r[0]) < 1.46 else 2.2
		rows.append(row)
	var layers := _thicker(_top_layers_torso() + _bottom_layers_torso())
	_spots = _top_spots()
	_loft(_dressed(rows, layers, skin), 18, true, false)
	_spots = []
	var top := _g("top")
	var col: Color = top["color"]
	var trim: Color = top["trim"]
	var front := func(y: float) -> float:
		var r := _at(rows, y)
		var l := _cover(layers, y)
		return (r["c"] as Vector3).z / k - float(r["rv"]) - float(l.get("add", 0.0))
	match str(top["kind"]):
		"jacket", "bomber", "puffer", "denim", "varsity":
			# An open front: a strip of what's under down the middle, and a
			# chunky zip pull or snaps.
			var under: Color = look.get("under", Color(0.85, 0.83, 0.78))
			_blob(Vector3(0.0, 1.2, front.call(1.2) + 0.006), Vector3(0.026, 0.24, 0.008), CHEST, under, 6.0)
			for side: float in [-1.0, 1.0]:
				_blob(Vector3(0.03 * side, 1.2, front.call(1.2) - 0.001), Vector3(0.008, 0.25, 0.006), CHEST, col.darkened(0.15), 6.0)
		"hoodie":
			# A big kangaroo pocket and a hood bunched behind the neck.
			_blob(Vector3(0.0, 1.0, front.call(1.0) + 0.006), Vector3(0.12, 0.055, 0.012), SPINE, col.darkened(0.08), 5.0)
			_blob(Vector3(0.0, 1.5, 0.105), Vector3(0.13, 0.07, 0.07), CHEST, col.darkened(0.06))
			for side: float in [-1.0, 1.0]:
				_blob(Vector3(0.04 * side, 1.39, front.call(1.39) - 0.002), Vector3(0.006, 0.055, 0.006), CHEST, trim.lightened(0.45))
		"flannel":
			for side: float in [-1.0, 1.0]:
				_blob(Vector3(0.042 * side, 1.47, front.call(1.47) + 0.008), Vector3(0.036, 0.024, 0.008), CHEST, col.darkened(0.08), 2.0, _fab(PAT_PLAID, trim))
		"duty", "medic":
			for side: float in [-1.0, 1.0]:
				_blob(Vector3(0.042 * side, 1.47, front.call(1.47) + 0.008), Vector3(0.036, 0.024, 0.008), CHEST, col)
			if top["kind"] == "duty":
				_duty(rows, layers)
			else:
				_medic_kit(rows, layers)
		"turnout":
			_turnout_coat(rows, layers)
	_armour(rows, layers)


## The clothes a little thicker than life, so hems, cuffs and collars cast
## a line of shadow you can see at a distance.
func _thicker(layers: Array) -> Array:
	var out := []
	for l: Dictionary in layers:
		var m := l.duplicate()
		m["add"] = float(l["add"]) * 1.6 + 0.003
		out.append(m)
	return out


# --- legs and shoes ----------------------------------------------------------------------

func _leg(side: float) -> void:
	var skin := _c("skin", Color(0.87, 0.69, 0.57))
	var up := UPPER_LEG_L if side < 0.0 else UPPER_LEG_R
	var low := up + 1
	var foot := up + 2
	var x := 0.098 * side
	# Sturdy legs: a full thigh, a soft knee, a real calf, a thick ankle.
	var spec := [
		[0.93, 0.08, 0.09, 0.008, HIPS, up, 0.5],
		[0.85, 0.098, 0.104, 0.012, up, up, 0.0],
		[0.75, 0.092, 0.096, 0.0, up, up, 0.0],
		[0.63, 0.08, 0.082, -0.006, up, up, 0.0],
		[0.53, 0.066, 0.068, -0.006, up, low, 0.3],
		[0.49, 0.063, 0.066, -0.004, up, low, 0.5],
		[0.43, 0.065, 0.071, 0.006, low, low, 0.0],
		[0.33, 0.063, 0.07, 0.01, low, low, 0.0],
		[0.22, 0.05, 0.053, 0.004, low, low, 0.0],
		[0.14, 0.045, 0.048, 0.002, low, foot, 0.25],
		[0.1, 0.048, 0.056, 0.004, low, foot, 0.6],
	]
	var rows := []
	var lg := float(_o("limbs", 1.0))
	for r: Array in spec:
		rows.append(_row(r[0], Vector3(x, r[0], r[3]) * k, Vector3.RIGHT, Vector3.BACK, float(r[1]) * lg, float(r[2]) * lg, r[4], r[5], r[6]))
	var b := _g("bottom")
	var col: Color = b["color"]
	var layers := []
	match b["kind"]:
		"jeans":
			layers = [_layer(0.1, 0.14, col.darkened(0.18), 0.014, 0.074).merged(_fab(PAT_DENIM)), _layer(0.14, 1.0, col, 0.009, 0.07).merged(_fab(PAT_DENIM))]
		"trousers":
			layers = [_layer(0.1, 0.13, col.darkened(0.12), 0.01, 0.07), _layer(0.13, 1.0, col, 0.008, 0.068)]
			if b.has("bands"):
				layers.push_front(_layer(0.322, 0.333, Color(0.82, 0.84, 0.86), 0.012, 0.074))
				layers.push_front(_layer(0.31, 0.345, b["bands"], 0.011, 0.073))
				layers.sort_custom(func(a: Dictionary, c: Dictionary) -> bool: return float(a["to"]) - float(a["from"]) < float(c["to"]) - float(c["from"]))
		"turnout":
			var band: Color = b.get("bands", Color(0.82, 0.9, 0.12))
			layers = [_layer(0.322, 0.338, Color(0.82, 0.84, 0.86), 0.034, 0.094), _layer(0.3, 0.36, band, 0.033, 0.093),
				_layer(0.1, 1.0, col, 0.03, 0.09).merged(_fab(PAT_NONE, Color.BLACK, 0.9))]
		"joggers":
			layers = [_layer(0.13, 0.19, col.darkened(0.14), 0.01).merged(_fab(PAT_RIBBED)), _layer(0.19, 1.0, col, 0.016, 0.072)]
		"shorts":
			layers = [_layer(0.5, 0.535, col.darkened(0.14), 0.022, 0.088), _layer(0.535, 1.0, col, 0.02, 0.088)]
	var shoes := _g("shoes")
	if shoes["kind"] == "boots":
		layers.append(_layer(0.0, 0.24, shoes["color"], 0.018, 0.064))
		layers.append(_layer(0.24, 0.265, (shoes["color"] as Color).darkened(0.25), 0.021, 0.067))
	else:
		var sock := Color(0.92, 0.91, 0.88) if shoes["kind"] == "sneakers" else Color(0.13, 0.13, 0.14)
		layers.append(_layer(0.0, 0.17, sock, 0.004))
	_loft(_dressed(rows, layers, skin), 12, false, true)
	if b.has("stripe") and b["kind"] == "trousers":
		_stripe(rows, side, b["stripe"])


func _shoe(side: float) -> void:
	var shoes := _g("shoes")
	var col: Color = shoes["color"]
	var sole: Color = shoes["trim"]
	var foot := FOOT_L if side < 0.0 else FOOT_R
	var fx := 0.1 * side
	# Big, rounded, planted: a third bigger than life, a thick sole you can
	# see, a toe that turns up a little. z, centre y, half width, half height.
	var rows: Array
	var sole_top := 0.03
	match shoes["kind"]:
		"boots":
			rows = [[0.09, 0.066, 0.05, 0.066], [0.06, 0.074, 0.066, 0.074], [-0.02, 0.068, 0.07, 0.068],
				[-0.12, 0.056, 0.07, 0.056], [-0.19, 0.05, 0.064, 0.046], [-0.235, 0.046, 0.048, 0.034]]
			sole_top = 0.034
		"dress":
			rows = [[0.078, 0.05, 0.04, 0.044], [0.05, 0.054, 0.054, 0.052], [-0.03, 0.05, 0.056, 0.048],
				[-0.13, 0.04, 0.054, 0.038], [-0.2, 0.034, 0.042, 0.028], [-0.235, 0.03, 0.024, 0.02]]
			sole_top = 0.016
		_:
			rows = [[0.085, 0.054, 0.045, 0.046], [0.055, 0.062, 0.06, 0.062], [-0.02, 0.062, 0.064, 0.062],
				[-0.12, 0.05, 0.066, 0.05], [-0.19, 0.044, 0.06, 0.042], [-0.232, 0.04, 0.044, 0.032]]
	var rings := []
	var ss := float(_o("shoes", 1.0))
	sole_top *= lerpf(1.0, ss, 0.5)
	for r: Array in rows:
		var ring := _ring(Vector3(fx, float(r[1]) * lerpf(1.0, ss, 0.6), float(r[0]) * ss) * k, Vector3.RIGHT, Vector3.UP,
			float(r[2]) * ss * k, float(r[3]) * lerpf(1.0, ss, 0.6) * k, foot, foot, 0.0, col)
		ring["sq"] = 2.8
		rings.append(ring)
	var top := sole_top * k
	_loft(rings, 12, true, true, func(p: Vector3, c: Color) -> Color: return sole if p.y < top else c)


# --- arms and hands ----------------------------------------------------------------------

func _arm(side: float) -> void:
	var skin := _c("skin", Color(0.87, 0.69, 0.57))
	var up := UPPER_ARM_L if side < 0.0 else UPPER_ARM_R
	var low := up + 1
	var hand := up + 2
	var shoulder := joint(up)
	var elbow := joint(low)
	var wrist := joint(hand)
	var arm_axis := (elbow - shoulder).normalized()
	var fore_axis := (wrist - elbow).normalized()
	var rows := []
	# A round shoulder growing out of the trunk.
	for r: Array in [[-0.3, 0.06, 0.006, 1.45, 0.03, 0.05], [-0.2, 0.034, 0.008, 1.05, 0.046, 0.06], [-0.1, 0.01, -0.004, 0.55, 0.06, 0.066]]:
		var p := shoulder + Vector3(-side * float(r[1]), float(r[2]), 0.0) * k
		var ang: float = r[3]
		var axis := Vector3(side * sin(ang), -cos(ang), 0.0).lerp(arm_axis, 1.0 - clampf(ang / 0.6, 0.0, 1.0)).normalized()
		var u := Vector3.BACK.cross(axis).normalized()
		rows.append(_row(r[0], p, u, axis.cross(u).normalized(), r[4], r[5], CHEST, up, 0.35))
	for r: Array in [
		[0.06, 0.066, 0.07, CHEST, up, 0.6],
		[0.22, 0.064, 0.066, up, up, 0.0],
		[0.5, 0.06, 0.063, up, up, 0.0],
		[0.85, 0.053, 0.056, up, low, 0.25],
		[1.0, 0.051, 0.054, up, low, 0.5],
		[1.2, 0.055, 0.056, low, low, 0.0],
		[1.6, 0.046, 0.046, low, low, 0.0],
		[1.84, 0.037, 0.041, low, hand, 0.1],
		[1.96, 0.035, 0.04, low, hand, 0.5],
	]:
		var t: float = r[0]
		var p := shoulder.lerp(elbow, t) if t <= 1.0 else elbow.lerp(wrist, t - 1.0)
		var axis := arm_axis if t <= 1.0 else fore_axis
		var u := Vector3.BACK.cross(axis).normalized()
		rows.append(_row(t, p, u, axis.cross(u).normalized(), float(r[1]) * float(_o("limbs", 1.0)), float(r[2]) * float(_o("limbs", 1.0)), r[3], r[4], r[5]))
	# The sleeves, as BodyBuilder dresses them, a little heavier.
	var top := _g("top")
	var col: Color = top["color"]
	var trim: Color = top["trim"]
	var rib := _fab(PAT_RIBBED)
	var sleeve := _fab(PAT_NONE, Color.BLACK, 1.0, true)
	var layers := []
	match top["kind"]:
		"tshirt":
			layers = [_layer(0.4, 0.45, col, 0.012, 0.07), _layer(-1.0, 0.4, col, 0.01, 0.068).merged(sleeve)]
		"longsleeve":
			layers = [_layer(1.8, 1.86, col.darkened(0.12), 0.01).merged(rib), _layer(-1.0, 1.8, col, 0.008).merged(sleeve)]
		"hoodie":
			layers = [_layer(1.72, 1.86, trim, 0.01).merged(rib), _layer(-1.0, 1.72, col, 0.02, 0.07).merged(sleeve)]
		"flannel":
			var plaid := _fab(PAT_PLAID, trim)
			layers = [_layer(1.78, 1.86, col, 0.014).merged(plaid), _layer(-1.0, 1.78, col, 0.011).merged(plaid)]
		"bomber":
			layers = [_layer(1.72, 1.86, trim, 0.011).merged(rib), _layer(-1.0, 1.72, col, 0.028, 0.074).merged(_fab(PAT_NONE, Color.BLACK, 0.5, true))]
		"denim":
			var jean := _fab(PAT_DENIM, Color.BLACK, 1.0, true)
			layers = [_layer(1.78, 1.85, col, 0.022).merged(jean), _layer(-1.0, 1.78, col, 0.018).merged(jean)]
		"varsity":
			layers = [_layer(1.74, 1.86, col, 0.011).merged(_fab(PAT_RIBBED_STRIPES, trim)),
				_layer(-1.0, 1.74, trim, 0.02).merged(_fab(PAT_NONE, Color.BLACK, 0.5))]
		"puffer":
			layers = [_layer(1.78, 1.86, col.darkened(0.2), 0.016).merged(_fab(PAT_NONE, Color.BLACK, 0.55)),
				_layer(-1.0, 1.78, col, 0.034, 0.08).merged(_fab(PAT_QUILTED, Color.BLACK, 0.55, true))]
		"duty":
			layers = [_layer(1.8, 1.86, col.darkened(0.1), 0.014), _layer(-1.0, 1.8, col, 0.011, 0.066).merged(sleeve)]
		"turnout":
			var heavy := _fab(PAT_NONE, Color.BLACK, 0.9, true)
			var silver := Color(0.82, 0.84, 0.86)
			layers = [_layer(1.8, 1.88, Color(0.08, 0.08, 0.09), 0.016).merged(rib),
				_layer(1.535, 1.555, silver, 0.037, 0.09), _layer(0.815, 0.835, silver, 0.037, 0.09),
				_layer(1.5, 1.59, trim, 0.036, 0.089), _layer(0.78, 0.87, trim, 0.036, 0.089),
				_layer(-1.0, 1.8, col, 0.034, 0.088).merged(heavy)]
		"medic":
			layers = [_layer(1.8, 1.86, col.darkened(0.1), 0.014), _layer(0.825, 0.845, Color(0.82, 0.84, 0.86), 0.014, 0.068),
				_layer(0.81, 0.86, trim, 0.0135, 0.0675), _layer(-1.0, 1.8, col, 0.011, 0.066).merged(sleeve)]
		_:
			layers = [_layer(1.8, 1.86, col.darkened(0.18), 0.024), _layer(-1.0, 1.8, col, 0.02).merged(sleeve)]
	var patch := Outfit.print_tile(top["patch"])
	if side < 0.0 and patch >= 0:
		_spots = [{"tile": patch, "plane": "left", "c": Vector3(0.0, 1.29, 0.0), "w": 0.1, "h": 0.1}]
	elif top["kind"] in ["duty", "turnout", "medic"] and patch >= 0:
		_spots = [{"tile": patch, "plane": "right", "c": Vector3(0.0, 1.29, 0.0), "w": 0.1, "h": 0.1}]
	_loft(_dressed(rows, layers, skin), 12, true, false)
	_spots = []
	_hand(side, wrist, fore_axis, hand, skin)


## A broad, simple hand: one soft mitten of a palm and fingers, curled a
## little, with a chunky thumb. A third bigger than life, so it reads on
## a steering wheel or round a radio from the chase camera.
func _hand(side: float, wrist: Vector3, axis: Vector3, bone: int, skin: Color) -> void:
	var inward := Vector3(-side, 0.0, 0.0)
	# along, thickness (across, x), width (front-back, z), curl in, z shift
	var rows := [
		[-0.02, 0.03, 0.036, 0.0, 0.0],
		[0.02, 0.026, 0.044, 0.001, -0.002],
		[0.065, 0.023, 0.052, 0.003, -0.003],
		[0.11, 0.021, 0.052, 0.008, -0.003],
		[0.15, 0.018, 0.047, 0.018, -0.001],
		[0.18, 0.014, 0.038, 0.03, 0.0],
		[0.197, 0.009, 0.026, 0.04, 0.001],
	]
	var fingers := bool(_o("fingers", false))
	if fingers:
		# A palm to the knuckles, then four fingers.
		rows = rows.slice(0, 4)
		rows.append([0.118, 0.016, 0.05, 0.01, -0.003])
	var rings := []
	for r: Array in rows:
		var hs := float(_o("hands", 1.0))
		var p := wrist + axis * float(r[0]) * 1.08 * hs * k + inward * float(r[3]) * hs * k + Vector3(0.0, 0.0, float(r[4])) * k
		var u := Vector3.BACK.cross(axis).normalized()
		var v := axis.cross(u).normalized()
		var ring := _ring(p, u, v, float(r[1]) * 1.12 * hs * k, float(r[2]) * 1.12 * hs * k, bone, bone, 0.0, skin)
		ring["sq"] = 2.6
		rings.append(ring)
	_loft(rings, 12, true, true)
	var hs2 := float(_o("hands", 1.0))
	if fingers:
		var u0 := Vector3.BACK.cross(axis).normalized()
		var v0 := axis.cross(u0).normalized()
		var hk := hs2 * 1.12 * k
		for f: Array in [[-0.034, 0.066, 0.0085], [-0.012, 0.078, 0.0095], [0.011, 0.075, 0.0093], [0.032, 0.06, 0.008]]:
			var frings := []
			for j in 5:
				var t := float(j) / 4.0
				var along := 0.1 + float(f[1]) * 0.85 * t
				var curl := 0.008 + 0.03 * t * t
				var p := wrist + axis * along * 1.08 * hk / 1.12 + inward * curl * hk + v0 * float(f[0]) * hk
				var r := float(f[2]) * 1.3 * lerpf(1.0, 0.8, t) * hk
				var ring := _ring(p, u0, v0, r, r, bone, bone, 0.0, skin)
				frings.append(ring)
			_loft(frings, 7, false, true)
	var base := wrist + (axis * 0.03 + Vector3(0.0, 0.0, -0.032) + inward * 0.006) * hs2 * k
	var tip := base + (axis * 0.068 + Vector3(0.0, 0.0, -0.018) + inward * 0.014) * hs2 * k
	var tax := (tip - base).normalized()
	var tu := Vector3.BACK.cross(tax).normalized()
	var tv := tax.cross(tu).normalized()
	var thumb := []
	for r: Array in [[0.0, 0.017], [0.45, 0.0155], [0.8, 0.013], [1.0, 0.009]]:
		thumb.append(_ring(base.lerp(tip, float(r[0])), tu, tv, float(r[1]) * hs2 * k, float(r[1]) * hs2 * k, bone, bone, 0.0, skin))
	_loft(thumb, 8, true, true)


# --- the head ----------------------------------------------------------------------------

## A big, soft-cornered head (about a sixth of the height), a strong jaw
## and chin, a face built from a few bold shapes: eyes with whites, a dark
## iris and a lash line, heavy brows, a real nose, a mouth line, cheeks a
## touch warmer. Hair is a sculpted mass over the skull with a fringe.
func _head() -> void:
	var skin := _c("skin", Color(0.87, 0.69, 0.57))
	var hair := _c("hair", Color(0.23, 0.16, 0.11))
	var style: int = look.get("hair_style", 0)
	var hat := _g("hat")
	var hat_kind: String = hat["kind"]
	var hat_col: Color = hat["color"]
	# y, half width, half depth, z offset
	var rows := [
		[1.5, 0.055, 0.06, 0.012],
		[1.515, 0.07, 0.082, -0.004],
		[1.535, 0.082, 0.1, -0.016], # chin and jaw
		[1.565, 0.094, 0.112, -0.016], # jaw line
		[1.605, 0.104, 0.12, -0.01], # cheeks
		[1.65, 0.11, 0.124, -0.004],
		[1.695, 0.113, 0.126, 0.002],
		[1.74, 0.11, 0.122, 0.006],
		[1.775, 0.096, 0.108, 0.01],
		[1.8, 0.07, 0.08, 0.012],
		[1.813, 0.036, 0.042, 0.012],
	]
	if bool(_o("real_head", false)):
		# A real head: longer than it's wide, a jaw and a chin that come
		# forward, cheekbones, a brow, the skull fuller at the back.
		rows = [
			[1.5, 0.05, 0.056, 0.03],
			[1.512, 0.058, 0.078, 0.004],
			[1.528, 0.064, 0.1, -0.024], # chin
			[1.556, 0.08, 0.108, -0.022], # jaw
			[1.596, 0.092, 0.114, -0.016], # cheekbones
			[1.636, 0.097, 0.12, -0.01],
			[1.676, 0.099, 0.124, -0.008], # the brow
			[1.714, 0.101, 0.122, 0.002],
			[1.752, 0.098, 0.116, 0.01],
			[1.786, 0.084, 0.1, 0.014],
			[1.808, 0.058, 0.07, 0.014],
			[1.818, 0.03, 0.036, 0.014],
		]
	var sculpt := bool(_o("real_head", false))
	var rings := []
	for i in rows.size():
		var r: Array = rows[i]
		var ring := _ring(Vector3(0.0, r[0], r[3]) * k, Vector3.RIGHT, Vector3.BACK,
			float(r[1]) * k, float(r[2]) * k, HEAD, HEAD, 0.0, skin)
		ring["sq"] = 2.35 # a little square: a jaw, a brow, not an egg
		rings.append(ring)
		if i >= 1 and i < rows.size() - 1:
			var n: Array = rows[i + 1]
			var subs := [0.5]
			if sculpt and float(r[0]) < 1.72:
				subs = [0.25, 0.5, 0.75]
			for m: float in subs:
				var bulge := 1.0 + 0.04 * m * (1.0 - m)
				var mid := _ring(Vector3(0.0, lerpf(r[0], n[0], m), lerpf(r[3], n[3], m)) * k, Vector3.RIGHT, Vector3.BACK,
					lerpf(r[1], n[1], m) * bulge * k, lerpf(r[2], n[2], m) * bulge * k, HEAD, HEAD, 0.0, skin)
				mid["sq"] = 2.35
				rings.append(mid)
	var kk := k
	var face_z := func(x: float, y: float) -> float:
		for i in rows.size() - 1:
			var a: Array = rows[i]
			var b: Array = rows[i + 1]
			if y >= float(a[0]) and y <= float(b[0]):
				var f := (y - float(a[0])) / (float(b[0]) - float(a[0]))
				var hw: float = lerpf(a[1], b[1], f)
				var hd: float = lerpf(a[2], b[2], f)
				var e := 2.0 / 2.35
				var c := clampf(absf(x) / hw, 0.0, 1.0)
				# superellipse: |x/a|^n + |z/b|^n = 1
				var zz := pow(maxf(0.0, 1.0 - pow(c, 2.35)), 1.0 / 2.35)
				return lerpf(a[3], b[3], f) - hd * zz
		return 0.0
	var hairline := func(p: Vector3) -> float:
		var around := atan2(absf(p.x), -p.z)
		var line := 1.74
		if around > 0.5:
			line = lerpf(1.74, 1.67, smoothstep(0.5, 1.2, around))
		if around > 1.2:
			line = lerpf(1.67, 1.575, smoothstep(1.2, 2.4, around))
		if style == 2:
			line += 0.012
		return line
	var hat_line := func(p: Vector3) -> float:
		var z := p.z / kk
		match hat_kind:
			"toque":
				return 1.71 - maxf(0.0, z) * 0.3
			"cap":
				return 1.735 - maxf(0.0, z) * 0.12
			"forage_cap":
				return 1.725 - maxf(0.0, z) * 0.04
			"fire_helmet":
				return 1.715 - maxf(0.0, z) * 0.06
		return INF
	var blush := skin.lerp(Color(0.85, 0.42, 0.38), 0.16)
	var paint := func(p: Vector3, c: Color) -> Color:
		var y := p.y / kk
		var hl: float = hat_line.call(p)
		if y > hl:
			return hat_col.darkened(0.14) if hat_kind == "toque" and y < hl + 0.03 else hat_col
		if y > hairline.call(p):
			# Hair a shade darker underneath, lighter on top where the sun is.
			return hair.darkened(0.12).lerp(hair.lightened(0.08), smoothstep(1.68, 1.8, y))
		# Warm cheeks.
		var q := p / kk
		var ch := Vector2(absf(q.x) - 0.066, q.y - 1.615).length()
		if q.z < -0.06:
			return c.lerp(blush, 1.0 - smoothstep(0.012, 0.036, ch))
		return c
	var centre := Vector3(0.0, 1.66, 0.004) * k
	# The face carved into the head: a brow ridge, eye sockets under it, the
	# nose (bridge to tip, and its wings), cheekbones, the muzzle round the
	# mouth, a chin. Metres outward, at (x, y) on the front of the face.
	var g2 := func(dx: float, dy: float, sx: float, sy: float) -> float:
		return exp(-(dx * dx) / (sx * sx) - (dy * dy) / (sy * sy))
	var relief := func(x: float, y: float) -> float:
		if not sculpt:
			return 0.0
		var ax := absf(x)
		var r := 0.0
		r += 0.008 * float(g2.call(ax - 0.04, y - 1.697, 0.035, 0.009)) # brow
		r -= 0.009 * float(g2.call(ax - 0.044, y - 1.671, 0.02, 0.013)) # sockets
		var ridge := smoothstep(1.69, 1.63, y) * (1.0 - smoothstep(1.622, 1.612, y))
		r += 0.004 * ridge * float(g2.call(x, 0.0, 0.016, 1.0)) # under the nose
		r += 0.008 * float(g2.call(ax - 0.015, y - 1.622, 0.009, 0.007)) # its wings
		r += 0.007 * float(g2.call(ax - 0.062, y - 1.632, 0.02, 0.017)) # cheekbones
		r -= 0.003 * float(g2.call(ax - 0.066, y - 1.588, 0.016, 0.016)) # under them
		r += 0.004 * float(g2.call(x, y - 1.592, 0.03, 0.02)) # the muzzle
		r += 0.008 * float(g2.call(x, y - 1.54, 0.026, 0.014)) # chin
		return r
	var shape := func(p: Vector3) -> Vector3:
		var y := p.y / kk
		var hl: float = hat_line.call(p)
		if sculpt and p.z < 0.0 and y < 1.74:
			var front := smoothstep(0.35, 0.85, -p.z / kk / 0.12)
			p.z -= float(relief.call(p.x / kk, y)) * front * kk
		if y > hl:
			var d := 0.016 if hat_kind == "toque" else 0.01
			if hat_kind == "toque" and y < hl + 0.03:
				d += 0.007
			return p + (p - centre).normalized() * d * kk
		return p
	if hat_kind != "none":
		var knit := _fab(PAT_RIBBED if hat_kind == "toque" else PAT_NONE, Color.BLACK, 1.0, true)
		_style = func(p: Vector3) -> Dictionary:
			return knit if p.y / kk > float(hat_line.call(p)) else {}
		var tile := Outfit.print_tile(hat["print"])
		if tile >= 0:
			_spots = [{"tile": tile, "plane": "front", "c": Vector3(0.0, 1.775 if hat_kind == "cap" else 1.765, 0.0), "w": 0.11, "h": 0.08}]
	_loft(rings, 44 if sculpt else 24, false, true, paint, shape)
	_style = Callable()
	_spots = []
	_hair_shell(rows, hairline, hat_line, hair, style, hat_kind)
	# The face.
	var on := func(x: float, y: float, sink: float) -> Vector3:
		return Vector3(x, y, float(face_z.call(x, y)) + sink - float(relief.call(x, y)))
	var lash := hair.darkened(0.55).lerp(Color(0.05, 0.04, 0.04), 0.5)
	var iris: Color = look.get("eyes", Color(0.3, 0.2, 0.12))
	var lip := skin.lerp(Color(0.62, 0.3, 0.3), 0.32).darkened(0.06)
	# Nose: a short soft wedge that catches the sun (carved, on a sculpted
	# head, with just the tip added).
	if sculpt:
		# A wedge from the bridge to the tip: narrow and shallow between the
		# eyes, wider and standing out at the end, with flat sides that take
		# the light differently.
		var nose := []
		for r: Array in [[1.694, 0.0055, 0.003], [1.672, 0.0075, 0.007], [1.65, 0.0095, 0.012], [1.632, 0.0115, 0.016], [1.62, 0.0125, 0.016], [1.611, 0.009, 0.009]]:
			var y: float = r[0]
			var c: Vector3 = on.call(0.0, y, 0.0)
			c.z -= float(r[2]) * 0.45
			var ring := _ring(c * k, Vector3.RIGHT, Vector3.BACK, float(r[1]) * k, float(r[2]) * k, HEAD, HEAD, 0.0, skin.lerp(blush, smoothstep(1.66, 1.615, y) * 0.3))
			ring["sq"] = 1.4
			nose.append(ring)
		_loft(nose, 8, true, true)
		for sd: float in [-1.0, 1.0]:
			_blob(on.call(0.0125 * sd, 1.619, 0.002), Vector3(0.0075, 0.0065, 0.008), HEAD, skin.lerp(blush, 0.3), 2.0, {}, 8, 3)
			_blob(on.call(0.0065 * sd, 1.6115, -0.004), Vector3(0.003, 0.0018, 0.003), HEAD, skin.darkened(0.45), 2.0, {}, 6, 3)
	else:
		_blob(on.call(0.0, 1.645, 0.006), Vector3(0.0095, 0.022, 0.011), HEAD, skin, 2.0, {}, 10, 4)
		_blob(on.call(0.0, 1.626, 0.002), Vector3(0.0125, 0.0105, 0.0125), HEAD, skin.lerp(blush, 0.35), 2.0, {}, 10, 4)
	var face := str(_o("face", "warm"))
	if face == "warm":
		_face_warm(on, lash, iris, lip, skin, hair)
	else:
		_face_straight(on, lash, iris, lip, skin, hair, face == "graphic")
	for s: float in [-1.0, 1.0]:
		var ex := 0.043 * s
		var ey := 1.675
		_blob(Vector3(0.11 * s, 1.648, 0.01), Vector3(0.016, 0.032, 0.024), HEAD, skin.darkened(0.04), 2.0, {}, 10, 5)
		if bool(look.get("sideburns", false)):
			_blob(Vector3(0.104 * s, 1.645, -0.03), Vector3(0.009, 0.04, 0.018), HEAD, hair, 2.0, {}, 8, 3)
		if look.has("shades"):
			var lens: Color = look["shades"]
			_blob(on.call(ex, ey, -0.008), Vector3(0.028, 0.022, 0.005), HEAD, lens, 2.6, _fab(PAT_NONE, Color.BLACK, 0.2), 10, 3)
			_blob(Vector3(0.1 * s, 1.68, -0.05), Vector3(0.004, 0.004, 0.055), HEAD, Color(0.75, 0.66, 0.4), 2.0, {}, 6, 3)
	if look.has("shades"):
		_blob(on.call(0.0, 1.674, -0.01), Vector3(0.014, 0.003, 0.004), HEAD, Color(0.75, 0.66, 0.4), 2.0, {}, 6, 3)
	# Hair masses: a fringe swept to one side over the forehead, and long
	# hair falling to the collar.
	if style == 1 and hat_kind != "toque":
		var back := []
		for r: Array in [[1.75, 0.118, 0.1, 0.03], [1.65, 0.128, 0.104, 0.04], [1.56, 0.122, 0.09, 0.05], [1.48, 0.1, 0.064, 0.06]]:
			var rr := _ring(Vector3(0.0, r[0], r[3]) * k, Vector3.RIGHT, Vector3.BACK,
				float(r[1]) * k, float(r[2]) * k, HEAD, HEAD, 0.0, hair.darkened(0.06))
			rr["sq"] = 2.4
			back.append(rr)
		_loft(back, 18, true, true)
	match hat_kind:
		"toque":
			_blob(Vector3(0.0, 1.85, 0.012), Vector3(0.036, 0.034, 0.036), HEAD, hat_col.lightened(0.15), 2.0, {}, 10, 5)
		"cap":
			_blob(Vector3(0.0, 1.738, -0.148), Vector3(0.088, 0.008, 0.07), HEAD, hat_col.darkened(0.08), 2.2, {}, 14, 4)
			_blob(Vector3(0.0, 1.835, 0.008), Vector3(0.012, 0.007, 0.012), HEAD, hat_col)
		"forage_cap":
			_forage_cap(hat)
		"fire_helmet":
			_fire_helmet(hat)


## The forage cap and fire helmet are BodyBuilder's, made for a head
## about a quarter smaller: grown about the middle of the head to fit.
var _grow := 1.0


func _forage_cap(hat: Dictionary) -> void:
	_grow = 1.24
	super(hat)
	_grow = 1.0


func _fire_helmet(hat: Dictionary) -> void:
	_grow = 1.24
	super(hat)
	_grow = 1.0


## Hair as a sculpted shell over the skull: a smooth, crisp hairline with a
## rounded lip of thickness at its edge, fuller on top, a fringe swept to
## one side, and broad grooves for strands that catch the light. Under a
## hat it stops at the hat's edge and lies flat.
func _hair_shell(rows: Array, hairline: Callable, hat_line: Callable, hair: Color, style: int, hat_kind: String) -> void:
	var around_n := 30
	var up_n := 8
	var n := 2.35
	var surface := func(y: float, th: float) -> Vector3:
		y = clampf(y, float(rows[0][0]), float(rows[-1][0]))
		for i in rows.size() - 1:
			var a: Array = rows[i]
			var b: Array = rows[i + 1]
			if y >= float(a[0]) and y <= float(b[0]):
				var f := (y - float(a[0])) / maxf(0.0001, float(b[0]) - float(a[0]))
				var hw := lerpf(a[1], b[1], f) * 1.005
				var hd := lerpf(a[2], b[2], f) * 1.005
				var zo := lerpf(a[3], b[3], f)
				var sx := sin(th)
				var cz := cos(th)
				return Vector3(signf(sx) * pow(absf(sx), 2.0 / n) * hw, y, zo - signf(cz) * pow(absf(cz), 2.0 / n) * hd)
		return Vector3(0.0, y, 0.0)
	var centre := Vector3(0.0, 1.665, 0.006)
	var hatted := hat_kind != "none"
	var first := _count
	for j in up_n + 1:
		var sj := float(j) / float(up_n)
		for i in around_n:
			var th := TAU * float(i) / float(around_n) - PI # 0 at the face
			var front := cos(th) # 1 at the face, -1 at the back
			var probe: Vector3 = surface.call(1.7, th)
			var line: float = hairline.call(probe * k) # hairline at this angle
			if style == 0 and not hatted:
				# The fringe: lower over one brow, swept up over the other.
				line -= 0.018 * smoothstep(0.4, 0.95, front) * (0.6 + 0.4 * sin(th + 0.6))
				if bool(_o("light_hair", false)):
					# Cut in pieces, not a helmet's edge.
					line -= 0.006 * smoothstep(0.2, 0.9, front) * (0.5 + 0.5 * sin(th * 9.0))
			var top := 1.815
			if hatted:
				top = minf(top, float(hat_line.call(probe * k)) - 0.012)
				if top <= line + 0.004:
					top = line + 0.004
			var y := lerpf(line, top, pow(sj, 0.85))
			var p: Vector3 = surface.call(y, th)
			# Thickness: a quick round lip at the edge, then the mass.
			var mass := 0.006 if style == 2 else 0.017
			if style == 0:
				mass += 0.01 * smoothstep(1.72, 1.8, y) + 0.012 * smoothstep(0.5, 1.0, front) * smoothstep(1.7, 1.76, y)
			if bool(_o("light_hair", false)):
				# Close to the head at the sides and back, fuller on top and
				# on one side of a parting.
				mass *= 0.55
				var side := sin(th) # + right, - left
				mass += 0.006 * smoothstep(1.7, 1.8, y) * (1.0 + 0.6 * side)
				var part := absf(side - 0.35)
				if style == 0 and part < 0.05 and front > 0.0 and y > 1.74:
					mass -= 0.004
			if style == 1:
				mass += 0.005
			if hatted:
				mass = minf(mass, 0.0035)
			var lip := smoothstep(0.0, 0.18, sj)
			var groove := 0.0
			if style != 2:
				groove = (0.5 + 0.5 * sin(th * 15.0 + y * 40.0)) * (0.0045 if bool(_o("light_hair", false)) else 0.0028) * lip
			var d := (0.0015 + mass * lerpf(0.45, 1.0, lip)) - groove
			if j == 0:
				d = 0.0008
			var q := p + (p - centre).normalized() * d
			var col := hair.darkened(0.14).lerp(hair.lightened(0.1), smoothstep(0.35, 1.0, sj))
			col = col.darkened(groove * 30.0)
			_mark = 0.0
			_add_vertex(q * k, col, HEAD, HEAD, 0.0, 0.85, Color(0, 0, 0, 0), Color(0, 0, 0, 0))
	for j in up_n:
		for i in around_n:
			var a0 := first + j * around_n + i
			var a1 := first + j * around_n + (i + 1) % around_n
			var b0 := a0 + around_n
			var b1 := a1 + around_n
			var out := _verts[a0] - _xf(centre * k, HEAD, HEAD, 0.0)
			_tri(a0, b0, a1, out)
			_tri(a1, b0, b1, out)
	if not hatted:
		# Close the crown.
		var ring0 := first + up_n * around_n
		var c := Vector3.ZERO
		for i in around_n:
			c += _verts[ring0 + i]
		c /= float(around_n)
		c += Vector3(0.0, 0.006, 0.0) * k
		var ci := _count
		_add_vertex(c, hair.lightened(0.1), HEAD, HEAD, 0.0, 0.85, Color(0, 0, 0, 0), Color(0, 0, 0, 0))
		for i in around_n:
			_tri(ring0 + i, ring0 + (i + 1) % around_n, ci, Vector3.UP)


## The first try: big bright eyes and a little smile (round two).
func _face_warm(on: Callable, lash: Color, iris: Color, lip: Color, skin: Color, hair: Color) -> void:
	_mark = 2.0
	_blob(on.call(0.0, 1.588, 0.0012), Vector3(0.021, 0.0036, 0.004), HEAD, lip.darkened(0.55), 2.0, {}, 10, 3)
	for s: float in [-1.0, 1.0]:
		_blob(on.call(0.021 * s, 1.5905, 0.0012), Vector3(0.0065, 0.003, 0.0038), HEAD, lip.darkened(0.55), 2.0, {}, 8, 3)
	_blob(on.call(0.0, 1.5805, 0.0018), Vector3(0.016, 0.0052, 0.0048), HEAD, lip, 2.0, {}, 10, 3)
	_mark = 0.0
	for s: float in [-1.0, 1.0]:
		var ex := 0.043 * s
		var ey := 1.675
		_mark = 2.0
		_blob(on.call(ex, ey, 0.006), Vector3(0.022, 0.0185, 0.007), HEAD, Color(0.95, 0.94, 0.9), 2.0, {}, 14, 4)
		_blob(on.call(ex + 0.002 * s, ey - 0.0015, 0.0028), Vector3(0.0135, 0.0158, 0.005), HEAD, iris.darkened(0.3), 2.0, {}, 12, 4)
		_blob(on.call(ex + 0.002 * s, ey - 0.0015, 0.0012), Vector3(0.0072, 0.0088, 0.003), HEAD, Color(0.025, 0.025, 0.03), 2.0, {}, 10, 3)
		_blob(on.call(ex - 0.004 * s, ey + 0.005, 0.0), Vector3(0.0036, 0.0036, 0.002), HEAD, Color(1, 1, 1), 2.0, {}, 6, 3)
		_blob(on.call(ex, ey + 0.0155, 0.0032), Vector3(0.025, 0.0062, 0.0075), HEAD, lash, 2.0, {}, 12, 3)
		_mark = 0.0
		_blob(on.call(ex, ey + 0.021, 0.0045), Vector3(0.024, 0.006, 0.007), HEAD, skin.darkened(0.06), 2.0, {}, 10, 3)
		_blob(on.call(0.038 * s, 1.708, 0.002), Vector3(0.02, 0.0072, 0.008), HEAD, hair.darkened(0.3), 2.4, {}, 10, 3)
		_blob(on.call(0.058 * s, 1.711, 0.003), Vector3(0.013, 0.006, 0.007), HEAD, hair.darkened(0.3), 2.4, {}, 10, 3)


## The straight face, the same on everyone: eyes half under heavy lids,
## level brows sat low over them, a mouth that's a straight line. Not
## cross, not amused: someone who's seen this before. "graphic" draws the
## eyes as one dark shape with no whites (reads further, like a print).
func _face_straight(on: Callable, lash: Color, iris: Color, lip: Color, skin: Color, hair: Color, graphic: bool) -> void:
	_mark = 2.0
	# The mouth: level, a touch wide, the lower lip just catching the light.
	_blob(on.call(0.0, 1.588, 0.0), Vector3(0.025, 0.0042, 0.0042), HEAD, lip.darkened(0.62), 2.0, {}, 10, 3)
	_blob(on.call(0.0, 1.5805, 0.0012), Vector3(0.016, 0.0048, 0.0048), HEAD, lip, 2.0, {}, 10, 3)
	_mark = 0.0
	for s: float in [-1.0, 1.0]:
		var ex := 0.043 * s
		var ey := 1.672
		_mark = 2.0
		if graphic:
			# One dark shape for the eye, and a spark of light.
			_blob(on.call(ex, ey - 0.002, 0.0015), Vector3(0.017, 0.0115, 0.006), HEAD, iris.darkened(0.8), 2.3, {}, 14, 4)
			_blob(on.call(ex - 0.005 * s, ey + 0.0, -0.0035), Vector3(0.003, 0.003, 0.0025), HEAD, Color(0.95, 0.95, 0.92), 2.0, {}, 6, 3)
		else:
			_blob(on.call(ex, ey - 0.001, 0.0025), Vector3(0.021, 0.0135, 0.006), HEAD, Color(0.93, 0.92, 0.88), 2.0, {}, 14, 4)
			_blob(on.call(ex + 0.001 * s, ey - 0.0025, 0.0), Vector3(0.0118, 0.0122, 0.0045), HEAD, iris.darkened(0.35), 2.0, {}, 12, 4)
			_blob(on.call(ex + 0.001 * s, ey - 0.0025, -0.0016), Vector3(0.006, 0.0064, 0.0032), HEAD, Color(0.025, 0.025, 0.03), 2.0, {}, 10, 3)
			_blob(on.call(ex - 0.004 * s, ey + 0.0, -0.0035), Vector3(0.0026, 0.0026, 0.0024), HEAD, Color(1, 1, 1), 2.0, {}, 6, 3)
		_mark = 0.0
		# The heavy lid, down over the top third of the eye, and a strong
		# lash line along its edge: what carries the look.
		_blob(on.call(ex, ey + 0.0098, -0.0002), Vector3(0.0235, 0.0076, 0.0068), HEAD, skin.darkened(0.04), 2.2, {}, 12, 4)
		_mark = 2.0
		_blob(on.call(ex, ey + 0.0026, -0.0008), Vector3(0.0235, 0.0036, 0.0066), HEAD, lash, 2.0, {}, 12, 3)
		_mark = 0.0
		# Brows: straight, level, low, heavy.
		_blob(on.call(0.044 * s, ey + 0.0235, -0.0005), Vector3(0.027, 0.0068, 0.0072), HEAD, hair.darkened(0.45), 3.0, {}, 12, 3)
