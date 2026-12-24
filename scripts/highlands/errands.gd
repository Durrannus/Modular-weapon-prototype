extends "res://scripts/highlands/place.gd"
## THREE SIDE QUESTS (small sites batch, 23 December 2026), the Game Bible's "never required" list:
##
##   THE KEEPERS' QUARRY (the smith)  "Find the keepers' tongs in the Old Quarry; reforging costs a third less." The
##       tongs lean on an old anvil block in the Quarry's own ground. They are a quest thing in the inventory; taken to
##       the smith they are his, and in this world he remakes parts (reforge.gd) for a third less, for everybody.
##   SHINY THINGS (Pip)  "Sell him three parts." His shop buys spare found parts (pips_trade.gd); after three he pays
##       a quarter more, for everybody.
##   HIDE AND SEEK (Pip)  the Hide Pack and the Hide Satchel: done once somebody has both, the last of them sewn here.
##
## None of them is ever on the goal line or the quest list: the smith says what he wants the first time he is spoken to,
## and Pip when his shop opens, and again when he is asked (Y, Q).
##
## Claude's choices: EVERY WORD HERE (nothing is voiced); where the tongs lie; `REWARD` Memory each for each quest;
## the quarter more. It is all kept with the world ("errands"), and tongs nobody has any more are back where they lay.
##
## The tongs' picture and their block are STAND-INS (art/sites/, tools/new_art/make_sites.py).

const Bag := preload("res://scripts/highlands/bag.gd")
const Sfx := preload("res://scripts/sfx.gd")
const Net := preload("res://scripts/net/net.gd")
const QuarryPlan := preload("res://scripts/highlands/quarry_plan.gd")
const Reforge := preload("res://scripts/highlands/reforge.gd")
const Wares := preload("res://scripts/highlands/pips_wares.gd")

const TONGS := "keepers_tongs"
const PARTS := 3                         # Shiny Things: how many he wants
const REACH := 46.0
const FAR := 12                          # how far from the Quarry's middle the tongs may lie, in tiles

static var REWARD := 30                  # Memory for each player, for each of the three

const SMITH := {
	"first": ["Bring me a part and the metal, and I'll make it again in something better.",
		"It would take less if I had the keepers' tongs. The last of them worked up at the old quarry. Nobody carried them home."],
	"tongs": ["These are the ones. Look at that, they still close true.", "I'll waste a third less with these in my hand."],
}
const PIP := {
	"shiny": "You find parts you never swing. I like shiny things. Sell me three and I'll pay you better.",
	"shiny_1": "One shiny. Two more and we're partners.",
	"shiny_2": "Two shinies. One more and we're partners.",
	"shiny_done": "Three shinies! Partners, then. Partners get paid more.",
	"hide": "That pack is no bigger than a boot. Bring me hides and I'll sew you a proper one. A satchel too.",
	"hide_done": "Look at you. Pack and satchel, both mine. The stitches I mean.",
}

var spot := Vector2i(-1, -1)             # the tile the tongs' block stands on
var tongs := ""                          # "" (lying there), "taken", "given"
var sold := 0                            # parts sold to Pip in this world
var sewn := false                        # Hide and Seek is done
var told := {}                           # what has been said once: "smith", "shiny", "hide"
var smith                                # reforge.gd
var _piece: Piece
var _asked := 0
var _crown := ""                         # what he last said of the Scrap Crown
var _look := 0.0


func setup() -> void:
	_load("sites")
	smith = Reforge.new()
	smith.name = "Reforge"
	smith.game = game
	smith.players = players
	smith.has_tongs = func(): return tongs == "given"
	add_child(smith)
	smith.screen.closed.connect(func(_i):
		game._swallow_presses()
		game.save_after_screen())
	spot = _find()
	if spot.x >= 0:
		var foot := at()
		_piece = _stand(foot, func(c: Piece) -> void: _put(c, "tongs" if tongs == "" else "tongs_gone", Vector2(0, SORT_BIAS)))
		_grow_in(_piece, "tongs", foot)
		_solid(foot + Vector2(-17, -12), Vector2(34, 12))
		_block(spot)
		_use(foot + Vector2(0, 2), REACH, 46.0, "Take the old tongs", func(_i): return tongs == "", func(i): take(i))
	if game.folk != null and game.folk.smith != null:
		# At the very place his other prompts stand (the journal, the pages), and after them: those come first.
		var by: Vector2 = game.folk.smith_home() + Vector2(0, 6)
		_use(by, REACH + 8.0, 74.0, "Give the smith the tongs", func(i): return _holds(i), func(i): give(i))
		_use(by, REACH + 8.0, 74.0, "Have the smith remake a part", func(i): return game.owned[i] != null and (Net.online() or not smith.screen.is_open), func(i): see_smith(i))


func at() -> Vector2:
	return (Vector2(spot) + Vector2(0.5, 0.75)) * TILE


## The ground the tongs may lie on, for others to keep off (the Forge Sparks' pockets): [[tile, how many tiles from it]].
static func clear_of(m: LandMap) -> Array:
	return [[Vector2i(m.sites["quarry"]["at"]), float(FAR) + 4.0]] if m.sites.has("quarry") else []


## A tile of the Quarry's own ground with room round it, clear of everything there: the furthest from its middle.
func _find() -> Vector2i:
	if not map.sites.has("quarry"):
		return Vector2i(-1, -1)
	var middle := Vector2i(map.sites["quarry"]["at"])
	var own: Dictionary = QuarryPlan._own_ground(map, middle, FAR)
	var best := Vector2i(-1, -1)
	var score := -INF
	for t: Vector2i in own:
		var clear := true
		for j in range(-1, 3):
			for i in range(-2, 3):
				clear = clear and own.has(t + Vector2i(i, j))
		if not clear or not _free(t):
			continue
		var s := Vector2(t - middle).length() + float(posmod(hash([map.seed_value, "tongs", t]), 100)) * 0.02
		if s > score:
			score = s
			best = t
	return best


func _free(t: Vector2i) -> bool:
	var foot := (Vector2(t) + Vector2(0.5, 0.75)) * TILE
	for it in game.interactables:
		if foot.distance_to(it["at"]) < TILE * 3.0:
			return false
	var c := t / LandMap.CHUNK
	for cy in range(c.y - 1, c.y + 2):
		for cx in range(c.x - 1, c.x + 2):
			for o in map.things_in(cx, cy):
				if foot.distance_to(Vector2(float(o["x"]), float(o["y"])) * 2.0) < TILE * 2.0:
					return false
	return true


# --- The tongs -------------------------------------------------------------------------------

func _holds(i: int) -> bool:
	return i >= 0 and i < game.tools.hands.size() and game.tools.bag_of(i).count(TONGS) > 0


func take(i: int) -> bool:
	if tongs != "":
		return false
	game.tools.bag_of(i).put_back(TONGS)
	tongs = "taken"
	Sfx.play(game, "pickup", -6.0, 0.8)
	_tell("You took the keepers' tongs. A smith would want these.")
	_piece.queue_redraw()
	_save()
	return true


func give(i: int) -> bool:
	if not _holds(i):
		return false
	game.tools.bag_of(i).take(TONGS, 1)
	var first := tongs != "given"
	tongs = "given"
	told["smith"] = true
	if _piece != null:
		_piece.queue_redraw()      # (brought from another world, while this one's still lie there)
	Sfx.play(game, "anvil", -8.0, 1.2)
	if first:
		_reward(game.folk.smith_home())
		_smith_says(i, SMITH["tongs"], func(): _tell("The smith remakes parts for a third less now."))
	_save()
	return true


## Player i walks up to the smith: the first time he says what he does (and what he misses), then his screen opens.
func see_smith(i: int) -> void:
	if not told.has("smith"):
		told["smith"] = true
		_smith_says(i, SMITH["first"], func(): smith.open(i))
	else:
		smith.open(i)


func _smith_says(i: int, lines: Array, done: Callable) -> void:
	if game.ui == null or game.ui.busy():
		done.call()
		return
	var folk = game.folk
	game.ui.say(folk.SMITH_NAME, folk.SMITH_FACE if folk.new_look() else "cave/smith_portrait.png", lines, func():
		game._swallow_presses()
		done.call(), [], i)


func _reward(from: Vector2) -> void:
	for k in players.size():
		game.loot.give(k, "memory", REWARD, from, 0.3, true)


# --- Pip -------------------------------------------------------------------------------------

## The squad has sold Pip enough in this world: he pays more.
func partners() -> bool:
	return sold >= PARTS


## A part was sold to him (pips_trade.gd). What he says about it ("" when there is nothing to say).
func sold_one() -> void:
	sold += 1
	told["shiny"] = true
	if sold == PARTS:
		_reward(game.folk.pip_at())


func sold_words() -> String:
	return str(PIP.get("shiny_done" if sold == PARTS else "shiny_%d" % sold, ""))


## Something was sewn for player i. True if that was the last of Hide and Seek.
func sewed(i: int) -> bool:
	if sewn or not _has_both(i):
		return false
	sewn = true
	_reward(game.folk.pip_at())
	return true


func _has_both(i: int) -> bool:
	return Wares.SEWN.keys().all(func(item): return Wares.owns(game.folk, i, item))


## What Pip still wants from player i, first first.
func wants(i: int) -> Array:
	var out: Array = []
	if sold < PARTS:
		out.append("shiny" if sold == 0 else "shiny_%d" % sold)
	if not sewn and not _has_both(i):
		out.append("hide")
	return out


## What he says as his shop opens, if it has not been said yet ("" if it has).
func greeting(i: int) -> String:
	for w in wants(i):
		var id := str(w).get_slice("_", 0)
		if not told.has(id):
			told[id] = true
			return str(PIP[w])
	return ""


## Asked again and again (Y at his shop), he goes round what he wants; "" when it is the Scrap Crown's turn, which is
## always first when there is something new to say of it (`crown`: what he would say).
func asked(i: int, crown := "") -> String:
	var all := wants(i)
	if crown != _crown:
		_crown = crown
		_asked = 0
	var k := _asked % (all.size() + 1)
	_asked += 1
	return "" if k == 0 else str(PIP[all[k - 1]])


# --- Each tick, and the save ------------------------------------------------------------------

## Is this ground the tongs' block's (build.gd: nothing is built on it)?
func holds(t: Vector2i) -> bool:
	return spot.x >= 0 and absi(t.x - spot.x) <= 1 and t.y - spot.y in [-1, 0, 1]


func tick(delta: float) -> void:
	_look -= delta
	if _look > 0.0:
		return
	_look = 1.0
	if tongs == "taken" and not range(players.size()).any(func(i): return _holds(i)) and not game.loot.drops.has(TONGS):
		tongs = ""
		_piece.queue_redraw()


func world_data() -> Dictionary:
	return {"errands": {"tongs": tongs, "sold": sold, "sewn": sewn, "told": told.keys()}}


func set_world_data(d) -> void:
	var e = (d as Dictionary).get("errands") if d is Dictionary else null
	tongs = ""
	sold = 0
	sewn = false
	told = {}
	if e is Dictionary:
		tongs = str(e.get("tongs", "")) if str(e.get("tongs", "")) in ["taken", "given"] else ""
		sold = maxi(int(e["sold"]), 0) if e.get("sold") is int or e.get("sold") is float else 0
		sewn = e.get("sewn") is bool and bool(e["sewn"])
		if e.get("told") is Array:
			for id in e["told"]:
				told[str(id)] = true
	if _piece != null:
		_piece.queue_redraw()


## Online: what must be the same on both computers (README, "Playing online"; asked by the Highlands' own `net_state`).
func net_state() -> Array:
	var said: Array = told.keys()
	said.sort()
	return [tongs, sold, sewn, said, _asked, _crown]
