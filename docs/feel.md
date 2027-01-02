# What good driving feels like

The first pillar (`docs/design.md`): **driving feels right, and every car
feels like the real one.** This file says what that means, a piece at a
time, so we tune against it and not just by guesswork. It's the bar, like
`docs/style.md` is for the look. When Joe drives something and says "that's
it" or "that's wrong", it goes in the tables at the bottom.

The model is a sim people played for years for the feel alone, graphics
or not: it felt like riding a dirt bike. Ours should feel like driving
*that* car, on *that* street.

## The test anyone can do

**Is driving to the Tim's for no reason fun, on a pad and on a keyboard?**
No job, no event, no police. Just the drive. If it isn't, nothing built
on top will fix it.

## What Joe decided (2026-12-01)

- **The reference car is the Civique.** It already feels the best of
  the ones Joe has found on the street. It gets right first; the others
  are checked against it.
- **How hard: well past Forza, short of the bike sims.** Forza is "about
  10% too arcadey". The two dirt-bike sims Joe put hundreds of hours into
  were hard, maybe a bit too hard, but once you got used to them they felt
  like the real thing, and practice made you good. So: **easy to pick
  up, a little bit hard: there's skill in it.** (Joe, 2026-12-02,
  correcting "it should hurt": he never meant punishing, just room to
  get good.) A new player gets round town with the help on; a good one
  turns it off and is quicker. Nothing punishes learning: taking a second
  go at backing a trailer in costs nothing, doing it well earns a bit.
- **The tyres should let go more.** Joe wants more room to break the
  tyres loose and catch them (section 2).
- **A manual gearbox, as an option.** The clutch done for you on a pad or
  keyboard; a real clutch pedal for someone with a wheel and pedals
  (section 4).
- **Pad first.** It has to work on a keyboard too, but a controller is
  what it's tuned on and checked with first (`tools/hot_lap.gd -- --pad`,
  the stick in `Car._stick_steer`).
- **No wheel yet.** Wheel and pedal support (a real clutch, an
  H-shifter, force feedback) comes later.

## What you feel, piece by piece

Each piece: what right is, how we check it now, and what's still open.

### 1. The weight

**Right:** you can feel how heavy the car is before you look at it. A
Halfton leans and wallows into a corner and takes a moment to settle; a
small hatch darts. Braking hard, the nose dives and the back goes light,
so braking into a turn makes it rotate. Pulling away, the back squats.

**Now:** a real body on sprung wheels; grip goes with the weight on each
tyre, so weight moving round *is* the handling (`Car` header). The body
lean you see is drawn on top (`Car._sway_body`).
**Check:** `tools/car_test.gd` (settling, "seen"),
`tools/car_studio.gd -- --sway=lean,dip`.

### 2. The tyres: the limit and past it

**Right:** you can feel where the grip ends. The tyre gives more and more
up to a point, then lets go a bit, and that "let go" is what you feel
and catch. Good drivers live just under it; a slide is something you
can hold and catch with the throttle and a bit of opposite lock, not
an on/off switch.

**Now:** across the road a tyre's grip builds with how far it's slipping,
peaks at about 7 degrees of slip, then lets go a little: by about 20 degrees
it has given back 15% (`Car.TYRE_FALLOFF`, `FALLOFF_FROM`, `FALLOFF_TO`,
the same in `TcaCar`; a model's `"tyres"` can set its own `"falloff"`).
The drop comes in between 10 and 30 km/h (`FALLOFF_KMH`), so parking,
nudging and a tow truck lining up are as they were. Grip up to the
limit is unchanged (the Civique still corners at 0.74 g), but a car that's
broken loose keeps sliding further: the Civique's handbrake turn went from
194 to 221 degrees. With the traction help on, the Pony GT out of a slow
corner now slides 27 degrees, not 19, and comes out at 28 km/h, not 50.
That's the point, but Joe needs to drive it to say if it's too much.

**Wheelspin (2026-12-01).** A driven tyre can spin faster than the road
(`Car._wheel_push`, the same in `TcaCar`): past its grip the engine's push
that the road doesn't take spins the wheel and the engine up, the revs
climb with it, and a spinning tread pushes with less (`SPIN_KEEP`, 85%
rolling along, less again spinning on the spot, `SPIN_STILL`), so once a
strong car's tyres are lit they stay lit. A cornering tyre has less left
to push with, so power in a hard corner breaks it loose sooner. The driven
tyres turn together (`_driven_spin`: a limited-slip axle, and a
four-by-four's centre coupling). Pulling away floored, the clutch (or a
torque converter) gives half as much again as the engine's steady pull
until the wheels catch up (`LAUNCH_BITE`). On the handbrake, floored, the
revs are held up to three quarters of the redline and the back wheels hold
with all their grip at a crawl: a front-driver spins its fronts where it
stands (Joe: "fwd cars with the hand brake on should do a burnout").
On soft ground `SPIN_LOSS` is what a spinning tyre loses instead.
With the help off, from a standstill flat out: the Pony GT's rear tyres
spin up to 14 m/s ahead of the road and smoke to about 55 km/h; the
Civique chirps for a second; on the handbrake the Civique sits at about
4,900 rpm with its fronts 10 m/s ahead, creeping to 4 km/h in 1.5 s.
**The throttle steers a drift (2026-12-03).** A spinning tyre's tread slides
along its slip, so the road's pull on it splits between along and across
as it spins ahead of the road and slides across it (`Car` SPIN_SIDE_FLOOR,
the same in `TcaCar`). It used to hold the same sideways grip however fast
it spun, so past a third of the pedal the throttle did nothing to a drift
but run the engine into the limiter: the Pony GT round a circle sat on it
6.5 s of 10, the tyres 23 m/s ahead, slowing from 44 to 34 km/h. Now more
throttle pushes the car on and lets the back out: it holds 26 degrees at
30% of the pedal, 29 at 40, 31 at 50 and 43 at 60 (past that, the same
hands spin it: more lock or less pedal), keeps its 44 km/h, never touches
the limiter, the tyres 4 to 8 m/s ahead.
**Check:** `tools/drift_throttle.gd` (a bot holds a slide with the throttle
fixed at each amount: the band that held and whether the angle climbs),
`tools/drift_check.gd`.
**Check:** `tools/launch_check.gd` (`--car=pony_gt --help=0`,
`--handbrake=2`, `--corner`), `tools/steer_feel.gd` (lane change, weave,
slide angle, spins; `--kmh=140 --swerve`), `tools/car_test.gd`
(cornering, handbrake turn), `tools/hot_lap.gd` (`--pad`).

### 3. Steering

**Right:** the car goes where you point it at the first touch, with no
lag and no twitch. On a pad, small stick moves make small changes at
speed. On a keyboard, a tap is a lane change, not a spin. Full lock
at parking speed, much less at 100.

**Now:** stick shaping by speed (`Car._stick_steer`), keyboard easing by
weight (`STEER_EASE`), and the driving help in Controls, each **full,
some or off** (`DriveSettings`, a ladder to climb):
- steering help, full: the lock at speed is what the tyres can use
  (`Car.ASSIST_GRIP`); some: a third more (`ASSIST_GRIP_SOME`), so a hard
  turn can push past the peak and start a slide; off: the car's own lock,
  falling with speed to twice its `high_speed_degrees`
  (`OFF_LOCK_AT_SPEED`; it was once, and at 140 the Civique couldn't be
  made to let go).
- "some" is a rung of its own (2026-12-03): the player's lock is
  `SOME_LOCK` (30%) of the way from full's to off's. It used to be full
  with a third more grip, which at speed is nearly nothing: an 80 km/h
  lane change turned the Civique 13 degrees a second against full's 10
  and off's 33, and a full-lock swerve at 140 couldn't move its tail. Now
  21 a second, and the swerve steps the tail out 6 degrees and catches
  it (off: 43). The Pony GT, floored through that swerve, spins on
  "some"; lift and it holds.
- traction help, full: eases the power once the tail is 5 degrees out,
  or the driven tyres spin 0.4 m/s ahead of the road (`SPIN_HELP`); some:
  lets you hold a slide and only eases from 9 degrees
  (`TRACTION_FROM_SOME`) or 1.8 m/s of spin; off: all the power. (Not the
  spin part in mud or sand, where the tyres have to spin to dig through.)
Floored out of a slow corner on full lock (the keyboard's worst case),
the Pony GT holds a 40 degree slide on full, a 52 degree one on some, and
spins with it off (and so does the Halfton). Swerving full lock at 140
with the help off, the Civique's tail steps out 43 degrees on the
throttle (held, just), the Pony GT and the Halfton spin.
The help only takes away, so with less of it a good driver is quicker.
A pad's stick has the settings every driving sim has, in Controls under
Driving (`DriveSettings`, saved in `controls.cfg` "driving"; none of them
touch the keyboard or the computer drivers): the **deadzone** (6%, 3%,
0%, 10%, 20%; the steer actions' own in the input map, so what's past it
still reaches full lock, and 0 is really 0; 6% to start (Joe, 2026-12-03),
past most worn sticks' drift and near the 0 to 3% sim players run; it was
the input map's 20%, the first fifth of the stick doing nothing), the **curve** (straight, some, lots: `Car.STICK_CURVE`, 0.3, times 0, 1
or 1.67, half the stick at 100 km/h a half, 0.39 or 0.31 of the lock;
straight across at parking speeds either way) and the **steering speed**
(slower, normal, quicker: `Car.STICK_RATE` times 0.7, 1 or 1.4, and
`STICK_SETTLE` over it). None
limits countersteer: the help's lock (`_assisted_lock`) still leaves that
free.
**Highway speed on a pad (2026-12-31).** Joe: "a little hard to control at
high speeds. the turning or adjusting on the roads is a little jarring
too. I am playing on game pad". `tools/pad_feel.gd` drives a thumb's moves
(a nudge, a lane change, a bend, an S-bend, a long sweeper) at 100 and
140 and found two things:
- **The car's nose swung past the turn.** A thumb puts the stick over in
  a tenth of a second and the wheel followed it as fast, which at 140
  swings the nose past where it settles and back: the Civique's yaw went
  55% over its settled turn in an S-bend, the Pony GT's 44%, the
  Halfton's 75%. Now the wheel trails the stick a touch at speed
  (`Car.STICK_SETTLE`, 0.16 s more by 130 km/h, none below 50, none while
  the tail's out so a slide's still caught at once): 9%, 16% and 32%,
  the bends about as quick as before and the jolt (how fast the sideways
  g changes) down a fifth.
- **The stick's middle barely turned the car and its outer part four
  times as hard.** Held at 140, a quarter of the stick gave 0.08 g, half
  0.20, three quarters 0.37 and all of it 0.61: a fast bend that needed
  more than half the stick came on in a lurch. The curve's "some" (the
  start) is now 0.3, was 0.5: 0.09, 0.20, 0.33, 0.50 g, the outer part
  twice the middle, not four times. The old one is "lots".
Not changed: what full stick gets at speed with the help full (about 0.5
g at 140 once it's settled; the tyres can give 0.8). More lock there was
tried (an understeer allowance in `_assisted_lock`): the cars didn't
corner harder, the nose just swung further (76% over, the Halfton's tail
11 degrees out at 140).
**Leaning on it at speed (2027-01-02).** Joe: "the vehicles are still a
bit hard to control at high speeds. I want racing and driving to be
rewarding but not too hard". `tools/speed_feel.gd` takes a fast corner the
way you would racing (half and all of the stick held on a steady foot,
lifting mid-corner, braking into a bend, a swerve) at 100 and 140 with
each help, and found the ladder had no good rung at speed:
- **Full help couldn't use the grip.** Its lock was worked out from the
  speed alone, as if the tyres didn't slip, but these tyres slip about
  7 degrees at their best: all of the stick at 140 turned the Civique's
  wheels 1.5 degrees and pulled 0.46 g, where its tyres give 0.8; braking
  into a bend at 140, 0.15 g. You ran wide of a fast bend with the stick
  right over.
- **Off (and "some" on the Civique) spun on ordinary racing moves:** a
  swerve at 100 or 140, braking into a bend; the Halfton on a steady 60%
  of the stick at 140.
Now, with the help on, over 50 km/h (in from 50 to 90, so town corners
are as they were: `turn_check.gd` the same at 30 and 45) the front tyres
are held at 0.83 of their grip measured from where the front axle is
really going (`Car._front_at_peak`, `FRONT_PEAK_OVER` 1.2), and the stick's
end asks for a bit of their slip on top (`ASSIST_SLIP`). So the whole
stick uses the grip, never asks for more, and once the tail steps out the
help stops turning in and steers into it, as stability control does.
"Some" holds them 1.3 times further (`FRONT_PEAK_SOME`): the tail comes
out and it only catches a big one. Off is as it was: the car's own.
On a flat pad, the Civique, Pony GT, Halfton and Corollary (and the
Imprezzo, Charlatan, Crown Vic, Rammer and Sole, no spins either):
- full: the held corners 0.37, 0.45, 0.33, 0.35 g on average, now 0.57,
  0.65, 0.52, 0.52; all of the stick at 140 the Civique 0.75 g, braking
  into a bend at 140 0.46 g; still no spins, the tail out 3 to 5 degrees at
  most (the trucks 8, the Charlatan 10: big engines pushing at 140).
- some: the Civique's swerve at 140 spun; now nothing spins, and a hard
  swerve or a brake into a bend puts the tail 20 to 26 degrees out and
  catches it. Holds 0.67 to 0.78 g. On Low's 30 Hz physics, "some" spun
  four times and now twice (just past 30 degrees).
- the stick keeps its shape: a quarter, half, three quarters and all of
  it at 140 on full, the Civique 0.16, 0.34, 0.57, 0.85 g (was 0.09, 0.20,
  0.33, 0.50); the thumb moves overshoot as before (9, 18, 34%), the jolt
  up with the g (the worst 1.3 to 2.2 g/s). Twice the extra lock made
  the middle twitchy (0.64 g at half); held at the tyres' very peak, full
  stick swung the nose 60% past the turn.
- the keyboard: an 80 km/h tap on full moves the car 1.0 m sideways, was
  0.7; no spins (`steer_feel.gd`).
- the Riverside ring on a pad, full help, one run each (`hot_lap.gd
  --lap=ring --pad --no-traffic`): the Civique had 2 hard stops, a spin and
  a tip, now a hard stop and a spin (both against parked police cars); the
  Pony GT got stuck and gave up, now goes round in 8:05. One run of that
  lap is chaotic: read it as a sign, not a number.
**Check:** `tools/pad_feel.gd` (a pad at highway speed: overshoot, jolt,
`--holds` the sideways g at each share of the stick),
`tools/speed_feel.gd` (a fast corner leaned on: held, lifted, braked, a
swerve; spins, the tail, the g held; `--physics=30` as Low),
`tools/steer_feel.gd` (each car with the help off, some and
full), `tools/hot_lap.gd -- --pad` (`--stick-deadzone=10
--stick-curve=straight --stick-speed=quicker` for a lap on other stick
settings, the thumb read through the deadzone), `tools/controls_check.gd`
(the levels and the stick settings save, a real stick's reading through
the input map at each deadzone, the curve and speed in the car).

### 4. The engine and the gearbox

**Right:** every car sounds and pulls like itself. You hear the revs
climb and the shift, feel the push drop off near the top, and know which
gear you're in without looking. The real numbers (power, torque, weight,
0-100, top speed) are already the car's; the *character* is the next bit.

**Now:** torque curves and the gearbox from the real specs
(`CarModels` "real", `tools/car_specs.gd -- --drive`); each car has its
own sounds (`CarAudio`). The wheels and the engine have their own turning
weight (`Car.WHEEL_ROT_MASS`, `ENGINE_INERTIA`): through a low gear the
engine weighs a lot at the tyres, so first and second pull a little less
hard than the car's weight alone would say, and top gear barely
differently (Joe, 2026-12-01: "second gear seems too quick"). The
Civique's second now lasts 4.8 s (53 to 91 km/h), was 4.3; its 0-100 is
10.5 s against the real one's 10.0 (was 9.6), and the other cars' times
moved toward their real ones (the Imprezzo 4.5 to 5.1 s, real 5.1). **Gearbox: automatic or manual** (Controls,
Driving; `DriveSettings.manual`, `Car.manual_gears`). With the manual you shift
(Shift up and Ctrl down on a keyboard, B up and X down on a pad, where RB
stays the handbrake and X still hitches once stopped), and the clutch is
done for you: the engine bounces off the limiter until you shift, a
shift down that would over-rev it doesn't happen, and stopped, it drops
back into first. Holding the brake when stopped still reverses.
**Check:** `tools/car_test.gd` ("manual": 0-100 shifting by hand, the
Civique's 9.8 s against the automatic's 9.6).
**Drifting on the automatic** (Joe, 2026-12-03: "it won't shift ... when
I'm on the limiter", so a rear-driver couldn't drift a roundabout). The
automatic used to shift on the road's speed alone, so sideways with the
tyres lit it sat in first on the limiter, the fuel cut catching the
tyres on every bounce. Rolling (over `Car.SHAFT_KMH`, 15 km/h) it now
shifts on its output shaft, which turns with the driven tyres, spinning
or not, as a real one does: up a gear on the limiter, but only into a gear
turning a quarter of the redline at the road's speed (`SHAFT_UP_FLOOR`:
second round a roundabout, not fifth); and once the tyres have been lit
it holds that gear for `LIT_HOLD` (1.5 s) after they hook up, no kickdown
or dropping back, so it doesn't hunt. Standing still it holds first for a
burnout, as before. The Pony GT held at 20-25 degrees round a circle,
floored: was first gear, 8 of 10 s on the limiter, the tyres 9 m/s ahead
of the road; now second, 23 m/s ahead, with the throttle left to steer it.
**Check:** `tools/drift_check.gd` (a bot holds a slide round a circle,
the help off: gear, revs, limiter time), `tools/launch_check.gd --corner`.
Only sideways (sliding more than about 10 degrees, `SIDEWAYS_SHARE`) or
at the top of a gear does it read the spinning tyres: straight off the
line with the tyres lit it used to go up to second at 30 km/h, bog at the
converter's revs for a second and a half and drop back to first at 49
(the Pony GT, help off). Now it holds first to 68, 0-68 in 4.3 s, was 5.0.
**The shift map and the pedal (2026-12-03).** The automatic only went up
at the redline or on over half the pedal, so a gentle drive ran the
Civique to 6,000 rpm in every gear (at 70 km/h in second at 4,950). Now
the lighter the foot, the sooner it goes up (`SHIFT_LIGHT`: 30% of the
way from idle to the redline) and the later it comes down; floored it's as
it was; lifted right off it holds its gear, so the engine holds you back
into a corner; in 4L it holds its low gears. At 70 km/h on a quarter of
the pedal the Civique is in fourth at 2,450 rpm, the Rammer at 90 in
fifth at 2,360. The pedal gives more of the engine early in its travel
(`PEDAL_CURVE` 1.5: a quarter asks for 35%, half for 65%), as a real
throttle opens (the player's; the computer drivers are tuned to it straight); flat out is flat out, so the keyboard and every 0-100 are
as they were.
**Check:** `tools/coast_check.gd` (CRUISE: the gear, revs and time at 30,
50, 70 and 90 km/h on a light foot, `--foot=0.25,0.5`, and the shifts;
COAST: the slowing lifting off in gear).
**Knowing when to shift** (Joe, 2026-12-02: "it's hard to tell when to
shift"; a shift chime was tried and taken out: "the ding is bad"). The HUD's speedometer is
a speed sign (`SpeedSign`, `Hud.set_revs`) with the revs along its foot:
ink to the revs, the shift window in sticker gold (from `Car.shift_rpm`: the
first revs where the next gear pulls as hard, from the car's own torque
curve, never later than nine tenths of the redline; with these engines it's
nearly always that cap, as in the real cars), red clay past the redline. The
tab hung under it says the gear; as you reach the window it turns gold with
a ▲ and the gear to change to, and on the limiter the revs and the tab pulse
red clay, still saying the gear to change to ("EASE UP" there was
"confusing", Joe, 2027-01-01). The automatic gets the revs without the gold.
You hear it too
(`CarAudio`): the limiter stutters (17 bounces a second, the revs dipping 380 and the engine
10 dB quieter while the fuel's cut; it used to hold one steady note, which
sounded like cruising), and the on-throttle sound hardens by 2.5 dB over
the top quarter of the revs. Through a shift the revs you see and hear
(`Car.shown_rpm`, worked out after the physics, which it leaves alone)
fall to the new gear's over the shift (about a quarter second) instead of
at once, and blip up to meet a lower gear, with a click as it goes in.
**Check:** `tools/shift_check.gd` (the window in each gear, the limiter,
the fall and the blip), `tools/sound_drive.gd -- --manual` (records it),
`tools/rev_hud_shot.gd` (pictures of the strip).

**Repeats and swishes (Joe, 2026-12-02: "every 2.4, that's the drown";
"a noise at 9-10 s, like passing something"):** the engine loops were 2.6 s,
so their pattern came round every couple of seconds; the Civique's and the
Pony GT's are now 8 s, and every engine's level and pitch wander a little,
slowly (`CarAudio` WANDER). The swish was old clips: when the Civique's and the Pony GT's clips were
rebuilt, the old ones' import records stayed behind (git ignores them),
the folder still listed them, and CarAudio mixed an old clip, out of step
with the new ones, in at every other hand-over. Run from the project it
now only takes clips whose file is there; the drive's swing at those
moments went from 9.6 dB to 2.0 (`tools/rev_sweep.gd` sweeps an engine
alone, `--phases` lists the clips playing). More clips (25) didn't help
once that was fixed, so they stay at 13. The wind's loop is 16 s
with gentler gusts (was 5 s with one big gust: a whoosh every five
seconds), the road's 12 s.

**Sound (2026-12-02):** every engine is built cycle by
cycle (the other 26 since Joe's "do the same for the other cars": each
gets the cycle settings of its kind, four, flat four, V6, V8 or diesel,
from the two tuned by ear, with its own lumpiness and seed; turbo and
blower whine, diesel clatter and the Hauler's engine brake carried over;
the electric car looping on whole turns of its motor; levels set against
the tuned pair, `LOUDNESS_TRIM_DB`). The Civique and the Pony GT were the first, built cycle by
cycle (`make_car_sounds.py` `render_cycles`): loops with no join, the
rungs in step so the blend is one engine, pulling and coasting 7 to 13 dB
and a whole tone apart, the ladder from 0.9 of idle to past the redline.
`tools/audit_engine_sounds.py` measures every engine folder;
`tools/sound_drive.gd` records a drive.
**A voice under load, and a bark (Joe, 2027-01-01: "they still sound not
very satisfying").** Measured order by order, pulling was nearly one pure
note: the Pony GT at 2,880 rpm had its firing note and almost nothing
else (the burble's half-orders 20 to 35 dB under it), the Civique much
the same; only coasting had any lump to it, so flooring it turned the
engine into a smooth hum. Now each cylinder's header is its own length
(`"runner"` in the cycle settings, metres of spread: a four 0.4, a flat
four 0.5, a V6 0.35, a V8 0.3, a diesel 0.25), so its pulse lands a
fixed time early or late, more of a turn the faster it spins: the
half-orders come up to 10 to 15 dB under the firing note pulling and the
sound changes as the revs climb. A V8's two pipes are less alike (the
second 0.75 to 0.8 as loud and a millisecond later, the H-pipe 0.2, was
0.3), so it burbles pulling as well as coasting. And the throttle answers:
a stab of it barks up to 3.5 dB over the pulling sound and settles over
0.3 s (`CarAudio` TIP_IN_DB; a pad squeezed in slowly barely does it).
**Check:** `tools/audit_engine_sounds.py` (the blend stays clean),
`tools/sound_drive.gd` (records it).
**Open:** a real clutch pedal and an H-shifter for wheels (stalling,
revving it in neutral, reverse as a gear), and gearbox upgrades in the
custom shop.

### 5. The ground

**Right:** you feel what's under the wheels. Pavement is sure, wet is
less, gravel moves under you, grass is slick, a field drags you in, a
kerb thumps through the seat. 4L crawls out of what 2H can't.

**Now:** `GroundMap` and `Car._soft_ground` (sinking, digging, ruts), the
transfer cases, the rumble (`DriveRumble`), kerbs through the seat
(`DriverHead`).
**4 Low is for crawling (2026-12-03).** The four part-time trucks (Halfton,
Rammer, Haulux, Bucko) had no limit in low range: the automatic ran up
through every gear, the Rammer to 161 km/h, and the Halfton got to 60
quicker in 4L than in 2H, so the choice of mode was no choice. They're
held to 48 km/h in 4L now (transfer "low_kmh"; the makers say to stay
under about 25 to 30 mph), and the native physics apply the limit at all:
they never did, so the Yukoner's and Tahoma's 56 km/h only held in an
editor without the library. In mud they crawl as they did (a field at
28 km/h, a bog at 22, sand at 40).
A light foot is the skill in the mud: feathered, a truck goes two to four
times as far as floored. Rocking back and forth gains nothing on the test
pads, which are all one mud with no hole to rock out of
(`mud_test.gd -- --only=rock`); it'll matter once the ground has holes.
**Check:** `tools/mud_test.gd`, `tools/rumble_drive.gd`,
`tools/head_drive.gd`.

### 6. Hitting things

**Right:** a crash feels like a crash but doesn't end the fun. A scrape
along a wall costs speed and keeps you going; a pole stops you; nothing
launches you into the air or flips you for no reason.

**Now / Check:** `tools/crash_feel.gd`, and `tools/hot_lap.gd` lists hard
stops, launches and tips on real streets.

### 7. What tells you

**Right:** sound, camera and controller say what the tyres are doing
before your eyes do: a hiss of squeal and a light buzz as you come up to
the limit, more at it, and the full squeal with the big motor joining in
once the tyres are past it and the grip falls away. "Nearly", then
"gone". A brisk corner in town stays quiet.

**Now:** both are built round the tyre's peak (`Car.SLIDE_AT_PEAK`). The
squeal (`CarAudio`) comes in from about nine tenths of the grip, up to a
fifth of its loudness by the peak, and the rest past it, each tyre
counted by the weight on it (an inside wheel the body's lifted slides
early in a hard corner and isn't the one you hear). Two sounds (Joe,
2027-01-01: "make the tyre squeal sound better"; it was one 4 s clip of
four steady tones at once, a whistle at every level): coming up to the
limit the rubber scrubs (`tyre_scrub`, a rough hiss with the tread ringing
in it, all of it by the peak and kept under the squeal), and the squeal
comes in as the grip goes. The squeal is built from seven tread blocks
stick-slipping (`make_car_sounds.py` `tread_block`: each on its own
pitch, dragged over the road, rubber gripping harder the slower it
slides), pressed by a load that heaves and chatters: one or two lock in
at a time and hand over, the pitch jumping, pulled flat the harder
they're pressed; 8 s before it repeats. The rumble
(`DriveRumble`): the small motor a hint growing to a third by the peak,
the big motor only past it. Also tyre smoke and marks (`TyreFx`), the
driver's head (`DriverHead`), the chase camera (`CameraRig`).
**Check:** `tools/limit_feel.gd` winds a pad's stick in slowly at 60 km/h
with no help and says the squeal and the motors at 80, 90 and 95% of the
grip and past it (the Civique: nothing at 80%, a hint at 90, the full
squeal and big motor only past). `tools/rumble_drive.gd` for the rest of
a drive (cruising and swerves stay quiet).

### 8. Making it yours

**Right:** parts change how the car drives in ways you can feel and
explain: springs, anti-roll bars, tyres, gearing, a gearbox, a
differential. A setup is something you work out, keep, and share.

**Now:** `CarParts` (springs, anti-roll bars, tyres and more), fitted at
the custom shop.
**Open:** gearing and gearbox parts, a differential, and sharing setups
between players.

### 9. Hauling: the rig, the load, the strap

**Right:** a loaded truck feels heavy and tall. It leans into a corner
and you can feel when it's had enough: the pad goes heavy and slow before
the inside wheels come up, and a load that's tall or heavy makes the
whole rig more careful. A loose load creeps when you brake or swing it,
so the straps are worth stopping for. Backing a trailer is a skill you
get better at, with the camera, the mirrors and the hint helping, and a
second go never costs you. A strap snatches a stuck car out if you take a
run at it, and lets go with a bang if you overdo it.

**Now (2026-12-02):**
- *Tipping.* Each truck works out where its inside wheels would lift
  from its weight and its load's (`Car.lift_g`: its track over the height
  of everything's weight, times `LIFT_FROM_STATIC`, calibrated on the pad:
  14.5 t of bricks on the flatbed lifts at 0.33 g), only with something
  on the deck. The steering help keeps a truck's lock under it
  (`Car.TIP_HELP`, `TIP_HELP_SOME`): full, every wheel stays down (0.28 g
  at most); some, the inside wheels come up and you feel it (0.37 g);
  off, you can roll it (0.76 g at 40 km/h). `Car.tipping` is the worst
  load transfer across the tractor's and trailer's wheels; the big motor
  shudders from 0.85 (`DriveRumble` "tipping") and the HUD says "Wheels
  up" as they lift.
- *Lean.* The tractor leans about twice as far as it did (softer roll:
  `anti_roll` 0.3, springs 1.5 Hz; 2.4 degrees at 0.66 g), and its cab
  rocks on its own springs (`"sway"` in a model: 4.5 degrees a g). The
  flatbed draws none: its loads sit on the real deck.
- *Loads.* The flatbed's deck friction is 0.25, so a pallet (0.5) slides
  at about 0.35 g (Jolt's geometric mean): a hard stop from 70 slides
  loose pallets 3.2 m, strapped ones 4 cm. Freight counts knocks on the
  way (`DelayedLost.KNOCK`).
- *Jackknife.* The fifth wheel stops the trailer at 75 degrees
  (`Coupling.JACKKNIFE`) with a clunk, instead of letting it sweep
  through the cab. The tractor's fifth wheel and drives sit 0.7 m further
  back than they did (Joe, 2026-12-02: "fix the trailer clipping through
  the cab"): the plate is 1.67 m behind the sleeper, more than the
  trailer's 1.6 m swing round its kingpin, so its front corners clear the
  cab at every swing up to the stop (6 cm at the closest; they used to
  reach it from about 20 degrees). The wheelbase is 5.35 m, a sleeper
  tractor's, and turns a little wider; the kingpin still sits 10 cm ahead
  of the drives' middle, so the weight's where it was. A loose load
  braked hard now slides off the deck's front (no sleeper to stop it):
  strap it.
- *The engine brake (2026-12-03).* The Hauler's coasting sound barked
  like a Jake brake but the truck slowed like a car. It has one now
  (`"engine_brake"` in its engine: 220 kW at the top of the revs, full
  from 1,450 rpm, gone by 1,050), on whenever you lift: a gear down holds
  harder, and below 1,050 it fades away, so downshifting for a hill
  matters. Alone, lifting at 77 km/h: 0.105 g, was 0.071
  (`tools/coast_check.gd`).
- *Backing.* The camera rises over the trailer while you back
  (`CameraRig.reverse_lift`); the controls card says how far it's swung
  round; the tractor has working mirrors (one view from over the cab's
  back, each mirror its own side of the trailer, `CarMirrors` truck
  mode). At a freight dock the prompt counts you in: "Back up 3.4 m to the
  dock · tail 0.4 m left".
- *Docks.* Freight is delivered by backing onto a loading dock
  (`PlacedProps` "loading_dock", one at each site, data/edits.json): the
  tail within 0.6 m of the bumpers, 0.45 m of the middle and 7 degrees of
  square (`DelayedLost.DOCK_*`). Pulling up and trying again costs
  nothing; docked within 45 s of getting near pays $100 more, within 90 s
  $50.
- *The strap.* A kinetic recovery strap (`TowLine`): 300 kN over its
  length (33 kN a metre for the 9 m one), damped 0.12 so it gives its
  stretch back; it breaks past 55 kN (the 15 m one, 90 kN). A pickup
  taking up the slack at 15 km/h pops a dug-in car out (16 kN), at 30
  yanks it out (34 kN), at 55 breaks the strap. Each snatch jolts the
  camera, kicks the pad and creaks.

- *The winch on foot (2026-12-02, Joe: "you should be able to winch with
  the remote"; "it should be able to pull your truck").* At a winch (a
  four-by-four's bumper, a rollback's deck) the hitch key takes the hook;
  the drum free-spools as you walk, 30 m of cable, and holds you at its
  end. Hook a tow eye, or a tree, a pole or a post; the strap key runs it
  through a snatch block (Maple Tire, $95; every rollback has one) and
  back to your truck. Within 10 m of the winch its keys work it on the
  remote, and the prompt says what it's pulling, if it's stalled, and if
  it's dragging your truck (`WinchHand`, `TowLine.carried`,
  `return_local`).
- *Stuck means stuck.* Pulled from outside, a tyre dug into soft ground is
  held by the mud until it breaks out (`Car.STUCK_HOLD`: 1.2 times its
  weight, the ground's softness and its sink over its radius, gone once
  it rolls), and the "never stuck for good" limit only applies while its
  own engine's pushing. So a dug-in car takes a real pull: a pickup in 2H
  spins its back tyres before a car in a field comes out (4H does it, or a
  run at the strap), and a Rammer on the road can't hold a dug-in 8.8 t
  truck: its winch drags it 7 m toward it; through a snatch block the
  truck comes out and the Rammer holds. Driving out yourself is as it was.

**Check:** `tools/truck_test.gd` ("tip", "reverse", "load"),
`tools/mud_test.gd -- --only=tow` (the snatch), `tools/haul_check.gd` (the
docks and a recovery in the town), `tools/winch_check.gd` (the winch on
foot: the walk, the remote, the heavy truck, the block, pulling yourself
out on a post).

### 10. Every car brought to the Civique (2026-12-31)

Joe: "the civique drives good but the other vehicles dont. can you work
them like you did with the civique". Every car was put through the
Civique's tests (`car_test.gd`, `steer_feel.gd` with the 140 swerve,
`limit_feel.gd`, `hot_lap.gd -- --pad`, and a new one, `turn_check.gd`:
held at 30, 45 or 70 km/h with the stick right over and the help on, how
tight it turns, how quickly, how far wide). What was different, and what
changed:

- **The tyres bit late on everything heavier than the Civique.** A tyre's
  grip builds as `tanh(stiffness x slip / grip)`, so what sets how far it
  slips before it bites is its stiffness per newton on it. The Civique's
  is 13.9 (it bites at about 8 degrees); the heavy cars were 8 to 10.5 (10
  to 14 degrees), set as if every car weighed what the Civique does. It's
  now worked out from the weight on the front tyres the same way for every
  car (the rule at the top of `CarModels`; `car_specs.gd` fails a car
  outside 9 to 15). At 70 km/h on full lock the Corollary, Cavalcade,
  Grand Caravel and Jaunt now turn 5 to 15% tighter, and the Crown Vic
  settles into its turn in 0.55 s (was 1.55) with less tail. Not the
  Charlatan: stiffer, the Hellcat's back end snapped (14 degrees out at
  45 km/h), so it keeps its own.
- **The front-drivers' back tyres** were the 1.08 to 1.12 the Civique had
  before Joe "couldn't make it let go". Now 1.03 (the Grand Caravel 1.05).
  The Civique's 43 degree slide at 140 turned out to be a knife edge (at
  1.03 it's 15, and at 130 or 150 it's 13 to 15): swerving at 100 to 150
  the others now step out 7 to 23 degrees and come back, near its usual.
- **The crossovers were rally cars.** Every all-wheel drive sent 60% of its
  push to the back, so a CR-V, a Rogue or a Journey floored out of a slow
  corner with the help off slid 47 degrees, as the Imprezzo should. The
  crossovers built on a front-driver's floor now send most of it to the
  front (`"awd_front"`: the Rogue and Journey 0.7, the CR-V and Outback
  0.6): 11 to 21 degrees. The Imprezzo, Gadfly and Ironiq keep 0.4.
- **Handbrake turns** from 50 went from 168 to 322 degrees (the Sole 322,
  the Interlude and Imprezzo 290). Now 182 to 257, most 210 to 250, near
  the Civique's 233 (Joe's "meet in the middle"): the lighter and sportier
  round further, the van and the heavy ones less.
- **What it didn't change: the trucks still plough into town corners.** The
  downtown lap's bot takes every corner at 0.71 g, which is the Civique's
  with room to spare (it grips 0.8 and its 102 hp can't hold the speed in
  a tight turn, so it slows itself from 45 to 36 km/h and tightens up). A
  Halfton grips 0.74 and its V8 holds 46 km/h, so it runs wide into the
  pole. That's the truck, and a player lifts. A stability-control help
  easing the power when the front tyres slide was tried and taken out: the
  trucks' fronts aren't sliding, they're just faster, and it over-slowed
  the small cars.

Downtown lap on a pad, no traffic, events (hard stops, spins, getting
stuck) before and after: the CR-V was stuck for good and now goes round
in 2:00; the Gadfly 9:16 to 1:53; the Tahoma gave up and now finishes in
2:34. The Civique, Pony GT, Interlude, Corollary, Charlatan, Cavalcade,
Camarillo, Sylph, Filly and Imprezzo stay clean. The Halfton, Rammer,
Bucko, Jaunt, Grand Caravel, Crown Vic, Roadmeister and Yukoner still
can't finish it at the bot's speed (as before). The Rouge and Ironiq
had more events, but run again with their old tyres they had more still:
the lap is too chaotic to read one run of a car that's near its limit.
**Check:** `tools/turn_check.gd` (`--car=`, `--kmh=30,45,70`, `--help=`),
and the tools above.

## Practice

**Right:** somewhere to learn a car, lap after lap, with a time to beat
and your own best driving beside you, the way the bike sim's tracks were.

**Now:** a practice loop is a race with `"laps": true` that finishes at
its start (`data/activities.json`, `ActivityRuns`): over the line the lap
is scored on the town's board and the next starts at once, your best lap
the ghost, until you stop it (the phone's Records app), get out or drive
off. The first: **Laps of Maple Avenue**, about 2.3 km of quiet streets
(Belvedere Avenue, Mount Edward Road, Woodlawn Drive, Maple Avenue), four
proper corners and Woodlawn's bends.
**Check:** `tools/activities_check.gd` (two laps, straight on into the
next, the best kept with its ghost).
**Open:** more loops (one with a hill, one in the wet), and lap times you
can compare with other players once the game's online.

## For Joe to answer

1. **What feels wrong right now?** Drive the Civique on a pad for ten
   minutes (manual and automatic, help on and off) and say the three
   things that bug you most. That list beats anything in this file.

## Tried with Joe

| Change | What Joe said | Kept? |
|---|---|---|
| Civique and Pony GT engines rebuilt cycle by cycle (no loop joins, rungs blend in step, coasting its own sound; the Pony keeps its real starter) | waiting for his listen | |
| The tyre squeal built from tread blocks stick-slipping, a scrub before it at the limit | "make the tyre squeal sound better" (2027-01-01); after listening to before and after: "better, merge it" | yes |
| Every engine's cylinders on their own header lengths (a voice pulling, not one smooth note), a V8's two pipes less alike, a bark on a stab of the throttle | "they still sound not very satisfying" (2027-01-01); after listening to before and after: "after is better, merge" | yes |
| Tyres let go past their peak (15% by 20 degrees of slip, from 10 to 30 km/h up) | waiting for his drive | |
| Manual gearbox, clutch done for you | waiting for his drive | |
| Driving help in three levels (full, some, off) | waiting for his drive | |
| Pad stick settings: deadzone (6% to start, was 20%; down to 0), curve (straight, some, lots), steering speed (slower, normal, quicker) | waiting for his drive | |
| A pad at highway speed (2026-12-31): the wheel trails the stick 0.16 s at speed (`STICK_SETTLE`), the curve's "some" 0.3, was 0.5 (now "lots") | "a little hard to control at high speeds ... the turning or adjusting on the roads is a little jarring" (waiting for his drive) | |
| Laps of Maple Avenue, the practice loop | waiting for his drive | |
| Squeal and rumble: a hint coming up to the limit, the lot past it | waiting for his drive | |
| Hauling pass (2026-12-02): a loaded truck's help keeps its wheels down, tipping warned through the pad, the tractor leaning more, loose loads sliding, the jackknife stop, working truck mirrors, the snatch strap, freight docks with a quick bonus | "push and merge this"; the trailer through the cab's back corner to fix later (waiting for his drive) | yes |
| The tractor's fifth wheel 0.7 m back, so the trailer clears the cab | "fix the trailer clipping through the cab" (waiting for his drive) | |
| The winch on foot: walk the hook out, hook a tow eye or a tree, the remote, the snatch block, a stuck truck that drags a light one | waiting for his drive | |
| The automatic shifts on the spinning tyres, holding its gear through a drift (`SHAFT_KMH`, `SHAFT_UP_FLOOR`, `LIT_HOLD`) | "I can't really drift ... it won't shift when I'm on the limiter" (waiting for his drive) | |
| Bog carries speed (churn 0.045 to 0.02 per m/s), slicker sideways (grip 0.36 to 0.32), deeper ruts (bump 0.02 to 0.05); 4L through it about 22 km/h, was 12; 2H still digs in from a stop | "the really slow mud sections are boring" (waiting for his drive) | |
| Plot 7's checkpoints in the middle of each mud hole, mud run gates tight (`ActivityRuns.MUD_SLACK`) | "you can just go in the grass beside it" (waiting for his drive) | |
| Driving overall, 2026-12-01 | "driving feels good" | yes |
| Civique: second gear | "seems too quick": the engine's and wheels' turning weight added, second now 4.8 s not 4.3 (waiting for his drive) | |
| Civique at 140, help off, swerving full lock | "I cannot make the car break traction": twice the lock at speed with the help off, the back's grip 1.12 to 1.02 of the front; now a 43 degree slide on the throttle (waiting for his drive). The squeal now has a hint at 80% of the grip (`limit_feel.gd`), the back tyres working nearer their limit | |
| Pony GT | "good"; "I should be able to do a burnout from a dead stop with full throttle... it feels like there is some traction control on": real wheelspin, the launch bite; it lights them to 55 km/h with the help off (waiting for his drive) | |
| The throttle steers a drift: a spinning tyre's grip split along its slip (2026-12-03) | waiting for his drive | |
| The automatic: a shift map (up early on a light foot, holds its gear lifted), a pedal curve, no 1-2-1 on a burnout | waiting for his drive | |
| "Some" steering help a real middle rung (SOME_LOCK) | waiting for his drive | |
| 4L held to 48 km/h on the part-time trucks (and the 56 km/h limit working at all with the native physics) | waiting for his drive | |
| The Hauler's engine brake | waiting for his drive | |
| Civique handbrake turn tamed: handbrake_rear_grip 0.7, was 0.5 (331 to 233 degrees from 50); rear grip kept at 1.02 for the 140 swerve | "meet in the middle" (waiting for his drive) | |
| Front-drivers on the handbrake | "should do a burnout, since the hand brake is rear brakes": revs held up, the back wheels hold at a crawl (waiting for his drive) | |
| Every car brought to the Civique (2026-12-31): tyre stiffness by the weight on them, front-drivers' back tyres 1.03, crossovers' drive to the front, handbrake turns 182-257 (section 10) | "the civique drives good but the other vehicles dont" (waiting for his drive) | |
| The help at speed (2027-01-02): over 50 km/h the front tyres held at their grip from where they are really going (`Car._front_at_peak`), full stick using it all (the Civique 0.75 g at 140, was 0.46), the tail caught; "some" catches a big one; off as it was | "still a bit hard to control at high speeds. I want racing and driving to be rewarding but not too hard" (waiting for his drive) | |
