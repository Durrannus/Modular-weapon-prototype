extends Node
## Chests, what enemies leave when they fall, coins and Memory (version 44).
##
## From the Game Bible:
##   - Random chests "scattered around": "usually tin or copper bars, coins and Memory (straight into your bar)".
##     Which chests have been opened is saved with the world.
##   - Darren, 25 November 2026: "Chests also need a small inventory so it doesn't just spew all over the floor and
##     take the bars out of it because it makes it skip the smelter. Add a small amount of ore instead." So since
##     version 60 a chest OPENS INTO A SMALL INVENTORY of its own (scripts/ui/pack_screen.gd shows it beside yours)
##     and you take from it what you want; what you leave stays in the chest. It holds coins, a little ore (never
##     bars: loot_plan.gd), sometimes an accessory or a passive blank stone. Memory still goes straight into your
##     bar as the lid opens.
##   - "Coins are a plain counter." Bars go in the inventory (bag.gd). Both belong to the character.
##   - Memory is "earned from everything: killing, mining, chopping and building". What you carry belongs to the
##     character; it is shown as a bar under their health, and poured into the forge to level the squad
##     (levels.gd, version 45).
##   - Elites give "the same kinds of loot as the chests", and three of them a piece of the Rusted Warhorn: the body
##     from the Elite Scrap Brute at the Old Quarry, the bell from the Elite Slinger of the Keeper's Watchpost's caravan,
##     the mouthpiece from the Elite Cliff Hound in its Den.
##
## Claude's choices, until Darren says otherwise (they are listed in the README and the Game Bible):
##   - EVERYONE gets a chest's loot and a kill's Memory, each their own full share: nobody races for it. Since
##     version 60 each player's share waits in the chest for them (CHEST_COLS x CHEST_ROWS slots), and what is left
##     in it is saved with the world, by player.
##   - The chest's inventory opens for whoever opened it once the lid is up (SCREEN_AT). Things can only be taken
##     out of a chest, not put in (storage waits for chests players build). When everything is taken it closes by
##     itself. A chest stands open showing its gold while anybody has something left in it, and empty after.
##   - Elites give ore too since version 60 (the Bible: they give "the same kinds of loot as the chests"); theirs
##     still comes out and flies to you, since an enemy is not a chest. Rattlecrown's hoard keeps its bars (Darren:
##     "coins and bars can stay") and still hands everything over at once, with its card.
##   - The Warhorn's pieces are boss things in the inventory since version 97 (fix list item 11; until then KEPT
##     THINGS that took no room): one to a slot, with a double gold edge, and never lost (with no room one lies past
##     the last slot, as a backpack's things do). An elite gives its piece to whoever has not got it in their
##     inventory yet. An older character's kept pieces come back into its inventory. The small plate right of the
##     health plate still shows which you carry.
##   - Darren, 24 November: the pieces come only from the three world elites (the Old Quarry's brute, the Hound
##     Den's hound, the slinger of the Watchpost's caravan; foe_plan.gd marks them), never from chests, the Scrapyard's elites
##     or Rattlecrown's champions. The horn cracks when he falls, so for a rematch they drop again from the same
##     three. (Claude's: none drops while the squad holds the mended horn.)
##   - What an ELITE leaves that does not fit in your bag lies where it fell until you have room and walk over it.
##     What still lies there when you leave is lost. (A chest's stays in the chest.)
##   - An enemy that was called into a fight (a hound answering a howl, a shaman's bat) gives nothing: howls and
##     bats cannot be farmed.
##   - Digging plain rock gives no Memory (it would be the safest and fastest way to earn it there is); ore and
##     pines give a little.
##   - What falling costs (some coins and half your unbanked Memory, left as a marker) is levels.gd's, since
##     version 45.
##   - ACCESSORIES (version 47; the Bible: "Any of them can spawn randomly in any chest ... elites and stashes can
##     drop them too"). Some chests hold one (loot_plan.gd says which), and an elite leaves one about half the time.
##     Everyone gets their own. Whoever has that accessory already gets GIFT_COINS coins in its place: a second
##     one would do nothing (gear.gd), and there is nobody to sell it to yet.
##   - SCRAP ARMOUR (version 71): some chests hold a piece (loot_plan.gd), everyone their own, and whoever has that
##     piece already gets GIFT_COINS coins in its place, as for an accessory.
##   - BLANK RUNE STONES (version 55). Darren, 24 November: "Passive blanks in chests: about 4% a chest", at most
##     12 in a world played solo and 4 more for each extra player (24 with four), "tradeable between players", and a
##     spare one is broken down at the forge for Memory. The Bible: a blank is infused at the forge into a rune of
##     your choice, which unlocks it for good; a passive blank can only become one of the weapon's passives; the
##     first active blank is Rattlecrown's (crown.gd puts one in his first hoard for everyone).
##     Claude's: a chest's blank is ONE stone, for whoever opened it (it is the one thing in a chest that is not
##     everybody's own: the cap counts stones, and they are meant to be handed round). The world counts the stones
##     its chests have given (saved with it); past the cap a chest's blank is simply not there. The forge's screen
##     infuses, breaks down and hands over (scripts/ui/forge_hall.gd asks the functions here). Breaking one down
##     gives BLANK_MEMORY (an active one ACTIVE_MEMORY). A stone is infused into a rune of the weapon in your hand
##     that you cannot fit yet; somebody who can fit every rune already (a character from the pick screen) can only
##     break it down or hand it over.
##
## CHESTS CAN BE MINED AND CARRIED (version 97, fix list item 12: "Hit a chest with the pickaxe and it becomes an item
## in your bag; place it at the base and it works as storage. Claude's choice: whatever is still inside drops on the
## floor as pickups when you mine it."):
##   - An opened chest of the land (not the King's hoard, which is crown.gd's) is struck by the pickaxe as one of the
##     tools' `extras`; after CHEST_BLOWS blows it is taken up: a "chest" in the miner's inventory (and on the bar,
##     as a potion goes). What was left in it for anybody falls on the floor for them (coins straight to their purse).
##     A shut chest says "Open it first". A mined chest is gone from that world for good (its id in the save's
##     "mined").
##   - Used from the bar, a chest is put down on the open ground in front of you, within STORE_REACH tiles of the cave
##     mouth (the base's hills: Claude's). There it is STORAGE: the whole squad's, STORE_COLS by STORE_ROWS slots, and
##     its inventory opens beside yours, where things can be put in (from your inventory's side) and taken out. It is
##     saved with the world ("stores": where it stands and what is in it). Struck with the pickaxe it is taken up
##     again, and what is in it falls on the floor for whoever struck it.
##   - Claude's: the numbers, a placed chest being the shut chest's picture, that only the pickaxe takes one up.
##
## ALL LOOT IS WORLD LOOT, AND THE GOOD THINGS LIE ON THE GROUND (version 120). Darren, 8 December 2026: "I want all
## loot to be world loot so not every player gets one each, they have to be traded to the player that wants", and "I
## want the 'quest items' and parts to drop on the ground and glow the colour of their rarity and not be automatically
## picked up ... same with accessories". The Bible (Items, 8 and 9 December): "each enemy or chest rolls once, the drop
## appears for everyone, and anyone can pick it up"; "Coins, Memory, ore and other materials go straight into your
## inventory automatically"; "Chests show their loot when opened, rather than taking it all at once"; passing a thing
## on means dropping it on the ground ("No trade screen"). This REPLACES "everyone gets their own full share" above,
## wherever the two differ:
##   - A CHEST holds ONE set of loot, the whole squad's: whoever looks in it sees the same slots, and what one player
##     takes is gone for the others. Its accessory, its piece of armour and its weapon part (a thing in a slot now,
##     with the one damage roll it was found with: rarity.gd `part_thing`) are single things. A slot's edge is the
##     colour of the thing's rarity.
##   - An ELITE's accessory, its weapon part and its piece of the Warhorn lie ON THE GROUND where it fell, each in a
##     beam of its rarity's colour (drops.gd), one for the squad, until somebody picks it up with the interact button.
##     They are saved with the world.
##   - Memory is still everybody's (the squad's levels are shared). An enemy's coins, ore and hides are ONE lot.
##   - Claude's, until Darren says: that one lot goes straight to the player NEAREST where the enemy fell (the Bible has
##     both "automatically" and, as Claude's unconfirmed reading, "to whoever walks over them"; nearest keeps it
##     automatic and needs no new coin pick-ups); Lucky Copper counts for whoever that is, and for whoever opens a
##     chest; an accessory or a piece of armour that EVERYBODY playing has already still turns into coins (a second one
##     does nothing, and nobody buys one yet), but one that somebody lacks is there to be passed on; a chest's blank
##     stone is in the chest for anyone (it was the opener's); what is left in a chest taken up with the pickaxe lies
##     on the ground for anyone (its coins go to whoever took it up).
##   - NOT changed yet: the keepers' finds (finds.gd), and the thread and the seat of Rattlecrown's hoard, are still
##     everybody's own. They are not things that can be dropped for somebody else, so one for the squad would lock the
##     others out; they wait for the parts plan of 9 December and the new Rattlecrown fight.
##
## THE RULES AND THE LOOKS ARE KEPT APART, as everywhere: what you hold changes at once, on the tick (give(),
## open(), tick()); the things that hop out and fly to you are looks only, with dice of their own.

const GrownFoot := preload("res://scripts/highlands/grown_foot.gd")
const PaintedLand := preload("res://scripts/highlands/painted_land.gd")
const LandMap := preload("res://scripts/highlands/land_map.gd")
const Painter := preload("res://scripts/highlands/land_painter.gd")
const LootPlan := preload("res://scripts/highlands/loot_plan.gd")
const Accessories := preload("res://scripts/highlands/accessories.gd")
const Armour := preload("res://scripts/highlands/armour.gd")
const Taught := preload("res://scripts/highlands/taught.gd")     # (tips taught once, per character)
const ItemArt := preload("res://scripts/highlands/item_art.gd")
const Hud := preload("res://scripts/ui/hud.gd")
const Plain := preload("res://scripts/ui/plain.gd")
const Art := preload("res://scripts/art.gd")
const Sfx := preload("res://scripts/sfx.gd")
const Sounds := preload("res://scripts/sounds.gd")
const Sim := preload("res://scripts/sim.gd")
const Net := preload("res://scripts/net/net.gd")
const Bag := preload("res://scripts/highlands/bag.gd")
const Near := preload("res://scripts/highlands/near_chests.gd")
const SwingBuild := preload("res://scripts/weapon/swing_build.gd")
const Rarity := preload("res://scripts/highlands/rarity.gd")
const Drops := preload("res://scripts/highlands/drops.gd")
const Settle := preload("res://scripts/highlands/settle.gd")
const PutMove := preload("res://scripts/highlands/put_move.gd")
const Brews := preload("res://scripts/highlands/brews.gd")

const UNIT := Art.PIXEL
const TILE := 16.0 * UNIT
const SORT_BIAS := 14.0            # as land_view.gd: players sort by their middle, things by their feet
const LID_FPS := 10.0              # the lid opens over five pictures
const OUT_AT := 0.2                # what is inside comes out as the lid is thrown open
const SHOW_TIME := 1.4             # it stands open with its loot showing this long, and is empty after
const HOP := 0.18                  # loot hops out ...
const LIE := 0.32                  # ... lies a moment ...
const FLY := 0.36                  # ... and flies to you
const PICK := 44.0                 # how near you come to something of yours that lies on the ground
const REACH := 54.0                # how near a chest you stand to open it
const SAY_TIME := 4.0

## The three pieces of the Rusted Warhorn, and who carries each.
const HORN := {"scrap_brute": "horn_body", "hound": "horn_mouthpiece", "slinger": "horn_bell"}
const KEPT := ["horn_body", "horn_bell", "horn_mouthpiece"]
const KEPT_NAMES := {"horn_body": "the Warhorn's body", "horn_bell": "the Warhorn's bell", "horn_mouthpiece": "the Warhorn's mouthpiece"}
const THREAD := "twice_thread"     # Rattlecrown's rings, carried to the forge (version 124: "Carried to the forge", below)

static var MEMORY_FOR := {"hound": 4, "slinger": 4, "goblin": 7, "scrap_brute": 12, "shaman": 8, "boar": 5, "badger": 3, "capercaillie": 2, "scrap_hound": 5,
	"rock_hare": 1, "ptarmigan": 1, "goat": 3, "ore_mite": 2,
	"walking_stump": 12, "root_grabber": 2, "wood_elf": 9}
## What the wildlife leaves (version 85; Darren's list after version 50), for every player, like an elite's ore. Claude's
## numbers: one of each from a hare and a goat, two feathers from a ptarmigan.
static var DROPS := {"rock_hare": {"hide_small": 1, "gut": 1, "meat": 1}, "goat": {"hide_large": 1, "goat_horn": 1, "meat": 2}, "ptarmigan": {"feather": 2}, "hound": {"hound_fang": 1}}
static var FANG_CHANCE := 0.25     # how often a hound has a fang to leave (every one until 26 December 2026; Darren: "hound fangs too common i have 33"). An elite always has
static var ELITE_MEMORY := 40
static var GROWN_ORE := 0.35       # goblins grown with the game (goblin_split.gd `step`): how often one leaves an iron ore ...
static var GROWN_BAR := 0.05       # ... or a bar, ...
static var GROWN_COINS := 0.25     # ... and how much more an elite's coins are, a step
static var ELITE_COINS_MIN := 3     # (5 to 10 until version 172, 15 to 30 until 93: every coin number was cut both times)
static var ELITE_COINS_MAX := 6
static var ELITE_ORE_MIN := 3       # an elite leaves a little ore (since version 60; bars before)
static var ELITE_ORE_MAX := 5
static var WORK_MEMORY := {"tin_ore": 1, "copper_ore": 1, "wood": 1, "iron_ore": 1, "coal": 1, "oak_wood": 1}
static var ELITE_GIFT := 0.5       # how often an elite leaves an accessory
## Found weapon parts from enemies (the 9 December plan, version 121): an elite leaves one 60% of the time, an
## ordinary enemy 3% (Darren's odds), rolled as it falls (LootPlan.roll_part, by PART_RARITY's "elite" and "enemy"). The parts
## each kind of elite used to leave (version 105's ELITE_PARTS) are retired with the old found parts.
static var ELITE_PART := 0.6
static var ENEMY_PART := 0.03
## The ordinary enemies that can leave one: the goblins and the hounds. The moor's creatures and the wildlife are
## animals, not enemies, and leave none (Claude's reading of the plan's "enemy").
const PART_KINDS := ["hound", "scrap_hound", "slinger", "goblin", "scrap_brute", "shaman"]
const ANIMALS := ["boar", "badger", "capercaillie", "rock_hare", "ptarmigan", "goat"]
static var GIFT_COINS := 3         # what you get in place of an accessory you already have (7 until version 172, 20 until 93)
static var BLANK_CAP := 3          # the Blank stones a biome's chests give the world at most (point 43, version 172; was 12) ...
static var BLANK_CAP_MORE := 0     # ... and how many more for each extra player (was 4: one stone is everybody's pick now)
static var BLANK_MEMORY := 250     # a spare Blank stone broken down at the forge, once nobody has a rune left to choose
static var ACTIVE_MEMORY := 250    # (an older version's: an active one)

## THE ONE BLANK STONE (point 43, version 172; Darren 29 December 2026: "i think handing a blank stone should give
## everyone an ability", "like threads unlocking for everyone", "obviously lower the amount allowed for each biome").
## There is one kind of stone, STONE. Handed in at the world's forge it gives everybody in the world, now or later,
## one pick of any rune of the weapon in their hand, active or passive (`hand_in_stone`, `picks`, `pick_rune`).
## The older passive and active stones become it wherever they are (Bag.RENAMED); a rune infused or chosen before
## stays. Claude's: chests 4% (loot_plan.gd BLANK) and at most BLANK_CAP for the world; the Keeper's journal,
## Rattlecrown's first hoard and the Shale Wyrm one each; a spare stone is broken down for Memory only when nobody
## playing has a rune left to choose (`all_known`).
const STONE := "blank_stone"
const BLANKS := ["blank_stone", "passive_blank", "active_blank"]
const CHEST_COLS := 4              # a chest's own small inventory (version 60)
const CHEST_ROWS := 2
const STORE_COLS := 5              # a chest put down at the base: storage (version 97)
const STORE_ROWS := 4
const BIG := "chest_oak"           # the big oak chest (the better workbench's, 31 December 2026): storage with more room
const BIG_GRID := Vector2i(7, 5)
const STORE_IDS := 100000          # a placed chest's id: this and up (the land's chests are numbered by their places)
static var CHEST_BLOWS := 2        # blows of the pickaxe that take a chest up
static var STORE_REACH := 24.0     # how far from the cave mouth a chest may be put down, in tiles (the base's hills)
const SCREEN_AT := 0.45            # it opens for whoever opened the chest once the lid is up

const INK := Color("#e8e4bc")
const DIM := Color("#8ba688")
const AMBER := Color("#ffc850")
const SHADE := Color(0.098, 0.078, 0.165, 0.5)
const SIZE := Vector2(640, 360)
const MARGIN := 10.0
const HP_BAR := 92.0               # the health bar's width (scripts/ui/hud.gd): the purse sits beside it


## What one character has that is counted and not carried in the bag. It is in the character's save.
class Purse:
	var coins := 0
	var memory := 0
	var learned: Array = []        # what Pip's blueprints have taught this character ("bronze": version 97, stations.gd)
	var embers := 0                # (an older version's: embers picked up towards an Ember heart. Kept, and nothing counts them any more)
	var hearts := 0                # Ember hearts an older version gave: each still is ember_fall.gd's HEART_HEALTH more health (gear.gd's refresh)
	var picks := 0                 # active runes still to choose at the forge: one for each active blank stone handed in (version 124)
	var gained := {}               # what -> when some last arrived (its number lights up)
	var told_at := -9.0


class Layer extends Node2D:
	var draws: Callable

	func _draw() -> void:
		draws.call(self)


var game                           # the Highlands scene
var map: LandMap
var world: Node2D                  # the y-sorted layer everything stands in
var players: Array = []
var tools                          # tools.gd: the bags
var nav                            # the enemies' way-finding, told where the chests stand (may be null)
var plan: Array = []               # loot_plan.gd's chests
var chests: Array = []             # one for each of the plan's: {plan, sprite, state: 0 shut, 1 opening, 2 open, t,
                                   # left: what is still in it, the whole squad's ([[what, how many]]: version 120),
                                   # show: who its inventory opens for once the lid is up (-1: nobody)}
var opened := {}                   # chest id -> true: what the world save keeps
var mined := {}                    # chest id -> true: the land's chests taken up with the pickaxe (version 97)
var next_store := STORE_IDS        # the id the next chest put down gets
var blanks_found := 0              # the blank stones this world's chests have given (the world save keeps it)
var forge_twice := false           # the Twice thread has been handed in at this world's forge (version 125; the world save's "forge")
var forge_given := 0               # how many blank stones have been handed in at it (active ones until version 172, any since)
var forge_had := {}                # a character's id -> how many of those choices it used up before version 126 (those runes went with the character)
var forge_runes := {}              # a character's id -> the active runes it has chosen at this world's forge (version 126): its own in this world only
var forge_told := []               # the characters this forge's Twice has been told to (so somebody who joins later hears of it once)
const FORGE_KEEPS := 126           # the version from which a world's save says all of this
var purses: Array = []             # a Purse per player
var drops: Drops                   # what lies on the ground (version 120: drops.gd)
var flies: Array = []              # looks only: [{item, i, from, spot, t, wait, mote}]
var said := ""                     # a line for everyone to read for a few seconds
var said_until := -9.0
var said_y := 42.0                 # where that line is (lower while a boss's bar and tip have the top middle: crown.gd)
var clock := 0.0
var dice := RandomNumberGenerator.new()    # looks only
var sheet: Texture2D
var book := {}
var new_chest := {}                # the PixelLab chest (version 115: art/loot/chest_new.json, tools/new_art/cut_objects.py), at 40 px
var new_sheet: Texture2D
var body: StaticBody2D
var under: Layer
var over: Layer
var layer: CanvasLayer
var panel: Control
var _tex := {}


func _ready() -> void:
	dice.seed = 20261123
	sheet = Art.texture("loot/loot.png")
	book = Art.json("loot/loot.json").get("sprites", {})
	new_chest = Art.json("loot/chest_new.json").get("chest", {})
	if not new_chest.is_empty():
		new_sheet = Art.texture("loot/chest_new.png")
	body = StaticBody2D.new()
	body.collision_layer = 4       # as the land's rock (land_view.gd)
	body.collision_mask = 0
	add_child(body)
	under = Layer.new()
	under.draws = _draw_under
	under.z_index = -9             # the chests' shadows: on the ground, under everything that stands on it
	add_child(under)
	over = Layer.new()
	over.draws = _draw_over
	over.z_index = 40
	add_child(over)
	layer = CanvasLayer.new()
	layer.layer = 6                # (over the HUD's own layer: in the new look the coins are on its health plate)
	add_child(layer)
	panel = Control.new()
	panel.size = SIZE
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(panel)
	panel.draw.connect(_draw_hud)
	for i in players.size():
		purses.append(Purse.new())
	drops = Drops.new()
	drops.loot = self
	drops.game = game
	drops.map = map
	drops.world = world
	drops.players = players
	drops.tools = tools
	add_child(drops)


## Stands the plan's chests on the land. (The plan is made by the game, from the land as it was first made.)
func setup(plan_: Array) -> void:
	plan = plan_
	for c in plan:
		_stand(c)


## More chests, on ground that is there only from now on (another biome's: forest_life.gd). `saved`: the world's save, which may
## say that some of them were opened.
func more(list: Array, saved: Dictionary) -> void:
	var its := {}
	for c in list:
		plan.append(c)
		_stand(c)
		its[int(c["id"])] = true
	var known := func(v) -> bool: return (v is int or v is float) and its.has(int(v))
	set_opened(saved["chests"].filter(known) if saved.get("chests") is Array else null)
	var left := {}
	for key in saved["chest_left"] if saved.get("chest_left") is Dictionary else {}:
		if str(key).is_valid_int() and its.has(int(str(key))):
			left[key] = saved["chest_left"][key]
	set_left(left)
	set_mined(saved["mined"].filter(known) if saved.get("mined") is Array else null)


func _frame(name: String, frame := 0) -> AtlasTexture:
	var key := "%s#%d" % [name, frame]
	if not _tex.has(key) and new_sheet != null and (name == "chest" or name == "chest_empty"):
		var nw := int(new_chest["frame"][0])
		var t2 := AtlasTexture.new()
		t2.atlas = new_sheet
		t2.region = Rect2((int(new_chest.get("empty", 5)) if name == "chest_empty" else frame) * nw, 0, nw, int(new_chest["frame"][1]))
		_tex[key] = t2
	if not _tex.has(key):
		var info: Dictionary = book.get(name, {})
		var box: Array = info.get("box", [0, 0, 1, 1])
		var w := int(info["frame"][0]) if info.has("frame") else int(box[2])
		var t := AtlasTexture.new()
		t.atlas = sheet
		t.region = Rect2(int(box[0]) + frame * w, int(box[1]), w, int(box[3]))
		_tex[key] = t
	return _tex[key]


func _stand(c: Dictionary) -> void:
	var foot: Vector2 = c["foot"]
	var big := bool(c.get("big", false))
	var f: Array = _chest_book().get("foot", [9, 20])
	var px := _chest_px()
	var s := Sprite2D.new()
	s.texture = Art.texture("loot/chest_oak.png") if big else _frame("chest", 0)
	if big:
		f = [s.texture.get_width() / 2, f[1]]
	s.centered = false
	s.offset = Vector2(-float(f[0]), -float(f[1]) + SORT_BIAS / px)
	s.scale = Vector2(px, px)
	s.position = foot * UNIT - Vector2(0, SORT_BIAS)
	world.add_child(s)
	_in_earth(s, foot, f)
	# A hidden room's chest (version 72) is under the room's veil until somebody digs into it: not there to see or use.
	var veiled := _unseen(c)
	s.visible = not veiled
	var solid: Array = _chest_book().get("solid", [16, 5])
	var size := Vector2(float(solid[0]) + (4.0 if big else 0.0), float(solid[1])) * UNIT
	var shape := CollisionShape2D.new()
	var box := RectangleShape2D.new()
	box.size = size
	shape.shape = box
	shape.position = foot * UNIT - Vector2(0, size.y * 0.5)
	shape.disabled = veiled
	body.add_child(shape)
	if nav != null:
		nav.block(c["tile"])
	var k := chests.size()
	var store := bool(c.get("store", false))
	chests.append({"plan": c, "sprite": s, "state": 2 if store else 0, "t": 0.0, "left": [], "show": -1, "veiled": veiled, "shape": shape,
		"store": store, "slots": [], "gone": false, "hits": 0, "shook": -9.0})
	if game != null and "interactables" in game:
		game.interactables.append({"at": foot * UNIT - Vector2(0, 10), "radius": REACH, "lift": 46.0, "text": "Open the chest",
			"words": func(_i): return "Open the chest" if int(chests[k]["state"]) == 0 else "Look in the chest",
			"can": func(i): return not bool(chests[k]["veiled"]) and not bool(chests[k]["gone"]) and (int(chests[k]["state"]) == 0 or has_left(k, i) or bool(chests[k]["store"])),
			"use": func(i): use_chest(k, i)})
	# The pickaxe takes it up (version 97): it is one of the things a tool can strike.
	if tools != null and "extras" in tools and not bool(c.get("hoard", false)):
		var hit := Rect2(foot * UNIT - Vector2(size.x * 0.5 + 4.0, 34.0), Vector2(size.x + 8.0, 36.0))
		tools.extras.append({"box": hit, "tool": "pickaxe", "can": func(): return not bool(chests[k]["veiled"]) and not bool(chests[k]["gone"]),
			"blows": func(): return int(CHEST_BLOWS), "strike": func(i, where, worth := 1.0): strike_chest(k, i, where, worth)})
	under.queue_redraw()


## A chest on a way or a yard stands in its earth: the ground's own colours over its foot (painted_land.gd `_on_way`).
func _in_earth(s: Sprite2D, foot: Vector2, f: Array) -> void:
	if not PaintedLand.ON or new_sheet == null or map == null or map.own_map(int(foot.x) >> 4, int(foot.y) >> 4) != null:
		return
	var at := foot * UNIT / Art.NEW_PX
	if not PaintedLand.near_way(map, at):
		return
	var pic := s.texture.get_image()
	if pic == null:
		return
	if pic.is_compressed():
		pic.decompress()
	pic.convert(Image.FORMAT_RGBA8)
	var e := PaintedLand.feet_for(pic, Vector2i(int(f[0]), int(f[1])), (int(foot.x) * 7 + int(foot.y) * 13) & 0xffff, false, map, at, true)
	GrownFoot.over(s, e, Vector2(0, SORT_BIAS / _chest_px()), 1.0)


## The chests whose hidden room has been found since (its veil lifted: highlands.gd) are there now. Returns how many.
func uncover() -> int:
	var n := 0
	for ch in chests:
		if not bool(ch["veiled"]):
			continue
		if _unseen(ch["plan"]):
			continue
		ch["veiled"] = false
		(ch["sprite"] as Sprite2D).visible = true
		(ch["shape"] as CollisionShape2D).set_deferred("disabled", false)
		n += 1
	if n > 0:
		under.queue_redraw()
	return n


## Is a chest under a veil, or in the rock of a grotto nobody has dug into ("buried": cracks.gd)?
func _unseen(c: Dictionary) -> bool:
	var t: Vector2i = c.get("tile", LandMap.NOWHERE)
	return map != null and (map.veil_at(t.x, t.y) >= 0 or bool(c.get("buried", false)) and LandMap.rocky(map.kind(t.x, t.y)))


## Is chest k under a veil still (in a hidden room nobody has found)?
func veiled(k: int) -> bool:
	return k >= 0 and k < chests.size() and bool(chests[k]["veiled"])


## The chest with this id (its place's number), or -1.
func chest_of(id: int) -> int:
	for k in chests.size():
		if int(chests[k]["plan"]["id"]) == id:
			return k
	return -1


## Where a chest's loot comes out of, in world units.
func mouth_of(k: int) -> Vector2:
	return (chests[k]["plan"]["foot"] as Vector2) * UNIT + Vector2(0, -14)


# --- The rules --------------------------------------------------------------------------

## Somebody opens chest k: the lid goes up, everybody's Memory goes straight into their bar, and everybody's own
## full share of what is in it waits there for them (left_in()). False if it was open already. (This is the rule
## alone: use_chest() is what the interact button does, and opens the chest's inventory too.)
func open(k: int, _by := -1) -> bool:
	if k < 0 or k >= chests.size() or int(chests[k]["state"]) != 0 or bool(chests[k]["veiled"]):
		return false
	var ch: Dictionary = chests[k]
	var c: Dictionary = ch["plan"]
	ch["state"] = 1
	ch["t"] = 0.0
	opened[int(c["id"])] = true
	var at := mouth_of(k)
	_fill(k, _by)
	for i in players.size():
		if is_instance_valid(players[i]):
			give(i, "memory", int(c["memory"]), at, OUT_AT + 0.1, true)
	Sounds.mix(game, "chest_open", [["click", -7.0, 0.7], ["thud", -12.0, 1.3]])
	return true


## Player i uses chest k (the interact button): a shut one is opened and its inventory opens for them once the lid
## is up; an open one that still holds something for them opens its inventory at once. Where the game has no such
## screen (online, which is on hold), everybody takes their whole share at once and it flies to them.
func use_chest(k: int, i: int) -> bool:
	if k < 0 or k >= chests.size():
		return false
	var screen = _screen()
	if int(chests[k]["state"]) == 0:
		if not open(k, i):
			return false
		if screen == null:
			# (Whoever opened it has first pick; what does not fit goes to the others.)
			take_all(k, i, true)
			for j in players.size():
				if j != i:
					take_all(k, j, true)
		else:
			chests[k]["show"] = i
		return true
	if (has_left(k, i) or is_store(k)) and screen != null and not bool(chests[k]["gone"]):
		return bool(screen.open_chest(i, k))
	return false


## The screen the inventory is shown on (scripts/ui/pack_screen.gd), where the game has it.
func _screen():
	return game.packs if game != null and "packs" in game and game.packs != null else null


## Puts chest k's loot into it as its lid first opens: ONE set, the squad's (version 120). Its coins (Lucky Copper
## counted for whoever opened it), its ore, its accessory and its piece of armour (coins in their place if everybody
## playing has one already), its weapon part with the damage roll it is found with, and a passive blank stone while the
## world has not given its share.
func _fill(k: int, by: int) -> void:
	var ch: Dictionary = chests[k]
	var c: Dictionary = ch["plan"]
	var who := by if by >= 0 and by < players.size() and is_instance_valid(players[by]) else _first()
	var gift := str(c.get("gift", ""))
	if not Accessories.has(gift) or _gear() == null:
		gift = ""
	var piece := str(c.get("armour", ""))
	if not Armour.has(piece) or _gear() == null:
		piece = ""
	var left: Array = []
	if who >= 0:
		var coins := _lucky(who, int(c["coins"]))
		if gift != "" and _all_own(gift):
			coins += int(GIFT_COINS)
			say("%s again: %d coins instead" % [Accessories.name_of(gift), int(GIFT_COINS)])
			gift = ""
		if piece != "" and _all_wear(piece):
			coins += int(GIFT_COINS)      # (two of the same piece guard no more than one)
			say("%s again: %d coins instead" % [Armour.name_of(piece), int(GIFT_COINS)])
			piece = ""
		left.append(["coins", coins])
		for it in c["items"]:
			if int(it[1]) > 0:
				left.append([str(it[0]), int(it[1])])
		if gift != "":
			left.append([gift, 1])
		if piece != "":
			left.append([piece, 1])
		# A found weapon part: one for the squad, rolled when the world's chests were planned (loot_plan.gd).
		var part := str(c.get("part", ""))
		if part != "" and not SwingBuild.part_entry(part).is_empty():
			left.append([Rarity.part_thing(part), 1])
		# A Blank stone: one, while the world has not given its share.
		if bool(c.get("blank", false)) and blanks_found < blank_cap():
			blanks_found += 1
			left.append([STONE, 1])
	ch["left"] = left


## Does everybody playing have this accessory already?
func _all_own(id: String) -> bool:
	for i in players.size():
		if is_instance_valid(players[i]) and not owns(i, id):
			return false
	return true


## Does everybody playing have this piece of armour already?
func _all_wear(id: String) -> bool:
	for i in players.size():
		if is_instance_valid(players[i]) and not _gear().owns_piece(i, id):
			return false
	return true


## A found part rolled now, from the shared dice (so two computers playing together agree): `source` is one of
## LootPlan.PART_RARITY's ("enemy", "elite", "chest", "site", "hidden").
func roll_part(source: String) -> String:
	return LootPlan.roll_part(source, [Sim.chance(), Sim.chance(), Sim.chance(), Sim.chance(), Sim.chance()])


## What chest k still holds: [[what, how many]] ("coins" among them), the same for whoever asks since version 120 (it
## is the squad's). [] if nothing.
func left_in(k: int, i: int) -> Array:
	if k < 0 or k >= chests.size() or i < 0:
		return []
	if bool(chests[k]["store"]):
		return chests[k]["slots"]      # (a chest put down at the base is the whole squad's)
	return chests[k]["left"]


## Does chest k still hold something for player i?
func has_left(k: int, i: int) -> bool:
	return not left_in(k, i).is_empty()


## Does chest k still hold something for anybody?
func any_left(k: int) -> bool:
	if bool(chests[k]["store"]):
		return not (chests[k]["slots"] as Array).is_empty()
	return not (chests[k]["left"] as Array).is_empty()


## Player i takes what is in slot n of chest k: into their purse (coins), their forge (a weapon part) or their bag, as
## much as fits; the rest stays in the chest. How many were taken. `fly`: it is seen to come out and fly to them (looks only).
func take(k: int, i: int, n: int, fly := false) -> int:
	var share := left_in(k, i)
	if n < 0 or n >= share.size():
		return 0
	var item := str(share[n][0])
	var many := int(share[n][1])
	var got := _hand(i, item, many, mouth_of(k), fly)
	if got >= many:
		share.remove_at(n)
	else:
		share[n][1] = many - got
	if got > 0 and not any_left(k) and int(chests[k]["state"]) == 2:
		(chests[k]["sprite"] as Sprite2D).texture = _frame("chest_empty")
	return got


## Player i takes everything in chest k that fits. How many things were taken (coins count as one).
## True when the chest is empty for them after.
func take_all(k: int, i: int, fly := false) -> bool:
	var share := left_in(k, i)
	var n := 0
	var after := 0.0
	while n < share.size():
		var many := int(share[n][1])
		var got := _hand(i, str(share[n][0]), many, mouth_of(k), fly, after)
		after += 0.05
		if got >= many:
			share.remove_at(n)
		else:
			share[n][1] = many - got
			n += 1
	if not any_left(k) and int(chests[k]["state"]) == 2:
		(chests[k]["sprite"] as Sprite2D).texture = _frame("chest_empty")
	return share.is_empty()


## Hands player i so many of a thing from a chest: coins to their purse, anything else into their bag as far as it
## fits (nothing is left lying: what does not fit stays in the chest). How many went. Its number lights up; `fly`
## shows it coming out and flying to them.
func _hand(i: int, item: String, n: int, from: Vector2, fly := false, after := 0.0) -> int:
	if n <= 0 or i < 0 or i >= purses.size():
		return 0
	var purse: Purse = purses[i]
	var got := n
	if item == "coins":
		purse.coins += n
	elif Rarity.is_part(item):
		# A weapon part: into the inventory since version 137 (the forge keeps it once it is taken there: keep_parts).
		got = tools.bag_of(i).add(item, n) if tools != null else 0
		if got > 0:
			if Taught.once(i, "part_to_forge"):      # (30 December, Darren: a find says nothing unless it is a quest thing; the rule once)
				say("Found the %s: take it to the forge to keep it" % Rarity.name_of(item))
	else:
		got = tools.bag_of(i).add(item, n) if tools != null else 0
	if got <= 0:
		return 0
	if fly:
		var shown := clampi(ceili(float(got) / 4.0), 1, 7) if item == "coins" else got
		for m in shown:
			var spot := from + Vector2(0, 14) + Vector2.from_angle(dice.randf_range(0.2, PI - 0.2)) * dice.randf_range(14.0, 30.0) * Vector2(1.0, 0.7)
			flies.append({"item": item, "i": i, "from": from, "spot": spot, "t": -OUT_AT - after - 0.03 * float(m), "wait": LIE + 0.07 * float(m), "mote": false})
	else:
		purse.gained[item] = clock
		if tools != null and i < tools.hands.size():
			tools.hands[i].gained[item] = tools.clock
	if Accessories.has(item):
		if _gear() != null:
			_gear().nudge(i)      # the screen tells whoever it is for which button opens the inventory
		Sounds.play(game, "pick_up", "pickup", -8.0, 1.2)
	elif item == STONE:
		say("Found: a Blank stone%s. Hand it in at the forge" % ("" if players.size() == 1 else " (player %d)" % (i + 1)))
		Sounds.play(game, "pick_up", "pickup", -8.0, 1.4)
	return got


## The first player there is (-1 if none).
func _first() -> int:
	for i in players.size():
		if is_instance_valid(players[i]):
			return i
	return -1


## The most Blank stones this world's chests give (version 172: 3, however many play; until then 12 solo and 4 for each
## extra player, Darren's of 24 November for the passive blanks).
func blank_cap() -> int:
	return int(BLANK_CAP) + int(BLANK_CAP_MORE) * maxi(players.size() - 1, 0)


## The accessories (gear.gd), where the game has them (not online, which is on hold).
func _gear():
	return game.gear if game != null and "gear" in game and game.gear != null else null


## Lucky Copper: the coins player i gets from a chest or an elite.
func _lucky(i: int, n: int) -> int:
	var gear = _gear()
	return gear.coins(i, n) if gear != null else n


## Does player i have this accessory, in their inventory or in their satchel?
func owns(i: int, id: String) -> bool:
	var gear = _gear()
	return (tools != null and tools.bag_of(i).count(id) > 0) or (gear != null and gear.has(i, id))


## An accessory from a place on the land: ONE, for the squad, lying on the ground in its beam (version 120). If
## everybody playing has it already, coins for whoever is nearest in its place. "" gives nothing.
func gift(id: String, from: Vector2, after := 0.0, front := false) -> void:
	if not Accessories.has(id) or _gear() == null:
		return
	if _all_own(id):
		var who := nearest(from)
		if who >= 0:
			give(who, "coins", int(GIFT_COINS), from, after, front)
		say("%s again: %d coins instead" % [Accessories.name_of(id), int(GIFT_COINS)])
		Sounds.play(game, "pick_up", "pickup", -8.0, 1.2)
		return
	drops.drop(id, 1, from + Vector2(0, 14))
	say("%s lies where it fell" % Accessories.name_of(id))
	Sounds.play(game, "pick_up", "pickup", -8.0, 1.2)


## The player nearest a place, of those on their feet (of everybody, if nobody is): -1 if there is nobody.
func nearest(at: Vector2) -> int:
	var best := -1
	var best_d := INF
	for pass_n in 2:
		for i in players.size():
			if not is_instance_valid(players[i]) or (pass_n == 0 and players[i].is_down):
				continue
			var d: float = players[i].global_position.distance_to(at)
			if d < best_d:
				best = i
				best_d = d
		if best >= 0:
			break
	return best


## Gives player i so many of a thing, from a place on the land. Coins and Memory are counted at once; a piece of the
## Warhorn goes into the inventory, room or not; a thing for the bag goes in if it fits, and lies on the ground where
## it fell if it does not (for whoever walks over it with room: drops.gd). `after` and
## `front` are looks only: how long before it is seen to come out, and whether it comes out forwards (a chest
## against a wall) or all round (an enemy).
func give(i: int, item: String, n: int, from: Vector2, after := 0.0, front := false) -> void:
	if n <= 0 or i < 0 or i >= purses.size():
		return
	item = Bag.now(item)      # (an older stone's name: version 172)
	var purse: Purse = purses[i]
	var shown := n
	if item == "coins":
		purse.coins += n
		shown = clampi(ceili(float(n) / 4.0), 1, 7)
	elif item == "memory":
		purse.memory += n
		shown = clampi(ceili(float(n) / 5.0), 1, 7)
	elif item in KEPT:
		if tools != null and not holds_piece(i, item):
			tools.bag_of(i).put_back(item)      # (a boss thing is never lost: with no room it lies past the last slot)
		shown = 1
	else:
		var got: int = tools.bag_of(i).add(item, n) if tools != null else 0
		shown = got
		if n > got:
			drops.drop(item, n - got, from + Vector2(0, 14), true)
	for m in shown:
		var turn := dice.randf_range(0.2, PI - 0.2) if front else dice.randf_range(0.0, TAU)
		var spot := from + Vector2(0, 14 if front else 0) + Vector2.from_angle(turn) * dice.randf_range(14.0, 30.0) * Vector2(1.0, 0.7)
		flies.append({"item": item, "i": i, "from": from, "spot": spot, "t": -after - 0.03 * float(m), "wait": (0.0 if item == "memory" else LIE) + 0.07 * float(m), "mote": item == "memory"})


## One of the land's enemies fell (foes.gd tells us). Everyone gets its Memory; its coins, ore and hides are one lot,
## for the player nearest where it fell; an elite's accessory, its weapon part and its piece of the Warhorn lie on the
## ground there, one each for the squad (version 120). One that was called into the fight leaves nothing.
func foe_died(e) -> void:
	if not is_instance_valid(e) or bool(e.get("summoned")) or e.has_meta("no_loot"):      # (no_loot: it came in the place of one that left its loot: fault.gd)
		return
	var at: Vector2 = e.global_position + Vector2(0, -8)
	var elite := bool(e.get("elite"))
	var grown: int = e.pack.grown(e) if e.get("pack") != null else 0      # (how far his gang has grown: goblin_split.gd)
	var memory := int(ELITE_MEMORY) if elite else int(MEMORY_FOR.get(str(e.kind), 0))
	if game != null and "night" in game and game.night != null:
		memory = roundi(float(memory) * game.night.memory_share(e))      # (a kill in the dark gives more: version 73)
	var coins := 0
	var ore := 0
	var kind := "tin_ore"
	if elite:
		# What decides what you get is asked of the game's shared dice, so two computers playing together agree.
		coins = roundi(floorf(Sim.between(float(ELITE_COINS_MIN), float(ELITE_COINS_MAX) + 0.999)) * (1.0 + GROWN_COINS * grown))
		ore = floori(Sim.between(float(ELITE_ORE_MIN), float(maxi(ELITE_ORE_MAX, ELITE_ORE_MIN)) + 0.999))
		Sim.chance()          # (the dice once decided copper here: still thrown, so every later roll is as before)
		kind = "tin_ore" if grown == 0 else "iron_ore"      # version 130, Darren: "enemies don't drop any" copper
	for i in players.size():
		if is_instance_valid(players[i]):
			give(i, "memory", memory, at, 0.15)
	var who := nearest(at)
	if who >= 0:
		give(who, "coins", _lucky(who, coins) + _brewed_coins(who, str(e.kind)), at, 0.1)
		give(who, kind, ore, at, 0.1)
		var left: Dictionary = DROPS.get(str(e.kind), {})
		for item in left:
			if item == "hound_fang" and not elite and Sim.chance() >= float(FANG_CHANCE):
				continue
			var second := _brewed(who, "tormentil") if str(item).begins_with("hide_") else 0.0      # (a potion's: traces.gd)
			give(who, str(item), int(left[item]) + (1 if second > 0.0 and Sim.chance() < second else 0), at, 0.12)
		if str(e.kind) == "rock_hare" and Sim.chance() < float(Brews.FOOT_CHANCE):
			give(who, "hare_foot", 1, at, 0.12)      # (for the Swiftfoot potion: brews.gd)
		if grown > 0 and str(e.kind) in PART_KINDS:
			give(who, "iron_ore", 1 if Sim.chance() < float(GROWN_ORE) else 0, at, 0.1)
			give(who, "iron_bar", 1 if Sim.chance() < float(GROWN_BAR) else 0, at, 0.1)
	# Its piece of the Warhorn: one, on the ground, while nobody carries that piece and none lies anywhere.
	var piece := str(HORN.get(str(e.kind), "")) if elite and e.has_meta("horn") and not _horn_mended() else ""
	if piece != "" and (squad_holds(piece) or drops.has(piece)):
		piece = ""
	var feet: Vector2 = e.global_position
	if piece != "":
		drops.drop(piece, 1, feet, false, at)
		say("The Rusted Warhorn's %s lies where it fell" % str(KEPT_NAMES[piece]).trim_prefix("the Warhorn's "))
		Sfx.play(game, "pickup", -8.0, 1.0)
	# An elite may leave an accessory too. (Asked of the shared dice after everything else, and only where the
	# game has accessories. A Warhorn piece's line is the one that stays on the screen.)
	if elite and _gear() != null:
		var roll := Sim.chance()
		var pick := floori(Sim.between(0.0, float(Accessories.POOL.size()) - 0.001))
		if roll < float(ELITE_GIFT):
			var line := said
			var until := said_until
			gift(str(Accessories.POOL[clampi(pick, 0, Accessories.POOL.size() - 1)]), feet, 0.45)
			if piece != "" and until > clock:
				said = line
				said_until = until
	# And a found weapon part (the 9 December plan's odds, version 121): asked of the dice after the accessory. An
	# ordinary enemy can leave one too (part_source).
	var source := part_source(str(e.kind), elite)
	if source != "" and "owned" in game:
		var find := Sim.chance()
		if find < float(ELITE_PART if elite else ENEMY_PART):
			var part := roll_part(source)
			if part != "" and "delver" in game and game.delver != null:
				part = game.delver.second_look(e, part, source)      # (the Delver's Second Look)
			if part != "":
				var line := said
				var until := said_until
				drop_part(part, feet, at)
				if piece != "" and until > clock:
					said = line
					said_until = until


## What a plant in a potion gives player i of what it does (brews.gd; 0 without).
func _brewed(i: int, plant: String) -> float:
	return game.brews.much(i, plant) if game != null and "brews" in game and game.brews != null else 0.0


## The coins an enemy leaves for whoever has thrift in them: one now and then, always with two of it (an animal leaves none).
func _brewed_coins(i: int, kind: String) -> int:
	var often := _brewed(i, "thrift")
	if often <= 0.0 or kind in ANIMALS:
		return 0
	return (1 if often >= 1.0 or Sim.chance() < often else 0) + (int(Brews.Traces.PURSE) if game.brews.pair(i, "scabious", "thrift") and Sim.chance() < float(Brews.Traces.PURSE_CHANCE) else 0)


## Whose weights a fallen enemy's found part is rolled by: "elite", "enemy", or "" for one that leaves none (the
## moor's creatures, the wildlife).
static func part_source(kind: String, elite: bool) -> String:
	return "elite" if elite else ("enemy" if kind in PART_KINDS else "")


## Does anybody playing carry this piece of the Warhorn?
func squad_holds(name: String) -> bool:
	for i in players.size():
		if is_instance_valid(players[i]) and holds_piece(i, name):
			return true
	return false


## A found weapon part lies on the ground (version 120): one for the squad, in its rarity's beam. Returns the drop.
func drop_part(id: String, where: Vector2, from = null) -> Dictionary:
	if SwingBuild.part_entry(id).is_empty():
		return {}
	var d := drops.drop(Rarity.part_thing(id), 1, where, false, from)
	say("%s lies where it fell" % str(SwingBuild.part_entry(id).get("name", id)))
	Sounds.play(game, "pick_up", "pickup", -8.0, 1.0)
	return d


## Player i's forge keeps a weapon part from now on (version 137: what `keep_parts` does with each part carried in;
## made parts and the keepers' finds come here straight). (What was rolled is in its id since version 121, so the very
## same part found twice is kept once.)
func find_part(i: int, id: String, _roll := 0.0) -> void:
	if game == null or not ("builds" in game) or i < 0 or i >= (game.builds as Array).size() or not SwingBuild.know(id):
		return
	if "owned" in game and i < (game.owned as Array).size() and game.owned[i] is Array and not (id in game.owned[i]):
		(game.owned[i] as Array).append(id)


## Player i is at the forge: every weapon part carried in their inventory goes into the forge's keeping (version 137,
## Darren: "all items should show in inventory including parts, where you take them to the forge storage to keep").
## The names of those kept, in the inventory's order (one already kept there goes too: it is the very same part).
func keep_parts(i: int) -> Array:
	var kept: Array = []
	if tools == null or i < 0 or i >= tools.hands.size():
		return kept
	var bag = tools.bag_of(i)
	for s in (bag.slots as Array).duplicate():
		var item := str(s[0])
		if not Rarity.is_part(item) or not Rarity.known(item):      # (a part this game does not know stays carried)
			continue
		var n := int(s[1])
		find_part(i, Rarity.part_of(item))
		bag.take(item, n)
		kept.append(Rarity.name_of(item))
	return kept


## The Warhorn's pieces player i carries in their inventory, in KEPT's order.
func pieces_of(i: int) -> Array:
	var out: Array = []
	if tools != null and i >= 0 and i < tools.hands.size():
		for name in KEPT:
			if tools.bag_of(i).count(str(name)) > 0:
				out.append(str(name))
	return out


## Does player i carry this piece of the Warhorn?
func holds_piece(i: int, name: String) -> bool:
	return name in pieces_of(i)


## Has player i learned what one of Pip's blueprints teaches ("bronze")?
func knows(i: int, what: String) -> bool:
	return i >= 0 and i < purses.size() and what in (purses[i] as Purse).learned


## Player i learns it (Pip's shop sold them the blueprint). False if they knew it.
func learn(i: int, what: String) -> bool:
	if i < 0 or i >= purses.size() or knows(i, what):
		return false
	(purses[i] as Purse).learned.append(what)
	return true


## Does the squad hold the mended Rusted Warhorn (crown.gd)? Then no elite drops a piece of it.
func _horn_mended() -> bool:
	return game != null and "crown" in game and game.crown != null and bool(game.crown.horn)


## Somebody's tool won something (tools.gd tells us): mining ore and felling a pine are worth a little Memory.
func worked(i: int, item: String, at: Vector2, after := 0.0) -> void:
	give(i, "memory", int(WORK_MEMORY.get(item, 0)), at, after + 0.1)


## Once a tick: the lids, and what lies on the ground (drops.gd).
func tick(delta: float) -> void:
	clock += delta
	if Hud.belt_up and said_until > clock - delta:
		said_until += delta        # (the bag stands where the line is read: it waits until that is put away)
	for k in chests.size():
		var ch: Dictionary = chests[k]
		if int(ch["state"]) == 1:
			ch["t"] = float(ch["t"]) + delta
			if float(ch["t"]) >= SCREEN_AT and int(ch["show"]) >= 0:
				# The lid is up: its inventory opens for whoever opened it (if they still can: not while they are
				# down or something else has the screen; then the interact button opens it later).
				var who := int(ch["show"])
				ch["show"] = -1
				var screen = _screen()
				if screen != null and has_left(k, who):
					screen.open_chest(who, k)
			if float(ch["t"]) >= SHOW_TIME:
				ch["state"] = 2
	drops.tick(delta)


## A line for everyone, for a few seconds.
func say(text: String, seconds := SAY_TIME) -> void:
	if Net.theirs:
		return                 # (what the other player did on a screen of theirs is told to them)
	if Net.online() and Net.doing >= 0 and Net.doing != Net.me():
		text = theirs(text)
		if text == "":
			return
	said = text
	said_until = clock + seconds


## The line itself, put up here whoever's press brought it about (forge_hall.gd `_tell_friends`).
func tell(text: String, seconds := SAY_TIME) -> void:
	said = text
	said_until = clock + seconds


## Online: a line about what the OTHER player just did, as it reads for you ("" what only matters to them).
static func theirs(text: String) -> String:
	for only in ["Your ", "You carry", "You have no", "Not enough", "Nothing "]:
		if text.begins_with(only):
			return ""
	for pair in [["You ", "Your friend "], ["Found", "Your friend found"]]:
		if text.begins_with(pair[0]):
			return pair[1] + text.substr((pair[0] as String).length())
	return text


# --- Blank rune stones, at the forge (version 55) ----------------------------------------------

## How many Blank stones player i has (`kind`: STONE; an older one's name is read as it): carried, or in a chest nearby.
func blanks(i: int, kind := STONE) -> int:
	kind = Bag.now(kind)
	return tools.bag_of(i).count(kind) + Near.inside(self, Near.by(self, players, i), kind) if tools != null and i >= 0 and i < players.size() else 0


## One of them is used: out of the inventory, or a chest nearby (near_chests.gd).
func _use_blank(i: int, kind: String) -> bool:
	kind = Bag.now(kind)
	return Near.take(self, Near.by(self, players, i), tools.bag_of(i), kind, 1)


## Does player i carry any blank at all?
func any_blank(i: int) -> bool:
	return blanks(i) > 0


## The weapon in player i's hand ("" if the game has none).
func _weapon(i: int) -> String:
	if game == null or not ("builds" in game) or i < 0 or i >= (game.builds as Array).size():
		return ""
	return str(game.builds[i].weapon())


## The runes a pick could become for player i: those of the weapon in their hand that they cannot fit yet, active or
## passive (`kind` STONE; "passive_blank" or "active_blank": only those, as the older stones were). [] for somebody
## who can fit every rune already.
func infusions(i: int, kind := STONE) -> Array:
	var out: Array = []
	var w := _weapon(i)
	if w == "" or not ("owned" in game) or i >= (game.owned as Array).size() or not (game.owned[i] is Array):
		return out
	for id in SwingBuild.FITTING_ORDER:
		var f: Dictionary = SwingBuild.FITTINGS[id]
		if str(f["kind"]) != "rune" or bool(f.get("parked", false)) or not SwingBuild.fits(id, w) or id in game.owned[i]:
			continue
		if kind == STONE or (str(f["trigger"]) == "active") == (kind == "active_blank"):
			out.append(id)
	return out


## Player i infuses one of their blanks into a rune: it is theirs to fit from now on. "" if it was done, otherwise
## why not.
func infuse(i: int, kind: String, rune: String) -> String:
	if kind != "passive_blank":
		return "A Blank stone is handed in, for everybody."      # (version 124: `hand_in_stone`, then `pick_rune`; every stone since 172)
	if blanks(i, kind) <= 0:
		return "You carry no %s." % Bag.name_of(kind).to_lower()
	if not (rune in infusions(i, kind)):
		return "That stone cannot become %s." % str(SwingBuild.FITTINGS.get(rune, {}).get("name", rune))
	_use_blank(i, kind)
	(game.owned[i] as Array).append(rune)
	return ""


## Player i breaks one of their stones down: its Memory goes to what they carry. Returns how much (0 if they had none).
## (Since version 172 the forge offers it only once `all_known`.)
func break_down(i: int, kind := STONE) -> int:
	if blanks(i, kind) <= 0 or not _use_blank(i, kind):
		return 0
	var m := int(BLANK_MEMORY)
	(purses[i] as Purse).memory += m
	(purses[i] as Purse).gained["memory"] = clock
	return m


## Player i hands one of their blanks to player j. "" if it was done, otherwise why not.
func hand_over(i: int, j: int, kind: String) -> String:
	if j == i or j < 0 or j >= players.size() or not is_instance_valid(players[j]):
		return "There is nobody to hand it to."
	if blanks(i, kind) <= 0:
		return "You carry no %s." % Bag.name_of(kind).to_lower()
	if tools.bag_of(j).room(kind) <= 0:
		return "Player %d's inventory is full." % (j + 1)
	_use_blank(i, kind)
	tools.bag_of(j).add(kind, 1)
	return ""


# --- Carried to the forge and handed in for everybody (version 124) -----------------------------
##
## Darren, 14 December 2026, of Rattlecrown's rewards: "No seat, one thread but that can drop off him when he does as
## the animation lands it on ground", "Whoever picks it up has to take back to forge", "Then it unlocks for everyone
## at forge". And of the hoard's active blank stone: "Same with active blank I think", "But that comes from chest",
## "it does allow another active rune to be picked and used. Doesn't add a new button per say though as the player can
## use no active abilities if they want to, it just allows them access to another one", "the active rune unlocks a new
## ability chosen by the player out of the ones we have created for each weapon depending on what weapon they have
## chosen. They can then choose to use that ability by slotting it into a seat on their weapon", "once anyone hands it
## in it unlocks one per player for the team".
##
## So two things are carried to the forge. THE TWICE THREAD (`THREAD`, a boss thing in the inventory: crown.gd drops
## it where his rings come to rest): handing it in teaches Twice to everybody playing. AN ACTIVE BLANK STONE (the
## hoard's one): handing it in gives everybody playing one active rune to CHOOSE (`picks`; kept with the world's forge since version 126),
## of the weapon in their hand, when they like. Neither stone is infused, broken down or handed over any more: the
## forge's screen offers only to hand it in. (Claude's: the choice waits for somebody who can fit every active rune of
## the weapon in their hand, and they are told so.)
##
## WHAT IS HANDED IN STAYS WITH THE WORLD'S FORGE (version 125). Version 124 gave nothing to whoever was not playing
## at the hand-in (Claude's choice). Darren, 15 December, asked whether somebody who joins the world later gets it
## too: "Yes it's active on the worlds forge". So the world remembers what its forge was given (`forge_twice`,
## `forge_given`, the world save's "forge"), and whoever arrives in the world has it (`forge_arrive`, after the
## characters are loaded). Since version 126 it is the world's and nobody's to take away: see "TWICE AND THE CHOSEN
## RUNES STAY WITH THE WORLD" below.

## Player i can fit this rune or thread from now on. False for somebody who could already (a test character, who can
## fit everything, among them).
func teach(i: int, id: String) -> bool:
	if game == null or not ("owned" in game) or i < 0 or i >= (game.owned as Array).size():
		return false
	if game.owned[i] is Array and not (id in game.owned[i]):
		(game.owned[i] as Array).append(id)
		return true
	return false


## Does player i carry the Twice thread?
func carries_thread(i: int) -> bool:
	return tools != null and i >= 0 and i < players.size() and tools.bag_of(i).count(THREAD) > 0


## Where the Twice thread is, if it is about: "carried" (in somebody's inventory), "ground" (lying on the land), or "".
func thread_about() -> String:
	for i in players.size():
		if is_instance_valid(players[i]) and carries_thread(i):
			return "carried"
	return "ground" if drops != null and drops.has(THREAD) else ""


## Player i hands the Twice thread in at the forge: this world's forge is upgraded, and everybody playing in this
## world, now or later, can thread Twice here. "" if it was done, otherwise why not.
func hand_in_thread(i: int) -> String:
	if not carries_thread(i):
		return "You do not carry the Twice thread."
	tools.bag_of(i).take(THREAD, 1)
	forge_twice = true
	for k in players.size():
		forge_settle(k)
		if not (_forge_name(k) in forge_told):
			forge_told.append(_forge_name(k))
	say("This world's forge is upgraded: Twice can be threaded here")
	_keep()
	return ""


## The runes player i may still choose at this world's forge: one for each stone handed in here, less the ones their
## character has chosen here (active ones until version 172, any rune since).
func picks(i: int) -> int:
	if i < 0 or i >= players.size():
		return 0
	var who := _forge_name(i)
	return maxi(forge_given - int(forge_had.get(who, 0)) - (forge_runes.get(who, []) as Array).size(), 0)


## Player i hands a Blank stone in at the forge: this world's forge is upgraded, and everybody playing in this world,
## now or later, may choose one more rune here, active or passive. "" if it was done, otherwise why not.
func hand_in_stone(i: int) -> String:
	if blanks(i) <= 0:
		return "You carry no Blank stone."
	_use_blank(i, STONE)
	forge_given += 1
	say("This world's forge is upgraded: %s a new rune there" % ("everyone may choose" if players.size() > 1 else "choose"))
	_keep()
	return ""


## Player i chooses a rune of the weapon in their hand: it is theirs to fit in a seat in this world from now
## on (the world's forge keeps it: `forge_runes`). "" if it was done, otherwise why not.
func pick_rune(i: int, rune: String) -> String:
	if picks(i) <= 0:
		return "You have no rune to choose."
	if not (rune in infusions(i)):
		return "You cannot choose %s." % str(SwingBuild.FITTINGS.get(rune, {}).get("name", rune))
	var who := _forge_name(i)
	if not (forge_runes.get(who) is Array):
		forge_runes[who] = []
	(forge_runes[who] as Array).append(rune)
	(game.owned[i] as Array).append(rune)
	_keep()
	return ""


## Who player i is to this world's forge: their character's id (a game with no saved characters: their place).
func _forge_name(i: int) -> String:
	var id := ""
	if game != null and "characters" in game and i >= 0 and i < (game.characters as Array).size() and game.characters[i] is Dictionary:
		id = str((game.characters[i] as Dictionary).get("id", ""))
	return id if id != "" else "player %d" % i


# TWICE AND THE CHOSEN RUNES STAY WITH THE WORLD (version 126). Version 125 kept what was handed in with the world's
# forge but, once given, a character took Twice and its chosen rune along to any other world (Claude's choice).
# Darren, 15 December: "Twice and rune stays with world", "It's forge unlocks so need an upgraded forge". So they are
# upgrades to THIS world's forge: Twice can be threaded, and a chosen active rune fitted, only in a world whose
# forge has them; a character who goes to another world does not have them there, and that world's forge has to be
# upgraded by its own hand-ins. What a player may fit is still `game.owned[i]`, so: arriving in a world,
# `forge_settle` puts this world's Twice and the character's choices here into it and takes Twice out where the
# forge has none; the character's save leaves them out (`forge_lent`, asked by highlands.gd `_character_now`); and
# whatever a weapon carries that its bearer cannot fit here comes out of its seat (SwingBuild `unfit`), with a line
# of words. (Claude's: an active rune chosen before version 126 stays with its character, since nothing noted which
# rune that was; a choice not yet made then is the world's to give again; a world whose rings were handed in before
# its forge kept a record is taken to have Twice.)

## What of player i's fittings is this world's forge's and not their character's: Twice, and the runes they
## chose here (active or passive since version 172). The character's save leaves them out.
func forge_lent(i: int) -> Array:
	var out: Array = ["twice"]
	for r in forge_runes.get(_forge_name(i), []):
		if not (r in out):
			out.append(r)
	return out


## Makes what player i can fit match this world's forge: Twice if it has it (and not otherwise), and the runes
## their character chose here; then whatever their weapons carry that they cannot fit here comes out of its seat.
## Returns {twice: Twice is new to them, picks: runes they may still choose, left: what came off their weapons}.
func forge_settle(i: int) -> Dictionary:
	var got := {"twice": false, "picks": 0, "left": []}
	if game == null or not ("owned" in game) or i < 0 or i >= players.size() or i >= (game.owned as Array).size() or not is_instance_valid(players[i]):
		return got
	got["picks"] = picks(i)
	if not (game.owned[i] is Array):
		return got                 # (a test character fits everything, everywhere)
	var mine: Array = game.owned[i]
	if forge_twice:
		got["twice"] = teach(i, "twice")
	else:
		mine.erase("twice")
	for r in forge_runes.get(_forge_name(i), []):
		teach(i, str(r))
	if "builds" in game and i < (game.builds as Array).size():
		var off: Array = []
		for id in SwingBuild.FITTING_ORDER:
			var f: Dictionary = SwingBuild.FITTINGS[id]
			if not (id in mine) and (id == "twice" or str(f["kind"]) == "rune"):     # (any rune: a pick is active or passive since 172)
				off.append(id)
		got["left"] = game.builds[i].unfit(off)
	return got


## Everybody playing has just arrived in the world (highlands.gd, once the characters are loaded): each is given what
## its forge keeps for them, loses what belongs to another world's, and is told. Returns how many of them had
## something to be told.
func forge_arrive() -> int:
	# (A world whose rings were handed in before its forge kept a record, version 124 and the old way before it: in
	# a world last saved before version 126 the thread has dropped and is neither lying about nor carried, so its
	# forge has it.)
	var old_world: bool = game != null and "world_save" in game and game.world_save is Dictionary and int((game.world_save as Dictionary).get("game", FORGE_KEEPS)) < FORGE_KEEPS
	if not forge_twice and old_world and "crown" in game and game.crown != null and bool(game.crown.twice_out) and thread_about() == "":
		forge_twice = true
	var twice := false
	var choose := false
	var left: Array = []
	var n := 0
	for i in players.size():
		if i >= purses.size() or not is_instance_valid(players[i]):
			continue
		# (A choice a character was given in version 124 or 125 and had not made: the world's to give again.)
		var purse: Purse = purses[i]
		var who := _forge_name(i)
		if purse.picks > 0:
			forge_had[who] = maxi(int(forge_had.get(who, 0)) - purse.picks, 0)
			purse.picks = 0
		var got := forge_settle(i)
		var told := false
		if forge_twice and not (who in forge_told):
			forge_told.append(who)
			var fits_some: bool = "owned" in game and i < (game.owned as Array).size() and game.owned[i] is Array
			twice = twice or fits_some
			told = fits_some
		if int(got["picks"]) > 0:
			choose = true
			told = true
		for id in got["left"]:
			if not (id in left):
				left.append(id)
			told = true
		if told:
			n += 1
	if not left.is_empty():
		var names: Array = left.map(func(id): return str(SwingBuild.FITTINGS.get(id, {}).get("name", id)))
		say("%s: left at the forge of the world %s. Off your weapon here" % [" and ".join(names), "it came from" if names.size() == 1 else "they came from"])
	elif twice and choose:
		say("This world's forge has Twice, and a rune for you to choose")
	elif twice:
		say("This world's forge has Twice: thread it there")
	elif choose:
		say("This world's forge has a rune for you to choose")
	return n


## What this world's forge was handed and who has chosen what at it, for the world save.
func forge_data() -> Dictionary:
	return {"twice": forge_twice, "stones": forge_given, "had": forge_had.duplicate(), "runes": forge_runes.duplicate(true), "told": forge_told.duplicate()}


## And back. Whatever is missing or misshapen stays as it was.
func set_forge_data(d) -> void:
	if not (d is Dictionary):
		return
	if d.get("twice") is bool:
		forge_twice = d["twice"]
	if d.get("stones") is int or d.get("stones") is float:
		forge_given = clampi(int(d["stones"]), 0, 99)
	if d.get("had") is Dictionary:
		forge_had = {}
		for who in d["had"]:
			if who is String and (d["had"][who] is int or d["had"][who] is float):
				forge_had[who] = clampi(int(d["had"][who]), 0, 99)
	if d.get("runes") is Dictionary:
		forge_runes = {}
		for who in d["runes"]:
			if who is String and d["runes"][who] is Array:
				forge_runes[who] = (d["runes"][who] as Array).filter(func(r): return r is String and SwingBuild.FITTINGS.has(r))
	if d.get("told") is Array:
		forge_told = (d["told"] as Array).filter(func(w): return w is String)


## Does nobody playing have a rune left to choose, of any weapon? Then a spare Blank stone is broken down for Memory
## (Claude's, version 172).
func all_known() -> bool:
	if game == null or not ("owned" in game):
		return false
	for i in players.size():
		if i >= (game.owned as Array).size() or not (game.owned[i] is Array):
			continue
		for id in SwingBuild.FITTING_ORDER:
			var f: Dictionary = SwingBuild.FITTINGS[id]
			if str(f["kind"]) == "rune" and not bool(f.get("parked", false)) and not (id in game.owned[i]):
				return false
	return true


## Is there something of player i's to see to at the forge's blank stones: a stone carried, or a rune to choose?
func forge_stones(i: int) -> bool:
	return any_blank(i) or picks(i) > 0


## Both saves at once, so that what left an inventory and what it taught are never one without the other.
func _keep() -> void:
	if game != null and game.has_method("save_now"):
		game.save_now()


# --- What is saved ------------------------------------------------------------------------

## Player i's coins, Memory, embers, Ember hearts and what blueprints taught them, as plain values for the character
## save. ("kept" is always empty since version 97: the Warhorn's pieces are in the inventory, the bag's data.)
func purse_data(i: int) -> Dictionary:
	var purse: Purse = purses[i]
	return {"coins": purse.coins, "memory": purse.memory, "kept": [], "embers": purse.embers, "hearts": purse.hearts, "learned": purse.learned.duplicate(),
		"picks": purse.picks}


## And back. Whatever is missing stays as it was; a kept thing this game does not know is left out.
func set_purse_data(i: int, d: Dictionary) -> void:
	var purse: Purse = purses[i]
	if d.get("coins") is int or d.get("coins") is float:
		purse.coins = maxi(int(d["coins"]), 0)
	if d.get("memory") is int or d.get("memory") is float:
		purse.memory = maxi(int(d["memory"]), 0)
	if d.get("embers") is int or d.get("embers") is float:
		purse.embers = maxi(int(d["embers"]), 0)
	if d.get("hearts") is int or d.get("hearts") is float:
		purse.hearts = maxi(int(d["hearts"]), 0)
	if d.get("picks") is int or d.get("picks") is float:
		purse.picks = clampi(int(d["picks"]), 0, 99)
	# A character saved before version 97 kept the Warhorn's pieces in its purse: they come into its inventory (read
	# after the bag: highlands.gd `_load_hands`).
	if d.get("kept") is Array and tools != null and i < tools.hands.size():
		for name in d["kept"]:
			if name is String and name in KEPT and not holds_piece(i, name):
				tools.bag_of(i).put_back(name)
	if d.get("learned") is Array:
		purse.learned = []
		for what in d["learned"]:
			if what is String and what in ["bronze", "mossweave", "watering_can", "steel_tools"] and not what in purse.learned:
				purse.learned.append(what)


## The passive blanks this world's chests have given, from the world save. (It stays what it was when the land is
## laid out again: the stones are in the characters' inventories still.)
func set_blanks_found(d) -> void:
	if d is int or d is float:
		blanks_found = maxi(int(d), 0)


## The chests that have been opened, for the world save: their ids, in order.
func opened_ids() -> Array:
	var ids: Array = opened.keys()
	ids.sort()
	return ids


## What is still in the opened chests, for the world save: {chest id: [[what, how many]]}, only for the chests that
## hold something (version 60; one set for the squad since version 120).
func left_data() -> Dictionary:
	var out := {}
	for k in chests.size():
		if int(chests[k]["state"]) != 0 and not bool(chests[k]["store"]) and not bool(chests[k]["gone"]) and any_left(k):
			out[str(int(chests[k]["plan"]["id"]))] = (chests[k]["left"] as Array).duplicate(true)
	return out


## And back, after set_opened(): what was left in them is there again (Bag.saved). A chest that is not open is passed
## over. (A world saved before version 60 has none: its opened chests are empty, as
## they were. One saved before version 120 kept a share for each player: the first player's that holds anything is
## the chest's now.)
func set_left(d) -> void:
	if not (d is Dictionary):
		return
	for key in d:
		var k := chest_of(int(str(key))) if str(key).is_valid_int() else -1
		if k < 0 or int(chests[k]["state"]) == 0 or not (d[key] is Array):
			continue
		var from: Array = d[key]
		if not from.is_empty() and from[0] is Array and ((from[0] as Array).is_empty() or (from[0] as Array)[0] is Array):
			# The old save: a share for each player.
			var first: Array = []
			for share in from:
				if share is Array and not (share as Array).is_empty():
					first = share
					break
			from = first
		var slots: Array = []
		for row in from:
			var slot := Bag.saved(row)
			if not slot.is_empty() and slots.size() < CHEST_COLS * CHEST_ROWS:
				slots.append(slot)
		chests[k]["left"] = slots
		(chests[k]["sprite"] as Sprite2D).texture = _frame("chest", 4) if any_left(k) else _frame("chest_empty")


## And back: those chests stand open and empty. An id this land has no chest for is passed over.
func set_opened(d) -> void:
	if not (d is Array):
		return
	for v in d:
		if not (v is int or v is float):
			continue
		var k := chest_of(int(v))
		if k < 0:
			continue
		opened[int(v)] = true
		chests[k]["state"] = 2
		(chests[k]["sprite"] as Sprite2D).texture = _frame("chest_empty")


# --- Chests mined, carried and put down (version 97) ---------------------------------------

## Is chest k one put down at the base (storage)?
func is_store(k: int) -> bool:
	return k >= 0 and k < chests.size() and bool(chests[k]["store"])


## How many slots chest k's inventory has, as [columns, rows]: a land's chest a player's share's, storage more.
func grid_of(k: int) -> Vector2i:
	if is_big(k):
		return BIG_GRID
	return Vector2i(STORE_COLS, STORE_ROWS) if is_store(k) else Vector2i(CHEST_COLS, CHEST_ROWS)


## Is it a big oak one?
func is_big(k: int) -> bool:
	return is_store(k) and bool(chests[k]["plan"].get("big", false))


## Player i's pickaxe strikes chest k (tools.gd: it is one of the `extras`). `worth`: how many of CHEST_BLOWS the
## blow counts for (version 141: one slow swing stands for two quick blows, tools.gd `worth`).
func strike_chest(k: int, i: int, _where: Vector2, worth := 1.0) -> void:
	if k < 0 or k >= chests.size() or bool(chests[k]["gone"]) or bool(chests[k]["veiled"]):
		return
	var ch: Dictionary = chests[k]
	var p = players[i]
	if int(ch["state"]) == 0:
		tools._tell(p, tools.hands[i], "Open it first")
		Sounds.play(game, "ui_no", "click", -10.0, 0.6)
		return
	if int(ch["state"]) == 1:
		return
	ch["hits"] = minf(float(ch["hits"]) + worth, float(int(CHEST_BLOWS)))
	ch["shook"] = clock
	Sounds.play(game, "chop_wood", "thud", -9.0, 1.1)
	if float(ch["hits"]) < float(int(CHEST_BLOWS)) - 0.001:
		return
	if tools.bag_of(i).room(BIG if is_big(k) else "chest") < 1:
		ch["hits"] = maxf(float(int(CHEST_BLOWS)) - worth, 0.0)
		tools.full(i, "Your inventory is full: no room for the chest")
		return
	take_up(k, i)


## Chest k is taken up by player i: a chest in their inventory, and what was in it on the floor (coins to the purse).
## A chest of the land is gone from the world for good; storage goes with all its things falling for player i.
func take_up(k: int, i: int) -> bool:
	if k < 0 or k >= chests.size() or bool(chests[k]["gone"]):
		return false
	var ch: Dictionary = chests[k]
	var at := mouth_of(k) + Vector2(0, 8)
	if bool(ch["store"]):
		for slot in ch["slots"]:
			_spill(i, str(slot[0]), int(slot[1]), at)
		ch["slots"] = []
	else:
		for slot in ch["left"]:
			_spill(i, str(slot[0]), int(slot[1]), at)
		ch["left"] = []
		mined[int(ch["plan"]["id"])] = true
	_gone(k)
	var item := BIG if is_big(k) else "chest"
	tools.bag_of(i).add(item, 1)
	if i < tools.hands.size():
		tools.hands[i].gained[item] = tools.clock
	Sfx.play(game, "slam", -12.0, 1.4)
	Sfx.play(game, "pickup", -9.0, 0.9)
	var screen = _screen()
	if screen != null:
		for j in players.size():
			if screen.is_open(j) and int(screen.views[j].chest) == k:
				screen.close(j)
	return true


## What was in a chest falls on the floor: its coins go straight to the purse of player j, who took it up; everything
## else lies there for anybody to pick up (version 120: one drop a stack).
func _spill(j: int, item: String, n: int, at: Vector2) -> void:
	if n <= 0 or j < 0:
		return
	if item == "coins":
		if j < purses.size():
			give(j, "coins", n, at, 0.05)
		return
	drops.drop(item, n, at + Vector2(0, 10), false, at)


## Chest k is no longer on the land: unseen, walked through, no longer struck or used.
func _gone(k: int) -> void:
	var ch: Dictionary = chests[k]
	ch["gone"] = true
	(ch["sprite"] as Sprite2D).visible = false
	(ch["shape"] as CollisionShape2D).set_deferred("disabled", true)
	if nav != null:
		nav.unblock(ch["plan"]["tile"])
	under.queue_redraw()


## Player i puts a chest down in front of them (the bar's chest, tools.gd `use`). "" if it was put down; otherwise
## why not. It stands on the open tile the way they face, within the base's hills, clear of every other chest and
## thing.
func put_down(i: int, item := "chest") -> String:
	if i < 0 or i >= players.size() or not is_instance_valid(players[i]) or map == null:
		return "Nowhere to put it"
	var p = players[i]
	var tile := store_tile(i)
	var why := no_store(tile)
	if why != "":
		return why
	_store_at(tile, item == BIG)
	var foot: Vector2 = (chests[-1]["plan"]["foot"] as Vector2) * UNIT
	var wait := PutMove.seen_after(p)
	Settle.down(chests[-1]["sprite"], [foot + Vector2(-11, 0), foot + Vector2(11, 0)], tools, "thud", 1.0 if wait <= 0.0 else 0.5, wait,
		PutMove.toward(p, foot), under.queue_redraw)
	return ""


## Where player i would put a chest down: the tile beside them that they aim at, as everything they build (version 172;
## without base building, the one they face).
func store_tile(i: int) -> Vector2i:
	var p = players[i]
	if game != null and "homes" in game and game.homes != null:
		return game.homes.aim_tile(i)
	var dir: Vector2 = p.face_dir if p.face_dir.length() > 0.1 else Vector2.DOWN
	dir = Vector2(signf(dir.x), 0) if absf(dir.x) > absf(dir.y) else Vector2(0, signf(dir.y))
	return Vector2i(floori(p.global_position.x / TILE), floori(p.global_position.y / TILE)) + Vector2i(dir)


## Why a chest cannot be put down on this tile ("" if it can).
func no_store(tile: Vector2i) -> String:
	if Vector2(tile - map.mouth).length() > float(STORE_REACH) and not map.laid.has(LandMap.key(tile.x, tile.y)):
		return "Only at your base"            # (its hills, or any floor somebody has laid: base building)
	if game != null and "homes" in game and game.homes != null and game.homes._under_torch(tile):
		return "A torch hangs here"
	return _room_for(tile)


## An empty chest for storage stands on this tile now.
func _store_at(tile: Vector2i, big := false) -> void:
	_stand({"id": next_store, "tile": tile, "foot": Vector2(tile.x * LandMap.TILE_PX + 8, tile.y * LandMap.TILE_PX + 13), "store": true, "big": big, "items": [], "coins": 0, "memory": 0})
	next_store += 1
	if game != null and "farm" in game and game.farm != null:
		game.farm.built_on([tile])
	if drops != null:
		drops.move_off([tile])


## Puts a chest down on the nearest free tile to the cave's mouth with these stacks in it ([item, how many]). How many
## of them it took (0: no tile there is free).
func store_by_cave(stacks: Array) -> int:
	var spot := LandMap.NOWHERE
	for r in range(3, 13):
		for dy in range(1, r + 1):
			for dx in range(-r, r + 1):
				var tile := map.mouth + Vector2i(dx, dy)
				if spot == LandMap.NOWHERE and maxi(absi(dx), dy) == r and _room_for(tile) == "":
					spot = tile
	if spot == LandMap.NOWHERE:
		return 0
	_store_at(spot)
	var took := stacks.slice(0, STORE_COLS * STORE_ROWS)
	chests[-1]["slots"] = took.duplicate(true)
	return took.size()


## Why a chest cannot stand on this tile ("" if it can): open ground, no water, not the cave's door, no other chest or
## thing within a tile, nothing somebody built (a floor is fine).
func _room_for(tile: Vector2i) -> String:
	if not map.walkable(tile.x, tile.y) or map.kind(tile.x, tile.y) == LandMap.WATER or map.is_rock(tile.x, tile.y):
		return "No room here"
	if absi(tile.x - map.mouth.x) <= 1 and tile.y - map.mouth.y <= 2 and tile.y >= map.mouth.y:
		return "Not by the door"
	if game != null and "homes" in game and game.homes != null and game.homes.stands(tile):
		return "Something is here"
	if game != null and "farm" in game and game.farm != null and game.farm.grows(tile):
		return "Something grows here"
	for ch in chests:
		if bool(ch["gone"]) or bool(ch["veiled"]):
			continue
		var t: Vector2i = ch["plan"]["tile"]
		if absi(t.x - tile.x) <= 1 and absi(t.y - tile.y) <= 1:
			return "Too near a chest"
	var foot := Vector2(tile.x * LandMap.TILE_PX + 8, tile.y * LandMap.TILE_PX + 13)
	var span := LandMap.CHUNK * LandMap.TILE_PX
	var cx := floori(foot.x / span)
	var cy := floori(foot.y / span)
	for j in range(-1, 2):
		for k in range(-1, 2):
			for o in map.things_in(cx + k, cy + j):
				var info: Dictionary = Painter.thing_info(str(o["n"]))
				if not info.has("solid"):
					continue
				# Its picture and the chest's (18 by 20, its foot at the middle of its bottom) a few pixels apart.
				var rect: Array = info.get("rect", [0, 0, 16, 16])
				var tf: Array = info.get("foot", [float(rect[2]) * 0.5, float(rect[3])])
				var at := Vector2(float(o["x"]), float(o["y"]))
				var left := at.x - float(tf[0])
				var top := at.y - float(tf[1])
				if foot.x + 9.0 + 3.0 > left and foot.x - 9.0 - 3.0 < left + float(rect[2]) and foot.y + 3.0 > top and foot.y - 20.0 - 3.0 < top + float(rect[3]):
					return "No room here"
	return ""


## Player i puts what is in slot n of their inventory into chest k (storage only): as much of the stack as fits. How
## many went in.
func put_in(k: int, i: int, n: int) -> int:
	if not is_store(k) or bool(chests[k]["gone"]) or tools == null:
		return 0
	var bag: Bag = tools.bag_of(i)
	if n < 0 or n >= bag.slots.size():
		return 0
	var went := _lay_in(k, str(bag.slots[n][0]), int(bag.slots[n][1]))
	if went > 0:
		bag.slots[n][1] = int(bag.slots[n][1]) - went
		if int(bag.slots[n][1]) <= 0:
			bag.slots.remove_at(n)
	return went


## The same out of their seed bag (version 182), which has no slots: a stack of that kind, or what there is of it.
func put_seeds_in(k: int, i: int, id: String) -> int:
	if not is_store(k) or bool(chests[k]["gone"]) or tools == null:
		return 0
	var bag: Bag = tools.bag_of(i)
	var went := _lay_in(k, id, mini(bag.count(id), Bag.stack_of(id)))
	bag.take(id, went)
	return went


## Up to `many` of a thing go into chest k's slots. How many did.
func _lay_in(k: int, id: String, many: int) -> int:
	var slots: Array = chests[k]["slots"]
	var stack := Bag.stack_of(id)
	var cap := grid_of(k).x * grid_of(k).y
	var left := many
	for s in slots:
		if left <= 0:
			break
		if str(s[0]) == id and int(s[1]) < stack:
			var more := mini(stack - int(s[1]), left)
			s[1] = int(s[1]) + more
			left -= more
	while left > 0 and slots.size() < cap:
		var more := mini(stack, left)
		slots.append([id, more])
		left -= more
	return many - left


## The land's chests taken up, for the world save: their ids, in order.
func mined_ids() -> Array:
	var ids: Array = mined.keys()
	ids.sort()
	return ids


## And back: those chests are gone. (After set_opened and set_left.)
func set_mined(d) -> void:
	if not (d is Array):
		return
	for v in d:
		if not (v is int or v is float):
			continue
		var k := chest_of(int(v))
		if k < 0 or is_store(k):
			continue
		mined[int(v)] = true
		chests[k]["left"] = []
		_gone(k)


## The chests put down at the base, for the world save: [{x, y (its tile), slots}].
func stores_data() -> Array:
	var out: Array = []
	for ch in chests:
		if bool(ch["store"]) and not bool(ch["gone"]):
			var t: Vector2i = ch["plan"]["tile"]
			out.append({"x": t.x, "y": t.y, "slots": (ch["slots"] as Array).duplicate(true)}.merged({"big": true} if bool(ch["plan"]["big"]) else {}))
	return out


## And back: each stands where it was put down again, with everything that was in it (Bag.saved; coins never lie there).
func set_stores(d) -> void:
	if not (d is Array):
		return
	for e in d:
		if not (e is Dictionary) or not (e.get("x") is int or e.get("x") is float) or not (e.get("y") is int or e.get("y") is float):
			continue
		var tile := Vector2i(int(e["x"]), int(e["y"]))
		_store_at(tile, e.get("big") == true)
		var most := grid_of(chests.size() - 1)
		var slots: Array = []
		if e.get("slots") is Array:
			for row in e["slots"]:
				var slot := Bag.saved(row)
				if not slot.is_empty() and slot[0] != "coins" and slots.size() < most.x * most.y:
					slots.append([slot[0], mini(slot[1], Bag.stack_of(slot[0]))])
		chests[chests.size() - 1]["slots"] = slots


# --- Looks only ---------------------------------------------------------------------------

func _process(delta: float) -> void:
	for k in chests.size():
		var ch: Dictionary = chests[k]
		var s: Sprite2D = ch["sprite"]
		# Struck by a pickaxe: it jolts for a moment (version 97).
		var jolt := clock - float(ch["shook"])
		if s.has_node("Feet"):
			# (one just put down drops onto its spot, settle.gd: the earth is against it once it stands)
			(s.get_node("Feet") as Sprite2D).visible = s.self_modulate.a > 0.0 and absf(s.offset.y - (SORT_BIAS / _chest_px() - float(_chest_book().get("foot", [9, 20])[1]))) < 0.5
		s.offset.x = -(float(s.texture.get_width() / 2) if ch["plan"].get("big") == true else float(_chest_book().get("foot", [9, 20])[0])) + (roundf(sin(jolt * 60.0)) * UNIT / _chest_px() if jolt < 0.18 else 0.0)
		if bool(ch["store"]):
			if not bool(ch["plan"]["big"]):
				s.texture = _frame("chest", 0)      # (a chest put down: shut, whatever is in it)
			continue
		match int(ch["state"]):
			1:
				s.texture = _frame("chest", clampi(int(float(ch["t"]) * LID_FPS), 0, 4))
			2:
				# Its gold shows while it holds something for somebody.
				s.texture = _frame("chest", 4) if any_left(k) else _frame("chest_empty")
	for f in flies:
		var before: float = f["t"]
		f["t"] = before + delta
		if before < 0.0 and float(f["t"]) >= 0.0 and not bool(f["mote"]):
			Sounds.play(game, "coin", "click", -16.0, 1.2 + 0.1 * float(dice.randi() % 4))
		if float(f["t"]) >= HOP + float(f["wait"]) + FLY and int(f["i"]) < purses.size():
			(purses[int(f["i"])] as Purse).gained[str(f["item"])] = clock      # its number lights as it arrives
			if tools != null and int(f["i"]) < tools.hands.size():
				tools.hands[int(f["i"])].gained[str(f["item"])] = tools.clock
			var high := 0.12 * float(dice.randi() % 4)
			if bool(f["mote"]):
				Sfx.play(game, "click", -15.0, 2.3 + high)      # (a bit of Memory has no recording)
			else:
				Sounds.play(game, "coin", "click", -12.0, 1.7 + high)
	flies = flies.filter(func(f): return float(f["t"]) < HOP + float(f["wait"]) + FLY)
	over.queue_redraw()
	panel.queue_redraw()


## A soft shadow on the ground under every chest (the PixelLab chest's own, cast down and to the right: version 115).
func _draw_under(ci: Node2D) -> void:
	for ch in chests:
		if bool(ch["veiled"]) or bool(ch["gone"]) or (is_instance_valid(ch["sprite"]) and ch["sprite"].self_modulate.a <= 0.0):
			continue
		if new_sheet != null and new_chest.has("shadow"):
			var r: Array = new_chest["shadow"]
			var at: Array = new_chest["shadow_at"]
			var px := _chest_px()
			var more := 5.0 if ch["plan"].get("big") == true else 0.0
			ci.draw_texture_rect_region(new_sheet, Rect2((ch["plan"]["foot"] as Vector2) * UNIT + Vector2(float(at[0]) - more, float(at[1])) * px,
				Vector2(float(r[2]) + more * 2.0, float(r[3])) * px), Rect2(float(r[0]), float(r[1]), float(r[2]), float(r[3])))
			continue
		Art.draw_piece(ci, "shadow_m", 0, (ch["plan"]["foot"] as Vector2) * UNIT + Vector2(0, -3))


## The chest's numbers (foot, solid): the PixelLab chest's when it is there.
func _chest_book() -> Dictionary:
	return new_chest if new_sheet != null else book.get("chest", {})


## World units per pixel of the chest's picture.
func _chest_px() -> float:
	return Art.NEW_PX if new_sheet != null else UNIT


func _draw_over(ci: Node2D) -> void:
	# (What lies on the ground is drops.gd's since version 120.)
	for f in flies:
		if int(f["i"]) >= players.size() or not is_instance_valid(players[int(f["i"])]):
			continue
		var t: float = f["t"]
		if t < 0.0:
			continue
		# Out with a hop, a moment on the ground, then up in an arc to whoever it is for.
		var at: Vector2
		if t < HOP:
			var k := t / HOP
			at = (f["from"] as Vector2).lerp(f["spot"], k) + Vector2(0, -14.0 * sin(k * PI))
		elif t < HOP + float(f["wait"]):
			at = f["spot"]
		else:
			var k := clampf((t - HOP - float(f["wait"])) / FLY, 0.0, 1.0)
			var to: Vector2 = players[int(f["i"])].global_position + Vector2(0, -10)
			at = (f["spot"] as Vector2).lerp(to, k * k) + Vector2(0, -30.0 * sin(k * PI))
		if bool(f["mote"]):
			ItemArt.draw(ci, "memory_mote", ((at / UNIT).floor() - Vector2(3, 3)) * UNIT, UNIT, Color.WHITE, int(clock * 10.0))
		elif Accessories.has(f["item"]):
			_draw_accessory(ci, str(f["item"]), at)
		else:
			var name := "drop_" + str(f["item"])
			if not Rarity.fly(ci, str(f["item"]), at):
				ItemArt.draw(ci, name, ((at / UNIT).floor() - (ItemArt.size(name) * 0.5).floor()) * UNIT, UNIT)


## An accessory's own picture, its middle at `at` (world units): what comes out of a chest, and what lies waiting.
func _draw_accessory(ci: CanvasItem, id: String, at: Vector2) -> void:
	var tex := ItemArt.trinket(id) if Accessories.has(id) else ItemArt.icon(id)
	if tex != null:
		ci.draw_texture_rect(tex, Rect2(((at / UNIT).floor() - (tex.get_size() * 0.5).floor()) * UNIT, tex.get_size() * UNIT), false)


func _head(text: String, pos: Vector2, col: Color, width := -1.0, align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	panel.draw_string(Art.font("Silkscreen-Regular"), pos, text.to_upper(), align, width, 8, col)


func _head_width(text: String) -> float:
	return ceilf(Art.font("Silkscreen-Regular").get_string_size(text.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x)


## Where player i's purse is drawn: beside their health bar, on its inner side.
func purse_rect(i: int) -> Rect2:
	var purse: Purse = purses[i]
	var held := pieces_of(i)
	var lead := 26.0 if players.size() > 1 else 0.0
	var w := 15.0 + _head_width(str(purse.coins)) + 2.0
	if Hud.fresh(players.size()):
		# The new look (version 92): the coins are on the health plate. Since version 135 (the menus kit's HUD) on the
		# row under the health bar and its meter, after the level: "LEVEL 4  (coin) 24".
		var lv = game.levels if game != null and "levels" in game else null
		var x := MARGIN + Hud.NUMBER_X - 2.0
		if lv != null:
			x = roundf(float(lv.level_end()) + 9.0)
		return Rect2(x, 30.0 + Hud.row_drop(players[i]), w - 1.0, 12.0)
	if not held.is_empty():
		w += 5.0 + KEPT_W * float(held.size())
	var x := MARGIN + lead + HP_BAR + 10.0
	if i % 2 == 1:
		x = SIZE.x - MARGIN - lead - HP_BAR - 10.0 - w
	return Rect2(x, 7.0, w, 16.0)


const KEPT_W := 21.0               # a piece's picture and the dot after it

## The new look: the small plate right of the health plate where the Warhorn's pieces that are held stand (no
## size while none is held).
func kept_rect(i: int) -> Rect2:
	var n: int = pieces_of(i).size()
	return Rect2(MARGIN - 5.0 + Hud.PLATE_W + 3.0, 3.0, (KEPT_W * float(n) + 6.0) if n > 0 else 0.0, 22.0)


## On the screen, beside each health bar: the coins, and the Warhorn's pieces that are held. (The Memory carried is
## the bar under the health bar: levels.gd draws it.)
func _draw_hud() -> void:
	for i in purses.size():
		if i >= players.size() or not is_instance_valid(players[i]) or (Hud.fresh(players.size()) and i != Hud.lead()):
			continue
		var purse: Purse = purses[i]
		var r := purse_rect(i)
		var lit_c := clampf(1.0 - (clock - float(purse.gained.get("coins", -9.0))) / 0.7, 0.0, 1.0)
		if Hud.fresh(players.size()):
			# On the health plate (hud.gd draws it). The Warhorn's pieces that are held stand on a small plate of
			# their own, right of it.
			var fade := Hud.top_fade()
			ItemArt.draw(panel, "hud_coin", r.position, 1.0, Color(1, 1, 1, fade))
			Plain.text(panel, r.position + Vector2(13, 0.5), str(purse.coins), "text", Color(Plain.CREAM.lerp(AMBER, lit_c), fade))
			var kept_at := kept_rect(i)
			var screen = _screen()
			if kept_at.size.x > 0.0 and not (screen != null and screen.is_open(i)):      # (the bag shows them then)
				if not Art.draw_nine(panel, "swing/ui/well.png", kept_at, 3):
					panel.draw_rect(kept_at, Color("#0f0b18"))
				ItemArt.draw_boss_edge(panel, kept_at)      # (version 97: they are boss things)
				var kx := kept_at.position.x + 3.0
				var held := pieces_of(i)
				for name in KEPT:
					if name in held:
						var fresh_in := clampf(1.0 - (clock - float(purse.gained.get(name, -9.0))) / 1.2, 0.0, 1.0)
						ItemArt.draw_small(panel, str(name), Rect2(kx, kept_at.position.y + 1.0 - roundf(2.0 * fresh_in), 20, 20))
						kx += KEPT_W
			continue
		panel.draw_rect(Rect2(r.position - Vector2(4, 3), r.size + Vector2(8, 6)), Art.shade(SHADE))
		ItemArt.draw(panel, "hud_coin", r.position + Vector2(0, 2))
		_head(str(purse.coins), r.position + Vector2(15, 12), INK.lerp(AMBER, lit_c))
		var held := pieces_of(i)
		var x := r.end.x - KEPT_W * float(held.size())
		for name in KEPT:
			if name in held:
				var fresh := clampf(1.0 - (clock - float(purse.gained.get(name, -9.0))) / 1.2, 0.0, 1.0)
				ItemArt.draw_small(panel, str(name), Rect2(x, r.position.y - 2.0 - roundf(2.0 * fresh), 20, 20))
				x += KEPT_W
	# (Not behind the open satchel or a chest, where it stuck out on both sides of the bag: version 166. The clock
	# stands still meanwhile, so the line is there once the screen is shut.)
	if clock < said_until and not Hud.belt_up:
		var w := _head_width(said) + 12.0
		var a := clampf((said_until - clock) / 0.4, 0.0, 1.0)
		panel.draw_rect(Rect2(floorf((SIZE.x - w) * 0.5), said_y, w, 14), Color(SHADE.r, SHADE.g, SHADE.b, SHADE.a * a))
		_head(said, Vector2(0, said_y + 10.0), Color(AMBER.r, AMBER.g, AMBER.b, a), SIZE.x, HORIZONTAL_ALIGNMENT_CENTER)
