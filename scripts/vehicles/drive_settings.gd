class_name DriveSettings
extends RefCounted
## The player's driving help, switched in the Controls menu and saved in
## user://controls.cfg ("driving"), the way the aim settings are:
##
##   steering   full lock at speed is as much as the tyres can use there
##              (Car._assisted_lock), with the full lock back for catching
##              a slide or on the handbrake
##   traction   the throttle eased once the tail is well out
##              (Car._traction_help), except on the handbrake
##   manual     the player shifts (Car.manual_gears), the clutch done for
##              them: Shift up and Ctrl down, B up and X down on a
##              controller (RB stays the handbrake; stopped, X still
##              hitches). Off to start.
##
## Both helps on to start. Off, the car is all its own: its whole lock and all
## its power, for those who'd rather catch it themselves. The help only
## ever takes something away (lock, power), so a good driver with it off is
## quicker. Neither touches the computer drivers.

const SAVE_PATH := "user://controls.cfg"
const SECTION := "driving"

static var steering := true
static var traction := true
static var manual := false
static var _loaded := false


static func ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) == OK:
		steering = bool(cfg.get_value(SECTION, "steering_help", true))
		traction = bool(cfg.get_value(SECTION, "traction_help", true))
		manual = bool(cfg.get_value(SECTION, "manual_gears", false))


static func steering_on() -> bool:
	ensure_loaded()
	return steering


static func traction_on() -> bool:
	ensure_loaded()
	return traction


static func manual_on() -> bool:
	ensure_loaded()
	return manual


## B on a controller: a second handbrake with the automatic, the shift up
## with the manual (RB is the handbrake either way). Called when the input
## map is built and when the setting changes.
static func apply_buttons() -> void:
	if not InputMap.has_action("handbrake"):
		return
	var b := InputEventJoypadButton.new()
	b.button_index = JOY_BUTTON_B
	var has := InputMap.action_has_event("handbrake", b)
	if manual_on() and has:
		InputMap.action_erase_event("handbrake", b)
	elif not manual_on() and not has:
		InputMap.action_add_event("handbrake", b)


static func save() -> void:
	_loaded = true
	var cfg := ConfigFile.new()
	cfg.load(SAVE_PATH) # keep the rest of the file
	cfg.set_value(SECTION, "steering_help", steering)
	cfg.set_value(SECTION, "traction_help", traction)
	cfg.set_value(SECTION, "manual_gears", manual)
	cfg.save(SAVE_PATH)


static func reset_defaults() -> void:
	_loaded = true
	steering = true
	traction = true
	manual = false
	apply_buttons()
