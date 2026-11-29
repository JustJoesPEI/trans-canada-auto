extends RefCounted
## Style lab (preview only): cars built like a good diecast model.
##
## What makes a diecast car worth putting on a shelf: real proportions and
## stance (the wheels fill the arches, the body sits on them), crisp lines
## (a sharp shoulder crease down the side, hard edges where the bonnet
## meets the wings, panel gaps you can see), deep glossy paint, real
## chrome (bumpers, grille, window trim, handles, wheel caps), proper
## wheels with tread and a brake behind the spokes, clear glass with a
## real interior behind it, and printed lettering (plates, badges, fleet
## livery) that's sharp enough to read.
##
## The body is lofted from a cross-section with real car features
## (rocker, door bulge, character line, shoulder, tumblehome, roof rail),
## with hard creases where a pressed panel has an edge. Ends are flat
## faces with rounded corners in plan, so the grille, lamps and bumpers sit
## on them the way they do on a real car. A pickup's bed is open.
##
## Built with MeshKit and ModelLod.finish_kits: one indexed surface per
## material, automatic LODs, the interior and the tyre tread near-only,
## wheels shared.

const MODELS := {
	# The hatch again, placed by hand in Blender (blender/hatch_eg.py): the
	# body, its glass and every part on it come from there; the wheels, the
	# interior and the plate's lettering from here.
	"hatchhand": {
		"name": "Hanaka Civique hatch", "badge": "CIVIQUE", "plate": "MUD 51", "colours": ["#c9cbcc", "#7d1f22", "#2b4a6b", "#2a2b2e"],
		"handmade": "res://tools/style_lab/blender/hatch_eg.json", "wheel_json": "res://tools/style_lab/blender/wheel_eg.json",
		"front": -1.95, "rear": 2.12, "fa": -1.2, "ra": 1.37, "R": 0.3, "tw": 0.195, "yb": 0.17,
		"w": [[-1.95, 0.8], [-1.6, 0.84], [-1.0, 0.845], [1.0, 0.845], [1.8, 0.845], [2.12, 0.83]],
		"deck": [[-1.95, 0.6], [-0.86, 0.77], [0.0, 0.8], [2.12, 0.86]], "line": 0.5, "corner": [0.3, 0.12],
		"cab": {"za": -0.86, "zb": -0.16, "zc": 1.46, "zd": 2.03, "roof": 1.33, "wt": 0.6, "b": 0.47},
		"doors": 2, "seat": [-0.37, 0.42, 0.1], "rims": "hubcap",
	},
	# The Hanaka Civique hatch, after the 1992-95 three-door on Joe's
	# reference: 4.07 m long, 1.70 m wide, 1.34 m tall, a 2.57 m wheelbase.
	# A long flat roof to a raked hatch over a wide back window, tail lamps
	# wrapping the corners, deep body-colour bumpers, a black door strip.
	"hatch": {
		"name": "Hanaka Civique hatch", "badge": "CIVIQUE", "plate": "MUD 51", "colours": ["#c9cbcc", "#7d1f22", "#2b4a6b", "#2a2b2e"],
		"front": -1.95, "rear": 2.12, "fa": -1.2, "ra": 1.37, "R": 0.29, "tw": 0.185, "yb": 0.17,
		"w": [[-1.95, 0.8], [-1.6, 0.84], [-1.0, 0.85], [1.0, 0.85], [1.8, 0.845], [2.12, 0.83]],
		"deck": [[-1.95, 0.62], [-1.6, 0.67], [-1.2, 0.73], [-0.85, 0.78], [0.0, 0.8], [1.0, 0.83], [1.6, 0.85], [1.9, 0.86], [2.12, 0.84]],
		"line": 0.66, "corner": [0.3, 0.12],
		"cab": {"za": -0.85, "zb": -0.15, "zc": 1.5, "zd": 2.04, "roof": 1.33, "wt": 0.62, "b": 0.48, "q": 1.62},
		"doors": 2, "seat": [-0.37, 0.42, 0.1], "lamps": "swept", "grille": "slot", "bumper": "integrated", "rims": "hubcap",
		"moulding": true, "front_plate": false,
		"nose_roll": [0.08, 0.26], "tail_roll": [0.02, 0.06], "tuck": 0.05, "shelf": 0.03, "crown": 0.03,
		"yb_ends": 0.13, "arch": 0.035, "glass_tint": "#1c2126", "glass_alpha": 0.9, "tail_size": [0.27, 0.075],
	},
	# The Hanaka Civique coupe, after the 1999-2000 car of the same shape on
	# Joe's photo (an Island regular): 4.45 m long, 1.70 m wide, 1.37 m
	# tall, a 2.62 m wheelbase, 185/65R14 tyres. Body-colour bumpers with a
	# black intake, swept clear headlamps, a slot grille, black mirrors,
	# handles, side moulding and sills, plastic eight-slot wheel covers.
	"civique": {
		"name": "Hanaka Civique", "badge": "CIVIQUE", "plate": "RCL 902", "colours": ["#8e9295", "#7d1f22", "#1f3a5c", "#2a2b2e"],
		"front": -2.2, "rear": 2.25, "fa": -1.33, "ra": 1.29, "R": 0.298, "tw": 0.185, "yb": 0.17,
		"w": [[-2.2, 0.8], [-1.75, 0.845], [-1.0, 0.85], [1.0, 0.85], [1.8, 0.84], [2.25, 0.82]],
		"deck": [[-2.2, 0.68], [-1.75, 0.74], [-1.3, 0.8], [-0.95, 0.85], [0.0, 0.89], [1.0, 0.92], [1.55, 0.95], [2.05, 0.96], [2.25, 0.93]],
		"line": 0.7, "corner": [0.34, 0.26],
		"cab": {"za": -0.95, "zb": -0.1, "zc": 0.6, "zd": 1.55, "roof": 1.36, "wt": 0.68, "b": 0.58, "q": 1.02},
		"doors": 2, "seat": [-0.37, 0.42, 0.18], "lamps": "swept", "grille": "slot", "bumper": "integrated", "rims": "hubcap",
		"moulding": true, "front_plate": false,
		"nose_roll": [0.12, 0.34], "tail_roll": [0.05, 0.16], "tuck": 0.06, "shelf": 0.035, "crown": 0.05,
		"yb_ends": 0.12, "arch": 0.035, "glass_tint": "#5f6f7a",
	},
	"sedan": {
		"name": "Hanaka Civique", "badge": "CIVIQUE", "plate": "RCL 902", "colours": ["#6e1e23", "#24435f", "#c8c6c0", "#1d3b35"],
		"front": -2.32, "rear": 2.32, "fa": -1.37, "ra": 1.35, "R": 0.318, "tw": 0.215, "yb": 0.19,
		"w": [[-2.32, 0.88], [-1.6, 0.895], [0.0, 0.9], [1.6, 0.895], [2.32, 0.885]],
		"deck": [[-2.32, 0.8], [-1.9, 0.83], [-0.95, 0.88], [0.0, 0.93], [1.5, 0.96], [2.32, 0.96]],
		"line": 0.74, "corner": [0.11, 0.09],
		"cab": {"za": -0.94, "zb": -0.18, "zc": 0.8, "zd": 1.5, "roof": 1.42, "wt": 0.68, "b": 0.34},
		"seat": [-0.38, 0.46, 0.2], "lamps": "rect", "grille": "bars", "bumper": "chrome_rubber", "rims": "mag", "sunroof": true,
	},
	"coupe": {
		"name": "Pony GT", "badge": "PONY GT", "plate": "SHE GO", "colours": ["#b5121b", "#1f2f5c", "#e6b623", "#121214"],
		"front": -2.36, "rear": 2.3, "fa": -1.4, "ra": 1.32, "R": 0.33, "tw": 0.25, "rtw": 0.29, "yb": 0.17,
		"w": [[-2.36, 0.86], [-1.5, 0.9], [0.4, 0.91], [1.4, 0.94], [2.3, 0.9]],
		"deck": [[-2.36, 0.66], [-1.6, 0.74], [-0.9, 0.82], [0.0, 0.86], [1.6, 0.9], [2.3, 0.9]],
		"line": 0.62, "corner": [0.3, 0.2],
		"cab": {"za": -0.75, "zb": 0.0, "zc": 0.55, "zd": 1.85, "roof": 1.3, "wt": 0.64, "b": 0.62},
		"doors": 2, "seat": [-0.37, 0.4, 0.3], "lamps": "twin_round", "grille": "mesh", "bumper": "chrome", "rims": "slot",
		"stripes": "#f2f0ea", "spoiler": true,
	},
	"pickup": {
		"name": "Fjord Halfton", "badge": "FJORD", "plate": "DUMP RUN", "colours": ["#2c5b3f", "#9c2b22", "#d9d2bf", "#24324a"],
		"front": -2.7, "rear": 2.7, "fa": -1.6, "ra": 1.55, "R": 0.4, "tw": 0.27, "yb": 0.4,
		"w": [[-2.7, 0.94], [-2.0, 0.97], [2.7, 0.97]],
		"deck": [[-2.7, 1.12], [-2.2, 1.16], [-1.0, 1.2], [0.42, 1.21]],
		"line": 0.95, "corner": [0.14, 0.1],
		"cab": {"za": -0.95, "zb": -0.5, "zc": 0.3, "zd": 0.42, "roof": 1.9, "wt": 0.8},
		"body_end": 0.44, "bed": {"z0": 0.5, "z1": 2.7, "floor": 0.88, "top": 1.24},
		"doors": 2, "seat": [-0.42, 0.88, -0.06], "lamps": "square_round", "grille": "big", "bumper": "chrome", "rims": "steel_cap",
	},
	"wagon": {
		"name": "Jaunt Wagon", "badge": "JAUNT", "plate": "BEACH 4", "colours": ["#d9d1bd", "#3f5a3a", "#6b3524", "#2d3d55"],
		"front": -2.45, "rear": 2.45, "fa": -1.45, "ra": 1.5, "R": 0.325, "tw": 0.22, "yb": 0.2,
		"w": [[-2.45, 0.87], [-1.6, 0.9], [2.0, 0.905], [2.45, 0.88]],
		"deck": [[-2.45, 0.74], [-1.7, 0.82], [-1.0, 0.9], [0.0, 0.94], [2.45, 0.97]],
		"line": 0.7, "corner": [0.26, 0.12],
		"cab": {"za": -0.98, "zb": -0.22, "zc": 2.25, "zd": 2.4, "roof": 1.5, "wt": 0.7, "b": 0.32, "d": 1.42},
		"seat": [-0.38, 0.48, 0.18], "lamps": "rect", "grille": "bars", "bumper": "chrome_rubber", "rims": "steel_cap",
		"rack": true, "woodgrain": true,
	},
	"cruiser": {
		"name": "Charlatown Police", "badge": "INTERCEPTOR", "plate": "CPS 12", "colours": ["#f4f4f2"],
		"front": -2.66, "rear": 2.66, "fa": -1.47, "ra": 1.46, "R": 0.33, "tw": 0.235, "yb": 0.2,
		"w": [[-2.66, 0.9], [-1.6, 0.94], [0.0, 0.95], [1.6, 0.94], [2.66, 0.9]],
		"deck": [[-2.66, 0.74], [-1.8, 0.82], [-1.0, 0.92], [0.0, 0.96], [1.6, 0.99], [2.66, 0.97]],
		"line": 0.7, "corner": [0.28, 0.22],
		"cab": {"za": -1.0, "zb": -0.22, "zc": 0.86, "zd": 1.58, "roof": 1.47, "wt": 0.7, "b": 0.36},
		"seat": [-0.39, 0.46, 0.2], "lamps": "rect", "grille": "mesh", "bumper": "black", "rims": "steel_cap",
		"livery": "cps", "pushbar": true,
	},
}

const CHROME := Color(0.86, 0.86, 0.84)
const BLACK := Color(0.035, 0.035, 0.04)
const GAP := Color(0.02, 0.02, 0.022)
const RUBBER := Color(0.06, 0.06, 0.065)
const LENS := Color(0.95, 0.95, 0.9)
const TAIL := Color(0.72, 0.04, 0.03)
const AMBER := Color(0.98, 0.55, 0.1)

static var _mats := {}
static var _cache := {}
## Where Blender's subdivided bodies are (subd_body.py); a car whose body
## is there uses it instead of the loft.
static var body_dir := ""

var spec: Dictionary
var cab: Dictionary
var k := {}
var grips: Array = []
## A handmade body's near-only triangles, put in the detail mesh by
## _finish_build (a second pass over the same file).
var _near_tris: Array = []
var _detail_pass := false


static func make(id: String, colour: Color) -> Node3D:
	var b := new()
	b.spec = MODELS[id].duplicate()
	b.spec["_id"] = id
	b.cab = b.spec["cab"]
	if not _cache.has(id):
		_cache[id] = b._build()
	var meshes: Dictionary = _cache[id]
	var root := Node3D.new()
	root.name = id
	var body := MeshInstance3D.new()
	body.name = "Body"
	body.mesh = meshes["body"]
	body.set_surface_override_material(0, paint_material(colour))
	root.add_child(body)
	var detail := MeshInstance3D.new()
	detail.name = "Detail"
	detail.mesh = meshes["detail"]
	detail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ModelLod.near_only(detail)
	root.add_child(detail)
	var wheel_mesh: Dictionary = meshes["wheel"]
	for w: Array in meshes["wheels"]:
		var wi := MeshInstance3D.new()
		wi.mesh = wheel_mesh[w[1]]
		wi.transform = w[0]
		root.add_child(wi)
		if wheel_mesh.has(str(w[1]) + "_far"):
			# Near and far wheels (docs/models.md): full detail within 30 m.
			wi.visibility_range_end = 30.0
			var wf := MeshInstance3D.new()
			wf.mesh = wheel_mesh[str(w[1]) + "_far"]
			wf.transform = w[0]
			wf.visibility_range_begin = 30.0
			root.add_child(wf)
	var seat := Node3D.new()
	seat.name = "Seat"
	var sp: Array = b.spec["seat"]
	seat.position = Vector3(sp[0], sp[1], sp[2])
	root.add_child(seat)
	root.set_meta("grips", meshes["grips"])
	return root


static func stats(car: Node3D) -> String:
	var tris := 0
	var calls := 0
	for mi: MeshInstance3D in car.find_children("*", "MeshInstance3D", true, false):
		for si in mi.mesh.get_surface_count():
			tris += (mi.mesh.surface_get_arrays(si)[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
			calls += 1
	var labels := car.find_children("*", "Label3D", true, false).size()
	return "%d triangles up close, %d draw calls" % [tris, calls]


# --- materials ---------------------------------------------------------------------------

## Deep gloss: a metallic base under a hard clear coat, like baked enamel
## on a diecast body.
static func paint_material(colour: Color) -> ShaderMaterial:
	var key := "paint/" + colour.to_html()
	if not _mats.has(key):
		var m := ShaderMaterial.new()
		m.shader = load("res://tools/style_lab/diecast_paint.gdshader")
		m.set_shader_parameter("paint", colour)
		_mats[key] = m
	return _mats[key]


static func material(kind: String) -> Material:
	if _mats.has(kind):
		return _mats[kind]
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	match kind:
		"chrome":
			m.metallic = 1.0
			m.roughness = 0.07
			m.metallic_specular = 0.9
		"satin":
			m.roughness = 0.42
			m.metallic_specular = 0.45
		"rubber":
			m.roughness = 0.88
			m.metallic_specular = 0.2
		"glass":
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.roughness = 0.02
			m.metallic_specular = 0.6
			m.metallic = 0.15
		"lens":
			m.roughness = 0.05
			m.metallic_specular = 0.9
			m.emission_enabled = true
			m.emission = Color(0.12, 0.11, 0.1)
		"inner":
			m.roughness = 0.8
			m.metallic_specular = 0.3
		"print":
			# Printed and screened lettering, a vinyl's satin.
			m.roughness = 0.35
			m.metallic_specular = 0.5
	_mats[kind] = m
	return m


func _kit(name: String) -> MeshKit:
	if not k.has(name):
		var m := MeshKit.new()
		m.use_color = true
		k[name] = m
	return k[name]


# --- shape -------------------------------------------------------------------------------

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


func _front() -> float:
	return spec["front"]


func _rear() -> float:
	return float(spec.get("body_end", spec["rear"]))


func _deck(z: float) -> float:
	return _curve(spec["deck"], z)


## Half width in plan at z, with the corners of the nose and tail rounded.
func _w(z: float) -> float:
	var w := _curve(spec["w"], z)
	var c: Array = spec["corner"]
	var ef := z - _front()
	var er := _rear() - z
	var r := float(c[0])
	if ef < r:
		w = w - r + sqrt(maxf(0.0, r * r - (r - ef) * (r - ef)))
	r = float(c[1])
	if er < r and not spec.has("body_end"):
		w = w - r + sqrt(maxf(0.0, r * r - (r - er) * (r - er)))
	return w


func _cabin_h(z: float) -> float:
	var za: float = cab["za"]
	var zb: float = cab["zb"]
	var zc: float = cab["zc"]
	var zd: float = cab["zd"]
	if z <= za or z >= zd:
		return 0.0
	var top := float(cab["roof"]) - _deck(z)
	if z < zb:
		var t := (z - za) / (zb - za)
		return top * (1.0 - pow(1.0 - t, 1.6)) * 0.35 + top * t * 0.65
	if z > zc:
		var t := (zd - z) / maxf(0.001, zd - zc)
		return top * (1.0 - pow(1.0 - t, 1.6)) * 0.35 + top * t * 0.65
	return top


func _arch_y(z: float) -> float:
	var R: float = spec["R"]
	var ra := R + float(spec.get("arch", 0.055))
	var y := 0.0
	for az: float in [float(spec["fa"]), float(spec["ra"])]:
		var dz := z - az
		if absf(dz) < ra:
			y = maxf(y, R + sqrt(ra * ra - dz * dz))
	return y


## Half a section at z: [points, tags, creases, cabin share].
func _section(z: float) -> Array:
	var w := _w(z)
	var yb: float = spec["yb"]
	var yd := _deck(z)
	# The bonnet and boot lids roll over at the very ends.
	var e := minf(z - _front(), _rear() - z)
	var roll: Array = spec.get("nose_roll", [0.035, 0.07]) if z - _front() < _rear() - z else spec.get("tail_roll", [0.035, 0.07])
	if e < float(roll[1]) and not (spec.has("body_end") and _rear() - z < 0.07):
		yd -= float(roll[0]) * pow(1.0 - e / float(roll[1]), 2.0)
	if spec.has("yb_ends"):
		# Deep bumpers: the body comes lower ahead of the front wheels and
		# behind the rear ones.
		var R0 := float(spec["R"]) + float(spec.get("arch", 0.055))
		var past := maxf(float(spec["fa"]) - R0 - z, z - float(spec["ra"]) - R0)
		yb = lerpf(yb, float(spec["yb_ends"]), smoothstep(0.0, 0.12, past))
	var bottom := maxf(yb, minf(_arch_y(z), yd - 0.2))
	var ys := minf(float(spec["line"]), yd - 0.06)
	ys = maxf(ys, bottom + 0.08)
	var h := _cabin_h(z)
	var hf := clampf(h / 0.18, 0.0, 1.0)
	var pts := []
	var tags := []
	var crease := []
	var add := func(p: Vector2, tag: String, c := false) -> void:
		pts.append(p)
		tags.append(tag)
		crease.append(c)
	add.call(Vector2(0.0, bottom + 0.01), "under")
	var tuck := float(spec.get("tuck", 0.028))
	add.call(Vector2(w - 0.1 - tuck * 0.5, bottom), "under")
	add.call(Vector2(w - tuck, bottom + 0.018), "rocker", true)
	add.call(Vector2(w - 0.006 - tuck * 0.4, bottom + 0.07), "side")
	add.call(Vector2(w + 0.004, lerpf(bottom, ys, 0.5)), "side")
	add.call(Vector2(w + 0.013, lerpf(bottom, ys, 0.88)), "side")
	add.call(Vector2(w + 0.016, ys), "line", true)
	add.call(Vector2(w + 0.004, lerpf(ys, yd, 0.6)), "upper")
	add.call(Vector2(w - 0.018, yd - 0.01), "upper")
	add.call(Vector2(w - 0.042, yd), "shoulder", true)
	var wc := w - float(spec.get("shelf", 0.07))
	var wt := minf(float(cab["wt"]), wc - 0.06)
	var roof := yd + h
	var crown := float(spec.get("crown", 0.028))
	var cabin := [
		[Vector2(wc, yd + 0.004), "belt", false],
		[Vector2(lerpf(wc, wt, 0.05), yd + 0.05), "glass_low", true],
		[Vector2(lerpf(wc, wt, 0.92), roof - 0.075), "glass_high", true],
		[Vector2(wt, roof - 0.04), "rail", true],
		[Vector2(wt - 0.025, roof - 0.008), "rail", false],
		[Vector2(wt - 0.07, roof), "roof_edge", false],
		[Vector2(wt - 0.13, roof + crown * 0.3), "roof_glass", false],
		[Vector2((wt - 0.13) * 0.5, roof + crown * 0.8), "roof", false],
		[Vector2(0.0, roof + crown), "roof", false],
	]
	var n := cabin.size()
	for i in n:
		var f := float(i) / float(n - 1)
		var x := (w - 0.042) * (1.0 - f)
		var deck := Vector2(x, yd + 0.022 * (1.0 - pow(x / maxf(w - 0.042, 0.01), 2.0)))
		var c: Array = cabin[i]
		add.call(deck.lerp(c[0], hf), c[1] if hf > 0.0 else "deck", bool(c[2]) and hf > 0.5)
	return [pts, tags, crease, hf]


func _glass_edges() -> Array:
	var e := []
	var za: float = cab["za"]
	var zd: float = cab["zd"]
	e.append(za + 0.07)
	e.append(float(cab["zb"]) - 0.05)
	e.append(float(cab["zc"]) + 0.06)
	e.append(zd - 0.05)
	e.append(_side_from())
	e.append(_side_to())
	for key: String in ["b", "d"]:
		if cab.has(key):
			e.append(float(cab[key]) - 0.05)
			e.append(float(cab[key]) + 0.05)
	return e


func _side_from() -> float:
	return float(cab["za"]) + 0.26


func _side_to() -> float:
	if cab.has("q"):
		return float(cab["q"]) # where the rear side window ends
	var zc: float = cab["zc"]
	var zd: float = cab["zd"]
	if zd - zc < 0.2:
		return zc - 0.1
	return zc + (zd - zc) * 0.12


func _zs() -> Array:
	var zs := []
	var z := _front()
	while z < _rear():
		zs.append(z)
		var e := minf(z - _front(), _rear() - z)
		z += 0.01 if e < 0.08 else (0.025 if e < 0.32 else 0.04)
	zs.append(_rear())
	for v: float in [cab["za"], cab["zb"], cab["zc"], cab["zd"]] + _glass_edges():
		zs.append(v)
	for az: float in [float(spec["fa"]), float(spec["ra"])]:
		var ra := float(spec["R"]) + 0.055
		for i in 13:
			zs.append(az - ra + 2.0 * ra * float(i) / 12.0)
	zs.sort()
	var out := []
	for v: float in zs:
		if v >= _front() and v <= _rear() and (out.is_empty() or v - float(out[-1]) > 0.006):
			out.append(v)
	return out


func _part(zm: float, lower: String, upper: String, hf: float) -> String:
	if hf < 0.6:
		return "paint"
	var za: float = cab["za"]
	var zb: float = cab["zb"]
	var zc: float = cab["zc"]
	var zd: float = cab["zd"]
	if lower in ["roof_glass", "roof"] and upper == "roof":
		if zm > za + 0.07 and zm < zb - 0.05 and _cabin_h(zm) > 0.1:
			return "glass"
		if zm > zc + 0.06 and zm < zd - 0.05:
			return "glass"
	if lower == "glass_low" and upper == "glass_high":
		if zm > _side_from() and zm < _side_to() and _cabin_h(zm) > 0.3:
			for key: String in ["b", "d"]:
				if cab.has(key) and absf(zm - float(cab[key])) < 0.05:
					return "satin"
			return "glass"
	return "paint"


## The body as a coarse cage for Blender to subdivide (subd_body.py): the
## same sections, at the stations where the shape changes, each quad
## tagged with its part and colour, crease flags on the section points.
func cage(id: String) -> Dictionary:
	var zs := []
	var z0 := _front()
	var z1 := _rear()
	for v: float in [z0, z0 + 0.05, z0 + 0.14, z0 + 0.3, z1 - 0.3, z1 - 0.14, z1 - 0.05, z1, cab["za"], cab["zb"], cab["zc"], cab["zd"],
			float(cab["za"]) - 0.25, (float(cab["zb"]) + float(cab["zc"])) * 0.5] + _glass_edges():
		zs.append(v)
	for az: float in [float(spec["fa"]), float(spec["ra"])]:
		var ra := float(spec["R"]) + 0.055
		for i in 9:
			zs.append(az - ra * 1.02 + 2.04 * ra * float(i) / 8.0)
	var z := z0
	while z < z1:
		zs.append(z)
		z += 0.35
	zs.sort()
	var keep := []
	for v: float in zs:
		if v >= z0 and v <= z1 and (keep.is_empty() or v - float(keep[-1]) > 0.025):
			keep.append(v)
	if float(keep[-1]) < z1:
		keep[-1] = z1
	var verts := []
	var rings := []
	var tagss := []
	var cre := []
	var hfs := []
	for zz: float in keep:
		var sec := _section(zz)
		var half: Array = sec[0]
		var ring := []
		var rt := []
		var rc := []
		for i in half.size():
			ring.append(Vector3((half[i] as Vector2).x, (half[i] as Vector2).y, zz))
			rt.append(sec[1][i])
			rc.append(sec[2][i])
		for i in range(half.size() - 2, 0, -1):
			ring.append(Vector3(-(half[i] as Vector2).x, (half[i] as Vector2).y, zz))
			rt.append(sec[1][i])
			rc.append(sec[2][i])
		rings.append(ring)
		tagss.append(rt)
		cre.append(rc)
		hfs.append(sec[3])
	var np: int = (rings[0] as Array).size()
	for ring: Array in rings:
		for p: Vector3 in ring:
			verts.append_array([p.x, p.y, p.z])
	var faces := []
	var parts := []
	var colours := []
	var creases := []
	for r in rings.size() - 1:
		for i in np:
			var j := (i + 1) % np
			var a: Vector3 = rings[r][i]
			var b: Vector3 = rings[r + 1][i]
			var c: Vector3 = rings[r + 1][j]
			var d: Vector3 = rings[r][j]
			var ta: String = tagss[r][i]
			var tb: String = tagss[r][j]
			var lower := ta
			var upper := tb
			if a.y > d.y + 0.0001 or (absf(a.y - d.y) < 0.0001 and absf(a.x) < absf(d.x)):
				lower = tb
				upper = ta
			var hf := minf(float(hfs[r]), float(hfs[r + 1]))
			var part := _part((a.z + b.z) * 0.5, lower, upper, hf)
			var col := _paint_col(part, (a + b + c + d) * 0.25, lower)
			if part == "paint" and col != Color.WHITE:
				part = "deco"
			faces.append([r * np + i, (r + 1) * np + i, (r + 1) * np + j, r * np + j])
			parts.append(part)
			colours.append([col.r, col.g, col.b, col.a])
			if cre[r][i] and cre[r + 1][i]:
				creases.append([r * np + i, (r + 1) * np + i, 1.0])
	# The nose and tail faces, as one n-gon each, their rims half creased.
	var last := rings.size() - 1
	for e: Array in [[0, false], [last, true]]:
		var ids := []
		for i in np:
			ids.append(int(e[0]) * np + i)
		if not e[1]:
			ids.reverse()
		faces.append(ids)
		parts.append("paint")
		colours.append([1.0, 1.0, 1.0, 1.0])
		for i in np:
			creases.append([int(e[0]) * np + i, int(e[0]) * np + (i + 1) % np, 0.75])
	return {"id": id, "verts": verts, "faces": faces, "parts": parts, "colours": colours, "creases": creases}


func _shell_from(path: String) -> void:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	var v: Array = d["verts"]
	var n: Array = d["normals"]
	var c: Array = d["colors"]
	var parts: Array = d["parts"]
	var ix: Array = d["indices"]
	var z := Vector2.ZERO
	var near: Array = d.get("near", [])
	for t in ix.size() / 3:
		if not near.is_empty() and int(near[t]) == 1 and not _detail_pass:
			_near_tris.append(t)
			continue
		if _detail_pass and (near.is_empty() or int(near[t]) == 0):
			continue
		var kit := _kit(str(parts[t]))
		var p := []
		var nn := []
		for q in 3:
			var vi: int = ix[t * 3 + q]
			p.append(Vector3(v[vi * 3], v[vi * 3 + 1], v[vi * 3 + 2]))
			nn.append(Vector3(n[vi * 3], n[vi * 3 + 1], n[vi * 3 + 2]))
		kit.color = Color(c[t * 4], c[t * 4 + 1], c[t * 4 + 2], c[t * 4 + 3])
		kit.tri_full(p[0], p[1], p[2], nn[0] + nn[1] + nn[2], nn[0], nn[1], nn[2], z, z, z, z, z, z)


func _shell() -> void:
	if body_dir != "" and FileAccess.file_exists("%s/body_%s.json" % [body_dir, spec.get("_id", "")]):
		_shell_from("%s/body_%s.json" % [body_dir, spec["_id"]])
		return
	var zs := _zs()
	var grid := []
	var tagss := []
	var creases := []
	var hfs := []
	for z: float in zs:
		var sec := _section(z)
		var half: Array = sec[0]
		var ring := []
		var rt := []
		var rc := []
		for i in half.size():
			ring.append(Vector3((half[i] as Vector2).x, (half[i] as Vector2).y, z))
			rt.append(sec[1][i])
			rc.append(sec[2][i])
		for i in range(half.size() - 2, 0, -1):
			ring.append(Vector3(-(half[i] as Vector2).x, (half[i] as Vector2).y, z))
			rt.append(sec[1][i])
			rc.append(sec[2][i])
		grid.append(ring)
		tagss.append(rt)
		creases.append(rc)
		hfs.append(sec[3])
	var nr := grid.size()
	var np: int = (grid[0] as Array).size()
	var mid_z := (_front() + _rear()) * 0.5
	var outward := func(p: Vector3) -> Vector3:
		return p - Vector3(0.0, 0.45, clampf(p.z, _front() + 0.8, _rear() - 0.8))
	# Normals along the length (smooth) and round the section (hard at creases).
	var along := func(r: int, i: int) -> Vector3:
		return (grid[mini(r + 1, nr - 1)][i] as Vector3) - (grid[maxi(r - 1, 0)][i] as Vector3)
	var normal := func(r: int, i: int, j_from: int, j_to: int) -> Vector3:
		var a: Vector3 = along.call(r, i)
		var b: Vector3 = (grid[r][j_to] as Vector3) - (grid[r][j_from] as Vector3)
		var n := b.cross(a)
		if n.dot(outward.call(grid[r][i])) < 0.0:
			n = -n
		return n.normalized() if n.length() > 0.000001 else (outward.call(grid[r][i]) as Vector3).normalized()
	for r in nr - 1:
		for i in np:
			var j := (i + 1) % np
			var a: Vector3 = grid[r][i]
			var b: Vector3 = grid[r + 1][i]
			var c: Vector3 = grid[r + 1][j]
			var d: Vector3 = grid[r][j]
			var ta: String = tagss[r][i]
			var tb: String = tagss[r][j]
			var lower := ta
			var upper := tb
			if a.y > d.y + 0.0001 or (absf(a.y - d.y) < 0.0001 and absf(a.x) < absf(d.x)):
				lower = tb
				upper = ta
			var hf := minf(float(hfs[r]), float(hfs[r + 1]))
			var part := _part((a.z + b.z) * 0.5, lower, upper, hf)
			# Normals: at a crease use only this face's side.
			var ip := (i - 1 + np) % np
			var jn := (j + 1) % np
			var na: Vector3 = normal.call(r, i, i if creases[r][i] else ip, j)
			var nb: Vector3 = normal.call(r + 1, i, i if creases[r + 1][i] else ip, j)
			var nc: Vector3 = normal.call(r + 1, j, i, j if creases[r + 1][j] else jn)
			var nd: Vector3 = normal.call(r, j, i, j if creases[r][j] else jn)
			var col := _paint_col(part, (a + b + c + d) * 0.25, lower)
			# Paint in another colour than the body's (a stripe, cladding,
			# wood) goes on the "deco" surface: the same gloss, its own colour.
			if part == "paint" and col != Color.WHITE:
				part = "deco"
			var kit: MeshKit = _kit(part)
			kit.color = col
			kit.quad_smooth(a, b, c, d, na, nb, nc, nd, na + nc)
	# The ends: flat faces.
	for end in [0, nr - 1]:
		var ring: Array = grid[end]
		var cen := Vector3.ZERO
		for p: Vector3 in ring:
			cen += p
		cen /= float(ring.size())
		var out := Vector3(0, 0, -1) if end == 0 else Vector3(0, 0, 1)
		var kit := _kit("paint")
		kit.color = Color.WHITE
		for i in np:
			kit.tri(cen, ring[i], ring[(i + 1) % np], out)


## The colour on the paint (multiplied by the paint): white for the body
## colour, black for a cruiser's cladding, a stripe, wood on a woodie.
func _paint_col(part: String, p: Vector3, tag: String) -> Color:
	if part == "satin":
		return BLACK
	if part == "glass":
		if spec.has("glass_tint"):
			var t := Color.html(spec["glass_tint"])
			return Color(t.r, t.g, t.b, float(spec.get("glass_alpha", 0.55)))
		return Color(0.09, 0.11, 0.13, 0.32)
	if part != "paint":
		return Color.WHITE
	if tag == "under":
		return Color(0.25, 0.25, 0.25)
	if str(spec.get("livery", "")) == "cps":
		if p.y < lerpf(float(spec["yb"]), _deck(p.z), 0.32):
			return Color(0.05, 0.05, 0.055)
	if spec.has("stripes") and absf(p.x) < 0.2 and absf(p.x) > 0.06 and p.y > _deck(p.z) - 0.05 and (p.z < float(cab["za"]) or p.z > float(cab["zd"]) - 0.1 or p.y > float(cab["roof"]) - 0.02):
		return Color.html(spec["stripes"])
	if spec.get("woodgrain", false) and absf(p.x) > 0.5 and p.y > float(spec["yb"]) + 0.12 and p.y < float(spec["line"]) - 0.02 and p.z > float(cab["za"]) + 0.1 and p.z < _rear() - 0.12:
		return Color(0.55, 0.36, 0.22)
	return Color.WHITE


## Where the body's surface is at height y on the side, at z.
func _side_x(z: float, y: float) -> float:
	var half: Array = _section(z)[0]
	var best := 0.0
	if y < (half[0] as Vector2).y or y > (half[9] as Vector2).y:
		return _w(z)
	for i in 9:
		var a: Vector2 = half[i]
		var b: Vector2 = half[i + 1]
		if (y - a.y) * (y - b.y) <= 0.0 and absf(b.y - a.y) > 0.00001:
			best = maxf(best, lerpf(a.x, b.x, (y - a.y) / (b.y - a.y)))
	return best


## Height of the top surface at (x, z).
func _top_y(z: float, x: float) -> float:
	var half: Array = _section(z)[0]
	var ax := absf(x)
	for i in range(half.size() - 1, 9, -1):
		var a: Vector2 = half[i]
		var b: Vector2 = half[i - 1]
		if ax >= a.x and ax <= b.x:
			return lerpf(a.y, b.y, (ax - a.x) / maxf(0.00001, b.x - a.x))
	return _deck(z)


# --- small parts -------------------------------------------------------------------------

## A rounded box (superellipsoid), as in folk_car.gd.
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
			var face: Vector3 = (nrm[j][i] as Vector3) + (nrm[j + 1][i2] as Vector3)
			if j == 0:
				kit.tri_full(pts[j][i], pts[j + 1][i2], pts[j + 1][i], face, nrm[j][i], nrm[j + 1][i2], nrm[j + 1][i], Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO)
			elif j == rings - 1:
				kit.tri_full(pts[j][i], pts[j][i2], pts[j + 1][i2], face, nrm[j][i], nrm[j][i2], nrm[j + 1][i2], Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO)
			else:
				kit.quad_smooth(pts[j][i], pts[j][i2], pts[j + 1][i2], pts[j + 1][i], nrm[j][i], nrm[j][i2], nrm[j + 1][i2], nrm[j + 1][i], face)


## A flat ribbon along a path on the body (panel gaps, trim strips),
## `width` across, lifted `lift` off it along `out`.
func _ribbon(kit: MeshKit, path: Array, width: float, out_dirs: Array, col: Color, lift := 0.0015) -> void:
	kit.color = col
	for i in path.size() - 1:
		var p0: Vector3 = path[i]
		var p1: Vector3 = path[i + 1]
		var o0: Vector3 = out_dirs[i]
		var o1: Vector3 = out_dirs[i + 1]
		var t := (p1 - p0).normalized()
		var s0 := t.cross(o0).normalized() * width * 0.5
		var s1 := t.cross(o1).normalized() * width * 0.5
		var a := p0 + o0 * lift - s0
		var b := p0 + o0 * lift + s0
		var c := p1 + o1 * lift + s1
		var d := p1 + o1 * lift - s1
		kit.quad_smooth(a, b, c, d, o0, o0, o1, o1, o0 + o1)


## A tube along a path (trim, frames, bars): `r` round.
func _tube(kit: MeshKit, path: Array, r: float, col: Color, segs := 8) -> void:
	kit.color = col
	var rings := []
	var nrms := []
	for i in path.size():
		var p: Vector3 = path[i]
		var t: Vector3 = ((path[mini(i + 1, path.size() - 1)] as Vector3) - (path[maxi(i - 1, 0)] as Vector3)).normalized()
		var ref := Vector3.UP if absf(t.y) < 0.9 else Vector3.RIGHT
		var u := t.cross(ref).normalized()
		var v := t.cross(u).normalized()
		var ring := []
		var nr := []
		for j in segs:
			var a := TAU * float(j) / segs
			var d := u * cos(a) + v * sin(a)
			ring.append(p + d * r)
			nr.append(d)
		rings.append(ring)
		nrms.append(nr)
	for i in rings.size() - 1:
		for j in segs:
			var j2 := (j + 1) % segs
			kit.quad_smooth(rings[i][j], rings[i + 1][j], rings[i + 1][j2], rings[i][j2], nrms[i][j], nrms[i + 1][j], nrms[i + 1][j2], nrms[i][j2], (nrms[i][j] as Vector3) + (nrms[i + 1][j2] as Vector3))


## A disc facing `n` (lamps, caps).
func _disc(kit: MeshKit, c: Vector3, n: Vector3, r: float, col: Color, segs := 20, dome := 0.0) -> void:
	kit.color = col
	var u := n.cross(Vector3.UP if absf(n.y) < 0.9 else Vector3.RIGHT).normalized()
	var v := n.cross(u).normalized()
	var top := c + n * dome
	for i in segs:
		var a0 := TAU * float(i) / segs
		var a1 := TAU * float(i + 1) / segs
		var p0 := c + (u * cos(a0) + v * sin(a0)) * r
		var p1 := c + (u * cos(a1) + v * sin(a1)) * r
		var n0 := (n + (p0 - c).normalized() * (dome / maxf(r, 0.001))).normalized()
		var n1 := (n + (p1 - c).normalized() * (dome / maxf(r, 0.001))).normalized()
		kit.tri_full(top, p0, p1, n, n, n0, n1, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO)


# --- building ----------------------------------------------------------------------------

func _build() -> Dictionary:
	for n: String in ["paint", "deco", "chrome", "satin", "glass", "lens", "rubber", "print"]:
		_kit(n)
	if spec.has("handmade"):
		var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(spec["handmade"]))
		_shell_from(spec["handmade"])
		var pl: Array = d.get("plate", [0.6, _rear()])
		spec["_rear_plate"] = Vector2(pl[0], float(pl[1]) - 0.0165)
		spec["front_plate"] = false
		spec["_plate_at"] = pl
		return _finish_build()
	_shell()
	_arches()
	_seams()
	_window_trim()
	_ends()
	_side_parts()
	if spec.has("bed"):
		_bed()
	if spec.get("rack", false):
		_rack()
	if spec.get("spoiler", false):
		_spoiler()
	if str(spec.get("livery", "")) == "cps":
		_police()
	_details()
	_definition()
	_lettering()
	return _finish_build()


func _finish_build() -> Dictionary:
	var body := ModelLod.finish_kits([[k["paint"], paint_material(Color.WHITE)], [k["deco"], paint_material(Color.WHITE)], [k["chrome"], material("chrome")],
		[k["satin"], material("satin")], [k["glass"], material("glass")], [k["lens"], material("lens")], [k["rubber"], material("rubber")],
		[k["print"], material("print")]])
	k = {}
	_interior()
	var dk := [[_kit("inner"), material("inner")], [_kit("chrome"), material("chrome")], [_kit("satin"), material("satin")]]
	if spec.has("handmade"):
		# The small trim and the plate's lettering, near only.
		_detail_pass = true
		_shell_from(spec["handmade"])
		_detail_pass = false
		var pl: Array = spec["_plate_at"]
		var pk := _kit("print")
		_text(pk, str(spec["plate"]), Vector3(0, float(pl[0]) - 0.006, float(pl[1]) + 0.004), Basis.IDENTITY, 0.062, Color(0.08, 0.14, 0.34))
		_text(pk, "PRINCE EDWARD ISLAND", Vector3(0, float(pl[0]) + 0.035, float(pl[1]) + 0.004), Basis.IDENTITY, 0.014, Color(0.6, 0.12, 0.1))
		dk += [[pk, material("print")], [_kit("rubber"), material("rubber")], [_kit("lens"), material("lens")]]
	var detail := ModelLod.finish_kits(dk)
	var wheels := {}
	var xs := []
	for rear: bool in [false, true]:
		var tw := float(spec.get("rtw", spec["tw"])) if rear else float(spec["tw"])
		var key := "rear" if rear else "front"
		if not wheels.has(key) and spec.has("wheel_json"):
			# A wheel modelled in Blender (blender/wheel_eg.py), with the
			# tyre's lettering added here.
			k = {}
			_shell_from(spec["wheel_json"])
			_tyre_text(_kit("rubber"), float(spec["R"]), 0.178, 0.1035, 0.238)
			wheels[key] = ModelLod.finish_kits([[_kit("rubber"), material("rubber")], [_kit("chrome"), material("chrome")], [_kit("satin"), material("satin")]])
			# And the far one, from WHEEL_RANGE on.
			k = {}
			_shell_from(str(spec["wheel_json"]).replace(".json", "_far.json"))
			wheels[key + "_far"] = ModelLod.finish_kits([[_kit("rubber"), material("rubber")], [_kit("chrome"), material("chrome")]])
		if not wheels.has(key):
			k = {}
			_wheel(tw)
			wheels[key] = ModelLod.finish_kits([[_kit("rubber"), material("rubber")], [_kit("chrome"), material("chrome")], [_kit("satin"), material("satin")]])
		var az: float = spec["ra"] if rear else spec["fa"]
		var th := _w(az) - tw * 0.5 - 0.02
		for s: float in [-1.0, 1.0]:
			var basis := Basis.IDENTITY if s > 0.0 else Basis(Vector3.UP, PI)
			xs.append([Transform3D(basis, Vector3(s * th, float(spec["R"]), az)), key])
	return {"body": body, "detail": detail, "wheel": wheels, "wheels": xs, "grips": grips}


func _arches() -> void:
	var R: float = spec["R"]
	var ra := R + float(spec.get("arch", 0.055))
	for az: float in [float(spec["fa"]), float(spec["ra"])]:
		if spec.has("bed") and az > float(spec["body_end"]):
			continue
		for s: float in [-1.0, 1.0]:
			# A crisp lip round the arch, and a black liner inside.
			var path := []
			var outs := []
			var n := 24
			for i in n + 1:
				var a := PI * float(i) / n
				var z := az - cos(a) * ra
				var y := R + sin(a) * ra
				if y < float(spec["yb"]) + 0.005:
					continue
				path.append(Vector3(s * (_side_x(z, y) + 0.002), y, z))
				outs.append(Vector3(s, 0, 0))
			var liner: MeshKit = k["rubber"]
			liner.color = Color(0.03, 0.03, 0.03)
			for i in n:
				var a0 := PI * float(i) / n
				var a1 := PI * float(i + 1) / n
				var y0 := R + sin(a0) * ra
				var y1 := R + sin(a1) * ra
				var z0 := az - cos(a0) * ra
				var z1 := az - cos(a1) * ra
				var x0 := s * (_w(az) - 0.36)
				var x1 := s * (_w(az) - 0.004)
				var nn := Vector3(0, -sin((a0 + a1) * 0.5), cos((a0 + a1) * 0.5))
				liner.quad(Vector3(x0, y0, z0), Vector3(x1, y0, z0), Vector3(x1, y1, z1), Vector3(x0, y1, z1), nn)


## Panel gaps: the doors, the bonnet, the boot lid, the fuel flap.
func _seams() -> void:
	var yb: float = spec["yb"]
	var za: float = cab["za"]
	var zd: float = cab["zd"]
	var doors := [za + 0.1]
	if cab.has("b"):
		doors.append(float(cab["b"]) + 0.04)
		if cab.has("d"):
			doors.append(float(cab["d"]) - 0.03)
		else:
			doors.append(minf(float(spec["ra"]) - float(spec["R"]) - 0.1, zd - 0.06))
	else:
		doors.append(float(cab["zc"]) + (0.0 if spec.has("bed") else 0.25))
	for s: float in [-1.0, 1.0]:
		for dz: float in doors:
			var top := _deck(dz) - 0.005
			var bot := maxf(yb + 0.03, _arch_y(dz) + 0.03)
			var path := []
			var outs := []
			for i in 9:
				var y := lerpf(bot, top, float(i) / 8.0)
				path.append(Vector3(s * _side_x(dz, y), y, dz))
				outs.append(Vector3(s, 0, 0))
			_ribbon(k["rubber"], path, 0.005, outs, GAP)
		# The door handles: chrome pulls.
		for i in doors.size() - 1:
			var hz: float = float(doors[i + 1]) - 0.2
			var hy := _deck(hz) - 0.075
			if str(spec.get("bumper", "")) == "integrated":
				_pill(k["satin"], Vector3(s * (_side_x(hz, hy) + 0.006), hy, hz), Vector3(0.01, 0.016, 0.062), BLACK, 5.0, Basis.IDENTITY, 10, 4)
			else:
				_pill(k["chrome"], Vector3(s * (_side_x(hz, hy) + 0.006), hy, hz), Vector3(0.009, 0.014, 0.07), CHROME, 4.0, Basis.IDENTITY, 10, 4)
	# The bonnet: across at the scuttle and down both sides.
	var hz0 := _front() + 0.02
	var hz1 := za - 0.06
	if spec.has("bed"):
		hz1 = za - 0.04
	for s: float in [-1.0, 1.0]:
		var path := []
		var outs := []
		var hx := (_w(hz1) - 0.06)
		for i in 13:
			var z := lerpf(hz0 + 0.05, hz1, float(i) / 12.0)
			var x := s * minf(hx, _w(z) - 0.06)
			path.append(Vector3(x, _top_y(z, x), z))
			outs.append(Vector3(0, 1, 0))
		_ribbon(k["rubber"], path, 0.005, outs, GAP)
	var across := []
	var outs2 := []
	for i in 17:
		var x := lerpf(-(_w(hz1) - 0.06), _w(hz1) - 0.06, float(i) / 16.0)
		across.append(Vector3(x, _top_y(hz1, x), hz1))
		outs2.append(Vector3(0, 1, 0))
	_ribbon(k["rubber"], across, 0.005, outs2, GAP)
	# The boot lid on a sedan or coupe.
	if not spec.has("bed") and float(cab["zd"]) < _rear() - 0.3:
		var tz := zd + 0.04
		var bt := []
		var bo := []
		for i in 17:
			var x := lerpf(-(_w(tz) - 0.08), _w(tz) - 0.08, float(i) / 16.0)
			bt.append(Vector3(x, _top_y(tz, x), tz))
			bo.append(Vector3(0, 1, 0))
		_ribbon(k["rubber"], bt, 0.005, bo, GAP)


## Chrome or black round the side windows, and wipers.
func _window_trim() -> void:
	var z0 := _side_from()
	var z1 := _side_to()
	var trim: MeshKit = k["chrome"] if str(spec.get("bumper", "")).begins_with("chrome") else k["satin"]
	var tcol := CHROME if trim == k["chrome"] else BLACK
	for s: float in [-1.0, 1.0]:
		var low := []
		var high := []
		for i in 21:
			var z := lerpf(z0 - 0.02, z1 + 0.02, float(i) / 20.0)
			var half: Array = _section(z)[0]
			var gl: Vector2 = half[11]
			var gh: Vector2 = half[12]
			low.append(Vector3(s * (gl.x + 0.004), gl.y, z))
			if float(_section(z)[3]) > 0.7:
				high.append(Vector3(s * (gh.x + 0.004), gh.y, z))
		_tube(trim, low, 0.008, tcol, 6)
		if high.size() > 1:
			_tube(trim, high, 0.006, tcol, 6)
	# Wipers, parked at the foot of the windscreen.
	var wz := float(cab["za"]) + 0.09
	for x: float in [-0.35, 0.18]:
		var p0 := Vector3(x, _top_y(wz, x) + 0.01, wz)
		var p1 := Vector3(x + 0.42, _top_y(wz + 0.03, x + 0.42) + 0.012, wz + 0.03)
		_tube(k["satin"], [p0, p1], 0.007, BLACK, 5)


func _ends() -> void:
	if str(spec.get("bumper", "")) == "integrated":
		_ends_modern()
		return
	var zf := _front()
	var zr := _rear()
	var yb: float = spec["yb"]
	var ydf := _deck(zf + 0.05)
	var ydr := _deck(zr - 0.05)
	var wf := _w(zf + 0.4)
	var wr := _w(zr - 0.4)
	var bumper := str(spec.get("bumper", "chrome"))
	var bkit: MeshKit = k["chrome"] if bumper.begins_with("chrome") else k["satin"]
	var bcol := CHROME if bumper.begins_with("chrome") else Color(0.08, 0.08, 0.085)
	var by := yb + 0.1
	# Bumpers: a bar wrapped round each end.
	for end: Array in [[zf - 0.03, wf, 1.0], [zr + 0.03, wr, -1.0]]:
		var z: float = end[0]
		var w: float = end[1]
		var dir: float = end[2]
		var path := []
		var steps := 16
		for i in steps + 1:
			var t := float(i) / steps
			var x := lerpf(-w - 0.01, w + 0.01, t)
			var bend := pow(absf(x) / (w + 0.01), 6.0) * 0.24
			path.append(Vector3(x, by, z + dir * bend))
		_tube(bkit, path, 0.055, bcol, 10)
		if bumper == "chrome_rubber":
			var strip := []
			for p: Vector3 in path:
				strip.append(p + Vector3(0, 0.005, -dir * 0.045))
			_tube(k["rubber"], strip, 0.016, RUBBER, 6)
	# Grille.
	var gy := lerpf(by + 0.06, ydf, 0.55)
	var gh := (ydf - by - 0.06) * (0.3 if str(spec.get("grille")) != "big" else 0.4)
	var gw := wf * (0.4 if str(spec.get("grille")) != "big" else 0.5)
	var gz := zf - 0.004
	_pill(k["chrome"], Vector3(0, gy, gz), Vector3(gw + 0.02, gh + 0.02, 0.02), CHROME, 6.0, Basis.IDENTITY, 16, 4)
	_pill(k["satin"], Vector3(0, gy, gz - 0.008), Vector3(gw, gh, 0.016), Color(0.02, 0.02, 0.022), 7.0, Basis.IDENTITY, 16, 4)
	match str(spec.get("grille", "bars")):
		"bars", "big":
			var nb := 5 if spec.get("grille") == "bars" else 4
			for i in nb:
				var y := gy - gh * 0.8 + gh * 1.6 * float(i) / (nb - 1)
				_pill(k["chrome"], Vector3(0, y, gz - 0.018), Vector3(gw * 0.97, 0.006, 0.008), CHROME, 4.0, Basis.IDENTITY, 8, 3)
			var nv := 3 if spec.get("grille") == "big" else 9
			for i in nv:
				var x := -gw * 0.9 + gw * 1.8 * float(i) / (nv - 1)
				_pill(k["chrome"], Vector3(x, gy, gz - 0.016), Vector3(0.004 if nv > 3 else 0.008, gh * 0.95, 0.007), CHROME.darkened(0.25), 4.0, Basis.IDENTITY, 6, 3)
		"mesh":
			for i in 9:
				var x := -gw * 0.9 + gw * 1.8 * float(i) / 8.0
				_pill(k["satin"], Vector3(x, gy, gz - 0.018), Vector3(0.004, gh * 0.9, 0.006), Color(0.12, 0.12, 0.13), 4.0, Basis.IDENTITY, 6, 3)
	# Badge on the grille.
	_pill(k["chrome"], Vector3(0, gy, gz - 0.03), Vector3(0.05, 0.022, 0.006), CHROME, 2.0, Basis.IDENTITY, 14, 4)
	# Headlamps: a chrome bezel, a reflector, a lens.
	var lx := gw + (wf - gw) * 0.5
	var ly := gy
	var fwd := Vector3(0, 0, -1)
	for s: float in [-1.0, 1.0]:
		match str(spec.get("lamps", "rect")):
			"twin_round":
				for dx: float in [-0.075, 0.075]:
					_lamp_round(Vector3(s * (lx + dx * 0.9), ly, zf - 0.003), 0.072)
			"square_round":
				_pill(k["chrome"], Vector3(s * lx, ly, zf - 0.004), Vector3(0.12, 0.11, 0.018), CHROME, 8.0, Basis.IDENTITY, 16, 4)
				_lamp_round(Vector3(s * lx, ly, zf - 0.012), 0.088)
			_:
				_lamp_rect(Vector3(s * lx, ly, zf), Vector2(0.17, 0.07), -1.0, [LENS])
		# Indicators under the lamps, fluted amber.
		_pill(k["chrome"], Vector3(s * lx, by + 0.085, zf - 0.004), Vector3(0.078, 0.028, 0.008), CHROME, 6.0, Basis.IDENTITY, 12, 3)
		_pill(k["lens"], Vector3(s * lx, by + 0.085, zf - 0.01), Vector3(0.07, 0.022, 0.008), AMBER, 6.0, Basis.IDENTITY, 12, 3)
		for i in 5:
			_pill(k["lens"], Vector3(s * lx + (i - 2) * 0.026, by + 0.085, zf - 0.016), Vector3(0.004, 0.019, 0.003), AMBER.darkened(0.15), 3.0, Basis.IDENTITY, 6, 2)
		# Tail lamps: red, amber and the reversing lamp in one chrome
		# frame, with dividers and flutes.
		var ty := lerpf(by + 0.06, ydr, 0.55)
		var tx := wr * 0.66
		_lamp_rect(Vector3(s * tx, ty, zr), Vector2(0.2, 0.08), 1.0, [LENS, AMBER, TAIL, TAIL] if s > 0 else [TAIL, TAIL, AMBER, LENS])
	# Plates on a dark recess.
	_pill(k["satin"], Vector3(0, by, zf - 0.088), Vector3(0.19, 0.065, 0.008), BLACK, 8.0, Basis.IDENTITY, 12, 3)
	_pill(k["lens"], Vector3(0, by, zf - 0.096), Vector3(0.17, 0.052, 0.004), Color(0.92, 0.92, 0.88), 8.0, Basis.IDENTITY, 12, 3)
	var py := lerpf(by, ydr, 0.42)
	_pill(k["satin"], Vector3(0, py, zr + 0.008), Vector3(0.19, 0.065, 0.008), BLACK, 8.0, Basis.IDENTITY, 12, 3)
	# The plate lamp over it.
	_pill(k["chrome"], Vector3(0, py + 0.085, zr + 0.02), Vector3(0.05, 0.012, 0.018), CHROME, 4.0, Basis.IDENTITY, 10, 3)
	_pill(k["lens"], Vector3(0, py, zr + 0.016), Vector3(0.17, 0.052, 0.004), Color(0.92, 0.92, 0.88), 8.0, Basis.IDENTITY, 12, 3)
	# Exhaust.
	_tube(k["chrome"], [Vector3(-wr * 0.55, yb + 0.02, zr - 0.12), Vector3(-wr * 0.55, yb + 0.02, zr + 0.06)], 0.028, CHROME, 10)
	if spec.get("scoop", false):
		var sz := lerpf(zf, float(cab["za"]), 0.45)
		_pill(k["satin"], Vector3(0, _top_y(sz, 0.0) + 0.005, sz), Vector3(0.2, 0.035, 0.26), Color(0.05, 0.05, 0.055), 4.0, Basis.IDENTITY, 14, 5)
	if spec.get("pushbar", false):
		for s: float in [-1.0, 1.0]:
			_tube(k["satin"], [Vector3(s * 0.35, by - 0.05, zf - 0.16), Vector3(s * 0.35, gy + gh, zf - 0.16)], 0.025, BLACK, 8)
		_tube(k["satin"], [Vector3(-0.45, gy + gh * 0.5, zf - 0.16), Vector3(0.45, gy + gh * 0.5, zf - 0.16)], 0.025, BLACK, 8)
		_tube(k["satin"], [Vector3(-0.45, by + 0.02, zf - 0.16), Vector3(0.45, by + 0.02, zf - 0.16)], 0.025, BLACK, 8)


func _side_parts() -> void:
	var za: float = cab["za"]
	for s: float in [-1.0, 1.0]:
		# Mirrors: a body-colour housing on a chrome or black stalk.
		var mz := za + 0.28
		var my := _deck(mz) + 0.12
		var mx := s * (_side_x(mz, _deck(mz) - 0.02) + 0.02)
		var mcol := CHROME if str(spec.get("bumper", "")).begins_with("chrome") else BLACK
		_tube(k["chrome"] if mcol == CHROME else k["satin"], [Vector3(mx - s * 0.06, my - 0.08, mz + 0.02), Vector3(mx + s * 0.05, my - 0.02, mz + 0.03)], 0.012, mcol, 6)
		_pill(k["paint"], Vector3(mx + s * 0.08, my, mz + 0.03), Vector3(0.07, 0.055, 0.04), Color.WHITE, 3.5, Basis.IDENTITY, 12, 5)
		_pill(k["glass"], Vector3(mx + s * 0.08, my, mz + 0.072), Vector3(0.055, 0.04, 0.004), Color(0.7, 0.75, 0.8, 0.9), 4.0, Basis.IDENTITY, 10, 3)
	# Antenna.
	var az := _rear() - 0.4
	_tube(k["chrome"], [Vector3(_w(az) * 0.7, _deck(az), az), Vector3(_w(az) * 0.7, _deck(az) + 0.7, az + 0.06)], 0.003, CHROME, 4)


## A pickup's bed: open, with its own walls, floor and tailgate.
func _bed() -> void:
	var bed: Dictionary = spec["bed"]
	var z0: float = bed["z0"]
	var z1: float = bed["z1"]
	var fl: float = bed["floor"]
	var top: float = bed["top"]
	var yb: float = spec["yb"]
	var w := _w(0.0)
	var t := 0.05
	var R: float = spec["R"]
	var ra := R + float(spec.get("arch", 0.055))
	var az: float = spec["ra"]
	# The outer walls follow the body's side, with the rear arch cut.
	for s: float in [-1.0, 1.0]:
		var zs := []
		var z := z0
		while z < z1:
			zs.append(z)
			z += 0.04 if absf(z - az) < ra + 0.05 else 0.12
		zs.append(z1)
		var prev := []
		for zi: float in zs:
			var dz := zi - az
			var bottom := yb
			if absf(dz) < ra:
				bottom = maxf(yb, R + sqrt(ra * ra - dz * dz))
			var ring := [Vector3(s * (w - 0.03), bottom, zi), Vector3(s * (w + 0.004), bottom + 0.06, zi),
				Vector3(s * (w + 0.016), float(spec["line"]), zi), Vector3(s * (w + 0.004), top - 0.03, zi),
				Vector3(s * w, top, zi), Vector3(s * (w - t), top, zi), Vector3(s * (w - t), fl, zi)]
			if not prev.is_empty():
				for i in ring.size() - 1:
					var a: Vector3 = prev[i]
					var b: Vector3 = ring[i]
					var c: Vector3 = ring[i + 1]
					var d: Vector3 = prev[i + 1]
					var n := Vector3(s, 0, 0)
					if i == 0:
						n = Vector3(s, -1, 0).normalized()
					elif i == 4:
						n = Vector3.UP
					elif i == 5:
						n = Vector3(-s, 0, 0)
					var kit: MeshKit = k["paint"]
					kit.color = Color.WHITE
					kit.quad(a, b, c, d, n)
			prev = ring
		# The rear arch's lip and liner.
		var path := []
		for i in 25:
			var a := PI * float(i) / 24.0
			var y := R + sin(a) * ra
			if y < yb + 0.005:
				continue
			path.append(Vector3(s * (w + 0.008), y, az - cos(a) * ra))
		_tube(k["paint"], path, 0.012, Color.WHITE, 6)
		for i in 24:
			var a0 := PI * float(i) / 24.0
			var a1 := PI * float(i + 1) / 24.0
			var p0 := Vector3(0, R + sin(a0) * ra, az - cos(a0) * ra)
			var p1 := Vector3(0, R + sin(a1) * ra, az - cos(a1) * ra)
			var nn := Vector3(0, -sin((a0 + a1) * 0.5), cos((a0 + a1) * 0.5))
			var liner: MeshKit = k["rubber"]
			liner.color = Color(0.03, 0.03, 0.03)
			liner.quad(Vector3(s * (w - 0.3), p0.y, p0.z), Vector3(s * w, p0.y, p0.z), Vector3(s * w, p1.y, p1.z), Vector3(s * (w - 0.3), p1.y, p1.z), nn)
	# Floor (ribbed), front wall, tailgate.
	var floor_kit: MeshKit = k["satin"]
	floor_kit.color = Color(0.1, 0.1, 0.11)
	floor_kit.quad(Vector3(-(w - t), fl, z0), Vector3(w - t, fl, z0), Vector3(w - t, fl, z1 - t), Vector3(-(w - t), fl, z1 - t), Vector3.UP)
	for i in 6:
		var x := lerpf(-(w - t) + 0.12, (w - t) - 0.12, float(i) / 5.0)
		_pill(k["satin"], Vector3(x, fl + 0.01, (z0 + z1) * 0.5), Vector3(0.02, 0.012, (z1 - z0) * 0.48), Color(0.13, 0.13, 0.14), 4.0, Basis.IDENTITY, 6, 3)
	var pk: MeshKit = k["paint"]
	pk.color = Color.WHITE
	pk.quad(Vector3(-(w - t), fl, z0), Vector3(w - t, fl, z0), Vector3(w - t, top, z0), Vector3(-(w - t), top, z0), Vector3.BACK)
	pk.quad(Vector3(-w, yb + 0.12, z1), Vector3(w, yb + 0.12, z1), Vector3(w, top, z1), Vector3(-w, top, z1), Vector3.BACK)
	pk.quad(Vector3(-w, yb + 0.12, z1 - t), Vector3(w, yb + 0.12, z1 - t), Vector3(w, top, z1 - t), Vector3(-w, top, z1 - t), Vector3.FORWARD)
	pk.quad(Vector3(-w, top, z1 - t), Vector3(w, top, z1 - t), Vector3(w, top, z1), Vector3(-w, top, z1), Vector3.UP)
	pk.quad(Vector3(-w, yb + 0.12, z1 - t), Vector3(w, yb + 0.12, z1 - t), Vector3(w, yb + 0.12, z1), Vector3(-w, yb + 0.12, z1), Vector3.DOWN)
	# Tailgate handle and the bed rails' caps.
	_pill(k["chrome"], Vector3(0, top - 0.08, z1 + 0.008), Vector3(0.1, 0.022, 0.01), CHROME, 6.0, Basis.IDENTITY, 12, 3)
	for s: float in [-1.0, 1.0]:
		_pill(k["satin"], Vector3(s * (w - t * 0.5), top + 0.008, (z0 + z1) * 0.5), Vector3(t * 0.6, 0.01, (z1 - z0) * 0.5), BLACK, 6.0, Basis.IDENTITY, 8, 3)


func _rack() -> void:
	var roof: float = cab["roof"]
	var zb: float = cab["zb"]
	var zc: float = cab["zc"]
	for s: float in [-1.0, 1.0]:
		var x := s * (float(cab["wt"]) - 0.1)
		_tube(k["chrome"], [Vector3(x, roof + 0.07, zb + 0.15), Vector3(x, roof + 0.07, zc - 0.1)], 0.014, CHROME, 8)
		for z: float in [zb + 0.2, (zb + zc) * 0.5, zc - 0.15]:
			_pill(k["satin"], Vector3(x, roof + 0.04, z), Vector3(0.018, 0.03, 0.03), BLACK, 4.0, Basis.IDENTITY, 8, 3)
	for z: float in [zb + 0.5, zc - 0.5]:
		_tube(k["satin"], [Vector3(-(float(cab["wt"]) - 0.1), roof + 0.085, z), Vector3(float(cab["wt"]) - 0.1, roof + 0.085, z)], 0.012, BLACK, 6)


func _spoiler() -> void:
	var zr := _rear() - 0.08
	var y := _deck(zr)
	var w := _w(zr) - 0.1
	_pill(k["satin"], Vector3(0, y + 0.07, zr), Vector3(w, 0.012, 0.07), BLACK, 6.0, Basis(Vector3.RIGHT, 0.12), 16, 4)
	for s: float in [-1.0, 1.0]:
		_pill(k["satin"], Vector3(s * (w - 0.05), y + 0.035, zr), Vector3(0.012, 0.035, 0.04), BLACK, 4.0, Basis.IDENTITY, 8, 3)


func _police() -> void:
	var roof: float = cab["roof"]
	var zm := (float(cab["zb"]) + float(cab["zc"])) * 0.5 - 0.1
	_pill(k["satin"], Vector3(0, roof + 0.055, zm), Vector3(0.62, 0.025, 0.14), BLACK, 6.0, Basis.IDENTITY, 14, 4)
	_pill(k["lens"], Vector3(0, roof + 0.1, zm), Vector3(0.6, 0.042, 0.12), Color(0.85, 0.87, 0.9), 7.0, Basis.IDENTITY, 16, 4)
	for s: float in [-1.0, 1.0]:
		for i in 3:
			_pill(k["lens"], Vector3(s * (0.16 + 0.14 * i), roof + 0.1, zm - 0.122), Vector3(0.055, 0.03, 0.004), Color(0.92, 0.12, 0.1) if s < 0 else Color(0.12, 0.3, 0.98), 6.0, Basis.IDENTITY, 10, 3)
	# A navy and a blue pinstripe along under the windows.
	var z0 := float(cab["za"]) - 0.3
	var z1 := _rear() - 0.1
	for s: float in [-1.0, 1.0]:
		for st: Array in [[0.035, 0.008, Color(0.08, 0.13, 0.29)], [0.06, 0.005, Color(0.16, 0.39, 0.85)]]:
			var path := []
			var outs := []
			for i in 25:
				var z := lerpf(z0, z1, float(i) / 24.0)
				var y := _deck(z) - float(st[0])
				path.append(Vector3(s * _side_x(z, y), y, z))
				outs.append(Vector3(s, 0, 0))
			_ribbon(k["lens"], path, float(st[1]) * 2.0, outs, st[2], 0.002)
	# Spotlight on the driver's pillar.
	var sz := float(cab["za"]) + 0.3
	_pill(k["chrome"], Vector3(-(_side_x(sz, _deck(sz)) + 0.03), _deck(sz) + 0.1, sz), Vector3(0.05, 0.05, 0.07), CHROME, 2.5, Basis.IDENTITY, 12, 5)


# --- interior, wheels --------------------------------------------------------------------

func _interior() -> void:
	var inner := _kit("inner")
	var sp: Array = spec["seat"]
	var sx: float = sp[0]
	var sy: float = sp[1]
	var sz: float = sp[2]
	var cloth := Color(0.17, 0.16, 0.15)
	var dark := Color(0.08, 0.08, 0.085)
	for s: float in [-1.0, 1.0]:
		var x := s * absf(sx)
		_pill(inner, Vector3(x, sy - 0.05, sz - 0.04), Vector3(0.24, 0.07, 0.25), cloth, 5.0, Basis.IDENTITY, 12, 5)
		_pill(inner, Vector3(x, sy + 0.3, sz + 0.24), Vector3(0.23, 0.33, 0.07), cloth, 5.0, Basis(Vector3.RIGHT, -0.2), 12, 5)
		for b: float in [-1.0, 1.0]:
			_pill(inner, Vector3(x + b * 0.2, sy + 0.25, sz + 0.2), Vector3(0.04, 0.26, 0.08), cloth.darkened(0.15), 4.0, Basis(Vector3.RIGHT, -0.2), 8, 4)
		_pill(inner, Vector3(x, sy + 0.7, sz + 0.31), Vector3(0.12, 0.08, 0.05), cloth, 3.0, Basis.IDENTITY, 10, 4)
		# Door card.
		var dz := sz - 0.2
		_pill(inner, Vector3(s * (_w(dz) - 0.1), _deck(dz) - 0.15, dz), Vector3(0.03, 0.18, 0.5), dark, 6.0, Basis.IDENTITY, 8, 3)
	if float(cab["zc"]) - sz > 0.6:
		_pill(inner, Vector3(0, sy - 0.03, sz + 0.86), Vector3(0.68, 0.08, 0.24), cloth, 5.0, Basis.IDENTITY, 12, 4)
		_pill(inner, Vector3(0, sy + 0.28, sz + 1.1), Vector3(0.68, 0.3, 0.07), cloth, 5.0, Basis(Vector3.RIGHT, -0.18), 12, 4)
	var dz2 := float(cab["za"]) + 0.3
	var dy := _deck(dz2)
	_pill(inner, Vector3(0, dy - 0.03, dz2), Vector3(0.82, 0.08, 0.17), dark, 5.0, Basis.IDENTITY, 16, 4)
	_pill(inner, Vector3(sx, dy + 0.035, dz2 + 0.05), Vector3(0.2, 0.05, 0.08), dark, 4.0, Basis.IDENTITY, 10, 3)
	for i in 2:
		_disc(_kit("chrome"), Vector3(sx - 0.07 + 0.14 * i, dy + 0.035, dz2 + 0.131), Vector3(0, 0.3, 1).normalized(), 0.04, CHROME, 14)
		_disc(_kit("satin"), Vector3(sx - 0.07 + 0.14 * i, dy + 0.036, dz2 + 0.134), Vector3(0, 0.3, 1).normalized(), 0.033, Color(0.03, 0.03, 0.035), 14)
	_pill(inner, Vector3(0, sy - 0.02, sz + 0.0), Vector3(0.09, 0.1, 0.4), dark, 5.0, Basis.IDENTITY, 8, 4)
	_pill(inner, Vector3(0, sy - 0.24, sz + 0.2), Vector3(0.82, 0.02, 1.1), Color(0.07, 0.07, 0.07), 6.0, Basis.IDENTITY, 8, 3)
	var wc := Vector3(sx, sy + 0.33, sz - 0.42)
	var tilt := Basis(Vector3.RIGHT, -0.45)
	var path := []
	for i in 25:
		var a := TAU * float(i) / 24.0
		path.append(wc + tilt * Vector3(cos(a) * 0.18, sin(a) * 0.18, 0))
	_tube(inner, path, 0.016, Color(0.05, 0.05, 0.055), 8)
	for a: float in [0.0, PI, PI * 1.5]:
		_tube(inner, [wc, wc + tilt * Vector3(cos(a) * 0.17, sin(a) * 0.17, 0)], 0.012, Color(0.06, 0.06, 0.065), 6)
	_pill(_kit("chrome"), wc + tilt * Vector3(0, 0, 0.01), Vector3(0.045, 0.045, 0.02), CHROME, 2.5, tilt, 12, 4)
	_tube(inner, [wc, wc + tilt * Vector3(0, 0, -0.3)], 0.03, dark, 8)
	grips = [wc + tilt * Vector3(-0.18, 0.02, 0), wc + tilt * Vector3(0.18, 0.02, 0)]


## A wheel, outside face toward +x: a tyre with a rounded shoulder, tread
## and lettering ribs on the wall, a rim, and a brake behind.
func _wheel(tw: float) -> void:
	var R: float = spec["R"]
	var hw := tw * 0.5
	var rim_r := R * 0.66
	var tyre := _kit("rubber")
	tyre.color = RUBBER
	# Profile: inner bead, wall, shoulder, tread with grooves, back down.
	var prof := []
	var m := 18
	for i in m + 1:
		var a := -PI * 0.5 + PI * float(i) / m
		var e := 2.0 / 3.4
		var cx := signf(sin(a)) * pow(absf(sin(a)), e)
		var cr := pow(absf(cos(a)), e)
		var r := lerpf(rim_r - 0.005, R, cr)
		if absf(cx) < 0.75 and cr > 0.97:
			var g := absf(fmod(cx * 2.0 + 10.0, 1.0) - 0.5)
			if g < 0.08:
				r -= 0.008 # circumferential grooves
		prof.append(Vector2(-cx * hw, r))
	var segs := 36
	var rows := []
	var nrows := []
	for i in prof.size():
		var row := []
		var nrow := []
		var p: Vector2 = prof[i]
		var t2 := (prof[mini(i + 1, prof.size() - 1)] as Vector2) - (prof[maxi(i - 1, 0)] as Vector2)
		var n2 := Vector2(t2.y, -t2.x).normalized()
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
			tyre.quad_smooth(rows[i][j], rows[i][j2], rows[i + 1][j2], rows[i + 1][j], nrows[i][j], nrows[i][j2], nrows[i + 1][j2], nrows[i + 1][j], (nrows[i][j] as Vector3) + (nrows[i + 1][j] as Vector3))
	# Tread blocks across the face.
	for j in 36:
		var t := TAU * float(j) / 36.0
		var dir := Vector3(0, cos(t), sin(t))
		_pill(tyre, dir * (R - 0.002), Vector3(hw * 0.72, 0.006, 0.014), Color(0.05, 0.05, 0.055), 4.0, Basis(Vector3.RIGHT, t), 6, 2)
	var chrome := _kit("chrome")
	var satin := _kit("satin")
	var fx := hw * 0.62
	# The brake behind: a disc and a caliper.
	_disc(satin, Vector3(fx - 0.09, 0, 0), Vector3.RIGHT, R * 0.55, Color(0.32, 0.32, 0.33), 24)
	_pill(satin, Vector3(fx - 0.075, R * 0.38, -R * 0.2), Vector3(0.03, 0.06, 0.04), Color(0.55, 0.08, 0.06), 4.0, Basis.IDENTITY, 8, 3)
	# The rim's barrel, dark, then its face.
	_disc(satin, Vector3(fx - 0.11, 0, 0), Vector3.RIGHT, rim_r, Color(0.06, 0.06, 0.065), 28)
	var lip := []
	for i in 37:
		var a := TAU * float(i) / 36.0
		lip.append(Vector3(fx, cos(a) * (rim_r - 0.008), sin(a) * (rim_r - 0.008)))
	match str(spec.get("rims", "mag")):
		"hubcap":
			# A plastic wheel cover: silver, domed, eight slots round it and
			# the maker's centre.
			_disc(chrome, Vector3(fx - 0.004, 0, 0), Vector3.RIGHT, rim_r * 1.02, Color(0.62, 0.63, 0.64), 36, 0.03)
			for i in 8:
				var a := TAU * float(i) / 8.0
				var b := Basis(Vector3.RIGHT, a)
				_pill(satin, Vector3(fx + 0.012, 0, 0) + b * Vector3(0, rim_r * 0.62, 0), Vector3(0.006, rim_r * 0.2, 0.022), Color(0.04, 0.04, 0.045), 4.0, b, 8, 3)
				_pill(chrome, Vector3(fx + 0.02, 0, 0) + b * Vector3(0, rim_r * 0.38, 0), Vector3(0.004, rim_r * 0.12, 0.008), Color(0.72, 0.73, 0.74), 4.0, b, 6, 2)
			_pill(chrome, Vector3(fx + 0.024, 0, 0), Vector3(0.012, rim_r * 0.22, rim_r * 0.22), Color(0.7, 0.71, 0.72), 2.4, Basis.IDENTITY, 16, 4)
			_tube(satin, lip, 0.01, Color(0.08, 0.08, 0.085), 6)
		"mag":
			_tube(chrome, lip, 0.012, CHROME, 8)
			for i in 5:
				var a := TAU * float(i) / 5.0
				var b := Basis(Vector3.RIGHT, a)
				_pill(chrome, Vector3(fx - 0.01, 0, 0) + b * Vector3(0, rim_r * 0.5, 0), Vector3(0.018, rim_r * 0.42, 0.034), CHROME, 4.0, b, 10, 4)
			_pill(chrome, Vector3(fx, 0, 0), Vector3(0.025, rim_r * 0.26, rim_r * 0.26), CHROME, 2.4, Basis.IDENTITY, 18, 5)
		"slot":
			_tube(chrome, lip, 0.012, CHROME, 8)
			_disc(chrome, Vector3(fx - 0.02, 0, 0), Vector3.RIGHT, rim_r * 0.94, Color(0.72, 0.72, 0.72), 32, 0.012)
			for i in 5:
				var a := TAU * float(i) / 5.0 + 0.3
				_pill(satin, Vector3(fx - 0.006, cos(a) * rim_r * 0.58, sin(a) * rim_r * 0.58), Vector3(0.004, 0.045, 0.024), Color(0.03, 0.03, 0.035), 4.0, Basis(Vector3.RIGHT, a), 10, 3)
			_pill(chrome, Vector3(fx + 0.004, 0, 0), Vector3(0.02, rim_r * 0.24, rim_r * 0.24), CHROME, 2.4, Basis.IDENTITY, 16, 5)
		_:
			# A painted steel wheel, a chrome trim ring and a dome cap.
			_disc(satin, Vector3(fx - 0.03, 0, 0), Vector3.RIGHT, rim_r * 0.96, Color(0.2, 0.21, 0.22), 32, 0.02)
			_tube(chrome, lip, 0.014, CHROME, 8)
			for i in 6:
				var a := TAU * float(i) / 6.0
				_disc(satin, Vector3(fx - 0.006, cos(a) * rim_r * 0.62, sin(a) * rim_r * 0.62), Vector3.RIGHT, 0.022, Color(0.02, 0.02, 0.022), 10)
			_pill(chrome, Vector3(fx, 0, 0), Vector3(0.04, rim_r * 0.42, rim_r * 0.42), CHROME, 2.2, Basis.IDENTITY, 22, 6)


# --- lettering ---------------------------------------------------------------------------

	# Lug nuts round the cap, and the valve stem.
	var lugs := 5
	for i in lugs:
		var a := TAU * float(i) / lugs + 0.3
		var lp := Vector3(fx + 0.012, cos(a) * rim_r * 0.36, sin(a) * rim_r * 0.36)
		_pill(chrome, lp, Vector3(0.012, 0.011, 0.011), CHROME, 4.5, Basis.IDENTITY, 6, 3)
	_tube(satin, [Vector3(fx - 0.01, rim_r * 0.86, 0.0), Vector3(fx + 0.018, rim_r * 0.9, 0.0)], 0.004, Color(0.05, 0.05, 0.05), 5)
	_tyre_text(tyre, R, rim_r, hw * 0.98, (rim_r + R) * 0.5 + 0.004)


## Raised lettering round the outside wall, as on a real tyre and the best
## model tyres: the maker and the size, one letter at a time.
func _tyre_text(tyre: MeshKit, R: float, rim_r: float, wx: float, wall_r: float) -> void:
	var words := "ROADMASTER"
	var step := 0.2 * TAU / words.length()
	for i in words.length():
		var ch := words.substr(i, 1)
		if ch == " ":
			continue
		var a := PI * 0.5 + 0.9 - step * i
		var radial := Vector3(0, cos(a), sin(a))
		var tangent := Vector3(0, -sin(a), cos(a))
		# Letters face out (+x), upright along the radius, reading clockwise.
		var b := Basis(-tangent, radial, Vector3.RIGHT)
		_text(tyre, ch, Vector3(wx, 0, 0) + radial * wall_r, b, (R - rim_r) * 0.22, Color(0.14, 0.14, 0.145), 0.002)


func _lettering() -> void:
	var yb: float = spec["yb"]
	var by := yb + 0.1
	var py := lerpf(by, _deck(_rear() - 0.05), 0.42)
	var plate := str(spec.get("plate", ""))
	var plate_ink := Color(0.08, 0.14, 0.34)
	var back := Basis.IDENTITY
	var front := Basis(Vector3.UP, PI)
	var pk: MeshKit = k["print"]
	var pz := _rear() + 0.0205
	if spec.has("_rear_plate"):
		py = (spec["_rear_plate"] as Vector2).x
		pz = (spec["_rear_plate"] as Vector2).y + 0.0165
	if spec.get("front_plate", true):
		_text(pk, plate, Vector3(0, by - 0.006, _front() - 0.1), front, 0.062, plate_ink)
	_text(pk, plate, Vector3(0, py - 0.006, pz), back, 0.062, plate_ink)
	_text(pk, "PRINCE EDWARD ISLAND", Vector3(0, py + 0.035, pz), back, 0.014, Color(0.6, 0.12, 0.1))
	_text(pk, "THE GENTLE ISLAND", Vector3(0, py - 0.042, pz), back, 0.01, Color(0.15, 0.45, 0.25))
	# The model's name on the boot (or tailgate), in chrome; the maker's
	# on the grille badge.
	var bz := _rear() + 0.004 if not spec.has("bed") else float(spec["bed"]["z1"]) + 0.004
	var ydr := _deck(_rear() - 0.05)
	var bylab := lerpf(lerpf(by + 0.06, ydr, 0.55), ydr, 0.62) if not spec.has("bed") else float(spec["bed"]["top"]) - 0.16
	_text(k["chrome"], str(spec.get("badge", "")), Vector3(-_w(_rear() - 0.3) * 0.45, bylab, bz), back, 0.032, CHROME, 0.004)
	if str(spec.get("livery", "")) == "cps":
		var navy := Color(0.08, 0.13, 0.29)
		var dz := lerpf(float(cab["za"]) + 0.1, float(cab["b"]) + 0.04, 0.5)
		var y := lerpf(float(spec["line"]), _deck(dz), 0.15) - 0.11
		for s: float in [-1.0, 1.0]:
			var side := Basis(Vector3.UP, PI * 0.5 * s)
			_text(pk, "POLICE", Vector3(s * (_side_x(dz, y) + 0.004), y, dz), side, 0.13, navy)
			_text(pk, "CHARLATOWN", Vector3(s * (_side_x(dz, y - 0.11) + 0.004), y - 0.11, dz), side, 0.045, navy)
			var fz := float(spec["fa"]) - 0.45
			var fy := _deck(fz) - 0.13
			_text(pk, "12", Vector3(s * (_side_x(fz, fy) + 0.004), fy, fz), side, 0.09, navy)
			var rz := float(spec["ra"]) + 0.45
			var ry := _deck(rz) - 0.14
			_text(pk, "911", Vector3(s * (_side_x(rz, ry) + 0.004), ry, rz), side, 0.07, navy)
		var hz := lerpf(_front(), float(cab["za"]), 0.45)
		_text(pk, "POLICE", Vector3(0, _top_y(hz, 0.0) + 0.003, hz), Basis.from_euler(Vector3(-PI * 0.5, PI, 0.0)), 0.1, navy)


static var _font: Font


## Text as real geometry in a kit (part of the car's mesh, no draw call of
## its own): `at` is its centre, `basis` turns it (unturned it reads from
## +z), `height` is the capitals' height.
func _text(kit: MeshKit, text: String, at: Vector3, basis: Basis, height: float, col: Color, depth := 0.0015) -> void:
	if text == "":
		return
	if _font == null:
		_font = load("res://branding/fonts/LiberationSans-Bold.ttf")
	var tm := TextMesh.new()
	tm.font = _font
	tm.text = text
	tm.font_size = 64
	tm.pixel_size = height / 46.0
	tm.depth = depth
	tm.curve_step = 1.5 if height > 0.03 else 4.0
	var arr := tm.get_mesh_arrays()
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	kit.color = col
	var z := Vector2.ZERO
	if idx.is_empty():
		for i in v.size():
			idx.append(i)
	for i in range(0, idx.size(), 3):
		var a := at + basis * v[idx[i]]
		var b := at + basis * v[idx[i + 1]]
		var c := at + basis * v[idx[i + 2]]
		var na := basis * n[idx[i]]
		var nb := basis * n[idx[i + 1]]
		var nc := basis * n[idx[i + 2]]
		kit.tri_full(a, b, c, na + nb + nc, na, nb, nc, z, z, z, z, z, z)




# --- the detail pass -------------------------------------------------------------------------

## A round headlamp, as a model maker builds one: a chrome ring, a deep
## silvered reflector, a fluted lens and the bulb seen through it.
func _lamp_round(c: Vector3, r: float) -> void:
	var fwd := Vector3(0, 0, -1)
	_disc(k["chrome"], c, fwd, r, CHROME, 24, 0.006)
	_disc(k["chrome"], c + fwd * 0.004, fwd, r * 0.86, Color(0.55, 0.55, 0.55), 24, -0.018)
	_pill(k["lens"], c + fwd * 0.006, Vector3(0.012, 0.012, 0.012), Color(1.0, 0.97, 0.86), 2.0, Basis.IDENTITY, 8, 4)
	for i in 7:
		var x := (i - 3) * r * 0.24
		var h := sqrt(maxf(0.0, r * r * 0.7 - x * x))
		_pill(k["glass"], c + fwd * 0.012 + Vector3(x, 0, 0), Vector3(0.004, h, 0.004), Color(0.9, 0.92, 0.95, 0.35), 3.0, Basis.IDENTITY, 6, 3)
	_disc(k["glass"], c + fwd * 0.016, fwd, r * 0.88, Color(0.85, 0.9, 0.95, 0.22), 24, 0.012)


## A rectangular lamp: a chrome frame, a silvered reflector, lens sections
## (`cols`, left to right as seen) with dividers and flutes. `face` -1 the
## front (the lamp looks forward), +1 the back.
func _lamp_rect(c: Vector3, half: Vector2, face: float, cols: Array) -> void:
	var out := Vector3(0, 0, face)
	var flip := -face # the "left to right as seen" direction is -x from the front
	_pill(k["chrome"], c + out * 0.004, Vector3(half.x + 0.012, half.y + 0.012, 0.014), CHROME, 9.0, Basis.IDENTITY, 18, 4)
	_pill(k["chrome"], c + out * 0.01, Vector3(half.x, half.y, 0.01), Color(0.45, 0.45, 0.46), 9.0, Basis.IDENTITY, 18, 4)
	var n := cols.size()
	var sw := half.x * 2.0 / n
	for i in n:
		var x := -half.x + sw * (i + 0.5)
		var col: Color = cols[i]
		var pc := c + out * 0.018 + Vector3(x * flip, 0, 0)
		if col == LENS and face < 0.0:
			# A headlamp: the bulb inside a clear lens.
			_pill(k["lens"], pc - out * 0.006, Vector3(0.014, 0.014, 0.01), Color(1.0, 0.97, 0.86), 2.0, Basis.IDENTITY, 8, 3)
			_pill(k["glass"], pc, Vector3(sw * 0.48, half.y * 0.92, 0.006), Color(0.85, 0.9, 0.95, 0.3), 8.0, Basis.IDENTITY, 12, 3)
		else:
			_pill(k["lens"], pc, Vector3(sw * 0.48, half.y * 0.92, 0.006), col, 8.0, Basis.IDENTITY, 12, 3)
		for f in 4:
			var fx := x - sw * 0.36 + sw * 0.24 * f
			_pill(k["glass"], c + out * 0.026 + Vector3(fx * flip, 0, 0), Vector3(0.003, half.y * 0.85, 0.003), Color(1, 1, 1, 0.18), 3.0, Basis.IDENTITY, 5, 2)
		if i > 0:
			_pill(k["chrome"], c + out * 0.022 + Vector3((-half.x + sw * i) * flip, 0, 0), Vector3(0.004, half.y, 0.006), CHROME, 4.0, Basis.IDENTITY, 6, 2)


func _tag_index(tags: Array, tag: String) -> int:
	return tags.find(tag)


## The small parts that make a model: rubber seals round the glass, drip
## rails, side markers, the fuel flap, door locks, the bonnet badge,
## washer jets, mud flaps, and an underside you can look at.
func _details() -> void:
	var za: float = cab["za"]
	var zb: float = cab["zb"]
	var zc: float = cab["zc"]
	var zd: float = cab["zd"]
	var yb: float = spec["yb"]
	var seal := Color(0.035, 0.035, 0.04)
	# Seals round the windscreen and the back glass: along each side at the
	# roof-glass edge, and across the top and bottom.
	for span: Array in [[za + 0.07, zb - 0.05], [zc + 0.06, zd - 0.05]]:
		var z0: float = span[0]
		var z1: float = span[1]
		if z1 - z0 < 0.1:
			continue
		for s: float in [-1.0, 1.0]:
			var path := []
			for i in 17:
				var z := lerpf(z0, z1, float(i) / 16.0)
				var sec := _section(z)
				var p: Vector2 = sec[0][_tag_index(sec[1], "roof_glass")]
				path.append(Vector3(s * p.x, p.y + 0.003, z))
			_tube(k["rubber"], path, 0.009, seal, 6)
		for z: float in [z0, z1]:
			var sec := _section(z)
			var half: Array = sec[0]
			var i0 := _tag_index(sec[1], "roof_glass")
			var path := []
			for j in range(half.size() - 1, i0 - 1, -1):
				var p: Vector2 = half[j]
				path.push_front(Vector3(-p.x, p.y + 0.003, z))
				if j != half.size() - 1:
					path.append(Vector3(p.x, p.y + 0.003, z))
			_tube(k["rubber"], path, 0.009, seal, 6)
	# Drip rails along the roof edge, in chrome.
	var rail_kit: MeshKit = k["chrome"] if str(spec.get("bumper", "")).begins_with("chrome") else k["satin"]
	for s: float in [-1.0, 1.0]:
		var path := []
		for i in 25:
			var z := lerpf(za + 0.25, zd - 0.12, float(i) / 24.0)
			if _cabin_h(z) < 0.3:
				continue
			var sec := _section(z)
			var p: Vector2 = sec[0][_tag_index(sec[1], "rail")]
			path.append(Vector3(s * (p.x + 0.006), p.y + 0.004, z))
		if path.size() > 1:
			_tube(rail_kit, path, 0.007, CHROME if rail_kit == k["chrome"] else BLACK, 6)
	for s: float in [-1.0, 1.0]:
		# Side markers: amber at the front corner, red at the back.
		var fz := _front() + 0.28
		var fy := lerpf(yb + 0.1, _deck(fz), 0.55)
		_pill(k["lens"], Vector3(s * (_side_x(fz, fy) + 0.003), fy, fz), Vector3(0.006, 0.022, 0.05), AMBER, 6.0, Basis.IDENTITY, 10, 3)
		var rz := _rear() - 0.25
		var ry := lerpf(yb + 0.1, _deck(rz), 0.55)
		_pill(k["lens"], Vector3(s * (_side_x(rz, ry) + 0.003), ry, rz), Vector3(0.006, 0.022, 0.05), TAIL, 6.0, Basis.IDENTITY, 10, 3)
		# Door locks beside the handles.
		var hz := (float(cab["b"]) + 0.04 if cab.has("b") else zc + 0.25) - 0.2
		var hy := _deck(hz) - 0.075
		_disc(k["chrome"], Vector3(s * (_side_x(hz, hy) + 0.008), hy, hz + 0.1), Vector3(s, 0, 0), 0.01, CHROME, 10, 0.002)
	if spec.get("moulding", false):
		for s2: float in [-1.0, 1.0]:
			# A black rubbing strip along the doors, and dark grey sills.
			var mz0 := float(spec["fa"]) + float(spec["R"]) + 0.12
			var mz1 := float(spec["ra"]) - float(spec["R"]) - 0.14
			var my := lerpf(yb, float(spec["line"]), 0.62)
			var strip := []
			for i in 13:
				var z := lerpf(mz0, mz1, float(i) / 12.0)
				strip.append(Vector3(s2 * (_side_x(z, my) + 0.008), my, z))
			_tube(k["satin"], strip, 0.016, Color(0.06, 0.06, 0.065), 6)
			var sill := []
			for i in 13:
				var z := lerpf(mz0 - 0.03, mz1 + 0.03, float(i) / 12.0)
				sill.append(Vector3(s2 * (_side_x(z, yb + 0.05) + 0.004), yb + 0.05, z))
			_tube(k["satin"], sill, 0.032, Color(0.2, 0.2, 0.21), 8)
	# The fuel flap on the right rear quarter: a seam and a chrome cap.
	if not spec.has("bed"):
		var qz := float(spec["ra"]) - float(spec["R"]) - 0.25
		var qy := _deck(qz) - 0.1
		var qx := _side_x(qz, qy) + 0.003
		var ring := []
		var outs := []
		for i in 21:
			var a := TAU * i / 20.0
			ring.append(Vector3(qx, qy + sin(a) * 0.055, qz + cos(a) * 0.055))
			outs.append(Vector3.RIGHT)
		_ribbon(k["rubber"], ring, 0.004, outs, GAP, 0.0015)
		_disc(k["chrome"], Vector3(qx + 0.003, qy, qz), Vector3.RIGHT, 0.012, CHROME, 10, 0.002)
	# The bonnet badge and the washer jets.
	var bz := _front() + 0.14
	_pill(k["chrome"], Vector3(0, _top_y(bz, 0.0) + 0.008, bz), Vector3(0.035, 0.008, 0.02), CHROME, 3.0, Basis.IDENTITY, 12, 4)
	for x: float in [-0.25, 0.25]:
		var jz := za - 0.12
		_pill(k["satin"], Vector3(x, _top_y(jz, x) + 0.006, jz), Vector3(0.008, 0.006, 0.012), BLACK, 3.0, Basis.IDENTITY, 6, 3)
	# Underneath: a floor pan, the exhaust running back, the fuel tank and
	# the rear axle, for the low shots.
	var fl := yb + 0.02
	var under: MeshKit = k["satin"]
	under.color = Color(0.06, 0.06, 0.065)
	var w := _w(0.0) - 0.12
	under.quad(Vector3(-w, fl, _front() + 0.3), Vector3(w, fl, _front() + 0.3), Vector3(w, fl, _rear() - 0.3), Vector3(-w, fl, _rear() - 0.3), Vector3.DOWN)
	_tube(k["satin"], [Vector3(0.1, fl - 0.04, za), Vector3(0.12, fl - 0.05, 0.6), Vector3(-_w(_rear() - 0.4) * 0.55, yb + 0.02, _rear() - 0.12)], 0.028, Color(0.18, 0.17, 0.16), 8)
	_pill(k["satin"], Vector3(0, fl - 0.05, float(spec["ra"]) - 0.55), Vector3(0.45, 0.06, 0.2), Color(0.09, 0.09, 0.1), 5.0, Basis.IDENTITY, 12, 4)
	_tube(k["satin"], [Vector3(-_w(float(spec["ra"])) + 0.2, float(spec["R"]), float(spec["ra"])), Vector3(_w(float(spec["ra"])) - 0.2, float(spec["R"]), float(spec["ra"]))], 0.04, Color(0.1, 0.1, 0.11), 10)


## Where a tagged point of the section is at z, on side s (x signed).
func _at_tag(z: float, tag: String, s: float) -> Vector3:
	var sec := _section(z)
	var p: Vector2 = sec[0][_tag_index(sec[1], tag)]
	return Vector3(s * p.x, p.y, z)


## Definition: the lines a real car's panels and glass make. Door shut
## lines carried up round the window frames to the roof, the gap along the
## bottom of the doors, recesses behind the handles, chrome frames round
## every side window with the pillars' edges and the front quarter vent,
## the roof's joins front and back, and a sunroof.
func _definition() -> void:
	var yb: float = spec["yb"]
	var za: float = cab["za"]
	var zb: float = cab["zb"]
	var zc: float = cab["zc"]
	var zd: float = cab["zd"]
	var chrome := str(spec.get("bumper", "")).begins_with("chrome")
	var fk: MeshKit = k["chrome"] if chrome else k["satin"]
	var fcol := CHROME if chrome else BLACK
	var doors := [za + 0.1]
	if cab.has("b"):
		doors.append(float(cab["b"]) + 0.04)
		if cab.has("d"):
			doors.append(float(cab["d"]) - 0.03)
		else:
			doors.append(minf(float(spec["ra"]) - float(spec["R"]) - 0.1, zd - 0.06))
	else:
		doors.append(float(cab["zc"]) + (0.0 if spec.has("bed") else 0.25))
	var z_lo: float = doors[0]
	var z_hi: float = doors[-1]
	for s: float in [-1.0, 1.0]:
		var out := Vector3(s, 0, 0)
		# Shut lines up through the window frames to the roof rail, where
		# there's a cabin over the seam.
		for dz: float in doors:
			if _cabin_h(dz) < 0.3:
				continue
			var path := []
			var outs := []
			for tag: String in ["belt", "glass_low", "glass_high", "rail"]:
				var p := _at_tag(dz, tag, s)
				path.append(p + out * 0.004)
				outs.append(out)
			_ribbon(k["rubber"], path, 0.006, outs, GAP)
		# The gap along the bottom of the doors, just above the sill.
		var bottom := []
		var bo := []
		var n := 24
		for i in n + 1:
			var z := lerpf(z_lo, z_hi, float(i) / n)
			var y := maxf(yb + 0.075, _arch_y(z) + 0.03)
			bottom.append(Vector3(s * (_side_x(z, y) + 0.001), y, z))
			bo.append(out)
		_ribbon(k["rubber"], bottom, 0.005, bo, GAP)
		# A recess behind each handle: a dark dish the fingers go in.
		for i in doors.size() - 1:
			var hz: float = float(doors[i + 1]) - 0.2
			var hy := _deck(hz) - 0.075
			_pill(k["satin"], Vector3(s * (_side_x(hz, hy) + 0.001), hy - 0.004, hz), Vector3(0.004, 0.022, 0.085), Color(0.05, 0.05, 0.055), 4.0, Basis.IDENTITY, 10, 3)
		# Window frames: an edge up each pillar (front, rear, the B and D
		# pillars' sides), so every pane is framed.
		var edges := [_side_from() + 0.01, _side_to() - 0.01]
		for key: String in ["b", "d"]:
			if cab.has(key):
				edges.append(float(cab[key]) - 0.052)
				edges.append(float(cab[key]) + 0.052)
		for ez: float in edges:
			if _cabin_h(ez) < 0.3:
				continue
			var a := _at_tag(ez, "glass_low", s)
			var b := _at_tag(ez, "glass_high", s)
			_tube(fk, [a + out * 0.006, b + out * 0.006], 0.006, fcol, 6)
		# The front quarter vent: a divider in the front door's glass.
		var vz := _side_from() + 0.2
		if _cabin_h(vz) > 0.3 and not spec.has("bed"):
			var a2 := _at_tag(vz, "glass_low", s)
			var b2 := _at_tag(vz + 0.05, "glass_high", s)
			_tube(fk, [a2 + out * 0.007, b2 + out * 0.007], 0.005, fcol, 6)
	# The roof: where it joins the windscreen and back-glass frames, a line
	# across from rail to rail.
	for z: float in [zb + 0.03, zc - 0.03]:
		if _cabin_h(z) < 0.3:
			continue
		var sec := _section(z)
		var half: Array = sec[0]
		var i0 := _tag_index(sec[1], "rail")
		var path := []
		var outs := []
		for j in range(i0, half.size()):
			var p: Vector2 = half[j]
			path.push_front(Vector3(-p.x, p.y + 0.002, z))
			outs.push_front(Vector3.UP)
			if j != half.size() - 1:
				path.append(Vector3(p.x, p.y + 0.002, z))
				outs.append(Vector3.UP)
		_ribbon(k["rubber"], path, 0.005, outs, GAP)
	# A sunroof: a panel of dark glass in a seam, set into the roof.
	if spec.get("sunroof", false):
		var z0 := zb + 0.22
		var z1 := minf(zb + 0.72, zc - 0.15)
		var hw := 0.36
		var loop := []
		var lo := []
		for c: Vector2 in [Vector2(-hw, z0), Vector2(hw, z0), Vector2(hw, z1), Vector2(-hw, z1), Vector2(-hw, z0)]:
			loop.append(Vector3(c.x, _top_y(c.y, c.x) + 0.002, c.y))
			lo.append(Vector3.UP)
		var dense := []
		var dn := []
		for i in loop.size() - 1:
			for t in 6:
				var a: Vector3 = (loop[i] as Vector3).lerp(loop[i + 1], t / 6.0)
				a.y = _top_y(a.z, a.x) + 0.002
				dense.append(a)
				dn.append(Vector3.UP)
		dense.append(dense[0])
		dn.append(Vector3.UP)
		_ribbon(k["rubber"], dense, 0.008, dn, GAP)
		var g: MeshKit = k["glass"]
		g.color = Color(0.05, 0.06, 0.07, 0.88)
		var steps := 6
		for i in steps:
			var za2 := lerpf(z0 + 0.01, z1 - 0.01, float(i) / steps)
			var zb2 := lerpf(z0 + 0.01, z1 - 0.01, float(i + 1) / steps)
			var x := hw - 0.01
			g.quad(Vector3(-x, _top_y(za2, -x) + 0.003, za2), Vector3(x, _top_y(za2, x) + 0.003, za2),
				Vector3(x, _top_y(zb2, x) + 0.003, zb2), Vector3(-x, _top_y(zb2, -x) + 0.003, zb2), Vector3.UP)


# --- the 1990s car's ends: body-colour bumpers, swept lamps -----------------------------

## Where the nose (or the tail) is at (x, y): the first section, coming in
## from that end, that reaches out to x at height y.
func _nose_z(x: float, y: float, front := true) -> float:
	var z0 := _front() if front else _rear()
	var dir := 1.0 if front else -1.0
	for i in 120:
		var z := z0 + dir * 0.004 * i
		if _side_x(z, y) >= absf(x) - 0.001:
			return z
	return z0 + dir * 0.48


## A lamp laid on the curve of a corner: centred at x on the face at
## height y, its long axis following the corner, half sizes h (along,
## up, depth).
func _corner_basis(x: float, y: float, front: bool) -> Basis:
	var z1 := _nose_z(x - 0.06 * signf(x), y, front)
	var z2 := _nose_z(x + 0.06 * signf(x), y, front)
	var d := Vector3(0.12 * signf(x), 0.0, z2 - z1).normalized()
	return Basis(d, Vector3.UP, d.cross(Vector3.UP))


func _ends_modern() -> void:
	var yb: float = spec["yb"]
	var ydf := _deck(_front() + 0.12)
	var ydr := _deck(_rear() - 0.1)
	var wf := _w(_front() + 0.5)
	var wr := _w(_rear() - 0.5)
	var fwd := Vector3(0, 0, -1)
	# The headlamps: big clear lenses swept back round the corners, a
	# silvered reflector and a projector bowl inside, an amber corner.
	var ly := ydf - 0.14
	for s: float in [-1.0, 1.0]:
		var lx := s * wf * 0.6
		var lz := _nose_z(lx, ly)
		var b := _corner_basis(lx, ly, true)
		var c := Vector3(lx, ly, lz + 0.035)
		_pill(k["chrome"], c - b.z * 0.01, Vector3(0.235, 0.085, 0.055), Color(0.72, 0.72, 0.72), 5.0, b, 18, 4)
		_disc(k["chrome"], c - b.z * 0.05 - b.x * 0.07 * s, -b.z, 0.055, CHROME, 18, -0.025)
		_pill(k["lens"], c - b.z * 0.055 - b.x * 0.07 * s, Vector3(0.014, 0.014, 0.014), Color(1.0, 0.97, 0.88), 2.0, Basis.IDENTITY, 8, 3)
		_disc(k["chrome"], c - b.z * 0.05 + b.x * 0.06 * s, -b.z, 0.045, CHROME.darkened(0.1), 16, -0.02)
		_pill(k["lens"], c - b.z * 0.048 + b.x * 0.17 * s + Vector3(0, -0.035, 0), Vector3(0.045, 0.03, 0.01), AMBER, 6.0, b, 10, 3)
		_pill(k["glass"], c - b.z * 0.064, Vector3(0.235, 0.083, 0.014), Color(0.88, 0.92, 0.96, 0.22), 6.0, b, 18, 4)
	# The grille: a black slot between the lamps under a lip, the badge.
	var gz := _nose_z(0.0, ly)
	_pill(k["satin"], Vector3(0, ly - 0.005, gz - 0.004), Vector3(wf * 0.3, 0.038, 0.02), Color(0.02, 0.02, 0.022), 7.0, Basis.IDENTITY, 16, 4)
	for i in 3:
		_pill(k["satin"], Vector3(0, ly - 0.03 + 0.025 * i, gz - 0.014), Vector3(wf * 0.29, 0.004, 0.006), Color(0.12, 0.12, 0.13), 4.0, Basis.IDENTITY, 6, 2)
	_pill(k["chrome"], Vector3(0, ly - 0.003, gz - 0.028), Vector3(0.042, 0.03, 0.007), CHROME, 2.0, Basis.IDENTITY, 16, 4)
	# The bumper: its shut line across the face under the lamps, a wide
	# black intake with slats, the small slots at the corners.
	var by := ly - 0.1
	var line := []
	var lo := []
	for i in 25:
		var x := lerpf(-wf * 0.9, wf * 0.9, float(i) / 24.0)
		line.append(Vector3(x, by, _nose_z(x, by) - 0.002))
		lo.append(fwd)
	_ribbon(k["rubber"], line, 0.006, lo, GAP)
	var iy := yb + 0.13
	var iz := _nose_z(0.0, iy)
	_pill(k["satin"], Vector3(0, iy, iz - 0.004), Vector3(wf * 0.42, 0.06, 0.03), Color(0.03, 0.03, 0.035), 6.0, Basis.IDENTITY, 18, 4)
	for i in 4:
		_pill(k["satin"], Vector3(0, iy - 0.042 + 0.028 * i, iz - 0.03), Vector3(wf * 0.4, 0.005, 0.008), Color(0.11, 0.11, 0.12), 4.0, Basis.IDENTITY, 6, 2)
	for s: float in [-1.0, 1.0]:
		var sx := s * wf * 0.72
		var sb := _corner_basis(sx, iy + 0.01, true)
		_pill(k["satin"], Vector3(sx, iy + 0.01, _nose_z(sx, iy + 0.01) - 0.004), Vector3(0.04, 0.022, 0.02), Color(0.03, 0.03, 0.035), 6.0, sb, 10, 3)
	# The tail lamps: red wrapping round the corners, amber and white
	# inboard, under the boot lid's edge; the boot lid's shut line.
	var ty := ydr - 0.1
	for s: float in [-1.0, 1.0]:
		var tx := s * wr * 0.62
		var tz := _nose_z(tx, ty, false)
		var b := _corner_basis(tx, ty, false)
		if b.z.z < 0.0:
			b = Basis(-b.x, b.y, -b.z)
		var c := Vector3(tx, ty, tz - 0.03)
		var ts: Array = spec.get("tail_size", [0.24, 0.065])
		var hl := float(ts[0]) / 0.24
		var hh := float(ts[1])
		_pill(k["satin"], c, Vector3(0.24 * hl, hh, 0.055), Color(0.05, 0.05, 0.055), 5.0, b, 16, 4)
		_pill(k["lens"], c + b.z * 0.045 + b.x * 0.06 * hl * s, Vector3(0.16 * hl, hh - 0.008, 0.014), TAIL, 6.0, b, 16, 4)
		_pill(k["lens"], c + b.z * 0.045 - b.x * 0.13 * hl * s, Vector3(0.05 * hl, hh - 0.008, 0.014), AMBER, 6.0, b, 10, 4)
		_pill(k["lens"], c + b.z * 0.046 - b.x * 0.2 * hl * s, Vector3(0.028 * hl, hh - 0.008, 0.014), LENS, 6.0, b, 8, 4)
	var rline := []
	var ro := []
	for i in 25:
		var x := lerpf(-wr * 0.9, wr * 0.9, float(i) / 24.0)
		rline.append(Vector3(x, ty - 0.085, _nose_z(x, ty - 0.085, false) + 0.002))
		ro.append(Vector3.BACK)
	_ribbon(k["rubber"], rline, 0.006, ro, GAP)
	# The plate on the boot lid between the lamps, its lamp, the exhaust.
	var py := ty - 0.01
	var pz := _nose_z(0.0, py, false)
	spec["_rear_plate"] = Vector2(py, pz)
	_pill(k["satin"], Vector3(0, py, pz + 0.004), Vector3(0.19, 0.065, 0.008), BLACK, 8.0, Basis.IDENTITY, 12, 3)
	_pill(k["lens"], Vector3(0, py, pz + 0.012), Vector3(0.17, 0.052, 0.004), Color(0.92, 0.92, 0.88), 8.0, Basis.IDENTITY, 12, 3)
	_tube(k["chrome"], [Vector3(-wr * 0.55, yb + 0.03, _rear() - 0.2), Vector3(-wr * 0.55, yb + 0.03, _nose_z(-wr * 0.55, yb + 0.06, false) + 0.04)], 0.026, CHROME, 10)
