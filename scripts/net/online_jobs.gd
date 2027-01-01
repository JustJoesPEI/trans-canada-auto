class_name OnlineJobs
extends RefCounted
## Jobs online (docs/online.md): a player's game runs the job just as it
## does alone (Jobs, SpudDash), and tells the server as it goes: the job
## taken (its pay and its stops), each stop reached, and the pay asked for
## at the end (GameState.add_money with why "job:<token>"). The server
## pays it only if the run could have happened:
##
##   - at every stop reached, the player was there (their last state, as
##     the server passed it on, within the stop's radius and a margin);
##   - the first stop is where the job said it was (a customer who moves
##     mid-run, SpudDash's twist, may move a later one a little);
##   - it took at least as long as the straight lines between the stops at
##     a flat-out 160 km/h;
##   - what's asked for, with the tip and the shift's bonus, is no more than
##     the job's base pay could ever come to (PAY_CAP times).
##
## Pay that doesn't pass falls back to the server's earn limit for money it
## hasn't checked (OnlineServer.EARN_PER_MINUTE).

## The most a job's pay, tip and shift bonus can come to, over its base
## pay: the time and GPS factors at best (1.2 x 1.35), a five-star tip and
## the full shift bonus, and some room.
const PAY_CAP := 4.0
## Metres over a stop's own radius the server allows (its word on where
## the player is lags by a send or two).
const MARGIN := 45.0
## How far a later stop may have moved from where the job said (m).
const MOVED := 900.0
## The fastest anyone gets between stops (m/s, straight lines).
const TOP_SPEED := 44.0
## Jobs the server forgets after this long (s).
const KEEP := 1800.0
## The base pay no job has more than (a server's sanity check, $).
const BASE_MAX := 6000


# --- the player's side -------------------------------------------------------------------------

## A job was taken: the server's told what it is.
static func started(job: Dictionary) -> void:
	if not OnlineState.online():
		return
	var token := Crypto.new().generate_random_bytes(8).hex_encode()
	job["net_token"] = token
	var stops: Array = []
	for s: Dictionary in job.get("stops", []):
		var at: Vector3 = s.get("at", Vector3.ZERO)
		stops.append([at.x, at.z, float(s.get("radius", 12.0))])
	OnlineState.net().call("ask", "job_start", {"token": token, "kind": str(job.get("kind", "job")), "pay": int(job.get("pay", 0)), "stops": stops})


## A stop was reached (where it is now: a customer may have moved).
static func reached(job: Dictionary, index: int, stop: Dictionary) -> void:
	if not OnlineState.online() or not job.has("net_token"):
		return
	var at: Vector3 = stop.get("at", Vector3.ZERO)
	OnlineState.net().call("ask", "job_stop", {"token": job["net_token"], "i": index, "x": at.x, "z": at.z})


## Given up.
static func ended(job: Dictionary) -> void:
	if not OnlineState.online() or not job.has("net_token"):
		return
	OnlineState.net().call("ask", "job_end", {"token": job["net_token"]})


## What to say a job's pay is for (GameState.add_money's `why`).
static func why(job: Dictionary) -> String:
	return "job:" + str(job["net_token"]) if job.has("net_token") else "job"


## The server's word about a job (nothing to do yet: the money comes as money).
static func told(_what: String, _args: Dictionary) -> void:
	pass


# --- the server's side -------------------------------------------------------------------------

## Something a player's game says about a job.
static func ask(server: OnlineServer, id: int, what: String, args: Dictionary) -> void:
	var jobs: Dictionary = server.jobs.get(id, {})
	server.jobs[id] = jobs
	var now := Time.get_ticks_msec() / 1000.0
	for t: String in jobs.keys():
		if now - float(jobs[t]["t0"]) > KEEP:
			jobs.erase(t)
	var token := str(args.get("token", ""))
	if token == "" or token.length() > 32:
		return
	match what:
		"job_start":
			# One at a time in the game: the last few are kept for their
			# tips, and the oldest let go (a good evening's a dozen runs).
			while jobs.size() >= 8:
				jobs.erase(jobs.keys()[0])
			var stops: Array = []
			for s: Variant in args.get("stops", []):
				if s is Array and (s as Array).size() >= 3:
					stops.append(Vector3(float(s[0]), clampf(float(s[2]), 1.0, 60.0), float(s[1]))) # x, radius, z
			if stops.is_empty() or stops.size() > 12:
				return
			jobs[token] = {"t0": now, "pay": clampi(int(args.get("pay", 0)), 0, BASE_MAX), "stops": stops,
				"reached": [], "claimed": 0, "kind": str(args.get("kind", "job")).substr(0, 24), "bad": ""}
		"job_stop":
			var j: Dictionary = jobs.get(token, {})
			if j.is_empty():
				return
			var i := int(args.get("i", -1))
			var stops: Array = j["stops"]
			if i != (j["reached"] as Array).size() or i >= stops.size():
				j["bad"] = "stop %d out of order" % i
				return
			var want: Vector3 = stops[i]
			var at := Vector2(float(args.get("x", 0.0)), float(args.get("z", 0.0)))
			if at.distance_to(Vector2(want.x, want.z)) > (5.0 if i == 0 else MOVED):
				j["bad"] = "stop %d isn't where the job said" % i
				return
			var here := OnlineState.position_of(OnlineState.net().states.get(id, PackedByteArray()))
			if here == Vector3.INF or Vector2(here.x, here.z).distance_to(at) > want.y + MARGIN:
				j["bad"] = "not at stop %d (%.0f m off)" % [i, Vector2(here.x, here.z).distance_to(at) if here != Vector3.INF else -1.0]
				return
			(j["reached"] as Array).append(at)
		"job_end":
			jobs.erase(token)


## Pay asked for against job `token`: how much of `amount` the server
## agrees to (the rest falls to the earn limit), or -1 if it's no job the
## server knows.
static func claim(server: OnlineServer, id: int, token: String, amount: int) -> int:
	var jobs: Dictionary = server.jobs.get(id, {})
	var j: Dictionary = jobs.get(token, {})
	if j.is_empty():
		return -1
	var stops: Array = j["stops"]
	var reached: Array = j["reached"]
	if str(j["bad"]) != "" or reached.size() < stops.size():
		print("ONLINE job %s for %s not paid: %s" % [token, server.players[id]["name"], j["bad"] if str(j["bad"]) != "" else "%d of %d stops" % [reached.size(), stops.size()]])
		return 0
	var path := 0.0
	for i in range(1, reached.size()):
		path += (reached[i] as Vector2).distance_to(reached[i - 1])
	var took := Time.get_ticks_msec() / 1000.0 - float(j["t0"])
	if took < path / TOP_SPEED:
		print("ONLINE job %s for %s not paid: %.0f m in %.0f s" % [token, server.players[id]["name"], path, took])
		j["bad"] = "too quick"
		return 0
	var room := maxi(0, int(float(j["pay"]) * PAY_CAP) - int(j["claimed"]))
	var ok := mini(amount, room)
	j["claimed"] = int(j["claimed"]) + ok
	return ok
