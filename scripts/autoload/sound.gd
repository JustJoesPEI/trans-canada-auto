extends Node
## The game's overall sound volume, set from the menu (Sound: 100%, 75%,
## 50%, 25%, Off) and remembered in user://sound.cfg.
##
## It also puts a limiter on the master bus, so a crash on top of a
## screaming engine on top of squealing tyres never clips, and keeps the
## PlayerCar bus: the car you're driving plays through it, and from the
## driver's seat it's muffled the way a car's body muffles everything
## outside it (set_interior), and from outside it loses a little top end,
## as it would in the open air.
##
## And the town's buses (WorldAmbience, Footsteps): Outdoors, where the
## birds, gulls, bells, dogs and crossings play, with a little of the
## buildings' echo on it, into Ambience, where the beds play (the breeze,
## the harbour, the town's hum). Ambience is muffled in a car the way the
## player's car is from the driver's seat (set_muffle), and held back a
## little in any vehicle: the engine's the thing then.

const SAVE_PATH := "user://sound.cfg"
## The steps the menu button goes through, as shares of full volume.
const STEPS: Array[float] = [1.0, 0.75, 0.5, 0.25, 0.0]

## The bus the player's own car plays through (see CarAudio).
const CAR_BUS := "PlayerCar"
## From the driver's seat: where the body starts holding sound back (Hz;
## above it the treble falls away, about 12 dB by twice that), how much the
## cabin booms in the low end, and a level drop, since the seat is also
## closer to the engine than the chase camera.
const INTERIOR_CUTOFF := 1400.0
const INTERIOR_BOOM := 0.35
const INTERIOR_DB := -5.0
## From outside (the chase camera): the car still loses a little top end on
## its way to you, the way it does out in the open air. Without it the
## recorded engines' rasp and the loops' edges come through harsh. Treble
## above OUTSIDE_SHELF is held back by OUTSIDE_SHELF_GAIN, and the very top
## rolls off from OUTSIDE_CUTOFF.
const OUTSIDE_CUTOFF := 7500.0
const OUTSIDE_SHELF := 2800.0
const OUTSIDE_SHELF_GAIN := 0.55

## The town's buses (see the top).
const AMBIENCE_BUS := "Ambience"
const OUTDOORS_BUS := "Outdoors"
## Fully muffled (the driver's seat, windows up): treble above this goes
## (Hz), and it's this much quieter (dB).
const MUFFLE_CUTOFF := 900.0
const MUFFLE_DB := -9.0

var volume := 1.0
var interior := 0.0 ## 0 outside, 1 in the driver's seat

var _car_bus := -1
var _lowpass: AudioEffectLowPassFilter
var _boom: AudioEffectLowShelfFilter
var _shelf: AudioEffectHighShelfFilter
var _amb_bus := -1
var _amb_lowpass: AudioEffectLowPassFilter
var muffle := 0.0 ## 0 outdoors, 1 shut in a car


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS # paused or not (_process)
	set_process(DisplayServer.get_name() == "headless")
	var lim := AudioEffectHardLimiter.new()
	lim.ceiling_db = -0.5
	AudioServer.add_bus_effect(0, lim)
	_make_car_bus()
	_make_town_buses()
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) == OK:
		volume = clampf(float(cfg.get_value("sound", "volume", 1.0)), 0.0, 1.0)
	_apply()


## Waits, once a frame, for any sound mix under way to finish: works round a
## crash in Godot (4.7.2, and still there in its master branch, Jan 2027).
##
## Every change to a playing sound's volume, and every 3D sound moving,
## swaps in a new list of its volumes, and the engine frees the old one two
## frames later (AudioServer._cleanup_lists) without checking that the sound
## thread has finished copying it (AudioServer._mix_step). When the computer
## is busy and the frames are quick (--fixed-fps, several runs at once), the
## sound thread can be held up that long, and it crashes reading the freed
## list. The log says "caller thread can't call propagate_notification()",
## but that's only the crash handler, telling the scene it's going down from
## the sound thread.
##
## The sound thread holds this lock for a whole mix, so once we've had it,
## nothing is still reading a list swapped out before now. This has to run
## every frame, paused or not.
##
## Only with --headless (the tools and the servers; Joe, Jan 2027): about one
## frame in a hundred waits 1 to 3 ms for the mix, and at a player's frame
## rate the sound thread would have to be held up some 33 ms at just the
## wrong moment.
func _process(_delta: float) -> void:
	AudioServer.lock()
	AudioServer.unlock()


func set_volume(v: float) -> void:
	volume = clampf(v, 0.0, 1.0)
	_apply()
	var cfg := ConfigFile.new()
	cfg.set_value("sound", "volume", volume)
	cfg.save(SAVE_PATH)


## How far inside the car the listener is, 0 (outside) to 1 (driver's seat).
func set_interior(amount: float) -> void:
	amount = clampf(amount, 0.0, 1.0)
	if is_equal_approx(amount, interior) or _car_bus < 0:
		return
	interior = amount
	_set_tone(amount)


func _set_tone(amount: float) -> void:
	AudioServer.set_bus_effect_enabled(_car_bus, 1, amount > 0.001)
	_lowpass.cutoff_hz = OUTSIDE_CUTOFF * pow(INTERIOR_CUTOFF / OUTSIDE_CUTOFF, amount)
	# (in the seat the low-pass does the shelf's job, and more)
	_shelf.gain = lerpf(OUTSIDE_SHELF_GAIN, 1.0, amount)
	_boom.gain = 1.0 + INTERIOR_BOOM * amount
	AudioServer.set_bus_volume_db(_car_bus, INTERIOR_DB * amount)


func _make_car_bus() -> void:
	_car_bus = AudioServer.get_bus_index(CAR_BUS)
	if _car_bus < 0:
		AudioServer.add_bus()
		_car_bus = AudioServer.bus_count - 1
		AudioServer.set_bus_name(_car_bus, CAR_BUS)
		AudioServer.set_bus_send(_car_bus, "Master")
	_lowpass = AudioEffectLowPassFilter.new()
	_lowpass.cutoff_hz = 20000.0
	_lowpass.db = AudioEffectFilter.FILTER_12DB
	_lowpass.resonance = 0.6
	_boom = AudioEffectLowShelfFilter.new()
	_boom.cutoff_hz = 160.0
	_shelf = AudioEffectHighShelfFilter.new()
	_shelf.cutoff_hz = OUTSIDE_SHELF
	AudioServer.add_bus_effect(_car_bus, _lowpass, 0)
	AudioServer.add_bus_effect(_car_bus, _boom, 1)
	AudioServer.add_bus_effect(_car_bus, _shelf, 2)
	_set_tone(0.0)


func _make_town_buses() -> void:
	_amb_bus = _bus(AMBIENCE_BUS, "Master")
	_amb_lowpass = AudioEffectLowPassFilter.new()
	_amb_lowpass.cutoff_hz = 20000.0
	_amb_lowpass.db = AudioEffectFilter.FILTER_12DB
	AudioServer.add_bus_effect(_amb_bus, _amb_lowpass, 0)
	AudioServer.set_bus_effect_enabled(_amb_bus, 0, false)
	var outdoors := _bus(OUTDOORS_BUS, AMBIENCE_BUS)
	# The street's echo: a birdsong or a bell comes back off the buildings
	# a moment later, softer and duller. Without it every bird is in a
	# studio.
	var verb := AudioEffectReverb.new()
	verb.predelay_msec = 45.0
	verb.predelay_feedback = 0.25
	verb.room_size = 0.55
	verb.damping = 0.7
	verb.spread = 1.0
	verb.hipass = 0.15
	verb.dry = 1.0
	verb.wet = 0.16
	AudioServer.add_bus_effect(outdoors, verb, 0)


func _bus(bus_name: String, send: String) -> int:
	var i := AudioServer.get_bus_index(bus_name)
	if i < 0:
		AudioServer.add_bus()
		i = AudioServer.bus_count - 1
		AudioServer.set_bus_name(i, bus_name)
	AudioServer.set_bus_send(i, send)
	return i


## How shut in the town's sounds are, 0 (outdoors) to 1 (the driver's seat).
func set_muffle(amount: float) -> void:
	amount = clampf(amount, 0.0, 1.0)
	if absf(amount - muffle) < 0.002 or _amb_bus < 0:
		return
	muffle = amount
	AudioServer.set_bus_effect_enabled(_amb_bus, 0, amount > 0.001)
	_amb_lowpass.cutoff_hz = 20000.0 * pow(MUFFLE_CUTOFF / 20000.0, amount)
	AudioServer.set_bus_volume_db(_amb_bus, MUFFLE_DB * amount)


## The next step down (and from Off back to full), for the menu button.
func next_step() -> void:
	for s in STEPS:
		if s < volume - 0.01:
			set_volume(s)
			return
	set_volume(STEPS[0])


func label() -> String:
	return "Off" if volume <= 0.0 else "%d%%" % roundi(volume * 100.0)


func _apply() -> void:
	AudioServer.set_bus_mute(0, volume <= 0.0)
	# Volume by ear: half the slider is about half as loud, not half the signal.
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(volume, 0.001) ** 1.6) if volume > 0.0 else -80.0)
