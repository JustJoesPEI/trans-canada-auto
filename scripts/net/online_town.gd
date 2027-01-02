class_name OnlineTown
extends RefCounted
## The town as the server keeps it between sessions (docs/persistent_town.md):
## for now, everyone's cars left on the street, seen by everyone whether
## their owner's on or not, and towed after TOW_AFTER with the owner away.
##
## A car's spot is kept where it always was, in its owner's account
## (GameState.vehicles, "parked"): the town reads it from every account when
## the server starts, and from each save as it comes in (OnlineServer.ask),
## so there's one copy of where a car is, not two to disagree.
##
## What the games see of a car (OnlineParked draws them): {k, o, n, m, p,
## pl, parts, x, y, z, yaw}: its key ("<owner>/<vehicle id>"), the owner's
## id for the town (o: a hash of their account's, never the account's own,
## which the bans and the log use), their name, the model, the paint
## (html), the plate, the custom shop's parts, and where it stands.

## Seconds an owner can be away before their cars on the street are towed
## to the impound, free to get back (Joe, 2027-01-02: three days).
const TOW_AFTER := 3 * 24 * 3600
## How far from where the server last saw its owner a car can be said to be
## parked (m): a save can't move a car across town.
const PARK_REACH := 60.0

## Every car on the street: key -> what the games see (above).
var cars := {}


## The id the town knows an account by, from its file's name.
static func oid(account_key: String) -> String:
	return account_key.sha256_text().substr(0, 12)


## An account's cars on the street, as the games see them.
static func entries_of(owner: String, acct: Dictionary) -> Dictionary:
	var out := {}
	var list: Variant = acct.get("vehicles", [])
	if not list is Array:
		return out
	for v: Variant in list:
		if not v is Dictionary or str(v.get("stored", "")) != "":
			continue
		var at: Variant = v.get("parked", {})
		if not at is Dictionary or not (at as Dictionary).has("x") or not CarModels.has_model(str(v.get("model", ""))):
			continue
		var mods: Variant = v.get("mods", {})
		var parts: Variant = (mods as Dictionary).get("parts", []) if mods is Dictionary else []
		# (The plate as OwnedCars gives it: a car bought before plates were
		# kept has one made from its id, the same in every game.)
		var k := "%s/%s" % [owner, str(v.get("id", ""))]
		out[k] = {"k": k, "o": owner, "n": str(acct.get("name", "")), "m": str(v["model"]),
			"p": str(v.get("paint", "808080")), "pl": str(v.get("plate", LicencePlate.for_id(str(v.get("id", ""))))).left(8),
			"parts": parts if parts is Array else [],
			"x": float(at["x"]), "y": float(at["y"]), "z": float(at["z"]), "yaw": float(at.get("yaw", 0.0))}
	return out


## An account's cars as they are now: [the ones new or moved, the keys of
## the ones gone], for telling the games.
func set_owner(owner: String, acct: Dictionary) -> Array:
	var now := entries_of(owner, acct)
	var changed: Array = []
	var gone: Array = []
	for k: String in cars.keys():
		if (cars[k] as Dictionary)["o"] == owner and not now.has(k):
			cars.erase(k)
			gone.append(k)
	for k: String in now:
		if cars.get(k) != now[k]:
			cars[k] = now[k]
			changed.append(now[k])
	return [changed, gone]


## Every car on the street.
func list() -> Array:
	return cars.values()


## A save's cars checked against the account's: a car said to be parked
## somewhere new has to be near where the server last saw its owner
## (`seen_at`, INF if nowhere yet); if not, it keeps its old spot.
static func check_spots(old: Variant, new: Variant, seen_at: Vector3) -> void:
	if not old is Array or not new is Array:
		return
	var before := {}
	for v: Variant in old:
		if v is Dictionary:
			before[str(v.get("id", ""))] = v
	for v: Variant in new:
		if not v is Dictionary or not (v as Dictionary).get("parked") is Dictionary:
			continue
		var at: Dictionary = v["parked"]
		if not at.has("x"):
			continue
		var was: Dictionary = before.get(str(v.get("id", "")), {})
		var was_at: Variant = was.get("parked", {})
		var p := Vector3(float(at["x"]), float(at["y"]), float(at["z"]))
		if was_at is Dictionary and (was_at as Dictionary).has("x"):
			var q := Vector3(float(was_at["x"]), float(was_at["y"]), float(was_at["z"]))
			if p.distance_to(q) < 2.0:
				continue
		if seen_at.is_finite() and p.distance_to(seen_at) <= PARK_REACH:
			continue
		# Not believed: where it was (or, a car never parked, not on the street).
		v["parked"] = (was_at as Dictionary).duplicate() if was_at is Dictionary else {}


## Tows an account's cars on the street to the impound if its owner's been
## away longer than TOW_AFTER (`seen`: when they were last on, unix). Free
## to get back, as a car towed in an earlier session is (ImpoundLot). True
## if it towed any.
static func tow_if_away(acct: Dictionary, seen: float, now: float) -> bool:
	if seen <= 0.0 or now - seen < TOW_AFTER or not acct.get("vehicles") is Array:
		return false
	var towed := false
	var lot: Array = acct["impounded"] if acct.get("impounded") is Array else []
	for v: Variant in acct["vehicles"]:
		if not v is Dictionary or str(v.get("stored", "")) != "":
			continue
		var at: Variant = v.get("parked", {})
		if not at is Dictionary or not (at as Dictionary).has("x"):
			continue
		# (In their own driveway: it stays. A tax sale takes the house first.)
		if OnlineHouses.in_driveway(acct, at):
			continue
		var mods: Variant = v.get("mods", {})
		lot.append({"model": str(v.get("model", "")), "paint": str(v.get("paint", "808080")), "owner": "local",
			"plate": str(v.get("plate", "")), "session": int(acct.get("session", 0)),
			"parts": (mods as Dictionary).get("parts", []) if mods is Dictionary else [], "garage_id": str(v.get("id", ""))})
		v["stored"] = ImpoundLot.STORED
		v["parked"] = {}
		towed = true
	acct["impounded"] = lot
	return towed


# --- the street records --------------------------------------------------------------------------
#
# Each street challenge's board (Activities), with the best of everyone who's
# had a go at it online: spot id -> [{o, n, v, car, t}], best first, one row
# a player (their best), BOARD_KEEP of them. Kept in the town's own file,
# RECORDS_PATH, since a board is nobody's in particular. The games put them
# on the boards with the made-up locals (Activities.board).

const TOWN_DIR := "user://town"
const RECORDS_PATH := "user://town/records.json"
## Rows kept on each board.
const BOARD_KEEP := 10
## The most boards (there are 19 spots; a game can't make up thousands).
const BOARDS_MOST := 64

## spot id -> rows, best first.
var boards := {}


## True if a higher value is better at spot `id` (Activities.higher_wins,
## by the spot's id, since the server has no map: speed displays and jumps).
static func higher_wins(id: String) -> bool:
	return id.begins_with("trap_") or id.begins_with("jump_")


## A spot id a game could mean: letters, digits and underscores, with one
## of the spots' own beginnings.
static func spot_ok(id: String) -> bool:
	if id.length() > 40 or id.length() < 4:
		return false
	for pre in ["trap_", "jump_", "run_", "race_", "loop_", "mud_"]:
		if id.begins_with(pre):
			var rest := id.trim_prefix(pre)
			for c in rest:
				if not (c >= "a" and c <= "z") and not (c >= "0" and c <= "9") and c != "_":
					return false
			return rest != ""
	return false


func read_boards() -> void:
	boards = {}
	if not FileAccess.file_exists(RECORDS_PATH):
		return
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(RECORDS_PATH)) == OK and json.data is Dictionary:
		for id: String in json.data:
			if spot_ok(id) and json.data[id] is Array:
				boards[id] = json.data[id]
	else:
		push_warning("The town's records were damaged; kept as .damaged")
		DirAccess.copy_absolute(ProjectSettings.globalize_path(RECORDS_PATH), ProjectSettings.globalize_path(RECORDS_PATH + ".damaged"))


func write_boards() -> void:
	DirAccess.make_dir_recursive_absolute(TOWN_DIR)
	var f := FileAccess.open(RECORDS_PATH + ".tmp", FileAccess.WRITE)
	if f == null:
		push_warning("Couldn't write the town's records")
		return
	f.store_string(JSON.stringify(boards, "\t"))
	f.close()
	DirAccess.rename_absolute(ProjectSettings.globalize_path(RECORDS_PATH + ".tmp"), ProjectSettings.globalize_path(RECORDS_PATH))


## A go the server believes: on the board if it's the owner's best there and
## good enough for it. True if the board changed.
func put_on_board(id: String, owner: String, name: String, value: float, car: String) -> bool:
	if not boards.has(id) and boards.size() >= BOARDS_MOST:
		return false
	var rows: Array = boards.get(id, [])
	var hi := higher_wins(id)
	for i in rows.size():
		if str(rows[i].get("o", "")) == owner:
			var was := float(rows[i].get("v", 0.0))
			if (value <= was) if hi else (value >= was):
				if str(rows[i].get("n", "")) == name:
					return false
				rows[i]["n"] = name # (the same best, under the name they go by now)
				return true
			rows.remove_at(i)
			break
	rows.append({"o": owner, "n": name, "v": snappedf(value, 0.01), "car": car.left(40), "t": int(Time.get_unix_time_from_system())})
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a["v"]) > float(b["v"]) if hi else float(a["v"]) < float(b["v"]))
	if rows.size() > BOARD_KEEP:
		var cut: Dictionary = rows[BOARD_KEEP]
		rows.resize(BOARD_KEEP)
		if str(cut.get("o", "")) == owner:
			boards[id] = rows
			return false # not good enough for the board
	boards[id] = rows
	return true


## Whether what the server saw of a player fits a go they say they had:
## `trail` is [[msec, position, speed], ...] oldest first, the last two
## minutes of what their game sent (OnlineServer). "" if it fits, or why
## not (for the log).
##
##   trap_   the speed: no more than the fastest they were seen going in the
##           last 5 s, and a little (the display catches the peak between
##           states)
##   jump_   the distance: no further than they were seen to go over the
##           last 8 s, and a little
##   the rest  a time: at least 5 s, with them seen moving the whole of it,
##           and no faster on average than they were seen to go
static func believe(id: String, value: float, trail: Array, now_ms: int) -> String:
	if not is_finite(value) or value <= 0.0:
		return "not a number"
	if trail.size() < 4:
		return "not seen"
	if id.begins_with("trap_"):
		var fastest := 0.0
		for t: Array in trail:
			if now_ms - int(t[0]) <= 5000:
				fastest = maxf(fastest, float(t[2]))
		return "" if value / 3.6 <= fastest * 1.1 + 2.0 else "%.0f km/h, seen at %.0f" % [value, fastest * 3.6]
	if id.begins_with("jump_"):
		var furthest := 0.0
		var start: Vector3 = Vector3.INF
		for t: Array in trail:
			if now_ms - int(t[0]) > 8000:
				continue
			var p: Vector3 = t[1]
			if start == Vector3.INF:
				start = p
			furthest = maxf(furthest, Vector2(p.x - start.x, p.z - start.z).length())
		return "" if value <= furthest + 6.0 and value < 250.0 else "%.1f m, seen to go %.1f" % [value, furthest]
	if value < 5.0:
		return "%.2f s is too short" % value
	var from := now_ms - int(value * 1000.0)
	if int(trail[0][0]) > from + 1500:
		return "%.1f s, seen for %.1f" % [value, (now_ms - int(trail[0][0])) / 1000.0]
	var dist := 0.0
	var last: Vector3 = Vector3.INF
	var fastest := 0.0
	for t: Array in trail:
		if int(t[0]) < from - 1000:
			continue
		var p: Vector3 = t[1]
		if last != Vector3.INF:
			dist += p.distance_to(last)
		last = p
		fastest = maxf(fastest, float(t[2]))
	# Moving the whole time (no "time" taken parked), and never faster than seen.
	return "" if dist >= value * 3.0 and dist / value <= fastest * 1.1 + 2.0 else "%.1f s over %.0f m" % [value, dist]
