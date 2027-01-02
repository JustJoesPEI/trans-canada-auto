class_name MarkerModel
extends RefCounted
## What someone holds up to fire: each weapon its own model (the Islander,
## the Farmhand, the Lobbyist, Tourist Season, a jar of Mustard Pickles),
## and what a reload puts in it (a paint pod, a paint bomb). Each is built
## once and shared by everyone holding one: one surface on a shared
## material, vertex colours, shared vertices and automatic LODs
## (docs/models.md), at most 1,000 triangles (tools/model_budget.gd).
##
## Built like the real thing, simplified one way (docs/style.md, "Props and
## models"): the parts that make each read at a glance across a lot. The
## Islander is the rental-field marker everyone starts with (black body, an
## egg hopper, the steel tank for a stock); the Farmhand a pump gun with a
## walnut stock and fore-end, a stick feed and a scope; the Lobbyist an
## expensive electronic marker in navy with gold trim and a big hopper; Tourist
## Season a four-round drum launcher in hunter's blaze orange (it's open
## season); the Mustard Pickles a jar of them, gold lid and all.
##
## A weapon's own space: the muzzle points along -Z, up is +Y, and the origin
## is where the right hand holds the grip. The left hand goes on its
## foregrip (`spec(id).foregrip`). A jar's origin is its middle, in the palm.

## The Islander's left-hand spot and hopper mouth (other weapons: `spec`).
const FOREGRIP := Vector3(0.0, -0.01, -0.25)
const HOPPER_TOP := Vector3(0.0, 0.232, -0.035)
## A paint pod's length (its own space: the open end at the origin, the
## tube along +Y, so held upright it hangs from the fingers).
const POD_LENGTH := 0.12
## A paint bomb's length (the same way up: its base at the origin).
const BOMB_LENGTH := 0.085
## How far back the Farmhand's pump slides (m).
const PUMP_TRAVEL := 0.065

const POD := Color(0.82, 0.84, 0.86)
const BODY := Color(0.07, 0.07, 0.08)
const TRIM := Color(0.2, 0.21, 0.23)
const RUBBER := Color(0.12, 0.12, 0.12)
const HOPPER := Color(0.95, 0.62, 0.08)
const HOPPER_LID := Color(0.16, 0.16, 0.17)
const TANK := Color(0.55, 0.57, 0.6)
const STEEL := Color(0.36, 0.37, 0.39)
const BLUED := Color(0.1, 0.11, 0.14)
const WALNUT := Color(0.42, 0.24, 0.12)
const WALNUT_DARK := Color(0.3, 0.17, 0.09)
const BRASS := Color(0.78, 0.6, 0.25)
const NAVY := Color(0.1, 0.16, 0.3)
const GOLD := Color(0.86, 0.66, 0.2)
const SMOKE := Color(0.2, 0.24, 0.3)
const CARBON := Color(0.15, 0.15, 0.16)
const BLAZE := Color(0.96, 0.4, 0.04)
const BORE := Color(0.03, 0.03, 0.03)
const BOMB_SHELL := Color(0.9, 0.88, 0.82)
const JAR_GLASS := Color(0.74, 0.8, 0.72)
const PICKLES := Color(0.86, 0.66, 0.1)
const JAR_LID := Color(0.78, 0.62, 0.22)
const LABEL := Color(0.94, 0.9, 0.8)
const LABEL_RED := Color(0.72, 0.15, 0.12)
const LABEL_GREEN := Color(0.2, 0.42, 0.2)

## Each weapon's held points and how it's reloaded (HumanoidModel):
##   muzzle       where the shot leaves (PaintMarker.muzzle_of)
##   grip         the middle of the grip the right hand holds (and
##   grip_axis    its slope, down it), if not the usual pistol grip
##   foregrip     where the left hand holds it (the middle of that grip;
##   fore_axis    along it: down a vertical grip, or along the barrel)
##   hopper_top   where a reload goes in (a pod is poured, a bomb pushed)
##   reload       "pod" (poured into the hopper), "bomb" (pushed into the
##                drum, one at a time) or "" (carried: the jars)
##   loads        pods or bombs a reload takes
##   pump         the fore-end is worked after each shot (the Farmhand)
##   throw        thrown from the hand, not fired (the jars)
##   recoil       how hard a shot pushes it back into the shoulder (1 the Islander)
##   shoulder     how far forward of the shoulder it sits (m; a long gun
##                further back, its stock in the shoulder)
const SPECS := {
	"islander": {
		"muzzle": Vector3(0.0, 0.07, -0.535), "foregrip": FOREGRIP, "hopper_top": HOPPER_TOP,
		"reload": "pod", "loads": 1, "recoil": 1.0, "shoulder": 0.24,
	},
	"farmhand": {
		"muzzle": Vector3(0.0, 0.07, -0.69), "foregrip": Vector3(0.0, 0.043, -0.3), "fore_axis": Vector3.FORWARD,
		"grip": Vector3(0.0, -0.03, 0.032), "grip_axis": Vector3(0.0, -1.0, 0.2),
		"hopper_top": Vector3(-0.064, 0.178, -0.045),
		"reload": "pod", "loads": 1, "pump": true, "recoil": 1.5, "shoulder": 0.2,
	},
	"lobbyist": {
		"muzzle": Vector3(0.0, 0.075, -0.49), "foregrip": Vector3(0.0, -0.015, -0.27),
		"hopper_top": Vector3(0.0, 0.27, -0.045),
		"reload": "pod", "loads": 2, "recoil": 0.45, "shoulder": 0.24,
	},
	"tourist_season": {
		"muzzle": Vector3(0.0, 0.12, -0.6), "foregrip": Vector3(0.0, 0.01, -0.33),
		"hopper_top": Vector3(-0.045, 0.08, 0.0),
		"reload": "bomb", "loads": 4, "recoil": 2.2, "shoulder": 0.2,
	},
	"jam_jars": {
		"muzzle": Vector3.ZERO, "foregrip": Vector3.ZERO, "hopper_top": Vector3.ZERO,
		"reload": "", "loads": 0, "throw": true, "recoil": 0.0, "shoulder": 0.24,
	},
}

static var _meshes := {}
static var _pod_mesh: ArrayMesh
static var _bomb_mesh: ArrayMesh
static var _pump_mesh: ArrayMesh


## A weapon's held points (the Islander's for one it doesn't know).
static func spec(id: String) -> Dictionary:
	return SPECS.get(id, SPECS["islander"])


## The Islander, or with `scoped` the Farmhand (what officers and the
## older callers ask for).
static func mesh(scoped := false) -> ArrayMesh:
	return mesh_for("farmhand" if scoped else "islander")


## The model of weapon `id`, built the first time it's asked for.
static func mesh_for(id: String) -> ArrayMesh:
	if not SPECS.has(id):
		id = "islander"
	if _meshes.has(id):
		return _meshes[id]
	var kit := MeshKit.new()
	kit.use_color = true
	match id:
		"farmhand":
			_farmhand(kit)
		"lobbyist":
			_lobbyist(kit)
		"tourist_season":
			_tourist_season(kit)
		"jam_jars":
			_jar(kit)
		_:
			_islander(kit)
	var m := ModelLod.finish_kits([[kit, CarBuilder.material("satin")]])
	_meshes[id] = m
	return m


# --- the weapons ------------------------------------------------------------------------------

## The stock marker: a black body, the barrel with a wider tip, an orange
## egg hopper on a feed neck, a vertical foregrip clamped under the barrel,
## and the steel tank screwed in at the back for a stock.
static func _islander(kit: MeshKit) -> void:
	# The body, its front corner cut, and the bolt cap at the back.
	TruckBuilder.profile(kit, -0.018, 0.018, Vector2(-0.17, 0.035), Vector2(0.05, 0.035), Vector2(0.05, 0.1), Vector2(-0.145, 0.1), BODY, 0.004)
	_lathe(kit, Vector3(0.0, 0.07, 0.05), Vector3.BACK, [[0.0, 0.017, TRIM], [0.014, 0.017, TRIM], [0.02, 0.012, TRIM]], 10)
	# The barrel: threaded in, plain, then the tip.
	_lathe(kit, Vector3(0.0, 0.07, -0.17), Vector3.FORWARD, [
		[0.0, 0.018, TRIM], [0.03, 0.018, TRIM], [0.034, 0.0135, TRIM], [0.33, 0.0135, TRIM],
		[0.33, 0.017, BODY], [0.365, 0.017, BODY], [0.365, 0.009, BORE]], 10)
	# The feed neck and the egg hopper on it, its lid on top.
	TruckBuilder.cylinder(kit, Vector3(0.0, 0.098, -0.04), Vector3(0.0, 0.135, -0.04), 0.017, TRIM, 10)
	_egg(kit, Vector3(0.0, 0.178, -0.025), Vector3(0.052, 0.052, 0.088), HOPPER, Basis(Vector3.RIGHT, 0.12), 6, 12)
	_egg(kit, Vector3(0.0, 0.222, -0.035), Vector3(0.034, 0.012, 0.048), HOPPER_LID, Basis(Vector3.RIGHT, 0.12), 3, 10)
	# The grip and its rubber panels, the trigger guard and the trigger.
	_grip(kit, BODY, RUBBER)
	TruckBuilder.box(kit, Vector3(0.0, -0.006, -0.045), Vector3(0.012, 0.008, 0.075), BODY)
	TruckBuilder.box(kit, Vector3(0.0, 0.012, -0.081), Vector3(0.012, 0.043, 0.008), BODY)
	TruckBuilder.block(kit, [
		Vector3(-0.004, 0.0, -0.044), Vector3(0.004, 0.0, -0.044), Vector3(0.004, 0.035, -0.05), Vector3(-0.004, 0.035, -0.05),
		Vector3(-0.004, 0.0, -0.036), Vector3(0.004, 0.0, -0.036), Vector3(0.004, 0.035, -0.04), Vector3(-0.004, 0.035, -0.04),
	], TRIM)
	# The foregrip: a clamp round the barrel and the grip down from it.
	TruckBuilder.box(kit, Vector3(0.0, 0.052, -0.25), Vector3(0.03, 0.034, 0.045), BODY)
	TruckBuilder.block(kit, [
		Vector3(-0.013, -0.05, -0.238), Vector3(0.013, -0.05, -0.238), Vector3(0.013, 0.036, -0.232), Vector3(-0.013, 0.036, -0.232),
		Vector3(-0.013, -0.05, -0.266), Vector3(0.013, -0.05, -0.266), Vector3(0.013, 0.036, -0.27), Vector3(-0.013, 0.036, -0.27),
	], RUBBER)
	# The air: the regulator, then the tank back along the forearm to the
	# shoulder, domed at the end, a gauge on the regulator.
	TruckBuilder.box(kit, Vector3(0.0, 0.02, 0.03), Vector3(0.03, 0.03, 0.05), BODY)
	_lathe(kit, Vector3(0.0, 0.02, 0.055), Vector3.BACK, [
		[0.0, 0.02, TRIM], [0.02, 0.02, TRIM], [0.024, 0.03, TANK], [0.2, 0.03, TANK], [0.22, 0.024, TANK], [0.232, 0.012, TANK]], 12)
	TruckBuilder.cylinder(kit, Vector3(0.019, 0.02, 0.065), Vector3(0.027, 0.02, 0.065), 0.009, TRIM, 8)


## The pump gun: a blued receiver, a long barrel with a wider crown, the
## pump's rail under it (the fore-end itself is `pump_mesh`, worked after
## each shot), a walnut stock with a black butt pad, the stick feed out
## of the top left, and the scope on two rings.
static func _farmhand(kit: MeshKit) -> void:
	TruckBuilder.profile(kit, -0.017, 0.017, Vector2(-0.16, 0.038), Vector2(0.045, 0.038), Vector2(0.045, 0.098), Vector2(-0.14, 0.098), BLUED, 0.004)
	_lathe(kit, Vector3(0.0, 0.07, -0.16), Vector3.FORWARD, [
		[0.0, 0.017, BLUED], [0.03, 0.017, BLUED], [0.034, 0.012, BLUED], [0.5, 0.012, BLUED],
		[0.5, 0.015, BLUED], [0.53, 0.015, BLUED], [0.53, 0.008, BORE]], 10)
	# The pump rail, and the brass bolt knob on the right.
	TruckBuilder.cylinder(kit, Vector3(0.0, 0.043, -0.16), Vector3(0.0, 0.043, -0.42), 0.008, STEEL, 8)
	TruckBuilder.box(kit, Vector3(0.0, 0.05, -0.425), Vector3(0.016, 0.03, 0.012), BLUED)
	TruckBuilder.cylinder(kit, Vector3(0.017, 0.085, -0.02), Vector3(0.038, 0.085, -0.02), 0.004, STEEL, 6)
	_egg(kit, Vector3(0.04, 0.085, -0.02), Vector3(0.008, 0.008, 0.008), BRASS, Basis(), 3, 8)
	# The stock: the wrist from the receiver to the grip, the comb and the
	# butt, darker at the pad.
	TruckBuilder.block(kit, [
		Vector3(-0.016, -0.085, 0.015), Vector3(0.016, -0.085, 0.015), Vector3(0.017, 0.04, -0.012), Vector3(-0.017, 0.04, -0.012),
		Vector3(-0.016, -0.085, 0.052), Vector3(0.016, -0.085, 0.052), Vector3(0.017, 0.045, 0.046), Vector3(-0.017, 0.045, 0.046),
	], WALNUT)
	TruckBuilder.block(kit, [
		Vector3(-0.018, 0.0, 0.045), Vector3(0.018, 0.0, 0.045), Vector3(0.018, 0.09, 0.045), Vector3(-0.018, 0.09, 0.045),
		Vector3(-0.021, -0.07, 0.3), Vector3(0.021, -0.07, 0.3), Vector3(0.021, 0.08, 0.3), Vector3(-0.021, 0.08, 0.3),
	], WALNUT)
	TruckBuilder.block(kit, [
		Vector3(-0.021, -0.07, 0.3), Vector3(0.021, -0.07, 0.3), Vector3(0.021, 0.08, 0.3), Vector3(-0.021, 0.08, 0.3),
		Vector3(-0.022, -0.074, 0.318), Vector3(0.022, -0.074, 0.318), Vector3(0.022, 0.082, 0.318), Vector3(-0.022, 0.082, 0.318),
	], RUBBER)
	# The trigger guard and trigger.
	TruckBuilder.box(kit, Vector3(0.0, -0.004, -0.04), Vector3(0.011, 0.008, 0.07), BLUED)
	TruckBuilder.box(kit, Vector3(0.0, 0.016, -0.073), Vector3(0.011, 0.044, 0.008), BLUED)
	TruckBuilder.box(kit, Vector3(0.0, 0.02, -0.042), Vector3(0.007, 0.034, 0.008), STEEL)
	# The stick feed: a tube up and out to the left, capped.
	var feed0 := Vector3(-0.012, 0.09, -0.045)
	var feed1 := Vector3(-0.058, 0.168, -0.045)
	TruckBuilder.cylinder(kit, feed0, feed1, 0.014, STEEL, 10)
	TruckBuilder.cylinder(kit, feed1, feed1 + (feed1 - feed0).normalized() * 0.012, 0.016, BLUED, 10)
	# The scope: two rings, the tube and the lens bells.
	for z: float in [-0.08, -0.15]:
		TruckBuilder.box(kit, Vector3(0.0, 0.112, z), Vector3(0.014, 0.03, 0.013), BLUED)
	_lathe(kit, Vector3(0.0, 0.138, -0.03), Vector3.FORWARD, [
		[0.0, 0.019, BLUED], [0.03, 0.016, BLUED], [0.18, 0.016, BLUED], [0.23, 0.025, BLUED], [0.245, 0.025, BLUED], [0.245, 0.018, SMOKE]], 10)
	TruckBuilder.cylinder(kit, Vector3(0.0, 0.138, -0.11), Vector3(0.0, 0.163, -0.11), 0.008, BLUED, 8)


## The Farmhand's fore-end: walnut, with grooves to grip, round the rail.
## Its own space is the marker's, at rest (HumanoidModel slides it back
## along +Z to pump).
static func pump_mesh() -> ArrayMesh:
	if _pump_mesh != null:
		return _pump_mesh
	var kit := MeshKit.new()
	kit.use_color = true
	var prof: Array = [[0.0, 0.016, WALNUT_DARK], [0.012, 0.021, WALNUT]]
	for i in 5:
		var t := 0.025 + i * 0.02
		prof.append([t, 0.022, WALNUT_DARK])
		prof.append([t + 0.006, 0.022, WALNUT])
	prof.append([0.13, 0.021, WALNUT])
	prof.append([0.14, 0.016, WALNUT_DARK])
	_lathe(kit, Vector3(0.0, 0.043, -0.235), Vector3.FORWARD, prof, 10)
	_pump_mesh = ModelLod.finish_kits([[kit, CarBuilder.material("satin")]])
	return _pump_mesh


## The full-auto: a long navy body with gold trim along it, a short shroud
## and barrel, a big smoked hopper with its motor bulge at the back, a long
## drop-forward frame, and a wrapped bottle for a stock.
static func _lobbyist(kit: MeshKit) -> void:
	TruckBuilder.profile(kit, -0.02, 0.02, Vector2(-0.2, 0.035), Vector2(0.06, 0.035), Vector2(0.06, 0.108), Vector2(-0.17, 0.108), NAVY, 0.005)
	for s: float in [-1.0, 1.0]:
		TruckBuilder.box(kit, Vector3(0.0205 * s, 0.075, -0.07), Vector3(0.002, 0.007, 0.2), GOLD)
	_lathe(kit, Vector3(0.0, 0.075, 0.06), Vector3.BACK, [[0.0, 0.017, GOLD], [0.012, 0.017, GOLD], [0.016, 0.011, GOLD]], 10)
	# A shroud over the barrel's root, the barrel, the gold crown.
	_lathe(kit, Vector3(0.0, 0.075, -0.2), Vector3.FORWARD, [
		[0.0, 0.022, NAVY], [0.11, 0.022, NAVY], [0.12, 0.014, NAVY], [0.26, 0.0135, CARBON],
		[0.26, 0.017, GOLD], [0.29, 0.017, GOLD], [0.29, 0.009, BORE]], 10)
	for i in 3:
		TruckBuilder.box(kit, Vector3(0.0, 0.0975, -0.23 - i * 0.03), Vector3(0.012, 0.002, 0.018), CARBON)
	# The hopper: a big smoked egg, its lid, the motor bulge behind.
	TruckBuilder.cylinder(kit, Vector3(0.0, 0.106, -0.045), Vector3(0.0, 0.14, -0.045), 0.02, CARBON, 10)
	_egg(kit, Vector3(0.0, 0.2, -0.035), Vector3(0.066, 0.066, 0.108), SMOKE, Basis(Vector3.RIGHT, 0.08), 7, 14)
	_egg(kit, Vector3(0.0, 0.258, -0.045), Vector3(0.042, 0.014, 0.06), GOLD, Basis(Vector3.RIGHT, 0.08), 3, 10)
	_egg(kit, Vector3(0.0, 0.17, 0.07), Vector3(0.042, 0.038, 0.03), CARBON, Basis(), 4, 10)
	# The frame: the grip, a trigger guard as long as two fingers, and the
	# drop-forward to the foregrip.
	_grip(kit, CARBON, RUBBER)
	TruckBuilder.box(kit, Vector3(0.0, -0.006, -0.055), Vector3(0.013, 0.008, 0.095), NAVY)
	TruckBuilder.box(kit, Vector3(0.0, 0.012, -0.101), Vector3(0.013, 0.043, 0.008), NAVY)
	TruckBuilder.block(kit, [
		Vector3(-0.004, 0.0, -0.05), Vector3(0.004, 0.0, -0.05), Vector3(0.004, 0.035, -0.055), Vector3(-0.004, 0.035, -0.055),
		Vector3(-0.004, 0.0, -0.04), Vector3(0.004, 0.0, -0.04), Vector3(0.004, 0.035, -0.045), Vector3(-0.004, 0.035, -0.045),
	], GOLD)
	TruckBuilder.box(kit, Vector3(0.0, 0.045, -0.27), Vector3(0.03, 0.03, 0.06), NAVY)
	TruckBuilder.block(kit, [
		Vector3(-0.014, -0.055, -0.255), Vector3(0.014, -0.055, -0.255), Vector3(0.014, 0.032, -0.25), Vector3(-0.014, 0.032, -0.25),
		Vector3(-0.014, -0.055, -0.288), Vector3(0.014, -0.055, -0.288), Vector3(0.014, 0.032, -0.292), Vector3(-0.014, 0.032, -0.292),
	], RUBBER)
	# The bottle: a gold regulator, the wrapped bottle, domed.
	TruckBuilder.box(kit, Vector3(0.0, 0.018, 0.035), Vector3(0.032, 0.034, 0.05), NAVY)
	_lathe(kit, Vector3(0.0, 0.018, 0.06), Vector3.BACK, [
		[0.0, 0.021, GOLD], [0.022, 0.021, GOLD], [0.026, 0.034, CARBON], [0.225, 0.034, CARBON], [0.245, 0.027, CARBON], [0.258, 0.013, CARBON]], 12)


## The drum launcher: a fat black tube with a recessed bore and a blaze-
## orange clamp and sight, the four-round drum under its back end, a
## blaze-orange frame, grip, foregrip and stock with a black butt pad.
static func _tourist_season(kit: MeshKit) -> void:
	# The tube, from over the drum to the muzzle: the lip and the bore.
	_lathe(kit, Vector3(0.0, 0.12, 0.0), Vector3.FORWARD, [
		[0.0, 0.036, BODY], [0.55, 0.036, BODY], [0.55, 0.04, BODY], [0.6, 0.04, BODY], [0.6, 0.028, BORE], [0.58, 0.028, BORE]], 12)
	# The blaze-orange clamp round it, and the sights.
	TruckBuilder.cylinder(kit, Vector3(0.0, 0.12, -0.29), Vector3(0.0, 0.12, -0.37), 0.039, BLAZE, 12)
	TruckBuilder.box(kit, Vector3(0.0, 0.163, -0.45), Vector3(0.01, 0.02, 0.02), BLAZE)
	TruckBuilder.box(kit, Vector3(0.0, 0.163, -0.03), Vector3(0.024, 0.02, 0.012), BLAZE)
	# The drum: four chambers round it (their mouths on the back face; the
	# top one behind the tube), the flutes between, on its pin.
	var drum_at := Vector3(0.0, 0.08, -0.02)
	_lathe(kit, drum_at, Vector3.FORWARD, [[0.0, 0.056, BODY], [0.004, 0.062, BODY], [0.096, 0.062, BODY], [0.1, 0.056, BODY]], 16)
	for k in 4:
		var a := TAU * float(k) / 4.0 + PI * 0.5
		var d := Vector3(cos(a), sin(a), 0.0)
		TruckBuilder.cylinder(kit, drum_at + d * 0.04 + Vector3(0, 0, 0.0005), drum_at + d * 0.04 + Vector3(0, 0, 0.003), 0.017, BORE, 10)
		var f := Vector3(cos(a + TAU / 8.0), sin(a + TAU / 8.0), 0.0)
		TruckBuilder.box(kit, drum_at + f * 0.061 + Vector3(0, 0, -0.05), Vector3(0.012, 0.012, 0.08), STEEL)
	TruckBuilder.cylinder(kit, drum_at + Vector3(0, 0, -0.1), drum_at + Vector3(0, 0, -0.12), 0.012, STEEL, 8)
	# The frame under the drum to the grip, the block behind the drum, the
	# grip, the trigger guard and trigger.
	TruckBuilder.profile(kit, -0.02, 0.02, Vector2(-0.14, -0.002), Vector2(0.06, -0.002), Vector2(0.06, 0.024), Vector2(-0.14, 0.024), BLAZE, 0.003)
	TruckBuilder.profile(kit, -0.024, 0.024, Vector2(0.0, 0.02), Vector2(0.06, 0.02), Vector2(0.06, 0.15), Vector2(0.0, 0.15), BLAZE, 0.004)
	_grip(kit, BLAZE, RUBBER)
	TruckBuilder.box(kit, Vector3(0.0, -0.042, -0.045), Vector3(0.012, 0.008, 0.075), BLAZE)
	TruckBuilder.box(kit, Vector3(0.0, -0.02, -0.082), Vector3(0.012, 0.045, 0.008), BLAZE)
	TruckBuilder.box(kit, Vector3(0.0, -0.016, -0.042), Vector3(0.008, 0.03, 0.008), BODY)
	# The foregrip under the tube.
	TruckBuilder.box(kit, Vector3(0.0, 0.075, -0.33), Vector3(0.03, 0.03, 0.05), BLAZE)
	TruckBuilder.block(kit, [
		Vector3(-0.015, -0.03, -0.315), Vector3(0.015, -0.03, -0.315), Vector3(0.015, 0.062, -0.31), Vector3(-0.015, 0.062, -0.31),
		Vector3(-0.015, -0.03, -0.348), Vector3(0.015, -0.03, -0.348), Vector3(0.015, 0.062, -0.352), Vector3(-0.015, 0.062, -0.352),
	], BLAZE)
	# The stock, square, with a black pad.
	TruckBuilder.block(kit, [
		Vector3(-0.02, 0.035, 0.06), Vector3(0.02, 0.035, 0.06), Vector3(0.02, 0.14, 0.06), Vector3(-0.02, 0.14, 0.06),
		Vector3(-0.022, -0.03, 0.3), Vector3(0.022, -0.03, 0.3), Vector3(0.022, 0.13, 0.3), Vector3(-0.022, 0.13, 0.3),
	], BLAZE)
	TruckBuilder.block(kit, [
		Vector3(-0.022, -0.03, 0.3), Vector3(0.022, -0.03, 0.3), Vector3(0.022, 0.13, 0.3), Vector3(-0.022, 0.13, 0.3),
		Vector3(-0.023, -0.034, 0.318), Vector3(0.023, -0.034, 0.318), Vector3(0.023, 0.133, 0.318), Vector3(-0.023, 0.133, 0.318),
	], RUBBER)


## A jar of mustard pickles: the glass, yellow with the pickles to the
## shoulder, a cream label with a red band and a green one, and the gold
## lid. Its middle at the origin, standing up along +Y.
static func _jar(kit: MeshKit) -> void:
	_lathe(kit, Vector3(0.0, -0.058, 0.0), Vector3.UP, [
		[0.0, 0.03, JAR_GLASS], [0.006, 0.036, PICKLES], [0.02, 0.037, LABEL], [0.036, 0.0372, LABEL_RED],
		[0.046, 0.0372, LABEL], [0.07, 0.0372, LABEL_GREEN], [0.074, 0.037, PICKLES], [0.088, 0.037, JAR_GLASS],
		[0.1, 0.03, JAR_GLASS], [0.104, 0.03, JAR_LID], [0.106, 0.033, JAR_LID], [0.12, 0.033, JAR_LID], [0.122, 0.028, JAR_LID]], 14)


## A paint pod, the tube of balls a reload pours into the hopper: a clear
## grey tube with the paint showing through, and a lid.
static func pod_mesh() -> ArrayMesh:
	if _pod_mesh != null:
		return _pod_mesh
	var kit := MeshKit.new()
	kit.use_color = true
	_lathe(kit, Vector3(0.0, -0.008, 0.0), Vector3.UP, [
		[0.0, 0.029, BODY], [0.008, 0.029, BODY], [0.008, 0.026, POD], [0.023, 0.026, POD], [0.023, 0.0265, HOPPER],
		[POD_LENGTH - 0.002, 0.0265, HOPPER], [POD_LENGTH - 0.002, 0.026, POD], [POD_LENGTH + 0.008, 0.026, POD]], 10)
	_pod_mesh = ModelLod.finish_kits([[kit, CarBuilder.material("satin")]])
	return _pod_mesh


## A paint bomb for Tourist Season: a cream shell with a blaze-orange nose
## and a brass base, base down at the origin.
static func bomb_mesh() -> ArrayMesh:
	if _bomb_mesh != null:
		return _bomb_mesh
	var kit := MeshKit.new()
	kit.use_color = true
	_lathe(kit, Vector3.ZERO, Vector3.UP, [
		[0.0, 0.021, BRASS], [0.012, 0.021, BRASS], [0.012, 0.019, BOMB_SHELL], [0.05, 0.019, BOMB_SHELL],
		[0.05, 0.0192, BLAZE], [0.066, 0.017, BLAZE], [0.078, 0.011, BLAZE], [BOMB_LENGTH, 0.0, BLAZE]], 10)
	_bomb_mesh = ModelLod.finish_kits([[kit, CarBuilder.material("satin")]])
	return _bomb_mesh


## Every mesh made here, by name (tools/model_budget.gd checks them all).
static func budget_meshes() -> Dictionary:
	var out := {}
	for id: String in SPECS:
		out[id] = mesh_for(id)
	out["pump (farmhand)"] = pump_mesh()
	out["paint pod"] = pod_mesh()
	out["paint bomb"] = bomb_mesh()
	return out


# --- building blocks --------------------------------------------------------------------------

## The pistol grip under the body, raked back, with panels on both sides.
static func _grip(kit: MeshKit, frame: Color, panel: Color) -> void:
	TruckBuilder.block(kit, [
		Vector3(-0.015, -0.085, 0.012), Vector3(0.015, -0.085, 0.012), Vector3(0.015, 0.04, -0.015), Vector3(-0.015, 0.04, -0.015),
		Vector3(-0.015, -0.085, 0.048), Vector3(0.015, -0.085, 0.048), Vector3(0.015, 0.04, 0.02), Vector3(-0.015, 0.04, 0.02),
	], frame)
	for s: float in [-1.0, 1.0]:
		var x0 := 0.015 * s
		var x1 := 0.018 * s
		TruckBuilder.block(kit, [
			Vector3(x0, -0.075, 0.016), Vector3(x1, -0.075, 0.018), Vector3(x1, 0.02, -0.004), Vector3(x0, 0.02, -0.006),
			Vector3(x0, -0.075, 0.044), Vector3(x1, -0.075, 0.042), Vector3(x1, 0.02, 0.016), Vector3(x0, 0.02, 0.018),
		], panel)


## A turned part along `axis` from `start`: `prof` is rings of
## [distance along, radius, colour of the band from this ring to the next].
## Each band is smooth round and sharp along, so a step (two rings at one
## distance) is a crisp shoulder. The ends are closed.
static func _lathe(kit: MeshKit, start: Vector3, axis: Vector3, prof: Array, segs := 12) -> void:
	axis = axis.normalized()
	var u := axis.cross(Vector3.UP if absf(axis.y) < 0.9 else Vector3.RIGHT).normalized()
	var v := axis.cross(u)
	var dirs: Array[Vector3] = []
	for k in segs + 1:
		var a := TAU * float(k) / float(segs)
		dirs.append(u * cos(a) + v * sin(a))
	for i in prof.size() - 1:
		var t0 := float(prof[i][0])
		var r0 := float(prof[i][1])
		var t1 := float(prof[i + 1][0])
		var r1 := float(prof[i + 1][1])
		if r0 <= 0.0 and r1 <= 0.0:
			continue
		kit.color = prof[i][2]
		var a := start + axis * t0
		var b := start + axis * t1
		var dt := t1 - t0
		var dr := r0 - r1
		for k in segs:
			var d0 := dirs[k]
			var d1 := dirs[k + 1]
			var n0 := (d0 * dt + axis * dr).normalized()
			var n1 := (d1 * dt + axis * dr).normalized()
			var face := ((d0 + d1) * 0.5 * dt + axis * dr)
			if face.length_squared() < 1e-12:
				continue
			if r1 <= 0.0:
				kit.tri_full(a + d0 * r0, a + d1 * r0, b, face, n0, n1, (n0 + n1).normalized(), Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, kit.uv2, kit.uv2, kit.uv2)
			elif r0 <= 0.0:
				kit.tri_full(a, b + d1 * r1, b + d0 * r1, face, (n0 + n1).normalized(), n1, n0, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, kit.uv2, kit.uv2, kit.uv2)
			else:
				kit.quad_smooth(a + d0 * r0, a + d1 * r0, b + d1 * r1, b + d0 * r1, n0, n1, n1, n0, face)
	# Close the ends.
	var first: Array = prof[0]
	var last: Array = prof[prof.size() - 1]
	if float(first[1]) > 0.0:
		kit.color = first[2]
		var a := start + axis * float(first[0])
		for k in segs:
			kit.tri(a, a + dirs[k] * float(first[1]), a + dirs[k + 1] * float(first[1]), -axis)
	if float(last[1]) > 0.0:
		kit.color = last[2]
		var b := start + axis * float(last[0])
		for k in segs:
			kit.tri(b, b + dirs[k + 1] * float(last[1]), b + dirs[k] * float(last[1]), axis)


## An egg (an ellipsoid): centre, half sizes along its own x, y and z,
## turned by `basis`, smooth all over.
static func _egg(kit: MeshKit, c: Vector3, half: Vector3, colour: Color, basis: Basis, rings := 6, segs := 12) -> void:
	kit.color = colour
	var pts: Array = []
	var nrm: Array = []
	for i in rings + 1:
		var phi := PI * float(i) / float(rings)
		var row: Array[Vector3] = []
		var nrow: Array[Vector3] = []
		for k in segs + 1:
			var th := TAU * float(k) / float(segs)
			var s := Vector3(sin(phi) * cos(th), cos(phi), sin(phi) * sin(th))
			row.append(c + basis * (s * half))
			nrow.append((basis * Vector3(s.x / half.x, s.y / half.y, s.z / half.z)).normalized())
		pts.append(row)
		nrm.append(nrow)
	for i in rings:
		for k in segs:
			var p00: Vector3 = pts[i][k]
			var p01: Vector3 = pts[i][k + 1]
			var p10: Vector3 = pts[i + 1][k]
			var p11: Vector3 = pts[i + 1][k + 1]
			var n00: Vector3 = nrm[i][k]
			var n01: Vector3 = nrm[i][k + 1]
			var n10: Vector3 = nrm[i + 1][k]
			var n11: Vector3 = nrm[i + 1][k + 1]
			var face := (n00 + n01 + n10 + n11)
			if i == 0:
				kit.tri_full(p00, p11, p10, face, n00, n11, n10, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, kit.uv2, kit.uv2, kit.uv2)
			elif i == rings - 1:
				kit.tri_full(p00, p01, p10, face, n00, n01, n10, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, kit.uv2, kit.uv2, kit.uv2)
			else:
				kit.quad_smooth(p00, p01, p11, p10, n00, n01, n11, n10, face)
