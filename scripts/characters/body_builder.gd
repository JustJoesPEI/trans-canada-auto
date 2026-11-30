class_name BodyBuilder
extends RefCounted
## A person's skeleton: the bones every person has (and their names, which
## HumanoidModel poses), placed for their height and their body's shoulders.
## The body itself comes from the kit modelled in Blender (PeopleKit).
##
## Measurements are for a 1.75 m adult in a relaxed A-pose, facing -Z, feet
## at y = 0; `k` scales the whole person and `build` widens the shoulders.

enum { HIPS, SPINE, CHEST, NECK, HEAD,
	UPPER_LEG_L, LOWER_LEG_L, FOOT_L, UPPER_LEG_R, LOWER_LEG_R, FOOT_R,
	UPPER_ARM_L, LOWER_ARM_L, HAND_L, UPPER_ARM_R, LOWER_ARM_R, HAND_R }

## name, parent, joint position (model space, 1.75 m person)
const BONES := [
	["hips", -1, Vector3(0.0, 0.93, 0.0)],
	["spine", HIPS, Vector3(0.0, 1.05, 0.0)],
	["chest", SPINE, Vector3(0.0, 1.27, 0.0)],
	["neck", CHEST, Vector3(0.0, 1.48, 0.0)],
	["head", NECK, Vector3(0.0, 1.57, 0.0)],
	["upper_leg.L", HIPS, Vector3(-0.095, 0.91, 0.0)],
	["lower_leg.L", UPPER_LEG_L, Vector3(-0.097, 0.49, 0.0)],
	["foot.L", LOWER_LEG_L, Vector3(-0.098, 0.085, 0.0)],
	["upper_leg.R", HIPS, Vector3(0.095, 0.91, 0.0)],
	["lower_leg.R", UPPER_LEG_R, Vector3(0.097, 0.49, 0.0)],
	["foot.R", LOWER_LEG_R, Vector3(0.098, 0.085, 0.0)],
	["upper_arm.L", CHEST, Vector3(-0.19, 1.43, 0.0)],
	["lower_arm.L", UPPER_ARM_L, Vector3(-0.215, 1.155, 0.0)],
	["hand.L", LOWER_ARM_L, Vector3(-0.228, 0.915, 0.0)],
	["upper_arm.R", CHEST, Vector3(0.19, 1.43, 0.0)],
	["lower_arm.R", UPPER_ARM_R, Vector3(0.215, 1.155, 0.0)],
	["hand.R", LOWER_ARM_R, Vector3(0.228, 0.915, 0.0)],
]

var k := 1.0
var build := 1.0
var outfit: Dictionary ## see Outfit


func _init(appearance: Dictionary, height: float, shoulder_build: float) -> void:
	var given: Dictionary = appearance.get("outfit", {})
	outfit = Outfit.complete(given) if not given.is_empty() else Outfit.from_colours(appearance)
	k = height / 1.75
	build = shoulder_build
	# The shoulders of the body the kit modelled: the skeleton's arms go
	# where its sleeves are.
	build = float(PeopleKit.info(appearance.get("body", "man"))["build"])


## Joint position for this person (scaled; arms move out with the build).
func joint(i: int) -> Vector3:
	var p: Vector3 = BONES[i][2]
	var arm := i >= UPPER_ARM_L
	return Vector3(p.x * k * (build if arm else 1.0), p.y * k, p.z * k)


func make_skeleton() -> Skeleton3D:
	var sk := Skeleton3D.new()
	sk.name = "Skeleton"
	for i in BONES.size():
		sk.add_bone(BONES[i][0])
	for i in BONES.size():
		var parent: int = BONES[i][1]
		if parent >= 0:
			sk.set_bone_parent(i, parent)
		var parent_pos := joint(parent) if parent >= 0 else Vector3.ZERO
		sk.set_bone_rest(i, Transform3D(Basis.IDENTITY, joint(i) - parent_pos))
	sk.reset_bone_poses()
	return sk
