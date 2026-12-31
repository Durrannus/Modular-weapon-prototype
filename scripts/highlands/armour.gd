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
## otherwise: what defence does to a hit (`through`: since version 159 each point is worth a little less than the one before); the
## helm guarded 2, the jerkin 3 and the boots 1 (until version 95); Pip's prices; two of the same piece do no more than one, so a chest
## gives coins in place of a piece you have.
##
## Darren's test of version 92 (1 December, the armour version 95): "Armour equiped isnt showing on character", then on
## Art builder 2's first pictures "its not chain male its plate", and "no make it legs and the boots are accessories
## amybe with a seperate slot". So the places are the head, the body and the LEGS; the pieces that were boots are leg
## armour now (Scrap leg guards, Tin and Copper leg plates: Art builder 2's names, passed with the look at 22:31Z),
## the tin and copper body pieces are breastplates, and every piece is drawn on the character (player.gd, the worn
## layers, from art/body/worn/). The ids stay as they were ("tin_mail", "scrap_boots"), so saved bags hold; a save that
## wore something on its "feet" wears it on its legs. Accessory boots get a place of their own on the Character page
## (pack_screen.gd), empty until there are boots. Claude's choice (fix list item 28): the defence ladder below, so that
## what is made at the anvil guards more than found scrap.
##
## Bronze (23 December 2026; the Bible's "Bronze sets", 1 and 2 December): one body, one pair of legs, and five helms,
## one for each kind of weapon and one that only guards. The helms are the choice: Darren, 24 December, "Just remove it
## for now and have one set of bronze legs and chest, let the helmets do the change". (Until version 159 there was a
## scale coat and leggings for who shoots: old_items.gd.) What the helms do besides is in armour_gifts.gd. There are no worn layers yet: only the old crew ever had any, and nobody has played them since
## version 115 (the new bodies wear no armour you can see yet, whatever its metal: it waits for proper art).
##
## Nothing in here is random, and it knows nothing about the screen.

## Where armour is worn, top first.
const SLOTS := ["head", "body", "legs"]
const SLOT_NAMES := {"head": "Head", "body": "Body", "legs": "Legs"}
## The metal each piece is of: which of the worn layers draws it (art/body/worn/<body>_<slot>_<make>.png).
const MAKES := ["scrap", "tin", "copper"]

const PIECES := {
	"scrap_helm": {"name": "Scrap helm", "slot": "head", "make": "scrap", "text": "A dented goblin pot helm with a spike."},
	"scrap_jerkin": {"name": "Scrap jerkin", "slot": "body", "make": "scrap", "text": "Leather with goblin iron plates on it."},
	"scrap_boots": {"name": "Scrap leg guards", "slot": "legs", "make": "scrap", "text": "Leather leggings with rusty knee and shin plates."},
	# Made at the anvil (version 86, stations.gd): the Items doc's "tin and copper: generic armour only, just a bit of
	# defence". Polished plate since version 95 (Darren: "its not chain male its plate"). Texts: Claude's.
	"tin_helm": {"name": "Tin helm", "slot": "head", "make": "tin", "text": "A polished tin helm with a nose bar."},
	"tin_mail": {"name": "Tin breastplate", "slot": "body", "make": "tin", "text": "Polished tin plate with shoulder plates."},
	"tin_boots": {"name": "Tin leg plates", "slot": "legs", "make": "tin", "text": "Polished tin thigh, knee and shin plates."},
	"copper_helm": {"name": "Copper helm", "slot": "head", "make": "copper", "text": "A polished copper helm with an engraved brow."},
	"copper_mail": {"name": "Copper breastplate", "slot": "body", "make": "copper", "text": "Polished copper plate with shoulder plates."},
	"copper_boots": {"name": "Copper leg plates", "slot": "legs", "make": "copper", "text": "Polished copper thigh, knee and shin plates."},
	# Bronze: the Bible's names. Texts: Claude's.
	"bronze_sword_helm": {"name": "Bronze sword helm", "slot": "head", "make": "bronze", "text": "With a sword in hand you crit a little more."},
	"bronze_hammer_helm": {"name": "Bronze hammer helm", "slot": "head", "make": "bronze", "text": "With a hammer in hand your blows shove a little harder."},
	"bronze_bow_helm": {"name": "Bronze bow helm", "slot": "head", "make": "bronze", "text": "With a bow in hand you reload a little faster."},
	"bronze_staff_helm": {"name": "Bronze staff helm", "slot": "head", "make": "bronze", "text": "With a staff in hand your mana comes back a little faster."},
	"bronze_guard_helm": {"name": "Bronze guard helm", "slot": "head", "make": "bronze", "text": "More defence than the other helms, whatever you fight with."},
	"bronze_cuirass": {"name": "Bronze cuirass", "slot": "body", "make": "bronze", "text": "Heavy bronze plate."},
	"bronze_legplates": {"name": "Bronze legplates", "slot": "legs", "make": "bronze", "text": "Bronze thigh, knee and shin plates."},
	# Iron (31 December 2026): the same seven, no new choices.
	"iron_sword_helm": {"name": "Iron sword helm", "slot": "head", "make": "iron", "text": "Crit, with a sword."},
	"iron_hammer_helm": {"name": "Iron hammer helm", "slot": "head", "make": "iron", "text": "Harder shoves, with a hammer."},
	"iron_bow_helm": {"name": "Iron bow helm", "slot": "head", "make": "iron", "text": "Faster reloads, with a bow."},
	"iron_staff_helm": {"name": "Iron staff helm", "slot": "head", "make": "iron", "text": "Faster mana, with a staff."},
	"iron_guard_helm": {"name": "Iron guard helm", "slot": "head", "make": "iron", "text": "The thickest of the five."},
	"iron_cuirass": {"name": "Iron cuirass", "slot": "body", "make": "iron", "text": "Heavy iron plate."},
	"iron_legplates": {"name": "Iron legplates", "slot": "legs", "make": "iron", "text": "Iron thigh, knee and shin plates."},
	# Steel (31 December 2026): the same seven; each helm does one thing more (armour_gifts.gd).
	"steel_sword_helm": {"name": "Steel sword helm", "slot": "head", "make": "steel", "text": "Crit, with a sword. Crits build Focus."},
	"steel_hammer_helm": {"name": "Steel hammer helm", "slot": "head", "make": "steel", "text": "Harder shoves, with a hammer. Stuns last longer."},
	"steel_bow_helm": {"name": "Steel bow helm", "slot": "head", "make": "steel", "text": "Faster reloads, with a bow. Every fifth arrow is free."},
	"steel_staff_helm": {"name": "Steel staff helm", "slot": "head", "make": "steel", "text": "Faster mana, with a staff. A kill gives some back."},
	"steel_guard_helm": {"name": "Steel guard helm", "slot": "head", "make": "steel", "text": "The thickest of the five. Poison and roots let go sooner."},
	"steel_cuirass": {"name": "Steel cuirass", "slot": "body", "make": "steel", "text": "Heavy steel plate."},
	"steel_legplates": {"name": "Steel legplates", "slot": "legs", "make": "steel", "text": "Steel thigh, knee and shin plates."},
}
## The pieces found in chests and sold by Pip, in the order lists show them in. (The chests' dice choose from this
## list, so it stays as it is: the anvil's pieces are MADE.)
const ORDER := ["scrap_helm", "scrap_jerkin", "scrap_boots"]
## The pieces made at the anvil (version 86), tin, copper, bronze, iron, then steel.
const MADE := ["tin_helm", "tin_mail", "tin_boots", "copper_helm", "copper_mail", "copper_boots",
	"bronze_sword_helm", "bronze_hammer_helm", "bronze_bow_helm", "bronze_staff_helm", "bronze_guard_helm",
	"bronze_cuirass", "bronze_legplates",
	"iron_sword_helm", "iron_hammer_helm", "iron_bow_helm", "iron_staff_helm", "iron_guard_helm", "iron_cuirass", "iron_legplates",
	"steel_sword_helm", "steel_hammer_helm", "steel_bow_helm", "steel_staff_helm", "steel_guard_helm", "steel_cuirass", "steel_legplates"]

## The numbers (the lab's page "Inventory"), IN THIRDS OF A POINT since version 173 (so copper beats tin on every piece).
## Head, body, legs: scrap 3, 6, 3; tin 6, 9, 3; copper 7, 10, 4; bronze helms 14 (the guard helm 20), cuirass 18, legplates
## 10. (Until version 173, in whole points: scrap 1, 2, 1; tin 2, 3, 1; copper 3, 4, 2; bronze 4 (6), 5, 3. Version 95 to
## then; before it scrap 2, 3, 1, tin 1, 2, 1 and copper 2, 3, 2.)
static var DEFENCE := {"scrap_helm": 3, "scrap_jerkin": 6, "scrap_boots": 3,
	"tin_helm": 6, "tin_mail": 9, "tin_boots": 3, "copper_helm": 7, "copper_mail": 10, "copper_boots": 4,
	"bronze_sword_helm": 14, "bronze_hammer_helm": 14, "bronze_bow_helm": 14, "bronze_staff_helm": 14, "bronze_guard_helm": 20,
	"bronze_cuirass": 18, "bronze_legplates": 10,
	"iron_sword_helm": 18, "iron_hammer_helm": 18, "iron_bow_helm": 18, "iron_staff_helm": 18, "iron_guard_helm": 25,
	"iron_cuirass": 23, "iron_legplates": 13,
	"steel_sword_helm": 23, "steel_hammer_helm": 23, "steel_bow_helm": 23, "steel_staff_helm": 23, "steel_guard_helm": 30,
	"steel_cuirass": 29, "steel_legplates": 16}
## IRON (31 December 2026, Claude's): a set of 54 (61 with the guard helm). Fifteen sets climb from 12 to 225, and bronze is
## the fourth, so from there a set is some 16 more than the last; iron is 12 more, because steel follows it in the same
## biome. It takes 26% off a hit where bronze takes 22%, and the Highlands' bosses stay fights (docs/code-notes.md "Iron").
## STEEL (the same day, Claude's): a set of 68 (75 with the guard helm): 31% off a hit (33%).
## (Whole sets of 12, 18, 21 and, with a weapon's helm, 42; 48 with the guard helm. Darren, 30 December: "How does copper
## armour stack against bronze? I think copper might be too defensive for how easy it is to get", and his thumbs up to
## copper 9 to 7, bronze 12 to 14 and 14 to 16 in the old points; tin as it was. Claude's: the thirds, and each piece.)
## WHAT DEFENCE DOES: of every hit DEFENCE_HALF / (DEFENCE_HALF + defence) gets through. So a whole set takes 7% off a hit
## in scrap, 11% in tin, 12% in copper 22% in bronze (24% with the guard helm) and 26% in iron (29%), and some fifteen sets climb slowly to
## about 225 (75 in the old points), 60%. Darren, 24 December: "And 45% seems a lot for the 3rd armour set", "Still seems a
## lot, let's say there's going to be about 15 amour sets. How does other games do it? Without making early armour
## basically half all damage in the game". (3% a point until version 158.)
static var DEFENCE_HALF := 150.0      # this much defence halves a hit (50 until version 173, in whole points)
static var DEFENCE_MOST := 0.6        # and all of it together never takes off more than this
static var PRICE := {"scrap_helm": 45, "scrap_jerkin": 60, "scrap_boots": 35}    # (30, 45 and 25 until version 93)


static func has(id) -> bool:
	return id is String and PIECES.has(id)


static func name_of(id: String) -> String:
	return str(PIECES[id]["name"]) if PIECES.has(id) else id.capitalize()


static func text_of(id: String) -> String:
	return str(PIECES[id]["text"]) if PIECES.has(id) else ""


## Where it is worn: "head", "body" or "legs" ("" if it is not armour).
static func slot_of(id: String) -> String:
	return str(PIECES[id]["slot"]) if PIECES.has(id) else ""


## Its metal: "scrap", "tin", "copper", "bronze", "iron" or "steel" ("" if it is not armour).
static func make_of(id: String) -> String:
	return str(PIECES[id]["make"]) if PIECES.has(id) else ""


## Where a save of before version 95 says a piece was worn: its "feet" are the legs now.
static func slot_from_save(slot: String) -> String:
	return "legs" if slot == "feet" else slot


static func defence_of(id: String) -> int:
	return maxi(int(DEFENCE.get(id, 0)), 0)


## The share of a hit that gets through this much defence, 1.0 for all of it.
static func through(defence: int) -> float:
	var half := maxf(float(DEFENCE_HALF), 1.0)
	return maxf(half / (half + maxf(float(defence), 0.0)), 1.0 - clampf(float(DEFENCE_MOST), 0.0, 1.0))


## What a hit comes to through this much defence.
static func cut(amount: float, defence: int) -> float:
	return amount * through(defence)


## How much less a hit does through this much defence, as a whole percent.
static func less(defence: int) -> int:
	return roundi((1.0 - through(defence)) * 100.0)
