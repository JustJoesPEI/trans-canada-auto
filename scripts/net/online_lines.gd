class_name OnlineLines
extends RefCounted
## The words for playing online (docs/voice.md: waiting on Joe, "Pending
## Joe"): coming into town, others arriving and leaving, losing the server.

const JOINED_SUBS := [
	"Came over the bridge. Free, this direction.",
	"Somebody'll ask who their father is.",
	"Parked across two spots already.",
	"Says they're just here for the weekend. Said that in 2019.",
]
const LEFT_SUBS := [
	"Said they were only staying for one.",
	"The Tim Hardly's line just got shorter.",
	"Paying for the bridge on the way off.",
	"Gone home before the roads got bad. They're always bad.",
]


static func arrived_title() -> String:
	return "You're in town"


static func arrived_sub(others: int) -> String:
	if others == 0:
		return "Nobody else is on. Not even the tourists."
	if others == 1:
		return "One other person's here. They've seen you."
	return "%d others are here. They've all seen you." % others


static func joined(who: String) -> String:
	return "%s is in town" % who


static func joined_sub(id: int) -> String:
	return JOINED_SUBS[absi(id) % JOINED_SUBS.size()]


static func left(who: String) -> String:
	return "%s went home" % who


static func left_sub(id: int) -> String:
	return LEFT_SUBS[absi(id) % LEFT_SUBS.size()]


## Coming in, once the others' whereabouts are known (OnlineArrival): the
## count, and the most interesting of them.
static func arrived_where(others: int, line: String) -> String:
	if others == 1:
		return "One other person's here. %s" % line
	return "%d others are here. %s" % [others, line]


## Where another player is and what they're at, in a line (OnlineArrival).
## `doing` is what their game told the server ("spuddash", "fare" or "").
static func where(who: String, street: String, wanted: int, doing: String, vehicle: String) -> String:
	var at := "on %s" % street if street != "" else "off the road somewhere"
	if wanted > 0:
		return "%s is %s, and so are the police." % [who, at]
	if doing == "spuddash":
		return "%s is %s with somebody's supper." % [who, at]
	if doing == "fare":
		return "%s is %s with a fare who won't stop talking." % [who, at]
	if vehicle != "":
		return "%s is %s in a %s." % [who, at, vehicle]
	return "%s is %s on foot. On purpose, apparently." % [who, at]


## Another player at the Visitor Centre too.
static func here(who: String) -> String:
	return "%s is right here. Wave." % who


static func and_more(n: int) -> String:
	return "And one more, somewhere." if n == 1 else "And %d more, somewhere." % n


## Where someone coming into town turned up (OnlineArrival.where_arrived).
const AT_VISITOR_CENTRE := "at the Visitor Centre"


static func on_street(street: String) -> String:
	return "on %s" % street


## Someone arriving, with where: the title and the chat line.
static func joined_at(who: String, where_: String) -> String:
	return "%s is in town, %s" % [who, where_] if where_ != "" else joined(who)


## The first tips in town (OnlineArrival): your car, and the fare waving.
static func fare_tip(car: String) -> String:
	if car == "":
		return "Someone at the curb wants a lift."
	return "Your car's the %s by the door. Someone at the curb wants a lift." % car


## SpudDash, pointed out once (the Jobs app's line for it).
static func spuddash_tip(key: String) -> String:
	return "SpudDash is on your phone (%s). It's always hiring; that should tell you something." % key


static func lost_title() -> String:
	return "Lost the server"


## The title menu's button and the join card.
const LEAVE_ONLINE := "Leave town"
const LEAVE_TITLE := "Leave town?"
const LEAVE_BODY := "Your money stays on the server for next time. The town carries on without you; it's used to it."
const JOIN_TITLE := "Into town"
const JOIN_BODY := "Your name, as the town will see it. Your money's kept on the server, where you can't lose it and neither can we, probably."
const CONNECTING := "Ringing the server..."
## A job that isn't in the online game yet (OnlineFeatures), if one's
## ever started anyway.
const NOT_YET := "That's not open to the whole town yet. It's coming, once it's been tried on a few people."


## Chat, and who's in town.
const CHAT_HINT := "Say something. Enter sends, Esc doesn't."
const CHAT_SLOW := "Easy. The town can only read so fast."
const PLAYERS_OFFLINE := "Not in town. Play, from the menu, to go in."
const PLAYERS_ALONE := "Nobody else yet. The streets are all yours, and so's the blame."
const FIND_TIP := "Put the waypoint on them, where they are now"
const MUTE_TIP := "Stop showing what they say in chat (until you leave)"


## The title's line about the town, before joining (Online.peek).
static func status(players: int, most: int) -> String:
	if players == 0:
		return "The town's open. Nobody's in yet."
	if players >= most:
		return "The town's full: %d of %d. Somebody'll leave for supper." % [players, most]
	return "The town's open: %d of %d in." % [players, most]


const STATUS_ASKING := "Checking on the town..."
const STATUS_DOWN := "Can't reach the town right now. Try Play anyway; it might be at your end."
const STATUS_UPDATE := "The town's on a newer version. The itch app will update the game."
const NAME_REFUSED := "That name won't go on a name tag here. Try another."


## Settings, Online.
const NAME_HINT := "Islander"
const NAME_NOTE := "What it says over your head. A new one shows next time you come into town."
const SERVER_NOTE := "Leave it blank for the town's own. Another address is for trying a server of your own."


## Quick chat (a controller's D-pad, OnlineChat): pages of [name, up,
## right, down]. Plain enough to be useful, said the way people here say it.
const QUICK := [
	["Hello", "Evening.", "Thanks. Owe you one.", "Sorry. That was me."],
	["Driving", "Race you to the bridge.", "Follow me.", "Hold up, I'm coming."],
	["Help", "Need a hand?", "Nice driving. For here.", "Police on me. Stay back."],
]
const QUICK_MORE := "more"
