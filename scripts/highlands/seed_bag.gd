extends RefCounted
## PIP'S SEED BAG (version 182; Darren, 31 December 2026: "I want later the pip to sell you a seed bag which stores seeds you
## pick up so inventory isn't cluttered with them but u have to do something in hollowoak to unlock it"; 2 January 2027, "Yes" to:
## once the herbalist has her five foxgloves).
##
## Here: when he sells it, the buying, and the lines that send you to him. What it DOES is the inventory's (bag.gd `seed_bag`,
## `seeds`): every seed and sapling lies in it, by whatever road it came, and takes no slot. The screen is pack_screen.gd's.
##
## WHO HAS IT is the character's, like the Hide Pack; WHETHER PIP SELLS IT is the world's: this world's herbalist has said
## "grown". Nothing is saved here. Claude's choices: the price, 999 of a kind, and that her word sends you to him.

const ID := "seed_bag"
const AIM := "Pip sews a bag for seed"
const FLY := 0.07                  # seconds between one kind of seed flying in and the next
static var PRICE := 60
static var FREE := 0               # the lab: he sells it without the favour


## Does Pip sell it in this world? (The herbalist's word, live, or as the save has it while her forest is not up yet.)
static func unlocked(folk) -> bool:
	if int(FREE) > 0:
		return true
	var biomes = folk.game.biomes if folk.game != null and "biomes" in folk.game else null
	if biomes == null:
		return false
	var her = biomes.herbalist()
	if her != null:
		return her.kept.has("grown")
	return biomes.all.any(func(b): return b["folk"] is Dictionary and b["folk"].get("herbalist") is Array and "grown" in b["folk"]["herbalist"])


static func owns(folk, i: int) -> bool:
	return folk.tools != null and folk.tools.bag_of(i).seed_bag


## Player i pays for it ("": it is theirs), and every seed they carry goes in.
static func buy(folk, i: int) -> String:
	if not unlocked(folk):
		return "He has none to sell yet."
	var purse = folk.loot.purses[i]
	if int(purse.coins) < int(PRICE):
		return "That is %d coins. You have %d." % [int(PRICE), int(purse.coins)]
	purse.coins = int(purse.coins) - int(PRICE)
	var moved: Array = folk.tools.bag_of(i).get_seed_bag()
	var from: Vector2 = folk.players[i].global_position
	for k in moved.size():
		folk.tools.flies.append({"from": from + Vector2(0, -34), "spot": from, "i": i, "t": 0.0, "wait": 0.1 + FLY * k, "item": moved[k][0]})
	return ""


## What the shop's screen says to whoever has just bought it.
static func bought_words(folk, i: int) -> String:
	var n: int = folk.tools.bag_of(i).seeds_held()
	return "Pip sews you the Seed bag. %s" % ("Your %d seeds are in it." % n if n > 1 else "Seeds go in it from now on.")


## Has nobody here got it yet, though he sells it (and is there to)?
static func waits(folk) -> bool:
	return folk.tools != null and int(FREE) == 0 and folk.shop_open() and unlocked(folk) and not range(folk.players.size()).any(func(i): return owns(folk, i))


## Its line in the quests, {} once somebody has it.
static func quest(folk) -> Dictionary:
	return {"id": ID, "name": "A Bag for Seed", "text": "Pip sews a bag for seed. The herbalist sent you."} if waits(folk) else {}


## And as the goal, where the goal is the forest's or your base's to say (biomes.gd).
static func aim(folk) -> String:
	return AIM if folk != null and waits(folk) else ""
