extends RefCounted
## A character's inventory: everything they carry that is not a counter, a tool or a weapon part.
##
## Darren, 23 November 2026: "I want to be able to put accessories in normal inventory with everything else ...
## also want to add craftable backpacks so players can carry more later on". So this is ONE inventory (it was a
## materials bag until version 47): ore, bars, wood and stone lie in it in stacks, and an accessory lies in it too,
## one to a slot whatever its shape. An accessory does nothing in here: it works only in the Accessory Satchel
## (gear.gd). Coins, Memory and tools are not carried here. Blank rune stones are (version 55): they can be handed to
## a teammate at the forge, so they are things, not counters. The Warhorn's three pieces are since version 97 (fix
## list item 11: "horn pieces go into the inventory as items with a special outline that marks boss items"): BOSS
## things, one to a slot, drawn with a double gold edge (ItemArt.draw_boss_edge), never lost (loot.gd puts one past
## the last slot when the inventory is full). A chest taken up with the pickaxe is carried here too (version 97).
##
## The numbers are Claude's until Darren sets them (the Game Bible, "Inventory, accessories and backpacks"): 24
## slots in four rows of six, 99 to a stack, and a backpack adds rows: the Hide Pack one (30 slots), the next two
## (36), and a later one four (48). It belongs to the character, and is part of the character save.
##
## It keeps itself in order: things lie in the slots one after another, in the order they came, and a slot that
## empties closes up. Nothing in it is ever thrown away by the game: if it is made smaller (a backpack taken off in
## the lab) what was in it stays, and nothing new goes in until there is room.
##
## Nothing in here is random, and it knows nothing about the screen.

const Accessories := preload("res://scripts/highlands/accessories.gd")
const Armour := preload("res://scripts/highlands/armour.gd")

const COLS := 6
const SLOTS := 24                 # with no backpack: four rows
const STACK := 99
const MOST := 96                  # what a save may hold at the very most (whatever was in it is kept)
## The backpacks, least first: what each is called and how many rows it adds.
const PACKS := [
	{"name": "No backpack", "rows": 0},
	{"name": "Hide Pack", "rows": 1},
	{"name": "Leather Pack", "rows": 2},
	{"name": "Large Pack", "rows": 4},
]

## What can be carried in stacks so far, in the order the screen lists it.
const ORDER := ["stone", "wood", "tin_ore", "copper_ore", "tin_bar", "copper_bar", "bronze_bar", "heather", "harebell", "yarrow", "thrift", "tormentil", "scabious",
	"eyebright", "hide_small", "hide_large", "gut", "goat_horn", "feather", "goat_rug", "passive_blank", "active_blank", "meat", "bone", "shovel", "granite", "bottle", "hound_fang", "wanderer_boots", "feathered_boots",
	"water_bottle", "hare_foot", "moor_moss", "thistle", "toadstool", "bog_cotton", "bracken", "reeds", "blank_stone"]
const NAMES := {"stone": "Stone", "wood": "Wood", "tin_ore": "Tin ore", "copper_ore": "Copper ore", "tin_bar": "Tin bar", "copper_bar": "Copper bar", "bronze_bar": "Bronze bar",
	"passive_blank": "Passive blank stone", "active_blank": "Active blank stone", "blank_stone": "Blank stone", "potion": "Healing potion",
	"heather": "Heather", "harebell": "Harebell", "yarrow": "Yarrow", "thrift": "Thrift", "tormentil": "Tormentil", "scabious": "Devil's-bit scabious", "eyebright": "Eyebright",
	"hide_small": "Small hide", "hide_large": "Large hide", "gut": "Gut", "goat_horn": "Goat horn", "feather": "Ptarmigan feather", "goat_rug": "Goat-hide rug",
	"horn_body": "Warhorn body", "horn_bell": "Warhorn bell", "horn_mouthpiece": "Warhorn mouthpiece", "chest": "Chest",
	"twice_thread": "Twice thread", "cellar_key": "Cellar key", "keeper_journal": "Keeper's journal", "keepers_tongs": "Keepers' tongs", "forge_spark": "Forge Spark", "meat": "Raw meat", "bone": "Bone", "shovel": "Shovel",
	"page_gorge": "Page from the gorge", "page_fault": "Page from the Fault", "page_body": "Keeper's last page",
	# Base building's pieces (build_pieces.gd): made at the workbench, placed from the bar.
	"wall_wood": "Wooden wall", "wall_stone": "Stone wall", "floor_plank": "Plank floor", "floor_stone": "Stone floor", "door_wood": "Wooden door",
	"wall_torch": "Wall torch", "tin_lantern": "Tin lantern", "table": "Table", "chair": "Chair", "bed": "Bed", "bedroll": "Hare-hide bedroll",
	"workbench": "Workbench", "smelter": "Smelter", "anvil": "Anvil",
	# Getting around: granite, and what Pip sells besides.
	"granite": "Crushed granite", "bottle": "Empty bottle", "hound_fang": "Hound fang", "wanderer_boots": "Wanderer's Boots", "feathered_boots": "Feathered Boots",
	"cache_map": "Buried-cache map",
	# The moor's small plants (wild_plants.gd): for later.
	"thistle": "Thistle", "toadstool": "Toadstool", "bog_cotton": "Bog cotton", "bracken": "Bracken", "reeds": "Reeds",
	# Potions (brews.gd).
	"water_bottle": "Bottle of water", "hare_foot": "Hare's foot", "moor_moss": "Moor moss", "brewing_stand": "Brewing stand", "well": "Well",
	"swiftfoot": "Swiftfoot potion", "ironhide": "Ironhide potion", "mending": "Mending potion", "night_eye": "Night-eye potion"}
const TEXTS := {"stone": "For stone walls and floors, and stations.", "wood": "For building, tools and grips. The smelter burns it.",
	"tin_ore": "Smelt it into tin bars.", "copper_ore": "Smelt it into copper bars.",
	"tin_bar": "For tin armour, tools and weapon parts.", "copper_bar": "For copper armour, tools and weapon parts, and mending waystones.",
	# Version 97: the smelter mixes it once Pip's bronze blueprint is bought (stations.gd).
	"bronze_bar": "For bronze armour, tools and weapon parts.",
	"passive_blank": "At the forge: infuse it into a passive rune, break it down for Memory, or hand it over.",
	# Version 124 (Darren, 14 December): the hoard's one stone is carried to the forge and handed in for everybody.
	"active_blank": "Hand it in at the forge: every player may then choose a new active rune for their weapon.",
	# Version 172 (point 43): the one stone. Darren: "handing a blank stone should give everyone an ability".
	"blank_stone": "Hand it in at the forge: everyone here may choose a new rune, active or passive.",
	"potion": "Gives back some of your health.",
	# Gathered by hand with the work button (version 84). Darren: "add that to gatherables note for potions later".
	"heather": "For every potion, beds, and Pip's goat-hide rug.",
	"harebell": "Nothing is made with it yet.", "yarrow": "Nothing is made with it yet.",
	"thrift": "Nothing is made with it yet.", "tormentil": "Nothing is made with it yet.",
	"scabious": "Nothing is made with it yet.", "eyebright": "Nothing is made with it yet.",
	"thistle": "Nothing is made with it yet.",
	"toadstool": "Nothing is made with it yet.",
	"bog_cotton": "Nothing is made with it yet.",
	"bracken": "Nothing is made with it yet.",
	"reeds": "Nothing is made with them yet.",
	# What the wildlife leaves (version 85).
	"hide_small": "Pip sews the Hide Pack from them.",
	"hide_large": "For Pip's Hide Satchel and goat-hide rug, and light bronze armour.",
	"gut": "For the Gut String, and Pip's packs.",
	"goat_horn": "For heavy bronze armour, and mending the far waystones.",
	# Version 137: what Pip wants for teaching bronze (the Bible's, 30 November). A piece to lay on a floor since his room.
	"goat_rug": "Give it to Pip, or lay it in his room: he teaches bronze for it.",
	"feather": "For arrows, and the Night-eye potion.",
	# Version 97: the Warhorn's pieces (boss things) and a chest taken up with the pickaxe.
	"horn_body": "One of the Rusted Warhorn's three pieces. The forge joins them.",
	"horn_bell": "One of the Rusted Warhorn's three pieces. The forge joins them.",
	"horn_mouthpiece": "One of the Rusted Warhorn's three pieces. The forge joins them.",
	"chest": "Holds things. Stands at your base or on a floor you laid.",
	# Version 124: Rattlecrown's gold rings, picked up where they fell (a boss thing).
	"twice_thread": "Rattlecrown's rings. Hand them in at the forge, and everyone can thread Twice.",
	"cellar_key": "An old iron key from the Quarry foreman's hook, a watchtower stamped on its bow. A cellar door somewhere wants it.",
	"keepers_tongs": "Heavy old tongs, black with soot, a keeper's mark on the rivet. The old smith at your cave would want these.",
	"keeper_journal": "An old journal from the lectern in the ruined Watchpost. The old smith at your cave might know the hand it is written in.",
	# The keepers' pages (pages.gd): the words written on them. {way}: PAGE_WAY.
	"page_gorge": "We rang the bells three nights so that nobody would hear the hammers. By the third morning the forge was asleep. The threads went out by different roads.",
	"page_fault": "If they ask who put it to sleep, tell them it was us. It is painted on a wall in Hollowoak Forest, robes and all. I am too old for that road. I will sit down in the rocks {way}.",
	"page_body": "It was the right thing. I have told myself so every night since. If you think us cruel, go and look at the wall in Hollowoak Forest before you light it again.",
	"forge_spark": "Hand it in at its own world's forge: everyone chooses a lasting boost.",     # (forge_sparks.gd)
	# The Hound Den (den.gd, nib.gd).
	"meat": "A hungry animal would follow you for it.",
	"bone": "A hungry animal would follow you for it.",
	"shovel": "Digs where Nib has scraped the ground open.",
	# Base building's pieces: each is put on the bar and built on the tile you aim at; the Builder's Tool takes it down.
	"wall_wood": "Goes on open ground or rock. R, RB or right mouse turns it.",
	"wall_stone": "Goes on open ground or rock. R, RB or right mouse turns it.",
	"floor_plank": "Changes only the look.",
	"floor_stone": "Changes only the look.",
	"door_wood": "Goes in a gap with wall or rock either side. Enemies cannot open it.",
	"wall_torch": "Hangs on a wall or rock. Lights a cave you dug.",
	"tin_lantern": "Lights the room.",
	"table": "Two tiles wide.", "chair": "",
	"bed": "Sleep here in a finished room (shut in, a door, a light, 6 by 6): full health and Rested.",
	"bedroll": "Sleep here in a finished room: full health and Rested for a while.",
	"workbench": "Makes building pieces, the Gut String and Pip's rug.",
	"smelter": "Smelts ore into bars. Burns a piece of wood each time.",
	"anvil": "Makes armour, tools and weapon parts from bars.",
	"granite": "For the Ironhide potion.",
	"bottle": "Fill it at water or a well. Every potion is brewed in one.",
	"hound_fang": "Mends the waystone near the hounds' den.",
	"wanderer_boots": "You walk 3% faster. Five feathers better them.",
	"feathered_boots": "You walk 5% faster.",
	"cache_map": "Pip marks where one lies buried, on everybody's map. Dig there with a shovel.",
	"water_bottle": "With heather and one thing more, brewed into a potion.",
	"hare_foot": "For the Swiftfoot potion.",
	"moor_moss": "For the Mending potion.",
	"brewing_stand": "Brews potions from water, heather and one thing more.",
	"well": "Two tiles wide. Fills your bottles, and never runs dry.",
	"swiftfoot": "You walk a little faster for a few minutes.",
	"ironhide": "Hits hurt a little less for a few minutes.",
	"mending": "Your health comes back slowly for a few minutes.",
	"night_eye": "For a few minutes you clear more of the map and see Forge Sparks from farther."}
## Things that are used up from the hotbar (version 70), not listed with the materials: what each is called is in
## NAMES. They stack to POTIONS (Claude's choice: few enough that each one matters). A chest (version 97) is used from
## the bar too, to put it down, and stacks as materials do.
const USED := ["potion", "swiftfoot", "ironhide", "mending", "night_eye"]
const POTIONS := 10
## Boss things (version 97): the Rusted Warhorn's pieces. One to a slot, with the double gold edge.
const BOSS := ["horn_body", "horn_bell", "horn_mouthpiece", "twice_thread", "cellar_key", "keeper_journal", "page_gorge", "page_fault", "page_body", "forge_spark", "keepers_tongs"]

## Until backpacks can be made (Pip sews the first from hides, and there are no hides yet), the lab says which one
## everybody carries: the larger of this and the character's own counts.
static var LAB_PACK := 0

## Which way from the cave the writer of the Fault's page went (pages.gd, from the land).
static var PAGE_WAY := "above the sea"

var pack := 0                # the backpack this character owns (which of PACKS)
var slots: Array = []        # [[item id, how many]], none empty
var seen := {}               # every thing that has ever been in it (which recipes a station shows: near_chests.gd)
var all_seen := false        # a character from before that was kept: every recipe shows


## Things that became another (version 172, point 43: the passive and the active blank stones are one Blank stone):
## wherever an old one is put in, read from a save or given, the new one is.
const RENAMED := {"passive_blank": "blank_stone", "active_blank": "blank_stone"}


## What a thing is now (itself, unless it is in RENAMED).
static func now(id: String) -> String:
	return str(RENAMED.get(id, id))


## What a thing is called.
static func name_of(id: String) -> String:
	if Armour.has(id):
		return Armour.name_of(id)
	return str(NAMES[id]) if NAMES.has(id) else Accessories.name_of(id)


## One line about it.
static func text_of(id: String) -> String:
	if Armour.has(id):
		return Armour.text_of(id)
	return str(TEXTS[id]).replace("{way}", PAGE_WAY) if TEXTS.has(id) else Accessories.text_of(id)


## How many of it lie in one slot: an accessory, a piece of armour and a boss thing have a slot to themselves.
static func stack_of(id: String) -> int:
	if id.begins_with("part:"):
		return 1                  # a weapon part (version 137: carried to the forge in the inventory)
	return 1 if Accessories.has(id) or Armour.has(id) or id in BOSS or id in ["wanderer_boots", "feathered_boots"] else (POTIONS if id in USED else STACK)


## Is it a boss thing (drawn with the double gold edge)?
static func is_boss(id) -> bool:
	return id is String and id in BOSS


## The backpack in use: the character's own, or the lab's if that is larger.
func pack_now() -> int:
	return clampi(maxi(pack, int(LAB_PACK)), 0, PACKS.size() - 1)


## How many slots there are.
func cap() -> int:
	return SLOTS + COLS * int(PACKS[pack_now()]["rows"])


## How many of one thing are in it, over all its stacks.
func count(id: String) -> int:
	var n := 0
	for s in slots:
		if s[0] == id:
			n += int(s[1])
	return n


## How many more of it would fit: the room left in its stacks, and every empty slot.
func room(id: String) -> int:
	var stack := stack_of(id)
	var n := maxi(cap() - slots.size(), 0) * stack
	for s in slots:
		if s[0] == id:
			n += maxi(stack - int(s[1]), 0)
	return n


## Has it ever been in here?
func has_held(id: String) -> bool:
	return all_seen or seen.has(id) or count(id) > 0


## What it has held, for the character save, and back (`d` null: a save from before this was kept).
func held() -> Array:
	for s in slots:
		seen[str(s[0])] = true
	return ["*"] if all_seen else seen.keys()


func set_held(d) -> void:
	all_seen = not (d is Array) or "*" in d
	seen = {}
	if d is Array:
		for id in d:
			seen[now(str(id))] = true      # (old blanks: the Blank stone, version 172)


## Puts up to n in. Returns how many went in (fewer than n when it is full).
func add(id: String, n: int) -> int:
	id = now(id)
	var left := n
	var stack := stack_of(id)
	if n > 0:
		seen[id] = true
	for s in slots:
		if left <= 0:
			break
		if s[0] == id and int(s[1]) < stack:
			var more := mini(stack - int(s[1]), left)
			s[1] = int(s[1]) + more
			left -= more
	while left > 0 and slots.size() < cap():
		var more := mini(stack, left)
		slots.append([id, more])
		left -= more
	return n - left


## Puts one in whether there is room or not: for something that must never be lost (an accessory coming back out
## of a satchel that has been made smaller). With no room it lies past the last slot until room is made.
func put_back(id: String) -> void:
	if add(id, 1) == 0:
		slots.append([id, 1])


## Takes n out, if there are that many. Returns false, and takes nothing, if there are not.
func take(id: String, n: int) -> bool:
	if n <= 0:
		return true
	if count(id) < n:
		return false
	var left := n
	for i in range(slots.size() - 1, -1, -1):
		if slots[i][0] != id:
			continue
		var less := mini(int(slots[i][1]), left)
		slots[i][1] = int(slots[i][1]) - less
		left -= less
		if int(slots[i][1]) == 0:
			slots.remove_at(i)
		if left == 0:
			break
	return true


## It as plain data, for the character save, and back. (A materials bag saved before version 47 is read as it is:
## its 20 stacks fit in the 24 slots.)
func data() -> Array:
	return slots.duplicate(true)


func set_data(d) -> void:
	slots = []
	if not (d is Array):
		return
	for s in d:
		if s is Array and s.size() == 2 and s[0] is String and (s[1] is int or s[1] is float) and int(s[1]) > 0 and slots.size() < MOST:
			slots.append([now(s[0]), mini(int(s[1]), stack_of(now(s[0])))])
