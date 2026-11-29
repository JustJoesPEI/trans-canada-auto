extends RefCounted
## Style lab (preview only): cars drawn a new way.
##
## Instead of a lower body with a frame of thin pillars and big glass hung
## on top, each car is ONE soft shell lofted nose to tail: every cross
## section is a rounded box for the body that grows a cabin out of its
## shoulders where the cabin is, so the windscreen, roof and back glass
## are the same skin as the bonnet and boot. Glass is a share of that skin
## (flush, dark, with a painted sky in it), so the pillars and frames are
## simply the paint that's left: thick, round and solid. Big wheels pushed
## to the corners under flared arches, chunky lamps and bumpers, a short
## soft nose. Satin paint, darker toward the sills, the sky drawn in it as
## a soft horizon rather than a mirror.
##
## Built with MeshKit and ModelLod.finish_kits like the game's cars: one
## indexed surface per material, automatic LODs, the interior a mesh of
## its own (near only), wheels shared.

## Models. z runs nose (-) to tail (+); w: half widths along the length;
## deck: the top of the body (bonnet, belt, boot) along the length; cab:
## windscreen foot za, windscreen top zb, roof end zc, back glass foot zd,
## roof height, roof half width, B-pillar (and D-pillar on a wagon).
const MODELS := {
	"sedan": {
		"name": "Hanaka Civique", "colours": ["#2f6d68", "#b8bbb8", "#7d2a2a", "#e8e4da"],
		"front": -2.32, "rear": 2.32, "fa": -1.42, "ra": 1.42, "R": 0.355, "tw": 0.25, "yb": 0.27,
		"w": [[-2.32, 0.8], [-1.9, 0.89], [-1.0, 0.915], [1.0, 0.915], [1.9, 0.89], [2.32, 0.82]],
		"deck": [[-2.32, 0.64], [-1.7, 0.8], [-0.9, 0.9], [0.0, 0.95], [1.3, 0.96], [1.9, 0.95], [2.32, 0.84]],
		"cab": {"za": -0.86, "zb": -0.14, "zc": 0.8, "zd": 1.45, "roof": 1.5, "wt": 0.68, "b": 0.36},
		"seat": [-0.38, 0.5, 0.2], "lamps": "wide", "bumper": "body", "rims": "alloy", "flares": "body",
	},
	"compact": {
		"name": "Pony Puddle", "colours": ["#d9a43a", "#4c7fa8", "#c9473c", "#ece8dc"],
		"front": -1.96, "rear": 1.96, "fa": -1.28, "ra": 1.27, "R": 0.335, "tw": 0.23, "yb": 0.27,
		"w": [[-1.96, 0.76], [-1.6, 0.85], [0.0, 0.875], [1.6, 0.86], [1.96, 0.8]],
		"deck": [[-1.96, 0.66], [-1.4, 0.8], [-0.7, 0.9], [0.5, 0.95], [1.6, 0.96], [1.96, 0.9]],
		"cab": {"za": -0.74, "zb": -0.08, "zc": 1.36, "zd": 1.84, "roof": 1.56, "wt": 0.66, "b": 0.42},
		"seat": [-0.37, 0.52, 0.22], "lamps": "round", "bumper": "dark", "rims": "steel", "flares": "dark",
	},
	"wagon": {
		"name": "Jaunt Wagon", "colours": ["#e3ddd0", "#5a6b47", "#3c4e6b", "#8c3b2e"],
		"front": -2.42, "rear": 2.42, "fa": -1.48, "ra": 1.5, "R": 0.36, "tw": 0.25, "yb": 0.28,
		"w": [[-2.42, 0.8], [-1.95, 0.9], [-1.0, 0.925], [1.8, 0.925], [2.25, 0.9], [2.42, 0.86]],
		"deck": [[-2.42, 0.66], [-1.7, 0.82], [-0.9, 0.93], [0.0, 0.97], [1.9, 0.99], [2.42, 0.93]],
		"cab": {"za": -0.88, "zb": -0.14, "zc": 2.1, "zd": 2.36, "roof": 1.6, "wt": 0.7, "b": 0.36, "d": 1.45},
		"seat": [-0.38, 0.52, 0.2], "lamps": "wide", "bumper": "dark", "rims": "alloy", "flares": "body", "rails": true,
	},
	"pickup": {
		"name": "Fjord Halfton", "colours": ["#3f5f4b", "#8a2f26", "#2b3550", "#d7cfbd"],
		"front": -2.66, "rear": 2.66, "fa": -1.62, "ra": 1.56, "R": 0.42, "tw": 0.28, "yb": 0.42,
		"w": [[-2.66, 0.86], [-2.3, 0.95], [2.5, 0.96], [2.66, 0.94]],
		"deck": [[-2.66, 0.98], [-2.2, 1.08], [-0.8, 1.13], [2.66, 1.12]],
		"cab": {"za": -0.76, "zb": -0.3, "zc": 0.36, "zd": 0.44, "roof": 1.95, "wt": 0.76},
		"bed": [0.56, 2.56],
		"seat": [-0.4, 0.8, 0.0], "lamps": "square", "bumper": "chrome", "rims": "steel", "flares": "dark",
	},
	"cruiser": {
		"name": "Charlatown Police", "colours": ["#ffffff"],
		"front": -2.5, "rear": 2.5, "fa": -1.5, "ra": 1.5, "R": 0.36, "tw": 0.26, "yb": 0.28,
		"w": [[-2.5, 0.82], [-2.05, 0.91], [-1.0, 0.935], [1.0, 0.935], [2.05, 0.91], [2.5, 0.84]],
		"deck": [[-2.5, 0.66], [-1.8, 0.82], [-0.9, 0.93], [0.0, 0.97], [1.4, 0.98], [2.05, 0.97], [2.5, 0.86]],
		"cab": {"za": -0.9, "zb": -0.16, "zc": 0.86, "zd": 1.52, "roof": 1.52, "wt": 0.7, "b": 0.36},
		"seat": [-0.39, 0.5, 0.2], "lamps": "wide", "bumper": "dark", "rims": "steel", "flares": "body",
		"police": true,
	},
}

## Round three: what people here actually drive, at real sizes.
const REAL := {
	"sedan_r": {
		"name": "Hanaka Civique", "colours": ["#6b2a2c", "#8e9194", "#2f4a5e", "#e6e3dc"],
		"front": -2.33, "rear": 2.33, "fa": -1.36, "ra": 1.34, "R": 0.315, "tw": 0.215, "yb": 0.2,
		"w": [[-2.33, 0.78], [-1.9, 0.88], [-1.0, 0.9], [1.0, 0.9], [1.9, 0.88], [2.33, 0.8]],
		"deck": [[-2.33, 0.74], [-1.7, 0.8], [-0.9, 0.88], [0.2, 0.92], [1.4, 0.95], [1.95, 0.95], [2.33, 0.86]],
		"cab": {"za": -0.92, "zb": -0.16, "zc": 0.78, "zd": 1.5, "roof": 1.44, "wt": 0.66, "b": 0.33},
		"seat": [-0.38, 0.47, 0.2], "lamps": "wide", "bumper": "body", "rims": "alloy", "flares": "none", "plate": "RCL 902",
	},
	"minivan": {
		"name": "Grand Caravel", "colours": ["#9a9a96", "#5c2a2a", "#2e3e52", "#c9c2b0"],
		"front": -2.55, "rear": 2.55, "fa": -1.52, "ra": 1.55, "R": 0.33, "tw": 0.22, "yb": 0.2,
		"w": [[-2.55, 0.8], [-2.1, 0.94], [2.3, 0.95], [2.55, 0.9]],
		"deck": [[-2.55, 0.8], [-2.0, 0.92], [-1.3, 1.0], [2.55, 1.03]],
		"cab": {"za": -1.45, "zb": -0.55, "zc": 2.38, "zd": 2.53, "roof": 1.74, "wt": 0.8, "b": 0.12, "d": 1.55},
		"seat": [-0.4, 0.6, -0.22], "lamps": "wide", "bumper": "body", "rims": "steel", "flares": "none", "rails": true, "plate": "HKA 118",
	},
	"truck": {
		"name": "Fjord Halfton, lifted", "colours": ["#7a1f1d", "#1d2733", "#e8e6e0", "#3a4a3a"],
		"front": -2.85, "rear": 2.85, "fa": -1.75, "ra": 1.72, "R": 0.44, "tw": 0.3, "yb": 0.52,
		"w": [[-2.85, 0.92], [-2.5, 1.0], [2.7, 1.0], [2.85, 0.98]],
		"deck": [[-2.85, 1.2], [-2.45, 1.32], [-0.95, 1.38], [2.85, 1.37]],
		"cab": {"za": -0.98, "zb": -0.5, "zc": 0.6, "zd": 0.68, "roof": 2.08, "wt": 0.82, "b": 0.06},
		"bed": [0.78, 2.78],
		"seat": [-0.42, 1.02, -0.05], "lamps": "square", "bumper": "chrome", "rims": "steel", "flares": "dark", "plate": "DUMP RUN",
	},
	"hatch": {
		"name": "Pony Puddle", "colours": ["#3d6e8c", "#b7392e", "#d8d2c2", "#4a5a3a"],
		"front": -2.0, "rear": 2.0, "fa": -1.27, "ra": 1.25, "R": 0.3, "tw": 0.2, "yb": 0.18,
		"w": [[-2.0, 0.76], [-1.6, 0.84], [1.6, 0.84], [2.0, 0.8]],
		"deck": [[-2.0, 0.72], [-1.5, 0.8], [-0.8, 0.88], [0.6, 0.93], [1.6, 0.95], [2.0, 0.9]],
		"cab": {"za": -0.82, "zb": -0.12, "zc": 1.42, "zd": 1.92, "roof": 1.47, "wt": 0.64, "b": 0.4},
		"seat": [-0.37, 0.46, 0.22], "lamps": "wide", "bumper": "dark", "rims": "steel", "flares": "none", "plate": "MUD 51",
	},
	"cruiser_r": {
		"name": "Charlatown Police", "colours": ["#f4f4f2"],
		"front": -2.62, "rear": 2.62, "fa": -1.46, "ra": 1.44, "R": 0.33, "tw": 0.225, "yb": 0.21,
		"w": [[-2.62, 0.8], [-2.15, 0.92], [-1.0, 0.94], [1.0, 0.94], [2.15, 0.92], [2.62, 0.84]],
		"deck": [[-2.62, 0.75], [-1.9, 0.84], [-1.0, 0.92], [0.2, 0.96], [1.5, 0.98], [2.1, 0.97], [2.62, 0.88]],
		"cab": {"za": -0.98, "zb": -0.2, "zc": 0.84, "zd": 1.58, "roof": 1.48, "wt": 0.69, "b": 0.36},
		"seat": [-0.39, 0.47, 0.2], "lamps": "wide", "bumper": "dark", "rims": "steel", "flares": "none",
		"livery": "cps", "plate": "CPS 12",
	},
}

const SEAL := Color(0.05, 0.05, 0.055)
const TRIM := Color(0.11, 0.11, 0.12)
const CHROME := Color(0.78, 0.78, 0.76)
const LAMP := Color(0.95, 0.93, 0.86)
const TAIL := Color(0.75, 0.08, 0.06)
const AMBER := Color(0.95, 0.55, 0.12)
const RUBBER := Color(0.07, 0.07, 0.075)

static var _mats := {}
static var _cache := {}
## The style being tried (style_lab.gd sets it): "round" scales how soft
## the body's corners and ends are (1 the round-two shapes, under 0.5 the
## crisp edges of pressed steel).
static var opts := {}

var spec: Dictionary
var cab: Dictionary
var k: Dictionary # name -> MeshKit
var grips: Array = []


static func make(id: String, colour: Color) -> Node3D:
	var key := id + str(opts)
	var meshes: Dictionary
	var b := new()
	b.spec = MODELS[id] if MODELS.has(id) else REAL[id]
	b.cab = b.spec["cab"]
	if _cache.has(key):
		meshes = _cache[key]
	else:
		meshes = b._build()
		_cache[key] = meshes
	var root := Node3D.new()
	root.name = id
	var body := MeshInstance3D.new()
	body.name = "Body"
	body.mesh = meshes["body"]
	# The paint is a material on the paint surface, so every colour shares the mesh.
	body.set_surface_override_material(0, paint_material(colour))
	root.add_child(body)
	var inner := MeshInstance3D.new()
	inner.name = "Interior"
	inner.mesh = meshes["interior"]
	inner.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ModelLod.near_only(inner)
	root.add_child(inner)
	for w: Transform3D in meshes["wheels"]:
		var wi := MeshInstance3D.new()
		wi.mesh = meshes["wheel"]
		wi.transform = w
		root.add_child(wi)
	var seat := Node3D.new()
	seat.name = "Seat"
	var sp: Array = b.spec["seat"]
	seat.position = Vector3(sp[0], sp[1], sp[2])
	root.add_child(seat)
	root.set_meta("grips", meshes["grips"])
	b._lettering(root)
	return root


## Text on the car: plates, and a fleet's lettering. Lettering is where the
## jokes are, so it's real text in the game's own type, not a smudge.
func _lettering(root: Node3D) -> void:
	var font: Font = load("res://branding/fonts/LiberationSans-Bold.ttf")
	var yb: float = spec["yb"]
	var plate := str(spec.get("plate", ""))
	if plate != "":
		var by := yb + 0.1
		for e: Array in [[_face_z(0.2, by) - 0.098, by, PI], [_face_z(0.2, yb + 0.22, false) + 0.098, yb + 0.22, 0.0]]:
			_label(root, font, plate, Vector3(0, float(e[1]), float(e[0])), float(e[2]), 0.075, Color(0.1, 0.16, 0.36))
	if str(spec.get("livery", "")) == "cps":
		var navy := Color(0.08, 0.13, 0.29)
		var dz := lerpf(float(cab["za"]) + 0.12, float(cab["b"]) + 0.05, 0.5)
		var y := _curve(spec["deck"], dz) - 0.24
		for s: float in [-1.0, 1.0]:
			var yaw := PI * 0.5 * s
			var x := s * (_side_x(dz) + 0.014)
			_label(root, font, "POLICE", Vector3(x, y, dz), yaw, 0.15, navy)
			_label(root, font, "CHARLATOWN", Vector3(x, y - 0.115, dz), yaw, 0.052, navy)
			var fz := float(spec["fa"]) + 0.42
			_label(root, font, "12", Vector3(s * (_side_x(fz) + 0.014), _curve(spec["deck"], fz) - 0.16, fz), yaw, 0.11, navy)
			var rz := float(spec["ra"]) + 0.5
			_label(root, font, "911", Vector3(s * (_side_x(rz) + 0.014), _curve(spec["deck"], rz) - 0.17, rz), yaw, 0.08, navy)


func _label(root: Node3D, font: Font, text: String, at: Vector3, yaw: float, height: float, col: Color) -> void:
	var l := Label3D.new()
	l.text = text
	l.font = font
	l.font_size = 96
	l.outline_size = 0
	l.pixel_size = height / 70.0
	l.modulate = col
	l.shaded = true
	l.double_sided = false
	l.alpha_cut = Label3D.ALPHA_CUT_OPAQUE_PREPASS
	l.position = at
	l.rotation.y = yaw
	root.add_child(l)


static func stats(car: Node3D) -> String:
	var tris := 0
	var calls := 0
	for mi: MeshInstance3D in car.find_children("*", "MeshInstance3D", true, false):
		for si in mi.mesh.get_surface_count():
			var arr := mi.mesh.surface_get_arrays(si)
			tris += (arr[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
			calls += 1
	var body: MeshInstance3D = car.get_node("Body")
	var far := 0
	for si in body.mesh.get_surface_count():
		var arr := body.mesh.surface_get_arrays(si)
		far += (arr[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
	return "%d triangles up close, %d draw calls, body %d triangles" % [tris, calls, far]


# --- materials ---------------------------------------------------------------------------

static func paint_material(colour: Color) -> ShaderMaterial:
	var key := "paint/" + colour.to_html()
	if not _mats.has(key):
		var m := ShaderMaterial.new()
		m.shader = load("res://tools/style_lab/folk_paint.gdshader")
		m.set_shader_parameter("paint", colour)
		_mats[key] = m
	return _mats[key]


static func material(kind: String) -> Material:
	if _mats.has(kind):
		return _mats[kind]
	var mat: Material
	match kind:
		"glass":
			var g := ShaderMaterial.new()
			g.shader = load("res://tools/style_lab/folk_glass.gdshader")
			mat = g
		"lamp":
			var l := ShaderMaterial.new()
			l.shader = load("res://tools/style_lab/folk_lamp.gdshader")
			mat = l
		_:
			var m := StandardMaterial3D.new()
			m.vertex_color_use_as_albedo = true
			m.vertex_color_is_srgb = true
			m.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT_WRAP
			match kind:
				"trim":
					m.roughness = 0.62
					m.metallic_specular = 0.4
				"chrome":
					m.metallic = 0.85
					m.roughness = 0.28
				"tyre":
					m.roughness = 0.92
					m.metallic_specular = 0.25
				"inner":
					m.roughness = 0.85
					m.metallic_specular = 0.25
			mat = m
	_mats[kind] = mat
	return mat


# --- building ----------------------------------------------------------------------------

func _kit(name: String) -> MeshKit:
	if not k.has(name):
		var m := MeshKit.new()
		m.use_color = true
		k[name] = m
	return k[name]


func _build() -> Dictionary:
	for n: String in ["paint", "trim", "glass", "lamp", "chrome"]:
		_kit(n)
	_shell()
	_arches()
	_front_and_back()
	_sides()
	if spec.has("bed"):
		_bed()
	if spec.get("rails", false):
		_rails()
	if spec.get("police", false):
		_police()
	if str(spec.get("livery", "")) == "cps":
		_cps()
	var body := ModelLod.finish_kits([[k["paint"], paint_material(Color.WHITE)], [k["trim"], material("trim")],
		[k["glass"], material("glass")], [k["lamp"], material("lamp")], [k["chrome"], material("chrome")]])
	# The interior and the wheel, kits of their own.
	k = {}
	_interior()
	var interior := ModelLod.finish_kits([[_kit("inner"), material("inner")], [_kit("chrome"), material("chrome")]])
	k = {}
	_wheel()
	var wheel := ModelLod.finish_kits([[_kit("tyre"), material("tyre")], [_kit("chrome"), material("chrome")], [_kit("trim"), material("trim")]])
	var xs := []
	var th := _w_at(float(spec["fa"])) - float(spec["tw"]) * 0.5 - 0.035
	for az: float in [float(spec["fa"]), float(spec["ra"])]:
		for s: float in [-1.0, 1.0]:
			var basis := Basis.IDENTITY if s > 0.0 else Basis(Vector3.UP, PI)
			xs.append(Transform3D(basis, Vector3(s * th, float(spec["R"]), az)))
	return {"body": body, "interior": interior, "wheel": wheel, "wheels": xs, "grips": grips}


## A smooth curve through [[z, value], ...] that never overshoots.
static func _curve(pts: Array, z: float) -> float:
	var n := pts.size()
	if z <= float(pts[0][0]):
		return float(pts[0][1])
	for i in range(n - 1):
		var z0 := float(pts[i][0])
		var z1 := float(pts[i + 1][0])
		if z > z1:
			continue
		var t := (z - z0) / maxf(0.0001, z1 - z0)
		var p0 := float(pts[maxi(i - 1, 0)][1])
		var p1 := float(pts[i][1])
		var p2 := float(pts[i + 1][1])
		var p3 := float(pts[mini(i + 2, n - 1)][1])
		var v := 0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t * t + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t * t * t)
		return clampf(v, minf(p1, p2), maxf(p1, p2))
	return float(pts[n - 1][1])


static func rnd_of() -> float:
	return float(opts.get("round", 1.0))


func _w_at(z: float) -> float:
	return _curve(spec["w"], z)


## The roof's height over the deck at z (0 outside the cabin): up the
## windscreen, along the roof, down the back glass, each eased.
func _cabin_h(z: float) -> float:
	var za: float = cab["za"]
	var zb: float = cab["zb"]
	var zc: float = cab["zc"]
	var zd: float = cab["zd"]
	if z <= za or z >= zd:
		return 0.0
	var top := float(cab["roof"]) - _curve(spec["deck"], z)
	if z < zb:
		var t := (z - za) / (zb - za)
		return top * (sin(t * PI * 0.5) * 0.25 + t * 0.75)
	if z > zc:
		var t := (zd - z) / maxf(0.001, zd - zc)
		return top * (sin(t * PI * 0.5) * 0.25 + t * 0.75)
	return top


## The arch's height at z: the body's bottom lifts round each wheel.
func _arch_y(z: float) -> float:
	var R: float = spec["R"]
	var ra := R + 0.075
	var y := 0.0
	for az: float in [float(spec["fa"]), float(spec["ra"])]:
		var dz := z - az
		if absf(dz) < ra:
			y = maxf(y, R + sqrt(ra * ra - dz * dz))
	return y


## Rounds the nose and tail: how much of the full section is left at z.
func _end_round(z: float) -> float:
	var e := minf(z - float(spec["front"]), float(spec["rear"]) - z)
	var r := maxf(0.07, 0.16 * float(opts.get("round", 1.0)))
	if e >= r:
		return 1.0
	var t := clampf(e / r, 0.0, 1.0)
	return sqrt(maxf(0.0, 1.0 - (1.0 - t) * (1.0 - t)))


## Half a cross-section at z: points from the middle of the underside,
## round the side, the shoulder, up the cabin and over the roof to the
## middle, with a tag for each point: what it is (for the glass).
func _section(z: float) -> Array:
	var w := _w_at(z)
	var yb: float = spec["yb"]
	var yd := _curve(spec["deck"], z)
	var er := _end_round(z)
	var arch := _arch_y(z)
	var bottom := maxf(yb, minf(arch, yd - 0.16))
	# Ends: pull in to a rounded nose and tail.
	var mid := (bottom + yd) * 0.5
	w *= lerpf(0.62, 1.0, er)
	# Soft shapes round the ends top and bottom too; crisp ones keep a
	# real car's upright nose and tail and only round the corners.
	var squeeze := clampf((rnd_of() - 0.3) / 0.7, 0.0, 1.0)
	bottom = lerpf(lerpf(bottom + 0.03, mid - 0.02, squeeze), bottom, er)
	yd = lerpf(lerpf(yd - 0.035, mid + 0.06, squeeze), yd, er)
	var h := _cabin_h(z)
	var hf := clampf(h / 0.22, 0.0, 1.0)
	var rnd := float(opts.get("round", 1.0))
	var rb := minf(0.07 * rnd, (yd - bottom) * 0.3)
	var rs := minf(0.11 * rnd, (yd - bottom) * 0.4)
	var pts := []
	var tags := []
	var add := func(p: Vector2, tag: String) -> void:
		pts.append(p)
		tags.append(tag)
	add.call(Vector2(0.0, bottom), "under")
	add.call(Vector2(w * 0.55, bottom), "under")
	for i in 3: # bottom corner
		var a := -PI * 0.5 + PI * 0.5 * float(i) / 2.0
		add.call(Vector2(w - rb + cos(a) * rb, bottom + rb + sin(a) * rb), "side")
	add.call(Vector2(w + 0.012 * er * float(opts.get("round", 1.0)), lerpf(bottom + rb, yd - rs, 0.5)), "side")
	for i in 4: # shoulder
		var a := PI * 0.5 * float(i) / 3.0
		add.call(Vector2(w - rs + cos(a) * rs, yd - rs + sin(a) * rs), "shoulder")
	# The deck in from the shoulder (bonnet, boot), or the cabin.
	var wc := w - rs - 0.03
	var wt := minf(float(cab["wt"]), wc - 0.04) * lerpf(0.9, 1.0, hf)
	var roof := yd + h
	var rr := 0.11 * rnd
	var crown := 0.03 * lerpf(0.6, 1.0, rnd)
	# Cabin points, then where they'd be on a bare deck; blend by height.
	var cabin := [
		[Vector2(wc, yd), "belt"],
		[Vector2(lerpf(wc, wt, 0.1), yd + 0.07), "frame_low"],
		[Vector2(lerpf(wc, wt, 0.82), roof - rr - 0.03), "frame_high"],
		[Vector2(wt, roof - rr), "roof_edge"],
		[Vector2(wt - rr * 0.3, roof - rr * 0.3), "roof_edge"],
		[Vector2(wt - rr, roof), "roof_edge"],
		[Vector2(wt - 0.17, roof + crown * 0.4), "roof_side"],
		[Vector2((wt - 0.17) * 0.5, roof + crown * 0.85), "roof"],
		[Vector2(0.0, roof + crown), "roof"],
	]
	var n := cabin.size()
	for i in n:
		var f := float(i) / float(n - 1)
		var x := wc * (1.0 - f)
		var deck := Vector2(x, yd + 0.025 * (1.0 - pow(x / maxf(wc, 0.01), 2.0)))
		var c: Vector2 = cabin[i][0]
		add.call(deck.lerp(c, hf), cabin[i][1] if hf > 0.0 else "deck")
	return [pts, tags, hf]


## The ring of z values: every few centimetres, closer at the ends, and on
## every edge the glass needs.
func _zs() -> Array:
	var z0: float = spec["front"]
	var z1: float = spec["rear"]
	var zs := []
	var z := z0
	while z < z1:
		zs.append(z)
		var e := minf(z - z0, z1 - z)
		z += 0.025 if e < 0.16 else 0.075
	zs.append(z1)
	var keys := [cab["za"], cab["zb"], cab["zc"], cab["zd"]]
	for key: float in _glass_edges():
		keys.append(key)
	for kz: float in keys:
		zs.append(kz)
	zs.sort()
	var out := []
	for v: float in zs:
		if out.is_empty() or v - float(out[-1]) > 0.008:
			out.append(v)
	return out


## z edges of the side windows and pillars.
func _glass_edges() -> Array:
	var e := []
	var za: float = cab["za"]
	var zd: float = cab["zd"]
	e.append(za + 0.08) # windscreen glass starts
	e.append(float(cab["zb"]) - 0.06)
	e.append(float(cab["zc"]) + 0.07)
	e.append(zd - 0.06)
	e.append(_side_from())
	e.append(_side_to())
	for key: String in ["b", "d"]:
		if cab.has(key):
			e.append(float(cab[key]) - 0.07)
			e.append(float(cab[key]) + 0.07)
	return e


func _side_from() -> float:
	return float(cab["za"]) + 0.3


func _side_to() -> float:
	var zc: float = cab["zc"]
	var zd: float = cab["zd"]
	if zd - zc < 0.2:
		return zc - 0.12 # an upright back: a thick pillar
	return zc + (zd - zc) * 0.15


## Which kit a quad of the shell goes in.
func _part(z0: float, z1: float, tag: String, tag2: String, hf: float) -> String:
	var zm := (z0 + z1) * 0.5
	var za: float = cab["za"]
	var zb: float = cab["zb"]
	var zc: float = cab["zc"]
	var zd: float = cab["zd"]
	if hf < 0.6:
		if spec.has("bed") and tag in ["deck", "roof", "roof_side", "roof_edge", "belt", "frame_low", "frame_high"] and tag2 != "shoulder":
			var bed: Array = spec["bed"]
			if zm > float(bed[0]) and zm < float(bed[1]) and tag != "belt":
				return "trim"
		return "paint"
	var mid_roof := tag in ["roof"] and tag2 in ["roof", "roof_side"]
	if mid_roof or (tag == "roof_side" and tag2 == "roof"):
		if zm > za + 0.08 and zm < zb - 0.06:
			return "glass"
		if zm > zc + 0.07 and zm < zd - 0.06:
			return "glass"
		return "paint"
	if tag == "frame_low" and tag2 == "frame_high":
		if zm > _side_from() and zm < _side_to():
			for key: String in ["b", "d"]:
				if cab.has(key) and absf(zm - float(cab[key])) < 0.07:
					return "paint"
			return "glass"
	return "paint"


func _shell() -> void:
	var zs := _zs()
	var grid := [] # rings of full sections (left half mirrored)
	var tagss := []
	var hfs := []
	for z: float in zs:
		var sec := _section(z)
		var half: Array = sec[0]
		var tags: Array = sec[1]
		var ring := []
		var rt := []
		# Right half (x > 0), from the underside middle to the roof middle,
		# then the left half back down.
		for i in half.size():
			var p: Vector2 = half[i]
			ring.append(Vector3(p.x, p.y, z))
			rt.append(tags[i])
		for i in range(half.size() - 2, 0, -1):
			var p: Vector2 = half[i]
			ring.append(Vector3(-p.x, p.y, z))
			rt.append(tags[i])
		grid.append(ring)
		tagss.append(rt)
		hfs.append(sec[2])
	var nr := grid.size()
	var np: int = (grid[0] as Array).size()
	# Smooth normals from the grid.
	var normals := []
	for r in nr:
		var nrow := []
		for i in np:
			var a: Vector3 = grid[mini(r + 1, nr - 1)][i] - grid[maxi(r - 1, 0)][i]
			var b: Vector3 = grid[r][(i + 1) % np] - grid[r][(i - 1 + np) % np]
			var n := b.cross(a)
			var p: Vector3 = grid[r][i]
			# Outward from the nearest point on a line down the middle.
			var cz := clampf(p.z, float(spec["front"]) + 0.9, float(spec["rear"]) - 0.9)
			var out := p - Vector3(0.0, 0.75, cz)
			if n.dot(out) < 0.0:
				n = -n
			if n.length() < 0.00001:
				n = out
			nrow.append(n.normalized())
		normals.append(nrow)
	for r in nr - 1:
		for i in np:
			var j := (i + 1) % np
			var a: Vector3 = grid[r][i]
			var b: Vector3 = grid[r + 1][i]
			var c: Vector3 = grid[r + 1][j]
			var d: Vector3 = grid[r][j]
			var ta: String = tagss[r][i]
			var tb: String = tagss[r][j]
			var hf := minf(float(hfs[r]), float(hfs[r + 1]))
			# Order the tags up the side, so a quad is named by its lower edge.
			var lower := ta
			var upper := tb
			if a.y > d.y + 0.0001 or (absf(a.y - d.y) < 0.0001 and absf(a.x) < absf(d.x)):
				lower = tb
				upper = ta
			var part := _part(a.z, b.z, lower, upper, hf)
			var kit: MeshKit = k[part]
			kit.color = Color.WHITE if part != "trim" else Color(0.16, 0.14, 0.12)
			if part == "paint" and str(spec.get("livery", "")) == "cps":
				# Black cladding along the bottom, as on the city's cruisers.
				var my := (a.y + b.y + c.y + d.y) * 0.25
				var line := lerpf(float(spec["yb"]), _curve(spec["deck"], a.z), 0.3)
				if my < line or lower == "under":
					kit.color = Color(0.06, 0.06, 0.065)
			if part == "paint" and spec.get("police", false):
				# Black and white: white doors and roof, black ends.
				var zm := (a.z + b.z) * 0.5
				var door := zm > float(cab["za"]) + 0.12 and zm < minf(float(spec["ra"]) - float(spec["R"]) - 0.1, float(cab["zd"]) - 0.05)
				var on_cabin := hf > 0.5 and lower not in ["under", "side", "shoulder"]
				kit.color = Color.WHITE if (door and lower != "under") or on_cabin else Color(0.05, 0.05, 0.055)
			var face := (normals[r][i] as Vector3) + (normals[r + 1][j] as Vector3)
			kit.quad_smooth(a, b, c, d, normals[r][i], normals[r + 1][i], normals[r + 1][j], normals[r][j], face)
	# Close the nose and the tail.
	for end in [0, nr - 1]:
		var ring: Array = grid[end]
		var c := Vector3.ZERO
		for p: Vector3 in ring:
			c += p
		c /= float(ring.size())
		var out := Vector3(0, 0, -1) if end == 0 else Vector3(0, 0, 1)
		var kit: MeshKit = k["paint"]
		kit.color = Color.WHITE
		for i in np:
			kit.tri_full(c, ring[i], ring[(i + 1) % np], out, out, normals[end][i], normals[end][(i + 1) % np],
				Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO)


# --- small parts -------------------------------------------------------------------------

## A rounded box (superellipsoid): centre, half sizes, squareness (2 an
## ellipsoid, higher boxier), into `kit` in `col`, turned by `basis`.
func _pill(kit: MeshKit, c: Vector3, half: Vector3, col: Color, sq := 4.0, basis := Basis.IDENTITY, segs := 12, rings := 6) -> void:
	var e := 2.0 / sq
	var pts := []
	var nrm := []
	for j in rings + 1:
		var v := -PI * 0.5 + PI * float(j) / float(rings)
		var cv := cos(v)
		var sv := sin(v)
		var row := []
		var nrow := []
		for i in segs:
			var u := TAU * float(i) / float(segs)
			var cu := cos(u)
			var su := sin(u)
			var p := Vector3(signf(cv * cu) * pow(absf(cv), e) * pow(absf(cu), e) * half.x,
				signf(sv) * pow(absf(sv), e) * half.y,
				signf(cv * su) * pow(absf(cv), e) * pow(absf(su), e) * half.z)
			# Normal of a superellipsoid.
			var n := Vector3(signf(cv * cu) * pow(absf(cv), 2.0 - e) * pow(absf(cu), 2.0 - e) / maxf(half.x, 0.0001),
				signf(sv) * pow(absf(sv), 2.0 - e) / maxf(half.y, 0.0001),
				signf(cv * su) * pow(absf(cv), 2.0 - e) * pow(absf(su), 2.0 - e) / maxf(half.z, 0.0001))
			if n.length() < 0.0001:
				n = Vector3(0, signf(sv), 0)
			row.append(c + basis * p)
			nrow.append((basis * n).normalized())
		pts.append(row)
		nrm.append(nrow)
	kit.color = col
	for j in rings:
		for i in segs:
			var i2 := (i + 1) % segs
			var a: Vector3 = pts[j][i]
			var b: Vector3 = pts[j][i2]
			var cc: Vector3 = pts[j + 1][i2]
			var d: Vector3 = pts[j + 1][i]
			var face: Vector3 = (nrm[j][i] as Vector3) + (nrm[j + 1][i2] as Vector3)
			if j == 0:
				kit.tri_full(a, cc, d, face, nrm[j][i], nrm[j + 1][i2], nrm[j + 1][i], Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO)
			elif j == rings - 1:
				kit.tri_full(a, b, cc, face, nrm[j][i], nrm[j][i2], nrm[j + 1][i2], Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO)
			else:
				kit.quad_smooth(a, b, cc, d, nrm[j][i], nrm[j][i2], nrm[j + 1][i2], nrm[j + 1][i], face)


## The surface of the body's side at (z, y), for things that sit on it.
func _side_x(z: float) -> float:
	return _w_at(z) * lerpf(0.62, 1.0, _end_round(z)) + 0.01


## How far in from the nose (or tail) the body's face is at (x, y): the
## first section, coming in from that end, that reaches out to x at height y.
func _face_z(x: float, y: float, front := true) -> float:
	var z0: float = spec["front"] if front else spec["rear"]
	var dir := 1.0 if front else -1.0
	for i in 40:
		var z := z0 + dir * 0.006 * i
		var sec := _section(z)
		var half: Array = sec[0]
		var bottom: float = (half[0] as Vector2).y
		var top: float = (half[half.size() - 1] as Vector2).y
		if y < bottom or y > top:
			continue
		var reach := 0.0
		for j in half.size() - 1:
			var a: Vector2 = half[j]
			var b: Vector2 = half[j + 1]
			if (y - a.y) * (y - b.y) <= 0.0 and absf(b.y - a.y) > 0.0001:
				reach = maxf(reach, lerpf(a.x, b.x, (y - a.y) / (b.y - a.y)))
		if reach >= absf(x):
			return z
	return z0 + dir * 0.24


## A tube along a path (a flared arch lip): `r` across, `out` the side it
## bulges toward.
func _tube(kit: MeshKit, path: Array, r_out: float, r_up: float, out: Vector3, col: Color) -> void:
	var n := 8
	var rings := []
	var nrms := []
	for i in path.size():
		var p: Vector3 = path[i]
		var t: Vector3 = ((path[mini(i + 1, path.size() - 1)] as Vector3) - (path[maxi(i - 1, 0)] as Vector3)).normalized()
		var side := out.normalized()
		var up := t.cross(side).normalized()
		var ring := []
		var nr := []
		for j in n + 1:
			var a := -PI * 0.5 + PI * float(j) / n # half round, outward
			var dirv := side * cos(a) + up * sin(a)
			ring.append(p + side * cos(a) * r_out + up * sin(a) * r_up)
			nr.append(dirv.normalized())
		rings.append(ring)
		nrms.append(nr)
	kit.color = col
	for i in rings.size() - 1:
		for j in n:
			var face: Vector3 = nrms[i][j] + nrms[i + 1][j + 1]
			kit.quad_smooth(rings[i][j], rings[i + 1][j], rings[i + 1][j + 1], rings[i][j + 1], nrms[i][j], nrms[i + 1][j], nrms[i + 1][j + 1], nrms[i][j + 1], face)


func _arches() -> void:
	var R: float = spec["R"]
	var ra := R + 0.075
	var dark := str(spec.get("flares", "body")) == "dark"
	var lips := str(spec.get("flares", "body")) != "none"
	for az: float in [float(spec["fa"]), float(spec["ra"])]:
		for s: float in [-1.0, 1.0]:
			# A flared lip round the arch: a tube on the side, half round.
			var path := []
			var n := 20
			for i in n + 1:
				var a := PI * float(i) / float(n)
				var z := az - cos(a) * (ra + 0.015)
				var y := R + sin(a) * (ra + 0.015)
				if y < float(spec["yb"]) + 0.01:
					continue
				path.append(Vector3(s * (_side_x(z) - 0.012), y, z))
			var kit: MeshKit = k["trim"] if dark else k["paint"]
			var col := Color(0.13, 0.13, 0.14) if dark else Color.WHITE
			if lips:
				_tube(kit, path, 0.03 if dark else 0.022, 0.042 if dark else 0.034, Vector3(s, 0, 0), col)
			# A dark liner inside the arch, so the body doesn't look hollow.
			var liner: MeshKit = k["trim"]
			liner.color = Color(0.05, 0.05, 0.055)
			var x0 := s * (_side_x(az) - 0.32)
			var x1 := s * (_side_x(az) - 0.01)
			for i in n:
				var a0 := PI * float(i) / float(n)
				var a1 := PI * float(i + 1) / float(n)
				var p0 := Vector3(0, R + sin(a0) * ra, az - cos(a0) * ra)
				var p1 := Vector3(0, R + sin(a1) * ra, az - cos(a1) * ra)
				var nn := Vector3(0, -sin((a0 + a1) * 0.5), cos((a0 + a1) * 0.5))
				liner.quad(Vector3(x0, p0.y, p0.z), Vector3(x1, p0.y, p0.z), Vector3(x1, p1.y, p1.z), Vector3(x0, p1.y, p1.z), nn)


func _front_and_back() -> void:
	var zf: float = spec["front"]
	var zr: float = spec["rear"]
	var w := _w_at(zf + 0.3)
	var ydf := _curve(spec["deck"], zf)
	var ydr := _curve(spec["deck"], zr)
	var yb: float = spec["yb"]
	var bumper := str(spec.get("bumper", "body"))
	var bkit: MeshKit = k["paint"] if bumper == "body" else (k["chrome"] if bumper == "chrome" else k["trim"])
	var bcol := Color.WHITE if bumper == "body" else (CHROME if bumper == "chrome" else Color(0.16, 0.16, 0.17))
	var by := yb + 0.1
	var tall := ydf - yb
	# Bumpers: one soft bar wrapped round each end.
	_pill(bkit, Vector3(0, by, _face_z(w * 0.7, by) + 0.02), Vector3(w * 0.96, 0.075, 0.1), bcol, 4.0, Basis.IDENTITY, 16, 6)
	_pill(bkit, Vector3(0, yb + 0.12, _face_z(w * 0.7, yb + 0.12, false) - 0.02), Vector3(_w_at(zr - 0.3) * 0.96, 0.08, 0.1), bcol, 4.0, Basis.IDENTITY, 16, 6)
	# The grille: a dark rounded opening with two bars.
	var gy := lerpf(yb, ydf, 0.62)
	var gz := _face_z(w * 0.3, gy)
	_pill(k["trim"], Vector3(0, gy, gz), Vector3(w * 0.42, tall * 0.2, 0.03), Color(0.05, 0.05, 0.055), 5.0, Basis.IDENTITY, 14, 4)
	for i in 2:
		_pill(bkit if bumper != "body" else k["chrome"], Vector3(0, gy - tall * 0.07 + tall * 0.14 * i, gz - 0.02), Vector3(w * 0.4, 0.012, 0.012), CHROME if bumper != "dark" else Color(0.2, 0.2, 0.21), 3.0, Basis.IDENTITY, 8, 3)
	# Headlamps.
	var lx := w * 0.62
	var ly := gy + tall * 0.02
	var lz := _face_z(lx + 0.08, ly) + 0.01
	var tz := _face_z(_w_at(zr - 0.3) * 0.7 + 0.1, lerpf(yb, ydr, 0.62), false) - 0.01
	var fbz := _face_z(w * 0.8, by) - 0.01
	var rbz := _face_z(w * 0.8, yb + 0.12, false) + 0.01
	for s: float in [-1.0, 1.0]:
		match str(spec.get("lamps", "wide")):
			"round":
				_pill(k["trim"], Vector3(s * lx, ly, lz + 0.005), Vector3(0.105, 0.105, 0.05), Color(0.1, 0.1, 0.11), 2.0, Basis.IDENTITY, 16, 6)
				_pill(k["lamp"], Vector3(s * lx, ly, lz - 0.02), Vector3(0.085, 0.085, 0.04), LAMP, 2.0, Basis.IDENTITY, 16, 6)
			"square":
				_pill(k["chrome"], Vector3(s * lx, ly, lz + 0.005), Vector3(0.15, 0.09, 0.04), CHROME, 5.0, Basis.IDENTITY, 14, 5)
				_pill(k["lamp"], Vector3(s * lx, ly, lz - 0.015), Vector3(0.125, 0.07, 0.035), LAMP, 5.0, Basis.IDENTITY, 14, 5)
			_:
				_pill(k["trim"], Vector3(s * lx, ly, lz + 0.01), Vector3(0.18, 0.07, 0.045), Color(0.1, 0.1, 0.11), 5.0, Basis.IDENTITY, 14, 5)
				_pill(k["lamp"], Vector3(s * lx, ly, lz - 0.012), Vector3(0.16, 0.055, 0.035), LAMP, 5.0, Basis.IDENTITY, 14, 5)
		_pill(k["lamp"], Vector3(s * (w * 0.86), by + 0.02, fbz), Vector3(0.05, 0.026, 0.1), AMBER, 4.0, Basis.IDENTITY, 10, 4)
		# Tail lamps.
		var ty := lerpf(yb, ydr, 0.62)
		_pill(k["lamp"], Vector3(s * _w_at(zr - 0.3) * 0.7, ty, tz), Vector3(0.17, 0.075, 0.04), TAIL, 5.0, Basis.IDENTITY, 14, 5)
	# Plates.
	for e: Array in [[_face_z(0.2, by) - 0.085, by, 0.0], [_face_z(0.2, yb + 0.22, false) + 0.085, yb + 0.22, 0.0]]:
		_pill(k["lamp"], Vector3(0, float(e[1]), float(e[0])), Vector3(0.17, 0.055, 0.012), Color(0.9, 0.9, 0.86), 6.0, Basis.IDENTITY, 12, 4)


func _sides() -> void:
	var yb: float = spec["yb"]
	var za: float = cab["za"]
	var zd: float = cab["zd"]
	for s: float in [-1.0, 1.0]:
		# Mirrors: a chunky housing on a stalk at the foot of the windscreen.
		var mz := za + 0.32
		var my := _curve(spec["deck"], mz) + 0.13
		var mx := s * (_side_x(mz) - 0.12)
		_pill(k["paint"], Vector3(mx + s * 0.1, my, mz), Vector3(0.085, 0.06, 0.05), Color.WHITE, 3.0, Basis.IDENTITY, 12, 5)
		_pill(k["trim"], Vector3(mx, my - 0.035, mz + 0.02), Vector3(0.06, 0.018, 0.03), TRIM, 3.0, Basis.IDENTITY, 8, 3)
		# Door seams and handles.
		var doors := [za + 0.12]
		if cab.has("b"):
			doors.append(float(cab["b"]) + 0.05)
			if not cab.has("d"):
				doors.append(minf(float(spec["ra"]) - float(spec["R"]) - 0.1, zd - 0.05))
			else:
				doors.append(float(cab["d"]) - 0.02)
		else:
			doors.append(float(cab["zc"]) + 0.02)
		for i in doors.size():
			var dz: float = doors[i]
			var top := _curve(spec["deck"], dz) - 0.03
			var bot := maxf(yb + 0.08, _arch_y(dz) + 0.06)
			if top - bot < 0.1:
				continue
			_pill(k["trim"], Vector3(s * (_side_x(dz) + 0.004), (top + bot) * 0.5, dz), Vector3(0.004, (top - bot) * 0.5, 0.006), SEAL, 2.5, Basis.IDENTITY, 6, 3)
			if i < doors.size() - 1:
				var hz: float = float(doors[i + 1]) - 0.2
				var hy := _curve(spec["deck"], hz) - 0.1
				_pill(k["trim"], Vector3(s * (_side_x(hz) + 0.01), hy, hz), Vector3(0.014, 0.017, 0.075), Color(0.15, 0.15, 0.16), 4.0, Basis.IDENTITY, 10, 4)
		# A rubbing strip along the door, in trim.
		var z0 := za + 0.15
		var z1 := zd - 0.1 if not spec.has("bed") else float(cab["zc"])
		var sy := lerpf(yb, _curve(spec["deck"], 0.0), 0.42)
		var path := []
		var steps := 10
		for i in steps + 1:
			var z := lerpf(z0, z1, float(i) / steps)
			if _arch_y(z) > sy - 0.04:
				continue
			path.append(Vector3(s * (_side_x(z) + 0.012), sy, z))
		if path.size() > 1:
			var a: Vector3 = path[0]
			var b: Vector3 = path[-1]
			_pill(k["trim"], (a + b) * 0.5, Vector3(0.012, 0.022, (b.z - a.z) * 0.5), Color(0.12, 0.12, 0.13), 4.0, Basis.IDENTITY, 10, 4)


func _bed() -> void:
	var bed: Array = spec["bed"]
	var y := _curve(spec["deck"], float(bed[0]))
	# The bed's rim and tailgate seam; the floor is the dark deck.
	for s: float in [-1.0, 1.0]:
		_pill(k["paint"], Vector3(s * (_side_x(1.5) - 0.06), y + 0.025, (float(bed[0]) + float(bed[1])) * 0.5), Vector3(0.055, 0.035, (float(bed[1]) - float(bed[0])) * 0.5), Color.WHITE, 4.0, Basis.IDENTITY, 12, 4)
	_pill(k["trim"], Vector3(0, y - 0.25, float(spec["rear"]) - 0.005), Vector3(0.75, 0.004, 0.006), SEAL, 2.5, Basis.IDENTITY, 6, 3)


func _rails() -> void:
	var roof: float = cab["roof"]
	for s: float in [-1.0, 1.0]:
		_pill(k["trim"], Vector3(s * (float(cab["wt"]) - 0.12), roof + 0.06, (float(cab["zb"]) + float(cab["zc"])) * 0.5),
			Vector3(0.025, 0.022, (float(cab["zc"]) - float(cab["zb"])) * 0.46), TRIM, 4.0, Basis.IDENTITY, 10, 4)


## A cruiser: white doors on black, a light bar, a push bar.
func _police() -> void:
	var roof: float = cab["roof"]
	var zm := (float(cab["zb"]) + float(cab["zc"])) * 0.5 - 0.1
	_pill(k["trim"], Vector3(0, roof + 0.06, zm), Vector3(0.6, 0.035, 0.14), Color(0.08, 0.08, 0.09), 5.0, Basis.IDENTITY, 14, 4)
	for s: float in [-1.0, 1.0]:
		_pill(k["lamp"], Vector3(s * 0.3, roof + 0.115, zm), Vector3(0.27, 0.045, 0.12), Color(0.85, 0.1, 0.08) if s < 0 else Color(0.12, 0.3, 0.95), 5.0, Basis.IDENTITY, 14, 4)
	var zf: float = spec["front"]
	var yb: float = spec["yb"]
	var sy := lerpf(yb, _curve(spec["deck"], 0.0), 0.68)
	for s: float in [-1.0, 1.0]:
		var z0 := float(cab["za"]) + 0.16
		var z1 := minf(float(spec["ra"]) - float(spec["R"]) - 0.12, float(cab["zd"]) - 0.08)
		_pill(k["lamp"], Vector3(s * (_side_x((z0 + z1) * 0.5) + 0.006), sy, (z0 + z1) * 0.5), Vector3(0.006, 0.03, (z1 - z0) * 0.5), Color(0.1, 0.22, 0.6), 4.0, Basis.IDENTITY, 10, 4)
	_pill(k["trim"], Vector3(0, yb + 0.22, _face_z(0.3, yb + 0.22) - 0.06), Vector3(0.42, 0.14, 0.03), Color(0.07, 0.07, 0.075), 6.0, Basis.IDENTITY, 12, 4)


## The city's cruisers: a navy and a blue pinstripe under the windows, a
## clear light bar. (The lettering is text: see make().)
func _cps() -> void:
	var za: float = cab["za"]
	var zd: float = cab["zd"]
	for s: float in [-1.0, 1.0]:
		for st: Array in [[0.055, 0.009, Color(0.08, 0.13, 0.29)], [0.085, 0.006, Color(0.16, 0.39, 0.85)]]:
			var z0 := za + 0.1
			var z1 := zd - 0.12
			var n := 8
			var path := []
			for i in n + 1:
				var z := lerpf(z0, z1, float(i) / n)
				path.append(Vector3(s * (_side_x(z) - 0.004), _curve(spec["deck"], z) - float(st[0]), z))
			for i in n:
				var p0: Vector3 = path[i]
				var p1: Vector3 = path[i + 1]
				_pill(k["lamp"], (p0 + p1) * 0.5, Vector3(0.006, float(st[1]), (p1.z - p0.z) * 0.52), st[2], 4.0, Basis.IDENTITY, 8, 3)
	var roof: float = cab["roof"]
	var zm := (float(cab["zb"]) + float(cab["zc"])) * 0.5 - 0.15
	_pill(k["trim"], Vector3(0, roof + 0.05, zm), Vector3(0.58, 0.03, 0.13), Color(0.1, 0.1, 0.11), 5.0, Basis.IDENTITY, 14, 4)
	_pill(k["lamp"], Vector3(0, roof + 0.1, zm), Vector3(0.56, 0.04, 0.11), Color(0.86, 0.88, 0.9), 6.0, Basis.IDENTITY, 14, 4)
	for s: float in [-1.0, 1.0]:
		_pill(k["lamp"], Vector3(s * 0.36, roof + 0.1, zm), Vector3(0.12, 0.035, 0.09), Color(0.9, 0.15, 0.12) if s < 0 else Color(0.15, 0.35, 0.95), 5.0, Basis.IDENTITY, 10, 3)


# --- interior and wheels -----------------------------------------------------------------

func _interior() -> void:
	var inner := _kit("inner")
	var sp: Array = spec["seat"]
	var sx: float = sp[0]
	var sy: float = sp[1]
	var sz: float = sp[2]
	var col := Color(0.2, 0.19, 0.18)
	var floor_y := sy - 0.24
	for s: float in [-1.0, 1.0]:
		var x := s * absf(sx)
		_pill(inner, Vector3(x, sy - 0.06, sz - 0.05), Vector3(0.24, 0.07, 0.26), col, 4.0, Basis.IDENTITY, 10, 4)
		_pill(inner, Vector3(x, sy + 0.28, sz + 0.24), Vector3(0.23, 0.32, 0.07), col, 4.0, Basis(Vector3.RIGHT, -0.22), 10, 4)
		_pill(inner, Vector3(x, sy + 0.66, sz + 0.3), Vector3(0.13, 0.08, 0.05), col, 3.0, Basis.IDENTITY, 8, 3)
	if float(cab["zc"]) - sz > 0.6:
		_pill(inner, Vector3(0, sy - 0.04, sz + 0.85), Vector3(0.68, 0.08, 0.24), col, 4.0, Basis.IDENTITY, 10, 4)
		_pill(inner, Vector3(0, sy + 0.28, sz + 1.1), Vector3(0.68, 0.3, 0.07), col, 4.0, Basis(Vector3.RIGHT, -0.2), 10, 4)
	# The dash and the floor.
	var dz := float(cab["za"]) + 0.32
	var dy := _curve(spec["deck"], dz)
	_pill(inner, Vector3(0, dy - 0.02, dz), Vector3(0.82, 0.09, 0.16), Color(0.12, 0.12, 0.125), 4.0, Basis.IDENTITY, 14, 4)
	_pill(inner, Vector3(0, floor_y, sz + 0.2), Vector3(0.82, 0.02, 1.1), Color(0.1, 0.1, 0.1), 6.0, Basis.IDENTITY, 8, 3)
	# The steering wheel: a thick rim on a column, raked back.
	var wc := Vector3(sx, sy + 0.34, sz - 0.42)
	var tilt := Basis(Vector3.RIGHT, -0.45)
	var n := 18
	var r := 0.17
	for i in n:
		var a0 := TAU * float(i) / n
		var a1 := TAU * float(i + 1) / n
		var p0 := wc + tilt * Vector3(cos(a0) * r, sin(a0) * r, 0)
		var p1 := wc + tilt * Vector3(cos(a1) * r, sin(a1) * r, 0)
		var t := (p1 - p0).normalized()
		_pill(inner, (p0 + p1) * 0.5, Vector3(0.016, 0.016, (p1 - p0).length() * 0.6), Color(0.06, 0.06, 0.065), 2.0, Basis.looking_at(t, tilt * Vector3.BACK), 6, 3)
	_pill(inner, wc, Vector3(0.05, 0.05, 0.03), Color(0.08, 0.08, 0.085), 3.0, tilt, 8, 3)
	_pill(inner, wc + tilt * Vector3(0, 0, -0.14), Vector3(0.025, 0.025, 0.14), Color(0.08, 0.08, 0.085), 2.0, tilt, 8, 3)
	grips = [wc + tilt * Vector3(-r, 0.02, 0), wc + tilt * Vector3(r, 0.02, 0)]


## One wheel, outside face toward +x: a fat soft tyre, and a rim.
func _wheel() -> void:
	var R: float = spec["R"]
	var hw := float(spec["tw"]) * 0.5
	var tyre := _kit("tyre")
	tyre.color = RUBBER
	var rim_r := R * 0.64
	# Profile round the tyre's section: (x, radius), outside face to inside.
	var prof := []
	var m := 12
	for i in m + 1:
		var a := -PI * 0.5 + PI * float(i) / m # -90 (outside face) .. 90 (inside)
		var e := 2.0 / 3.0
		var cx := signf(sin(a)) * pow(absf(sin(a)), e)
		var cr := pow(absf(cos(a)), e)
		prof.append(Vector2(-cx * hw, lerpf(rim_r, R, cr)))
	var segs := 28
	var rows := []
	var nrows := []
	for i in prof.size():
		var row := []
		var nrow := []
		var p: Vector2 = prof[i]
		var prev: Vector2 = prof[maxi(i - 1, 0)]
		var next: Vector2 = prof[mini(i + 1, prof.size() - 1)]
		var tan2 := next - prev
		var n2 := Vector2(tan2.y, -tan2.x).normalized()
		if n2.y < 0.0 and absf(n2.y) > absf(n2.x):
			n2 = -n2
		for j in segs:
			var t := TAU * float(j) / segs
			row.append(Vector3(p.x, cos(t) * p.y, sin(t) * p.y))
			nrow.append(Vector3(n2.x, cos(t) * n2.y, sin(t) * n2.y).normalized())
		rows.append(row)
		nrows.append(nrow)
	for i in rows.size() - 1:
		for j in segs:
			var j2 := (j + 1) % segs
			var face: Vector3 = (nrows[i][j] as Vector3) + (nrows[i + 1][j] as Vector3)
			tyre.quad_smooth(rows[i][j], rows[i][j2], rows[i + 1][j2], rows[i + 1][j], nrows[i][j], nrows[i][j2], nrows[i + 1][j2], nrows[i + 1][j], face)
	# The rim: a dished face with a lip, spokes or a steel wheel's holes,
	# and a hub cap.
	var chrome := _kit("chrome")
	var trim := _kit("trim")
	var steel := str(spec.get("rims", "alloy")) == "steel"
	var face_x := hw * 0.55
	var rim_col := Color(0.82, 0.82, 0.8) if not steel else Color(0.34, 0.35, 0.36)
	_pill(trim, Vector3(face_x - 0.06, 0, 0), Vector3(0.05, rim_r, rim_r), Color(0.08, 0.08, 0.085), 2.0, Basis.IDENTITY, 20, 4)
	_pill(chrome, Vector3(face_x - 0.005, 0, 0), Vector3(0.012, rim_r * 1.0, rim_r * 1.0), rim_col, 2.0, Basis.IDENTITY, 24, 4)
	if steel:
		_pill(chrome, Vector3(face_x + 0.004, 0, 0), Vector3(0.016, rim_r * 0.82, rim_r * 0.82), rim_col.darkened(0.1), 2.0, Basis.IDENTITY, 20, 4)
		for i in 6:
			var a := TAU * float(i) / 6.0
			_pill(trim, Vector3(face_x + 0.016, cos(a) * rim_r * 0.56, sin(a) * rim_r * 0.56), Vector3(0.006, 0.026, 0.026), Color(0.06, 0.06, 0.065), 2.0, Basis.IDENTITY, 8, 3)
	else:
		_pill(trim, Vector3(face_x - 0.004, 0, 0), Vector3(0.01, rim_r * 0.86, rim_r * 0.86), Color(0.1, 0.1, 0.11), 2.0, Basis.IDENTITY, 20, 3)
		for i in 5:
			var a := TAU * float(i) / 5.0
			var dir := Vector3(0, cos(a), sin(a))
			var b := Basis(Vector3.RIGHT, a)
			_pill(chrome, Vector3(face_x + 0.006, 0, 0) + dir * rim_r * 0.46, Vector3(0.016, rim_r * 0.42, 0.038), rim_col, 4.0, b, 8, 3)
	_pill(chrome, Vector3(face_x + 0.02, 0, 0), Vector3(0.02, rim_r * 0.26, rim_r * 0.26), rim_col.lightened(0.1), 2.5, Basis.IDENTITY, 14, 4)
