# The persistent town: the plan

How the town remembers what players did to it (Joe, 2027-01-02: the game
is an online world like GTA Online, and the town persists; `design.md`
"Decided"). This is the plan, worked out before it's built, so each step
can be polished as it lands. Questions for Joe are at the end; nothing
marked **(Joe?)** is built until he's answered.

## What's kept now, and where

| What | Kept where | Lasts |
|---|---|---|
| Money, what's been spent | The server, the account (`user://accounts/<hash>.json`) | For good |
| Cars owned, and where each was parked | The account (`GameState.vehicles`, `"parked"`), sent by the player's game | For good |
| Passes, the suite, home, markers bought | The account | For good |
| Street challenge records | The account (`GameState.records`) | For good, but only the player sees them |
| Ghosts of record runs | The player's own computer (`user://ghosts/`) | Lost on a new computer |
| What the player looks like | The player's own computer (`user://character.json`) | Lost on a new computer |
| A player's parked car, seen by others | Only by those in town when they got out (`OnlineRemote.parked`) | Gone when they leave |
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
   - Later: businesses and places players run that others use **(Joe?)**.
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
  (`LicencePlate`). Only the owner can get in.
- **Towed after a while** if the owner hasn't been on: after 3 days
  offline **(Joe?)**, to the impound; getting it back is free, as a tow
  already is. Keeps the streets from filling with cars nobody drives.
- A car parked where the street has since moved (a map change in a new
  build) is towed when the server starts, not left inside a building:
  each build checks every stored spot against the streets and ground
  (the same check `tools/make_recovery_spots.gd` uses for open ground).
- Cars in your own stalls stay yours alone to see, as now.

### When there's more than one server

For now there's one server, so one town. The store's written so it can
move into a database (the "small database on the same VPS" `design.md`
"Decided" already plans for accounts) without changing what's in it.
When a second server opens, the choice is whether it's the same town or
its own **(Joe?)**.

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
   computer is the same you.
3. **The town's store, and parked cars seen by everyone.** The first
   thing a player can see persist.
4. **Street records on shared boards.** Switches the street challenges
   on online too (`OnlineFeatures` "challenges"), once they're played
   through a server.
5. **Knocked posts and paint, kept a while.** Shared for everyone, and
   through a restart.
6. **Things players run in the town** **(Joe?)**, once the questions
   below are answered.

## Questions for Joe

1. **Can two players own the same place?** Now everyone can buy the same
   suite at the Gamma Prince Edward, each with their own stalls (as GTA
   Online does with apartments). Or should some places be one owner's
   only, so the town has landlords?
2. **How long does a car sit on the street** with its owner offline
   before it's towed? (Plan: 3 days.)
3. **Leaving while wanted:** do the stars wait for you when you come
   back, are they let go, or does the FIP mail you a fine?
4. **A second server:** the same town, shared, or a town of its own?
5. **Businesses:** which ones should players be able to run (a food
   truck, a tow company, a shop), and what do other players do there?
