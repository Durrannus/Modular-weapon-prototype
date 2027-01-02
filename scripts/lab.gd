extends RefCounted
## The lab: the game's numbers, changeable while the game runs (Darren, 15
## November: "a lab so I can adjust numbers myself without having to ask").
##
## Every number the lab shows is a row in ROWS below: which page and group it is
## on, what it is called, and where in the game's code it lives. The number in the
## code is the game's own; a change made in the lab is written over it at once
## and kept in a small file on this computer (user://lab.json), so it is still
## there the next time the game starts. It is in force everywhere: the test
## arena and the tutorial cave.
##
## Two rules keep it safe:
## - An online game always uses the game's own numbers (set_in_force(false)):
##   two computers with different numbers would drift apart.
## - Only the game's front door (scripts/boot.gd) calls start(), so the tests,
##   which load a scene directly, never see anybody's lab file.
##
## The screen is scripts/ui/lab_screen.gd.

const Version := preload("res://scripts/version.gd")

const SCRIPTS := {
	"build": "res://scripts/weapon/swing_build.gd",
	"unique": "res://scripts/weapon/unique_fx.gd",
	"meters": "res://scripts/weapon/meters.gd",
	"golem": "res://scripts/weapon/golem.gd",
	"player": "res://scripts/player.gd",
	"words": "res://scripts/fx/words.gd",
	"range": "res://scripts/weapon/range_ring.gd",
	"enemy": "res://scripts/enemy.gd", "threat": "res://scripts/foes/threat.gd",
	"crawler": "res://scripts/cave/crawler.gd", "warn": "res://scripts/fx/warn.gd", "foe_harm": "res://scripts/foes/foe_harm.gd",
	"burrower": "res://scripts/cave/burrower.gd",
	"guardian": "res://scripts/cave/guardian.gd",
	"arena": "res://scripts/main.gd",
	"hound": "res://scripts/foes/hound.gd",
	"slinger": "res://scripts/foes/slinger.gd",
	"goblin": "res://scripts/foes/goblin.gd",
	"scrap_brute": "res://scripts/foes/scrap_brute.gd",
	"shaman": "res://scripts/foes/shaman.gd",
	"bat": "res://scripts/foes/bat.gd",
	"creature": "res://scripts/foes/creature.gd",
	"boar": "res://scripts/foes/boar.gd",
	"badger": "res://scripts/foes/badger.gd",
	"capercaillie": "res://scripts/foes/capercaillie.gd",
	"rock_hare": "res://scripts/foes/rock_hare.gd",
	"ptarmigan": "res://scripts/foes/ptarmigan.gd",
	"goat": "res://scripts/foes/goat.gd",
	"farm": "res://scripts/highlands/farm.gd", "biomes": "res://scripts/highlands/biomes.gd", "breath": "res://scripts/breath.gd",
	"ore_mite": "res://scripts/foes/ore_mite.gd", "forest_looks": "res://scripts/forest/forest_looks.gd", "forest_finds": "res://scripts/forest/forest_finds.gd", "forest": "res://scripts/forest/forest.gd", "herbalist": "res://scripts/forest/herbalist.gd", "herb_plan": "res://scripts/forest/herb_plan.gd", "woodcutter": "res://scripts/forest/woodcutter.gd", "stuck_goblin": "res://scripts/forest/stuck_goblin.gd", "forest_foes": "res://scripts/forest/foes/forest_foes.gd", "forest_plan": "res://scripts/forest/foes/forest_plan.gd", "ills": "res://scripts/forest/foes/ills.gd", "walking_stump": "res://scripts/forest/foes/walking_stump.gd", "root_grabber": "res://scripts/forest/foes/root_grabber.gd", "wood_elf": "res://scripts/forest/foes/wood_elf.gd", "mites": "res://scripts/highlands/mites.gd", "forge_room": "res://scripts/highlands/forge_room.gd", "salvage": "res://scripts/highlands/salvage.gd", "light_on": "res://scripts/highlands/greenwood_light.gd",
	"wild": "res://scripts/foes/wild.gd",
	"noise": "res://scripts/highlands/noise.gd",
	"herd": "res://scripts/highlands/herd.gd",
	"critters": "res://scripts/highlands/critters.gd",
	"scrap_hound": "res://scripts/foes/scrap_hound.gd",
	"foe": "res://scripts/foes/foe.gd",
	"foes": "res://scripts/highlands/foes.gd",
	"foe_plan": "res://scripts/highlands/foe_plan.gd",
	"snow": "res://scripts/highlands/snow.gd",
	"land_light": "res://scripts/highlands/land_light.gd", "land_dark": "res://scripts/highlands/land_dark.gd",
	"night": "res://scripts/highlands/night.gd",
	"events": "res://scripts/highlands/events.gd",
	"loot": "res://scripts/highlands/loot.gd",
	"loot_plan": "res://scripts/highlands/loot_plan.gd",
	"levels": "res://scripts/highlands/levels.gd", "striker": "res://scripts/highlands/striker.gd", "warden": "res://scripts/highlands/warden.gd", "mender": "res://scripts/highlands/mender.gd", "perklights": "res://scripts/ui/perk_lights.gd", "trees_wait": "res://scripts/highlands/trees_wait.gd", "hints": "res://scripts/highlands/hints.gd", "downed": "res://scripts/highlands/downed.gd",
	"folk": "res://scripts/highlands/folk.gd",
	"bag": "res://scripts/highlands/bag.gd", "seed_bag": "res://scripts/highlands/seed_bag.gd",
	"gear": "res://scripts/highlands/gear.gd",
	"armour": "res://scripts/highlands/armour.gd", "armour_gifts": "res://scripts/highlands/armour_gifts.gd",
	"accessories": "res://scripts/highlands/accessories.gd",
	"rattlecrown": "res://scripts/foes/rattlecrown.gd",
	"wyrm": "res://scripts/foes/wyrm.gd",
	"deep": "res://scripts/highlands/deep_quarry.gd",
	"crown": "res://scripts/highlands/crown.gd",
	"yard": "res://scripts/highlands/yard.gd",
	"highlands": "res://scripts/highlands/highlands.gd",
	"charts": "res://scripts/highlands/charts.gd",
	"packs": "res://scripts/ui/pack_screen.gd",
	"tools": "res://scripts/highlands/tools.gd",
	"stations": "res://scripts/highlands/stations.gd", "station_steps": "res://scripts/highlands/station_steps.gd",
	"wares": "res://scripts/highlands/pips_wares.gd", "granite": "res://scripts/highlands/granite.gd", "waystones": "res://scripts/highlands/waystones.gd", "wayplan": "res://scripts/highlands/waystone_plan.gd",
	"homes": "res://scripts/highlands/build.gd", "brews": "res://scripts/highlands/brews.gd", "traces": "res://scripts/highlands/traces.gd", "near": "res://scripts/highlands/near_chests.gd",
	"settle": "res://scripts/highlands/settle.gd",
	"world_gen": "res://scripts/highlands/world_gen.gd",
	"land_grow": "res://scripts/highlands/land_grow.gd",
	"quarry": "res://scripts/highlands/quarry.gd",
	"beacons": "res://scripts/highlands/beacons.gd", "cracks": "res://scripts/highlands/cracks.gd", "grottos": "res://scripts/highlands/grottos.gd",
	"scenes": "res://scripts/highlands/scenes.gd", "rivals": "res://scripts/highlands/scenes/rivals.gd", "goblin_split": "res://scripts/highlands/goblin_split.gd", "goblin_market": "res://scripts/highlands/goblin_market.gd", "goblin_trade": "res://scripts/highlands/goblin_trade.gd", "pack": "res://scripts/foes/pack.gd", "brute_king": "res://scripts/foes/brute_king.gd", "shaman_king": "res://scripts/foes/shaman_king.gd", "thief": "res://scripts/foes/thief.gd", "memory_rival": "res://scripts/highlands/memory_rival.gd", "memory_goblin": "res://scripts/foes/memory_goblin.gd",
	"watchpost": "res://scripts/highlands/watchpost.gd",
	"nib": "res://scripts/highlands/nib.gd", "den_rooms": "res://scripts/highlands/den_rooms.gd", "cold_water": "res://scripts/highlands/cold_water.gd", "den_hunt": "res://scripts/highlands/den_hunt.gd",
	"gorge": "res://scripts/highlands/gorge.gd",
	"cairns": "res://scripts/highlands/cairns.gd",
	"fault": "res://scripts/highlands/fault.gd",
	"pages": "res://scripts/highlands/pages.gd",
	"dowsing": "res://scripts/highlands/dowsing.gd", "night_bats": "res://scripts/highlands/night_bats.gd", "night_raids": "res://scripts/highlands/night_raids.gd", "rare_elites": "res://scripts/highlands/rare_elites.gd",
	"forge_sparks": "res://scripts/highlands/forge_sparks.gd", "delver": "res://scripts/highlands/delver.gd", "ember_fall": "res://scripts/highlands/ember_fall.gd",
	"errands": "res://scripts/highlands/errands.gd",
	"reforge": "res://scripts/highlands/reforge.gd",
	"trade": "res://scripts/highlands/pips_trade.gd",
	"boat_intro": "res://scripts/cave/boat_intro.gd",
	"sounds": "res://scripts/sounds.gd",
	"footsteps": "res://scripts/footsteps.gd",
	"rumble": "res://scripts/rumble.gd",
}

## How a number is shown and stepped:
##   "%"  a share (0.8 in the code is shown as 80%)
##   "s"  seconds
##   "d"  a distance in screen dots (the screen is 640 across)
##   "n"  a whole number
##   "db" how much louder or quieter a sound is than it was made (decibels: 6 is about twice as strong)
##   "feel" how strong a rumble is, as a share of what it was made
##   ""   a plain number (health, damage)
const UNITS := {
	"%": {"step": 0.05, "lo": 0.0, "hi": 10.0},
	"s": {"step": 0.05, "lo": 0.02, "hi": 120.0},
	"d": {"step": 5.0, "lo": 0.0, "hi": 3000.0},
	"n": {"step": 1.0, "lo": 1.0, "hi": 20.0},
	"db": {"step": 1.0, "lo": -40.0, "hi": 12.0},
	"feel": {"step": 0.1, "lo": 0.0, "hi": 2.0},
	"": {"step": 1.0, "lo": 0.0, "hi": 100000.0},
}

const PAGES := ["All weapons", "Sword", "Bow", "Hammer", "Staff", "Sword runes", "Bow runes", "Hammer runes", "Staff runes", "Threads", "Players", "Enemies", "Highlands enemies", "Chests and loot", "Levelling", "Pip and waystone", "Inventory", "Rattlecrown", "Forge guardian", "Shale Wyrm", "Sounds", "Rumble"]

## A line under a page's name, where one helps.
const PAGE_NOTES := {
	"All weapons": "A weapon's hit is its metal times its shape. Runes are shares of that hit.",
	"Sword": "Each shape is measured against the broadsword in the same metal.",
	"Bow": "Each bow is measured against the shortbow with the same arrows.",
	"Hammer": "Each head is measured against a broadsword in the same metal.",
	"Staff": "Each head is measured against the apprentice head with the same crystal.",
	"Sword runes": "A rune's damage is a share of one hit of the sword it sits on.",
	"Bow runes": "A rune's damage is a share of one arrow from the bow it sits on.",
	"Hammer runes": "A rune's damage is a share of one swing of the hammer it sits on.",
	"Staff runes": "A rune's damage is a share of one bolt from the staff it sits on.",
	"Threads": "The forge's sentences keep their own words for these (\"half strength\").",
	"Players": "Everyone gets the same numbers.",
	"Enemies": "Enemies already here keep the same share of their health.",
	"Highlands enemies": "Hounds, goblins and moor creatures. You can also put them in the arena: see Spawn.",
	"Chests and loot": "What chests hold and what enemies leave. Chest changes take hold when a world is next opened.",
	"Levelling": "The forge's levels, what falling costs, and the four signature perks of the role trees.",
	"Pip and waystone": "Pip's cage and his prices, and what the Watchpost's waystone takes to mend.",
	"Inventory": "Inventory and accessories. Until backpacks are sewn, the first three say what all carry.",
	"Rattlecrown": "The Highlands' boss, his Scrapyard and his rewards. He is in the arena too: see Spawn.",
	"Forge guardian": "The tutorial cave's boss. You can also put him in the arena: see Spawn.",
	"Shale Wyrm": "The boss under the Old Quarry. It is in the arena too: see Spawn.",
	"Sounds": "Play goes through a sound's takes one by one. The number makes it louder (+) or quieter (-).",
	"Rumble": "Play it on your controller, then make it stronger or weaker, longer or shorter.",
}

## The search: other words people use for the lab's own. Typing the left one
## also finds the right ones.
const ALSO := {
	"hp": ["health"], "life": ["health"],
	"cooldown": ["recharge"], "cd": ["recharge"],
	"damage": ["power", "against", "what its", "one hit"],
	"dmg": ["damage", "power", "against", "what its", "one hit"],
	"boss": ["forge guardian", "rattlecrown", "wyrm"],
	"range": ["reach", "how far"], "distance": ["how far"], "radius": ["reach"],
	"duration": ["lasts", "stays"],
	"windup": ["warning", "time to draw"], "telegraph": ["warning"],
	"move": ["walking"], "movement": ["walking"],
	"attack": ["swing", "shooting", "casting"],
	"stun": ["stuns", "stunned"],
}

static var rows: Array = []        # every number the lab shows, in order
static var by_id := {}             # id -> its row
static var defaults := {}          # id -> the game's own number
static var changes := {}           # id -> the number set in the lab (only those that differ)
static var in_force := true        # false while an online game runs
static var file := "user://lab.json"

## A switch Darren has turned round himself: a number of it in a lab file counts only if the file was written by this
## version or a later one. An older file may still hold the way it stood in the lab before, and would undo his word.
const TURNED := {"forge_room:ON": 163}
static var started := false        # the lab file has been read (the real game, not a test)


# --- The rows ----------------------------------------------------------------------

## One row. `at` is where the number lives: "script:NAME" for a number of its
## own, "script:TABLE/key/key" for one inside a table, or a list of those for a
## number kept in several places (they all get it). step, lo and hi come from the
## unit unless given.
static func _add(page: String, group: String, label: String, at, unit := "", step := -1.0, lo := -99.0, hi := -1.0, id := "") -> void:
	var places: Array = at if at is Array else [at]
	var u: Dictionary = UNITS[unit]
	var row := {"id": str(places[0]) if id == "" else id, "page": page, "group": group, "label": label, "at": places, "unit": unit,
		"step": float(u["step"]) if step < 0.0 else step, "lo": float(u["lo"]) if lo <= -99.0 else lo, "hi": float(u["hi"]) if hi < 0.0 else hi}
	row["find"] = _find_words(row)
	rows.append(row)
	by_id[row["id"]] = row


## A rune's recharge (the forge's sentence follows it).
static func _recharge(page: String, group: String, rune: String) -> void:
	_add(page, group, "Recharge", "build:FITTINGS/%s/recharge" % rune, "s", 0.5, 0.5, 300.0)


## Every move whose `key` is `value` in the game's own numbers: the quick attacks
## all take one time and the finishers another, so one row sets them all.
static func _moves(key: String, value: float) -> Array:
	var out: Array = []
	var moves: Dictionary = load(SCRIPTS["player"]).get("MOVES")
	for m in moves:
		if is_equal_approx(float(moves[m].get(key, -1.0)), value):
			out.append("player:MOVES/%s/%s" % [m, key])
	return out


const PUSHES := "Pushes enemies back harder by (below 0: less)"


static func _build_rows() -> void:
	rows = []
	by_id = {}
	var p := "All weapons"
	var g := "Metal: one hit of a broadsword"
	_add(p, g, "Wood", "build:METALS/wood", "", 0.5, 0.5, 500.0)
	_add(p, g, "Tin", "build:METALS/tin", "", 0.5, 0.5, 500.0)
	_add(p, g, "Copper", "build:METALS/copper", "", 0.25, 0.25, 500.0)
	_add(p, g, "Bronze", "build:METALS/bronze", "", 0.25, 0.25, 500.0)
	_add(p, g, "Iron", "build:METALS/iron", "", 0.1, 0.1, 500.0)
	_add(p, g, "Steel", "build:METALS/steel", "", 0.1, 0.1, 500.0)
	g = "The chain of three"
	_add(p, g, "The third hit, against a normal hit", _moves("power", 1.1), "%", 0.05, 0.5, 5.0, "chain_finisher")
	_add(p, g, "A quick attack takes", _moves("time", 0.36), "s", 0.01, 0.26, 1.0, "chain_light")
	_add(p, g, "A finisher takes", _moves("time", 0.45), "s", 0.01, 0.3, 1.5, "chain_heavy")
	g = "The new look's attack frames"
	_add(p, g, "Wind-up shown, of the drawn time", "player:HELD_WINDUP", "%", 0.05, 0.0, 1.0)
	g = "Turning while you attack"
	_add(p, g, "A blow follows your aim until, before it lands", "player:AIM_UNTIL", "s", 0.01, 0.0, 1.0)
	_add(p, g, "Landed: free to turn after, of what is left", "player:FACE_FREE", "%", 0.05, 0.0, 1.0)
	_add(p, g, "Over: still facing the swing for", "player:FACE_LINGER", "s", 0.01, 0.0, 0.5)
	g = "Crits"
	_add(p, g, "Crit chance", "build:BASE_CRIT", "%", 0.01, 0.0, 1.0)
	_add(p, g, "A crit, against a normal hit", "build:BASE_CRIT_DAMAGE", "%", 0.05, 1.0, 5.0)
	g = "Found parts"
	_add(p, g, "A found part's damage roll, either way", "build:ROLL", "%", 0.01, 0.0, 0.5)
	_add(p, g, "A unique part, against bronze of its shape", "build:UNIQUE_POWER", "%", 0.05, 0.5, 3.0)
	g = "The Highlands' uniques"
	_add(p, g, "Faultline Blade: a big rock, against the swing", "unique:ROCK_BIG", "%", 0.01, 0.0, 3.0)
	_add(p, g, "A small one, against the swing", "unique:ROCK_SMALL", "%", 0.01, 0.0, 3.0)
	_add(p, g, "Big ones a swing (one more on the last)", "unique:ROCK_BIGS", "n", 1.0, 0.0, 6.0)
	_add(p, g, "Small ones a swing", "unique:ROCK_SMALLS", "n", 1.0, 0.0, 12.0)
	_add(p, g, "A big one hurts who is this near", "unique:ROCK_WIDE", "d", 2.0, 8.0, 200.0)
	_add(p, g, "A small one hurts who is this near", "unique:ROCK_NARROW", "d", 2.0, 8.0, 200.0)
	_add(p, g, "A big one's shove", "unique:ROCK_PUSH", "n", 10.0, 0.0, 1200.0)
	_add(p, g, "They come down this far round", "unique:ROCK_SPREAD", "d", 4.0, 0.0, 200.0)
	_add(p, g, "The shower lasts", "unique:ROCK_OVER", "s", 0.05, 0.0, 2.0)
	_add(p, g, "This many lie cooling at once, at most", "unique:ROCK_KEEP", "n", 1.0, 0.0, 60.0)
	_add(p, g, "The blade's damage, against a broadsword's", "build:UNIQUE_OWN/faultline_blade/damage", "%", 0.05, 0.2, 5.0)
	_add(p, g, "Its swing speed", "build:UNIQUE_OWN/faultline_blade/speed", "%", 0.05, 0.2, 3.0)
	_add(p, g, "Its reach", "build:UNIQUE_OWN/faultline_blade/reach", "%", 0.05, 0.2, 3.0)
	_add(p, g, "Cairn Head: Bulwark sends back", "unique:REFLECT", "%", 0.05, 0.0, 3.0)
	_add(p, g, "Cairn Head: at the toughest enemies", "unique:REFLECT_TOUGH", "%", 0.02, 0.0, 3.0)
	_add(p, g, "Its hits, against a unique's", "build:CAIRN_SOFT", "%", 0.05, 0.3, 1.5)
	_add(p, g, "Cliffstone Limbs: damage, against a shortbow's", "build:UNIQUE_OWN/cliffstone_limbs/damage", "%", 0.05, 0.2, 5.0)
	_add(p, g, "Their draw speed", "build:UNIQUE_OWN/cliffstone_limbs/speed", "%", 0.05, 0.2, 4.0)
	_add(p, g, "Their range", "build:UNIQUE_OWN/cliffstone_limbs/range", "%", 0.05, 0.2, 3.0)
	_add(p, g, "Cliffstone Limbs: a boulder flies", "unique:BOULDER_RANGE", "%", 0.05, 0.2, 2.0)
	_add(p, g, "As fast as an arrow", "unique:BOULDER_PACE", "%", 0.05, 0.2, 2.0)
	_add(p, g, "It bursts this wide", "unique:BOULDER_SPLASH", "d", 4.0, 0.0, 200.0)
	_add(p, g, "Those around take", "unique:BOULDER_ROUND", "%", 0.05, 0.0, 2.0)
	_add(p, g, "Its shove", "unique:BOULDER_KNOCK", "n", 20.0, 0.0, 1200.0)
	_add(p, g, "Geode golem: forms under this mana", "unique:GOLEM_MANA", "%", 0.05, 0.0, 1.0)
	_add(p, g, "It stays", "unique:GOLEM_LIFE", "s", 1.0, 1.0, 60.0)
	_add(p, g, "Before the next", "unique:GOLEM_AGAIN", "s", 0.5, 0.0, 60.0)
	_add(p, g, "Its blow, against the first cast", "unique:GOLEM_HIT", "%", 0.05, 0.0, 5.0)
	_add(p, g, "How fast it walks", "golem:PACE", "n", 5.0, 40.0, 400.0)
	_add(p, g, "Between its blows", "golem:REST", "s", 0.05, 0.0, 3.0)
	g = "Testing"
	_add(p, g, "Words over heads (1 = on)", "words:SHOWN", "n", 1.0, 0.0, 1.0)
	_add(p, g, "Circle: your weapon's reach (1 = on)", "range:SHOWN", "n", 1.0, 0.0, 1.0)

	p = "Sword"
	g = "Every sword"
	_add(p, g, "A broadsword's reach", "player:BASE_REACH", "d", 1.0, 30.0, 250.0)
	_add(p, g, "Walking speed while swinging", "build:SWING_MOVE", "%", 0.05, 0.1, 1.5)
	g = "Focus"
	_add(p, g, "Broadsword hits to fill it", "meters:FOCUS_HITS", "n", 1.0, 1.0, 60.0)
	_add(p, g, "Focused lasts", "meters:FOCUS_TIME", "s", 0.5, 0.5, 30.0)
	_add(p, g, "Focused swings are faster by", "meters:FOCUS_PACE", "%", 0.05, 0.0, 2.0)
	_add(p, g, "Being hit knocks off", "meters:FOCUS_LOST", "%", 0.05, 0.0, 1.0)
	_add(p, g, "A boss fills it at", "meters:FOCUS_BOSS", "%", 0.05, 0.05, 1.0)
	_add(p, g, "Others hit by one swing count (Force too)", "meters:OTHERS", "%", 0.02, 0.0, 1.0)
	for shape in ["dagger", "sabre", "broadsword", "rapier", "falchion", "greatsword"]:
		g = shape.capitalize()
		_add(p, g, "Damage", "build:SHAPES/%s/damage" % shape, "%", 0.05, 0.05, 5.0)
		_add(p, g, "Swing speed", "build:SHAPES/%s/speed" % shape, "%", 0.05, 0.2, 3.0)
		_add(p, g, "Reach", "build:SHAPES/%s/reach" % shape, "%", 0.05, 0.2, 3.0)
		if shape == "sabre":
			_add(p, g, "Extra crit chance", "build:SHAPES/sabre/crit", "%", 0.01, 0.0, 1.0)
		if shape != "broadsword":
			_add(p, g, "Walking speed while swinging", "build:SHAPES/%s/swing_move" % shape, "%", 0.05, 0.1, 1.5)
		# (22 December 2026: the wider gaps between the types. The broadsword is the middle one: it has neither.)
		if shape != "broadsword":
			_add(p, g, PUSHES, "build:SHAPES/%s/mods/knock" % shape, "%", 0.05, -1.0, 3.0)

	p = "Bow"
	g = "Every bow"
	_add(p, g, "An arrow, against a sword hit in that metal", "build:BOW_DAMAGE", "%", 0.05, 0.05, 5.0)
	_add(p, g, "How far a shortbow's arrow flies", "build:BOW_RANGE", "d", 10.0, 100.0, 1500.0)
	_add(p, g, "How fast an arrow flies, a second", "build:BOW_FLIGHT", "d", 50.0, 300.0, 4000.0)
	_add(p, g, "Walking speed while shooting", "build:BOW_MOVE", "%", 0.05, 0.1, 1.5)
	_add(p, g, "Quick shot: time to draw", "player:MOVES/quick_shot/windup", "s", 0.01, 0.03, 0.25)
	_add(p, g, "Charged shot: time to charge", "player:MOVES/charged_shot/windup", "s", 0.01, 0.05, 0.56)
	_add(p, g, "Charged shot: how hard, in arrows", "player:MOVES/charged_shot/power", "%", 0.05, 0.5, 5.0)
	_add(p, g, "Arrows in the quiver (0: no quiver)", "player:QUIVER", "n", 1.0, 0.0, 60.0)
	_add(p, g, "Reloading the quiver takes", "player:RELOAD_TIME", "s", 0.1, 0.1, 10.0)
	for shape in ["shortbow", "flatbow", "warbow", "longbow", "recurve", "greatbow"]:
		g = shape.capitalize()
		_add(p, g, "Damage", "build:BOW_SHAPES/%s/damage" % shape, "%", 0.05, 0.05, 5.0)
		_add(p, g, "Shooting speed", "build:BOW_SHAPES/%s/speed" % shape, "%", 0.05, 0.2, 3.0)
		_add(p, g, "How far its arrows fly", "build:BOW_SHAPES/%s/range" % shape, "%", 0.05, 0.2, 3.0)
		if shape != "shortbow":
			_add(p, g, "Walking speed while shooting", "build:BOW_SHAPES/%s/swing_move" % shape, "%", 0.05, 0.1, 1.5)
			_add(p, g, "Arrows in its quiver, against a shortbow's", "build:BOW_SHAPES/%s/quiver" % shape, "%", 0.05, 0.1, 5.0)
			if shape != "longbow":
				_add(p, g, PUSHES, "build:BOW_SHAPES/%s/mods/knock" % shape, "%", 0.05, -1.0, 3.0)
	_add(p, "Longbow", "How fast its arrows fly", "build:BOW_SHAPES/longbow/flight", "%", 0.05, 0.2, 3.0)
	g = "Arrowheads"
	_add(p, g, "Broadhead: damage", "build:ARROW_TYPES/broadhead/damage", "%", 0.05, 0.1, 3.0)
	_add(p, g, "Broadhead: how far they fly", "build:ARROW_TYPES/broadhead/range", "%", 0.05, 0.1, 3.0)
	_add(p, g, "Bodkin: damage", "build:ARROW_TYPES/bodkin/damage", "%", 0.05, 0.1, 3.0)
	_add(p, g, "Fletched: damage", "build:ARROW_TYPES/fletched/damage", "%", 0.05, 0.1, 3.0)
	_add(p, g, "Fletched: how far they fly", "build:ARROW_TYPES/fletched/range", "%", 0.05, 0.1, 3.0)
	_add(p, g, "Fletched: how fast they fly", "build:ARROW_TYPES/fletched/flight", "%", 0.05, 0.1, 3.0)
	_add(p, g, "Barbed: damage", "build:ARROW_TYPES/barbed/damage", "%", 0.05, 0.1, 3.0)
	_add(p, g, "Barbed: a hit slows the enemy by", "build:ARROW_TYPES/barbed/slow", "%", 0.05, 0.0, 1.0)
	_add(p, g, "Barbed: for", "build:ARROW_TYPES/barbed/slow_time", "s", 0.1, 0.0, 10.0)

	p = "Hammer"
	_add(p, "Every hammer", "Damage, against what its shape says", "build:HAMMER_DAMAGE", "%", 0.05, 0.05, 2.0)
	_add(p, "Every hammer", "How far a maul's slam reaches on the floor", "build:HAMMER_IMPACT", "d", 1.0, 10.0, 200.0)
	_add(p, "Every hammer", "A slam lands along its reach, sideways", "player:IMPACT_AT", "%", 0.05, 0.0, 1.0)
	_add(p, "Every hammer", "... and up or down", "player:IMPACT_NEAR", "%", 0.05, 0.0, 1.0)
	g = "Force"
	_add(p, g, "Maul hits to fill it", "meters:FORCE_HITS", "n", 1.0, 1.0, 40.0)
	_add(p, g, "A full Force stuns for", "meters:FORCE_STUN", "s", 0.1, 0.1, 10.0)
	_add(p, g, "A boss fills it at", "meters:FORCE_BOSS", "%", 0.05, 0.05, 1.0)
	_add(p, g, "A full Force on a boss hits for", "meters:FORCE_BLOW", "%", 0.1, 1.0, 5.0)
	for shape in ["maul", "warhammer", "spiked", "sledge", "mallet", "greathaft"]:
		g = shape.capitalize()
		_add(p, g, "Damage", "build:HAMMER_SHAPES/%s/damage" % shape, "%", 0.05, 0.05, 6.0)
		_add(p, g, "Swing speed", "build:HAMMER_SHAPES/%s/speed" % shape, "%", 0.05, 0.2, 3.0)
		_add(p, g, "Reach", "build:HAMMER_SHAPES/%s/reach" % shape, "%", 0.05, 0.2, 3.0)
		_add(p, g, "Size of its slam, against the maul's", "build:HAMMER_SHAPES/%s/impact" % shape, "%", 0.05, 0.2, 4.0)
		_add(p, g, "Walking speed while swinging", "build:HAMMER_SHAPES/%s/swing_move" % shape, "%", 0.05, 0.1, 1.5)
		if not shape in ["maul", "greathaft"]:
			_add(p, g, PUSHES, "build:HAMMER_SHAPES/%s/mods/knock" % shape, "%", 0.05, -1.0, 3.0)

	p = "Staff"
	g = "Every staff"
	_add(p, g, "A bolt, against a sword hit in that tier", "build:STAFF_DAMAGE", "%", 0.05, 0.05, 5.0)
	_add(p, g, "How far a bolt flies", "build:STAFF_RANGE", "d", 10.0, 100.0, 1500.0)
	_add(p, g, "How fast a bolt flies, a second", "build:STAFF_FLIGHT", "d", 20.0, 200.0, 4000.0)
	_add(p, g, "Walking speed while casting", "build:STAFF_MOVE", "%", 0.05, 0.1, 1.5)
	_add(p, g, "A bolt's small splash reaches", "build:BOLT_SPLASH", "d", 1.0, 0.0, 100.0)
	_add(p, g, "How far a burst reaches where it lands", "build:BURST_RADIUS", "d", 2.0, 10.0, 300.0)
	_add(p, g, "Each spark of a spray, against a bolt", "build:SPRAY_DAMAGE", "%", 0.05, 0.05, 3.0)
	_add(p, g, "How far an orb reaches where it stops", "build:ORB_RADIUS", "d", 2.0, 10.0, 300.0)
	g = "Mana"
	_add(p, g, "Mana", "build:MANA", "", 5.0, 10.0, 1000.0)
	_add(p, g, "Mana back each second, always", "build:MANA_REGEN", "", 1.0, 0.0, 500.0)
	_add(p, g, "Rest this long without spending any...", "build:MANA_REST", "s", 0.05, 0.0, 10.0)
	_add(p, g, "...and this much more comes back a second", "build:MANA_REST_REGEN", "", 1.0, 0.0, 1000.0)
	_add(p, g, "A passive rune costs, each time", "build:PASSIVE_MANA", "", 0.5, 0.0, 200.0)
	_add(p, g, "A bolt costs", "build:CAST_MANA/bolt", "", 0.5, 0.0, 200.0)
	_add(p, g, "A burst costs", "build:CAST_MANA/burst", "", 0.5, 0.0, 200.0)
	_add(p, g, "A spray costs", "build:CAST_MANA/spray", "", 0.5, 0.0, 200.0)
	_add(p, g, "An orb costs", "build:CAST_MANA/orb", "", 0.5, 0.0, 200.0)
	_add(p, g, "Out of mana: a cast's damage", "build:MANA_WEAK", "%", 0.05, 0.0, 1.0)
	_add(p, g, "Out of mana: how fast you cast", "build:MANA_SLOW", "%", 0.05, 0.2, 1.0)
	for shape in ["apprentice", "fork", "knot", "wand", "rod", "orb", "storm"]:
		g = "%s head" % str({"apprentice": "Crook", "wand": "Shard", "rod": "Spire"}.get(shape, shape.capitalize()))
		_add(p, g, "Damage", "build:STAFF_SHAPES/%s/damage" % shape, "%", 0.05, 0.05, 5.0)
		_add(p, g, "Casting speed", "build:STAFF_SHAPES/%s/speed" % shape, "%", 0.05, 0.2, 3.0)
		_add(p, g, "How far its bolts fly", "build:STAFF_SHAPES/%s/range" % shape, "%", 0.05, 0.2, 3.0)
		_add(p, g, "Spell size", "build:STAFF_SHAPES/%s/size" % shape, "%", 0.05, 0.2, 3.0)
		if shape in ["wand", "rod", "orb", "knot"]:
			_add(p, g, "How fast its bolts fly", "build:STAFF_SHAPES/%s/flight" % shape, "%", 0.05, 0.2, 3.0)
		if not shape in ["apprentice", "storm"]:
			_add(p, g, "Walking speed while casting", "build:STAFF_SHAPES/%s/swing_move" % shape, "%", 0.05, 0.1, 1.5)
			if shape != "rod":
				_add(p, g, PUSHES, "build:STAFF_SHAPES/%s/mods/knock" % shape, "%", 0.05, -1.0, 3.0)
	g = "Crystal cuts"
	_add(p, g, "Cluster: damage", "build:CRYSTAL_TYPES/cluster/damage", "%", 0.05, 0.1, 3.0)
	_add(p, g, "Cluster: casting speed", "build:CRYSTAL_TYPES/cluster/speed", "%", 0.05, 0.1, 3.0)
	_add(p, g, "Cluster: how fast its bolts fly", "build:CRYSTAL_TYPES/cluster/flight", "%", 0.05, 0.1, 3.0)
	_add(p, g, "Shard: damage", "build:CRYSTAL_TYPES/shard/damage", "%", 0.05, 0.1, 3.0)
	_add(p, g, "Shard: casting speed", "build:CRYSTAL_TYPES/shard/speed", "%", 0.05, 0.1, 3.0)
	_add(p, g, "Spike: damage", "build:CRYSTAL_TYPES/spike/damage", "%", 0.05, 0.1, 3.0)
	_add(p, g, "Ring: damage", "build:CRYSTAL_TYPES/ring/damage", "%", 0.05, 0.1, 3.0)
	_add(p, g, "Ring: what runes cost", "build:CRYSTAL_TYPES/ring/rune_mana", "%", 0.05, 0.1, 2.0)

	p = "Sword runes"
	_add(p, "Shockwave", "The wave, against a sword hit", "player:SHOCKWAVE_DAMAGE", "%")
	g = "Shards"
	_add(p, g, "Each shard, against a sword hit", "player:SHARD_DAMAGE", "%")
	_add(p, g, "Shards in a burst", "player:SHARD_COUNT", "n", 1.0, 1.0, 8.0)
	_add(p, g, "How far a shard flies", "player:SHARD_RANGE", "d", 5.0, 20.0, 600.0)
	_add(p, g, "How wide a burst fans out, in degrees", "player:SHARD_CONE", "n", 2.0, 0.0, 180.0)
	g = "Weak Point"
	_add(p, g, "The hit on a mark, against a normal hit", "player:WEAK_CRIT", "%", 0.1, 1.0, 10.0)
	_add(p, g, "A mark lasts", "enemy:WEAK_LIFE", "s", 0.5, 1.0, 60.0)
	g = "Whirlwind"
	_add(p, g, "Each turn, against a sword hit", "player:WHIRLWIND_DAMAGE", "%")
	_add(p, g, "With Twice, a share of its turns more", "build:WHIRL_TWICE", "%", 0.05, 0.0, 1.0)
	_add(p, g, "Turns on a full meter", "build:FITTINGS/whirlwind/turns", "n", 1.0, 1.0, 12.0)
	_add(p, g, "One turn takes", "build:FITTINGS/whirlwind/turn", "s", 0.02, 0.1, 1.0)
	_recharge(p, g, "whirlwind")
	g = "Leap"
	_add(p, g, "The landing strike, against a sword hit", "player:LEAP_DAMAGE", "%")
	_add(p, g, "How far away the enemy can be", "player:LEAP_RANGE", "d", 10.0, 50.0, 1000.0)
	_add(p, g, "It stuns for", "player:LEAP_STUN", "s", 0.05, 0.0, 5.0)
	_recharge(p, g, "leap")
	g = "Ghostwield"
	_add(p, g, "A ghost swing, against the real swing", "build:GHOST_POWER", "%", 0.05, 0.05, 1.0)
	_add(p, g, "The ghost stays", "build:FITTINGS/ghostwield/time", "s", 1.0, 1.0, 120.0)
	_recharge(p, g, "ghostwield")

	p = "Bow runes"
	_add(p, "Pierce", "The most enemies one arrow goes through", "build:PIERCE_MAX", "n", 1.0, 1.0, 12.0)
	g = "Ricochet"
	_add(p, g, "A jump, against the arrow that hit", "build:RICOCHET_DAMAGE", "%")
	_add(p, g, "How far it jumps", "build:RICOCHET_RANGE", "d", 5.0, 20.0, 600.0)
	g = "Steady Aim"
	_add(p, g, "Shooting speed gained each second", "build:STEADY_RATE", "%", 0.01, 0.01, 2.0)
	_add(p, g, "The most it gives", "build:STEADY_CAP", "%", 0.05, 0.05, 3.0)
	_add(p, g, "Every Hit: each arrow that lands adds", "build:STEADY_HIT", "%", 0.01, 0.0, 1.0)
	_add(p, "Every bow rune", "Volley and Arrow Rain: the bow is drawn for", "player:RUNE_DRAW", "s", 0.02, 0.0, 1.0)
	g = "Volley"
	_add(p, g, "Each arrow, against a normal arrow", "build:VOLLEY_DAMAGE", "%")
	_recharge(p, g, "volley")
	g = "Snipe"
	_add(p, g, "Up close, against a normal arrow", "build:SNIPE_NEAR", "%", 0.1, 0.1, 20.0)
	_add(p, g, "From far away", "build:SNIPE_FAR", "%", 0.1, 0.1, 30.0)
	_add(p, g, "Far away is this far or more", "build:SNIPE_DISTANCE", "d", 10.0, 50.0, 1500.0)
	_add(p, g, "A perfect shot does this much more", "build:SNIPE_PERFECT", "%", 0.05, 1.0, 5.0)
	_add(p, g, "Let go too early and it does", "build:SNIPE_EARLY", "%", 0.05, 0.05, 1.0)
	_add(p, g, "Through a Scrap Brute's shield it does", "build:SNIPE_SHIELD", "%", 0.05, 0.0, 1.0)
	_add(p, g, "Time to draw", "build:SNIPE_CHARGE", "s", 0.05, 0.1, 2.0)
	_recharge(p, g, "snipe")
	g = "Arrow Rain"
	_add(p, g, "Each hit, against a normal arrow", "build:RAIN_DAMAGE", "%")
	_add(p, g, "It hits every", "build:RAIN_TICK", "s", 0.05, 0.1, 2.0)
	_add(p, g, "It lasts", "build:FITTINGS/arrow_rain/time", "s", 0.5, 0.5, 30.0)
	_add(p, g, "How far away you can mark", "build:RAIN_REACH", "d", 10.0, 50.0, 1500.0)
	_recharge(p, g, "arrow_rain")

	p = "Hammer runes"
	g = "Momentum"
	_add(p, g, "Each step adds", "build:MOMENTUM_STEP", "%", 0.01, 0.01, 1.0)
	_add(p, g, "The most one step can be worth", "build:MOMENTUM_STEP_MAX", "%", 0.01, 0.01, 2.0)
	_add(p, g, "It holds this long without a hit", "build:MOMENTUM_HOLD", "s", 0.25, 0.25, 30.0)
	_add(p, g, "Then a step goes every", "build:MOMENTUM_DRAIN", "s", 0.05, 0.05, 10.0)
	g = "Stagger"
	_add(p, g, "Swings to fill the meter", "enemy:STAGGER_FULL", "", 0.5, 1.0, 30.0)
	_add(p, g, "A full meter stuns for", "build:STAGGER_STUN", "s", 0.1, 0.1, 10.0)
	_add(p, g, "The blow as it breaks, against a swing", "build:STAGGER_DAMAGE", "%")
	g = "Aftershock"
	_add(p, g, "The rumble, against a swing", "build:AFTERSHOCK_DAMAGE", "%")
	_add(p, g, "How far it reaches", "build:AFTERSHOCK_RADIUS", "d", 2.0, 10.0, 400.0)
	_add(p, g, "It comes this long after the finisher", "build:AFTERSHOCK_DELAY", "s", 0.05, 0.1, 3.0)
	_add(p, g, "It stuns for", "build:AFTERSHOCK_STUN", "s", 0.05, 0.0, 5.0)
	g = "Quake"
	_add(p, g, "The crack, against a swing", "build:QUAKE_DAMAGE", "%")
	_add(p, g, "How long the crack is", "build:QUAKE_RANGE", "d", 10.0, 50.0, 1000.0)
	_add(p, g, "How wide it is, to each side", "build:QUAKE_WIDTH", "d", 1.0, 2.0, 200.0)
	_add(p, g, "How fast it runs out from you", "build:QUAKE_SPEED", "d", 20.0, 100.0, 3000.0)
	_add(p, g, "It stuns for", "build:QUAKE_STUN", "s", 0.05, 0.0, 5.0)
	_add(p, g, "Twice: the echo comes this long after", "build:QUAKE_GAP", "s", 0.05, 0.05, 3.0)
	_add(p, g, "Saved Up: the huge crack, against the usual", "build:QUAKE_HUGE", "%", 0.05, 1.0, 4.0)
	_add(p, g, "Saved Up: it stuns this many times as long", "build:QUAKE_HUGE_STUN", "", 0.1, 1.0, 10.0)
	_add(p, g, "On Dodge: the small crack, against the usual", "build:QUAKE_DODGE_SIZE", "%", 0.05, 0.1, 1.0)
	_recharge(p, g, "quake")
	g = "Spectral Bulwark"
	_add(p, g, "It lasts", "build:FITTINGS/bulwark/time", "s", 0.5, 0.5, 60.0)
	_add(p, g, "Hits it takes before it breaks", "build:BULWARK_HITS", "n", 1.0, 1.0, 20.0)
	_add(p, g, "Broken, its burst stuns for", "build:BULWARK_STUN", "s", 0.1, 0.0, 10.0)
	_add(p, g, "How far its burst reaches", "build:BULWARK_BURST", "d", 5.0, 20.0, 400.0)
	_add(p, g, "How strong its shields look", "build:BULWARK_LOOK", "%", 0.05, 0.2, 2.5)
	_recharge(p, g, "bulwark")
	g = "Hook"
	_add(p, g, "The chain's bite, against a swing", "player:HOOK_DAMAGE", "%")
	_add(p, g, "How far away it takes hold", "player:HOOK_REACH", "d", 10.0, 60.0, 1000.0)
	_add(p, g, "The dragged enemy can't act for", "player:HOOK_STUN", "s", 0.05, 0.0, 5.0)
	_add(p, g, "Saved Up: extra stun when it arrives", "build:HOOK_SAVED_STUN", "s", 0.1, 0.0, 10.0)
	_add(p, g, "Too heavy to drag: pulls you this far", "player:HOOK_TUG", "d", 5.0, 0.0, 300.0)
	_recharge(p, g, "hook")

	p = "Staff runes"
	g = "Overflow"
	_add(p, g, "A bolt on full mana hits this much harder", "build:OVERFLOW_DAMAGE", "%", 0.05, 0.0, 5.0)
	_add(p, g, "...and is this much bigger", "build:OVERFLOW_SIZE", "%", 0.05, 0.0, 2.0)
	_add(p, g, "Every Hit: mana back for a bolt that lands", "build:OVERFLOW_REFUND", "", 0.5, 0.0, 100.0)
	_add(p, g, "Saved Up: seconds on full mana for a blast", "build:OVERFLOW_CHARGE", "s", 0.5, 0.5, 30.0)
	_add(p, g, "On Dodge: mana back for a dodge", "build:OVERFLOW_DODGE_MANA", "", 1.0, 0.0, 200.0)
	g = "Orbit"
	_add(p, g, "An orb's strike, against a bolt", "build:ORBIT_DAMAGE", "%")
	_add(p, g, "Orbs at once", "build:ORBIT_MAX", "n", 1.0, 1.0, 9.0)
	_add(p, g, "An orb waits", "build:ORBIT_TIME", "s", 0.5, 1.0, 120.0)
	_add(p, g, "How near an enemy must come", "build:ORBIT_REACH", "d", 2.0, 20.0, 400.0)
	g = "Chain"
	_add(p, g, "Enemies the lightning goes on to", "build:CHAIN_JUMPS", "n", 1.0, 1.0, 9.0)
	_add(p, g, "Each jump, against a bolt", "build:CHAIN_DAMAGE", "%")
	_add(p, g, "How far a jump reaches", "build:CHAIN_RANGE", "d", 5.0, 20.0, 600.0)
	g = "Nova"
	_add(p, g, "The ring, against a bolt", "build:NOVA_DAMAGE", "%")
	_add(p, g, "How far the ring reaches", "build:NOVA_RADIUS", "d", 5.0, 20.0, 600.0)
	_add(p, g, "How hard it shoves", "build:NOVA_KNOCK", "", 10.0, 0.0, 2000.0)
	_add(p, g, "It stuns for", "build:NOVA_STUN", "s", 0.05, 0.0, 5.0)
	_add(p, g, "It costs, in mana", "build:RUNE_MANA/nova", "", 1.0, 0.0, 500.0)
	_recharge(p, g, "nova")
	g = "Lance"
	_add(p, g, "A pulse at first strength, against a bolt", "build:LANCE_DAMAGE", "%")
	_add(p, g, "Each pulse costs, in mana", "build:RUNE_MANA/lance", "", 0.5, 0.5, 200.0)
	_add(p, g, "One pulse takes", "build:FITTINGS/lance/turn", "s", 0.01, 0.05, 1.0)
	_add(p, g, "Walking speed while you hold it", "build:LANCE_MOVE", "%", 0.05, 0.0, 1.5)
	_recharge(p, g, "lance")
	g = "Spectre"
	_add(p, g, "The ghost's copy, against the real attack", "build:SPECTRE_POWER", "%", 0.05, 0.05, 1.0)
	_add(p, g, "The ghost stays", "build:FITTINGS/spectre/time", "s", 0.5, 1.0, 120.0)
	_add(p, g, "It costs, in mana", "build:RUNE_MANA/spectre", "", 1.0, 0.0, 500.0)
	_recharge(p, g, "spectre")

	p = "Threads"
	g = "Twice"
	_add(p, g, "The most times one rune can fire", "build:MAX_COUNT", "n", 1.0, 2.0, 6.0)
	g = "Wider"
	_add(p, g, "One thread: the rune's size", "build:WIDER_STEPS/0", "%", 0.05, 1.0, 4.0)
	_add(p, g, "Two threads", "build:WIDER_STEPS/1", "%", 0.05, 1.0, 4.0)
	_add(p, g, "Three threads", "build:WIDER_STEPS/2", "%", 0.05, 1.0, 4.0)
	_add(p, g, "The biggest a rune can get", "build:MAX_SIZE", "%", 0.05, 1.0, 4.0)
	g = "Split"
	_add(p, g, "Each of the three copies, against the whole", "build:SPLIT_POWER", "%", 0.05, 0.05, 1.0)
	_add(p, g, "A smaller copy's size, against the whole", "build:SPLIT_SIZE", "%", 0.05, 0.1, 1.0)
	_add(p, g, "Degrees between copies that fan out", "build:SPLIT_SPREAD", "", 1.0, 2.0, 90.0)
	_add(p, g, "Copies round a spot sit out this share", "build:SPLIT_SPOT", "%", 0.05, 0.0, 3.0)
	_add(p, g, "Momentum: the two nearby take this share", "build:SPLIT_MOMENTUM", "%", 0.01, 0.05, 1.0)
	_add(p, g, "Momentum: nearby is within", "build:SPLIT_NEARBY", "d", 5.0, 10.0, 600.0)
	_add(p, g, "Stagger: their stun, against the first", "build:SPLIT_STUN", "%", 0.05, 0.05, 1.0)
	_add(p, g, "Stagger: the three nearest are within", "build:SPLIT_STAGGER_REACH", "d", 5.0, 10.0, 600.0)
	_add(p, g, "Snipe: the three shots come this far apart", "build:SPLIT_GAP", "s", 0.02, 0.02, 1.0)
	_add(p, g, "Snipe: and fly this much faster", "build:SPLIT_SPEED", "%", 0.05, 0.5, 3.0)
	_add(p, g, "Bulwark: each shield guards a side of", "build:SPLIT_SHIELD_ARC", "", 5.0, 10.0, 180.0)
	_add(p, g, "Bulwark: the shields go round once in", "build:SPLIT_SHIELD_TURN", "s", 0.1, 0.2, 10.0)
	_add(p, g, "Spectre: each ghost, against a usual one", "build:SPECTRE_SPLIT", "%", 0.01, 0.05, 1.0)
	_add(p, g, "Whirlwind: the small whirlwinds drift out at", "build:SPLIT_DRIFT", "d", 10.0, 20.0, 800.0)
	_add(p, g, "Whirlwind: for", "build:SPLIT_DRIFT_TIME", "s", 0.05, 0.1, 5.0)
	_add(p, g, "Volley and Orbit: a piece flies on this far", "build:SPLIT_REACH", "d", 10.0, 20.0, 800.0)
	g = "Every Hit"
	_add(p, g, "A passive rune, on every hit, is this strong", "build:EVERY_HIT_POWER", "%", 0.05, 0.05, 0.95)
	_add(p, g, "An active rune: each hit recharges it by", "build:EVERY_HIT_REFUND", "s", 0.05, 0.05, 10.0)
	g = "On Dodge"
	_add(p, g, "A dodge's Volley or Snipe, against a press", "build:DODGE_SHARE", "%", 0.05, 0.05, 2.0)

	p = "Players"
	g = "Health"
	_add(p, g, "Health", "player:MAX_HP", "", 5.0, 5.0, 5000.0)
	g = "Moving"
	_add(p, g, "Walking speed", "player:MOVE_SPEED", "d", 5.0, 60.0, 800.0)
	_add(p, g, "All gifts of speed together add at most", "player:FASTEST", "%", 0.01, 0.0, 1.0)
	g = "Dodge"
	_add(p, g, "Dodge speed", "player:DODGE_SPEED", "d", 10.0, 200.0, 2500.0)
	_add(p, g, "A dodge lasts", "player:DODGE_TIME", "s", 0.01, 0.05, 1.0)
	_add(p, g, "Dodges in a row", "player:DODGE_MAX_CHARGES", "n", 1.0, 1.0, 6.0)
	_add(p, g, "A dodge comes back in", "player:DODGE_REFILL", "s", 0.05, 0.05, 20.0)
	g = "In the Highlands"
	_add(p, g, "How big the player is drawn (and their reach)", "highlands:PLAYER_SIZE", "%", 0.05, 0.4, 1.5)
	_add(p, g, "Walking speed, as a share of the above", "highlands:PLAYER_PACE", "%", 0.05, 0.3, 2.0)
	_add(p, g, "The squad's blows do", "highlands:DAMAGE_DEALT", "%", 0.05, 0.1, 3.0)
	_add(p, g, "Enemies' blows, traps and falls do", "highlands:DAMAGE_TAKEN", "%", 0.05, 0.1, 3.0)
	_add(p, g, "Show the whole map, click it to go (1 = on)", "charts:LAB_MAP", "n", 1.0, 0.0, 1.0)
	_add(p, g, "An open chest darkens the land by", "packs:LIVE_DARK", "%", 0.05, 0.0, 1.0)
	_add(p, g, "Pine groves in new worlds (0 = none)", "world_gen:GROVES", "", 0.25, 0.0, 10.0)
	_add(p, g, "A grove's last tree is a rowan", "world_gen:GROVE_ROWAN", "%", 0.05, 0.0, 1.0)
	_add(p, g, "How far turf spreads from damp ground", "land_grow:DAMP_REACH", "%", 0.1, 0.3, 2.0)
	_add(p, g, "Drifts of foliage (0 = none)", "land_grow:FOLIAGE", "%", 0.1, 0.0, 3.0)
	g = "Light in the Highlands"
	_add(p, g, "Always day, no night (1 = on)", "land_light:ALWAYS_DAY", "n", 1.0, 0.0, 1.0)
	_add(p, g, "One day and night lasts (minutes)", "land_light:DAY_MINUTES", "n", 1.0, 2.0, 60.0)
	_add(p, g, "How dark deep tunnels get", "land_light:DEEP", "%", 0.05, 0.0, 0.9)
	_add(p, g, "How smooth pools of light are (0 = hard rings)", "land_light:RING_SOFT", "%", 0.1, 0.0, 2.0)
	_add(p, g, "Steps in a smooth pool of light", "land_light:RING_STEPS", "n", 1.0, 2.0, 12.0)
	g = "Night in the Highlands"
	_add(p, g, "Enemies see and hear this far in the dark", "night:SIGHT", "%", 0.05, 1.0, 3.0)
	_add(p, g, "Enemies hit this hard in the dark", "night:HIT", "%", 0.05, 0.5, 3.0)
	_add(p, g, "A kill in the dark gives this much Memory", "night:MEMORY", "%", 0.05, 0.5, 4.0)
	_add(p, g, "Attacks a night (0 = none)", "night_raids:MOST", "n", 1.0, 0.0, 10.0)
	_add(p, g, "The first comes after", "night_raids:FIRST", "s", 5.0, 0.0, 300.0)
	_add(p, g, "From the end of one to the next", "night_raids:APART", "s", 5.0, 0.0, 600.0)
	_add(p, g, "Up to this much later, by chance", "night_raids:LOOSE", "s", 5.0, 0.0, 300.0)
	_add(p, g, "Hounds hunt at night (1 = on)", "night_raids:HOUNDS", "n", 1.0, 0.0, 1.0)
	_add(p, g, "Bats come at night (1 = on)", "night_raids:BATS", "n", 1.0, 0.0, 1.0)
	_add(p, g, "Hounds in a hunting pack", "night:PROWL_PACK", "n", 1.0, 1.0, 6.0)
	_add(p, g, "Hounds in one, far out", "night:PROWL_OUT", "n", 1.0, 1.0, 8.0)
	_add(p, g, "Bats at once, at least", "night_bats:FLOCK_MIN", "n", 1.0, 1.0, 8.0)
	_add(p, g, "Bats at once, at most", "night_bats:FLOCK_MAX", "n", 1.0, 1.0, 8.0)
	_add(p, g, "The bats stay for", "night_bats:STAY", "s", 1.0, 3.0, 120.0)
	_add(p, g, "A band far out has an elite this often", "rare_elites:CHANCE", "%", 0.01, 0.0, 1.0)
	g = "Events in the Highlands"
	_add(p, g, "Between two events, at least", "events:EVERY_MIN", "s", 10.0, 30.0, 1800.0)
	_add(p, g, "Between two events, at most", "events:EVERY_MAX", "s", 10.0, 30.0, 1800.0)
	_add(p, g, "What a rockslide does to you", "events:SLIDE_HIT", "n", 1.0, 0.0, 40.0)
	g = "Embers at night"
	_add(p, g, "One drifts down about every (0 = none)", "ember_fall:EVERY", "s", 1.0, 0.0, 300.0)
	_add(p, g, "Lying near you at once, at most", "ember_fall:MOST", "n", 1.0, 0.0, 30.0)
	_add(p, g, "On the whole land at once, at most", "ember_fall:EVER", "n", 1.0, 0.0, 60.0)
	_add(p, g, "Memory an ember gives everybody", "ember_fall:MEMORY", "n", 1.0, 0.0, 100.0)
	g = "The forge room"
	_add(p, g, "The door leads down into it (0 = the menu)", "forge_room:ON", "n", 1.0, 0.0, 1.0)
	_add(p, g, "Seconds into the dark, and out of it", "forge_room:FADE", "s", 0.02, 0.0, 1.0)
	_add(p, g, "The fire with no thread restored", "forge_room:FIRE", "%", 0.05, 0.0, 2.0)
	_add(p, g, "Brighter for each thread", "forge_room:BRIGHTER", "%", 0.01, 0.0, 0.5)
	for rarity in ["common", "rare", "epic", "legendary"]:
		_add(p, g, "%s %s part broken down gives" % ["An" if rarity == "epic" else "A", rarity], "salvage:WORTH/" + rarity, "n", 5.0, 0.0, 1000.0)
	g = "Forge Sparks: each boost gives"
	_add(p, g, "More health", "forge_sparks:HEALTH", "%", 0.01, 0.0, 1.0)
	_add(p, g, "More mana", "forge_sparks:MANA", "%", 0.01, 0.0, 1.0)
	_add(p, g, "More arrows (of the bow's own, 1 at least)", "forge_sparks:ARROWS", "%", 0.01, 0.0, 1.0)
	_add(p, g, "Potions last longer", "forge_sparks:LASTING", "%", 0.01, 0.0, 1.0)
	g = "Hollowoak Forest: laid while you play"
	_add(p, g, "Begun with somebody this many tiles off", "biomes:NEAR", "n", 10.0, 40.0, 800.0)
	_add(p, g, "In a hurry from this many tiles off", "biomes:AT_IT", "n", 5.0, 0.0, 400.0)
	_add(p, g, "Rests this many times as long as it works", "breath:REST", "n", 1.0, 0.0, 8.0)
	_add(p, g, "Rows of tiles put in at a time", "biomes:ROWS", "n", 1.0, 1.0, 60.0)
	g = "Hollowoak Forest: roots, honey, mushrooms"
	_add(p, g, "Dark at the end of a way dug into its hills", "forest_looks:UNDER_DARK", "%", 0.05, 0.0, 1.0)
	_add(p, g, "Ancient roots need an axe blow worth", "forest_finds:ROOT_AXE", "", 0.5, 1.0, 10.0)
	_add(p, g, "Blows of a shoddy axe they would take", "forest_finds:ROOT_BLOWS", "n", 1.0, 1.0, 200.0)
	_add(p, g, "An iron axe to try them with (0 = your own)", "forest_finds:LAB_AXE", "n", 1.0, 0.0, 1.0)
	_add(p, g, "Honey heals", "forest_finds:HONEY_HEALS", "%", 0.05, 0.0, 1.0)
	_add(p, g, "... and is back after", "forest_finds:HONEY_BACK", "s", 30.0, 1.0, 9000.0)
	_add(p, g, "The great mushroom does good", "forest_finds:MUSH_GOOD", "%", 0.05, 0.0, 1.0)
	_add(p, g, "Its good lasts", "forest_finds:MUSH_LASTS", "s", 15.0, 1.0, 1800.0)
	_add(p, g, "... walking faster by", "forest_finds:MUSH_PACE", "%", 0.01, 0.0, 1.0)
	_add(p, g, "... and mending each second", "forest_finds:MUSH_MENDS", "%", 0.001, 0.0, 0.1)
	_add(p, g, "Its poison takes", "forest_finds:MUSH_POISON", "%", 0.05, 0.0, 0.9)
	_add(p, g, "... over", "forest_finds:MUSH_ILL", "s", 1.0, 1.0, 120.0)
	_add(p, g, "Another has grown after", "forest_finds:MUSH_BACK", "s", 30.0, 1.0, 9000.0)
	_forest_foe_rows(p)
	g = "The snow round the Hound Den"
	_add(p, g, "How far it reaches (tiles, 0 = no snow)", "snow:REACH", "n", 5.0, 0.0, 300.0)
	_add(p, g, "How wide its thinning edge is (tiles)", "snow:EDGE", "n", 1.0, 1.0, 40.0)
	_add(p, g, "Falling snow: 0 none, 1 as drawn, 2 thick", "snow:FALL", "n", 1.0, 0.0, 2.0)
	g = "Tools (blows of a shoddy tool)"
	_add(p, g, "Rock", "tools:NEED/rock", "n", 1.0, 1.0, 20.0)
	_add(p, g, "Tin", "tools:NEED/tin", "n", 1.0, 1.0, 20.0)
	_add(p, g, "Copper", "tools:NEED/copper", "n", 1.0, 1.0, 20.0)
	_add(p, g, "A boulder", "tools:NEED/boulder", "n", 1.0, 1.0, 20.0)
	_add(p, g, "A pine", "tools:NEED/pine", "n", 1.0, 1.0, 20.0)
	_add(p, g, "Its stump", "tools:NEED/stump", "n", 1.0, 1.0, 20.0)
	_add(p, g, "An oak of Hollowoak Forest", "tools:NEED/oak", "n", 1.0, 1.0, 60.0)
	_add(p, g, "A thin young tree of it", "tools:NEED/thin", "n", 1.0, 1.0, 20.0)
	_add(p, g, "Iron in its hills", "tools:NEED/iron", "n", 1.0, 1.0, 40.0)
	_add(p, g, "Coal in its hills", "tools:NEED/coal", "n", 1.0, 1.0, 40.0)
	_add(p, g, "One blow of a shoddy tool counts as", "tools:POWER/basic", "", 0.25, 0.25, 10.0)
	_add(p, g, "One blow of a tin tool counts as", "tools:POWER/tin", "", 0.25, 0.25, 10.0)
	_add(p, g, "One blow of a copper tool counts as", "tools:POWER/copper", "", 0.25, 0.25, 10.0)
	_add(p, g, "One blow of a bronze tool counts as", "tools:POWER/bronze", "", 0.25, 0.25, 10.0)
	_add(p, g, "One blow of an iron tool counts as", "tools:POWER/iron", "", 0.25, 0.25, 10.0)
	_add(p, g, "One blow of a steel tool counts as", "tools:POWER/steel", "", 0.25, 0.25, 10.0)
	_add(p, g, "A swing of a tool aims to take", "tools:SWING", "s", 0.02, 0.2, 1.6)
	_add(p, g, "... and its blow lands after", "tools:STRIKE", "s", 0.01, 0.05, 1.0)
	_add(p, g, "Each blow counted above costs", "tools:PACE", "s", 0.01, 0.1, 1.5)
	_add(p, g, "Digging sideways: this far off the rock", "tools:STAND_SIDE", "d", 1.0, 0.0, 40.0)
	_add(p, g, "... digging down the screen", "tools:STAND_DOWN", "d", 1.0, 0.0, 40.0)
	_add(p, g, "... digging up it", "tools:STAND_UP", "d", 1.0, 0.0, 40.0)
	_add(p, g, "... and further off a tree or a boulder by", "tools:STAND_THING", "d", 1.0, 0.0, 40.0)
	_add(p, g, "A gathered plant grows back after", "tools:REGROW", "s", 30.0, 10.0, 7200.0)
	_add(p, g, "A felled tree grows back after (nights)", "tools:TREE_NIGHTS", "", 0.5, 0.0, 30.0)
	_add(p, g, "Buried ore shows within (tiles)", "tools:SEE_ORE", "", 0.5, 0.0, 10.0)

	p = "Enemies"
	g = "The arena"
	_add(p, g, "A new enemy arrives every", "arena:SPAWN_EVERY", "s", 0.1, 0.2, 60.0)
	_add(p, g, "The most at once (one player)", "arena:MAX_ENEMIES", "n", 1.0, 1.0, 60.0)
	for kind in [["slime", "Small crab"], ["charger", "Horned crab"], ["brute", "Big crab"]]:
		g = kind[1]
		_add(p, g, "Health", "enemy:STATS/%s/hp" % kind[0], "", 1.0, 1.0, 10000.0)
		_add(p, g, "Walking speed", "enemy:STATS/%s/speed" % kind[0], "d", 5.0, 0.0, 600.0)
		_add(p, g, "What its touch does", "enemy:STATS/%s/damage" % kind[0], "", 1.0, 0.0, 1000.0)
	g = "Cave crawler"
	_add(p, g, "Health", "crawler:HP", "", 1.0, 1.0, 10000.0)
	_add(p, g, "Walking speed", "crawler:SPEED", "d", 5.0, 0.0, 600.0)
	_add(p, g, "What its bite does", "crawler:BITE", "", 1.0, 0.0, 1000.0)
	_add(p, g, "Warning before it bites", "crawler:REAR_TIME", "s", 0.05, 0.1, 5.0)
	g = "Cave burrower"
	_add(p, g, "Health", "burrower:HP", "", 1.0, 1.0, 10000.0)
	_add(p, g, "Speed underground", "burrower:SPEED", "d", 5.0, 0.0, 600.0)
	_add(p, g, "What its lunge does", "burrower:LUNGE_DAMAGE", "", 1.0, 0.0, 1000.0)
	_add(p, g, "Lunge speed", "burrower:LUNGE_SPEED", "d", 10.0, 100.0, 2000.0)
	_add(p, g, "Warning before it lunges", "burrower:WARN_TIME", "s", 0.05, 0.25, 5.0)
	_add(p, g, "Stunned after a miss for", "burrower:STUN_MISS", "s", 0.1, 0.0, 10.0)
	g = "Warnings before an attack"
	_add(p, g, "The old red marks on the floor (1 = on)", "warn:MARKS", "n", 1.0, 0.0, 1.0)
	_add(p, g, "A falling shadow, as it first shows", "warn:SHADOW_MIN", "%", 0.05, 0.0, 1.0)
	_add(p, g, "A falling shadow, as it comes down", "warn:SHADOW_MOST", "%", 0.05, 0.0, 1.0)

	p = "Highlands enemies"
	g = "Every enemy"
	_add(p, g, "How hard their blows land", "foe_harm:HARDER", "%", 0.05, 0.5, 3.0)
	g = "When your weapon hits them"
	_add(p, g, "A blow holds it at least", "enemy:HIT_HOLD", "s", 0.05, 0.0, 3.0)
	_add(p, g, "A blow pushes it (finisher: the whole way)", "enemy:HIT_PUSH", "%", 0.05, 0.0, 1.0)
	_add(p, g, "After a hit it doesn't back off for", "enemy:PRESSED", "s", 0.1, 0.0, 10.0)
	g = "Who they go for (two players or more)"
	_add(p, g, "Turns to you: of its health you took", "threat:START", "%", 0.01, 0.0, 1.0)
	_add(p, g, "The same, a boss", "threat:START_BOSS", "%", 0.005, 0.0, 1.0)
	_add(p, g, "It turns to somebody this far ahead", "threat:LEAD", "%", 0.05, 0.0, 3.0)
	_add(p, g, "It stays with somebody at least", "threat:HOLD", "s", 0.1, 0.0, 10.0)
	_add(p, g, "Shaman's bats go to the back (1 yes)", "threat:BATS_BACK", "n", 1.0, 0.0, 1.0)
	_add(p, g, "One hound in three does too (1 yes)", "threat:HOUNDS_BACK", "n", 1.0, 0.0, 1.0)
	_add(p, g, "Those two: the back line within", "threat:BACK_FAR", "d", 10.0, 0.0, 600.0)
	_add(p, g, "Bosses: 3rd big move to another (1 yes)", "threat:BOSS_TURNS", "n", 1.0, 0.0, 1.0)
	_add(p, g, "A hound circles meanwhile at", "enemy:PRESSED_PACE", "%", 0.05, 0.0, 1.0)
	g = "Snow hound (the wild hound)"
	_add(p, g, "Health", "hound:HP", "", 1.0, 1.0, 10000.0)
	_add(p, g, "Circling speed", "hound:SPEED", "d", 5.0, 0.0, 600.0)
	_add(p, g, "Running speed", "hound:RUN", "d", 5.0, 0.0, 600.0)
	_add(p, g, "What its bite does", "hound:BITE", "", 1.0, 0.0, 1000.0)
	_add(p, g, "Warning before it lunges", "hound:CROUCH_TIME", "s", 0.05, 0.2, 5.0)
	_add(p, g, "Lunge speed", "hound:LUNGE_SPEED", "d", 10.0, 100.0, 2000.0)
	_add(p, g, "How far it lunges", "hound:LUNGE_DIST", "d", 5.0, 50.0, 800.0)
	_add(p, g, "Shortest wait between lunges", "hound:REST_MIN", "s", 0.1, 0.2, 20.0)
	_add(p, g, "Longest wait between lunges", "hound:REST_MAX", "s", 0.1, 0.2, 20.0)
	_add(p, g, "Two lunges at one player, this far apart", "hound:TURNS", "s", 0.1, 0.0, 10.0)
	g = "Before they notice you"
	_add(p, g, "How far they wander from home (tiles)", "foe:ROAM", "n", 1.0, 0.0, 12.0)
	_add(p, g, "Wandering pace (share of speed)", "foe:ROAM_PACE", "%", 0.05, 0.1, 1.0)
	_add(p, g, "Busy, sitting or asleep, they see", "foe:DOZE_SIGHT", "%", 0.05, 0.1, 1.0)
	g = "Every elite"
	_add(p, g, "Size beside its kind", "foe:ELITE_SIZE", "%", 0.05, 1.0, 2.5)
	_add(p, g, "Walking pace beside its kind", "foe:ELITE_SPEED", "%", 0.05, 0.5, 2.0)
	g = "Elite hound (the pack leader)"
	_add(p, g, "Health", "hound:ELITE_HP", "", 1.0, 1.0, 10000.0)
	_add(p, g, "What its bite does", "hound:ELITE_BITE", "", 1.0, 0.0, 1000.0)
	_add(p, g, "It howls every", "hound:HOWL_EVERY", "s", 0.5, 2.0, 120.0)
	_add(p, g, "The howl takes (hit it to cut it off)", "hound:HOWL_TIME", "s", 0.05, 0.3, 5.0)
	_add(p, g, "Hounds that answer a howl", "hound:HOWL_CALLS", "n", 1.0, 1.0, 6.0)
	_add(p, g, "Howls in one fight", "hound:HOWL_MOST", "n", 1.0, 1.0, 20.0)
	g = "Scrap hound (the goblins' war dog)"
	_add(p, g, "Health, against a wild hound's", "scrap_hound:HP_MORE", "%", 0.05, 0.5, 5.0)
	g = "Goblin Warrior"
	_add(p, g, "Health", "goblin:HP", "", 1.0, 1.0, 10000.0)
	_add(p, g, "Walking speed", "goblin:SPEED", "d", 5.0, 0.0, 600.0)
	_add(p, g, "What a chop does", "goblin:CHOP", "", 1.0, 0.0, 1000.0)
	_add(p, g, "Warning before it chops (cleaver up)", "goblin:WINDUP", "s", 0.05, 0.1, 5.0)
	_add(p, g, "Cleaver on the ground after a chop", "goblin:REST", "s", 0.05, 0.0, 5.0)
	_add(p, g, "Shortest wait between chops", "goblin:WAIT_MIN", "s", 0.1, 0.0, 20.0)
	_add(p, g, "Longest wait between chops", "goblin:WAIT_MAX", "s", 0.1, 0.0, 20.0)
	_add(p, g, "How far its chop reaches", "goblin:REACH", "d", 2.0, 10.0, 200.0)
	_add(p, g, "How many chop at one player at once", "goblin:CROWD", "n", 1.0, 1.0, 8.0)
	g = "Pebble Slinger"
	_add(p, g, "Health", "slinger:HP", "", 1.0, 1.0, 10000.0)
	_add(p, g, "Walking speed", "slinger:SPEED", "d", 5.0, 0.0, 600.0)
	_add(p, g, "Speed backing away", "slinger:FLEE", "d", 5.0, 0.0, 600.0)
	_add(p, g, "What a pebble does", "slinger:PEBBLE", "", 1.0, 0.0, 1000.0)
	_add(p, g, "Warning before it throws", "slinger:WINDUP", "s", 0.05, 0.2, 5.0)
	_add(p, g, "A pebble is in the air for", "slinger:FLIGHT", "s", 0.05, 0.2, 5.0)
	_add(p, g, "Shortest wait between throws", "slinger:RELOAD_MIN", "s", 0.1, 0.2, 20.0)
	_add(p, g, "Longest wait between throws", "slinger:RELOAD_MAX", "s", 0.1, 0.2, 20.0)
	_add(p, g, "It backs away when you are within", "slinger:NEAR", "d", 5.0, 0.0, 600.0)
	g = "Elite slinger"
	_add(p, g, "Health", "slinger:ELITE_HP", "", 1.0, 1.0, 10000.0)
	_add(p, g, "What its rock does", "slinger:ELITE_ROCK", "", 1.0, 0.0, 1000.0)
	_add(p, g, "Warning before it throws", "slinger:ELITE_WINDUP", "s", 0.05, 0.2, 5.0)
	_add(p, g, "The rock is in the air for", "slinger:ELITE_FLIGHT", "s", 0.05, 0.2, 5.0)
	_add(p, g, "Shards from a burst rock", "slinger:SHARDS", "n", 1.0, 1.0, 16.0)
	_add(p, g, "What a shard does", "slinger:SHARD_DAMAGE", "", 1.0, 0.0, 1000.0)
	_add(p, g, "How far a shard flies", "slinger:SHARD_REACH", "d", 5.0, 20.0, 600.0)
	g = "Scrap Brute"
	_add(p, g, "Health", "scrap_brute:HP", "", 1.0, 1.0, 10000.0)
	_add(p, g, "Walking speed", "scrap_brute:SPEED", "d", 2.0, 0.0, 600.0)
	_add(p, g, "What its swing does", "scrap_brute:CLUB", "", 1.0, 0.0, 1000.0)
	_add(p, g, "Warning before it swings", "scrap_brute:WINDUP", "s", 0.05, 0.2, 5.0)
	_add(p, g, "Open after a swing for (your time to hit it)", "scrap_brute:OPEN", "s", 0.05, 0.2, 10.0)
	_add(p, g, "How far its swing reaches", "scrap_brute:REACH", "d", 2.0, 20.0, 300.0)
	_add(p, g, "Blows on its shield that break it", "scrap_brute:BREAK_HITS", "n", 1.0, 1.0, 100.0)
	_add(p, g, "Stunned when its shield breaks", "scrap_brute:BREAK_STUN", "s", 0.1, 0.0, 10.0)
	_add(p, g, "Swing speed with its shield gone", "scrap_brute:BROKEN_PACE", "%", 0.05, 0.5, 3.0)
	g = "Elite brute"
	_add(p, g, "Health", "scrap_brute:ELITE_HP", "", 1.0, 1.0, 10000.0)
	_add(p, g, "What its swing does", "scrap_brute:ELITE_CLUB", "", 1.0, 0.0, 1000.0)
	_add(p, g, "A shield bash every so many attacks", "scrap_brute:BASH_EVERY", "n", 1.0, 2.0, 10.0)
	_add(p, g, "What the bash does", "scrap_brute:BASH", "", 1.0, 0.0, 1000.0)
	_add(p, g, "Warning before the bash", "scrap_brute:BASH_WINDUP", "s", 0.05, 0.2, 5.0)
	_add(p, g, "How hard the bash throws you back", "scrap_brute:BASH_PUSH", "d", 10.0, 0.0, 2000.0)
	_add(p, g, "Blows on its bronze shield that break it", "scrap_brute:ELITE_BREAK_HITS", "n", 1.0, 1.0, 100.0)
	g = "Goblin Shaman"
	_add(p, g, "Health", "shaman:HP", "", 1.0, 1.0, 10000.0)
	_add(p, g, "Walking speed", "shaman:SPEED", "d", 5.0, 0.0, 600.0)
	_add(p, g, "The staff is up before a bat comes for", "shaman:CAST_TIME", "s", 0.05, 0.2, 5.0)
	_add(p, g, "It calls a bat every", "shaman:CAST_EVERY", "s", 0.5, 1.0, 60.0)
	_add(p, g, "The most bats it keeps", "shaman:BATS", "n", 1.0, 1.0, 20.0)
	g = "Elite shaman"
	_add(p, g, "Health", "shaman:ELITE_HP", "", 1.0, 1.0, 10000.0)
	_add(p, g, "The most bats it keeps", "shaman:ELITE_BATS", "n", 1.0, 1.0, 20.0)
	_add(p, g, "Bats in one call", "shaman:ELITE_A_CAST", "n", 1.0, 1.0, 6.0)
	_add(p, g, "It wards a goblin every", "shaman:WARD_EVERY", "s", 0.5, 2.0, 120.0)
	_add(p, g, "A warded goblin cannot be hurt for", "shaman:WARD_TIME", "s", 0.1, 0.5, 30.0)
	g = "Bat"
	_add(p, g, "Health of a shaman's", "bat:HP", "", 1.0, 1.0, 10000.0)
	_add(p, g, "Health of the night's own", "bat:NIGHT_HP", "", 1.0, 1.0, 10000.0)
	_add(p, g, "What its nip does", "bat:NIP", "", 1.0, 0.0, 1000.0)
	_add(p, g, "Swooping speed", "bat:DIVE_SPEED", "d", 10.0, 50.0, 2000.0)
	_add(p, g, "Shortest wait between swoops", "bat:REST_MIN", "s", 0.1, 0.2, 20.0)
	_add(p, g, "Longest wait between swoops", "bat:REST_MAX", "s", 0.1, 0.2, 20.0)
	g = "Moor boar (leaves you alone until hit)"
	_add(p, g, "Health", "boar:HP", "", 1.0, 1.0, 10000.0)
	_add(p, g, "Trotting speed", "boar:TROT", "d", 5.0, 0.0, 600.0)
	_add(p, g, "What its charge does", "boar:GORE", "", 1.0, 0.0, 1000.0)
	_add(p, g, "Pawing the ground before it charges", "boar:WINDUP", "s", 0.05, 0.2, 5.0)
	_add(p, g, "Charge speed", "boar:CHARGE_SPEED", "d", 10.0, 100.0, 2000.0)
	_add(p, g, "How far it charges", "boar:CHARGE_DIST", "d", 5.0, 50.0, 800.0)
	_add(p, g, "It charges when you are within", "boar:CHARGE_FROM", "d", 5.0, 20.0, 800.0)
	_add(p, g, "How hard the charge throws you", "boar:PUSH", "d", 10.0, 0.0, 2000.0)
	_add(p, g, "Shortest wait between charges", "boar:COOL_MIN", "s", 0.1, 0.2, 20.0)
	_add(p, g, "Longest wait between charges", "boar:COOL_MAX", "s", 0.1, 0.2, 20.0)
	_add(p, g, "Dazed after charging into rock", "boar:DAZED", "s", 0.1, 0.2, 10.0)
	g = "Peat badger (leaves you alone until hit)"
	_add(p, g, "Health", "badger:HP", "", 1.0, 1.0, 10000.0)
	_add(p, g, "Speed", "badger:SPEED", "d", 5.0, 0.0, 600.0)
	_add(p, g, "What its bite does", "badger:BITE", "", 1.0, 0.0, 1000.0)
	_add(p, g, "Jaw open before it bites", "badger:BITE_WINDUP", "s", 0.05, 0.1, 5.0)
	_add(p, g, "How far its bite reaches", "badger:BITE_REACH", "d", 2.0, 4.0, 200.0)
	_add(p, g, "It digs in and is gone when down to", "badger:DIG_AT", "%", 0.05, 0.0, 1.0)
	_add(p, g, "Digging in takes", "badger:DIG_TIME", "s", 0.05, 0.1, 5.0)
	g = "Animals that run from you"
	_add(p, g, "They run at full speed for", "creature:BREATH", "s", 0.5, 0.5, 60.0)
	_add(p, g, "Out of breath, the share of it", "creature:TIRED", "%", 0.05, 0.05, 1.0)
	_add(p, g, "Off again within, of its sight", "wild:AGAIN", "%", 0.05, 0.0, 1.0)
	_add(p, g, "A tool's blow is heard this far", "noise:WORK", "d", 10.0, 0.0, 2000.0)
	_add(p, g, "A weapon's swing or shot is heard this far", "noise:BLOW", "d", 10.0, 0.0, 2000.0)
	_add(p, g, "Your steps are heard this far", "noise:STEPS", "d", 10.0, 0.0, 1000.0)
	_add(p, g, "Cow: runs when it sees you within", "herd:COW_SEES", "d", 10.0, 0.0, 1500.0)
	_add(p, g, "Cow: running speed", "herd:COW_RUN", "d", 5.0, 0.0, 600.0)
	_add(p, g, "Cow: stops once you are this far", "herd:COW_SAFE", "d", 10.0, 0.0, 1500.0)
	_add(p, g, "Crow: flies when it sees you within", "herd:CROW_SEES", "d", 10.0, 0.0, 1500.0)
	_add(p, g, "Crow: back after this long with nobody near", "herd:CROW_BACK", "s", 1.0, 1.0, 600.0)
	g = "Little critters (only to look at)"
	_add(p, g, "Little critters about (1 = on)", "critters:ON", "n", 1.0, 0.0, 1.0)
	_add(p, g, "How many, on screen and just off it", "critters:MOST", "n", 1.0, 0.0, 80.0)
	_add(p, g, "Under the hill, the share of that", "critters:UNDER", "%", 0.05, 0.0, 1.0)
	g = "Capercaillie (never fights)"
	_add(p, g, "Health", "capercaillie:HP", "", 1.0, 1.0, 10000.0)
	_add(p, g, "Strutting speed", "capercaillie:SPEED", "d", 5.0, 0.0, 600.0)
	_add(p, g, "Running-off speed", "capercaillie:FLEE", "d", 5.0, 0.0, 600.0)
	_add(p, g, "It runs when it sees you within", "capercaillie:SHY", "d", 5.0, 0.0, 1000.0)
	_add(p, g, "It runs until nobody is within", "capercaillie:SAFE", "d", 10.0, 50.0, 1500.0)
	_add(p, g, "Stops where it fans its tail", "capercaillie:DISPLAY", "%", 0.05, 0.0, 1.0)
	g = "Rock hare (bolts from you)"
	_add(p, g, "Health", "rock_hare:HP", "", 1.0, 1.0, 10000.0)
	_add(p, g, "It bolts when it sees you within", "rock_hare:SHY", "d", 5.0, 0.0, 1000.0)
	_add(p, g, "Bolting speed", "rock_hare:BOLT", "d", 5.0, 0.0, 800.0)
	_add(p, g, "One burst lasts", "rock_hare:BOLT_TIME", "s", 0.05, 0.1, 5.0)
	_add(p, g, "It sits up to look between bursts for", "rock_hare:LOOK", "s", 0.05, 0.0, 5.0)
	_add(p, g, "It stops once you are this far", "rock_hare:SAFE", "d", 10.0, 0.0, 1500.0)
	g = "Ptarmigan (flies off from you)"
	_add(p, g, "Health", "ptarmigan:HP", "", 1.0, 1.0, 10000.0)
	_add(p, g, "It goes up when it sees you within", "ptarmigan:SHY", "d", 5.0, 0.0, 1000.0)
	_add(p, g, "Flying speed", "ptarmigan:FLY", "d", 5.0, 0.0, 800.0)
	_add(p, g, "It flies this long before coming down", "ptarmigan:FLY_TIME", "s", 0.05, 0.1, 10.0)
	_add(p, g, "It comes down once you are this far", "ptarmigan:SAFE", "d", 10.0, 0.0, 1500.0)
	g = "Mountain goat (runs from you)"
	_add(p, g, "Health", "goat:HP", "", 1.0, 1.0, 10000.0)
	_add(p, g, "It runs when it sees you within", "goat:SHY", "d", 5.0, 0.0, 1000.0)
	_add(p, g, "Out of breath, it walks at", "goat:WALK", "d", 5.0, 0.0, 600.0)
	_add(p, g, "Running speed", "goat:RUN", "d", 5.0, 0.0, 800.0)
	_add(p, g, "A blow makes it run again for", "goat:RUN_TIME", "s", 0.1, 0.0, 20.0)
	_add(p, g, "It stops once you are this far", "goat:SAFE", "d", 10.0, 0.0, 1500.0)
	g = "All three moor creatures"
	_add(p, g, "They amble about home, up to (tiles)", "creature:WANDER", "n", 1.0, 0.0, 12.0)
	_add(p, g, "Ambling, the share of their speed", "creature:AMBLE", "%", 0.05, 0.1, 1.0)
	_add(p, g, "Left alone this long, they settle", "creature:SETTLE", "s", 0.5, 1.0, 120.0)
	_add(p, g, "...if nobody stands within", "creature:SETTLE_GAP", "d", 10.0, 0.0, 1500.0)
	g = "On the land"
	_add(p, g, "A killed enemy is back after (with nobody near)", "foes:BACK_AFTER", "s", 10.0, 2.0, 3600.0)
	_add(p, g, "Goblin ground round the Scrapyard (tiles)", "foe_plan:SCRAP_REACH", "n", 5.0, 0.0, 400.0)
	_add(p, g, "Goblin groups there a Brute leads", "foe_plan:SCRAP_BRUTE", "%", 0.05, 0.0, 1.0)
	_add(p, g, "Goblin groups there with a Shaman", "foe_plan:SCRAP_SHAMAN", "%", 0.05, 0.0, 1.0)
	_add(p, g, "Goblin groups there with war dogs", "foe_plan:SCRAP_HOUNDS", "%", 0.05, 0.0, 1.0)
	_add(p, g, "Of their slingers, how many are Goblin Warriors", "foe_plan:SCRAP_WARRIORS", "%", 0.05, 0.0, 1.0)
	_add(p, g, "Hound ground past the snow's edge (tiles)", "snow:HOUNDS_NEAR", "n", 5.0, 0.0, 300.0)
	_add(p, g, "Moor creature places that are boars'", "foe_plan:BOAR_SHARE", "%", 0.05, 0.0, 1.0)
	_add(p, g, "Moor creature places that are badgers'", "foe_plan:BADGER_SHARE", "%", 0.05, 0.0, 1.0)
	_add(p, g, "Moor places with rock hares", "foe_plan:HARE_SHARE", "%", 0.05, 0.0, 1.0)
	_add(p, g, "Moor places with ptarmigan (at heather)", "foe_plan:BIRD_SHARE", "%", 0.05, 0.0, 1.0)
	_add(p, g, "Moor places with mountain goats", "foe_plan:GOAT_SHARE", "%", 0.05, 0.0, 1.0)

	g = "Ore mite (stand-in)"
	_add(p, g, "No nests on the land (1 = none)", "mites:OFF", "n", 1.0, 0.0, 1.0)
	_add(p, g, "Health", "ore_mite:HP", "", 1.0, 1.0, 10000.0)
	_add(p, g, "Speed", "ore_mite:SPEED", "d", 5.0, 0.0, 600.0)
	_add(p, g, "Bite damage", "ore_mite:BITE", "", 1.0, 0.0, 500.0)
	_add(p, g, "It bites from", "ore_mite:REACH", "d", 2.0, 10.0, 200.0)
	_add(p, g, "The crouch before a snap", "ore_mite:WINDUP", "s", 0.05, 0.05, 5.0)
	_add(p, g, "Rest after a snap", "ore_mite:REST", "s", 0.1, 0.0, 10.0)
	_add(p, g, "The nest stirs when you are within", "ore_mite:TOUCH", "d", 5.0, 0.0, 600.0)
	_add(p, g, "A nest eats one ore every", "mites:EATS", "s", 5.0, 5.0, 3600.0)
	_add(p, g, "Ore tiles a nest eats at most", "mites:MOST", "n", 1.0, 0.0, 20.0)
	p = "Chests and loot"
	g = "Chests"
	_add(p, g, "Places with enemies that have a chest", "loot_plan:GUARDED_SHARE", "%", 0.01, 0.0, 1.0)
	_add(p, g, "Empty places that have a chest", "loot_plan:EMPTY_SHARE", "%", 0.01, 0.0, 1.0)
	_add(p, g, "Chests that hold a Blank stone", "loot_plan:BLANK", "%", 0.01, 0.0, 1.0)
	_add(p, g, "Blank stones a world's chests give", "loot:BLANK_CAP", "n", 1.0, 0.0, 20.0)
	_add(p, g, "Fewest coins in a chest", "loot_plan:COINS_MIN", "", 1.0, 0.0, 1000.0)
	_add(p, g, "Most coins in a chest", "loot_plan:COINS_MAX", "", 1.0, 0.0, 1000.0)
	_add(p, g, "Least ore in a chest", "loot_plan:ORE_MIN", "n", 1.0, 1.0, 20.0)
	_add(p, g, "Most ore in a chest", "loot_plan:ORE_MAX", "n", 1.0, 1.0, 20.0)
	_add(p, g, "Most copper ore in a chest", "loot_plan:COPPER_MOST", "n", 1.0, 1.0, 20.0)
	_add(p, g, "Memory in a chest", "loot_plan:MEMORY", "", 1.0, 0.0, 10000.0)
	_add(p, g, "A named place's chest holds", "loot_plan:RICH", "%", 0.1, 1.0, 10.0)
	_add(p, g, "A hidden room's chest holds", "loot_plan:HIDDEN", "%", 0.1, 1.0, 10.0)
	_add(p, g, "The first chest, by the cave, holds", "loot_plan:FIRST", "%", 0.05, 0.1, 2.0)
	_add(p, g, "Chests that hold a found weapon part", "loot_plan:PART_ODDS/chest", "%", 0.05, 0.0, 1.0)
	_add(p, g, "A named place's chests that hold one", "loot_plan:PART_ODDS/site", "%", 0.05, 0.0, 1.0)
	g = "Found weapon parts"
	_add(p, g, "Ordinary enemies that leave one", "loot:ENEMY_PART", "%", 0.01, 0.0, 1.0)
	_add(p, g, "Elites that leave one", "loot:ELITE_PART", "%", 0.05, 0.0, 1.0)
	_add(p, g, "Of Stone and of Wind: more damage by", "build:ELEMENT_BONUS", "%", 0.05, 0.0, 2.0)
	_add(p, g, "Of Might: more damage by", "build:MIGHT", "%", 0.01, 0.0, 1.0)
	_add(p, g, "An epic grip's seat quirk is worth", "build:QUIRK", "%", 0.01, 0.0, 1.0)
	_add(p, g, "A quick grip: attack speed", "build:LEANS/fast/speed", "%", 0.01, 0.0, 1.0)
	_add(p, g, "A light-footed grip: walk speed, attacking", "build:LEANS/move/swing_move", "%", 0.01, 0.0, 1.0)
	_add(p, g, "A heavy grip: damage", "build:LEANS/heavy/damage", "%", 0.01, 0.0, 1.0)
	_add(p, g, "Seats, a rare main part (tin to bronze)", "build:HEAD_SEATS/rare", "n", 1.0, 0.0, 4.0)
	_add(p, g, "Seats, an epic main part (tin to bronze)", "build:HEAD_SEATS/epic", "n", 1.0, 0.0, 4.0)
	_add(p, g, "Seats, a rare grip (tin to bronze)", "build:GRIP_SEATS/rare", "n", 1.0, 0.0, 4.0)
	_add(p, g, "Seats, an epic grip (tin to bronze)", "build:GRIP_SEATS/epic", "n", 1.0, 0.0, 4.0)
	g = "Memory for a kill"
	_add(p, g, "Snow hound", "loot:MEMORY_FOR/hound", "", 1.0, 0.0, 10000.0)
	_add(p, g, "Pebble Slinger", "loot:MEMORY_FOR/slinger", "", 1.0, 0.0, 10000.0)
	_add(p, g, "Goblin Warrior", "loot:MEMORY_FOR/goblin", "", 1.0, 0.0, 10000.0)
	_add(p, g, "Scrap Brute", "loot:MEMORY_FOR/scrap_brute", "", 1.0, 0.0, 10000.0)
	_add(p, g, "Goblin Shaman", "loot:MEMORY_FOR/shaman", "", 1.0, 0.0, 10000.0)
	_add(p, g, "Moor boar", "loot:MEMORY_FOR/boar", "", 1.0, 0.0, 10000.0)
	_add(p, g, "Peat badger", "loot:MEMORY_FOR/badger", "", 1.0, 0.0, 10000.0)
	_add(p, g, "Capercaillie", "loot:MEMORY_FOR/capercaillie", "", 1.0, 0.0, 10000.0)
	_add(p, g, "Scrap hound", "loot:MEMORY_FOR/scrap_hound", "", 1.0, 0.0, 10000.0)
	_add(p, g, "Rock hare", "loot:MEMORY_FOR/rock_hare", "", 1.0, 0.0, 10000.0)
	_add(p, g, "Ptarmigan", "loot:MEMORY_FOR/ptarmigan", "", 1.0, 0.0, 10000.0)
	_add(p, g, "Mountain goat", "loot:MEMORY_FOR/goat", "", 1.0, 0.0, 10000.0)
	_add(p, g, "Any elite", "loot:ELITE_MEMORY", "", 1.0, 0.0, 10000.0)
	g = "What the wildlife leaves (each player)"
	_add(p, g, "Rock hare: small hides", "loot:DROPS/rock_hare/hide_small", "n", 1.0, 0.0, 20.0)
	_add(p, g, "Rock hare: gut", "loot:DROPS/rock_hare/gut", "n", 1.0, 0.0, 20.0)
	_add(p, g, "Mountain goat: large hides", "loot:DROPS/goat/hide_large", "n", 1.0, 0.0, 20.0)
	_add(p, g, "Mountain goat: horns", "loot:DROPS/goat/goat_horn", "n", 1.0, 0.0, 20.0)
	_add(p, g, "Ptarmigan: feathers", "loot:DROPS/ptarmigan/feather", "n", 1.0, 0.0, 20.0)
	_add(p, g, "Cliff hound: fangs", "loot:DROPS/hound/hound_fang", "n", 1.0, 0.0, 20.0)
	_add(p, g, "Cliff hound: how often it has one", "loot:FANG_CHANCE", "%", 0.05, 0.0, 1.0)
	g = "What an elite leaves"
	_add(p, g, "Fewest coins", "loot:ELITE_COINS_MIN", "", 1.0, 0.0, 1000.0)
	_add(p, g, "Most coins", "loot:ELITE_COINS_MAX", "", 1.0, 0.0, 1000.0)
	_add(p, g, "Least ore", "loot:ELITE_ORE_MIN", "n", 1.0, 1.0, 20.0)
	_add(p, g, "Most ore", "loot:ELITE_ORE_MAX", "n", 1.0, 1.0, 20.0)
	g = "Memory for work"
	_add(p, g, "A tile of tin ore mined", "loot:WORK_MEMORY/tin_ore", "", 1.0, 0.0, 1000.0)
	_add(p, g, "A tile of copper ore mined", "loot:WORK_MEMORY/copper_ore", "", 1.0, 0.0, 1000.0)
	_add(p, g, "A pine felled", "loot:WORK_MEMORY/wood", "", 1.0, 0.0, 1000.0)

	p = "Levelling"
	g = "The forge's levels"
	_add(p, g, "Memory from each player for level 1", "levels:FIRST_LEVEL", "", 10.0, 10.0, 100000.0)
	_add(p, g, "Every level after it needs this much more", "levels:LEVEL_STEP", "", 10.0, 0.0, 100000.0)
	_add(p, g, "The highest level", "levels:LEVEL_CAP", "n", 1.0, 1.0, 99.0)
	_add(p, g, "Forgetting your perks costs, a perk", "levels:FORGET_COST", "", 5.0, 0.0, 10000.0)
	_add(p, g, "Trees wait for the smith's journal (1)", "trees_wait:ON", "n", 1.0, 0.0, 1.0)
	g = "Falling"
	_add(p, g, "Carried Memory left where you fell", "levels:FALL_MEMORY", "%", 0.05, 0.0, 1.0)
	_add(p, g, "Coins lost for good", "levels:FALL_COINS", "%", 0.05, 0.0, 1.0)
	g = "Knocked out, with a friend"
	_add(p, g, "Hold Use this long to get them up", "downed:UP_TIME", "s", 0.5, 0.1, 60.0)
	_add(p, g, "They get up with this much health", "downed:UP_HEALTH", "%", 0.05, 0.05, 1.0)
	_add(p, g, "Helping Hand: times as long", "downed:HAND", "%", 0.05, 0.05, 1.0)
	_add(p, g, "They wake at the forge after", "downed:LIE_TIME", "s", 5.0, 1.0, 600.0)
	g = "A sign that a perk worked"
	_add(p, g, "Its icon by your health (1 = on)", "perklights:ON", "n", 1.0, 0.0, 1.0)
	g = "Every damage perk"
	_add(p, g, "All together never more than", "levels:MORE_MOST", "%", 0.05, 0.0, 3.0)
	g = "Striker"
	_add(p, g, "Punish: more crit chance, at most", "striker:PUNISH", "%", 0.01, 0.0, 1.0)
	_add(p, g, "Close Call: of a Focus or Force bar", "striker:CLOSE_METER", "%", 0.05, 0.0, 1.0)
	_add(p, g, "Close Call: arrows", "striker:CLOSE_ARROWS", "n", 1.0, 0.0, 20.0)
	_add(p, g, "Close Call: of your mana", "striker:CLOSE_MANA", "%", 0.05, 0.0, 1.0)
	_add(p, g, "Flank: more from behind", "striker:FLANK", "%", 0.01, 0.0, 1.0)
	_add(p, g, "Hot Streak: more for each crit", "striker:STREAK", "%", 0.01, 0.0, 1.0)
	_add(p, g, "Hot Streak: at most", "striker:STREAK_MOST", "%", 0.01, 0.0, 1.0)
	_add(p, g, "Hot Streak: gone after", "striker:STREAK_TIME", "s", 0.5, 0.5, 60.0)
	_add(p, g, "Third Wind: every so many finishers", "striker:WIND_EVERY", "n", 1.0, 1.0, 20.0)
	_add(p, g, "Achilles Heel: walks slower by", "striker:HEEL", "%", 0.05, 0.0, 0.9)
	_add(p, g, "Achilles Heel: for", "striker:HEEL_TIME", "s", 0.5, 0.0, 30.0)
	_add(p, g, "Execution: below this much health", "striker:EXECUTE_BELOW", "%", 0.05, 0.0, 1.0)
	_add(p, g, "Execution: more on elites and bosses", "striker:EXECUTE_MORE", "%", 0.05, 0.0, 3.0)
	g = "Warden"
	_add(p, g, "A taunt lasts", "warden:TAUNT_TIME", "s", 0.5, 0.5, 60.0)
	_add(p, g, "On a boss", "warden:TAUNT_BOSS", "s", 0.5, 0.5, 60.0)
	_add(p, g, "Then no taunt for", "warden:TAUNT_REST", "s", 1.0, 0.0, 120.0)
	_add(p, g, "The taunted hurt you less by", "warden:TAUNT_SOFTEN", "%", 0.05, 0.0, 1.0)
	_add(p, g, "Close is (a tile is 32)", "warden:RING", "", 10.0, 20.0, 1000.0)
	_add(p, g, "Bodyguard: a friend below", "warden:GUARD_BELOW", "%", 0.05, 0.0, 1.0)
	_add(p, g, "Bodyguard: you take", "warden:GUARD_SHARE", "%", 0.05, 0.0, 1.0)
	_add(p, g, "Payback: every so many hits", "warden:PAYBACK_EVERY", "n", 1.0, 1.0, 20.0)
	_add(p, g, "Payback: of your defence", "warden:PAYBACK_SHARE", "%", 0.01, 0.0, 10.0)
	_add(p, g, "Shoulder Charge: shoves", "warden:SHOVE", "", 20.0, 0.0, 2000.0)
	_add(p, g, "Shoulder Charge: flat for", "warden:FLAT", "s", 0.1, 0.0, 10.0)
	_add(p, g, "Rally: less damage by", "warden:RALLY_LESS", "%", 0.05, 0.0, 1.0)
	_add(p, g, "Rally: for", "warden:RALLY_TIME", "s", 0.5, 0.0, 60.0)
	_add(p, g, "Unbroken: untouchable for", "warden:UNBROKEN_TIME", "s", 0.5, 0.0, 30.0)
	_add(p, g, "Unbroken: once every", "warden:UNBROKEN_EVERY", "s", 5.0, 1.0, 600.0)
	g = "Mender"
	_add(p, g, "Kindle: a Spark every", "mender:SPARK_EVERY", "s", 0.5, 0.0, 60.0)
	_add(p, g, "Kindle: it heals", "mender:SPARK_HEAL", "%", 0.01, 0.0, 1.0)
	_add(p, g, "Kindle: it lies for", "mender:SPARK_LIFE", "s", 0.5, 2.5, 120.0)
	_add(p, g, "Banked Warmth: a shield of", "mender:BANK", "%", 0.01, 0.0, 1.0)
	_add(p, g, "Banked Warmth: at most", "mender:BANK_MOST", "%", 0.01, 0.0, 1.0)
	_add(p, g, "Hearth: out of the fight for", "mender:CALM", "s", 1.0, 0.0, 60.0)
	_add(p, g, "Hearth: standing still for", "mender:STILL", "s", 0.5, 0.0, 30.0)
	_add(p, g, "Hearth: how far (a tile is 32)", "mender:HEARTH_REACH", "", 10.0, 20.0, 1000.0)
	_add(p, g, "Hearth: heals a second", "mender:HEARTH_HEAL", "%", 0.005, 0.0, 1.0)
	_add(p, g, "Hearth: goes on for", "mender:GLOW_TIME", "s", 5.0, 0.0, 600.0)
	_add(p, g, "Hearth: and then a second", "mender:GLOW_HEAL", "%", 0.001, 0.0, 1.0)
	_add(p, g, "Drift: from how far", "mender:DRIFT_REACH", "", 20.0, 20.0, 1000.0)
	_add(p, g, "Drift: how fast", "mender:DRIFT_SPEED", "", 10.0, 0.0, 600.0)
	_add(p, g, "Drift: lasts times as long", "mender:DRIFT_LIFE", "", 0.5, 1.0, 10.0)
	_add(p, g, "Bolster: more damage", "mender:BOLSTER", "%", 0.01, 0.0, 1.0)
	_add(p, g, "Bolster: for", "mender:BOLSTER_TIME", "s", 0.5, 0.0, 60.0)
	_add(p, g, "Flare: how far", "mender:FLARE_REACH", "", 10.0, 10.0, 600.0)
	_add(p, g, "Flare: share of a blow", "mender:FLARE_SHARE", "%", 0.1, 0.0, 10.0)
	_add(p, g, "Flare: shoves", "mender:FLARE_SHOVE", "", 20.0, 0.0, 2000.0)
	_add(p, g, "Mending Runes: a friend heals", "mender:MEND", "%", 0.01, 0.0, 1.0)
	_add(p, g, "Mending Runes: alone, you heal", "mender:MEND_ALONE", "%", 0.01, 0.0, 1.0)
	_add(p, g, "Mending Runes: each once in", "mender:MEND_EVERY", "s", 1.0, 0.0, 60.0)
	g = "Ore Sense (Delver)"
	_add(p, g, "How far it sees, in tiles", "levels:ORE_SENSE_TILES", "", 1.0, 1.0, 40.0)
	g = "The Delver's other perks"
	_add(p, g, "Vein Breaker: blows cracked ore takes", "delver:SHARE", "%", 0.05, 0.05, 1.0)
	_add(p, g, "Recall: hold Use for", "delver:RECALL_TIME", "s", 0.5, 0.1, 30.0)
	_add(p, g, "Recall: lost on the way", "delver:RECALL_LOST", "%", 0.05, 0.0, 0.9)
	_add(p, g, "Laden: harder hits, at the most", "delver:LADEN_MOST", "%", 0.01, 0.0, 1.0)
	_add(p, g, "Laden: levels' worth of Memory for that", "delver:LADEN_FULL", "", 0.25, 0.25, 10.0)
	_add(p, g, "Ore Knowledge, tin: quicker attacks", "delver:TIN_QUICKER", "%", 0.01, 0.0, 1.0)
	_add(p, g, "Ore Knowledge, copper: crit chance", "delver:COPPER_CRIT", "%", 0.01, 0.0, 1.0)

	p = "Pip and waystone"
	g = "Hints for a new player (1 = on)"
	_add(p, g, "The goal counts the horn's pieces", "hints:HORN", "n", 1.0, 0.0, 1.0)
	_add(p, g, "Pip says once to have bronze first", "hints:BRONZE", "n", 1.0, 0.0, 1.0)
	_add(p, g, "The pickaxe's button at the first ore", "hints:PICKAXE", "n", 1.0, 0.0, 1.0)
	g = "Pip"
	_add(p, g, "Blows to break his cage", "folk:CAGE_BLOWS", "n", 1.0, 1.0, 20.0)
	_add(p, g, "A tin bar costs, in coins", "folk:TIN_PRICE", "", 1.0, 0.0, 1000.0)
	_add(p, g, "A copper bar costs, in coins", "folk:COPPER_PRICE", "", 1.0, 0.0, 1000.0)
	_add(p, g, "His accessory costs, in coins", "folk:ACCESSORY_PRICE", "", 1.0, 0.0, 10000.0)
	_add(p, g, "The bronze blueprint costs, in coins", "folk:BLUEPRINT_PRICE", "", 1.0, 0.0, 10000.0)
	_add(p, g, "Smoke at the screen's edge: puffs (0 none)", "folk:SMOKE_SIGN", "n", 1.0, 0.0, 10.0)
	_add(p, g, "His shop opens without a room (1 = on)", "folk:ROOM_FREE", "n", 1.0, 0.0, 1.0)
	_add(p, g, "Wanderer's Boots cost, in coins", "wares:BOOTS_PRICE", "", 1.0, 0.0, 1000.0)
	_add(p, g, "Wanderer's Boots: how much faster you walk", "wares:BOOTS_PACE", "%", 0.01, 0.0, 1.0)
	_add(p, g, "An empty bottle costs, in coins", "wares:BOTTLE_PRICE", "", 1.0, 0.0, 1000.0)
	_add(p, g, "Feathered Boots: how much faster again", "wares:FEATHER_PACE", "%", 0.01, 0.0, 1.0)
	_add(p, g, "A buried-cache map costs, in coins", "wares:MAP_PRICE", "", 1.0, 0.0, 1000.0)
	g = "The waystones"
	_add(p, g, "The Old Quarry's takes: stone", "wayplan:NEAR_COST/stone", "n", 1.0, 0.0, 99.0)
	_add(p, g, "The Old Quarry's takes: tin bars", "wayplan:NEAR_COST/tin_bar", "n", 1.0, 0.0, 99.0)
	_add(p, g, "One nearer than 130 tiles takes: stone", "wayplan:MID_COST/stone", "n", 1.0, 0.0, 99.0)
	_add(p, g, "One nearer than 130 tiles takes: tin bars", "wayplan:MID_COST/tin_bar", "n", 1.0, 0.0, 99.0)
	_add(p, g, "One nearer than 130 tiles takes: copper bars", "wayplan:MID_COST/copper_bar", "n", 1.0, 0.0, 99.0)
	_add(p, g, "One farther out takes: copper bars", "wayplan:FAR_COST/copper_bar", "n", 1.0, 0.0, 99.0)
	_add(p, g, "The Scrapyard's takes: bronze bars", "wayplan:LAST_COST/bronze_bar", "n", 1.0, 0.0, 99.0)
	_add(p, g, "Mending clears the map round it, tiles", "waystones:CLEARS", "", 1.0, 0.0, 200.0)
	g = "Granite"
	_add(p, g, "Chest behind it: times the coins, Memory", "granite:RICH_COINS", "", 0.1, 1.0, 10.0)
	_add(p, g, "Shoddy blows it takes (bronze only)", "tools:NEED/granite", "n", 1.0, 1.0, 50.0)
	g = "The keepers' beacons"
	_add(p, g, "Wood one burns", "beacons:WOOD", "n", 1.0, 1.0, 100.0)
	_add(p, g, "Tiles round it that the map shows", "beacons:REVEALS", "", 1.0, 1.0, 200.0)
	_add(p, g, "Tiles round it safe from night attacks", "beacons:SAFE", "", 1.0, 0.0, 100.0)
	_add(p, g, "Memory for each player when one is lit", "beacons:MEMORY", "n", 5.0, 0.0, 1000.0)
	g = "Cracks in the rock"
	_add(p, g, "Memory for each player from a keepers' cache", "cracks:MEMORY", "n", 5.0, 0.0, 1000.0)
	_add(p, g, "Bats asleep in one, fewest", "grottos:BATS_MIN", "n", 1.0, 0.0, 20.0)
	_add(p, g, "Bats asleep in one, most", "grottos:BATS_MAX", "n", 1.0, 0.0, 20.0)
	_add(p, g, "Blows to chip out what is frozen in", "grottos:ICE_BLOWS", "n", 1.0, 1.0, 50.0)
	g = "Little scenes on the long paths"
	_add(p, g, "Before the first in a world", "scenes:FIRST", "s", 10.0, 1.0, 7200.0)
	_add(p, g, "From the end of one to the next", "scenes:EVERY", "s", 10.0, 1.0, 7200.0)
	_add(p, g, "How often each may come in a day", "scenes:A_DAY", "n", 1.0, 0.0, 50.0)
	_add(p, g, "Goblins against hounds, their blows", "rivals:SHARE", "%", 0.05, 0.0, 5.0)
	_add(p, g, "The thief runs at (you walk at 143)", "thief:RUN", "", 2.0, 20.0, 400.0)
	g = "The Old Quarry's blasting kegs"
	_add(p, g, "Walking pace with a keg in your arms", "quarry:KEG_PACE", "%", 0.05, 0.1, 1.0)
	_add(p, g, "The fuse burns", "quarry:FUSE", "s", 0.25, 0.5, 20.0)
	_add(p, g, "How far a blast reaches", "quarry:BLAST", "d", 4.0, 20.0, 400.0)
	_add(p, g, "A blast's damage to a player", "quarry:BLAST_HURT", "", 1.0, 0.0, 1000.0)
	_add(p, g, "A blast's damage to an enemy", "quarry:BLAST_FOE", "", 1.0, 0.0, 10000.0)
	_add(p, g, "A goblin goes for a keg left alone this long", "quarry:GRAB_AFTER", "s", 5.0, 0.5, 3600.0)
	_add(p, g, "A keg left off screen goes back after", "quarry:HOME_AFTER", "s", 10.0, 0.5, 7200.0)
	g = "The Keeper's Watchpost"
	_add(p, g, "The ghost's walking pace", "watchpost:GHOST_PACE", "", 2.0, 10.0, 300.0)
	_add(p, g, "He waits when you are this far behind", "watchpost:GHOST_WAITS", "", 0.5, 1.0, 40.0)
	_add(p, g, "He stands at the door he shows", "watchpost:GHOST_STANDS", "s", 0.2, 0.0, 30.0)
	_add(p, g, "Between two of his walks", "watchpost:GHOST_AGAIN", "s", 5.0, 1.0, 600.0)
	_add(p, g, "By waystone, unseen by the camp for", "watchpost:ARRIVE_CALM", "s", 0.5, 0.0, 60.0)
	g = "Nib and his caches"
	_add(p, g, "Nib's pace beside you", "nib:TROT", "", 5.0, 20.0, 600.0)
	_add(p, g, "Nib's pace catching up", "nib:DASH", "", 5.0, 20.0, 900.0)
	_add(p, g, "He smells a cache from, in tiles", "nib:SMELL", "", 1.0, 1.0, 60.0)
	_add(p, g, "He goes home when left behind, in tiles", "nib:LOST", "", 1.0, 12.0, 200.0)
	_add(p, g, "Stand still this long to tell him something", "nib:STILL", "s", 0.1, 0.0, 10.0)
	_add(p, g, "A cache's coins, at least", "nib:CACHE_COINS_MIN", "n", 1.0, 0.0, 500.0)
	_add(p, g, "A cache's coins, at most", "nib:CACHE_COINS_MAX", "n", 1.0, 0.0, 500.0)
	_add(p, g, "A cache holds a weapon part", "nib:CACHE_PART", "%", 0.05, 0.0, 1.0)
	_add(p, g, "Memory for everybody in a cache", "nib:CACHE_MEMORY", "n", 1.0, 0.0, 200.0)
	_add(p, g, "Quiet after barking at a hidden room", "nib:WALL_AGAIN", "s", 5.0, 5.0, 600.0)
	_add(p, g, "He smells the Den's packed snow from, in tiles", "nib:DRIFT", "", 1.0, 1.0, 60.0)
	_add(p, g, "He digs it out in", "nib:DIG_OUT", "s", 0.2, 0.2, 30.0)
	g = "The Hound Den"
	_add(p, g, "Thin ice gives way after", "den_rooms:BREAK", "s", 0.05, 0.1, 20.0)
	_add(p, g, "The hole freezes over after", "den_rooms:MEND", "s", 1.0, 0.5, 600.0)
	_add(p, g, "Falling in costs, in health", "den_rooms:COLD", "", 1.0, 0.0, 100.0)
	_add(p, g, "Each further second in the water costs", "cold_water:AGAIN", "", 1.0, 0.0, 100.0)
	_add(p, g, "The pace in the icy water, against walking", "cold_water:PACE", "%", 0.02, 0.1, 1.0)
	_add(p, g, "Quick blows for the packed snow", "den_rooms:SNOW_BLOWS", "n", 1.0, 1.0, 60.0)
	_add(p, g, "A strike costs the leader, of its health", "den_hunt:SHARE", "%", 0.05, 0.05, 0.5)
	_add(p, g, "The leader's health out in the tunnels", "den_hunt:MORE", "%", 0.25, 0.25, 10.0)
	_add(p, g, "From its howl until it comes", "den_hunt:WARN", "s", 0.1, 0.0, 10.0)
	_add(p, g, "The Dowsing Rod reaches this far, in tiles", "dowsing:REACH", "", 1.0, 3.0, 40.0)
	_add(p, g, "The shovel costs, in coins", "folk:SHOVEL_PRICE", "", 1.0, 0.0, 1000.0)
	g = "Echo Gorge's bells"
	_add(p, g, "Between two notes of the tune", "gorge:NOTE_GAP", "s", 0.05, 0.2, 4.0)
	_add(p, g, "The echo, as a share of the sound", "gorge:ECHO", "%", 0.02, 0.0, 0.9)
	_add(p, g, "The echo comes after", "gorge:ECHO_AFTER", "s", 0.02, 0.05, 0.7)
	_add(p, g, "A wrong bell can bring new hounds every", "gorge:COME_AGAIN", "s", 5.0, 0.0, 600.0)
	g = "Cairn Field's stones"
	_add(p, g, "Walking pace with a stone", "cairns:STONE_PACE", "%", 0.02, 0.2, 1.0)
	_add(p, g, "A stone left behind is home after", "cairns:HOME_AFTER", "s", 1.0, 1.0, 120.0)
	_add(p, g, "Left behind: tiles from everybody", "cairns:HOME_FAR", "n", 1.0, 8.0, 60.0)
	g = "The Fault's blood altar"
	_add(p, g, "Health for each player after the first", "fault:WAVE_HP", "%", 0.05, 0.0, 3.0)
	_add(p, g, "Touching it to the first of them", "fault:FIRST_AFTER", "s", 0.2, 0.2, 10.0)
	_add(p, g, "One wave to the next", "fault:WAVE_GAP", "s", 0.2, 0.2, 20.0)
	_add(p, g, "One killed outside the ring to the next", "fault:LATE", "s", 0.5, 0.5, 20.0)
	_add(p, g, "Everybody gone: the rest leave after", "fault:GIVE_UP", "s", 0.5, 1.0, 60.0)
	g = "The keepers' pages"
	_add(p, g, "Memory each once the smith has them all", "pages:REWARD", "n", 5.0, 0.0, 500.0)
	g = "Side quests, the smith and Pip"
	_add(p, g, "Memory each for a side quest", "errands:REWARD", "n", 5.0, 0.0, 500.0)
	_add(p, g, "With his tongs the smith needs less", "reforge:LESS", "%", 0.01, 0.0, 0.9)
	_add(p, g, "After three parts Pip pays more", "trade:MORE", "%", 0.05, 0.0, 3.0)

	g = "Follow the light (test)"
	_add(p, g, "The light never fires (1 = never)", "light_on:OFF", "n", 1.0, 0.0, 1.0)
	_add(p, g, "How strong it is", "light_on:STRENGTH", "%", 0.05, 0.0, 1.0)
	_add(p, g, "Its tallest blaze at home", "light_on:BLAZE", "s", 1.0, 1.0, 600.0)
	_add(p, g, "The far pillar, tiles high", "light_on:HEIGHT", "", 1.0, 4.0, 80.0)
	p = "Inventory"
	g = "What everybody carries"
	_add(p, g, "Backpack: 0 none, 1 Hide, 2 Leather, 3 Large", "bag:LAB_PACK", "n", 1.0, 0.0, 3.0)
	_add(p, g, "Satchel: 0 the first, 1 Hide, 2 Leather, 3 Large", "gear:LAB_SATCHEL", "n", 1.0, 0.0, 3.0)
	_add(p, g, "Give everyone every accessory: 1 is yes", "gear:LAB_GIVE", "n", 1.0, 0.0, 1.0)
	g = "The wee farm"
	_add(p, g, "Hoe, can and seeds to try (1 yes)", "farm:LAB_KIT", "n", 1.0, 0.0, 1.0)
	_add(p, g, "Everything grows this much faster", "farm:SPEED", "", 1.0, 0.0, 500.0)
	_add(p, g, "A plant takes, days in wet earth", "farm:PLANT_DAYS", "", 0.25, 0.05, 20.0)
	_add(p, g, "A sapling takes, days in wet earth", "farm:TREE_DAYS", "", 0.25, 0.05, 40.0)
	_add(p, g, "In dry earth they grow at", "farm:DRY", "%", 0.05, 0.0, 1.0)
	_add(p, g, "Watered earth stays wet, days", "farm:WET_DAYS", "", 0.25, 0.05, 20.0)
	_add(p, g, "Tiles a full can waters", "farm:HOLDS", "n", 1.0, 1.0, 99.0)
	_add(p, g, "A ripe plant gives", "farm:GIVES", "n", 1.0, 1.0, 20.0)
	_add(p, g, "... and a second seed", "farm:SEED_AGAIN", "%", 0.05, 0.0, 1.0)
	_add(p, g, "A wild plant drops its seed", "farm:WILD_SEED", "%", 0.05, 0.0, 1.0)
	_traces(p)
	g = "Base building"
	_add(p, g, "Everybody gets a building kit (1)", "homes:LAB_KIT", "n", 1.0, 0.0, 1.0)
	_add(p, g, "Test stations (0 none; next world)", "homes:TEST_STATIONS", "n", 1.0, 0.0, 2.0)
	_add(p, g, "The Builder's Tool reaches this many tiles", "homes:REACH", "", 0.5, 1.5, 6.0)
	_add(p, g, "A wall torch lights this far (16 is a tile)", "homes:TORCH_REACH", "", 2.0, 16.0, 120.0)
	_add(p, g, "A tin lantern lights this far (16 is a tile)", "homes:LANTERN_REACH", "", 2.0, 16.0, 120.0)
	_add(p, g, "Put down, a thing drops this far (0 none)", "settle:DROP", "d", 1.0, 0.0, 40.0)
	g = "Healing potions"
	_add(p, g, "Everybody always has at least (0 is off)", "tools:LAB_POTIONS", "n", 1.0, 0.0, 10.0)
	_add(p, g, "One gives back this share of your health", "tools:POTION_HEAL", "%", 0.05, 0.05, 1.0)
	_add(p, g, "Another can be drunk after", "tools:POTION_WAIT", "s", 1.0, 0.0, 90.0)
	_add(p, g, "An ordinary chest holds one", "loot_plan:POTION", "%", 0.05, 0.0, 1.0)
	_add(p, g, "A named or hidden room's chest holds two", "loot_plan:POTION_RICH", "%", 0.05, 0.0, 1.0)
	_add(p, g, "Pip sells one for, in coins", "folk:POTION_PRICE", "", 1.0, 0.0, 1000.0)
	g = "Brewed potions"
	_add(p, g, "Everybody always has one of each (1)", "brews:LAB_KIT", "n", 1.0, 0.0, 1.0)
	_add(p, g, "One works for", "brews:LASTS", "s", 10.0, 5.0, 1800.0)
	_add(p, g, "Swiftfoot: walking is faster by", "brews:SWIFT", "%", 0.01, 0.0, 1.0)
	_add(p, g, "Ironhide: every hit hurts less by", "brews:IRON", "%", 0.01, 0.0, 0.9)
	_add(p, g, "Mending: health back each second", "brews:MEND", "%", 0.001, 0.0, 0.1)
	_add(p, g, "Night-eye: map clears times as far", "brews:SIGHT", "", 0.1, 1.0, 3.0)
	_add(p, g, "A rock hare leaves its foot", "brews:FOOT_CHANCE", "%", 0.05, 0.0, 1.0)
	_add(p, g, "Land with moor moss (next world)", "brews:MOSS_SHARE", "%", 0.05, 0.0, 1.0)
	g = "Scrap armour"
	_add(p, g, "Scrap helm: defence", "armour:DEFENCE/scrap_helm", "n", 1.0, 0.0, 60.0)
	_add(p, g, "Scrap jerkin: defence", "armour:DEFENCE/scrap_jerkin", "n", 1.0, 0.0, 60.0)
	_add(p, g, "Scrap leg guards: defence", "armour:DEFENCE/scrap_boots", "n", 1.0, 0.0, 60.0)
	_add(p, g, "Defence that halves a hit", "armour:DEFENCE_HALF", "n", 5.0, 5.0, 1500.0)
	_add(p, g, "All of it together never more than", "armour:DEFENCE_MOST", "%", 0.05, 0.0, 0.95)
	_add(p, g, "An ordinary chest holds a piece", "loot_plan:ARMOUR", "%", 0.05, 0.0, 1.0)
	_add(p, g, "A named place's chest holds a piece", "loot_plan:ARMOUR_RICH", "%", 0.05, 0.0, 1.0)
	_add(p, g, "A hidden room's chest holds a piece", "loot_plan:ARMOUR_HIDDEN", "%", 0.05, 0.0, 1.0)
	_add(p, g, "Pip sells the helm for, in coins", "armour:PRICE/scrap_helm", "", 1.0, 0.0, 1000.0)
	_add(p, g, "Pip sells the jerkin for, in coins", "armour:PRICE/scrap_jerkin", "", 1.0, 0.0, 1000.0)
	_add(p, g, "Pip sells the leg guards for, in coins", "armour:PRICE/scrap_boots", "", 1.0, 0.0, 1000.0)
	g = "Smelter, workbench and anvil (test)"
	_add(p, g, "Ore for one bar", ["stations:NEEDS/tin_bar/tin_ore", "stations:NEEDS/copper_bar/copper_ore"], "n", 1.0, 1.0, 20.0)
	_add(p, g, "Chests nearby lend: tiles (0 off)", "near:TILES", "", 1.0, 0.0, 30.0)
	_add(p, g, "Every recipe shows from the start (1)", "near:ALL", "n", 1.0, 0.0, 1.0)
	_add(p, g, "The smelter glows after a bar for", "stations:LIT", "s", 0.5, 0.0, 60.0)
	_add(p, g, "Small hides for the Hide Pack", "wares:TAKES/pack_hide/hide_small", "n", 1.0, 1.0, 40.0)
	_add(p, g, "Large hides for the Hide Satchel", "wares:TAKES/satchel_hide/hide_large", "n", 1.0, 1.0, 40.0)
	_add(p, g, "Pip's seed bag costs, in coins", "seed_bag:PRICE", "n", 5.0, 0.0, 500.0)
	_add(p, g, "... without the herbalist's favour (1)", "seed_bag:FREE", "n", 1.0, 0.0, 1.0)
	_add(p, g, "Bars for a helm", ["stations:NEEDS/tin_helm/tin_bar", "stations:NEEDS/copper_helm/copper_bar"], "n", 1.0, 1.0, 20.0)
	_add(p, g, "Bars for a breastplate", ["stations:NEEDS/tin_mail/tin_bar", "stations:NEEDS/copper_mail/copper_bar"], "n", 1.0, 1.0, 20.0)
	_add(p, g, "Bars for leg plates", ["stations:NEEDS/tin_boots/tin_bar", "stations:NEEDS/copper_boots/copper_bar"], "n", 1.0, 1.0, 20.0)
	_add(p, g, "Bars for a pickaxe or an axe", ["stations:NEEDS/tin_pickaxe/tin_bar", "stations:NEEDS/tin_axe/tin_bar",
		"stations:NEEDS/copper_pickaxe/copper_bar", "stations:NEEDS/copper_axe/copper_bar"], "n", 1.0, 1.0, 20.0)
	_add(p, g, "Copper ore for two bronze bars", "stations:NEEDS/bronze_bar/copper_ore", "n", 1.0, 0.0, 20.0)
	_add(p, g, "Tin ore for two bronze bars", "stations:NEEDS/bronze_bar/tin_ore", "n", 1.0, 0.0, 20.0)
	_add(p, g, "Bronze bars for a bronze pickaxe or axe", ["stations:NEEDS/bronze_pickaxe/bronze_bar", "stations:NEEDS/bronze_axe/bronze_bar"], "n", 1.0, 1.0, 20.0)
	_add(p, g, "Tin bars from a piece of scrap armour", "stations:SCRAP_BARS", "n", 1.0, 1.0, 20.0)
	_add(p, g, "Bars for a blade", "stations:PART_NEEDS/sword/bar", "n", 1.0, 1.0, 20.0)
	_add(p, g, "Bars for a bow's limbs", "stations:PART_NEEDS/bow/bar", "n", 1.0, 1.0, 20.0)
	_add(p, g, "Wood for a bow's limbs", "stations:PART_NEEDS/bow/wood", "n", 1.0, 0.0, 20.0)
	_add(p, g, "Bars for arrows", "stations:PART_NEEDS/arrows/bar", "n", 1.0, 1.0, 20.0)
	_add(p, g, "Feathers for arrows", "stations:PART_NEEDS/arrows/feather", "n", 1.0, 0.0, 20.0)
	_add(p, g, "Wood for arrows", "stations:PART_NEEDS/arrows/wood", "n", 1.0, 0.0, 20.0)
	_add(p, g, "Bars for a hammer head", "stations:PART_NEEDS/hammer/bar", "n", 1.0, 1.0, 20.0)
	_add(p, g, "Bars for a staff head", "stations:PART_NEEDS/staff/bar", "n", 1.0, 1.0, 20.0)
	_add(p, g, "Wood for a staff head", "stations:PART_NEEDS/staff/wood", "n", 1.0, 0.0, 20.0)
	_add(p, g, "Bars for a crystal", "stations:PART_NEEDS/crystals/bar", "n", 1.0, 1.0, 20.0)
	g = "Chests taken up and put down"
	_add(p, g, "Blows of the pickaxe to take a chest up", "loot:CHEST_BLOWS", "n", 1.0, 1.0, 20.0)
	_add(p, g, "Put down this near the cave mouth, in tiles", "loot:STORE_REACH", "", 1.0, 2.0, 200.0)
	_add(p, g, "Tin helm: defence", "armour:DEFENCE/tin_helm", "n", 1.0, 0.0, 60.0)
	_add(p, g, "Tin breastplate: defence", "armour:DEFENCE/tin_mail", "n", 1.0, 0.0, 60.0)
	_add(p, g, "Tin leg plates: defence", "armour:DEFENCE/tin_boots", "n", 1.0, 0.0, 60.0)
	_add(p, g, "Copper helm: defence", "armour:DEFENCE/copper_helm", "n", 1.0, 0.0, 60.0)
	_add(p, g, "Copper breastplate: defence", "armour:DEFENCE/copper_mail", "n", 1.0, 0.0, 60.0)
	_add(p, g, "Copper leg plates: defence", "armour:DEFENCE/copper_boots", "n", 1.0, 0.0, 60.0)
	g = "Bronze armour (test)"
	for piece in [["Sword helm", "sword_helm"], ["Hammer helm", "hammer_helm"], ["Bow helm", "bow_helm"], ["Staff helm", "staff_helm"], ["Guard helm", "guard_helm"],
			["Cuirass", "cuirass"], ["Legplates", "legplates"]]:
		_add(p, g, "%s: defence" % piece[0], "armour:DEFENCE/bronze_%s" % piece[1], "n", 1.0, 0.0, 60.0)
	_add(p, g, "Sword helm: more crit chance", "armour_gifts:MUCH/bronze_sword_helm", "%", 0.01, 0.0, 1.0)
	_add(p, g, "Hammer helm: more knockback", "armour_gifts:MUCH/bronze_hammer_helm", "%", 0.01, 0.0, 2.0)
	_add(p, g, "Bow helm: faster reload", "armour_gifts:MUCH/bronze_bow_helm", "%", 0.01, 0.0, 2.0)
	_add(p, g, "Staff helm: faster mana", "armour_gifts:MUCH/bronze_staff_helm", "%", 0.01, 0.0, 2.0)
	_add(p, g, "Bars for a bronze helm", ["stations:NEEDS/bronze_sword_helm/bronze_bar", "stations:NEEDS/bronze_hammer_helm/bronze_bar", "stations:NEEDS/bronze_bow_helm/bronze_bar",
		"stations:NEEDS/bronze_staff_helm/bronze_bar", "stations:NEEDS/bronze_guard_helm/bronze_bar"], "n", 1.0, 1.0, 20.0)
	_add(p, g, "Bars for a cuirass", "stations:NEEDS/bronze_cuirass/bronze_bar", "n", 1.0, 1.0, 20.0)
	_add(p, g, "Bars for legplates", "stations:NEEDS/bronze_legplates/bronze_bar", "n", 1.0, 1.0, 20.0)
	_iron_rows(p)
	_steel_rows(p)
	_step_rows(p)
	_split_rows(p)
	_rival_rows(p)
	g = "Finding accessories"
	_add(p, g, "An ordinary chest holds one", "loot_plan:GIFT", "%", 0.05, 0.0, 1.0)
	_add(p, g, "A named place's chest holds one", "loot_plan:RICH_GIFT", "%", 0.05, 0.0, 1.0)
	_add(p, g, "An elite leaves one", "loot:ELITE_GIFT", "%", 0.05, 0.0, 1.0)
	_add(p, g, "Coins for one you already have", "loot:GIFT_COINS", "", 1.0, 0.0, 1000.0)
	_add(p, g, "Their glow in a slot, as found", "accessories:GLOW", "%", 0.05, 0.0, 1.0)
	_add(p, g, "... each step of combining adds (later)", "accessories:GLOW_STEP", "%", 0.05, 0.0, 1.0)
	g = "What they do"
	_add(p, g, "Tinker's Thimble: your dodge comes back at", "accessories:THIMBLE_DODGE", "%", 0.05, 1.0, 5.0)
	_add(p, g, "Hearthstone Pebble: time out of the fight", "accessories:PEBBLE_WAIT", "s", 0.5, 0.5, 60.0)
	_add(p, g, "Hearthstone Pebble: health back each second", "accessories:PEBBLE_HEAL", "%", 0.01, 0.0, 1.0)
	_add(p, g, "Ashen Locket: Memory left where you fell", "accessories:LOCKET_SHARE", "%", 0.05, 0.0, 1.0)
	_add(p, g, "Lucky Copper: coins from chests and elites", "accessories:LUCKY_COINS", "%", 0.05, 1.0, 5.0)
	_add(p, g, "Banner Pin: taken off every hit", "accessories:PIN_SOFTEN", "%", 0.01, 0.0, 1.0)
	_add(p, g, "Banner Pin: how near a teammate must be", "accessories:PIN_REACH", "d", 10.0, 0.0, 3000.0)
	_add(p, g, "Thorn Charm: the hit it gives back", "accessories:THORN_DAMAGE", "", 0.5, 0.0, 1000.0)
	_add(p, g, "Thorn Charm: how near the enemy must be", "accessories:THORN_REACH", "d", 2.0, 0.0, 1000.0)
	_add(p, g, "Moorguard Bracer: how far a hit throws you", "accessories:BRACER_KNOCK", "%", 0.05, 0.0, 1.0)
	_add(p, g, "Prospector's Sieve: chance of one more ore", "accessories:SIEVE_CHANCE", "%", 0.05, 0.0, 1.0)
	_add(p, g, "Bandolier: active runes come back at", "accessories:BANDOLIER_RUNES", "%", 0.05, 1.0, 5.0)
	_add(p, g, "Field Rations: your health is", "accessories:RATIONS_HEALTH", "%", 0.05, 1.0, 5.0)

	p = "Rattlecrown"
	g = "The Scrap King"
	_add(p, g, "Health (one player)", "rattlecrown:HP", "", 5.0, 5.0, 100000.0)
	_add(p, g, "Each extra player adds", "rattlecrown:HP_PER_PLAYER", "%", 0.05, 0.0, 5.0)
	_add(p, g, "Walking speed", "rattlecrown:SPEED", "d", 2.0, 0.0, 400.0)
	_add(p, g, "Walking speed, red (phase 4)", "rattlecrown:RED_SPEED", "d", 2.0, 0.0, 400.0)
	_add(p, g, "Phase 3 (the goblin wave) at this much health", "rattlecrown:PHASE3_AT", "%", 0.05, 0.0, 1.0)
	_add(p, g, "Phase 4 (the crown) at this much health", "rattlecrown:PHASE4_AT", "%", 0.05, 0.0, 1.0)
	_add(p, g, "Red (phase 4): his hits hurt this much", "rattlecrown:RED_HURT", "%", 0.05, 0.5, 5.0)
	_add(p, g, "Rest after an attack", "rattlecrown:REST", "s", 0.05, 0.1, 10.0)
	g = "The spin"
	_add(p, g, "How long he spins (twice this in phase 4)", "rattlecrown:SPIN_TIME", "s", 0.1, 0.5, 20.0)
	_add(p, g, "How fast the spin travels (a run is 220)", "rattlecrown:SPIN_SPEED", "d", 5.0, 0.0, 600.0)
	_add(p, g, "What each touch does", "rattlecrown:SPIN_HURT", "", 1.0, 0.0, 1000.0)
	_add(p, g, "It can touch you again after", "rattlecrown:SPIN_EVERY", "s", 0.05, 0.1, 5.0)
	_add(p, g, "Dizzy afterwards (your time to hit him)", "rattlecrown:DIZZY", "s", 0.05, 0.1, 10.0)
	g = "The plain blow"
	_add(p, g, "Plain blows between two big moves (0 = none)", "rattlecrown:SMASH_COUNT", "", 1.0, 0.0, 6.0)
	_add(p, g, "He swings once you are this near", "rattlecrown:SMASH_NEAR", "d", 5.0, 30.0, 400.0)
	_add(p, g, "He walks after you for it this long", "rattlecrown:SMASH_CHASE", "s", 0.25, 0.0, 10.0)
	_add(p, g, "The lift before the hammer comes down", "rattlecrown:SMASH_WINDUP", "s", 0.05, 0.2, 3.0)
	_add(p, g, "What it does", "rattlecrown:SMASH_HURT", "", 1.0, 0.0, 1000.0)
	_add(p, g, "It hurts this far from where the hammer lands", "rattlecrown:SMASH_REACH", "d", 2.0, 10.0, 300.0)
	_add(p, g, "He stands this long after it", "rattlecrown:SMASH_REST", "s", 0.05, 0.0, 5.0)
	g = "The grab"
	_add(p, g, "Wind-up before the dive", "rattlecrown:GRAB_WINDUP", "s", 0.05, 0.2, 5.0)
	_add(p, g, "How far the dive goes", "rattlecrown:GRAB_DIST", "d", 5.0, 40.0, 800.0)
	_add(p, g, "He grabs once you are this near", "rattlecrown:GRAB_NEAR", "d", 5.0, 40.0, 800.0)
	_add(p, g, "His arm catches you this near it", "rattlecrown:GRAB_CATCH", "d", 2.0, 10.0, 200.0)
	_add(p, g, "The dive bends after you (degrees a second)", "rattlecrown:GRAB_TURN", "", 5.0, 0.0, 360.0)
	_add(p, g, "He gives a grab up after this long", "rattlecrown:GRAB_CHASE", "s", 0.25, 0.5, 10.0)
	_add(p, g, "The landing takes this share of your health", "rattlecrown:THROW_SHARE", "%", 0.01, 0.0, 1.0)
	_add(p, g, "How far you are thrown", "rattlecrown:THROW_FAR", "d", 10.0, 40.0, 800.0)
	_add(p, g, "On the floor after landing", "player:LAND_STUN", "s", 0.05, 0.0, 5.0)
	g = "The ground pound"
	_add(p, g, "Slams in one pound", "rattlecrown:POUND_SLAMS", "n", 1.0, 1.0, 12.0)
	_add(p, g, "From slam to slam", "rattlecrown:POUND_GAP", "s", 0.02, 0.4, 5.0)
	_add(p, g, "How fast a ring rolls out", "rattlecrown:RING_SPEED", "d", 5.0, 20.0, 600.0)
	_add(p, g, "A ring takes this share of your health", "rattlecrown:RING_SHARE", "%", 0.01, 0.0, 1.0)
	_add(p, g, "How wide each gap is (degrees)", "rattlecrown:RING_GAP", "", 1.0, 5.0, 90.0)
	_add(p, g, "Phase 4: between a pair's two rings", "rattlecrown:PAIR_GAP", "s", 0.05, 0.3, 5.0)
	_add(p, g, "Phase 4: the rings turn (degrees a second)", "rattlecrown:RING_SPIN", "", 1.0, 0.0, 180.0)
	g = "Falling scrap"
	_add(p, g, "A lump falls every (phase 4: twice as often)", "rattlecrown:SCRAP_EVERY", "s", 0.05, 0.2, 10.0)
	_add(p, g, "Its shadow warns for", "rattlecrown:SCRAP_FALL", "s", 0.05, 0.3, 5.0)
	_add(p, g, "What it does", "rattlecrown:SCRAP_HURT", "", 1.0, 0.0, 1000.0)
	g = "Getting up off his knee"
	_add(p, g, "How far the burst reaches", "rattlecrown:BURST_REACH", "d", 5.0, 0.0, 600.0)
	_add(p, g, "How far it shoves you", "rattlecrown:BURST_PUSH", "d", 2.0, 0.0, 600.0)
	g = "The Throne Room"
	_add(p, g, "The fight ends with nobody in it for", "crown:RESET_AFTER", "s", 0.5, 1.0, 60.0)
	_add(p, g, "His champion brute's blows, of an elite's", "crown:CHAMPION_HIT", "%", 0.05, 0.0, 3.0)
	_add(p, g, "A wave goblin's extra health per extra player", "crown:WAVE_HP", "%", 0.05, 0.0, 5.0)
	_add(p, g, "Health in his fight: Goblin Warrior", "foe:CALLED_HP/goblin", "", 1.0, 1.0, 10000.0)
	_add(p, g, "Health in his fight: Pebble Slinger", "foe:CALLED_HP/slinger", "", 1.0, 1.0, 10000.0)
	_add(p, g, "Health in his fight: Goblin Shaman", "foe:CALLED_HP/shaman", "", 1.0, 1.0, 10000.0)
	_add(p, g, "Health in his fight: hound", "foe:CALLED_HP/hound", "", 1.0, 1.0, 10000.0)
	_add(p, g, "What a spike trap does", "crown:SPIKES", "", 1.0, 0.0, 1000.0)
	_add(p, g, "A spike trap flickers first for", "crown:SPIKE_WARN", "s", 0.05, 0.1, 5.0)
	_add(p, g, "Its spikes stay up for", "crown:SPIKE_UP", "s", 0.05, 0.1, 10.0)
	_add(p, g, "It cannot be set off again for", "crown:SPIKE_REST", "s", 0.05, 0.0, 10.0)
	g = "The Scrapyard's rooms"
	_add(p, g, "What a fire jet does", "yard:JET", "", 1.0, 0.0, 1000.0)
	_add(p, g, "A jet can burn you again after", "yard:JET_AGAIN", "s", 0.05, 0.1, 5.0)
	_add(p, g, "How near a grate's middle burns", "yard:JET_REACH", "d", 1.0, 4.0, 80.0)
	_add(p, g, "How fast the crate is pushed", "yard:PUSH", "d", 2.0, 5.0, 300.0)
	g = "The horn, and what he gives"
	_add(p, g, "Tin bars to mend the horn", "crown:MEND_TIN", "n", 1.0, 0.0, 99.0)
	_add(p, g, "Copper bars to mend the horn", "crown:MEND_COPPER", "n", 1.0, 0.0, 99.0)
	_add(p, g, "First win: Memory", "crown:FIRST_MEMORY", "", 5.0, 0.0, 100000.0)
	_add(p, g, "First win: coins", "crown:FIRST_COINS", "", 5.0, 0.0, 100000.0)
	_add(p, g, "First win: bars of tin, and of copper", "crown:FIRST_BARS", "n", 1.0, 0.0, 99.0)
	_add(p, g, "A later win: Memory", "crown:AGAIN_MEMORY", "", 5.0, 0.0, 100000.0)
	_add(p, g, "A later win: coins", "crown:AGAIN_COINS", "", 5.0, 0.0, 100000.0)
	_add(p, g, "A later win: bars of tin, and of copper", "crown:AGAIN_BARS", "n", 1.0, 0.0, 99.0)

	p = "Forge guardian"
	g = "Body"
	_add(p, g, "Health (one player)", "guardian:HP", "", 5.0, 5.0, 100000.0)
	_add(p, g, "Each extra player adds", "guardian:HP_PER_PLAYER", "%", 0.05, 0.0, 5.0)
	_add(p, g, "Walking speed", "guardian:SPEED", "d", 2.0, 0.0, 400.0)
	_add(p, g, "Rest after an attack (your time to hit him)", "guardian:REST", "s", 0.05, 0.1, 10.0)
	_add(p, g, "Below half health his waits shrink to", "guardian:RAGE_PACE", "%", 0.05, 0.3, 1.5)
	g = "Slam"
	_add(p, g, "Damage", "guardian:SLAM_DAMAGE", "", 1.0, 0.0, 1000.0)
	_add(p, g, "How far it reaches", "guardian:SLAM_RADIUS", "d", 2.0, 20.0, 400.0)
	_add(p, g, "Warning before it lands", "guardian:SLAM_WINDUP", "s", 0.05, 0.2, 5.0)
	g = "Charge"
	_add(p, g, "Damage", "guardian:CHARGE_DAMAGE", "", 1.0, 0.0, 1000.0)
	_add(p, g, "Speed", "guardian:CHARGE_SPEED", "d", 10.0, 100.0, 2000.0)
	_add(p, g, "Warning before he runs", "guardian:CHARGE_WINDUP", "s", 0.05, 0.5, 5.0)
	g = "Quake"
	_add(p, g, "Damage", "guardian:QUAKE_DAMAGE", "", 1.0, 0.0, 1000.0)
	_add(p, g, "Warning before the cracks", "guardian:QUAKE_WINDUP", "s", 0.05, 0.2, 5.0)
	g = "Rockfall"
	_add(p, g, "Each rock's damage", "guardian:ROCK_DAMAGE", "", 1.0, 0.0, 1000.0)
	_add(p, g, "Warning before each rock", "guardian:ROCK_WINDUP", "s", 0.05, 0.2, 5.0)
	_add(p, g, "Time between rocks", "guardian:ROCK_GAP", "s", 0.02, 0.1, 5.0)

	p = "Shale Wyrm"
	g = "The Wyrm"
	_add(p, g, "Health (one player)", "wyrm:HP", "", 5.0, 5.0, 100000.0)
	_add(p, g, "Each extra player adds", "wyrm:HP_MORE", "%", 0.05, 0.0, 5.0)
	_add(p, g, "One blow, each ring past the first", "wyrm:MORE_RINGS", "%", 0.05, 0.0, 1.0)
	_add(p, g, "Its head takes this share of your health", "wyrm:TOUCH", "%", 0.005, 0.0, 1.0)
	_add(p, g, "A ring of its body takes this share", "wyrm:BODY_TOUCH", "%", 0.01, 0.0, 1.0)
	_add(p, g, "Its tail takes this share", "wyrm:TAIL_TOUCH", "%", 0.01, 0.0, 1.0)
	_add(p, g, "How much faster it is with no health left", "wyrm:QUICKER", "%", 0.05, 0.0, 3.0)
	_add(p, g, "Its warnings shorten by this share of that", "wyrm:WARN_QUICKER", "%", 0.05, 0.0, 1.0)
	g = "The weave and the breach"
	_add(p, g, "How fast it weaves (a run is 220)", "wyrm:WEAVE_SPEED", "d", 5.0, 40.0, 600.0)
	_add(p, g, "Times it comes up in one weave", "wyrm:WEAVE_HOPS", "", 1.0, 1.0, 8.0)
	_add(p, g, "It follows under you before the floor cracks", "wyrm:FOLLOW", "s", 0.1, 0.0, 10.0)
	_add(p, g, "From the first crack to the burst", "wyrm:CRACK_TIME", "s", 0.05, 0.2, 5.0)
	_add(p, g, "The burst takes this share of your health", "wyrm:BREACH", "%", 0.01, 0.0, 1.0)
	g = "The acid"
	_add(p, g, "It rears up this long before it spits", "wyrm:SPIT_TELL", "s", 0.05, 0.2, 5.0)
	_add(p, g, "It hangs there afterwards (your time to hit it)", "wyrm:SPIT_OPEN", "s", 0.1, 0.1, 10.0)
	_add(p, g, "Gobs that come down on each player", "wyrm:BLOBS", "", 1.0, 0.0, 12.0)
	_add(p, g, "One gob after the other", "wyrm:BLOB_EVERY", "s", 0.05, 0.05, 3.0)
	_add(p, g, "From a gob's shadow until it lands", "wyrm:BLOB_FALL", "s", 0.05, 0.1, 5.0)
	_add(p, g, "What a gob does where it lands", "wyrm:BLOB_HURT", "", 0.1, 0.0, 1000.0)
	_add(p, g, "A pool lies this long", "wyrm:POOL_LIFE", "s", 0.5, 1.0, 60.0)
	_add(p, g, "What a pool does each half second", "wyrm:POOL_HURT", "", 0.1, 0.0, 100.0)
	g = "The Deep Quarry (Highlands)"
	_add(p, g, "With nobody in there: back under after", "deep:GIVE_UP", "s", 0.5, 1.0, 60.0)
	_add(p, g, "Memory for each player when it falls", "deep:MEMORY", "", 10.0, 0.0, 5000.0)
	_add(p, g, "Light in its round, of daylight (brighter: 60%)", "land_dark:ROUND_LIGHT", "%", 0.05, 0.2, 1.0)
	_add(p, g, "The lanterns' glow in its middle (brighter: 50%)", "land_dark:ROUND_GLOW", "%", 0.05, 0.0, 1.0)

	p = "Forge guardian"
	g = "The tutorial's opening"
	if FileAccess.file_exists("res://art/cutscene/intro/f_000.png"):      # (a packed copy leaves its pictures out: version 158)
		_add(p, g, "The old opening, the storm at sea (1 = on)", "boat_intro:OLD", "n", 1.0, 0.0, 1.0)

	_sounds_and_rumble()


## The Sounds page and the Rumble page: a row for everything in their books, the button beside it plays it.
static func _sounds_and_rumble() -> void:
	_add("Sounds", "Footsteps", "Footsteps are heard (0 = off)", "footsteps:HEARD", "n", 1.0, 0.0, 1.0)
	_add("Sounds", "Footsteps", "The other player's, online", "footsteps:THEIRS", "db")
	_add("Sounds", "Blows and shots", "Quieter just after an enemy's warning, by", "sounds:GIVE_WAY", "db")
	var book: Dictionary = load(SCRIPTS["sounds"]).get("BOOK")
	for name in book:
		_add("Sounds", str(book[name]["group"]), str(book[name]["name"]), "sounds:BOOK/%s/db" % name, "db")
	book = load(SCRIPTS["rumble"]).get("BOOK")
	for what in book:
		_add("Rumble", str(book[what]["group"]), str(book[what]["name"]), "rumble:BOOK/%s/share" % what, "feel")
		_add("Rumble", str(book[what]["group"]), str(book[what]["name"]) + ": how long", "rumble:BOOK/%s/secs" % what, "s", 0.01, 0.02, 0.5)


## Iron, the step after bronze (31 December 2026): what it takes, how much it stops, what its helms give. How hard it hits
## is with the other metals, what a blow of its tools is worth with the other tools.
## What each plant does in a potion (traces.gd), numbered as the kit's row asks for them.
static func _traces(p: String) -> void:
	var g := "The ground remembers"
	_add(p, g, "Heather of plant (1 to 18; 0 none)", "traces:LAB_GIVE", "n", 1.0, 0.0, 18.0)
	var n := 0
	for row in [["harebell", "faster, nothing near", "%", 0.01, 0.5], ["yarrow", "healing potions give", "%", 0.05, 1.0], ["thrift", "a coin from an enemy", "%", 0.05, 1.0],
			["tormentil", "a second hide", "%", 0.05, 1.0], ["scabious", "less Memory lost", "%", 0.05, 1.0], ["eyebright", "map clears farther", "%", 0.05, 2.0],
			["moor_moss", "heals a second, calm", "%", 0.002, 0.2], ["thistle", "pricks for", "", 1.0, 100.0], ["", "", "", 0.0, 0.0],
			["bog_cotton", "animals later by", "%", 0.05, 1.0], ["bracken", "enemies later by", "%", 0.05, 1.0], ["reeds", "bottle kept", "%", 0.05, 1.0],
			["wood_sorrel", "dodge sooner by", "s", 0.25, 6.0], ["fiddlehead", "lasts longer by", "s", 5.0, 600.0], ["bog_myrtle", "poison shorter by", "%", 0.05, 1.0],
			["sloe", "more health", "n", 5.0, 200.0], ["foxglove", "stronger by", "%", 0.05, 3.0], ["coltsfoot", "rock quicker by", "%", 0.05, 2.0]]:
		n += 1
		if row[0] != "":      # (9, the toadstool, turns into another)
			_add(p, g, "%d %s: %s" % [n, str(row[0]).replace("_", " ").capitalize().to_lower(), row[1]], "traces:MUCH/" + str(row[0]), row[2], row[3], 0.0, row[4])
	_add(p, g, "Sloe, thistle: pushed back by", "traces:PUSH", "", 20.0, 0.0, 900.0)
	_add(p, g, "Moss, yarrow: healing times", "traces:QUICK_HEAL", "", 0.25, 1.0, 10.0)
	_add(p, g, "Scabious, thrift: full purses", "traces:PURSE_CHANCE", "%", 0.05, 0.0, 1.0)
	_add(p, g, "... with coins", "traces:PURSE", "n", 5.0, 0.0, 200.0)
	_add(p, g, "Eyebright, foxglove: Sparks times", "traces:SPARK_FAR", "", 0.25, 1.0, 5.0)


static func _iron_rows(p: String) -> void:
	var g := "Iron"
	_add(p, g, "Iron ore for a bar", "stations:NEEDS/iron_bar/iron_ore", "n", 1.0, 1.0, 20.0)
	_add(p, g, "Wood to smelt it", "stations:NEEDS/iron_bar/wood", "n", 1.0, 0.0, 20.0)
	_add(p, g, "Iron bars for a pickaxe or an axe", ["stations:NEEDS/iron_pickaxe/iron_bar", "stations:NEEDS/iron_axe/iron_bar"], "n", 1.0, 1.0, 20.0)
	_add(p, g, "... and oak wood", ["stations:NEEDS/iron_pickaxe/oak_wood", "stations:NEEDS/iron_axe/oak_wood"], "n", 1.0, 0.0, 20.0)
	for piece in [["Sword helm", "sword_helm"], ["Hammer helm", "hammer_helm"], ["Bow helm", "bow_helm"], ["Staff helm", "staff_helm"], ["Guard helm", "guard_helm"],
			["Cuirass", "cuirass"], ["Legplates", "legplates"]]:
		_add(p, g, "%s: defence" % piece[0], "armour:DEFENCE/iron_%s" % piece[1], "n", 1.0, 0.0, 90.0)
	_add(p, g, "Sword helm: more crit chance", "armour_gifts:MUCH/iron_sword_helm", "%", 0.01, 0.0, 1.0)
	_add(p, g, "Hammer helm: more knockback", "armour_gifts:MUCH/iron_hammer_helm", "%", 0.01, 0.0, 2.0)
	_add(p, g, "Bow helm: faster reload", "armour_gifts:MUCH/iron_bow_helm", "%", 0.01, 0.0, 2.0)
	_add(p, g, "Staff helm: faster mana", "armour_gifts:MUCH/iron_staff_helm", "%", 0.01, 0.0, 2.0)
	_add(p, g, "Bars for a helm", ["stations:NEEDS/iron_sword_helm/iron_bar", "stations:NEEDS/iron_hammer_helm/iron_bar", "stations:NEEDS/iron_bow_helm/iron_bar",
		"stations:NEEDS/iron_staff_helm/iron_bar", "stations:NEEDS/iron_guard_helm/iron_bar"], "n", 1.0, 1.0, 20.0)
	_add(p, g, "Bars for a cuirass", "stations:NEEDS/iron_cuirass/iron_bar", "n", 1.0, 1.0, 20.0)
	_add(p, g, "Bars for legplates", "stations:NEEDS/iron_legplates/iron_bar", "n", 1.0, 1.0, 20.0)


## Steel (31 December 2026): as iron's, and the one thing more each helm does (steel_helms.gd).
static func _steel_rows(p: String) -> void:
	var g := "Steel"
	_add(p, g, "Iron bars for a bar", "stations:NEEDS/steel_bar/iron_bar", "n", 1.0, 1.0, 20.0)
	_add(p, g, "Coal for a bar", "stations:NEEDS/steel_bar/coal", "n", 1.0, 1.0, 20.0)
	_add(p, g, "Steel bars for a pickaxe or an axe", ["stations:NEEDS/steel_pickaxe/steel_bar", "stations:NEEDS/steel_axe/steel_bar"], "n", 1.0, 1.0, 20.0)
	_add(p, g, "... and oak wood", ["stations:NEEDS/steel_pickaxe/oak_wood", "stations:NEEDS/steel_axe/oak_wood"], "n", 1.0, 0.0, 20.0)
	for piece in [["Sword helm", "sword_helm"], ["Hammer helm", "hammer_helm"], ["Bow helm", "bow_helm"], ["Staff helm", "staff_helm"], ["Guard helm", "guard_helm"],
			["Cuirass", "cuirass"], ["Legplates", "legplates"]]:
		_add(p, g, "%s: defence" % piece[0], "armour:DEFENCE/steel_%s" % piece[1], "n", 1.0, 0.0, 90.0)
	_add(p, g, "Sword helm: more crit chance", "armour_gifts:MUCH/steel_sword_helm", "%", 0.01, 0.0, 1.0)
	_add(p, g, "... a crit fills this much of Focus", "armour_gifts:MORE_MUCH/steel_sword_helm", "%", 0.01, 0.0, 1.0)
	_add(p, g, "Hammer helm: more knockback", "armour_gifts:MUCH/steel_hammer_helm", "%", 0.01, 0.0, 2.0)
	_add(p, g, "... stuns last longer by", "armour_gifts:MORE_MUCH/steel_hammer_helm", "%", 0.05, 0.0, 3.0)
	_add(p, g, "Bow helm: faster reload", "armour_gifts:MUCH/steel_bow_helm", "%", 0.01, 0.0, 2.0)
	_add(p, g, "... one arrow free in every", "armour_gifts:MORE_MUCH/steel_bow_helm", "n", 1.0, 0.0, 50.0)
	_add(p, g, "Staff helm: faster mana", "armour_gifts:MUCH/steel_staff_helm", "%", 0.01, 0.0, 2.0)
	_add(p, g, "... a kill gives back this much mana", "armour_gifts:MORE_MUCH/steel_staff_helm", "%", 0.01, 0.0, 1.0)
	_add(p, g, "Guard helm: poison and roots wear off at", "armour_gifts:MORE_MUCH/steel_guard_helm", "", 0.25, 1.0, 10.0)
	_add(p, g, "Bars for a helm", ["stations:NEEDS/steel_sword_helm/steel_bar", "stations:NEEDS/steel_hammer_helm/steel_bar", "stations:NEEDS/steel_bow_helm/steel_bar",
		"stations:NEEDS/steel_staff_helm/steel_bar", "stations:NEEDS/steel_guard_helm/steel_bar"], "n", 1.0, 1.0, 20.0)
	_add(p, g, "Bars for a cuirass", "stations:NEEDS/steel_cuirass/steel_bar", "n", 1.0, 1.0, 20.0)
	_add(p, g, "Bars for legplates", "stations:NEEDS/steel_legplates/steel_bar", "n", 1.0, 1.0, 20.0)


## What each better station takes (station_steps.gd), and what only they make.
static func _step_rows(p: String) -> void:
	var g := "Better stations"
	for r in [["Workbench", "workbench_2", [["iron bars", "iron_bar"], ["oak wood", "oak_wood"]]], ["Smelter", "smelter_2", [["iron bars", "iron_bar"], ["stone", "stone"], ["coal", "coal"]]],
			["Anvil", "anvil_2", [["iron bars", "iron_bar"], ["oak wood", "oak_wood"]]], ["Brewing stand", "brewing_stand_2", [["iron bars", "iron_bar"], ["oak wood", "oak_wood"]]]]:
		for item in r[2]:
			_add(p, g, "%s: %s" % [r[0], item[0]], "station_steps:NEEDS/%s/%s" % [r[1], item[1]], "n", 1.0, 0.0, 99.0)
	_add(p, g, "A piece of coal lasts so many smeltings", "stations:COAL_LASTS", "n", 1.0, 1.0, 20.0)
	_add(p, g, "Four oak walls: oak wood", "stations:NEEDS/wall_oak/oak_wood", "n", 1.0, 1.0, 20.0)
	_add(p, g, "Oak door: oak wood", "stations:NEEDS/door_oak/oak_wood", "n", 1.0, 1.0, 20.0)
	_add(p, g, "Four oak fences: oak wood", "stations:NEEDS/fence_oak/oak_wood", "n", 1.0, 1.0, 20.0)
	_add(p, g, "Oak gate: oak wood", "stations:NEEDS/gate_oak/oak_wood", "n", 1.0, 1.0, 20.0)
	_add(p, g, "Big oak chest: oak wood", "stations:NEEDS/chest_oak/oak_wood", "n", 1.0, 1.0, 20.0)
	_add(p, g, "... and iron bars", "stations:NEEDS/chest_oak/iron_bar", "n", 1.0, 0.0, 20.0)
	_add(p, g, "Poison cure: bog myrtle", "stations:NEEDS/poison_cure/bog_myrtle", "n", 1.0, 0.0, 20.0)
	_add(p, g, "... and coltsfoot", "stations:NEEDS/poison_cure/coltsfoot", "n", 1.0, 0.0, 20.0)


## The goblin who takes the Memory you dropped (memory_rival.gd).
static func _rival_rows(p: String) -> void:
	var g := "A goblin takes your Memory"
	_add(p, g, "They come (0 never, 2 at once)", "memory_rival:ON", "n", 1.0, 0.0, 2.0)
	_add(p, g, "Soonest he can be there", "memory_rival:SOONEST", "s", 5.0, 0.0, 600.0)
	_add(p, g, "More comes back than he took", "memory_rival:MORE", "%", 0.05, 0.0, 2.0)
	_add(p, g, "His health once he has it", "memory_goblin:RIVAL_HP", "", 5.0, 1.0, 5000.0)
	_add(p, g, "... his blow", "memory_goblin:RIVAL_CHOP", "", 1.0, 0.0, 200.0)
	_add(p, g, "... the wait between his blows, of a warrior's", "memory_goblin:RIVAL_WAIT", "%", 0.05, 0.0, 2.0)
	_add(p, g, "His rune: first", "memory_goblin:RUNE_FIRST", "s", 0.1, 0.0, 30.0)
	_add(p, g, "... and then every", "memory_goblin:RUNE_EVERY", "s", 0.5, 0.5, 60.0)
	_add(p, g, "How fast he walks", "memory_goblin:WALK", "", 2.0, 10.0, 300.0)


## The goblins split after Rattlecrown falls (31 December 2026): how a gang comes to like you, and its two would-be kings.
static func _split_rows(p: String) -> void:
	var g := "The goblins split"
	_add(p, g, "They split (0 never, 2 at once)", "goblin_split:ON", "n", 1.0, 0.0, 2.0)
	_add(p, g, "A gang is wary from (of 6)", "goblin_split:WARY", "n", 1.0, 1.0, 6.0)
	_add(p, g, "... and friendly from", "goblin_split:FRIENDS", "n", 1.0, 1.0, 6.0)
	_add(p, g, "Beating a king counts", "goblin_split:KING", "n", 1.0, 1.0, 6.0)
	_add(p, g, "They cool after (days)", "goblin_split:FADE", "n", 1.0, 0.0, 60.0)
	_add(p, g, "A new king comes after (days)", "goblin_split:AFTER", "n", 1.0, 1.0, 60.0)
	_add(p, g, "Wary ones attack within", "pack:WARY_NEAR", "", 16.0, 0.0, 400.0)
	_add(p, g, "The big brute: health", "brute_king:KING_HP", "", 10.0, 1.0, 5000.0)
	_add(p, g, "... his blows against the elite brute's", "brute_king:KING_HIT", "%", 0.05, 0.1, 5.0)
	_add(p, g, "... blows that break his shield", "brute_king:KING_SHIELD", "n", 1.0, 1.0, 99.0)
	_add(p, g, "The old shaman: health", "shaman_king:KING_HP", "", 10.0, 1.0, 5000.0)
	_add(p, g, "... seconds between his wards", "shaman_king:KING_WARD", "s", 0.5, 0.5, 60.0)
	_add(p, g, "Goblins grown by so many steps more", "goblin_split:MORE", "n", 1.0, 0.0, 6.0)
	_add(p, g, "... more health a step", "pack:STEP_HP", "%", 0.05, 0.0, 2.0)
	_add(p, g, "... harder blows a step", "pack:STEP_HIT", "%", 0.05, 0.0, 2.0)
	_add(p, g, "... one leaves an iron ore", "loot:GROWN_ORE", "%", 0.05, 0.0, 1.0)
	_add(p, g, "... or an iron bar", "loot:GROWN_BAR", "%", 0.01, 0.0, 1.0)
	_add(p, g, "... more coins from an elite, a step", "loot:GROWN_COINS", "%", 0.05, 0.0, 5.0)
	_add(p, g, "Market: every goblin found, all stock (1)", "goblin_market:EVERYBODY", "n", 1.0, 0.0, 1.0)
	_add(p, g, "Market: Hollowoak's goblin calls from (tiles)", "stuck_goblin:CALLS", "", 1.0, 0.0, 99.0)
	_add(p, g, "Market: a blasting keg", "goblin_trade:KEG_PRICE", "", 1.0, 0.0, 999.0)
	_add(p, g, "Market: a place on your map", "goblin_trade:MARK_PRICE", "", 1.0, 0.0, 999.0)
	_add(p, g, "Market: the Rusted Warhorn", "goblin_trade:HORN_PRICE", "", 1.0, 0.0, 999.0)
	_add(p, g, "Market: a trinket", "goblin_trade:TRINKET_PRICE", "", 10.0, 0.0, 9999.0)


## Hollowoak Forest's enemies, on the Highlands' page beside the forest's other numbers.
static func _forest_foe_rows(p: String) -> void:
	var g := "Hollowoak Forest: what its enemies do to you"
	_add(p, g, "Enemies in the forest (0 = none; open it again)", "forest_foes:ON", "n", 1.0, 0.0, 1.0)
	_add(p, g, "Traps with an elf by them (open it again)", "forest_plan:AT_TRAPS", "n", 1.0, 0.0, 12.0)
	_add(p, g, "Poison takes, each second", "ills:POISON", "", 0.5, 0.0, 20.0)
	_add(p, g, "... for", "ills:POISON_FOR", "s", 0.5, 0.0, 20.0)
	_add(p, g, "Each root grabber on you slows you by", "ills:GRAB_SLOW", "%", 0.05, 0.0, 0.9)
	_add(p, g, "... this many of them count", "ills:GRAB_MOST", "n", 1.0, 0.0, 5.0)
	_add(p, g, "So many at once hold you still", "ills:HOLD_AT", "n", 1.0, 1.0, 9.0)
	_add(p, g, "... for", "ills:HOLD_FOR", "s", 0.1, 0.0, 5.0)
	_add(p, g, "... and nothing holds you again for", "ills:HOLD_AGAIN", "s", 0.5, 0.0, 20.0)
	_add(p, g, "Shoved into the bog, slower by", "ills:MIRE", "%", 0.05, 0.0, 0.9)
	_add(p, g, "... for", "ills:MIRE_FOR", "s", 0.25, 0.0, 10.0)
	_add(p, g, "Shoved into the thorns, they take", "ills:THORNS", "n", 1.0, 0.0, 60.0)
	g = "Hollowoak Forest: the herbalist"
	_add(p, g, "Elves over the satchel (open it again)", "forest_plan:GUARDS", "n", 1.0, 0.0, 9.0)
	_add(p, g, "Ring on the map, tiles (open it again)", "herb_plan:RING", "", 1.0, 8.0, 60.0)
	_add(p, g, "... its middle off by up to (open it again)", "herb_plan:RING_OFF", "", 1.0, 0.0, 40.0)
	_add(p, g, "Tracks from other sides (open it again)", "herb_plan:OTHERS", "n", 1.0, 0.0, 6.0)
	_add(p, g, "A plant costs", "herbalist:PLANT_PRICE", "n", 1.0, 0.0, 100.0)
	_add(p, g, "A moor seed costs", "herbalist:SEED_PRICE", "n", 1.0, 0.0, 100.0)
	_add(p, g, "A forest seed costs", "herbalist:FOREST_SEED_PRICE", "n", 1.0, 0.0, 100.0)
	_add(p, g, "Foxgloves to grow for her", "herbalist:TO_GROW", "n", 1.0, 1.0, 50.0)
	_add(p, g, "... and the seeds she gives for it", "herbalist:TO_START", "n", 1.0, 0.0, 50.0)
	_add(p, g, "The poison cure costs", "herbalist:CURE_PRICE", "n", 1.0, 0.0, 200.0)
	_add(p, g, "... and keeps poison off for", "ills:CURE_FOR", "s", 5.0, 0.0, 600.0)
	_add(p, g, "Coins to try the shop with (open it again)", "forest:LAB_COINS", "n", 10.0, 0.0, 900.0)
	g = "Hollowoak Forest: the woodcutter"
	_add(p, g, "His hut takes, blows of a shoddy axe", "woodcutter:BLOWS", "n", 4.0, 4.0, 400.0)
	_add(p, g, "Root grabbers the first noise brings", "woodcutter:FIRST", "n", 1.0, 0.0, 9.0)
	_add(p, g, "... and more when it's half free", "woodcutter:THEN", "n", 1.0, 0.0, 9.0)
	_add(p, g, "... each time, for each further player", "woodcutter:MORE", "n", 1.0, 0.0, 5.0)
	_add(p, g, "A pine or rowan sapling costs", "woodcutter:SAPLING_PRICE", "n", 1.0, 0.0, 200.0)
	_add(p, g, "An oak sapling costs", "woodcutter:OAK_PRICE", "n", 1.0, 0.0, 200.0)
	_add(p, g, "Mossweave Boots: bog and thorns do", "ills:MOSS", "%", 0.05, 0.0, 1.0)
	g = "Hollowoak Forest: the walking stump"
	_add(p, g, "Health", "walking_stump:HP", "n", 5.0, 5.0, 900.0)
	_add(p, g, "Walks at", "walking_stump:SPEED", "n", 5.0, 10.0, 300.0)
	_add(p, g, "Stirs with you this near", "walking_stump:NEAR", "n", 6.0, 30.0, 300.0)
	_add(p, g, "... and is up after", "walking_stump:UP", "s", 0.06, 0.06, 3.0)
	_add(p, g, "Its shove hits for", "walking_stump:SHOVE", "n", 1.0, 0.0, 100.0)
	_add(p, g, "... and throws you this many tiles", "walking_stump:SHOVE_TILES", "", 0.5, 0.0, 8.0)
	_add(p, g, "Its smack hits for", "walking_stump:SMACK", "n", 1.0, 0.0, 100.0)
	_add(p, g, "The warning before either", "walking_stump:WINDUP", "s", 0.05, 0.2, 2.0)
	_add(p, g, "How far they reach", "walking_stump:REACH", "n", 4.0, 40.0, 160.0)
	_add(p, g, "Off balance after a shove", "walking_stump:OFF", "s", 0.1, 0.0, 5.0)
	_add(p, g, "Still after a smack", "walking_stump:REST", "s", 0.1, 0.0, 5.0)
	_add(p, g, "Walks round you this long, then smacks", "walking_stump:PATIENCE", "s", 0.25, 0.0, 10.0)
	g = "Hollowoak Forest: root grabbers"
	_add(p, g, "Health", "root_grabber:HP", "n", 1.0, 1.0, 200.0)
	_add(p, g, "Run at", "root_grabber:SPEED", "n", 5.0, 10.0, 300.0)
	_add(p, g, "Stir with you this near", "root_grabber:NEAR", "n", 6.0, 30.0, 300.0)
	_add(p, g, "... and are up after", "root_grabber:UP", "s", 0.07, 0.07, 3.0)
	_add(p, g, "A leap hits for", "root_grabber:JUMP", "n", 1.0, 0.0, 60.0)
	_add(p, g, "They leap from", "root_grabber:FROM", "n", 4.0, 30.0, 200.0)
	_add(p, g, "The warning before a leap", "root_grabber:CROUCH", "s", 0.05, 0.15, 2.0)
	_add(p, g, "In the air for", "root_grabber:FLY", "s", 0.05, 0.1, 1.0)
	_add(p, g, "How far they aim ahead of you", "root_grabber:LEAD", "%", 0.1, 0.0, 1.0)
	_add(p, g, "Between one's leap and the next one's", "root_grabber:TURNS", "s", 0.05, 0.0, 3.0)
	_add(p, g, "One holds on for, at most", "root_grabber:CLING", "s", 0.5, 0.5, 30.0)
	_add(p, g, "Swept off, in the air for", "root_grabber:KNOCKED", "s", 0.05, 0.1, 2.0)
	_add(p, g, "... and dazed after it", "root_grabber:DAZED", "s", 0.1, 0.0, 5.0)
	_add(p, g, "Still after a leap that missed", "root_grabber:REST", "s", 0.1, 0.0, 5.0)
	g = "Hollowoak Forest: the wood elf"
	_add(p, g, "Health", "wood_elf:HP", "n", 5.0, 5.0, 600.0)
	_add(p, g, "Creeps at (you walk at 143)", "wood_elf:CREEP", "n", 5.0, 10.0, 300.0)
	_add(p, g, "Runs at", "wood_elf:RUN", "n", 5.0, 10.0, 300.0)
	_add(p, g, "After you from this far", "wood_elf:SEES", "n", 10.0, 60.0, 600.0)
	_add(p, g, "Its stab from behind", "wood_elf:STAB_BACK", "n", 1.0, 0.0, 100.0)
	_add(p, g, "... and to your face", "wood_elf:STAB_FACE", "n", 1.0, 0.0, 100.0)
	_add(p, g, "Each of its two cuts", "wood_elf:CUT", "n", 1.0, 0.0, 100.0)
	_add(p, g, "The warning before a stab or the cuts", "wood_elf:WINDUP", "s", 0.05, 0.2, 2.0)
	_add(p, g, "Between two elves' stabs at one player", "wood_elf:TURNS", "s", 0.25, 0.0, 10.0)
	_add(p, g, "Hit as it raises its knives, no hiding for", "wood_elf:OPEN_FOR", "s", 0.5, 0.0, 20.0)
	_add(p, g, "You find it out from this near", "wood_elf:SPOT_NEAR", "n", 10.0, 0.0, 300.0)
	_add(p, g, "... looking at it for", "wood_elf:SPOT_FOR", "s", 0.05, 0.05, 3.0)
	_add(p, g, "Under its leaves between tries", "wood_elf:REST", "s", 0.1, 0.1, 8.0)
	_add(p, g, "Going down under them takes", "wood_elf:HIDE", "s", 0.06, 0.06, 3.0)
	_add(p, g, "... and getting up again", "wood_elf:UP", "s", 0.06, 0.06, 3.0)


# --- Reading and writing the game's numbers --------------------------------------------

## The table (or script) that holds the number, and its key there.
static func _holder(place: String) -> Array:
	var parts := place.split(":")
	var script: GDScript = load(SCRIPTS[parts[0]])
	var path := parts[1].split("/")
	if path.size() == 1:
		return [script, path[0]]
	var holder = script.get(path[0])
	for i in range(1, path.size() - 1):
		holder = holder[_key(holder, path[i])]
	return [holder, _key(holder, path[path.size() - 1])]


static func _key(holder, key: String):
	return int(key) if holder is Array else key


static func _read(place: String):
	var h := _holder(place)
	if h[0] is GDScript:
		return (h[0] as GDScript).get(h[1])
	return h[0][h[1]]


## Writes it as the kind of number the game keeps there (whole or not).
static func _write(place: String, v: float) -> void:
	var h := _holder(place)
	var whole: bool = _read(place) is int
	var value = roundi(v) if whole else v
	if h[0] is GDScript:
		(h[0] as GDScript).set(h[1], value)
	else:
		h[0][h[1]] = value


# --- The lab's own numbers --------------------------------------------------------------

## Builds the rows and notes the game's own numbers. Safe to call again.
static func setup() -> void:
	if not rows.is_empty():
		return
	_build_rows()
	defaults = {}
	for row in rows:
		defaults[row["id"]] = float(_read(row["at"][0]))


## The real game calls this once as it starts: reads this computer's lab file
## and puts its numbers in force.
static func start() -> void:
	setup()
	if started:
		return
	started = true
	load_file()
	_apply_all()


## The words a number can be found by: its page, group and name, and its place
## in the code ("SLAM_DAMAGE" gives "slam damage"), all in small letters. A
## number kept in several places (the chain's times sit in every shape's moves)
## goes by its page, group and name alone, or "dagger" would find it.
static func _find_words(row: Dictionary) -> String:
	var text := "%s %s %s" % [row["page"], row["group"], row["label"]]
	if (row["at"] as Array).size() == 1:
		text += " " + str(row["at"][0]).get_slice(":", 1).replace("_", " ").replace("/", " ")
	return text.to_lower()


## The search: every number that holds every word typed, in the lab's own order.
## A word also counts through ALSO ("cooldown" finds Recharge) and without a
## last "s" ("crabs" finds crab). Nothing typed finds nothing.
static func find(text: String) -> Array:
	setup()
	var found: Array = []
	var words := text.to_lower().split(" ", false)
	if words.is_empty():
		return found
	for row in rows:
		var all := true
		for word in words:
			var tries: Array = [word]
			tries.append_array(ALSO.get(word, []))
			if word.length() > 3 and word.ends_with("s"):
				tries.append(word.left(-1))
			var any := false
			for t in tries:
				if (row["find"] as String).contains(str(t)):
					any = true
					break
			if not any:
				all = false
				break
		if all:
			found.append(row)
	return found


## What the lab holds for this number: the change, or the game's own.
static func value(id: String) -> float:
	setup()
	return float(changes.get(id, defaults[id]))


static func is_changed(id: String) -> bool:
	return changes.has(id)


static func changed_count() -> int:
	return changes.size()


## How many of a page's numbers are changed.
static func changed_on(page: String) -> int:
	var n := 0
	for id in changes:
		if by_id.has(id) and by_id[id]["page"] == page:
			n += 1
	return n


## Sets a number: kept inside its limits and on its step's grid, written into the
## game (unless an online game is running) and saved.
static func set_value(id: String, v: float, save_now := true) -> void:
	setup()
	var row: Dictionary = by_id[id]
	v = clampf(v, float(row["lo"]), float(row["hi"]))
	v = roundf(v) if row["unit"] == "n" else snappedf(v, 0.0001)
	if is_equal_approx(v, float(defaults[id])):
		changes.erase(id)
		v = float(defaults[id])
	else:
		changes[id] = v
	if in_force:
		for place in row["at"]:
			_write(place, v)
	if save_now:
		save()


## One step up (+1) or down (-1); `big` is five steps.
static func nudge(id: String, way: int, big := false) -> void:
	var row: Dictionary = by_id[id]
	var step := float(row["step"]) * (5.0 if big else 1.0)
	set_value(id, snappedf(value(id) + step * float(way), float(row["step"]) if float(row["step"]) < 1.0 else 0.0001))


static func reset(id: String) -> void:
	set_value(id, float(defaults[id]))


static func reset_page(page: String) -> void:
	for row in rows:
		if row["page"] == page and changes.has(row["id"]):
			set_value(row["id"], float(defaults[row["id"]]), false)
	save()


## Back to the game's own for these numbers (what a search is showing).
static func reset_these(ids: Array) -> void:
	for id in ids:
		if changes.has(id):
			set_value(str(id), float(defaults[id]), false)
	save()


static func reset_all() -> void:
	for id in changes.keys():
		set_value(id, float(defaults[id]), false)
	save()


## An online game uses the game's own numbers; everything else uses the lab's.
static func set_in_force(on: bool) -> void:
	setup()
	if on == in_force:
		return
	in_force = on
	_apply_all()


static func _apply_all() -> void:
	for row in rows:
		var v := float(changes.get(row["id"], defaults[row["id"]])) if in_force else float(defaults[row["id"]])
		for place in row["at"]:
			_write(place, v)


# --- Words ---------------------------------------------------------------------------

## A number the way the lab shows it: "80%", "0.45 s", "520".
static func words(id: String, v: float) -> String:
	match str(by_id[id]["unit"]):
		"%", "feel":
			return "%s%%" % _trim(v * 100.0)
		"s":
			return "%s sec" % _trim(v)
		"db":
			return "%s%s dB" % ["+" if v > 0.0 else "", _trim(v)]
	return _trim(v)


static func _trim(v: float) -> String:
	var s := "%.3f" % snappedf(v, 0.001)
	if s.contains("."):
		s = s.rstrip("0").trim_suffix(".")
	return s


## A typed number back into the game's kind ("85%" or "85" on a share is 0.85).
## Returns NAN for something that isn't a number.
static func typed(id: String, text: String) -> float:
	var t := text.strip_edges().to_lower().replace(",", ".")
	for junk in ["%", "seconds", "sec", "s", "x", " ", "db", "+"]:
		t = t.replace(junk, "")
	if not t.is_valid_float():
		return NAN
	var v := t.to_float()
	return v / 100.0 if by_id[id]["unit"] in ["%", "feel"] else v


## Every change as plain lines, to copy and send (Darren, 15 November: "save the
## numbers and it passes them back to you"). Each line says it in words and then,
## in brackets, exactly which number it is, so it can be made the game's own:
##   Sword > Dagger > Damage: 60% -> 70%  [build:SHAPES/dagger/damage = 0.7]
static func summary() -> String:
	setup()
	var lines: Array = []
	for row in rows:
		var id: String = row["id"]
		if changes.has(id):
			lines.append("%s > %s > %s: %s -> %s  [%s = %s]" % [row["page"], row["group"], row["label"], words(id, float(defaults[id])), words(id, float(changes[id])),
				id, _trim(float(changes[id]))])
	if lines.is_empty():
		return "Lab: no numbers changed."
	return "Lab numbers changed (%d), from version %d:\n" % [lines.size(), Version.NUMBER] + "\n".join(lines)


# --- The file -------------------------------------------------------------------------

static func save() -> void:
	if not started:
		return
	var f := FileAccess.open(file, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify({"version": Version.NUMBER, "changes": changes}, "\t"))
	f.close()


## Reads the file. Numbers the game no longer has are dropped, a switch turned
## round since the file was written goes the new way (`TURNED`), and each one is
## kept inside its limits.
static func load_file() -> void:
	changes = {}
	if not FileAccess.file_exists(file):
		return
	var data = JSON.parse_string(FileAccess.get_file_as_string(file))
	if not (data is Dictionary) or not (data.get("changes") is Dictionary):
		return
	var from = data.get("version")
	var written := int(from) if from is float or from is int else 0      # (files said no version before 163)
	for id in data["changes"]:
		if written < int(TURNED.get(id, 0)):
			continue
		var v = data["changes"][id]
		if by_id.has(id) and (v is float or v is int):
			var row: Dictionary = by_id[id]
			var x := clampf(float(v), float(row["lo"]), float(row["hi"]))
			if not is_equal_approx(x, float(defaults[id])):
				changes[id] = x
