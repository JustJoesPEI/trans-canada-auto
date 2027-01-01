class_name StoryLines
extends RefCounted
## The story after Tenner's Garage (docs/design.md section 8½, "Story
## missions"): the missions in order, who gives each, where they stand,
## what you do, and every line said. Story runs them; this file is the
## whole script, so the story and the dialogue can be rewritten here
## without touching the code.
##
## PLACEHOLDERS, FOR JOE. The structure is set (each mission shows off a
## system that's already built, and the order follows the licence ladder);
## the names, looks, places and every line are stand-ins to be replaced
## with Joe's story and theme. The working thread: Tenner's road test got
## you noticed, the town puts you to work, and by the end you're racing
## Darren's boy (Kinbook's running joke: he's always "in Alberta") for the
## top of the Mt Edwards Run.
##
## A mission:
##   id         kept in the save (GameState.missions["story"])
##   title      on the title card; sub, credit under it
##   giver      who: name, look (MissionPerson look, or "tenner"/"vern" for
##              theirs), and where they stand: streets [a, b] (the sidewalk
##              at that junction; corner picks which of its corners)
##   board      what they say over their head while you're near (waiting)
##   intro      [who, line] said when you talk to them (the caption bar)
##   goal       what to do (Story._goal_*):
##                {type: "job", kind: "spuddash" | "tow" | "supplies" |
##                  "freight" | "chase", count}: finish that many
##                {type: "shift", count}: SpudDash runs in a row
##                {type: "record", spot: an Activities spot id, value}:
##                  a go at it at least that good (km/h, m) or quick (s);
##                  value "top": beat the town's best
##                {type: "escape", level}: get to that wanted level, then
##                  lose them (not caught)
##   todo       the goal in a line (the beat card, the phone's To Do)
##   slip       what they hand you with it on (SlipBoard): "receipt",
##              "message", "photo", "looseleaf", "timeslip"; Vern's go on
##              his bag
##   card       what's written on it; aside, a second thought under it
##   done_line  said when it's done (the beat card), before you go back
##   outro      [who, line] said when you go back to them
##   pay        $ on going back

const STORY := [
	{
		"id": "first_shift", "title": "First Shift", "sub": "Placeholder: Joe's story", "credit": "SpudDash",
		"giver": {"name": "Pam", "look": {"body": "woman", "skin": Color(0.9, 0.74, 0.62), "hair": Color(0.5, 0.32, 0.18), "hair_style": 2,
			"height": 1.66, "build": 1.04, "outfit": {"hat": {"kind": "cap", "color": Color(0.54, 0.23, 0.18)}, "top": {"kind": "jacket", "color": Color(0.54, 0.23, 0.18)},
			"bottom": {"kind": "jeans", "color": Color(0.2, 0.24, 0.32)}, "shoes": {"kind": "sneakers", "color": Color(0.9, 0.9, 0.88)}}},
			"streets": ["Kent Street", "Queen Street"], "corner": 0},
		"board": ["You're Tenner's new driver? Huh.", "The app says I'm a 'partner'. I've never met it."],
		"intro": [["Pam", "PLACEHOLDER. Tenner says you can drive. SpudDash says anyone can drive."],
			["Pam", "PLACEHOLDER. Three runs back to back. Don't let the app catch you sitting."]],
		"goal": {"type": "shift", "count": 3},
		"slip": "receipt", "card": "Do three SpudDash runs in a row. The app's on your phone.",
		"todo": "Do three SpudDash runs in a row (the SpudDash app, P)",
		"done_line": "PLACEHOLDER. Three in a row. Pam wants a word.",
		"outro": [["Pam", "PLACEHOLDER. Not bad. The app gave you a badge. It's worth nothing."]],
		"pay": 400,
	},
	{
		"id": "hook_up", "title": "Hook, Line", "sub": "Placeholder: Joe's story", "credit": "Delayed & Lost",
		"giver": {"name": "Dispatch Doreen", "look": {"body": "woman", "skin": Color(0.78, 0.6, 0.48), "hair": Color(0.72, 0.72, 0.7), "hair_style": 3,
			"height": 1.62, "build": 1.12, "outfit": {"hat": {"kind": "none", "color": Color.BLACK}, "top": {"kind": "jacket", "color": Color(0.95, 0.5, 0.1)},
			"bottom": {"kind": "trousers", "color": Color(0.12, 0.12, 0.14)}, "shoes": {"kind": "boots", "color": Color(0.15, 0.12, 0.1)}}},
			"streets": ["Riverside Drive", "Garfield Street"], "corner": 0},
		"board": ["The truck's due back by five. Which five, nobody said."],
		"intro": [["Dispatch Doreen", "PLACEHOLDER. You're the SpudDash kid? We need someone who can reverse."],
			["Dispatch Doreen", "PLACEHOLDER. One tow. Strap it, deck up, bring it in. Window's by the gate."]],
		"goal": {"type": "job", "kind": "tow", "count": 1},
		"slip": "message", "card": "Finish a tow for us. The window's at the yard.", "aside": "truck back by 5. which 5, nobody said",
		"todo": "Finish a tow for Delayed & Lost (the dispatch window at the yard)",
		"done_line": "PLACEHOLDER. One tow in. Doreen's at the window.",
		"outro": [["Dispatch Doreen", "PLACEHOLDER. The car's mostly where it was. That's a pass."]],
		"pay": 600,
	},
	{
		"id": "off_the_roof", "title": "Off the Roof", "sub": "Placeholder: Joe's story", "credit": "Kayleigh J.",
		"giver": {"name": "Kayleigh J.", "look": {"body": "woman", "skin": Color(0.92, 0.76, 0.66), "hair": Color(0.85, 0.7, 0.4), "hair_style": 2,
			"height": 1.68, "build": 0.98, "outfit": {"hat": {"kind": "none", "color": Color.BLACK}, "top": {"kind": "jacket", "color": Color(0.75, 0.2, 0.35)},
			"bottom": {"kind": "jeans", "color": Color(0.18, 0.2, 0.28)}, "shoes": {"kind": "sneakers", "color": Color(0.95, 0.95, 0.95)}}},
			"streets": ["Queen Street", "Richmond Street"], "corner": 0},
		"board": ["I hold the roof record. It's on Kinbook. I posted it."],
		"intro": [["Kayleigh J.", "PLACEHOLDER. Everyone's talking about you. Nobody's talking about my jump. Fix that."],
			["Kayleigh J.", "PLACEHOLDER. Off the Queen Parkade roof. Thirty metres, wheels down."]],
		"goal": {"type": "record", "spot": "jump_queen_parkade", "value": 30.0},
		"slip": "photo", "card": "Jump 30 m off the Queen Parkade roof and land it. I'll be filming.",
		"todo": "Jump 30 m off the Queen Parkade roof and land it",
		"done_line": "PLACEHOLDER. Thirty metres. Kayleigh saw. She's typing.",
		"outro": [["Kayleigh J.", "PLACEHOLDER. Fine. You can be on the board. Under me."]],
		"pay": 500,
	},
	{
		"id": "late_for_class", "title": "Late for Class", "sub": "Placeholder: Joe's story", "credit": "A student",
		"giver": {"name": "Priya", "look": {"body": "woman", "skin": Color(0.62, 0.44, 0.32), "hair": Color(0.08, 0.06, 0.05), "hair_style": 4,
			"height": 1.6, "build": 0.96, "outfit": {"hat": {"kind": "toque", "color": Color(0.2, 0.36, 0.3)}, "top": {"kind": "jacket", "color": Color(0.3, 0.32, 0.4)},
			"bottom": {"kind": "jeans", "color": Color(0.16, 0.18, 0.24)}, "shoes": {"kind": "sneakers", "color": Color(0.85, 0.85, 0.8)}}},
			"streets": ["University Avenue", "Euston Street"], "corner": 1},
		"board": ["My exam's in ten minutes. The bus is in forty."],
		"intro": [["Priya", "PLACEHOLDER. Downtown to the university, under a minute forty. My rent depends on it. Everything does."]],
		"goal": {"type": "record", "spot": "run_late_for_class", "value": 100.0},
		"slip": "looseleaf", "card": "University Avenue to campus, in under 1:40. Start line's on the avenue.", "aside": "exam 9:00. bus 9:40.",
		"todo": "Run Late for Class (the start line on University Avenue) in under 1:40",
		"done_line": "PLACEHOLDER. Made it. Priya's texting you something.",
		"outro": [["Priya", "PLACEHOLDER. I passed. Well. I was there."]],
		"pay": 450,
	},
	{
		"id": "odd_job", "title": "Odd Job", "sub": "Placeholder: Joe's story", "credit": "Vern",
		"giver": {"name": "Vern", "look": "vern", "streets": ["Water Street", "Great George Street"], "corner": 0},
		"board": ["I hear you can lose a cruiser. I hear a lot of things."],
		"intro": [["Vern", "PLACEHOLDER. Tenner says you're honest. I don't need honest. I need quick."],
			["Vern", "PLACEHOLDER. One of my loads, there and back, nobody behind you at the drop."]],
		"goal": {"type": "job", "kind": "chase", "count": 1},
		"card": "Do one of these for me. Nobody behind you at the drop.",
		"todo": "Do one of Vern's odd jobs (Vern, on Water Street)",
		"done_line": "PLACEHOLDER. Delivered. Vern's never met you.",
		"outro": [["Vern", "PLACEHOLDER. Never met you. Here's your money."]],
		"pay": 700,
	},
	{
		"id": "federal_overreach", "title": "Federal Overreach", "sub": "Placeholder: Joe's story", "credit": "Vern",
		"giver": {"name": "Vern", "look": "vern", "streets": ["Water Street", "Great George Street"], "corner": 0},
		"board": ["The FIP has a new truck. It'd be a shame if it got used."],
		"intro": [["Vern", "PLACEHOLDER. They bought a tank. Make them use it, then lose them."]],
		"goal": {"type": "escape", "level": 3},
		"card": "Get the FIP after you, three shields up. Then lose them.",
		"todo": "Get the FIP after you (wanted level 3), then lose them",
		"done_line": "PLACEHOLDER. Lost them. The FIP is filing a report about the report.",
		"outro": [["Vern", "PLACEHOLDER. Four point two million, I heard. You're welcome, taxpayers."]],
		"pay": 800,
	},
	{
		"id": "mt_edwards", "title": "The Mt Edwards Run", "sub": "Placeholder: Joe's story", "credit": "Darren's boy",
		"giver": {"name": "Darren's boy", "look": {"body": "man", "skin": Color(0.88, 0.7, 0.58), "hair": Color(0.3, 0.2, 0.12), "hair_style": 1,
			"height": 1.82, "build": 1.0, "outfit": {"hat": {"kind": "cap", "color": Color(0.1, 0.1, 0.1)}, "top": {"kind": "jacket", "color": Color(0.1, 0.1, 0.12)},
			"bottom": {"kind": "jeans", "color": Color(0.14, 0.16, 0.2)}, "shoes": {"kind": "sneakers", "color": Color(0.95, 0.95, 0.95)}}},
			"streets": ["Mount Edward Road", "St Peters Road"], "corner": 0},
		"board": ["I'm back from Alberta. Don't tell anyone.", "Everybody already knows. It's on Kinbook."],
		"intro": [["Darren's boy", "PLACEHOLDER. You're the one taking my records. I've been in Alberta."],
			["Darren's boy", "PLACEHOLDER. The Mt Edwards Run. My time's on the board. Beat it."]],
		"goal": {"type": "record", "spot": "race_mt_edwards", "value": "top"},
		"slip": "timeslip", "card": "Beat it. I'm back from Alberta. Don't tell anyone.",
		"todo": "Beat Darren's boy's time on the Mt Edwards Run",
		"done_line": "PLACEHOLDER. Top of the board. Kinbook is losing its mind.",
		"outro": [["Darren's boy", "PLACEHOLDER. Fine. I'm going back to Alberta."], ["Darren's boy", "PLACEHOLDER. I'm not, actually. Rent's cheaper here. It isn't."]],
		"pay": 1500,
	},
]

## The phone's To Do app.
const APP_TITLE := "To Do"
const APP_COUNT := "%d done, %d to go"
const APP_GARAGE := "See Tenner in the parkade"
const APP_NONE := "Nothing on. Tenner's in the Queen Parkade, if you haven't seen him."
const APP_DONE := "That's everything, for now. More when Joe writes it."
const GO_SEE := "Go see %s"
const NEW_MISSION := "%s has something for you"
