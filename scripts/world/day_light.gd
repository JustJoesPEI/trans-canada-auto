class_name DayLight
extends Node
## The town lit by the hour (GameClock): where the sun is, its colour, the
## sky's blues and the haze, blended between a few looks picked by hand
## (LOOKS), each one the brochure at a different time of day. 16:00 is the
## warm afternoon the game was always lit by (scenes/main.tscn, approved in
## docs/style.md), exactly. Made by Main with the scene's Sun and
## WorldEnvironment.
##
## It's in group "game_clock" with `hour` and `month`, so the traffic and
## the people on foot keep the town's time (TrafficDensity.current_hour).
## The player can keep one light (Settings, "Time of day": `pin`); the
## traffic keeps the town's time either way.
##
## The sky's lighting (the ambient and reflections cube map) is worked out
## again whenever the sun moves, so the sun moves in steps of STEP seconds
## (a sixth of a degree: nobody sees the shadows hop) and the cube map is
## redone a layer a frame (Sky.PROCESS_MODE_INCREMENTAL), not all at once
## (in play; a tool redoes it at once, for its pictures).

## Seconds between moves of the sun.
const STEP := 1.0
## The warm afternoon the game was lit by before the clock (scenes/main.tscn,
## approved): the light in the tools, so their pictures compare.
const APPROVED_HOUR := 16.0

## The looks, by hour: the sun's bearing (degrees from north, clockwise)
## and height (degrees), its colour and strength, the sky's top and
## horizon, the ambient light's colour and strength, and the haze's colour.
## Never a synthwave sunset (docs/style.md): the evening is gold on a blue
## sky, not orange on purple, and the sun never gets lower than twelve degrees.
const LOOKS := [
	# A bright early morning: low in the east, a clean pale gold.
	{"h": 7.5, "az": 84.0, "el": 14.0, "sun": Color(1.0, 0.85, 0.68), "energy": 2.2,
		"top": Color(0.25, 0.44, 0.72), "horizon": Color(0.88, 0.85, 0.8),
		"amb": Color(0.64, 0.7, 0.84), "amb_e": 0.68, "fog": Color(0.86, 0.83, 0.79)},
	# Mid-morning: up over the harbour.
	{"h": 10.5, "az": 128.0, "el": 43.0, "sun": Color(1.0, 0.87, 0.72), "energy": 2.45,
		"top": Color(0.21, 0.41, 0.71), "horizon": Color(0.85, 0.83, 0.79),
		"amb": Color(0.63, 0.69, 0.83), "amb_e": 0.7, "fog": Color(0.85, 0.81, 0.77)},
	# Midday: high in the south, still warm: the brochure never shoots white.
	{"h": 13.0, "az": 182.0, "el": 58.0, "sun": Color(1.0, 0.86, 0.7), "energy": 2.45,
		"top": Color(0.2, 0.4, 0.7), "horizon": Color(0.84, 0.82, 0.78),
		"amb": Color(0.62, 0.69, 0.83), "amb_e": 0.7, "fog": Color(0.85, 0.8, 0.75)},
	# The approved afternoon (scenes/main.tscn): keep it exactly.
	{"h": APPROVED_HOUR, "az": 248.7549, "el": 32.0856, "sun": Color(1.0, 0.8, 0.6), "energy": 2.5,
		"top": Color(0.22, 0.4, 0.68), "horizon": Color(0.86, 0.8, 0.72),
		"amb": Color(0.62, 0.68, 0.82), "amb_e": 0.7, "fog": Color(0.85, 0.78, 0.72)},
	# Suppertime: low in the west-northwest, long shadows, everything gold.
	{"h": 19.0, "az": 288.0, "el": 12.0, "sun": Color(1.0, 0.72, 0.48), "energy": 2.3,
		"top": Color(0.23, 0.39, 0.66), "horizon": Color(0.93, 0.8, 0.65),
		"amb": Color(0.66, 0.67, 0.8), "amb_e": 0.72, "fog": Color(0.91, 0.78, 0.66)},
]
## What the player's Settings can keep it at: "clock" goes with the town.
const PINS := ["clock", "morning", "noon", "afternoon", "evening"]
const PIN_HOURS := {"morning": 8.0, "noon": 13.0, "afternoon": APPROVED_HOUR, "evening": 19.0}
const SAVE_PATH := "user://graphics.cfg"

## The player's choice (one of PINS), saved with the graphics settings.
static var pin := ""

## The town's hour (what the traffic reads).
var hour := 13.0
## The month (the July tourists): the real one.
var month := int(Time.get_date_dict_from_system().get("month", 7))

var sun: DirectionalLight3D
var env: Environment
var _sky: ShaderMaterial
var _t := 0.0
## The hour the town's lit at (the pin, or the clock), as last drawn.
var light_hour := -1.0


## Sets it up on the scene's sun and environment (either may be missing).
func setup(the_sun: DirectionalLight3D, world_env: WorldEnvironment) -> void:
	name = "DayLight"
	sun = the_sun
	env = world_env.environment if world_env != null else null
	if env != null and env.sky != null:
		# (Not in the tools: their pictures need it redone at once.)
		if not GameClock.in_tool():
			env.sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
		_sky = env.sky.sky_material as ShaderMaterial
	# In a tool the traffic keeps its old hour unless `--hour=` says.
	if not GameClock.in_tool() or GameClock.cmd_hour() >= 0.0:
		add_to_group("game_clock")
	_tick(true)


func _process(delta: float) -> void:
	_t += delta
	if _t >= STEP:
		_t = 0.0
		_tick(false)


func _tick(force: bool) -> void:
	hour = GameClock.hour()
	var h := hour
	if GameClock.in_tool() and GameClock.cmd_hour() < 0.0:
		h = APPROVED_HOUR
	else:
		var p := current_pin()
		if p != "clock":
			h = float(PIN_HOURS[p])
	if force or absf(h - light_hour) > 0.0005:
		light_hour = h
		apply(h)


## Lights the town as at hour h.
func apply(h: float) -> void:
	var l := look(h)
	if sun != null:
		sun.rotation = Vector3(-deg_to_rad(float(l["el"])), PI - deg_to_rad(float(l["az"])), 0.0)
		sun.light_color = l["sun"]
		sun.light_energy = float(l["energy"])
	if _sky != null:
		_sky.set_shader_parameter("top_color", l["top"])
		_sky.set_shader_parameter("horizon_color", l["horizon"])
	if env != null:
		env.ambient_light_color = l["amb"]
		env.ambient_light_energy = float(l["amb_e"])
		env.fog_light_color = l["fog"]


## The look at hour h: the two LOOKS either side blended (before the first
## or after the last, the end one).
static func look(h: float) -> Dictionary:
	var first: Dictionary = LOOKS[0]
	var last: Dictionary = LOOKS[LOOKS.size() - 1]
	if h <= float(first["h"]):
		return first
	if h >= float(last["h"]):
		return last
	for i in range(LOOKS.size() - 1):
		var a: Dictionary = LOOKS[i]
		var b: Dictionary = LOOKS[i + 1]
		if h <= float(b["h"]):
			var k := (h - float(a["h"])) / (float(b["h"]) - float(a["h"]))
			var out := {"h": h}
			for key: String in a:
				if key == "h":
					continue
				var va: Variant = a[key]
				if va is Color:
					out[key] = (va as Color).lerp(b[key] as Color, k)
				else:
					out[key] = lerpf(float(va), float(b[key]), k)
			return out
	return last


## The player's choice, read from their settings the first time.
static func current_pin() -> String:
	if pin == "":
		var cfg := ConfigFile.new()
		var saved := "clock"
		if cfg.load(SAVE_PATH) == OK:
			saved = str(cfg.get_value("graphics", "time_of_day", "clock"))
		pin = saved if PINS.has(saved) else "clock"
	return pin


## Keeps the light at one time of day ("clock" to go with the town), saved.
static func set_pin(p: String) -> void:
	pin = p if PINS.has(p) else "clock"
	var cfg := ConfigFile.new()
	cfg.load(SAVE_PATH)
	cfg.set_value("graphics", "time_of_day", pin)
	cfg.save(SAVE_PATH)
	var tree := Engine.get_main_loop() as SceneTree
	if tree != null:
		for n in tree.get_nodes_in_group("day_light"):
			(n as DayLight)._tick(true)


func _enter_tree() -> void:
	add_to_group("day_light")
