extends RefCounted
## PIP BUYS SPARE WEAPON PARTS (small sites batch, 23 December 2026). The Game Bible: Pip "buys spare parts for coins",
## and the side quest Shiny Things: "sell him three parts".
##
## What he buys: the FOUND parts of whoever talks to him, carried or kept at the forge, that are in none of their
## weapons or presets. Never a crafted part (it was only bars) and never a unique. The shop (scripts/ui/shop.gd) asks
## here while its page is turned to selling.
##
## Claude's choices: what each rarity is worth (`WORTH`), and that he pays `MORE` more once the squad has sold him three
## in this world (errands.gd). An epic part asks to be pressed twice.

const Rarity := preload("res://scripts/highlands/rarity.gd")
const SwingBuild := preload("res://scripts/weapon/swing_build.gd")

const SHOWN := 10                    # how many the shop's page holds: the rest come up as these are sold

static var WORTH := {"common": 3, "rare": 8, "epic": 20}      # (8, 20 and 45 until version 172: too many coins, Darren, 29 December)
static var MORE := 0.25


static func _errands(folk):
	return folk.game.errands if folk != null and folk.game != null and "errands" in folk.game else null


## Does he buy at all here (a Highlands game with parts of its own)?
static func open_for(folk, i: int) -> bool:
	return _errands(folk) != null and i >= 0 and i < folk.game.owned.size() and folk.game.owned[i] != null


## What player i could sell him, as things ("part:<id>:0"): the commonest first, those of one rarity by name.
static func offers(folk, i: int) -> Array:
	if not open_for(folk, i):
		return []
	var out: Array = []
	var build = folk.game.builds[i]
	for id in folk.game.owned[i]:
		if WORTH.has(SwingBuild.rarity(str(id))) and not build.uses(str(id)):
			out.append(Rarity.part_thing(str(id)))
	for s in folk.tools.bag_of(i).slots:
		var item := str(s[0])
		if Rarity.is_part(item) and WORTH.has(SwingBuild.rarity(Rarity.part_of(item))) and not (item in out) \
				and not build.uses(Rarity.part_of(item)):
			out.append(item)
	var order := WORTH.keys()
	out.sort_custom(func(a, b):
		var ra := order.find(Rarity.of(a))
		var rb := order.find(Rarity.of(b))
		return ra < rb if ra != rb else (Rarity.name_of(a) + a) < (Rarity.name_of(b) + b))
	return out


static func price(folk, item: String) -> int:
	var coins := float(WORTH.get(Rarity.of(item), 0))
	var errands = _errands(folk)
	return roundi(coins * (1.0 + (MORE if errands != null and errands.partners() else 0.0)))


## Player i sells him one. "" if they did; otherwise why not.
static func sell(folk, i: int, item: String) -> String:
	if not (item in offers(folk, i)):
		return "He does not want that."
	var coins := price(folk, item)
	if folk.tools.bag_of(i).count(item) > 0:
		folk.tools.bag_of(i).take(item, 1)
	else:
		(folk.game.owned[i] as Array).erase(Rarity.part_of(item))
	folk.loot.purses[i].coins += coins
	_errands(folk).sold_one()
	return ""
