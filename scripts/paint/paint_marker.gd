class_name PaintMarker
extends Node
## The marker someone is holding: the trigger, the hopper, reloading, and
## how wide the shots go (docs/design.md section 2, "Feel"). A child of
## the player; the player sets `trigger` from the Fire input each physics
## step and calls `step`. Officers can use one the same way.
##
## Semi-automatic: each pull fires one ball, up to the weapon's fire_rate
## (8 a second for the Islander) if you pull fast; holding the trigger
## fires at its hold_rate (5 a second). A pull made a moment too soon is
## kept and fired as soon as it can be, so fast pulls never feel eaten.
## The hopper holds 40; a reload takes 1.6 s (Reload key, or pulling on an
## empty hopper), and when you're not aiming it tops itself up on its own.
##
## Spread: the weapon's own while aimed and standing still, wider moving
## (RUN_SPREAD at a jog), widest from the hip (HIP_SPREAD, while the marker
## is still coming up).
##
## Throwables (Mustard Pickles, kind "grenade") go on letting go: hold Fire while
## aiming to wind up (`holding_throw`, which ThrowArc draws the arc for),
## let go to throw. They're carried, not reloaded: none left is none left
## until `refill()` or `fill(id)` (Ervin's sells them: Stores; the debug
## key fills everything).
## Each weapon keeps its own ammo through `switch_to` (the weapon wheel).
## `rate_mul` and `spread_mul` change the fire rate and spread for where
## it's fired from (PassengerSeat: half the rate, twice the spread).

## A shot went (for the HUD and sound): `kick` is the weapon's, in degrees.
signal fired(kick: float)
## The shooter's shot hit something: kind is "person" or "car", out is
## true when it put a person out, head when it was a head hit.
signal hit_confirmed(kind: String, out: bool, head: bool)

## Spread multipliers (not in the design, which only orders them).
const RUN_SPREAD := 2.5 ## at a jog while aiming (aim_run_speed)
const HIP_SPREAD := 4.0 ## the marker not yet up
const MOVING_FROM := 0.3 ## m/s: slower than this is standing still
## s without aiming before the hopper starts topping itself up.
const TOPUP_DELAY := 0.6
## s a pull made too early is kept for.
const PULL_BUFFER := 0.15
## Bloom (the weapon's "bloom") eases off at this rate (1/s): after a
## fifth of a second it's down to about a third.
const BLOOM_EASE := 6.0
## Where the Islander's barrel ends, in MarkerModel's space (each weapon's
## own is MarkerModel.spec(id).muzzle).
const MUZZLE := Vector3(0.0, 0.07, -0.535)

var weapon: Dictionary = PaintWeapons.ISLANDER
var ammo := int(PaintWeapons.ISLANDER["hopper"])
## Fire rate and spread times these (1 standing; PassengerSeat sets its own).
var rate_mul := 1.0
var spread_mul := 1.0
## True while a throwable is held back, ready to go on letting go.
var holding_throw := false
## Where the last step aimed from and at, and whether it was ready to fire
## (aimed and able to): what ThrowArc draws from.
var last_muzzle := Vector3.ZERO
var last_target := Vector3.ZERO
var last_ready := false
## Degrees: the cone the next shot can go in, as things are now (aimed
## or not, moving, the bloom): what the crosshair's ring shows.
var spread_now := 0.0
## Degrees of bloom on top of the weapon's spread now.
var bloom := 0.0
## s left of a reload (or a top-up), 0 when not reloading.
var reload_left := 0.0
## The trigger is held (set by the owner every physics step).
var trigger := false
## The shooter (whose shots these are, and whose body they leave from).
var shooter: Node3D

var _was_trigger := false
var _since_shot := 99.0
var _pull_wait := -1.0
var _not_aiming := 0.0
var _topping_up := false
var _audio: AudioStreamPlayer
var _connected := false
var _ammo_of := {} ## weapon id -> ammo left, for the ones not in hand


func _ready() -> void:
	_audio = AudioStreamPlayer.new()
	_audio.name = "MarkerSounds"
	_audio.max_polyphony = 4
	add_child(_audio)


## Change weapon with a full hopper of the new one.
func set_weapon(w: Dictionary) -> void:
	weapon = w
	ammo = int(w.get("hopper", 40))
	reload_left = 0.0
	_topping_up = false
	holding_throw = false


## Change weapon keeping each one's ammo (the weapon wheel): the one put
## away keeps what it had, the one taken out has what it had (a full
## hopper the first time).
func switch_to(w: Dictionary) -> void:
	if str(w.get("id", "")) == str(weapon.get("id", "")):
		return
	_ammo_of[str(weapon.get("id", ""))] = ammo
	weapon = w
	ammo = int(_ammo_of.get(str(w.get("id", "")), int(w.get("hopper", 40))))
	reload_left = 0.0
	_topping_up = false
	holding_throw = false


## Ammo left for a weapon (in hand or not).
func ammo_for(id: String) -> int:
	if id == str(weapon.get("id", "")):
		return ammo
	return int(_ammo_of.get(id, int(PaintWeapons.get_weapon(id).get("hopper", 40))))


## Everything full again: every hopper, every jar.
func refill() -> void:
	_ammo_of.clear()
	ammo = int(weapon.get("hopper", 40))
	reload_left = 0.0
	_topping_up = false


## One weapon full again (a store's top-up): its hopper, or its jars.
func fill(id: String) -> void:
	var full := int(PaintWeapons.get_weapon(id).get("hopper", 40))
	if id == str(weapon.get("id", "")):
		ammo = full
		reload_left = 0.0
		_topping_up = false
	else:
		_ammo_of[id] = full


## Carried, not reloaded (Mustard Pickles): reload_time 0.
func is_carried() -> bool:
	return float(weapon.get("reload_time", 1.6)) <= 0.0


## True while reloading or topping up.
func is_reloading() -> bool:
	return reload_left > 0.0


## True while a reload is the kind you see: the Reload key or an empty
## hopper, not the quiet top-up while the marker's put away.
func is_visible_reload() -> bool:
	return reload_left > 0.0 and not _topping_up


## 0..1 through the reload.
func reload_progress() -> float:
	var t := float(weapon.get("reload_time", 1.6))
	return 1.0 - reload_left / t if reload_left > 0.0 and t > 0.0 else 1.0


## Start a reload (the Reload key).
func reload() -> void:
	if ammo >= int(weapon.get("hopper", 40)) or reload_left > 0.0 or is_carried():
		return
	reload_left = float(weapon.get("reload_time", 1.6))
	_topping_up = false
	if reload_left <= 0.0:
		ammo = int(weapon.get("hopper", 40))


## One physics step. `can_fire`: not out, not in a car. `aiming`: Aim held;
## `aim_amount` 0..1 how far the marker is up; `speed` m/s on the ground;
## `jog_speed` the speed that counts as a full run; `muzzle` where the ball
## leaves; `target` what the crosshair is on.
func step(delta: float, can_fire: bool, aiming: bool, aim_amount: float, speed: float, jog_speed: float, muzzle: Vector3, target: Vector3) -> void:
	_connect_hits()
	last_muzzle = muzzle
	last_target = target
	last_ready = can_fire and aiming
	_since_shot += delta
	bloom *= exp(-BLOOM_EASE * delta)
	var spread := lerpf(HIP_SPREAD, 1.0, clampf(aim_amount, 0.0, 1.0)) * spread_mul
	if speed > MOVING_FROM:
		spread *= lerpf(1.0, RUN_SPREAD, clampf(speed / maxf(jog_speed, 0.1), 0.0, 1.0))
	var base := float(weapon.get("spread", 0.6))
	spread_now = base * spread + bloom
	var hopper := int(weapon.get("hopper", 40))
	if reload_left > 0.0:
		reload_left -= delta
		if reload_left <= 0.0:
			reload_left = 0.0
			ammo = hopper
			_topping_up = false
	if aiming:
		_not_aiming = 0.0
		if _topping_up:
			# Raised the marker mid top-up: it's not done.
			reload_left = 0.0
			_topping_up = false
	else:
		_not_aiming += delta
		if _not_aiming >= TOPUP_DELAY and ammo < hopper and reload_left <= 0.0 and float(weapon.get("reload_time", 0.0)) > 0.0:
			reload_left = float(weapon["reload_time"])
			_topping_up = true

	var pulled := trigger and not _was_trigger
	var released := _was_trigger and not trigger
	_was_trigger = trigger
	var throwable := str(weapon.get("kind", "ball")) == "grenade"
	if throwable:
		# Wound up while held (aimed, able to fire, a jar in hand); it goes
		# when Fire is let go.
		var was_holding := holding_throw
		var ready := _since_shot >= 1.0 / maxf(float(weapon.get("fire_rate", 1.0)) * rate_mul, 0.01)
		holding_throw = trigger and can_fire and aiming and ammo > 0 and (ready or was_holding)
		pulled = released and was_holding and can_fire and aiming
	if pulled:
		_pull_wait = PULL_BUFFER
	elif _pull_wait >= 0.0:
		_pull_wait -= delta
	if not can_fire or not aiming:
		_pull_wait = -1.0
		return
	var rate := float(weapon.get("fire_rate", 8.0)) * rate_mul
	var hold := 0.0 if throwable else float(weapon.get("hold_rate", 0.0)) * rate_mul
	var want := false
	if _pull_wait >= 0.0 and _since_shot >= 1.0 / maxf(rate, 0.01):
		want = true
	elif trigger and hold > 0.0 and _since_shot >= 1.0 / hold:
		want = true
	if not want or reload_left > 0.0:
		return
	_pull_wait = -1.0
	if ammo <= 0:
		reload()
		return
	var shots := PaintShots.find(get_tree())
	if shots == null:
		return
	var from := _clear_muzzle(muzzle)
	shots.fire(from, target - muzzle, shooter, weapon, spread_now / base if base > 0.0 else 1.0)
	ammo -= 1
	_since_shot = 0.0
	bloom += float(weapon.get("bloom", 0.0)) * spread_mul
	_play(PaintSounds.pop(), -12.0)
	fired.emit(float(weapon.get("kick", 0.0)))


## Where a person's marker shoots from: its barrel, once it's up; the
## right shoulder before that.
static func muzzle_of(model: HumanoidModel) -> Vector3:
	if model.skeleton != null:
		var m := model.skeleton.get_node_or_null("Marker") as Node3D
		if m != null and m.visible:
			return m.global_transform * (MarkerModel.spec(model.weapon_id)["muzzle"] as Vector3)
	return model.global_transform * Vector3(0.25, model.height * 0.8, -0.4)


## The barrel can be through a wall the shooter is pressed up against: then
## the ball leaves from where the wall is, not from the far side of it.
func _clear_muzzle(muzzle: Vector3) -> Vector3:
	if shooter == null or not shooter.is_inside_tree():
		return muzzle
	var q := PhysicsRayQueryParameters3D.create(shooter.global_position + Vector3.UP * 1.3, muzzle, PaintShots.MASK)
	if shooter is CollisionObject3D:
		q.exclude = [(shooter as CollisionObject3D).get_rid()]
	var h := shooter.get_world_3d().direct_space_state.intersect_ray(q)
	if h.is_empty():
		return muzzle
	return (h["position"] as Vector3) - (muzzle - q.from).normalized() * 0.02


func _connect_hits() -> void:
	if _connected:
		return
	var shots := PaintShots.find(get_tree())
	if shots == null:
		return
	_connected = true
	shots.hit.connect(_on_hit)


func _on_hit(info: Dictionary) -> void:
	if info.get("shooter") != shooter or shooter == null:
		return
	var kind := str(info["kind"])
	if kind != "person" and kind != "car":
		return
	var out := bool(info.get("out", false))
	var head := bool(info.get("head", false))
	if kind == "person":
		_play(PaintSounds.out_confirm() if out else (PaintSounds.head_tink() if head else PaintSounds.thwack()), -4.0 if out else -6.0)
	hit_confirmed.emit(kind, out, head)


## A sound from the shooter's marker (the player's slap on being hit).
func play_sound(stream: AudioStream, db: float) -> void:
	_play(stream, db)


func _play(stream: AudioStream, db: float) -> void:
	if _audio == null or not _audio.is_inside_tree():
		return
	_audio.stream = stream
	_audio.volume_db = db
	_audio.play()
