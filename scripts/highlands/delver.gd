extends Node
## THE DELVER'S PERKS (Darren, 24 December 2026: "Yes add them in"). The tree's words are perks.gd's and which perks
## somebody has is levels.gd's; what the eight of them do is here, and other scripts ask this one with a line each:
##   ORE SENSE       ore and chests near a Delver shimmer through the rock, for the whole squad (the ore is levels.gd's
##                   `_sense`, the chests `_sense_chests` here, drawn over the chest). Hidden rooms are left to Nib and the Dowsing Rod.
##   VEIN BREAKER    a piece of ore broken by a Delver cracks the ore touching it: that takes SHARE of the blows, from
##                   anybody (tools.gd `need_of` asks `cracked`, and `_break` says `mined`).
##   RECALL          nothing hunting you, Use held for RECALL_TIME: the Memory you carry goes to the forge, less LOST.
##   FIELD ANVIL     one small anvil, set up with the Builder's Tool out of the by-hand list (stations.gd `make`). It is
##                   a piece of base building (build_pieces.gd "field_anvil") that costs nothing and gives nothing back.
##   LADEN           `laden(i)`: up to LADEN_MOST harder with a whole level's worth of Memory on you.
##   SECOND LOOK     `second_look(e, part, source)`: a part an elite drops is rolled twice (loot.gd `foe_died`).
##   DEEP POCKETS    is gear.gd's `size_of`; a row that closes puts what was in it back in the inventory (`settle`).
##   ORE KNOWLEDGE   what your character has learnt from each ore (ORES), one of them at work at a time. Always on.
##
## Darren's own words: Second Look, "the delver has to have damaged the enemy"; Ore Knowledge, "each ore u mined unlocks
## and u pick what bonus you want based on ore you have mined", "It's just a passive bonus", and its name, "Ore knowledge
## or something". The rest that nobody has confirmed is in the README ("The Delver's perks"), as Claude's.
##
## NOTHING OUTLASTS ITS PERK: `tick` looks at what each player has now. Forget the perk (or go where it is asleep) and
## the cracks close, the anvil goes and the bonus stops. What a character has learnt from ores is never forgotten.
##
## A NEW ORE, for a later biome: one row in ORES, and its number above.

const Art := preload("res://scripts/art.gd")
const Net := preload("res://scripts/net/net.gd")
const Sfx := preload("res://scripts/sfx.gd")
const Sim := preload("res://scripts/sim.gd")
const LandMap := preload("res://scripts/highlands/land_map.gd")
const Rarity := preload("res://scripts/highlands/rarity.gd")
const ItemArt := preload("res://scripts/highlands/item_art.gd")
const Armour := preload("res://scripts/highlands/armour.gd")
const SwingBuild := preload("res://scripts/weapon/swing_build.gd")

const TILE := 32.0
const FEET := 14.0                       # a player's feet are this far under their middle
const PIECE := "field_anvil"             # the anvil's name in build_pieces.gd, stations.gd and the save
const USE_REACH := 52.0                  # how near the anvil you stand to use it
const NO_ROOM := [["Not in the Scrapyard", "Not in the Scrapyard."], ["Not by the door", "Not in front of the cave's door."],
	["Not here", "Nothing can be built on this ground."]]      # what build.gd says of a tile -> what the list says
const MOVED := 0.3                       # the stick pushed further than this is walking: a Recall stops
const SENSE_EVERY := 0.5
const SAID_AFTER := 0.6                  # Use held this long with nothing to send says why (a tap says nothing)
const MOTE := Color("#e0a94e")           # Memory's own amber
const MOTE_DIM := Color("#8a6330")

static var SHARE := 0.5                  # Vein Breaker: the blows cracked ore takes, as a share of what it took whole
static var RECALL_TIME := 3.0            # Recall: seconds Use is held
static var RECALL_LOST := 0.2            # and the share of the Memory lost on the way
static var LADEN_MOST := 0.10            # Laden: how much harder at the most (Darren: "can be 10%")
static var LADEN_FULL := 1.0             # and how many levels' worth of Memory that takes
static var TIN_QUICKER := 0.05           # Ore Knowledge: tin's attack speed ...
static var COPPER_CRIT := 0.05           # ... and copper's crit chance

## Every ore there is to learn from: the tile it is mined from, what it adds (`gift`: what player.gd asks for by name),
## the number (a static var here, so the lab can move it) and its words.
const ORES := [
	{"id": "tin", "name": "Tin", "kind": LandMap.TIN, "gift": "quicker", "number": "TIN_QUICKER", "says": "%d%% quicker attacks", "items": ["tin_ore", "tin_bar"]},
	{"id": "copper", "name": "Copper", "kind": LandMap.COPPER, "gift": "crit", "number": "COPPER_CRIT", "says": "+%d%% crit chance", "items": ["copper_ore", "copper_bar"]},
]
## What could not have been made without an ore: a bronze thing takes both.
const MADE_OF := {"tin": ["tin"], "copper": ["copper"], "bronze": ["tin", "copper"]}

const NET_NAME := "delver"

var game
var map
var players: Array = []
var learnt: Array = []        # for each player, the ores their character has mined: ["tin", ...]
var chosen: Array = []        # and the one whose bonus they picked ("" none)
var sensed: Array = []        # the chests Ore Sense shows now (their numbers in loot.gd's list)
var sense_in := 0.0
var cracks := {}              # Vein Breaker: tile key -> the player who cracked it
var anvils := {}              # Field Anvil: a character's id -> the tile theirs stands on
var calls: Array = []         # Recall: for each player, seconds Use has been held (-1: not at it)
var hooks: Array = []         # for each player, their entry in the game's interactables
var looks: Node2D


func setup(world: Node2D, d) -> void:
	for i in players.size():
		learnt.append([])
		chosen.append("")
		calls.append(-1.0)
		_hook(i)
	looks = Looks.new()
	looks.of = self
	looks.z_index = 60
	looks.add_to_group("unlit")
	world.add_child(looks)
	set_world_data(d)


func has(i: int, perk: String) -> bool:
	return game != null and game.levels != null and game.levels.has(i, perk)


func _name(i: int) -> String:
	return game.loot._forge_name(i)


## The player whose character this is (-1: nobody playing).
func _whose(id: String) -> int:
	for i in players.size():
		if _name(i) == id:
			return i
	return -1


func tick(delta: float) -> void:
	sense_in -= delta
	if sense_in <= 0.0:
		sense_in = SENSE_EVERY
		_sense_chests()
	for k in cracks.keys():
		if not has(int(cracks[k]), "vein_breaker"):
			cracks.erase(k)
	_tick_anvils()
	for i in players.size():
		_tick_recall(i, delta)
	looks.queue_redraw()


# --- Ore Sense ---------------------------------------------------------------------------------

## The chests within reach of anybody's Ore Sense (twice a second): shut ones of the land's, not one in a hidden room
## nobody has found, and not the storage a player put down.
func _sense_chests() -> void:
	sensed = []
	for k in game.loot.chests.size():
		var ch: Dictionary = game.loot.chests[k]
		if int(ch["state"]) != 0 or bool(ch["veiled"]) or bool(ch["store"]) or bool(ch["gone"]):
			continue
		var at := _middle(ch["plan"]["tile"])
		for i in players.size():
			if is_instance_valid(players[i]) and has(i, "ore_sense") and players[i].global_position.distance_to(at) <= game.levels.ORE_SENSE_TILES * TILE:
				sensed.append(k)
				break


# --- Vein Breaker and what an ore teaches ----------------------------------------------------------

static func key(t: Vector2i) -> int:
	return t.y * LandMap.SIZE + t.x


## Has a Vein Breaker cracked this tile?
func cracked(t: Vector2i) -> bool:
	return cracks.has(key(t))


static func row_of(id: String) -> Dictionary:
	for r in ORES:
		if str(r["id"]) == id:
			return r
	return {}


## Player i's pickaxe has just broken this tile, which was rock of this kind.
func mined(i: int, t: Vector2i, kind: int) -> void:
	cracks.erase(key(t))
	var ore := ""
	for r in ORES:
		if int(r["kind"]) == kind:
			ore = str(r["id"])
	if ore == "":
		return
	if not ore in learnt[i]:
		learnt[i].append(ore)
		if has(i, "ore_knowledge"):
			_tell(i, "You know %s now: %s. Pick it at the forge." % [str(row_of(ore)["name"]).to_lower(), words(ore)])
	if not has(i, "vein_breaker"):
		return
	for y in range(-1, 2):
		for x in range(-1, 2):
			var o := t + Vector2i(x, y)
			if map.inside(o.x, o.y) and map.kind(o.x, o.y) in [LandMap.TIN, LandMap.COPPER] and not cracks.has(key(o)):
				cracks[key(o)] = i


## The cracked tiles there are to see, as tools.gd's `wear` has them (it draws the cracks).
func crack_marks(clock: float) -> Array:
	var out: Array = []
	for k in cracks:
		var t := Vector2i(int(k) % LandMap.SIZE, int(k) / LandMap.SIZE)
		if map.ore_shows(t.x, t.y):
			out.append({"hits": 1.0 - SHARE, "need": 1.0, "at": clock, "target": {"tile": t, "kind": map.kind(t.x, t.y)}})
	return out


# --- Ore Knowledge ---------------------------------------------------------------------------

## What an ore's bonus is worth now.
func worth(ore: String) -> float:
	var r := row_of(ore)
	return float(get_script().get(str(r["number"]))) if not r.is_empty() else 0.0


## "5% quicker attacks"
func words(ore: String) -> String:
	return str(row_of(ore)["says"]) % roundi(worth(ore) * 100.0)


## What player p's ore gives of this ("quicker", "crit"): 0 without the perk, or with nothing picked.
func gift(p, what: String) -> float:
	var i := players.find(p)
	if i < 0 or i >= chosen.size() or str(chosen[i]) == "" or not has(i, "ore_knowledge"):
		return 0.0
	return worth(str(chosen[i])) if str(row_of(str(chosen[i])).get("gift", "")) == what else 0.0


## Player i picks an ore's bonus, at the forge or a Field Anvil ("" if it is theirs now, else why not).
func pick(i: int, ore: String) -> String:
	if not has(i, "ore_knowledge"):
		return "You have not learnt Ore Knowledge."
	if not ore in learnt[i]:
		return "Mine some first."
	chosen[i] = ore
	return ""


## Player i's part of their character's save.
func data(i: int) -> Dictionary:
	return {"ores": (learnt[i] as Array).duplicate(), "ore_bonus": str(chosen[i])}


## And back. A character from before this has no "ores": what they hold says which they have mined, where it can.
func set_data(i: int, d: Dictionary) -> void:
	learnt[i] = []
	var from: Array = d["ores"] if d.get("ores") is Array else _held(i)
	for r in ORES:
		if str(r["id"]) in from:
			learnt[i].append(str(r["id"]))
	chosen[i] = str(d.get("ore_bonus", "")) if str(d.get("ore_bonus", "")) in learnt[i] else ""


## The ores player i must have mined to hold what they hold: the ore and bars in the inventory, the tools on the belt,
## armour, and parts made at the anvil (not the tin ones everybody starts with, and not what was found).
func _held(i: int) -> Array:
	var metals: Array = []
	var bag = game.tools.bag_of(i)
	var things: Array = (bag.slots as Array).map(func(s): return str(s[0])) + (game.gear.kits[i].armour as Dictionary).values() if game.gear != null else []
	for item in things:
		if Armour.has(str(item)):
			metals.append(Armour.make_of(str(item)))
		for r in ORES:
			if str(item) in r["items"]:
				metals.append(str(r["id"]))
	metals.append_array((game.tools.hands[i].belt as Dictionary).values())
	if game.owned[i] is Array:
		var start: Array = SwingBuild.kit_owned(SwingBuild.TIN_KIT)
		for id in game.owned[i]:
			if game.stations != null and game.stations.made_recipes().has(id) and not id in start:
				metals.append(str(game.stations.made_recipes()[id]["metal"]))
	var out: Array = []
	for m in metals:
		for ore in MADE_OF.get(str(m), []):
			if not ore in out:
				out.append(ore)
	return out


# --- Laden and Second Look -----------------------------------------------------------------------

## How much harder player i hits for the Memory they carry: 0 to LADEN_MOST. (levels.gd adds it to the other perks'
## damage, which together never pass its limit.)
func laden(i: int) -> float:
	if not has(i, "laden"):
		return 0.0
	var full: float = game.levels.need(mini(game.levels.level, game.levels.LEVEL_CAP - 1)) * maxf(LADEN_FULL, 0.01)
	return LADEN_MOST * clampf(float(game.levels.carried(i)) / maxf(full, 1.0), 0.0, 1.0)


## An elite or a boss, `e`, drops this part: the better of it and one more roll from the same `source`, if a player with
## Second Look has hurt it. Once, however many of them there are.
func second_look(e, part: String, source: String) -> String:
	for i in players.size():
		if has(i, "second_look") and e.threat.hurt_by.has(int(players[i].index)):
			return better(part, game.loot.roll_part(source))
	return part


## The better of two found parts: the higher rarity, then the stronger roll (its first, if they are level).
static func better(a: String, b: String) -> String:
	if a == "" or b == "":
		return a + b
	var ra := Rarity.ORDER.find(SwingBuild.rarity(a))
	var rb := Rarity.ORDER.find(SwingBuild.rarity(b))
	if ra != rb:
		return a if ra > rb else b
	return b if _strength(b) > _strength(a) else a


## How strong a found part is for its rarity: its metal's worth, moved by its roll.
static func _strength(id: String) -> float:
	var bits := SwingBuild.found_bits(id)
	return float(SwingBuild.METALS.get(str(bits.get("metal", "")), 0.0)) * (1.0 + float(bits.get("roll", 0.0)))


# --- Recall --------------------------------------------------------------------------------------

## May player i be sending their Memory home (nothing in reach to use, nobody after them, both feet still)?
func _may_call(i: int) -> bool:
	var p = players[i]
	return has(i, "recall") and not p.is_down and not p.frozen and not p.interact_ready and p.input.interact_held \
		and p.input.move.length() < MOVED and p.dodge_timer <= 0.0 and p.current_step < 0 and not p.hands_full and not game.fight_near(i)


func _tick_recall(i: int, delta: float) -> void:
	var p = players[i]
	if not is_instance_valid(p) or not _may_call(i) or (float(calls[i]) >= 0.0 and float(game.gear.kits[i].calm) < float(calls[i]) - 0.1):
		calls[i] = -1.0
		return
	if float(calls[i]) < 0.0:
		if p.input.interact_pressed:
			calls[i] = 0.0
		return
	var before := float(calls[i])
	calls[i] = before + delta
	var no := why_not_send(i)
	if no != "":
		if float(calls[i]) >= SAID_AFTER:
			calls[i] = -1.0
			_tell(i, no)
		return
	if before < SAID_AFTER and float(calls[i]) >= SAID_AFTER:
		Sfx.play(game, "pickup", -16.0, 0.7)
	if float(calls[i]) >= RECALL_TIME:
		calls[i] = -1.0
		send(i)


## Why player i has nothing to send ("" if they have).
func why_not_send(i: int) -> String:
	if game.levels.carried(i) <= 0:
		return "You carry no Memory to send."
	if game.levels.level >= game.levels.LEVEL_CAP:
		return "The forge remembers all it can for now."
	return ""


## Player i's Memory goes to the forge, less what is lost on the way. Memory the last level has no room for stays on
## them, and nothing is lost of it. {sent, lost, levels}
func send(i: int) -> Dictionary:
	var had: int = game.levels.carried(i)
	var purse = game.loot.purses[i]
	purse.memory = had - ceili(float(had) * RECALL_LOST)
	var got: Dictionary = game.levels.pour(i)
	var sent := int(got["poured"])
	var lost := mini(roundi(float(sent) * RECALL_LOST / maxf(1.0 - RECALL_LOST, 0.01)), had - sent)
	purse.memory = had - sent - lost
	Sfx.play(game, "forged", -12.0, 1.3)
	looks.went(players[i].global_position)
	if int(got["levels"]) > 0:
		_tell(i, "The squad is level %d: a point for everyone to spend at the forge" % game.levels.level)
	else:
		_tell(i, "%d Memory sent to the forge, %d lost on the way" % [sent, lost])
	return {"sent": sent, "lost": lost, "levels": int(got["levels"])}


## A line at the top of player i's own screen.
func _tell(i: int, text: String) -> void:
	if not Net.away(i):
		game.loot.tell(text)


# --- Field Anvil --------------------------------------------------------------------------------

## Player i's Field Anvil tile, or null.
func anvil_of(i: int):
	return anvils.get(_name(i))


func _here(i: int) -> Vector2i:
	return game.homes.tile_of(players[i].global_position + Vector2(0, FEET * 0.5))


## Every tile it could go on: the one player i aims at, and those round them.
func _spots(i: int) -> Array:
	var here := _here(i)
	var spots: Array = [game.homes.aim_tile(i)]
	for y in range(-2, 3):
		for x in range(-2, 3):
			spots.append(here + Vector2i(x, y))
	return spots


## Where player i would set theirs up: the tile they aim at, else the nearest free one round them. Vector2i(-1, -1):
## there is no room.
func room_for(i: int) -> Vector2i:
	var here := _here(i)
	var spots := _spots(i)
	var aim: Vector2i = spots[0]
	var best := Vector2i(-1, -1)
	var best_d := INF
	for t in spots:
		var d := Vector2(t - aim).length() + Vector2(t - here).length() * 0.5
		if d < best_d and Vector2(t - here).length() <= 3.0 and game.homes.why_not(PIECE, t) == "":
			best = t
			best_d = d
	return best


## Why player i cannot set up a Field Anvil here ("" if they can).
func why_no_anvil(i: int) -> String:
	if not has(i, "field_anvil"):
		return "Only a Delver with Field Anvil can."
	if game.fight_near(i):
		return "Not with something after you."
	return "" if room_for(i).x >= 0 else why_no_room(i)


## Why none of the tiles round player i will have it (version 162; it was "There is no room for it here." for all). The
## open ones say (build.gd `why_not`): ground nothing may be built on first, since clearing a space there would not
## help, then what stands in the way.
func why_no_room(i: int) -> String:
	var said := {}
	for t in _spots(i):
		if game.homes.open(t):
			said[game.homes.why_not(PIECE, t)] = true
	for row in NO_ROOM:
		if said.has(row[0]):
			return row[1]
	return "There is no open ground beside you." if said.is_empty() else "Something is in the way. Step into the open."


## Player i sets theirs up (the one they had goes). "" if it stands.
func set_up(i: int) -> String:
	var no := why_no_anvil(i)
	if no != "":
		return no
	var t := room_for(i)
	take_up(_name(i))
	no = game.homes.put(PIECE, t, Vector2i(-1, -1), 0, i)
	if no == "":
		anvils[_name(i)] = t
		if game.stations != null and not Net.away(i):
			game.stations.screen.close()          # (so that it is seen standing there)
	return no


## Takes a character's anvil off the land.
func take_up(id: String) -> void:
	if anvils.has(id) and stands(anvils[id]):
		game.homes.take_down({"what": "thing", "k": game.homes.key(anvils[id]), "tile": anvils[id]})
	anvils.erase(id)


func stands(t: Vector2i) -> bool:
	return str((game.homes.things.get(game.homes.key(t), {}) as Dictionary).get("id", "")) == PIECE


## One that was taken down (anybody's Builder's Tool can) is gone, and so is one whose Delver has forgotten the perk. A
## Delver who is not playing keeps theirs. One nobody has is a mistake of a save's, and goes.
func _tick_anvils() -> void:
	for id in anvils.keys():
		var i := _whose(id)
		if not stands(anvils[id]) or (i >= 0 and not has(i, "field_anvil")):
			take_up(id)
	for i in hooks.size():
		var best = _near(i)
		hooks[i]["at"] = _middle(best) if best != null else Vector2(-99999, -99999)


static func _middle(t: Vector2i) -> Vector2:
	return (Vector2(t) + Vector2(0.5, 0.5)) * TILE


## The Field Anvil player i stands by, whoever set it up (null: none).
func _near(i: int):
	var best = null
	for id in anvils:
		var d := _middle(anvils[id]).distance_to(players[i].global_position)
		if d < USE_REACH and (best == null or d < _middle(best).distance_to(players[i].global_position)):
			best = anvils[id]
	return best


func _hook(i: int) -> void:
	var entry := {"at": Vector2(-99999, -99999), "radius": USE_REACH, "lift": 44.0, "text": "Work at the Field Anvil",
		"can": func(who): return who == i, "use": func(who): use(who)}
	hooks.append(entry)
	game.interactables.append(entry)


## Player i works at a Field Anvil: weapons and runes, and for whoever has Ore Knowledge a choice of the two.
func use(i: int) -> void:
	if has(i, "ore_knowledge"):
		game._open_hall(i, "ore")
	else:
		game.loot.keep_parts(i)          # (a part carried here can be fitted, as at the forge)
		game._open_weapons(i)


# --- The world's save, and online ---------------------------------------------------------------

func world_data() -> Dictionary:
	var out := {}
	for id in anvils:
		out[id] = [anvils[id].x, anvils[id].y]
	return {"field_anvils": out}


## `d`: the world's save. (The piece itself is one of base building's, saved with them; here is only whose it is.)
func set_world_data(d) -> void:
	anvils = {}
	var kept = d.get("field_anvils") if d is Dictionary else null
	if kept is Dictionary:
		for id in kept:
			if kept[id] is Array and (kept[id] as Array).size() == 2:
				var t := Vector2i(int(kept[id][0]), int(kept[id][1]))
				if stands(t):
					anvils[str(id)] = t
	for k in game.homes.things.keys():
		var t: Vector2i = game.homes.tile_at(k)
		if stands(t) and not t in anvils.values():
			game.homes.take_down({"what": "thing", "k": k, "tile": t})


func net_state() -> Array:
	return [learnt, chosen, cracks.keys(), anvils.keys(), anvils.values(), calls]


# --- Looks only ----------------------------------------------------------------------------------

## A Recall being held: Memory's amber motes come up out of the ground round the feet, more of them as it goes, and
## when it is done they go up and fade. A STAND-IN drawn here (squares of one picture pixel, no picture file). And the
## shimmer over a chest Ore Sense shows (art/roles, "shimmer_chest": an outline of dots with a glint on the latch).
class Looks extends Node2D:
	const PX := Art.NEW_PX
	const RING := 16
	const RISE := 0.7

	var of
	var gone: Array = []          # [{at, t}]: the last of the ones that were sent

	func went(at: Vector2) -> void:
		gone.append({"at": at, "t": 0.0})

	func _process(delta: float) -> void:
		for g in gone:
			g["t"] = float(g["t"]) + delta
		gone = gone.filter(func(g): return float(g["t"]) < RISE)
		if not gone.is_empty():
			queue_redraw()

	func _draw() -> void:
		for k in of.sensed:
			var ch: Dictionary = of.game.loot.chests[k]
			var foot: Vector2 = (ch["plan"]["foot"] as Vector2) * 2.0
			ItemArt.draw(self, "shimmer_chest", (foot + Vector2(-16.0, -30.0)).floor(), Art.PIXEL, Color(1, 1, 1, 0.7), int(of.game.levels.clock * 4.0) + k * 3)
		for i in of.players.size():
			if not is_instance_valid(of.players[i]) or float(of.calls[i]) <= 0.0 or of.why_not_send(i) != "":
				continue
			var share := clampf(float(of.calls[i]) / maxf(of.RECALL_TIME, 0.01), 0.0, 1.0)
			_ring(of.players[i].global_position + Vector2(0, FEET), share, 0.0, clampf(float(of.calls[i]) / 0.3, 0.0, 1.0))
		for g in gone:
			_ring((g["at"] as Vector2) + Vector2(0, FEET), 1.0, float(g["t"]) / RISE, 1.0 - float(g["t"]) / RISE)

	func _ring(feet: Vector2, share: float, up: float, shown: float) -> void:
		for k in RING:
			var a := TAU * float(k) / float(RING) - PI * 0.5
			var lit := float(k) < share * float(RING)
			var rise := (absf(sin(float(k) * 2.4 + share * 14.0)) * 7.0 + 3.0) * PX if lit else 0.0
			var at := feet + Vector2(cos(a) * 23.0, sin(a) * 12.0) - Vector2(0, rise + up * 34.0)
			at = (at / PX).floor() * PX
			var size := 4.0 if lit else 3.0
			draw_rect(Rect2(at - Vector2(PX, PX), Vector2(size + 2.0, size + 2.0) * PX), Color(0.05, 0.03, 0.02, 0.45 * shown))
			draw_rect(Rect2(at, Vector2(size, size) * PX), Color(MOTE if lit else MOTE_DIM, shown * (1.0 if lit else 0.7)))
