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
		var mods: Variant = v.get("mods", {})
		lot.append({"model": str(v.get("model", "")), "paint": str(v.get("paint", "808080")), "owner": "local",
			"plate": str(v.get("plate", "")), "session": int(acct.get("session", 0)),
			"parts": (mods as Dictionary).get("parts", []) if mods is Dictionary else [], "garage_id": str(v.get("id", ""))})
		v["stored"] = ImpoundLot.STORED
		v["parked"] = {}
		towed = true
	acct["impounded"] = lot
	return towed
