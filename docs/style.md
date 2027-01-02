# The game's look

How Trans-Canada Auto looks, worked out with Joe (2026-11-29). It's the
picture's side of `docs/voice.md`, and works the same way: **a straight
face, and the honest line in what's shown.** Everything drawn (the town,
cars, people, props, signs, menus, loading screens, photos) follows
this, inside the drawing-cost rules of `docs/models.md` and
`docs/world_art.md`. A new model or texture isn't finished until it fits.

The short version: **the brochure, honestly.** Lit like the tourism board
shot it; full of what the brochure leaves out.

## The rules

1. **The straight face is the light.** Every frame is lit like the
   tourism ad: a warm afternoon sun, cool blue shade, a little more colour
   than life, under the game's own blue sky. Never a synthwave sunset
   (that's the other series). The light and grade are in
   `scenes/main.tscn` (sun, sky, environment adjustment), and the town's
   clock moves them (`DayLight.LOOKS`, Joe 2027-01-01): a bright morning,
   midday, the approved afternoon at 16:00 exactly, and gold at
   suppertime, and back. Only the good hours: never dark, never grey,
   the sun never under twelve degrees, the evening gold on a blue sky.
   Tools and the style tour draw 16:00 unless a shot says `+h19`. The air is
   clear like the brochure's shot from a hill: depth fog, nothing for
   the first 200 m, then thickening to the far plane, so the town far off
   stays crisp and only the horizon goes soft (on Low it's full where
   Low's town ends, `Graphics.FOG_END_LOW`). Exponential fog veiled the
   whole view from up high in milk, however thin it was set.
2. **The honest line is what's in the frame.** The true, specific Island
   detail: portables behind the school, NOW HIRING / STAFF HOUSING NOT
   INCLUDED, a crane over another condo, the Tim's line out onto
   Riverside, a vinyl box between two heritage houses, the patched
   pothole, the lifted truck. Dirt isn't the joke; the situation is. No
   grime for its own sake.
3. **Real, not cute.** Believable proportions and silhouettes, simplified
   but grounded. No toy look, nothing chunky-friendly or twee (no
   gingerbread). Cars look like what people here drive; people look like
   Islanders. Nobody in the frame knows they're funny: silly things (the
   Boo-Boo Bus) are drawn dead straight.
4. **The palette is the place.** Red clay, field green, harbour blue, and
   the real house colours (by neighbourhood, `data/map_config.json`),
   beige vinyl included. Truth over prettiness.
5. **Surfaces are colour and light, not photo noise.** Materials show
   their shapes (bricks, boards, slabs, leaves) with clean joints and a
   lit edge; colour drifts in broad patches. No grain, pits, gum, oil or
   grime texture. Wear only where it tells something.
6. **Lettering is the hero.** Signs, fleet lettering, school signs,
   sandwich boards, ads and prints are made properly, to one standard,
   because that's where the jokes are. In a calm, clean world the words
   are the sharpest thing on screen.
7. **Brandable people and cars.** A TCA person and a TCA car are
   recognizable in silhouette, by one consistent way of simplifying the
   real thing, never by cartoon proportions. **Joe's pick (2026-11-30):
   people like the cars**: smooth forms at real adult proportions, with
   crisp creases where real things have edges. Every garment is a shell
   with a real hem that turns under (a car panel's shut line); collars,
   cuffs, plackets, pockets, zips, baffles, a cap's peak and the soles
   are their own pieces laid on (a car's trim). Skin and hair are clean
   colour and light, no cloth grain. The head is a plain smooth shape and
   the face is painted on, flat, like a car's lettering
   (`tools/make_faces.py`), with real expressions the game swaps as
   things happen (`HumanoidModel.set_expression`: neutral, smile, laugh,
   smirk, worried, angry, shocked, unimpressed). Drawn one way on
   everyone, which is the brand: dark eyes shaped by the lids, brows that
   carry the mood, the nose one painted hook, mouths as shapes. People
   mean their faces: nobody mugs at the camera (rule 3). **Our own
   silhouette** (2026-11-30): heads a touch big (5%) and hands and feet a
   touch big, chunky hands with four fingers you can count, relaxed and curled a little (closed only on what they hold), a square
   shoulder line, faces drawn bold enough to read from the street. **Lots
   of diversity** (Joe, 2026-11-30): ten bodies (men and women, older
   ones stooping a little and greying at the temples, teens, bigger
   builds, children), every skin tone, nine hair styles cut into locks
   (a mullet and a bun among them), beards, moustaches, glasses, every
   garment and uniform and the Island's work clothes (polo, hockey
   jersey, hi-vis, scrubs, a fishing slicker, work and rubber boots),
   and what people carry (a coffee, a phone, groceries, a hockey bag, a
   stroller), at most 5,000 triangles a person. Modelled as a kit in a Blender script like the
   cars (`tools/blender/people_kit.py`, docs/models.md), never a bought
   pack. (This replaces the 2026-11-29 pick of faceted, flat-shaded
   people.)
8. **Photos borrow the formats.** A shot can come out as a tourism ad, a
   real-estate listing or a Kinbook post: the format is the straight face,
   the caption the honest line (and the caption follows `docs/voice.md`).

## The palette

The colours everything is chosen from (sRGB). Paint, signs, UI, art.

| Name | Hex | For |
|---|---|---|
| Plate green | `#1f6b45` | The licence plate, road signs, the brand colour, UI headings and buttons |
| Paper | `#f2efe6` | Sign boards, brochure pages, cards, light UI |
| Ink | `#1b1d1f` | Text on paper, dark UI panels (at 85-90%) |
| Red clay | `#b5482e` | Warnings, wanted, the Island's soil, accents |
| Harbour blue | `#2c5a7a` | Water, maps, links, the police side |
| Field green | `#4f8a3a` | Money in, good news, grass |
| Sticker gold | `#f2c230` | Keys to press, the renewal sticker, one highlight per screen |
| Clapboard set | butter `#f2d27a`, sea-glass `#8cc3a0`, slate `#6e8fb5`, barn red `#8a3a2e`, cream `#f2ead2` | Houses, and the odd UI accent |

## Props and models

- **Built like the real thing, simplified one way.** Real proportions and
  the parts that make it read (a hydrant's caps, a lamp's lantern, a
  dumpster's lids); no bevel-everything toy look, no grime texture.
- **True colours.** Vertex colours are picked in sRGB and converted to
  linear before the mesh is committed (`Color.srgb_to_linear()`), or the
  prop comes out pale. Paint from the palette; steel, concrete and wood
  in plain believable tones.
- **Clean, not new.** A little wear where it tells something (a dented
  newspaper box, a faded parking sign), never dirt for its own sake.
- **Signs are made by a sign shop.** One bold face (Liberation Sans Bold,
  `PlacedSigns.SIGN_FONT`), real sign colours, a frame and proper posts
  on big boards (`PlacedSigns`). Road signs follow the real Canadian
  standards. Words follow `docs/voice.md`.
- Drawing-cost rules first (`docs/models.md`, `docs/world_art.md`).
- `PlacedProps` keeps the palette and the plain materials (iron, galvanised
  steel, concrete, stained and weathered wood, the post office's red) as
  constants; use them in a new prop. Under the warm sun and the grade a
  colour reads brighter and warmer than its swatch, so pick a little
  deeper than life. `tools/prop_studio.gd` lines every prop up on a pad
  in the game's light, for checking one before and after.
- Windbreaks and hedgerows aren't added by hand: the lidar's trees
  (`StreetProps._lidar_trees`) already stand where the real ones do,
  farm edges included.

## Buildings

The town is built from the real footprints (OSM, the lidar), so the
shapes are already Charlottetown's. A procedurally generated town looks
generic in a few ways, and these rules are against them
(`BuildingGenerator`, `building_wall.gdshader`):

- **Every wall has a job.** The front, to the street, gets the building's
  whole rhythm: shopfronts, the door, every window. A side gets what a
  real side has: a house one or two windows (and the side door that's
  actually used); a brick or painted block every other bay; a shop
  block's side is a blank party wall. A back is plain, with a few
  windows. Shop glass is only ever on the street (`_bay_plan`,
  `_wall_role`). One window pattern wallpapered round all four sides is
  the clearest sign of a generated town.
- **No blank gables.** Every house's gable end has its window (the attic,
  the top of the stairs), cased in its trim (`_gable_window`). A blank
  triangle over the street reads as a drawing of a house.
- **A working building shows its work.** A warehouse or plant has its
  overhead doors and a steel door with a light over it on the side it
  faces the street (`_shop_doors`), not blank cladding all round.
- **Real colours, the house set.** Clapboard and paint come from the
  palette's house colours by neighbourhood (`map_config.json`
  "neighbourhoods"), beige vinyl included; brick is Island brick,
  red-brown and plum, never orange.
- **Close-up detail costs nothing far off.** Window holes, trim, the
  gable windows and the split walls are near-only; past 200 m the windows
  have faded into the wall's colour, so the distant town doesn't carry
  them (`docs/world_art.md`).

- **Big boxes have a front.** A store, office or plant that isn't a chain
  with its own entry gets, on its street side (looked for across its
  parking lot): a store's or office's glass vestibule in a band of its
  colour, its name on a sign-shop board from the palette with letters
  most of the board's height, and on about half a vinyl banner with the
  honest line (`_big_box_front`, the names in `BIG_BOX_TENANTS`, words
  per `docs/voice.md`). A big footprint nobody tagged is a warehouse.
- **From far off, rows of windows and real roofs.** Past where the
  windows fade, a wall with windows keeps a dark band along each storey
  that has them (wide and level, so it doesn't crawl) and a wall without
  stays the wall (`building_wall_body.gdshaderinc`, `far`). Flat roofs
  are old tar, tar and gravel, a pale membrane or a weathered green-grey
  (`FLAT_ROOF`), and any flat roof over about 180 m² has its units and
  hatches on it, not only a store's.
- **The side and the back tell the truth.** Close up, a house has its
  heat pump on a pad with the line set up the wall (most of the Island
  has put one in) or its power meter; a brick or painted block has its
  steel back door with a step and a light, and its meter. Once a
  building each, in a bay with no window (`_wall_extras`).

## The interface

The interface is made of real Island things, played straight, the way
the logo is a licence plate: road signs, the plate, a tourism brochure,
the receipt, the ticket, the phone. Not glassy sci-fi panels and not the
other series' look.

- **Type.** Headings and big numbers in Bebas Neue (the plate's
  lettering); everything else in Liberation Sans Bold or the body face.
  Captions on loading screens and cards: Bebas or Anton. One face per job.
- **Panels are objects.** A road-sign green panel with a thin paper
  border (navigation, the map, prompts); a paper card with ink text
  (menus, results, the brochure); an ink panel at 85-90% only where the
  world must show through (the HUD over the road). Small radius (4-6 px),
  a flat 1-2 px edge, a soft drop shadow; no gradients, no glow.
- **Colour means one thing.** Plate green for navigation and the brand,
  sticker gold for the key to press and the one number that matters, red
  clay for warnings and the wanted level, field green for money in.
- **Picked and chosen never look alike.** The one the mouse or controller
  is on gets a sticker gold edge; a setting that's on turns the other way
  round (paper buttons fill green, green ones go paper). All in
  `HudStyle` (`sign_button`, `paper_card`, `sign_panel`, `panel`,
  `menu_theme`): a new screen uses those, not its own boxes.
- **On ink, two colours lift a step.** Red clay and field green are too
  dark to read as text on an ink panel, so over the world they're lifted
  (`HudStyle.WARN`, `GOOD`); on paper they're used as they are. Gold text
  never goes on paper (it doesn't read): keys there are bold ink.
- **Real things for the HUD's jobs.** The street you're on is a green
  street-name sign; the next turn is a green guide sign; a prompt is a
  sign with the key on its gold sticker; the town map is the province's
  road map (paper land, butter highway), and the minimap is a folded
  piece of it, not a round disc; the version is the plate's renewal
  sticker. The wanted level is red clay shields, never yellow stars
  (that's the other series).
- **Not the genre's template.** The round dark minimap in the corner, the
  flat rounded panel, the shapes every city game shares: before a screen
  is built, say which Island thing does that job instead (Joe,
  2026-12-31: "the title screen and menus and gui need to feel like
  ours").
- **The minimap is the road map, folded** (`Minimap`): paper card, the
  streets printed with their names, a grid in the margin, creases; north
  up as on paper, only your arrow turns; the route in highlighter, the
  waypoint circled in green pen with its name; wanted, a ticket clipped to
  the corner and the search area in dashed red pen. About the old disc's
  size (258 x 190 px at 900 high).
- **The title is the visitor guide; paused, the glovebox; the settings a
  form** (`TitleMenu`, `MenuItem`, `Glovebox`, `HudStyle.form_*`), not a
  column of buttons on a dimmed screen. The title: the live town, darker
  only down the left, the plate on the Sand Bar Visitor Guide, its
  contents the menu (the name in Bebas, dotted leaders, what it is, plain),
  the one you're on circled in the minimap's green pen. Paused: the
  glovebox open in the dash, a paper tag on each thing in it (the road map
  for Map, the registration for Character, the owner's manual for
  Settings and Controls, the phone, the keys for Quit, online the bridge
  toll stub for Leave town and a notepad for Players), the one you're on
  with the gold edge; nothing in it that isn't a button. The pages are the
  province's form: printed questions, the answers in green pen, a choice a
  box ticked in pen, a slider the pen's tick on a printed line, the row
  you're on in highlighter, a red SAVED stamp when a change is saved.
  The character creator is the same form (Form TCA-9, photo ID): each
  answer in pen between printed arrows, the colour chosen circled in pen,
  the turning preview the photo on an Island driver's licence, laid out
  as the real card (`LicenceCard`: pale green, the province ringed in
  green in both languages with its tree, the numbered fields, the North
  Cape turbines faint behind them, the small second photo, signed across
  the photo's foot: Joe's photo of a real
  licence, 2026-12-31). The registration in the glovebox is the
  province's vehicle permit (Joe's photo of one): VEHICLE PERMIT in a
  navy pill, small navy labels, the car you're in or were last in typed
  after them (its plate, year, make, model, colour, weight), the owner,
  the registrar's signature, and your driver's licence lying on it (the
  creator's card, small, your photo drawn from your look): your papers,
  as they sit in the glovebox (Joe, 2026-12-31).
  The boxes that ask are printed matter too (`ConfirmBox`, `look`): a slip
  off the form for a question, the bridge toll receipt torn off the roll
  for Quit and Leave town, a postcard to the player for the welcome.
- **The HUD's corners are printed matter too, and quiet** (Joe,
  2026-12-31: "almost too distracting"): the money is a till receipt
  stub that prints the line (FARE +$12) over the total for a few seconds
  and tears back (`HudReceipt`); the gun a paint chip in your colour,
  emptying as you shoot, its name only just after a change (`PaintChip`);
  chat small Kinbook bubbles under its blue tab, players in their paint
  colour, fading (`OnlineChat`); quick chat a cardboard sign in marker
  with a D-pad drawn by each line. Full size only when something happens.
- **The vehicle wheel is the car's own steering wheel** (`VehicleWheel`,
  Joe's pick of five mockups, 2026-12-31): an '80s two-spoke in moulded
  vinyl (tan before '93, black after and in the police cars), the maker
  on a chrome badge on the horn pad, lit from the top left whichever way
  it turns. The things to do are on label-maker tape round it; the wheel
  turns its centre stripe to the one you point at, that tape goes red,
  and what it does is written in pen underneath.
- **On foot the weapon wheel is quiet** (`WeaponWheel`, Joe, 2027-01-01:
  "it should be subtle, people will be looking at it a lot"): nothing
  behind it, the guns on label-maker tape round the middle, the one
  pointed at red, ones you don't own faded, a loonie sliding towards it,
  one line in pen underneath. Both wheels draw from `DrawnKit` (the tape,
  the tube-shaded rim, the light from the top left).
- **A shop's counter is that shop's own board** (`CounterBoard`, chosen by
  a counter's "look"; `CounterMenu` keeps the choosing, paying and keys).
  Ervin's is a gas station's letter board (`LetterBoard`): names and red
  prices slid in by hand, none quite straight, what you can't have faded,
  and only the thing you're on described, in pen on a note taped under it.
  Gerald's is a windshield with what he'll give you in yellow marker
  (`WindshieldBoard`).
  Maple Tire is the weekly flyer with your pick circled, Red Dirt Kustoms
  the shop's red tool chest, the parkades their pay machine, Delayed &
  Lost (dispatch, orders and Surplus) the clipboard out of the window.
  The Gamma is the guest registration card on the front desk, your stalls
  the parking sign with your cars on it from above, Vern a torn Tim
  Hardly's bag, Tenner his business card, and everyone with a story
  mission hands you something of their own (`SlipBoard`; which, and its
  words, are in `story_lines.gd`). No counter in the game is on the plain
  card now: a new one gets a board.
- **News is a sign under the street's** (`Hud.show_title`, mockup A,
  2027-01-01): it slides out from under the street name and back, white
  for news, gold when there's something to do about it (`act`). Nothing
  goes in the middle of the screen.
- **Records is the rink's honour board, To Do the fridge door**
  (`PhoneKit`): the town's best painted in gold and yours on masking tape
  until you beat it, then the other way round; what's next in pen under a
  potato magnet, what's done crossed out.
- **The phone's apps look like themselves, not like the phone** (`Phone`
  `look`, drawn with `PhoneKit`): the waterfront for wallpaper, each icon a
  picture of the thing (never a letter on a square); SpudDash white order
  cards on cream, each headed in the restaurant's colour; Jobs a corkboard
  with pinned slips and a poster with tear-off tabs; the Garage your real
  cars photographed from the side (`CarPhoto`, in their own paint) and the
  empty spaces painted on the floor. Sizes go through `Phone.u()`, so it's
  the same phone at every resolution.
- **Plain first, one dry line at most** (`docs/voice.md`, menus).
- **Readable at a glance** on a sunny street and on a phone-sized screen:
  outlines or a panel behind any text over the world.

## Loading screens, the title and the store page

- **The riff has to land.** The loading screens send up the big
  crime-sandbox series' own loading screens, and players must get that
  at a glance (Joe, 2026-11-29): keep its grammar (a collage of tilted,
  overlapping panels on a dark ground, the edition logo in the middle, a
  tall poster panel, big bold captions in boxes), made of our own pieces.
  Riff, don't copy: no copied art, fonts or sunset.
- **The brochure, honestly.** The collage's pieces are tourism-brochure
  material: the game's own screenshots in its own light (not inked or
  halftoned), laid out like the province's guide, with brochure headings
  in plate green and a caption that ends on the honest line.
- **Keep that series' loading-screen grammar** (Joe, 2026-11-29), so the
  riff reads at a glance: tilted, overlapping pieces on a dark ground, the
  plate as the centrepiece, a tall poster (a rack card from the visitor
  centre's stand), and big bold captions in boxes (ink on sticker gold,
  Anton). The pieces are the tourist office's: glossy prints, postcards,
  a clipping from the visitor guide, a torn-off corner of the visitor map,
  the guide lying open. Someone who's played that series should laugh at
  the layout, someone from the Island at the brochure. No copied art, no
  look-alike of its typeface. All drawn by `tools/make_branding.py`.
- **The licence plate is the logo.** "TRANS-CANADA AUTO" where the
  province goes, the edition in the middle, "PRINCE EDDIE ISLAND" along
  the bottom, the TCA sticker. Keep it everywhere the name appears.
- Under the game's own blue sky, never a synthwave sunset.

## How a style pass works

Joe doesn't repeat himself: every correction he makes becomes a rule
here, and a check in a script where one can catch it. A pass is run by
typing `/style-pass` in Claude Code (`.claude/skills/style-pass/SKILL.md`),
or by hand:

1. **Read** this file, `docs/voice.md`, and the "Fix once" table below.
2. **Check**: `python3 tools/style_lint.py` (errors fail the build; look
   at the warnings).
3. **Look**: `tools/style_tour.sh`. The same twelve town spots (two with a
   parked car and people) and the studios (every prop, the uniforms, four
   cars), then `/tmp/tca-style/compare.jpg`: what Joe last approved
   (`docs/style_refs/approved/`) on the left, now on the right. Then
   `tools/style_tour.sh --flicker`: what crawls in motion doesn't show in
   a still, so the street spots are scored on Low at 60% against the
   approved scores, and a pass that makes one crawl more fails.
4. **Fix the worst thing first**, against these rules and the drawing
   budgets (`model_budget`, `world_budget`, and `memory_budget` /
   `view_budget` for anything drawn by the hundred).
5. **Show Joe** the compare sheet. His verdict goes in "Tried with Joe";
   anything he corrects goes in "Fix once" (and into `style_lint.py` if a
   script can spot it). When he approves, `tools/style_tour.sh --approve`
   makes these the pictures the next pass is judged against.

One pass, one theme (people, cars, a neighbourhood, the interface), small
enough for Joe to judge in one look. Passes only add to this file; they
never quietly undo a rule.

## Fix once

Everything Joe has corrected, so nobody has to be told twice. "Checked
by" names what catches it automatically; the rest is for the person (or
AI) doing the pass to look for on the tour.

| Rule | Why (Joe's correction) | Checked by |
|---|---|---|
| Vertex colours converted with `srgb_to_linear()`, or on a material that reads sRGB (the car materials) | Signs and props came out washed out, dark green read as sage | `style_lint.py` (srgb) |
| No real business, brand or product in front of a player; stand-ins only | voice.md rule 6; the voice pass found Facebook, Pepsi, Burger Baron... | `style_lint.py` (real-name) |
| The town is Charlatown on signs and in the world | One name for the place, as on every sign | `style_lint.py` (charlatown) |
| One sign face (`PlacedSigns.SIGN_FONT`), one heading face (`HudStyle.heading_font()`) | Signs looked like placeholder text | `style_lint.py` (font, warning) |
| Shared materials in the world, never `StandardMaterial3D.new()` in a prop | Draw calls and memory (world_art W2) | `style_lint.py` (material, warning) |
| Never a synthwave sunset | It's the other series' look | `style_lint.py` (sunset, warning) |
| Real, not cute: no toy figures, chunky-friendly shapes, gingerbread | Rejected twice; doesn't fit the voice | the tour (people, props) |
| No whole-screen filters (inked outlines, comic) | Didn't look good; the look comes from the things | the tour |
| No grime, grain, stains or photo noise; wear only where it tells something | Mixed realism read as placeholder | the tour |
| Island trees: round, full crowns that hang low; no flat umbrellas on bare poles | Read as an African savanna | the tour (farm edge, Belvedere) |
| Potato fields read green over red from the road | Bare red read as desert | the tour (farm edge) |
| The Experimental Farm isn't potato drills, Allen Street included: rough grass and hay, its mown lawns and cattail ponds; crop rows only where a photo shows them | Joe (2026-12): "it's not a potato field in real life" | the tour (farm edge) |
| Paint a step deep and calm (barn red, not tomato); grade saturation 1.12 | Reds read loud under the warm grade | the tour (Fitzroy) |
| Roads a neutral grey, matte; no glare or glitter into the sun | Read purple, then brown, then sparkled | the tour (Belvedere, University) |
| Every house has windows and a door | Bungalows and strips had blank walls | the tour (Allen, Belvedere) |
| Street-name signs fit their names | "Jordan Crescent" ran off the blade | the tour (Allen) |
| Lettering is the hero: signs made by a sign shop (frame, posts, real colours) | Boards looked like plain panels | the tour, the studios |
| Loading screens keep the other series' collage grammar so the riff lands | "People should get the jokes" | look at `branding/loading/` |
| People like the cars: smooth forms, crisp hems and seams, trim laid on, clean skin, painted expressive faces, real adult proportions, everyone included, built ourselves | Joe's pick (2026-11-30, replacing faceted); stock packs don't fit | `tools/people_studio.gd` (a crowd, every body, faces) |
| Cars match the Civique, the Bucko and the Halfton (the reference cars) | Joe: those two are close to the style he wants | the studios (cars: Civique and Bucko beside the rest) |
| Cars: the A and B pillars stay, body colour and wide enough to read against dark glass | Pillars vanished into the glass (Civique); the Halfton's door glass ran up to the windscreen ("need a small A pillar") | the studios (cars) |
| Cars: windscreens are one smooth pane (no S-bends) set in a dark surround; a boxy truck's is flat, upright and square | "Wavy" A pillar on the Civique; the Bucko's looked like the Civic's; chrome surround too bright | the studios (cars) |
| Cars: wheel arches are round to their full circle, the fender flaring out round them, never sucked in or stepped | Civique arches looked pushed in, then flat-topped; the Bucko's "nice and round" | the studios (cars) |
| Cars: lamps lie on the body in one layer under a clear lens; nothing pokes through the bonnet or flickers | Headlamps clipped the hood and flickered | the studios (cars) |
| Cars: side trims and pinstripes stay on the side, below the fender's top, never onto the bonnet | The Bucko's pinstripe climbed onto the hood | the studios (cars) |
| Cars: mirrors face back down the side, glass to the rear | The Bucko's mirrors looked pointed in | the studios (cars) |
| Wheels: solid tyres (every face turned out, no see-through tread), real tread and sidewall, a rim with depth; lettering reads the right way on both sides | "I can see through the tire treads"; "make the wheels and tires look good" | the studios (wheel view) |
| Cars: true to the reference's proportions (roof height, windscreen rake) | The Bucko's roof a touch high | the studios beside Joe's photo |
| Cars: smooth panels, no dents or ripples (shapes are smooth curves through their points, not eased to a stop at each) | "The body work looks banged up" (Civique front) | the studios (front three-quarter, low) |
| Cars: every pane of glass sits in a dark surround, set into the body (side windows too: belt moulding, top strip, black ends) | The Civique's hatch glass "looks floaty"; "the side windows need a piece of trim too" | the studios (rear) |
| Nothing floats: every part laid on the body by a ray that can't miss, or left out | Wipers hung in the sky over the cars | the studios (look at the sky round the car) |
| Cars: the side glass follows the body's lines (a hatch's slope runs on into the quarter window's back edge: a slanted pillar, not a square one) | Civique: "the back of the rear window is too square"; then "back side windows are not close enough"; then Joe's drawn line (too far: "something in between"): the back edge curved, meeting the belt between the two, a wide body panel behind it into the hatch, as on the real car | the studios (side) beside Joe's photo |
| Cars: mirrors big enough, on a black sail that fills the door glass's front corner | Civique: "they need to take up more room in the corner" | the studios (window view) |
| Cars: proportions from the reference photo side-on (wheelbase, overhangs, the panel behind the door) | Civique: "if the car was shortened a bit, the rear end brought in" | the studios (side) beside Joe's photo |
| Cars: nothing inside pokes out of the body (after a reshape, the shape's cabin numbers moved to match: the interior is placed from them) | A square slab stuck out of the Civique's tail after it was shortened |  the studios (side, rear) |
| Cars: measured off Joe's side-on photo, scaled by the real wheelbase (belt line, bonnet, windscreen, door, overhangs, ride height) | Halfton: "it needs to be thicker" (the belt was 17 cm low, the box 26 cm short); then Joe drew the line: the bonnet tall and near flat, the box's rail level with the door's belt | the studios (side) beside Joe's photo |
| Cars: badges and decals clear of stripes and trim; lamps never above the body's edge | Halfton: the badge and 4X4 sat on the stripe, the tail lamp stuck up past the box | the studios (side, rear) |
| Cars: mirrors where the real car has them (a truck's on an arm from the middle of the door) | Halfton's mirror hung off the windscreen's corner | the studios (window view) |
| Cars: stripes and trim laid with enough points to stay on the paint over every curve (no breaks); the windscreen meets the bonnet | Halfton: the stripe broke over the fender; the windscreen sat up off the bonnet | the studios (close side view) |
| Models: no triangles where they can't be seen (flat lettering, one-sided hidden sheets, plain hidden surfaces; docs/models.md rule 10) | Joe: "do this for all vehicles and make it a rule when building new" | `style_lint.py` (flat-text, one-sided) |
| Faces are painted on a smooth head (flat graphic features, `tools/make_faces.py`), never sculpted noses, sockets or lips | The sculpted face "looks like it's trying to be real and it sucks" (Joe, 2026-11-30) | `tools/people_studio.gd` (face view) |
| Faces are expressive, not deadpan: a set of painted expressions in our own drawing, never a copy of a toy's printed faces | Joe: "I don't think we need to go with dead pan now that we are paint them on" | `tools/people_studio.gd -- --who=man@smile,...` |
| Cars at real size against each other (compare them side-on, one camera, before calling a car done) | "The Civic maybe too small" beside the Bucko and the Halfton: scaled up 5% | the studios (the three side by side) |
| Cars of one maker and era share one script and one front (the Bucko is the Halfton with a hardtop, `halfton_body.py --bucko`), sized from the real specs (Bronco 104.7 in wheelbase, F-150 short bed 116.8 in) | "The Ford truck we built is far better than the Bucko"; the Bucko "is basically the Ford half-ton with a cab" | the studios (the trucks side by side) |
| Hands have four fingers you can count and a thumb: relaxed and curled a little at the side, closed round only what that hand holds (a cup, a phone, a bag's handles), the other hand left relaxed; slim, the palm about as thick as the wrist, the knuckles rounding off in an arc; never two prongs, never a mitt, never swollen | The two-pronged hands holding a coffee "look scary"; then one rounded shape: "now everyone looks like they have mitts on"; then the fuller hand "look[s] swollen" (Joe, 2026-11-30) | `tools/people_studio.gd -- --who=tee --views=hand,hand2` |
| Hands on a steering wheel hold it: the rim through the fist, the back of the hand out and toward the driver, the knuckles over the front of the rim, the index finger up it; the whole hand turned to the rim (`HumanoidModel._reach_arm`), never only pointed at it and hovering beside it palm up, fingers splayed | The hands on the wheel "look strange and they grab your eye" (Joe, 2027-01-01) | `tools/car_studio.gd -- --views=seat,cabin [--steer=0.7] [--occupant=3]` |
| People walk like people, not a strut: at walking pace the hips stay up (a 3 cm drop bends a straight leg 30° at the knee), the legs nearly straight under them, short steps landing near under the body (`HumanoidModel.WALK_SPAN`), the feet barely lifting, the arms hanging with a small swing; the big dip, lift and swing are for running | The walk with planted feet "looks a bit exaggerated they have a big strut" (Joe, 2026-12-31) | `tools/action_studio.gd -- --clip=walk`, then `tools/gait_check.gd` |
| Never buy stock characters or cars as they are | Not ours, not brandable, too heavy | — |
| Graphics memory and draw calls never go up for a look; trade detail where it doesn't show (two exceptions Joe made: SMAA on Low, about 14 MB at 1080p, "fair" for every edge calmed, Nov 2026; drivers in the traffic cars, about 4 MB on Low, so the cars going by aren't empty, approved 2026-11-30) | 512 MB laptops crash | `memory_budget.gd`, `view_budget.gd` |
| Thin lines never break into crawling dashes far off: road paint is drawn at least 1.5 pixels thick and faded toward the asphalt by as much (`MeshKit.paint_quad`, `road_paint.gdshader`); panel gaps on vehicles are drawn with `MeshKit.seam_quad` and fade into the paint under a pixel and a half (`car_seam.gdshaderinc`); shader detail finer than a pixel (the potato field's plants) goes to its average first; Low's shadows are hard-edged, never a stipple; overhead wires the same as the paint (`wire.gdshader`); car shine is filtered where the body turns faster than a pixel; window casings and sidewalk joints fade with distance; Low smooths edges with SMAA | Lot lines, car panel gaps, shadow edges and the potato fields on Low at 60% sparkled and "hurt the eyes" (2026-11-29) | `tools/flicker.py` on Low at 60% (CLAUDE.md, "Looking at a change"), before and after |
| Pattern finer than a pixel never draws hard-edged: paver joints are drawn at least a pixel wide and only as dark as the share of the pixel they cover, the pattern fading to its average once a paver is a few pixels (`paving.gdshader`, `terrain_ground.gdshader` `pavers()`); specks and stones a couple of centimetres across (crosswalk wear, asphalt aggregate) only where a pixel is under a centimetre or so, their average beyond | A "grain haze" over the squares round Province House on Low at 80%: joints that hit a pixel or missed it, laid out by the stretch into a screen door (2026-12-01) | `tools/flicker.py` on Low at 80% by the war memorial: 1.16 to 0.80, from the street 1.25 to 1.04 |
| Every mark on a map means something: no decoration that looks like a mark (no coffee ring, no doodles); paper texture only where it can't be read as a place (the folds) | The minimap mockup's coffee ring: "maybe confusing for players. they may think there is something of importance there" (2026-12-31) | the person |
| The minimap takes no more of the screen than the old disc did | The first paper-map mockup "takes to much screen space" (2026-12-31) | `minimap_check.gd` (its size) |
| Pictures for players (the website, the store pages, loading screens): no staged group of people. At most the player, the town's own pedestrians where they'd be, and maybe one other player; the style tour's "+cast" line-up is for checking, never for showing | The website's first "+cast" shots: "more than that will look like ai faked it" (2027-01-01) | the person |
| Waste carts at the end of the driveway are black (waste) or green (compost), out at most houses, never blue and no blue bags; a whole neighbourhood has the same colour out (`TownDressing._cart_week`), and a car knocks them flying without stopping (Breakaway "black_cart", "green_cart") | Joe (2026-11-30): PEI bins are black or green and always out; pickup alternates, so neighbourhoods of all-black or all-green show the weeks changing | `tools/breakaway_check.gd`; the tour |
| A warning on the HUD says what to do with the thing in hand (▲ and the gear to change to), never a phrase to work out | "EASE UP" on the speed sign's tab "is confusing" (Joe, 2027-01-01) | `tools/rev_hud_shot.gd` |
| Every vehicle has its own licence plate, Prince Eddie Island's, kept for good on a car you own; never one per model | Joe (2027-01-01): every car of a model had the same plate, so the traffic looked copied and pasted | `tools/plate_check.gd` |
| No stat tiles on the website or the store pages: no row of boxes with a big number, a small caption and an accent stripe. A fact goes in a sentence, or on something that belongs in the brochure (the contents list, a caption) | The website's "Every street / 63,000 trees / 16 in town" row: "this screams AI" (2027-01-02) | the person |
| Clothes hang off the body, not painted on: trouser legs straight from the knee with room through the thigh (`leg_ease`, `minr` in `BOTTOMS`), tees and sleeves with ease; only leggings and uniforms' fitted cuts hug | "Make the pants and things not look so tight" (2027-01-02) | `tools/people_studio.gd -- --lineup=tops` |

## Tried with Joe

| Landed | Why |
|---|---|
| The warm afternoon light and colour grade | The straight face; it made the town feel like a place |
| Calmer, cleaner textures (the "Painted Island" pass: no grain or grime, lit edges, broad colour drift) | One standard for the town, the cars and the people |
| Faceted, flat-shaded people at real proportions (reference: a stock ultra-low-poly pack) | Sharp, grown-up, not cartoonish; cheap for crowds. Built ourselves, everyone included |
| Painted expressive faces on the Blender pair (eight expressions, him and her, `tools/make_faces.py`) | Joe (2026-11-30): "This is good, I think this will help our branding and our own style" |
| **Approved (2026-11-29, 0.1.155): the Civique hatch and the Fjord Bucko**, the only cars Joe has approved ("getting close to the style I want", then "I approve the civic and the bronco") | **The reference cars**: every other car is brought to their level and language (real silhouette, crisp panels and shut lines, lamps laid on the body, proper arches and wheels), within the car budget |

| The buildings pass (2026-12-01, 9174a55): street fronts keep the whole window rhythm, sides and backs only what a real one has, shop glass only to the street, a window in every gable | Joe: "That looks good"; the generated-town wallpaper look was the buildings' weakest point |
| The rest of the buildings list (2026-12-01, 985cdc2): big boxes with a front, a name and a banner; rows of windows and four roof finishes far off; heat pumps, meters and back doors round the side | Joe: "approve them all" |
| The Fjord Halfton 150 (1987-91 regular-cab short-bed 4x4, sharing the Bucko's front), approved 2026-11-29 as in 0.1.161 | The third reference car: measured off Joe's photos, his drawn lines followed |
| The title as the Sand Bar Visitor Guide, the pause menu as the glovebox, Settings as the province's form (mockups, 2026-12-31) | Joe: "Build both"; the stack of green buttons on a dimmed screen looked like every AI-made game |
| The minimap as a folded piece of the road map, highlighter route, ticket clipped on while wanted (mockup, 2026-12-31) | Joe: "i really like it"; the round disc made it look like every other city game |
| The vehicle wheel as the car's own steering wheel, tan vinyl, the maker's badge, label-maker tape (fifth mockup, 2026-12-31) | Joe: "this wheel I like", build it with depth and detail; the dark see-through pie was the last generic piece |
| The speedometer as a white speed sign that says DOING 52, the gear on a tab under it (`SpeedSign`, mockup B, 2027-01-01) | "I like this... it does look like a PEI speed sign" |
| Crane drop-offs marked with a blue tarp held down with bricks (`DropTarp`, mockup 3, 2027-01-01) | The most Island of the three, in place of a glowing ring; a load counts anywhere on it, corners included, since a square shouldn't be scored as a circle |
| The quiet weapon wheel: tapes round the middle, a loonie sliding to the pick (mockup O, 2027-01-01) | Joe: "Build O" |
| The quiet HUD: money a receipt stub, the gun a paint chip, chat small Kinbook bubbles, quick chat a cardboard sign (third mockup, 2026-12-31) | Joe: "Build it"; the dark see-through panels and "$0" looked like every AI-made city game |
| Shops with their own boards (Ervin's letter board, Gerald's windshield) and a phone whose apps look like themselves (drawn icons, SpudDash, the Jobs corkboard, the Garage), mockups, 2027-01-01 (`docs/style_refs/ideas/`) | Joe: "Build them all"; one dark card and letters on squares were the same generic look as the old menus |
| The last four counters (flyer, tool chest, pay machine, clipboard), Records as the honour board and To Do as the fridge door, licence plates of their own (mockups, 2027-01-01) | Joe: "build them all" |
| News on a second sign under the street name (mockup A of three, 2027-01-01) | Joe: "street name sign for titles"; over a roadwork message board (louder) and masking tape (slower to read) |
| The Gamma's registration card, the parking sign for your stalls, Vern's Tim Hardly's bag, Tenner's business card, and a slip of their own from each of the story's people (mockups, 2027-01-01) | Joe: "build them all" |
| The people pass (2027-01-02, 7b1dc71): painted eyes opened, the top lid arched over the eye, a white glint in each; the cloth's fine weave taken out (it crinkled every shirt and toque like a towel), folds hanging long down the body; the rim light nearly off skin (arms and necks glowed like wax) | Joe: "Approve"; the faces looked half asleep and the clothes like terry cloth |
| The hair pass (2027-01-02, 76dcee4): the crown covered (the scalp showed through the crop, ponytail and long hair), 24 points round bare hair, a parted fringe in place of a straight band, the bald fringe round the back only | Joe: "Approve"; the straight band and the flat facets read as a helmet |
| The bob and long hair (2027-01-02, 9e6de9a): the bob full over the ears and curving under, a fringe swept across; long hair layered, a lock to the jaw by the face and the rest behind the shoulders; the ends soft locks a hand wide, turned under thick | Joe: "Approve bob and long"; the bob was a helmet, long hair came to a point in front of each shoulder, the ends a sawtooth |
| The clothing pass (2027-01-02, a37d950): tee prints on shirt colours they read on (apart in colour and in lightness from their ink), badges keeping their own inks, prints worn in broad soft fades, the TCA shield; jeans topstitched in gold, faded out finer than a pixel | Joe: "Approve and push to main"; red prints vanished on red and black shirts, the wash was speckle |
| The fit (2027-01-02, da28369 and bb87ed0): trouser legs with room through the thigh, hanging straight from the knee; tees and sleeves off the body; the crotch full and low, the legs meeting in a short seam | Joe: "Approve the fit"; "make the pants and things not look so tight", then "still too tight around crotch": the seat set back between the thighs read as a dark V |
| Didn't land | Lesson |
|---|---|
| Plastic toy figures for people | Cute and borrowed; we want our own, grounded |
| A whole-screen inked outline / comic filter | Didn't look good; the look has to come from the things themselves |
| Blurring the existing photo-style textures | Paving didn't change, leaves broke up: restyle at the source |
| Gingerbread trim, chunky-friendly shapes, "Greetings from" postcards | Twee: doesn't fit the voice |
| The first Bucko windscreen: raked and rounded like the Civique's | A truck's glass is flat, upright and square: each car its own shape |
| The Civique's quarter window run right back to the tail lamp (Joe's own line) | Too much glass: "something in between yours and mine", curved like the real one |
| A chrome windscreen surround on the Bucko | Too bright; dark trim round the glass |
| A sculpted face on the Blender pair (a nose, eye sockets, lips as shapes) | Trying to be real: paint the features on instead |
| Using a bought low-poly character pack | Stock isn't ours or brandable, men only, another engine's skeleton: we build the look ourselves |
| The HUD mockup at full size: a Kinbook card for chat, a whole receipt, a big paint chip (2026-12-31) | "Almost too distracting, takes up too much screen and attention": the HUD is small at rest, full only when something happens |
| The weapon wheel as a paint can lid from Ervin's with a stir stick (built, 2027-01-01) | "Cool but doesn't make sense": Ervin's is a gas station that happens to sell weapons. The object has to belong where it's from |
| An energy drink can, then a craft beer tallboy, for the weapon wheel | Joe saved the beer (Tide's Out IPA, `docs/style_refs/ideas/`) for something else: right can, wrong place |
| A Spin 'N' Win scratch ticket for the weapon wheel | "Too much now, it should be subtle": what's opened a hundred times an hour is a few tapes and one small thing, not a whole object |
| Chat as plain lines with no card (the second, quiet mockup) | "Looks too generic now": keep it Kinbook, just small |
