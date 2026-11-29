extends HumanoidModel
## Style lab (preview only): a HumanoidModel built by FacetBody, the
## faceted people, on the same skeleton and poses.

const FacetBody := preload("res://tools/style_lab/facet_body.gd")


func _builder() -> BodyBuilder:
	var b := super()
	var look := b.look.duplicate()
	for key: String in ["figure", "beard", "moustache", "glasses", "talking", "mohawk"]:
		if extra.has(key):
			look[key] = extra[key]
	return FacetBody.new(look, height, build)


## The look keys only the faceted people have (see FacetBody).
var extra := {}


func set_appearance(appearance: Dictionary) -> void:
	super(appearance)
	for key: String in ["figure", "beard", "moustache", "glasses", "talking", "mohawk"]:
		if appearance.has(key):
			extra[key] = appearance[key]
