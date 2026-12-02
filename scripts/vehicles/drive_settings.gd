class_name DriveSettings
extends RefCounted
## The player's driving help, switched in the Controls menu and saved in
## user://controls.cfg ("driving"), the way the aim settings are:
##
##   steering   full lock at speed is as much as the tyres can use there
##              (Car._assisted_lock), with the full lock back for catching
##              a slide or on the handbrake; "some" lets a hard turn push
##              past the grip
##   traction   the throttle eased once the tail is well out
##              (Car._traction_help), except on the handbrake; "some" lets
##              a held slide through and only eases a big one
##
## Each help is FULL, SOME or OFF (a ladder to climb: docs/feel.md).
##   manual     the player shifts (Car.manual_gears), the clutch done for
##              them: Shift up and Ctrl down, B up and X down on a
##              controller (RB stays the handbrake; stopped, X still
##              hitches). Off to start.
##   shift_chime a soft chime when the revs reach the shift point, with the
##              manual (CarAudio). On to start.
##
## Both helps on to start. Off, the car is all its own: its whole lock and all
## its power, for those who'd rather catch it themselves. The help only
## ever takes something away (lock, power), so a good driver with it off is
## quicker. Neither touches the computer drivers.

const SAVE_PATH := "user://controls.cfg"
const SECTION := "driving"

const OFF := 0
const SOME := 1
const FULL := 2

static var steering := FULL
static var traction := FULL
static var manual := false
static var shift_chime := true
static var _loaded := false


static func ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) == OK:
		# (Saved as on or off before there were three levels.)
		steering = _level(cfg.get_value(SECTION, "steering_help", FULL))
		traction = _level(cfg.get_value(SECTION, "traction_help", FULL))
		manual = bool(cfg.get_value(SECTION, "manual_gears", false))
		shift_chime = bool(cfg.get_value(SECTION, "shift_chime", true))


static func _level(v: Variant) -> int:
	if v is bool:
		return FULL if v else OFF
	return clampi(int(v), OFF, FULL)


static func steering_level() -> int:
	ensure_loaded()
	return steering


static func traction_level() -> int:
	ensure_loaded()
	return traction


## The next level down, round to full again: the menu's button.
static func next_level(level: int) -> int:
	return FULL if level == OFF else level - 1


static func level_name(level: int) -> String:
	return ["off", "some", "full"][clampi(level, OFF, FULL)]


static func manual_on() -> bool:
	ensure_loaded()
	return manual


static func chime_on() -> bool:
	ensure_loaded()
	return shift_chime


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
	cfg.set_value(SECTION, "shift_chime", shift_chime)
	cfg.save(SAVE_PATH)


static func reset_defaults() -> void:
	_loaded = true
	steering = FULL
	traction = FULL
	manual = false
	shift_chime = true
	apply_buttons()
