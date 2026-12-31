extends RefCounted
## WHAT ONE TRADER OF THE GOBLINS' MARKET SELLS AND BUYS (goblin_market.gd: a stall for each land, and when somebody has it). One of
## these for each of them; their screen is ui/stall.gd. Everybody pays the same and it never changes: the market is no gang's.
##
##   highlands  blasting kegs: a bought one stands beside his stall. The nearest place nobody has seen yet, marked on your map. Buys hides,
##              meat and gut. Later ("barrel") a found weapon part, one a day, another at every dawn: the reason to look in again; and
##              ("trinkets") one of the Highlands' accessories a day, about three times as dear as Pip
##   hollowoak  Hollowoak Forest's goods for the Highlands' (no coins), and potions
##   each       what calls his land's boss back, once he has fallen (the row's `boss`): the Highlands' is the Rusted Warhorn (his_gate.gd)
##
## The barrel's part and the trinket go by the world and the day alone, so everybody sees the same. Claude's: every price and swap,
## that a keg seller has no more than KEGS standing about, that the first of you to buy the day's one thing has it.

const Accessories := preload("res://scripts/highlands/accessories.gd")
const Bag := preload("res://scripts/highlands/bag.gd")
const Rarity := preload("res://scripts/highlands/rarity.gd")
const LootPlan := preload("res://scripts/highlands/loot_plan.gd")

static var KEG_PRICE := 12
static var MARK_PRICE := 5
static var HORN_PRICE := 10           # (the Overseer's)
static var PART_PRICE := {"common": 15, "rare": 35, "epic": 70}
static var TRINKET_PRICE := 180
static var POTIONS := {"potion": 30, "swiftfoot": 35, "ironhide": 35, "mending": 35, "night_eye": 35}
static var PAYS := {"meat": 1, "gut": 2, "hide_small": 2, "hide_large": 5}
## What the forest's gives (how many), and what for.
static var SWAPS := {"oak_wood": [5, {"wood": 12}], "coal": [3, {"tin_ore": 5}], "iron_ore": [3, {"copper_ore": 6}], "foxglove": [2, {"thistle": 3}], "fiddlehead": [2, {"bog_cotton": 3}],
	"sloe": [2, {"hide_small": 2}]}
const KEGS := 3
const MARK_ROUND := 7.0              # tiles of fog off the map round a place he marks
const KEG := "goblin_keg"
const MARK := "goblin_mark"
const HORN := "goblin_horn"
const NAMES := {HORN: "Rusted Warhorn", KEG: "Blasting keg", MARK: "A place on your map"}
const TEXTS := {HORN: "Blow it at Rattlecrown's gate.", KEG: "Light it and stand well back.", MARK: "He has been somewhere you haven't."}
## What each says as you come to him, one after the other. (Claude's; not voiced.)
const GREETINGS := {
	"highlands": ["Boom. You want boom?", "Hide? Meat? I pay.", "I seen a place. You not seen it.", "Don't drop it. Don't drop it."],
	"hollowoak": ["From the big trees. You swap?", "Drink. You'll live. Mostly.", "Fresh. Don't smell it first."],
}
## ... and the first time he has something more.
const HAS_MORE := {"barrel": "Found it. Not stole it. Found it.", "trinkets": "Pretty, yes? Not cheap."}

## What the screen asks of whoever keeps a shop (ui/shop.gd).
const FACE := "split/trader_portrait.png"
const BLUEPRINTS := {}
const GIFTS := {}
const RUG_LINE := " "

var market
var id := ""
var found := {}
var said_next := ""
var greeted := 0
var row: Dictionary:                  # his line of goblin_market.gd TRADERS
	get: return market.row_of(id)
var split:
	get: return market.split
var game:
	get: return market.split.game
var players:
	get: return market.split.players
var tools:
	get: return market.split.game.tools
var loot:
	get: return market.split.game.loot


static func of(market_, id_: String) -> RefCounted:
	var g = load("res://scripts/highlands/goblin_trade.gd").new()
	g.market = market_
	g.id = id_
	market_.stalls[id_]["goods"] = g
	return g


func greeting(_i: int) -> String:
	greeted += 1
	var all: Array = row.get("more", []).filter(func(m): return market.came.has(m[0])).map(func(m): return HAS_MORE[m[0]])
	all.reverse()                    # (the newest first)
	all += GREETINGS.get(id, ["You look. You buy. Good."])
	return all[(greeted - 1) % all.size()]


## What lies on his counter.
func wares() -> Array:
	var out: Array = []
	if id == "highlands":
		out = ([KEG] if game.quarry != null and game.quarry.ok() else []) + ([MARK] if to_mark() != Vector2.INF else [])
	elif id == "hollowoak":
		out = SWAPS.keys() + POTIONS.keys()
	var boss: Array = row["boss"]
	if not boss.is_empty() and split.boss_down(boss[1]):
		out.append(boss[0])
	return out + row.get("more", []).map(func(m): return m[0]).filter(func(m): return market.came.has(m) and not gone(m)).map(todays)


## Has the day's part ("barrel") or trinket ("trinkets") been sold?
func gone(which: String) -> bool:
	return market.sold.get(which, -1) == split.day()


## The day's one, sold or not. (Its own dice: the same for everybody.)
func todays(which: String) -> String:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([game.world_seed, which, split.day()])
	if which == "trinkets":
		return Accessories.POOL[(rng.randi() % Accessories.POOL.size())]
	return Rarity.part_thing(LootPlan.roll_part("site", [rng.randf(), rng.randf(), rng.randf(), rng.randf(), rng.randf()]))


## Which of the day's two this is, "" neither.
static func of_the_day(item: String) -> String:
	return "barrel" if Rarity.is_part(item) else ("trinkets" if Accessories.has(item) else "")


## What he takes for it in things, {} where it is coins.
func takes(item: String) -> Dictionary:
	return SWAPS[item][1] if SWAPS.has(item) else {}


## How many of it you get.
func count(item: String) -> int:
	return int(SWAPS[item][0]) if SWAPS.has(item) else 1


func price(item: String) -> int:
	if Rarity.is_part(item):
		return int(PART_PRICE.get(Rarity.of(item), PART_PRICE["common"]))
	if Accessories.has(item):
		return TRINKET_PRICE
	return int({HORN: HORN_PRICE, KEG: KEG_PRICE, MARK: MARK_PRICE}.get(item, POTIONS.get(item, 0)))


## What he pays for one.
func pays(item: String) -> int:
	return int(PAYS.get(item, 0))


## Does he buy at all?
func buys() -> bool:
	return id == "highlands"


## What player i has that he would buy.
func offers(i: int) -> Array:
	return PAYS.keys().filter(func(m): return tools.bag_of(i).count(m) > 0) if buys() else []


func ware_name(item: String) -> String:
	return str(NAMES.get(item, Bag.name_of(item)))


func ware_text(item: String) -> String:
	return str(TEXTS.get(item, Bag.text_of(item)))


## Player i buys one: "" it is theirs, else why not. (On both computers, on the same tick.)
func buy(i: int, item: String) -> String:
	if not item in wares():
		return "It is gone." if of_the_day(item) != "" else "He has no more."
	var bag = tools.bag_of(i)
	var purse = loot.purses[i]
	var cost := price(item)
	var need := takes(item)
	for m in need:
		if bag.count(m) < int(need[m]):
			return "He wants %d %s. You have %d." % [int(need[m]), Bag.name_of(m).to_lower(), bag.count(m)]
	if int(purse.coins) < cost:
		return "That is %d coins. You have %d." % [cost, int(purse.coins)]
	if item == HORN:
		if game.crown.horn:
			return "You have one."
		game.crown.horn = true
		game.crown._show()
	elif item == KEG:
		if game.quarry.bought_near(_foot()) >= KEGS:
			return "Take the ones you have first."
		game.quarry.add_keg(_keg_spot())
	elif item == MARK:
		var at := to_mark()
		market.told.append(Vector2i(at))
		game.charts.clear_round(at * market.TILE, MARK_ROUND)
	elif Accessories.has(item):
		if loot.owns(i, item):
			return "You have one."
		loot.give(i, item, 1, _foot())
	else:
		if bag.room(item) < count(item):
			return "Your inventory is full."
		bag.add(item, count(item))
	if of_the_day(item) != "":
		market.sold[of_the_day(item)] = split.day()
	for m in need:
		bag.take(m, int(need[m]))
	purse.coins = int(purse.coins) - cost
	return ""


func sell(i: int, item: String) -> String:
	if not item in offers(i):
		return "You have none."
	tools.bag_of(i).take(item, 1)
	loot.purses[i].coins = int(loot.purses[i].coins) + pays(item)
	return ""


# --- The keg beside his stall, and the place he knows ------------------------------------------------------

func _foot() -> Vector2:
	return market.stalls[id]["foot"]


## Where the next keg stands: before the stall, clear of those that stand there.
func _keg_spot() -> Vector2:
	var from := _foot()
	for d in [Vector2(-40, 34), Vector2(48, 34), Vector2(-40, 58), Vector2(48, 58), Vector2(4, 62)]:
		var spot: Vector2 = from + d
		if split.foes.nav.is_free(Vector2i((spot / market.TILE).floor())) and game.quarry.bought_near(spot, 16.0) == 0:
			return spot
	return from + Vector2(0, 44)


## The nearest place worth seeing that nobody has seen yet (tiles; INF: he knows of none).
func to_mark() -> Vector2:
	var all: Array = []
	for name in split.map.sites:
		all.append(Vector2(split.map.sites[name]["at"]))
	for s in game.sites_plan.get("sites", []) + game.sites_plan.get("streams", []) + game.waystone_plan:
		all.append(Vector2(s["tile"]))
	for s in game.beacons.spots if game.beacons != null else []:
		all.append(Vector2(s.tile))
	var from: Vector2 = _foot() / market.TILE
	var best_at := Vector2.INF
	for at_: Vector2 in all:
		if not game.charts.seen(floori(at_.x), floori(at_.y)) and (best_at == Vector2.INF or at_.distance_to(from) < best_at.distance_to(from)):
			best_at = at_
	return best_at
