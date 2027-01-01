class_name GameClock
extends RefCounted
## The town's clock (Joe, 2027-01-01: "it will run on the server all the
## time"). It only keeps the good hours: from a bright morning to the gold
## light at suppertime and back again, EACH_WAY seconds each way, easing
## at both ends so the morning and the evening linger. It never gets dark:
## the game is nice and sunny, and the light just isn't the same page of
## the brochure every time you look.
##
## The hour is worked out from the time itself (seconds since 1970), not
## counted up, so it runs whether anyone's playing or not, a server
## restart doesn't reset it, and every game that agrees on the time agrees
## on the hour. Online, the server's time is the word: it sends it on
## joining and every minute after (OnlineServer, "clock"), and the game
## keeps the difference from its own (`server_offset`). Alone, it's the
## computer's own time.
##
## DayLight (in Main) lights the town by it and puts itself in group
## "game_clock", which the traffic and the people on foot read the hour
## from (TrafficDensity.current_hour). The phone's clock is the player's
## real one: that's their phone.

## Seconds from morning to evening (and the same back).
const EACH_WAY := 40.0 * 60.0
## The first and last hour it reaches.
const MORNING := 7.5
const EVENING := 19.0

## The server's time less this computer's, in seconds (0 alone).
static var server_offset := 0.0
## An hour asked for on the command line (`-- --hour=8.5`), or -1.
static var _cmd_hour := -2.0


## The hour of day at a time (seconds since 1970): MORNING to EVENING and
## back, a cosine, so it slows to a stop at each end.
static func hour_at(unix: float) -> float:
	var phase := fposmod(unix, EACH_WAY * 2.0) / (EACH_WAY * 2.0)
	return MORNING + (EVENING - MORNING) * (0.5 - 0.5 * cos(TAU * phase))


## The town's time now, in seconds since 1970 (the server's, online).
static func now() -> float:
	return Time.get_unix_time_from_system() + server_offset


## The town's hour now.
static func hour() -> float:
	var h := cmd_hour()
	return h if h >= 0.0 else hour_at(now())


## Told the server's time (seconds since 1970). Half a round trip late at
## most: a second here is a twentieth of a degree of sun.
static func set_server_time(unix: float) -> void:
	server_offset = unix - Time.get_unix_time_from_system()


## The hour from `--hour=` on the command line, or -1 when there's none.
static func cmd_hour() -> float:
	if _cmd_hour < -1.0:
		_cmd_hour = -1.0
		for a in OS.get_cmdline_user_args():
			if a.begins_with("--hour="):
				_cmd_hour = clampf(float(a.get_slice("=", 1)), 0.0, 24.0)
	return _cmd_hour


## A tool is running the game (`--script`): the light stays where it was
## approved, and traffic keeps the hour it always had, so every picture
## and every measurement compares with the last, unless `--hour=` says.
static func in_tool() -> bool:
	return OS.get_cmdline_args().has("--script") or OS.get_cmdline_args().has("-s")


## "7:30" for an hour.
static func clock_text(h: float) -> String:
	var m := roundi(fposmod(h, 24.0) * 60.0)
	return "%d:%02d" % [(m / 60) % 24, m % 60]
