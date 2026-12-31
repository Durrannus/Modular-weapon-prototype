extends RefCounted
## WHAT A GOBLIN TRADER SELLS AND BUYS, since the goblins split (goblin_split.gd). One of these for each camp that trades and one for
## the Crane Yard; its screen is ui/stall.gd. The Game Bible: he "sells blasting kegs, buys hides and meat, and for a few coins marks
## an undiscovered place on your map"; an outpost that is glad of you has better prices, and its best things for sale.
##
## Its best things are two epic weapon parts, new ones each day, on the counter from the start with the goal they wait for. Which
## they are goes by the world, the camp and the day alone, so everybody sees the same.
##
## Claude's: every price, that a bought keg stands beside the stall, and that he has no more kegs out than KEGS at a time.

const Bag := preload("res://scripts/highlands/bag.gd")
const Rarity := preload("res://scripts/highlands/rarity.gd")
const LootPlan := preload("res://scripts/highlands/loot_plan.gd")
const Sfx := preload("res://scripts/sfx.gd")

static var KEG_PRICE := 12
static var MARK_PRICE := 5
static var BEST_PRICE := 45
static var GLAD := 0.7               # what he asks of somebody he is glad of, as a share of the price; and he pays as much more
static var PAYS := {"meat": 1, "gut": 2, "hide_small": 2, "hide_large": 5}
const KEGS := 3
const BEST := 2
const MARK_ROUND := 7.0              # tiles of fog off the map round a place he marks
const KEG := "goblin_keg"
const MARK := "goblin_mark"
const NAMES := {KEG: "Blasting keg", MARK: "A place on your map"}
const TEXTS := {KEG: "Light it and stand well back.", MARK: "He has been somewhere you haven't."}
const GREETINGS := ["Coin first. Then thing.", "No fight here. Only sell.", "You look. You buy. Good."]
const GLAD_OF := ["You! Good fighter. Good price.", "Friend gets the best things."]

## What the screen asks of whoever keeps a shop (ui/shop.gd).
const FACE := "split/trader_portrait.png"
const BLUEPRINTS := {}
const GIFTS := {}
const RUG_LINE := " "

var split
var camp := {}
var found := {}
var said_next := ""
var greeted := 0
var game:
	get: return split.game
var players:
	get: return split.players
var tools:
	get: return split.game.tools
var loot:
	get: return split.game.loot


static func at(split_, c: Dictionary) -> RefCounted:
	if not c.has("goods"):
		var g = load("res://scripts/highlands/goblin_trade.gd").new()
		g.split = split_
		g.camp = c
		c["goods"] = g
	return c["goods"]


func number() -> int:
	return split.camps.find(camp)


func glad() -> bool:
	return split.friendly(camp)


func greeting(_i: int) -> String:
	greeted += 1
	var of: Array = GLAD_OF if glad() else GREETINGS
	return of[(greeted - 1) % of.size()]


## What lies on his counter.
func wares() -> Array:
	var out: Array = []
	if game.quarry != null and game.quarry.ok():
		out.append(KEG)
	if to_mark() != Vector2.INF:
		out.append(MARK)
	return out + best()


## Today's best things, those not sold yet.
func best() -> Array:
	if str(camp.get("leans", "")) == "" and number() >= 0:
		return []                        # (only the outposts and the market have any)
	var all := _todays()
	return range(BEST).filter(func(k): return split.sold.get(_slot(k), -1) != split.day()).map(func(k): return all[k])


## The day's best things, sold or not. (Its own dice.)
func _todays() -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([game.world_seed, camp["pocket"], split.day()])
	return range(BEST).map(func(_k): return Rarity.part_thing(LootPlan.roll_part("hidden", [0.9999, rng.randf(), rng.randf(), rng.randf(), rng.randf()])))


func _slot(k: int) -> String:
	return "%d_%d" % [camp["pocket"], k]


## Is it one of his best, and he not glad of you yet?
func locked(item: String) -> bool:
	return Rarity.is_part(item) and not glad()


func price(item: String) -> int:
	var cost := {KEG: KEG_PRICE, MARK: MARK_PRICE}.get(item, BEST_PRICE) as int
	return ceili(cost * (GLAD if glad() else 1.0))


## What he pays for one.
func pays(item: String) -> int:
	return ceili(int(PAYS.get(item, 0)) / (GLAD if glad() else 1.0))


## What player i has that he would buy.
func offers(i: int) -> Array:
	return PAYS.keys().filter(func(m): return tools.bag_of(i).count(m) > 0)


func ware_name(item: String) -> String:
	return str(NAMES.get(item, Bag.name_of(item)))


func ware_text(item: String) -> String:
	return str(TEXTS.get(item, Bag.text_of(item)))


## Player i buys one: "" it is theirs, else why not. (On both computers, on the same tick.)
func buy(i: int, item: String) -> String:
	if not item in wares():
		return "He has no more."
	if locked(item):
		return "Not for you. Not yet."
	var purse = loot.purses[i]
	var cost := price(item)
	if int(purse.coins) < cost:
		return "That is %d coins. You have %d." % [cost, int(purse.coins)]
	if item == KEG:
		if game.quarry.bought_near(_foot()) >= KEGS:
			return "Take the ones you have first."
		game.quarry.add_keg(_keg_spot())
	elif item == MARK:
		game.charts.clear_round(to_mark() * split.TILE, MARK_ROUND)
	else:
		if tools.bag_of(i).room(item) < 1:
			return "Your inventory is full."
		tools.bag_of(i).add(item, 1)
		split.sold[_slot(maxi(_todays().find(item), 0))] = split.day()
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
	return camp["counter"] if camp.has("counter") else (Vector2(camp["stall"]) + Vector2(0.5, 0.6)) * split.TILE


## Where the next keg stands: before the stall, to one side, clear of those that stand there.
func _keg_spot() -> Vector2:
	var from := _foot()
	for d in [Vector2(-60, 30), Vector2(-84, 40), Vector2(-60, 58), Vector2(72, 34), Vector2(0, 60)]:
		var spot: Vector2 = from + d
		if split.foes.nav.is_free(Vector2i((spot / split.TILE).floor())) and game.quarry.bought_near(spot, 16.0) == 0:
			return spot
	return from + Vector2(0, 40)


## The nearest place worth seeing that nobody has seen yet (tiles; INF: he knows of none).
func to_mark() -> Vector2:
	var all: Array = []
	for name in split.map.sites:
		all.append(Vector2(split.map.sites[name]["at"]))
	for s in game.sites_plan.get("sites", []) + game.sites_plan.get("streams", []) + game.waystone_plan:
		all.append(Vector2(s["tile"]))
	for s in game.beacons.spots if game.beacons != null else []:
		all.append(Vector2(s.tile))
	var from: Vector2 = _foot() / split.TILE
	var best_at := Vector2.INF
	for at_: Vector2 in all:
		if not game.charts.seen(int(at_.x), int(at_.y)) and (best_at == Vector2.INF or at_.distance_to(from) < best_at.distance_to(from)):
			best_at = at_
	return best_at
