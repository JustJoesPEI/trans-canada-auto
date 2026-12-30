class_name OnlineSettings
extends RefCounted
## The player's online settings (Settings, Online: GameSettingsPanel), kept
## in Online.SAVE_PATH with their name: name tags over other players, the
## chat shown, swearing starred out in it.

const SECTION := "settings"

static var _loaded := false
static var _values := {"name_tags": true, "chat": true, "hide_swearing": true}


static func get_value(key: String) -> bool:
	_load()
	return bool(_values.get(key, true))


static func set_value(key: String, on: bool) -> void:
	_load()
	_values[key] = on
	var cfg := ConfigFile.new()
	cfg.load(OnlineState.SAVE_PATH)
	cfg.set_value(SECTION, key, on)
	cfg.save(OnlineState.SAVE_PATH)
	var tree := Engine.get_main_loop() as SceneTree
	if tree != null:
		tree.call_group("online_settings", "online_settings_changed")


static func _load() -> void:
	if _loaded:
		return
	_loaded = true
	var cfg := ConfigFile.new()
	if cfg.load(OnlineState.SAVE_PATH) != OK:
		return
	for k: String in _values.keys():
		_values[k] = bool(cfg.get_value(SECTION, k, _values[k]))
