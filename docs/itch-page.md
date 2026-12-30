# The itch.io page

Everything needed to set up Trans-Canada Auto on itch.io: the settings, the
images, and the text to paste in. The images are in `branding/` (redraw them
with `python3 tools/make_branding.py`, or just the itch.io ones with
`--itch`), `branding/loading/` and `branding/screens/`.

**Already made the page?** Skip to "Updating the page" at the bottom.

## 1. Make the page (once)

1. Sign in at https://itch.io and choose **Upload new project** (from the
   arrow by your name, then "Upload new project").
2. Fill it in like this:

| Field | What to put |
|---|---|
| Title | Trans-Canada Auto |
| Project URL | trans-canada-auto |
| Short description or tagline | A free driving game set in Charlottetown, PEI: every real street, built from map and lidar data. |
| Classification | Games |
| Kind of project | Downloadable |
| Release status | In development |
| Pricing | No payments (or "$0 or donate" if you'd like tips) |
| Uploads | Leave empty for now: the automatic build fills them in (see 3) |
| Description | Paste the text from "Description" below |
| Genre | Simulation |
| Tags | open-world, driving, driving-simulator, sandbox, 3d, canada, real-world, comedy, godot, singleplayer |
| AI generation disclosure | Yes: made with the help of AI (code and art). The map is real data from OpenStreetMap and NRCan. |
| Custom noun | game |
| Cover image | `branding/itch/cover.png` |
| Screenshots | First the loading screens, `branding/loading/01.jpg` to `06.jpg` in order (01 is the box-art collage), then the plain screenshots in `branding/screens/` (downtown, fitzroy, queen-street, victoria-park, peakes, university, roundabout, gas-station, macdougalls, megastore, fitzroy-hi, overview) |
| Visibility | **Draft** while you test (only you can see it), then **Public** |

3. Save. Then, under **Edit theme** on the page itself:
   * Banner: `branding/itch/banner.png`
   * Background: `branding/itch/background.png`, not repeated
   * Colours to match the loading screens and the plate: background
     `#161819`, inner background `#1b1d1f` (ink), text `#f2efe6` (paper),
     links `#f2c230` (sticker gold), buttons `#1f6b45` (plate green) with
     `#f2efe6` text
   * Fonts: headers **Anton** or **Bebas Neue** if offered, body anything
     plain

## 2. Let GitHub send new versions (once)

1. On itch.io: your name > **Settings** > **API keys** > **Generate new API
   key**. Copy it. Don't paste it into a chat or anywhere public.
2. On GitHub, in the trans-canada-auto repository: **Settings** > **Secrets
   and variables** > **Actions**.
   * **Secrets** tab > New repository secret: name `BUTLER_API_KEY`,
     value the key.
   * **Variables** tab > New repository variable: name `ITCH_GAME`, value
     `your-itch-username/trans-canada-auto`.

From then on, every change pushed to `main` is built for Windows and the
web and sent to itch.io within about 15 minutes, as a new version (0.1.N).
Each build's files also stay on its run under the repository's **Actions**
tab for a while, in case you want one directly.

## 3. The uploads

After the first automatic build, open the page's **Edit game** > Uploads
and tick **Windows** as the `windows` upload's platform. (It's download
only: there's no browser version on the page.)

## 4. Playing new versions

Install the free itch app (https://itch.io/app), find Trans-Canada Auto in
your library and install it there. The app updates the game by itself
whenever a new version comes in. Or download the zip from the page again.

## Description

Paste this into the page's description:

---

**Trans-Canada Auto: Sand Bar.** Nobody locks their car here. Just saying.

A free driving game set in Charlottetown, Prince Edward Island. Every
street is where it really is, the buildings are the right height, and the
hills and the trees are the real ones, all from public map and lidar data.
If you're from here, you'll know your way around.

In the game it's Charlatown, on Prince Eddie Island, and every business
has a made-up name (it's Tim Hardly's, not Tim's). It's a send-up of a
certain crime game, set on our streets, and it pokes fun at the Island the
way we all do.

**What's in it**

* All of town inside the bypass: downtown, the waterfront, Victoria Park,
  University Avenue, Sherwood, Parkdale, the roundabouts, the whole loop.
* Dozens of cars, trucks and vans, each based on a real one and driving
  like it: real power, weight and gearing. Hop in anything parked at the
  curb, or buy one off a dealer's lot.
* Traffic, buses and people on the sidewalks. Police who notice you
  eventually (your aunt already has).
* Jobs and missions, street races, jumps and speed traps, freight to haul
  and trucks to pull out of the mud.
* A phone with Kinbook on it, so you can see what town is saying about you.
* Keyboard and mouse, or a controller.

**It's early.** It'll be rough in places, and the town gets more right
with every version. If you're from here, I'd love to hear what's off:
your street, a landmark that's missing, a bug (say where you were and the
version number in the bottom right of the menu), or a joke that misses.

Made on the Island, with the help of AI and a lot of testing.

**Windows only for now.** Windows may warn you the first time because the
game isn't signed: click "More info", then "Run anyway".

**Controls:** WASD to walk or drive, mouse to look, E to get in or out of a
car, Space for the handbrake, Esc for the menu. Controllers work too.

**Credits:** Map data © OpenStreetMap contributors, under the Open Database
License (https://www.openstreetmap.org/copyright). Elevation, building
heights and trees: Natural Resources Canada, HRDEM; contains information
licensed under the Open Government Licence – Canada. Made with the Godot
Engine. Businesses in the game are made up.

---

## Updating the page

When the branding changes, on the page's **Edit game**:

1. **Cover image**: upload `branding/itch/cover.png` again.
2. **Screenshots**: remove the old ones and add the loading screens and
   screenshots in the order given in the table above.
3. **Short description** and **Description**: paste them again from above.
4. Save, then **Edit theme** on the page: upload the banner and background
   again and set the colours from step 3 of "Make the page".

The game itself (the loading screens, the title menu, the icon) needs
nothing: the next build sent from GitHub carries it.
