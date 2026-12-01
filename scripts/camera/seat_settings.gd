class_name SeatSettings
extends RefCounted
## The driver's-seat view, as the player sets it in Settings (GameSettingsPanel):
## how much the head moves with the car (DriverHead), where the seat is
## (higher or lower, nearer the wheel or further back, from where each car
## puts it: Car.eye_point), how wide the view is, whether the wheel and
## your hands are drawn, and whether the mirrors work. Saved in
## user://seat.cfg; read the first time anything asks.

const SAVE_PATH := "user://seat.cfg"
const SECTION := "seat"

const DEFAULT_HEAD := 1.0
const HEAD_MAX := 1.5
const HEIGHT_MIN := -0.08 ## metres from where the car puts the eyes
const HEIGHT_MAX := 0.06
const FORWARD_MIN := -0.1 ## + toward the wheel
const FORWARD_MAX := 0.1
const DEFAULT_FOV := 62.0 ## degrees, top to bottom (about 95 across on a wide screen)
const FOV_MIN := 50.0
const FOV_MAX := 80.0

## 0 bolted to the car, 1 as tuned, 1.5 more.
static var head := DEFAULT_HEAD
static var height := 0.0
static var forward := 0.0
static var fov := DEFAULT_FOV
static var wheel_shown := true
## The mirrors showing what's behind (CarMirrors), or a still picture on
## the glass (quicker: the view behind is a second drawing of the street).
static var mirrors := true

static var _loaded := false


static func ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return
	head = clampf(float(cfg.get_value(SECTION, "head", DEFAULT_HEAD)), 0.0, HEAD_MAX)
	height = clampf(float(cfg.get_value(SECTION, "height", 0.0)), HEIGHT_MIN, HEIGHT_MAX)
	forward = clampf(float(cfg.get_value(SECTION, "forward", 0.0)), FORWARD_MIN, FORWARD_MAX)
	fov = clampf(float(cfg.get_value(SECTION, "fov", DEFAULT_FOV)), FOV_MIN, FOV_MAX)
	wheel_shown = bool(cfg.get_value(SECTION, "wheel_shown", true))
	mirrors = bool(cfg.get_value(SECTION, "mirrors", true))


static func save() -> void:
	_loaded = true
	var cfg := ConfigFile.new()
	cfg.set_value(SECTION, "head", head)
	cfg.set_value(SECTION, "height", height)
	cfg.set_value(SECTION, "forward", forward)
	cfg.set_value(SECTION, "fov", fov)
	cfg.set_value(SECTION, "wheel_shown", wheel_shown)
	cfg.set_value(SECTION, "mirrors", mirrors)
	cfg.save(SAVE_PATH)


## Everything back as it comes.
static func reset() -> void:
	head = DEFAULT_HEAD
	height = 0.0
	forward = 0.0
	fov = DEFAULT_FOV
	wheel_shown = true
	mirrors = true
	save()
