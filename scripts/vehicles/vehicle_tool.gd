class_name VehicleTool
extends Node
## A vehicle's working part: the tilting deck and winch of a tow truck, the
## mast and forks of a forklift, a crane truck's crane. The part's collision shapes move with it
## (Car.set_part_transform), so whatever sits on a deck or a pair of forks
## is carried by the physics, not stuck on.
##
## The driver works it with the actions work_up / work_down (R / G, d-pad
## up / down) and aux_in / aux_out (Y / H, d-pad right / left), and "hitch"
## (T, X) for anything that hooks on. A tool that uses_levers() also takes
## the right stick while RB ("work_levers") is held: the camera stays still
## and the handbrake (also on RB) is let be.

var car: Car
## Counts each time a moving part runs up against the end of its travel
## (forks at the top, deck stowed), for the clunk (WorkAudio).
var stops := 0

## How long the hydraulics take to come up to speed and to stop (s): a
## valve opening, not a switch, so loads aren't jolted.
const EASE_TIME := 0.18


static func make(kind: String) -> VehicleTool:
	match kind:
		"rollback":
			return RollbackTool.new()
		"forklift":
			return ForkliftTool.new()
		"crane":
			return CraneTool.new()
	return VehicleTool.new()


func setup(owner_car: Car) -> void:
	car = owner_car


## Called by the vehicle every physics step, before its wheels.
func physics(_delta: float) -> void:
	pass


## True while the part is out and the vehicle shouldn't drive off.
func holds_still() -> bool:
	return false


## The prompt when the driver tries to drive off while it holds the
## vehicle still ("" to say nothing).
func drive_off_hint() -> String:
	return "Raise the deck to drive off"


## The hitch key while driving: hook or unhook something. Returns a line
## for the HUD, or "" if this tool has nothing to hook.
func hitch_action() -> String:
	return ""


## One line about what the part is doing now ("Deck down", "Forks 1.2 m").
func status() -> String:
	return ""


## How hard the hydraulics are working, 0 (still) to 1 (full flow): the
## pump's whine follows it and the engine revs up to drive it.
func motion() -> float:
	return 0.0


## The controls for the HUD's card while driving: rows of [actions, what
## they do], e.g. [["work_up", "work_down"], "forks up / down"] (see
## Hud.set_controls).
func controls() -> Array:
	return []


## Moves a rate toward what the lever asks for at the hydraulics' pace.
static func ease_rate(rate: float, want: float, full: float, delta: float) -> float:
	return move_toward(rate, want, full / EASE_TIME * delta)


## Whether this tool works off the right stick while RB is held.
func uses_levers() -> bool:
	return false


## RB is held: the right stick is on the tool's levers, not the camera.
func levers_held() -> bool:
	return uses_levers() and car != null and car.driver != null and not GamePause.held() and Input.is_action_pressed("work_levers")


## The right stick as the tool's levers (x right, y up), -1..1 each, only
## while levers_held(); squared, so a small push is a slow, fine movement.
func lever_stick() -> Vector2:
	if not levers_held():
		return Vector2.ZERO
	var v := Vector2(Input.get_action_strength("camera_right") - Input.get_action_strength("camera_left"),
		Input.get_action_strength("camera_up") - Input.get_action_strength("camera_down"))
	return Vector2(fine(v.x), fine(v.y))


## A stick's -1..1 squared (keeping its sign): fine control near the middle.
static func fine(x: float) -> float:
	return x * absf(x)


## -1..1 from a pair of actions, only while someone is driving.
func _axis(neg: String, pos: String) -> float:
	if car.driver == null or GamePause.held(): # (held: typing in chat, or a menu)
		return 0.0
	return Input.get_action_strength(pos) - Input.get_action_strength(neg)
