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


static func lost_title() -> String:
	return "Lost the server"


## The title menu's button and the join card.
const LEAVE_ONLINE := "Leave town"
const LEAVE_TITLE := "Leave town?"
const LEAVE_BODY := "Your money stays on the server for next time. The town carries on without you; it's used to it."
const JOIN_TITLE := "Into town"
const JOIN_BODY := "Your name, as the town will see it. Your money's kept on the server, where you can't lose it and neither can we, probably."
const CONNECTING := "Ringing the server..."
