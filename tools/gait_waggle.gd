## (Loaded by path: tools/ is not imported, so no class_name.)
## The left stick thrown about as a player does, for gait_check.gd and
## action_studio.gd's waggle clip: what the stick says at `t` seconds,
## as [heading (radians, 0 north, + west), speed (m/s)].

## Each part: [until (s), name].
const PARTS := [
	[1.5, "ahead"],
	[4.0, "zigzag"], # side to side, a little
	[6.0, "waggle"], # side to side, hard
	[8.5, "reverse"], # doubling back
	[10.5, "circle"], # the stick circled
	[12.5, "taps"], # pushed every which way and let go
	[14.0, "jitter"], # half tilted, a shaky thumb
	[20.0, "about"], # turning round and walking back, held
	[24.8, "quarter"], # quarter turns, held
	[28.0, "stand"], # turning round from a stand
]
const LENGTH := 28.0


static func part(t: float) -> String:
	for p: Array in PARTS:
		if t < float(p[0]):
			return str(p[1])
	return "stand"


static func stick(t: float) -> Array:
	var walk := 1.9
	match part(t):
		"ahead":
			return [0.0, walk if t > 0.5 else 0.0]
		"zigzag":
			return [0.6 if int(t / 0.4) % 2 == 0 else -0.6, walk]
		"waggle":
			return [1.4 if int(t / 0.3) % 2 == 0 else -1.4, walk]
		"reverse":
			return [0.0 if int(t / 0.7) % 2 == 0 else PI, walk]
		"circle":
			return [(t - 8.5) * 4.0, walk]
		"taps":
			var k := int(t / 0.5)
			var r := RandomNumberGenerator.new()
			r.seed = k
			return [r.randf_range(-PI, PI), walk if t - k * 0.5 < 0.3 else 0.0]
		"about":
			return [0.0 if int((t - 14.0) / 1.5) % 2 == 0 else PI, walk]
		"quarter":
			return [PI * 0.5 * floorf((t - 20.0) / 1.2), walk]
		"stand":
			var k := fmod(t - 24.8, 1.6)
			return [0.0 if int((t - 24.8) / 1.6) % 2 == 0 else PI, walk if k > 0.8 else 0.0]
	# A shaky thumb, half over: a stroll, wandering a little.
	return [sin(t * 47.0) * 0.25 + sin(t * 29.0) * 0.15, 1.3]
