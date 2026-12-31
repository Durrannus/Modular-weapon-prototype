extends RefCounted
## What some armour does besides guarding (23 December 2026). The Game Bible's "Armour" tab, agreed 1 December, helms
## changed on the 2nd: each of the five bronze helms has a bonus of "about 5% to start": a little more crit chance, a little
## more knockback, a slightly faster reload, slightly faster mana, a bit more defence (the guard helm's is simply its
## number in armour.gd). Iron's five have the same at "about 8%" (31 December). Everything else only guards. (The legplates made a dodge go a quarter further until version 159:
## Darren, 24 December, "Don't give the leg plates the dodge thing". A piece could still give "dodge_far" or "dodges":
## player.gd `dodge_pace` and `dodge_most`.)
##
## Claude's choices: a weapon's helm helps only while that kind of weapon is in the hand; what it helps with.
##
## Player code asks `gear.gift(player, "crit")`, which adds up what they wear; nothing here knows about the screen.

## Piece -> {what, [the weapon it is for], the row a card shows for it}. How much is in MUCH (the lab).
const GIVES := {
	"bronze_sword_helm": {"what": "crit", "with": "sword", "row": ["Sword crit", "+%d%%"]},
	"bronze_hammer_helm": {"what": "knock", "with": "hammer", "row": ["Hammer knock", "+%d%%"]},
	"bronze_bow_helm": {"what": "reload", "with": "bow", "row": ["Bow reload", "+%d%%"]},
	"bronze_staff_helm": {"what": "mana_regen", "with": "staff", "row": ["Staff mana", "+%d%%"]},
	"iron_sword_helm": {"what": "crit", "with": "sword", "row": ["Sword crit", "+%d%%"]},
	"iron_hammer_helm": {"what": "knock", "with": "hammer", "row": ["Hammer knock", "+%d%%"]},
	"iron_bow_helm": {"what": "reload", "with": "bow", "row": ["Bow reload", "+%d%%"]},
	"iron_staff_helm": {"what": "mana_regen", "with": "staff", "row": ["Staff mana", "+%d%%"]},
}
static var MUCH := {"bronze_sword_helm": 0.05, "bronze_hammer_helm": 0.05, "bronze_bow_helm": 0.05, "bronze_staff_helm": 0.05,
	"iron_sword_helm": 0.08, "iron_hammer_helm": 0.08, "iron_bow_helm": 0.08, "iron_staff_helm": 0.08}


## How much of `what` this piece gives with this kind of weapon in the hand (0.0: none).
static func of(id: String, what: String, weapon := "") -> float:
	var g: Dictionary = GIVES.get(id, {})
	if g.is_empty() or str(g["what"]) != what or (g.has("with") and str(g["with"]) != weapon):
		return 0.0
	return maxf(float(MUCH.get(id, 0.0)), 0.0)


## The row an item's card shows for what it gives ([] if it only guards).
static func row_of(id: String) -> Array:
	var g: Dictionary = GIVES.get(id, {})
	if g.is_empty():
		return []
	var much := float(MUCH.get(id, 0.0))
	return [g["row"][0], str(g["row"][1]) % roundi(much if str(g["what"]) == "dodges" else much * 100.0)]
