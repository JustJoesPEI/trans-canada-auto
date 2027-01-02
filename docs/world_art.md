# Building the town: art and drawing-cost rules

The town is built in code as you move (`scripts/world/`), so every
building, prop, tree and texture in it is paid for many times over: once
per chunk it's in, once per shadow cascade, and again as it streams back
in. These rules keep it looking good without that cost running away as
more objects are placed and the close-up quality spreads across the map.
**Anything new in the world follows them**, and `tools/world_budget.gd`
checks them:

```
godot --headless --path . --script res://tools/world_budget.gd [-- --verbose] [--at=x,z]
```

It builds sample chunks (downtown, the waterfront, two streets of houses
and a far suburb, or the chunk at `--at`) the way the game streams them,
close-up facades and all, and prints one `WORLD` line per chunk and
version: draw calls, triangles up close and from a few hundred metres,
triangles that can be cast into shadows, materials, rule breaks, and build
time. `--verbose` breaks it down by what drew it and names each offender.
It exits non-zero with `WORLD FAIL` lines if anything is over budget, and
the build workflow runs it on every push, like `tools/model_budget.gd`
does for the vehicles (`docs/models.md`, whose rules still apply to
anything modelled in detail, such as a prop with an interior).

## Looking good, cheaply

The quality goes where the camera is. The closer a thing can be seen, the
more it earns:

* **Up close (within the facade radius, 150 m on High):** real geometry
  where light and silhouette show it: window openings with depth, sills,
  porches, chimneys, cornices. Built as a separate mesh on a worker thread
  and swapped in (`ChunkStreamer`, `BuildingGenerator.detail`).
* **Middle distance (out to the full-detail radius, 330 m):** the same
  shapes without the small parts; surface detail (brick courses, mortar,
  clapboard laps, windows behind glass) is drawn in the shader, not modelled.
* **Far (to 1 km):** plain shapes, one mesh per chunk, no shadows, the
  shaders' fine detail fades out on its own (`gfx_detail`, mipmaps).

Surface detail that repeats (brick, siding, shingles, paving, bark) is a
**texture or shader pattern, never geometry**. Detail that changes the
outline or catches light (a porch roof, a window reveal) is geometry, and
goes in the close-up mesh.

## The rules

**W1. Built once, indexed, with automatic LODs.** Every mesh that's built
once and drawn many times (a prop, a tree, a lamp) is passed through
`ModelLod.finish` when it's made (it indexes the mesh itself if it was
committed with `MeshKit.commit`). Meshes merged per chunk (the buildings)
are built with `ModelLod.finish_kits` (indexed, keeping the building id
in CUSTOM0) on the worker thread that builds the chunk. Anything built
while playing uses `finish_kits`, never `finish`: `finish` reads the mesh
back from the graphics card, and that makes the renderer wait for the GPU
to go idle, a visible hitch each time. The
renderer switches to a simpler level only when the difference is under
about a pixel, so it's free to look at and cuts the triangles of
everything a little way off, shadows included. *Exception:* surfaces laid
on one another (the ground carved just under the streets, the streets,
paint) get no LODs, since simplifying one alone would let it poke through
the next; they're stepped by the chunk's near and far versions instead.

**W2. Shared materials only.** Each different material is its own GPU
state and breaks batching. Use `Materials.get_shared()`:
`plain(colour, roughness, metallic)`, `vertex_colour(roughness)` for
anything coloured per vertex, `glow(colour, energy)`, `shadow_caster()`,
the building wall and roof shaders, and the shared street shaders. All are
cached and safe from the chunk-building threads. Colour props with vertex
colours (`MeshKit.use_color`), not a material per colour. Never write
`StandardMaterial3D.new()` in a prop builder or in anything built per
chunk; a material per chunk is only for something that really differs per
chunk (the ground's own mask texture).

**W3. Repeats are tiled MultiMeshes.** Anything there's more than a
handful of in a chunk (trees, lamps, hydrants, parked cars, placed props)
is drawn through `TiledMulti.add`, never a node per instance. The renderer
culls a MultiMesh, picks its LOD and its shadow cascades from the box
round all its instances, so in full-detail chunks they're split into 50 m
tiles (`TiledMulti.TILE`; trees, which are cheap and many, into 100 m
`BIG_TILE`s). Anything drawn further than 280 m (lamps, trees, poles)
also gets one MultiMesh of the chunk's whole lot, the tiles' visibility
parent: past `TiledMulti.HLOD_FROM` from the middle of the chunk's
instances it's drawn in one call instead of the tiles (a tree kind's
shapes share one, drawn with the first shape, as the distant town does).
`TiledMulti.add` does this by itself. Distant chunks keep one MultiMesh per mesh. Something the
camera has to fade one at a time still goes in the MultiMesh, with a
handle node that swaps it out while it fades (`CrownFade`: the mapped
trees' crowns). A sign with its own text is the exception, a node of its
own, and gets W4's draw distance.

**W4. Draw distance from size.** Something small is a speck long before
the town ends. Give every small mesh a visibility range with
`WorldLod.limit(node)` or `WorldLod.draw_distance(mesh)`: about 100 m per
metre of size (it's about 6 pixels tall there), at least 40 m. A
`Label3D` is a draw call of its own: `WorldLod.limit(label, size)` with the
size its text reads at (0.6 for a street-name blade, a store's sign by its
width), and `alpha_cut = Label3D.ALPHA_CUT_OPAQUE_PREPASS`, so it's drawn
with the solid things rather than sorted with the see-through ones. A
distant chunk has no text at all. Things drivers need to see coming
(signals, stop signs) get a longer distance by passing a bigger size.
`world_budget.gd` fails any mesh or MultiMesh under 6 m, and any
`Label3D`, with no range (`unbounded`; `labels` counts them).
Give the distance as High would draw it: every visibility range (both
ends) is scaled to the graphics setting as the node joins the scene
(`WorldLod.apply`, from `Graphics.RANGE_SHARE`), small things the most,
so new detail gets the setting's cuts without asking.

**W5. Count surfaces.** Each surface of each tile's MultiMesh is a draw
call. One surface per shared material, and a version drawn by the dozen
merges its finishes into one shader where it can (the parked cars are two
surfaces, not six: `CarBuilder._commit_parked` and
`shaders/car_paint_parked.gdshader` pick the finish per vertex).

**W6. Cheap shadows.** Shadows draw everything again into each cascade
(two on Low, four on Medium and High), out to 90-160 m. So a prop's own
mesh never casts its shadow: a plain stand-in drawn shadows-only does,
from `ShadowProxy` (`scripts/world/shadow_proxy.gd`):

* `ShadowProxy.add(root, label, mesh, xforms, draw_distance, stand_in,
  shadow_distance)` is `TiledMulti.add` for a prop: the real mesh with its
  shadow off, and the stand-in in the same tiles casting it. **New props
  use it rather than `TiledMulti.add`.** `ShadowProxy.attach(node,
  stand_in)` does the same for something that's a node of its own (a sign
  post, a chunk's merged hardware).
* `ShadowProxy.for_mesh(mesh, shape)` makes (and caches) the stand-in:
  `BOX` for solid things (cabinets, bins, sheds), `POST` for a pole with a
  head (lamps, lights: a post at the origin and a box round the top
  tenth), `ROUND` for an eight-sided prism (hydrants, bollards, drums),
  `SELF` for open frames whose shadow is their shape (benches, swings,
  racks: the mesh itself as one plain surface, so only the distance is
  saved). Make the ones a chunk uses in its `prepare()`, on the main thread.
* Small things cast their shadow within `ShadowProxy.DISTANCE` (50 m):
  past that a bench's shadow is a few pixels. Tall things (street lights,
  signal poles: 60 m) and anything 3 m or more cast it further.
* Trees and spruces cast theirs from a few plain lumps or a stack of cones
  stretched to the real crown's bounds (`StreetProps._fit_shadow`): the
  real ones are leaf cards through the alpha-scissor shader, the costliest
  thing there is to draw into the shadow map.

Flat things (paint, decals, wires, sign plates, the sidewalks' 15 cm lip,
the ground) cast none. Distant chunks cast none. `world_budget.gd` fails a
mesh under 4 m casting its own shadow further than 60 m (`no_stand_in`),
and counts the shadow map's draw calls apart from the camera's
(`shadow_calls`).

**W7. Close-up detail is its own mesh.** Facade detail is built into the
separate close-up mesh within `Graphics.facade_radius()`, never into the
chunk's base buildings, so it costs nothing further out. New close-up
detail goes behind `detail` in `BuildingGenerator` (or a near-only range
for props).

**W8. Textures.** Every texture used in 3D is imported VRAM-compressed with
mipmaps (`compress/mode=2`, `mipmaps/generate=true` in its `.import`;
Godot won't switch it automatically for textures loaded from code). Wall,
roof and street surfaces go in the shared texture arrays (one layer per
kind, tinted per building by vertex colour; see "Surface detail: the
texture arrays" below), so a new kind of surface is a new layer, not a
new material. 1024 px per layer is the default; 512 for what's never seen
at arm's length (roofs, street marks), 2048 only for something seen big
and close. Drawn by a `tools/make_*.py` script, or CC0 sources noted in
the folder's `LICENSE.txt`. A packed array that the shader reads as
numbers (shade, joint, height) is imported with `compress/high_quality=true`
(BC7, a byte a pixel): BC1 (half that) smeared its channels into each
other.

Data textures a shader reads as numbers rather than colour (the ground's
noise, `textures/ground/noise.png`) are the exception: block compression
keeps one colour line per 4x4 block and bands unrelated channels, so a
small one (a few hundred KB with mipmaps) is imported lossless
(`compress/mode=0`) with mipmaps.

**W9. A Low path.** Anything costly has a cheaper version on Low graphics:
shader detail behind `gfx_detail`, distances from `Graphics` (detail,
facade and distant radii), shorter shadows, simpler LODs sooner
(`Graphics.MESH_LOD_THRESHOLD`: the renderer drops to a simpler automatic
LOD at 4 pixels of difference on Low, 2 on Medium, 1 on High), and a
smaller sky lighting cube map (64 px a side on Low).

**W10. Cheap pixels.** A shader's per-pixel work is paid for every pixel
of every frame, on the weakest chips most of all. Work that only shows up
close (grain, cracks, blades of grass, bump) goes inside the branch that
fades it in (`fine_ok`, `near`), not computed everywhere and faded to
nothing. Broad noise (patches metres to hundreds of metres across) is read
from a small tiling noise texture, not worked out per pixel: `gn(p)` in
`terrain_ground.gdshader` is four fbm patterns in one texture read, where
`d_fbm(p)` is twelve hashes (`tools/make_ground_noise.py` makes it). Keep
procedural noise for what's fine and close, where a tiling texture would
show its repeat.

**W11. Hidden things aren't drawn.** Occlusion culling is on
(`rendering/occlusion_culling/use_occlusion_culling`): each building tile
carries an `OccluderInstance3D` of its buildings' walls
(`BuildingGenerator._occluder`: the footprint inset 0.3 m, up to 0.3 m
under the eaves, with a lid; buildings over 50 m² and 3.5 m tall; built
on the chunk's worker, never on a headless server), so the props, cars,
people and buildings of the next street behind a block aren't drawn at
all. An occluder must never hide what its building doesn't: keep it
inside the walls, and off while the camera fades that building
(`BuildingFade` switches the tile's off). Something big and solid that's
added later (a monument, a wall, a parkade's blank side) can carry one
the same way. The distant town ends 60 m inside the camera's far plane
(`ChunkStreamer._distant`): a chunk past the far plane can't show a pixel.

## How the streets sit on the land

The map gives a street as a line and a width, and the survey gives the
ground; neither knows the other. Left as they are, a street reads as
traced from a map: straights between mapped points, the road dipping into
the ditch its mapped width reaches over, grass coming up through the
asphalt, a lawn falling a metre off the back of a sidewalk. So, once at
startup (baked into `GroundCache` for the shipped game):

- **Curves sweep round** (`RoadNetwork.round_bends`): a run of mapped
  points turning the same way is one curve, rounded as wide as its points
  allow so the arcs meet halfway along each straight; a corner on its own
  rounds to its street class's radius; two corners too close to round
  apart (the end of a crescent) become one arc. Every bend stays within
  `BEND_SHIFT` (3 m) of the mapped line.
- **The street surface is fitted from the middle of the roadway**
  (`RoadMesher.smooth_streets`, `Terrain.smooth_under`, `SMOOTH_CORE`):
  the map's streets are often wider than the real ones, and their edges
  lie over the real ditch or lawn. The rest of the roadway, the sidewalks
  and verges go onto that surface, up to `SMOOTH_REACH` (4 m) away. Only
  beside a street at another level (a ramp climbing beside the highway)
  is a point that would move more than `SMOOTH_KEEP` left where it is.
- **The ground beside every street is graded** (`RoadMesher.grade_banks`):
  level with the edge for a metre and a half (3 m where it rises: a
  cutting's ditch, and the 4 m ground grid can't come up through the
  sidewalk), then falling no steeper than 1 in 3 (a road's embankment, one
  a car can drive down and back up) or rising no steeper than 1 in 2.
  Ground already inside those slopes is left as the survey has it. The
  shore stays where it is. Under the grass strip at a street's edge
  (`RoadMesher._apron`) the ground stays a few centimetres under the
  strip (`BANK_UNDER`), or the ground's 4 m grid comes up through its
  outer edge in a ragged line.
- **Bridge approaches are level across** (`RoadMesher._level_approaches`):
  for 16 m off a bridge's end the ground under each sidewalk is put level
  with the roadway beside it. The smoothing fitted one surface to the
  embankment and the road the bridge crosses, and left the sidewalk in a
  trough with the grass standing 74 cm over it (Oak Drive over the
  Arterial Highway).
- **Corners are round** (`RoadNetwork.rounds`, `Round`): where two streets
  meet, the curb runs round a curve between them (a Bezier laid on the two
  real curb lines, as wide as the street class allows: 3 m on a lane,
  10 m on a primary, at most 14 m). The sidewalk is carried round it,
  tapering from one street's width to the other's, so a sidewalk never
  stops square at a street without one. The junction box is squared at
  its mouths (`mouth_square`) so its worn asphalt meets the street's in a
  straight line. Corners left sharp: bridges and highways, a median
  facing the corner, and streets meeting at a shallow angle or nearly
  head on.
- **Dead ends are round** (`RoadMesher._round_end`): a street's end with
  no other street is a half circle of roadway, its sidewalk carried round
  it (Elena Court), not cut off square.
- **The grass strip meets the ground as it's drawn**
  (`RoadMesher._apron_piece`): its outer edge sits just on the 4 m drawn
  ground where that stands higher than the strip would, so the lawn
  meets the street along the strip's own clean line. A wheel drives on
  a copy whose outer edge is on the 2 m collision ground (`_apron_feel`),
  so lifting what's drawn adds no step.

The ground paint's edges are drawn where the map has them, not in its
pixels' stair steps: each chunk's mask (`data/city/masks/X_Z.bin`, two
bytes a half-metre pixel, read raw by `ChunkBuilder.fine_mask`) also says
how far each pixel is from the edge of what shows there, worked out from
the map painted eight times finer (`tools/make_ground_mask.py`,
`edge_distances`, `seen`), and the ground shader draws the edge where
those distances cross (`read_mask`). A footpath or a lot's side a little
off the grid's line came out as half-metre steps a few metres long. Not a
PNG with the distance in alpha: Godot's importer changes the colour under
a pixel with little alpha, and near an edge that's every pixel. The blend
across an edge stays a couple of centimetres (a screen pixel far off):
any wider and it breaks off where the four pixels round a spot are all
one ground, in smaller steps.

Checks: `tools/road_banks.gd` (how high each street stands over the
ground beside it, and how steep that ground is, against the survey),
`tools/grass_over.gd` (grass showing on a street: the ground mesh or an
apron above the asphalt or the concrete), `tools/edge_steps.gd` (a wheel
coming off the grass meets a slope, not a wall), `tools/audit_shapes.gd`
(corners left sharp), `tools/audit_roads.gd` (a bend pushed into a
building). Where they stood when the grading came in (2027-01-02):
grass through a street at 43 points town-wide (290 before; most of what's
left is at bridge ends and a ramp beside the Trans Canada), 46 corners
left sharp (59), banks steeper than 35 degrees in the first 8 m at 236
places (522), nearly all of them causeways and seawalls at the water.
With round corners and dead ends (the same day): grass through a street at
130 places town-wide (148), most of them an apron a few centimetres up; the
two left over 15 cm are the ground on the asphalt where Lower Malpeque
Road passes under the Arterial Highway (64 cm) and on the Trans Canada's
ramp at 909,-722 (62 cm). `grass_over.gd` also lists "ragged edges" (the
ground over the grass strip's edging): 435 places, most of them under
5 cm.

## What the map only outlines: TownDressing

`scripts/world/town_dressing.gd` fills in, per full-detail chunk, what
every street has but nobody maps one by one, and hands it to the same
pipelines as the placed props and the editor's lines (PlacedProps,
EditLines), so it adds no mesh or material of its own: each house's yard
by its neighbourhood's profile (`map_config.json` "yards" and each
neighbourhood's "yards": front hedge or fence with gaps for the walk and
driveway, back fence, shed, trampoline, fire pit and chairs, the Waste
Watch cart), OSM's benches, post boxes and bins, and its playgrounds,
pitches (goals, hoops, nets, backstops and court fences by sport), patios
and cemeteries (rows of headstones, no collision), and what grows under
the woods (undergrowth, ferns, fallen trees, the replanting: four prop
kinds, all but the fallen trees without collision; undergrowth to 70 m and ferns to 35 m,
since a far line of small bushes between the trunks only shimmers).
Wooden paths (surface=wood: Victoria Park's boardwalk) are built into the
ground paint as planks and edge timbers, so they cost no draw call. Seeded by the building
or area, so a yard is the same every time. A placed prop of the same kind
within 4 m of an OSM point stands in for it. `tools/near.py` lists what's
on the map round a spot, for placing things by hand.

Placed props share two vertex-colour materials (shiny and matt, the matt
one the fences'), not one per roughness: a chunk with a dozen kinds of
prop would otherwise count a dozen materials.

## Surface detail: the texture arrays

Repeated surface detail is drawn once, into a few texture arrays, and
every building and street reads it by its real size. All are made by
scripts in `tools/` (seeded, so they redraw the same), committed as PNGs
with their `.import`, and set on the shared materials in
`scripts/world/materials.gd`.

| Array | Layers | Read by | Graphics memory | On |
|---|---|---|---|---|
| `textures/facade/wall_materials.png` | 8 at 512 px (drawn at 1024): brick, clapboard, vinyl, cedar shingle, sandstone, stucco, concrete block, fieldstone | the wall shader | 2.8 MB | every level |
| `textures/facade/roof_materials.png` | 3 at 512 px: asphalt shingle, standing-seam metal, flat roof | the roof shader | 1.0 MB | every level |
| `textures/facade/window_rooms.png` | 16 at 256 px: rooms seen through windows | the wall shader | 1.4 MB | High and Medium |
| `textures/ground/street_decals.png` | 1 at 256 px: manhole cover | the asphalt shader | 0.09 MB (2.8 MB as eight 512 px marks, before the calmer style; the storm drain's layer went when it became a curb prop) | every level |

Measured with `memory_budget.gd` on Low at 1080p when they came in:
textures 71 to 86-89 MB, settled 210-223 to 226-239 MB, peak 277 to
291 MB (High drops the 6.7 MB of photo walls these replaced, and adds the
rooms). Draw calls don't change: the arrays are parameters of the
materials already there.

**Building materials** (`tools/make_building_materials.py`). A layer
holds no colour: R is the shade (0.5 is the building's own vertex
colour, so the town's palettes still pick the hue), G the joint (mortar,
the shadow under a lap, a seam; coloured per layer by `MAT_JOINT` or
`MAT_JOINT_K`), B the height. Each is drawn at a real size (`MAT_TILE`:
brick 1.8 m with 7.5 cm courses, clapboard 10 cm boards over 2.4 x
1.2 m), with the image's top row at the top of the wall. On every level
one read a pixel gives the colour; on High two more give the slope of the
height (`d_tex_bump`, smooth up close, where a screen-space bump of a
texture breaks into 2x2 blocks). The style picks the layer
(`wall_layer()`), and a per-building hash picks a variant (half the
clapboard houses are vinyl, a third of painted buildings painted brick, a
quarter of pitched roofs metal; plain modern boxes are a third ribbed
metal cladding, drawn in the shader with one `fract`, a third stucco
panels with their reveals, a third block, with ribbon windows instead of
sashes). *To add a material:* write a function in
the tool returning shade, joint and height that tile, append it to
`LAYERS`, add its constant and a row to every table in
`shaders/include/building_materials.gdshaderinc` (size, joint, relief,
roughness), bump `slices/vertical` in the `.import`, and choose it in
`wall_layer()` (or the roof shader). A wall layer costs 1.4 MB; a roof
layer 0.35 MB.

**Rooms behind the windows** (`tools/make_window_rooms.py`, interior
mapping). Each layer is a room traced in Python and pre-projected: the
picture from `ROOM_EYE` depths in front of the glass, back wall in the
middle. The wall shader's `room_view()` traces the view ray into a box
the size of the window's bay and storey (a shop's: three bays and the
shop floor) and looks the hit up in the picture, so walls, floor and
ceiling show the right parallax. The room is added as light of its own
(`ROOM_GLOW`), not lit by the sun. Near only (`rooms_near`: High, a few
centimetres a pixel), one read, with its mip level worked out from the
distance: a mipmapped read inside the window branches, with the GPU's own
derivatives, gave noise. Layers 0-3 offices, 4-10 flats and houses (10 a
dark empty room), 11-15 shops. The shops' stock is a few real
packaging and clothing colours, faded, and softened a pixel more than the
other rooms: a rainbow of packets and spines behind every pane read as
stickers and shimmered from across the street. *To add a room:* a function returning a
`Room` with its boxes (a shop with `size=SHOP`), into `ROOMS` in its
group, then the ranges in the shader's picks and `slices/vertical`.

**Street marks** (`tools/make_street_decals.py`). Each layer is one mark
centred in its square, RGB a multiplier (0.5 no change), A its coverage.
No nodes and no Decals: manholes follow the street, along and across it
(the way the across coordinate, UV2.x, grows over the ground gives the
street's direction), down a lane, and the odd manhole in a junction. (The
storm drain in the gutter was a mark too, but placed along a direction
worked out from pixel derivatives, times a position hundreds of metres
out, it came out as a speckled smear down the curb. It's a curb prop now:
see "Storm drains" below. A mark whose place needs to be exact to the
centimetre along a curb is a prop, not a mark.) One read a pixel at most,
near only (`mark_ok`), with `textureGrad` and derivatives worked out
before the branches. The scattered marks (cracks, sealed cracks, patches,
oil, tyre marks, ravelling) went with the calmer style (`docs/style.md`);
the tool still draws them (`MARKS`) but leaves them out of the array.
*To add a mark:* a function returning colour and coverage, into `MARKS`
and `LAYERS`, a constant and a roughness in `MARK_ROUGH`
(`shaders/include/street_marks.gdshaderinc`), `slices/vertical` in the
`.import`, and a place in the asphalt shader's picks. A 256 px mark layer
costs 0.09 MB.

**Storm drains** (`StreetClutter.drains`). A cast-iron catch-basin grate
flush in the gutter against the curb, in a concrete collar, with the
inlet's slot in the curb face under an iron lintel: one shared mesh of 74
triangles (flat quads, the bars' lit sides; `_make_drain`), vertex
colours (deep iron) through `srgb_to_linear` on the shared
`vertex_colour(0.85)` (smoother, it glared white looking into the sun). One
side of each ordinary street with a sidewalk (picked from the street's
index, so every chunk agrees), every 25 to 40 m from a hash, starting 5 m
past a junction's mouth; clear of junctions, other streets, driveways
(`on_service_road`), bridges and map-editor erasures. Tilted to the road
surface as the street mesh lies (curb height to crown). Tiled MultiMesh in
100 m tiles, no shadow (flat on the road, W6), no collision, nothing on a
server; drawn to `WorldLod.distance_for(0.9)` (90 m on High, about 50 on
Low). On every setting, unlike the hydrants (their meshes come with the
facade relief): 1 to 4 calls and up to 1,850 triangles a sample chunk.
On Low the busiest views draw 1 or 2 calls of them (`view_budget.gd`
when they came in: downtown 470, Grafton 534, mall lot 301, Buymart 286,
UPEI 316, farmers' market 249, all under 900).

**Half-size on Low** (`tools/make_low_textures.py`). A picture Low never
shows bigger than half its size gets a copy at half size in a `low/`
folder beside it, and is loaded with `WorldLod.texture(path)`, which
takes that copy on Low: the clothes' prints (6.6 MB to 1.7 MB). Low draws
the town at 60% of the screen to begin with, so a copy has to be seen at
less than half its pixels on a full-resolution screen to look the same;
lettering seen big (fleet liveries, signs, ads) keeps its full size.

## Budgets

Per chunk, set in `tools/world_budget.gd` (`BUDGETS`). Draw calls are the
camera's (shadows-only stand-ins are counted apart, as `shadow_calls`),
`Label3D`s included, counted before culling (a view draws the tiles in
front of it, fewer still behind the occluders); far
triangles are what's left past every visibility range at the simplest
LODs; build times are on one core of the machine running the check.

| | Draw calls | Triangles | Far triangles | Shadow triangles | Materials | Mesh memory | Build | Facades |
|---|---|---|---|---|---|---|---|---|
| Full detail (near) | 400 | 1,200,000 | 90,000 | 450,000 | 32 | 16 MB | 900 ms | 2,500 ms |
| Distant (far) | 16 | 100,000 | 25,000 | 0 | 10 | 768 KB | 600 ms | |

Mesh memory is the chunk's own meshes in graphics memory (vertices,
indices, LODs, MultiMesh instance data); a mesh shared between chunks
(through a cache) is stored once and isn't counted, which is why shared
props cost next to nothing and the buildings are about 95% of it.

The whole game's graphics memory has a budget too: a peak of 320 MB on
Low at 1920x1080, checked by `tools/memory_budget.gd` (it needs a real
renderer; the top of the file says how to run it in the cloud). Laptops
whose graphics share the computer's memory often get a fixed 512 MB of it,
which Windows' own desktop also uses, and going over it crashes the game
rather than slowing it. When it came in it measured 291-306 MB settled and
a 330 MB peak while the town streamed in round the spawn: about 140 MB
textures (a third of it screen-sized buffers), 90 MB meshes and 65 MB of
room the allocator had reserved. The peak was automatic resolution
stepping the scale down a bit at a time, each change a one-frame jump of
40-50 MB; it now changes in one go and not while loading, and Low scales up
plainly instead of with FSR: 269-283 MB settled, 290 MB peak. On Low the
town's own meshes are only about 25 MB of it (no close-up facades); the
rest is screen buffers, the renderer's own textures, the game's textures
and the cars.

Medium and High have no budget, but a player on a shared-memory chip can
still pick them: Joe's laptop crashed on Medium driving Belvedere at
117 km/h (Dec 2026; `memory_budget.gd -- --drive` measured 420-450 MB
there). So on a chip the renderer reports as integrated, the game watches
its graphics memory (`Graphics._guard_memory`): over 380 MB it drops to
Low at once and keeps Low for the next start, and if Low is still over,
draws the town in a smaller circle. Anything that raises Low's memory
toward 380 MB will set it off; `-- --memory-limit=MB` tries it on any card.

And for every chunk: no mesh over 1,000 triangles without LODs (W1), no
duplicated material (W2), no small mesh, MultiMesh or label drawn to any
distance (W4), no small mesh casting its own shadow far (W6).

## Draw calls per setting

Per chunk isn't the whole story: a frame is every chunk round the camera,
near and distant, the cars, the people, the shadows and the HUD. Each
setting has a budget for the worst frame at the busiest spots, in
`Graphics.DRAW_CALL_BUDGET`, checked by `tools/view_budget.gd` (it needs a
real renderer; the top of the file says how to run it in the cloud) and
shown in the F3 overlay with where the calls go (town, shadows, HUD):

| Setting | Made for | Aim | Draw calls |
|---|---|---|---|
| Low | a laptop's built-in graphics (recent Ryzen, Iris Xe) | 60 fps at 1080p, scaled; a steady 30 at worst | 900 |
| Medium | a modest card (GTX 1650 / RX 6500) | 60 fps at 1080p | 1,600 |
| High | a mid-range card (RTX 3060 / RX 6600) | 60 fps at 1080p | 2,500 |

`view_budget.gd -- --graphics=low --why` stands at each busy spot with
the traffic and people out, finds the worst of four headings and says
what each kind of thing costs there (hidden in turn, the frame drawn
again). Run it after adding anything that's drawn by the hundred.

What a setting saves, from the cheapest to see to the dearest:

* **Small things nearer** (`Graphics.RANGE_SHARE`): Low draws something
  given 40 m to 25 m, 150 m to about 95, 300 m to 240; Medium a little
  less pulled in; High as far as size says. Buildings and streets aren't
  ranged and don't change.
* **Whole chunks in one call** past `HLOD_FROM` (W3), itself a range, so
  nearer on Low (about 145 m) than High (200 m).
* **Cars as their parked mesh** past `Car.DISTANT_FROM` (100 m on High):
  2 draw calls instead of 13, for every car simulated in full, other
  players' included. Liveries, police and emergency vehicles keep theirs.
* **Flat facades, two shadow cascades, no MSAA** on Low (Graphics).

Where it stood when the budgets came in (Low, the worst heading;
the minimap's streets had been a draw call each, about 800 a frame, on
every setting):

| Spot, Low | Before | After |
|---|---|---|
| Downtown | 1,088 | 436 (traffic and people out) |
| Grafton | 689 (minimap already fixed) | 476 |

## The performance pass (Nov 2026)

After the restyle, measured on Low at 1080p in software (lavapipe;
`memory_budget.gd`, the same run without `--verbose` before and after),
`view_budget.gd -- --graphics=low --why`, and `world_budget.gd`:

| | Before | After |
|---|---|---|
| Graphics memory on Low, settled (spawn, east, north) | 250, 245, 251 MB | 226, 222, 228 MB |
| Peak on Low | 252 MB | 228 MB |
| Textures on Low | 82-84 MB | 75-77 MB |
| Allocator's reserve ("other") on Low | 68 MB | 52 MB |
| Street marks array | 8 x 512 px, 2.7 MB | 2 x 256 px, 0.17 MB |
| Clothing prints on Low | 5.3 + 1.3 MB | 1.3 + 0.3 MB |
| Asphalt and sidewalk, broad noise | d_fbm, 12 hashes, 2-3 times a pixel | one texture read each |
| Draw calls, Low, worst heading: downtown, Grafton, mall lot, Buymart, UPEI, farmers' market | 468, 590, 310, 283, 306, 240 | the same (no surfaces changed) |
| World budget, every sample chunk | within budget | the same (no meshes changed) |

The textures and the allocator's reserve both came down: with the 2048 px
prints sheet and the eight-layer array gone, the renderer reserves a block
less. Pictures before and after (downtown, Fitzroy, University Avenue, High
and Low) are the same to the eye; the asphalt's soft blotches fall in
different places. On High the memory is the same less the 2.5 MB of the
array. Frames drawn in software: downtown High 1,172 draw calls (447
shadows) both times.

The freeze by Riverside Drive was a deadlock, not the town: a billboard's
turn waited on the main thread, holding the ads' lock, for a picture whose
load was queued behind a chunk build that was waiting for that lock
(`Ads.material`; `tools/ads_lock_check.gd`). **Never wait for a load, a
task or a thread while holding a lock a chunk build can want.**

## Distant chunks: the next step

There are about 50 distant chunks round the player on High (out to 840 m),
each 10 draw calls (ground, two or three street surfaces, the buildings'
walls and roofs, trunks, crowns, spruces): some 500 of a frame's calls for
a few percent of its pixels. The next saving, when the frame needs it, is
to merge them: past about 600 m, build a 2x2 block of chunks as one node
with one mesh per material (the four grounds share the coarse mask's
material already; streets, buildings and trees merge the same way), so 40
calls become 10. It needs the streamer to treat the block as one cell
beyond that radius (built when all four are wanted, swapped back to single
chunks as the player comes within 600 m, with the same hysteresis), and
its build on a worker is four chunks' worth (about 0.5 s on one core), so
it should be checked with `tools/stream_stress.gd` and the hitch log.

## Cheaper again, for the detail to come

Measured with `world_budget.gd` (shadow triangles per full-detail chunk,
before then after) and `tools/shot.sh` (whole frames on High, drawn in
software, so only the counts mean anything):

| | Before | After |
|---|---|---|
| Shadow triangles: downtown, Grafton, houses, suburb | 169k, 101k, 223k, 127k | 126k, 55k, 162k, 66k |
| Distant mesh memory, downtown chunk (streets indexed) | 465 KB | 304 KB |
| Distant chunks built round the player (High, Medium) | about 80, 56 | about 48 |
| Draw calls, downtown street views (`0,0` north and west) | 1,779 and 2,275 | 1,577 and 1,985 (occlusion) |
| Label3Ds drawn to any distance | building signs, gantries, posters | none |
| Graphics memory on Low at 1080p (`memory_budget.gd`), settled and peak | 269-283 MB, 290 MB | 236-254 MB, 280 MB |

The pictures before and after are the same to the eye; trees' shadows are
a touch more solid (lumps for leaf cards) and the lawns' broad patches
fall in different places (a texture, not the same noise worked out).

## Where things stood when the rules came in

Measured with `world_budget.gd` (the worst sample chunk) and `capture.gd`
at the spawn point:

| | Before | After |
|---|---|---|
| Far triangles, busiest chunk | 363,756 | 53,835 |
| Far triangles, distant chunk | 64,413 | 11,401 |
| Building meshes with LODs | none | all |
| Prop and tree meshes with LODs | parked cars only | all |
| Materials, busiest chunk | 33 (16 duplicates) | 24 (none) |
| Small meshes drawn to any distance | 15 | 0 |
| Parked car surfaces | 6 | 2 |
| Draw calls per chunk (before culling) | 112 | 289 (one MultiMesh per tile, so each is culled on its own) |
| Ads, signs, flags, clothing prints | uncompressed, no mipmaps | compressed, mipmapped |
| Close-up facade build per chunk | 650 ms | 1,150 ms (LODs, on a worker thread) |

And in the game (`tools/capture.gd`, 1600x900, High; drawn in software in
the cloud, so only the counts mean anything, not the frame times):

| View | Triangles drawn, before then after | Draw calls, before then after |
|---|---|---|
| Spawn | 4.26M to 2.79M | 1,136 to 1,275 |
| Downtown street (`0,40`) | 5.13M to 2.44M | 1,778 to 1,975 |
| Over downtown, 40 m up (`0,200`) | 4.95M to 2.61M | 1,753 to 2,150 |
| Residential street (`900,-1300`) | 1.37M to 0.35M | 899 to 987 |

The pictures before and after are the same to the eye, and camera fading
still fades just the one building. Draw calls went up by a tenth to a
fifth: that's the per-tile MultiMeshes, each culled on its own. It's the
right trade while the triangle count is what grows with every object
placed, but it's why W3 keeps tiles at 50 m (100 m for trees) and W5
counts surfaces.

Streaming costs no more: `tools/profile_chunks.gd` (25 chunks round
downtown) builds a full-detail chunk in 221 ms on average before and 223 ms
after (the worst went from 487 to 378 ms), and a distant one in 100 ms
both times. Only the close-up facades take longer, on their worker
thread. `tools/drive_ring.gd` at 100 km/h still finds the street solid
under the car at all 1,089 checks.
