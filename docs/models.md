# Building models: drawing-cost rules

Every model in Trans-Canada Auto is built in code (cars in
`scripts/vehicles/car_builder.gd`, trucks, the trailer and the forklift in
`truck_builder.gd`, loads in `cargo.gd`). They're detailed, so they're only
affordable if they're built to these rules. **Any new model, or new detail
on an old one, follows them**, and `tools/model_budget.gd` checks them:

```
godot --headless --path . --script res://tools/model_budget.gd
```

It prints one `BUDGET` line per model (draw calls, triangles up close and
far away, the simplest LOD, triangles cast into shadows, build time) and
exits non-zero with `BUDGET FAIL` lines if anything is over. The build
workflow runs it on every push, so an over-budget model fails the build.
`scripts/vehicles/model_lod.gd` (ModelLod) has the shared distances and
helpers.

## The rules

1. **Build once, share.** A model's meshes are built the first time
   they're needed and cached by everything that changes their shape
   (`Car._mesh_cache`: model, livery and a light/dark stripe bucket;
   `Cargo._mesh_cache`: the kind; `CarBuilder._wheel_meshes`: wheel size
   and style). Ten of the same truck are ten instances of one mesh. Never
   build a mesh per instance when a cached one would do. Colour is not
   shape: a car's paint is a surface override on its paint surfaces (LODs
   included), so every colour of a model shares one mesh, and more detail
   on a car costs its memory once, not once per colour. (Trucks still bake
   paint into vertex colours and are keyed by it.) A builder lets go of its
   kits once the mesh is made, and a headless server builds no car or body
   meshes at all (only what collision and shape queries need).
2. **One surface per material.** Each surface is a draw call. Use the
   shared materials (paint, gloss, rough, satin, metal, steel, glass:
   `CarBuilder.material`, `TruckBuilder.surface_material`) and vertex
   colours for colour, never a new material per part.
3. **Shared vertices.** Commit with `MeshKit.commit_indexed`, not `commit`.
4. **Automatic LODs.** Build every finished mesh from its kits with
   `ModelLod.finish_kits([[kit, material], ...])` (one indexed surface per
   pair). `ModelLod.finish` does the same for a mesh already made, but it
   has to read the mesh back from the graphics card, which stalls the
   renderer: use it only for meshes made once while the town loads. It adds simplified levels of detail that the renderer only uses when the
   difference is under about a pixel, so they're free to look at, and they
   cut the cost of everything a little way off, including shadows and the
   parked cars' MultiMeshes.
5. **Near detail is its own mesh.** Interiors and small parts (gauges,
   switches, seams, bolts, wipers, tread patterns, labels, perforations) go
   in the "detail" mesh: `CarBuilder` builds `_interior()` into it; in
   `TruckBuilder`, set `_detail = true` while building them. Car draws it
   with `ModelLod.near_only`: only within `DETAIL_RANGE` (35 m) and never
   into shadows. A dark hairline in the paint itself (a panel gap, a
   tailgate line, a fuel door) is a `MeshKit.seam_quad`, never a plain
   quad: the paint shaders fade it into the paint once it's under a pixel
   and a half on screen, where it would only break into crawling dashes.
6. **Wheels have a near and a far version.** Full-detail wheels within
   `WHEEL_RANGE` (30 m), low-detail ones beyond (`wheel_mesh(..., lod)`).
   Things hidden behind them (brakes) are near-only. Duals are one mesh
   (`wheel_mesh(..., dual)`).
7. **Cheap repeats.** A feature repeated dozens of times (diamond plate,
   rivets, perforations, brick faces) is a flat quad (2 triangles) or a
   low-segment disc, never a box (12) or a bevelled box (44). See
   `TruckBuilder._diamonds`.
8. **Don't model what can't be seen.** No faces inside other parts, no
   detail under a floor nobody looks under; keep cylinder segment counts
   to what reads at the size (8 to 12 for small pipes, 16 to 20 for tanks
   and wheels).
9. **Parked or crowd versions are simpler.** Things drawn by the dozen
   (parked cars) get their own reduced build (`CarBuilder.make_parked`),
   with their finishes merged into one surface and shader
   (`_commit_parked`: two draw calls, not six), and go in a MultiMesh per
   50 m tile (`TiledMulti`). A driven car past `Car.DISTANT_FROM`
   (100 m) is drawn as its parked mesh; a truck, trailer, bus or forklift
   as its own stand-in (`TruckBuilder._distant`): the body and working
   parts in one surface, the finishes in the vertex alpha
   (`truck_distant.gdshader`), plain wheels, one draw call instead of
   14 to 18. A working part out of its rest (a tilted deck) keeps the full
   model at any distance.
10. **No triangles where they can't be seen.** Spend them on what shows
   and nowhere else. Lettering (tyre sidewalls, badges, decals) is flat,
   sitting just off the surface: never extruded, its sides would be a
   millimetre deep and never seen. A face only ever seen from one side is
   one-sided (a backing plate, a brake disc behind the spokes). A surface
   nobody sees (a tyre's inside wall, which faces the axle) is plain and
   coarse, while the parts that show (the tread, both shoulders) keep their
   detail. In 2026-11 this took 5,000 triangles off the Bucko and 5,500
   off the Halfton with no visible change. `tools/style_lint.py` fails the
   build on extruded lettering or double-sided sheets in `tools/blender/`.


Anything placed in the town (props, trees, buildings, signs, textures)
also follows the world rules in `docs/world_art.md`.

### Bodies modelled in Blender

A car can be modelled in Blender instead of built from stations: a script
in `tools/blender/` (run with Blender's Python module; see its header)
writes `data/vehicles/NAME.json`, and the model's shape names it
(`"handmade"`, and `"handmade_parked"` for the parked version). The
Civique is the first (`civique_body.py`, `civique_wheel.py`). The same
rules hold, done in the script: small trim marked near-only (it goes in
the detail mesh), a parked version subdivided once with no trim, a far
wheel beside the near one (`CarBuilder.HANDMADE_WHEELS`). The shape's
numbers (stations, cabin, axles, `door_z`) still place the interior,
the doors, the wheels and the collision, so keep them matching the file.
The file also says where the door mirrors' glass is (`"mirrors"`: centre,
half width, half height), for the working mirrors (`CarMirrors`); the
body's inside (its pillars and roof seen from the driver's seat) is the
same faces turned in, in the interior's trim, without the windscreen's
rubber surround, which made the A pillar a slab from the seat.
After changing the script, run it, then `tools/model_budget.gd`.

### Trucks modelled in Blender

The Hauler (tractor) and the Rollback (tow truck) share one cab and nose,
the Westerly long-nose (`tools/blender/westerly_body.py`, `--rollback` for
the tow truck's lower, light-barred version), after the old square-cab
long-nose conventionals: a narrow bonnet and tall chrome grille, wide
fenders, paired round lamps in chrome pods, air cleaners by the cowl. The
script writes the outside only (cab shell and glass, bonnet and fenders,
grille, bumper, lamps, mirrors, visor, tanks, steps, stacks, the
Hauler's sleeper) and a `"cab"` block of numbers; TruckBuilder
(`_handmade_cab`) lays it in, tints the paint, and places the interior,
frame, axles and working parts from code off those numbers. The shape's
`"handmade"` names the file. A truck's lofts are boxier than a car's, so
flat stretches are merged harder (5 to 6 degrees) and repeated chrome
(grille bars) is plain boxes; `-- --count` lists what each piece costs.

The forklift is built the same way (`tools/blender/forklift_body.py`):
the frame, fenders, cowl, engine cover, counterweight, gas bottle and
overhead guard; the mast, forks, seat and controls stay in code
(`TruckBuilder._forklift`). The scripts share their workshop,
`tools/blender/shapes.py` (`Kit`: lofts, sweeps along a path, blocks,
cylinders and domes shaded round, ribbons, flat lettering, the export);
a model's brake and reversing lamps go in the file's `"lamps"` for
LampGlow.

The loads (`Cargo.KINDS`) are modelled there too
(`tools/blender/cargo_loads.py`, one `data/vehicles/cargo/KIND.json` each,
sized from `KINDS` itself: run it again after changing one). A load is one
mesh of at most four draw calls, so its small trim goes in with the rest.
Repeated faces (bricks, labels, board ends) are flat quads
(`Kit.faces`). Keep small wooden pieces square-edged: the automatic LODs
weld any corner under 60 degrees (`ModelLod.MERGE_ANGLE`), so a 45 degree
chamfer on a thin board or plank rounds it into a dowel from a few metres
off.

### People: a kit modelled in Blender

People are modelled the cars' way (docs/style.md rule 7), as a kit:
`tools/blender/people_kit.py --all` builds ten bodies (`man`, `woman`,
`older_man`, `older_woman`, `teen_boy`, `teen_girl`, `big_man`,
`big_woman`, `boy`, `girl`) and for each every garment the game dresses
people in (Outfit's kinds and the uniforms), nine hair styles cut to sit
under each kind of hat, beards, moustaches, sideburns, glasses, aviators,
armour and what people carry (`carry_*`, weighted to the hand or the
back; HumanoidModel holds the arm for it), in a few seconds. A garment is
a shell lofted from placed rings, its hem turned under; collars, cuffs,
plackets, pockets, zips, bands and soles are laid on; it brings the skin
it leaves bare, and there's nothing under the clothes (rule 10). The head
and everything on it are modelled on a standard head and scaled up from
the jaw (`to_head`), so a bigger head (a child's) grows up and out and
its hats, hair and painted face stay put. `-- --count` lists each part's
triangles.

`PeopleKit` joins the parts a person wears into one mesh (one draw
call). The mesh holds no colours: each vertex names a palette slot (skin,
hair, top, the top's second colour, bottom, shoes, hat... or a fixed ink,
rubber, metal, hi-vis silver), and the person's colours, prints and
painted face (`tools/make_faces.py`, `HumanoidModel.set_expression`) are
instance uniforms of `shaders/person_kit.gdshader`. So the mesh depends
only on the body and the kinds of things worn: a crowd dressed alike in
any colours shares it, and it's built once (a few milliseconds) and
kept. It's modelled at 1.75 m and each person's skin scales it to their
height (`PeopleKit.skin`).

- **Levels of detail are modelled, not simplified.** Every part is built
  again with about half and a third of the points round and without its
  small trim (buttons, badges, drawstrings), as `PART@1` and `PART@2`;
  Godot draws those past about 15 m and 40 m (`PeopleKit.LOD_SIZES`). The
  hems stay crisp at every level. (Godot's own simplifier keeps open
  edges, so it barely touched a kit made of hemmed shells.)
- **The files are small.** `data/people/BODY.bin` is every part at every
  level, written in Godot's compressed format (about 1.4 MB a body);
  `BODY.json` lists them. Bones and weights are bytes; the rest position
  comes from the vertex.
- **Budget:** a person is at most 5,000 triangles up close (the paint
  overlay draws them twice), checked by `tools/model_budget.gd` on the
  heaviest look (the biggest body in a puffer, toque, beard and glasses,
  and the same pushing a stroller)
  and the uniforms.

**How people walk.** The walk is worked out from the speed, not played
from a clip (`HumanoidModel._legs`). A foot that's carrying weight is
planted in the world and stays there: heel down, flat, then up on the
ball to push off. When it lifts, it steps to where the body will be
halfway through its next time on the ground, and the legs reach the feet
with two-bone IK. If a leg can't reach, the hips come down (that's most of
the bob). Walking, a foot is down for over half of each stride. Running,
it's down for about a quarter, and the swing goes with the body, the heel
kicking up behind. Standing, a foot shuffles back under them if the body
turns or moves off it. Walking stays calm (Joe: the first version was "a big strut"): the hips stay up, the steps land near under the body (`WALK_SPAN`, shorter than running's `FOOT_SPAN`), and the arms hang with a small swing.
Turning (Joe: walking and turning looked like "a jello man"): the player's body swings round to the stick in a few hundredths of a second, and a planted foot used to keep pointing the old way, so the legs wrung round under the hips, the knees swinging 30 to 40 degrees out and back each step on a curve. Now the shoulders lead and the hips follow the planted feet part of the way (`_plant_lag`), a foot in the air turns with the leg, a planted one pivots on its ball past `PIVOT`, and on a curve a step lands on the arc, pointing the way the body will face over it (only while it's still turning, or a quick turn puts the foot down past it). `gait_check.gd` walks a curve, quarter turns and a curve at a run, and fails if the feet point too far from the hips; `action_studio.gd -- --clip=turns` films it from in front and above.
The stick thrown about (Joe, after that: waggling the left stick "he still looks like jelly") had four more causes, each fixed. The drawn body turns at a person's pace (`TURN_RATE`, about a third of a second for a half turn) behind the player's near-instant one, with the head looking round first; the player still moves and faces the stick as fast as before, only the drawing catches up. The legs are twisted with the knee (`_aim_facing`): pointed only, a thigh kept the twist it had standing straight, and with the knee turned out it bent sideways under the skin. The foot in the air bends its path toward a landing spot that moves (`_swing_w`) instead of jumping there. A planted foot the body's walking off (doubling back, a sharp turn) hurries the steps (`_stretch`) instead of staying down its full time, the leg stretched to a metre, and then jumping back under them. `gait_check.gd`'s waggle part throws the stick about (`tools/gait_waggle.gd`: side to side, doubled back, circled, tapped, a shaky thumb) and fails if a thigh whips round (it was 3,000 to 6,000 degrees a second, now about 2,000 at worst in a quick step) or a planted foot is left far from under them; `action_studio.gd -- --clip=waggle` films it.
Turning round (Joe, after that: "the legs still cross over funny") crossed the legs in an X under the hips, because the body came round past feet planted for the old way. Now the pelvis turns as far as it takes (up to 0.7 rad) to keep the left foot on its left and the right on its right, the waist turning the chest back (`_square`); while the drawn body's still coming round, the legs step the way it's really going from the hips (back, or to the side) and the feet go either side of the hips, not the chest (`hip_right`); a step never lands on the far side of the other foot, and one that lifts on the wrong side goes round on its own side; a planted foot the body's come round past, or gone off and left well behind, takes a quick step there and then (`_shuffling` while walking), and the body turns slowly while it's on one it's crossed (`_crossed`). `gait_check.gd`'s waggle part now also turns right round and walks back, takes quarter turns and turns round from a stand, and fails if the feet cross by more than 25 cm (they crossed by up to 95 cm).

**Getting in and out of a car** goes leg first, as people do (Joe: sitting
on the sill and pivoting in "is not how a real person gets into a car").
They stand in the doorway facing forward and step the inside foot over the
sill onto the floor. The hips go across and down onto the seat with the
outside foot still on the ground, the head ducking toward the middle of
the car under the roof's edge. Then the outside leg comes in, knee up over
the sill, to the pedals in the driver's seat (`HumanoidModel._climb_legs`;
every foot is IK to its spot). Getting out is the same move backwards:
the outside leg goes out onto the ground first and the inside one comes
out last. A hand pulls the door open by its handle (`Car.door_handle`),
shuts it from inside by the pull on the door card, and pushes it shut
behind them when they get out. With nobody driving, the player can get in
at the passenger's door and climb over the console to drive
(`climb_in(..., via)`, then `climb_across`): hips up and across, ducked,
the near leg over first. Switching seats climbs across the same way.
`tools/seat_check.gd` gets in both doors, switches seats both ways and
gets out in the real game. `action_studio.gd -- --clip=car_over` films
it (`--windscreen` to see the climb across). `tools/gait_check.gd`
measures how far a planted foot skates each step (it was 82 to 98 cm at a
walk and 43 cm at a run before the feet were planted; now it's 1 to 2 cm)
and fails over 4 cm. `action_studio.gd -- --clip=walk` films the player's
moves side on, over marks on the ground.

**People in cars.** Every real traffic car near a player has a driver
(`TrafficOccupants`): one of the people on foot's looks (the same mesh,
shared), sat with hands on the wheel and feet on the pedals, posed once
and held (no per-frame walk), drawn out to 45 m, casting no shadow of its
own (the car's covers it). Faces react without the pose
(`HumanoidModel.react`): shocked then angry when hit, angry at a
paintball; the player's face on a crash; a fare smiling, worried at
speed, shocked at a crash. The one who gets out to stare or complain is
the one who was in the seat. `tools/car_studio.gd -- --occupant=3,smirk`
seats one.

`tools/people_studio.gd` photographs people: the reference pair
(`--who=man,woman`, `man@smile` for a face), a random crowd
(`--lineup=SEED --count=N`) and every body in the same clothes
(`--lineup=bodies`). Statues are kit people too, cast in bronze with no
face (`set_expression("none")`).

## Budgets

Set in `tools/model_budget.gd` (`BUDGETS`). Up close means within 5 m;
far away means past every visibility range (200 m).

| | Draw calls | Triangles up close | Far away | Shadow-casting | Built again (cached) |
|---|---|---|---|---|---|
| Car (driven) | 40 | 70,000 | 20,000 | 45,000 | 15 ms |
| Truck, trailer, forklift | 60 | 110,000 | 30,000 | 60,000 | 15 ms |
| Parked car (MultiMesh) | 2 | 10,000 | simplest LOD 2,500 | | |
| Truck's stand-in (past 100 m) | 1 | | simplest LOD 5,000 | | |
| Load | 4 | 6,000 | | | 3 ms |
| Held (each weapon, a pod, a bomb: `MarkerModel`) | 1 | 1,000 | | | 0.5 ms |
| Person | 2 | 10,000 | | | |

Every mesh over 1,000 triangles must have automatic LODs.

**Painted.** Paint on a car or a person is a material overlay on its body
mesh (`PaintCoverage`, `BodyPaint`): one small material of its own, so the
body is drawn once more, a pass per surface, with everything outside the
splats discarded. `model_budget.gd` measures every vehicle again painted
(32 hits) and a person painted (16), counts that pass in the totals, which
must still fit the budgets above, and caps the pass itself:

| Extra pass when painted | Draw calls | Triangles |
|---|---|---|
| Car | 6 | 15,000 |
| Truck, trailer, forklift | 7 | 14,000 |
| Person | 1 | 5,000 |

Measured when it came in: 5 calls and 5,300 to 12,900 triangles on the
cars, 5 or 6 calls and up to 10,100 on the trucks, 1 call and 4,746 on a
person. A clean car or person has no overlay and costs nothing extra.

## Where things stood when the rules came in

Before, every vehicle drew its whole interior, every tyre's full tread
and its brakes at any distance and into the shadow map, and each one was
built from scratch. After:

| | Triangles far away, before then after | Shadow-casting up close | Building another |
|---|---|---|---|
| Hanaka Civique | 29,700 to 8,294 (2,302 at its simplest LOD) | 29,684 to 23,958 | 53 ms to 2 ms |
| Westerly Hauler 579 | 85,530 to 15,500 (4,432) | 85,520 to 59,110 | 144 ms to 2 ms |
| Fjord F-550 Rollback | 71,458 to 13,034 (2,686) | 71,448 to 39,196 | 89 ms to 2.6 ms |
| Fundy flatbed | 55,006 to 9,246 (3,386) | 55,006 to 44,142 | 31 ms to 0.3 ms |
| Pallet of boxes | 2,444 (692) | | 4.6 ms to 0.1 ms |
