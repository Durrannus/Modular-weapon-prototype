extends "res://scripts/game_base.gd"
## The Greystone Highlands: the land outside the cave (milestone 8).
##
## The land is a map made from a seed (scripts/highlands/world_gen.gd), painted
## from the approved Highlands art (land_painter.gd, land_view.gd), which you walk
## out onto from the cave mouth. The base clearing and the inner ring are there.
## Since version 40 everyone carries the basic tools (tools.gd): a pickaxe that
## digs the rock and mines the ore in it, an axe that fells pines, and a mallet
## with nothing to build yet. What they win goes in a materials bag (bag.gd).
## Since version 43 the land has its enemies (foes.gd; scripts/foes/): packs of
## Cliff Hounds, Pebble Slingers, the odd Scrap Brute, Goblin Shamans with their
## bats, and an elite of each. Nothing lives near the cave. Since version 44
## there are chests to find, enemies leave Memory when they fall, and the elites
## leave loot and the pieces of the Rusted Warhorn (loot.gd, loot_plan.gd): coins
## and bars go in the bag. Since version 45 Memory is a bar under your health, the
## forge down the cave mouth takes it and raises the SQUAD'S LEVEL, every level is
## a point for each character's role trees, and falling costs something (levels.gd,
## perks.gd, scripts/ui/forge_hall.gd). Since version 46 Pip hangs in a cage at the
## Slinger Roost, the first quests are listed on the screen, Pip keeps a shop at the
## cave mouth once he is free, and the Watchpost's waystone can be mended and
## travelled by (folk.gd, folk_plan.gd, scripts/ui/shop.gd). Since version 47 the
## materials bag is ONE INVENTORY for everything (bag.gd), accessories are found in
## chests and worn in the Accessory Satchel, where their shapes have to fit and only
## what is in it works (gear.gd, accessories.gd), and Tab or a click of the left
## stick opens the screen for both (scripts/ui/pack_screen.gd).
##
## SAVING (version 42; Darren, 21 November: "It works like terraria, player is
## saved"). Every player is a saved CHARACTER and the land is a saved WORLD
## (scripts/save.gd): the character keeps its weapons, runes, threads, presets,
## tool belt, inventory, backpack, satchel and what is worn in it, coins, Memory,
## the Warhorn's pieces and its perks, and goes into any world; the world keeps its
## number, what was dug, mined and felled in it, which of its chests have been
## opened, the squad's level, what the forge holds towards the next, the Memory
## left lying where somebody fell, how things stand with Pip, the quests and the
## waystones, and which of its places the squad has walked into. There is no save button: the
## game saves every AUTOSAVE seconds, when the pause menu opens, when the forge's
## screens close, and when you leave (back to the title, "Quit game", or the
## window closing).
##
## You get here from the title screen by picking a character and a world
## (scripts/ui/save_pick.gd; a new character carries the arena's four test weapons
## and B swaps between them), or by climbing the stairs at the end of the tutorial
## cave (then each player becomes a new character with the weapon they built, in a
## new world).
##
## To see one map again without saving anything, give its number:
##   godot --path . -- highlands seed=123456

const SaveCount := preload("res://scripts/highlands/save_count.gd")
const WorldGen := preload("res://scripts/highlands/world_gen.gd")
const WholeLand := preload("res://scripts/highlands/whole_land.gd")
const LandMap := preload("res://scripts/highlands/land_map.gd")
const LandSolid := preload("res://scripts/highlands/land_solid.gd")
const LandView := preload("res://scripts/highlands/land_view.gd")
const LandHelper := preload("res://scripts/highlands/land_helper.gd")
const Tools := preload("res://scripts/highlands/tools.gd")
const Foes := preload("res://scripts/highlands/foes.gd")
const Foe := preload("res://scripts/foes/foe.gd")
const FoePlan := preload("res://scripts/highlands/foe_plan.gd")
const Loot := preload("res://scripts/highlands/loot.gd")
const LootPlan := preload("res://scripts/highlands/loot_plan.gd")
const Levels := preload("res://scripts/highlands/levels.gd")
const Gear := preload("res://scripts/highlands/gear.gd")
const PackScreen := preload("res://scripts/ui/pack_screen.gd")
const Folk := preload("res://scripts/highlands/folk.gd")
const Charts := preload("res://scripts/highlands/charts.gd")
const Night := preload("res://scripts/highlands/night.gd")
const Events := preload("res://scripts/highlands/events.gd")
const FolkPlan := preload("res://scripts/highlands/folk_plan.gd")
const GoblinSplit := preload("res://scripts/highlands/goblin_split.gd")
const MemoryRival := preload("res://scripts/highlands/memory_rival.gd")
const Crown := preload("res://scripts/highlands/crown.gd")
const CrownPlan := preload("res://scripts/highlands/crown_plan.gd")
const Snow := preload("res://scripts/highlands/snow.gd")
const Herd := preload("res://scripts/highlands/herd.gd")
const Critters := preload("res://scripts/highlands/critters.gd")
const Heard := preload("res://scripts/highlands/noise.gd")
const Stations := preload("res://scripts/highlands/stations.gd")
const Build := preload("res://scripts/highlands/build.gd")
const Farm := preload("res://scripts/highlands/farm.gd")
const Finds := preload("res://scripts/highlands/finds.gd")
const QuarryPlan := preload("res://scripts/highlands/quarry_plan.gd")
const Granite := preload("res://scripts/highlands/granite.gd")
const WaystonePlan := preload("res://scripts/highlands/waystone_plan.gd")
const Brews := preload("res://scripts/highlands/brews.gd")
const Downed := preload("res://scripts/highlands/downed.gd")
const Waystones := preload("res://scripts/highlands/waystones.gd")
const Quarry := preload("res://scripts/highlands/quarry.gd")
const WatchpostPlan := preload("res://scripts/highlands/watchpost_plan.gd")
const Watchpost := preload("res://scripts/highlands/watchpost.gd")
const DenPlan := preload("res://scripts/highlands/den_plan.gd")
const Den := preload("res://scripts/highlands/den.gd")
const DenThings := preload("res://scripts/highlands/den_things.gd")
const GorgePlan := preload("res://scripts/highlands/gorge_plan.gd")
const Gorge := preload("res://scripts/highlands/gorge.gd")
const CairnPlan := preload("res://scripts/highlands/cairn_plan.gd")
const Cairns := preload("res://scripts/highlands/cairns.gd")
const FaultPlan := preload("res://scripts/highlands/fault_plan.gd")
const Fault := preload("res://scripts/highlands/fault.gd")
const DeepPlan := preload("res://scripts/highlands/deep_quarry_plan.gd")
const DeepQuarry := preload("res://scripts/highlands/deep_quarry.gd")
const PagesPlan := preload("res://scripts/highlands/pages_plan.gd")
const NearHome := preload("res://scripts/highlands/near_home.gd")
const WayThrough := preload("res://scripts/highlands/way_through.gd")
const SitesPlan := preload("res://scripts/highlands/sites_plan.gd")
const Sites := preload("res://scripts/highlands/sites.gd")
const Errands := preload("res://scripts/highlands/errands.gd")
const Streams := preload("res://scripts/highlands/streams.gd")
const Pages := preload("res://scripts/highlands/pages.gd")
const StashPlan := preload("res://scripts/highlands/stash_plan.gd")
const LongWalks := preload("res://scripts/highlands/long_walks.gd")
const FillGround := preload("res://scripts/highlands/fill_ground.gd")
const BeaconsPlan := preload("res://scripts/highlands/beacons_plan.gd")
const CracksPlan := preload("res://scripts/highlands/cracks_plan.gd")
const ChestsAside := preload("res://scripts/highlands/chests_aside.gd")
const Stashes := preload("res://scripts/highlands/stashes.gd")
const Beacons := preload("res://scripts/highlands/beacons.gd")
const Cracks := preload("res://scripts/highlands/cracks.gd")
const Scenes := preload("res://scripts/highlands/scenes.gd")
const Dowsing := preload("res://scripts/highlands/dowsing.gd")
const Mites := preload("res://scripts/highlands/mites.gd")
const GreenwoodLight := preload("res://scripts/highlands/greenwood_light.gd")
const Uniques := preload("res://scripts/highlands/uniques.gd")
const SparkPlan := preload("res://scripts/highlands/spark_plan.gd")
const Delver := preload("res://scripts/highlands/delver.gd")
const ForgeSparks := preload("res://scripts/highlands/forge_sparks.gd")
const EmberFall := preload("res://scripts/highlands/ember_fall.gd")
const LandLight := preload("res://scripts/highlands/land_light.gd")
const LandDark := preload("res://scripts/highlands/land_dark.gd")
const ForgeHall := preload("res://scripts/ui/forge_hall.gd")
const CaveUi := preload("res://scripts/cave/cave_ui.gd")
const Music := preload("res://scripts/music.gd")
const Biomes := preload("res://scripts/highlands/biomes.gd")
const Tunes := preload("res://scripts/highlands/tunes.gd")
const ForgeRoom := preload("res://scripts/highlands/forge_room.gd")
const Save := preload("res://scripts/save.gd")
const Version := preload("res://scripts/version.gd")
const OnlineSave := preload("res://scripts/net/online_save.gd")

## Seconds of play between two saves the game makes by itself. Short on purpose: a game stopped from the Godot editor's
## Stop button is killed where it stands and cannot save, so this is the most that can ever be lost.
const AUTOSAVE := 60.0
const SAVE_APART := 30.0        # leaving writes the clock too, unless the same save was written less than this long ago
const SAVE_NOTE := 2.0          # how long the word "Saved" stays on the screen
const NOTE_Y := 21.0            # where it is: top middle, under the squad's level

var world_seed := 0             # 0 = a new one every time
var carry := {}                 # from the cave: {builds: [a weapon each], owned: [part ids each], spirit: [bool each]}
var map: LandMap
var map_lay := 0                 # which of its number's layouts the land is (whole_land.gd; the world save's "lay")
var land
var solid                       # what stops you on the land, made in the tick round every player (land_solid.gd)
var snowfall                    # the snow falling round the Hound Den, and where the snow lies (snow.gd)
var tools                       # the tool belts and the materials bags (tools.gd)
var foes                        # the land's enemies (foes.gd)
var herd                        # the cows and the crows (herd.gd, version 142)
var critters                    # beetles, butterflies and the like, only to look at (critters.gd)
var herd_plan: Array = []       # what of them the land was made with: [{kind, at, flip}]
var with_foes := true           # false: the land is empty of enemies (the tests of other things)
var loot                        # chests, drops, coins and Memory (loot.gd)
var chest_plan: Array = []      # where this land's chests stand and what is in them (loot_plan.gd)
var downed                      # getting a knocked-out friend back up (downed.gd)
var levels                      # Memory, the squad's level, the role trees' perks, what falling costs (levels.gd)
var hall                        # the forge's screen: give your Memory, the role trees (scripts/ui/forge_hall.gd)
var gear                        # the Accessory Satchel and what is worn in it (gear.gd)
var posts: Array = []           # where the land's own lantern posts stood until version 173 (land_dark.gd; the checks light these)
var packs                       # the inventory's screen (scripts/ui/pack_screen.gd)
var folk                        # Pip, his cage, the quests and the waystone (folk.gd)
var charts                      # the small map in the corner and the whole map on M (charts.gd)
var folk_plan := {}             # where they stand on this land (folk_plan.gd)
var night                       # the night, and what the dark does to the land's enemies (night.gd, version 73)
var stations                    # the smelter, the workbench and the anvil by the cave mouth (stations.gd, version 86)
var station_spots: Array = []   # where they stand on this land (Stations.stamp)
var station_rule: int = Stations.RULE     # how they looked for their places (1 in a world begun before version 147)
var homes                       # base building: what the players built, placing and taking down (build.gd)
var farm                        # the wee farm: earth the players hoed, and what grows in it (farm.gd)
var finds                       # the Wider and Split threads and the Shale Limbs lying in the land (finds.gd, version 110)
var find_plan: Array = []       # where they lie on this land (Finds.plan)
var quarry                      # the Old Quarry's blasting job, foreman's hut and cellar key (quarry.gd)
var quarry_plan := {}           # where they are on this land (QuarryPlan.make)
var watchpost                   # the Keeper's Watchpost's caravan, ghost, journal and cellar (watchpost.gd)
var watchpost_plan := {}        # where they are on this land (WatchpostPlan.make)
var den                         # the Hound Den's tunnels, the fallen adventurer and Nib (den.gd, nib.gd)
var den_plan := {}              # where they are on this land (DenPlan.make)
var gorge                       # Echo Gorge's bells, its hounds and the sealed alcove (gorge.gd)
var gorge_plan := {}            # where they are on this land (GorgePlan.make)
var cairns                      # Cairn Field's grid, its stones and the vault (cairns.gd)
var cairn_plan := {}            # where they are on this land (CairnPlan.make)
var fault                       # the Fault's blood altar, its waves and the crystal cavern (fault.gd)
var fault_plan := {}            # where they are on this land (FaultPlan.make)
var deep                        # the Deep Quarry: the sealed shaft and the Shale Wyrm's round (deep_quarry.gd)
var deep_plan := {}             # where they are on this land (DeepPlan.make)
var mites                       # the Ore Mites' nests and what they eat (mites.gd)
var mite_plan: Array = []       # where they are, from the land as it was made
var light_on                    # "Follow the light": the forge's light toward Hollowoak Forest (greenwood_light.gd)
var pages                       # the keepers' journal pages, a side quest (pages.gd)
var home_trees: Array = []      # the trees a new world was given near the cave (near_home.gd)
var pages_plan := {}            # where they lie on this land (PagesPlan.make)
var sites_plan := {}                  # the moor's small sites and its streams (sites_plan.gd)
var sites                             # sites.gd
var errands                           # the tongs, Shiny Things, Hide and Seek, and the smith's remaking (errands.gd)
var streams                           # streams.gd
var stashes                     # the accessory stashes (stashes.gd)
var beacons                     # the keepers' beacons (beacons.gd)
var cracks                      # the cracks in the rock and their grottos (cracks.gd)
var scenes                      # the little scenes on the long ways (scenes.gd)
var long_walks                  # how far it is to the nearest thing worth remembering (long_walks.gd)
var stash_plan: Array = []      # where they lie (StashPlan.make)
var beacon_plan: Array = []     # the keepers' beacons (BeaconsPlan.make) ...
var crack_plan: Array = []      # ... and the cracks in the rock with a grotto behind each (CracksPlan.make)
var way_groups: Array = []      # ... those of them that live along the ways to the other biomes (biomes.gd)
var foe_groups: Array = []      # who lives where on the land as it was made (foe_plan.gd)
var chests_moved := {}          # the chests that stepped out from behind something (chests_aside.gd): number -> tile
var dowsing                     # the Dowsing Rod's glints (dowsing.gd)
var uniques := {}               # which chest each of the four unique weapon parts lies in: {part: chest number} (uniques.gd)
var brews                       # the brewed potions, filling bottles, moor moss (brews.gd)
var waystones                   # the keepers' waystones but the Watchpost's, and the journeys' list (waystones.gd)
var waystone_plan: Array = []   # where they stand on this land (WaystonePlan.make)
var events                      # the land's events: rockslides and ember falls (events.gd, version 74)
var spark_plan := {}             # where this land's Forge Sparks may lie (spark_plan.gd)
var delver                      # the Delver's perks (delver.gd)
var sparks                      # the Forge Sparks (forge_sparks.gd)
var ember_fall                  # the embers that drift down at night (ember_fall.gd)
var with_events := true         # false: no event comes by itself (the tests of other things)
var rival                       # who takes the Memory that lies where somebody fell (memory_rival.gd)
var split                       # the goblins after he has fallen: their camps, traders and two would-be kings (goblin_split.gd)
var crown                       # Rattlecrown's fight, the Scrapyard gate and the Rusted Warhorn (crown.gd)
var crown_plan := {}            # where his Throne Room, the way to it and the gate are on this land (crown_plan.gd)
var ui
var owned: Array = []           # per player: the part ids they can use at the forge (null = all of them)
var interactables: Array = []   # [{at, radius, text, lift, can: Callable(i), use: Callable(i), words: Callable(i) or none}]
var was_busy := {}               # the players whose controls a card or a line of speech had, last tick
var welcome := true             # show the arrival card (tests switch it off)
var music                       # the music player (scripts/music.gd)
var room                        # the forge room under the door by the cave (forge_room.gd)
var biome_plan: Array = []       # the world's other biomes, as the land was laid out (biomes.gd)
var given_up: Array = []         # something in it: this world is not opened after all (opening.gd)
var biomes                       # ... and what becomes of them while it is played
var tunes                       # which music plays where (scripts/highlands/tunes.gd, version 136)
var characters: Array = []      # each player's saved character (scripts/save.gd); {} = that player is not saved
var world_save := {}            # the saved world; {} = this land is not saved (the tests, and `-- highlands`)
var swaps: Array = []           # per player: carries all four weapons, and B swaps between them
var bare: Array = []            # per player: the weapon is taken off (version 71: empty hands)
var new_world := false          # this world has never been played before
var built_back := ""             # what became of pieces somebody built that no longer fit the land (build.gd `give_back`)
var relaid := false             # this world was saved on a land that is made differently now: it was laid out again
var unreadable: Array = []      # what a character's save held that this game could not read, in words
var from_online := false         # made as an online game. It is then saved by `keeper` and never by the game itself: it holds the
                                 # friend's character too, and their "character_1" is not yours. Asked of the game itself
                                 # and not of the session, which is gone by the time the land is taken down.
var keeper                       # what an online game saves on this computer (scripts/net/online_save.gd, version 155)
var save_clock := 0.0           # seconds of play since the game last saved by itself
var save_note := 0.0            # seconds the word on the screen still has
var save_word := ""             # "Saved", or what went wrong
var save_failed := false
var saves_written := 0          # how many files have been written (the tests count them)
var note_panel: Control
var _saved_text := {}           # a save's name -> what was last written for it, without the clock
var _saved_at := {}             # a save's name -> when


## OPENING A WORLD IN THREE PARTS (version 141, the loading screen's walker: he must keep walking while the land is
## made, and `_ready` used to do everything in one go with the screen standing still):
##   `begin()`     the rules, the light's clock and the world's number. On the main thread.
##   `lay_land()`  the land from its number, the plans of what is on it, what is cut and stood on it every time, and a
##                 save's digging done to it again. It touches nothing but this object and the land it makes (the
##                 art it reads goes through `Art.json`, which is locked), so the loading screen runs it on a thread
##                 of its own (scripts/highlands/opening.gd), and then paints the first view's chunks on the painting
##                 threads into `first_view`.
##   `_ready()`    everything else: the nodes. It calls the two above itself where nobody has (the checks, which
##                 `add_child` a game and have it whole when that returns: nothing changes for them).
## The same number gives the same land whichever way it is opened: tests/highlands_opening.gd.
var first_view := {}            # chunk key -> [its picture, its light], painted while the loading screen showed
var first_view_used := 0        # how many of them went up (0 where the land changed after they were painted)
var _begun := false
var _laid := 0                  # the land's mark (`LandMap.mark()`) as `lay_land` left it


func begin() -> void:
	from_online = from_online or Net.online()
	if Net.online() and keeper == null:
		keeper = OnlineSave.new()
		keeper.begin(self, Net.session)
	if _begun:
		return
	_begun = true
	LandHelper.find()                  # (on the main thread, before the land's own thread asks the painter for its kit: version 142)
	LandLight.reset()                  # morning, and none of the last game's lights (version 68)
	Foe.fires = []                     # (and none of its camp fires: version 79)
	if not world_save.is_empty() and not bool(world_save.get("unsaved", false)):
		# The time of day is the world's (version 73): it goes on where it was left.
		var day = world_save.get("day", 0.0)
		if day is float or day is int:
			LandLight.clock = clampf(float(day), 0.0, LandLight.day_len() - 0.01)
	randomize()
	if not Net.online():
		Sim.shuffle()
	if not world_save.is_empty():
		SaveCount.bring_up(world_save)      # (an older save counts its tiles another way)
	if not world_save.is_empty():
		world_seed = int(world_save.get("seed", 0))
		new_world = bool(world_save.get("unsaved", false)) or world_seed <= 0
	else:
		for a in OS.get_cmdline_user_args():
			if a.begins_with("seed="):
				world_seed = int(a.substr(5))
	if world_seed <= 0:
		world_seed = 100000 + randi() % 900000     # six figures: easy to read out


## Which form this world's land has (WorldGen.FORMS): the newest for a new world, and for one that was played before what
## its save says. A save that says nothing is from before there were two.
func land_form() -> int:
	if world_save.is_empty() or new_world:
		return WorldGen.NEWEST
	var said = world_save.get("form", WorldGen.FIRST)
	return int(said) if (said is float or said is int) and WorldGen.FORMS.has(int(said)) else WorldGen.FIRST


## Which of its number's layouts this world has (whole_land.gd): -1 for a new world, which looks for one.
func land_lay() -> int:
	if world_save.is_empty() or new_world:
		return -1
	var said = world_save.get("lay", 0)
	return clampi(int(said), 0, 1000) if said is float or said is int else 0


## What the places' plans came out as (whole_land.gd), each where the rest of the game looks for it.
func _take_plans(plans: Dictionary) -> void:
	map = plans["map"]
	map_lay = plans["lay"]
	chest_plan = plans["chests"]
	folk_plan = plans["folk"]
	quarry_plan = plans["quarry"]
	watchpost_plan = plans["watchpost"]
	den_plan = plans["den"]
	gorge_plan = plans["gorge"]
	cairn_plan = plans["cairns"]
	fault_plan = plans["fault"]


func lay_land() -> void:
	# Where the chests and everything else stand is worked out from the land as it was made, before a save's digging and
	# felling are done to it again: the same world always has the same chests in the same places.
	var plans := WholeLand.make(world_seed, land_form(), land_lay())
	var groups: Array = plans["groups"]
	foe_groups = groups
	_take_plans(plans)
	find_plan = Finds.plan(map, chest_plan, folk_plan, QuarryPlan.find_spots(quarry_plan).merged(WatchpostPlan.find_spots(watchpost_plan)))     # (the keepers' finds, version 110: clear of the chests and the waystone)
	# The Scrapyard in the outer ring, its four rooms and Rattlecrown's Throne Room at the top, are cut into the land
	# here, every time it is opened: after the plans, which read the land as it was made, and before a save's digging
	# is done to it again. No save holds them. Its two side rooms' chests join the land's.
	crown_plan = CrownPlan.make(map)
	CrownPlan.stamp(map, crown_plan)
	var fits := not world_save.is_empty() and not new_world and WorldGen.still_fits(map, int(world_save.get("land", 0)))
	biome_plan = Biomes.plan(map, world_save if fits else {})     # (the other biomes: one that somebody has been in is laid beside all this)
	Biomes.begin(biome_plan, world_seed, given_up)
	if crown_plan.get("ok", false):
		chest_plan.append_array(crown_plan["chests"])
	QuarryPlan.stamp(map, quarry_plan)       # (cut into the land the same way: no save holds it)
	WatchpostPlan.stamp(map, watchpost_plan)     # (after the Quarry's: its cellar's veil has the next number)
	DenPlan.stamp(map, den_plan)
	GorgePlan.stamp(map, gorge_plan)         # (after the others: its alcove's veil has the next number)
	CairnPlan.stamp(map, cairn_plan)
	FaultPlan.stamp(map, fault_plan)         # (after them: its cavern's veil has the next number)
	var played := not world_save.is_empty() and not new_world
	deep_plan = DeepPlan.open(map, quarry_plan, chest_plan, world_save if played else null, played and WorldGen.still_fits(map, int(world_save.get("land", 0))))     # (the Deep Quarry: worked out from the land with all of those on it, so it keeps clear of them)
	DeepPlan.stamp(map, deep_plan)           # (last: its two veils have the next numbers)
	chest_plan.append_array(GorgePlan.chests(map, gorge_plan))
	chest_plan.append_array(CairnPlan.chests(map, cairn_plan))
	chest_plan.append_array(FaultPlan.chests(map, fault_plan))
	chest_plan.append_array(DeepPlan.chests(map, deep_plan))
	pages_plan = PagesPlan.make(map, chest_plan, gorge_plan, fault_plan, den_plan)     # (the keepers' pages: they put nothing on the land)
	# The snowy section round the Hound Den (version 62): its mouth, trodden ground and paw prints are put on the land
	# the same way, clear of the chests. The snow itself is only paint: nothing on the land changes.
	var chest_tiles: Array = []
	for c in chest_plan:
		if c.get("tile") is Vector2i:
			chest_tiles.append(c["tile"])
	Snow.stamp(map, chest_tiles)
	# The kit's scenery hares are taken off the land (version 86, the Overseer: beside the wildlife you can hunt, a hare
	# that only hops where it sits reads as a bug).
	strip_scenery_hares(map)
	# The three test crafting stations (version 86) stand in a work yard beside the cave mouth, clear of the chests and
	# of Pip's camp: put on the land the same way, every time it is opened.
	if not world_save.is_empty() and not new_world and WorldGen.still_fits(map, int(world_save.get("land", 0))):
		station_rule = int(world_save.get("stations", 1))
	if int(Build.TEST_STATIONS) > 0:      # (the lab can open a world without them: base building)
		var keep: Array = chest_tiles.duplicate()
		if (folk_plan.get("pip", {}) as Dictionary).get("tile") is Vector2i:
			keep.append(folk_plan["pip"]["tile"])
		station_spots = Stations.restep(Stations.stamp(map, keep, station_rule), null if new_world else world_save.get("station_steps"))
	# Granite: which of the rock only a bronze pickaxe breaks. After every stamp, and before a save's digging.
	var spoken: Array = chest_tiles.duplicate()          # (every tile that is somebody's, for whoever comes after)
	Granite.lay(map, chest_plan, chest_tiles + FaultPlan.ways(fault_plan).keys())     # (none on what the Fault's quest digs or walks)
	DeepPlan.harden(map, deep_plan, FaultPlan.ways(fault_plan))          # (all round the Deep Quarry, and its sealed shaft)
	# (The waystones stand clear of all that. Nothing on the land changes for them.)
	for f in find_plan:
		if f.get("tile") is Vector2i:
			spoken.append(f["tile"])
	for s in station_spots:
		if s is Dictionary and s.get("tile") is Vector2i:
			spoken.append(s["tile"])
	for k in quarry_plan.get("kegs", []):
		spoken.append(k["tile"])
	if deep_plan.get("ok", false):
		spoken.append(deep_plan["front"])          # (before the sealed shaft)
	if quarry_plan.get("camp") is Vector2:
		spoken.append(Vector2i(quarry_plan["camp"].floor()))
	spoken.append_array(quarry_plan.get("fall", []))
	for c in den_plan.get("caches", []):
		spoken.append(c["tile"] if c is Dictionary else c)
	if pages_plan.get("body") is Vector2i:
		spoken.append(pages_plan["body"])          # (the keeper who sits dead on the moor)
	waystone_plan = WaystonePlan.make(map, folk_plan, spoken)
	mite_plan = Mites.make(map, groups, DeepPlan.grounds(deep_plan))          # (the Ore Mites' nests: they put nothing on the land, and keep off the Deep Quarry)
	# The moor's small sites and its streams, last of all: they keep clear of everything above and of the mites' nests, and the save keeps where they lie.
	for s in waystone_plan:
		spoken.append(s["tile"])
	for k in ["pip", "roost", "stone"]:
		if (folk_plan.get(k, {}) as Dictionary).get("tile") is Vector2i:
			spoken.append(folk_plan[k]["tile"])
	for k in ["gorge", "fault"]:
		spoken.append(pages_plan.get(k))
	sites_plan = SitesPlan.make(map, chest_plan, groups + mite_plan.map(func(n): return {"what": "mites", "home": n["home"], "members": []}), spoken, DeepPlan.used(world_save, fits) if fits else {}, world_save.get("sites") if fits else null)
	SitesPlan.stamp(map, sites_plan)
	# At least six trees near the cave, in a new world only: an older one's save has no such list.
	home_trees = NearHome.from_save(map, world_save.get("home_trees")) if fits else NearHome.trees(map, spoken)
	NearHome.stand(map, home_trees)
	NearHome.turn_heaps(map)
	WayThrough.clear_boulders(map)          # (no boulder shuts a way that is open without it)
	# The cows and the crows come off the land as well, and live on it (version 142, herd.gd). After the stamps, which
	# keep clear of where they stand.
	herd_plan = Herd.take(map)
	spark_plan = SparkPlan.make(map, _spark_clear(chest_tiles))     # (the Forge Sparks' places: read off the land, which it does not change)
	stash_plan = StashPlan.make(map, chest_plan, spoken + _stash_clear(chest_tiles), DeepPlan.used(world_save, fits) if fits else {}, world_save.get("stashes") if fits else null)     # (last of all, clear of every one of them; the save keeps where they lie)
	_clear_sight(fits)
	var on_the_ways := _open_ways(fits, groups)     # (last of all that is cut into the land)
	_do_again()
	posts = LandDark.put_out(map, fault_plan, deep_plan, crown_plan)     # (dark under the hill: whatever else is on the land by now)
	SitesPlan.trample(map, sites_plan)
	# The four unique weapon parts, one of each in a world, among about ten chests that are hard to get to.
	var kept := not world_save.is_empty() and not new_world and not relaid
	var had: Array = Uniques.found_before(characters, world_save) if kept and not world_save.has("uniques") else []
	uniques = Uniques.deal(chest_plan, map.spawn, world_seed, world_save.get("uniques") if kept else null, world_save.get("chests") if kept else null, had, Uniques.far_out(map))
	Uniques.place(chest_plan, uniques)
	chest_plan.append_array(QuarryPlan.chests(map, quarry_plan))     # (no unique lies in it: it is dealt nothing)
	chest_plan.append_array(on_the_ways["chests"])                   # (nor in these)
	Biomes.finish(biome_plan, map)
	_laid = map.mark()


## The ways to the other biomes, cut into the land after everything else on it (biomes.gd): {groups, chests} of what lies along them.
func _open_ways(fits: bool, groups: Array) -> Dictionary:
	var out := Biomes.open_ways(biome_plan, map, crown_plan, world_save if fits else {}, _den_clear(fits))
	way_groups = out["groups"]
	groups.append_array(way_groups)
	strip_scenery_hares(map)                # (what lives on the land is no scenery along the ways either)
	herd_plan.append_array(Herd.take(map))
	return out


## The last of the land as it is opened: what is hidden until somebody opens it, and then a save's own changes.
func _do_again() -> void:
	QuarryPlan.shut(map, quarry_plan)        # (the room behind the rockfall, hidden till it breaks: the last veil of all, so no other's number moves)
	Finds.move(find_plan, "split", DeepPlan.split_spot(deep_plan))     # (the Wyrm's to give, where there is a Wyrm)
	if not world_save.is_empty() and not new_world:
		# The land is made again from its number, and then what was dug, mined and felled is done to it again. If
		# this game makes the land differently from the one that saved it, the old changes would not fit: they are
		# left off (the pick screen said so before the world was opened).
		# (Since version 109 a world from GEN 6 still fits unless its land is one that GEN 7 changed: WorldGen.still_fits.)
		if WorldGen.still_fits(map, int(world_save.get("land", 0))):
			map.apply_changes(world_save)
		else:
			relaid = true
		QuarryPlan.reopen(map, quarry_plan, world_save, Quarry.BLASTS)
		# The world's own clock, that gathered plants grow back by (version 84).
		var age = world_save.get("age", 0.0)
		if age is float or age is int:
			map.age = maxf(float(age), 0.0)
		# An older save's felled trees (their wait: version 133; their own stumps: version 138) are put right here
		# as well as in `_ready`, so that the first view painted beforehand already has them (version 141).
		Tools.date_felled_on(map)
		Tools.own_stumps_on(map)


## Everybody has their inventory: what some places are waiting to know.
func _who_has_what() -> void:
	if watchpost != null:
		watchpost.arrive()               # (the caravan is back only if nobody has its bell)
	if den != null:
		den.arrive()                     # (nobody is hunted who has beaten the pack's leader already)


## The land's last touches, once every place is on it: nothing hides what can be taken, and the Hound Den's mouth and maze
## are cut.
func _clear_sight(fits: bool) -> void:
	# No tree hides whoever stands before what they can take. (By where every chest was dealt, whether it steps aside or
	# not: a tree that has been off an older world since 154 stays off, and what was built there fits.)
	WayThrough.clear_view(map, _to_take())
	# No chest stands half behind something either: a covered one steps aside, and the save keeps where to.
	chests_moved = ChestsAside.step(map, chest_plan, _own_pieces(), _stood_on(), _built_on(fits), world_save.get("chests_aside") if fits else null)
	var also: Array = chests_moved.values()
	if deep_plan.get("ok", false):               # (nor the boards on the Deep Quarry's shaft)
		var d: Vector2i = deep_plan["dir"]
		also.append_array([deep_plan["front"], deep_plan["front"] + Vector2i(absi(d.y), absi(d.x))])
	WayThrough.clear_view(map, also)
	# The Hound Den's mouth and the maze behind it are cut last of all, into what rock everybody left round it, so
	# nobody's place moves in an older world; the save keeps both.
	var theirs := _den_clear(fits)
	DenPlan.open_mouth(map, den_plan, theirs, world_save.get("den_mouth") if fits else null)
	DenPlan.open_maze(map, den_plan, theirs, world_save.get("den_maze") if fits else null)
	DenThings.lay(map, den_plan, chest_plan)
	_fill_out(fits)


## What fills the long empty stretches (Darren, 29 December): the keepers' beacons first, then the cracks in the rock, each
## where the walk from one thing worth remembering to the next is longest. After every other place, so none of theirs
## moves; the save keeps where they lie.
func _fill_out(fits: bool) -> void:
	var beacons_kept = world_save.get("beacons") if fits else null
	var cracks_kept = world_save.get("cracks") if fits else null
	var g := {}
	long_walks = LongWalks.new(map, _worth_the_walk())
	if not (beacons_kept is Array and cracks_kept is Array):
		g = FillGround.of(map, chest_plan, foe_groups, mite_plan, _stash_clear(_stood_on() + _to_take()), DeepPlan.used(world_save, true) if fits else {})
	beacon_plan = BeaconsPlan.make(map, g, long_walks, beacons_kept)
	BeaconsPlan.stamp(map, beacon_plan)
	for b in beacon_plan:
		if not g.is_empty():
			g["busy"].append([Vector2(b["tile"]), 6.0])
	crack_plan = CracksPlan.make(map, g, long_walks, cracks_kept)
	CracksPlan.stamp(map, crack_plan)
	chest_plan.append_array(Cracks.chests(map, crack_plan))
	long_walks.add((beacon_plan + crack_plan).map(func(p): return p["tile"]))      # (those the save told of too)
	WayThrough.clear_view(map, (beacon_plan + crack_plan).map(func(p): return p["tile"]))


## The tiles of what somebody remembers of a walk: the named places, the cave, the waystones, the small sites, the
## waterfalls and the stashes.
func _worth_the_walk() -> Array:
	var out: Array = [map.spawn]
	for name in map.sites:
		out.append(Vector2i(map.sites[name]["at"].floor()))
	for s in waystone_plan + stash_plan + (sites_plan.get("sites", []) as Array) + (sites_plan.get("streams", []) as Array):
		out.append(s["tile"])
	return out


## The tiles of what lies or stands on the land for somebody to take.
func _to_take() -> Array:
	var out: Array = []
	for c in chest_plan + find_plan + stash_plan + (den_plan.get("caches", []) as Array):
		var t = c if c is Vector2i else c.get("tile")
		if t is Vector2i:
			out.append(t)
	for k in pages_plan:
		if pages_plan[k] is Vector2i:
			out.append(pages_plan[k])
	return out


## The tall pieces that the places stand themselves in the open where a chest may be behind them (chests_aside.gd).
func _own_pieces() -> Array:
	var out: Array = []
	if cairn_plan.get("ok", false):
		out.append(ChestsAside.piece("cairns/cairns.json", "carved", (Vector2(cairn_plan["stone"]) + Vector2(0.5, 0.6)) * 32.0))
	if gorge_plan.get("ok", false):
		out.append(ChestsAside.piece("gorge/gorge.json", "great", (Vector2(gorge_plan["great"]) + Vector2(0.5, 0.75)) * 32.0))
	var camp: Dictionary = watchpost_plan.get("camp", {})
	if camp.has("cart"):
		out.append(ChestsAside.piece("watchpost/watchpost.json", "cart", (Vector2(camp["cart"]) + Vector2(0.5, 0.8)) * 32.0))
	return out


## Every tile that something stands on or is somebody's, for a chest that steps aside to keep clear of.
func _stood_on() -> Array:
	var out: Array = []
	for t in _to_take():
		if not chest_plan.any(func(c): return c["tile"] == t):
			out.append(t)
	for s in station_spots + waystone_plan + (quarry_plan.get("kegs", []) as Array) + (gorge_plan.get("bells", []) as Array) + (cairn_plan.get("loose", []) as Array) + (spark_plan.get("spots", []) as Array):
		if s is Dictionary and s.get("tile") is Vector2i:
			out.append(s["tile"])
	for k in ["pip", "roost", "stone"]:
		if (folk_plan.get(k, {}) as Dictionary).get("tile") is Vector2i:
			out.append(folk_plan[k]["tile"])
	for t in [cairn_plan.get("stone"), (cairn_plan.get("vault", {}) as Dictionary).get("front"), gorge_plan.get("great"), (gorge_plan.get("alcove", {}) as Dictionary).get("front"),
			(watchpost_plan.get("cellar", {}) as Dictionary).get("front"), deep_plan.get("front"), den_plan.get("mouth")]:
		if t is Vector2i:
			out.append(t)
	out.append_array((watchpost_plan.get("camp", {}) as Dictionary).values())
	out.append_array(quarry_plan.get("fall", []))
	out.append_array(FaultPlan.ways(fault_plan).keys())
	var ground: Array = []
	if watchpost_plan.get("ruin") is Rect2i:
		ground.append(watchpost_plan["ruin"])
	if cairn_plan.get("grid") is Vector2i:
		ground.append(Rect2i((cairn_plan["grid"] as Vector2i) - CairnPlan.HALF, CairnPlan.HALF * 2 + Vector2i.ONE))
	for s in sites_plan.get("sites", []):
		ground.append(SitesPlan.ground(s["kind"], s["tile"], s["flip"]))
	for r: Rect2i in ground:
		for y in range(r.position.y, r.end.y):
			for x in range(r.position.x, r.end.x):
				out.append(Vector2i(x, y))
	out.append_array(map.tidy.keys())
	return out


## The tiles players have built on in a world that was played before, and those where rock has slid down since the land
## was made (`apply_changes` lays it later), with one round each.
func _built_on(fits: bool) -> Dictionary:
	if not fits:
		return {}
	var out: Dictionary = DeepPlan.used(world_save, false)
	if world_save.get("filled") is Array:
		for v in world_save["filled"]:
			if v is Array and v.size() == 2 and (v[0] is int or v[0] is float):
				for y in range(-1, 2):
					for x in range(-1, 2):
						out[LandMap.tile(int(v[0])) + Vector2i(x, y)] = true
	return out


## What the Forge Sparks' pockets keep clear of: the chests, the caches, the Fault's way, the Deep Quarry, the small
## sites, the streams' falls and the keepers' tongs. (Granite is on the land by
## then: spark_plan.gd keeps off it by itself.)
func _spark_clear(chest_tiles: Array) -> Array:
	var out: Array = chest_tiles.duplicate()
	for c in den_plan.get("caches", []):
		if c is Vector2i:
			out.append(c)
		elif c is Dictionary and c.get("tile") is Vector2i:
			out.append(c["tile"])
	for t in FaultPlan.ways(fault_plan):
		out.append([t, 4.0])                 # (the crack, its rockfall and the altar ground)
	if deep_plan.get("ok", false):
		out.append([deep_plan["middle"], DeepPlan.ROUND + float(DeepPlan.RING) + 5.0])     # (the Wyrm's round and its shell)
		out.append([deep_plan["front"], 8.0])        # (before the sealed shaft)
		for t in deep_plan["way"]:
			out.append([t, 6.0])
	out.append_array(SitesPlan.clear_of(sites_plan))          # (the small sites and the streams' falls)
	out.append_array(Errands.clear_of(map))           # (the keepers' tongs)
	return out


## What the accessory stashes keep clear of besides the tiles already spoken for: all that the Sparks keep clear of, the
## Sparks themselves (where a saved world has them, and every place one could be), the mites' nests and the trees that a
## new world was given near the cave.
func _stash_clear(chest_tiles: Array) -> Array:
	var out := _spark_clear(chest_tiles)
	for s in spark_plan.get("spots", []):
		out.append(s["tile"])
	out.append_array(_saved_sparks())
	for n in mite_plan:
		out.append(n["home"])
	for t in home_trees:
		out.append([Vector2(t[1], t[2]) / 16.0, 4.0])
	return out


## Where a saved world's own Forge Sparks lie: tiles.
func _saved_sparks() -> Array:
	var kept = world_save.get("sparks")
	if not (kept is Dictionary and kept.get("spots") is Array):
		return []
	return (kept["spots"] as Array).filter(func(s): return s is Array and s.size() >= 2 and (s[0] is float or s[0] is int) and (s[1] is float or s[1] is int)) \
			.map(func(s): return Vector2i(int(s[0]), int(s[1])))


## The rock the Hound Den's mouth leaves alone, besides what is built: a Forge Spark's pocket (every place one
## could be, and where a saved world has them), a mites' nest and its vein, the rocks a stash is tucked in under. Three
## tiles stay standing round each.
func _den_clear(fits: bool) -> Dictionary:
	var out := _built_on(fits)
	var round: Array = []                # [tile, how far each way]
	for s in spark_plan.get("spots", []):
		round.append([s["tile"], 1 + 3])
	for t in _saved_sparks() if fits else []:
		round.append([t, 1 + 3])
	for n in mite_plan:
		round.append([n["ore"], Mites.VEIN + 3])
		round.append([n["home"], 3])
	for s in stash_plan:
		round.append([s["tile"], 3])
	for r in round:
		for y in range(-r[1], r[1] + 1):
			for x in range(-r[1], r[1] + 1):
				out[Vector2i(r[0]) + Vector2i(x, y)] = true
	return out


## The Forge Sparks and the ember fall (scripts of their own): made once everybody has their hands.
func _add_delver() -> void:
	delver = Delver.new()
	delver.name = "Delver"
	delver.game = self
	delver.map = map
	delver.players = players
	add_child(delver)
	delver.setup(world, world_save)
	for p in players:
		p.delver = delver


## The stashes, and what fills the long empty stretches.
func _add_fillers() -> void:
	stashes = Stashes.new()
	stashes.name = "Stashes"
	stashes.game = self
	stashes.map = map
	stashes.world = world
	stashes.players = players
	add_child(stashes)
	stashes.setup(stash_plan)
	beacons = Beacons.new()
	cracks = Cracks.new()
	for n in [beacons, cracks]:
		n.game = self
		n.map = map
		n.land = land
		n.world = world
		n.players = players
		add_child(n)
	beacons.name = "Beacons"
	cracks.name = "Cracks"
	beacons.setup(beacon_plan)
	cracks.setup(crack_plan)
	scenes = Scenes.new()
	scenes.name = "Scenes"
	scenes.game = self
	scenes.map = map
	scenes.world = world
	scenes.players = players
	scenes.walks = long_walks
	add_child(scenes)
	scenes.setup(world_save.get("scenes"))


func _tick_fillers(delta: float) -> void:
	if split != null:
		split.tick(delta)
	if rival != null:
		rival.tick(delta)
	for n in [streams, beacons, cracks, scenes]:
		if n != null:
			n.tick(delta)


## Who takes the Memory you drop (memory_rival.gd): once it is known which goblins are whose.
func _add_rival() -> void:
	if levels == null or foes == null:
		return
	rival = MemoryRival.new()
	rival.name = "Rival"
	for k in ["map", "players", "foes", "levels"]:
		rival.set(k, get(k))
	rival.game = self
	add_child(rival)
	rival.setup(world_save.get("rival"))


func _add_biomes() -> void:
	biomes = Biomes.new()
	biomes.name = "Biomes"
	add_child(biomes)
	biomes.setup(self, biome_plan)


## What asks everything else for its place: the goblins' split, whoever takes your Memory, then the forest's edges and life (a forest opened with the world).
func _add_last() -> void:
	_add_split()
	_add_rival()
	biomes.edges()
	biomes.enliven()


## The goblins after Rattlecrown (goblin_split.gd): last of all, for it asks everything else whose ground is whose.
func _add_split() -> void:
	if crown == null or not crown.ok():
		return
	split = GoblinSplit.new()
	split.name = "Split"
	for k in ["map", "world", "players", "foes", "crown"]:
		split.set(k, get(k))
	split.game = self
	add_child(split)
	split.setup(world_save.get("split"), relaid)
	split.stall.closed.connect(func(_i):
		_swallow_presses()
		save_after_screen())


## What is out in the open: the Forge Sparks, and the embers that fall by night.
func _add_open_things() -> void:
	sparks = ForgeSparks.new()
	sparks.name = "ForgeSparks"
	sparks.game = self
	sparks.map = map
	sparks.land = land
	sparks.world = world
	sparks.players = players
	add_child(sparks)
	sparks.setup(spark_plan, world_save.get("sparks"), not relaid)
	sparks.arrive()
	ember_fall = EmberFall.new()
	ember_fall.name = "EmberFall"
	ember_fall.game = self
	ember_fall.map = map
	ember_fall.world = world
	ember_fall.players = players
	ember_fall.on = with_events
	add_child(ember_fall)


func _ready() -> void:
	begin()
	# (What holds for the whole game while this one is open is set here and not in `begin`, because `_exit_tree` puts it
	# back: a world given up while it was still loading, a friend having dropped out, never comes this far.)
	_rules()
	Art.solid_backings = true          # (the HUD's backings are solid over the Highlands' busy ground: version 66)
	if keeper != null:
		keeper.hold()
	if map == null:
		lay_land()
	_make_world()
	land = LandView.new()
	land.map = map
	land.world = world
	land.rig = rig
	land.ready_made = first_view         # (the first view's pictures, where the loading screen painted them: version 141)
	first_view = {}
	add_child(land)
	snowfall = Snow.new()
	snowfall.name = "Snowfall"
	snowfall.map = map
	snowfall.rig = rig
	add_child(snowfall)
	_add_players(map.spawn * TILE)
	land.players = players
	solid = LandSolid.new()
	solid.name = "LandSolid"
	add_child(solid)
	solid.setup(map, players, world.get_world_2d().space)
	land.solid = solid
	for i in players.size():
		players[i].face_dir = Vector2.DOWN
		players[i].auto_respawn = true
		players[i].spawn_point = players[i].position
		players[i].light.enabled = false      # the small light everyone carries in the cave: it is daylight out here
	_arm()
	for i in players.size():
		ahead_all.call_deferred(i)            # (once everything they carry is there)
	tools = Tools.new()
	tools.game = self
	tools.map = map
	tools.land = land
	tools.players = players
	add_child(tools)
	tools.date_felled()                       # (trees felled in a world saved before version 133 start their wait now)
	tools.own_stumps()                        # (and their stumps become their trees' own: version 138)
	for p in players:
		p.input.tools = true                  # the equipment bar: C, the wheel, Select and the cross step along it
	foes = Foes.new()
	foes.game = self
	foes.map = map
	foes.world = world
	foes.players = players
	foes.on = with_foes
	add_child(foes)
	foes.setup()
	Heard.clear()
	herd = Herd.new()
	herd.map = map
	herd.land = land
	herd.nav = foes.nav
	herd.world = world
	herd.players = players
	add_child(herd)
	herd.setup(herd_plan + Critters.perched(map))
	critters = Critters.of(self)
	if crown_plan.get("ok", false):
		# Who lives in the Scrapyard's rooms joins the land's groups. They wake only while somebody is inside its walls.
		for g in crown_plan["groups"]:
			var its: Dictionary = (g as Dictionary).duplicate()
			its["id"] = foes.plan.size()
			foes.plan.append(its)
		var yard: Rect2i = crown_plan["yard"]
		foes.yard = Rect2(Vector2(yard.position) * TILE, Vector2(yard.size) * TILE)
		# The Crane Yard's scrap piles, for its slingers to throw from behind: [their middle (world units), half wide].
		for c in crown_plan["cover"]:
			foes.cover_extra.append([((c[0] as Vector2) - Vector2(0, 6)) * Art.PIXEL, float(c[1]) * Art.PIXEL])
	for g: Dictionary in way_groups:
		g["id"] = foes.plan.size()
		foes.plan.append(g)
	loot = Loot.new()
	loot.game = self
	loot.map = map
	loot.world = world
	loot.players = players
	loot.tools = tools
	loot.nav = foes.nav
	add_child(loot)
	loot.setup(chest_plan)
	if not world_save.is_empty() and not new_world and not relaid:
		loot.set_opened(world_save.get("chests"))
		loot.set_left(world_save.get("chest_left"))
		loot.set_mined(world_save.get("mined"))         # (the land's chests taken up with the pickaxe: version 97)
	if not world_save.is_empty() and not new_world:
		loot.drops.set_data(world_save.get("drops"))    # (what lies on the ground: version 120)
	if not world_save.is_empty() and not new_world:
		loot.set_blanks_found(world_save.get("blanks"))
		loot.set_forge_data(world_save.get("forge"))    # (what was handed in at this world's forge: version 125)
		loot.set_stores(world_save.get("stores"))       # (the chests put down at the base, with what is in them: kept when the land is laid out again)
	levels = Levels.new()
	levels.game = self
	levels.map = map
	levels.players = players
	levels.loot = loot
	add_child(levels)
	if players.size() > 1:
		downed = Downed.new()
		downed.name = "Downed"
		downed.game = self
		downed.players = players
		add_child(downed)
		downed.setup()
		rig.others = []      # (online: while you lie there you see yourself and whoever comes, not your friend far off)
	if not world_save.is_empty() and not new_world:
		# The squad's level is the world's whatever has become of its land. The Memory that lay where somebody fell
		# stays only if the land is still the land they fell on.
		var kept := world_save.duplicate()
		if relaid:
			kept.erase("markers")
		levels.set_world_data(kept)
	# The Accessory Satchel.
	gear = Gear.new()
	gear.game = self
	gear.map = map
	gear.players = players
	gear.tools = tools
	gear.levels = levels
	add_child(gear)
	if not world_save.is_empty() and not new_world and not relaid:
		gear.set_world_data(world_save)
	# Pip, his cage, the quests and the waystone.
	folk = Folk.new()
	folk.game = self
	folk.map = map
	folk.world = world
	folk.players = players
	folk.tools = tools
	folk.loot = loot
	folk.foes = foes
	add_child(folk)
	folk.setup(folk_plan)
	if not world_save.is_empty() and not new_world:
		folk.set_world_data(world_save)
	# Rattlecrown: his gate, his throne, the horn and the fight.
	crown = Crown.new()
	crown.game = self
	crown.map = map
	crown.world = world
	crown.players = players
	crown.tools = tools
	crown.loot = loot
	crown.foes = foes
	crown.folk = folk
	add_child(crown)
	crown.setup(crown_plan)
	if not world_save.is_empty() and not new_world:
		crown.set_world_data(world_save)
	# The smelter, the workbench and the anvil (version 86).
	stations = Stations.new()
	stations.name = "Stations"
	stations.game = self
	stations.map = map
	stations.land = land
	stations.tools = tools
	stations.gear = gear
	stations.players = players
	add_child(stations)
	stations.screen.closed.connect(_station_closed)
	# Base building (build.gd): what the players built stands again, from the world's save. Before the land is first
	# painted (its floors are in the land's pictures), after tools, the enemies' way-finding and stations.
	homes = Build.new()
	homes.name = "Build"
	homes.game = self
	homes.map = map
	homes.land = land
	homes.tools = tools
	homes.players = players
	homes.world = world
	add_child(homes)
	if not world_save.is_empty() and not new_world:
		homes.set_data(world_save.get("built"))
	_make_farm()
	brews = Brews.new()
	brews.name = "Brews"
	brews.game = self
	brews.map = map
	brews.land = land
	brews.tools = tools
	brews.players = players
	add_child(brews)
	brews.setup()
	# The night (version 73): what the dark does to the land's enemies, and the packs that hunt in it.
	night = Night.new()
	night.game = self
	night.foes = foes
	night.map = map
	night.players = players
	add_child(night)
	# The land's events (version 74): now and then a rockslide in a narrow way, and on some nights embers on the moor.
	events = Events.new()
	events.game = self
	events.map = map
	events.world = world
	events.players = players
	events.on = with_events
	add_child(events)
	# Which free ground hangs together, for the enemies' way-finding: worked out now, with every gate and barred door
	# in place, while the world is still being opened, and not in the middle of the first fight (it takes a tenth of
	# a second on a land this big).
	if not foes.nav.labels_ok:
		foes.nav.labels()
	# The map: the small one in the corner, the whole one on M (version 56).
	charts = Charts.new()
	charts.game = self
	charts.map = map
	charts.players = players
	charts.rig = rig
	charts.can_swap = can_swap
	charts.swap_tapped.connect(_stick_tapped)     # (version 138: a tap of the right stick swaps, a hold is the map)
	charts.nav = foes.nav
	if not world_save.is_empty() and not new_world and not relaid:
		charts.set_world_data(world_save)
	add_child(charts)
	if folk != null:
		folk.chart = charts
	rig.set_limits(Rect2(Vector2(map.region.position) * TILE, Vector2(map.region.size) * TILE), 0.0)
	rig.snap()
	_add_biomes()
	# The first view's pictures were painted from the land as `lay_land` left it. If anything since has changed what a
	# painter reads (nothing does today), they are thrown away and the view paints its own, as it always did.
	if not land.ready_made.is_empty() and map.mark() != _laid:
		land.ready_made.clear()
	first_view_used = land.ready_made.size()
	solid.settle()
	land.prime()
	first_view_used -= land.ready_made.size()      # (those nobody wanted stay behind: none, if the camera starts where it was thought to)
	land.ready_made.clear()
	# The cave mouth, set into the hill north of the clearing.
	var mouth_feet := Vector2(map.mouth.x * 16 + 8, (map.mouth.y + 1) * 16)
	land.stand("cave_mouth", mouth_feet)
	# The light (version 68): when night falls, the forge's light spills out of the cave mouth, and the Roost's fire
	# lights the camp.
	LandLight.extra = [{"x": mouth_feet.x, "y": mouth_feet.y + 2.0, "r": LandLight.MOUTH_REACH, "night": true, "strength": 0.67}]
	if folk != null:
		var fire: Vector2 = folk.fire_feet() / Art.PIXEL
		LandLight.extra.append({"x": fire.x, "y": fire.y - 3.0, "r": LandLight.FIRE_REACH, "night": true, "fire": true})
		Foe.fires = [folk.fire_feet()]     # the slingers there sit round it while they have seen nobody (version 79)
	interactables.append({"at": mouth_feet * Art.PIXEL + Vector2(0, 26), "radius": 74.0, "lift": 86.0, "text": "Use the forge",
		"words": func(i): return forge_words(i), "can": func(_i): return true, "use": func(i): _use_forge(i)})
	if stations != null:
		stations.setup(station_spots, null if new_world else world_save.get("station_steps"))
	# The keepers' finds (version 110): the Wider thread at the Watchpost, the Split thread in the Old Quarry's cut, the
	# Shale Limbs in Echo Gorge.
	finds = Finds.new()
	finds.name = "Finds"
	finds.game = self
	finds.world = world
	finds.players = players
	add_child(finds)
	finds.setup(find_plan)
	quarry = Quarry.new()
	quarry.name = "Quarry"
	quarry.game = self
	quarry.map = map
	quarry.world = world
	quarry.players = players
	add_child(quarry)
	quarry.setup(quarry_plan)
	quarry.set_world_data(world_save)
	watchpost = Watchpost.new()
	watchpost.name = "Watchpost"
	watchpost.game = self
	watchpost.map = map
	watchpost.world = world
	watchpost.players = players
	add_child(watchpost)
	watchpost.setup(watchpost_plan)
	watchpost.set_world_data(world_save)
	den = Den.new()
	den.name = "Den"
	den.game = self
	den.map = map
	den.world = world
	den.players = players
	add_child(den)
	den.setup(den_plan)
	den.set_world_data(world_save)
	gorge = Gorge.new()
	gorge.name = "Gorge"
	gorge.game = self
	gorge.map = map
	gorge.world = world
	gorge.players = players
	add_child(gorge)
	gorge.setup(gorge_plan)
	gorge.set_world_data(world_save)
	cairns = Cairns.new()
	cairns.name = "Cairns"
	cairns.game = self
	cairns.map = map
	cairns.world = world
	cairns.players = players
	add_child(cairns)
	cairns.setup(cairn_plan)
	cairns.set_world_data(world_save)
	fault = Fault.new()
	fault.name = "Fault"
	fault.game = self
	fault.map = map
	fault.world = world
	fault.players = players
	add_child(fault)
	fault.setup(fault_plan)
	fault.set_world_data(world_save)
	deep = DeepQuarry.new()
	deep.name = "DeepQuarry"
	deep.game = self
	deep.map = map
	deep.world = world
	deep.players = players
	add_child(deep)
	deep.setup(deep_plan)
	deep.set_world_data(world_save)
	pages = Pages.new()
	pages.name = "Pages"
	pages.game = self
	pages.map = map
	pages.world = world
	pages.players = players
	add_child(pages)
	pages.setup(pages_plan)
	pages.set_world_data(world_save)
	_add_fillers()
	dowsing = Dowsing.new()
	dowsing.name = "Dowsing"
	dowsing.game = self
	dowsing.players = players
	add_child(dowsing)
	mites = Mites.new()
	mites.name = "Mites"
	mites.game = self
	mites.map = map
	mites.land = land
	mites.foes = foes
	mites.players = players
	add_child(mites)
	mites.setup(mite_plan)
	mites.set_world_data(world_save)
	light_on = GreenwoodLight.new()
	light_on.name = "GreenwoodLight"
	light_on.game = self
	light_on.map = map
	light_on.loot = loot
	light_on.folk = folk
	light_on.players = players
	add_child(light_on)
	light_on.setup()
	light_on.set_world_data(world_save)
	sites = Sites.new()
	sites.name = "Sites"
	sites.game = self
	sites.map = map
	sites.world = world
	sites.players = players
	add_child(sites)
	sites.setup(sites_plan)
	sites.set_world_data(world_save if not relaid else {})
	streams = Streams.new()
	streams.name = "Streams"
	streams.game = self
	streams.map = map
	streams.world = world
	streams.players = players
	add_child(streams)
	streams.setup(sites_plan)
	errands = Errands.new()
	errands.name = "Errands"
	errands.game = self
	errands.map = map
	errands.world = world
	errands.players = players
	add_child(errands)
	errands.setup()
	errands.set_world_data(world_save)
	if folk != null:
		waystones = Waystones.new()
		waystones.name = "Waystones"
		waystones.game = self
		waystones.folk = folk
		waystones.map = map
		waystones.players = players
		add_child(waystones)
		waystones.setup(waystone_plan)
	_make_ui()
	hud.mode = "highlands"
	hud.under_bar = Levels.BAR_DROP           # the Memory bar is right under the health bar
	hall = ForgeHall.new()
	hall.levels = levels
	hall.folk = folk
	hall.loot = loot
	hall.weapon_name = func(i): return str(builds[i].weapon()) if i >= 0 and i < builds.size() else "weapon"
	hall.players = players
	add_child(hall)
	hall.weapons.connect(_open_weapons)
	hall.closed.connect(_hall_closed)
	hall.travel.connect(_hall_travel)
	room = ForgeRoom.new()
	room.game = self
	room.players = players
	room.rig = rig
	add_child(room)
	if gear != null:
		packs = PackScreen.new()
		packs.game = self
		packs.gear = gear
		packs.tools = tools
		packs.loot = loot
		packs.players = players
		add_child(packs)
		packs.closed.connect(_packs_closed)
	music = Music.new()
	add_child(music)
	tunes = Tunes.new(self, music)      # (version 136: the Highlands' own music; it starts once the land is up)
	hud.show_weapon = can_swap
	build_menu.hotkey = false
	build_menu.sandbox = false
	pause_menu.pad_start = true
	ui = CaveUi.new()
	add_child(ui)
	ui.cam = rig.camera
	ui.hint_w = Crown.TIP_W                   # a tip stays between the corners' bars and the quests
	ui.covered = _covered
	_add_delver()
	_load_hands()
	built_back = homes.give_back()       # (now that everybody has their inventory: what no longer fits a land laid out again)
	_who_has_what()
	_add_open_things()
	_add_last()
	loot.forge_arrive()                       # (what this world's forge was upgraded with is theirs here, and what another world's was is not: versions 125, 126)
	_make_note()
	pause_menu.opened.connect(save_after_screen)
	pause_menu.opened.connect(screens_changed)      # (version 135: no "press" prompt under the pause menu)
	pause_menu.resumed.connect(screens_changed)
	build_menu.opened.connect(screens_changed)     # (and none under the forge's new look)
	build_menu.closed.connect(screens_changed)
	for s in [hall, folk.shop if folk != null else null, waystones.screen if waystones != null else null,
			stations.screen if stations != null else null, errands.smith.screen if errands != null else null, split.stall if split != null else null]:
		if s != null:
			s.root.visibility_changed.connect(screens_changed)      # (nor under the menus made of their own station: version 160)
	charts.screen.visibility_changed.connect(screens_changed)       # (nor under the whole map)
	pause_menu.quitting.connect(save_now.bind(true))
	if welcome:
		ui.fade = 1.0
		ui.fade_color = Color(1.0, 0.98, 0.9)
		ui.fade_in(1.2)
		if relaid:
			ui.card(str(world_save.get("name", "This world")), "This world was saved by an older version of the game, which made the land differently. %s\nIts land has been laid out again from its number: what was dug and felled in it before is gone, and its chests are full again.\nYour character has kept everything: inventory, satchel, threads and coins. So has the squad's level.%s\n\nWorld number %d" % [WorldGen.NEWS, "\n" + built_back if built_back != "" else "", world_seed])
		elif world_save.is_empty() or new_world:
			ui.card("The Greystone Highlands", welcome_text())
	# A new character and a new world are on the disk from the first moment, not from the first autosave. A save
	# that was just read is not written again until something in it changes, or until you leave.
	for pair in _saves_now():
		if not (pair[1] as Dictionary).get("unsaved", false) and built_back == "":     # (pieces given back: both saves are written now)
			_saved_text[str(pair[1].get("id", ""))] = _meat(pair[1])
	save_now(false, false)
	if not unreadable.is_empty():
		save_word = "Some of a saved weapon could not be read: " + ", ".join(unreadable)
		save_failed = true
		save_note = 8.0


## The wee farm (farm.gd), as the world's save has it: before the land is first painted, as what was built.
func _make_farm() -> void:
	farm = Farm.new()
	farm.name = "Farm"
	farm.game = self
	farm.map = map
	farm.land = land
	farm.tools = tools
	farm.players = players
	farm.world = world
	add_child(farm)
	farm.setup()
	tools.farm = farm
	if not world_save.is_empty() and not new_world:
		farm.set_data(world_save.get("farm"))


## What the card you arrive to says.
func welcome_text() -> String:
	var pad: bool = players[0].input.on_pad()
	var kept := "A new land, laid out differently every time."
	if not world_save.is_empty():
		kept = "A new land. The game saves by itself: your character, and what you dig and fell here."
	if Net.online():
		kept = "A new land, for the two of you. The game saves by itself: the land on the host's computer, each character on its own."
	return "%s\nYou carry a shoddy pickaxe, a shoddy axe and a builder's tool. %s uses the one you have picked, on what you aim at. %s picks the next. %s opens your inventory.\nThe hills round the cave are safe. Farther out, hounds and goblins have made the land theirs, and there are chests to find.\nWhat you kill, mine and chop gives Memory. Take it to your forge at the cave mouth: it raises the squad's level.\n\nWorld number %d" \
		% [kept, "X" if pad else "The left mouse button", "Select" if pad else "C", "A click of the left stick" if pad else "Tab", world_seed]


## Leaving, whichever way (back to the title, or the game closing): everything is saved. And the players' controls
## go on to other places (back down to the cave): there, the attack button is not a tool's.
## Version 56, after Darren's first long play (24 November): "player is far too big, bigger than the walls atm",
## "damage is also too high across the board and character speed seems quite fast so kiting is easy". Claude's
## reading and numbers: the player drawn three quarters the size (their swing reaches as much less, their body
## takes up as much less room), walking three quarters as fast (a hound running at you now catches you), and
## every blow doing 70% of what it did, the squad's and the enemies' alike (traps and falls too), so fights last
## longer both ways. Here only: the cave and the arena keep what they had.
static var PLAYER_SIZE := 0.75
## Version 172 (Darren, 29 December 2026: "i still think movement speed is too high, with feathered boots your way too
## fast"): 143 world units a second, 165 before; a tile is 32. What runs from you is slower by as much (Claude's).
static var PLAYER_PACE := 0.65
static var DAMAGE_DEALT := 0.7
static var DAMAGE_TAKEN := 0.7


func _rules() -> void:
	HudScript.new_look = true           # (version 92: the new HUD, for one player; hud.gd)
	PlayerScript.SIZE = PLAYER_SIZE
	PlayerScript.PACE = PLAYER_PACE
	PlayerScript.HURT_SHARE = DAMAGE_TAKEN
	SwingBuild.DAMAGE_SHARE = DAMAGE_DEALT


## (Down in the forge room it is their double that walks.)
func _walkers() -> Array:
	return range(players.size()).map(func(i): return [i, room.doubles.get(i, players[i]) if room != null else players[i]])


func ground_under(p) -> String:
	if room != null and room.doubles.values().has(p):
		return "step_rock"
	return Footsteps.on_land(map, p.global_position, streams, farm.beds if farm != null else {})


## Where this computer's players hear the recorded sounds from (sounds.gd): down in the forge room, from there.
func _ears() -> Array:
	if Net.online():
		return [Sfx.ears]
	var out: Array = []
	for i in players.size():
		var p = room.doubles.get(i, players[i]) if room != null else players[i]
		if is_instance_valid(p):
			out.append(p.global_position)
	return out


func _exit_tree() -> void:
	save_now(true, false)      # (first of all: what is put back below, the time of day too, is part of a world's save)
	Sfx.ears = Vector2.INF
	Sounds.ears = []
	Art.solid_backings = false
	HudScript.new_look = false
	HudScript.covered = false
	HudScript.belt_up = false
	LandLight.reset()
	Foe.fires = []
	PlayerScript.SIZE = 1.0
	PlayerScript.PACE = 1.0
	PlayerScript.HURT_SHARE = 1.0
	SwingBuild.DAMAGE_SHARE = 1.0
	if keeper != null:
		keeper.end()
	for p in players:
		if is_instance_valid(p) and p.input != null:
			p.input.tools = false


## A tile was dug (tools.gd). If it was under a veil, the place hidden in the rock is found (version 72; Darren, 28
## November: "the chest area would be covered in FOW and then when u mine the entrance the FOW lifts"): all of it is
## there at once, on the screen, on the maps and for the enemies' way-finding, and a hidden room's chest with it.
func dug_at(tile: Vector2i) -> void:
	if homes != null:
		homes.dug(tile)            # (a wall on the rock, and the torches on it, drop as items: base building)
	if sparks != null:
		sparks.dug(tile)
	if cracks != null:
		cracks.dug(tile)
	if biomes != null:
		biomes.dug(tile)
	var v := map.veil_at(tile.x, tile.y)
	if v >= 0:
		find_room(v)


## Lifts veil v. False if there is none, or it was lifted already.
func find_room(v: int) -> bool:
	if land != null:
		land.hold()                # (no picture is being painted while the land changes)
	if not map.unveil(v):
		return false
	var veil: Dictionary = map.veils[v]
	var tiles: PackedInt32Array = veil["tiles"]
	if land != null:
		land.room_found(map.veil_chunks(v), tiles)
	if foes != null and foes.nav != null:
		for t in veil["things"]:
			foes.nav.stood(t)
		for i in tiles:
			foes.nav.tile_changed(LandMap.tile(i))
	if homes != null:
		homes.opened(Array(tiles).map(func(i): return LandMap.tile(i)))
	var chests: int = loot.uncover() if loot != null else 0
	if loot != null:
		loot.say(ROOM_FOUND if bool(veil["hidden"]) or chests > 0 else HOLLOW_FOUND)
	Sfx.play(self, "rumble", -14.0, 1.4)
	if bool(veil["hidden"]):
		Sfx.play(self, "pickup", -9.0, 0.8)
	return true


const ROOM_FOUND := "A hidden room!"
const HOLLOW_FOUND := "A hollow in the rock."


## Empty hands (version 71): the inventory's Equipment page takes the weapon out of the hand and puts it back.
## Taken off, the weapon is not lost or changed: it waits on that page, and the forge still works on it.
func hands_empty(i: int) -> bool:
	return i >= 0 and i < bare.size() and bool(bare[i])


func set_hands_empty(i: int, empty: bool) -> void:
	if i < 0 or i >= players.size():
		return
	while bare.size() <= i:
		bare.append(false)
	bare[i] = empty
	players[i].set_weapon(weapon_stats(i))


func weapon_stats(i: int) -> Dictionary:
	return {} if hands_empty(i) else builds[i].compute()


## (game_base.gd) A saved character's own look and name.
func looks_of(i: int) -> Dictionary:
	var c: Dictionary = characters[i] if i < characters.size() else {}
	return super(i) if c.is_empty() else {"look": Look.clean(c.get("look"), CHARACTERS[i % CHARACTERS.size()]), "name": Look.clean_name(str(c.get("name", "")))}


## (game_base.gd) Up here the tools on the belt too.
func ahead_all(i: int) -> void:
	super(i)
	if tools != null and i < tools.hands.size():
		for name in tools.belt_sheets(i):
			look_ahead.want([name], {})            # (`move_sheet` looks at the drawn one to see that it is there)
			look_ahead.want([name], players[i].look)


## What everyone holds. A saved character: what its save says. Straight from the cave: the weapon they built there.
## A new character made on the pick screen (and anyone who is not saved): since version 103 the tin weapons the cave
## hands out, all four, each with its first rune, owning only their parts (SwingBuild.TIN_KIT; fix list group 6, Claude's
## choice). Until then it was the arena's iron test weapons with every part; a character saved that way keeps them.
func _arm() -> void:
	var got: Array = carry.get("builds", [])
	while characters.size() < players.size():
		characters.append({})
	for i in players.size():
		var c: Dictionary = characters[i]
		if c.get("weapons") is Dictionary:
			for problem in builds[i].from_save(c["weapons"], true):
				unreadable.append(str(problem))
			builds[i].changed.emit()
			# (Parts from before the 9 December plan become what they are now, version 121: SwingBuild.renew.)
			var parts = c.get("owned")
			owned.append(SwingBuild.renew_owned(parts as Array, true) if parts is Array else null)
			players[i].with_spirit = bool(c.get("spirit", true))
			swaps.append(bool(c.get("swap", false)))
		elif i < got.size() and SwingBuild.valid_data(got[i]):
			# (Version 121: the cave's plain end parts are the anvil's tin ones up here, at once, as a saved character's
			# are when it is read: what you hold when you arrive is what you hold when you come back.)
			builds[i].set_data(SwingBuild.renew_data(got[i], true))
			builds[i].changed.emit()
			var brought = (carry.get("owned", []) as Array)[i] if i < (carry.get("owned", []) as Array).size() else null
			owned.append(SwingBuild.renew_owned(brought as Array, true) if brought is Array else null)
			players[i].with_spirit = bool((carry.get("spirit", []) as Array)[i]) if i < (carry.get("spirit", []) as Array).size() else true
			swaps.append(false)
		else:
			var kit: Dictionary = SwingBuild.TIN_KIT
			builds[i].set_data((kit["sword"] as Array).duplicate(true))
			builds[i].stowed["bow"] = (kit["bow"] as Array).duplicate(true)
			builds[i].stowed["hammer"] = (kit["hammer"] as Array).duplicate(true)
			builds[i].stowed["staff"] = (kit["staff"] as Array).duplicate(true)
			builds[i].changed.emit()
			owned.append(SwingBuild.kit_owned(kit))
			swaps.append(true)
	can_swap = true in swaps
	# (A found part's roll is in its id since version 121; an older character's "rolls" are let go.)
	# Empty hands (version 71): a character saved with its weapon taken off comes back that way.
	bare = []
	for i in players.size():
		bare.append(bool((characters[i] as Dictionary).get("bare", false)))
		if bare[i]:
			players[i].set_weapon(weapon_stats(i))


## Only somebody who carries all four weapons swaps between them.
func swap_weapon(i: int, to := "") -> void:
	if i >= 0 and i < swaps.size() and swaps[i]:
		if hands_empty(i) and to == "" and not players[i].is_down:
			set_hands_empty(i, false)      # (with empty hands the swap button takes the weapon back up first)
			if tools != null:
				tools.hold_weapon(i)
			Sounds.play(self, "weapon_swap", "click", -8.0)
			return
		super.swap_weapon(i, to)
		if tools != null and to == "":
			tools.hold_weapon(i)           # (the weapon swapped to is in the hand: version 96)


## Each saved character's tool belt, picked tool, inventory and backpack, its coins, Memory and kept things, its
## perks, and its satchel with what is worn in it (last: a satchel's size can hang on a perk, and what does not fit
## goes into the inventory).
func _load_hands() -> void:
	for i in players.size():
		if not characters[i].is_empty():
			tools.set_hand_data(i, characters[i])
			loot.set_purse_data(i, characters[i])
			levels.set_perks_data(i, characters[i])
			levels.hints.set_data(i, characters[i])
			if gear != null:
				gear.set_kit_data(i, characters[i])
			if brews != null:
				brews.set_data(i, characters[i])
			delver.set_data(i, characters[i])


# --- Saving -----------------------------------------------------------------------

## Player i's character as it is at this moment, for its save.
func _character_now(i: int) -> Dictionary:
	var c: Dictionary = characters[i]
	c["weapons"] = builds[i].to_save()
	# (What this world's forge lends, Twice and the active runes chosen at it, stays with the world: version 126.)
	var lent: Array = loot.forge_lent(i) if loot != null else []
	c["owned"] = (owned[i] as Array).filter(func(id): return not (id in lent)) if owned[i] is Array else null
	c.erase("rolls")
	c["spirit"] = bool(players[i].with_spirit)
	c["swap"] = bool(swaps[i])
	c["bare"] = hands_empty(i)
	c.merge(tools.hand_data(i), true)
	c.merge(loot.purse_data(i), true)
	if levels.lying(i):                      # (saved as if they had woken at the forge: levels.gd `lying`)
		c["memory"] = int(c["memory"]) - levels.fall_costs(i).x
		c["coins"] = int(c["coins"]) - levels.fall_costs(i).y
	c.merge(levels.perks_data(i), true)
	c.merge(levels.hints.data(i), true)
	if gear != null:
		c.merge(gear.kit_data(i), true)
	if brews != null:
		c.merge(brews.data(i), true)
	c.merge(delver.data(i), true)
	if not world_save.is_empty():
		c["world"] = str(world_save.get("id", ""))
	c["game"] = Version.NUMBER
	return c


## The world as it is at this moment, for its save: its number, what has been changed on its land, which of its
## chests have been opened, the squad's level, what the forge holds, the Memory lying where somebody fell, and how
## things stand with Pip, the quests and the waystone.
func _world_now() -> Dictionary:
	world_save["seed"] = world_seed
	world_save["count"] = SaveCount.NOW
	world_save["land"] = WorldGen.GEN
	world_save["form"] = map.form
	world_save["lay"] = map_lay
	world_save["stations"] = station_rule
	world_save.merge(map.changes(), true)
	world_save["chests"] = loot.opened_ids()
	world_save["uniques"] = uniques.duplicate()
	world_save["home_trees"] = home_trees.duplicate(true)
	world_save["chest_left"] = loot.left_data()
	world_save["den_mouth"] = DenPlan.data(den_plan)
	world_save["den_maze"] = DenPlan.Maze.data(den_plan.get("maze", {}))
	world_save["chests_aside"] = ChestsAside.data(chests_moved)      # (a world without it: worked out once as it opens)
	world_save["mined"] = loot.mined_ids()
	world_save["stores"] = loot.stores_data()
	world_save["drops"] = loot.drops.data()
	world_save["blanks"] = loot.blanks_found
	world_save["forge"] = loot.forge_data()
	if homes != null:
		world_save["built"] = homes.data()                   # (base building: everything the players built)
	if farm != null:
		world_save["farm"] = farm.data()
	world_save.merge(delver.world_data(), true)
	if stations != null:
		world_save.merge(stations.world_data(), true)
	world_save["day"] = snappedf(LandLight.clock, 0.1)       # (the time of day: version 73)
	world_save["age"] = snappedf(map.age, 0.1)               # (the world's clock, for what grows back: version 84)
	world_save.merge(levels.world_data(), true)
	if gear != null:
		world_save.merge(gear.world_data(), true)
	if folk != null:
		world_save.merge(folk.world_data(), true)
	if crown != null:
		world_save.merge(crown.world_data(), true)
	if quarry != null:
		world_save.merge(quarry.world_data(), true)
	if watchpost != null:
		world_save.merge(watchpost.world_data(), true)
	if den != null:
		world_save.merge(den.world_data(), true)
	if gorge != null:
		world_save.merge(gorge.world_data(), true)
	if cairns != null:
		world_save.merge(cairns.world_data(), true)
	if fault != null:
		world_save.merge(fault.world_data(), true)
	if deep != null:
		world_save.merge(deep.world_data(), true)
	if pages != null:
		world_save.merge(pages.world_data(), true)
	if stashes != null:
		world_save.merge(stashes.world_data(), true)
	for n in [beacons, cracks, scenes]:
		if n != null:
			world_save.merge(n.world_data(), true)
	if sparks != null:
		world_save.merge(sparks.data(), true)
	if light_on != null:
		world_save.merge(light_on.world_data(), true)
	if mites != null:
		world_save.merge(mites.world_data(), true)
	if sites != null:
		world_save.merge(sites.world_data(), true)
	if errands != null:
		world_save.merge(errands.world_data(), true)
	if split != null:
		world_save.merge(split.world_data(), true)
	if rival != null:
		world_save.merge(rival.world_data(), true)
	if charts != null:
		world_save.merge(charts.world_data(), true)
	if biomes != null:
		world_save.merge(biomes.world_data(), true)
	world_save["game"] = Version.NUMBER
	return world_save


## Every save in play, as it is at this moment: [[Save.WORLDS, the world], [Save.CHARACTERS, a character] ...].
func _saves_now() -> Array:
	var out: Array = []
	if not world_save.is_empty():
		out.append([Save.WORLDS, _world_now()])
	for i in mini(characters.size(), players.size()):
		if not characters[i].is_empty() and is_instance_valid(players[i]):
			out.append([Save.CHARACTERS, _character_now(i)])
	return out


## A save as it would be written, without its clock (when it was last played, and for how long): two of these are
## the same when nothing that matters has changed.
static func _meat(d: Dictionary) -> String:
	var meat := d.duplicate()
	meat.erase("played")
	meat.erase("seconds")
	meat.erase("day")          # (the time of day alone is no reason to write a save)
	meat.erase("age")          # (nor the world's clock)
	return Save.text_of(meat)


## Writes the world and everybody's character: each one only if something in it has changed since it was last
## written, so the one backup is never pushed out by a copy of the same thing. `leaving` (back to the title, the
## game closing) also writes the clock, how long it has been played, unless that save was written a moment ago.
## Returns false if something could not be written (the screen then says so, and the file that was there is left
## as it was).
func save_now(leaving := false, tell := true) -> bool:
	if tools == null or loot == null or levels == null or map == null:
		return true
	if from_online or Net.online():
		return keeper.save(leaving, tell) if keeper != null else true
	var now := Time.get_unix_time_from_system()
	var wrote := false
	var failed := ""
	for pair in _saves_now():
		var d: Dictionary = pair[1]
		var id := str(d.get("id", ""))
		var text := _meat(d)
		var same: bool = _saved_text.get(id, "") == text
		if same and not (leaving and now - float(_saved_at.get(id, 0.0)) >= SAVE_APART):
			continue
		d["played"] = now
		if Save.write(pair[0], d):
			_saved_text[id] = text
			_saved_at[id] = now
			saves_written += 1
			wrote = true
		else:
			failed = Save.trouble
	save_clock = 0.0
	if failed != "":
		save_word = failed
		save_failed = true
		save_note = 6.0
	elif wrote and tell:
		save_word = "Saved"
		save_failed = false
		save_note = SAVE_NOTE
	return failed == ""


## The clock: how long each save has been played, and the autosave.
func _process(delta: float) -> void:
	HudScript.covered = packs != null and packs.any_open()      # (version 135: the world dims under the HUD)
	HudScript.belt_up = packs != null and packs.belt_up()        # (version 141: the satchel's belt in place of the bottom bars)
	if note_panel != null and (save_note > 0.0 or note_panel.visible):
		save_note = maxf(save_note - delta, 0.0)
		note_panel.visible = save_note > 0.0
		note_panel.queue_redraw()
	if world_save.is_empty() and characters.all(func(c): return (c as Dictionary).is_empty()):
		return
	for d in [world_save] + characters:
		if not (d as Dictionary).is_empty():
			d["seconds"] = float(d.get("seconds", 0.0)) + delta
	if keeper != null:
		keeper.settle()            # (online: what was put together a moment ago is written once both are known to be the same)
		return
	save_clock += delta
	if save_clock >= AUTOSAVE:
		save_now()


## The window is being closed: save before the game goes.
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		save_now(true, false)


func _forge_done(i: int) -> void:
	super._forge_done(i)
	save_after_screen()


## What a player did in a screen of their own is saved when they close it. Online only their computer knows that it
## closed, and the two save on the same tick or not at all, so that a thing handed to a friend is never in both saves, nor in
## neither. There the save of every minute has it (scripts/net/online_save.gd).
func save_after_screen() -> void:
	if not (from_online or Net.online()):
		save_now()


## One word at the top of the screen, under the squad's level, when the game has saved (or a sentence if it could not).
func _make_note() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 6
	add_child(layer)
	note_panel = Control.new()
	note_panel.size = Vector2(640, 360)
	note_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	note_panel.visible = false
	layer.add_child(note_panel)
	note_panel.draw.connect(_draw_note)


func _draw_note() -> void:
	if save_note <= 0.0 or save_word == "":
		return
	# (While Rattlecrown's bar is up, the word "Saved" is left out: the bar has its place. A save that failed is said.)
	if crown != null and crown.fighting() and not save_failed:
		return
	var f := Art.font("Silkscreen-Regular") if not save_failed else Art.font(Art.TEXT)
	var size := 8 if not save_failed else Art.TEXT_SIZE
	var words := save_word.to_upper() if not save_failed else save_word
	var w := ceilf(f.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x)
	var alpha := clampf(save_note / 0.4, 0.0, 1.0)
	var x := floorf((640.0 - w) * 0.5)
	note_panel.draw_rect(Rect2(x - 6.0, NOTE_Y, w + 12.0, 14.0), Color(0.098, 0.078, 0.165, 0.6 * alpha))
	note_panel.draw_string(f, Vector2(x, NOTE_Y + 10.0), words, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(Color("#f06a40") if save_failed else Color("#8ba688"), alpha))


## The door by the cave opens the forge's screen where you stand (scripts/ui/forge_hall.gd). With the lab's switch at 1 it
## leads down into the forge's room instead, as it did in versions 150 to 162 (forge_room.gd: off until it is drawn anew).
func _use_forge(i: int) -> void:
	if room != null and room.wanted():
		room.enter(i)
	else:
		_open_hall(i)


## The forge's own screen for player i: at the door, or at the forge itself down in the forge room.
func _open_hall(i: int, page := "hall") -> void:
	# (Online this runs on both computers, whatever is open here: the parts carried in are the forge's on both, and the
	# screen opens on its own player's.)
	if Net.online() or not hall.is_open and not build_menu.is_open:
		var kept: Array = loot.keep_parts(i)      # (the parts carried in are the forge's now: version 137)
		if Net.away(i):
			return
		hall.open(i, page)
		if not kept.is_empty():
			hall.say(("The forge keeps the %s." % kept[0]) if kept.size() == 1 else "The forge keeps %d parts: %s." % [kept.size(), ", ".join(kept)], 5.0)


## The forge screen there has always been: weapons, runes and threads.
func _open_weapons(i: int) -> void:
	if not Net.online() or i == Net.me():
		build_menu.owned = owned[i]
	players[i].with_spirit = true
	open_forge(i)


## The forge's screen has closed: what was given and learnt there is saved. (If it closed to open the weapons, the
## save comes when those close.)
func _hall_closed(_i: int) -> void:
	_swallow_presses()
	if not build_menu.is_open:
		save_after_screen()


## Is a controller's left stick clicked in?
func _left_stick_down() -> bool:
	for device in 8:
		if Pad.pad_button(device, "inventory"):
			return true
	return false


## Is a screen open over the game (an inventory or a chest's, the whole map, the forge, Pip's shop)? Then the cave
## UI draws no "press E" prompt, which would show under its panel (the Overseer's note on version 60). Nor while the
## screen is dark (`in_the_dark`: the Overseer's note on version 145).
func _covered() -> bool:
	return in_the_dark() or (packs != null and packs.covers()) or (charts != null and charts.is_open) \
		or _own_screens().any(func(s): return s != null and s.is_open) \
		or (pause_menu != null and pause_menu.is_open())


## Is one of the Highlands' own screens open on this computer (scripts/net/net.gd `screen_up` asks)? Online its player stands
## still then (scripts/net/session.gd).
func screen_open() -> bool:
	return (packs != null and packs.any_open()) or (charts != null and charts.is_open) or _own_screens().any(func(s): return s != null and s.is_open)


## The game goes on behind an open chest, and online behind every screen. Whoever is hurt, or taken hold of, with one of
## these open has the land back at once, to see what is after them (Claude's choice). The pause menu stays: it covers nothing,
## and leaving must always work.
var _hp_was: Array[float] = []

func _look_up() -> void:
	_hp_was.resize(players.size())
	for i in players.size():
		var p = players[i]
		var taken: bool = p.is_down or p.hp < _hp_was[i] or str(p.carried) != ""
		_hp_was[i] = p.hp
		if taken:
			_shut_screens(i)


func _shut_screens(i: int) -> void:
	if Net.away(i) or not screen_open():
		return
	packs.close(i)
	if not Net.online():
		return                       # (the others stop the game: nothing can have happened behind them)
	if charts != null and charts.is_open:
		charts.close()
	for s in _own_screens():
		if s != null and s.is_open:
			s.close()


## Is player i at a chest while the game goes on (at home: online `screen_open` holds whoever is at this computer)?
func at_chest(i: int) -> bool:
	return not Net.online() and packs != null and packs.in_chest(i)


## At home, whoever has a chest open stands still and presses nothing here (player_input.gd `hush`), as online.
func _hold_still() -> void:
	if not Net.online():
		for i in players.size():
			players[i].input.menu = at_chest(i)


## Is the land hidden just now: by a fade (a fall, a journey by waystone) or by its cover while it is painted after a jump?
func in_the_dark() -> bool:
	return ui.fade > DARK_FROM or land != null and land.veiled() and land.cover() > DARK_FROM

const DARK_FROM := 0.3


## The menus made of their own station: a station's, the smith's, Pip's and the herbalist's shops, the forge's own, the waystones'.
func _own_screens() -> Array:
	var hers = biomes.herbalist() if biomes != null else null
	return [hall, folk.shop if folk != null else null, waystones.screen if waystones != null else null, stations.screen if stations != null else null,
		errands.smith.screen if errands != null else null, hers.shop if hers != null else null, split.stall if split != null else null]


## Is one of them open (version 160: a station's, the smith's, Pip's shop, the forge's own, the waystones', the whole map)?
func crafted_open() -> bool:
	for s in _own_screens():
		if s != null and s.is_open:
			return true
	return charts != null and charts.is_open


var _hidden_layers: Array = []   # (the HUD's layers hidden under the pause menu: screens_changed)


## A screen over the game was opened or closed (version 135): the world dims under the HUD while the inventory is open,
## the small map and the goal hide, the top left fades. The inventory stops the game, so nothing would be drawn
## again by itself: everything is asked to.
func screens_changed() -> void:
	_hold_still()
	HudScript.covered = packs != null and packs.any_open()
	HudScript.belt_up = packs != null and packs.belt_up()        # (version 141: the satchel's belt in place of the bottom bars)
	# Under the pause menu and its Settings, and under the forge's new look, no HUD shows (the build kit's pause.png): the layers between the world and
	# the screens are hidden while it is open and shown again after. Under the stations', the shop's, the forge's own and the waystones' too (version 160).
	var hide: bool = (pause_menu != null and pause_menu.is_open()) or (build_menu != null and build_menu.is_open) or crafted_open()
	if hide and _hidden_layers.is_empty():
		for n in find_children("*", "CanvasLayer", true, false):
			var c := n as CanvasLayer
			if c.layer >= 1 and c.layer <= 9 and c.visible:
				c.visible = false
				_hidden_layers.append(c)
	elif not hide:
		for c in _hidden_layers:
			if is_instance_valid(c):
				(c as CanvasLayer).visible = true
		_hidden_layers.clear()
	propagate_call("queue_redraw")
	if charts != null and charts.corner != null:
		charts.corner.visible = charts._corner_shown()


## Somebody has closed their inventory: what was moved is saved.
func _packs_closed(i: int, alone: bool) -> void:
	_swallow_presses(i if alone else -1)
	save_after_screen()


## Somebody has left a crafting station: what was made is saved (version 86).
func _station_closed(_i: int) -> void:
	_swallow_presses()
	save_after_screen()


## Takes the kit's scenery hares off the land, and out of its hidden rooms (version 86). Nothing random is drawn, so the
## land is otherwise the same.
static func strip_scenery_hares(m: LandMap) -> void:
	var hare := func(t): return str(t.get("n", t.get("kind", ""))) == "hare"
	m.things = m.things.filter(func(t): return not hare.call(t))
	m.animals = m.animals.filter(func(t): return not hare.call(t))
	for v in m.veils:
		for list in ["things", "animals"]:
			if (v as Dictionary).get(list) is Array:
				v[list] = (v[list] as Array).filter(func(t): return not hare.call(t))
	m.index()


## Numbers were changed in the lab: what the accessories do and how big everything is follow at once.
func lab_changed() -> void:
	_rules()           # (the Highlands' own: the player's size and pace, and how hard every blow lands)
	for p in players:
		if is_instance_valid(p):
			p.resized()
	super.lab_changed()
	LandDark.changed(land)
	if gear != null:
		for i in players.size():
			gear.settle(i)
			gear.refresh(i)


## The forge's screen sent the squad off by waystone (folk.gd does the going).
func _hall_travel(i: int) -> void:
	_swallow_presses()
	if folk != null:
		folk.go_to_stone(i)


## What the cave mouth's prompt says to player i: it tells them when they have something to do at the forge. `door` is what
## stands first: at the door it hangs on where the door leads (forge_room.gd `ON`); the forge in its room says its own.
func forge_words(i: int, door := "") -> String:
	if door == "":
		door = "Go down to the forge" if room != null and room.wanted() else "Use the forge"
	if levels == null:
		return door
	if levels.points(i) > 0 and not levels.trees_wait.shut():
		return door + ": %s to spend" % ("1 point" if levels.points(i) == 1 else "%d points" % levels.points(i))
	if levels.share(i) >= 1.0:
		return door + ": you carry enough for a level"
	if loot != null and loot.carries_thread(i):
		return door + ": the Twice thread to hand in"
	if loot != null and loot.picks(i) > 0:
		return door + ": a rune to choose"
	if loot != null and loot.any_blank(i):
		return door + ": a Blank stone to hand in"
	if sparks != null and sparks.at_forge(i):
		return door + ": %s" % ("a Forge Spark to hand in" if sparks.to_hand(i) > 0 else "a lasting boost to choose")
	return door


## Somebody fell. With a friend on their feet they lie there a while (downed.gd); otherwise they wake at the forge.
func _on_player_down(p) -> void:
	if not Net.away(players.find(p)):
		Music.sting(self, "sting_death")     # (version 136)
	if p.is_down and downed != null:
		downed.fell(players.find(p))
	else:
		woke(p)
	_shut_screens(players.find(p))       # (alone they are up again at the forge at once: `_look_up` would see nothing)


## Somebody woke at the forge: half the Memory they carried stays where they fell, and some of their coins are gone
## (levels.gd).
func woke(p) -> void:
	if levels != null:
		levels.fell(players.find(p), p.fell_at)
	# Up again at the cave mouth: the land there is painted under a dark cover (version 137: no grey ground).
	if p.auto_respawn and land != null and (not Net.online() or players.find(p) == Net.me()):
		land.jumped()


## A hound answering its pack leader's howl (scripts/foes/hound.gd asks the game for it).
func call_foe(by, kind: String):
	return foes.call_in(by, kind)


## A controller's right stick was tapped (charts.gd): its player's next weapon, where the B key would swap.
func _stick_tapped(device: int) -> void:
	if not can_swap or ui.busy_for(Net.me()):
		return
	if Net.online():
		if not Net.screen_up(get_tree()):
			Net.command(["weapon"])
		return
	for i in players.size():
		var inp = players[i].input
		if (inp.kind == "pad" and inp.device == device) or inp.kind == "any":
			if not at_chest(i):
				swap_weapon(i)
			return


func _swap_key_player() -> int:
	for i in players.size():
		var inp = players[i].input
		if inp.kind == "pad" and Pad.pad_button(inp.device, "swap_weapon"):
			return i
		if inp.kind == "kbm" and Input.is_physical_key_pressed(KEY_B):
			return i
	return 0


func _physics_process(delta: float) -> void:
	if keeper != null:
		keeper.tick()
	solid.tick()
	LandLight.tick(delta)
	# (Online: what happens far from this computer's player is heard quietly or not at all.)
	Sfx.ears = players[Net.me()].global_position if Net.online() else Vector2.INF
	if Net.online() and room != null and room.ears() != Vector2.INF:
		Sfx.ears = room.ears()
	Sounds.ears = _ears()
	Sfx.at = Vector2.INF
	var pressed := false
	for p in players:
		var inp = p.input
		# (Online a line said to one player is put away by that player alone: cave_ui.gd `whose`.)
		if ui.whose >= 0 and players[ui.whose] != p:
			continue
		if inp.attack_pressed or inp.interact_pressed or (inp.using_pad and inp.dash_pressed):
			pressed = true
	# (Version 138: the press that puts a card or a line of speech away is that press only. It used to go on, in the
	# same tick, to use whatever stood in reach: A on the arrival card also opened the forge.)
	_look_up()
	_hold_still()
	var card_up: Array = range(players.size()).map(func(i): return ui.busy_for(i))
	ui.advance(pressed, delta)
	_tick_players()
	# (Everybody's controls are taken by a card or a line of speech; online it may be one player's only.)
	var busy: bool = ui.busy() and ui.whose < 0
	for i in players.size():
		var p = players[i]
		var held: bool = ui.busy_for(i)
		p.frozen = held or is_forging(i) or (folk != null and folk.travelling(i)) or str(p.carried) != "" or (room != null and room.holds(i))
		if was_busy.has(i) and not held:
			p.need_release = true
			was_busy.erase(i)
		elif held:
			was_busy[i] = true
	if packs != null:
		packs.allowed = not ui.busy_for(Net.me()) and not (folk != null and folk.travelling(Net.me())) and not hall.is_open and not build_menu.is_open
	if charts != null:
		charts.allowed = not ui.busy_for(Net.me()) and not (folk != null and folk.travelling(Net.me())) and not hall.is_open and not build_menu.is_open
		charts.tick(delta)
	tools.tick(delta, busy)
	for it in [homes, farm, brews]:
		if it != null:
			it.tick(delta)
	# The world's clock goes on while it is played, and what was gathered grows back when its time comes (version 84),
	# and felled trees too, out of everybody's sight (version 133).
	map.age += delta
	if int(map.age / 2.0) != int((map.age - delta) / 2.0):
		tools.grow_back()
	if room != null:
		room.tick(delta, busy)
	Heard.tick(delta, players)
	foes.tick(delta)
	if herd != null:
		herd.tick(delta)
	if night != null:
		night.tick(delta)
	if events != null:
		events.tick(delta)
	if ember_fall != null:
		ember_fall.tick(delta)
	if sparks != null:
		sparks.tick(delta)
	loot.tick(delta)
	if downed != null:
		downed.tick(delta)
	levels.tick(delta)
	delver.tick(delta)
	if gear != null:
		gear.tick(delta)
	if folk != null:
		folk.tick(delta)
	if crown != null:
		crown.tick(delta)
	if quarry != null:
		quarry.tick(delta)
	if watchpost != null:
		watchpost.tick(delta)
	if den != null:
		den.tick(delta)
	if gorge != null:
		gorge.tick(delta)
	if cairns != null:
		cairns.tick(delta)
	if fault != null:
		fault.tick(delta)
	if deep != null:
		deep.tick(delta)
	if pages != null:
		pages.tick(delta)
	if dowsing != null:
		dowsing.tick(delta)
	if light_on != null:
		light_on.tick(delta)
	if mites != null:
		mites.tick(delta)
	if sites != null:
		sites.tick(delta)
	_tick_fillers(delta)
	biomes.tick(delta)
	if errands != null:
		errands.tick(delta)
	if waystones != null:
		waystones.tick(delta)
	if tunes != null:
		if tunes.place == "":
			tunes.start()
		else:
			tunes.tick(delta)
	ui.prompts = []
	for p in players:
		p.interact_ready = false
		p.use_on_dodge = true
	if busy:
		return
	_swap_pressed()
	# (The lab's other button, a click of the left stick, is the inventory's here: the lab is on L and in the
	# pause menu.)
	if Input.is_action_just_pressed("lab") and not _left_stick_down() and lab_screen != null and not lab_screen.just_closed() \
			and not Net.screen_up(get_tree()):
		open_lab()
	if room != null and room.interact(ui.prompts, card_up) and not Net.online():
		return
	_use_what_is_near(card_up)


## Version 138: B swaps at once. A controller's right stick swaps when it is let go, if it was a tap: charts.gd tells them
## apart, since holding it opens the whole map (`_stick_tapped`). Nobody swaps with a screen of theirs open.
func _swap_pressed() -> void:
	if not can_swap or ui.busy_for(Net.me()) or not Input.is_action_just_pressed("swap_weapon") or (charts != null and not Input.is_physical_key_pressed(KEY_B)):
		return
	if not Net.online():
		var by := _swap_key_player()
		if not at_chest(by):
			swap_weapon(by)
	elif not Net.screen_up(get_tree()):
		Net.command(["weapon"])


## Is anything after player i, close by? Then, on a controller, A is the dodge and nothing else (version 138: a
## dodge beside a chest or the forge door opened it in the middle of a fight). A group of the land that is hunting
## (not a flock running off), Rattlecrown's court, his waves and himself, within USE_FIGHT tiles.
const USE_FIGHT := 14.0

func fight_near(i: int) -> bool:
	if i < 0 or i >= players.size():
		return false
	var at: Vector2 = players[i].global_position
	var reach := USE_FIGHT * TILE
	var near := func(e) -> bool:
		return is_instance_valid(e) and not e.dead and e.get("timid") != true and e.global_position.distance_to(at) < reach
	if foes != null:
		for k in foes.packs:
			var pack = foes.packs[k]
			if pack.hunting() and pack.living().any(near):
				return true
	if crown != null and crown.fighting():
		var his: Array = crown.elites + crown.wave_out
		if crown.court != null:
			his += crown.court.living()
		if crown.boss != null:
			his.append(crown.boss)
		if his.any(near):
			return true
	return deep != null and deep.near(at)


## What everybody can use, and after it the pickaxe's hint at a character's first ore, which gives way to any other prompt.
func _use_what_is_near(card_up: Array) -> void:
	_update_interactions(card_up)
	levels.hints.ore(ui.prompts)


## `card_up`: who had a card or a line of speech up as this tick began. Their prompts are worked out but they use nothing
## (this press put the card away).
func _update_interactions(card_up := []) -> void:
	var shown := {}
	for i in players.size():
		var p = players[i]
		if p.is_down and downed != null and float(downed.left[i]) > 0.0 and (i == Net.me() if Net.online() else not range(players.size()).any(func(k): return downed.near(k) == i)):
			ui.prompts.append({"at": p.global_position - Vector2(0, 58), "text": downed.own_words(i), "pad": p.input.using_pad, "side": 0})
		if p.is_down or ui.busy_for(i) or p.input.menu or (room != null and room.holds(i)):
			continue
		# A friend who lies there comes before anything else in reach.
		if downed != null and downed.near(i) >= 0:
			p.interact_ready = true
			var only: bool = p.input.using_pad and fight_near(i)
			p.use_on_dodge = not only
			if not Net.online() or i == Net.me():
				var plea := {"at": players[downed.near(i)].global_position - Vector2(0, 58), "text": downed.words(i), "pad": p.input.using_pad, "side": 0}
				if only:
					plea["button"] = "y"
				ui.prompts.append(plea)
			continue
		var may_use: bool = i >= card_up.size() or not bool(card_up[i])
		var best := -1
		var best_d := INF
		for k in interactables.size():
			var it: Dictionary = interactables[k]
			var d: float = p.global_position.distance_to(it["at"])
			if d >= float(it["radius"]):
				continue
			if it.has("first") and it["first"].call(i):
				d -= 1000.0                # (a thing on the ground you can take comes before all else in reach: version 172)
			if d < best_d and it["can"].call(i):
				best = k
				best_d = d
		if best < 0:
			continue
		var it: Dictionary = interactables[best]
		p.interact_ready = true
		var pad: bool = p.input.using_pad
		# With enemies after you, A dodges and Y is the button that uses (the prompt shows Y then).
		var dodge_only: bool = pad and fight_near(i)
		p.use_on_dodge = not dodge_only
		if tools.hands[i].put.t < 0.0 and not shown.has(best) and (not Net.online() or i == Net.me()):
			shown[best] = true
			var words: String = it["words"].call(i) if it.has("words") else it["text"]
			# (A thing on the ground says how high its prompt stands for whoever reads it: over their head when
			# they stand right behind it, so the words do not cover them. Version 120.)
			var lift: float = float(it["lift_for"].call(i)) if it.has("lift_for") else float(it.get("lift", 0.0))
			var prompt := {"at": it["at"] - Vector2(0, lift), "text": words, "pad": pad, "side": 0}
			if dodge_only:
				prompt["button"] = "y"
			if it.has("ink"):
				prompt["ink"] = it["ink"]      # (a thing on the ground is named in its rarity's colour: version 120)
			ui.prompts.append(prompt)
		if may_use and (p.input.interact_pressed or (pad and not dodge_only and p.input.dash_pressed)):
			Sfx.at = p.global_position
			Net.doing = i
			it["use"].call(i)
			Net.doing = -1
			if get_tree().paused and not packs.stops:
				packs.close_all()       # (a screen of theirs has stopped the game: a friend's open chest is not left under it)
			return


var test_hook := Callable()     # tests: what their own "test_..." commands do, on both computers (tests/online_highlands.gd)


func net_command(i: int, cmd: Array) -> bool:
	if str(cmd[0]) == "act" and cmd.size() == 4 and cmd[3] is Array and i >= 0 and i < players.size():
		Net.acted(net_system(str(cmd[1])), i, str(cmd[2]), cmd[3])
		return true
	if test_hook.is_valid() and str(cmd[0]).begins_with("test_"):
		return bool(test_hook.call(i, cmd))
	return super.net_command(i, cmd)


## The systems a screen may ask something of (scripts/net/net.gd `act`), by their NET_NAME. A new one: a line here.
func net_system(name: String) -> Object:
	match name:
		"packs": return packs
		"stations": return stations
		"smith": return errands.smith if errands != null else null
		"folk": return folk
		"split": return split
		"hall": return hall
		"waystones": return waystones
		"biomes": return biomes
		"herbalist": return biomes.herbalist() if biomes != null else null
		"trees_wait": return levels.trees_wait if levels != null else null
	return null


## How many of Hollowoak Forest's named places somebody has seen.
func forest_places() -> int:
	return biomes.places_seen() if biomes != null and charts != null else 0


## Where the middle way into it leaves the Highlands, tiles (Vector2.INF: this world has no forest).
func forest_mouth() -> Vector2:
	var all_ := forest_ways()
	return Vector2.INF if all_.is_empty() else all_[0]


## And where each of its ways does (Vector2 tiles, the middle one first; []: this world has no forest).
func forest_ways() -> Array:
	return biomes.mouths() if biomes != null else []


## What both computers must agree on. Every system that has a `net_state()` of its own (plain numbers, words and lists of
## them) is asked too; it is compared three times a second, so it holds what says that something went apart, not everything.
func net_state() -> Array:
	var out: Array = super.net_state()
	out.append_array([world_seed, ui.busy(), ui.whose, Sim.tick, LandLight.clock, map.age, map.mark()])
	for i in players.size():
		var h = tools.hands[i]
		out.append_array([h.slot, h.items, tools.hand_data(i), loot.purse_data(i), bare[i]])
		if players[i].unique_fx != null:
			out.append(players[i].unique_fx.net_state())
	for c in loot.chests:
		out.append(int(c["state"]))
	out.append(loot.drops.data())
	out.append_array([levels.world_data(), levels.hints.told])
	for child in get_children():
		if child.has_method("net_state"):
			out.append(child.net_state())
	return out


# --- The lab's Bosses page (version 69) ----------------------------------------------------
# Darren, 28 November 2026: "give the lab the ability to start and end the boss fight whenever, to all boss fights in
# future too." Every game with a boss answers the same three questions (scripts/ui/lab_screen.gd asks them): which
# fights there are (boss_fights), start one (start_boss) and end one (end_boss); and here one more, take the squad back
# (back_boss). Claude's: starting needs no horn and takes the squad, on its feet and at full health, in front of his
# throne; a fight started from the lab counts as a real one (won, his hoard opens and the horn cracks); ending it
# calls it off as when everybody leaves the room, and takes the squad back to where it stood when the lab started it.

var _boss_from: Array = []      # where everybody stood when the lab started Rattlecrown's fight

func boss_fights() -> Array:
	var other: Array = [deep.lab_row(not _boss_from.is_empty())] if deep != null and deep.ok() else []
	if crown == null or not crown.ok():
		return other
	var state := "On his throne, waiting for somebody to walk in."
	match crown.phase():
		1:
			state = "Fighting, phase 1: he watches from the throne while his three champions fight."
		2:
			state = "Fighting, phase 2: on his feet. The spin, the grab, falling scrap."
		3:
			state = "Fighting, phase 3: the goblin waves and the ground pound."
		4:
			state = "Fighting, phase 4: crowned and red. Everything twice."
	if crown.stage == "won":
		state = "Just beaten."
	return [{"id": "rattlecrown", "name": "Rattlecrown", "about": "The Scrapyard's Throne Room. Start takes everybody into the room, no horn or levers needed. A win here counts as a win.",
		"state": state, "can_start": not crown.fighting(), "can_end": crown.fighting(), "can_back": not _boss_from.is_empty()}] + other


## The lab's Drop parts page (version 121). Darren, 11 December 2026: "Make the lab allow me to drop any part at my
## feet". Any part there is (a crafted one, a found one as it was rolled, a unique) is put on the ground by the first
## player's feet, lying there as loot does: whoever picks it up has it at the forge. What to say.
func lab_drop_part(id: String) -> String:
	if loot == null or players.is_empty() or not SwingBuild.know(id):
		return "That part cannot be dropped here."
	var p = players[0]
	if loot.drop_part(id, p.global_position + Vector2(0, 14), p.global_position).is_empty():
		return "There was no room for it."
	var e: Dictionary = SwingBuild.part_entry(id)
	var more := ""
	if e.has("base"):
		more = " (%s, hidden metal %s, roll %s%%)" % [str(e["found"]), str(e["metal"]), SwingBuild._signed(float(e["roll"]) * 100.0)]
	return "At your feet: %s%s." % [str(e.get("name", id)), more]


## Starts a boss fight: "" if it started, else why not.
func start_boss(id: String) -> String:
	if id == "wyrm":
		return _start_wyrm()
	if id != "rattlecrown" or crown == null or not crown.ok():
		return "There is no such fight on this land."
	if crown.fighting():
		return "The fight is on already."
	if crown.stage == "won":
		crown.stage = "wait"
	_take_to(crown.blow_spot() + Vector2(0, 30))
	if not crown.start():
		return "He cannot be fought right now."
	return ""


## Everybody, on their feet and at full health, to `spot`; where they stood is kept for `back_boss`.
func _take_to(spot: Vector2) -> void:
	var from: Array = []
	for i in players.size():
		var p = players[i]
		from.append(p.global_position)
		p.get_up(spot + Vector2((float(i) - float(players.size() - 1) * 0.5) * 40.0, 0), 1.0)
		p.hp = p.max_hp
	if _boss_from.is_empty():
		_boss_from = from
	if rig != null:
		rig.snap()
	if land != null:
		land.prime()                          # (settle alone waited only for chunks already asked: version 137)


## The Shale Wyrm's fight, from the lab: its round is there whether anybody has dug to it or not.
func _start_wyrm() -> String:
	if deep == null or not deep.ok():
		return "There is no such fight on this land."
	if deep.fighting() or deep.stage == "falling":
		return "The fight is on already."
	_take_to(deep.lab_open())
	return "" if deep.start() else "It cannot be fought right now."


## Ends a boss fight: what to say.
func end_boss(id: String) -> String:
	if id == "wyrm":
		if deep == null or not deep.fighting():
			return "No fight is on."
		deep.reset()
		if not _boss_from.is_empty():
			back_boss(id)
		return "The fight is called off: the Wyrm goes back under."
	if id != "rattlecrown" or crown == null or not crown.fighting():
		return "No fight is on."
	crown.reset()
	if not _boss_from.is_empty():
		back_boss(id)
	return "The fight is called off: Rattlecrown sits back down."


## Takes the squad back to where it stood when the lab started the fight.
func back_boss(_id: String) -> String:
	if _boss_from.is_empty():
		return "Nobody was taken anywhere."
	for i in mini(players.size(), _boss_from.size()):
		players[i].get_up(_boss_from[i], 0.0)
	_boss_from = []
	if rig != null:
		rig.snap()
	if land != null:
		land.prime()
	return "Everybody is back where they stood."
