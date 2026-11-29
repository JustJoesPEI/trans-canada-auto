extends BodyBuilder
## Preview only (tools/style_preview/style_preview.gd): a person built by
## BodyBuilder, then reshaped for a style direction on the SAME skeleton,
## so seats, doors, the police and the hose would all still pose it.
## Every vertex is moved by the rules of the bones it's weighted to:
##
##   head    scaled about the top of the neck (bigger heads read at a distance)
##   hands   scaled about the wrist
##   feet    scaled about the ankle, the soles kept on the ground
##   limbs   thicker round the bone (not longer)
##   torso   fuller front to back and at the waist, less at the shoulders
##   eyes    bigger, with the lids and brows moved to suit (in _blob)
##
## `p` holds the style: head, hands, feet, limbs, torso, eyes, brows, nose.

var p: Dictionary


func _init(appearance: Dictionary, height: float, shoulder_build: float, style: Dictionary) -> void:
	super(appearance, height, shoulder_build)
	p = style


static var _mat: ShaderMaterial


func make_mesh() -> ArrayMesh:
	var mesh := super()
	if _mat == null:
		_mat = material().duplicate()
		_mat.shader = load("res://tools/style_preview/person_style.gdshader")
	mesh.surface_set_material(0, _mat)
	return mesh


func _s(key: String) -> float:
	return float(p.get(key, 1.0))


## Where a point goes for one bone's rule.
func _move(q: Vector3, bone: int) -> Vector3:
	match bone:
		HEAD:
			var pivot := Vector3(0.0, 1.535, 0.01) * k
			return pivot + (q - pivot) * _s("head")
		NECK:
			# The neck carries a little of the head's growth, so it doesn't
			# look like a stalk under a bigger head.
			var nk := lerpf(1.0, _s("limbs"), 0.6)
			return Vector3(q.x * nk, q.y, q.z * nk)
		HAND_L, HAND_R:
			# Broader and thicker more than longer: a hand that reads.
			var w := joint(bone)
			var d := (q - w) * _s("hands")
			return w + Vector3(d.x, d.y, d.z * lerpf(1.0, _s("hands"), 0.6))
		FOOT_L, FOOT_R:
			var a := joint(bone)
			var f := _s("feet")
			return Vector3(a.x + (q.x - a.x) * f, q.y * lerpf(1.0, f, 0.5), a.z + (q.z - a.z) * f)
		UPPER_ARM_L, LOWER_ARM_L, UPPER_ARM_R, LOWER_ARM_R, UPPER_LEG_L, LOWER_LEG_L, UPPER_LEG_R, LOWER_LEG_R:
			var a := joint(bone)
			var b := joint(bone + 1)
			var ab := b - a
			var t := clampf((q - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
			var on := a + ab * t
			# Fuller at the top of the limb than at the wrist or ankle.
			var g := lerpf(_s("limbs"), lerpf(1.0, _s("limbs"), 0.85), t)
			return on + (q - on) * g
		HIPS, SPINE, CHEST:
			var y := q.y / k
			var tz := _s("torso")
			# Wider at the waist and hips, the shoulders left where the arms are.
			var tx := lerpf(tz, lerpf(1.0, tz, 0.35), smoothstep(1.2, 1.42, y))
			return Vector3(q.x * tx, q.y, q.z * tz)
	return q


## BodyBuilder._add_vertex, with the point moved for the style and bare
## skin marked in UV2.y (unused by BodyBuilder) for the preview's shader,
## which keeps skin smooth.
func _add_vertex(q: Vector3, col: Color, b0: int, b1: int, w: float, matte := 1.0, print_uv := Color(0, 0, 0, 0), pattern := Color(0, 0, 0, 0)) -> void:
	var skin_col: Color = look.get("skin", Color(0.87, 0.69, 0.57))
	var bare := pattern.r == 0.0 and col.is_equal_approx(skin_col)
	var moved := _move(q, b0)
	if b1 != b0 and w > 0.0:
		moved = moved.lerp(_move(q, b1), w)
	_st.set_color(Color(col.r, col.g, col.b, matte))
	_st.set_uv(Vector2(q.x, q.y))
	_st.set_uv2(Vector2(q.z, 1.0 if bare else 0.0))
	_st.set_custom(0, print_uv)
	_st.set_custom(1, pattern)
	if b0 == b1 or w <= 0.0:
		_st.set_bones(PackedInt32Array([b0, 0, 0, 0]))
		_st.set_weights(PackedFloat32Array([1.0, 0.0, 0.0, 0.0]))
	else:
		_st.set_bones(PackedInt32Array([b0, b1, 0, 0]))
		_st.set_weights(PackedFloat32Array([1.0 - w, w, 0.0, 0.0]))
	_st.add_vertex(moved)
	_verts.append(moved)
	_colors.append(col)
	_pats.append(pattern)
	_matte.append(matte)
	_count += 1


## Bigger eyes (and the lids, irises and pupils with them), brows lifted
## and bolder to match, the nose a touch smaller: a face that reads from
## across the street.
func _blob(center: Vector3, radii: Vector3, bone: int, c: Color, squareness := 2.0, fabric: Dictionary = {}, segs := 0, n := 5) -> void:
	if bone == HEAD and center.z < -0.04 and radii.x < 0.03:
		var ax := absf(center.x)
		var e := _s("eyes")
		if center.y > 1.66 and center.y < 1.681 and ax > 0.015 and ax < 0.05:
			var eye := Vector3(0.032 * signf(center.x), 1.669, center.z)
			var off := center - eye
			center = eye + Vector3(off.x * e, off.y * e, off.z)
			center.z -= (e - 1.0) * 0.003 # out a little, so the bigger ones aren't buried
			radii = Vector3(radii.x * e, radii.y * e, radii.z * lerpf(1.0, e, 0.5))
			segs = 12
			n = maxi(n, 4)
		elif center.y >= 1.681 and center.y < 1.7 and ax > 0.015:
			center.y += (e - 1.0) * 0.009
			center.x *= lerpf(1.0, e, 0.3)
			radii = Vector3(radii.x * lerpf(1.0, e, 0.4), radii.y * _s("brows"), radii.z)
		elif ax < 0.012 and center.y > 1.63 and center.y < 1.67:
			radii *= _s("nose")
	super(center, radii, bone, c, squareness, fabric, segs, n)
