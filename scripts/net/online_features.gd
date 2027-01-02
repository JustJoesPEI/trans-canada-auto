class_name OnlineFeatures
extends RefCounted
## What's in the game online (Joe, 2026-12-31): a base game of the features
## that are polished, and the rest brought in one at a time, each once it's
## ready for other people in town. Playing alone (developer mode, every
## tool) has everything, as before.
##
## Bringing a feature online: set its "on" to true here, play it online,
## and move it to "In" in docs/online.md's "What's in it".
##
## A feature names the parts of it that the game offers, so the code that
## offers them asks here and an "off" one is simply not there online:
##
##   jobs      Jobs kinds: not offered, and refused if started
##   counters  Counters ids (a "*" at the end matches the start): no prompt,
##             no card, not on the map
##   apps      Phone apps: not on the home screen
##   markers   Minimap markers: not drawn, not on the map
##
## Modules with more of their own (the Garage, the story, the street
## challenges) ask OnlineFeatures.on(id) themselves.
##
## Anything offered that no feature here names is off online: a new
## feature isn't in the online game until it's put here and switched on
## (tools/online_features_check.gd lists what's offered and whose it is).

const FEATURES := {
	# --- In: the base game ---------------------------------------------------------------------
	"phone": {"on": true, "what": "The phone: the map, the Jobs app, Kinbook",
		"apps": ["map", "jobs", "kinbook"]},
	"spuddash": {"on": true, "what": "SpudDash deliveries",
		"jobs": ["spuddash"], "apps": ["spuddash"]},
	"ride_fares": {"on": true, "what": "Giving people rides (RideFares)"},
	"cars": {"on": true, "what": "Buying cars at the dealers, and the used lot",
		"counters": ["used_lot"]},
	"places": {"on": true, "what": "Parkade passes, the hotel suite, your stalls, the Garage app",
		"counters": ["property_*", "stalls_*"], "apps": ["garage"]},
	"ervins": {"on": true, "what": "Ervin's: paint, throwables, markers, armour",
		"counters": ["ervins_*"]},
	"town_clock": {"on": true, "what": "The town's clock: morning to suppertime and back, the server's time (GameClock, DayLight)"},
	"police": {"on": true, "what": "The police, and getting away: the station and the car washes on the map",
		"markers": ["police_station", "car_wash_*"]},
	"challenges": {"on": true, "what": "Street challenges: speed displays, jumps, runs, races, mud runs, the Records app",
		"apps": ["records"], "markers": ["activity_*"]},
	# --- Not yet -----------------------------------------------------------------------------
	"houses": {"on": false, "what": "Real houses for sale (Over Asking Realty): the lawn signs, your door, the Listings app",
		"counters": ["house_*"], "apps": ["listings"]},
	"garage_test": {"on": false, "what": "The Garage: Tenner's driving test",
		"counters": ["mission_garage"], "markers": ["mission_garage"]},
	"story": {"on": false, "what": "The story after the Garage",
		"counters": ["story_giver"], "apps": ["todo"], "markers": ["story_giver"]},
	"chase_jobs": {"on": false, "what": "Vern's chase jobs",
		"jobs": ["chase"], "counters": ["chase_vern"], "markers": ["chase_vern"]},
	"delayed_lost": {"on": false, "what": "Delayed & Lost: tows, supply drops, freight, the Surplus counter",
		"jobs": ["tow", "supplies", "freight"],
		"counters": ["delayed_lost_dispatch", "delayed_lost_surplus", "supplies_orders"]},
	"recovery": {"on": false, "what": "Off-road recoveries: cars stuck in fields and ditches",
		"jobs": ["recovery"]},
	"custom_shop": {"on": false, "what": "Red Dirt Kustoms, the custom shop",
		"counters": ["custom_shop"]},
	"maple_tire": {"on": false, "what": "Maple Tire: kits, straps, the snatch block",
		"counters": ["maple_tire_*"]},
}


## True while the game's online: only then does any of this switch
## anything off.
static func online() -> bool:
	return OnlineState.online()


## A feature by its id: on alone always, online if it's switched on.
static func on(id: String) -> bool:
	if not online():
		return true
	return bool((FEATURES.get(id, {}) as Dictionary).get("on", false))


static func job_on(kind: String) -> bool:
	return not online() or _part_on("jobs", kind)


static func counter_on(id: String) -> bool:
	return not online() or _part_on("counters", id)


static func app_on(id: String) -> bool:
	return not online() or _part_on("apps", id)


static func marker_on(id: String) -> bool:
	return not online() or _part_on("markers", id)


## The feature a part belongs to ("" for none): kind is "jobs",
## "counters", "apps" or "markers".
static func owner_of(kind: String, id: String) -> String:
	for f: String in FEATURES:
		for pat: String in (FEATURES[f] as Dictionary).get(kind, []):
			if pat == id or (pat.ends_with("*") and id.begins_with(pat.left(-1))):
				return f
	return ""


static func _part_on(kind: String, id: String) -> bool:
	var f := owner_of(kind, id)
	return f != "" and bool(FEATURES[f]["on"])
