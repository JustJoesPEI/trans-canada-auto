# Online: the first release

What the first online version of the game is, how it works, and how to run
the server. The full online design (48 players, events, paint battles) is
`docs/design.md`; this is the first step toward it, decided with Joe on
2026-12-30:

- **A dedicated server** (OVHcloud, Beauharnois, as `design.md` "Decided"):
  one always-on server, players click Play Online.
- **Up to 16 players** a server for the first release; 48 in an update.
- **What's in it:** the driving, the delivery jobs (SpudDash), and the
  police, plus anything else already polished alone. Everything else comes
  in updates.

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
| Your police chase | Your game | Your wanted stars on your name tag (shared police cars: next) |
| Money, your save | The server (`OnlineServer`, `OnlineAccount`) | |
| Jobs' pay | The server checks (`OnlineJobs`) | |

## The parts (`scripts/net/`)

- `online.gd` (autoload **Online**): the connection both ways and the
  calls between game and server. Play Online in the title menu joins.
- `online_server.gd`: the server's side: who's here, the relay (everyone's
  latest state to everyone, 20 a second), accounts in
  `user://accounts/` (one JSON per player, named by a hash of their game's
  token, `user://online.cfg`), money with an earn limit outside checked jobs.
- `online_state.gd`: the state each game sends 20 times a second (about 60
  bytes on foot, 70 driving).
- `online_world.gd`, `online_remote.gd`: the other players in your town,
  smoothed between states (a Hermite curve between positions and speeds),
  name tags, the word when someone arrives or leaves.
- `online_account.gd`: GameState holds the server's copy of your account
  while online; your save on your own machine is left alone, for playing
  alone. Money online and money alone are separate.
- `game_pause.gd`: online, a menu holds you (your car on its handbrake)
  instead of stopping the game; the town keeps going round you.
- `online_lines.gd`: the words (waiting on Joe, `docs/voice.md`).

## Running a server

On the server machine, with the Linux build:

    tools/run_server.sh [--port=24680] [--players=16]

or, from a copy of the repository with Godot 4.7:

    godot --headless --path . res://scenes/net/server.tscn -- --server

It listens on **UDP 24680**. A game and a server must be the same build
(the version in the menu's corner): the server turns away any other.

## Checking it

    godot --headless --fixed-fps 60 --path . --script res://tools/net_check.gd

starts a server and two test players (`tools/net_bot.gd`, one driving, one
walking) on this machine, loads the town, joins, and checks the join, the
others drawn and moving smoothly, money through the server, the menu's
hold, that they heard us, and the leave. `net_bot.gd` on its own fills a
server with made-up players to try it with more.

## Next

1. Profiles and money (done with the join), SpudDash pay checked by the
   server.
2. The police: each wanted player's chase shared with the players near
   them; levels 1 to 3 for the first release.
3. Other players on the map and minimap; find your own house (an address
   search on the map).
4. The Linux server build in CI, and the server set up on OVHcloud.
