extends RefCounted
## THREE SMALL HINTS (version 169). A new player's test of version 167 found that the game seldom says what to do next.
## All three are Claude's choice, not Darren's: each has a switch in the lab (Pip and waystone, "Hints for a new player")
## and each can be taken out by itself. With all three out, this file and the lines that ask it go.
##
##   1. THE HORN'S PIECES. Once Pip has told of the horn, the goal reads "Find the horn's pieces (1 of 3)" until the squad
##      can join them, then sends them to the forge, and is as it was once the horn is whole. (`aim`, asked by folk.gd
##      `aim` last of all, so everything that came before "Find a way into the Scrapyard" still does.)
##   2. BRONZE FIRST. Once a world, when Pip is spoken to with a piece of the horn in somebody's bag, he says to have bronze
##      before facing Rattlecrown. Never in a fight, and not to a squad that fights with bronze. (`bronze_due`, folk.gd `talk`;
##      kept with what the squad has found, "bronze_told". The words are a stand-in and not voiced.)
##   3. THE PICKAXE. The first time a character stands at tin, and at copper, with something else in hand, a prompt over
##      the ore names it and shows the button that picks the pickaxe. (`ore`, once a tick; what a character has been told is
##      in its own save, "ore_told".)
##
## The rules here are worked out from the game alone, the same on two computers; only which prompts are drawn is each
## computer's own.

const Net := preload("res://scripts/net/net.gd")
const SwingBuild := preload("res://scripts/weapon/swing_build.gd")
const LandMap := preload("res://scripts/highlands/land_map.gd")
const Art := preload("res://scripts/art.gd")
const Taught := preload("res://scripts/highlands/taught.gd")

static var HORN := 1.0               # the lab's switches
static var BRONZE := 1.0
static var PICKAXE := 1.0

const FIND_PIECES := "Find the horn's pieces (%d of 3)."
const JOIN_PIECES := "Take the horn's pieces to the forge."
const BRONZE_LINE := "Before you blow that horn: bronze in your hands, bronze on your back. Rattlecrown eats tin for breakfast."
const ORE_WORDS := "%s: take out your pickaxe"

const TILE := 16.0 * Art.PIXEL
const ORES := {LandMap.TIN: "tin_ore", LandMap.COPPER: "copper_ore"}
const NEAR := 28.0                   # world units from a player's feet to the ore's tile (a tile is 32) ...
const STILL := 18                    # ... for this many ticks, so that nobody who only runs past is told
const READ := 120                    # ticks the prompt has to have been up to count as read when they walk off
const LIFT := 26.0                   # how far over the ore's tile the prompt stands ...
const OVER_HEAD := 60.0              # ... and at least this far over the feet of whoever reads it, clear of their head
const ROW := 20.0 * Art.VIEW_UNIT     # a second player's stands this much over the first's (one is 18 of the screen's dots high) ...
const WIDE := 190.0 * Art.VIEW_UNIT   # ... when they are nearer than this from side to side (one is about 185 dots wide)

var levels                           # levels.gd
var told: Array = []                 # for each player, the ores (their items' names) their character has been told of
var _at: Array = []                  # for each player: {ore, tile, ticks: there without a break}
var _shown: Array = []               # for each player: {ore: ticks its prompt has been up}
var taught := Taught.new()           # the tips each character has been shown (taught.gd)


func _init(levels_) -> void:
	levels = levels_
	Taught.now = taught


# --- 1. The horn's pieces ------------------------------------------------------------------------

## The goal's words while the horn is still in pieces; "" when there is nothing to say. `quest`: what crown.gd says is next.
static func aim(quest: Dictionary, pieces: int) -> String:
	if HORN <= 0.0:
		return ""
	match str(quest.get("id", "")):
		"crown": return FIND_PIECES % pieces
		"mend": return JOIN_PIECES
	return ""


# --- 2. Bronze first -----------------------------------------------------------------------------

## Is it time for Pip to speak of bronze to player i?
func bronze_due(i: int) -> bool:
	var folk = levels.game.folk
	var crown = folk.crown()
	if BRONZE <= 0.0 or folk.found.has("bronze_told") or crown == null or int(crown.beaten) > 0 or crown.fighting():
		return false
	return (folk.pieces() > 0 or crown.horn) and not levels.game.fight_near(i) and not levels.game.builds.any(_is_bronze)


static func _is_bronze(build) -> bool:
	var shot := str(build.arrows)        # (a bow hits with its arrows' metal, a staff with its crystal's)
	var by: Dictionary = SwingBuild.ARROWS.get(shot, SwingBuild.CRYSTALS.get(shot, SwingBuild.head_part(build.blade)))
	return str(by.get("metal", "")) in ["bronze", "iron", "steel"]


# --- 3. The pickaxe at the first ore -------------------------------------------------------------

## Once a tick, after what can be used has been worked out (highlands.gd): the prompts to add are put into `prompts`.
func ore(prompts: Array) -> void:
	var up: Array = []                   # where this tick's prompts stand
	for i in levels.players.size():
		_room_for(i)
		var id := _ore_at(i)
		if id == "":
			continue
		var tile: Vector2i = _at[i]["tile"]
		_shown[i][id] = int(_shown[i].get(id, 0)) + 1
		if Net.online() and i != Net.me():
			continue
		var pad: bool = levels.players[i].input.on_pad()
		var at := Vector2((float(tile.x) + 0.5) * TILE, minf(float(tile.y) * TILE - LIFT, levels.players[i].global_position.y - OVER_HEAD))
		for other: Vector2 in up:            # (the first player's is lowest, so one look over them in order is enough)
			if absf(other.x - at.x) < WIDE and absf(other.y - at.y) < ROW:
				at.y = other.y - ROW
		up.append(at)
		prompts.append({"at": at, "pad": pad, "side": 0,
			"text": ORE_WORDS % levels.game.tools.Bag.name_of(id), "button": "select", "key": str(levels.game.tools.FIRST_TOOL + 1)})


func _room_for(i: int) -> void:
	while told.size() <= i:
		told.append([])
	while _at.size() <= i:
		_at.append({})
		_shown.append({})


## The ore whose prompt player i should see on this tick ("" for none). Told from here on: whoever has the pickaxe in hand
## there, or walks off after the prompt has been up long enough to read.
func _ore_at(i: int) -> String:
	var game = levels.game
	var p = levels.players[i]
	var was: Dictionary = _at[i]
	if PICKAXE <= 0.0 or not is_instance_valid(p) or p.is_down or p.frozen or p.input.menu or p.hands_full or game.fight_near(i):
		_at[i] = {}
		return ""
	var here := _nearest(i, p.global_position)
	if here.is_empty() or here["ore"] != was.get("ore", ""):
		if int(_shown[i].get(was.get("ore", ""), 0)) >= READ:
			_tell(i, str(was["ore"]))
		_at[i] = here
		return ""
	here["ticks"] = int(was["ticks"]) + 1
	_at[i] = here
	if game.tools.tool_of(i) == "pickaxe":
		_tell(i, str(here["ore"]))
		_at[i] = {}
		return ""
	return str(here["ore"]) if int(here["ticks"]) >= STILL and not p.interact_ready and game.tools.slot_of(i, game.tools.FIRST_TOOL) != "" else ""


## The nearest ore player i's character has not been told of and stands at: {ore, tile, ticks: 0}, or {}.
func _nearest(i: int, from: Vector2) -> Dictionary:
	var left: Array = ORES.keys().filter(func(k): return not told[i].has(ORES[k]))
	var out := {}
	if left.is_empty():
		return out
	var best := NEAR
	var map = levels.game.map
	var mid := Vector2i((from / TILE).floor())
	for y in range(mid.y - 1, mid.y + 2):
		for x in range(mid.x - 1, mid.x + 2):
			if not map.kind(x, y) in left or not map.ore_shows(x, y):
				continue
			var tile := Rect2(Vector2(x, y) * TILE, Vector2(TILE, TILE))
			var d := from.distance_to(from.clamp(tile.position, tile.end))
			if d < best:
				best = d
				out = {"ore": ORES[map.kind(x, y)], "tile": Vector2i(x, y), "ticks": 0}
	return out


func _tell(i: int, id: String) -> void:
	if not told[i].has(id):
		told[i].append(id)
		told[i].sort()


## What player i's character has been told, for its save.
func data(i: int) -> Dictionary:
	_room_for(i)
	return {"ore_told": (told[i] as Array).duplicate(), "taught": taught.data(i)}


## And back. A character from before the hints that holds an ore, or anything made of it, knows it already.
func set_data(i: int, d: Dictionary) -> void:
	_room_for(i)
	taught.set_data(i, d.get("taught"))
	told[i] = []
	if d.get("ore_told") is Array:
		for id in ORES.values():
			if id in d["ore_told"]:
				_tell(i, id)
		return
	var bag = levels.game.tools.bag_of(i)
	var makes: Array = levels.game.tools.hands[i].belt.values()
	for metal in ["tin", "copper"]:
		if [metal + "_ore", metal + "_bar", "bronze_bar"].any(func(id): return bag.count(id) > 0) or metal in makes or "bronze" in makes:
			_tell(i, metal + "_ore")
