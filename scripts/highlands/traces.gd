extends RefCounted
## THE GROUND REMEMBERS (Darren, 31 December 2026, asked for "a unique way of doing this something different from other games",
## and picked this one: "I like the combination thing 1. Work this out for our current ones").
##
## A bed of the wee farm (farm.gd) remembers the last plant picked there. Heather planted in it next comes up touched by that
## plant, and the bed is clear again. A potion takes two heather, so it has two places: what the heather was touched by goes into
## the potion on top of what it does itself. Two the same do it twice over, two different ones do both. Wild heather is plain.
##
## Darren, 11:33Z: "The potion bottles make the potions just the colour of what's mixed": a bottle's colour is worked out from
## the potion's own and its plants' (art/items/mix.json); nothing else marks it.
##
## EVERYTHING BELOW IS CLAUDE'S and easy to change: `PLANTS` has a row a plant (what it does in words, once and twice over),
## `MUCH` its number (all of them in the lab), `PAIRS` the few that go well together. What each does is asked where it is felt
## (brews.gd `much`): gear.gd, loot.gd, pack.gd, herd.gd, noise.gd, tools.gd, ills.gd, charts.gd, forge_sparks.gd.
##
## HOW IT IS CARRIED: the thing's own name with the plants after a "=": "heather=harebell", "swiftfoot=harebell+sloe" (by the
## alphabet, so the same mix is the same thing). So it lies in a slot, a chest, on the ground, in a save and goes online like
## any other thing, and two of different mixes never lie in one stack. "swiftfoot" alone is a plain one, as every older save's.

const MARK := "="                   # (a weapon part has "~" in its name, and nothing has this)
const AND := "+"
const HEATHER := "heather"
const PLACES := 2                   # how many heathers go into a potion
const POTIONS := ["swiftfoot", "ironhide", "mending", "night_eye"]
const SURPRISE := "toadstool"       # it turns into one of the others as you brew

## plant: [what it does in a potion, the same twice over]
const PLANTS := {
	"harebell": ["You are quicker on your feet with nothing after you.", "You are much quicker with nothing after you."],
	"yarrow": ["Healing potions heal more.", "Healing potions heal much more."],
	"thrift": ["Some enemies drop a coin.", "Every enemy drops a coin."],
	"tormentil": ["Animals sometimes leave a second hide.", "Animals often leave a second hide."],
	"scabious": ["Fall, and you lose less Memory.", "Fall, and you lose half as much Memory."],
	"eyebright": ["The map opens farther round you.", "The map opens much farther round you."],
	"moor_moss": ["You heal slowly out of a fight.", "You heal out of a fight."],
	"thistle": ["Whoever hits you is pricked.", "Whoever hits you is pricked hard."],
	"toadstool": ["A surprise.", "Two surprises."],
	"bog_cotton": ["Animals notice you later.", "Animals hardly notice you."],
	"bracken": ["Enemies notice you later.", "Enemies notice you much later."],
	"reeds": ["Now and then you keep the bottle.", "You keep the bottle."],
	"wood_sorrel": ["Your dodge comes back sooner.", "Your dodge comes back much sooner."],
	"fiddlehead": ["It lasts longer.", "It lasts much longer."],
	"bog_myrtle": ["Poison wears off sooner.", "Poison can't take hold."],
	"sloe": ["A little more health.", "More health."],
	"foxglove": ["It works more strongly.", "It works much more strongly."],
	"coltsfoot": ["Rock breaks quicker.", "Rock breaks much quicker."],
}
## How much one of each does (two: twice that).
static var MUCH := {
	"harebell": 0.05,        # this much faster on your feet while nothing hunts you
	"yarrow": 0.10,          # more of your health back from a healing potion
	"thrift": 0.5,           # the chance of a coin from an enemy
	"tormentil": 0.25,       # the chance of a second hide
	"scabious": 0.25,        # off the share of your Memory that is left where you fall
	"eyebright": 0.25,       # the map clears this much farther
	"moor_moss": 0.01,       # the share of your health that comes back each second out of a fight
	"thistle": 3.0,          # what whoever hits you up close takes
	"bog_cotton": 0.35,      # off how far an animal sees and hears you
	"bracken": 0.2,          # off how far an enemy does
	"reeds": 0.5,            # the chance that the bottle stays with you
	"wood_sorrel": 1.0,      # seconds off the dodge's wait
	"fiddlehead": 30.0,      # seconds longer
	"bog_myrtle": 0.5,       # off how long poison lasts
	"sloe": 10.0,            # more health
	"foxglove": 0.25,        # stronger, whatever the potion does
	"coltsfoot": 0.2,        # quicker blows at rock
}
## The few that go well together, both in one potion: [the two by the alphabet, what else they do]. Nobody is told before they
## have brewed it; the bottle glints over the fire.
const PAIRS := [
	["sloe", "thistle", "Whoever hits you is pushed back."],
	["moor_moss", "yarrow", "You heal twice as fast out of a fight."],
	["bog_cotton", "harebell", "Animals can't hear you."],
	["scabious", "thrift", "Some enemies carry a full purse."],
	["eyebright", "foxglove", "Forge Sparks glow from farther away."],
]
static var PUSH := 340.0            # sloe and thistle: how hard they are pushed (over a tile, for a hound)
static var QUICK_HEAL := 2.0        # moor moss and yarrow: this many times as fast
static var PURSE_CHANCE := 0.05      # scabious and thrift: how many enemies carry one ...
static var PURSE := 10              # ... and what is in it
static var SPARK_FAR := 1.5         # eyebright and foxglove: this many times as far
static var LAB_GIVE := 0            # the lab: this plant's heather (1 is the first of PLANTS) and what brews two Mending potions, always there


## The thing itself, without what touched it.
static func base(id: String) -> String:
	return id.get_slice(MARK, 0)


## What touched it, as its name has it ("" plain).
static func key(id: String) -> String:
	return id.get_slice(MARK, 1) if MARK in id else ""


static func plants(id: String) -> Array:
	return Array(key(id).split(AND, false))


## The same thing touched by these.
static func touched(id: String, by: Array) -> String:
	var all := by.filter(func(p): return PLANTS.has(p))
	all.sort()
	return id if all.is_empty() else id + MARK + AND.join(PackedStringArray(all))


## Is this a thing that can be, as a save has it: heather touched by one plant, a potion by one or two?
static func makes_sense(id: String) -> bool:
	if not MARK in id:
		return true
	var by := plants(id)
	var most := 1 if base(id) == HEATHER else PLACES if base(id) in POTIONS else 0
	return by.size() >= 1 and by.size() <= most and touched(base(id), by) == id


## What a mix does besides, in lines: each plant's, then their secret if `secret`.
static func lines(by: Array, secret := true) -> Array:
	var out: Array = []
	for p in PLANTS:
		var n := by.count(p)
		if n > 0:
			out.append(PLANTS[p][mini(n, 2) - 1])
	if secret and not pair_of(by).is_empty():
		out.append(pair_of(by)[2])
	return out


## The row of PAIRS these two make, or [].
static func pair_of(by: Array) -> Array:
	for row in PAIRS:
		if row[0] in by and row[1] in by:
			return row
	return []


## What a toadstool turns into: `roll` 0 to 1 (the game's own dice).
static func surprise(roll: float) -> String:
	var all := PLANTS.keys().filter(func(p): return p != SURPRISE)
	return all[clampi(int(roll * float(all.size())), 0, all.size() - 1)]
