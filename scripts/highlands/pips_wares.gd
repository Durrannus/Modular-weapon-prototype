extends RefCounted
## WHAT PIP SELLS BESIDES BARS, POTIONS AND SCRAP ARMOUR (getting around, the version after 143): Wanderer's Boots,
## empty bottles, and the Hide Pack and Hide Satchel, which he sews from hides you bring him.
##
## The Game Bible: Pip "sews packs and satchels for hides: the Hide Pack and the Hide Satchel" (they were workbench
## recipes until now); "boots are accessories, worn in their own slot on the Character page, one pair at a time";
## "Pip sells empty glass bottles for a few coins".
##
## A ware: what it costs (`price`, coins, or `takes`, things from the buyer's inventory), and whether one is enough
## (`once`: a buyer who has it is not offered it again). The rules of buying are folk.gd's (`buy`), which asks here.
## Claude's choices: the prices of the boots and the bottle, 5% for the boots, and that what you have leaves his stock.
## The hides are what the workbench took. Filling a bottle and brewing are not built yet.

static var BOOTS_PRICE := 40
static var BOTTLE_PRICE := 2
static var BOOTS_PACE := 0.05      # Wanderer's Boots: how much faster you walk
## What he sews from, out of the buyer's own inventory.
static var TAKES := {"pack_hide": {"hide_small": 6, "gut": 2}, "satchel_hide": {"hide_large": 3, "gut": 2}}

const ORDER := ["pack_hide", "satchel_hide", "wanderer_boots", "bottle"]
const BOOTS := ["wanderer_boots"]
const SEWN := {
	"pack_hide": {"name": "Hide Pack", "level": 1, "text": "A backpack Pip sews from hides: one more row of slots in your inventory."},
	"satchel_hide": {"name": "Hide Satchel", "level": 1, "text": "Pip sews it from hides: your Accessory Satchel grows to 3 by 4."},
}


static func has(item: String) -> bool:
	return item in ORDER


static func is_boots(item: String) -> bool:
	return item in BOOTS


## How much faster a pair of boots makes you walk, as a share.
static func pace_of(boots: String) -> float:
	return BOOTS_PACE if boots == "wanderer_boots" else 0.0


static func price(item: String) -> int:
	match item:
		"wanderer_boots":
			return int(BOOTS_PRICE)
		"bottle":
			return int(BOTTLE_PRICE)
	return 0


static func takes(item: String) -> Dictionary:
	return TAKES.get(item, {})


## Which of them player i is offered: all but what they have already.
static func offered(folk, i: int) -> Array:
	return ORDER.filter(func(item): return not owns(folk, i, item))


## Has player i got it, so that another would do nothing? (A bottle: never.)
static func owns(folk, i: int, item: String) -> bool:
	if folk.tools == null or folk.game == null or not ("gear" in folk.game) or folk.game.gear == null:
		return item != "bottle"      # (a game with nowhere to wear or carry it: he does not offer it)
	var bag = folk.tools.bag_of(i)
	var kit = folk.game.gear.kits[i]
	match item:
		"pack_hide":
			return int(bag.pack) >= int(SEWN[item]["level"])
		"satchel_hide":
			return int(kit.satchel) >= int(SEWN[item]["level"])
		"wanderer_boots":
			return str(kit.boots) == item or bag.count(item) > 0
	return false


## What he still wants for it from this inventory, in words: "4 more small hides and a gut" ("": nothing).
static func lacks(bag, item: String) -> String:
	var out: Array = []
	var need := takes(item)
	for m in need:
		var short := int(need[m]) - int(bag.count(str(m)))
		if short > 0:
			out.append("%d more %s" % [short, bag.name_of(str(m)).to_lower() + ("s" if short > 1 and str(m) != "gut" else "")])
	return " and ".join(out)


## Its price in words, for its card: "40 coins", "6 small hides, 2 gut".
static func price_words(item: String, bag_class) -> String:
	var need := takes(item)
	if need.is_empty():
		return "%d coins" % price(item)
	var out: Array = []
	for m in need:
		out.append("%d %s" % [int(need[m]), bag_class.name_of(str(m)).to_lower() + ("s" if int(need[m]) > 1 and str(m) != "gut" else "")])
	return ", ".join(out)


## Player i takes what he has sewn: the pack or the satchel is theirs at once.
static func sew(folk, i: int, item: String) -> void:
	var bag = folk.tools.bag_of(i)
	var need := takes(item)
	for m in need:
		bag.take(str(m), int(need[m]))
	if item == "pack_hide":
		bag.pack = maxi(int(bag.pack), int(SEWN[item]["level"]))
	else:
		var gear = folk.game.gear
		gear.kits[i].satchel = maxi(int(gear.kits[i].satchel), int(SEWN[item]["level"]))
		gear.settle(i)
		gear.refresh(i)
