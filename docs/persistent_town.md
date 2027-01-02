# The persistent town: the plan

How the town remembers what players did to it (Joe, 2027-01-02: the game
is an online world like GTA Online, and the town persists; `design.md`
"Decided"). This is the plan, worked out before it's built, so each step
can be polished as it lands. Questions for Joe are at the end; nothing
marked **(Joe?)** is built until he's answered. Joe's answers to the
first round (2027-01-02) are in "Decided" at the end.

## What's kept now, and where

| What | Kept where | Lasts |
|---|---|---|
| Money, what's been spent | The server, the account (`user://accounts/<hash>.json`) | For good |
| Cars owned, and where each was parked | The account (`GameState.vehicles`, `"parked"`), sent by the player's game | For good |
| Passes, the suite, home, markers bought | The account | For good |
| Street challenge records | Yours in the account (`GameState.records`); everyone's best on each board in the town's file (`user://town/records.json`, step 4) | For good |
| Ghosts of record runs | The player's own computer (`user://ghosts/`) | Lost on a new computer |
| What the player looks like | The account, and a copy on the player's computer (`user://character.json`) | For good (step 2) |
| A player's parked car, seen by others | Everyone, whether its owner's on or not (`OnlineTown`, `OnlineParked`; step 3) | Till it's moved, or towed 3 days after its owner was last on |
| Knocked-over posts (`Breakaway`) | Each game its own | Until that game's chunk is rebuilt |
| Paint on cars and walls (`PaintSplats`) | Each game its own | Until the game closes |
| Wanted level | The player's game; shown to others | Until they leave |
| The town's clock | The server (`GameClock`) | Shared already |

So the account already persists. The town doesn't: nothing one player
does to it is still there for anyone else once they've gone, and nothing
survives the server restarting for a new build (every push to `main`).
There were no backups of the accounts until step 1 below.

## What the persistent town keeps

Three kinds of thing, kept three ways:

1. **Yours, wherever you are** (in your account). Everything you own or
   earned: money, cars, places, records, and now also **your look** and
   **your record ghosts** (moved off your computer onto the server).
2. **The town's, for good** (in the town's store, on the server). What
   other players find when they come into town:
   - **Everyone's parked cars.** Your car stays where you left it, seen by
     everyone, whether you're on or not. It's the everyday proof the
     town is shared: you park on Kent Street, log off, and someone drives
     past it that evening.
   - **The street records.** Each spot's board shows the town's best,
     with real player names (the made-up locals fill the board until
     players beat them). "The town is the leaderboard" (section 8½),
     now for real.
   - **Who owns which house** (below, "Houses"): a real house on a real
     street, one owner, for everyone to see.
   - Later: businesses players run that others use (not designed yet).
3. **The town's, for a while** (in the town's store, with a clock on
   each). Kept through a restart, gone on their own:
   - **Knocked-over posts:** down for everyone, stood back up about 10
     minutes after, when nobody's near (already the plan in `design.md`
     section 1, "Things knocked over").
   - **Paint on walls and event sites:** the mess level section 3
     describes, washed off by the timers there (and rain, once it's in).

Not kept: traffic, people on foot, the police cars themselves. They're
made fresh round whoever's there, as now.

## How it works

### The town's store

A new part of the server, `OnlineTown` (`scripts/net/online_town.gd`),
beside the accounts: `user://town/`, one JSON file per kind
(`parked.json`, `records.json`, `down.json`, `paint.json`), written the
way accounts are (a `.tmp` swapped in, within a quarter second of a
change, so a restart for a new build loses nothing). Each entry says
whose it is (the account hash, never the token) and when it changed.

*As built for the parked cars (step 3):* a car's spot isn't copied into
a file of the town's. It's kept where it always was, in its owner's
account (`"parked"`), and `OnlineTown` reads it from every account when
the server starts and from each save as it arrives: one copy of where a
car is, not two to disagree. Accounts now keep `"seen"`, when their
owner was last on. The files under `user://town/` start with the next
thing the town keeps that isn't anyone's (records, posts, paint).

On joining, a game is sent the town as it is (everyone's parked cars,
the boards, what's down, the paint near them), then each change as it
happens. Parked cars are few (one street space a player, plus stalls
that only their owner sees), so all of them go at once; paint goes by
distance, like players' states do.

The server decides what goes in the store, as it does with money. A
game says "parked here", "knocked this post at this speed", "ran this
time"; the server checks it's possible (the car's theirs and was last
seen there; the post was near their car; the run's time matches what
`OnlineJobs` saw of the trip) and keeps it, or doesn't.

### Cars left on the street

- Seen by everyone, locked, solid, with the owner's plate
  (`LicencePlate`). Only the owner can get in. *Built:* the server sends
  every game the whole list on joining (`Online._town_cars`, with which
  are ours), then each car new, moved or gone. `OnlineParked` draws the
  24 nearest within 250 m, held where they stand like another player's
  parked car, so a bump can't move one in one game and not the others.
  Not drawn: our own (OwnedCars has them), one its owner's in or just
  got out of (their `OnlineRemote` has it), and one that would stand
  inside another car (the first cars that never left the Visitor
  Centre: one of them shows).
- **A save can't move a car across town:** a car said to be parked
  somewhere new has to be within 60 m of where the server last saw its
  owner, or it keeps its old spot (`OnlineTown.check_spots`).
- **Towed after a while** if the owner hasn't been on: after 3 days
  offline (Joe, 2027-01-02), to the impound; getting it back is free, as a tow
  already is. Keeps the streets from filling with cars nobody drives.
  *Built:* when the server starts and every 10 minutes
  (`OnlineTown.tow_if_away`; an account from before `"seen"` counts from
  when its file was last written).
- *Still to build:* a car parked where the street has since moved (a map change in a new
  build) is towed when the server starts, not left inside a building:
  each build checks every stored spot against the streets and ground
  (the same check `tools/make_recovery_spots.gd` uses for open ground).
- Cars in your own stalls stay yours alone to see, as now.

### When there's more than one server

**One town, whatever the number of servers** (Joe, 2027-01-02: "same
map"). A second server is more room in the same Charlottetown, not a
copy of it: your house is yours on every server, and the boards are the
same boards. For now there's one server, so the store is files on it.
Before a second server opens, the store moves into one database both
servers use (the "small database on the same VPS" `design.md`
"Decided" already plans for accounts), with the same entries in it.

What's shared between servers is what lasts: owners, houses, records,
cars left parked by someone who's offline. What's only on the server
you're on is what moves: the players driving, a car someone's just got
out of, posts knocked down, paint. A car you park stays on your server
while you're on it; once you leave, it's in every server's town.

### Houses

Joe's idea (2027-01-02): **buy a real house.** Charlottetown has about
1,400 of them in the game already, each with its real number and street
(`data/city/addresses.json`, kind "home": 1,415 of the 1,689 addresses,
the ones SpudDash delivers to). It's the town pillar and the persistent
town in one: your place is somewhere real, everyone can drive past it,
and there are enough for the game to grow into.

How it works, to start with:

- **One owner a house.** Bought from a lawn sign in front of it (a real
  estate sign, with the price in the lettering) or on the phone, under a
  made-up agency. Once it's sold, the sign says so, with the new owner's
  name on it for a while, then the mailbox carries it.
- **Priced by the house:** its size (the building's footprint and
  floors) and its neighbourhood, from a starter bungalow to a big house
  in Brighton; a parkade pass and the suite stay the cheap way in.
- **What it gives you:** home (you start the game in your driveway), the
  driveway and any garage as storage spaces for your cars (counted from
  the driveway on the map), and the door as a counter (change clothes,
  make it home, sell it). No interiors to begin with: the door's a menu,
  like the suite's desk.
- **Other players see it's yours:** your name on the mailbox, your cars
  in the driveway, your house marked on your friends' maps.
- **Rules to keep it honest:** SpudDash still delivers to owned houses
  (a player's house can be an order's door); the police can still chase
  you up your own driveway.
- **Selling:** back to the agency for part of the price, like a car.
- **Tax sale** (Joe, 2027-01-02): an owner who hasn't been on in 2
  months loses the house to a tax sale. A "Tax Sale" sign goes on the
  lawn and it's for sale to anyone, cheaper than usual for a week, then
  at its price. The owner's cars in the driveway go to the impound (free
  to get back), and they're paid what it sold for less the taxes owed: a
  letter in their mail on the phone when they're back says so. Coming
  back after a long while costs you the house, not everything.
- **How many:** one house each to start with (Joe, 2027-01-02). Over time the town has far more accounts than players online,
  and every server shares one town: with no limit, the players with the
  most money would buy up the good streets and a new player would find
  nothing left. One each keeps houses for living in. We watch how fast
  they go and raise it later if there are plenty left (a second house as
  a rental you collect rent on is a business idea, for when businesses
  are designed).

### Apartments

The 56 apartment buildings (kind "apartments" in the addresses) are the
cheap way to a place of your own, and the first home for a new player.
Decided with Joe (2027-01-02):

- **Rented, not bought.** A unit's rent comes out of your money every
  game week, automatically. Cheaper to start than a house, but it never
  stops. Miss a week's rent and a notice goes on the door (and in your
  mail); miss the next and you're out, your things left with the
  building's super. Renting out means nobody hangs on to a unit they
  don't use, so apartments never run out the way houses could; no tax
  sale needed.
- **Units from the building:** its floors and footprint say how many
  (a three-storey walk-up has 6, a big block 20). Many players share a
  building.
- **The buzzer board at the door** lists every tenant by name, a
  lettering piece that changes as players come and go; you can see who
  lives where.
- **One parking spot each** in the building's lot, marked with the unit
  number; the street for the rest. A house's driveway is the step up.
- **The door's a menu,** as a house's: change clothes, make it home,
  pay ahead, give notice.
- **One unit each, as well as a house,** so a player can keep a flat
  downtown and a house out in the suburbs.
- Later, with businesses: a player buying a whole building and being
  the landlord (setting the rent, fixing the buzzer), parked till then.

### Backups

Before any of this: a copy of `accounts/` and `town/` every night on the
server, the last 14 kept, and one before each new build starts
(`tools/server/deploy.sh`). A persistent town is a thing people can lose.

### Checking it

`tools/online_play_check.gd -- --only=town`: a player parks and leaves,
a second joins and sees the car; the server stops and starts again, and
the car, a record and a knocked post are still there; a car parked where
a street's been moved is towed; a post stands back up on time. Run by CI
like the rest of it.

## Build order

Each step is finished, played online and shown to Joe before the next.

1. **Backups.** Nightly and before each deploy. *Built (2027-01-02):*
   `tools/server/backup.sh`, on the server itself (`docs/online.md`,
   "Backups"). A copy off the server is still to do.
2. **Your look and ghosts in your account.** Small, and it means a new
   computer is the same you. *Look built (2027-01-02):* the account keeps
   it (`"look"`, set only by `Online.send_look`, never by the save); on
   joining, the account's look is what everyone sees and what you wear,
   and it's copied to this computer; a look with no account behind it
   becomes the account's. Changing in the wardrobe or the creator online
   goes to the account and to everyone in town at once
   (`online_play_check.gd -- --only=look`). The ghosts move with step 4,
   the shared boards, since the street challenges are off online until
   then.
3. **The town's store, and parked cars seen by everyone.** The first
   thing a player can see persist. *Built (2027-01-02):* above, "Cars
   left on the street" (`online_play_check.gd -- --only=town`). Still to
   do: towing a car the map moved out from under.
4. **Street records on shared boards.** Switches the street challenges
   on online too (`OnlineFeatures` "challenges"), once they're played
   through a server. *Boards built (2027-01-02):* a new best is sent to
   the server (ask `"record"`), which puts it on the spot's board if it
   believes it (`OnlineTown.believe`), keeps each board's 10 best, one
   row a player, in `user://town/records.json`, and tells everyone. Each
   game puts everyone else's on the board with the locals
   (`Activities.board`), so the phone's Records app and the beat card
   ("Ahead of Dana now") name real players. Checked by
   `online_play_check.gd -- --only=records`.
   - **What the server believes.** It has no map (the server build
     leaves out `data/`), so it can't see the spots: it checks a go
     against the last six minutes of what it saw of the player. A speed
     is no faster than they were seen going in the last 5 s; a jump no
     further than they were seen to travel in the last 8 s; a time at
     least 5 s, moving the whole of it, no faster on average than they
     were seen going. **Not caught yet:** a made-up shorter time on a run
     or race driven at a believable speed, since the server doesn't know
     how long the route is. Catching that needs the spots on the server
     (`data/activities.json` and the streets in the server build), before
     the boards matter for prizes.
   - **On online** (Joe, 2027-01-02): the challenges and the Records app
     are in the online game (`OnlineFeatures` "challenges";
     `online_play_check.gd -- --only=challenge` drives through a speed
     display and finds itself on the board).
   - **Still to do:** the ghosts (a best run's ghost kept on the server,
     so you can race someone else's).
5. **Houses and apartments.** Buying a house, the lawn signs, the
   mailbox, the driveway as storage, home in the driveway, the tax sale;
   renting a unit, the buzzer board, the rent. After step 3, since a house is what
   your parked cars come home to.
   *Houses built, and on online (Joe, 2027-01-02; `OnlineFeatures`
   "houses"):*
   - **The list:** `shared/houses.json` (`tools/make_houses.gd`, from
     the addresses): the 1,042 houses inside the play area, priced the
     same way each: a base, plus the floor area (footprint by floors,
     the floors from the lidar's wall height) at a rate for the
     neighbourhood, from $85,000 to $400,000, the middle one $160,000
     (Brighton the dearest, then downtown). In `shared/`, since the
     server build leaves out `data/`.
   - **Listed** (Joe: a few at a time, like the real town): 40 a week,
     picked from the ones nobody owns by a hash of the week, so the
     server and every game agree without being told; the tax sales on
     top. **Over Asking Realty** (made up; searched) has the signs.
   - **The lawn sign** is the counter: walk up and buy it. Sold, it says
     SOLD with the new owner's name for 3 days, then the owner's name
     goes on a board by the door. The door's your counter: make it home
     (you start in the driveway), change clothes, sell it back for 60%
     of what you paid.
   - **The Listings app** on the phone: yours, and the week's, cheapest
     first, with a waypoint to each.
   - **The server decides** (`OnlineHouses`, `scripts/net/online_houses.gd`):
     one house each, the money taken and the house put in the account
     together, everyone told (`Online.town_houses`, `town_listed`). Who
     owns which is kept in each owner's account (`"house"`, a server
     key), like a car's spot: one copy.
   - **Tax sale:** an owner away 60 days loses it (checked with the
     cars, every 10 minutes); it's listed with a TAX SALE sign at 75%
     for a week, then at its price, and when it sells the old owner is
     paid that less 10% taxes, with a letter in their account.
   - Checked by `tools/houses_check.gd` (alone: the sign, buying, the
     door, home, the driveway, one each, the app, selling) and
     `online_play_check.gd -- --only=houses` (through a server: someone
     else's can't be bought, a tax sale listed cheap, bought, the old
     owner paid with a letter, a car in an away owner's driveway left
     and the tax sale's impounded, a second refused, sold back).
   - **The driveway** (2027-01-02): where the town's yards already put
     it (`TownDressing._yard`: the side with room, the fence's gap, the
     bins at its end), one spot beside the house and one in front of
     that where the lawn's deep enough, noted in the list as `"drive"`
     (825 of the 1,042 houses have one, 628 room for two; the rest are
     street parking, and the listing says so). Each spot is a space for
     one more car (`GameState.storage_spaces`). A car there is just
     parked, so everyone sees it as any car on the street, but the
     server never tows it (`OnlineHouses.in_driveway`); a tax sale takes
     the house first, so its driveway's cars then go to the impound.
     Pull up in a car of yours and the card parks it there.
   - **Still to do:** the letters shown in a mail app, your house on
     your friends' maps, and the apartments.
6. **Leaving while wanted** (below, "Decided").
7. **Knocked posts and paint, kept a while.** Shared for everyone, and
   through a restart.
8. **The shared database**, before a second server opens.
9. **Businesses players run**, once they're designed.

## Decided

Joe's answers, 2027-01-02:

1. **Owning places:** real houses, one owner each (above, "Houses").
   Parkade passes and the suite stay as they are: everyone can buy the
   same one.
2. **A car on the street** with its owner offline is towed after 3 days.
3. **Leaving while wanted:** quitting with stars up asks first, with a
   warning that the fine will be mailed to you; quit anyway and it's
   taken from your money (the server's, so quitting can't dodge it), and
   it's waiting in your mail on the phone when you're back. The stars
   don't wait for you. The warning and the letter are words for
   `docs/voice.md` (the FIP's running jokes, `design.md` section 7).
   The server can't tell a quit from a game closed some other way (a
   crash, pulling the plug), so any leaving with stars up is fined, or
   closing the game would dodge it; the warning is for the quit in the
   menu. Back within 5 minutes of a crash or lost connection and the
   fine's torn up.
4. **A second server** is the same town (above, "When there's more than
   one server").
5. **Businesses:** not designed yet.
6. **Houses left alone:** no login for 2 months and the house goes to a
   tax sale (above, "Houses").
7. **How many:** one house each to start with, and one rented apartment
   as well (above, "Houses" and "Apartments").
