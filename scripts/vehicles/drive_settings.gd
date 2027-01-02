class_name DriveSettings
extends RefCounted
## The player's driving help, switched in the Controls menu and saved in
## user://controls.cfg ("driving"), the way the aim settings are:
##
##   steering   full lock at speed is as much as the tyres can use there
##              (Car._assisted_lock), with the full lock back for catching
##              a slide or on the handbrake; and over 50 km/h the front
##              tyres are held at their grip from where they're really
##              going, so the stick's end uses all of it and a tail that
##              steps out is caught (Car._front_at_peak); "some" lets a
##              hard turn push past the grip, and only catches a big one
##   traction   the throttle eased once the tail is well out
##              (Car._traction_help), except on the handbrake; "some" lets
##              a held slide through and only eases a big one
##
## Each help is FULL, SOME or OFF (a ladder to climb: docs/feel.md).
##   manual     the player shifts (Car.manual_gears), the clutch done for
##              them: Shift up and Ctrl down, B up and X down on a
##              controller (RB stays the handbrake; stopped, X still
##              hitches). Off to start.
##
## And a pad's stick, the settings every driving sim has:
##   stick_deadzone   how far (percent) the stick goes before the wheel
##                    turns: the steer actions' deadzone in the input map
##                    (apply_deadzone), the rest of the travel still
##                    reaching full lock. 6 to start (the rest of the
##                    input map keeps InputSetup.DEADZONE); 0 is really 0.
##   stick_curve      how calm the middle of the stick is at speed
##                    (Car._stick_steer: Car.STICK_CURVE times this, 1 to
##                    start; parking speeds stay straight across)
##   stick_speed      how quick the wheel follows the stick (Car.STICK_RATE
##                    times this, and Car.STICK_SETTLE over it, 1 to start)
## None of them touches the keyboard or the computer drivers.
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
static var _loaded := false

## The stick's deadzone steps (percent), the menu's order: the start first.
## 6 to start (Joe, 2026-12-03): past most worn sticks' drift and near what
## pad sim players use; it was the input map's 20%, which left the first
## fifth of the stick doing nothing (10 and 20 for a pad that drifts).
const DEADZONES: Array[int] = [6, 3, 0, 10, 20]
const DEFAULT_DEADZONE := 6
## The stick's curve, straight, some or lots: Car.STICK_CURVE times these
## ("lots" is the old "some", 0.5, from before 2026-12-31).
const CURVES: Array[float] = [0.0, 1.0, 1.67]
const CURVE_NAMES: Array[String] = ["straight", "some", "lots"]
## The wheel following the stick, slower, normal or quicker: Car.STICK_RATE
## times these.
const SPEEDS: Array[float] = [0.7, 1.0, 1.4]
const SPEED_NAMES: Array[String] = ["slower", "normal", "quicker"]
const NORMAL := 1 ## the curve's and the speed's starting step

static var stick_deadzone := DEFAULT_DEADZONE
static var stick_curve := NORMAL
static var stick_speed := NORMAL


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
		stick_deadzone = int(cfg.get_value(SECTION, "stick_deadzone", DEFAULT_DEADZONE))
		if not DEADZONES.has(stick_deadzone):
			stick_deadzone = DEFAULT_DEADZONE
		stick_curve = clampi(int(cfg.get_value(SECTION, "stick_curve", NORMAL)), 0, CURVES.size() - 1)
		stick_speed = clampi(int(cfg.get_value(SECTION, "stick_speed", NORMAL)), 0, SPEEDS.size() - 1)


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


## The stick's deadzone, 0..1.
static func deadzone() -> float:
	ensure_loaded()
	return stick_deadzone / 100.0


## Car.STICK_CURVE is multiplied by this.
static func curve_scale() -> float:
	ensure_loaded()
	return CURVES[stick_curve]


## Car.STICK_RATE is multiplied by this.
static func speed_scale() -> float:
	ensure_loaded()
	return SPEEDS[stick_speed]


## The menu's buttons: the next step along, round to the first again.
static func next_deadzone() -> void:
	stick_deadzone = DEADZONES[(DEADZONES.find(deadzone_percent()) + 1) % DEADZONES.size()]


static func deadzone_percent() -> int:
	ensure_loaded()
	return stick_deadzone


static func next_curve() -> void:
	ensure_loaded()
	stick_curve = (stick_curve + 1) % CURVES.size()


static func next_speed() -> void:
	ensure_loaded()
	stick_speed = (stick_speed + 1) % SPEEDS.size()


## The steering's deadzone on the stick: the steer actions' own, so Godot
## rescales what's past it to reach full lock (a stick at 60% with a 20%
## deadzone steers half). Called when the input map is built and when the
## setting changes.
static func apply_deadzone() -> void:
	for action: String in ["steer_left", "steer_right"]:
		if InputMap.has_action(action):
			InputMap.action_set_deadzone(action, deadzone())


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
	cfg.set_value(SECTION, "stick_deadzone", stick_deadzone)
	cfg.set_value(SECTION, "stick_curve", stick_curve)
	cfg.set_value(SECTION, "stick_speed", stick_speed)
	cfg.save(SAVE_PATH)


static func reset_defaults() -> void:
	_loaded = true
	steering = FULL
	traction = FULL
	manual = false
	stick_deadzone = DEFAULT_DEADZONE
	stick_curve = NORMAL
	stick_speed = NORMAL
	apply_buttons()
	apply_deadzone()
