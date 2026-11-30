class_name ChaseLines
extends RefCounted
## The words of the chase jobs (ChaseJobs, docs/design.md section 8½), in
## the voice (docs/voice.md). Pending Joe: the fixer's name, look and
## lines are placeholders for Joe's story; the loads and the beats are a
## first pass.

## The fixer, until Joe names him.
const NAME := "Vern"
const CARD_TITLE := "Vern"
const CARD_SUB := "Odd jobs. Cash. No questions, mostly."
const MAP_NAME := "Vern's odd jobs"
const PROMPT := "Talk to Vern"

## Over his head while you're near.
const WAITING := [
	"Nice car. Is it registered to you?",
	"I'm not here. I'm at my sister's.",
	"Everything's legal if you don't stop.",
	"Bring it back with the same number of wheels.",
]

## Taking one, and why you can't.
const TAKE := "Take it (%s)"
const NEED_CAR := "You'll need a car. One that's yours, ideally."
const ON_JOB := "Finish what you're doing first."
const WANTED := "Not with the police already on you. Come back clean."

## The jobs: [title, cargo, Vern's line, the line when they're onto you,
## the drop's holding line]. A pickup and a drop at real addresses.
const LOADS := [
	["Seed potatoes, no paperwork", "Seed potatoes",
		"Forty bags of seed, no certificate. The Board can't know. The Board always knows.",
		"The Potato Board called it in. They have a hotline. It's staffed.",
		"Backing up to the shed. Don't make eye contact with the dog."],
	["Lobster, out of season", "Lobster",
		"Two crates. They're for a restaurant that's closed. Go round the back.",
		"Fisheries saw the crates. Fisheries told the police. The police are delighted.",
		"The back door's opening. Somebody's checking the alley."],
	["A van full of lawn signs", "Lawn signs",
		"Two hundred signs for a candidate who hasn't announced. Put them where people will see them.",
		"Elections Island saw the signs. That's a crime now, apparently. Early.",
		"Leaving them in the garage. The candidate will 'discover' them."],
	["A fridge for a man named Gus", "A fridge",
		"A fridge. Don't open it. Gus says don't open it.",
		"Somebody opened it. Now everybody's calling.",
		"Gus is waving you into the driveway. Gus looks relieved."],
]

## The beats.
const PICKED := "Somebody saw. Of course somebody saw."
const DROP_HINT := "Lose the police first. Nobody opens a garage with a cruiser behind you."
const DROP_SEEN := "They can still see you. Lose them, then come back."
const DONE := "Paid in twenties. Vern says thanks, then says he never met you."
const SEIZED := "Seized as evidence. Vern doesn't know you."
const CANCEL := "Vern keeps the deposit. There wasn't a deposit. He keeps it anyway."
