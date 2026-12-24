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
## Bronze (23 December 2026; the Bible's "Bronze sets", 1 and 2 December): no set for everybody but two bodies and two
## leg pieces, for who fights close (the cuirass and the legplates) and for who shoots (the scale coat and the
## leggings), and five helms, one for each kind of weapon and one that only guards. What they do besides is in
## armour_gifts.gd. There are no worn layers of bronze: only the old crew ever had any, and nobody has played them since
## version 115 (the new bodies wear no armour you can see yet, whatever its metal: it waits for proper art).
##
## Nothing in here is random, and it knows nothing about the screen.

## Where armour is worn, top first.
const SLOTS := ["head", "body", "legs"]
const SLOT_NAMES := {"head": "Head", "body": "Body", "legs": "Legs"}
## The metal each piece is of: which of the worn layers draws it (art/body/worn/<crew>_<slot>_<make>.png).
const MAKES := ["scrap", "tin", "copper"]

const PIECES := {
	"scrap_helm": {"name": "Scrap helm", "slot": "head", "make": "scrap", "text": "A dented goblin pot helm with a spike. Worn on your head, it guards you."},
	"scrap_jerkin": {"name": "Scrap jerkin", "slot": "body", "make": "scrap", "text": "Leather with goblin iron plates on it. Worn on your body, it guards you."},
	"scrap_boots": {"name": "Scrap leg guards", "slot": "legs", "make": "scrap", "text": "Leather leggings with rusty knee and shin plates. Worn on your legs, they guard you."},
	# Made at the anvil (version 86, stations.gd): the Items doc's "tin and copper: generic armour only, just a bit of
	# defence". Polished plate since version 95 (Darren: "its not chain male its plate"). Texts: Claude's.
	"tin_helm": {"name": "Tin helm", "slot": "head", "make": "tin", "text": "A polished tin helm with a nose bar, made at the anvil. Worn on your head, it guards you."},
	"tin_mail": {"name": "Tin breastplate", "slot": "body", "make": "tin", "text": "Polished tin plate with shoulder plates, made at the anvil. Worn on your body, it guards you."},
	"tin_boots": {"name": "Tin leg plates", "slot": "legs", "make": "tin", "text": "Polished tin thigh, knee and shin plates, made at the anvil. Worn on your legs, they guard you."},
	"copper_helm": {"name": "Copper helm", "slot": "head", "make": "copper", "text": "A polished copper helm with an engraved brow, made at the anvil. Worn on your head, it guards you."},
	"copper_mail": {"name": "Copper breastplate", "slot": "body", "make": "copper", "text": "Polished copper plate with shoulder plates, made at the anvil. Worn on your body, it guards you."},
	"copper_boots": {"name": "Copper leg plates", "slot": "legs", "make": "copper", "text": "Polished copper thigh, knee and shin plates, made at the anvil. Worn on your legs, they guard you."},
	# Bronze: the Bible's names. Texts: Claude's.
	"bronze_sword_helm": {"name": "Bronze sword helm", "slot": "head", "make": "bronze", "text": "Narrow-eyed, for a sharp look at weak spots. With a sword in hand you crit a little more."},
	"bronze_hammer_helm": {"name": "Bronze hammer helm", "slot": "head", "make": "bronze", "text": "Horned and heavy. With a hammer in hand your blows shove a little harder."},
	"bronze_bow_helm": {"name": "Bronze bow helm", "slot": "head", "make": "bronze", "text": "Open at the front, for a clear aim. With a bow in hand you reload a little faster."},
	"bronze_staff_helm": {"name": "Bronze staff helm", "slot": "head", "make": "bronze", "text": "A light circlet. With a staff in hand your mana comes back a little faster."},
	"bronze_guard_helm": {"name": "Bronze guard helm", "slot": "head", "make": "bronze", "text": "All plate and one slit. It guards you more than the others, whatever you fight with."},
	"bronze_cuirass": {"name": "Bronze cuirass", "slot": "body", "make": "bronze", "text": "Heavy bronze plate for fighting close, made at the anvil. Nothing guards your body so well."},
	"bronze_scale_coat": {"name": "Bronze scale coat", "slot": "body", "make": "bronze", "text": "Bronze scales sewn on a large hide, made at the anvil. Lighter than the cuirass, and better than copper."},
	"bronze_legplates": {"name": "Bronze legplates", "slot": "legs", "make": "bronze", "text": "Bronze plates that move as you do. They guard you, and your dodge goes a quarter further."},
	"bronze_leggings": {"name": "Bronze-studded leggings", "slot": "legs", "make": "bronze", "text": "Soft hide with bronze studs. They guard you, and you can dodge once more."},
}
## The pieces found in chests and sold by Pip, in the order lists show them in. (The chests' dice choose from this
## list, so it stays as it is: the anvil's pieces are MADE.)
const ORDER := ["scrap_helm", "scrap_jerkin", "scrap_boots"]
## The pieces made at the anvil (version 86), tin, copper, then bronze.
const MADE := ["tin_helm", "tin_mail", "tin_boots", "copper_helm", "copper_mail", "copper_boots",
	"bronze_sword_helm", "bronze_hammer_helm", "bronze_bow_helm", "bronze_staff_helm", "bronze_guard_helm",
	"bronze_cuirass", "bronze_scale_coat", "bronze_legplates", "bronze_leggings"]

## The numbers (the lab's page "Inventory"). Head, body, legs: scrap 1, 2, 1; tin 2, 3, 1; copper 3, 5, 2 (version 95,
## copper's body 4 until 158; until then scrap 2, 3, 1, tin 1, 2, 1 and copper 2, 3, 2, so found scrap guarded more than tin made at the anvil).
static var DEFENCE := {"scrap_helm": 1, "scrap_jerkin": 2, "scrap_boots": 1,
	"tin_helm": 2, "tin_mail": 3, "tin_boots": 1, "copper_helm": 3, "copper_mail": 5, "copper_boots": 2,
	"bronze_sword_helm": 4, "bronze_hammer_helm": 4, "bronze_bow_helm": 4, "bronze_staff_helm": 4, "bronze_guard_helm": 6,
	"bronze_cuirass": 7, "bronze_scale_coat": 6, "bronze_legplates": 4, "bronze_leggings": 3}
## (All Claude's since version 158, each body and leg piece of bronze and copper's body one more than before, so that a
## fight turns on what you wear: Darren, 23 December. The Bible's were 6, 4, 3 and 2, the scale coat 5 here.)
static var DEFENCE_SHARE := 0.03      # each point of defence takes this share off every hit
static var DEFENCE_MOST := 0.6        # and all of it together never more than this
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


## Its metal: "scrap", "tin", "copper" or "bronze" ("" if it is not armour).
static func make_of(id: String) -> String:
	return str(PIECES[id]["make"]) if PIECES.has(id) else ""


## Where a save of before version 95 says a piece was worn: its "feet" are the legs now.
static func slot_from_save(slot: String) -> String:
	return "legs" if slot == "feet" else slot


static func defence_of(id: String) -> int:
	return maxi(int(DEFENCE.get(id, 0)), 0)


## What a hit comes to through this much defence.
static func cut(amount: float, defence: int) -> float:
	return amount * (1.0 - clampf(float(defence) * float(DEFENCE_SHARE), 0.0, clampf(float(DEFENCE_MOST), 0.0, 1.0)))


## How much less a hit does through this much defence, as a whole percent.
static func less(defence: int) -> int:
	return roundi(clampf(float(defence) * float(DEFENCE_SHARE), 0.0, clampf(float(DEFENCE_MOST), 0.0, 1.0)) * 100.0)
