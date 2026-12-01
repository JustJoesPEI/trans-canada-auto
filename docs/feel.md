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

**Now:** across the road a tyre's grip builds with how far it's slipping
and levels off at its limit (`tanh` in `Car._springs_and_tyres_gd`). It
levels off but never *drops*, so there's no peak to feel and nothing
gives way. **First thing to try:** a small fall-off past the peak (a few
per cent, more on the rear-drive cars), then drive it.
**Check:** `tools/steer_feel.gd` (lane change, weave, slide angle, spins),
`tools/hot_lap.gd` (`--pad`).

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

**Now:** torque curves and an automatic gearbox from the real specs
(`CarModels` "real", `tools/car_specs.gd -- --drive`); each car has its
own sounds (`CarAudio`). There's no manual gearbox: no paddles, no
choosing your gear.
**Open:** manual shifting (up/down on the pad, a clutch for those who
want one) and gearbox upgrades in the custom shop.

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

1. **Which car is the reference?** One car we get perfect first, and
   every other car is checked against it.
2. **Pad or keyboard first?** Both have to work; one has to be best.
3. **Where on the line?** BeamNG at one end (all sim, hard), Forza
   Horizon in the middle (real-feeling, forgiving). With the help on,
   where should a new player sit? With it off?
4. **What feels wrong right now?** Drive the reference car for ten
   minutes and say the three things that bug you most. That list beats
   anything in this file.

## Tried with Joe

| Change | What Joe said | Kept? |
|---|---|---|
| | | |
