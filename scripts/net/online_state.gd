class_name OnlineState
extends RefCounted
## What a player's game sends twenty times a second about where they are
## (Online._state), packed small: about 65 bytes on foot, 70 driving.
##
##   u8  mode       FOOT, DRIVE or RIDE (a passenger)
##   f64 t          the sender's clock (s), for smoothing at the other end
##   f32 x3         where: the body's feet, or the vehicle's origin
##   f32 x4         which way: the body's or vehicle's rotation (a quaternion)
##   f32 x3         how fast (m/s)
## on foot:
##   u8  aim        0..255, the marker raised
##   i8  aim_pitch  -128..127 for -90..90 degrees
##   u8  flags      1 crouching, 2 rolling
##   u8  weapon     which is in hand (WEAPONS, as PaintWeapons ids)
##   u8  hand       1 a jar held back to throw, 2 none left to throw
##   u8  reload     0 not reloading, else 1..255 through it
##   u8  shots      how many they've fired, round past 255: a change is a
##                  shot (the kick, the pump, a jar thrown), and one lost
##                  packet doesn't lose it
## driving or riding:
##   f32 rpm, i8 gear, i8 throttle (-127..127), u8 brake, i8 steer (-127..127
##   for the full lock either way), u8 skid, u8 flags (1 handbrake, 2 horn,
##   4 limiter, 8 and 16 a police car's lights: PoliceGear.Mode), f32 steer
##   lock (rad)

enum { FOOT, DRIVE, RIDE }

## The port the server listens on (UDP).
## Where a game keeps its online token, name, address and settings.
const SAVE_PATH := "user://online.cfg"
const PORT := 24680
## The address Play connects to: the town's own server, by name (an A
## record on playtca.ca, docs/website.md), so it can move without a new
## build. Now a DigitalOcean droplet in Toronto, shared with another
## project (docs/online.md).
const DEFAULT_HOST := "server.playtca.ca"
## Where that name points today: used when the name can't be looked up
## (the record not made yet, or a resolver having a bad day), so Play
## still finds the town. Update it with the record if the server moves.
const DEFAULT_IP := "159.89.123.220"
## Players on one server (docs/online.md: 16 for the first release).
const MAX_PLAYERS := 16
## Sends a second, each way.
const SEND_RATE := 20.0
## Bumped whenever what's sent changes: a game and a server that don't
## match can't play together.
## 2: the look kept in the account (hello's "look_data", ask "look").
## 3: everyone's cars on the street (_town_cars, a player's "oid").
## 4: the street records' boards (_town_boards, ask "record").
## 5: the houses (_town_houses, ask "house_buy" and "house_sell").
## 6: the weapon in hand, reloading and the shots, on foot.
const PROTOCOL := 6
## The weapons by the number sent for them (a new one goes on the end).
const WEAPONS: Array[String] = ["islander", "farmhand", "lobbyist", "jam_jars", "tourist_season"]
## The longest name a player can go by.
const NAME_MAX := 20


## The Online autoload (scripts/net/online.gd), for the class scripts
## (which can't name an autoload: the tools load them before there is one).
static func net() -> Node:
	return (Engine.get_main_loop() as SceneTree).root.get_node_or_null("Online")


## True while this game is playing online.
static func online() -> bool:
	var n := net()
	return n != null and bool(n.call("online"))


## A name as others will see it: trimmed, one line, NAME_MAX at most.
static func clean_name(n: String) -> String:
	var out := ""
	for ch in n.strip_edges():
		if ch.unicode_at(0) >= 32 and ch != "\n":
			out += ch
	out = out.substr(0, NAME_MAX).strip_edges()
	return out if out != "" else "Islander"


## The state of `p` (the player on this machine) as sent.
static func pack(p: PlayerController) -> PackedByteArray:
	var car := p.vehicle
	var mode := FOOT if car == null else (RIDE if p.passenger else DRIVE)
	var xf := p.global_transform if car == null else car.global_transform
	var vel := p.velocity if car == null else car.linear_velocity
	var b := _head(mode, xf, vel)
	if car == null:
		b.put_u8(int(clampf(p.model.aim, 0.0, 1.0) * 255.0))
		b.put_8(int(clampf(p.model.aim_pitch / (PI * 0.5), -1.0, 1.0) * 127.0))
		b.put_u8((1 if p.crouching else 0) | (2 if p.is_rolling() else 0))
		_put_hands(b, p.model.weapon_id, p.model.throw_hold, p.model.hand_empty, p.model.reload, p.shots)
	else:
		b.put_float(car.shown_rpm)
		b.put_8(clampi(car.gear, -1, 12))
		b.put_8(int(clampf(car.throttle_input(), -1.0, 1.0) * 127.0))
		b.put_u8(int(clampf(car.brake_applied, 0.0, 1.0) * 255.0))
		var lock := deg_to_rad(maxf(1.0, car.max_steer_degrees))
		b.put_8(int(clampf(car.steer_angle / lock, -1.0, 1.0) * 127.0))
		b.put_u8(int(clampf(car.skid, 0.0, 1.0) * 255.0))
		var horn := mode == DRIVE and Input.is_action_pressed("horn") and not GamePause.held()
		var lights := int((car.police as PoliceGear).mode) if car.police is PoliceGear else 0
		b.put_u8((1 if car.handbrake_on else 0) | (2 if horn else 0) | (4 if car.at_limiter() else 0) | (lights << 3))
		b.put_float(lock)
	return b.data_array


## A state made up (the test players, tools/net_bot.gd): `s` has the keys
## unpack gives.
static func pack_values(mode: int, xf: Transform3D, vel: Vector3, s := {}) -> PackedByteArray:
	var b := _head(mode, xf, vel)
	if mode == FOOT:
		b.put_u8(int(float(s.get("aim", 0.0)) * 255.0))
		b.put_8(0)
		b.put_u8(1 if s.get("crouch", false) else 0)
		_put_hands(b, str(s.get("weapon", "islander")), bool(s.get("throw_hold", false)), bool(s.get("hand_empty", false)),
			float(s.get("reload", -1.0)), int(s.get("shots", 0)))
	else:
		var lock := deg_to_rad(34.0)
		b.put_float(float(s.get("rpm", 2000.0)))
		b.put_8(int(s.get("gear", 2)))
		b.put_8(int(clampf(float(s.get("throttle", 0.3)), -1.0, 1.0) * 127.0))
		b.put_u8(int(clampf(float(s.get("brake", 0.0)), 0.0, 1.0) * 255.0))
		b.put_8(int(clampf(float(s.get("steer", 0.0)) / lock, -1.0, 1.0) * 127.0))
		b.put_u8(0)
		b.put_u8(2 if s.get("horn", false) else 0)
		b.put_float(lock)
	return b.data_array


## What's in their hands, on foot (the four bytes after the flags).
static func _put_hands(b: StreamPeerBuffer, weapon: String, throw_hold: bool, hand_empty: bool, reload: float, shots: int) -> void:
	b.put_u8(maxi(0, WEAPONS.find(weapon)))
	b.put_u8((1 if throw_hold else 0) | (2 if hand_empty else 0))
	b.put_u8(0 if reload < 0.0 else 1 + int(clampf(reload, 0.0, 1.0) * 254.0))
	b.put_u8(posmod(shots, 256))


static func _head(mode: int, xf: Transform3D, vel: Vector3) -> StreamPeerBuffer:
	var b := StreamPeerBuffer.new()
	b.put_u8(mode)
	b.put_double(Time.get_ticks_usec() / 1000000.0)
	_put_v3(b, xf.origin)
	var q := xf.basis.orthonormalized().get_rotation_quaternion()
	b.put_float(q.x)
	b.put_float(q.y)
	b.put_float(q.z)
	b.put_float(q.w)
	_put_v3(b, vel)
	return b


## A state as a Dictionary (keys as in pack), or {} for one that's broken.
static func unpack(data: PackedByteArray) -> Dictionary:
	if data.size() < 1 + 8 + 40:
		return {}
	var b := StreamPeerBuffer.new()
	b.data_array = data
	var s := {}
	s.mode = b.get_u8()
	s.t = b.get_double()
	s.pos = _get_v3(b)
	var q := Quaternion(b.get_float(), b.get_float(), b.get_float(), b.get_float())
	if not q.is_finite() or q.length_squared() < 0.5:
		return {}
	s.rot = q.normalized()
	s.vel = _get_v3(b)
	if not (s.pos as Vector3).is_finite() or not (s.vel as Vector3).is_finite():
		return {}
	if s.mode == FOOT:
		if b.get_available_bytes() < 3:
			return {}
		s.aim = b.get_u8() / 255.0
		s.aim_pitch = b.get_8() / 127.0 * PI * 0.5
		var f := b.get_u8()
		s.crouch = f & 1 != 0
		s.rolling = f & 2 != 0
		s.weapon = "islander"
		s.throw_hold = false
		s.hand_empty = false
		s.reload = -1.0
		s.shots = -1 # (none heard)
		if b.get_available_bytes() >= 4:
			var w := b.get_u8()
			s.weapon = WEAPONS[w] if w < WEAPONS.size() else "islander"
			var h := b.get_u8()
			s.throw_hold = h & 1 != 0
			s.hand_empty = h & 2 != 0
			var r := b.get_u8()
			s.reload = (r - 1) / 254.0 if r > 0 else -1.0
			s.shots = b.get_u8()
	else:
		if b.get_available_bytes() < 14:
			return {}
		s.rpm = b.get_float()
		s.gear = b.get_8()
		s.throttle = b.get_8() / 127.0
		s.brake = b.get_u8() / 255.0
		var steer := b.get_8() / 127.0
		s.skid = b.get_u8() / 255.0
		var f := b.get_u8()
		s.handbrake = f & 1 != 0
		s.horn = f & 2 != 0
		s.limiter = f & 4 != 0
		s.lights = (f >> 3) & 3 # a police car's lights and siren (PoliceGear.Mode)
		s.steer = steer * b.get_float()
	return s


## Where a state says its player is, quickly (for the server's checks).
static func position_of(data: PackedByteArray) -> Vector3:
	if data.size() < 1 + 8 + 12:
		return Vector3.INF
	return Vector3(data.decode_float(9), data.decode_float(13), data.decode_float(17))


## The velocity a state says (m/s), or Vector3.INF for one that's broken.
static func velocity_of(data: PackedByteArray) -> Vector3:
	if data.size() < 1 + 8 + 12 + 16 + 12:
		return Vector3.INF
	return Vector3(data.decode_float(37), data.decode_float(41), data.decode_float(45))


## The vehicle `p` is in, as others need to draw it: {} on foot.
static func vehicle_desc(p: PlayerController) -> Dictionary:
	var car := p.vehicle
	if car == null:
		return {}
	return {
		"model": car.model_id,
		"paint": car.paint,
		"livery": car.livery,
		"unit": car.unit,
		"plate": car.plate,
		"parts": Array(car.parts),
		"seat": "ride" if p.passenger else "drive",
	}


static func _put_v3(b: StreamPeerBuffer, v: Vector3) -> void:
	b.put_float(v.x)
	b.put_float(v.y)
	b.put_float(v.z)


static func _get_v3(b: StreamPeerBuffer) -> Vector3:
	return Vector3(b.get_float(), b.get_float(), b.get_float())
