extends Node
## THE HERBALIST OF HOLLOWOAK FOREST (31 December 2026; the Game Bible, forest tab). Her hut stands on the forest's near side,
## smoke over it. She asks a favour: the wood elves have stolen her satchel and taken it to a small hideout. She draws on your map
## roughly where, their steps lead on from there, and a few of them guard it. (Darren: "Satchel good"; the hut is one safe place.)
## Once she has it back she sells the forest's six plants and the poison cure, to everybody in that world.
##
## HER SEEDS ARE A CHAIN OF FAVOURS (Darren, 31 December 2026: "maybe the herbalist can sell some seeds with a chain of quests you do
## for her that unlock more and more seeds from later biomes"): the satchel opens the moor's seeds. Then she gives three foxglove
## seeds and wants to see five foxgloves grown (farm.gd counts what is picked from a bed): that opens the forest's. `FAVOURS` is the
## list; a later land's is one more row there. The favours and their numbers are Claude's.
##
## A land's favour is worked out from its map alone (herb_plan.gd); what has come of it is `kept`: two or three words, which the
## world keeps. THE SATCHEL is a thing in somebody's inventory; while she has not got it back and nobody here carries it, it
## lies in the hideout. So it can't be lost, and whoever finds it before they ever met her brings it and is done.
##
## FOR WHOEVER PUTS HER IN A WORLD (the lab's forest does: forest.gd): set game, map (the forest's own, only read), world, players,
## tools, ui and loot (its `purses` and `say`), then add it to the tree and call `setup()`; `tick(delta)` every tick; her `uses`
## are things to use as the Highlands has them; `net_system("herbalist")` is this node. `world_data()` and `set_world_data()` work
## without `setup()`: what was read is given back as it was. `marks()` and `aim()` say what the map and the quests show.
## Everything here goes by the game's tick; nothing is random.
##
## Claude's: her words, the prices, that the cure keeps poison off for a while after, that she shows the Stagbloom's secret only as
## a hint ("There's more I can teach you"): the Stag waits until Darren brings it up.

const Art := preload("res://scripts/art.gd")
const Bag := preload("res://scripts/highlands/bag.gd")
const Folk := preload("res://scripts/highlands/folk.gd")
const HerbPlan := preload("res://scripts/forest/herb_plan.gd")
const HerbShop := preload("res://scripts/forest/herb_shop.gd")
const FarmPlants := preload("res://scripts/highlands/farm_plants.gd")
const Net := preload("res://scripts/net/net.gd")
const Sfx := preload("res://scripts/sfx.gd")
const Sounds := preload("res://scripts/sounds.gd")

const NAME := "The herbalist"
const FACE := "forest/folk/herbalist_portrait.png"
const TILE := 32.0
const UNIT := Art.NEW_PX
const SATCHEL := "herb_satchel"
const CURE := "poison_cure"
const PLANTS := ["wood_sorrel", "fiddlehead", "bog_myrtle", "sloe", "coltsfoot", "foxglove"]
static var PLANT_PRICE := 6          # coins for a plant (foxglove, the strong one, costs half as much again)
static var CURE_PRICE := 15
static var SEED_PRICE := 4           # coins for a seed of the moor's ...
static var FOREST_SEED_PRICE := 8    # ... and of the forest's
static var TO_GROW := 5              # foxgloves she wants to see grown ...
static var TO_START := 3             # ... and the seeds she gives for them
const REACH := 62.0                  # world units from her, and from the satchel
const FOUND := 9.0                   # tiles from the satchel: that near, you have found the hideout
const TURNS := 3.6                   # tiles from her: that near, she turns to you
const BLINKS := 4.0                  # seconds
const BUNCH := 12                    # so many steps are drawn as one
const FLAT := -6                     # as the forest's other flat things (forest_looks.gd `stand`)
const CREAM := Color("f4ead0")

const ASK := ["You there! The wood elves have had my satchel away. Every plant I've picked since spring was in it.",
	"They've a wee hideout, somewhere about here. I'll mark your map.",
	"They're not tidy. Follow their steps, and mind the knives."]
const AGAIN := "No satchel yet? I've marked your map. Follow their steps from there."
const THANKS := "My satchel! And hardly a leaf missing."
const FIRST := "That's my satchel! The wood elves had it away from me."
const OPEN := ["What I pick, I'll sell you. There's a cure for their poison, too.", "And there's more I can teach you. Another day."]
const GROW := ["I've seed from the moor to sell. The forest's I keep for those who can grow.",
	"Here's foxglove seed. Grow me those, and the rest is yours to buy."]
const NO_HOE := "You'll want a hoe. The woodcutter had one, if you can find him."
const GROWN := ["Foxgloves, and grown straight! Keep them.", "The forest's seeds are for sale to you now.",
	"Pip sews a bag for seed. Say I sent you."]
const GREETINGS := ["Take your time. They'll not wilt.", "Cut by an elf? Drink the one with the leaf on it.", "Picked this morning, all of it."]

## What her shop's screen asks of whoever keeps a shop (ui/shop.gd): she has none of Pip's blueprints.
## Her favours, first to last: the word the world keeps once it is done, and whose seeds it opens (farm_plants.gd).
const FAVOURS := [["done", FarmPlants.MOOR], ["grown", FarmPlants.FOREST]]
const WORDS := ["asked", "done", "found", "grow", "grown"]
const WANTED := "foxglove"

const NET_NAME := "herbalist"
const NET_ACTS := ["buy"]
const BLUEPRINTS := {}
const GIFTS := {}
const RUG_LINE := " "

var game
var map
var world: Node2D
var players: Array = []
var tools
var ui
var loot                             # its `purses` ([{coins}]) and `say(words)`
var plan := {}                       # herb_plan.gd's; worked out in `setup` if nobody has set it before (it may be made on another thread)

var kept := {}                       # what the world keeps: "asked", "done" (she has it back), "found" (the hideout), "grow" (she has given the foxglove seeds), "grown" -> true
var uses: Array = []                 # what can be used, as the Highlands' interactables
var greeted := 0
var said_next := ""
var found := {}
var speaking := false
var _blink := BLINKS
var her: Folk.Actor
var satchel: Folk.Actor
var body: StaticBody2D
var shop: HerbShop


func setup() -> void:
	if plan.is_empty():
		plan = HerbPlan.make(map)
	shop = HerbShop.new()
	shop.folk = self
	add_child(shop)
	shop.closed.connect(func(_i): game._swallow_presses())
	if plan.is_empty():
		return
	var people := Art.json("forest/folk/folk.json")["actors"]["herbalist"] as Dictionary
	her = _actor("forest/folk/folk.png", people["strips"], people["origin_feet"], plan["stands"] * TILE)
	her.under = "shadow_m"
	her.play("idle_side")
	var things: Dictionary = Art.json("forest/folk/things.json")["pieces"]
	var its: Dictionary = things["satchel"]
	satchel = _actor("forest/folk/things.png", {"lies": {"box": its["rect"], "frames": 1}}, its["foot"], plan["lies"] * TILE)
	satchel.shadow = Vector2(its["rect"][2] * 0.46, 4.0)
	satchel.shadow_at = Vector2(0, -2)
	satchel.play("lies")
	body = StaticBody2D.new()
	body.collision_layer = 4             # as the land's rock
	body.collision_mask = 0
	var round_her := CollisionShape2D.new()
	round_her.shape = CircleShape2D.new()
	(round_her.shape as CircleShape2D).radius = 9.0
	body.add_child(round_her)
	body.position = plan["stands"] * TILE - Vector2(0, Folk.SORT_BIAS)
	world.add_child(body)
	for trail: Array in plan["trails"] + [plan["sprigs"]]:
		for k in range(0, trail.size(), BUNCH):
			var s := Steps.new()
			s.these = trail.slice(k, k + BUNCH)
			world.add_child(s)
	uses = [
		{"at": plan["stands"] * TILE, "radius": REACH, "lift": 72.0, "text": "Talk to the herbalist", "can": func(_i): return not speaking, "use": talk},
		{"at": plan["lies"] * TILE, "radius": REACH, "lift": 40.0, "text": "Take the satchel", "can": func(_i): return lies(), "use": take}]


func _actor(sheet: String, strips: Dictionary, feet: Array, at: Vector2) -> Folk.Actor:
	var a := Folk.Actor.new()
	a.sheet = Art.texture(sheet)
	a.strips = strips
	a.origin = Vector2(feet[0], feet[1])
	a.position = at - Vector2(0, Folk.SORT_BIAS)
	a.size = UNIT / Folk.Actor.PX
	world.add_child(a)
	return a


func tick(delta: float) -> void:
	if her == null:
		return
	_stand(delta)
	satchel.visible = lies()
	if not kept.has("found") and players.any(func(p): return p.global_position.distance_to(plan["lies"] * TILE) < FOUND * TILE):
		kept["found"] = true


## She sees to her pot until somebody comes near; then she turns to them. (Looks only.)
func _stand(delta: float) -> void:
	var near := players.any(func(p): return p.global_position.distance_to(plan["stands"] * TILE) < TURNS * TILE)
	_blink -= delta
	if speaking:
		her.play("talk")
	elif not near:
		her.play("idle_side")
	elif her.anim == "idle_side":
		her.play("turn", false)
	elif her.anim == "talk" or her.done():
		her.play("idle")
	elif her.anim == "idle" and _blink <= 0.0:
		_blink = BLINKS
		her.play("blink", false)
	her.step(delta)


# --- The satchel ---------------------------------------------------------------------------------------------------------

func holds(i: int) -> bool:
	return tools.bag_of(i).count(SATCHEL) > 0


## Is it in the hideout?
func lies() -> bool:
	if kept.has("done") or range(players.size()).any(holds):
		return false
	var drops = loot.get("drops")         # (the Highlands': put down by hand, it lies where it was put)
	return drops == null or not drops.has(SATCHEL)


func take(i: int) -> void:
	if not lies():
		return
	tools.bag_of(i).put_back(SATCHEL)     # (it always finds room)
	var at: Vector2 = plan["lies"] * TILE
	tools.flies.append({"from": at + Vector2(0, -8), "spot": at, "i": i, "t": 0.0, "wait": 0.1, "item": SATCHEL})
	Sounds.play(game, "pick_up", "pickup", -6.0, 0.8)
	if _here(i):
		loot.say("You took the herbalist's satchel." if kept.has("asked") else "Somebody's satchel, full of plants.")


# --- Talking to her ------------------------------------------------------------------------------------------------------

func talk(i: int) -> void:
	if ui.busy() or not Net.online() and shop.is_open:
		return
	var has := holds(i)
	if has:
		tools.bag_of(i).take(SATCHEL, tools.bag_of(i).count(SATCHEL))
	if kept.has("done"):
		_seeds(i)
	elif has:
		var first := FIRST if not kept.has("asked") else THANKS
		kept["done"] = true
		Sfx.play(game, "pickup", -8.0, 1.0)
		if not _here(i):
			loot.say("The herbalist has her satchel back.")
		_say([first] + OPEN, i, func(): shop.open(i))
	elif kept.has("asked"):
		_say([AGAIN], i)
	else:
		_say(ASK, i)
		kept["asked"] = true


## The favour after the satchel: she has forest seeds for whoever can grow.
func _seeds(i: int) -> void:
	if not kept.has("grow"):
		kept["grow"] = true
		for k in int(TO_START):
			tools.bag_of(i).put_back(FarmPlants.seed_of(WANTED))      # (they always find room)
		tools.flies.append({"from": her.position, "spot": her.position + Vector2(0, 26), "i": i, "t": 0.0, "wait": 0.1, "item": FarmPlants.seed_of(WANTED)})
		Sfx.play(game, "pickup", -8.0, 1.0)
		var hoe := range(players.size()).any(func(k): return tools.bag_of(k).count("iron_hoe") > 0)
		_say(GROW + ([] if hoe else [NO_HOE]), i, func(): shop.open(i))
	elif not kept.has("grown") and wanted()[1] >= wanted()[2]:
		kept["grown"] = true
		Sfx.play(game, "pickup", -8.0, 1.0)
		if not _here(i):
			loot.say("The herbalist sells the forest's seeds now.")
		_say(GROWN, i, func(): shop.open(i, 1))
	else:
		shop.open(i)


## What she wants to see grown: [the plant, how many have been, how many it takes].
func wanted() -> Array:
	var farm = tools.farm if tools != null else null
	return [WANTED, int(farm.grown.get(WANTED, 0)) if farm != null else 0, int(TO_GROW)]


func _say(lines: Array, i: int, done := Callable()) -> void:
	speaking = true
	ui.say(NAME, FACE, lines, func():
		speaking = false
		game._swallow_presses()
		if done.is_valid():
			done.call(), [], i)


## Is player i at this computer?
func _here(i: int) -> bool:
	return not Net.online() or i == Net.me()


# --- Her shop (herb_shop.gd draws it) ------------------------------------------------------------------------------------------

func greeting(_i: int) -> String:
	greeted += 1
	return GREETINGS[(greeted - 1) % GREETINGS.size()]


func wares() -> Array:
	return [CURE] + PLANTS


## Every seed she has or will have, those of the first favour first.
func seeds() -> Array:
	var out: Array = []
	for f in FAVOURS:
		out += FarmPlants.seeds_from(f[1])
	return out


## The favour a seed waits for, as Pip's GIFTS says it ({}: she sells it).
func waits_for(item: String) -> Dictionary:
	if not FarmPlants.is_seed(item):
		return {}
	for f in FAVOURS:
		if FarmPlants.PLANTS[FarmPlants.of_seed(item)][1] == f[1] and not kept.has(f[0]):
			return {"gift": WANTED, "given": f[0], "give": ""}
	return {}


func price(item: String) -> int:
	if item == CURE:
		return int(CURE_PRICE)
	if FarmPlants.is_seed(item):
		return int(SEED_PRICE if FarmPlants.PLANTS[FarmPlants.of_seed(item)][1] == FarmPlants.MOOR else FOREST_SEED_PRICE)
	return ceili(float(PLANT_PRICE) * (1.5 if item == "foxglove" else 1.0))


func ware_name(item: String) -> String:
	return Bag.name_of(item)


func ware_text(item: String) -> String:
	return Bag.text_of(item)


## Player i buys one: "" it is theirs, else why not. (On both computers, on the same tick.)
func buy(i: int, item: String) -> String:
	if not waits_for(item).is_empty():
		return "Grow %d foxgloves first." % int(TO_GROW)
	return HerbShop.sell(self, i, item, wares() + seeds() if kept.has("done") else [])


# --- What the map and the quests show ---------------------------------------------------------------------------------------------

## The ring she drew: [{id, text, at (tiles), r}]. It goes once the hideout is found: the place has a mark of its own then.
func marks() -> Array:
	if plan.is_empty() or not kept.has("asked") or kept.has("done") or kept.has("found"):
		return []
	return [{"id": "satchel", "text": "The elves' hideout, about here", "at": plan["ring"]["at"], "r": plan["ring"]["r"]}]


## A mark drawn over land at `scale` screen pixels a tile from `top_left` (tiles) in `r`: a ring of short strokes, as by hand, on the plates' dark.
static func draw_mark(ci: CanvasItem, mark: Dictionary, r: Rect2, top_left: Vector2, scale: float) -> void:
	var mid: Vector2 = r.position + (mark["at"] - top_left) * scale
	var wide: float = mark["r"] * scale
	var n := maxi(roundi(TAU * wide / 7.0), 10)
	for k in n:
		var a := mid + Vector2.from_angle(TAU * k / n) * wide * (1.0 + 0.03 * sin(k * 2.1))
		var b := mid + Vector2.from_angle(TAU * (k + 0.6) / n) * wide * (1.0 + 0.03 * sin(k * 2.1 + 0.6))
		if r.grow(-3.0).has_point(a) and r.grow(-3.0).has_point(b):
			ci.draw_line(a, b, Color(0.08, 0.07, 0.10, 0.7), 3.0)
			ci.draw_line(a, b, CREAM, 1.0)


func aim() -> String:
	if kept.has("grow") and not kept.has("grown"):
		return "Tell the herbalist: your foxgloves grew" if wanted()[1] >= wanted()[2] else "Grow foxgloves from seed: %d of %d" % [wanted()[1], wanted()[2]]
	if not kept.has("asked") or kept.has("done"):
		return ""
	return "Take the herbalist's satchel back" if range(players.size()).any(holds) else "Find the herbalist's satchel"


# --- What the world keeps, and what two computers must agree on --------------------------------------------------------------------

func world_data() -> Dictionary:
	return {"herbalist": kept.keys()}


func set_world_data(d) -> void:
	var told = d.get("herbalist") if d is Dictionary else null
	kept = {}
	for word in told if told is Array else []:
		if str(word) in WORDS:
			kept[str(word)] = true


func net_state() -> Array:
	return [kept.keys(), greeted, speaking] + range(players.size()).map(holds)


## A dozen of the elves' steps, flat on the ground under everything.
class Steps extends Node2D:
	var these: Array

	func _ready() -> void:
		z_index = FLAT
		position = these[0]["at"] * TILE

	func _draw() -> void:
		var book: Dictionary = Art.json("forest/folk/things.json")["pieces"]
		var sheet := Art.texture("forest/folk/things.png")
		for s: Dictionary in these:
			var its: Dictionary = book[s["piece"]]
			var r: Array = its["rect"]
			draw_set_transform((s["at"] * TILE - position).round(), 0.0, Vector2(-UNIT if s["flip"] else UNIT, UNIT))
			draw_texture_rect_region(sheet, Rect2(-Vector2(its["foot"][0], its["foot"][1]), Vector2(r[2], r[3])), Rect2(r[0], r[1], r[2], r[3]), Color(1, 1, 1, s.get("strong", 1.0)))
