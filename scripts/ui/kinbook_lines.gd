class_name KinbookLines
extends RefCounted
## What's on Kinbook, the town's social media (Kinbook, on the phone).
## Three corners of it: Charlatown Rants & Raves (anonymous complaints and
## thank-yous), Are We Dating the Same Fella? (anonymous call-outs), and
## ChipIn fundraisers (the town's GoFundMe, mostly for things people did to
## themselves).
##
## Kinbook is the trashy corner of the game, on purpose: the comments are
## the joke. Threads wander off topic into fights about politics, who dated
## who, and outing whoever posted "anonymously". On an island everyone has
## dated the same five people, and the comments all admit it. That stays
## implied, never explicit. The joke's still never on someone who's
## actually struggling. Made-up people only, first names and an initial,
## the way these groups look.
##
## A comment is [who, text], or [who, text, true] for a reply under the one
## before. "closed": true ends a thread with the admin turning comments off.

const GROUPS := {
	"rants": "Charlatown Rants & Raves",
	"dating": "Are We Dating the Same Fella? (Island)",
}

## Rants & Raves and the dating group: {group, text, likes, comments, closed}.
const POSTS := [
	{"group": "rants", "likes": 412, "text": "RANT: To the man at Countess Auto Saturday morning who told the cashier he \"just needed one bolt.\" I was behind you. You had a winch, a tarp and a pressure washer. You did not have a bolt.",
		"comments": [["Shelley M.", "That's my husband."], ["Trudy K.", "That's everyone's husband."],
			["Darlene M.", "Shelley is that the same husband that was at the Legion Friday"],
			["Shelley M.", "Darlene I'll see you at bingo", true], ["Darlene M.", "Can't wait hun", true],
			["Lorne P.", "whats wrong with a winch"]]},
	{"group": "rants", "likes": 88, "closed": true, "text": "RANT: Paid $6.49 for a block of cheese at the Megastore and it's the size of a domino.",
		"comments": [["Lorne P.", "grow your own cheese"], ["Heather D.", "Lorne that's not how cheese works", true],
			["Lorne P.", "my grandmother made cheese", true], ["Heather D.", "From WHAT Lorne", true],
			["Wade E.", "This is what you get for voting Blue"], ["Brent S.", "The Reds were worse remember the immigration thing", true],
			["Wade E.", "At least under the Reds you could afford cheese", true], ["Brent S.", "You were 12 Wade", true]]},
	{"group": "rants", "likes": 156, "text": "RANT: Whoever keeps parking across two spots at SoBuys in the white Halfton. We all know it's you. Your business name is on the side of the truck.",
		"comments": [["Wanda F.", "Name and shame!!"], ["Admin", "No names please."], ["Wanda F.", "IT'S ON THE TRUCK", true],
			["Marlene T.", "That's my son and he does very good work actually"],
			["Wanda F.", "He did my deck Marlene. It's in the yard now. Not attached to anything.", true],
			["Marlene T.", "That's the frost", true], ["Wanda F.", "It was AUGUST", true]]},
	{"group": "rants", "likes": 301, "text": "RANT: Week three of the orange cones on Grafton. Nobody has worked there. Not once. The cones have a routine now. They've made friends.",
		"comments": [["Doug R.", "Those cones were there when I was born"], ["Paulette G.", "Different cousin's contract this year"],
			["Clayton V.", "My brother-in-law has that contract and he works very hard"],
			["Paulette G.", "Where Clayton", true], ["Clayton V.", "Mostly from home", true]]},
	{"group": "rants", "likes": 64, "text": "QUESTION: Anyone know why there were three police cars and an FIP truck on University last night? Asking for a reason.",
		"comments": [["Brent S.", "Heard it was the Premier"], ["Marlene T.", "Which one", true],
			["Tanner O.", "It was my cousin. He's fine. He's not fine."],
			["Jean-Guy B.", "Why does everyone say \"asking for a reason\" what other reason is there"],
			["Colby A.", "We all know this is Paulette"], ["Paulette G.", "It's not", true],
			["Paulette G.", "And it's none of your business Colby", true], ["Colby A.", "Thanks Paulette", true]]},
	{"group": "rants", "likes": 618, "text": "RANT: The market's lease on Belvedere ran out in 1989. They've been month to month for 37 years. My landlord won't go month to month for 37 minutes.",
		"comments": [["Lorne P.", "."], ["Gord W.", "The feds own all that up there. They own the cows."],
			["Heather D.", "They don't own the cows Gord", true], ["Gord W.", "Then who owns the cows", true],
			["Wade E.", "This is what you get for voting Blue"], ["Brent S.", "It's FEDERAL Wade", true],
			["Darlene M.", "Is the bread lady still out on North River Road"],
			["Paulette G.", "Saturdays 9 to 2. Get there by 8:30 or forget the sourdough", true],
			["Garth R.", "Some of us are reviewing things too you know"], ["Siobhan L.", "Since 1989 Garth?", true],
			["Heather D.", "The review has a pension now"]]},
	{"group": "rants", "likes": 233, "text": "RANT: Landlord put my rent up $400 for \"improvements.\" The improvement is a new lock. On my door. That he has the key to.",
		"comments": [["Colby A.", "Report him to the rental office"], ["Siobhan L.", "The rental office is also him", true],
			["Garth R.", "Some of us landlords are struggling too you know"],
			["Siobhan L.", "Garth you have eleven houses", true], ["Garth R.", "Twelve. And they're all struggling.", true],
			["Siobhan L.", "Fix my sink Garth", true]]},
	{"group": "rants", "likes": 527, "closed": true, "text": "RANT: Eleven hours in Emergency last night. The man beside me came in for his ankle. He left with a beard.",
		"comments": [["Kayleigh J.", "Only eleven? Lucky"], ["Gord W.", "Bring a lunch next time. And a hobby."],
			["Bernice H.", "My niece is a nurse there and it is NOT the nurses fault"], ["Doug R.", "Nobody said it was Brenda", true],
			["Bernice H.", "I didn't say her name Doug", true], ["Doug R.", "Everybody knows it's Brenda", true],
			["Wade E.", "Vote better"], ["Heather D.", "For WHO Wade", true]]},
	{"group": "rants", "likes": 298, "text": "QUESTION: Is there a family doctor taking patients ANYWHERE on the Island?",
		"comments": [["Tanner O.", "lol"], ["Ana C.", "Alberta"], ["Doug R.", "My vet is very good with people"],
			["Darlene M.", "Join the list! Year five for me"], ["Kayleigh J.", "PM me hun I know a guy"],
			["Reggie B.", "Kayleigh that's a chiropractor", true], ["Kayleigh J.", "He does everything", true]]},
	{"group": "rants", "likes": 77, "text": "RANT: To the tourist who stopped dead in the middle of Grafton to take a picture of a church. It's a church. We have four hundred of them.",
		"comments": [["Priya N.", "They're just excited"], ["Lorne P.", "Be nice, they spend money"], ["Wade E.", "Spend it faster", true],
			["Ana C.", "I've lived here 22 years and people still say I'm from away"], ["Gord W.", "Where you from though", true],
			["Ana C.", "Here Gord. Twenty-two years.", true], ["Gord W.", "Ya but before", true]]},
	{"group": "rants", "likes": 112, "text": "LOST: Black and white cat, answers to Gary. Does not actually answer to Gary. Last seen judging me from the neighbour's deck.",
		"comments": [["Jean-Guy B.", "Check the Megastore. Everyone ends up at the Megastore."], ["Lorne P.", "is there a reward"],
			["Trudy K.", "Gary's been at my place three weeks. He's happy here. Let him go."],
			["Shelley M.", "Trudy you can't just keep a cat", true], ["Trudy K.", "You kept my husband Shelley", true],
			["Admin", "Please keep it about the cat.", true]]},
	{"group": "rants", "likes": 365, "text": "RANT: Someone stole the patio set off my deck. If you're reading this, it's from Breezy Home and you're on the hook for the payments now. Forty more weeks. Enjoy, buddy.",
		"comments": [["Heather D.", "Best revenge on the Island"], ["Mohammed A.", "That's not a punishment that's a sentence"],
			["Brent S.", "what colour"], ["Heather D.", "Why Brent", true], ["Brent S.", "no reason", true]]},
	{"group": "rants", "likes": 174, "text": "RANT: To the woman in the white Kayo who cut me off on Belvedere and then gave ME the finger. I know where you work. I won't say. But I know.",
		"comments": [["Wanda F.", "Say it"], ["Siobhan L.", "SAY IT"], ["Darlene M.", "Is it the dentist"],
			["Paulette G.", "Commenting for updates"], ["Lorne P.", "."], ["Gord W.", "."],
			["Tanner O.", "Lorne why do you always just put a period", true], ["Lorne P.", "so I get the updates", true]]},
	{"group": "rants", "likes": 62, "text": "RAVE: Huge thank you to whoever handed in my wallet at the Megastore. All the cards were there. The cash wasn't. But the cards were. So, half a rave.",
		"comments": [["Reggie B.", "Island honesty"], ["Doug R.", "Island half-honesty", true], ["Brent S.", "how much was in it"],
			["Heather D.", "Brent again", true]]},
	{"group": "rants", "likes": 241, "closed": true, "text": "QUESTION: Who's the premier right now? Genuine question, I've been in Alberta since August.",
		"comments": [["Doug R.", "Depends what day it is"], ["Marlene T.", "Same guy as before but he quit and then came back"],
			["Clayton V.", "That's not how that works", true], ["Marlene T.", "That's exactly how it worked Clayton", true],
			["Wade E.", "Bring back the Reds"], ["Brent S.", "Bring back the Reds' cousins you mean", true],
			["Heather D.", "This is why we need the Greens"], ["Gord W.", "Nobody votes Green Heather", true],
			["Heather D.", "I do", true], ["Gord W.", "Heather you ARE the Green party", true],
			["Dale S. (Orange Party)", "Hi folks, happy to answer any questions about the Orange Party!"],
			["Gord W.", "Nobody asked Dale", true]]},
	{"group": "rants", "likes": 95, "text": "RANT: People who post on here \"anonymously\" when they put the exact same thing on their own page an hour before.",
		"comments": [["Colby A.", "Ok Tanner"], ["Tanner O.", "That's not me", true],
			["Colby A.", "Tanner you posted this on your page at 4:12", true], ["Tanner O.", "Different rant", true]]},
	{"group": "rants", "likes": 144, "text": "RANT: Sold my mother's house in Brighton. Over asking. Lovely couple from Ontario. Drove by today and it's an Airbnb with a sign that says \"The Island Experience.\" Ma's clothesline is still up. It's in the pictures.",
		"comments": [["Bernice H.", "Book it and leave a bad review"], ["Siobhan L.", "$412 a night, I checked"],
			["Garth R.", "Some of us property owners are struggling too"], ["Siobhan L.", "GARTH", true]]},
	{"group": "rants", "likes": 208, "text": "QUESTION: Did they ever catch whoever painted the cruiser outside the police station? Asking because it's still painted.",
		"comments": [["Reggie B.", "Evidence"], ["Tanner O.", "Budget"], ["Paulette G.", "Both"],
			["Brent S.", "what colour"], ["Heather D.", "BRENT", true]]},

	{"group": "dating", "likes": 134, "text": "Anyone know this man? Says he's 6'1\", a \"business owner\" and \"new to dating.\" I've seen him on here four times. The business is a food truck. It doesn't have wheels.",
		"comments": [["Anonymous", "RUN"], ["Anonymous", "He told me 6'1\" too. He is not 6'1\" in any direction."],
			["Anonymous", "My ex. 5'8\". In boots."], ["Anonymous", "He messaged me last night. Then he messaged me last night again."],
			["Anonymous", "post a picture"], ["Admin", "No faces please.", true], ["Anonymous", "inbox it to me then hun", true]]},
	{"group": "dating", "likes": 211, "text": "Matched with a guy whose hobbies are \"fishing, travel and my truck.\" First picture, him holding a fish. Second picture, a different fish. Third picture, the truck.",
		"comments": [["Anonymous", "That's every man on the Island"], ["Anonymous", "Is it the halibut one or the trout one"],
			["Anonymous", "Halibut", true], ["Anonymous", "Oh honey. Halibut was 2019 for me.", true],
			["Anonymous", "Halibut was 2021 for me", true], ["Anonymous", "Halibut was LAST WEEK for me", true],
			["Anonymous", "Should we start a group chat", true], ["Anonymous", "That's my brother. Love him. Run."]]},
	{"group": "dating", "likes": 388, "text": "PSA: when he says he's \"basically separated,\" he means he sleeps in the basement. Ask me how I know.",
		"comments": [["Anonymous", "I'm the wife. Hi."], ["Anonymous", "The basement is very nice, for the record"],
			["Anonymous", "Hi Carol", true], ["Anonymous", "Carol I am so sorry", true],
			["Anonymous", "Don't be. I'm keeping the truck.", true]]},
	{"group": "dating", "likes": 259, "text": "Went on a date with a guy from Montague. Turns out we're third cousins. We figured it out at dessert. He still asked for a second date.",
		"comments": [["Anonymous", "Island dating"], ["Anonymous", "Third is fine. I checked."], ["Anonymous", "Checked WHERE", true],
			["Anonymous", "There's a chart at the library", true], ["Anonymous", "There is not a chart at the library", true],
			["Anonymous", "There is. It's laminated.", true]]},
	{"group": "dating", "likes": 176, "text": "Has anyone dated a Tyler? Drives a lifted black truck, says he \"doesn't do drama\"?",
		"comments": [["Anonymous", "Which Tyler"], ["Anonymous", "There's forty of them", true],
			["Anonymous", "Yes. All of them. All of them are that Tyler.", true], ["Anonymous", "Stickers on the back window or no"],
			["Anonymous", "Stickers", true], ["Anonymous", "Oh then he's also seeing my sister", true],
			["Anonymous", "He's seeing everyone's sister", true], ["Anonymous", "Tyler if you're reading this you still have my air fryer"]]},
	{"group": "dating", "likes": 92, "text": "First date at Wyoming's. He asked to split the bill. Then he used my coupon.",
		"comments": [["Anonymous", "Was it a two for one"], ["Anonymous", "Yes. And he took the second meal home.", true],
			["Anonymous", "For WHO", true], ["Anonymous", "His mother", true], ["Anonymous", "Oh that's worse", true]]},
	{"group": "dating", "likes": 640, "text": "UPDATE: I was the girlfriend. She was also the girlfriend. We met because of this group. We're going for brunch now. He's paying. He just doesn't know it yet.",
		"comments": [["Anonymous", "This is what the group is for"], ["Anonymous", "Can I come"],
			["Anonymous", "Actually I think I'm girlfriend three", true], ["Anonymous", "Get a bigger table", true],
			["Anonymous", "Four here. Saving you a seat.", true]]},
	{"group": "dating", "likes": 147, "text": "He said he'd \"take me somewhere fancy.\" We went to Maple Tire to look at a smoker. Then he bought the smoker.",
		"comments": [["Anonymous", "Did he at least let you hold the receipt"], ["Anonymous", "Same guy took me to Countess Auto", true],
			["Anonymous", "Did he get the bolt", true], ["Anonymous", "He got a winch", true]]},
	{"group": "dating", "likes": 118, "text": "Anyone know a guy, early 40s, says he \"owns property\"? It's his mother's house. He owns the basement suite. He also rents it out. To himself.",
		"comments": [["Anonymous", "That's my landlord"], ["Anonymous", "That's my landlord's son", true],
			["Anonymous", "Is his name Garth", true], ["Anonymous", "Everybody's landlord is Garth", true]]},
	{"group": "dating", "likes": 512, "closed": true, "text": "This one's for Brittany. You know what you did. Everyone at Wyoming's Saturday night knows what you did. I hope you and Kyle are very happy in his mother's basement.",
		"comments": [["Anonymous", "Is this Brittany from the pharmacy"], ["Anonymous", "Not that Brittany. The other Brittany.", true],
			["Anonymous", "There's three", true], ["Anonymous", "Kyle's mother here. They're NOT in my basement. They're in the camper."],
			["Anonymous", "Getting the popcorn"], ["Anonymous", "Commenting for updates"], ["Anonymous", "."], ["Anonymous", "."]]},
	{"group": "dating", "likes": 203, "text": "Is it just me or has every guy on here been with the same four girls?",
		"comments": [["Anonymous", "It's not four"], ["Anonymous", "It's three", true], ["Anonymous", "It's an island hun", true],
			["Anonymous", "I'm one of the three. Hi.", true], ["Anonymous", "Hi Brittany", true], ["Anonymous", "WHICH Brittany", true]]},
	# Tenner (The Garage, scripts/missions/garage_test.gd): how you hear of him.
	{"group": "rants", "likes": 143, "text": "QUESTION: There's a man in the Queen Street parkade, ground floor, every day. Sideburns. Sunglasses indoors. He's making people do donuts \"for a job.\" Is this legal. Asking for my son, who is 41.",
		"comments": [["Doug R.", "That's Tenner"], ["Heather D.", "Who is Tenner", true], ["Doug R.", "Nobody knows. He's always been there.", true],
			["Gord W.", "He made me do a reverse one-eighty in 2004. I'm still in there in my dreams."],
			["Kayleigh J.", "Pretty sure I dated him"], ["Heather D.", "Kayleigh he's sixty", true], ["Kayleigh J.", "It was a long summer", true]]},
	# Suburoo, the make that leaned in (map_config.json's brand entry): Dana's
	# on the board out front too.
	{"group": "rants", "likes": 274, "text": "RAVE: Suburoo on Mount Edward is hiring! Posting for a friend who works there. Sales, full time, benefits. Must love dogs. You know who you are.",
		"comments": [["Trudy K.", "Is this the one Kelly works at"], ["Siobhan L.", "Kelly's at the tire place now", true],
			["Heather D.", "Kelly's with Dana now", true], ["Siobhan L.", "Everyone's with Dana", true],
			["Dana C.", "Not everyone", true], ["Lorne P.", "whats wrong with a regular car"],
			["Heather D.", "Nothing Lorne. Nobody said anything Lorne.", true]]},
]

## ChipIn fundraisers: {by, title, raised, goal, text, comments}.
const CHIPINS := [
	{"by": "Brent S.", "title": "Help Brent Get His Truck Out of Impound", "raised": 40, "goal": 600,
		"text": "Brent made some mistakes (the police chase). Brent's truck shouldn't have to pay for Brent's mistakes.",
		"comments": [["Brent's mom", "$40. That's it, Brent."], ["Reggie B.", "Brent you still owe me $200 from 2022"],
			["Trudy K.", "It's not even his truck. It's mine.", true]]},
	{"by": "Kayleigh J.", "title": "Mittens Needs Her Teeth Cleaned", "raised": 2450, "goal": 1800,
		"text": "THANK YOU EVERYONE!!! We went over! Anything extra goes to Mittens' birthday.",
		"comments": [["Darlene M.", "Can someone do one of these for my teeth"], ["Lorne P.", "what does a cat need a birthday for"],
			["Kayleigh J.", "Lorne you've been to all three", true]]},
	{"by": "Wade E.", "title": "Wade's Speeding Tickets", "raised": 15, "goal": 2200,
		"text": "Wade drives for SpudDash and has had a run of bad luck (doing 140 on the Arterial, three times).",
		"comments": [["Admin", "Wade, this is the fourth one of these."], ["Gord W.", "My fries were cold Wade", true]]},
	{"by": "Shelley M.", "title": "Tissues for Shelley", "raised": 12, "goal": 25,
		"text": "Shelley has a cold and is out of tissues. Every bit helps.",
		"comments": [["Trudy K.", "Get well soon. Here's two dollars."], ["Darlene M.", "Saw you at the Legion Friday. Looked fine to me.", true]]},
	{"by": "Darren P.", "title": "Darren's Interlock", "raised": 210, "goal": 1400,
		"text": "Darren needs an ignition interlock to get back to work. Darren would like everyone to know he only had two.",
		"comments": [["Breathe Easy Interlock", "See you soon, Darren!"], ["Anonymous", "Two what Darren", true]]},
	{"by": "Garth R.", "title": "Times Are Tough for Property Owners", "raised": 0, "goal": 25000,
		"text": "Interest rates are up and my fourth Airbnb is struggling. Any amount helps a local landlord through a hard time.",
		"comments": [["Siobhan L.", "I'll chip in when you fix my sink, Garth"], ["Anonymous", "Garth is also Tyler's landlord. Just saying."]]},
	{"by": "Kirkwood Drive Residents", "title": "Fix the Pothole on Kirkwood", "raised": 3200, "goal": 3000,
		"text": "UPDATE: We raised it! The province says we're not allowed to fix their pothole without a permit. The permit is $3,400.",
		"comments": [["Doug R.", "Start a ChipIn for the permit"], ["Clayton V.", "My brother-in-law can do it for cash", true]]},
	{"by": "Tanner O.", "title": "Send Our Family to Florida", "raised": 85, "goal": 14000,
		"text": "We've had a really hard year. We deserve this. Orlando or a cruise, depending.",
		"comments": [["Lorne P.", "Depending on what Tanner"], ["Colby A.", "Didn't you post this on your page at 4:12", true]]},
	{"by": "Reggie B.", "title": "New Boat for Reggie", "raised": 60, "goal": 48000,
		"text": "Boat sank. Not getting into how. Everybody knows how.",
		"comments": [["Clayton V.", "We all know how, Reggie"], ["Anonymous", "Was Brittany on it", true], ["Reggie B.", "Which Brittany", true]]},
]

## Posts about the player's own chases ({colour}, {car}, {street} filled
## in, like the police radio). By what happened.
const ABOUT_YOU := {
	"chase": [
		{"text": "RANT: To the {colour} {car} that just went flying down {street} with half the police on the Island behind it. Some of us are trying to get to Tim's.",
			"comments": [["Marlene T.", "Saw it! Nearly took my mirror"], ["Brent S.", "My cousin's following it now"],
				["Doug R.", "Is it Darren's boy"], ["Paulette G.", "Darren's boy is in Alberta", true],
				["Doug R.", "He came back", true], ["Lorne P.", "."]]},
		{"text": "QUESTION: What's going on near {street}? Sirens for ten minutes and a {colour} {car} went by on the sidewalk.",
			"comments": [["Wanda F.", "Somebody's getting two years less a day"], ["Gord W.", "Less a day", true],
				["Kayleigh J.", "I think I dated him"], ["Heather D.", "You think?", true], ["Kayleigh J.", "It's a small island Heather", true]]},
		{"text": "There's a {colour} {car} leading the entire police force around {street} and honestly it's the most organized I've seen them.",
			"comments": [["Reggie B.", "Overtime's going to be something"], ["Wade E.", "This is what happens when you vote Blue"],
				["Brent S.", "Wade not everything is politics", true], ["Wade E.", "This is", true]]},
	],
	"caught": [
		{"text": "UPDATE: They got the {colour} {car} near {street}. Two years less a day. Out by supper, probably.",
			"comments": [["Tanner O.", "Out by supper lol"], ["Heather D.", "He'll be back on here by Friday"],
				["Lorne P.", "waste of taxpayer money"], ["Siobhan L.", "You don't pay taxes Lorne", true], ["Lorne P.", "i pay SOME taxes", true]]},
		{"text": "Police finally caught that {colour} {car}. Took eleven cruisers and an FIP truck. One guy. Your tax dollars.",
			"comments": [["Doug R.", "Four point two million, I heard"], ["Marlene T.", "My son does their oil changes and he says it's more", true]]},
	],
	# Someone hit by the player's car, and a spree (EmergencyServices).
	"struck": [
		{"text": "RANT: To the {colour} {car} that just went up on the sidewalk on {street}. My aunt was on that sidewalk. She's fine. She's telling everyone.",
			"comments": [["Bernice H.", "What happened??"], ["Marlene T.", "Boo-Boo Bus was there in four minutes, credit where it's due"],
				["Gord W.", "Four minutes. I waited eleven hours in Emergency", true], ["Lorne P.", "."]]},
		{"text": "Who drives a {colour} {car} up on the sidewalk on {street} at this hour. Somebody's going to get hurt. Somebody DID get hurt.",
			"comments": [["Heather D.", "Everybody's okay, the paramedics said"], ["Wade E.", "This is what you get for voting Blue"],
				["Heather D.", "Wade.", true], ["Darlene M.", "u ok hun??"], ["Heather D.", "It wasn't me Darlene", true]]},
		{"text": "Just watched a {colour} {car} knock a man clean over on {street}. He got up, asked if his coffee was okay, then lay back down when the ambulance came.",
			"comments": [["Kayleigh J.", "That's Ronnie"], ["Doug R.", "Classic Ronnie", true], ["Brent S.", "What colour was the car"],
				["Heather D.", "It's in the post Brent", true]]},
	],
	"spree": [
		{"text": "IS ANYONE ELSE SEEING THIS ON {street}. A {colour} {car} is doing laps of the sidewalk. Three Boo-Boo Buses and the entire Wee-Woo Brigade.",
			"comments": [["Brent S.", "What colour"], ["Heather D.", "It's in the post Brent", true], ["Darlene M.", "u ok hun??"],
				["Kayleigh J.", "Pretty sure I dated him"], ["Heather D.", "Not now Kayleigh", true]]},
		{"text": "Avoid {street}. Somebody in a {colour} {car} has decided the sidewalk is a lane. The Wee-Woo Brigade is there. Nothing's on fire. They just came.",
			"comments": [["Marlene T.", "My Kevin's on the hose today"], ["Wanda F.", "KEEP HIM AWAY FROM MY DECK", true],
				["Gord W.", "Where are the police"], ["Reggie B.", "Coffee", true]]},
	],
	# Passing Tenner's test, and the ticket when the meter runs out (GarageTest).
	"garage_pass": [
		{"text": "The {colour} {car} just did a reverse one-eighty on the ground floor of the Queen parkade and the man with the sideburns CLAPPED. Who is he. Why is he there every day.",
			"comments": [["Marlene T.", "He's been there since the 90s"], ["Wanda F.", "Somebody call the city"],
				["Gord W.", "They did. They sent a ticket.", true], ["Lorne P.", "."]]},
		{"text": "RAVE: To the {colour} {car} in the Queen Street parkade. Burnout, three-sixty, then backed into a stall like a normal person. Took my husband four tries to park at SoBuys Saturday.",
			"comments": [["Heather D.", "Backed in?? Marry them"], ["Kayleigh J.", "Pretty sure I dated them", true],
				["Doug R.", "Who's paying for the tires"]]},
	],
	"garage_ticket": [
		{"text": "Watched a {colour} {car} do a three-sixty in the Queen parkade and then get a parking ticket. Twenty-five dollars. The city never sleeps.",
			"comments": [["Reggie B.", "Two dollars a minute down there now"], ["Paulette G.", "A minute for two dollars Reggie", true],
				["Reggie B.", "That's what I said", true], ["Wade E.", "This is what you get for voting Blue"]]},
	],
	"escaped": [
		{"text": "Did they ever catch the {colour} {car}? Police went up and down {street} for an hour and then just went for coffee.",
			"comments": [["Paulette G.", "No. Same as always."], ["Jean-Guy B.", "My husband saw it go into a car wash"],
				["Darlene M.", "Which car wash", true], ["Jean-Guy B.", "Not saying. He was supposed to be at work.", true]]},
		{"text": "So the {colour} {car} got away. The police have \"a strong lead.\" The lead is that it was a {colour} {car}.",
			"comments": [["Colby A.", "Case closed then"], ["Kayleigh J.", "Pretty sure I dated him"], ["Heather D.", "Of course you did Kayleigh", true]]},
	],
}

## What the town says when the services turn up somewhere ({street}),
## posted to the feed (not about you).
const SCENES := {
	"brigade": [
		{"group": "rants", "likes": 61, "text": "Wee-Woo Brigade on {street}. Unclear why. Grateful.",
			"comments": [["Lorne P.", "."], ["Heather D.", "They go to everything now"], ["Gord W.", "The police don't", true],
				["Marlene T.", "Kevin's on the hose today"], ["Wanda F.", "Pray for us all", true]]},
		{"group": "rants", "likes": 23, "text": "Why is there a fire truck parked outside the Sixbucks on {street}? There's no fire. I asked. They said 'yet'.",
			"comments": [["Heather D.", "That's Kevin"], ["Doug R.", "That's definitely Kevin", true], ["Admin", "Please keep it civil."]]},
	],
	"boo_boo": [
		{"group": "rants", "likes": 140, "text": "RAVE: Shout out to the Boo-Boo Bus on {street} today. Four minutes, gave my uncle a blanket and a neck brace. Best care he's had in years.",
			"comments": [["Bernice H.", "What happened??"], ["Gord W.", "Did they take him to Emergency"], ["Darlene M.", "He said no, the wait's eleven hours", true],
				["Lorne P.", "can I get a neck brace"]]},
	],
}


static func fill(text: String, vars: Dictionary) -> String:
	for k: String in vars:
		text = text.replace("{%s}" % k, str(vars[k]))
	return text
