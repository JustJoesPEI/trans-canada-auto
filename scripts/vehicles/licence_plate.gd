class_name LicencePlate
extends RefCounted
## Every vehicle's own licence plate. The builders draw a blank plate and
## note where it is (`plates`); `mesh` makes the lettered faces for a look
## once, shared by every vehicle with it, and each vehicle's number is an
## instance uniform on them: one small draw call for a car up close, no
## mesh of its own, nothing past RANGE.
##
## Numbers are three letters and three figures, as on the Island, made
## with no vowels, so no plate spells anything. A fleet's are its letters
## and the unit's number. Car.plate holds a car's; a car of the player's
## keeps its number in the save (OwnedCars).

const LETTERS := "BCDFGHJKLMNPRSTVWXZ"
const NOT := ["FKN", "FCK", "KKK", "STD", "WTF"]
const CHARS := " 0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ"
const RANGE := 30.0 ## m: a plate is ten pixels wide out here
const FONT := "res://textures/vehicles/plate_font.png"
## The frame round a plate, as the cars' builder draws it.
const FRAME := Vector2(1.07, 1.14)

## Its own, so handing one out doesn't change what anything else rolls.
static var _rng := RandomNumberGenerator.new()
static var _mat: ShaderMaterial


static func random() -> String:
	return _from(_rng)


## The number that goes with an id, the same every time: a vehicle from a
## save made before plates were kept.
static func for_id(id: String) -> String:
	var r := RandomNumberGenerator.new()
	r.seed = hash(id)
	return _from(r)


static func _from(r: RandomNumberGenerator) -> String:
	var s := ""
	while s == "" or s in NOT:
		s = ""
		for i in 3:
			s += LETTERS[r.randi() % LETTERS.length()]
	return "%s %03d" % [s, r.randi_range(1, 999)]


## Eight characters in two ints, as the shader reads them.
static func pack(text: String) -> Vector2i:
	var out := Vector2i.ZERO
	for i in mini(text.length(), 8):
		out[i / 4] |= (maxi(CHARS.find(text[i]), 0) + 1) << ((i % 4) * 6)
	return out


## The lettered faces for plates noted as [centre, facing (+z or -z),
## width, height]: null for none.
static func mesh(plates: Array) -> ArrayMesh:
	if plates.is_empty():
		return null
	var k := MeshKit.new()
	for p: Array in plates:
		var n: Vector3 = p[1]
		var c: Vector3 = (p[0] as Vector3) + n * 0.008
		var u := (Vector3.RIGHT if n.z > 0.0 else Vector3.LEFT) * float(p[2]) * 0.5 * FRAME.x
		var v := Vector3.UP * float(p[3]) * 0.5 * FRAME.y
		k.quad(c - u - v, c + u - v, c + u + v, c - u + v, n, Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0))
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = load("res://shaders/licence_plate.gdshader")
		_mat.set_shader_parameter("font", load(FONT))
	return k.commit_indexed(null, _mat)


## The faces on a vehicle, with its number on them.
static func make(faces: ArrayMesh, text: String) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = "Plate"
	mi.mesh = faces
	mi.set_instance_shader_parameter("number", pack(text))
	ModelLod.near_only(mi, RANGE)
	return mi
