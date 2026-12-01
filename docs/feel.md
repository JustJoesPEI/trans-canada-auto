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
  like the real thing, and practice made you good. So: **it should
  hurt, but not discourage.** A new player gets round town with the help
  on; a good one turns it off and is quicker.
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
**Check:** `tools/steer_feel.gd` (lane change, weave, slide angle, spins),
`tools/car_test.gd` (cornering, handbrake turn), `tools/hot_lap.gd`
(`--pad`).

### 3. Steering

**Right:** the car goes where you point it at the first touch, with no
lag and no twitch. On a pad, small stick moves make small changes at
speed. On a keyboard, a tap is a lane change, not a spin. Full lock
at parking speed, much less at 100.

**Now:** stick shaping by speed (`Car._stick_steer`), keyboard easing by
weight (`STEER_EASE`), and the steering help in Controls
(`DriveSettings`: lock limited to what the tyres can use, throttle eased
once the tail is out). The help only takes away, so off is quicker.
**Check:** `tools/steer_feel.gd`, `tools/hot_lap.gd -- --pad`.

### 4. The engine and the gearbox

**Right:** every car sounds and pulls like itself. You hear the revs
climb and the shift, feel the push drop off near the top, and know which
gear you're in without looking. The real numbers (power, torque, weight,
0-100, top speed) are already the car's; the *character* is the next bit.

**Now:** torque curves and the gearbox from the real specs
(`CarModels` "real", `tools/car_specs.gd -- --drive`); each car has its
own sounds (`CarAudio`). **Gearbox: automatic or manual** (Controls,
Driving; `DriveSettings.manual`, `Car.manual_gears`). With the manual you shift
(Shift up and Ctrl down on a keyboard, B up and X down on a pad, where RB
stays the handbrake and X still hitches once stopped), and the clutch is
done for you: the engine bounces off the limiter until you shift, a
shift down that would over-rev it doesn't happen, and stopped, it drops
back into first. Holding the brake when stopped still reverses.
**Check:** `tools/car_test.gd` ("manual": 0-100 shifting by hand, the
Civique's 9.8 s against the automatic's 9.6).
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
before your eyes do: tyre squeal that rises as you near the limit, the
camera leaning with the car without making you sick, a rumble when a
wheel spins or locks.

**Now:** tyre sounds and marks (`TyreFx`), the driver's head
(`DriverHead`), the chase camera (`CameraRig`), rumble.

### 8. Making it yours

**Right:** parts change how the car drives in ways you can feel and
explain: springs, anti-roll bars, tyres, gearing, a gearbox, a
differential. A setup is something you work out, keep, and share.

**Now:** `CarParts` (springs, anti-roll bars, tyres and more), fitted at
the custom shop.
**Open:** gearing and gearbox parts, a differential, and sharing setups
between players.

## For Joe to answer

1. **What feels wrong right now?** Drive the Civique on a pad for ten
   minutes (manual and automatic, help on and off) and say the three
   things that bug you most. That list beats anything in this file.

## Tried with Joe

| Change | What Joe said | Kept? |
|---|---|---|
| Tyres let go past their peak (15% by 20 degrees of slip, from 10 to 30 km/h up) | waiting for his drive | |
| Manual gearbox, clutch done for you | waiting for his drive | |
