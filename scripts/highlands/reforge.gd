extends Node
## THE SMITH REMAKES A WEAPON PART IN A BETTER METAL (small sites batch, 23 December 2026).
##
## The Game Bible (Weapons doc, "Reforging and salvaging"): "the smith remakes it in a better metal, keeping shape,
## combo and seats. The forge's upgrade level caps the metal: up to bronze until Twice is repaired"; found parts are
## "allowed but expensive, for keeping a favourite. It keeps its base type, effect and seats and comes out at the bottom
## of the new metal's range (-10%). Cost: the bars to craft that part in the new metal plus Memory by rarity, scaling
## with the metal." And the side quest The Keepers' Quarry: with the keepers' tongs "reforging costs a third less".
##
## This is the RULES, asked by the crafting stations' own screen (scripts/ui/station_screen.gd) as if it were a station:
## `RECIPES`, `keys_for`, `needs_of`, `why_not`, `make` and the rest have the shape stations.gd gives them. A key is
## "<the part you have>><the metal>".
##
## Claude's choices: it is done by walking up to the smith (not a row of the forge's screen); a crafted part costs the
## bars the anvil would ask for it, and no wood or feathers; a found part's Memory (`MEMORY`, times the metal's step:
## copper 1, bronze 2, iron 3); a part is only listed in a metal it comes out stronger in; the old part is used up, and every
## weapon and preset that had it has the new one; a third less is rounded, and never under one bar. Uniques wait (the
## Bible: "later ... with a rare material from a later boss"). A gut string has no metal, so there is nothing to remake.
##
## IRON (31 December 2026): listed once the forge has Rattlecrown's rings (the Bible: "then iron"), and once the player has
## held iron. A found part gets the seats an iron one has (swing_build.gd HEAD_SEATS_LATE, GRIP_SEATS_LATE), so a rare head
## and a heavy grip gain one; what was threaded stays where it was.

const SwingBuild := preload("res://scripts/weapon/swing_build.gd")
const SwordArt := preload("res://scripts/weapon/sword_art.gd")
const Stations := preload("res://scripts/highlands/stations.gd")
const Bag := preload("res://scripts/highlands/bag.gd")
const Near := preload("res://scripts/highlands/near_chests.gd")
const SmithScreen := preload("res://scripts/ui/smith_screen.gd")

const KIND := "smith"
const NET_NAME := "smith"                    # what the screen may ask of it online (scripts/net/net.gd `act`)
const NET_ACTS := ["make"]
const RECIPES := {KIND: true}
const NAMES := {KIND: "The smith"}
const WHAT := {KIND: "a better metal for a part you have"}
const PAGES := {KIND: ["sword", "bow", "hammer", "staff"]}
const PAGE_NAMES := {"sword": "Swords", "bow": "Bows", "hammer": "Hammers", "staff": "Staffs"}
const BREAK := "break:"                      # (no such rows here)
const STEP := {"copper": 1, "bronze": 2, "iron": 3, "steel": 4}     # what a found part's Memory is multiplied by

static var MEMORY := {"common": 40, "rare": 80, "epic": 120}
static var LESS := 0.33                      # with the tongs: this much less of everything

var game
var players: Array = []
var tools := Purse.new()                     # what the screen counts from: the inventory, and the Memory you carry
var screen
var has_tongs := func() -> bool: return false


## What a player has to pay with, in the shape the screen asks: `bag_of(i).count(item)`.
class Purse extends RefCounted:
	var game
	var who := 0

	func bag_of(i: int) -> Purse:
		who = i
		return self

	func count(item: String) -> int:
		if game == null:
			return 0
		return int(game.levels.carried(who)) if item == "memory" else int(game.tools.bag_of(who).count(item))


func _ready() -> void:
	tools.game = game
	screen = SmithScreen.new()
	screen.stations = self
	add_child(screen)


## The smith's screen opens for player i, with whatever parts they carried in now at the forge.
func open(i: int) -> void:
	if game == null or i < 0 or i >= players.size():
		return
	if game.owned[i] != null:
		game.loot.keep_parts(i)
	screen.open(i, KIND)


# --- What becomes what ----------------------------------------------------------------------

## The crafted part `id` as the anvil makes it in `metal` ("" if it is no crafted part with a metal).
static func made_in(id: String, metal: String) -> String:
	for kind in SwingBuild.WEAPON_ORDER:
		for m in SwingBuild.CRAFT_METALS:
			var at := SwingBuild.made_parts(kind, m).find(id)
			if at >= 0:
				return str(SwingBuild.made_parts(kind, metal)[at])
	return ""


## What a part becomes in that metal: its id ("" if it cannot be remade, or would come out no stronger).
static func becomes(id: String, metal: String) -> String:
	if not (metal in SwingBuild.CRAFT_METALS):
		return ""
	var bits := SwingBuild.found_bits(id)
	if bits.is_empty():
		var made := made_in(id, metal)
		return made if made != "" and _strength(made) > _strength(id) else ""
	var new := SwingBuild.found_id(str(bits["base"]), str(bits["rarity"]), metal, -roundi(SwingBuild.ROLL * 100.0), str(bits["effect"]))
	return new if _worth(new, metal) > _worth(id, metal) + 0.001 else ""


## How strong a part's metal makes it, its roll counted in.
static func _strength(id: String) -> float:
	var bits := SwingBuild.found_bits(id)
	if not bits.is_empty():
		return float(SwingBuild.METALS[bits["metal"]]) * (1.0 + float(bits["roll"]))
	return float(SwingBuild.METALS.get(metal_from(id), 0.0))


## What a found part is worth to its weapon, its roll counted in: a blade's or a hammer head's metal; half the metal of a
## bow's limbs and a staff's head, the other half being the arrows' or the crystal's (asked with ones of `metal`); the
## share a grip-type or pommel-type part gives of what it adds. (Until version 166 only the metal was asked, and he offered
## to remake a well rolled copper bow, staff, grip or pommel into a bronze one that gave less.)
static func _worth(id: String, metal: String) -> float:
	var bits := SwingBuild.found_bits(id)
	var roll := 1.0 + float(bits["roll"])
	match str(part_place(id)[0]):
		"blade": return float(SwingBuild.METALS[bits["metal"]]) * roll
		"head", "limbs":
			return (SwingBuild.both_metals(str(bits["metal"]), metal) if str(part_place(id)[1]) != "hammer" else float(SwingBuild.METALS[bits["metal"]])) * roll
	return float(SwingBuild.FOUND_SHARE[bits["metal"]]) * roll


## The metal the part of a remaking is of now ("tin_broadsword>bronze": "tin"), for the slip.
static func metal_from(key: String) -> String:
	var id := str(_split(key)[0])
	var bits := SwingBuild.found_bits(id)
	if not bits.is_empty():
		return str(bits["metal"])
	for m in SwingBuild.CRAFT_METALS:
		for kind in SwingBuild.WEAPON_ORDER:
			if id in SwingBuild.made_parts(kind, m):
				return str(m)
	return ""


static func _split(key: String) -> Array:
	var at := key.rfind(">")
	return [key.left(at), key.substr(at + 1)] if at > 0 else [key, ""]


static func part_place(id: String) -> Array:
	SwingBuild.know(id)
	return Stations.part_place(id)


static func part_icon(id: String) -> Texture2D:
	return SwordArt.icon(id)


# --- What the screen asks -------------------------------------------------------------------

## Every remaking there is for player i on a page (a weapon): crafted parts first, the lower metal first.
func keys_for(_kind: String, i: int, page := "") -> Array:
	var out: Array = []
	if game == null or i < 0 or i >= game.owned.size() or game.owned[i] == null:
		return out
	var mine: Array = game.owned[i]
	for found in [false, true]:
		for metal in STEP:
			if not _works(i, metal):
				continue
			for id in mine:
				if str(id).contains("~") != found or (part_place(str(id)) + ["", ""])[1] != page:
					continue
				var new := becomes(str(id), metal)
				if new != "" and not (new in mine):
					out.append("%s>%s" % [id, metal])
	return out


## Does he work this metal for player i yet? Iron not before the forge has the rings, or before they have held any (a row in
## a metal nobody has seen would say nothing). What waits for a lesson, bronze, is listed as "not taught".
func _works(i: int, metal: String) -> bool:
	return not Stations.LATER.has(metal) or Stations.done_here(str(Stations.LATER[metal]), game) \
		and Near.shows("", {metal + "_bar": 1}, game.tools.bag_of(i), game.loot, chests_by(i))


func recipe(key: String) -> Dictionary:
	var k := _split(key)
	var id := becomes(k[0], k[1])
	return {"gives": "part", "id": id, "from": k[0], "metal": k[1]} if id != "" else {}


func name_of(key: String) -> String:
	var r := recipe(key)
	if r.is_empty():
		return key
	var name := str(SwingBuild.part_entry(str(r["id"])).get("name", key))
	return "%s, in %s" % [name, r["metal"]] if str(r["id"]).contains("~") else name


## What it takes: the bars the anvil asks for a part like it in the new metal and, for a found one, Memory.
func needs_of(key: String) -> Dictionary:
	var r := recipe(key)
	if r.is_empty():
		return {}
	var id := str(r["id"])
	var place := part_place(id)
	var row := str(place[1])
	if place[0] == "grip" or place[0] == "haft" or place[0] == "shaft":
		row = "grip"
	elif place[0] in ["pommel", "string", "counterweight", "cap"]:
		row = "butt"
	elif place[0] == "arrows":
		row = "arrows"
	elif place[0] == "crystal":
		row = "crystals"
	var out := {"%s_bar" % r["metal"]: _less(int(Stations.PART_NEEDS[row]["bar"]))}
	var rarity := SwingBuild.rarity(id)
	if MEMORY.has(rarity):
		out["memory"] = _less(int(MEMORY[rarity]) * int(STEP[r["metal"]]))
	return out


func _less(n: int) -> int:
	return maxi(roundi(float(n) * (1.0 - LESS)), 1) if has_tongs.call() else n


func has_it(_i: int, _key: String) -> bool:
	return false                 # (what would give nothing is not listed)


## Nothing listed here waits for something else to be done in the world (stations.gd): `_works` leaves it out.
func waits(_key: String) -> String:
	return ""


func opener(_key: String) -> String:
	return ""


func short_of(_key: String, _step: int) -> String:
	return ""


func later(_key: String) -> bool:
	return false


## Bronze waits for Pip's lesson, here as at the anvil.
func locked(i: int, key: String) -> bool:
	return str(_split(key)[1]) == "bronze" and not game.loot.knows(i, "bronze")


## Every row there could be (nothing here waits until it has been held, as a station's recipes do).
func all_keys(kind: String, i: int, page := "") -> Array:
	return keys_for(kind, i, page)


## The chests player i can reach into from where they stand by the smith, as at any station.
func chests_by(i: int) -> Array:
	return Near.by(game.loot, players, i) if game != null else []


## How many of a thing player i has to pay with: what they carry and what lies in the chests nearby; or their Memory.
func have(i: int, item: String) -> int:
	var own: int = tools.bag_of(i).count(item)
	return own if item == "memory" or game == null else own + Near.inside(game.loot, chests_by(i), item)


## What a remaking would take out of the chests nearby: {item: how many}.
func from_chests(i: int, key: String) -> Dictionary:
	var out := {}
	var needs := needs_of(key)
	for item in needs:
		if item == "memory":
			continue
		var more := mini(int(needs[item]) - int(tools.bag_of(i).count(str(item))), Near.inside(game.loot, chests_by(i), str(item)))
		if more > 0:
			out[item] = more
	return out


func why_not(i: int, key: String) -> String:
	if recipe(key).is_empty() or Stations.LATER.has(_split(key)[1]) and not Stations.done_here(str(Stations.LATER[_split(key)[1]]), game):
		return "There is nothing to remake."
	if locked(i, key):
		return "Pip teaches bronze, for a rug."
	var needs := needs_of(key)
	for item in needs:
		var there := have(i, str(item))
		if there < int(needs[item]):
			var what := "Memory" if item == "memory" else Bag.name_of(str(item)).to_lower() + ("s" if int(needs[item]) != 1 else "")
			return "He needs %d %s (you have %d)." % [int(needs[item]), what, there]
	return ""


func text_of(key: String) -> String:
	var r := recipe(key)
	if r.is_empty():
		return ""
	var from := str(r["from"])
	if not from.contains("~"):
		return "Your %s, remade. Every weapon that has it keeps its runes." % str(SwingBuild.part_entry(from).get("name", "part"))
	var more := int(SwingBuild.part_entry(str(r["id"])).get("slots", 0)) - int(SwingBuild.part_entry(from).get("slots", 0))
	var words := "Your %s keeps its kind%s." % [str(SwingBuild.part_entry(from).get("name", "part")), " and gains a seat" if more > 0 else " and its seats"]
	var adds := SwingBuild.mod_words(SwingBuild.found_mods(SwingBuild.part_entry(str(r["id"]))))
	if adds != "":
		return "%s It adds %s. Before: %s." % [words, adds, SwingBuild.mod_words(SwingBuild.found_mods(SwingBuild.part_entry(from)))]
	return words + " Power %.1f becomes %.1f." % [_strength(from), _strength(str(r["id"]))]


## The smith remakes it: the bars and the Memory are gone, and so is the old part, everywhere it was. "" or why not.
func make(i: int, key: String, _place := -1) -> String:
	var why := why_not(i, key)
	if why != "":
		return why
	var r := recipe(key)
	var needs := needs_of(key)
	var near := chests_by(i)
	for item in needs:
		if item == "memory":
			game.loot.purses[i].memory -= int(needs[item])
		else:
			Near.take(game.loot, near, game.tools.bag_of(i), str(item), int(needs[item]))
	var mine: Array = game.owned[i]
	mine[mine.find(r["from"])] = r["id"]
	if game.builds[i].swap_part(str(r["from"]), str(r["id"])):
		game.builds[i].changed.emit()
	return ""
