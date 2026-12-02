class_name ActivityLines
extends RefCounted
## The words of the street challenges (docs/design.md section 8½), in the
## voice (docs/voice.md): the speed displays, the record boards and who's
## on them, the cards that pop up, the phone's Records app and Kinbook.
## Pending Joe's yes or no (docs/voice.md, "Pending Joe").

## What each kind is called, on cards, the map and the phone.
const KIND_NAMES := {"speed_trap": "Speed display", "street_run": "Street run", "race": "Race", "jump": "Jump", "mud_run": "Mud run"}

## The board over each speed display.
const SIGN_BOARD := "YOUR SPEED"
## What the display says after your number, by how far over the street's
## limit you were (the real ones say SLOW DOWN; ours have given up a bit).
const UNDER := "THANK YOU"
const OVER := "SLOW DOWN"
const WAY_OVER := "NOTED"

## The town's record holders: the Kinbook regulars (docs/kinbook.md), who
## all have a best somewhere. The first of each kind holds the top spot on
## most boards; the rest fill in, by the spot. Made-up names only.
const LOCALS := {
	"speed_trap": ["Tanner O.", "Wade E.", "Brent S.", "Reggie B.", "Gord W.", "Doug R.", "Lorne P."],
	"street_run": ["Darren's boy", "Kayleigh J.", "Tanner O.", "Siobhan L.", "Brent S.", "Marlene T.", "Lorne P."],
	"race": ["Darren's boy", "Tanner O.", "Kayleigh J.", "Wade E.", "Heather D.", "Doug R.", "Lorne P."],
	"jump": ["Kayleigh J.", "Tanner O.", "Clayton V.", "Brent S.", "Wade E.", "Gord W.", "Lorne P."],
	# The mud runs: the ones who own the trucks, and Shawn (the moose).
	"mud_run": ["Shawn M.", "Kayleigh J.", "Clayton V.", "Wade E.", "Brandon K.", "Gord W.", "Lorne P."],
}
## What a board's last place is known for (always Lorne).
const LAST_PLACE_NOTE := "Lorne P. has a record everywhere. It's the slowest one."

## The record boards' header, by kind.
const BOARD_HEAD := {"speed_trap": "Fastest past it", "street_run": "Quickest", "race": "Quickest", "jump": "Furthest", "mud_run": "Quickest out"}

## The card after a go, by how it went.
const NEW_BEST := "Your best."
const NOT_BEST := "Your best is %s."
const TOP_OF_TOWN := "Top of the town. %s has been told."
const BEAT_SOMEONE := "Ahead of %s now."
const BEHIND := "%s is next, at %s."
const FIRST_GO := "First go."

## A run or a race.
const RUN_START := "GO"
const RUN_CHECKPOINT := "Checkpoint %d of %d"
const RUN_FINISH := "Finish"
const RUN_GHOST := "Your best is the faded one."
const RUN_ABANDONED := {
	"left": "Run off: you got out of the car.",
	"far": "Run off: that's not the way.",
	"slow": "Run off: the town's best would have done it twice by now.",
	"job": "Run off: you've a job on.",
	"cancel": "Run off.",
}
## A practice loop (a race with "laps"): the clock's title from the second
## lap on, the start card's line, and the line on each lap's card.
const LOOP_LAP := "%s, lap %d"
const LOOP_START := "It keeps going until you do. Your best lap is the faded one."
## (By lap: the last one for every lap after.)
const LOOP_DONE := [
	"Lap %d.",
	"Lap %d. A curtain moved on Maple Avenue.",
	"Lap %d. That's on Kinbook now.",
	"Lap %d. Maple Avenue has stopped looking up.",
]
## A run waiting while you're on a job (said once a job).
const RUN_ON_JOB := "Start line. You're on a job; it'll be here after."

## A jump that didn't count, by why.
const JUMP_LANDED_WRONG := "Landed on the roof. Doesn't count, but people saw."
const JUMP_TOO_SHORT := "That was more of a hop."

## The phone's Records app.
const APP_TITLE := "Records"
const APP_HEAD := "Around town"
const APP_EMPTY := "Nothing yet. There's a speed display on University Avenue. It wants to hear from you."
const APP_NOT_TRIED := "Not tried"
const APP_SHOW := "Show me where"
const APP_STOP := "Stop the run"
const APP_NOTE := "Speed displays, jumps, street runs and races. Drive through a start line to go. The town's best on each one is somebody's whole personality."

## Kinbook, when you take the top of a board (KinbookLines.ABOUT_YOU
## "record"; {street}, {colour}, {car} filled in there, {what} and {value} here).
const KINBOOK := [
	{"text": "Somebody in a {colour} {car} just took {what} off Tanner. {value}. Tanner, we're all waiting.",
		"comments": [["Tanner O.", "it was wet"], ["Brent S.", "It hasn't rained since August", true], ["Tanner O.", "it was wet in my heart", true],
			["Marlene T.", "This is why the insurance is what it is"]]},
	{"text": "RANT: To the {colour} {car} that went for {what} today. {value}. My cat is under the bed and so am I.",
		"comments": [["Doug R.", "Was it Darren's boy"], ["Paulette G.", "He's in Alberta", true], ["Doug R.", "Then who", true],
			["Lorne P.", "."]]},
	{"text": "New record on {what}: {value}. The council will put up another sign about it, which is what they do.",
		"comments": [["Wade E.", "This is what happens when you vote Red"], ["Heather D.", "Wade it's a speed sign", true],
			["Gord W.", "They should put the sign where the potholes are, nobody's breaking records there"]]},
]
