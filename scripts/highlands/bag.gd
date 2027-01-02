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
const FarmPlants := preload("res://scripts/highlands/farm_plants.gd")
const Traces := preload("res://scripts/highlands/traces.gd")      # (heather and potions touched by a plant: "heather=harebell")

const COLS := 6
const SLOTS := 24                 # with no backpack: four rows
const STACK := 99
const MOST := 96                  # what a save may hold at the very most (whatever was in it is kept)
const SEEDS_MOST := 999           # how many of one kind Pip's seed bag holds (version 182)
## The backpacks, least first: what each is called and how many rows it adds.
const PACKS := [
	{"name": "No backpack", "rows": 0},
	{"name": "Hide Pack", "rows": 1},
	{"name": "Leather Pack", "rows": 2},
	{"name": "Large Pack", "rows": 4},
]

## What can be carried in stacks so far, in the order the screen lists it.
const ORDER := ["stone", "wood", "tin_ore", "copper_ore", "tin_bar", "copper_bar", "bronze_bar", "iron_bar", "steel_bar", "heather", "harebell", "yarrow", "thrift", "tormentil", "scabious",
	"eyebright", "hide_small", "hide_large", "gut", "goat_horn", "feather", "goat_rug", "passive_blank", "active_blank", "meat", "bone", "shovel", "granite", "bottle", "hound_fang", "wanderer_boots", "feathered_boots",
	"water_bottle", "hare_foot", "moor_moss", "thistle", "toadstool", "bog_cotton", "bracken", "reeds", "blank_stone",
	"iron_ore", "coal", "oak_wood", "wood_sorrel", "fiddlehead", "bog_myrtle", "sloe", "foxglove", "coltsfoot", "herb_satchel", "mossweave_boots",
	"iron_hoe", "watering_can"] + FarmPlants.SEEDS
const NAMES := {"stone": "Stone", "wood": "Wood", "tin_ore": "Tin ore", "copper_ore": "Copper ore", "tin_bar": "Tin bar", "copper_bar": "Copper bar", "bronze_bar": "Bronze bar", "iron_bar": "Iron bar", "steel_bar": "Steel bar",
	"passive_blank": "Passive blank stone", "active_blank": "Active blank stone", "blank_stone": "Blank stone", "potion": "Healing potion",
	"heather": "Heather", "harebell": "Harebell", "yarrow": "Yarrow", "thrift": "Thrift", "tormentil": "Tormentil", "scabious": "Devil's-bit scabious", "eyebright": "Eyebright",
	"hide_small": "Small hide", "hide_large": "Large hide", "gut": "Gut", "goat_horn": "Goat horn", "feather": "Ptarmigan feather", "goat_rug": "Goat-hide rug",
	"horn_body": "Warhorn body", "horn_bell": "Warhorn bell", "horn_mouthpiece": "Warhorn mouthpiece", "chest": "Chest",
	"twice_thread": "Twice thread", "cellar_key": "Cellar key", "keeper_journal": "Keeper's journal", "keepers_tongs": "Keepers' tongs", "forge_spark": "Forge Spark", "meat": "Raw meat", "bone": "Bone", "shovel": "Shovel",
	"page_gorge": "Page from the gorge", "page_fault": "Page from the Fault", "page_body": "Keeper's last page",
	# Base building's pieces (build_pieces.gd): made at the workbench, placed from the bar.
	"wall_wood": "Wooden wall", "wall_stone": "Stone wall", "floor_plank": "Plank floor", "floor_stone": "Stone floor", "door_wood": "Wooden door",
	"wall_torch": "Torch", "tin_lantern": "Tin lantern", "table": "Table", "chair": "Chair", "bed": "Bed", "bedroll": "Hare-hide bedroll",
	"workbench": "Workbench", "smelter": "Smelter", "anvil": "Anvil", "workbench_2": "Hollowoak workbench", "smelter_2": "Hollowoak smelter", "anvil_2": "Hollowoak anvil",
	"brewing_stand_2": "Hollowoak brewing stand", "wall_oak": "Oak wall", "door_oak": "Oak door", "fence_oak": "Oak fence", "gate_oak": "Oak gate", "chest_oak": "Big oak chest",
	# Getting around: granite, and what Pip sells besides.
	"granite": "Crushed granite", "bottle": "Empty bottle", "hound_fang": "Hound fang", "wanderer_boots": "Wanderer's Boots", "feathered_boots": "Feathered Boots",
	"cache_map": "Buried-cache map",
	# The moor's small plants (wild_plants.gd): for later.
	"thistle": "Thistle", "toadstool": "Toadstool", "bog_cotton": "Bog cotton", "bracken": "Bracken", "reeds": "Reeds",
	# Hollowoak Forest's (forest_ores.gd, forest_trees.gd, forest_plants.gd).
	"iron_ore": "Iron ore", "coal": "Coal", "oak_wood": "Oak wood", "wood_sorrel": "Wood sorrel", "fiddlehead": "Fiddleheads", "bog_myrtle": "Bog myrtle", "sloe": "Sloes",
	"foxglove": "Foxglove", "coltsfoot": "Coltsfoot",
	# Potions (brews.gd).
	"water_bottle": "Bottle of water", "hare_foot": "Hare's foot", "moor_moss": "Moor moss", "brewing_stand": "Brewing stand", "well": "Well",
	"swiftfoot": "Swiftfoot potion", "ironhide": "Ironhide potion", "mending": "Mending potion", "night_eye": "Night-eye potion",
	# The herbalist's (scripts/forest/herbalist.gd).
	"herb_satchel": "Herbalist's satchel", "poison_cure": "Poison cure",
	"mossweave_boots": "Mossweave Boots",
	# The wee farm's (farm.gd; the seeds' and saplings' names are farm_plants.gd's).
	"iron_hoe": "Iron hoe", "watering_can": "Watering can", "seed_bag": "Seed bag"}
## (30 December, Darren: "Items don't need to say anything when u pick them up unless it's quest like item ... Obviously
## they have a tiny description in inventory like. Heather 'plant grown, in the moor'"; "I want the player to have to use
## the wiki like terraria". A plain thing says in a few words what it IS, never what it is for. Quest things, rules nobody
## could guess, what a potion does, and numbers keep their words.)
const TEXTS := {"stone": "Loose rock from digging.", "wood": "Timber from a felled tree.",
	"tin_ore": "Pale ore out of the rock.", "copper_ore": "Orange ore out of the rock.",
	"tin_bar": "A bar of smelted tin.", "copper_bar": "A bar of smelted copper.",
	# Version 97: the smelter mixes it once Pip's bronze blueprint is bought (stations.gd).
	"bronze_bar": "Copper and tin, smelted together.",
	"iron_bar": "A bar of smelted iron.", "steel_bar": "Iron and coal, smelted together.",
	"passive_blank": "At the forge: infuse it into a passive rune, break it down for Memory, or hand it over.",
	# Version 124 (Darren, 14 December): the hoard's one stone is carried to the forge and handed in for everybody.
	"active_blank": "Hand it in at the forge: every player may then choose a new active rune for their weapon.",
	# Version 172 (point 43): the one stone. Darren: "handing a blank stone should give everyone an ability".
	"blank_stone": "Hand it in at the forge: everyone here may choose a new rune, active or passive.",
	"potion": "Gives back some of your health.",
	# Gathered by hand with the work button (version 84). Darren: "add that to gatherables note for potions later".
	"heather": "A plant grown on the moor.",
	"harebell": "A wild flower of the moor.", "yarrow": "A wild flower of the moor.",
	"thrift": "A wild flower of the moor.", "tormentil": "A wild flower of the moor.",
	"scabious": "A wild flower of the moor.", "eyebright": "A wild flower of the moor.",
	"thistle": "A spiny head off the open moor.",
	"toadstool": "Brown caps from the open moor.",
	"bog_cotton": "White tufts from the water's edge.",
	"bracken": "Rust-tipped fronds, pulled up by the root.",
	"reeds": "Cut at the water's edge.",
	"iron_ore": "Ore from the iron hills.", "coal": "A black stone that burns.", "oak_wood": "Hard wood from Hollowoak Forest.",
	"wood_sorrel": "A small white flower of the old woods.", "fiddlehead": "Young ferns, still curled up.", "bog_myrtle": "A sweet-smelling shrub of the bog.",
	"sloe": "Dark, sour berries off the thorns.", "foxglove": "Tall purple bells. A strong medicine.", "coltsfoot": "A yellow flower of stony ground.",
	# What the wildlife leaves (version 85).
	"hide_small": "A rock hare's hide.",
	"hide_large": "A mountain goat's hide.",
	"gut": "From a rock hare.",
	"goat_horn": "A mountain goat's horn.",
	# Version 137: what Pip wants for teaching bronze (the Bible's, 30 November). A piece to lay on a floor since his room.
	"goat_rug": "Give it to Pip, or lay it in his room: he teaches bronze for it.",
	"feather": "A ptarmigan's feather.",
	# Version 97: the Warhorn's pieces (boss things) and a chest taken up with the pickaxe.
	"horn_body": "One of the Rusted Warhorn's three pieces. The forge joins them.",
	"horn_bell": "One of the Rusted Warhorn's three pieces. The forge joins them.",
	"horn_mouthpiece": "One of the Rusted Warhorn's three pieces. The forge joins them.",
	"chest": "A wooden chest.",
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
	"wall_wood": "R, RB or right mouse turns it.",
	"wall_stone": "R, RB or right mouse turns it.",
	"floor_plank": "Planks for a floor.",
	"floor_stone": "Flagstones for a floor.",
	"door_wood": "Enemies cannot open it.",
	"wall_torch": "A torch. Any tool takes it back up.",
	"tin_lantern": "A small tin lantern. Any tool takes it back up.",
	"table": "A plain wooden table.", "chair": "A plain wooden chair.",
	"bed": "Sleep in a finished room (shut in, a door, a light, 6 by 6): full health and Rested.",
	"bedroll": "Sleep in a finished room: full health and Rested for a while.",
	"workbench": "A sturdy bench to work at.",
	"smelter": "A small stone furnace.",
	"anvil": "A smith's anvil.",
	"granite": "Hard grey stone.",
	"bottle": "An empty glass bottle.",
	"hound_fang": "A cliff hound's fang.",
	"wanderer_boots": "You walk 3% faster. Five feathers better them.",
	"feathered_boots": "You walk 5% faster.",
	"mossweave_boots": "Bog and thorns do half as much to you.",
	"iron_hoe": "An iron hoe on an oak handle.",
	"watering_can": "An iron can with a long spout.",
	"seed_bag": "Green canvas, for seeds and saplings.",
	"cache_map": "Pip marks where one lies buried, on everybody's map. Dig there with a shovel.",
	"water_bottle": "A bottle of fresh water.",
	"hare_foot": "A rock hare's foot.",
	"moor_moss": "Damp moss from the moor.",
	"brewing_stand": "A stand for brewing potions.",
	"workbench_2": "A bench of oak and iron.", "smelter_2": "A smelter bound in iron.", "anvil_2": "An anvil with a quenching tub.", "brewing_stand_2": "A stand with an iron rack.",
	"wall_oak": "Oak bound in iron.", "door_oak": "Enemies cannot open it.", "fence_oak": "Joins the fence beside it.", "gate_oak": "Opens and shuts.",
	"chest_oak": "Holds 35 stacks.",
	"well": "A stone well.",
	"swiftfoot": "You walk a little faster for a few minutes.",
	"ironhide": "Hits hurt a little less for a few minutes.",
	"mending": "Your health comes back slowly for a few minutes.",
	"night_eye": "For a few minutes you clear more of the map and see Forge Sparks from farther.",
	"herb_satchel": "Full of forest plants. The herbalist in Hollowoak Forest wants it back.",
	"poison_cure": "Stops poison at once, and keeps it off for a minute."}
## Things that are used up from the hotbar (version 70), not listed with the materials: what each is called is in
## NAMES. They stack to POTIONS (Claude's choice: few enough that each one matters). A chest (version 97) is used from
## the bar too, to put it down, and stacks as materials do.
const USED := ["potion", "swiftfoot", "ironhide", "mending", "night_eye", "poison_cure"]
const POTIONS := 10
## Boss things (version 97): the Rusted Warhorn's pieces. One to a slot, with the double gold edge.
const BOSS := ["horn_body", "horn_bell", "horn_mouthpiece", "twice_thread", "cellar_key", "keeper_journal", "page_gorge", "page_fault", "page_body", "forge_spark", "keepers_tongs", "herb_satchel"]

## Until backpacks can be made (Pip sews the first from hides, and there are no hides yet), the lab says which one
## everybody carries: the larger of this and the character's own counts.
static var LAB_PACK := 0

## Which way from the cave the writer of the Fault's page went (pages.gd, from the land).
static var PAGE_WAY := "above the sea"

var pack := 0                # the backpack this character owns (which of PACKS)
var slots: Array = []        # [[item id, how many]], none empty
var seen := {}               # every thing that has ever been in it (which recipes a station shows: near_chests.gd)
var all_seen := false        # a character from before that was kept: every recipe shows
## Pip's seed bag (version 182; seed_bag.gd sells it): once a character has it every seed and sapling lies in here and
## takes no slot, by whatever road it came. It is part of the inventory: whoever asks `count`, `room`, `add` or `take`
## needs to know nothing of it. Whoever reads `slots` themselves does not see the seeds: use `seeds_listed`.
var seed_bag := false
var seeds := {}              # seed or sapling -> how many (never 0)


## Things that became another (version 172, point 43: the passive and the active blank stones are one Blank stone; and
## two names that were never things, which version 173's day scenes handed out for small hides): wherever an old one is
## put in, read from a save or given, the new one is.
const RENAMED := {"passive_blank": "blank_stone", "active_blank": "blank_stone", "leather": "hide_small", "small_hide": "hide_small"}


## What a thing is now (itself, unless it is in RENAMED).
static func now(id: String) -> String:
	return str(RENAMED.get(id, id))


## A slot as a save has it, [what, how many], by the thing's name of now: [] if it makes no sense. EVERYTHING that lies
## in slots is read back through this (the inventory, the land's chests, the chests put down), and what this game does
## not know is kept as it is. (Until version 174 each had a list of its own of what there is, and a weapon part put in a
## chest of your own was gone when the world was played again: the list there had no parts.)
static func saved(s) -> Array:
	if not (s is Array) or (s as Array).size() != 2 or not (s[0] is String) or s[0] == "" or not (s[1] is int or s[1] is float) or int(s[1]) <= 0:
		return []
	var id := now(s[0])
	return [id if Traces.makes_sense(id) else Traces.base(id), int(s[1])]


## What a thing is called.
static func name_of(id: String) -> String:
	if Armour.has(id):
		return Armour.name_of(id)
	if FarmPlants.is_seed(id):
		return FarmPlants.name_of(id)
	if Traces.MARK in id:
		# (A potion keeps its name, whatever is in it; heather is called by what touched it.)
		var plain := Traces.base(id)
		return FarmPlants.called(Traces.key(id)) + " heather" if plain == Traces.HEATHER and FarmPlants.PLANTS.has(Traces.key(id)) else name_of(plain)
	return str(NAMES[id]) if NAMES.has(id) else Accessories.name_of(id)


## One line about it.
static func text_of(id: String) -> String:
	if Armour.has(id):
		return Armour.text_of(id)
	if FarmPlants.is_seed(id):
		return FarmPlants.text_of(id)
	if Traces.MARK in id:
		var does := " ".join(PackedStringArray(Traces.lines(Traces.plants(id))))
		return "In a potion: " + does.left(1).to_lower() + does.substr(1) if Traces.base(id) == Traces.HEATHER else text_of(Traces.base(id)) + " " + does
	return str(TEXTS[id]).replace("{way}", PAGE_WAY) if TEXTS.has(id) else Accessories.text_of(id)


## How many of it lie in one slot: an accessory, a piece of armour and a boss thing have a slot to themselves.
static func stack_of(id: String) -> int:
	id = Traces.base(id)
	if id.begins_with("part:"):
		return 1                  # a weapon part (version 137: carried to the forge in the inventory)
	return 1 if Accessories.has(id) or Armour.has(id) or id in BOSS or id in ["wanderer_boots", "feathered_boots", "mossweave_boots", "iron_hoe", "watering_can"] else (POTIONS if id in USED else STACK)


## Is it a boss thing (drawn with the double gold edge)?
static func is_boss(id) -> bool:
	return id is String and id in BOSS


## The backpack in use: the character's own, or the lab's if that is larger.
func pack_now() -> int:
	return clampi(maxi(pack, int(LAB_PACK)), 0, PACKS.size() - 1)


## How many slots there are.
func cap() -> int:
	return SLOTS + COLS * int(PACKS[pack_now()]["rows"])


## Does it go in the seed bag?
func keeps(id: String) -> bool:
	return seed_bag and FarmPlants.is_seed(id)


## The kinds in the seed bag, in the order the screens list them.
func seeds_listed() -> Array:
	return FarmPlants.SEEDS.filter(func(id): return seeds.has(id))


## How many seeds and saplings are in the seed bag in all.
func seeds_held() -> int:
	var n := 0
	for id in seeds:
		n += int(seeds[id])
	return n


## The seed bag is theirs from now on: what seeds lie in the slots move into it. What moved: [[what, how many], ...].
func get_seed_bag() -> Array:
	seed_bag = true
	var moved: Array = []
	for id in FarmPlants.SEEDS:
		var n := mini(count(id) - int(seeds.get(id, 0)), SEEDS_MOST - int(seeds.get(id, 0)))
		if n > 0:
			_out_of_slots(id, n)
			seeds[id] = int(seeds.get(id, 0)) + n
			moved.append([id, n])
	return moved


## How many of one thing are in it, over all its stacks.
func count(id: String) -> int:
	var n := int(seeds.get(id, 0))
	for s in slots:
		if s[0] == id:
			n += int(s[1])
	return n


## The kinds here with something mixed in, by the alphabet (traces.gd: a touched heather, a potion).
func mixes() -> Array:
	var out: Array = []
	for s in slots:
		if Traces.MARK in str(s[0]) and not s[0] in out:
			out.append(s[0])
	out.sort()
	return out


## What of ORDER lies in it, in that order; each touched one after its plain one.
func listed() -> Array:
	var here := {}
	for s in slots:
		var plain := Traces.base(str(s[0]))
		if not here.has(plain):
			here[plain] = {}
		here[plain][str(s[0])] = true
	for id in seeds:
		here[id] = {id: true}
	var out: Array = []
	for id in ORDER:
		if here.has(id):
			var mixes: Array = here[id].keys()
			mixes.sort()
			out += mixes
	return out


## How many more of it would fit: the room left in its stacks, and every empty slot.
func room(id: String) -> int:
	if keeps(id):
		return maxi(SEEDS_MOST - int(seeds.get(id, 0)), 0)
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
	for id in seeds_listed():
		seen[id] = true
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
		seen[Traces.base(id)] = true      # (touched heather is heather: what it goes into shows)
	if keeps(id):
		left = clampi(n, 0, room(id))
		if left > 0:
			seeds[id] = int(seeds.get(id, 0)) + left
		return left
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
		if keeps(id):
			seeds[id] = int(seeds.get(id, 0)) + 1
		else:
			slots.append([id, 1])


## Takes n out, if there are that many. Returns false, and takes nothing, if there are not.
func take(id: String, n: int) -> bool:
	if n <= 0:
		return true
	if count(id) < n:
		return false
	var left := n - _out_of_slots(id, n)
	if left > 0:
		seeds[id] = int(seeds[id]) - left
		if int(seeds[id]) <= 0:
			seeds.erase(id)
	return true


## Takes up to n out of the slots, the last stack first. How many came out.
func _out_of_slots(id: String, n: int) -> int:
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
	return n - left


## It as plain data, for the character save, and back. (A materials bag saved before version 47 is read as it is:
## its 20 stacks fit in the 24 slots.)
func data() -> Array:
	return slots.duplicate(true)


func set_data(d) -> void:
	slots = []
	if not (d is Array):
		return
	for row in d:
		var s := saved(row)
		if not s.is_empty() and slots.size() < MOST:
			slots.append([s[0], mini(s[1], stack_of(s[0]))])


## The seed bag for the character save: null without one (then the save has no "seed_bag"), else {what: how many}.
func seed_data():
	if not seed_bag:
		return null
	var out := {}
	for id in seeds_listed():
		out[id] = int(seeds[id])
	return out


## And back. Seeds that lie in the slots beside it (put there by a game from before it) go into it.
func set_seed_data(d) -> void:
	seed_bag = d is Dictionary
	seeds = {}
	for id in d if d is Dictionary else {}:
		if FarmPlants.is_seed(str(id)) and (d[id] is int or d[id] is float) and int(d[id]) > 0:
			seeds[str(id)] = mini(int(d[id]), SEEDS_MOST * 2)
	if seed_bag:
		get_seed_bag()


## All of it in another one, to try something out on (is there room once this is taken?).
func copy():
	var b = get_script().new()
	b.pack = pack
	b.set_data(data())
	b.set_seed_data(seed_data())
	return b
