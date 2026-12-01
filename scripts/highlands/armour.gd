extends RefCounted
## Armour (version 71): what each piece is, where it is worn, and how much it guards.
##
## Darren, 28 November 2026: "i want an equipment screen to be visible from inventory too, so you can unequip armour
## and wepons etc, and see your stats". There was no armour in the game, so a decision card asked him, and he chose
## "First scrap armour set now": a helm, a jerkin and boots of goblin scrap, found in chests and sold by Pip, each
## with some defence. Its look on the character comes later; the icons are the Art builder's (equipment-icons-v1).
##
## A piece lies in the inventory (bag.gd) one to a slot, and guards only while it is worn, in its place on the
## inventory's Equipment page (gear.gd keeps what each character wears). Claude's choices, until Darren says
## otherwise: each point of defence takes DEFENCE_SHARE off every hit (never more than DEFENCE_MOST in all); the
## helm guards 2, the jerkin 3 and the boots 1; Pip's prices; two of the same piece do no more than one, so a chest
## gives coins in place of a piece you have.
##
## Nothing in here is random, and it knows nothing about the screen.

## Where armour is worn, top first.
const SLOTS := ["head", "body", "feet"]
const SLOT_NAMES := {"head": "Head", "body": "Body", "feet": "Feet"}

const PIECES := {
	"scrap_helm": {"name": "Scrap helm", "slot": "head", "text": "A dented goblin pot helm with a spike. Worn on your head, it guards you."},
	"scrap_jerkin": {"name": "Scrap jerkin", "slot": "body", "text": "Leather with goblin iron plates on it. Worn on your body, it guards you."},
	"scrap_boots": {"name": "Scrap boots", "slot": "feet", "text": "Leather boots with rusty shin plates. Worn on your feet, they guard you."},
	# Made at the anvil (version 86, stations.gd): the Items doc's "tin and copper: generic armour only, just a bit of
	# defence". The game's third place is the feet, so boots where the doc says legs. Names and numbers: Claude's.
	"tin_helm": {"name": "Tin helm", "slot": "head", "text": "A round tin cap with a nose bar, made at the anvil. Worn on your head, it guards you."},
	"tin_mail": {"name": "Tin mail", "slot": "body", "text": "A shirt of tin rings, made at the anvil. Worn on your body, it guards you."},
	"tin_boots": {"name": "Tin boots", "slot": "feet", "text": "Leather boots with a tin shin plate, made at the anvil. Worn on your feet, they guard you."},
	"copper_helm": {"name": "Copper helm", "slot": "head", "text": "A round copper cap with a nose bar, made at the anvil. Worn on your head, it guards you."},
	"copper_mail": {"name": "Copper mail", "slot": "body", "text": "A shirt of copper rings, made at the anvil. Worn on your body, it guards you."},
	"copper_boots": {"name": "Copper boots", "slot": "feet", "text": "Leather boots with a copper shin plate, made at the anvil. Worn on your feet, they guard you."},
}
## The pieces found in chests and sold by Pip, in the order lists show them in. (The chests' dice choose from this
## list, so it stays as it is: the anvil's pieces are MADE.)
const ORDER := ["scrap_helm", "scrap_jerkin", "scrap_boots"]
## The pieces made at the anvil (version 86), tin then copper.
const MADE := ["tin_helm", "tin_mail", "tin_boots", "copper_helm", "copper_mail", "copper_boots"]

## The numbers (the lab's page "Inventory").
static var DEFENCE := {"scrap_helm": 2, "scrap_jerkin": 3, "scrap_boots": 1,
	"tin_helm": 1, "tin_mail": 2, "tin_boots": 1, "copper_helm": 2, "copper_mail": 3, "copper_boots": 2}
static var DEFENCE_SHARE := 0.03      # each point of defence takes this share off every hit
static var DEFENCE_MOST := 0.6        # and all of it together never more than this
static var PRICE := {"scrap_helm": 45, "scrap_jerkin": 60, "scrap_boots": 35}    # (30, 45 and 25 until version 93)


static func has(id) -> bool:
	return id is String and PIECES.has(id)


static func name_of(id: String) -> String:
	return str(PIECES[id]["name"]) if PIECES.has(id) else id.capitalize()


static func text_of(id: String) -> String:
	return str(PIECES[id]["text"]) if PIECES.has(id) else ""


## Where it is worn: "head", "body" or "feet" ("" if it is not armour).
static func slot_of(id: String) -> String:
	return str(PIECES[id]["slot"]) if PIECES.has(id) else ""


static func defence_of(id: String) -> int:
	return maxi(int(DEFENCE.get(id, 0)), 0)


## What a hit comes to through this much defence.
static func cut(amount: float, defence: int) -> float:
	return amount * (1.0 - clampf(float(defence) * float(DEFENCE_SHARE), 0.0, clampf(float(DEFENCE_MOST), 0.0, 1.0)))


## How much less a hit does through this much defence, as a whole percent.
static func less(defence: int) -> int:
	return roundi(clampf(float(defence) * float(DEFENCE_SHARE), 0.0, clampf(float(DEFENCE_MOST), 0.0, 1.0)) * 100.0)
