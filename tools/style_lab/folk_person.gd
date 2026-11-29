extends HumanoidModel
## Style lab (preview only): a HumanoidModel built by FolkBody, the new
## people, on the same skeleton and poses.

const FolkBody := preload("res://tools/style_lab/folk_body.gd")


func _builder() -> BodyBuilder:
	var b := super()
	return FolkBody.new(b.look, height, build)
