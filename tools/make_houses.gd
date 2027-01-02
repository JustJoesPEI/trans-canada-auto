extends SceneTree
## Writes shared/houses.json: every house in the play area a player could
## buy (docs/persistent_town.md, "Houses"), with its price, for the game
## and the server both (the server build leaves out data/, so the list is
## in shared/, where both find it).
##
##   godot --headless --path . --script res://tools/make_houses.gd
##
## From the addresses (data/city/addresses.json, tools/make_addresses.py:
## kind "home", inside the play area), each as {k (the building's OSM id),
## n, street, hood, area (m2 of footprint), floors, price, x, z, door,
## road, drive}. Run it again after make_addresses.py, and after changing
## the yards (TownDressing: drive is its driveway, [[x, z, yaw], ...], where
## the house's cars park, worked out as the town's yards are; [] for a
## house with none, and street parking).
##
## The price, the same way for every house: a base, plus its floor area
## (footprint by floors, the floors from the lidar's wall height) at a rate
## for its neighbourhood (HOOD_RATE), to the nearest $5,000, from PRICE_MIN
## to PRICE_MAX. Joe's economy (docs/design.md 6½): the suite is $40,000
## and an evening or two, the warehouse $120,000 and a few weekends, so a
## starter house is a week of evenings and a big one in Brighton a project.

const OUT := "res://shared/houses.json"
const BASE := 35000.0
const PER_M2 := 620.0
const PRICE_MIN := 80000
const PRICE_MAX := 400000
## Dearer or cheaper than the rest, by neighbourhood (map_config.json's
## names; "Downtown" is the heritage district round the origin).
const HOOD_RATE := {
	"Brighton waterfront": 1.8, "Brighton": 1.55, "Downtown": 1.35, "Avonlea streets": 1.2,
	"Parkdale": 1.15, "Spring Park": 1.15, "Sherwood flower streets": 1.1,
	"Southport and Stratford": 0.95,
}


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	await process_frame
	var world: WorldBuilder = main.get_node("World")
	if not world.is_built:
		await world.built
	var cfg: Dictionary = world.data.config
	var hoods: Array = []
	for key: String in cfg.get("neighbourhoods", {}):
		var h: Variant = cfg["neighbourhoods"][key]
		if key.begins_with("_") or not h is Dictionary or not (h as Dictionary).has("centre"):
			continue
		var c: Array = h["centre"]
		hoods.append({"name": key, "at": world.data.projection.to_ground(float(c[1]), float(c[0])), "r": float(h.get("radius_m", 300.0))})
	var heritage := float(cfg.get("heritage_district_m", 900.0))
	var drives := _drives(world)
	var out: Array = []
	var by_hood := {}
	for a: Dictionary in Addresses.load_for(world).all:
		if str(a["kind"]) != "home" or str(a.get("id", "")) == "":
			continue
		var at := Vector2(float(a["x"]), float(a["z"]))
		var hood := "Downtown" if at.length() < heritage else ""
		var best := INF
		for h: Dictionary in hoods:
			var d := at.distance_to(h["at"])
			if d < float(h["r"]) and d < best and hood == "":
				best = d
				hood = str(h["name"])
		if hood == "":
			hood = "Charlottetown"
		var wall := float(a.get("h", 0.0))
		var floors := 1.5 if wall <= 0.0 else clampf(roundf(wall / 2.8), 1.0, 3.0)
		var area := maxf(40.0, float(a.get("area", 100.0)))
		var price := clampi(int(roundf((BASE + area * floors * PER_M2 * float(HOOD_RATE.get(hood, 1.0))) / 5000.0)) * 5000, PRICE_MIN, PRICE_MAX)
		var door: Vector2 = a["door"]
		var road: Vector2 = a["road"]
		out.append({"k": str(a["id"]), "n": str(a["n"]), "street": str(a["street"]), "hood": hood, "area": roundi(area),
			"floors": floors, "price": price, "x": snappedf(at.x, 0.1), "z": snappedf(at.y, 0.1),
			"door": [snappedf(door.x, 0.1), snappedf(door.y, 0.1)], "road": [snappedf(road.x, 0.1), snappedf(road.y, 0.1)],
			"drive": drives.get(str(a["id"]), [])})
		by_hood[hood] = by_hood.get(hood, []) + [price]
	var f := FileAccess.open(OUT, FileAccess.WRITE)
	f.store_string(JSON.stringify({"_comment": "Every house a player can buy, and its price (docs/persistent_town.md, \"Houses\"). Made by tools/make_houses.gd from data/city/addresses.json: don't edit by hand, run it again. In shared/ because the server reads it too.",
		"houses": out}, "", false) + "\n")
	f.close()
	var with := out.filter(func(h: Dictionary) -> bool: return not (h["drive"] as Array).is_empty()).size()
	var two := out.filter(func(h: Dictionary) -> bool: return (h["drive"] as Array).size() >= 2).size()
	print("HOUSES driveways: %d of %d (%d with room for two)" % [with, out.size(), two])
	var prices: Array = out.map(func(h: Dictionary) -> int: return int(h["price"]))
	prices.sort()
	print("HOUSES %d -> %s: from $%d, middle $%d, to $%d" % [out.size(), OUT, prices[0], prices[prices.size() / 2], prices[-1]])
	for hood: String in by_hood:
		var p: Array = by_hood[hood]
		p.sort()
		print("HOUSES   %-26s %4d, middle $%d" % [hood, p.size(), p[p.size() / 2]])
	quit()


## Every yard's driveway spots (TownDressing.drives), the yards worked out
## chunk by chunk as the town builds them.
func _drives(world: WorldBuilder) -> Dictionary:
	var out := {}
	for key: String in world.data.chunk_keys:
		var parts := key.split("_")
		if parts.size() < 2:
			continue
		var cx := int(parts[-2])
		var cz := int(parts[-1])
		var chunk := world.data.load_chunk(cx, cz)
		if chunk == null or chunk.buildings.is_empty():
			continue
		var props := StreetProps.new(world.network, world.data, world.terrain, ChunkBuilder.chunk_rect(world.data, cx, cz), chunk, false)
		var dressing := TownDressing.new(props)
		dressing._yards()
		out.merge(dressing.drives)
	return out
