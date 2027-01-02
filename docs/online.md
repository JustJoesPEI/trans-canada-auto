# Online: the first release

What the first online version of the game is, how it works, and how to run
the server. The full online design (48 players, events, paint battles) is
`docs/design.md`; this is the first step toward it, decided with Joe on
2026-12-30:

- **A dedicated server** (OVHcloud, Beauharnois, as `design.md` "Decided"):
  one always-on server, players click Play.
- **Up to 16 players** a server for the first release; 48 in an update.
- **Online only** (Joe, 2026-12-30): Play joins the server; there's no
  playing alone. Leaving, or losing the server, goes back to the title.
  "Play alone" is still on the menu in developer mode, and every tool
  runs the town alone as before.
- **An online world** (Joe, 2027-01-02): the game is an MMO like GTA
  Online, with a persistent town and online-first features
  (`design.md` "Decided"; the plan for the town is
  `docs/persistent_town.md`).
- **What's in it:** a base game of the polished features, and the rest
  added one at a time (Joe, 2026-12-31). The list is
  `scripts/net/online_features.gd` (`OnlineFeatures`): what's off isn't
  offered online at all (no job, no counter, no phone app, no map icon,
  nobody waiting with a mission), and anything new is off online until
  it's put on the list and switched on. Alone, everything's there.

  | In | Not yet |
  |---|---|
  | Driving; buying cars at the dealers and the used lot | Tenner's Garage |
  | SpudDash deliveries | The story after the Garage |
  | Giving people rides | Vern's chase jobs |
  | The police; the station and the car washes | Delayed & Lost: tows, supply drops, freight, Surplus |
  | Parkade passes, the hotel suite, your stalls, the Garage app | Off-road recoveries |
  | Ervin's (paint, throwables, markers, armour) | Red Dirt Kustoms; Maple Tire |
  | The phone: map, Jobs, Kinbook | |
  | The town's clock: morning to suppertime and back, the server's time (Joe, 2027-01-01) | |
  | Street challenges (speed displays, jumps, runs, races, mud runs, Records), on the town's shared boards (Joe, 2027-01-02) | |
  | Houses: Over Asking Realty's lawn signs, your door, the Listings app, one each, the tax sale (Joe, 2027-01-02) | |

  Bringing one in: set its `"on"` to true, play it online, move it to
  "In" here. `tools/online_features_check.gd` (CI runs it) lists
  everything offered and whose it is, and fails if something offered
  isn't on the list.

## How it's split

Each player's own game runs **their car, their body and the town round
them** (traffic, people on foot, their own police chase) exactly as playing
alone does. Driving online is the same code as driving alone, at the same
frame, with nothing between the keys and the car, so it feels the same
(pillar 1). Your car never waits for the server.

The **server is the meeting place and the bank**: it keeps who's here and
what they look like, passes on where everyone is, keeps each player's
money and save, and checks jobs before it pays.

This is a change from `design.md` section 1 ("an authoritative server
decides everything"): there, the server runs everyone's car and the
traffic and corrects each game. That's the right end point for paint
battles at 48, but it would mean rewriting the driving's feel round the
network first. Taking the split above, the first release ships with the
driving as it is; the server can take more over later, a system at a time.

| What | Who runs it | Others see it as |
|---|---|---|
| Your car and body | Your game | `OnlineRemote`: a real Car of the same model on rails (`Car.net_puppet`), placed a tenth of a second behind, between states |
| Traffic, people on foot | Each game its own | Not shared (yet): your traffic gives way to others' cars, theirs to yours |
| Your police chase | Your game | Your wanted stars on your name tag, and the police cars near you (up to 6, `OnlinePolice`), lights and siren, which their traffic pulls over for |
| Money, your save | The server (`OnlineServer`, `OnlineAccount`) | |
| Jobs' pay | The server checks (`OnlineJobs`) | |

## The parts (`scripts/net/`)

- `online.gd` (autoload **Online**): the connection both ways and the
  calls between game and server. Play in the title menu joins (`TitleMenu._join`).
- `online_server.gd`: the server's side: who's here, the relay (everyone's
  latest state to everyone, 20 a second), accounts in
  `user://accounts/` (one JSON per player, named by a hash of their game's
  token, `user://online.cfg`), money with an earn limit outside checked jobs.
- `online_state.gd`: the state each game sends 20 times a second (about 65
  bytes on foot, 70 driving). On foot it carries the weapon in hand, a jar
  held back, the reload and a count of shots, so others see which weapon
  you hold, the kick, the pump and a jar thrown (`net_check.gd` "hands").
- `online_world.gd`, `online_remote.gd`: the other players in your town,
  smoothed between states (a Hermite curve between positions and speeds),
  name tags, the word when someone arrives or leaves.
- `online_account.gd`: GameState holds the server's copy of your account
  while online; your save on your own machine is left alone, for playing
  alone. Money online and money alone are separate. Your look is the
  account's (`OnlineAccount.wear`): what everyone sees, and what you wear,
  whichever computer you're on; changing clothes online changes it there
  (`Online.send_look`).
- `game_pause.gd`: online, a menu holds you (your car on its handbrake)
  instead of stopping the game; the town keeps going round you.
- `online_track.gd`: the smoothing for anything another game sends (a
  buffer by the sender's clock, a Hermite curve between states, carrying
  on along the speed through a gap, late news eased out, not jumped).
- `online_police.gd`: a wanted player's chase, sent ten times a second
  and drawn in everyone's town as police cars on rails.
- `online_lines.gd`: the words (waiting on Joe, `docs/voice.md`).
- `online_chat.gd`: chat (Enter), on the left under the street sign;
  the game's own lines (arrivals, leavings) in it too. On a controller,
  quick chat: D-pad left shows three lines on the other directions (up,
  right, down say them, left turns the page, B puts it away), with the
  car still going; not where the D-pad works a tool or a winch remote.
  The lines are `OnlineLines.QUICK`.
- `online_players.gd`: who's in town, their stars and ping: held up on O,
  and the pause menu's Players page with Find (waypoint on them) and Mute.
- `online_filter.gd`: names and chat kept fit to read: slurs starred for
  everyone by the server, swearing starred for those who'd rather
  (Settings, on to start), neither allowed in a name.
- Coming in puts you at home, with the cars you own where you left them
  (`OnlineWorld._start_at_home`, `OwnedCars.sync`); a car towed last time
  is free to get back.
- The street challenges' boards (`OnlineTown` boards, `Online.town_boards`):
  everyone's bests, kept by the server and put on each board with the
  locals (`docs/persistent_town.md`, step 4). On online with the
  challenges since 2027-01-02.
- When someone gets out, their car stays where they left it, locked
  (`OnlineRemote.parked`), and once they're gone it's still there for
  everyone, coming in later too (`online_town.gd`: the server reads
  everyone's cars on the street from the accounts and tows them 3 days
  after their owner was last on; `online_parked.gd` draws the ones near
  you; `docs/persistent_town.md`). Houses are the server's too
  (`online_houses.gd`, asks `"house_buy"` and `"house_sell"`): who owns
  which is in each owner's account, the week's listings are worked out the
  same by the server and every game, and the tax sales are kept in
  `user://town/houses.json`, in the backups with the rest. A car
  of theirs that turns up inside one of yours (everyone's first car waits
  at the same spot) passes through it until the two are apart.
- A game that freezes for a while (a slow laptop building the town, a
  window being dragged) is still in town up to 30 seconds later
  (`OnlineServer.SILENT_DROP`, `Online.QUIET_MS`); a server that stops is
  noticed in about eight (`Online.SERVER_QUIET_MS`).
- The server writes an account within a quarter second of it changing, and decides
  money itself: nothing a game saves can set it. A car sold is paid up to
  half its new price, once, and never more than the player has spent.
- `online_settings.gd`: Settings, Online: your name, name tags, chat,
  swearing (the server's address in developer mode only).
- The title asks the server how the town is before you join ("The town's
  open: 5 of 16 in"); Play goes straight in after the first time (the
  name's asked once). Two players can't share a name: the second gets a
  number. Standing still twenty minutes sends you home (a slot is a slot).
- On the map and minimap, other players are plate-green dots (with their
  names on the map). The map's address box finds any numbered building
  (`WorldMap.find_addresses`): type "45 Kent", Enter, drive home.

## Running a server

### On your own machine, to try it

    tools/run_server.sh [--port=24680] [--players=16]

then Play in two copies of the game, server `127.0.0.1`.

### The real one (OVHcloud)

The build makes the server too: every push to `main` exports
**Linux Server** (`export_presets.cfg`: the game without its sounds,
textures and town data, about 80 MB) and keeps it on the run's page; once
the server's set up, it's sent there and restarted (`deploy-server` in
`.github/workflows/build.yml`, `tools/server/deploy.sh`). It listens on
**UDP 24680** and keeps accounts in `/home/tca/.local/share/godot/app_userdata/Trans-Canada Auto/accounts/`.

Once, to set it up:

1. **Rent the server.** OVHcloud, a VPS (the smallest is plenty for 16:
   one or two cores, 2 GB), in Beauharnois (Canada, closest to PEI),
   Ubuntu 24.04. Or any Ubuntu 24.04 server near the Island (Toronto),
   one with something else on it included: the game keeps to its own user
   and folder, under 1 GB, and leaves a firewall that's guarding something
   else as it was (open UDP 24680 in it, or in the host's own firewall). Note its address (IPv4).
2. **The address.** The game joins `OnlineState.DEFAULT_HOST` when the box
   is left blank: the name `server.playtca.ca`, an `A` record pointing at
   the server (now the droplet, `159.89.123.220`; `docs/website.md`). If
   the name can't be looked up, it joins `OnlineState.DEFAULT_IP`, where
   the name pointed when the build was made. A new server: change the
   record and `DEFAULT_IP`.
3. **A key for GitHub to deploy with**, on any computer (the server's own
   web console will do):

       ssh-keygen -t ed25519 -N "" -C deploy -f tca_deploy

   `tca_deploy.pub` is the public half, `tca_deploy` the private.
4. **Set the server up**, logged in to it as root (OVH emails how):

       curl -sSL https://raw.githubusercontent.com/JustJoesPEI/trans-canada-auto/main/tools/server/setup_vps.sh | bash -s -- "<the line in tca_deploy.pub>"

   (a user `tca` that runs it, the firewall open for SSH and UDP 24680
   only, the service `tca-server` that restarts itself).
5. **Tell GitHub**, in the repository's Settings > Secrets and variables >
   Actions: a secret `SERVER_SSH_KEY` (all of `tca_deploy`), a variable
   `SERVER_HOST` (`159.89.123.220`).
6. Re-run the latest "Build and publish" (or push to `main`): its
   `deploy-server` job sends the server its first build.

Then: `systemctl status tca-server` and `journalctl -u tca-server -f` on
the server say how it's doing: who joins and leaves, and every line of
chat, each with the start of the player's account hash in brackets
(`joined: Dana (1234) [3fa9c2d1e0]`).

**Turning someone away for good:** put that bracketed hash on a line of
`/home/tca/.local/share/godot/app_userdata/Trans-Canada Auto/bans.txt` on
the server (anything after a `#` is a note), and disconnect them by
restarting the server, `sudo systemctl restart tca-server` (everyone's
dropped for a few seconds; their money's saved). It's read at every join.

### Backups

The accounts (and the town, once it's kept: `docs/persistent_town.md`)
are copied every night at 3:17 in the morning on the Island (07:17 UTC,
tca's crontab) and before every new build starts (`tools/server/deploy.sh`,
which also puts the nightly one in the crontab), by
`tools/server/backup.sh`: one `.tar.gz` of `accounts/`, `town/` and
`bans.txt` in `/home/tca/backups/`, named by the time and why
(`2027-01-03-071700-nightly.tar.gz`). The last 14 nightly and the last 10
before a build are kept. A failed backup stops the build from starting
(the old one keeps running, and the build's `deploy-server` job fails).
`/opt/tca/backup.sh` by hand, as tca, takes one any time.

They're on the server itself: they cover a mistake or a bad build, not
losing the server.

**Putting one back**, as root on the server (the server's stopped first,
or it writes the accounts of anyone online back over the copy as it
stops):

    systemctl stop tca-server
    cd "/home/tca/.local/share/godot/app_userdata/Trans-Canada Auto"
    mv accounts accounts.before-restore
    sudo -u tca tar -xzf /home/tca/backups/<the one>.tar.gz
    systemctl start tca-server

(`tar -tzf` on a backup lists what's in it; to put back one player,
extract just `accounts/<their hash>.json`, the start of which the log
prints when they join.)

A game and a server must speak the same online code
(`OnlineState.PROTOCOL`); any other build can join. Raise `PROTOCOL` when
the packets or calls change, and older games are told to update.

## Checking it

    godot --headless --fixed-fps 60 --path . --script res://tools/net_check.gd

starts a server and two test players (`tools/net_bot.gd`, one driving
with two police cars on its tail, one walking) on this machine, loads the
town, joins, and checks the join, the others drawn and moving smoothly,
their chase drawn with sirens, money through the server, a job's pay
checked, the menu's hold, that they heard us and our police, and the
leave. CI runs it on every build.

    godot --headless --fixed-fps 60 --path . --script res://tools/online_play_check.gd

plays what's switched on, as a player coming back: home and their car, their look,
others' cars left on the street and one towed, the street challenges'
boards (a go the server saw, and one it didn't),
another player's car on top of theirs, one parked, a SpudDash drop, a ride
fare, Ervin's, a pass and the suite, a run of jobs, a car sold, the phone
and the cells when the connection drops, and money kept when the server
stops (`--only=spud,fare,...`). CI runs it too. `net_bot.gd` on its own fills a server
with made-up players to try it with more (`--wanted=2`, `--doing=spuddash`
for what its name tag and the others' word on it say).

    godot --headless --fixed-fps 60 --path . --script res://tools/arrival_check.gd

comes into town for the first time (no account, no home) and checks the
first minute, below: the start facing the street, the fare waiting, where
the others are, someone arriving after, the grace, the ride paid and
SpudDash pointed out (`--only=fare,where,...`). CI runs it too.

## The first minute in town

Someone coming into town for the first time used to stand facing their
Filly's bumper and the Visitor Centre's glass, with the other players out
of sight and nothing pointing anywhere (Joe, 2027-01-02). Now
(`OnlineArrival`, made by `OnlineWorld` on coming in; its words are
`OnlineLines`'):

- **The start faces the street**: by the Filly's front corner, looking
  out over the lot to the lights at University and Belvedere
  (`map_config.json` "spawn").
- **A fare's already waiting** at the curb by the lot (`RideFares.wave_near`),
  patient while you walk to your car, and a tip says which car's yours.
  Only at the Visitor Centre: someone coming back to a home of their own
  starts there as before.
- **Where everyone is**: a couple of seconds in, once the others' states
  have come, each is named with where they are and what they're at, the
  most interesting on the news sign and up to four in chat ("Dana is on
  Queen Street, and so are the police."). What they're at is each game's
  word to the server (`OnlineWorld.tell_doing`: a SpudDash run or a fare,
  the "doing" info; their wanted level was already shared). For a minute
  the others off the minimap wait at its edge, pointing the way
  (`Minimap.point_players`).
- **Someone arriving after you** is said to be at the Visitor Centre, or
  on their street if they've a home ("Sam is in town, at the Visitor
  Centre.").
- **A grace**: other players' cars pass through you and your car until
  you've left the lot (60 m) or 45 s are up, so nobody can wait at the
  start to ram whoever comes in; anything still overlapping is let go once
  it's apart. (Paint isn't shared online yet; when it is, the grace should
  cover it too.)
- **SpudDash pointed out once**, on the screen, never by the phone
  ringing (`docs/voice.md`: work is found): after your first fare's paid,
  or after two minutes without one. The first orders you see have the
  nearest kitchen in them (`SpudDash.nearest_first`).

## Next (updates)

1. 48 players a server, and the server taking over more (`design.md`).
2. Wanted levels 4 and 5 shared (the FIP's roadblocks and the helicopter
   are still each player's own).
3. Traffic and people on foot shared, so two players see the same bus.
4. Paint battles.
