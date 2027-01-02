# Notes for Claude

## Pushing to main: tell Joe the version

Every push to `main` is built by `.github/workflows/build.yml` and becomes
version **0.1.N**, where N is that build's GitHub Actions run number (it's
what itch.io shows, and what the game shows in the menu's bottom-right
corner and in Credits, from `scripts/autoload/build_info.gd`, which the build
stamps). After pushing to `main`, look up the "Build and publish" run for
your commit (`mcp__github__actions_list`, `list_workflow_runs` on
`build.yml`, branch `main`, matching `head_sha`) and tell Joe its version,
e.g. "My push is 0.1.115". If a later push to `main` lands before that build
finishes, the build is cancelled and the later run's version includes your
change; say so.

## Looking up a real place

Landmarks are built from Joe's photos. Before he has one, local news
photos help: `tools/news_photos.py` saves a CBC article's photos and
captions (find the articles with a web search; the environment allows
www.cbc.ca and i.cbc.ca). Image search sites don't work from here. Say in
the landmark's `_comment` which photos it's from, and that Joe's photo
should correct it.

## Writing and humour

Every word a player reads or hears (signs, ads, radio, people on foot,
police radio, jail screens, jobs, phone apps, Kinbook, mission text,
captions, menus) follows `docs/voice.md`: dry, specific, local, aimed
up, a straight face with the honest line at the end, made-up names only.
A new feature isn't finished until its words are in that voice. Read it
before writing any, and add to its "landed / didn't land" tables when
Joe approves or rejects something.

## The look

Everything drawn (town, cars, people, props, signs, menus, loading screens)
follows `docs/style.md`: the brochure, honestly. Lit like the tourism board
shot it, full of what the brochure leaves out; real, not cute; colour and
light, not photo noise; lettering is the hero. Read it before making or
restyling anything, and add to its "tried with Joe" tables.

Joe doesn't repeat himself: every correction he makes goes in
`docs/style.md`'s **"Fix once"** table (and in `tools/style_lint.py` when a
script can catch it), and is never undone. A style pass follows "How a
style pass works" there, or `/style-pass` (`.claude/skills/style-pass/`):
`python3 tools/style_lint.py` (errors fail the build), then
`tools/style_tour.sh` for the same town spots and studios every time,
compared with what Joe last approved (`docs/style_refs/approved/`).

## Models

Every model is built in code, and every new model or added detail must
follow the drawing-cost rules in `docs/models.md`: cache built meshes,
one surface per shared material, `MeshKit.commit_indexed`,
`ModelLod.finish_kits` for automatic LODs, interiors and small parts in the
near-only detail mesh, near and far wheels, cheap flat quads for repeated
features. After changing a model, run

    godot --headless --path . --script res://tools/model_budget.gd

and keep it within budget (it fails the build otherwise). Check how it
looks with `tools/car_studio.gd` (vehicles) or `tools/cargo_studio.gd`
(loads), people with `tools/people_studio.gd` (a crowd, every body,
faces; people are a kit modelled in Blender, `tools/blender/people_kit.py`,
see `docs/models.md`), and people in uniform with `tools/uniform_studio.gd`, the weapons
(`MarkerModel`: each one on the bench, held up, fired, reloaded, the
pump, a jar thrown) with `tools/weapon_studio.gd`, and what people do (getting in and out of cars, the
police, the paramedics and the hose) with `tools/action_studio.gd`
(`--clip=walk` is walking and running as the player does). After changing
how people walk, `tools/gait_check.gd` checks the planted feet don't skate
or sink (`docs/models.md`, "How people walk"), and after changing getting
in and out of cars, `tools/seat_check.gd` gets in at both doors (the
passenger's, with nobody driving, climbs over to drive), switches seats
and gets out in the real game. The
front doors swing on bones (`CarBuilder._split_doors`); `tools/door_check.gd`
checks no triangle, in any LOD, joins a door to the body (it'd stretch into
a spike when the door opens), and `car_studio.gd -- --doors=1 --lod=4` shows
them open at Low's level of detail. `car_studio.gd -- --occupant=3,smirk` seats a
traffic driver (`TrafficOccupants`) with a face, for checking people in
cars. After
changing a fleet's livery or the car bodies (panels, seams, arches),
`tools/livery_check.gd` checks every word, crest and unit number sits on
its own panel, clear of the wheel arches and seams, on the paint.
Every vehicle has its own licence plate (`LicencePlate`, `Car.plate`): a
builder only notes where a plate goes, never its lettering. After changing
that, `tools/plate_check.gd` (headless; `-- --out=DIR` with the real
renderer for a picture).

## The town

Everything placed in the world (buildings, props, trees, signs, placed
objects, textures) follows the art and drawing-cost rules in
`docs/world_art.md`: geometry only where it shows (close-up detail in the
facade mesh, repeated surface detail in shaders and texture arrays),
`ModelLod.finish_kits` (or `ModelLod.finish` at load time) on every mesh built once and drawn many times, shared
materials from `Materials.get_shared()` (never `StandardMaterial3D.new()`
in a prop or per chunk), repeats through `TiledMulti.add`, a draw distance
from size (`WorldLod.limit`), shadow stand-ins for detailed repeats, and
3D textures imported VRAM-compressed with mipmaps. After changing anything
in the world, run

    godot --headless --path . --script res://tools/world_budget.gd

and keep it within budget (it fails the build otherwise; `-- --verbose`
names what's costing what).

Graphics memory is a hard limit, not just speed: laptops whose graphics
share the computer's memory (often a fixed 512 MB) crash when the game goes
over it. `world_budget.gd` checks each chunk's own mesh memory (`mesh_kb`);
for the whole game on Low at 1080p, with a real renderer (in the cloud,
software drawing, about a minute or two):

    VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a -s "-screen 0 1920x1080x24" \
        godot --rendering-driver vulkan --resolution 1920x1080 --path . \
        --script res://tools/memory_budget.gd -- --graphics=low

What a whole frame draws at the busiest spots, on one setting, with the
traffic and people out, against that setting's draw-call budget
(`docs/world_art.md`, "Draw calls per setting"); `--why` says what each
kind of thing costs there. Run it after adding anything drawn by the
hundred:

    VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a -s "-screen 0 1920x1080x24" \
        godot --rendering-driver vulkan --resolution 960x540 --fixed-fps 60 --path . \
        --script res://tools/view_budget.gd -- --graphics=low --why

Shapes the HUD draws every frame go through a `ShapeBatch` (one draw call
for the lot, not one a shape); `tools/hud_draw_calls.gd` (with the real
renderer, as above) counts what the wanted shields, the paint meter and
the crosshair cost. `tools/minimap_calls.gd` (the same way) counts the
minimap's, piece by piece (the card, streets and names, a route, wanted).
After changing the title or pause menu (`TitleMenu`: the visitor guide,
the glovebox, the settings form), `tools/menu_check.gd` checks the guide's
list, that the stick reaches every tag in the glovebox, the form's pages
and the stamp; `tools/ui_shot.gd -- --only=menu` takes their pictures.
A shop's board (`CounterBoard`), Records and To Do on the phone, and the
news sign under the street name are photographed without the town, in
seconds, by `tools/board_shot.gd` (`-- --only=flyer,chest,machine,
clipboard,desk,stall,vern,tenner,slips,phone,news`). A `ShapeBatch` is begun once in a draw callback
(flush as often as you like), and a font or texture drawn with must be
kept somewhere: one let go before the frame is drawn comes out as blocks.

After changing the town map (`scripts/ui/world_map.gd`),
`tools/map_frames.gd` (with the real renderer, as above) times its frames
still, panning, zooming and zoomed out, against the same scene with it shut;
`tools/map_check.gd` checks what it does.

After changing how streets are built, `tools/audit_shapes.gd` lists
folded curbs, corners left sharp, stubs, divided-road forks and
underpasses (with coordinates for `tools/shot.sh`); `tools/audit_roads.gd`
and `tools/audit_junctions.gd` check streets against buildings and
junctions against each other.
`tools/edge_steps.gd` casts rays across the outer edge of every street (the
back of the sidewalk, or a roadway's edge) onto the collision and counts
where a wheel coming off the grass meets a wall instead of a slope
(`RoadMesher._apron`, the grass sloping up to the street).
How the streets sit on the land (curves, the surface fitted from the
middle of the roadway, the ground beside it graded into banks) is
`docs/world_art.md`, "How the streets sit on the land":
`tools/road_banks.gd` says how high streets stand over the ground beside
them and how steep it is, `tools/grass_over.gd` where grass shows through
a street or sidewalk. A change to how the ground is shaped bumps
`GroundCache.VERSION`.

## Real cars

Driving is the first pillar (`docs/design.md`). What good driving feels
like, and how each piece is checked, is `docs/feel.md`: read it before
changing how a car drives, and add to its "Tried with Joe" table.

Every car drives like the real car it's based on (Joe: "they should be
real"): its `"real"` entry in `CarModels` names the car, year and trim with
its real power, torque, weight, drag, tyre, 0-100 and top speed, and its
`"drive"` is worked out from that the same way for every car (the rules at
the top of `car_models.gd`). The speedometer tells the truth
(`main.gd` `SPEEDO_SCALE` 1.0). After changing a car's drive or the engine
and gearbox code, run

    godot --headless --fixed-fps 60 --path . --script res://tools/car_specs.gd -- --drive

which checks the numbers against the real car and drives each one for its
0-100 and top speed against the published ones (CI runs it without
`--drive`), and that each car's tyre stiffness is in step with the weight
on them. How each car takes a town corner on a pad with the help on,
against the Civique, is `tools/turn_check.gd` (docs/feel.md section 10). `tools/launch_check.gd` pulls away flat out and prints the
gears, revs and wheelspin (`--help=0` for a burnout, `--handbrake=2`
on the handbrake first).

The four-by-fours have their real transfer cases (`"transfer"`,
`Car.drive_modes`): the old trucks and the Ram run 2H, 4H and 4L, picked
on the vehicle wheel. After changing four-wheel drive or the soft ground
(`GroundMap`, `Car._soft_ground`), `tools/mud_test.gd` drives each car and
mode through a field, a bog and sand (`--car=halfton,halfton@4L`), and
`-- --only=tow` straps a car out of a field.

## Traffic and car sounds

After changing traffic, `tools/traffic_watch.gd` runs a minute of
downtown traffic and lists glitches (cars jumping, tipping, spinning,
sliding; far cars snapping round) and frames over 40 ms with what
happened just before. `tools/traffic_check.gd` checks road manners.
Near traffic runs "on rails" (`Car.rail`, `TrafficManager._rails`): real
cars, but placed along their route by the autopilot with no springs or
tyres until something is about to touch them; a change to how computer
drivers pick their speed or place in the lane goes in
`CarAutopilot._rail_drive` too, and `traffic_check.gd -- --only=rails`
checks the let-go and the return (`-- --no-rails` in any tool compares).
`tools/frame_profile.gd` says where a player's frame goes on the
processor (`--graphics=low`, `--wanted=4`, `--no-rails`).
Stopped vehicles with nobody driving (or a computer driver told to stop:
the police and the trucks at the end of a chase) rest, frozen, until
something moving is about to touch them (`Car._rest_step`);
`tools/pileup_check.gd` parks sixteen round the player, times the physics
step (`--no-rest` compares) and checks they wake when driven into or
given a driver (a winch line hooked to one keeps it awake: `winch_check.gd`).
After changing people on foot (`scripts/people/`),
`tools/pedestrian_check.gd` watches a minute of them downtown (jumps,
walking in the road, stuck), runs one ride from hail to pay and one bus
stop from waiting to boarding. After changing the bus routes or stops
(`data/transit.json`), `tools/transit_check.gd` checks every stop is on
its route both ways. `tools/kinbook_check.gd` checks the phone's Kinbook
feed and the pedestrian lines (no repeats, chats of two to four lines).
After changing the Island Boo-Boo Bus or the Wee-Woo Brigade
(`scripts/emergency/`) or people getting hit, `tools/emergency_check.gd`
hits someone with the player's car, paints someone out, and checks a bus
comes and sees to them, the Brigade hoses a stalled car, and one goes by.
After changing Delayed & Lost's freight docks or recoveries
(`DelayedLost` dock_*, `RecoveryJobs`, `PlacedProps` "loading_dock"),
`tools/haul_check.gd` backs a rig onto every dock and pulls a stuck car
out of a field in the real town (and fails if `data/recovery_spots.json`
is out of date: after changing the ground masks or the streets, run
`tools/make_recovery_spots.gd`, then `haul_check.gd -- --only=recovery
--all` to pull a car out of every spot, `--prune` to keep only the ones
that work); how a loaded truck tips and the
jackknife stop are `tools/truck_test.gd -- --only=tip,reverse`, the
snatch strap `tools/mud_test.gd -- --only=tow`, the winch worked on foot
(`WinchHand`: the hook walked out, the remote, the snatch block, a stuck
truck dragging a light one) `tools/winch_check.gd`.
After changing a mission (`scripts/missions/`), `tools/garage_check.gd`
drives every move on Tenner's notepad in the Queen Parkade and lets the
meter run out for the ticket; `tools/mission_ui_shot.gd` takes pictures of
the title card, notepad, captions and result sheet without the town.
After changing the street challenges (`scripts/activities/`,
`data/activities.json`: speed displays, jumps, runs, races, the ghost),
`tools/activities_check.gd` places every spot and drives each kind
(`-- --only=places` just says where they landed); Vern's chase jobs,
`tools/chase_check.gd`; the story after the Garage
(`scripts/missions/story*.gd`), `tools/story_check.gd` takes every
mission from offered to paid.
Every job's steps (the order taken, holding at the window, the stop done,
paid, cancelled) show on the beat card (`scripts/missions/beat_card.gd`,
said by `Jobs`; a new company or mission gets a style in
`BeatCard.STYLES`); `tools/beat_shot.gd` takes pictures of it.
After changing the town's sounds (`WorldAmbience`, `Footsteps`,
`tools/make_world_sounds.py`) or the map data under them (run
`tools/make_ambience_map.py` after the streets, buildings, trees or
ground masks change), `tools/ambience_check.gd` (`-- --town` walks the
real town too).
`tools/sound_drive.gd` records a scripted drive through the car sound
code (`--chase` with `--fixed-fps 40` hears it as the game does at a
lower frame rate). After changing the controller's rumble
(`DriveRumble`, `Rumble`) or what it reads off the car (tyre slide,
springs, ground kinds, knocks), `tools/rumble_drive.gd` drives a test strip
(kerbs, a swerve, gravel, grass, a handbrake turn, a wall) and says what
each motor got and how often it went out to the controller, with no
controller needed (`--physics=30` as Low; `--car=` for a bus or a
truck). After changing the tyres' grip, the squeal or the rumble round the
limit, `tools/limit_feel.gd` winds a pad's stick in slowly and checks you
hear and feel the limit coming before you're past it (`docs/feel.md`). The driver's-seat view (`CameraRig._process_cockpit`): the eyes
are `Car.eye_point`, the head on them `DriverHead` (leaning on a spring,
the steadied horizon, looking into turns, kerbs through the seat),
both scaled by the player's Settings (`SeatSettings`); after changing
them, `tools/head_drive.gd` drives the same test strip and checks what
the head did in each part (`--head=0` as bolted down). Looking round from a
vehicle stays put while it's stopped or crawling and comes round behind
once it drives off (`CameraRig._update_free_look`; a crane's legs down hold
it, RB on a forklift's or crane's levers takes the right stick); after
changing that, `godot --headless --fixed-fps 60 --path . --script
res://tools/look_check.gd`. The dials' needles
are `Car.show_gauges`, the working mirrors `CarMirrors` (one small view
behind the car for all three; `tools/view_budget.gd -- --mirrors` says
what they add to a frame). `tools/shot.sh` shots with `+seat` in the
name are from the driver's seat (`seat.json` in the shot folder for the
look, the dials and the mirrors), and `car_studio.gd -- --views=seat
--dials=52,2600` is the same in the studio. A pad's steering (`Car._stick_steer`) is on a lap in
`tools/hot_lap.gd -- --pad` (`--old-stick` compares), and at highway speed
in `tools/pad_feel.gd` (how far the nose swings past a turn, the jolt, and
`--holds` the sideways g at each share of the stick), and leaning on a
fast corner (held, lifted, braked, a swerve) with each help in
`tools/speed_feel.gd` (spins, the tail, the g held; `--physics=30`). The body leaning,
diving and squatting you see (`Car._sway_body`: drawn only, over the
springs, kept clear of the tyres) is in `tools/car_test.gd` ("seen"), and
`tools/car_studio.gd -- --sway=lean,dip` photographs a car held at a lean.

## Server budget

After changing traffic, the police, people on foot or anything on the
server path (`TrafficDensity.server`, a server's chunks:
`ChunkBuilder.server_build`), run a server tick for 48 players:

    godot --headless --fixed-fps 60 --path . --script res://tools/traffic_server.gd -- --players=48 --secs=40 --budget

It fails over budget (CI runs it too, with `--fill=30 --secs=30`): an
average of 24 ms, a 99th percentile of 50 ms, no tick over 200 ms. That
is twice the aim of 12 and 25 ms on a quiet machine, and four times the
aim of no tick over 50 ms (a shared machine can stall one). Measure before and after back to back, twice: other
jobs on the machine move the numbers. `--profile` says where the tick
goes and what the slow ticks were doing; `--move` has the players walk
about, so the town is built round them as they go.

## Online: one feature at a time

The game is an online world, like GTA Online, not a single-player game
(Joe, 2027-01-02; `docs/design.md` "Decided"): design every new feature
for a town full of other players from the start, with what it changes in
the town kept by the server (the town persists), and check it through a
real server. Playing alone is a developer tool, not a way to play.

The online game is a base game of polished features
(`scripts/net/online_features.gd`, `OnlineFeatures`); everything else is
off online until Joe says it's ready. A new job kind, counter, phone app
or map marker is off online until it's in that list, and
`tools/online_features_check.gd` fails until it is: add it there, off,
unless Joe has said to bring it in. What's on is played through a real
server by `tools/online_play_check.gd` (`--only=spud,fare,...`): a feature
switched on gets its part in there too. The first minute in town for a
new player (`OnlineArrival`: the start, the fare waiting, where everyone
is, the grace, SpudDash pointed out) is `tools/arrival_check.gd`.
Houses (`Houses`, `OnlineHouses`, `shared/houses.json` from
`tools/make_houses.gd` after `tools/make_addresses.py`) are
`tools/houses_check.gd` alone and `online_play_check.gd -- --only=houses`.

## Developer mode

Tools for making the game (F3 overlay, F11 weapons, F4-F7 wanted level, F6
aim dummy, N field notes, F8 map editor, F10 graphics) only work in
developer mode (`scripts/autoload/dev_mode.gd`): on when running from the
Godot editor or with `-- --dev`, and in a shared build after clicking the
version number in the menu's corner seven times. A new debug key checks
`DevMode.on()` and gets a line in `ControlsList.DEV_ROWS`. Players get
their settings in the menu (Settings, Controls), never on a function key.

## The website

playtca.ca is `site/`, built by `tools/build_site.sh` and sent to GitHub
Pages by `.github/workflows/site.yml` after each passing build on `main`;
its words follow `docs/voice.md` and its look `docs/style.md`. The domain's
records, and `server.playtca.ca` for the online server, are
`docs/website.md`.

## Godot

A new `class_name` script needs `godot --headless --path . --import`
before headless tools can see it.

## Looking at a change

    tools/shot.sh name:x,z,yaw,pitch[,lift] [more...]

saves `/tmp/tca-shots/name.png` (x, z game metres; yaw 0 north, 90 west;
pitch negative looks down; lift metres above ground). The town's clock
(`GameClock`, `DayLight`: morning to suppertime and back, never dark) is
held at the approved 16:00 in every tool; `+h19` in a shot's name lights
it at that hour, and `-- --hour=8` runs a tool at one. It keeps the game
running between calls: the first call loads the town (about two minutes
in a cloud container, drawing in software), later shots near the last one
take a few seconds, a spot across town about a minute. It restarts itself
when scripts, shaders, scenes or map_config.json change, and picks up
map editor edits live. `tools/shot.sh --stop` ends it. Use
`tools/capture.gd` only for frame-time measurements.

What crawls (sparkle, shimmer, lines breaking into dashes) only shows in
motion. A shot named `name+flicker:...` (`spot+cast+flicker:` with the
cast) saves eight frames with the camera turning a third of a pixel each
time; `python3 tools/flicker.py /tmp/tca-shots/name+flicker` scores it
and paints where it crawls; `+flicker+creep` moves the camera forward a
few centimetres a frame instead (shadows, the ground, people's clothes as
you drive). Measure on Low as a slow laptop draws it,
`tools/shot.sh --low --scale=0.6 --no-hud`, before and after anything
thin or finely patterned, at the same spots. `tools/style_tour.sh
--flicker` does the tour's street spots both ways against the approved
scores (`docs/style_refs/flicker.json`) and fails if one crawls a tenth
more; `--flicker-approve` takes the new scores when Joe likes the change.
