class_name SpudDashLines
extends RefCounted
## SpudDash's words (docs/design.md section 8, "Humour"): what each place
## sells, who orders it and what they say, and the rating they give at the
## door. Made-up people and stand-ins only; the joke's on institutions.

## Orders by place: [what, fragility] (1 is ordinary; more spills sooner).
const ORDERS := {
	"Sixbucks": [["Four oat-milk lattes in a cardboard tray", 1.8], ["A venti cold brew and a lemon scone", 1.4], ["Six pumpkin things, it's that time", 1.6]],
	"Tim Hardly's": [["A box of forty Hardly Bits", 0.8], ["Two large double-doubles and a breakfast wrap", 1.6], ["Twelve coffees for a road crew", 2.0]],
	"Wren's Donuts": [["A dozen maple glazed", 1.0], ["Six cream-filled. Handle with care", 1.6], ["One apple fritter the size of a hubcap", 0.9]],
	"Eh&W Burger Bar": [["Two root beer floats", 2.0], ["A Papa Burger and onion rings", 1.0], ["A gallon jug of root beer, glass", 1.8]],
	"Burger Premier": [["Two Premier Doubles, no pickles", 0.9], ["A Mushroom Melt and a strawberry shake", 1.5], ["Eight cheeseburgers for a hockey team", 0.8]],
	"Cluckers": [["A 12-piece bucket and a gravy", 1.3], ["Popcorn chicken for a birthday party", 0.9], ["Two wraps and the hot sauce they keep behind the counter", 1.0]],
	"Dairy Duchess": [["A Squall, already melting", 2.0], ["An ice cream cake that says CONGRATS ON THE PERMIT", 2.4], ["Four dipped cones in a tray", 2.2]],
	"MacDougall's": [["Two Big MacDougalls and a large fries", 0.9], ["Forty nuggets in one bag", 0.8], ["A MacFlounder and a hot apple pie", 1.1]],
	"Bangor Pizza": [["Two large pepperoni", 1.2], ["A donair pizza, extra sauce", 1.4], ["A party sub and a garlic fingers", 1.1]],
	"SubPar": [["A footlong for a committee meeting", 0.8], ["Three subs, toasted, labelled", 0.9]],
	"Windy's": [["A Chilly and two square burgers", 1.5], ["Spicy nuggets and a chili", 1.3]],
	"Wyoming's": [["Thirty wings, hot", 1.2], ["A rack of ribs and a coleslaw", 1.3], ["A loaded poutine the size of a hubcap", 1.4]],
}
## Orders at the town's own kitchens (data/city/kitchens.json), by food.
const FOOD_ORDERS := {
	"pizza": [["Two large Hawaiians, and nobody's arguing about it", 1.1], ["A garlic fingers and a donair pizza", 1.2]],
	"asian": [["Three noodle bowls, broth on the side", 1.9], ["A party tray of dumplings", 1.0], ["Bibimbap in hot stone bowls. Don't ask", 1.6]],
	"indian": [["Butter chicken, two naans, a mango lassi", 1.6], ["A family tray of samosas", 0.9]],
	"mexican": [["Six tacos, held upright", 1.5], ["Two burritos the size of a forearm", 0.8]],
	"seafood": [["A lobster roll and a chowder", 1.7], ["Two pounds of mussels in a bag that's mostly broth", 2.0], ["Fish and chips for four", 1.0]],
	"pub": [["Two pub burgers and a basket of wings", 1.1], ["A seafood chowder, filled to the lid", 2.1], ["Nachos for a table of eight", 1.2]],
	"cafe": [["Three cappuccinos and a date square", 1.8], ["A tray of muffins for a board meeting", 0.9]],
	"ice_cream": [["Four cones in a tray", 2.2], ["A tub of Island Strawberry, melting", 1.6]],
	"diner": [["A hot turkey sandwich, gravy separate", 1.4], ["Two clubhouses and a fries", 1.0], ["A full breakfast at dinnertime", 1.2], ["Poutine for the whole office", 1.3], ["A lobster roll and a fries", 1.1]],
}
const ORDER_ANY := [["A bag of takeout", 1.0], ["Two combos and a drink tray", 1.5]]

## A note on the ticket when the order's in the car (the beat card).
const PICKED := [
	"It's on the passenger seat. Every pothole comes off the tip.",
	"Drinks in the cup holder. Corners come out of the tip.",
	"They taped the bag shut. That's their part done.",
	"The receipt says thank you for your patience. It means the customer's.",
]
## At the door, while you wait for it to open.
const KNOCKING := [
	"Knocking. The dog's answering first.",
	"Knocking. Someone's yelling 'it's open' from the basement.",
	"Ringing. The doorbell camera's having a look at you.",
]

const CLIENTS := ["Darlene", "Wade", "Bernice", "Gord", "Shelley", "Tanner", "Marlene", "Lorne", "Kayleigh",
	"Doug", "Reggie", "Paulette", "Clayton", "Heather", "Ramesh", "Priya", "Jean-Guy", "Siobhan", "Mohammed",
	"Ana", "Brent", "Wanda", "Colby", "Trudy"]

const LINES := [
	"For the committee reviewing the committee. They're on hour six.",
	"Dinner for the bridge toll booth. They only work one way too.",
	"Leave it on the step. I'm in a consultation about the step.",
	"Mind the pothole at the end of my driveway. It's the province's, not mine.",
	"Lunch for the potato lobby. Fries are a sensitive subject. Keep them hot.",
	"I'm watching council on TV. Hurry, they're about to table something.",
	"It's for my cousin from away. Don't tell him it's not lobster.",
	"Knock once. The parking authority's been by twice today.",
	"Night shift at the courthouse. The backlog has its own backlog.",
	"Extra napkins please. The FIP took my last ones as evidence.",
	"Third time ordering. The last two drivers took the Arterial at five.",
	"If anyone asks, I'm at the gym.",
	"The Premier's office said 'soon'. I'm hoping you mean sooner.",
	"Building a deck without a permit. Leave it by the deck that isn't there.",
	"For the ferry crew. They're arguing with the bridge again.",
	"My mother knows your mother, so no pressure.",
	"For the fundraiser for the hospital parking lot.",
	"Tourist season. I'm the rental car stopped in the middle of Grafton.",
	"Bring it round back. The front door's under review.",
	"Hungry. That's the whole message.",
	"Please don't get painted. Last time my fries came teal.",
	"For the planning board. Take as long as you like, they do.",
	"It's for a ribbon cutting at the new ribbon-cutting centre.",
	"Working from home for the Department of Working From Home.",
	"Ring twice. The landlord's showing the place to a couple from Ontario while I'm still in it.",
	"It's for my husband. He's at Countess Auto. He went for one bolt at nine.",
	"Leave it in the hallway. Emergency's on hour eight and I've earned a burger.",
	"Don't knock, I'm on a video call with a doctor in Alberta. She's frozen.",
	"Paying with Breezy Home financing. Fifty-two weeks. Enjoy the tip, it's in there somewhere.",
	"Back door. The front step is a Rants & Raves post now.",
	"My power's out. I'm eating it in the dark and I'm fine with that.",
	"Second floor. The elevator's been 'under review' since the election.",
]

## The rating at the door, by how it went. "%s" in PAINTED is the colour.
const HAPPY := [
	"Still hot. Who are you?",
	"Five stars. Would get fed again.",
	"Quickest thing on the Island since the last premier.",
	"Not a fry out of place. Faith in institutions: partly restored.",
	"Perfect. I'll tell my mother, and she'll tell yours.",
]
const SLOW := [
	"Arrived. Eventually. Like the new hospital wing.",
	"I aged. The fries aged.",
	"Did you take the Arterial at five?",
	"Lukewarm. Like the throne speech.",
	"Forty minutes. I've been on hold with the province for less.",
]
const BUMPY := [
	"A bit shaken. So am I, after watching you park.",
	"The burger's a wrap now.",
	"Some of the drink made it.",
	"The fries are in the burger now. Saves me a step.",
]
const WRECKED := [
	"This was dinner. It's a casserole now.",
	"Did you deliver it or drop it off the bridge?",
	"I've filed a complaint with a committee that'll never meet.",
	"It's going in Rants & Raves. With pictures.",
]
const PAINTED := [
	"My order arrived %s.",
	"Delicious. Also %s, for some reason.",
	"Your car's %s. So's my bag. Explain.",
]


## What `place` ({name, food}) might send out.
static func order_for(place: Dictionary, rng: RandomNumberGenerator) -> Array:
	var list: Array = ORDERS.get(str(place.get("name", "")), FOOD_ORDERS.get(str(place.get("food", "")), ORDER_ANY))
	return list[rng.randi() % list.size()]


## A colour's name for "My order arrived orange".
static func colour_name(c: Color) -> String:
	if c.s < 0.25:
		return "white" if c.v > 0.7 else ("grey" if c.v > 0.3 else "black")
	var h := c.h * 360.0
	if h < 15.0 or h >= 340.0:
		return "pink" if c.v > 0.8 and c.s < 0.6 else "red"
	if h < 45.0:
		return "orange"
	if h < 70.0:
		return "yellow"
	if h < 165.0:
		return "green"
	if h < 200.0:
		return "teal"
	if h < 255.0:
		return "blue"
	if h < 290.0:
		return "purple"
	return "pink"


# --- shifts and twists (docs/design.md section 8½) ----------------------------------------------
# Pending Joe.

## The tag on an order with a twist, in the app, and the note under it.
const TWISTS := {
	"double": ["Two drops", "Same kitchen, two doors. Pick your way round."],
	"rush": ["Hangry", "They've been refreshing the app since before they ordered."],
	"moved": ["Might move", "The customer is \"between places\". Keep your phone on."],
}
## The customer moving mid-run (the beat card): [head, quote].
const MOVED := [
	["New address", "Actually I'm at my boyfriend's now. Same food."],
	["New address", "Sorry, I'm at the rink. Bring it to the rink."],
	["New address", "My landlord changed the locks. Bring it to my mom's."],
	["New address", "I'm at work. I'm not supposed to be eating. Be quick."],
]
## The first of two drops, done.
const FIRST_DROP := "One down. The other one's watching the app."
## A shift: back-to-back runs, each taken within SHIFT_GAP of the last.
const SHIFT_HEAD := "%d in a row"
const SHIFT_BODY := "Shift bonus +%s. Take another within %d:%02d to keep it going."
const SHIFT_APP := "Shift: %d in a row. The next one pays +%d%% if you take it in %d:%02d."
const SHIFT_APP_NONE := "Take orders back to back for a shift bonus: +10% for each in a row, up to +50%."
const SHIFT_LOST := "Shift over. The app noticed before you did."
