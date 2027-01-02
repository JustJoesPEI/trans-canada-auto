# Trans-Canada Auto (TCA)

An open-world driving game set in real Canadian places, built in Godot 4
with GDScript. Each map is a real place: the streets, buildings, parks and
woods come from OpenStreetMap, the ground, building heights and trees from
a real lidar survey. The plan is to grow a map at a time, the way the
Trans-Canada runs province to province.

**The first map is Sand Bar: Charlatown, Prince Edward Island**, our
Charlottetown, the way GTA's cities stand in for real ones. Signs and the
title screen say Charlatown; on the Island everyone just calls it town.
Right now it's a prototype that feels good to move around in, not a full game.

Website: https://playtca.ca (`site/`, `docs/website.md`)

**Status: all of Charlottetown inside the bypass is playable** (Riverside Drive,
the Arterial Highway, Upton Road and Capital Drive round the outside, the
North River and the harbour on the other sides), built and streamed in
around you as you go. It runs in Godot 4.7.2 with no errors. See "What has
been tested" below.

## Starting it

1. Install **Godot 4.7** (standard build, not .NET): https://godotengine.org/download
2. Open Godot, choose **Import**, and pick `project.godot` in this folder.
3. Press **F5** (or the play button). A loading screen stays up while
   downtown is built from the map data (a few seconds, done in small steps
   so the window, or the browser page, never stops responding), then the
   title menu comes up and the rest of the city fills in round you.

The first time you open the project Godot imports it, and you may see it
write `.godot/` and some `.uid` files. That's normal; `.godot/` is ignored
by git.

## Making a click-to-play version

The project includes an export preset for Windows. In Godot: Editor >
Manage Export Templates > Download and Install (once), then Project >
Export, pick "Windows Desktop" and Export Project. You get a single
`TransCanadaAuto.exe` (about 130 MB) with everything packed inside, including
the map data. Windows will warn the first time because the game isn't
signed: "More info", then "Run anyway".

From a command line, with the templates installed:

```sh
godot --headless --path . --export-release "Windows Desktop" export/TransCanadaAuto.exe
```

## New versions and itch.io

Every change pushed to `main` is built automatically for Windows, with
the online server for Linux, by GitHub (`.github/workflows/build.yml`); the
builds are kept on each run under the repository's **Actions** tab. Once
the itch.io key is set up, the same build goes straight to the game's
itch.io page, and the itch app updates the game on your computer by
itself. Setting up the page, the key, the text and the images:
`docs/itch-page.md`. Once the server's set up, the online server is
updated the same way: `docs/online.md`.

There's no browser version: the town is drawn with the Forward+ renderer
and built on background threads by a native library, which a browser
can't run as it is.

## Branding

The name is a send-up of a certain crime-sandbox series, and the branding
plays along in our own way. Each map is an edition, titled the way that
series titles its editions, with the edition's name as the big thing:
ours is stamped on a licence plate, green on white like the Island's, with
TRANS-CANADA AUTO where the province would go, **SAND BAR** in the middle,
a made-up province along the bottom (Prince Eddie Island) and TCA on the
renewal sticker. `logo.png` is the series name on its own, for anything
that isn't one map. The loading screens are tilted comic-book panels over
screen-printed sunsets: the game's own screenshots, inked and halftoned,
with captions like "Nobody locks their car here." While the town builds,
the first one (the same picture as the boot splash) fades to a random
other one, with a tip along the bottom and a spinner by what's being built.

The logos, the loading screens, the title art, the window icon and the
itch.io cover, banner and background are all drawn by
`tools/make_branding.py` into `branding/`, from the screenshots in
`branding/screens/`, the poster ads in `textures/ads/` and the free fonts
in `tools/fonts/` (Anton, Bebas Neue and Graduate). Change the script and
run it again to redraw them all. A new map's plate is `EDITION` and
`EDITION_LINE` at the top of it; new loading screens go in
`loading_screens()` there and in `LOADING_ART` in
`scripts/autoload/title_menu.gd`.

The game opens on a **title menu** over the live town (Play, Graphics,
Controls, Credits, Quit); Esc brings it back as a pause menu. It's in
`scripts/autoload/title_menu.gd`.

## If nothing happens when you press play

* **Nothing opens at all when you start Godot:** make sure you unzipped
  Godot first and are running the `.exe` from the unzipped folder, not from
  inside the zip. Windows may show a "Windows protected your PC" box; choose
  "More info", then "Run anyway".
* **The Project Manager opens but the project isn't listed:** click
  **Import** and pick `project.godot` inside the unzipped `trans-canada-auto`
  folder.
* **The editor is open but pressing F5 / play does nothing:** look at the
  **Output** panel along the bottom of the editor and copy what it says.
  Also check the taskbar: the game opens in its own window, which can end up
  behind the editor.
* **The game window opens but stays black or grey:** older or very basic
  graphics chips can't run Godot's default renderer. Start Godot from a
  command prompt with `--rendering-driver opengl3`, or in the editor go to
  Project > Project Settings > Rendering > Renderer and choose
  "gl_compatibility". The game works in that mode too.

## Controls

| Action | Keyboard and mouse | Xbox controller |
|---|---|---|
| Walk | W A S D or arrow keys | Left stick |
| Run | Hold Shift | Hold A |
| Aim (a paintball marker over the shoulder; you face the crosshair and strafe or back up) | Hold right mouse button | Hold LT |
| Fire | Left mouse button | RT |
| Reload | R | X |
| Weapon wheel (on foot or a passenger) | Hold Tab | Hold LB |
| Vehicle wheel (driving): phone, wipers, police lights, hitch or tow strap, straps, switch seat, map | Hold Tab | Hold LB, point with the right stick, let go |
| Look around | Mouse | Right stick |
| Camera distance | Mouse wheel, or + and - | View steps it: near, far, close in |
| Reset camera behind you | C | Click right stick |
| Camera in a car | V: driver's seat or chase view | View steps it: near, far, driver's seat |
| Menu (pause) | Esc | Menu (Start) |
| Town map, to set a waypoint | M (or Map in the menu) | D-pad down, or Share (or Map in the menu; in a working vehicle, the vehicle wheel) |
| Your phone (Jobs, SpudDash, Garage, Map) | P (or Phone in the menu) | D-pad up (or Phone in the menu; in a working vehicle, the vehicle wheel); D-pad and A to pick, B back |
| Graphics High / Low | F10 | |
| Frame rate and frame times | F3 | |
| Leave a note about this spot | N | |
| Open the folder with your notes | F9 | |
| Open the map editor (running from Godot) | F8 | |
| Get in or out of the car | E or F (at the driver's door) | Y |
| Put a car on its roof or side back on its wheels | Hold R | Hold A |
| Accelerate | W or Up | Right trigger |
| Brake, then reverse once stopped | S or Down | Left trigger |
| Steer | A D or Left Right | Left stick |
| Handbrake | Space | RB (or B, with the automatic gearbox) |
| Shift up and down (with the manual gearbox) | Shift and Ctrl | B and X (X still hitches once stopped) |
| Horn | H (except in the forklift and tow truck, or with a winch hooked on, where H works the tilt or winch) | Click left stick |
| Wipers (two sweeps clear paint off the windscreen) | Q | Vehicle wheel |
| Driver's seat to passenger seat and back (stopped) | X | Vehicle wheel (a passenger: RB) |
| Police lights, then siren, then off (in a police car) | L | Vehicle wheel |
| Couple or uncouple a trailer, hook or unhook the winch, put a tow strap on another vehicle (or take it off) | T | X (or the vehicle wheel) |
| Strap the load down, or undo the straps (in the truck, or on foot beside the deck) | B | A (or the vehicle wheel) |
| Tow truck deck down and up; forklift forks up and down | G and R (or Page Down and Page Up) | D-pad down and up |
| Winch in and out (tow truck, or a four-by-four's front winch); forklift mast back and forward | Y and H | D-pad right and left |
| Crane truck: stabiliser legs down (stopped) | G (or T) | D-pad down (or X) |
| Crane truck, legs down: swing the crane; boom up and down; boom out and in; hook up and down | A D; W S; Y H; R G | Left stick; triggers; D-pad right and left; D-pad up and down |
| Crane truck, legs down: hook the load under the hook, or let it go; fold the crane away and raise the legs | T; Space | X; RB (or B) |

Keyboard keys and mouse buttons can be changed in the menu (Controls,
then "Change keys..."), along with mouse sensitivity and inverted looking;
they're saved in `controls.cfg` beside the save. So is the driving help
(Controls, under Driving): steering help matches full lock at speed to
what the tyres can take, and traction help eases off the power when the
tail steps out. Each is full, some or off: both start full; "some" leaves
room to push the tyres past their grip and hold a slide, and off gives the
car's full lock and all its power, to catch it yourself. The gearbox is automatic or manual
(Controls, under Driving): with the manual you shift and the clutch is
done for you (`docs/feel.md`). All bindings live in `scripts/autoload/input_setup.gd`. The controller
follows the usual open-world layout: triggers to drive and to aim and
fire, Y in and out, RB (or B) handbrake, a click of the left stick for
the horn, View for the camera, D-pad up for the phone and D-pad down for
the map. Hold LB for a wheel: the weapon wheel on foot or as a passenger,
the vehicle wheel driving (everything a driver does now and then). In a
working vehicle the D-pad works its tool, and the phone and map are on
the vehicle wheel.

## Leaving notes (and sending photos)

To point something out in the town, for a fix or something new to build,
aim the middle of the screen at it and press **N**. Type the note ("this
house is yellow with a red door and a white porch", "a gazebo goes here")
and press Enter. The game pauses while you type.

The note is copied to the clipboard, so you can paste it straight into a
chat with Claude. It reads like this:

```
TCA note 3, Sand Bar (2026-11-22 14:05:12): this house is yellow with a red door
  Looking at: building OSM way 28326012 "Queen Parkade", 26 m away, at 46.235931, -63.129089 (game x -271.3, z -143.3)
  Standing: on Grafton Street at 46.235493, -63.126560 (game x -76.1, z -94.8), facing north-west (315 degrees)
```

That's enough to find the exact building or spot. Every note is also kept
in `notes.txt` in the game's own folder (press **F9** to open it; on
Windows it's `%APPDATA%\Godot\app_userdata\Trans-Canada Auto`), so you can
send them all at once. A numbered orange pin marks each note's spot in the
town and stays there next time you play. Delete `notes.txt` and
`notes.json` to clear them.

**Photos** work the same way: take them with your phone's location turned
on for the camera, and send them as they are (not screenshots of them).
Phones record where each photo was taken and usually which way they were
pointing, so each one can be matched to its building. A photo straight on
to the front of a building, in daylight, is the most useful.

The changes from notes go in `data/map_config.json` under "landmarks", by
the building's OSM id. A small entry (just a colour, say) keeps the
building's measured lidar height and roof.

A chain's store can have a landmark entry too: it keeps the world brand's
name and colours, with the entry's settings on top. The Superstore at
University and Belvedere was built this way from a photo taken from the
lot: a mansard roof (a deep skirt of shingles coming down over a covered
walk on posts), glass along the front, and its two glass A-frame entrances
("entrances" in its entry), the clothing store's at the left and the
grocery's at the right, each with its own sign.

The strip plaza beside it, to the left from the same lot, was built from
two more photos: a long low row of shops with glass all along the front,
each shop with its own facade, raised parapet and sign ("units" in its
entry). From the University Avenue end: Indago (Indigo) in a navy box,
GoodLift Fitness 24, grey filler units, Stag (Hart) in a tall red tower,
then a lower dark run under a canopy with Thrifty Bin (the real sign
couldn't be read), Imperial Commerce (CIBC) and Sherman-Wilkins Paints on
a blue board, and Coastline in a tan unit at the far end.

The Burger King (Burger Premier) at the University Avenue corner of the same
lot came from photos from the lot and through its drive-thru: a low beige
stucco box on a base course of brown brick ("base_colour"), a thin red
stripe along the top of the parapet ("cap_colour"), and the brown entrance
tower at the south-east corner with the name on it. The drive-thru's
clearance bar, menu boards and order post are props in `data/edits.json`,
along with the plaza's tall sign by the University Avenue entrance listing
its shops.

The oil tanks across Riverside Drive from the Grafton Street Tim Hortons
were done the same way, from a photo from the drive-thru: white steel
tanks (style "tank") with stairs spiralling up their sides and a railing
round the top, one with a dome and the oil company's name (Ervin's)
between a red chevron and a blue one. Map data converted from now on
keeps OSM's man_made tag, so any building mapped as a storage tank
becomes one by itself.

The Take 5 on University Avenue (our Take 400) was built for Pro Oil Change,
Valvoline's oil change chain here before Take 5 bought it, and it's built
the way Pro Oil built them everywhere: a low flat-roofed box with three
drive-through bays (a glass overhead door at each end of every bay, down
both long sides), an office window, a red band round the top, and a round
tower like a 20 ft oil drum standing out of one end, which is the way in
and carries the name ("barrel" and "bay_doors" in its entry). OSM maps the
drum's curve as part of the footprint and the lidar shows it standing
1.5 m over the roof, so the drum goes wherever a footprint has a round
part like that.

Princess Auto on St Dunstan Street (our Countess Auto) was built from a
photo from its lot: a big box in light grey metal panels over a grey block
base, and a tall glass entrance tower standing out of the front and up past
the roof, with the blue sign on the glass, a yellow canopy over the doors
carrying the tagline, and a blue panel on the wall to its right (an
entrance with "shape": "tower", "accent" and "band" in its entry, and
"base_colour" for the block). A second photo from beside it, looking across
the lot at the backs of Sobeys and PetSmart (our PetSpend; OSM doesn't name
that building, so its entry sets the brand), gave those two their colours
and PetSpend's blue name on its back wall ("wall_signs", which puts a name or
logo on any wall by the way it faces; Countess Auto's grey logo on its side
wall is one too). The same photo showed the Canadian Tire (Maple Tire)
beyond has a flat roof, not the gable the lidar guessed.

The city police station on Kirkwood Drive is the Charlatown Police
Services (CPS, same as the real one): a navy board with white letters
over the front, facing Kirkwood Drive.

The tank yard has a chain-link fence round it with barbed wire on top.
Fences go round any mapped area named in "fences" in
`data/map_config.json`, with gaps where streets and driveways cross.

Riverside Drive, from the Hillsborough Bridge to the Exhibition Drive
roundabout, was done from a video of the drive. It has:
- the Irving station's canopy and price sign (a landmark with "canopy" and
  "pylon")
- the blue warehouse and the grey building opposite in plain metal siding
  (style "plain")
- the Pollution Control Plant's plain brick buildings, chain-link fence and
  open tanks with railings ("area_styles", which styles everything inside
  a named area)
- twin-arm lights down the median ("median_lights")
- the green sign gantry and roundabout warning sign before the roundabout
  ("sign_gantries")
- wooden power poles and wires along the southbound side
  ("highway_power_lines")
- a bank of armour stone under the tank-yard fence ("riprap" on the fence)

University Avenue, south from the Superstore at Belvedere Avenue to
Euston Street, was done from photos of the drive.
It has:
- the commercial strip's pole signs out by the road on the right, in our
  own names and the real ones' colours: the plaza's tall tenant pylon
  (Giant Lynx, Loonierama and nine more), the bagel drive-thru, Cluckers
  with its reader board, Tim Hardly's, MacDougall's with the Canadian and
  Island flags by its driveway, Take 400 Oil Change, Carlane Mufflers, the
  Two-Week Cash strip, Offside Soccer Supply, Low Tide Tire with its reader board,
  Stoppers and food Necessities; on the left, SoBuys and Price Cart and
  the low signs on the lawns of the Mounted Police headquarters, the
  research centre and the broadcaster (placed signs in `data/edits.json`;
  a pylon takes up to 12 panels, "height1" sizing the top one)
- bus shelters, a 50 sign, the green POLICE arrow and church holiday-market
  lawn signs at the corners
- past Allen Street: Midtown Plaza's pylon, Dairy Duchess, Halvey's and
  Swiss Cottage, Dina's Pizza and Papa Moe's, the crosswalk signs at each
  side street, and the black iron fence along the old burying ground
- wooden poles and wires down both sides the whole way to Euston Street,
  even inside the downtown radius where other streets' wires are buried,
  with the heavier bundle a main road has ("street_power_lines")
- street lights on the wooden poles all the way down, downtown included,
  instead of downtown's cast-iron lamps
- the lots along it full of parked cars at lunchtime ("busy_lots": cars in
  some of the stalls within reach of the street), and a few cars along both
  curbs from Allen Street to Euston Street ("curb_parking"; that stretch is
  widened a little for them in `data/edits.json`)

The sky has a deck of high, rippled cloud with blue between
(`shaders/sky_clouds.gdshader`, the same gradient and sun as before;
coarser ripples on Low graphics). The clouds stand still, so the sky's
lighting is worked out once rather than every frame.

Where OSM draws the two halves of a divided highway closer together than
their full width, their shoulders are trimmed (never the lanes), leaving
a curbed median between them instead of a sliver of overlapping road.

## World brands

Real chains in town are replaced by made-up ones, the way the cars are
(Hanaka, Toyola, Fjord) and the way GTA does it. Each world brand keeps
the real chain's colours, so you know at a glance what it is, but has its
own name: Tim Hardly's for the coffee and donut shop ("close enough"), MacDougall's for the
burgers, SoBuys for the grocery store, and so on. Every location of a chain
changes at once, matched by the brand or name OpenStreetMap gives the
building, and new locations follow as they're mapped.

They're set in `data/map_config.json`: "brands" lists each world brand with
the real chains it replaces, its kind and its colours (`sign_colour` for
the board, `sign_text` for the letters), and "brand_kinds" gives each kind
its usual look. Grocery and big-box stores get a big sign high on the side
facing their car park (it grows with the store, about 4 m tall on a 100 m
front), a stripe of the brand's colour along the top of that wall, a dark
base, and a glass entrance vestibule under the sign, plus a second sign
facing the street. Coffee shops, burger places and gas stations get a board
over the door and a glass shopfront.

**Advertising.** A brand can list window posters ("posters"), which go up in
its shopfront windows at every location, a few per shop and a different
mix at each. Billboards are `sign=billboard` points with an `ad`, standing
by the road and angled toward drivers on their way to the shop. All the
artwork is in `textures/ads/`, drawn by `tools/make_ads.py`, and
`tools/place_billboards.py "<brand>" <ad> <ad> ...` puts a brand's
billboards up near its locations (written to `data/edits.json`, so they can
be moved or deleted in the map editor, where billboards have an "Ad" field).
Tim Hardly's has five posters ("now with bacon", toasted bagel season, the
iced capp served warm, start your day with a surprise, now hiring) and a
billboard by each of its shops outside downtown (Grafton Street, North River
Road, St Peters Road, University Avenue and the one north of them): large
coffee? medium; Someone's order is ready; "I wanted a hash brown too." "No
you didn't."; roll up the rim to see what you actually ordered; 12 Tim
Hardly's between here and Summerside, not one will get it right.
Windy's split from Tim Hardly's and now sells breakfast too: its windows
say "Burgers after 11. Not a minute before.", "Breakfast is here. It's
fine." and "We're a burger chain. You can tell.", and its billboards "We broke up with Tim Hardly's. So now we do
breakfast too. Between you and me? It's sh*t." and "Windy's is now open
for breakfast. Like Tim Hardly's, but worse. No, you can't have a burger.",
"We're a burger chain. You can tell. Everything tastes like a greasy
hamburger. But hey, we do breakfast." and "Try our new Breakfast Fries.
They're fries." (two at each Windy's, one for each way in:
`place_billboards.py --each=2`).
MacDougall's is open all night for anyone nobody else will serve ("Bars
closed? Pizza place said no? Cab's still an hour out? We'll take you. We
have to."), serves breakfast until 11 (you
got here at 11:01; watch us enjoy this), and runs the Dollar Menu (nothing
on it is a dollar; it's a figure of speech), the prize game (everyone wins a medium fry) and the
MacRib (was it ever gone? was it ever a rib?). Its windows: order at the
kiosk, then wait while we ignore you; download the app for 0% off; the
MacFlurry, available in this picture; breakfast until 11, not 11:01.
The **Sand Bar Tourism Board** has billboards too, in the loading screens'
comic look (a panel of the town, the caption on a yellow card, the plate,
"A message from the Sand Bar Tourism Board. Sorry."), each put up by what
it's about: "We have roundabouts. And roundabouts. And roundabouts. And
roundabouts." at four roundabouts round the edge of town; "That smell? The
pollution control plant. It's controlling it as fast as it can." both ways
into the Pollution Control Plant;
"That smoke? That's your recycling. We tried." by the district heating
plant; "Drive safe. The nurse is your cousin." both ways into the QEH;
"Speed limit 50. Or thereabouts." by UPEI; "Everyone here knows your
mother. Drive accordingly." by the Eastlink Centre; "Nobody locks their
car here. Just saying." by Bunbury Mall; and "Island time is not a speed."
by Victoria Park. Twelve more stand along the main roads round town, spread
as far from the other boards as they'll go, with the jokes that aren't
about one place: "Come from away? We can tell. You signal.", "Four
seasons: almost winter, winter, still winter, road work.", "Lobster used to
be prison food. Now it's forty bucks.", "The red dirt doesn't wash out.
We've tried.", "Your aunt saw that. Everyone will know by supper.",
"Potatoes. We have them. Don't ask how many." and "The bridge is 13 km. The
gossip is faster." They're drawn by `tools/make_branding.py` (`TOURISM`
there) and put up with `tools/place_billboards.py --tourism`
(`TOURISM_BOARDS` there says which board goes by which place).

**Billboards take turns.** Every ad billboard changes to its next ad every
10 seconds, neighbours out of step: a brand's board goes round all of that
brand's billboards (every ad named like it up to `_bb_`), and a tourism
board round the list in its `ads` tag (`a|b|c`): a place's own joke every
other turn with the general ones between, and the round-town boards through
all the general ones. A board with neither shows its one ad
(`scripts/world/ads.gd`, `ad_rotator.gd`).

**Gas station canopies** are drawn wherever OSM maps one (as a roof over
the pumps): about 5 m up on a row of posts, with a deep fascia in the
brand's colours and its name on both long sides, and a pump island with a
pump each side at every post, and a price sign out by the road. You can
drive under it; the posts and pumps are solid. Where OSM puts the brand on
the store but maps the canopy as a plain roof (like the Esso at St Peters
Road and Brackley Point Road), the canopy takes the brand of the gas
station store beside it. Other roofs mapped on their own (carports,
shelters) get a thin roof on corner posts.

**Car dealers** get a tall glass showroom standing out from the front, a
portal in the make's colour with its name over the showroom door, service
bay doors under a SERVICE board, a tall sign by the road, and about 18 cars
for sale lined up facing the street nearest the showroom, from the brand's
"stock". Each make's dealers sell only that make's cars (Fjord dealers
carry mostly Halftons, Hanaka dealers Civiques); the one exception is
Hillside on St Peters Road, which sells General Motives' cars beside
Chevalet's, the way the real one sells GMC and Buick under the same roof.
Where the lot isn't mapped, the cars go on the ground between the showroom
and the street. Dealers show only the make, never the local dealership's
name. A landmark can set the make with "brand" when OSM names the
dealership instead (the Ford and Chevrolet dealers on St Peters Road,
Charlottetown Toyota, Capital Honda, and Reliable Motors on John Yeo
Drive, our Dodge dealer). A landmark's "used_lot" makes the back of its
lot a used lot: "new" cars nearest the showroom, then beaters from its
"stock" in tired colours (Reliable Motors). To rename a brand,
change its name in "brands". Only chains with a building of their own are
drawn this way; ones mapped as a single point inside a mall don't have a
building to put the sign on.

| World brand | Kind | Stands in for |
|---|---|---|
| Tim Hardly's | coffee | Tim Hortons |
| Wren's Donuts | coffee | Robin's Donuts |
| Sixbucks | coffee | Starbucks |
| MacDougall's | burgers | McDonald's |
| Burger Premier | burgers | Burger King |
| Windy's | burgers | Wendy's |
| Eh&W Burger Bar | burgers | A&W |
| Cluckers | burgers | KFC |
| SubPar | burgers | Subway |
| Maisie Brown's | (gone) | Mary Brown's, named on the Visitor Centre only |
| Flare Pizza | (gone) | Blaze Pizza, named on the Visitor Centre only |
| Dairy Duchess | burgers | Dairy Queen |
| Bangor Pizza | pizza | Boston Pizza |
| Wyoming's | pizza | Montana's |
| SoBuys | grocery | Sobeys |
| Maritime Megastore | grocery | Atlantic Superstore, Real Canadian Superstore |
| Food Island | grocery | Foodland |
| Wants | gas | Needs |
| Shamrock Farm | gas | Clover Farm |
| Ervin's | gas | Irving |
| Exo | gas | Esso |
| Petro-North | gas | Petro-Canada |
| Ultrasea | gas | Ultramar |
| Clam | gas | Shell |
| Square Q | gas | Circle K |
| BuyMart | big box | Walmart |
| Maple Tire | big box | Canadian Tire |
| The House Depot | big box | The Home Depot |
| Hearth Hardware | store | Home Hardware |
| Staplers | store | Staples |
| Chasm | store | Gap |
| Reelplex | cinema | Cineplex |
| Stoppers Drug Mart | pharmacy | Shoppers Drug Mart |
| PharmaChance | pharmacy | PharmaChoice |
| Royal Island Bank | bank | RBC |
| Fundy Bank | bank | Scotiabank |
| Dominion Trust | bank | TD |
| Imperial Commerce | bank | CIBC |
| Quality Stay | hotel | Quality Inn |
| Comfy Inn | hotel | Comfort Inn |
| Make-Do Lodge | hotel | Econo Lodge |
| Hamlet Inn | hotel | Hampton |
| Hanaka | car dealer | Honda |
| Toyola | car dealer | Toyota |
| Dodgy | car dealer | Dodge, Chrysler |
| Nissun | car dealer | Nissan |
| Hyunsung | car dealer | Hyundai |
| Kayo | car dealer | Kia |
| Suburoo | car dealer | Subaru |
| General Motives | car dealer | General Motors |
| Fjord | car dealer | Ford, Lincoln |
| Chevalet | car dealer | Chevrolet |
| Take 400 | store | Take 5 |
| Countess Auto | big box | Princess Auto |
| PetSpend | big box | PetSmart |

## Graphics setting

There are two graphics levels, **High** (the default) and **Low**. Press
**F10** in the game to switch; a note in the corner says which one you're
on, and the choice is remembered next time. Low is for older or basic
graphics chips:

| | High | Low |
|---|---|---|
| Soft shadows that sharpen near the object | yes | plain soft-edged shadows, out to 90 m instead of 160 m |
| Shading in corners and under ledges (SSAO) | yes | no |
| Light bouncing off walls and the street (SSIL) | yes | no |
| Glow round lamp glass | yes | no |
| Fine relief on brick, slabs and boards, and depth in the windows | yes | flat (same colours) |
| Trees swaying | yes | no |
| Full detail round you (curbs, lamps, signs, everything solid) | 330 m | 230 m |
| How far the simpler distant town reaches | 1 km | 750 m |

The town looks the same at a glance either way. To start on Low, run the
game with `-- --graphics=low`. When the game runs on the Compatibility
(OpenGL) renderer it starts on Low unless you've picked High with F10.
The setting lives in `scripts/autoload/graphics.gd`.

**Automatic resolution** (on both levels): the game measures how long the
graphics card takes for each frame, and while it takes longer than the
screen allows (or than 60 fps, on a faster screen) it draws the town at a
lower resolution, in steps down to 60%, scaled back up with AMD FSR, which
sharpens as it goes; menus and text stay sharp. When there's room again it
steps back up. A modest graphics card keeps the High look at a steady frame
rate; a fast one stays at 100%. Start the game with `-- --no-auto-res` to
keep full resolution whatever happens.

**F3** shows the frame rate in the top corner: frames per second, the
average and worst frame time over the last second, how many frames came
late (slower than 1.5 times the screen's refresh, so the screen showed the
one before twice, which looks like a judder), the screen's refresh rate,
the graphics card's time per frame and the resolution it's drawing at,
and the draw calls and triangles drawn. If the picture shudders while
"late frames" is climbing, the graphics card is falling behind (try F10);
if it shudders with no late frames, it's the motion itself.

**Sound** has its own button in the menu (Esc): it steps the volume
through 100%, 75%, 50%, 25% and Off, and the choice is remembered. It
lives in `scripts/autoload/sound.gd`.

## Driving

You start in the lot of the Trans-Canada Auto Visitor Centre, on the
corner of University Avenue and Belvedere Avenue (where the Maisie
Brown's was, then the Eh&W, then the SubPar, then the Flare Pizza), with
one car backed in against the front: a Filly, the cheapest car in town.
Anything better, you buy. Walk up to a driver's door (on the left)
and press E. The
car's name comes up as you get in, you sit inside, visible through the
glass, and the camera drops to a lower chase view that swings in behind
the car. Press V for the **driver's seat** view instead: you look out over
the hood from where the driver's head is, with your own arms on the wheel,
and the mouse or right stick turns your head (it eases back to the road
when you let go). The game remembers which view you like for the next car.
Slow below about 8 km/h and press E again to step out.

**How the cars look.** They're built to read like good die-cast models on
the diorama of the town, all from code in `car_builder.gd`: a lofted body
with panel gaps, tinted glass you can see into, and a full interior (dash
with gauges, radio and vents, bucket seats, door cards with armrests,
console and gear lever, headliner, sun visors and mirror). The steering
wheel turns with the front wheels, and the driver's hands stay on its rim
and feet on the pedals (reaching for them with simple two-bone IK in
`humanoid_model.gd`), so nothing passes through the wheel or the dash.
Outside there are lamp units with chrome reflectors under clear lenses,
grilles, wrap-round bumpers, plates with real characters, badges, mirrors
with glass, wipers, aerials, fuel doors and exhausts. Each model has its
own wheels: polished five-spoke mags on raised-white-letter tyres for the
Pony, ten-spoke alloys for the Civique, six-hole steel wheels on chunky
all-terrains for the Halfton, all with real spokes, lug nuts, a centre cap
and a brake disc and caliper behind (the caliper steers with the wheel but
doesn't spin). Parked cars use the same builder with less detail.
`tools/car_studio.gd` photographs every car from set angles on a plain pad,
for checking them without loading the town.

The brands are made up, the way GTA spoofs real cars:

| Car | What it is | How it drives |
|---|---|---|
| **Fjord Pony GT** | Two-door coupe, rear-wheel drive, big V8, six speeds | Light and punchy. Floor it in a corner and the tail steps out; catch it with opposite lock. |
| **Hanaka Civique** | Four-door sedan, front-wheel drive, small four, five speeds | The sensible one. Too much throttle in a corner just pushes it wide. |
| **Fjord Halfton 150** | Pickup truck, rear-wheel drive, lazy V8, five speeds | Heavy, tall and soft. Leans hard, stops long, and the light back end can come round. |
| **Dodgy Jaunt** | Mid-size crossover, all-wheel drive, V6, six speeds | Our Dodge Journey. Steady and grippy, not quick, a bit tall in the corners. |
| **Dodgy Rammer 1500** | Crew cab pickup, four-wheel drive, Hemi V8, eight speeds | Our Ram 1500. Big and heavy but properly quick in a straight line. |

Each make also has cars you'll only find on its own dealers' lots, from
the 80s to now:

| Make (dealer) | Car | What it nods to |
|---|---|---|
| Hanaka (Capital Honda) | **Interlude** | 1988-91 Prelude: low coupe, pop-up lamps, revvy four |
| | **CR-Eh** | CR-V: compact crossover, all-wheel drive |
| Toyola (Charlottetown Toyota, Long's) | **Corollary** | Corolla: plain sedan on hubcaps |
| | **Pious** | 2004-09 Prius: hybrid wedge, cut-off tail, electric shove off the line |
| | **Haulux** | 1984-88 Hilux: small square 4x4 pickup |
| Dodgy (Reliable Motors) | **Grand Caravel** | 1996-2007 Grand Caravan: minivan with a sliding door |
| | **Charlatan SRT** | Charger: big rear-drive sedan, supercharged V8 |
| Fjord | **Crown Vista** | Crown Victoria: floaty V8 sedan, ex-cop car |
| | **Bucko** | Bronco: boxy two-door 4x4, round lamps, spare on the back |
| Chevalet (Hillside) | **Cavalcade** | 1995-2005 Cavalier coupe: the cheap first car, wing and all |
| | **Camarillo IROQ** | 1980s Camaro IROC-Z: T-tops, glass hatch, V8 |
| General Motives (Hillside) | **Yukoner** | Yukon: huge three-row SUV, chrome grille |
| | **Roadmeister Estate** | 1991-96 Roadmaster wagon: fake wood down the sides |
| Nissun | **Rouge** | Rogue: everyday crossover |
| | **Sylph 240** | 1989-94 240SX: light rear-drive coupe that loves to drift |
| Hyunsung | **Filly** | 1984-87 Pony: tiny boxy hatch |
| | **Ironiq 5** | Ioniq 5: electric hatch with pixel lamps, silent and quick |
| Kayo | **Sole** | Soul: boxy upright hatch |
| | **Gadfly GT** | Stinger GT: twin-turbo fastback |
| Suburoo | **Hinterland** | Outback: lifted wagon with plastic cladding |
| | **Imprezzo WRZ** | 2004-07 WRX STI: rally blue, gold wheels, big wing |

Each has its own engine, synthesized by `tools/make_car_sounds.py` from
the real thing's layout: the Imprezzo's and Hinterland's flat fours burble
through unequal-length headers, the Charlatan's supercharger whines over its
Hemi, the Bucko and Gadfly whistle on boost, the Crown Vista, Yukoner,
Roadmeister and Camarillo each have their own V8's firing order and pipes,
and the Ironiq makes no engine noise at all: just its motors' hum, the
inverter's whine and the gears.

The Jaunt is built to read as a 2011-2020 Journey: slab sides under a high
belt line with a short band of glass, dark tinted glass behind the front
doors, roof rails, a short hood and raked windshield, a wide grille split
in four by a cross between the lamps, and one "racetrack" tail lamp right
across the back with a red ring of light round its edge ("grille",
"roof_rails", "privacy_glass" and tails "racetrack" in its shape).

**Police cars.** The Charlatown Police Services drive Jaunts and Rammers,
the way the real service runs Dodge Journeys and some Rams. Five of them
are parked nose-in along the station's wall on Kirkwood Drive ("fleet_cars"
in `data/map_config.json`), and you can take any of them. A livery
(`CarModels.LIVERIES`, "cps") goes over any model: white with a navy
band and a red pinstripe down the sides, POLICE on the doors and across
the back, CHARLATOWN behind it, the unit number on the plate, the rear
quarter and big on the roof, black steel wheels, a push bar, a spotlight
on the driver's A-pillar, and a red and blue light bar with two more
lights in the grille (`scripts/vehicles/police_gear.gd`). Press L in the
driver's seat for the lights, again for the siren too, and again for off.
The lights flash in quick double pulses and throw red and blue on
everything round the car. The real service's cars are white and blue; the
exact stripes are a guess until there's a photo.

**How the physics works.** Each car is a real physical body with its
weight where the engine and seats put it, sitting on four wheels:

* Each wheel has a **spring and damper**. The body dives under braking,
  squats under power and leans in corners because the springs really
  compress; it rocks over curbs and bumps, goes light over a crest and can
  leave the ground over a big enough one, and lands on its springs.
* Each **tyre** grips in proportion to the weight pressing it down, so
  weight moving between the wheels is what makes a car push wide, turn in
  or slide. A tyre only has so much grip to share between pulling and
  turning: spin the rear tyres of a rear-drive car in a corner and the tail
  comes out.
* The **engine** has a torque curve and drives through a **gearbox** with
  an automatic shift. Top speed isn't a set limit: it's where the engine's
  pull meets the air and the gearing runs out.
* Hitting things is real too: cars bounce off walls and each other, and a
  parked car with its brakes on is hard to shove.

Measured on a flat test pad with scripted inputs (`tools/car_test.gd`):

| | Pony GT | Civique | Halfton 150 |
|---|---|---|---|
| 0 to 100 km/h | 5.3 s | 9.9 s | 6.8 s |
| Top speed | 245 km/h | 170 km/h | 180 km/h |
| Braking, 100 to 0 | 42.5 m | 47.3 m | 53.1 m |
| Lean in a hard turn at 60 km/h | 1.3 degrees | 2.1 degrees | 4.4 degrees |
| Handbrake turn from 50 km/h | swings round 124 degrees | 182 degrees | 158 degrees |
| Off a 0.7 m ramp at 90 km/h | 0.8 s in the air | 0.9 s | 0.9 s |

The Dodgy Jaunt does 0 to 100 in 7.7 s (191 km/h flat out, 52.6 m to stop
from 100, 3.0 degrees of lean) and the Rammer 1500 in 6.7 s (198 km/h,
53.1 m, 3.8 degrees).

**What you see and feel.** The brake lights come on when you brake and
the reversing lights in reverse, on every car, truck and the forklift; a
trailer's brake lights follow its tractor's. (Each model's red and white
tail lenses are noted as it's built and get a thin glowing overlay, built
once per model and shown or hidden: `LampGlow`.) Every vehicle has a horn
(H, or A on a controller): a two-tone horn on the cars, pitched lower the
bigger the car, an air horn on the Hauler that comes up to pitch as the air
builds, and a buzzer on the forklift. A tyre sliding, spinning or locked
lays rubber on the road and smokes (`TyreFx`: every vehicle's marks and
smoke are two draw calls in all, and the town keeps the last few hundred
metres of marks). It follows how hard the tyre's pressed down, so ordinary
hard driving leaves nothing, while burnouts, handbrake turns and a
rear-drive car sliding its tail all leave their mark. A crash or a hard
landing jolts the camera, a big one hard, a curb barely; from the driver's
seat it jars your head a little. A police car shows a card with what L does
next and whether the lights and siren are on.

**Settings and performance parts.** Everything about how a car drives is
in `scripts/vehicles/car_models.gd`, in groups: body (weight, balance,
drag), engine (torque curve, redline), gearbox (ratios), tyres,
suspension (spring stiffness, damping, travel, anti-roll bars), brakes and
steering. `scripts/vehicles/car_parts.gd` has **performance parts** that
change those settings: sport springs, anti-roll bars, performance tyres,
intake and exhaust, an engine tune, a short final drive, big brakes and
weight reduction. There's no garage to fit them in yet; a car's `parts`
list is where they go, and `tools/car_test.gd --car=civique
--parts=engine_tune,performance_tyres` shows what they do.

### Off the pavement

The ground under each tyre matters. The map knows what every square metre
of open ground is (`scripts/world/ground_map.gd`, made with the ground
masks by `tools/make_ground_mask.py` from the OSM areas):

| Ground | Where | What it's like |
|---|---|---|
| Lawn | yards, parks, school grounds, the golf course | grips less and holds you back a little: cutting across a park works, but it's not quicker than the street |
| Rough grass | unmapped open ground, meadows, woods | a bit less grip again, a bit more drag, bumpier |
| Gravel | trails | loose, a little bumpy |
| Farm field | `landuse=farmland` (the big one in the north end, and smaller ones out past the bypass) | PEI's red mud, ploughed in rows you can feel |
| Bog | wetland along the rivers | worse than the fields |
| Sand | beaches and the golf course's bunkers | soft |

In a field, a bog or sand the tyres **sink in**. A sunk tyre is always
climbing out of its own rut, so it drags, more the deeper it is and the
smaller the wheel. **Spinning the wheels digs them deeper** (and a spinning
tyre pushes less than one that's gripping), so flooring it is the slowest
way through; feathering the throttle, or rocking back and forth, brings the
tyres up onto fresh ground. Sink past the car's ground clearance and the
underside drags in the mud too. Big wheels, all-wheel drive and a high
body get through; a low car crawls. Nothing gets stuck for good: at a
crawl the ground never holds back more than the driven wheels can push, so
the worst case is walking pace. When you're bogged the HUD says so and
suggests what to do.

You see it and hear it: ruts in the mud's colour behind every tyre (and on
grass where you spin or slide), clods flung off spinning wheels, the body
and wheels caked with mud that climbs higher the longer you're at it (and
wears off slowly back on the road), and the road's hum giving way to grass
swishing and mud squelching.

**Tow straps and winches.** Every vehicle carries a tow strap: stop within
nine metres of another vehicle and press T to hook it on, then pull away
gently (the strap stretches and tugs the stuck car out). The car on the
end has its brakes off so it rolls. T again takes it off, from either
vehicle. The big four-by-fours (the Rammer, the Haulux, the Bucko and the
Yukoner) have a winch on the front instead: T hooks it to a vehicle up to
25 m ahead, or to the nearest tree, pole, post or wall in front of you, and
Y winds it in (H pays it out), pulling the truck out on its own. It stalls
if it's pulling more than it can. The tow truck's winch is the same cable
(`scripts/vehicles/tow_line.gd`).

Measured on test pads of each ground (`tools/mud_test.gd`):

| | Lawn: 0 to 60 | Field, floored | Field, feathered | Bog, feathered |
|---|---|---|---|---|
| Civique (front drive) | 7.0 s (4.3 on the road) | 4.7 km/h | 4.9 km/h | 4.2 km/h |
| Pony GT (rear drive, low) | 6.2 s (2.8) | 3.8 km/h | 5.3 km/h | 4.4 km/h |
| Rammer (four-by-four) | 3.5 s (3.0) | 5.8 km/h | 13.7 km/h | 5.5 km/h |

A Rammer on the road straps a Civique that's dug itself 16 cm into a field
out onto the road in 10 seconds (18 kN on the strap at most); a Yukoner dug
into a bog winches itself 15 m out to a post in 30 seconds.

### Trucks, trailers and loads

There's a **truck yard** in the McQuaid's Moving and Storage lot off
Riverside Drive, set out in the drive aisles between the lot's tree
islands (`data/map_config.json` "work_yard"). It's **Delayed & Lost
Trucking**'s yard (below): its pole sign stands by Riverside Drive and
its white trucks wear the name on their doors, a spoof of Day & Ross's:
black condensed capitals stacked and tilted up, a small orange ampersand,
and slanted black and orange blocks on the signs.

| Vehicle | What it is | What it does |
|---|---|---|
| **Westerly Hauler '79** | Tractor unit, 6x4, diesel, ten-speed, governed at 105 km/h: an old square-cab long-nose with a 36 in sleeper | Parked six metres in front of a loaded trailer. Back straight under its nose and the fifth wheel locks on by itself (or press T when you're close); T again, stopped, to drop it. |
| **Fundy 48 ft Flatbed** | Spread-tandem flatbed trailer | Stands on its landing legs until it's hitched, then they fold up. Brakes when the tractor does. Two in the yard, one with three pallets aboard. |
| **Westerly Hauler '79 Rollback** | Tow truck: the Hauler's long nose on low wheels, a tilt-and-slide deck and a winch | G lowers the deck to the road as a ramp, T hooks the winch to whatever's behind, Y reels it up, B straps it down, R brings the deck back up. A broken-down Civique waits behind it. |
| **Fjord F-750 Picker** | Crane truck: a short flat deck with a knuckle-boom crane behind the cab, on stabiliser legs | Stopped, G puts the legs down; then the driving controls work the crane (steer swings it, throttle and brake raise and lower the boom, Y and H fold it out and telescope it, R and G work the hook, T hooks or lets go), and Space folds it all away. It lifts 2,500 kg close in and about 1,200 kg at its full 7 m reach. Delayed & Lost's building-supply jobs are taken at it. |
| **Hoister H50 Forklift** | Counterbalance forklift, rear-wheel steering | Slide the forks into a pallet, R to lift, Y to tilt back, and carry it to a trailer. Pallets, a crate and a bundle of lumber are lined up beside it. |

**Working them.** In a truck or the forklift a card down the left of the
screen lists its controls (keyboard or controller, whichever you last
touched), with what you're pulling and whether the load is strapped.
Backing under a trailer, the prompt counts down the distance to the jaws
and says if the trailer's nose is off to one side; it couples by itself
with a clunk, the camera pulls back to fit the trailer in, and T while
stopped drops it again. Drive off with loose pallets and you're told,
once. The forklift's prompt gives the fork height and tilt and what's on
the forks with its weight, and warns when that's over the 2,300 kg rating
or the back wheels are lifting. The tow truck's gives the deck and the
winch (STALLED when it's pulling more than it can), says to raise the deck
if you try to drive off with it down, and its winch only hooks what's
behind the deck and small enough to go on it. The hydraulics and the winch
ease in and out like a valve opening rather than a switch, so a load
isn't jolted, the forks come down a little quicker than they go up, and
the forklift's rear steering gives full lock at a crawl but less at speed,
so it carves round instead of spinning on the spot. The speedometer shows
the gear. Backing up, the chase camera stays behind you; with a trailer
on, it sits a little round toward the trailer.

**Delayed & Lost Trucking** (`scripts/economy/delayed_lost.gd`, our Day
& Ross: "We'll get there."). Walk (or drive) up to the **dispatch window**
in the yard (Jobs on the map) and press E: the card lists tows, supply
drops and freight, each with what it pays, about how long it takes, the
truck it needs and the client's line. Take one and the company lends you
the truck, parked in a free bay (the GPS shows you to it), unless you're
already in one of your own or one of the yard's; bringing it back to the
yard is the job's last stop, and if you give the job up with the truck
out, it's towed back for $150.
* **Tows**: a broken-down car at the curb (it won't start) or one parked
  half up on someone's lawn, at a real address. Deck down, winch it on,
  strap it, deck up: the pickup only counts once it's strapped on with
  the deck up. Drop it at the yard or the impound lot by the police
  station. Knocking it about on the way costs pay.
* **Freight**: the hauler and a company trailer of pallets, crates and
  lumber (or the loads on the ground beside it, to forklift on yourself,
  for more), to the Maritime Megastore, Ervin's Marine Terminal, Red
  Shores or the Seaport. Couple up, strap down, and pull up at the site:
  you're paid for the loads still on the trailer.
* **The licence ladder**: three SpudDash runs open tows, three tows open
  supply drops, three supply drops open freight (`DelayedLost.LICENCES`).
  Locked kinds show on the card with what they still need.
* **Delayed & Lost Surplus**, the booth beside dispatch, sells the retired
  fleet (a rollback, the hauler, a trailer, a forklift: "as described,
  mostly"). A truck you buy is yours for keeps, parked in a bay, and
  needs a free storage space like any car.

Trucking jobs pay about $500 to $1,500, by the pay formula of section 6
of `docs/design.md`.

**Building-supply jobs** (Delayed & Lost, docs/design.md section 6½).
Take one at the Delayed & Lost dispatch window. Each one picks up at one to three hardware stores (The
House Depot, Hearth Hardware, Countess Auto) and drops at one to three
real house numbers: lumber on the lawn, pallets in the driveway, some
set over the fence from the street. At a store the order is waiting on
the ground in the lot: park within reach, put the legs down, lift it onto
the deck, fold up and strap it. At a house an orange ring on the ground
shows where it goes; the stop's done when the right load sits in the
ring, upright and off the hook. The job panel says what to do at each
stop. A dropped or banged load costs condition, so pay (about
$500–1,500) is less.

**The crane.** The rope is a real line from the boom's tip to the top of
the load, so a load hangs, swings when you slew, and sets down under its
own weight; its pull goes into the truck through the tip. The stabiliser
pads are part of the truck's collision and lift it a couple of
centimetres off its springs, which is what stops it rolling over with a
load out to the side. The hoist stalls past what the crane is rated for
at that reach (8.5 tonne-metres, never more than 2,500 kg), as a real
crane's load-moment limiter stops it, and the prompt says to bring the
boom in.

**How the truck physics works.** The trucks use the same physics as the
cars: a real body on sprung wheels with tyres that grip by the weight on
them. What's new:

* **Any number of axles.** A tandem drive, dual tyres, steering at the
  back (the forklift), no engine (a trailer), landing legs.
* **Hitching is a real joint.** The fifth wheel holds the trailer at the
  kingpin and lets it swing and pitch but not roll, so the trailer cuts in
  on a tight turn, pushes the tractor when you brake, and can jackknife.
  The tractor feels the trailer's weight on its drive axles.
* **Loads are real bodies.** A pallet of bricks weighs 1,450 kg and sits on
  the deck by friction. Brake or corner harder than about half a g and it
  slides; too much and it goes over the side. The weight goes into the
  truck's springs, so a loaded rig squats, pulls away slower and stops
  longer.
* **Straps** hold a load where it was strapped, pulling on the truck just
  as hard the other way, and they snap in a crash (the HUD says so).
* **Wheels can stand on a vehicle.** A car winched up the rollback's deck
  rolls up it on its own tyres, and its weight goes into the tow truck.
* **Working parts move their collision.** The rollback's deck and the
  forklift's forks are part of the vehicle's body and move with it, so a
  pallet is lifted by the forks pushing up under it.

Measured on a flat test pad (`tools/truck_test.gd`):

| | Result |
|---|---|
| Tractor alone: 0 to 60 km/h, top speed, braking 60 to 0 | 8.9 s, 104 km/h, 26.1 m |
| Tractor with 14.5 t of bricks: 0 to 50 km/h, braking 70 to 0 | 12.8 s, 40.0 m |
| Lane change at 70 km/h, loaded | trailer swings 6.5 degrees, stays upright |
| Braking hard in a 60 km/h turn, empty trailer | trailer swings out up to 28 degrees |
| Rollback: deck down, then up | 6.3 s each way; the tail comes to rest 2 cm off the road |
| Rollback: winch a Civique up the deck | 9.9 s, most cable tension 4 kN |
| Rollback: winch a Civique up the deck, strap it, stop hard from 60 | car moves 1 cm on the deck |
| Forklift: forks into a pallet, lift, back up 5 m | carries the pallet the whole way |
| Forklift with its rated 2,300 kg, then 4,500 kg | steady; then it noses over onto its forks |

**How the trucks look.** Like the cars, they're detailed scale models built
from code (`truck_builder.gd`). The cabs are hollow, with real window
openings and see-through glass, and a full interior you can see from the
driver's seat: a wrap-round dash with a cluster of gauges (speedo, tach,
oil, water, air pressure, fuel, volts) and warning lights, rows of rocker
switches, a radio, vents, the yellow and red air-brake knobs, a glovebox;
air-ride seats with pleated cloth, armrests and belts; door cards with
armrests, pulls and speakers; a headliner with an overhead console and CB,
sun visors, grab handles, rubber mats, clutch, brake and throttle pedals,
and on the Hauler a tall ten-speed stick on the engine hump. Outside, the
Hauler has a chrome grille with an emblem, fender-mounted lamp pods, curved
fenders over the steer wheels, a wrap-round chrome bumper, west-coast
mirrors and hood mirrors, grab handles and steps, chrome tanks on straps
(and the DEF tank), exhaust stacks with perforated heat shields, air horns,
roof lamps and a visor, coiled air lines on a pogo stick, a greased fifth
wheel with its release handle, leaf springs and an I-beam front axle, drive
axles with air bags and shocks, quarter fenders and mud flaps. The rollback
has a tow truck's light bar, diamond-plate tool boxes, a lever bank for the
deck, a grid headboard with its own lamps and a winch with cable on the
drum. The flatbed has lengthwise hardwood boards, I-beams that deepen
behind the tractor, rub rails with stake pockets, sliding strap winches and
red-and-white reflective tape, braced landing gear with its crank, air
tanks and a striped rear bumper. The forklift has an open operator's deck
with pedals, a seat and lap belt, a display, the hydraulic levers, a
propane tank on the counterweight, work lamps, mirrors and a beacon on the
guard, and a mast of real channels with chains, sheaves, a chrome lift ram
and heeled forks.

The loads match: stringer pallets with bottom boards and nails; cartons
taped and labelled under stretch wrap with corner boards; bricks laid in
courses with steel bands; plump feed sacks cross-stacked with printed
bands; a planked crate with battens, braces and stencils; and a lumber
bundle with stickers, bands and sealed ends. `tools/car_studio.gd`
photographs the trucks too, and `tools/cargo_studio.gd` the loads.

**Drawing them cheaply.** All this detail is only drawn where it can be
seen (`docs/models.md` has the rules every model follows). Each model's
meshes are built once and shared by every copy. Interiors and small parts
are a separate mesh drawn only within 35 m and never into shadows. Wheels
swap to a simpler version past 30 m, and every mesh has automatic levels
of detail the renderer drops to when the difference is under a pixel. A
Hauler far away is about 4,000 triangles instead of 85,000.

Everything about each truck is in `scripts/vehicles/truck_models.gd`, laid
out like the cars. Loads are in `scripts/vehicles/cargo.gd`.

The driving camera has its own group on CameraRig: a little wider than on
foot (60 degrees, widening by 6 at speed), a closer, lower position, and a
fine shake at highway speed. A much wider view feels fast for a moment but
stretches the road ahead like a wide-angle lens, so the blocks look longer
than they are; the streets themselves are true to scale (University Avenue
is 5,015 m in the game and 5,024 m on the map). The driver's seat view has
its own group too.

## Sounds

The cars have sound: the engine (starter, idle, revs, coasting, the odd
pop on the overrun), the tyres squealing when they slide, spin or lock,
road roar and wind that come up with speed, a thud over curbs and
landings, and a crunch when you hit something.

**The Pony GT and the Civique are built cycle by cycle**
(`render_cycles` in `tools/make_car_sounds.py`): each loop is a whole
number of the engine's cycles with every firing and hiss repeating exactly,
so there's no join to hear; every clip starts on cylinder 1's firing and
each cylinder keeps its own quirks in every clip, so CarAudio starts a clip
in step with the one already playing and two rungs blend as one engine
(`engine.json` "aligned" and "blend_correlation"); and pulling and coasting
are different sounds, not one at two volumes. Thirteen rungs from just
under idle to just past the redline, read from the car in CarModels. The
Pony GT's starter is a real one (Bryan Gold's 1967 Corvette, from the
Sonniss #GameAudioGDC 2024 bundle, in `tools/sound_sources/`).
`tools/audit_engine_sounds.py` measures every engine folder (the ladder
against the car's revs, loop joins, loudness per rung, tone, the blend).

Until 2026-12-02 those two played loops cut from recordings
(`tools/make_recorded_engines.py`, a Corvette and an Audi Q2): road noise,
tone jumping inside each loop, and coasting only quieter than pulling.

Everything else is synthesized the older way, as is the Halfton's engine.
`tools/make_car_sounds.py` builds those sounds from a model of what makes
the noise, so they don't come out sounding like a synthesizer:

* **Engines** fire cylinder by cylinder in their real firing order, and
  each firing sends a pressure pulse into the exhaust. The pulses are
  shaped by the crank angle the exhaust valve is open, so they're long and
  thumpy at idle and short and hard at the redline. Every firing is a bit
  different (stronger, weaker, a degree early or late), the revs wander a
  little, and the gas rushing out is turbulent. Those small irregularities
  are most of what makes a real engine sound alive.
* The **V8s burble** because a cross-plane V8 fires each bank unevenly. The
  Pony GT's banks run to their own tailpipes, so you hear the lope; the
  Halfton's meet in a Y-pipe and go through a heavy muffler, so it's deep
  and smoother. The **Rammer**'s Hemi runs true duals with a lope and the
  **Jaunt**'s V6 is smooth and a little buzzy. The **Civique**'s four fires evenly and its character is
  mostly intake and valvetrain, getting raspy up top.
* The **exhaust pipes** are acoustic tubes that ring at their own pitches,
  then the muffler's chambers and the tailpipe shape the sound, with the
  ground reflection and a little air around it.
* **Tyre squeal** is a few stick-slip tones that wander and stutter; road
  roar and wind are shaped noise; knocks are a car body's ringing panels
  struck with a crunch of crumpling metal.
* The **police siren** is an electronic wail like a real one: a tone rich
  in odd harmonics sweeping 650 to 1500 Hz and back every four seconds,
  through a horn speaker's narrow band with a little distortion.
* The **trucks are diesels**. The Hauler's 15 litre inline six fires every
  120 degrees down a long single pipe, slow and deep, with the injectors'
  clatter (each firing's pressure spike ringing the block) and a turbo
  whistling on boost. Lift off above about 1,100 rpm and its **engine
  brake** barks: no fuel, and each cylinder's squeezed air cracks out down
  the stack. The rollback's 6.7 litre V8 diesel is gruffer and busier, and
  the forklift's propane four is a flat, governed drone.
* **Horns** (`horn_car`, `horn_air`, `horn_buzz` in `sounds/cars/shared/`):
  a car's two disc horns a third apart (415 and 505 Hz), each a diaphragm
  slapping its stop, so a harsh, clipped tone through the bell's
  resonance; the Hauler's three trumpets on compressed air, a brassy chord;
  a forklift's little 12 volt buzzer. `make_car_sounds.py --work` builds
  them with the working sounds.
* **Working sounds** (`WorkAudio`): a reversing alarm on the trucks and
  the forklift, the hydraulic pump whining while the forks or the deck move
  (and the engine revving up to drive it, as an operator's foot would), a
  clunk when they reach the end of their travel, the winch motor
  labouring lower as the cable takes the strain, the fifth wheel's jaws
  slamming shut on a kingpin, the Hauler's air brakes sighing as it stops
  and the big hiss of the parking brake when you get out, a ratchet
  cranking as a strap goes on, the release snapping open, and a crack and
  twang when one breaks. `make_car_sounds.py --work` rebuilds just these.

From the **driver's seat** (V) the car you're in sounds like it does from
inside: its sounds go through a `PlayerCar` bus that `Sound` muffles,
easing the treble away above about 1,400 Hz, adding a little cabin boom,
and keeping most of the wind outside the glass. Back in the chase view
it opens up again.

The engine is rendered as looping clips at a ladder of steady revs, on and
off the throttle (`sounds/cars/<car>/`). In the game, `CarAudio` plays the
two clips either side of the engine's revs, pitches them to match exactly
and blends between them, and blends on- and off-throttle by how hard
you're pressing. That's how racing games play real engine recordings, so a
recorded engine could drop in later without changing the code.

To change a sound, edit the settings at the top of `make_car_sounds.py`
(each car's firing order, pipe lengths, muffler, how lumpy the idle is)
and run it again. To hear the result without opening the game:

```sh
pip install numpy scipy
python3 tools/make_car_sounds.py                 # rebuilds the synthesized sounds (about 30 s)
python3 tools/make_recorded_engines.py           # rebuilds the recorded engines (needs raw/sounds/)
python3 tools/preview_car_sounds.py              # a short test drive per car, as MP3s
```

`tools/sound_drive.gd` records a scripted drive through the game's own
sound code, using Godot's movie mode. See the top of the file.

### The town's sounds

The town sounds like where you are (`scripts/world/world_ambience.gd`,
`WorldAmbience`). Five stereo beds play all the time, each as loud as
what's round you calls for: the **breeze**, **leaves** in the trees, the
**harbour** (a low swell, small waves slapping the shore and fizzing
back), the **town**'s hum (far traffic with the highs taken off by the
air, a car swelling past a block off, rooftop fans) and, out in the open
on an afternoon, **crickets**. What's round you comes from the ambience
map (`data/ambience.json` and `.bin`, made by `tools/make_ambience_map.py`
from the lidar heights, the trees, the ground mask and the buildings): how
much water, trees, open grass and town there is within a hundred metres
or so, on a 10 m grid.

In it, placed where they happen as 3D sounds:

* **Songbirds** sit in the trees round you, a few at a time, each in its
  own spot singing its own song every so often, more of them in the
  morning: black-capped chickadees ("fee-bee", and "chick-a-dee-dee"),
  white-throated sparrows ("oh sweet Canada Canada"), robins, song
  sparrows and goldfinches.
* **Gulls** over the water (and over downtown), **crows** high up, a
  **dog** behind the houses, a **car door** a block away, a far **horn**.
* **Church bells** ring the hour from the three nearest churches, each a
  little out of step with the others.
* The **walk signal** at a signalled junction you're near: a cuckoo while
  the walk's on north-south, a chirp east-west, the locator tock the rest
  of the time, following the lights.
* **Footsteps** (`scripts/player/footsteps.gd`) on pavement, grass, gravel
  or soft ground, by what the foot lands on (`GroundMap`), harder running.

They play on two buses of their own (`Sound`): Outdoors, with a little of
the buildings' echo, into Ambience, which is held back a little in a
vehicle and muffled from the driver's seat. Every clip is synthesized by
`tools/make_world_sounds.py`, the way the cars' are: a bell from a real
bell's partials, a bubble as a tone rising as it shrinks, a crow's caw as
a rough pulse train through a bird's formants.

```sh
python3 tools/make_world_sounds.py       # rebuilds sounds/world/ (about 15 s; --wav keeps copies to listen to)
python3 tools/make_ambience_map.py       # after the map data changes
godot --headless --path . --script res://tools/ambience_check.gd            # -- --town walks the real town too
```

## What's in the game so far

* **The whole city, from real streets.** Everything inside the bypass is
  playable: downtown, the waterfront and Victoria Park, University Avenue,
  Sherwood, Parkdale, West Royalty, East Royalty out to the Arterial
  Highway, all at their true positions and angles. You can drive the whole
  ring: up Riverside Drive from the Hillsborough Bridge junction, round the
  Arterial Highway past Malpeque Road and University Avenue to the Upton
  Road roundabout, down Upton Road to the Capital Drive roundabout, left
  onto Capital Drive and back into town by North River Road. About 11,500
  buildings and 2,000 stretches of street in all. (Great George between
  Grafton and Richmond is the pedestrian plaza by Province House, so there's
  no road there, just as in town.)
* **Roads, curbs and sidewalks** generated from the OSM centrelines, with
  the curb corners worked out at every intersection so sidewalks meet cleanly.
  Widths are set per street in `data/map_config.json` downtown and worked
  out from the road type and lane count elsewhere. Where OSM splits one
  street into several pieces the game joins them back up, so the paint and
  curbs run on unbroken; where a street gets wider or narrower it tapers
  rather than stepping out. The lidar is bumpy at the scale of a car (a
  centimetre or two of noise every couple of metres, real curbs, dips and
  ditches mixed in), so the ground under every street is **smoothed** as
  the town loads: planes are fitted to the roadway's lidar over 24 m
  patches and blended into one surface, so a street keeps its real grade
  and camber but loses the lumps, and its sidewalks and verges follow the
  roadway, so the curb stands the same height all along. Only the roadway
  is fitted from (a ditch or bank beside it doesn't drag it), the smoothing
  fades out over 4 m past the sidewalk, and a roadway beside another at a
  different level (a ramp climbing beside the highway) keeps its own
  height. The ground is then carved down a little under every street and
  sidewalk so nothing pokes through.
* **Highways**: the bypass, Riverside Drive and their ramps are built
  highway style, with paved shoulders, white edge lines, lane lines, a solid
  double yellow down the middle where they're two-way, and gravel verges
  instead of curbs and sidewalks. **Roundabouts** are built from their real
  shape. **Divided roads** (two one-way carriageways side by side, like
  University Avenue and Capital Drive) have a median curb on the inside
  instead of a sidewalk, and a narrow median is paved curb to curb rather
  than left as a sliver of grass. Roundabouts have a raised grass **island**
  with a curb. Where two roads overlap (a roundabout and the roads flaring
  into it, a ramp joining a highway) one surface is drawn on top and the
  other just under it, so there's never a hole between them; a ramp keeps
  its own width right up to where it joins. Sidewalks, paint, signs,
  signals and lights are kept off every roadway, not just their own. **Bridges** keep a straight deck from end to end
  with a concrete parapet down each side, whatever the ground does below.
  Each end of the deck sits on the top of its embankment (the lidar is bare
  earth with the bridge taken out, so a mapped bridge end usually lands part
  way down the slope), the ground round the end is filled up to meet it, and
  the deck starts flush with the street (there used to be a lip of up to
  45 cm at some ends).
  A bridge and the road under it are on different levels, so neither cuts
  the other's roadway, sidewalks or paint.
* **Centre lines** on two-way streets, lane lines on wide one-way streets,
  and **crosswalks** wherever OSM maps a marked crossing. Lane and centre
  lines stop short of each crosswalk and start again past it.
* **Buildings from their real OSM footprints.** Downtown (within about
  900 m of Great George and Richmond) they're styled like downtown
  Charlottetown: two- to four-storey Victorian brick blocks with arched
  windows, cornices and shopfronts (some with awnings), clapboard and
  cedar-shingle houses with steep gables, white trim and coloured doors, and
  sandstone public buildings. Heights and roofs are **measured from the lidar
  survey** wherever it saw the building (all but about 300 of them): the
  real height to the eaves and the ridge, whether the roof is flat, gabled or
  hipped, which way the ridge runs and how steep it is. Where the survey
  didn't see a building (built after 2020, or hidden by trees) the height
  comes from OSM's height and level tags or a good guess. Cornices are stepped, with a bracket between each window bay,
  parapets have a stone coping, and gable roofs have white fascia and barge
  boards. The walls are drawn in a shader: brick with mortar joints you can
  see the light catch, lapped clapboard, grime splashed up the bottom of the
  wall and rain streaks under the sills. Windows sit back in the wall (the
  sides of the opening show as you walk past), and each one is different
  behind the glass: a dark room, curtains, a blind part way down, or a lamp
  on. Roofs have shingle courses with streaks and a little moss; flat roofs
  are tar and gravel. Out in the rest of the city, house-sized buildings
  are clapboard and shingle houses, and big ones (the mall, schools, the
  hospital, plants and warehouses) are plain modern buildings in concrete
  and grey or beige cladding, without shopfronts.
* **Facade detail (prototype).** Within 150 m of the player (90 m on Low
  graphics), walls are built with
  real holes for the windows, doors and shop windows, with the glass set
  back 8 to 25 cm and the sides of each opening showing. Brick, sandstone,
  clapboard and cedar shingle use photographed textures (CC0, from Poly
  Haven, packed into `textures/facade/`) tinted to each building's colour.
  Windows get projecting sills (masonry) and, on Victorian brick and
  stone, real segmental-arched heads: the opening, the glass and a head of
  stone voussoirs with a keystone all follow the curve. Wooden houses get
  casings; every building stands on a fieldstone foundation; most pitched
  roofs get a brick chimney; houses facing a street usually get a front
  porch with steps, posts and railings; front doors get stone steps; colours
  are toned down to look weathered. This close-up version of a chunk's
  buildings is built on a worker thread and swapped in for the plain one as
  you approach (and back as you leave), so it costs nothing further out.
  Start the game with `-- --flat-facades`
  to see the old flat walls (and the old trees and no street clutter) for
  comparison.
* **Landmarks up close (prototype).** Churches get real pointed-arch
  window openings set deep in the wall, stepped buttresses between them,
  stone hood mouldings and a plinth; towers get louvred belfry openings and,
  under a spire, a pinnacle at each corner (St. Dunstan's, St. Paul's,
  Trinity). Province House's portico gets column bases and capitals, a
  cornice, raking cornices up the pediment and broad steps. The
  Confederation Centre is ribbed Wallace sandstone with groups of tall slot
  windows, a granite base and a heavy fascia, with the theatre's fly tower,
  Memorial Hall and the gallery clerestory rising above the main block and
  a glazed lobby on Queen Street (landmark keys `ribbed` and `massing` in
  `data/map_config.json`).
* **Fire hydrants (prototype)** at the curb every 95 m or so on ordinary
  streets, solid, drawn within 150 m (`scripts/world/street_clutter.gd`).
* **Trees (prototype).** Broadleaf crowns are built like real ones: main
  branches climbing out of the trunk and forking, with clumps of leaves
  (three crossed cards each, from a leaf atlas drawn by
  `tools/make_leaf_atlas.py`) at their ends and along their outer halves,
  so the outline is leaves, the middle is open and sky shows through.
  Spruces are whorls of drooping branch cards (texture drawn by
  `tools/make_needle_branch.py`). Trunks and branches use a photographed
  bark texture. In mapped woods two in five broadleaf trees are white
  birch (slim, chalk-white bark with dark marks and a black foot), as
  Victoria Park's woods were mostly birch before Fiona.
* **The woods** (`TownDressing._woods`). No wood is a lawn with trees on
  it: the floor is green growth over last autumn's leaves, the edge a
  thicket of undergrowth, ferns in clumps further in, and the trees Fiona
  blew down (September 2022) still lying where they fell, root plate on
  end. In Victoria Park (`map_config.json` "woods_replanting") the city's
  replanting stands along the edge, young trees staked in rings of mulch,
  and signs at the trailheads and Dead Man's Pond. The park's **boardwalk**
  is a 3 m deck of grey planks with a raised timber edge and no railing,
  over red sandstone riprap down to the harbour, as along the west
  waterfront.
* **Plot 7, the mud run** at the Experimental Farm: a 1.2 km dirt track
  with three mud holes, a log crossing, log piles, a wet red clay climb
  and big trees to winch off, timed with a record board like the street
  runs (docs/design.md 8½, "Mud runs"; laid out by
  `tools/make_mud_course.py`, driven by `tools/mud_run_check.gd`).
* **The look**: daylight with a warm, fairly low sun, soft shadows, a deep
  blue sky that fades to haze at the horizon, and a light haze over
  distance. Colours go through AgX tonemapping (so bright skies and white
  trim don't blow out), with ambient occlusion in corners and light bounced
  off walls. The aim is grounded and readable rather than photographic.
* **Landmarks**, matched to their OSM footprints by id in
  `data/map_config.json`: St. Dunstan's Basilica with its twin spires at the
  foot of Great George Street, Province House with its columned portico
  facing Grafton Street, its low hipped slate roof and chimneys,
  Confederation Centre in pale sandstone, St. Paul's and Trinity United
  churches with their towers, and City Hall's clock tower. Their colours, heights
  and towers are best estimates, not measurements, and worth checking
  against the real buildings. Those checked against Joe's photos say so
  in their `_comment`.
* **The parkades** (Queen, Pownal and Fitzroy) are built open so you can
  drive through them (`scripts/world/parkade.gd`): concrete decks a
  storey apart, a row of stalls down each side, and one long ramp up the
  middle. Drive in at the end facing the street (two ways in either side
  of the middle), go down an aisle to the far end, swing round into the
  ramp, and you come out on the next deck at the entrance end; round
  again for the next, up to the open roof. Down is the same the other
  way. Queen and Pownal have four decks counting the ground floor and the
  roof, Fitzroy five, and each has a brick stair tower at the far end.
  Pownal is set into its hill, so its ground floor is half underground at
  the top end. **The Queen Parkade has a jump on its roof:** a
  stunt ramp knocked together out of timber and plywood in the downhill
  corner at the Queen Street end, tucked in behind the wall so it can't
  be seen from the street. Come down the other aisle, swing across the end of the roof
  onto the yellow line (about 30 km/h through the turn), floor it, and it
  throws you off the corner and down Queen Street: the civique leaves at
  about 50 km/h and lands in the street 15 m out. `"roof_jump": true` (or
  `{"corner": -1, "angle": 45}`) puts one on any parkade. Each is a landmark entry with `"style": "parkade"`
  (`levels`, `entrance_street`, and `at`, a spot on it, so the spawn and
  parked cars can use it: `"parkade"`, `"level"`, `"side"` and `"stall"`
  in map_config.json "spawn" and "parked_cars").
* **Property: where your cars live** (`scripts/economy/properties.gd`).
  You can keep one car on the street; for more, buy room. **Parkade
  passes** at the pay machine on the ground floor of the Queen, Pownal
  and Fitzroy parkades (by the way in): $4,000 to $5,500 for two or three
  marked stalls (yellow, with PASS signs) on the second deck. **A suite at
  the Gamma Prince Edward**, the hotel at the bottom of Queen Street (the
  Delta's tower, with its name over the Queen Street front): $40,000 at the
  front desk on Queen Street, beside the way into its **underground
  parking**. Drive in through the opening in the hotel's Queen Street wall,
  down the ramp, and the stall level opens out under the building: a long
  row of stalls across the aisle (your four, marked SUITE, straight ahead)
  and a short row either side of the ramp
  (`scripts/world/underground_garage.gd`: a landmark's `"garage"`, built
  with the parkade's pieces into the building). Drive into your stalls and
  press E to **store** the car you're in: it's taken off the street and
  waits in its stall (shown there whenever you're near; get in and it's
  out again). Any place you own can be made **home** (the pay machine, the
  front desk or the phone): you start the game in the aisle by your first
  stall. The suite comes with home the first time and lets you **change
  clothes** (the character creator) at the front desk. Your phone's
  **Garage app** lists every car you own and where it is (on
  which street, in which parkade, or stored where), spaces used of spaces
  you have, with a waypoint to each, **Bring it round** (a valet brings it
  to the curb by you for $150, not while the police are after you) and
  **Store it** when it's at a place of yours.
* **The war memorial and flags at Province House.** Three bronze soldiers
  advancing on a granite pedestal, in front of the portico, with the
  Canadian flag on one side and the Island's on the other, rippling in
  the wind. They're placed by hand in `data/map_config.json` under
  "monuments" (`scripts/world/monuments.gd`). The flag pictures are drawn
  by `tools/make_flags.py`.
* **The city entrance at the Hillsborough Bridge.** Across the lights at
  the foot of Riverside Drive: the dark stone "Bienvenue / Pjila'si /
  Welcome — Charlatown — Birthplace of Confederation" wall on the corner
  of the bridge path, a row of tall white poles running west from it toward
  Grafton flying the city's flag, every province's and territory's and
  Canada's, a black picket fence between brick piers behind them, and on the island before the lights the black lane-use sign (two
  lefts for the bridge, a lane that ends, a right for Grafton) over a
  yellow hazard marker. From Joe's photos from the Riverside Drive lights and off the bridge;
  placed in "monuments" too. The flags are one mesh drawn from one picture
  (`textures/flags/atlas.png`, also from `tools/make_flags.py`); the signs
  are drawn by `tools/make_entrance_signs.py`.
* **Red-and-white crosswalks downtown.** Marked crosswalks within
  "red_crosswalks_m" (450 m) of the origin have red blocks between the
  white stripes, edged by a thin white line, like the real ones on Great
  George and Grafton. Further out they're plain white zebras, except at
  traffic lights, where they're two white lines across the street with a
  white stop bar before them, as at St Peters Road and Allen Street.
* **Overhead crosswalk signs.** Where a marked crosswalk crosses a main
  road (trunk, primary or secondary) away from traffic lights and outside
  downtown, a red "CROSS X WALK" board hangs over the middle of the street
  on a span wire between two galvanized posts, and each post has a white
  walking-figure sign, like the ones on Grafton by Holland College
  (`scripts/world/street_props.gd`; the sign faces are drawn by
  `tools/make_crosswalk_signs.py`).
* **Real elevation** from Natural Resources Canada's lidar survey of PEI
  (2020): the ground, streets, sidewalks, buildings and street furniture all
  follow the true slopes, from the shore up to about 50 m in the north end
  of the city; about 11 m above sea level at Queen and Grafton, 6 m at
  Prince and Sydney and 2 m at Water Street. Buildings stand
  at their uphill ground level and show a foundation on the downhill side.
  The car feels the grade (it rolls downhill and works uphill), and the
  harbour sits at sea level where the land drops below it.
* **The ground between the streets** from OSM: lawns, yards, parks and
  playing fields, parking lots and driveways, stone-paved squares, brick
  footpaths and gravel trails, farm fields of red soil in potato rows,
  wetland with standing water, sand on the beaches and the golf course's
  bunkers, the woodland floor under the woods, and Victoria Row's brick
  street, painted onto
  the terrain so they follow the slope. Commercial and industrial land is
  asphalt; ground nobody has mapped is rough grass. **Parking lots** are
  asphalt with oil stains and white stall lines: along every parking aisle
  mapped in OSM, and in rows laid out along the lot where no aisle is
  mapped.
* **Streets that look used**: weathered asphalt with darker repair patches,
  hairline cracks, polished wheel paths, oil drips down each lane and grit
  in the gutters; worn paint; concrete sidewalks laid in slabs with a
  separate curb stone, the odd gum spot, and curbs grimy from road spray.
* **Street-name signs** at each intersection, **stop signs** where OSM maps
  them, **traffic lights** (cycling, for looks only so far) at the junctions
  OSM marks as signalled, hung the Island way: a galvanized pole on each
  near corner curves out into a mast arm with horizontal heads over the
  lanes, plus a vertical head and a yellow walk signal on the pole,
  **bike lanes** with their bicycle markings where a street is tagged for
  them (St Peters Road), **trees** where OSM maps them (a forked trunk
  under a crown of leaf clusters that sways a little in the wind), black
  cast-iron **heritage lamp posts** with six-sided lanterns along downtown's
  sidewalks, and ordinary street lights on wooden poles everywhere else.
  Outside downtown, **utility poles** run down one side of town streets
  with the wires strung between them (downtown's are buried), and the
  street lights on that side carry the wires too.
* **Cars parked along the curbs**: a few on residential streets and more
  downtown, on one side of a narrow street and both sides of a wide one,
  none on the main roads through town. They're seeded by position, so the
  same cars are parked in the same spots every time, and they're solid.
  **Every tree the lidar survey saw** (about 63,000) stands where it really
  is, at its real height and spread: leafy trees, and spruce and fir where
  the canopy comes to a point. A tree leaning out over a street has its
  trunk moved back to the edge of the sidewalk.
* **The player**: a low-poly person with normal proportions (red fall jacket,
  jeans), built as one smooth skinned mesh on a small skeleton, so each
  person is a single draw call (pedestrians will use the same model with
  random looks: build, height, hair, clothes). **Clothes** come in four
  slots, each a kind and its colours (`scripts/characters/outfit.gd` lists
  them): hat (none, toque, ball cap), top (T-shirt, long-sleeve shirt,
  hoodie, flannel shirt, fall jacket, satin bomber, jean jacket with copper
  buttons and flap pockets, varsity jacket with leather sleeves, quilted
  puffer), bottoms (jeans, trousers, joggers, shorts) and shoes (sneakers,
  boots, dress shoes). Fabrics have their own look in the shader (flannel
  plaid, denim twill, puffer quilting, knit ribbing, satin and leather
  shine). Tops and caps carry **prints**: sixteen made-up Island brands and
  sayings, each designed like real merch with its own lettering, one or two
  inks and a well-washed look (Red Clay Spud Co., the Canada Gull patch, the
  Spud Kings crest, Tim Hardly's ("Close enough"), Mussel Beach Gym, Lobster Supper, "Who's
  your father?", "Free to come. Pay to leave.", The ~~Gentle~~ Rowdy
  Island, a From Away inspection stamp, the University Ave. Pothole Society,
  Mainlanders Go Home, Red Mud Racing and more). They go big on a tee or
  hoodie, as a logo on a jacket's chest, across the back, on a sleeve patch
  or a cap's front, and pale inks print dark on pale clothes.
  `tools/make_clothing_prints.py` draws them, with the free display fonts in
  `tools/fonts/`, onto
  `textures/clothing/prints.png`. They
  are built into the person's one mesh over the bare body, so nothing pokes
  through, they move with the body, and a person is still one draw call;
  `set_outfit()` changes them on the spot. **The character creator** (Character, in the
  title and pause menu) dresses the player: skin, height, build, hair style
  and colour, and every slot's kind, colours and prints (chest, back, sleeve
  patch, cap logo), with a turning preview you can drag round and set
  walking. Randomize, Reset, Cancel or Done; Done puts the look on the
  player straight away and keeps it for next time in `user://character.json`
  (`scripts/characters/player_look.gd`). Shoulders
  slope and round over into the arms, the torso tapers from chest to waist,
  the legs have a seat, knees and calves, the hands have a thumb, and hair
  stands off the head. The walk is worked out from speed rather than a
  canned clip: stride and pace match the ground speed, knees bend through
  each step, the hips drop and shift a little over the planted foot while
  the spine keeps the shoulders and head level, the shoulders turn against
  the hips with the arms, the feet land close to a line under the body, and
  a run leans forward with bent arms (and leans into turns; a walk doesn't).
  Each foot landing takes the weight: the knee gives and the hips dip a
  little. Starting tips the body forward and stopping rocks it back, on a
  bouncy spring, so a stop overshoots a touch and settles, and on a stop
  the last step carries through so the feet land together.
  Standing still, they breathe and shift their weight. A light touch on the
  stick strolls, full tilt walks, and Run runs. Controls are tight, for
  chases and paintball fights: they go the way you push straight away, with
  no turning circle, and snap round to face it in a few hundredths of a
  second. Full speed comes in about a tenth of a second, a stop in less,
  and a reversal at a run cuts straight through a stop instead of curving
  round. They step up curbs and stop against buildings, poles and trees
  without running on the spot, and slide along a wall you push into at an
  angle. The on-foot camera follows closely and only eases back behind you
  after a few seconds without camera input, so strafing past cover doesn't
  swing the view. Physics
  interpolation is on, so movement stays smooth on 120 and 144 Hz screens.
* **Camera**: a third-person camera that frames you in the lower part of
  the screen with the street ahead in view. Zooming slides it along a curve,
  from low and behind your back (close in) up to a nearly overhead view
  (zoomed out), and the mouse tilts it on top of that; pull the mouse down to
  look up at the spires. It follows on smooth springs, looks a little ahead
  of where you're going, pulls back and widens a touch when you run, and
  eases back in behind you after a moment without camera input. If a
  building would come between you and the camera, it moves in quickly and
  eases back out after; buildings and tree crowns that still block the view
  fade out of the way. All the tuning numbers (distance, angles, follow
  times, recentring) are exported variables on the Player and CameraRig
  nodes, grouped in the Inspector.
* **The edge of the play area** is an invisible wall 60 m outside the
  bypass ring, and out in the North River and the harbour along the shore,
  with road-closed barriers wherever a street crosses it (the
  Trans-Canada to Cornwall and Stratford, Malpeque Road, St. Peters Road
  and so on). Past it the city carries on as scenery.
* **HUD**: the name of the street you're on and the way you're heading, a
  card of the keys when you start (and the driving keys the first time you
  drive) that fades, your money (counting up or down, with what came in or
  went out under it), the speedometer with the gear and a bar to 120 km/h,
  the weapon and its ammo, prompts with the key in a key cap, the minimap,
  and the OpenStreetMap credit. The look (colours, panels, Bebas Neue for
  headings and numbers) is in `scripts/ui/hud_style.gd`.
* **Delayed & Lost Trucking**, the trucking company in the yard on
  Riverside Drive: tows and freight from its dispatch window in a lent
  truck, a licence ladder by jobs done, and the retired fleet for sale
  (see "Trucks, trailers and loads").
* **The town map and waypoints**: M (or Share on a controller, or Map in
  the pause menu) opens a map of the whole town, north up, with the game
  paused: the streets, the water, you, police units and the named places,
  each with an icon. It shows the places you can do something at (the
  stores, restaurants, car dealers, job boards, parking, your place, the
  police station and the car washes) and the big ones to find your way by
  (parks, ponds, marinas, the civic landmarks); the rest of the 160 or so
  (churches, schools, banks, other brands' gas stations and shops, hotels)
  are scenery, behind a **Points of interest** button that's off to start
  with. Drag to
  move and scroll to zoom (left stick and the triggers on a controller);
  the list on the right has the places nearest first, and the buttons over
  it narrow it to one kind. Click a place, a name in the list or any street
  to put the waypoint there (A at the cross in the middle on a
  controller, LB and RB jump between places); click the waypoint or right
  click to clear it (X). The way there along the streets (one-way streets
  kept to while you drive) shows on the map and the minimap in purple, a
  marker sits on the screen over the spot (at the edge, pointing, when it's
  off screen) with how far it is, and over the minimap is the
  next turn with an arrow and the street ("80 m, Turn right onto Queen
  Street"; roundabouts name the exit), then the waypoint's name and
  distance. Bends with no junction aren't called turns. It's worked out again if you leave the route, and
  clears when you get there. The places are in `data/city/locations.json`,
  made by `tools/make_locations.py` from the OSM data: businesses only ever
  under their world brand's name, and every store of a chain.
* **Your phone** (`scripts/ui/phone.gd`): P or D-pad up (or Phone in the
  pause menu) brings it out in the bottom right, with the game paused like the map.
  The home screen has the apps: **Map** (opens the town map), **Jobs**
  (the job under way, with Cancel, and what you've done), **SpudDash** and
  **Garage**. Click one, or on a controller pick it with the D-pad and A;
  B goes back to the home screen, then puts the phone away.
* **SpudDash, food delivery in your own car** (the starter job,
  `scripts/economy/spuddash.gd`): the SpudDash app on your phone (P) lists
  3 to 5 orders from food places near you, a new set every couple of
  minutes: the place, the order, who wants it and their line, the real
  house number it goes to, the distance and an estimate, and the pay for
  each GPS mode (Route, Directions or Address: less help pays more, ×1.0,
  ×1.15, ×1.35). Pick one and drive to the pickup: a world brand's
  drive-thru (Tim Hardly's, MacDougall's, Cluckers...), or downtown, one
  of the town's own restaurants under a made-up name (Curry Favour, The
  Tabled Motion: `data/city/kitchens.json`, made by
  `tools/make_kitchens.py`). Stop there a moment and the order's in the
  car; then park at the address and walk it to the door. Hard hits, big
  jolts and rolling it spill the food (fragile orders, like a tray of
  floats or an ice cream cake, sooner), shown as Food % on the job panel,
  and that lowers the pay (0.3 at 0%). At the door the customer tips up
  to 25% from the state of the food and the paint on your car, and rates
  the run with a line ("My order arrived orange"). Runs count toward the
  Delayed & Lost licence ladder.
* **Stores** (`scripts/economy/stores.gd`, design section 6½): most real
  buildings are scenery, but **Ervin's** and **Maple Tire** sell things.
  Press the interact key at the counter outside the door. Every Ervin's
  sells paintballs (every hopper full, $10), Mustard Pickles, the markers
  themselves (the Farmhand, the Lobbyist, Tourist Season) and **armour
  plates**; you can use the one at the pumps from your car. No fuel.
  Maple Tire sells car gear: all-terrain tires, a lift kit, a front winch
  kit, a roof light bar and a roof rack, which go into your items to be
  fitted at the custom shop, and a 15 m recovery strap that works as soon
  as you buy it (every car already carries a 9 m strap). **Maple Money**:
  5% of the cash you pay there comes back, shown on the card, and is spent
  before cash next time.
* **Armour** (`scripts/economy/armour.gd`): like body armour in other
  games. Up to three plates, $150 each, worn in a bar over your hit pips.
  A paint hit that would count breaks a plate instead (a head hit breaks
  two), with a crack and a white flash on the bar; with none left, hits
  count toward being out as before. Plates are kept in the save, and a hit
  outside an event (when hits don't count) leaves them alone.
* **The custom shop, Red Dirt Kustoms** (the old Mufflercentre at
  Belvedere Avenue and Brackley Point Road; a wrench on the map): drive
  into the bay on the south side, off the service lane, in a car or truck
  you own and press the interact key. The card upgrades it, showing the
  change before you buy ("Power 137 → 148 hp", "In mud 42 → 66%"): engine
  stages 1 to 3 (in order), performance, all-terrain or mud tyres (the last
  two grip far better on fields, bog and sand), sport suspension or a lift
  kit, big brakes, a short final drive, weight reduction, a front winch
  (the hitch key, nose to a tree or post), horns (an air horn, a "meep
  meep", a forklift buzzer) and paint in twelve local colours. Work trucks
  take everything but the car-only parts. Kits bought at Maple Tire (a
  winch, a lift kit, all-terrain tyres) are fitted for the labour. A full
  build on one car is about $50,000. What's fitted is kept with the
  vehicle and comes back every time it's out; the car is rebuilt in the bay
  (washed, too) and you're back in the seat. It buys your car as well.
  `scripts/economy/custom_shop.gd`.
* **The used lot, Mostly Reliable Used Cars** at Reliable Motors on John
  Yeo Drive: past the new Dodgys nearest the showroom, beaters at $3,495 to
  $7,995 (older Fillies, Cavalcades, Crown Vistas, Roadmeisters...), each
  with its mileage and a line from Gerald ("rust is load-bearing"), the
  same price every time you look. Drive onto the lot in a car you own to
  sell it: half what you paid, plus a quarter of what the custom shop put
  into it. `scripts/economy/used_lot.gd`; the lot's models are the
  landmark's "used_lot" in `data/map_config.json`.

## Editing the map

A map editor that works from above, for fixing the town yourself.

**The easy way: press F8 in the game.** Run the game from Godot (F5),
press **F8**, and the editor opens in your web browser already connected
to the game: nothing to pick or allow, it saves straight into the project,
**Live** is on, and a blue "You" marker shows where you are in the game
(**Find me** or the Home key centres the map on it). Every change shows in
the game a second or two later, round you, without restarting. Click back
into the game window to carry on playing. (The game serves the editor
itself, only to this computer: `scripts/world/map_editor_server.gd`.)

**Without the game running:** open `tools/map_editor.html` (in the `tools`
folder; Godot's file panel doesn't show it) in **Chrome or Edge**, press
**Open project folder** and pick this folder (the one with `project.godot`
in it). The whole city loads in a few seconds.

* **Streets:** click one to select it. Drag its points to move them (a
  point where streets meet moves for all of them), drop a point on another
  street's point to join them, and double-click the line to add a point.
  Change the name, type, lanes, one-way and speed limit, or delete it.
  **Road** draws a new street that joins whatever it starts or ends on.
* **Road edges:** each street has Width, Sidewalk and Shoulder boxes (in
  metres) and **+** / **-** keys that widen or narrow it 0.25 m at a time.
  Tick **Edges** to see the curbs and sidewalks as wide as the game builds
  them. A parking-lot street can be marked "parking aisle" to get painted
  stalls along it.
* **Buildings and areas:** drag a building to move it, drag a corner to
  reshape it, and set its wall height, roof height and shape, wall and roof
  colour and material. **Building** and **Area** draw new ones (an area is
  a parking lot, park, lawn, woods and so on).
* **Props:** benches, picnic tables, litter bins, post boxes, hydrants,
  heritage lamps and street lights, bollards, planters, boulders, jersey
  barriers, traffic cones, a drive-thru menu board and order speaker, a
  clearance bar, and trees, stop signs, traffic lights and crosswalks. Pick
  one and click to place it; turn it with **[** and **]**.
* **Deleting:** select anything placed or mapped (a prop, a tree, a stop
  sign, a crosswalk, a building, a street) and press **Delete**. The
  hydrants, lamps, street lights and parked cars the game puts along every
  street by itself are erased with **Erase** instead: click one (or a lidar
  tree) to take it out, and click its red cross to put it back. The editor
  shows them from `data/city/generated_props.json`; after big street
  changes, refresh that list with
  `godot --path . --script res://tools/list_generated_props.gd` (not
  `--headless`; a window opens for a minute or two and closes itself).
  The game itself no longer puts a hydrant in another street or across a
  driveway.
* **Fences, walls and hedges:** **Line** draws chain-link (with or without
  barbed wire), wood privacy, picket and split-rail fences, hedges, stone,
  brick and concrete walls, guardrails and banks of armour stone (grey, or
  the Island's red sandstone, as along Victoria Park's shore). Fences
  and walls leave a gap where they cross a street.
* **Signs:** in the Props list. Road signs (speed limit, stop, yield, no
  parking, one way, do not enter, school zone, pedestrian crossing,
  parking, street name, a custom sign) and business signs (pylon,
  monument, wall sign, billboard) with your own text, colours and size.
  Put `|` in the text for a new line.
* **More props:** bus shelters, bike racks, newspaper boxes, community
  mailboxes and mailboxes, utility poles, dumpsters, propane cages, ice
  machines, transformer boxes, dock bumpers, ATMs, gas pumps, EV chargers,
  cart corrals, parking-lot lights, play structures, swing sets,
  flagpoles, fire pits, sheds, trampolines and lawn chairs.
* **Where you start:** **Start** places the player's start spot and the
  cars waiting there (click, and drag the way to face). Your cars replace
  the Filly at the Visitor Centre.
* **Test here:** click and drag anywhere, tick "Start in a car" if you
  like, and the next time you run the game you start right there. It's
  kept in `data/test_start.json`, which git ignores; Clear in the panel (or
  deleting the file) starts the game normally again.
* **Notes:** circle a spot and write what needs fixing. Notes are saved
  with the edits (the game ignores them) along with the streets and
  buildings inside the circle, so Claude can find the exact spot.
  **Copy for Claude** puts the note on the clipboard to paste into a chat.
* **Aerial** shows satellite photos under the map to line things up
  against, the **Changes** tab lists every fix (click one to go there, or
  undo just that one), and Ctrl+Z / Ctrl+Y undo and redo.

**Seeing your changes in the game, live.** Run the game from Godot (F5)
and leave it running beside the editor. Every time you save, the game
notices within a second, reads the edits again and rebuilds just the
squares of town your changes touch, round you, without restarting or
moving you ("Map updated" shows when it's done; about a second on a normal
PC). Tick **Live** next to Save and it saves by itself a moment after each
change, so you can move a fence in the editor and watch it move in the
game. **Test here** works the same way: click and drag in the editor and
the running game takes you straight there (driving, if "Start in a car" is
ticked). This only works when the game runs from Godot; an exported copy
has the map packed inside it and shows edits only after it's exported
again.

**Save** (Ctrl+S) writes `data/edits.json`. The game lays it over the
OpenStreetMap data the next time it starts, so commit that file to keep the
fixes. `data/city/` itself is never changed, so a fresh OSM download keeps
them. In other browsers Save downloads `edits.json` instead; put it in the
`data` folder. The ground colour under a new or reshaped area (grass,
parking) comes from the ground masks, and so does what it is to drive on
(lawn, a field's mud), so both change only after
`tools/make_ground_mask.py` is run again.

## Maps

Trans-Canada Auto is meant to grow a map at a time. A map is one
`map_config.json` and the data it points to (see `data/README.md`); the
"map" entry at the top names it.

| Map | Place | What's in it |
|---|---|---|
| **Sand Bar** | Charlatown (Charlottetown), PEI | The whole city inside the bypass and Riverside Drive |

Another place (Halifax, say) would be built the same way: cut its
OpenStreetMap data and lidar with the tools in `tools/`, give it its own
config, and point the World node's `config_path` at it.

## How the town is built as you move

The city is far too big to build all at once, so it's split into 200 m
squares (chunks) and built round you as you go:

* Within about 330 m of the camera (230 m on Low) chunks are built in **full
  detail**: curbs, paint, lamps, signs, trees, and everything solid to walk
  and drive into.
* Out to about 1 km (750 m on Low) they're built in **low detail**: the same
  streets and buildings (windows and all) without the small things, and
  nothing solid.
* Past that, a coarse version of the whole city's ground runs on to the
  horizon under the haze.

Chunks are built on background threads, nearest first, a few at a time, so
there's no long wait or stutter, and a chunk is dropped again once you've
moved well away from it. Each chunk's buildings are merged into a mesh per
50 m tile (two draw calls a tile however many buildings; a distant chunk is
one mesh), so the graphics card only draws, and only draws into each shadow
cascade, the tiles actually in view rather than a whole 200 m block whenever
a corner of it is. Each building keeps a number in its tile's mesh, so the
camera still fades just the one building that hides you. Parked cars and the
heritage lamp posts cast their shadows from a few plain boxes instead of the
full model, which drawn into every shadow cascade cost more than the scene
itself. A coarse floor under the whole map means nothing ever falls through
while a chunk is still on its way.

Everything in the town is built to the art and drawing-cost rules in
`docs/world_art.md`, checked on every push by `tools/world_budget.gd`:
building tiles, props and trees have automatic levels of detail; trees,
lamps, hydrants, parked cars and placed props are drawn through one
MultiMesh per 50 m tile (100 m for trees), so the ones behind you are
culled and the ones down the street draw their simpler versions; small
things stop being drawn once they'd be a few pixels; materials are shared
across the whole town; and every texture is compressed with mipmaps. A
busy downtown chunk seen from a few hundred metres went from about 360,000
triangles to 54,000. The code is in
`scripts/world/chunk_streamer.gd` (what to build when) and
`scripts/world/chunk_builder.gd` (building one chunk).

## Project layout

| Folder | What's there |
|---|---|
| `data/` | The map data (`city/`: streets, plus buildings and the rest in chunks), the elevation, the ground masks, and how to read it all (`map_config.json`). See `data/README.md`. |
| `tools/` | The map editor (`map_editor.html`, see "Editing the map"); Python scripts to cut the city out of the PEI OpenStreetMap file, convert it, fetch the elevation, paint the ground masks and preview the map as an SVG; and Godot scripts for checking without playing (`capture.gd` takes screenshots and measurements, `profile_chunks.gd` times chunk building, `world_budget.gd` checks what the town costs to draw against `docs/world_art.md`, `model_budget.gd` the same for vehicles and loads against `docs/models.md`, `char_preview/char_preview.gd` renders the person standing, seated and through a walk or run cycle, `char_preview/char_motion.gd` renders frames of them starting, walking, running and stopping, `char_preview/char_outfits.gd` renders a line-up in every kind of clothing, `char_preview/creator_shot.gd` screenshots the character creator); `make_clothing_prints.py` draws the graphics printed on clothes, `make_ads.py` the posters and billboards, and `place_billboards.py` puts a brand's billboards up by the road. |
| `scenes/` | `main.tscn` (lighting, sky, and the pieces below), `player/`, `camera/`. |
| `scripts/autoload/` | `InputSetup` (all controls), `GameState` (money and the save file), `Graphics` (the High/Low setting) and `Sound` (the volume). |
| `scripts/world/` | Building the town: `world_builder.gd` runs it (data, play-area ring, the first chunks); `chunk_streamer.gd` builds and drops chunks round the player and `chunk_builder.gd` builds one; `street_data.gd` loads the data, `geo_projection.gd` turns latitude and longitude into metres, `road_network.gd` is the street graph and curb maths, `terrain.gd` is the real ground (heights, chunk meshes, collision, harbour), `road_mesher.gd`, `building_generator.gd` and `street_props.gd` make the geometry (`placed_props.gd` builds the props placed in the map editor), and `building_fade.gd` fades one building out of a merged chunk. |
| `scripts/player/`, `scripts/characters/`, `scripts/camera/`, `scripts/ui/` | The player, the reusable person model (`people_kit.gd` puts the body together from the kit modelled in Blender, `tools/blender/people_kit.py`; `body_builder.gd` makes the skeleton), the camera rig, the HUD. |
| `scripts/vehicles/` | The cars and trucks: `car_models.gd` and `truck_models.gd` (names, shapes and every driving setting), `car_parts.gd` (performance parts), `car.gd` (the physics for every vehicle: body, springs, tyres, engine, gearbox, any number of axles; it also turns the steering wheel), `car_builder.gd` (each car's body, interior, wheels, brakes and steering wheel) and `truck_builder.gd` (the trucks' and trailer's bodies, cabs and interiors), `car_audio.gd` (the sounds), `coupling.gd` (hitching a trailer), `cargo.gd` (pallets, crates, lumber), `tie_downs.gd` (straps), and the working parts: `vehicle_tool.gd`, `rollback_tool.gd` (tow truck deck and winch), `forklift_tool.gd` (mast and forks), `crane_tool.gd` (the crane truck's crane and legs). |
| `sounds/cars/` | The car sounds, built by `tools/make_car_sounds.py`: one folder per car (engine clips on and off the throttle at each rung of revs, key on, key off, pops) and `shared/` (tyres, road, wind, knocks, bumps). |
| `shaders/` | Building walls (windows, brick, siding drawn in the shader), roofs, asphalt, sidewalks, road paint, paving, the terrain ground, tree leaves and people's clothes. `include/detail.gdshaderinc` has the noise and bump helpers they share. |

Coordinates: 1 unit = 1 metre, +X is east, -Z is north, +Y is metres above
sea level, and the origin is the Great George / Richmond junction. Physics layers are named in
`scripts/world/layers.gd`.

## Checking the map without Godot

```sh
python3 tools/preview_map.py preview.svg                                  # downtown
python3 tools/preview_map.py city.svg --centre=-1500,-2000 --half 3300   # the whole city
```

That draws the roads, sidewalks, buildings and play-area ring using the
same corner maths as the game. It's a quick way to check a width change or
a data refresh.

## Checking it in Godot without playing

Three scripts in `tools/` run the game by themselves and print what they
find (see the top of each file for how to run them):

(Run with `--headless`, Godot draws nothing and uses a stand-in renderer
whose tables of meshes, materials and MultiMeshes aren't safe to use from
several threads at once; the real renderers' are. A chunk built on a worker
thread while the main thread makes anything that draws could corrupt them:
"Initializing already initialized RID", "Parameter "m" is null", an endless
storm of errors filling the disk, or a crash in malloc. So headless, the
chunks are built on the main thread instead (`ChunkStreamer.on_main_thread`;
`-- --threaded-chunks` builds them on workers anyway, and
`tools/stream_stress.gd` streams the whole town to show the difference).)

* `capture.gd` starts the game, times the startup, saves screenshots from
  set spots and prints frame time, draw calls, triangles and memory.
* `drive_ring.gd` travels the bypass loop at a set speed and checks the
  streets are built and solid under the car the whole way.
* `profile_chunks.gd` times how long chunks take to build.
* `map_check.gd` checks the town map and waypoints on the real streets:
  the places load (under world-brand names), a route across town follows
  the streets and is quick to work out, the waypoint trims as you go,
  reroutes when you leave it and clears when you arrive, and M, Esc and
  clicks on the map do what they should, and the scenery stays off the map
  until points of interest are turned on. `minimap_check.gd` does the same
  for the minimap.
* `vehicle_wheel_check.gd` checks the controller's driving side at the
  Delayed & Lost yard: LB in the driver's seat brings up the vehicle wheel
  with what that vehicle can do, picking wipers, the phone, the map or
  switching seats does it, RB is the handbrake (and a passenger's RB
  switches back), and in the forklift the D-pad works the forks rather
  than the phone and map (`-- --shots` saves a picture of the wheel).
* `phone_check.gd` checks the phone in the real town: P brings it out
  and pauses, the home screen has its apps, SpudDash lists orders and
  taking one starts the run and puts the phone away, Jobs shows and
  cancels it, B goes back then away, and the Map app opens the map
  (`-- --shots` with a real renderer saves each screen to /tmp/tca-shots).
* `spuddash_check.gd` checks SpudDash without the town: the food places
  and kitchens load, the phone offers 3 to 5 orders to real addresses with
  the pay for each GPS mode, and three runs from pickup to the door (clean,
  rough and in a painted car) pay by the food's condition and tip by the
  customer's mood, with the rating line.
* `stores_check.gd` checks the stores and armour: buying at Ervin's fills
  the hoppers, the jars and the armour; plates take hits before the pips
  (not outside events) and flash on the HUD when they break; Maple Money
  comes back, is spent like cash and is kept in the save; every Ervin's and
  the Maple Tire are found in the map data with the counter outside the
  door. It puts the save file back as it was.
* `custom_shop_check.gd` checks the custom shop and the used lot: an upgrade is paid for, saved in the mods, changes how the car
  drives and comes back on the next spawn; kits, the winch, horn and paint;
  you can't upgrade a car you don't own; trucks; used cars are $3,000 to
  $8,000; selling.
* `world_budget.gd` measures sample chunks' draw calls, triangles near and
  far, shadows and materials, and fails if they break `docs/world_art.md`.
* `look_lab.gd` renders the same viewpoints in several candidate lighting
  looks, for comparing art direction.
* `car_studio.gd` photographs each car or truck, with a driver at the
  wheel, from set angles on a plain pad (front, rear, side, a wheel,
  through the window, the driver's seat, above, or any `--eye`/`--at`)
  and prints its triangle counts.
* `cargo_studio.gd` photographs every kind of load, and a flatbed with
  some of them aboard.
* `model_budget.gd` measures every vehicle and load for drawing cost
  (draw calls, triangles near and far, shadows, LODs, build time) and
  fails if any is over its budget; the build runs it on every push. The
  rules models are built to are in `docs/models.md`.
* `car_test.gd` measures each car on a test pad: acceleration, top speed,
  braking, cornering, a handbrake turn and a jump.
* `truck_test.gd` does the same for the trucks, then tests the jobs: a
  tractor backing under a trailer and coupling, a loaded rig pulling,
  changing lanes and braking with its pallets loose and then strapped, a
  jackknife, the tow truck winching a car up its deck, and the forklift
  picking up a pallet.
* `mud_test.gd` drives cars on pads of lawn, field, bog and sand: how
  fast they get through floored, feathered and rocking, and flags any that
  get stuck; `--only=tow` straps a car out of a field and has a
  four-by-four winch itself out of a bog.
* `delayed_lost_check.gd` checks Delayed & Lost on a flat stand-in for
  the yard: the licence ladder and what the window says while a kind is
  locked, offers with their pay and lines, a tow from taking it (a
  rollback lent in a bay) through winching on, the drop and the truck
  going back, the same in your own truck, freight from coupling to a drop
  with a load lost on the way, the tow-back fee, another module's supply
  drops lent their truck, and buying from the Surplus.
* `supplies_check.gd` checks the crane truck and the building-supply
  jobs headless: the truck's drawing budget, the legs and controls, the
  crane hooking a pallet of bricks off the ground, lifting it, swinging it
  round and setting it down upright in a zone, folding away, and a supply
  job run stop by stop (orders set out at the stores, drops that only
  count with the right load in the ring, a knock costing condition, paid
  and counted).
* `yard_check.gd` goes to the truck yard in the real town, checks
  everything there woke and settled upright, takes screenshots, and with
  `--drive` backs the tractor under its trailer and pulls away.
* `work_check.gd` plays the yard's jobs the way a player would, through
  the game's own HUD, camera and keys: the tractor couples, drives off
  loose, straps up, backs the rig and drops the trailer; the forklift
  picks up a pallet; the tow truck winches up the broken-down car. It
  prints every prompt, title and controls card as they change, where the
  camera points while backing, and which work sounds play (`--shots` saves
  screenshots with a real renderer).
* `properties_check.gd` checks property in the real town: a parkade
  pass and the hotel suite bought at their counters (and refused when
  you're short) add their spaces, home moves the start into the garage
  under the hotel, a car is stored and shown in its stall, the valet brings
  one round for the fee, the Garage app lists it all, the save keeps it,
  and a computer driver takes a car in off Queen Street, down the ramp to
  the suite's stalls, where the stalls' card stores it.
* `sound_drive.gd` records a scripted drive (key on, blips, a launch
  through the gears, a handbrake turn, a knock, key off) to hear the car
  sounds exactly as the game plays them; `--cockpit` does the launch from
  the driver's seat.
* `audit_junctions.gd` checks every junction's geometry (too close to a
  neighbour, overlapping, or spiky) and lists the worst.
* `road_roughness.gd` measures how bumpy the street surfaces are along
  the wheel paths, side to side and along the sidewalks (`--raw` for the
  lidar as it comes, without the smoothing).
* `draw_roads.gd` draws the streets of an area exactly as the game builds
  them, from straight above, as an SVG: asphalt, sidewalks, medians, verges
  and paint, with the centrelines and junctions marked. The quickest way to
  see a gap, a curb that doesn't meet or paint in the wrong place.

## What has been tested

* The project imports and runs in Godot 4.7.2 with no errors or warnings
  from the game's scripts, on both the normal (Vulkan) renderer and the
  Compatibility (OpenGL) one. The camera fading a single building out of a
  merged chunk was checked on both.
* The map conversion was run on Geofabrik's PEI extract of 2026-11-21:
  2,032 street segments, 1,471 junctions and 11,457 buildings in 857
  chunks.
* `drive_ring.gd` drove the whole loop (11.1 km: Riverside Drive, the
  Arterial Highway, Upton Road, Capital Drive, North River Road) at 100 and
  160 km/h on High and at 120 km/h on Low, and again at 120 km/h after the
  lidar trees and buildings went in. The street was built and solid
  under the car at every check (one every 10 m), and the whole route is
  inside the play area. After the road clean-up (joined streets, tapers,
  carved ground) it was run again at 120 km/h: solid at all 1,089 checks.
* Measured in this cloud container, which has no graphics card (so the
  picture is drawn in software, about one frame a second, and frame times
  say nothing about a real PC):

  | | Before (four blocks) | After (whole city) |
  |---|---|---|
  | Playable after starting | 1.9 s | 3 to 4 s (downtown built; the rest fills in after) |
  | Building one chunk (one core) | | about 0.2 s full detail, 0.1 s distant |
  | Draw calls downtown | 560 to 710 | 670 |
  | Triangles drawn downtown | 2.1 million | 1.5 million |
  | Draw calls elsewhere | | 700 to 920 |
  | Memory (whole program) | 1.7 GB | 1.9 to 2.2 GB |
  | Slowest frame while streaming at 120 km/h (no drawing) | | about 60 ms |

  Most of the memory is the software renderer itself; on a real graphics
  card it will be much less. The game's own memory went from about 100 MB
  to 180 MB.
* With the facade, clutter and tree prototype: `drive_ring.gd` drove the
  whole loop at 100 km/h with the close-up facades swapping in and out
  along the way; the street was solid under the car at all 1,088 checks and
  the slowest frame was 31 ms (36 ms after merging the car physics, parked
  cars and power lines from main). At the spawn point at 1600x900 (software
  rendering, so only the ratios count): main before the merge drew 4.7
  million triangles in 798 draw calls, 2.1 s a frame, playable after 67 s;
  merged, with parked cars drawn within 150 m and wires within 260 m, 8.9
  million in 834, 3.4 s a frame, playable after 79 s. Without the draw
  limits the merged build drew 11.9 million.
* Nobody has played it with a keyboard or controller yet, so how walking,
  driving and the camera feel on the new roads is still untested.
* The car's numbers in the Driving section were measured by driving the real
  car on a test pad with scripted inputs, and it was recorded driving round
  the block downtown with a small driver script pressing the controls.
* The trucks: `car_test.gd` gives the three cars exactly the same numbers
  as before the physics was opened up to any number of axles, and
  `truck_test.gd` runs every job in the Trucks section on a test pad.
  `yard_check.gd` went to the yard in the real town: everything there woke
  once its ground was built and settled upright without moving or turning
  (the trailers on the lot's real, slightly twisted ground included), and
  with `--drive` the tractor backed under its trailer, coupled, strapped
  the load and pulled away. Nobody has driven them with a
  keyboard or controller yet, so how they feel is untested.

## Known issues and limits

* Where a ramp joins a highway at a shallow angle, the two roadways simply
  overlap (no painted gore), and where many carriageways meet at one OSM
  node (University Avenue, Malpeque Road and Capital Drive) the junction
  is one big patch of asphalt.
* Driveways, parking lots and drive-throughs are painted on the ground
  rather than built as streets, so they have no curbs or paint. Service
  roads, alleys and named tracks are built, as plain asphalt.
* A few streets still run into a building where the OSM line itself goes
  through it (Quiet Water Drive, the corner of Williams Lane):
  `tools/audit_roads.gd` lists them, and the map editor fixes them.
* You can wade or drive into the shallows of the harbour and rivers until
  you reach the invisible wall.
* Building colours and materials are well-chosen guesses, not the real
  ones: the lidar gives shape and height but not colour, and there's no
  open source of building photos to copy from. Malls, schools and the
  hospital are plain modern boxes at their real size.
* Roofs are simple: one gable or hip over the whole footprint (or flat),
  so L-shaped houses and dormers aren't modelled.
* Big churches get a simple nave roof; transepts and apses aren't modelled.
* Landmark details (towers, portico, colours) are set by hand in
  `data/map_config.json` and are close to the real buildings, not exact.
* Road and sidewalk widths are estimates. OSM doesn't record them for most
  streets.
* Street parking lanes and Queen Street's diagonal parking aren't painted
  yet.
* Gable roofs only go on houses whose footprint is close to a rectangle.
  Everything else gets a flat roof.
* Traffic lights cycle but nothing obeys them yet, and there's no other
  traffic.
* Three cars to drive; parked traffic along the curbs comes with Milestone 3.
* Bumping a wall costs speed, but cars don't dent.
* There's no traffic or town ambience yet.
* Trucks don't bend: a crash moves them as solid bodies. Straps snap but
  loads don't break.
* The forklift lifts any load, however heavy; overload it and it tips
  forward (the HUD warns when it's over its rating, and when it's tipping).
* Only the tractor can couple a trailer (no pickup ball hitch yet), and
  there are no jobs or deliveries yet: the yard is a sandbox.
* Esc only frees the mouse. The pause menu comes with Milestone 4.

## Next milestone

**Milestone 3: Living environment.** Pedestrians walking the real
sidewalks (the person model already supports random looks), parked cars
along the curbs, and more street furniture.

## Credits

Map data © OpenStreetMap contributors, under the Open Database License
(https://www.openstreetmap.org/copyright). Elevation: Natural Resources
Canada, HRDEM; contains information licensed under the Open Government
Licence – Canada. See `data/README.md`.

The bark texture is from Poly Haven (https://polyhaven.com), CC0
(`textures/facade/LICENSE.txt`). The wall and roof materials (brick,
siding, shingles, stone, metal) are drawn by
`tools/make_building_materials.py`. The leaf and
spruce-branch textures are drawn by `tools/make_leaf_atlas.py` and
`tools/make_needle_branch.py`. The car sounds are synthesized by
`tools/make_car_sounds.py`, apart from the Pony GT's starter motor, a
1967 Corvette recorded by Bryan Gold, from the Sonniss #GameAudioGDC 2024
bundle (sonniss.com).
