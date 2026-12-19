## The extra villagers (everyone except Juniper, who keeps her own story in
## juniper_lines.gd). Pure data: edit freely to add or change a villager.
##
## Each villager has:
##   profile   - the AI personality (.tres in res://villagers/)
##   sheet     - 64x96 walk sheet in res://art/npcs/
##   schedule  - [start_minute, spot] pairs; the villager walks to that spot and wanders there
##   gifts     - what happens when you give each crop (friendship is game code, not the AI)
##   greet / chat / hearsay templates - their scripted lines (used when the AI is off or fails)
## Villagers who are at the same spot at the same time pass gossip to each other.
class_name Cast
extends RefCounted

## Named places, as tile boxes [x0, y0, x1, y1] (inclusive) in a map area (see areas.gd).
## A spot with no "area" is on the farm.
const SPOTS := {
	"stall": {"box": [13, 3, 18, 5], "name": "the seed stall by the farm"},
	"lawn": {"box": [16, 4, 18, 8], "name": "the flower lawn east of the stall"},
	"path": {"box": [11, 4, 13, 9], "name": "the path by the farm"},
	"pond": {"box": [13, 9, 14, 12], "name": "the pond bank"},
	"yard": {"box": [6, 3, 9, 4], "name": "the farmyard, in front of the farmhouse"},
	"square": {"area": "town", "box": [19, 15, 22, 19], "name": "Willowbrook Square, by the fountain and Mira's bread cart"},
	"post": {"area": "town", "box": [27, 11, 31, 12], "name": "the street in front of the post office"},
}

## Juniper's spot for gossip purposes (she stays around the stall all day).
const JUNIPER_SCHEDULE := [[0, "stall"]]

const FOLK := {
	"mira": {
		"name": "Mira",
		"profile": "res://villagers/mira.tres",
		"sheet": "res://art/npcs/mira_walk.png",
		"start": [17, 4],
		"step_time": 0.28,
		"schedule": [[0, "stall"], [11 * 60, "square"], [16 * 60, "pond"]],
		"gifts": {
			"carrot": {"friend": 16, "label": "loved it", "line": "Carrots! Oh, dear, you read my mind. Carrot cake for the whole square tomorrow!"},
			"pumpkin": {"friend": 9, "label": "liked it", "line": "A whole pumpkin? That's three pies, at least. Thank you, dear."},
			"radish": {"friend": 3, "label": "said a polite thanks", "line": "A radish! I'll... find something for it. Thank you!"},
			"strawberry": {"friend": 16, "label": "loved it", "line": "Strawberries! Shortcake. Tonight. You've made an old baker very happy."},
			"melon": {"friend": 9, "label": "liked it", "line": "A melon! Too hot to bake today anyway. We'll just eat it cold."},
			"tomato": {"friend": 9, "label": "liked it", "line": "Lovely tomatoes. Those are going on my flatbread."},
			"sunflower": {"friend": 6, "label": "liked it", "line": "For the bread cart? It'll look so cheerful. Thank you, dear."},
			"corn": {"friend": 9, "label": "liked it", "line": "Corn! Cornbread for the whole square. You're spoiling us."},
			"eggplant": {"friend": 3, "label": "said a polite thanks", "line": "An eggplant. I'm sure someone has a recipe for this. Thank you!"},
			"kale": {"friend": 3, "label": "said a polite thanks", "line": "Kale. Very... healthy. Thank you, dear."},
			"wood": {"friend": 9, "label": "liked it", "line": "Firewood! The bakery oven eats it like Bram eats honey buns. Thank you, dear."},
			"fish": {"friend": 9, "label": "liked it", "line": "A %s! Fish pie on Friday, and you're getting the first slice."},
		},
		"intro": "Oh, hello! You must be the new farmer. I'm Mira, I run the bakery. I bring Juniper her bread every morning, so I'll see you around. Mind the flour!",
		"greet": ["Morning, dear! Bread's out of the oven.", "Oh, it's you! I was just thinking about pie.", "Hello again! Busy day on the farm?"],
		"snow": "Snow! I've had the oven going since four. Come in and warm your hands any time.",
		"rain": "Rain! Perfect for bread. The dough rises slower, so I get to sit down for once.",
		"late": "Still out? Go home and eat something, dear. Farmers can't run on air.",
		"gift_yesterday": "That %s you gave me yesterday? Already baked into something wonderful.",
		"chat": [
			["Juniper buys two loaves every morning. One for her, one she gives away. Don't tell her I noticed.",
			 "I moved here from the city five years ago. Never once missed the noise.",
			 "If you ever need a break, the bakery always has a chair by the window."],
			["Bram says he caught a fish as big as a barrel once. The barrel gets bigger every year.",
			 "Wren eats a honey bun on every round. She thinks I don't count them. I count them.",
			 "You're getting a real farmer's tan, dear. It suits you."],
			["I'm glad you took the old farm. It's nice to see the lights on out there again.",
			 "Carrot cake is my favorite thing to bake. Hint, hint.",
			 "Some mornings I bake an extra loaf now, just in case you stop by."],
			["You've made this town feel less quiet. I mean that.",
			 "I'm working on a secret recipe. If it's a disaster, you're my taste tester.",
			 "Come by the bakery first thing tomorrow. I'll save you the warm end."],
		],
		"hearsay_you": "%s told me %s. Word travels fast when you run a bakery, dear!",
		"hearsay_other": "Did you hear? %s. You didn't hear it from me!",
	},
	"bram": {
		"name": "Bram",
		"profile": "res://villagers/bram.tres",
		"sheet": "res://art/npcs/bram_walk.png",
		"start": [14, 11],
		"step_time": 0.4,
		"schedule": [[0, "pond"], [13 * 60, "yard"], [17 * 60, "pond"]],
		"gifts": {
			"radish": {"friend": 16, "label": "loved it", "line": "Radishes. Hmph. ...These'll make good pickles. Thanks, kid."},
			"carrot": {"friend": 9, "label": "liked it", "line": "Good carrot. Straight. You're watering right."},
			"pumpkin": {"friend": 3, "label": "said a polite thanks", "line": "A pumpkin. What am I supposed to do with a pumpkin? ...Thanks, kid."},
			"corn": {"friend": 16, "label": "loved it", "line": "Corn. Roast it on the pond fire, like my father did. ...Thanks, kid. Means a lot."},
			"kale": {"friend": 9, "label": "liked it", "line": "Kale in winter. Tough stuff. Like me."},
			"eggplant": {"friend": 9, "label": "liked it", "line": "Eggplant. Fry it with salt. Good."},
			"tomato": {"friend": 6, "label": "liked it", "line": "Tomato. Good with bread and nothing else."},
			"melon": {"friend": 6, "label": "liked it", "line": "Melon. I'll share it with the ducks."},
			"strawberry": {"friend": 3, "label": "said a polite thanks", "line": "Strawberries. Too small for these hands. Thanks, kid."},
			"sunflower": {"friend": 3, "label": "said a polite thanks", "line": "A flower. For me? ...I'll put it on the boat."},
			"wood": {"friend": 16, "label": "loved it", "line": "Now that's good timber. Straight grain. ...Might be enough here for a new oar. Thanks, kid."},
			"fish": {"friend": 16, "label": "loved it", "line": "A %s. Clean catch, too. ...You'll make a fisher yet, kid."},
		},
		"intro": "Hmph. So you're the one on the old plot. Name's Bram. I farmed that dirt when I was your age. Don't let the weeds win.",
		"greet": ["Hmph. Morning, kid.", "Fish aren't biting. You?", "Still standing, I see. Good."],
		"snow": "Snow. Pond's iced over. Fish are still down there, kid, if you've got the patience.",
		"rain": "Rain. Fish like it. Crops like it. I like it. Don't tell anyone.",
		"late": "Go to bed, kid. The field'll be there tomorrow.",
		"gift_yesterday": "That %s yesterday. Hmph. Was good.",
		"chat": [
			["Water every day. Even when you're tired. Especially then.",
			 "Caught a fish here once as long as my arm. Longer, maybe.",
			 "Radishes are honest. Three days and they're done."],
			["Mira's honey buns. Don't tell her I said they're good.",
			 "Wren calls me a storyteller. I call it remembering generously.",
			 "Juniper works too hard. You too, kid."],
			["Built my first boat at twelve. Sank at thirteen. Built a better one.",
			 "You're doing all right out there. Hmph.",
			 "That old plot hasn't looked this good in forty years."],
			["Glad it's you on that farm, kid. Somebody had to.",
			 "Sit a while. Fish can wait.",
			 "I'll teach you to fish someday. If you can keep a secret."],
		],
		"hearsay_you": "Heard from %s that %s. Hmph. Not bad, kid.",
		"hearsay_other": "%s. That's the talk down at the pond, anyway.",
	},
	"wren": {
		"name": "Wren",
		"profile": "res://villagers/wren.tres",
		"sheet": "res://art/npcs/wren_walk.png",
		"start": [9, 4],
		"step_time": 0.18,
		"schedule": [[0, "yard"], [9 * 60, "stall"], [11 * 60, "post"], [12 * 60, "pond"], [15 * 60, "square"], [18 * 60, "lawn"]],
		"gifts": {
			"pumpkin": {"friend": 16, "label": "loved it", "line": "A PUMPKIN?! Okay okay okay, I'm carving a face on it. It's going to look like Bram."},
			"radish": {"friend": 9, "label": "liked it", "line": "A radish! It's so pink! Is it weird that I want to draw it before I eat it?"},
			"carrot": {"friend": 3, "label": "said a polite thanks", "line": "Oh, a carrot. Thanks! I'm not a rabbit, but thanks!"},
			"sunflower": {"friend": 16, "label": "loved it", "line": "A SUNFLOWER! It's taller than my mail bag! I'm putting it on my bike!"},
			"strawberry": {"friend": 9, "label": "liked it", "line": "Strawberries! Pink-ish! I'm eating one right now. And now another."},
			"melon": {"friend": 9, "label": "liked it", "line": "A whole melon?! I'll split it with the post office. Maybe."},
			"tomato": {"friend": 6, "label": "liked it", "line": "A tomato! Is it a fruit? Is it a vegetable? I'll ask everyone on my route."},
			"corn": {"friend": 6, "label": "liked it", "line": "Corn! I'm going to eat it like a typewriter. Ding!"},
			"eggplant": {"friend": 3, "label": "said a polite thanks", "line": "It's purple! I don't know what it is, but it's purple! Thanks!"},
			"kale": {"friend": 3, "label": "said a polite thanks", "line": "Oh. Kale. My sister says it's good for you. Thanks, I guess!"},
			"wood": {"friend": 3, "label": "said a polite thanks", "line": "Wood? For me? I... don't have a fireplace. But it smells nice! Thanks!"},
			"fish": {"friend": 3, "label": "said a polite thanks", "line": "A %s?! It's looking at me. Thank you! I'll, um, deliver it to Mira."},
		},
		"intro": "Hi hi! You're the new farmer! I'm Wren, I do the mail. Nothing for you yet, but I'll be by every morning. I know everything that happens in this town, so ask me anything!",
		"greet": ["Okay okay okay, hi!", "Mail's here! Well, not for you. Hi though!", "Oh good, you! I needed a break."],
		"snow": "SNOW! The bike's useless, so I'm doing the round on foot. My toes have opinions.",
		"rain": "Ugh, rain! My letters! Hold this for a sec while I stuff them in my coat.",
		"late": "I'm only out this late because I lost a letter. Don't tell anyone. Found it, though!",
		"gift_yesterday": "I drew a picture of that %s you gave me yesterday. It's in my notebook now. Forever!",
		"chat": [
			["I walk the whole town twice a day. I know every dog by name. Most of the cats too.",
			 "Someday I'm going to write a book. A whole one!",
			 "Juniper is SO cool. Don't tell her I said that."],
			["Bram's fish get bigger every time he tells it. I write down every version.",
			 "Mira pretends she doesn't notice me taking honey buns. She notices.",
			 "What's your favorite crop? Mine's whichever one is pink."],
			["You're in my notebook now, you know. Good things only, promise.",
			 "Have you ever read The Willowbrook Whisper? Everyone does. Nobody knows who writes it!",
			 "I saved you the nice envelope. When you get mail, it's going in the nice envelope."],
			["You're one of my favorite stops now. Don't tell the others.",
			 "Can I tell you a secret sometime? Not yet. Soon.",
			 "Okay okay okay, same time tomorrow?"],
		],
		"hearsay_you": "Okay okay okay, %s says %s! It's going in my notebook!",
		"hearsay_other": "Okay, did you hear? %s! You're the first person I've told. Well, the third.",
	},
}

## Little things that happen in town on their own, so villagers have news to gossip about.
## On that morning the villager knows it (and mentions it); the others hear it through gossip.
const HAPPENINGS := [
	{"day": 2, "who": "bram", "news": "Bram caught a catfish as long as a fence post",
	 "fact": "You caught a huge catfish at the pond this morning. It was at least as long as a fence post. Probably.",
	 "line": "Caught a catfish this morning. As long as a fence post. Don't look at me like that."},
	{"day": 3, "who": "mira", "news": "Mira burned a whole tray of honey buns and the bakery smelled like toast all day",
	 "fact": "You burned a whole tray of honey buns this morning. The bakery smells like toast.",
	 "line": "Don't sniff too hard, dear. I burned a whole tray of honey buns. The bakery smells like toast."},
	{"day": 4, "who": "wren", "news": "Wren got a letter from her big sister in the city",
	 "fact": "You got a letter from your big sister in the city. She might visit in summer.",
	 "line": "I got MAIL today! Me! From my sister in the city! She might visit this summer!"},
	{"day": 5, "who": "juniper", "news": "Juniper sold out of flowers before noon",
	 "fact": "Your flower stall sold out before noon today, for the first time ever.",
	 "line": "I sold out of flowers before noon. That's never happened!"},
	{"day": 6, "who": "bram", "news": "Bram is fixing up his old rowboat",
	 "fact": "You started fixing up your old rowboat today. First time in years.",
	 "line": "Dragged the old rowboat out today. Needs work. So do I."},
	{"day": 8, "who": "mira", "news": "Mira is testing a secret pie recipe",
	 "fact": "You started testing a secret pie recipe. You won't say what it's for.",
	 "line": "I'm testing a new pie recipe. What's it for? Oh, nothing. Nothing at all."},
	{"day": 10, "who": "wren", "news": "Wren saw a fox by the pond at sunrise",
	 "fact": "You saw a red fox by the pond at sunrise on your mail round.",
	 "line": "I saw a FOX! At sunrise! By the pond! It looked right at me!"},
]


static func ids() -> Array:
	return FOLK.keys()


## Everyone who can gossip, Juniper included.
static func everyone() -> Array:
	return ["juniper"] + FOLK.keys()


static func display_name(id: String) -> String:
	if id == "juniper":
		return "Juniper"
	return FOLK[id]["name"] if FOLK.has(id) else id.capitalize()


static func schedule_of(id: String) -> Array:
	return JUNIPER_SCHEDULE if id == "juniper" else FOLK[id]["schedule"]


static func spot_area(spot: String) -> String:
	return SPOTS[spot].get("area", "farm")


## Which spot the villager should be at, at this game minute.
static func spot_at(id: String, minute: int) -> String:
	var spot := ""
	for s in schedule_of(id):
		if minute >= int(s[0]):
			spot = s[1]
	return spot
