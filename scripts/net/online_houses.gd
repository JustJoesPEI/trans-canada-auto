class_name OnlineHouses
extends RefCounted
## The town's houses (docs/persistent_town.md, "Houses"): the real ones a
## player can buy, one owner each, one house each. The list and the prices
## are shared/houses.json (tools/make_houses.gd), read by the game and the
## server both.
##
## Who owns what is kept where a car's spot is: in the owner's account
## ("house": {k, paid, since}), the one copy, which the server reads from
## every account when it starts and from each account as it changes. The
## town's own file (HOUSES_PATH) keeps only the tax sales under way.
##
## What the games see (Online.town_houses): k -> {o (the owner's town id),
## n (their name), since (unix)} for every owned house, and
## Online.town_listed: k -> {price, tax (true on a tax sale)} for the ones
## for sale now. Playing alone, Houses works the same out on its own.

const LIST_PATH := "res://shared/houses.json"
const TOWN_DIR := "user://town"
const HOUSES_PATH := "user://town/houses.json"
## How many houses are for sale at once (Joe, 2027-01-02: a few listed,
## like the real town), picked again every LIST_WEEK seconds.
const LISTED := 40
const LIST_WEEK := 7 * 24 * 3600
## An owner away this long loses the house to a tax sale (Joe, 2027-01-02).
const TAX_SALE_AFTER := 60 * 24 * 3600
## A tax sale's price, the first TAX_SALE_DAYS, and the taxes owed taken
## from what the old owner's paid when it sells.
const TAX_SALE_SHARE := 0.75
const TAX_SALE_DAYS := 7
const TAXES_OWED := 0.1
## What the agency gives you for one you sell back, of what you paid.
const SELL_BACK := 0.6
## A sold sign stays up this long with the new owner's name on it.
const SOLD_SIGN := 3 * 24 * 3600

static var _all: Dictionary = {}

## Tax sales under way: k -> {from (the old owner's account key), start
## (unix), paid (what they'd paid)}.
var tax := {}
## Every owned house: k -> {o, n, since, key (the account's)}.
var owned := {}


## Every house a player can buy: k -> {k, n, street, hood, area, floors,
## price, x, z, door: [x, z], road: [x, z]}.
static func all() -> Dictionary:
	if _all.is_empty():
		var j: Variant = JSON.parse_string(FileAccess.get_file_as_string(LIST_PATH)) if FileAccess.file_exists(LIST_PATH) else null
		if j is Dictionary:
			for h: Dictionary in (j as Dictionary).get("houses", []):
				_all[str(h["k"])] = h
	return _all


static func has(k: String) -> bool:
	return all().has(k)


static func address(k: String) -> String:
	var h: Dictionary = all().get(k, {})
	return "%s %s" % [h.get("n", "?"), h.get("street", "?")] if not h.is_empty() else "?"


## House `k`'s driveway: where its cars park, [[x, z, yaw], ...] (one or
## two; none for street parking). From the yards (TownDressing.drives).
static func drive(k: String) -> Array:
	var d: Variant = (all().get(k, {}) as Dictionary).get("drive", [])
	return d if d is Array else []


## m: a car this close to a driveway spot is parked in it.
const IN_DRIVE := 3.0


## Whether a car parked at `at` ({x, z}) is in the driveway of the house
## account `acct` owns. Its cars there aren't towed (OnlineTown.tow_if_away).
static func in_driveway(acct: Dictionary, at: Dictionary) -> bool:
	var h: Variant = acct.get("house", {})
	if not h is Dictionary or not at.has("x"):
		return false
	var p := Vector2(float(at["x"]), float(at["z"]))
	for sp: Array in drive(str((h as Dictionary).get("k", ""))):
		if p.distance_to(Vector2(float(sp[0]), float(sp[1]))) < IN_DRIVE:
			return true
	return false


static func price(k: String) -> int:
	return int((all().get(k, {}) as Dictionary).get("price", 0))


## The houses for sale at unix time `now`, with `owned` (k -> anything)
## taken and `tax` (as the var) on tax sale: k -> {price, tax}. The same
## LISTED for a whole week, picked from the ones nobody owns by a hash of
## the week, so every game and the server agree without being told.
static func listed_at(now: float, taken: Dictionary, tax_sales: Dictionary) -> Dictionary:
	var out := {}
	var week := int(now / LIST_WEEK)
	var keys: Array = []
	for k: String in all():
		if not taken.has(k) and not tax_sales.has(k):
			keys.append([("%d/%s" % [week, k]).hash(), k])
	keys.sort()
	for i in mini(LISTED, keys.size()):
		var k := str(keys[i][1])
		out[k] = {"price": price(k), "tax": false}
	for k: String in tax_sales:
		if has(k) and not taken.has(k):
			var early := now - float(tax_sales[k].get("start", 0.0)) < TAX_SALE_DAYS * 86400
			out[k] = {"price": int(roundf(price(k) * (TAX_SALE_SHARE if early else 1.0) / 1000.0)) * 1000, "tax": true}
	return out


func listed(now: float) -> Dictionary:
	return listed_at(now, owned, tax)


## What the games see of the owned houses.
func public() -> Dictionary:
	var out := {}
	for k: String in owned:
		out[k] = {"o": owned[k]["o"], "n": owned[k]["n"], "since": owned[k]["since"]}
	return out


## Account `key`'s house as it stands now (or none): true if that changed
## what the town has.
func set_owner(key: String, acct: Dictionary) -> bool:
	var was := ""
	for k: String in owned:
		if str(owned[k]["key"]) == key:
			was = k
	var h: Variant = acct.get("house", {})
	var k := str((h as Dictionary).get("k", "")) if h is Dictionary else ""
	if k != "" and (not has(k) or (owned.has(k) and str(owned[k]["key"]) != key)):
		k = "" # (not a house, or someone's first: theirs it stays)
	var entry := {"o": OnlineTown.oid(key), "n": str(acct.get("name", "")), "since": float((h as Dictionary).get("since", 0.0)) if h is Dictionary else 0.0, "key": key}
	if k == was and (k == "" or owned[k].hash() == entry.hash()):
		return false
	if was != "":
		owned.erase(was)
	if k != "":
		owned[k] = entry
		tax.erase(k)
	return true


## Whether account `acct` (key `key`) can buy house `k` now for what it's
## listed at: "" if so, or why not (the words a player reads).
func why_not_buy(key: String, acct: Dictionary, k: String, now: float) -> String:
	if not has(k):
		return "That's not a house we have on the books."
	var h: Variant = acct.get("house", {})
	if h is Dictionary and str((h as Dictionary).get("k", "")) != "":
		return "One house each. You'd have to sell %s first." % address(str(h["k"]))
	if owned.has(k):
		return "Sold. Somebody got there first, as somebody always does."
	var l: Dictionary = listed(now)
	if not l.has(k):
		return "It's not for sale this week."
	if int(acct.get("money", 0)) < int(l[k]["price"]):
		return "Short. The bank won't look at you without a job on paper."
	return ""


## Account `acct` buys `k` (why_not_buy said yes): the price taken, and the
## house in the account. What it cost, and the tax sale it came from ({} if
## none), so the server can pay the old owner.
func buy(key: String, acct: Dictionary, k: String, now: float) -> Dictionary:
	var cost := int((listed(now)[k] as Dictionary)["price"])
	acct["money"] = int(acct.get("money", 0)) - cost
	acct["house"] = {"k": k, "paid": cost, "since": now}
	var was: Dictionary = tax.get(k, {})
	tax.erase(k)
	set_owner(key, acct)
	return {"cost": cost, "tax": was}


## Account `acct` sells its house back to the agency: what it's paid (0 if
## it had none).
func sell(key: String, acct: Dictionary) -> int:
	var h: Variant = acct.get("house", {})
	if not h is Dictionary or str((h as Dictionary).get("k", "")) == "":
		return 0
	var got := int(roundf(float(h.get("paid", 0)) * SELL_BACK / 1000.0)) * 1000
	acct.erase("house")
	if str(acct.get("home", "")) == "house":
		acct["home"] = ""
	acct["money"] = int(acct.get("money", 0)) + got
	set_owner(key, acct)
	return got


## An account away TAX_SALE_AFTER loses its house to a tax sale: true if it
## did (the account changed: write it).
func tax_if_away(key: String, acct: Dictionary, seen: float, now: float) -> bool:
	var h: Variant = acct.get("house", {})
	if not h is Dictionary or str((h as Dictionary).get("k", "")) == "" or now - seen < TAX_SALE_AFTER:
		return false
	var k := str(h["k"])
	acct.erase("house")
	if str(acct.get("home", "")) == "house":
		acct["home"] = ""
	set_owner(key, acct)
	if has(k):
		tax[k] = {"from": key, "start": now, "paid": int(h.get("paid", 0))}
	return true


## What the old owner of a tax sale is paid when it sells for `cost`.
static func tax_sale_pays(cost: int) -> int:
	return int(roundf(cost * (1.0 - TAXES_OWED) / 100.0)) * 100


func read() -> void:
	tax = {}
	if not FileAccess.file_exists(HOUSES_PATH):
		return
	var j: Variant = JSON.parse_string(FileAccess.get_file_as_string(HOUSES_PATH))
	if j is Dictionary and (j as Dictionary).get("tax") is Dictionary:
		tax = j["tax"]
	else:
		push_warning("The town's houses were damaged; kept as .damaged")
		DirAccess.copy_absolute(ProjectSettings.globalize_path(HOUSES_PATH), ProjectSettings.globalize_path(HOUSES_PATH + ".damaged"))


func write() -> void:
	DirAccess.make_dir_recursive_absolute(TOWN_DIR)
	var f := FileAccess.open(HOUSES_PATH + ".tmp", FileAccess.WRITE)
	if f == null:
		push_warning("Couldn't write the town's houses")
		return
	f.store_string(JSON.stringify({"tax": tax}, "\t"))
	f.close()
	DirAccess.rename_absolute(ProjectSettings.globalize_path(HOUSES_PATH + ".tmp"), ProjectSettings.globalize_path(HOUSES_PATH))
