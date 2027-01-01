extends Node
## The three test crafting stations by the cave mouth (version 86): a SMELTER, a WORKBENCH and an ANVIL.
##
## Darren, 24 November 2026 (the Items doc's newer decisions): "until the building system exists, a workbench, a smelter
## and an anvil stand ready in the base clearing next to the forge, with no story. The smelter turns tin and copper ore
## into bars (bronze later). The workbench makes wood, hide and heather parts. The anvil makes tin and copper armour and
## metal tools." His go, 29 November: "Let's add the animal drops and smelter etc". They are to be taken away again once
## players can make and place stations themselves.
##
## They stand on the land as the kit's things do (the Art builder's crafting-stations-v1: each sits in the ground with
## its mark and its shadow, rule 26), put there every time the land is opened, like the Snow's den mouth: no save holds
## them (`stamp`). Walk up to one and press E (A on a controller) and its screen opens (scripts/ui/station_screen.gd):
## what it makes, what each needs, and what you have. The rules are here: `why_not` and `make`.
##
## What each makes, and from what, is Claude's choice from the Weapon Parts doc and the Items doc:
##   smelter    a tin bar from 2 tin ore, a copper bar from 2 copper ore. It glows for a while after (smelter_lit).
##   workbench  the Hide Pack (a backpack: 30 slots), the Hide Satchel (3 by 4), the Gut String and, since version
##              137, the goat-hide rug Pip asks for. (Until version 121 it also made wood, hide, heather and horn
##              weapon parts: the Wrapped Grip, the Horn Bow Grip, the Bound Haft, the Heather-Wrapped Shaft.)
##   anvil      tin and copper armour (helm, breastplate, leg plates; "mail" and "boots" until version 95) and tin and
##              copper pickaxes and axes on its first page; since version 103 its other pages (PAGES) make every
##              blade, bow limb, hammer head, staff head, arrow and crystal kind in tin and copper, and in bronze once
##              Pip's blueprint is learned (made_recipes, PART_NEEDS).
## A part is made once: from then on it is yours at the forge, like a found one. A backpack, a satchel and a tool are
## made once too, and only when they are better than what you have. Bars and armour can be made again and again.
##
## BRONZE (version 97; fix list item 14). The 30 November Bible: "the smelter only mixes bronze (copper and tin) once
## Pip has taught the recipe", in return for a goat-hide rug, and the fix list: "Pip sells the bronze blueprint". The
## rug is not in the game yet, so the blueprint is on sale at his shop now (folk.gd). Bought, it is the character's
## for good (loot.gd's purse, `learned`): the smelter mixes BRONZE BARS (two from 3 copper ore and 1 tin ore) and the
## anvil makes a bronze pickaxe and axe from them. A recipe that waits for a blueprint says "learn" (`locked`).
## WEAPON PARTS AT THE ANVIL (version 103; fix list group 6, item 19; the Weapon Parts doc's crafting rule of 24 November:
## "any type can be crafted in any metal you have"). The anvil's screen has pages: armour and tools, then swords, bows,
## arrows, hammers, staffs and crystals (`PAGES`): every blade shape, bow limb, hammer head and staff head, and every
## arrowhead and crystal cut, in tin, copper and bronze (SwingBuild.CRAFT_*); bronze waits for the blueprint. Each is
## made once and is yours at the forge from then on. Arrows moved here from the workbench. Claude's: what each takes
## (`PART_NEEDS`, by the place it takes, in bars of its metal) and the pages.
##
## Claude's: what bronze takes, two bars at a time, the tools' bars. The bronze tools' pictures are the Art builder's
## (bronze-items-v1, version 101; Claude's stand-ins in versions 97 to 100).
##
## IRON (31 December 2026; the Bible's Gating, Crafting and Armour tabs): two iron ore and a wood make a bar, but only in a
## world whose forge has Rattlecrown's rings ("after": "twice"); tools, armour and weapon parts of it are plain recipes,
## shown once you have held the ore, like tin's. "after" and `waits` are where a recipe waits for something that was done
## in the WORLD ("learn" is what a character was taught); a station's own step will be asked in the same place.
##
## BREAKING ARMOUR DOWN (version 97; fix list item 31): at the anvil, any piece of armour in your inventory can be
## broken down for half the bars it took, rounded down, and at least one. Claude's: a scrap piece (found, never made)
## gives SCRAP_BARS tin bar; a worn piece must be taken off first (only what is in the inventory is listed). Each
## kind of piece you carry has a row of its own under the anvil's recipes ("break:<id>": `keys_for`).
##
## The game stands still while a station's screen is open, and the player who opened it has it (as at Pip's shop).
## Nothing in here is random.

const LandMap := preload("res://scripts/highlands/land_map.gd")
const Painter := preload("res://scripts/highlands/land_painter.gd")
const Bag := preload("res://scripts/highlands/bag.gd")
const Near := preload("res://scripts/highlands/near_chests.gd")
const Armour := preload("res://scripts/highlands/armour.gd")
const Wares := preload("res://scripts/highlands/pips_wares.gd")
const SwingBuild := preload("res://scripts/weapon/swing_build.gd")
const SwordArt := preload("res://scripts/weapon/sword_art.gd")
const Art := preload("res://scripts/art.gd")
const Sfx := preload("res://scripts/sfx.gd")
const Net := preload("res://scripts/net/net.gd")

const NET_NAME := "stations"         # what their screen may ask of them online (scripts/net/net.gd `act`)
const NET_ACTS := ["make", "brew"]
const Traces := preload("res://scripts/highlands/traces.gd")      # (what the heather a potion takes was touched by)
const Sim := preload("res://scripts/sim.gd")
const Solid := preload("res://scripts/highlands/land_solid.gd")
const Settle := preload("res://scripts/highlands/settle.gd")
const Steps := preload("res://scripts/highlands/station_steps.gd")     # (a station made better where it stands)
const StationScreen := preload("res://scripts/ui/station_screen.gd")
const UNIT := Art.PIXEL

const KINDS := ["smelter", "workbench", "anvil"]
const NAMES := {"smelter": "Smelter", "workbench": "Workbench", "anvil": "Anvil", "hand": "By hand", "brew": "Brewing stand"}      # ("hand": what needs no station, base building)
const WHAT := {"smelter": "Ore into bars", "workbench": "Hide, heather and gut, and building", "anvil": "Bars into armour, tools and weapons", "hand": "What needs no station", "brew": "Water, heather and one thing more"}
## Where each would stand, in tiles from the cave mouth's rock (its feet are at that tile's bottom edge): a small work
## yard beside the door. If the land is in the way there, the nearest good tile.
const WANT := {"smelter": Vector2i(-4, 2), "anvil": Vector2i(-4, 5), "workbench": Vector2i(4, 3)}
const APART := 3                 # tiles between two stations, at least
const KEEP := 4.0                # tiles from a chest and from Pip's camp, at least
const CLEAR := 40.0              # art pixels from any other thing standing on the land, at least
## A station that finds no place within NEAR tiles of where it would like to be looks FAR tiles out (version 147): world
## 465911 had only two of the three (none of 514 other worlds did). There a crow does not count as something standing (it lives on
## the land and flies up when anybody comes near: herd.gd), and the place can be walked to from the cave's door. Only in
## a world begun since then: its save says so ("stations", RULE), and an older world keeps the stations it had.
const NEAR := 8
const FAR := 14
const RULE := 2
const BODY := 16.0               # half as wide as a player
const REACH := 56.0              # how near (world units) a player stands to use one
static var LIT := 6.0            # seconds the smelter glows after a bar is made

## What each station makes, in the order its screen lists it. A recipe: key, what it gives ("item": that many in the
## inventory; "part": a weapon part, yours at the forge; "pack" and "satchel": that one, by its place in Bag.PACKS and
## Gear.SATCHELS; "tool": that make of that tool), and its id.
const RECIPES := {
	"smelter": [
		{"key": "tin_bar", "gives": "item", "id": "tin_bar", "n": 1},
		{"key": "copper_bar", "gives": "item", "id": "copper_bar", "n": 1},
		{"key": "bronze_bar", "gives": "item", "id": "bronze_bar", "n": 2, "learn": "bronze"},
		{"key": "iron_bar", "gives": "item", "id": "iron_bar", "n": 1, "after": "twice"},
		{"key": "steel_bar", "gives": "item", "id": "steel_bar", "n": 1, "step": 2},
	],
	"workbench": [
		# (The Hide Pack and the Hide Satchel are sewn by Pip now, in his shop: pips_wares.gd.)
		# (Version 86's two-seat and three-seat grips are gone from here with the 9 December plan, version 121: each
		# weapon has one crafted grip, made at the anvil in each metal, and the rest are found.)
		{"key": "gut_string", "gives": "part", "id": "gut_string"},
		# Version 137, the Bible's goat-hide rug: Pip teaches bronze for it (folk.gd). Shown once he has asked for it.
		# "One pair, kept and upgraded through the game ... at the workbench": the pair you have, worn or not, becomes these.
		{"key": "feathered_boots", "gives": "boots", "id": "feathered_boots", "n": 1},
		{"key": "mossweave_boots", "gives": "item", "id": "mossweave_boots", "n": 1, "learn": "mossweave", "shown": "learned", "step": 2},      # (woodcutter.gd)
		{"key": "goat_rug", "gives": "item", "id": "goat_rug", "n": 1, "asked": "rug"},
	],
	"anvil": [
		{"key": "tin_helm", "gives": "item", "id": "tin_helm", "n": 1},
		{"key": "tin_mail", "gives": "item", "id": "tin_mail", "n": 1},
		{"key": "tin_boots", "gives": "item", "id": "tin_boots", "n": 1},
		{"key": "copper_helm", "gives": "item", "id": "copper_helm", "n": 1},
		{"key": "copper_mail", "gives": "item", "id": "copper_mail", "n": 1},
		{"key": "copper_boots", "gives": "item", "id": "copper_boots", "n": 1},
		# Bronze (23 December, the Bible's bronze sets): shown once Pip has taught it, as bronze parts are.
		{"key": "bronze_sword_helm", "gives": "item", "id": "bronze_sword_helm", "n": 1, "learn": "bronze"},
		{"key": "bronze_hammer_helm", "gives": "item", "id": "bronze_hammer_helm", "n": 1, "learn": "bronze"},
		{"key": "bronze_bow_helm", "gives": "item", "id": "bronze_bow_helm", "n": 1, "learn": "bronze"},
		{"key": "bronze_staff_helm", "gives": "item", "id": "bronze_staff_helm", "n": 1, "learn": "bronze"},
		{"key": "bronze_guard_helm", "gives": "item", "id": "bronze_guard_helm", "n": 1, "learn": "bronze"},
		{"key": "bronze_cuirass", "gives": "item", "id": "bronze_cuirass", "n": 1, "learn": "bronze"},
		{"key": "bronze_legplates", "gives": "item", "id": "bronze_legplates", "n": 1, "learn": "bronze"},
		{"key": "iron_sword_helm", "gives": "item", "id": "iron_sword_helm", "n": 1},
		{"key": "iron_hammer_helm", "gives": "item", "id": "iron_hammer_helm", "n": 1},
		{"key": "iron_bow_helm", "gives": "item", "id": "iron_bow_helm", "n": 1},
		{"key": "iron_staff_helm", "gives": "item", "id": "iron_staff_helm", "n": 1},
		{"key": "iron_guard_helm", "gives": "item", "id": "iron_guard_helm", "n": 1},
		{"key": "iron_cuirass", "gives": "item", "id": "iron_cuirass", "n": 1},
		{"key": "iron_legplates", "gives": "item", "id": "iron_legplates", "n": 1},
		{"key": "steel_sword_helm", "gives": "item", "id": "steel_sword_helm", "n": 1, "step": 2},
		{"key": "steel_hammer_helm", "gives": "item", "id": "steel_hammer_helm", "n": 1, "step": 2},
		{"key": "steel_bow_helm", "gives": "item", "id": "steel_bow_helm", "n": 1, "step": 2},
		{"key": "steel_staff_helm", "gives": "item", "id": "steel_staff_helm", "n": 1, "step": 2},
		{"key": "steel_guard_helm", "gives": "item", "id": "steel_guard_helm", "n": 1, "step": 2},
		{"key": "steel_cuirass", "gives": "item", "id": "steel_cuirass", "n": 1, "step": 2},
		{"key": "steel_legplates", "gives": "item", "id": "steel_legplates", "n": 1, "step": 2},
		{"key": "tin_pickaxe", "gives": "tool", "id": "pickaxe", "make": "tin"},
		{"key": "tin_axe", "gives": "tool", "id": "axe", "make": "tin"},
		{"key": "copper_pickaxe", "gives": "tool", "id": "pickaxe", "make": "copper"},
		{"key": "copper_axe", "gives": "tool", "id": "axe", "make": "copper"},
		{"key": "bronze_pickaxe", "gives": "tool", "id": "pickaxe", "make": "bronze"},
		{"key": "bronze_axe", "gives": "tool", "id": "axe", "make": "bronze"},
		{"key": "iron_pickaxe", "gives": "tool", "id": "pickaxe", "make": "iron"},
		{"key": "iron_axe", "gives": "tool", "id": "axe", "make": "iron"},
		{"key": "steel_pickaxe", "gives": "tool", "id": "pickaxe", "make": "steel", "learn": "steel_tools", "shown": "learned", "step": 2},      # (steel_lesson.gd)
		{"key": "steel_axe", "gives": "tool", "id": "axe", "make": "steel", "learn": "steel_tools", "shown": "learned", "step": 2},
		{"key": "watering_can", "gives": "item", "id": "watering_can", "n": 1, "learn": "watering_can", "shown": "learned"},      # (woodcutter.gd; what is done with it: farm.gd)
	],
	# BASE BUILDING (build.gd; the Bible's "Building and homes"): the workbench's second page, "build", makes the pieces
	# that are placed from the bar; "hand" is what is made with the Builder's Tool in hand and no station (the first
	# workbench). Claude's: what each takes and how many it makes.
	"build": [
		{"key": "wall_wood", "gives": "item", "id": "wall_wood", "n": 4},
		{"key": "wall_stone", "gives": "item", "id": "wall_stone", "n": 4},
		{"key": "floor_plank", "gives": "item", "id": "floor_plank", "n": 4},
		{"key": "floor_stone", "gives": "item", "id": "floor_stone", "n": 4},
		{"key": "door_wood", "gives": "item", "id": "door_wood", "n": 1},
		{"key": "wall_torch", "gives": "item", "id": "wall_torch", "n": 3},
		{"key": "tin_lantern", "gives": "item", "id": "tin_lantern", "n": 1},
		{"key": "table", "gives": "item", "id": "table", "n": 1},
		{"key": "chair", "gives": "item", "id": "chair", "n": 1},
		{"key": "bed", "gives": "item", "id": "bed", "n": 1},
		{"key": "bedroll", "gives": "item", "id": "bedroll", "n": 1},
		{"key": "smelter", "gives": "item", "id": "smelter", "n": 1},
		{"key": "anvil", "gives": "item", "id": "anvil", "n": 1},
		{"key": "chest", "gives": "item", "id": "chest", "n": 1},
		{"key": "brewing_stand", "gives": "item", "id": "brewing_stand", "n": 1},
		{"key": "well", "gives": "item", "id": "well", "n": 1},
		# ("step": only at the better one, station_steps.gd)
		{"key": "wall_oak", "gives": "item", "id": "wall_oak", "n": 4, "step": 2},
		{"key": "door_oak", "gives": "item", "id": "door_oak", "n": 1, "step": 2},
		{"key": "fence_oak", "gives": "item", "id": "fence_oak", "n": 4, "step": 2},
		{"key": "gate_oak", "gives": "item", "id": "gate_oak", "n": 1, "step": 2},
		{"key": "chest_oak", "gives": "item", "id": "chest_oak", "n": 1, "step": 2},
	],
	"hand": [
		{"key": "workbench", "gives": "item", "id": "workbench", "n": 1},
		{"key": "field_anvil", "gives": "field_anvil", "id": "field_anvil", "perk": "field_anvil"},      # (the Delver's: delver.gd)
	],
	# POTIONS (brews.gd): the brewing stand, a piece of base building.
	"brew": [
		{"key": "swiftfoot", "gives": "item", "id": "swiftfoot", "n": 1},
		{"key": "ironhide", "gives": "item", "id": "ironhide", "n": 1},
		{"key": "mending", "gives": "item", "id": "mending", "n": 1},
		{"key": "night_eye", "gives": "item", "id": "night_eye", "n": 1},
		{"key": "poison_cure", "gives": "item", "id": "poison_cure", "n": 1, "step": 2},      # (as the herbalist's)
	],
}
## What each recipe takes from the inventory (the lab has some of these: the page "Inventory").
static var NEEDS := {
	# (Base building: the smelter burns wood, a piece for each smelting. The Bible's "Crafting": wood as its fuel.)
	"tin_bar": {"tin_ore": 2, "wood": 1}, "copper_bar": {"copper_ore": 2, "wood": 1}, "bronze_bar": {"copper_ore": 3, "tin_ore": 1, "wood": 1}, "iron_bar": {"iron_ore": 2, "wood": 1},
	"steel_bar": {"iron_bar": 1, "coal": 2},      # (the coal that goes into it burns too: no other fuel)
	"wall_wood": {"wood": 2}, "wall_stone": {"stone": 4}, "floor_plank": {"wood": 1}, "floor_stone": {"stone": 2}, "door_wood": {"wood": 6},
	"wall_torch": {"wood": 1}, "tin_lantern": {"tin_bar": 2}, "table": {"wood": 8}, "chair": {"wood": 4},
	"bed": {"wood": 10, "hide_small": 4, "heather": 6}, "bedroll": {"hide_small": 3, "heather": 6},
	"chest": {"wood": 8, "tin_bar": 1}, "smelter": {"stone": 20, "wood": 5}, "anvil": {"tin_bar": 5, "wood": 5}, "workbench": {"wood": 10, "stone": 5},
	"gut_string": {"gut": 2}, "feathered_boots": {"wanderer_boots": 1, "feather": 5}, "mossweave_boots": {"hide_large": 2, "moor_moss": 4, "bog_myrtle": 3},
	"goat_rug": {"hide_large": 6, "heather": 10, "copper_bar": 3},      # (the Bible's, 30 November)
	"tin_helm": {"tin_bar": 3}, "tin_mail": {"tin_bar": 5}, "tin_boots": {"tin_bar": 2},
	"copper_helm": {"copper_bar": 3}, "copper_mail": {"copper_bar": 5}, "copper_boots": {"copper_bar": 2},
	# (The Bible's: helm 4 bars, body 6, legs 4, "plus a goat horn (melee) or large hide (ranged)"; what serves any weapon takes the horn.)
	"bronze_sword_helm": {"bronze_bar": 4, "goat_horn": 1}, "bronze_hammer_helm": {"bronze_bar": 4, "goat_horn": 1},
	"bronze_bow_helm": {"bronze_bar": 4, "hide_large": 1}, "bronze_staff_helm": {"bronze_bar": 4, "hide_large": 1},
	"bronze_guard_helm": {"bronze_bar": 4, "goat_horn": 1},
	"bronze_cuirass": {"bronze_bar": 6, "goat_horn": 1}, "bronze_legplates": {"bronze_bar": 4, "goat_horn": 1},
	# (Iron: as bronze.)
	"iron_sword_helm": {"iron_bar": 4, "goat_horn": 1}, "iron_hammer_helm": {"iron_bar": 4, "goat_horn": 1},
	"iron_bow_helm": {"iron_bar": 4, "hide_large": 1}, "iron_staff_helm": {"iron_bar": 4, "hide_large": 1},
	"iron_guard_helm": {"iron_bar": 4, "goat_horn": 1},
	"iron_cuirass": {"iron_bar": 6, "goat_horn": 1}, "iron_legplates": {"iron_bar": 4, "goat_horn": 1},
	# (Steel: the same again.)
	"steel_sword_helm": {"steel_bar": 4, "goat_horn": 1}, "steel_hammer_helm": {"steel_bar": 4, "goat_horn": 1},
	"steel_bow_helm": {"steel_bar": 4, "hide_large": 1}, "steel_staff_helm": {"steel_bar": 4, "hide_large": 1},
	"steel_guard_helm": {"steel_bar": 4, "goat_horn": 1},
	"steel_cuirass": {"steel_bar": 6, "goat_horn": 1}, "steel_legplates": {"steel_bar": 4, "goat_horn": 1},
	"tin_pickaxe": {"tin_bar": 2, "wood": 1}, "tin_axe": {"tin_bar": 2, "wood": 1},
	"copper_pickaxe": {"copper_bar": 2, "wood": 1}, "copper_axe": {"copper_bar": 2, "wood": 1},
	"bronze_pickaxe": {"bronze_bar": 2, "wood": 1}, "bronze_axe": {"bronze_bar": 2, "wood": 1},
	"iron_pickaxe": {"iron_bar": 2, "oak_wood": 1}, "iron_axe": {"iron_bar": 2, "oak_wood": 1},      # (oak: the Overseer's, 31 December)
	"steel_pickaxe": {"steel_bar": 2, "oak_wood": 1}, "steel_axe": {"steel_bar": 2, "oak_wood": 1},      # (Darren, 31 December: "just keep as now")
	"watering_can": {"iron_bar": 2, "oak_wood": 1},      # (the Bible's, 31 December)
	"wall_oak": {"oak_wood": 2, "iron_bar": 1}, "door_oak": {"oak_wood": 4, "iron_bar": 1}, "fence_oak": {"oak_wood": 2}, "gate_oak": {"oak_wood": 3},
	"chest_oak": {"oak_wood": 8, "iron_bar": 2},      # (Claude's: as the wooden ones, in oak, bound in iron)
	"brewing_stand": {"wood": 6, "copper_bar": 3}, "well": {"stone": 20, "wood": 8},
	"swiftfoot": {"water_bottle": 1, "heather": 2, "hare_foot": 1}, "ironhide": {"water_bottle": 1, "heather": 2, "granite": 2},
	"mending": {"water_bottle": 1, "heather": 2, "moor_moss": 2}, "night_eye": {"water_bottle": 1, "heather": 2, "feather": 1},
	"poison_cure": {"water_bottle": 1, "bog_myrtle": 2, "coltsfoot": 1},      # (Claude's: forest plants, no heather)
}
## The anvil's pages (version 103): "" is its armour and tools (and breaking armour down); the rest are weapon parts in
## every metal, by what they are (`made_keys`). Other stations have one page.
const PAGES := {"anvil": ["", "sword", "bow", "arrows", "hammer", "staff", "crystals"], "workbench": ["", "build"]}     # (the workbench's "build": base building)
const PAGE_NAMES := {"": "Armour, tools", "sword": "Swords", "bow": "Bows", "arrows": "Arrows", "hammer": "Hammers",
	"staff": "Staffs", "crystals": "Crystals", "build": "Building", "workbench:": "Hide and gut"}
## What a weapon part takes at the anvil, by its page ("bar": bars of its own metal). Claude's numbers. "grip" and
## "butt" (version 121) are a weapon's crafted grip-type and pommel-type part, on its own page.
static var PART_NEEDS := {
	"sword": {"bar": 3}, "bow": {"bar": 2, "wood": 2}, "arrows": {"bar": 1, "feather": 2, "wood": 1},
	"hammer": {"bar": 4}, "staff": {"bar": 2, "wood": 1}, "crystals": {"bar": 2},
	"grip": {"bar": 1, "wood": 1}, "butt": {"bar": 1},
}

## What an iron or a steel part takes in place of it (Claude's: as their tools).
const OF_THE_FOREST := {"wood": "oak_wood"}

## What a locked recipe waits for, by what it needs taught (version 137: Pip teaches bronze for a goat-hide rug).
const BLUEPRINTS := {"bronze": "Bring Pip a goat-hide rug first: he teaches bronze for it."}
## What a recipe waits for in this world ("after"), and what its station says until then.
const AFTER := {"twice": "Not until the forge has Rattlecrown's Twice thread."}
## And the thing that opens it: its picture stands first on the card in what the recipe takes, "0 / 1", so it is seen and not only read
## (Darren, 31 December: "Make all these new systems intuitive").
const OPENS := {"twice": "twice_thread"}
const COAL := "coal"
const COAL_FROM := 2              # the smelter's step from which it burns coal
static var COAL_LASTS := 4        # how many smeltings a piece of coal lasts (a piece of wood: one)
## A metal of a later biome, and what is done in the world before anybody goes there. Until then a station does not count
## its recipes among the ones still to be found ("9 more"), and the smith says nothing of it (reforge.gd).
const LATER := {"iron": "twice", "steel": "twice"}
static var SCRAP_BARS := 1        # tin bars a piece of scrap armour breaks down into (it was never made from bars)
const BREAK := "break:"           # a break-down row's key: "break:tin_mail"

var game                          # the Highlands scene (its interactables, `owned`, save_now)
var map: LandMap
var land                          # land_view.gd
var tools                         # tools.gd: the inventories, the tools
var gear                          # gear.gd: the satchels
var players: Array = []
var spots: Array = []             # [{kind, tile: Vector2i, foot: Vector2 (art pixels), thing: the map's entry}]
var screen                        # station_screen.gd
var clock := 0.0
var lit_until := -1.0             # the smelter glows until then
var steps := {}                   # a ready-made station by the cave -> the step it stands at, from 2 up (one that was built is its own piece)
var fires := {}                   # a station's place (`place_of`) -> how many smeltings the coal in it still lasts
var last_made := {}               # a player -> the last thing they made, by its whole name (what became of a toadstool's trace)


# --- On the land ---------------------------------------------------------------------------

## Puts the three stations on the land beside the cave mouth: as things of the map, so the land paints their marks and
## shadows and stands them like any other thing. `keep_clear` are tiles nothing may stand on (the chests). Returns
## where each went: [{kind, tile, foot, thing}]. Done every time the land is opened, after the plans: no save holds them.
## `rule`: how they look for their places (RULE; 1 in a world begun before version 147).
static func stamp(m: LandMap, keep_clear: Array = [], rule := RULE) -> Array:
	Painter.load_kit()
	var out: Array = []
	var taken: Array = []
	for kind in KINDS:
		if not Painter.things.has(kind):
			continue
		var tile := _place_for(m, kind, keep_clear, taken)
		if tile == LandMap.NOWHERE and rule >= 2:
			tile = _place_far(m, kind, keep_clear, taken)
		if tile == LandMap.NOWHERE:
			continue
		taken.append(tile)
		var t := {"n": kind, "x": tile.x * LandMap.TILE_PX + 8, "y": tile.y * LandMap.TILE_PX + 13, "f": false}
		m.things.append(t)
		out.append({"kind": kind, "tile": tile, "foot": Vector2(float(t["x"]), float(t["y"])), "thing": t})
	m.index()
	return out


## The tile a station of this kind stands on: the nearest to where it would like to be, with open ground under it and
## round it, clear of the cave's door, the chests and Pip's camp, the other stations and everything else standing there. (-1, -1) if
## there is none within eight tiles.
static func _place_for(m: LandMap, kind: String, keep_clear: Array, taken: Array) -> Vector2i:
	var want: Vector2i = m.mouth + (WANT[kind] as Vector2i)
	var best := LandMap.NOWHERE
	var best_d := INF
	for dy in range(-NEAR, NEAR + 1):
		for dx in range(-NEAR, NEAR + 1):
			var t := want + Vector2i(dx, dy)
			var d := Vector2(dx, dy).length()
			if d >= best_d or not _fits(m, kind, t, keep_clear, taken):
				continue
			best = t
			best_d = d
	return best


## The same further out, for one that found nothing: the nearest place that can be walked to from where the squad comes out.
static func _place_far(m: LandMap, kind: String, keep_clear: Array, taken: Array) -> Vector2i:
	var want: Vector2i = m.mouth + (WANT[kind] as Vector2i)
	var best := LandMap.NOWHERE
	var best_d := INF
	for t: Vector2i in _on_foot(m, FAR + 6):
		var d := Vector2(t - want).length()
		if d < best_d and d <= FAR and _fits(m, kind, t, keep_clear, taken, ["crow"]):
			best = t
			best_d = d
	return best


## The open tiles that can be walked to from the cave's door without going more than `far` tiles from it.
static func _on_foot(m: LandMap, far: float) -> Array:
	var from := Vector2i(m.spawn.floor())
	var seen := {from: true}
	var todo: Array = [from]
	var k := 0
	while k < todo.size():
		var t: Vector2i = todo[k]
		k += 1
		for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var u := t + d
			if not seen.has(u) and m.walkable(u.x, u.y) and Vector2(u - m.mouth).length() <= far:
				seen[u] = true
				todo.append(u)
	return todo


static func _fits(m: LandMap, kind: String, t: Vector2i, keep_clear: Array, taken: Array, but: Array = []) -> bool:
	var info: Dictionary = Painter.things[kind]
	var half := ceili(float(info["solid"][0]) / 32.0) + 1        # tiles each side of its foot that must be open
	# Open ground under it and a tile round it (to stand beside it), all of it the clearing's: no rock, no water.
	for y in range(t.y - 2, t.y + 2):
		for x in range(t.x - half, t.x + half + 1):
			if not m.walkable(x, y) or m.kind(x, y) == LandMap.WATER:
				return false
	# Not in front of the cave's door, or where the squad comes out.
	if absi(t.x - m.mouth.x) <= 2 and t.y - m.mouth.y <= 5:
		return false
	if Vector2(t).distance_to(m.spawn) < 3.0:
		return false
	for c in keep_clear:
		if c is Vector2i and Vector2(t - (c as Vector2i)).length() < KEEP:
			return false
	for o in taken:
		if absi(t.x - (o as Vector2i).x) < APART + half and absi(t.y - (o as Vector2i).y) < APART:
			return false
	var foot := Vector2(t.x * LandMap.TILE_PX + 8, t.y * LandMap.TILE_PX + 13)
	var span := LandMap.CHUNK * LandMap.TILE_PX
	var c0 := Vector2i(floori((foot.x - 64.0) / span), floori((foot.y - 64.0) / span))
	var c1 := Vector2i(floori((foot.x + 64.0) / span), floori((foot.y + 64.0) / span))
	for cy in range(c0.y, c1.y + 1):
		for cx in range(c0.x, c1.x + 1):
			for o in m.things_in(cx, cy) + m.plants_in(cx, cy):
				if str(o.get("n", "")) in but:
					continue
				if foot.distance_to(Vector2(float(o["x"]), float(o["y"]))) < CLEAR + float(info["solid"][0]) * 0.5:
					return false
	return true


func _ready() -> void:
	screen = StationScreen.new()
	screen.stations = self
	add_child(screen)


## Each station can be used from where you stand beside it.
func setup(where: Array, kept = null) -> void:
	spots = where
	for s in spots:
		if int(s.get("step", 1)) > 1:
			steps[str(s["kind"])] = int(s["step"])
	set_world_data(kept)
	if game == null or not ("interactables" in game):
		return
	for s in spots:
		var kind := str(s["kind"])
		var info: Dictionary = Painter.things[str(s["thing"]["n"])]
		var place := place_of(s["tile"])
		var foot: Vector2 = s["foot"]
		game.interactables.append({"at": foot * UNIT - Vector2(0, 6), "radius": REACH, "lift": float(info["rect"][3]) * UNIT + 12.0,
			"text": "Use the " + str(NAMES[kind]).to_lower(), "can": func(_i): return Net.online() or not screen.is_open, "use": func(i): open(i, kind, place)})


func open(i: int, kind: String, place := -1) -> void:
	screen.open(i, kind, place)


## A station's place on the land, as one number: what it is told apart by from the others of its kind.
static func place_of(tile: Vector2i) -> int:
	return LandMap.key(tile.x, tile.y)


## The station that stands there, by its whole name ("smelter_2"), or "" if no station does.
func id_at(place: int) -> String:
	for s in spots:
		if place_of(s["tile"]) == place:
			return str(s["thing"]["n"])
	if place < 0 or game == null or not "homes" in game or game.homes == null:
		return ""
	if game.homes.benches.has(place):
		return str(game.homes.benches[place]["kind"])
	var id := str((game.homes.things.get(place, {}) as Dictionary).get("id", ""))
	return id if Steps.step_of(id) > 0 else ""


## The step a station of this kind stands at there (1 where none is named, and for what is made by hand).
func step_at(kind: String, place: int) -> int:
	var id := id_at(place)
	return Steps.step_of(id) if Steps.kind_of(id) == kind else 1


## Can player i reach the station that stands there?
func _beside(i: int, place: int) -> bool:
	if i < 0 or i >= players.size() or not is_instance_valid(players[i]):
		return true
	var at := (Vector2(LandMap.tile(place)) + Vector2(0.5, 0.6)) * float(LandMap.TILE_PX) * UNIT
	return (players[i].global_position as Vector2).distance_to(at) < REACH * 2.0


func _process(delta: float) -> void:
	clock += delta
	# The smelter's picture: lit while it works (its foot, mark and shadow are the same either way).
	for s in spots:
		if str(s["kind"]) != "smelter" or land == null:
			continue
		var cold := str(s["thing"]["n"])
		var sprite: Sprite2D = land.sprite_of(s["thing"])
		if sprite == null or not Painter.things.has(lit_name(cold)):
			continue
		var lit := working() or int(fires.get(place_of(s["tile"]), 0)) > 0       # (coal goes on burning)
		var want := lit_name(cold) if lit else cold
		if str(sprite.get_meta("shown", cold)) != want:
			sprite.texture = land.thing_texture(want, 0, sprite.has_meta("snow"))
			sprite.set_meta("shown", want)
			# (version 129, batch 3: the painted fire is a light of its own, so the dark does not dim it while it burns)
			sprite.set_meta("glows", lit)
			sprite.modulate = Color.WHITE if lit else land.light_at(sprite.position + Vector2(0, land.SORT_BIAS))


## A smelter with its fire lit: "smelter_2" -> "smelter_lit_2".
static func lit_name(id: String) -> String:
	return id.replace("smelter", "smelter_lit")


## Is the smelter glowing (a bar was made in the last LIT seconds)?
func working() -> bool:
	return clock < lit_until


func spot_of(kind: String) -> Dictionary:
	for s in spots:
		if str(s["kind"]) == kind:
			return s
	return {}


# --- The rules -----------------------------------------------------------------------------

## The weapon parts the anvil makes (version 103): part id -> its recipe ({key, gives "part", id, page, metal, and
## "learn" for bronze}), made the first time it is asked for.
static var _made := {}

static func made_recipes() -> Dictionary:
	if _made.is_empty():
		for metal in SwingBuild.CRAFT_METALS:
			for kind in SwingBuild.WEAPON_ORDER:
				for shape in SwingBuild.CRAFT_HEADS.get(kind, []):
					_add_made(SwingBuild.made_head(kind, metal, shape), kind, metal)
				for fit in SwingBuild.CRAFT_FITS.get(kind, []):
					var id := "%s_%s" % [metal, fit]
					_add_made(id, kind, metal)
					_made[id]["needs"] = str(SwingBuild.part_entry(id).get("made", "grip"))
			for kind in SwingBuild.CRAFT_SHOTS:
				for type in SwingBuild.CRAFT_SHOTS[kind]:
					_add_made(SwingBuild.made_shot(kind, metal, type), "arrows" if kind == "bow" else "crystals", metal)
	return _made


static func _add_made(id: String, page: String, metal: String) -> void:
	var r := {"key": id, "gives": "part", "id": id, "page": page, "metal": metal}
	if metal == "bronze":
		r["learn"] = "bronze"
	elif metal == "steel":
		r["step"] = 2                # (at the better anvil)
	_made[id] = r


## The keys one of the anvil's weapon pages lists, top first: tin, then copper, then bronze, each in the order of
## its types. `step`: only what an anvil of that step makes.
static func made_keys(page: String, step := 99) -> Array:
	var out: Array = []
	for metal in SwingBuild.CRAFT_METALS:
		for id in made_recipes():
			var r: Dictionary = _made[id]
			if str(r["page"]) == page and str(r["metal"]) == metal and int(r.get("step", 1)) <= step:
				out.append(id)
	return out


static func recipe(key: String) -> Dictionary:
	if made_recipes().has(key):
		return _made[key]
	if key.begins_with(Steps.UP):
		return Steps.recipe(key)
	if key.begins_with(BREAK) and Armour.has(key.trim_prefix(BREAK)):
		var id := key.trim_prefix(BREAK)
		return {"key": key, "gives": "bars", "id": id, "bar": bars_of(id)[0], "n": bars_of(id)[1]}
	for kind in RECIPES:
		for r in RECIPES[kind]:
			if str(r["key"]) == key:
				return r
	return {}


static func needs_of(key: String) -> Dictionary:
	if key.begins_with(BREAK):
		return {key.trim_prefix(BREAK): 1}
	if key.begins_with(Steps.UP):
		return Steps.NEEDS.get(key.trim_prefix(Steps.UP), {})
	if made_recipes().has(key):
		var r: Dictionary = _made[key]
		var out := {}
		var want: Dictionary = PART_NEEDS.get(str(r.get("needs", r["page"])), {})
		for item in want:
			out["%s_bar" % str(r["metal"]) if str(item) == "bar" else str(OF_THE_FOREST.get(str(item), item)) if LATER.has(str(r["metal"])) else str(item)] = int(want[item])
		return out
	return NEEDS.get(key, {})


## What a potion takes with these two heathers in it (traces.gd; none given: plain ones, or it is no potion).
static func brew_needs(key: String, mix: Array) -> Dictionary:
	if mix.is_empty() or not key in Traces.POTIONS:
		return needs_of(key)
	var out := {}
	for item in needs_of(key):
		if str(item) != Traces.HEATHER:
			out[item] = needs_of(key)[item]
			continue
		for h in mix:
			out[h] = int(out.get(h, 0)) + 1
	return out


## The same at a station that stands somewhere. A smelter that burns coal takes a piece in place of the wood, and none
## while the last one still burns; with no coal about it burns wood as it always did.
func needs_at(i: int, key: String, mix: Array = [], place := -1) -> Dictionary:
	var out := brew_needs(key, mix)
	if place < 0 or not out.has("wood") or _station_of(key) != "smelter" or step_at("smelter", place) < COAL_FROM:
		return out
	out = out.duplicate()
	if int(fires.get(place, 0)) > 0:
		out.erase("wood")
	elif tools != null and (have(i, COAL) > 0 or have(i, "wood") < int(out["wood"])):
		out.erase("wood")
		out[COAL] = 1
	return out


## The potion these two make, by its whole name.
static func brewed(key: String, mix: Array) -> String:
	var by: Array = []
	for h in mix:
		by += Traces.plants(str(h))
	return Traces.touched(key, by)


## The heather player i has for a potion, in their inventory and the chests nearby: [[which, how many]], plain first.
func heathers(i: int) -> Array:
	var n := {}
	var lie: Array = [tools.bag_of(i).slots]
	for k in chests_by(i):
		lie.append(_loot().chests[k]["slots"])
	for slots in lie:
		for s in slots:
			if Traces.base(str(s[0])) == Traces.HEATHER:
				n[str(s[0])] = int(n.get(str(s[0]), 0)) + int(s[1])
	var order: Array = [Traces.HEATHER] + Traces.PLANTS.keys().map(func(p): return Traces.touched(Traces.HEATHER, [p]))
	return order.filter(func(id): return n.has(id)).map(func(id): return [id, n[id]])


## What a piece of armour breaks down into at the anvil: [the bar, how many]. Half the bars it took, rounded down,
## and at least one; a scrap piece SCRAP_BARS tin bars.
static func bars_of(id: String) -> Array:
	var make := Armour.make_of(id)
	if make == "scrap" or make == "":
		return ["tin_bar", maxi(int(SCRAP_BARS), 1)]
	var bar := "%s_bar" % make
	var took := int(NEEDS.get(id, {}).get(bar, 0))
	return [bar, maxi(took / 2, 1)]


## The rows a station's screen lists for player i, top first: its recipes, and at the anvil a row to break down each
## kind of armour in their inventory (in the order armour.gd lists the pieces).
## `step`: what the station stands at (station_steps.gd): one that was made better makes more, and the next step is first.
func keys_for(kind: String, i: int, page := "", step := 1) -> Array:
	var out := all_keys(kind, i, page, step)
	if tools == null or i < 0:
		return out
	# (Only what player i has held everything for: near_chests.gd.)
	var bag: Bag = tools.bag_of(i)
	var near := chests_by(i)
	return out.filter(func(key): return recipe(key).has("asked") or recipe(key).has("shown") or key.begins_with(Steps.UP) or key.begins_with(BREAK) or Near.shows(key, needs_of(key), bag, _loot(), near))


func _loot():
	return game.loot if game != null and "loot" in game else null


## The chests at the base that player i can use the things of from where they stand.
func chests_by(i: int) -> Array:
	return Near.by(_loot(), players, i)


## How many of a thing player i has for making something, in the inventory and the chests nearby.
func have(i: int, item: String) -> int:
	var worn := 1 if gear != null and Wares.is_boots(item) and str(gear.boots_of(i)) == item else 0      # (the pair on your feet is made better there)
	return int(tools.bag_of(i).count(item)) + Near.inside(_loot(), chests_by(i), item) + worn


## What making it would take out of the chests nearby: {item: how many}.
func from_chests(i: int, key: String, mix: Array = [], place := -1) -> Dictionary:
	var out := {}
	if key.begins_with(BREAK) or tools == null:
		return out
	var needs := needs_at(i, key, mix, place)
	for item in needs:
		var more := mini(int(needs[item]) - int(tools.bag_of(i).count(str(item))) - (1 if gear != null and Wares.is_boots(str(item)) and str(gear.boots_of(i)) == str(item) else 0), Near.inside(_loot(), chests_by(i), str(item)))
		if more > 0:
			out[item] = more
	return out


## The slip of the station made better than one of this kind at this step, "" if there is none (yet).
func up_of(kind: String, step: int) -> String:
	var next := Steps.after(Steps.id_at(kind, step)) if Steps.STEPS.has(kind) else ""
	return Steps.UP + next if next != "" and not later(Steps.UP + next) else ""


## Every row, whether player i has held what it takes or not.
func all_keys(kind: String, i: int, page := "", step := 1) -> Array:
	var up := up_of(kind, step) if page == "" else ""
	var first: Array = [up] if up != "" else []
	if RECIPES.has(page):
		kind = page               # (a page that is a list of its own: the workbench's "build", base building)
	elif page != "":
		return made_keys(page, step)
	var out: Array = first
	for r in RECIPES.get(kind, []):
		if int(r.get("step", 1)) > step and not (r.has("learn") and knows(i, str(r["key"]))) or r.has("asked") and not _asked_for(str(r["asked"])) or r.has("shown") and not knows(i, str(r["key"])) or r.has("perk") and not (_delver() != null and _delver().has(i, str(r["perk"]))):
			continue
		out.append(str(r["key"]))
	if kind == "anvil" and tools != null and i >= 0:
		var bag: Bag = tools.bag_of(i)
		for id in Armour.ORDER + Armour.MADE:
			if bag.count(str(id)) > 0:
				out.append(BREAK + str(id))
	return out


func _delver():
	return game.delver if game != null and "delver" in game else null


## Has Pip asked for it (the goat-hide rug: he asks when bronze is picked in his shop without one), and does he still
## want it? (Version 137: the Bible's "the recipe shows at the workbench as soon as Pip asks for the rug".)
func _asked_for(what: String) -> bool:
	var folk = game.folk if game != null and "folk" in game else null
	if folk == null or what != "rug":
		return false
	return folk.found.has("rug_asked") and not folk.found.has("rug")


## The station itself was made better: what the new one is called.
static func _step_name(id: String) -> String:
	return Steps.name_of(id, str(NAMES[Steps.kind_of(id)]))


## The station a thing is made at, in words ("" if none makes it).
static func made_at(key: String) -> String:
	for kind in RECIPES:
		if RECIPES[kind].any(func(r): return str(r["key"]) == key):
			return str(NAMES.get(kind, NAMES["workbench"]))
	return ""


## Does player i know what a recipe needs to be taught first (a blueprint)? True for a recipe that needs none.
func knows(i: int, key: String) -> bool:
	var learn := str(recipe(key).get("learn", ""))
	if learn == "":
		return true
	return game != null and "loot" in game and game.loot != null and game.loot.knows(i, learn)


## What has to be done in this world before anybody can make it, in words ("" for nothing, or once it is).
func waits(key: String) -> String:
	var after := str(recipe(key).get("after", ""))
	return "" if after == "" or done_here(after, game) else str(AFTER[after])


## The thing that opens what still waits ("" for nothing, or once it is done), for its picture on the card.
func opener(key: String) -> String:
	return str(OPENS[str(recipe(key)["after"])]) if waits(key) != "" else ""


## The better station a recipe waits for, at one of this step ("" for none). Only what somebody has taught you shows before you have that
## station (`all_keys`): so nobody looks for it in vain, and the card has that station's picture first in what it takes.
func short_of(key: String, step: int) -> String:
	var r := recipe(key)
	return Steps.id_at(_place_kind(key), int(r["step"])) if int(r.get("step", 1)) > step and str(r["gives"]) != "station" else ""


## Has this been done in the world? "twice": its forge has Rattlecrown's rings (loot.gd). The forest's test yard, which
## has no forge, says what counts there (forest_yard.gd, the scene's `done_here`).
static func done_here(what: String, scene) -> bool:
	if scene != null and "done_here" in scene:
		return what in scene.done_here
	return what == "twice" and scene != null and "loot" in scene and scene.loot != null and scene.loot.forge_twice


## Is this of a biome nobody in this world can have come to yet (LATER)?
func later(key: String) -> bool:
	var needs := needs_of(key)
	for metal in LATER:
		if (needs.has(metal + "_bar") or needs.has(metal + "_ore")) and not done_here(str(LATER[metal]), game):
			return true
	return false


## Is a recipe waiting for a blueprint player i has not bought, or for something not yet done in this world?
func locked(i: int, key: String) -> bool:
	return not knows(i, key) or waits(key) != ""


## The table of weapon parts a part is in: [the place it takes, the weapon], or [] if it is not a part.
static func part_place(id: String) -> Array:
	for pair in [[SwingBuild.GRIPS, "grip", "sword"], [SwingBuild.BOW_GRIPS, "grip", "bow"], [SwingBuild.STRINGS, "string", "bow"],
			[SwingBuild.ARROWS, "arrows", "bow"], [SwingBuild.HAFTS, "haft", "hammer"], [SwingBuild.SHAFTS, "shaft", "staff"],
			[SwingBuild.BLADES, "blade", "sword"], [SwingBuild.LIMBS, "limbs", "bow"], [SwingBuild.HEADS, "head", "hammer"],
			[SwingBuild.STAFF_HEADS, "head", "staff"], [SwingBuild.CRYSTALS, "crystal", "staff"],
			# (The pommel-type parts the anvil makes since version 121: a knob, a plain weight, an end cap.)
			[SwingBuild.POMMELS, "pommel", "sword"], [SwingBuild.WEIGHTS, "counterweight", "hammer"], [SwingBuild.CAPS, "cap", "staff"]]:
		if (pair[0] as Dictionary).has(id):
			return [pair[1], pair[2]]
	return []


static func part_info(id: String) -> Dictionary:
	return SwingBuild.part_entry(id)


## A part's small picture (its icon: SwordArt.icon, version 121).
static func part_icon(id: String) -> Texture2D:
	if part_place(id).is_empty():
		return null
	return SwordArt.icon(id)


## What a recipe makes is called.
func name_of(key: String) -> String:
	var r := recipe(key)
	match str(r.get("gives", "")):
		"station":
			return _step_name(str(r["id"]))
		"field_anvil":
			return "Field Anvil"
		"part":
			return str(part_info(str(r["id"])).get("name", key))
		"pack":
			return str(Bag.PACKS[int(r["level"])]["name"])
		"satchel":
			return str(gear.SATCHELS[int(r["level"])]["name"]) if gear != null else "Hide Satchel"
		"tool":
			return "%s %s" % [str(r["make"]).capitalize(), str(r["id"])]
		"bars":
			return "Break down: %s" % Armour.name_of(str(r["id"])).to_lower()
	return Bag.name_of(str(r.get("id", key)))


## One line about what a recipe makes.
func text_of(key: String) -> String:
	var r := recipe(key)
	var id := str(r.get("id", ""))
	match str(r.get("gives", "")):
		"station":
			return "It keeps what it makes. %s" % str(Steps.row(id)["more"])
		"field_anvil":
			return "Anyone can change parts and runes at it. Setting it up again moves it."
		"part":
			var place := part_place(id)
			if r.has("metal"):
				return ("%s %s" % [SwingBuild.part_desc(id), _metal_words(id)]).strip_edges()
			return "A %s %s. %s Yours at the forge from now on." % [place[1], place[0], str(part_info(id).get("desc", ""))]
		"pack":
			var rows := int(Bag.PACKS[int(r["level"])]["rows"])
			return "A backpack: your inventory grows to %d slots." % (Bag.SLOTS + Bag.COLS * rows)
		"satchel":
			var size: Array = gear.SATCHELS[int(r["level"])]["size"] if gear != null else [3, 4]
			return "A bigger Accessory Satchel: %d by %d." % [int(size[0]), int(size[1])]
		"tool":
			return "Each blow is worth %s of a shoddy one's. It replaces your old %s." % [_times(float(tools.POWER.get(str(r["make"]), 1.0))) if tools != null else "more", id]
		"bars":
			var n := int(r["n"])
			var bar := Bag.name_of(str(r["bar"])).to_lower()
			if Armour.make_of(id) == "scrap":
				return "Gives %d %s%s." % [n, bar, "" if n == 1 else "s"]
			return "Half the bars back: %d %s%s." % [n, bar, "" if n == 1 else "s"]
	if Armour.has(id):
		return "%s Defence %d." % [Armour.text_of(id), Armour.defence_of(id)]
	return Bag.text_of(id)


## What a bow's or a staff's metal is: half its limbs' or head's and half its arrows' or crystal's since version 105. (How
## much harder a metal hits is in the card's numbers since version 166: part_stats.gd.)
static func _metal_words(id: String) -> String:
	if SwingBuild.LIMBS.has(id) or SwingBuild.STAFF_HEADS.has(id):
		return "Half the %s's metal, the %s the other half." % (["bow", "arrows"] if SwingBuild.LIMBS.has(id) else ["staff", "crystal"])
	return ""


static func _times(x: float) -> String:
	return ("%.2f" % x).rstrip("0").rstrip(".")


## Does player i have what a recipe makes already, so that making it would do nothing?
func has_it(i: int, key: String) -> bool:
	var r := recipe(key)
	var id := str(r.get("id", ""))
	match str(r.get("gives", "")):
		"part":
			if game == null or not ("owned" in game) or i >= (game.owned as Array).size():
				return false
			return not (game.owned[i] is Array) or id in game.owned[i]
		"pack":
			return tools != null and int(tools.bag_of(i).pack) >= int(r["level"])
		"satchel":
			return gear != null and int(gear.kits[i].satchel) >= int(r["level"])
		"boots":
			return gear != null and (str(gear.boots_of(i)) == id or tools != null and tools.bag_of(i).count(id) > 0)
		"tool":
			if tools == null:
				return false
			var now: String = tools.make_of(i, id)
			return now != "" and float(tools.POWER.get(now, 1.0)) >= float(tools.POWER.get(str(r["make"]), 1.0))
	return false


## Why player i cannot make it now ("" if they can), at the station that stands at `place` (-1: a plain one).
func why_not(i: int, key: String, mix: Array = [], place := -1) -> String:
	var r := recipe(key)
	if r.is_empty() or tools == null:
		return "That cannot be made here."
	if r.has("perk"):
		return _delver().why_no_anvil(i) if _delver() != null else "That cannot be made here."
	if (str(r["gives"]) == "station" or int(r.get("step", 1)) > 1) and not _beside(i, place) or str(r["gives"]) == "station" and Steps.after(id_at(place)) != str(r["id"]):
		return "That cannot be made here."
	if short_of(key, step_at(_place_kind(key), place)) != "":
		return "You need a better %s first." % str(NAMES[_place_kind(key)]).to_lower()
	if has_it(i, key):
		if str(r["gives"]) == "part" and not (game.owned[i] is Array):
			return "This character can use every part already."
		return "You have a better one already." if str(r["gives"]) == "tool" else "You have it already."
	if not knows(i, key):
		return str(BLUEPRINTS.get(str(r["learn"]), "Somebody has to teach you this first."))
	if waits(key) != "":
		return waits(key)
	var bag: Bag = tools.bag_of(i)
	var needs := needs_at(i, key, mix, place)
	if str(r["gives"]) == "bars" and bag.count(str(r["id"])) < 1:
		return "Not in your inventory. Take a worn one off first."
	for item in needs:
		var there := have(i, str(item))
		if there < int(needs[item]):
			if str(item) == "wood" and _station_of(key) == "smelter":
				return "It needs fuel: %d wood." % int(needs[item])      # (base building: the smelter burns wood)
			var what := Bag.name_of(str(item)).to_lower()
			return "You need %d %s." % [int(needs[item]), what + "s" if what.ends_with(" bar") and int(needs[item]) > 1 else what]
	if str(r["gives"]) in ["item", "bars"] or str(r["gives"]) == "boots" and not _on_feet(i, r, needs):
		# Room for it once what it takes has come out.
		var after := Bag.new()
		after.pack = bag.pack
		after.set_data(bag.data())
		for item in needs:
			after.take(str(item), mini(int(needs[item]), after.count(str(item))))
		var what := str(r["bar"]) if str(r["gives"]) == "bars" else brewed(str(r["id"]), mix)
		if after.room(what) < int(r.get("n", 1)):
			return "There is no room in your inventory."
	return ""


## Is the pair it is made out of the one on player i's feet? (Another pair there is left alone.)
func _on_feet(i: int, r: Dictionary, needs: Dictionary) -> bool:
	return str(r["gives"]) == "boots" and gear != null and needs.has(str(gear.boots_of(i)))


## Player i makes one: what it takes comes out of their inventory and what it makes is theirs. "" if it was made,
## otherwise why not (and nothing changes).
func make(i: int, key: String, place := -1) -> String:
	return _make(i, key, [], place)


## The same for a potion, with these two heathers in it. A toadstool's trace turns into another's as it brews.
func brew(i: int, key: String, mix: Array, place := -1) -> String:
	if not key in Traces.POTIONS or mix.size() != Traces.PLACES or mix.any(func(h): return not h is String or Traces.base(h) != Traces.HEATHER or not Traces.makes_sense(h)):
		return "That cannot be made here."
	return _make(i, key, mix, place)


func _make(i: int, key: String, mix: Array, place: int) -> String:
	var why := why_not(i, key, mix, place)
	if why != "":
		return why
	var r := recipe(key)
	if r.has("perk"):
		return _delver().set_up(i)
	var bag: Bag = tools.bag_of(i)
	var needs := needs_at(i, key, mix, place)
	var near := chests_by(i)
	var worn := _on_feet(i, r, needs)
	for item in needs:
		if not (worn and str(item) == str(gear.boots_of(i))):      # (the pair on your feet)
			Near.take(_loot(), near, bag, str(item), int(needs[item]))
	var id := str(r["id"])
	match str(r["gives"]):
		"item":
			id = brewed(id, mix.map(func(h): return Traces.touched(Traces.HEATHER, [Traces.surprise(Sim.chance())]) if Traces.key(h) == Traces.SURPRISE else h))
			bag.add(id, int(r.get("n", 1)))
			last_made[i] = id
		"boots":
			if worn:
				gear.kits[i].boots = id
			else:
				bag.add(id, 1)
		"part":
			(game.owned[i] as Array).append(id)
		"pack":
			bag.pack = maxi(int(bag.pack), int(r["level"]))
		"satchel":
			gear.kits[i].satchel = maxi(int(gear.kits[i].satchel), int(r["level"]))
			gear.settle(i)
			gear.refresh(i)
		"tool":
			tools.give_tool(i, id, str(r["make"]))
		"bars":
			bag.add(str(r["bar"]), int(r["n"]))
		"station":
			better(place, id)
	if _station_of(key) == "smelter" and int(needs_of(key).get("wood", 0)) > 0 and step_at("smelter", place) >= COAL_FROM and not needs.has("wood"):
		fires[place] = (int(COAL_LASTS) if needs.has(COAL) else int(fires.get(place, 0))) - 1
		if int(fires[place]) <= 0:
			fires.erase(place)
	if spot_of(_station_of(key)).get("kind", "") == "smelter":
		lit_until = clock + float(LIT)
	return ""


## The kind of station a recipe is made at (the workbench's pages are the workbench's).
static func _place_kind(key: String) -> String:
	var kind := _station_of(key)
	return "workbench" if kind == "build" else kind


## The station that stands at `place` becomes `id`, where it stands: its picture, what stops you, and what it makes.
func better(place: int, id: String) -> void:
	var homes = game.homes if game != null and "homes" in game else null
	var foot := Vector2.ZERO
	for s in spots:
		if place_of(s["tile"]) != place:
			continue
		var was: Dictionary = s["thing"]
		foot = s["foot"]
		map.things.erase(was)
		LandMap._take_out(map._things_by_chunk, LandMap.chunk_of(int(was["x"]), int(was["y"])), was)
		s["thing"] = was.duplicate()       # (a new one: a painting thread may be reading the old)
		s["thing"]["n"] = id
		s["step"] = Steps.step_of(id)
		map.stamp_thing(s["thing"])
		if bool(s.get("built", false)) and homes != null:
			homes.benches[place]["kind"] = id
			homes.benches[place]["thing"] = s["thing"]
		else:
			steps[Steps.kind_of(id)] = Steps.step_of(id)
		if homes != null:
			homes._station_changed(s["tile"], foot)
		elif land != null:
			land.things_changed(foot)
			land.changed(s["tile"])
	if foot == Vector2.ZERO and homes != null:
		homes.better(place, id)
	else:
		_stand_aside(foot, id)
		if land != null:
			Settle.down(land.sprite_of(_thing_at(place)), [foot * UNIT], tools)


func _thing_at(place: int) -> Dictionary:
	for s in spots:
		if place_of(s["tile"]) == place:
			return s["thing"]
	return {}


## Whoever stands where the better station is wider than the old one (the anvil's tub) is put just below it, so nobody
## is shut in. (Nothing built can be there: a station has three tiles to itself, and none reaches past them.)
func _stand_aside(foot: Vector2, id: String) -> void:
	var box: Rect2 = Solid.box_of(foot, Painter.things.get(id, {}))
	for p in players:
		if is_instance_valid(p) and box.grow(BODY).has_point(p.global_position):
			p.global_position.y = box.end.y + BODY


# --- What the world remembers -------------------------------------------------------------

## The ready-made stations' steps, and the coal still burning.
func world_data() -> Dictionary:
	var burning: Array = []
	for place in fires:
		var t := LandMap.tile(int(place))
		burning.append([t.x, t.y, int(fires[place])])
	return {"station_steps": {"steps": steps.duplicate(), "fires": burning}}


## `d`: what a save has of it. Fires whose smelter is gone (the land was laid out again) are out.
func set_world_data(d) -> void:
	fires = {}
	if d is Dictionary and d.get("fires") is Array:
		for r in d["fires"]:
			if r is Array and r.size() == 3 and int(r[2]) > 0 and step_at("smelter", LandMap.key(int(r[0]), int(r[1]))) >= COAL_FROM:
				fires[LandMap.key(int(r[0]), int(r[1]))] = int(r[2])


## What both computers must agree on.
func net_state() -> Array:
	return [steps, fires]


## The ready-made stations stand again at the step they had, before the land is painted. `d`: as `world_data` gave it.
static func restep(where: Array, d) -> Array:
	if not d is Dictionary or not d.get("steps") is Dictionary:
		return where
	for s in where:
		var step := int(d["steps"].get(str(s["kind"]), 1))
		if step > 1:
			s["thing"]["n"] = Steps.id_at(str(s["kind"]), step)
			s["step"] = Steps.step_of(str(s["thing"]["n"]))
	return where


static func _station_of(key: String) -> String:
	if key.begins_with(Steps.UP):
		return Steps.kind_of(key.trim_prefix(Steps.UP))
	if key.begins_with(BREAK) or made_recipes().has(key):
		return "anvil"
	for kind in RECIPES:
		for r in RECIPES[kind]:
			if str(r["key"]) == key:
				return kind
	return ""
