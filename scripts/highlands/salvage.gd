extends RefCounted
## SPARE WEAPON PARTS BROKEN DOWN INTO MEMORY (23 December 2026). The Game Bible (Weapons doc): "Salvaging: spare found
## parts break down into Memory ... rarer parts give more; uniques ask first", and "Breaking down or selling a part used
## in a preset warns first, naming the preset."
##
## What can be broken down is a FOUND part the forge keeps for you (whatever you carried in is kept as you open its
## screen). Never a made part (it was only bars). A part in the weapon in your hand, or in one you have put away, has to
## come out first. The Memory goes to what you carry, to give to the forge like any other.
##
## The page of the forge's screen that shows this is scripts/ui/salvage_page.gd.
##
## Claude's choices: what each rarity gives (`WORTH`; the smith asks 40, 80 and 120 to remake one in copper); epics ask
## to be pressed twice too, not uniques alone; which weapon and preset a part is in is said beside it.

const SwingBuild := preload("res://scripts/weapon/swing_build.gd")
const Rarity := preload("res://scripts/highlands/rarity.gd")

static var WORTH := {"common": 15, "rare": 40, "epic": 90, "legendary": 200}
const ORDER := ["common", "rare", "epic", "legendary"]
const SLOTS := [0, 1, 2, 4]              # where a saved weapon keeps its parts (SwingBuild.get_data)


## The found parts player i could break down: [{id, name, rarity, memory, held, preset}], the commonest first. `held`:
## the weapon of theirs it is in ("" if none), `preset`: the name of a preset it is in ("").
static func parts(game, i: int) -> Array:
	var out: Array = []
	if game == null or i < 0 or i >= (game.owned as Array).size() or not (game.owned[i] is Array):
		return out
	for id in game.owned[i]:
		if not (id is String) or SwingBuild.FITTINGS.has(id) or not SwingBuild.know(id):
			continue
		var rarity := SwingBuild.rarity(id)
		if not WORTH.has(rarity):
			continue
		out.append({"id": id, "name": Rarity.name_of(Rarity.part_thing(id)), "rarity": rarity, "memory": int(WORTH[rarity]),
			"held": held_in(game.builds[i], id), "preset": preset_of(game.builds[i], id)})
	out.sort_custom(func(a, b):
		var ra := ORDER.find(a["rarity"])
		var rb := ORDER.find(b["rarity"])
		return ra < rb if ra != rb else str(a["name"]) + str(a["id"]) < str(b["name"]) + str(b["id"]))
	return out


## Has player i anything to break down (kept at the forge or carried in)?
static func any(game, i: int) -> bool:
	if not parts(game, i).is_empty():
		return true
	if game == null or i < 0 or i >= (game.owned as Array).size() or not (game.owned[i] is Array) or game.tools == null:
		return false
	for s in game.tools.bag_of(i).slots:
		if Rarity.is_part(s[0]) and WORTH.has(Rarity.of(s[0])):
			return true
	return false


static func _has(data, id: String) -> bool:
	return data is Array and SLOTS.any(func(k): return k < (data as Array).size() and data[k] is String and data[k] == id)


## The weapon (of the ones carried: in the hand or put away) that has this part, "" if none.
static func held_in(build, id: String) -> String:
	if _has(build.get_data(), id):
		return str(build.weapon())
	for kind in build.stowed:
		if _has(build.stowed[kind], id):
			return str(kind)
	return ""


## A preset that has this part, by its name; "" if none. (The preset in use is the weapon itself.)
static func preset_of(build, id: String) -> String:
	for k in build.preset_data.size():
		if k != build.preset and _has(build.preset_data[k], id):
			return _called(build.weapon(), build.preset_names, k)
	for kind in build._presets_away:
		var away: Array = build._presets_away[kind]
		for k in (away[1] as Array).size():
			if k != int(away[0]) and _has(away[1][k], id):
				return _called(str(kind), away[2], k)
	return ""


static func _called(kind: String, names: Array, k: int) -> String:
	var given := str(names[k]).strip_edges() if k < names.size() and names[k] != null else ""
	return "%s preset %s%s" % [kind, SwingBuild.PRESET_LETTERS[k], " (%s)" % given if given != "" else ""]


## Does it ask to be pressed twice? The words, or "" if it goes at once.
static func asks(part: Dictionary) -> String:
	if str(part["preset"]) != "":
		return "It is in your %s. Press again to break it down." % part["preset"]
	if str(part["rarity"]) == "legendary":
		return "There is only one of these. Press again to break it down."
	if str(part["rarity"]) == "epic":
		return "An epic part. Press again to break it down."
	return ""


## Player i breaks it down. "" if it was done, otherwise why not.
static func break_down(game, i: int, id: String) -> String:
	for part in parts(game, i):
		if str(part["id"]) != id:
			continue
		if str(part["held"]) != "":
			return "It is in your %s. Take it out first." % part["held"]
		(game.owned[i] as Array).erase(id)
		var purse = game.loot.purses[i]
		purse.memory += int(part["memory"])
		purse.gained["memory"] = game.loot.clock
		return ""
	return "The forge does not keep that for you."
