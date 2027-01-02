extends Node2D
## The basic tools of the Highlands: a pickaxe, an axe and a mallet on a tool belt.
##
## Darren, 22 November 2026: "put in basic tools". How they are used is his too (the Game Bible's "Using tools"):
## a separate WORK button uses the tool you have picked, and a CYCLE button steps through the pickaxe, the axe and
## the mallet ("would rather cycle tools to what u need rather than auto picking it"). The game never picks the
## tool for you. Your weapon stays your weapon: attack and it swings, and its swing path and spirit stay on screen.
## Tools sit on a belt that belongs to the character, they never break, and a better tool replaces the old one.
## What they win goes into the character's inventory (bag.gd).
##
##   pickaxe   digs rock (it becomes dug floor and gives stone), mines tin and copper out of it, breaks up boulders
##   axe       fells pines for wood, and leaves the stump
##   mallet    the Builder's Tool (base building): it takes down what was built (build.gd `tool_target`)
##
## Until there is a workbench to make them at, everyone starts with the basic three (Claude's choice).
##
## THE HOTBAR (version 70). Darren, 28 November 2026: "i want a hot bar to hold the tools and things like potions for
## healing etc." It takes the tool belt's place: HOTBAR slots for each player, the pickaxe, the axe and the mallet in
## the first three and things from the inventory in the other five (the healing potion so far: USABLE; since version
## 96 the weapon is in slot 1, the tools in 2 to 4 and four things after them: see below). C, the mouse
## wheel and Select pick the next slot with something in it to use; keys 1 to 8 pick a slot straight away; F or the
## left trigger uses the picked slot: a tool works, a potion is drunk. A slot holds a kind of thing, not the things
## themselves: what is used comes out of the inventory, and the number in the slot is how many the inventory holds, so
## nothing can be lost by the hotbar. Something goes onto it from the inventory screen (pack_screen.gd): keys 1 to 8
## on it put it in that slot, Y on a controller in the first free one. Darren also said: "we will also have the
## ability to make potions in the future from items in the game so make that a future note": brewing is NOT built;
## until it is, potions come from chests and Pip's shop. Claude's choices: the tools keep slots 1 to 3; a potion gives
## back POTION_HEAL of your health at once and another can be drunk POTION_WAIT seconds later; drinking works during
## a swing; at full health it is not drunk.
##
## THE WEAPON ON THE BAR (version 96). Darren, 1 December 2026, after playing version 92: "i want the weapon to be in a
## slot 1 on the bar and you equip the tools in hand like terraria". This overturns the work button of 22 November.
## Slot 1 of the bar is the weapon, slots 2 to 4 the pickaxe, the axe and the mallet, slots 5 to 8 things from the
## inventory (so four of those now, not five). What is picked is in your hand, and the ATTACK button uses it: the weapon
## swings, a tool works (held down, blow after blow), a potion is drunk. While a tool or a thing is picked the weapon is
## on the bar (player.gd `stowed`): not drawn, not swinging, its runes still recharging. Claude's choices: a rune's
## button with a tool in the hand puts the weapon back and the rune goes off; F and the left trigger are no longer the
## bar's (they are a use key and a dodge button again, as in the cave); on a controller the cross is the bar's (left
## and right step along it, up is the weapon, down the tool or thing held last: `last`), with Select still stepping on;
## keys 1 to 8 pick a slot (1 is the weapon); a new character, and one saved before version 96, has the weapon in hand.
##
## Rules for the code: everything that changes the game (which tool is picked, how worn a tile is, what breaks,
## what goes in a bag, the moment a landed blow holds the swing) is worked out in tick(), once a physics tick, from
## the players' buttons alone. Chips, sparks, cracks, bursts, the pine that leans and falls, and the pictures flying
## to you are only looks; they take their dice from `dice`, which nothing else uses. The drawn ones (cracks, bursts,
## the pines' shake and fall) are the Art builder's, in art/dig_fx/, and its README says how each is to be used.

const LandMap := preload("res://scripts/highlands/land_map.gd")
const Granite := preload("res://scripts/highlands/granite.gd")
const Painter := preload("res://scripts/highlands/land_painter.gd")
const Heard := preload("res://scripts/highlands/noise.gd")
const Bag := preload("res://scripts/highlands/bag.gd")
const ItemArt := preload("res://scripts/highlands/item_art.gd")
const BarWeapon := preload("res://scripts/weapon/bar_weapon.gd")
const Rarity := preload("res://scripts/highlands/rarity.gd")
const Art := preload("res://scripts/art.gd")
const Net := preload("res://scripts/net/net.gd")
const Sfx := preload("res://scripts/sfx.gd")
const SpriteOnce := preload("res://scripts/fx/sprite_once.gd")
const LandGrow := preload("res://scripts/highlands/land_grow.gd")
const Snow := preload("res://scripts/highlands/snow.gd")
const Hud := preload("res://scripts/ui/hud.gd")
const Plain := preload("res://scripts/ui/plain.gd")
const LandLight := preload("res://scripts/highlands/land_light.gd")
const BuildPieces := preload("res://scripts/highlands/build_pieces.gd")
const BuildLights := preload("res://scripts/highlands/build_lights.gd")
const Shovel := preload("res://scripts/highlands/shovel.gd")
const PutMove := preload("res://scripts/highlands/put_move.gd")
const FarmPlants := preload("res://scripts/highlands/farm_plants.gd")
const Traces := preload("res://scripts/highlands/traces.gd")
const FarmWork := preload("res://scripts/highlands/farm_work.gd")
const Ills := preload("res://scripts/forest/foes/ills.gd")
const Sounds := preload("res://scripts/sounds.gd")
const Rumble := preload("res://scripts/rumble.gd")
const NewOnBar := preload("res://scripts/highlands/new_on_bar.gd")
const WildPlants := preload("res://scripts/highlands/wild_plants.gd")

const UNIT := Art.PIXEL
const TILE := 16.0 * UNIT
const CHUNK := LandMap.CHUNK * TILE

const TOOLS := ["pickaxe", "axe", "mallet"]
const HOTBAR := 8
const WEAPON_SLOT := 0              # slot 1 of the bar is the weapon (version 96) ...
const FIRST_TOOL := 1               # ... slots 2 to 4 the tools ...
const FIRST_ITEM := 4               # ... and slots 5 to 8 things from the inventory
const BAR_FORM := 2                 # the bar's layout in a save ("bar"): 1 (or none) before version 96, the tools in slots 1 to 3
const FULL_AGAIN := 4.0             # seconds between two lines that say the inventory is full
const BY_HAND := ["stone"] + FarmPlants.SEEDS      # goes on the hotbar too, but only when somebody puts it there (version 172; the first seeds: `_seeds_on_bar`)
const USABLE := ["potion", "chest", "chest_oak"] + BuildPieces.ITEMS + ["swiftfoot", "ironhide", "mending", "night_eye", Shovel.ID, "poison_cure", FarmWork.HOE, FarmWork.CAN] + BY_HAND # what can go on the hotbar from the inventory (a chest to put down: version 97; base building's pieces)
static var POTION_HEAL := 0.4       # a share of your health
static var POTION_WAIT := 30.0      # seconds before another potion can be drunk (2 before 22 December; Darren: "used too much in the boss fight")
static var LAB_POTIONS := 0         # the lab's: everybody always carries at least this many potions
const SHODDY := "Shoddy"           # what the "basic" make is called
const NAMES := {"pickaxe": "Pickaxe", "axe": "Axe", "mallet": "Builder's Tool"}      # (the mallet is the Bible's Builder's Tool: base building)
## What one blow of a tool of each make is worth: the blows a thing takes (NEED) are basic blows. Darren, 25 November:
## "Think we make the stone easier to mine seeing as it's the starter biome also", "Then even easier when we upgrade
## tools to bronze". The anvil (stations.gd) makes tin and copper tools since version 86, bronze ones since 97. Their
## pictures are the Art builder's (art/tools/tools_metal.png: "hand_tin_pickaxe" and so on, beside the basic ones).
## Version 162: copper 2 (it was 1.75) and bronze 3 (it was 2), because a copper pickaxe was no quicker than a tin one on
## anything it digs, nor a bronze axe than a copper one. Darren, 25 December 2026, shown the times: "yeah that's good".
## The numbers are Claude's; all are in the lab. In quick blows (see THE SLOWER SWING, below):
##             basic  tin  copper  bronze
##   rock        2     2      1       1       (and a boulder)
##   ore         3     2      2       1
##   a pine      5     4      3       2
##   granite     -     -      -       2
## Iron (30 December 2026) is Hollowoak Forest's: the lab gives an axe of it there to cut the
## ancient roots with (scripts/forest/forest_finds.gd). Since 31 December the anvil makes both of it (its pictures: Claude's
## stand-ins, tools_iron.png and body/tools/*_iron_*.png), and steel's at the better one, once the woodcutter has shown how. LOOKS_LIKE is for a make with no pictures of its own.
static var POWER := {"basic": 1.0, "tin": 1.5, "copper": 2.0, "bronze": 3.0, "iron": 4.0, "steel": 5.0}
const LOOKS_LIKE := {}
## THE SLOWER SWING (version 141). Darren, 22 December 2026, asked "keep 0.42 s, or slow the swing down with fewer
## hits, so digging takes the same time?": "Same time". So a swing now goes at the approved moves' own pace and
## counts for as many of the old quick blows as it takes the time of; what a tile, an ore, a tree or a chest costs
## in seconds is what it was. The rule (Claude's, every number in the lab):
##   - `PACE` is the old swing (0.42 s). NEED and POWER still say how many of those quick blows a thing takes
##     (rock 2 with a basic pickaxe, a pine 5 with a basic axe), and with each blow's pause (`HIT_STOP`) how long.
##   - That time is shared between as few swings as come nearest `SWING` (0.8 s, the art's own): `plan(blows)`.
##     Rock that took 2 quick blows takes 1 swing of 0.89 s; ore that took 3 takes 2 of 0.655 s; a pine that took 5
##     takes 3 of 0.733 s. So the time for each thing is EXACTLY what it was, for every make of tool.
##   - What took one quick blow (rock with a copper pickaxe, a plant gathered) cannot take fewer: it keeps the
##     quick swing. The better tool swings faster there.
##   - A swing's blow is worth the quick blows its length stands for (`worth`), whatever it lands on.
##   - The blow lands `STRIKE` into a swing of `SWING` (0.45 of 0.8 s, the art's), and at the same share of a
##     shorter or longer one (`strike_at`); the frames keep their shares (`move_frame`).
static var SWING := 0.8             # seconds a swing aims to take: the approved moves' own length (the lab's)
static var STRIKE := 0.45           # how far into a swing of that length the blow lands (the lab's): the art's 450 ms
static var PACE := 0.42             # seconds one blow counted by NEED and POWER costs: the swing until version 141
const HIT_STOP := 0.05              # a blow that lands holds the tool there this long
const REACH := 46.0                 # how far from your middle a tool reaches (world units; a tile is 32)
const HAND_PIVOT := Vector2(0, -14) # the swing goes round this point of the body, as the sword's does
const HAND_RADIUS := 9.0
const STRUCK_AT := 0.3              # how far past your aim the tool has come round as the blow lands (radians)
const RAISED := -1.9                # where it is held before a blow, back over the shoulder
const WALK := 0.35                  # walking speed while a tool swings
## THE APPROVED MOVES (version 139; Darren, 19 December 2026: "all tools have no animation"; 22 December, of the art
## thread's page: "And yes that's great for the axe and pick do this every time we are needing it"). The art thread's
## sheets (art/body/tools/, copied as they are by tools/new_art/cut_tool_moves.py from its frozen hand-off): for the man
## and the woman, each tool of each make, 8 frames by 3 rows (seen from the south, east, north; west is east mirrored),
## each frame the whole picture: the body, both hands and the tool. While one plays, the player draws it in place of
## the body and nothing draws a tool or a fist beside it (player.gd `tool_look`, `_tool_frame`; `_draw_hand` here
## draws nothing). A body without such sheets would have the tool turned in the hand.
## The frames keep the swing's own clock (the art is drawn for a blow of 0.8 s with the hit 0.45 s in, which is what
## `SWING` and `STRIKE` are since version 141; a swing of another length, see THE SLOWER SWING above, follows the
## hand-off: "If the game's blow is shorter or longer than 800 ms, scale every frame's time by the same share so the
## hit stays 56% of the way through"):
## up to the blow the frames before the hit, each for its share of their own times; the hit's frame from the tick the
## blow lands (the chips, the sound, the tile's jolt and the tree's shake are on its first tick, as the hand-off
## asks), held through the blow's pause; then the frames after it over the rest. A swing that follows on at once
## (the button held) skips frame 0, the readying, as the hand-off says.
## LEGS THAT KEEP WALKING UNDER IT (Claude's, as the weapons' blows since version 126): you may creep along while a
## tool swings (digging a tunnel), and the approved frames stand on planted feet, so the body slid. While the body is
## really moving (not walking into the rock it digs) the player draws the frame without its legs (`<sheet>_up.png`,
## cut by tools/new_art/cut_tool_moves.py) on the walking legs of the weapons' stride (`MOVE_STRIDE`; player.gd
## `_tool_step`). Standing still shows the approved frame whole.
const MOVES := "body/tools/moves.json"
const MOVE_STRIDE := "body/tools/stride.json"
const CARRY := "body/tools/carry.json"
const MOVE_FACING := {"down": "south", "right": "east", "up": "north", "left": "west"}
const FORGET := 4.0                 # a part-dug tile is whole again after this long without a blow
## Looks only.
const JOLT := 0.1                   # how long a struck tile jolts
const FALL := 520.0                 # how fast chips fall (world units a second, each second)
const HOP := 0.16                   # what you win hops out of the tile ...
const LIE := 0.22                   # ... lies there a moment ...
const FLY := 0.34                   # ... and flies to you
const SWAY := [0.05, 0.06]          # a struck pine leans one way this long, then the other (the Art builder's times)
## How many blows of a basic tool it takes, by name (TILE_NAME names the tiles). Version 58, Darren's "easier to mine"
## above: rock 2 (was 3), tin and copper 3 (were 4), a boulder 2 (was 4); a pine stays at 5 (Claude's: Darren asked
## for more pines, not for quicker felling). All in the lab.
## Granite (granite.gd) is broken by a bronze pickaxe, whose blow counts as three, or a better one: two blows of it (Claude's).
static var NEED := {"rock": 2, "tin": 3, "copper": 3, "boulder": 2, "pine": 5, "granite": 4, "stump": 4, "oak": 12, "thin": 2, "iron": 4, "coal": 3}
const TILE_NAME := {LandMap.ROCK: "rock", LandMap.TIN: "tin", LandMap.COPPER: "copper"}
## What it gives: [item, how many]. One ore for each piece of vein since version 93 (it was two; Darren, 1 December
## 2026: "too mucn copper and tin come from veins, just one per mined part is fine").
const TILE_GIVES := {LandMap.ROCK: ["stone", 1], LandMap.TIN: ["tin_ore", 1], LandMap.COPPER: ["copper_ore", 1]}
const RUBBLE := ["stone", "granite"]      # left lying when there is no room for it: digging is always possible
const THING_GIVES := {"pine": ["wood", 3], "boulder": ["stone", 2], "stump": ["wood", 1], "oak": ["wood", 5], "thin": ["wood", 1]}
const THING_TOOL := {"pine": "axe", "boulder": "pickaxe", "stump": "axe", "oak": "axe", "thin": "axe"}
const TREES := ["pine", "oak", "thin"]      # what is felled (the forest's: scripts/forest/forest_trees.gd; a thin tree leaves no stump and is gone for good)
## GATHERING (version 84). Darren, 29 November 2026: "I want flowers to be gatherable too add that to gatherables note for
## potions later", with the heather bushes of his fix list of 24 November. The work button gathers a heather bush or a
## flower by hand, whichever tool is picked (when the tool has nothing of its own to work in reach), in one blow: it
## goes in the inventory, the plant leaves its cut stems in
## the ground (land_grow.gd _gathered), and it grows back once the world has been played REGROW seconds more. The
## flowers are the two tall clumps in each flower bed, one kind to each of the six pictures, and each kind is its own
## material (for potions, once there is brewing). Not the sage and scrub, the walk-through foliage or the specks in a
## bed. Claude's choices: any tool gathers; one of each a plant; REGROW a whole day and night; no Memory for it.
const FLOWERS := LandGrow.FLOWERS     # flower_0 .. flower_5
static var REGROW := 720.0          # seconds of play before a gathered plant grows back (one day and night is 720)
static var GATHER_EACH := 1         # how many one plant gives
## FELLED TREES GROW BACK (version 133). Darren, 18 December 2026: "allow trees to regrow after 3 night cycles but when
## player is off screen" (the test bot's overnight run found no tree left near the cave after an hour and a half). A
## felled pine or rowan stands again, as it stood, once the world has been played TREE_NIGHTS whole days and nights
## (LandLight.DAY_MINUTES each: 36 minutes) and nobody can see the spot: off the screen, and off a screen's width round
## every player (an online partner's screen is their own), by OUT_OF_SIGHT more. Its stump goes. Until then it waits,
## however long. Claude's choices: the wait is counted in played time from the felling (not by nights seen); a
## felled tree in a save from before this version starts its wait when the world is opened; a tree whose foot rock has
## slid over waits until it is dug out; boulders do not come back.
## STUMPS COME OUT (Darren, 28 and 30 December 2026: a stump left alone grows back; a couple more hits take it out for
## good). A few more blows of any axe (NEED "stump") and the stump is gone: that tree never stands there again, and the
## spot can be walked over and built on. The tree's wait is then LandMap.NEVER, so a world needs no new line in its save
## and an older one opens as it was. Claude's: how many blows, the one wood it gives, no Memory for it, and that whoever
## felled the tree must let the button go first, so that nobody digs a stump out by holding on a moment too long.
static var TREE_NIGHTS := 3.0       # whole days and nights before a felled tree may grow back
const OUT_OF_SIGHT := 3.0 * TILE    # world units past the edge of any screen
const TREE_REACH := Vector2(3.0, 7.0) * TILE    # how far a tree's picture can stand out from its foot: sideways, upwards
## BURIED ORE SEEN CLOSE UP (version 133). Darren, 18 December: "I'd like u to be able to see it if ur standing next to
## it like terraria but the perks acts like terraria's speluker potion". Ore with no open ground beside it is painted as
## rock (LandMap.hide_buried) until somebody stands within SEE_ORE tiles of it; then it shows for good (saved with the
## world). The Delver's Ore Sense shows all of it much further off (levels.gd ORE_SENSE_TILES). Claude's: 2.5 tiles,
## and that what was seen stays seen.
static var SEE_ORE := 2.5
var _ore_look := 0.0
## The petals that fly off each flower as it is gathered: steps of the art's flower ramps (kit.json's palette).
const FLOWER_COL := {"harebell": ["4a6aa8", "8aa8d8"], "yarrow": ["dcd6b0", "f6f0d4"], "thrift": ["b44a90", "e48ac0"], "tormentil": ["f0b030", "fcd858"],
	"scabious": ["2a3a6a", "4a6aa8"], "eyebright": ["a8ae98", "f6f0d4"]}
const STEM_COL := ["2c3a2a", "465a34", "3c5232"]
## And the small plants' (wild_plants.gd), from their painted pictures.
const WILD_COL := {"thistle": ["8a4a9c", "a868b8", "4c6440", "5e744c"], "toadstool": ["8a5434", "b87a4c", "d09a68", "e0b888"],
	"bog_cotton": ["c8c4b4", "e8e6da", "f4f2ea", "6c7844"], "bracken": ["4c6440", "5e744c", "8a5230", "a8683c"], "reeds": ["1e4430", "2e5c3c", "4a7a4a"]}

## Colours for the chips (the art's own ramps).
const ITEM_COL := {"stone": Color("8ba688"), "granite": Color("615e6c"), "wood": Color("b87644"), "tin_ore": Color("dcd6b0"), "copper_ore": Color("cf8a48")}
const INK := Color("#e8e4bc")
const DIM := Color("#8ba688")
const FAINT := Color("#5f8072")
const AMBER := Color("#ffc850")
const PLATE := Color("#19142a")
const SHADE := Color(0.098, 0.078, 0.165, 0.5)
const SIZE := Vector2(640, 360)
const MARGIN := 10.0
const SLOT := 20.0                 # a hotbar slot (version 70: 20, so the potion's flask fits; the belt's were 18)


## What one player carries and is doing with it. The belt, the tool that is picked, the inventory and the backpack
## that sets its size belong to the character and are in its save (hand_data(), set_hand_data()); the rest is this
## moment's.
class Hand:
	var slot := WEAPON_SLOT                                               # which slot of the bar is picked (0 to 7)
	var items: Array = ["", "", "", ""]                                   # slots 5 to 8: a kind of thing, or ""
	var last := FIRST_TOOL                                                # the last slot picked that is not the weapon's
	var drink_wait := 0.0                                                 # seconds until another potion
	## The picked tool: an index into TOOLS while a tool's slot is picked (else -1). Setting it picks that slot.
	var tool: int:
		get:
			return slot - FIRST_TOOL if slot >= FIRST_TOOL and slot < FIRST_ITEM else -1
		set(v):
			slot = v + FIRST_TOOL
	var belt := {"pickaxe": "basic", "axe": "basic", "mallet": "basic"}   # the make of each tool ("" = none)
	var bag := Bag.new()
	var swing := -1.0             # seconds into the swing (-1: no tool is swinging)
	var chained := false          # this swing followed on from one before (the button held): no readying frame
	var length := -1.0            # how long this swing is, seconds (version 141; -1 between swings: a blow struck
	                              # then, as the checks strike some, is one quick blow)
	var struck := false           # this swing's blow has landed
	var pause := 0.0              # the tool stays where it struck for a moment (a blow that lands has weight)
	var dir := Vector2.DOWN       # where this swing goes
	var target := {}              # what it will strike, or struck ({}: nothing)
	var just_felled := -1         # the tree this one felled with the button still held: its stump is left alone till they let go
	var picked_at := -9.0         # when the picked tool last changed (the belt lights up)
	var gained := {}              # item -> when some last went into the bag
	var places := {}              # a kind of thing that ran out -> which of the four slots it was in
	var kept_off := {}            # kinds taken off the hotbar by hand: they do not go back on by themselves
	var put := PutMove.new()      # the move of putting a thing down
	var shovel := Shovel.new()    # and of digging with the shovel
	var work := FarmWork.new()    # and the wee farm's: hoeing, watering
	var water := 0                # how many more tiles the watering can waters (farm.gd HOLDS)
	var fade := 1.0               # how much of the hotbar shows (less while an enemy in a fight is under it)
	var full_at := -9.0           # when the screen last said that the inventory is full
	var told_at := -9.0           # when a word was last put over their head ("Inventory full")


## Chips, dust and pick-ups: over everything on the land.
class Over extends Node2D:
	var owner_tools

	func _draw() -> void:
		owner_tools._draw_over(self)


var game                          # the Highlands scene
var map: LandMap
var land                          # land_view.gd
var farm = null                   # farm.gd, the wee farm (null where there is none)
var players: Array = []
var hands: Array = []             # a Hand per player
var wear := {}                    # what has taken blows: key -> {hits, at, need, tile or thing}
var guests: Array = []            # the tools of other biomes' ground (forest_tools.gd, put there by biomes.gd): there the same hands work by those rules (`_for`)
var extras: Array = []            # what else a tool can strike (folk.gd's cage, loot.gd's chests): [{box: Rect2 (world units), can: Callable() -> bool, strike: Callable(i, at), tool: only that tool (optional)}]
var clock := 0.0
var dice := RandomNumberGenerator.new()
var chips: Array = []             # [{at, vel, life, col, size, and `px` if its pixels are the new pictures'}] in world units
var news := NewOnBar.new()        # what has just come onto a bar by itself: it flies there, its slot lights up
var flies: Array = []             # [{from, spot, i, t, wait, item}] something won, on its way to player i
var jolts: Array = []             # [{tile, t, dir}] tiles that have just been struck
var over: Over
var layer: CanvasLayer
var panel: Control
var later: Array = []             # [{t, tile}] ground to paint again in a moment (a felled pine's shadow goes as it lands)
var sheet: Texture2D              # the tool pictures (art/tools/tools.png) ...
var boxes := {}                   # ... and where each one is on it: name -> {box: [x, y, w, h], pivot, strike, foot}
var metal_sheet: Texture2D        # the tin and copper tools (version 86: art/tools/tools_metal.png; their boxes say "metal")
var bronze_sheet: Texture2D       # the bronze ones (version 97: Claude's stand-ins, art/tools/tools_bronze.png; "bronze")
var iron_sheet: Texture2D         # the iron ones (stand-ins: art/tools/tools_iron.png; "iron") ...
var steel_sheet: Texture2D        # ... and the steel ones (stand-ins too: tools_steel.png; "steel")
var fx_sheet: Texture2D           # cracks, bursts, and the pines' shake and fall (art/dig_fx/dig_fx.png) ...
var fx_rules := {}                # ... what the Art builder says about them (the times, which crack after which blow) ...
var fx := {}                      # ... and where each one is: name -> {box, origin or foot, frames}
var _fx_tex := {}                 # name -> AtlasTexture
var fell_sheet: Texture2D         # the painted trees' shake and fall (version 138: art/highlands/painted/felling.png) ...
var fell := {}                    # ... and where each frame is: "<tree>_shake_r" -> {box, foot} (felling.json; "_note" the times)
var _fell_tex := {}               # name -> AtlasTexture


func _ready() -> void:
	z_index = -9                  # the target's corners: on the land, under everything that stands on it
	dice.seed = 20261122
	over = Over.new()
	over.owner_tools = self
	over.z_index = 40
	add_child(over)
	layer = CanvasLayer.new()
	layer.layer = 5
	add_child(layer)
	panel = Control.new()
	panel.size = SIZE
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(panel)
	panel.draw.connect(_draw_hud)
	sheet = Art.texture("tools/tools.png")
	boxes = Art.json("tools/tools.json").get("sprites", {}).duplicate(true)
	for name in Art.json("tools/lumps.json").get("sprites", {}):
		boxes.erase(name)          # (stone and ore have pictures of their own since version 142: item_art.gd finds them)
	metal_sheet = Art.texture("tools/tools_metal.png")
	var metal: Dictionary = Art.json("tools/tools_metal.json").get("sprites", {})
	for name in metal:
		var info: Dictionary = (metal[name] as Dictionary).duplicate(true)
		info["metal"] = true
		boxes[name] = info
	bronze_sheet = Art.texture("tools/tools_bronze.png")
	var bronze: Dictionary = Art.json("tools/tools_bronze.json").get("sprites", {})
	for name in bronze:
		var info: Dictionary = (bronze[name] as Dictionary).duplicate(true)
		info["bronze"] = true
		boxes[name] = info
	iron_sheet = Art.texture("tools/tools_iron.png")
	var iron: Dictionary = Art.json("tools/tools_iron.json").get("sprites", {})
	for name in iron:
		boxes[name] = (iron[name] as Dictionary).duplicate(true)
		boxes[name]["iron"] = true
	steel_sheet = Art.texture("tools/tools_steel.png")
	var steel: Dictionary = Art.json("tools/tools_steel.json").get("sprites", {})
	for name in steel:
		boxes[name] = (steel[name] as Dictionary).duplicate(true)
		boxes[name]["steel"] = true
	# (Version 142: in the painted look the same pictures in the painted rock's own colours, tools/new_art/recolour_dig.py.)
	fx_sheet = Art.texture("dig_fx/dig_fx_painted.png" if Painter.Painted.ON else "dig_fx/dig_fx.png")
	fx_rules = Art.json("dig_fx/dig_fx.json")
	fx = fx_rules.get("sprites", {})
	fell_sheet = Art.texture("highlands/painted/felling.png")
	fell = Art.json("highlands/painted/felling.json") if fell_sheet != null else {}
	for i in range(hands.size(), players.size()):
		_add_hand(i)


func _add_hand(i: int) -> void:
	hands.append(Hand.new())
	# While a tool swings, the player's own weapon layer draws it (so it gets the weapon's outline, and sits behind
	# or in front of the body as the weapon does).
	players[i].tool_draw = _draw_hand.bind(i)
	# A rune's button with a tool in the hand puts the weapon back (version 96).
	players[i].unstow = hold_weapon.bind(i)
	players[i].turns_it = func(b: int) -> bool: return b != 1 and (BuildPieces.kind_of(slot_of(i, hands[i].slot)) == "wall" or FarmPlants.is_seed(slot_of(i, hands[i].slot)))
	players[i].stowed = false


## The tool player i has in hand: "pickaxe", "axe" or "mallet" ("" while the weapon or a thing is picked).
func tool_of(i: int) -> String:
	var h: Hand = hands[i]
	return TOOLS[h.tool] if h.tool >= 0 else ""


## What is in slot k of player i's bar: "weapon" (slot 1, while there is one in the hands: none while it is taken off
## on the Character page), a tool's name, a kind of thing, or "".
func slot_of(i: int, k: int) -> String:
	var h: Hand = hands[i]
	if k == WEAPON_SLOT:
		return "weapon" if players[i].armed() else ""
	if k >= FIRST_TOOL and k < FIRST_ITEM:
		var tool: String = TOOLS[k - FIRST_TOOL]
		return tool if str(h.belt.get(tool, "")) != "" else ""
	var id := str(h.items[k - FIRST_ITEM]) if k >= FIRST_ITEM and k < HOTBAR else ""
	return id if id == "" or h.bag.count(id) > 0 else ""      # (none left: the slot is empty, `_tidy_bar`)


## WHAT HAS RUN OUT LEAVES THE BAR (version 172, Darren: "when your hotbar runs out of that resouce it should be removed not
## just say 0"). Its slot is remembered, so that when some comes in again it goes back where it was if that is free. If
## it was in your hand, the weapon comes back to it (the button still down from using the last one does not swing it).
func _tidy_bar(i: int) -> void:
	var h: Hand = hands[i]
	for n in h.items.size():
		var id := str(h.items[n])
		if id == "" or h.bag.count(id) > 0:
			continue
		h.items[n] = ""
		if FarmPlants.is_seed(id):
			h.items[n] = _seed_after(h, id, 1)      # (the last one is in the ground: the next kind there is takes its slot)
			if h.items[n] != "":
				if h.slot == FIRST_ITEM + n:
					players[i].need_release = true
				continue
		else:
			h.places[id] = n
		if h.last == FIRST_ITEM + n:
			h.last = FIRST_TOOL
		if h.slot == FIRST_ITEM + n:
			_choose(i, WEAPON_SLOT)
			players[i].need_release = true


## The kind of seed after (`way` 1) or before (-1) this one that this hand has and that is not on its bar ("": there is none).
func _seed_after(h: Hand, id: String, way: int) -> String:
	var all := FarmPlants.SEEDS
	for k in range(1, all.size()):
		var other: String = all[posmod(all.find(id) + way * k, all.size())]
		if h.bag.count(other) > 0 and not other in h.items:
			return other
	return ""


## ONE SLOT FOR ALL THE SEEDS (the wee farm, Claude's): whoever has a hoe has the first seeds they come by on their bar; what
## turns a wall (right mouse, R, RB) puts the next kind in the hand. No words: they are seen to fly there.
func _seeds_on_bar(i: int) -> void:
	var h: Hand = hands[i]
	if h.bag.count(FarmWork.HOE) < 1 or h.kept_off.has(FarmPlants.SEED) or h.items.any(FarmPlants.is_seed):
		return
	for id in FarmPlants.SEEDS:
		if h.bag.count(id) > 0:
			put_on(i, id, -1, false)
			return


func _turn_seed(i: int, way: int) -> void:
	var h: Hand = hands[i]
	var next := _seed_after(h, str(h.items[h.slot - FIRST_ITEM]), way)
	if next != "":
		h.items[h.slot - FIRST_ITEM] = next
		h.picked_at = clock
		Sounds.play(game, "ui_lift", "click", -10.0, 1.3)


## Where a thing that comes into the inventory goes on the bar by itself: the slot it had, else the first free one (-1).
func _place_for(h: Hand, id: String) -> int:
	var k := int(h.places.get(id, -1))
	return FIRST_ITEM + k if k >= 0 and k < h.items.size() and str(h.items[k]) == "" else -1


## Can slot k be used right now (the weapon, a tool on the belt, or something there is some of)?
func _has(i: int, k: int) -> bool:
	var id := slot_of(i, k)
	if id == "" or k < FIRST_ITEM:
		return id != ""
	return (hands[i] as Hand).bag.count(id) > 0


## Is player i's weapon in their hand (slot 1 picked)?
func weapon_in_hand(i: int) -> bool:
	return (hands[i] as Hand).slot == WEAPON_SLOT


## Can it go on the bar? (A potion whatever is mixed in it: traces.gd.)
static func usable(id: String) -> bool:
	return Traces.base(id) in USABLE


## Puts a kind of thing from the inventory onto slot k (4 to 7) of player i's bar, or the first free one (k = -1).
## Whatever was there comes off (it stays in the inventory: the hotbar never holds the things themselves), and the
## same kind elsewhere on the hotbar moves here. The slot it went to, or -1 if it cannot go on.
func put_on(i: int, id: String, k := -1, light := true) -> int:
	var h: Hand = hands[i]
	if not usable(id):
		return -1
	if k < 0:
		k = FIRST_ITEM + h.items.find(id)
		if k < FIRST_ITEM:
			var free := h.items.find("")
			if free < 0:
				return -1
			k = FIRST_ITEM + free
	if k < FIRST_ITEM or k >= HOTBAR:
		return -1
	for n in h.items.size():
		if str(h.items[n]) == id:
			h.items[n] = ""
	h.items[k - FIRST_ITEM] = id
	h.kept_off.erase(id if not FarmPlants.is_seed(id) else FarmPlants.SEED)
	if light:
		h.picked_at = clock
	return k


## A kind of seed straight into player i's hand (picked in the seed bag, version 182): it takes the bar's one seed slot, whatever
## seed was there, or else the first free slot. The slot, or -1: the bar is full.
func seed_in_hand(i: int, id: String) -> int:
	var h: Hand = hands[i]
	var n := h.items.find(id)
	if n < 0:
		n = h.items.find_custom(func(had): return FarmPlants.is_seed(str(had)))
	if n < 0:
		n = h.items.find("")
	if n < 0 or h.bag.count(id) < 1:
		return -1
	put_on(i, id, FIRST_ITEM + n)
	if h.slot != FIRST_ITEM + n:
		_choose(i, FIRST_ITEM + n)
	return FIRST_ITEM + n


## Takes a kind of thing off player i's hotbar (it stays in the inventory). False if it was not on it.
func take_off(i: int, id: String) -> bool:
	var h: Hand = hands[i]
	var n := h.items.find(id)
	if n < 0:
		return false
	h.items[n] = ""
	h.kept_off[id if not FarmPlants.is_seed(id) else FarmPlants.SEED] = true
	return true


## Which slot of the bar a kind of thing is in for player i (4 to 7), or -1.
func hotbar_slot(i: int, id: String) -> int:
	var n: int = (hands[i] as Hand).items.find(id)
	return FIRST_ITEM + n if n >= 0 else -1


func bag_of(i: int) -> Bag:
	return (hands[i] as Hand).bag


## What player i carries that belongs to their character, as plain values for the character save: the belt, the
## slot of the bar that is picked (under "tool", as when only tools were picked), the bar's things, how the bar is laid
## out ("bar"), the inventory (under "bag", as the materials bag it grew out of was) and the backpack.
func hand_data(i: int) -> Dictionary:
	var h: Hand = hands[i]
	var d := {"belt": h.belt.duplicate(), "tool": h.slot, "hotbar": h.items.duplicate(), "places": h.places.duplicate(), "bar": BAR_FORM, "bag": h.bag.data(), "pack": h.bag.pack, "held": h.bag.held(), "water": h.water}
	if h.bag.seed_bag:
		d["seed_bag"] = h.bag.seed_data()      # (Pip's seed bag, version 182: no such word, no such bag)
	return d


## And back. A make of tool this game does not have becomes the basic one; whatever is missing stays as it was. A save
## of before version 96 (no "bar") had the tools in slots 1 to 3 and five things after them: its things keep their
## order in the four slots there are now (a fifth, if there was one, goes in a free slot or stays in the inventory),
## and the character has the weapon in hand.
func set_hand_data(i: int, d: Dictionary) -> void:
	var h: Hand = hands[i]
	var belt = d.get("belt")
	if belt is Dictionary:
		for name in TOOLS:
			if belt.get(name) is String:
				h.belt[name] = str(belt[name]) if (belt[name] == "" or POWER.has(belt[name])) else "basic"
	var old := not (d.get("bar") is int or d.get("bar") is float) or int(d["bar"]) < BAR_FORM
	var hot = d.get("hotbar")
	if hot is Array:
		for n in h.items.size():
			h.items[n] = ""
		var spare: Array = []
		for n in hot.size():
			var id := Bag.now(str(hot[n]))      # (an older name: version 172)
			if not usable(id) or id in h.items:
				id = ""
			if n < h.items.size():
				h.items[n] = id
			elif id != "":
				spare.append(id)
		for id in spare:
			var free := h.items.find("")
			if free >= 0 and not id in h.items:
				h.items[free] = id
	var places = d.get("places")
	h.places = {}
	for id in places if places is Dictionary else {}:
		if usable(Bag.now(str(id))) and (places[id] is int or places[id] is float):
			h.places[Bag.now(str(id))] = int(places[id])
	if old:
		h.slot = WEAPON_SLOT
	elif d.get("tool") is int or d.get("tool") is float:
		h.slot = clampi(int(d["tool"]), 0, HOTBAR - 1)
	if h.tool >= 0 and str(h.belt.get(TOOLS[h.tool], "")) == "":
		h.slot = WEAPON_SLOT
	h.last = h.slot if h.slot != WEAPON_SLOT else FIRST_TOOL
	if i < players.size() and is_instance_valid(players[i]):
		players[i].stowed = h.slot != WEAPON_SLOT
	h.water = clampi(int(d["water"]), 0, 999) if d.get("water") is int or d.get("water") is float else 0
	if d.get("pack") is int or d.get("pack") is float:
		h.bag.pack = clampi(int(d["pack"]), 0, Bag.PACKS.size() - 1)
	if d.has("bag"):
		h.bag.set_data(d["bag"])
		h.bag.set_held(d.get("held"))
		h.bag.set_seed_data(d.get("seed_bag"))


# --- The rules: once a tick --------------------------------------------------------------

func tick(delta: float, busy: bool) -> void:
	_ore_look -= delta
	if _ore_look <= 0.0 and map != null and land != null:
		_ore_look = 0.25
		look_for_ore()
	clock += delta
	for i in players.size():
		var p = players[i]
		var h: Hand = hands[i]
		Sfx.at = p.global_position      # (heard from where they are: sfx.gd)
		_tidy_bar(i)
		if busy or p.frozen or p.is_down or p.hands_full:
			_stop(p, h)
			p.stowed = h.slot != WEAPON_SLOT
			continue
		var inp = p.input
		h.drink_wait = maxf(h.drink_wait - delta, 0.0)
		if int(LAB_POTIONS) > 0 and h.bag.count("potion") < int(LAB_POTIONS):
			h.bag.add("potion", int(LAB_POTIONS) - h.bag.count("potion"))
		# Something for the hotbar that comes into the inventory goes on by itself, in the first free slot (unless it
		# was taken off by hand).
		for id in USABLE + h.bag.mixes().filter(usable):      # (a potion of another mix is another thing)
			if (not id in BY_HAND or h.places.has(id)) and not h.kept_off.has(id) and h.bag.count(id) > 0 and not id in h.items:
				if put_on(i, id, _place_for(h, id), false) >= 0 and clock > 1.0:
					news.add(i, id, clock)
		_seeds_on_bar(i)
		# Along the bar: the next or the one before (C, the wheel, Select, the cross's left and right), the weapon (the
		# cross's up), what was held last (its down), or a slot by its key.
		if inp.tool_next_pressed:
			_pick(i, 1)
		if inp.tool_prev_pressed:
			_pick(i, -1)
		if inp.weapon_pressed and h.slot != WEAPON_SLOT:
			_choose(i, WEAPON_SLOT)
		if inp.back_pressed and h.slot != h.last:
			_choose(i, h.last)
		if inp.slot_pick >= 0 and inp.slot_pick < HOTBAR and inp.slot_pick != h.slot:
			_choose(i, inp.slot_pick)
		p.stowed = h.slot != WEAPON_SLOT
		# The weapon in the hand: the player swings it (player.gd); nothing here.
		if h.slot == WEAPON_SLOT:
			_stop(p, h)
			continue
		# A thing of the bar's own in the hand: the attack button uses it, once a press.
		if h.slot >= FIRST_ITEM:
			_stop(p, h)
			_item_button(i, p, h, inp)
			continue
		# A tool in the hand: the attack button works it, blow after blow while it is held. Not through a dodge or a
		# rune (a rune's button brings the weapon back), nor before the click that closed a menu has come up.
		var free: bool = _has(i, h.slot) and p.current_step < 0 and p.dodge_timer <= 0.0 and p.hold_button < 0 and not p._drawing_rune() \
			and p.leap_landing.is_empty()
		if not free:
			_stop(p, h)
			continue
		var work: bool = inp.attack_held and not p.need_release
		if not inp.attack_held and h.swing < 0.0:
			h.just_felled = -1      # (not in the swing still going on when the button comes up: it would strike the stump)
		if h.swing < 0.0 and work:
			_for(p, p.aim_dir)._begin(p, h)
		if h.swing < 0.0:
			continue
		if h.pause > 0.0:
			h.pause -= delta
			p.tool_look = _move_look(p, h)
			continue
		h.swing += delta * (1.0 + _brewed(i, "coltsfoot") if TOOLS[h.tool] == "pickaxe" else 1.0)
		if not h.struck and h.swing >= strike_at(h.length):
			h.struck = true
			_for(p, h.dir)._strike(i)
			if h.pause >= HIT_STOP:      # (it bit: a miss, or a plant picked, is not felt)
				Rumble.feel(p, "tool")
		if h.swing >= swing_of(h):
			if work:
				_for(p, p.aim_dir)._begin(p, h)      # held down: the next swing follows at once, where you aim now
			else:
				_stop(p, h)
	Sfx.at = Vector2.INF
	for i in players.size():
		players[i].tool_look = _move_look(players[i], hands[i])
		hands[i].put.tick(players[i], delta)          # (bending to put a thing down)
		hands[i].shovel.tick(self, i, delta)
		hands[i].work.tick(self, i, delta)
	_forget()
	for g in guests:
		g.tick(delta, busy)


## What has not been struck for a while is whole again.
func _forget() -> void:
	for key in wear.keys():
		if clock - float(wear[key]["at"]) > FORGET:
			wear.erase(key)


## Whose rules a tool of player p goes by, swung this way: another biome's, where what it reaches for lies on that one's ground.
func _for(p, dir: Vector2) -> Node:
	var at := Vector2i(((p.global_position + dir * REACH * 0.5) / TILE).floor())
	for g in guests:
		if g.map.owns(at.x, at.y):
			return g
	return self


## Is player i's tool at work here, and not on another's ground?
func _mine(i: int) -> bool:
	return guests.is_empty() or _for(players[i], hands[i].dir) == self


## The attack button with one of the bar's things in the hand. The farm's things and the shovel are worked while it is held.
func _item_button(i: int, p, h: Hand, inp) -> void:
	var held := slot_of(i, h.slot)
	if FarmWork.takes(held):
		if FarmPlants.is_seed(held) and not p.need_release and (inp.ability_pressed[0] or inp.ability_pressed[2]):
			_turn_seed(i, 1)
		elif inp.attack_held:
			h.work.button(self, i, held, inp.attack_pressed)
	elif held == Shovel.ID:
		if inp.attack_held and not p.need_release and p.current_step < 0 and p.dodge_timer <= 0.0 and h.put.t < 0.0:
			h.shovel.start(p, p.aim_dir)
	elif inp.attack_pressed and not p.need_release:
		use(i)


func _begin(p, h: Hand) -> void:
	h.chained = h.swing >= 0.0
	h.swing = 0.0
	h.struck = false
	h.dir = p.aim_dir.normalized() if p.aim_dir.length() > 0.1 else p.face_dir
	h.target = find(p, h, h.dir)
	h.length = length_for(h, h.target)
	_dig_soon(p, h)
	_stand_off(p, h, h.target)
	p.tool_dir = h.dir
	p.tool_move = WALK
	p.tool_look = _move_look(p, h)


func _stop(p, h: Hand) -> void:
	h.swing = -1.0
	h.chained = false
	h.length = -1.0
	h.pause = 0.0
	h.target = {}
	p.tool_dir = Vector2.ZERO
	p.tool_move = 1.0
	p.work_gap = 0.0
	p.tool_look = {}


## Room to swing (version 166; player.gd `_kept_from_work`): tells the player what this swing is at and how far from it
## to stand, so that the tool's end comes down on it and the body is not in it. Rock is a tile, the next one along the
## swing once this one is broken; a tree or a boulder is what stops you at its foot, with STAND_THING more, because it is
## drawn wider than that.
static var STAND_SIDE := 20.0
static var STAND_DOWN := 14.0
static var STAND_UP := 8.0
static var STAND_THING := 8.0


func _stand_off(p, h: Hand, t: Dictionary) -> void:
	var more := 0.0
	var box := Rect2()
	if t.has("thing"):
		more = STAND_THING
		box = thing_foot(t["thing"])
	elif t.has("extra"):
		box = t["extra"]["box"]
	elif TOOLS[h.tool] == "pickaxe" and not t.has("plant"):
		box = _rock_ahead(p.global_position, h.dir)
	elif TOOLS[h.tool] == "axe" and not t.has("plant"):
		more = STAND_THING
		box = _stump_ahead(p.global_position, h.dir)
	p.work_box = box
	var upright: float = STAND_DOWN if h.dir.y > 0.0 else STAND_UP
	p.work_gap = lerpf(upright, STAND_SIDE, h.dir.x * h.dir.x) + more if box.has_area() else 0.0


## The first tile of rock along `dir`, up to one tile past the tool's reach (no size: none).
func _rock_ahead(from: Vector2, dir: Vector2) -> Rect2:
	var d := 8.0
	while d <= REACH + TILE:
		var t := Vector2i(((from + dir * d) / TILE).floor())
		if map.is_rock(t.x, t.y):
			return Rect2(Vector2(t) * TILE, Vector2(TILE, TILE))
		d += 4.0
	return Rect2()


## When the blow lands in a swing of this length (none given: one of `SWING`): `STRIKE` into a swing of `SWING`,
## the same share of any other, kept inside the swing whatever the lab sets.
static func strike_at(length := -1.0) -> float:
	var whole := SWING if length <= 0.0 else length
	return clampf(STRIKE * whole / maxf(SWING, 0.01), 0.02, maxf(whole - 0.02, 0.02))


## How a thing that took so many quick blows is worked now: [the swings it takes, how long each is, seconds]. The
## time is the same: the blows' own (`PACE` and the pause where each lands), shared between as few swings as come
## nearest `SWING`. One quick blow stays one quick blow.
static func plan(blows: int) -> Array:
	var whole := float(maxi(blows, 1)) * (PACE + HIT_STOP)
	var n := maxi(roundi(whole / (maxf(SWING, PACE) + HIT_STOP)), 1)
	return [n, whole / float(n) - HIT_STOP]


## How many quick blows the blow of a swing this long is worth (between swings: one).
static func worth(length: float) -> float:
	return 1.0 if length <= 0.0 else (length + HIT_STOP) / (PACE + HIT_STOP)


## How long the swing in this hand is.
static func swing_of(h: Hand) -> float:
	return h.length if h.length > 0.0 else PACE


## How many quick blows of the tool in this hand a fresh thing takes (0: nothing a blow wears down: the air, rock
## too hard to dig).
func blows_for(h: Hand, t: Dictionary) -> int:
	if t.is_empty() or h.tool < 0 or t.get("fixed", false):
		return 0
	if t.has("plant"):
		return 1
	if t.has("extra"):
		return maxi(int((t["extra"]["blows"] as Callable).call()), 1) if (t["extra"] as Dictionary).has("blows") else 1
	if TOOLS[h.tool] == "mallet":
		return 0
	var power := maxf(float(POWER.get(str(h.belt.get(TOOLS[h.tool], "")), 1.0)), 0.01)
	return maxi(ceili(need_of(t) / power - 0.001), 1)


## How long a swing at this is: `SWING` at nothing, else its plan's.
func length_for(h: Hand, t: Dictionary) -> float:
	var blows := blows_for(h, t)
	return SWING if blows <= 0 else float(plan(blows)[1])


## The approved moves' book (art/body/tools/moves.json; {} when it is not there).
static func moves() -> Dictionary:
	return Art.json(MOVES)


## Which of the approved move's frames shows `swing` seconds into a swing of this length (none given: `SWING`;
## `chained`: it followed on from one before). Before the blow the frames before the hit share the time up to it by
## their own times; from the blow on, the hit's frame and those after it share the rest the same way.
static func move_frame(swing: float, chained: bool, length := -1.0) -> int:
	var book := moves()
	var ms: Array = book.get("ms", [])
	var hit := int(book.get("hit", 5))
	if hit < 1 or ms.size() <= hit:
		return 0
	var whole := SWING if length <= 0.0 else length
	var at := strike_at(whole)
	var first := 1 if chained and hit > 1 else 0
	var last := hit - 1
	var share := clampf(swing / at, 0.0, 1.0)
	if swing >= at:
		first = hit
		last = ms.size() - 1
		share = clampf((swing - at) / maxf(whole - at, 0.001), 0.0, 1.0)
	var total := 0.0
	for k in range(first, last + 1):
		total += float(ms[k])
	var t := share * total
	for k in range(first, last + 1):
		t -= float(ms[k])
		if t < 0.0:
			return k
	return last


## The approved move's sheet for this body, tool and make: its name under art/ without ".png", or "" (a body
## without the sheets). A make without its own sheet takes the basic one's (the mallet has only the basic).
static func move_sheet(who: String, tool: String, make: String) -> String:
	if not who in moves().get("bodies", []):
		return ""
	for m in [look_of(make), "basic"]:
		var name := "body/tools/%s_%s_%s" % [who, m, tool]
		if Art.texture(name + ".png") != null:
			return name
	return ""


## The make whose pictures a tool of this make is drawn with.
static func look_of(make: String) -> String:
	return str(LOOKS_LIKE.get(make, make))


## What player i carries in their hand now, as `_carried` says it.
func in_hand(i: int) -> Array:
	return _carried(hands[i])


## What is carried in this hand: [the tool, its make], or [] (the weapon's slot, a thing that is used, an empty one).
func _carried(h: Hand) -> Array:
	if h.tool >= 0:
		var make := str(h.belt.get(TOOLS[h.tool], ""))
		return [TOOLS[h.tool], make] if make != "" else []
	var k := h.slot - FIRST_ITEM
	var id := str(h.items[k]) if k >= 0 and k < h.items.size() else ""
	if id == "" or h.bag.count(id) <= 0:
		return []
	return [Shovel.ID, "basic"] if id == Shovel.ID else FarmWork.carried(id) if FarmWork.takes(id) else BuildLights.carried(id)


## A TOOL CARRIED, NOT SWUNG (version 172, Darren of the raised one with a loose hand: art/body/tools/carry.json, the art
## thread's, a stand-in): low at the side, standing (rows 0 to 2) and on the walk's own steps (3 to 5), whole bodies.
## {} for a character without the pictures (the move's first frame then, as before).
func carry_look(p, tool: String, make: String) -> Dictionary:
	var book: Dictionary = Art.json(CARRY)
	if book.is_empty() or not str(p.character) in moves().get("bodies", []):
		return {}
	for m in [make, look_of(make), "basic"] if make != "" else [""]:
		if m != "" and not "%s_%s" % [m, tool] in book["tools"]:
			continue
		var tex: Texture2D = p.dressed("body/tools/%s_%s_%s_carry.png" % [str(p.character), m, tool] if m != "" else BuildLights.sheet(str(p.character), tool))      # (no make: a torch, a lantern)
		return {"tex": tex, "fire": BuildLights.fire(str(p.character), tool) if m == "" else null, "col": 0, "rest": true, "carry": float(book["stand_ms"]) / 1000.0, "cell": Vector2(book["cell"][0], book["cell"][1]),
			"feet": Vector2(book["feet"][0], book["feet"][1])} if tex != null else {}
	return {}


## The sheets of the tools on player i's belt, with the legless ones (highlands.gd `ahead_all`).
func belt_sheets(i: int) -> Array:
	var who := str(players[i].character)
	var out: Array = []
	for tool in TOOLS:
		var make := str(hands[i].belt.get(tool, ""))
		for m in [look_of(make), "basic"] if make != "" and who in moves().get("bodies", []) else []:
			var name := "body/tools/%s_%s_%s" % [who, m, tool]
			if FileAccess.file_exists(Art.ART_DIR + name + ".png"):
				out.append(name + ".png")
				out.append(name + "_up.png")
				if FileAccess.file_exists(Art.ART_DIR + name + "_carry.png"):
					out.append(name + "_carry.png")
				break
	for id in [BuildLights.TORCH, BuildLights.LANTERN] if who in moves().get("bodies", []) and hands[i].bag.count(BuildLights.WOOD) + hands[i].bag.count(BuildLights.LANTERN) + hands[i].bag.count(BuildLights.TORCH) > 0 else []:
		out.append(BuildLights.sheet(who, BuildLights.carried(id)[0]))
		out.append("body/tools/%s_%s_light.png" % [who, BuildLights.carried(id)[0]])
	for id in [FarmWork.HOE, FarmWork.CAN]:
		if who in moves().get("bodies", []) and hands[i].bag.count(id) > 0:
			out.append_array(["body/tools/%s_%s.png" % [who, id], "body/tools/%s_%s_carry.png" % [who, id]])
	return out


## The approved move's picture for a player's swing now, told to the player each tick (`tool_look`): {tex, col, cell,
## feet, rest}, or {} (no tool in hand, a character without the sheets, or a tool with none). `rest` (version 142): it is
## only held, so the move's first frame, "ready". With the legless sheet and the
## walking legs there, also {up, legs, stride} (the stride book's entry for this body).
func _move_look(p, h: Hand) -> Dictionary:
	var held := _carried(h)
	if h.swing < 0.0 and not held.is_empty():
		var carry := carry_look(p, held[0], held[1])
		if not carry.is_empty():
			return carry
	if h.tool < 0 or (h.swing < 0.0 and str(h.belt.get(TOOLS[h.tool], "")) == ""):
		return {}
	var book := moves()
	var who := str(p.character)
	var tool: String = TOOLS[h.tool]
	var name := move_sheet(who, tool, str(h.belt.get(tool, "basic")))
	var cell: Array = book.get("cell", [])
	var feet: Array = book.get("feet", [])
	if name == "" or cell.size() != 2 or feet.size() != 2:
		return {}
	var out := {"tex": p.dressed(name + ".png"), "col": move_frame(h.swing, h.chained, swing_of(h)) if h.swing >= 0.0 else 0, "rest": h.swing < 0.0, "cell": Vector2(float(cell[0]), float(cell[1])),
		"feet": Vector2(float(feet[0]), float(feet[1]))}
	var s: Dictionary = Art.json(MOVE_STRIDE).get("bodies", {}).get(who, {})
	var up: Texture2D = p.dressed(name + "_up.png")
	var legs: Texture2D = p.dressed(str(s.get("legs", {}).get("file", ""))) if not s.is_empty() else null
	if up != null and legs != null:
		out["up"] = up
		out["legs"] = legs
		out["stride"] = s
	return out


## The next slot along the bar with something in it (step 1), or the one before (-1).
func _pick(i: int, step: int) -> void:
	var h: Hand = hands[i]
	var k := h.slot
	for n in HOTBAR:
		k = posmod(k + step, HOTBAR)
		if _has(i, k):
			break
	_choose(i, k)


## Slot k in player i's hand, whatever is in it (a key from 1 to 8 picks an empty one too).
func _choose(i: int, k: int) -> void:
	var h: Hand = hands[i]
	if h.slot != k:
		_stop(players[i], h)
	h.slot = k
	if k != WEAPON_SLOT:
		h.last = k
	h.picked_at = clock
	h.target = {}
	players[i].stowed = k != WEAPON_SLOT
	Sounds.play(game, "weapon_swap", "click", -10.0, 1.3)


## The weapon back in player i's hand (a rune's button with a tool in it, the test kit's swap button).
func hold_weapon(i: int) -> void:
	if i >= 0 and i < hands.size() and (hands[i] as Hand).slot != WEAPON_SLOT:
		_choose(i, WEAPON_SLOT)


## Player i's tool of this kind in their hand ("pickaxe", "axe", "mallet"). False if it is not on their belt.
func hold_tool(i: int, tool: String) -> bool:
	var n := TOOLS.find(tool)
	if n < 0 or i < 0 or i >= hands.size() or slot_of(i, FIRST_TOOL + n) == "":
		return false
	if (hands[i] as Hand).slot != FIRST_TOOL + n:
		_choose(i, FIRST_TOOL + n)
	return true


## What a plant in a potion gives player i of what it does (brews.gd; 0 without).
func _brewed(i: int, plant: String) -> float:
	return game.brews.much(i, plant) if game != null and "brews" in game and game.brews != null else 0.0


## Player i uses the thing of the bar's own in their hand (a potion is drunk). True if it was used.
func use(i: int) -> bool:
	var p = players[i]
	var h: Hand = hands[i]
	var id := slot_of(i, h.slot)
	if id == "" or h.slot < FIRST_ITEM:
		return false
	if h.bag.count(id) <= 0:
		_tell(p, h, "None left", id == "potion")         # (the words over your head hold about 17 letters: version 100)
		Sounds.play(game, "ui_no", "click", -10.0, 0.6)
		return false
	match id:
		"potion":
			if h.drink_wait > 0.0:
				_tell(p, h, "Ready in %d s" % ceili(h.drink_wait), true)
				return false
			if p.hp >= p.max_hp:
				_tell(p, h, "At full health", true)
				return false
			h.bag.take(id, 1)
			h.drink_wait = POTION_WAIT
			var heal: float = p.max_hp * clampf(POTION_HEAL + _brewed(i, "yarrow"), 0.0, 1.0)
			heal = minf(heal, p.max_hp - p.hp)
			p.hp += heal
			p._label("+%d" % roundi(heal), Color("#7fe0c0"))
			Sfx.play(game, "pickup", -8.0, 1.6)
			h.gained[id] = clock
			return true
		"poison_cure":
			# The herbalist's (scripts/forest/herbalist.gd): poison is Hollowoak Forest's (foes/ills.gd).
			var why: String = Ills.of(p).cure()
			if why != "":
				_tell(p, h, why, true)
				return false
			h.bag.take(id, 1)
			Sounds.say(p, "drink")
			h.gained[id] = clock
			return true
		"chest", "chest_oak":
			# Put down in front of you, at the base (version 97: loot.gd's storage).
			var why: String = game.loot.put_down(i, id) if game != null and "loot" in game and game.loot != null else "Nowhere to put it"
			if why != "":
				_tell(p, h, why)
				Sounds.play(game, "ui_no", "click", -10.0, 0.6)
				return false
			h.bag.take(id, 1)
			h.gained[id] = clock
			h.put.start(p, p.face_dir)
			return true
		_:
			if game != null and "brews" in game and game.brews != null and game.brews.drinks(id):
				return game.brews.drink(i, id)       # (a brewed potion: brews.gd)
			# One of base building's pieces: built on the tile you aim at (build.gd).
			if not BuildPieces.has(id) or game == null or not ("homes" in game) or game.homes == null:
				return false
			if BuildLights.is_light(id) and BuildLights.for_fuse(game, i):
				return false
			var why: String = game.homes.place(i, id)
			if why != "":
				_tell(p, h, why)
				Sounds.play(game, "ui_no", "click", -10.0, 0.6)
				return false
			h.bag.take(id, 1)
			h.gained[id] = clock
			game.homes.built_by(i)
			if str(game.homes.put_kind) in PutMove.KINDS and not BuildPieces.runs(id):
				h.put.start(p, (Vector2(game.homes.aim_tile(i)) + Vector2(0.5, 0.5)) * TILE - p.global_position)
			return true
	return false


static func thing_class(t: Dictionary) -> String:
	var n := str(t.get("n", ""))
	if is_stump(n) or n == "stump":
		return "stump"
	if n.begins_with("pine_") or n.begins_with("rowan_"):
		return "pine"             # (a rowan is felled like a pine, version 65)
	if n.begins_with("wood_"):
		return "thin" if n.begins_with("wood_sap") else "oak"      # (Hollowoak Forest's: scripts/forest/forest_trees.gd)
	if n.begins_with("boulder_"):
		return "boulder"
	return ""


## The land's trees, stumps and boulders in the nine chunks round `from`, and the farm's trees by there (they have a "bed").
func _things_by(from: Vector2) -> Array:
	var out: Array = []
	var c := Vector2i((from / CHUNK).floor())
	for k in 9:
		out.append_array(map.things_in(c.x + k % 3 - 1, c.y + k / 3 - 1))
	if farm != null:
		out.append_array(farm.trees_near(from))
	return out


## The stump along `dir` within the tool's reach, what stops you at its foot (no size: none): the axe finds nothing on it
## while the button that felled it is held, but whoever swings on over the tree they have just felled is not to walk into it.
func _stump_ahead(from: Vector2, dir: Vector2) -> Rect2:
	for t in _things_by(from):
		if is_stump(str(t["n"])) and thing_box(t).has_point(from + dir * clampf(dir.dot(thing_foot(t).get_center() - from), 0.0, REACH)):
			return thing_foot(t)
	return Rect2()


## What stops you at the foot of a thing (world units).
static func thing_foot(t: Dictionary) -> Rect2:
	var solid: Array = Painter.thing_info(str(t["n"])).get("solid", [8, 4])
	var size := Vector2(float(solid[0]), float(solid[1])) * UNIT
	return Rect2(Vector2(float(t["x"]), float(t["y"])) * UNIT - Vector2(size.x * 0.5, size.y), size)


## What stops you at the foot of a thing, a little grown and a little taller, so that aiming at a trunk finds it.
static func thing_box(t: Dictionary) -> Rect2:
	var solid: Array = Painter.thing_info(str(t["n"])).get("solid", [8, 4])
	var size := Vector2(float(solid[0]), float(solid[1])) * UNIT
	var foot := Vector2(float(t["x"]), float(t["y"])) * UNIT
	return Rect2(foot - Vector2(size.x * 0.5 + 5.0, size.y + 19.0), size + Vector2(10.0, 24.0))


## What the picked tool would strike, the way `dir` points: the nearest thing it works on within reach. A tile is
## {tile, kind, fixed, at}; a thing is {thing, class, at}; `at` is where the blow lands. {} when there is nothing.
func find(p, h: Hand, dir: Vector2) -> Dictionary:
	if h.tool < 0:
		return {}
	var tool: String = TOOLS[h.tool]
	if dir == Vector2.ZERO or str(h.belt.get(tool, "")) == "":
		return {}
	var from: Vector2 = p.global_position
	var best := {}
	var best_d := REACH + 1.0
	if tool == "mallet" and game != null and "homes" in game and game.homes != null:
		var built: Dictionary = game.homes.tool_target(p)      # (the Builder's Tool takes down what was built: build.gd)
		if not built.is_empty():
			return built
	if tool == "mallet" and farm != null:
		var bed: Dictionary = farm.tool_target(p)              # (and turns the farm's earth back to grass)
		if not bed.is_empty():
			return bed
	if tool == "pickaxe":
		var d := 8.0
		while d <= REACH:
			var q := from + dir * d
			var t := Vector2i(floori(q.x / TILE), floori(q.y / TILE))
			if map.is_rock(t.x, t.y):
				best = {"tile": t, "kind": map.kind(t.x, t.y), "fixed": map.fixed(t.x, t.y), "at": q}
				_granite(best, h)
				best_d = d
				break
			d += 4.0
	if tool == "pickaxe" or tool == "axe":
		for t in _things_by(from):
			var cls := thing_class(t)
			if cls == "" or THING_TOOL[cls] != tool or LandMap.thing_key(t) == h.just_felled:
				continue
			var box := thing_box(t)
			var d := 6.0
			while d < best_d:
				if box.has_point(from + dir * d):
					best = {"thing": t, "class": cls, "at": from + dir * (d + 4.0)}
					if t.has("bed"):
						best["gives"] = [t["gives"], THING_GIVES[cls][1]]
					best_d = d
					break
				d += 3.0
	# What is not the land's own (Pip's cage): any tool strikes it. (A chest only the pickaxe: version 97.)
	for e in extras:
		if e.has("tool") and str(e["tool"]) != tool:
			continue
		if not bool((e["can"] as Callable).call()):
			continue
		var box: Rect2 = e["box"]
		var d := 6.0
		while d < best_d:
			if box.has_point(from + dir * d):
				best = {"extra": e, "at": from + dir * (d + 4.0)}
				best_d = d
				break
			d += 3.0
	if game != null and "homes" in game and game.homes != null:
		var light: Dictionary = BuildLights.find(game.homes, from, dir, tool, best_d)      # (a torch or a lantern somebody put down: any tool takes it up)
		best = light if not light.is_empty() else best
	# What grows (version 84): whichever tool is picked, the work button gathers a heather bush or a flower by hand,
	# when the tool has nothing of its own to work in reach (so heather at the foot of the rock never gets in the way
	# of digging it, nor a thistle of breaking Pip's cage).
	for g in (plants_near(from) if best.is_empty() else []):
		var box := plant_box(g)
		var d := 6.0
		while d < best_d:
			if box.has_point(from + dir * d):
				best = {"plant": g, "class": g["class"], "at": from + dir * (d + 4.0)}
				best_d = d
				break
			d += 3.0
	return best


## The heather bushes and flowers that can be gathered near `from` (world units): [{n, x, y (its foot, art pixels),
## class: "heather", "flower", "moss" or "wild", item}]. Not one already gathered, nor a flower under the snow (none shows there).
func plants_near(from: Vector2) -> Array:
	var out: Array = []
	var cx := floori(from.x / CHUNK)
	var cy := floori(from.y / CHUNK)
	for j in range(-1, 2):
		for i in range(-1, 2):
			for pl in map.plants_in(cx + i, cy + j):
				if str(pl["n"]).begins_with("heath_") and not map.is_picked(int(pl["x"]), int(pl["y"])) \
						and (Vector2(float(pl["x"]), float(pl["y"])) * UNIT).distance_to(from) < REACH + 40.0:
					out.append({"n": str(pl["n"]), "x": int(pl["x"]), "y": int(pl["y"]), "class": "heather", "item": "heather"})
	var tx := floori(from.x / TILE)
	var ty := floori(from.y / TILE)
	for dy in range(-4, 5):
		for dx in range(-4, 5):
			for cl in LandGrow.flower_clumps(map, tx + dx, ty + dy):
				var x := int(cl[0])
				var y := int(cl[1])
				if map.is_picked(x, y) or Snow.snowy_px(map, Vector2(x, y)):
					continue
				out.append({"n": str(cl[2]), "x": x, "y": y, "class": "flower", "item": flower_of(str(cl[2]))})
	if game != null and "brews" in game and game.brews != null:
		out += game.brews.moss_near(from, REACH + 40.0)      # (moor moss: brews.gd)
		out += WildPlants.near(map, from, REACH + 40.0).filter(func(w): return game.brews.open_ground(w))      # (thistles, toadstools ...)
	if farm != null:
		out += farm.ripe_near(from, REACH + 40.0)
	return out


## The flower a bed's clump gives: flower_0 is a harebell, and so on (FLOWERS).
static func flower_of(picture: String) -> String:
	return LandGrow.flower_of(picture)


## Where aiming finds a plant: round its picture, from its foot (world units), a little grown and taller, as for a thing.
static func plant_box(g: Dictionary) -> Rect2:
	var info: Dictionary = Painter.thing_info(str(g["n"]))
	var r: Array = info.get("rect", [0, 0, 10, 8])
	var size: Vector2 = g.get("size", Vector2(float(r[2]), float(r[3]))) * UNIT
	var foot := Vector2(float(g["x"]), float(g["y"])) * UNIT
	return Rect2(foot - Vector2(size.x * 0.5 + 4.0, size.y + 12.0), size + Vector2(8.0, 16.0))


func _wear_key(t: Dictionary) -> int:
	if t.has("extra"):
		return -3000000000 - extras.find(t["extra"])
	if t.has("plant"):
		return -1000000000 - LandMap.plant_key(int(t["plant"]["x"]), int(t["plant"]["y"]))
	if t.has("tile"):
		return LandMap.key(int(t["tile"].x), int(t["tile"].y))
	return -1 - LandMap.thing_key(t["thing"])


## The blow lands.
func _strike(i: int) -> void:
	var p = players[i]
	var h: Hand = hands[i]
	var tool: String = TOOLS[h.tool]
	var t := find(p, h, h.dir)
	h.target = t
	Heard.make(p.global_position, Heard.WORK)      # (heard: the animals run from it, version 142)
	if t.has("extra"):
		# The blow is the tool's; what comes of it is whoever owns the thing's to say.
		var where := _tip(p, h, t)
		_spark(where, 0.8)
		h.pause = HIT_STOP
		p.squash = Vector2(1.06, 0.95)
		(t["extra"]["strike"] as Callable).call(i, where, worth(h.length))
		return
	if t.has("plant"):
		_gather(i, t)
		return
	if tool == "mallet":
		_tell(p, h, "Nothing to take down")
		Sounds.play(game, "tool_miss", "swing", -14.0, 0.8)
		return
	if t.is_empty():
		Sounds.play(game, "tool_miss", "swing", -14.0, 0.9)
		return
	var at := _tip(p, h, t)
	var what := _stuff(t)
	if t.get("fixed", false):
		if t.get("granite", false):
			_tell_granite()
		_tell(p, h, "Too hard to dig")
		Sounds.mix(game, "too_hard", [["click", -6.0, 0.5], ["anvil", -20.0, 2.2]])
		_spark(at, 0.6)
		_chip(at, p.global_position, 2, _cols(what))
		h.pause = HIT_STOP
		return
	var gives: Array = gives_of(t)
	# (A full inventory never stays the blow: what does not fit lies on the ground. Darren, 29 December: `won`.)
	var key := _wear_key(t)
	var need := need_of(t)
	var w: Dictionary = wear.get(key, {"hits": 0.0})
	w["hits"] = float(w["hits"]) + float(POWER.get(str(h.belt[tool]), 1.0)) * worth(h.length)
	w["at"] = clock
	w["need"] = need
	w["target"] = t
	wear[key] = w
	# What a blow looks, sounds and feels like: chips in the stuff's own colours fly back at you, the tile jolts
	# (a pine or a boulder shivers), a spark off stone, and a sound for stone, for ore and for wood.
	var gives_way := float(w["hits"]) >= need - 0.001
	_chip(at, p.global_position, 5 if what == "wood" else 8, _cols(what))
	_sound(what)
	h.pause = HIT_STOP
	p.squash = Vector2(1.06, 0.95)        # the body takes the blow too (it eases back by itself)
	if what == "wood":
		_play("burst_wood", at)
	else:
		_spark(at, 0.8 if what == "stone" else (1.3 if what == "granite" else 1.0))
	if t.has("tile"):
		jolts.append({"tile": t["tile"], "t": 0.0, "dir": Vector2(roundf(h.dir.x), roundf(h.dir.y))})
	elif not gives_way:
		_shake(t["thing"], p.global_position)
	if gives_way:
		wear.erase(key)
		var weak: bool = t.has("tile") and _cracked(t["tile"])
		_break(i, t, gives)
		_stand_off(p, h, {})
		if weak:
			# What this one blow brought, and not what earlier ones had left in the piece.
			_go_on(i, t["tile"], minf(float(w["hits"]), float(POWER.get(str(h.belt[tool]), 1.0))) - need)
	if t.has("tile"):
		_dig_soon(p, h)


## Has a Vein Breaker cracked this tile (delver.gd)?
func _cracked(tile: Vector2i) -> bool:
	return game != null and "delver" in game and game.delver != null and game.delver.cracked(tile)


## THE BLOW GOES ON (version 162, Claude's). Ore a Vein Breaker has cracked takes half the blows, but a bronze pickaxe
## breaks whole ore in one, and nothing takes less than one: the perk did nothing for a Delver with the best pickaxe. So
## when a blow breaks a cracked piece and what is `left` of it would break another cracked piece beside it, that one goes
## too: two for one blow, which is half the blows. One more and never a third; the piece the blow was going toward if
## there is one, and only on the four sides, so that it is a piece you can see. No other tool has that much left, and
## what earlier blows had done to the piece does not count (version 163: a copper blow on ore struck once whole and then
## cracked used to go on too).
func _go_on(i: int, from: Vector2i, left: float) -> void:
	var h: Hand = hands[i]
	var best := {}
	var best_way := -INF
	for d in [Vector2i(0, 1), Vector2i(1, 0), Vector2i(0, -1), Vector2i(-1, 0)]:
		var o: Vector2i = from + d
		if not map.inside(o.x, o.y) or not map.kind(o.x, o.y) in [LandMap.TIN, LandMap.COPPER] or map.fixed(o.x, o.y) or not _cracked(o):
			continue
		var t := {"tile": o, "kind": map.kind(o.x, o.y), "fixed": false}
		_granite(t, h)
		var gives: Array = gives_of(t)
		if t["fixed"] or need_of(t) > left + 0.001:
			continue
		var way := Vector2(d).dot(h.dir)
		if way > best_way:
			best_way = way
			best = t
	if not best.is_empty():
		wear.erase(_wear_key(best))
		_break(i, best, gives_of(best))


## The rock the pickaxe is about to break, the way it is swung (version 140): painted ahead as it will be, so that
## its real picture is up the moment it breaks and no square of dug floor has to stand in for it (land_view.gd
## `dig_ahead`). Asked at each swing's start and after each blow: the first rock tile within a tile and a half past the
## tool's reach (so also the one being walked up to), and, when the next blow will break that one, the tile behind it too,
## painted with both dug. (Painting a chunk takes about half a second, a blow lands `STRIKE` into its swing.)
func _dig_soon(p, h: Hand) -> void:
	if land == null or not land.has_method("dig_ahead") or h.tool < 0 or TOOLS[h.tool] != "pickaxe":
		return
	var power := float(POWER.get(str(h.belt.get("pickaxe", "")), 1.0))
	var before: Array = []
	var far := REACH + TILE * 1.5
	var d := 8.0
	while d <= far:
		var q: Vector2 = p.global_position + h.dir * d
		var t := Vector2i(floori(q.x / TILE), floori(q.y / TILE))
		if map.is_rock(t.x, t.y) and not before.has(t):
			if map.fixed(t.x, t.y):
				return
			land.dig_ahead(t, before)
			var target := {"tile": t, "kind": map.kind(t.x, t.y), "fixed": false}
			_granite(target, h)
			if target["fixed"]:
				return
			var hits := float(wear.get(_wear_key(target), {"hits": 0.0})["hits"])
			var blow := power * worth(length_for(h, target))      # what the swing at it will be worth
			if not before.is_empty() or hits + blow < need_of(target) - 0.001:
				return
			before.append(t)
			far = d + TILE * 1.5
		d += 4.0


## It gives way: the tile becomes dug floor, the pine a stump, the boulder nothing; what it held goes in the bag.
## The land changed: the enemies' way-finding is told (a dug tile can be walked, a broken boulder is gone).
func _tell_nav(tile: Vector2i, foot: Vector2) -> void:
	if game == null or not ("foes" in game) or game.foes == null or game.foes.nav == null:
		return
	if foot == Vector2.INF:
		game.foes.nav.tile_changed(tile)
	else:
		game.foes.nav.things_changed(foot)


func _break(i: int, t: Dictionary, gives: Array) -> void:
	var p = players[i]
	var h: Hand = hands[i]
	var at := _middle(t)
	var what := _stuff(t)
	var after := 0.0          # looks only: a pine's wood is seen to drop where its crown lands, a moment later
	if t.has("tile"):
		var tile: Vector2i = t["tile"]
		if map.dig(tile.x, tile.y) < 0:
			return
		land.changed(tile)
		if land.has_method("dug_now"):
			land.dug_now(tile)         # (the dug floor shows at once, before the chunk is painted again: version 137)
		_tell_nav(tile, Vector2.INF)
		if game != null and game.has_method("dug_at"):
			game.dug_at(tile)          # (the wall of a place hidden in the rock: version 72)
		if game != null and "delver" in game and game.delver != null:
			game.delver.mined(i, tile, int(t["kind"]))
		Sounds.mix(game, "rock_breaks", [["slam", -13.0, 1.5], ["thud", -8.0, 0.9]])
		if not _play("burst_" + {"stone": "rock", "granite": "rock", "tin_ore": "tin", "copper_ore": "copper"}.get(what, "rock"), at):
			_dust(at)
		_burst(at, 6, _cols(what))
		p.shake = maxf(p.shake, 2.0)
	else:
		var thing: Dictionary = t["thing"]
		var foot := Vector2(float(thing["x"]), float(thing["y"]))
		var ground := LandMap.tile_at(floori(foot.x), floori(foot.y))      # its shadow is painted into the ground
		if str(t["class"]) in TREES:
			var lands := _fell(thing, p.global_position)
			var left := ""
			if thing.has("bed"):
				farm.struck_down(thing["bed"])      # (one of the farm's keeps its own stump)
			else:
				map.remove_thing(thing)
				left = stump_of(str(thing["n"]))
			# (A tree's own stump is cut from its trunk, so it is mirrored where the tree stood mirrored.)
			if left != "":
				map.add_thing({"n": left, "x": int(thing["x"]), "y": int(thing["y"]), "f": left != "pine_stump" and bool(thing.get("f", false))})
				map.regrow_at(thing, map.age + tree_wait())
			Sounds.mix(game, "tree_cracks", [["slam", -14.0, 1.3], ["swing", -10.0, 0.6]])
			at = lands[0]
			after = lands[1]
			later.append({"t": after, "tile": ground, "at": at, "i": i})
			h.just_felled = LandMap.thing_key(thing)
		else:
			if thing.has("bed"):
				farm.struck_down(thing["bed"])
			else:
				map.remove_thing(thing)
			if str(t["class"]) == "stump" and thing_class(map.taken(LandMap.thing_key(thing))) in TREES:
				map.regrow_at(thing, LandMap.NEVER)
			Sounds.mix(game, "wood_breaks" if what == "wood" else "rock_breaks", [["slam", -13.0, 1.5], ["thud", -8.0, 0.8]])
			at = (foot + Vector2(0, -6)) * UNIT
			if what == "wood" or not _play("burst_rock", at):
				_dust(at)
			_burst(at, 6, _cols(what))
			land.changed(ground)
			p.shake = maxf(p.shake, 2.0)
		land.things_changed(foot)
		_tell_nav(Vector2i.ZERO, foot)
	# The Prospector's Sieve: an ore mined may give one more (gear.gd asks the game's shared dice).
	var more := 0
	if t.has("tile") and game != null and "gear" in game and game.gear != null:
		more = game.gear.extra_ore(i, str(gives[0]))
	var got := won(i, str(gives[0]), int(gives[1]) + more, at, after)
	# What was won jumps out, lies a moment, and flies to whoever won it. It lies on the far side of where it came
	# from: dug from right against the rock, the near side is behind your own head.
	var away: Vector2 = (at - p.global_position).normalized()
	for n in got:
		var spot := at + away * dice.randf_range(5.0, 9.0) + away.rotated(PI * 0.5) * dice.randf_range(4.0, 10.0) * (1.0 if n % 2 == 0 else -1.0)
		flies.append({"from": at, "spot": spot, "i": i, "t": -after, "wait": LIE + 0.08 * float(n), "item": str(gives[0])})
	# Mining ore and felling a pine are worth a little Memory (loot.gd says how much).
	if game != null and "loot" in game and game.loot != null and str(t.get("class", "")) != "stump":
		game.loot.worked(i, str(gives[0]), at, after)
	h.target = {}


## What player i's tool has won goes into their inventory; what does not fit lies on the ground where it was, for
## whoever comes with room, and the screen says so (Darren, 29 December 2026: "make ore still mineable when inventory full
## and it drops you just wont pick up", "same with all resource"). `after`: it is won this much later (a tree's crown is
## still falling). How many went in.
func won(i: int, item: String, n: int, at: Vector2, after := 0.0) -> int:
	var got: int = bag_of(i).add(item, n)
	if got < n and game != null and "loot" in game and game.loot != null and game.loot.drops != null:
		game.loot.drops.pile(item, n - got, at, after)
		full(i, "Your inventory is full: it stays on the ground")
	elif got < n:
		full(i)
	return got


## The screen of player i says that their inventory is full.
func full(i: int, words := "Your inventory is full") -> void:
	if clock - float(hands[i].full_at) < FULL_AGAIN:
		return
	hands[i].full_at = clock
	if game != null and "loot" in game and game.loot != null and (not Net.online() or i == Net.me()):
		game.loot.say(words)
	Sounds.play(game, "ui_no", "click", -10.0, 0.6)


## A heather bush or a flower is gathered (version 84): it goes in the inventory and flies to you, a few sprigs or
## petals fly off, and the plant leaves its cut stems in the ground until it grows back.
func _gather(i: int, t: Dictionary) -> void:
	var p = players[i]
	var h: Hand = hands[i]
	var g: Dictionary = t["plant"]
	var item := str(g["item"])
	h.pause = HIT_STOP * 0.6
	if g.has("bed"):
		farm.harvest(i, g["bed"])        # (grown by somebody: farm.gd)
		h.target = {}
		return
	map.pick(int(g["x"]), int(g["y"]), REGROW)
	var foot := Vector2(float(g["x"]), float(g["y"]))
	land.changed(LandMap.tile_at(int(g["x"]), int(g["y"])))
	var at := (foot + Vector2(0, -3)) * UNIT
	var cols := _cols(item)
	_burst(at, 5, cols)
	_chip(at, p.global_position, 4, cols)
	Sounds.mix(game, "gather_plant", [["swing", -12.0, 1.6], ["pickup", -14.0, 1.4]])
	p.squash = Vector2(1.03, 0.97)
	var got := won(i, item, int(GATHER_EACH), at)
	var away: Vector2 = (at - p.global_position).normalized()
	for n in got:
		var spot := at + away * dice.randf_range(4.0, 7.0) + away.rotated(PI * 0.5) * dice.randf_range(3.0, 7.0) * (1.0 if n % 2 == 0 else -1.0)
		flies.append({"from": at, "spot": spot, "i": i, "t": 0.0, "wait": LIE * 0.6 + 0.08 * float(n), "item": item})
	if farm != null:
		farm.wild(i, item, at)           # (does its seed come with it?)
	h.target = {}


## The plants whose time has come grow back, and their ground is painted again (the game calls it now and then).
func grow_back() -> void:
	for foot in map.grow_back():
		land.changed(LandMap.tile_at((foot as Vector2i).x, (foot as Vector2i).y))
	regrow_trees()
	for g in guests:
		g.grow_back()


## Buried ore near any player is seen from now on, and its ground painted again (version 133). Returns how many tiles.
func look_for_ore() -> int:
	var n := 0
	for p in players:
		if not is_instance_valid(p):
			continue
		for t: Vector2i in map.see_ore(p.global_position / TILE, SEE_ORE):
			land.changed(t)
			n += 1
	return n


## What a felled tree leaves. In the painted look each tree leaves its OWN stump (version 138, the art thread's
## approved felling: cut from that tree's trunk, so never wider than the tree; the rowan's is grey): the things
## "stump_pine", "stump_pine_b" and "stump_rowan" (land_painter.gd OWN_STUMPS). Otherwise the old "pine_stump".
static func stump_of(tree: String) -> String:
	if Painter.thing_info(tree).has("stump"):
		return str(Painter.thing_info(tree)["stump"])      # (the forest's say it themselves; "" leaves none)
	if Painter.Painted.ON:
		var own := "stump_" + str(Painter.Painted.piece_of.get(tree, ""))
		if own in Painter.OWN_STUMPS and Painter.Painted.piece_of.get(own, "") == own:
			return own
	return "pine_stump"


static func is_stump(name: String) -> bool:
	return name == "pine_stump" or name in Painter.OWN_STUMPS or name.begins_with("wood_stump")


## A world felled in before version 138: its stumps become their trees' own (the tree that stood there is still
## known to the map, as it is what grows back). Returns how many changed.
func own_stumps() -> int:
	return own_stumps_on(map)


## The same for a land that is not in a game yet (version 141: `highlands.gd` `lay_land` asks it on the land's own
## thread, so that the first view painted beforehand already shows them; it reads nothing but the land).
static func own_stumps_on(m: LandMap) -> int:
	var n := 0
	for s in m.things.duplicate():
		if str(s["n"]) != "pine_stump":
			continue
		var tree := m.taken(LandMap.thing_key(s))
		if tree.is_empty():
			continue
		var own := stump_of(str(tree["n"]))
		if own == "pine_stump":
			continue
		m.remove_thing(s)
		m.add_thing({"n": own, "x": int(s["x"]), "y": int(s["y"]), "f": bool(tree.get("f", false))})
		n += 1
	return n


## Seconds of play before a felled tree may grow back (version 133).
static func tree_wait() -> float:
	return TREE_NIGHTS * LandLight.DAY_MINUTES * 60.0


## A world saved before version 133: its felled trees start their wait now.
func date_felled() -> void:
	date_felled_on(map)


## (For a land not in a game yet: see `own_stumps_on`.)
static func date_felled_on(m: LandMap) -> void:
	var taken := m.taken_all()
	for key in taken:
		if thing_class(taken[key]) in ["pine", "oak"] and not m.regrow.has(key):
			m.regrow_at(taken[key], m.age + tree_wait())


## The felled trees whose time has come stand again, where nobody can see (version 133). Returns how many.
func regrow_trees() -> int:
	var n := 0
	for key in map.regrow_due():
		var t := map.taken(int(key))
		if t.is_empty():
			map.put_back(int(key))           # (nothing to put back: it stops waiting)
			continue
		var foot := Vector2(float(t["x"]), float(t["y"]))
		var tile := LandMap.tile_at(floori(foot.x), floori(foot.y))
		if not map.walkable(tile.x, tile.y) or seen(foot):
			continue
		for s in map.things_in(tile.x >> 4, tile.y >> 4):
			if is_stump(str(s["n"])) and LandMap.thing_key(s) == int(key):
				map.remove_thing(s)
				break
		map.put_back(int(key))
		land.changed(tile)
		land.things_changed(foot)
		_tell_nav(Vector2i.ZERO, foot)
		n += 1
	return n


## Could anybody see a tree standing at this foot (art pixels)? On the screen, or within a screen's width round any
## player, by OUT_OF_SIGHT more.
func seen(foot: Vector2) -> bool:
	var at := foot * UNIT
	var tree := Rect2(at - Vector2(TREE_REACH.x, TREE_REACH.y), Vector2(TREE_REACH.x * 2.0, TREE_REACH.y + TILE))
	var size := Vector2(1024, 576)        # (camera_rig.gd VIEW)
	var rig = game.rig if game != null and "rig" in game else null
	if rig != null:
		size = rig.view_rect().size
		if not Net.online() and rig.view_rect().grow(OUT_OF_SIGHT).intersects(tree):     # (online: each screen is round its player, and both computers must answer alike)
			return true
	for p in players:
		if is_instance_valid(p) and Rect2(p.global_position - size * 0.5, size).grow(OUT_OF_SIGHT).intersects(tree):
			return true
	return false


## Where the tool's head is on the screen as the blow lands (world units): chips and sparks come from there. The
## ground a blow lands on is hidden behind your own head when you dig up the screen, so the looks follow the tool.
func _tip(p, h: Hand, t: Dictionary) -> Vector2:
	if not (p.tool_look as Dictionary).is_empty():
		# The approved move (version 139): where its picture's tool has its working end on the hit's frame, from the
		# feet (the book's "strike" for this body, tool and facing); on a tile, kept on that tile as before.
		var pt: Array = moves().get("strike", {}).get(str(p.character), {}).get(str(TOOLS[h.tool]), {}).get(str(MOVE_FACING.get(str(p.facing), "south")), [])
		if pt.size() == 2:
			var turned := -1.0 if p.body_left and str(p.facing) != "left" else 1.0      # (a front or back view mirrored)
			var end: Vector2 = p.tool_point(Vector2(float(pt[0]) * turned, float(pt[1])))
			if t.has("tile"):
				var box := Rect2(Vector2(t["tile"]) * TILE, Vector2(TILE, TILE)).grow(-4.0)
				end = end.clamp(box.position, box.end)
			return end
	var info: Dictionary = boxes.get(_pic(h, "hand", str(TOOLS[h.tool])), {})
	var side := 1.0 if h.dir.x >= 0.0 else -1.0
	var along := 11.0
	var across := 0.0
	var pivot: Array = info.get("pivot", [])
	var strike: Array = info.get("strike", [])
	if pivot.size() == 2 and not strike.is_empty():
		var sum := Vector2.ZERO
		for q in strike:
			sum += Vector2(float(q[0]), float(q[1]))
		sum /= float(strike.size())
		along = float(pivot[1]) - sum.y
		across = sum.x - float(pivot[0])
	var axis := Vector2.RIGHT.rotated(h.dir.angle() + side * STRUCK_AT)
	var tip: Vector2 = p.global_position + HAND_PIVOT + axis * (HAND_RADIUS + along * UNIT) + axis.rotated(PI * 0.5 * side) * across * UNIT
	if t.has("tile"):
		var r := Rect2(Vector2(t["tile"]) * TILE, Vector2(TILE, TILE)).grow(-4.0)
		tip = tip.clamp(r.position, r.end)
	return tip


## What a thing is made of, for its chips and its sound: "stone", "tin_ore", "copper_ore" or "wood".
func _stuff(t: Dictionary) -> String:
	if t.has("gives") and t.has("tile"):
		return str(t["gives"][0])
	if t.has("thing"):
		return "wood" if THING_TOOL.get(str(t["class"]), "") == "axe" else "stone"
	if t.get("granite", false):
		return "granite"
	match int(t["kind"]):
		LandMap.TIN:
			return "tin_ore"
		LandMap.COPPER:
			return "copper_ore"
	return "stone"


## The middle of what is struck, in world units.
func _middle(t: Dictionary) -> Vector2:
	if t.has("tile"):
		return (Vector2(t["tile"]) + Vector2(0.5, 0.5)) * TILE
	var thing: Dictionary = t["thing"]
	return Vector2(float(thing["x"]), float(thing["y"]) - 5.0) * UNIT


## A few words over a player's head, not more than once in a while. Since version 114 only a potion's (`potion`) show
## in play (Darren: "No remove except potions text"); the rest wait for the lab's switch (`Words.SHOWN`).
func _tell(p, h: Hand, words: String, potion := false) -> void:
	if clock - h.told_at < 1.6:
		return
	h.told_at = clock
	if potion:
		p._label(words.to_upper(), INK)
	else:
		p._word_up(words.to_upper(), INK)


# --- Looks only --------------------------------------------------------------------------

const PAINTED_COLS := {      # the painted wall's own colours, and each ore's (version 142)
	"stone": ["32353a", "46494e", "46494e", "5f646c", "89928f"], "granite": ["2c2b36", "3f3f4c", "3f3f4c", "615e6c", "8f8c9c"],
	"tin_ore": ["5e5a48", "858062", "858062", "a8987c", "a8987c", "c6c6c0"],
	"copper_ore": ["563230", "76453c", "864e3d", "864e3d", "a26149", "be8366"],
}


## The colours a thing's chips fly off in: the art's own ramps (the rock face, the two seams, plank and needle).
func _cols(what: String) -> Array:
	var face: Array = Painter.vein_cols.get("face", [])
	var rock: Array = [face[3], face[4], face[4], face[5], face[6]] if face.size() >= 7 else [DIM]
	if Painter.Painted.ON and PAINTED_COLS.has(what):
		return PAINTED_COLS[what].map(func(c): return Color(c))
	match what:
		"tin_ore", "copper_ore":
			var seam: Array = Painter.vein_cols.get("tin" if what == "tin_ore" else "copper", [])
			if seam.size() >= 5:
				return [rock[0], rock[1], rock[3], seam[2], seam[3], seam[3], seam[4]]
		"wood":
			return [Color("8f4f38"), Color("b87644"), Color("b87644"), Color("dca25c"), Color("dca25c"), Color("2a7f70")]
		"heather":      # (the art's heath ramp, and its stems)
			return [Color("461a5e"), Color("6c2a86"), Color("9446aa"), Color("9446aa"), Color(STEM_COL[0]), Color(STEM_COL[1])]
	if WILD_COL.has(what):
		return WILD_COL[what].map(func(c): return Color(c))
	if FLOWER_COL.has(what):
		var out: Array = []
		for c in FLOWER_COL[what] + FLOWER_COL[what] + STEM_COL:
			out.append(Color(str(c)))
		return out
	return rock


## Chips off a blow: they fly back towards whoever struck, up a little, and fall.
func _chip(at: Vector2, from: Vector2, n: int, cols: Array) -> void:
	var away := (from - at).normalized()
	for k in n:
		# Out to either side of the blow, never straight back into your face.
		var dir := away.rotated(dice.randf_range(0.5, 1.5) * (1.0 if dice.randf() < 0.5 else -1.0))
		chips.append({"at": at + Vector2(dice.randf_range(-4.0, 4.0), dice.randf_range(-4.0, 4.0)), "vel": dir * dice.randf_range(70.0, 190.0) + Vector2(0, -50.0),
			"life": dice.randf_range(0.3, 0.55), "col": cols[dice.randi() % cols.size()], "size": [Vector2(2, 2), Vector2(2, 2), Vector2(2, 1), Vector2(1, 2), Vector2(1, 1)][dice.randi() % 5]})


## It breaks: pieces fly out all round.
func _burst(at: Vector2, n: int, cols: Array, hard := 1.0) -> void:
	for k in n:
		var dir := Vector2.RIGHT.rotated(TAU * (float(k) + dice.randf()) / float(n))
		chips.append({"at": at + dir * dice.randf_range(2.0, 10.0), "vel": (dir * dice.randf_range(80.0, 210.0) + Vector2(0, -70.0)) * hard,
			"life": dice.randf_range(0.35, 0.65), "col": cols[dice.randi() % cols.size()], "size": [Vector2(3, 2), Vector2(2, 2), Vector2(2, 2), Vector2(2, 1), Vector2(1, 1)][dice.randi() % 5]})


## A spark where iron meets stone (the weapons' own hit spark, small).
func _spark(at: Vector2, size: float) -> void:
	Art.play_piece(self, "hit_spark", at, dice.randf_range(0.0, TAU), size * 0.7)


## The sound of a blow: recorded (sounds.gd), or while there is no recording made of the game's own: a stone tick, a ring for ore, a thock for wood.
func _sound(what: String) -> void:
	var lift := dice.randf_range(-0.06, 0.06)      # no two blows quite the same
	match what:
		"wood":
			Sounds.mix(game, "chop_wood", [["thud", -6.0, 1.35 + lift], ["click", -11.0, 0.5 + lift]])
		"tin_ore", "copper_ore":
			Sounds.mix(game, "pick_ore", [["click", -5.0, 0.7 + lift], ["hit", -10.0, 0.8 + lift], ["anvil", -17.0, 1.9 if what == "tin_ore" else 1.6]])
		_:
			Sounds.mix(game, "pick_rock", [["click", -5.0, 0.7 + lift], ["hit", -9.0, 0.75 + lift]])


func _dust(at: Vector2, size := 1.4, tint := Color.WHITE) -> void:
	var tex := Art.texture("cave/dust_puff.png")
	if tex == null:
		return
	var n := SpriteOnce.new()
	n.texture = tex
	n.frames = 4
	n.fps = 12.0
	n.origin = Vector2(8, 10)
	n.size = size
	n.modulate = tint
	add_child(n)
	n.global_position = at


## One picture, or one strip, off the Art builder's sheet of cracks, bursts and falling pines.
func _fx_texture(name: String) -> AtlasTexture:
	if not _fx_tex.has(name):
		var box: Array = fx.get(name, {}).get("box", [])
		if fx_sheet == null or box.size() != 4:
			return null
		var tex := AtlasTexture.new()
		tex.atlas = fx_sheet
		tex.region = Rect2(box[0], box[1], box[2], box[3])
		_fx_tex[name] = tex
	return _fx_tex[name]


## Plays one of the drawn bursts once, its origin at `at` (world units), after `wait` seconds. False if there is none.
## It is among the things that stand on the land, sorted by where it is: whoever stands in front of the tile that
## breaks is in front of its rubble too.
func _play(name: String, at: Vector2, wait := 0.0) -> bool:
	var tex := _fx_texture(name)
	if tex == null:
		return false
	var info: Dictionary = fx[name]
	var n := SpriteOnce.new()
	n.texture = tex
	n.frames = int(info.get("frames", 1))
	n.fps = 1000.0 / float(fx_rules.get("bursts", {}).get("ms_per_frame", 60))
	var o: Array = info.get("origin", [0, 0])
	n.origin = Vector2(float(o[0]), float(o[1]))
	n.wait = wait
	land.world.add_child(n)
	n.z_index = 0
	n.global_position = (at / UNIT).floor() * UNIT
	return true


## Shows one of the sheet's pine pictures on a sprite that stands on the land, its foot where the pine's foot is.
func _pose(s: Sprite2D, name: String) -> void:
	var tex := _fx_texture(name)
	if tex == null or not is_instance_valid(s):
		return
	var f: Array = fx[name].get("foot", [0, 0])
	var x := float(f[0])
	if s.flip_h:
		x = tex.region.size.x - 1.0 - x
	s.texture = tex
	s.offset = Vector2(-x, -float(f[1]) + land.SORT_BIAS / UNIT)
	s.scale = Vector2(UNIT, UNIT)        # (the 16 px blow pictures, on a sprite the 40 px land stood: version 115)


## The thing's own picture again (as land_view.gd stands it).
func _unpose(s: Sprite2D, name: String) -> void:
	if not is_instance_valid(s) or not Painter.things.has(name):
		return
	if s.has_meta("bed"):
		farm.look.dress_again(s)
		return
	var snow := bool(s.get_meta("snow", false))      # its snowy picture, in the snow round the Hound Den (version 62)
	s.texture = land.thing_texture(name, 0, snow)
	s.offset = land.foot_offset(name, snow, s.flip_h, s.texture.region.size.x)
	s.scale = Vector2(land.UNIT, land.UNIT)


## A tree in the painted look (version 137, Darren: "trees glitch when cutting and go between old art and new and have
## no new art for falling down"). The old look's shake and fall pictures are never put on it.
## VERSION 138: THE APPROVED FELLING (Darren, 22 December: "Tree is fine"; the art thread's batch4-v1/approved_felling,
## its HANDOFF.md the rules). Each painted tree (pine, pine_b, rowan, and each with snow on) has its own two shake
## pictures and six fall pictures on `fell_sheet`, one picture pixel to one of the land's: a blow from the left shows
## shake_r for 50 ms, shake_l for 60 ms, then the tree again (from the right, l first); the last blow puts the tree's
## own stump down at once and plays fall_<side>0..5 over 70, 70, 70, 60, 60, 110 ms, away from the feller (the frames
## hold only the tree above the cut). A tree that stands mirrored shows the other side's pictures, mirrored. A
## painted tree with no pictures there (none today) still sways and falls as itself (version 137's stand-in).
const PAINTED_SWAY := [0.07, -0.035]   # radians its top leans (skew): away from the blow, then back past upright
const PAINTED_SETTLE := 0.08           # seconds to stand straight again
const PAINTED_FADE := 0.18             # seconds a fallen painted tree fades as its crown breaks up
const FELL_SHAKE_MS := [50, 60]        # (felling.json's "_note" says them too: it wins)
const FELL_FALL_MS := [70, 70, 70, 60, 60, 110]
const FELL_FADE := 0.10                # seconds the last fall picture fades as the crown breaks up (Claude's: no pop)


## What stands in the world for this tree, stump or boulder: the land's node, or the farm's.
func _sprite_of(thing: Dictionary) -> Sprite2D:
	return farm.look.sprite(thing["bed"]) if thing.has("bed") else land.sprite_of(thing)


func _painted_tree(name: String) -> bool:
	return (Painter.art.get(name, {}) as Dictionary).has("piece")


## The name of a painted tree's felling pictures: "pine", "rowan_snow" ("" if it has none).
func _fell_name(name: String, snow: bool) -> String:
	var pc := str(Painter.Painted.piece_of.get(name, ""))
	if pc == "" or fell.is_empty():
		return ""
	var key := pc + ("_snow" if snow else "")
	if not fell.has(key + "_shake_r"):
		key = pc                         # (no snowy pictures: the plain ones)
	return key if fell.has(key + "_shake_r") and fell.has(key + "_fall_r0") else ""


func _fell_texture(frame: String) -> AtlasTexture:
	if not _fell_tex.has(frame):
		var box: Array = (fell.get(frame, {}) as Dictionary).get("box", [])
		if fell_sheet == null or box.size() != 4:
			return null
		var tex := AtlasTexture.new()
		tex.atlas = fell_sheet
		tex.region = Rect2(box[0], box[1], box[2], box[3])
		_fell_tex[frame] = tex
	return _fell_tex[frame]


## Where a felling picture sits from the tree's foot, as land_view.gd `foot_offset` says it for the tree's own picture:
## a frame is drawn with its "foot" on the tree's foot, and the land stands a painted tree by its `stands_x`.
func _fell_anchor(name: String, frame: String) -> Vector2:
	var pc: Dictionary = Painter.Painted.pieces[str(Painter.Painted.piece_of[name])]
	var f: Array = fell[frame].get("foot", [0, 0])
	return Vector2(float(f[0]) + float(pc["stands_x"]) - float(pc["foot"][0]), float(f[1]))


## Shows one felling picture on a sprite that stands as the land stands the tree (its foot where the tree's is).
func _pose_fell(s: Sprite2D, name: String, frame: String) -> void:
	var tex := _fell_texture(frame)
	if tex == null or not is_instance_valid(s):
		return
	var at := _fell_anchor(name, frame)
	if s.flip_h:
		at.x = tex.region.size.x - 1.0 - at.x
	s.texture = tex
	s.offset = Vector2(-at.x, -at.y + land.SORT_BIAS / land.UNIT)
	s.scale = Vector2(land.UNIT, land.UNIT)
	s.skew = 0.0


func _fell_ms(key: String, fallback: Array) -> Array:
	var got = (fell.get("_note", {}) as Dictionary).get(key, [])
	return got if got is Array and (got as Array).size() == fallback.size() else fallback


## The approved fall: the tree's six pictures off its stump, away from the feller. [where the crown comes to lie, how
## long it takes], or [] if this tree has no pictures.
func _fell_frames(thing: Dictionary, right: bool) -> Array:
	var name := str(thing["n"])
	var s := _sprite_of(thing)
	var snow := s != null and bool(s.get_meta("snow", false))
	var key := _fell_name(name, snow)
	if key == "":
		return []
	var flip := bool(thing.get("f", false))
	var side := "r" if right != flip else "l"
	var times := _fell_ms("fall_ms", FELL_FALL_MS)
	var foot := Vector2(float(thing["x"]), float(thing["y"]))
	var copy := Sprite2D.new()
	copy.centered = false
	copy.flip_h = flip
	copy.position = foot * land.MAP_UNIT - Vector2(0, land.SORT_BIAS)
	if s != null:
		copy.modulate = s.modulate
	land.world.add_child(copy)
	var tw := copy.create_tween()
	var took := 0.0
	var last := ""
	for k in times.size():
		var frame := "%s_fall_%s%d" % [key, side, k]
		if _fell_texture(frame) == null:
			break
		if last == "":
			_pose_fell(copy, name, frame)
		else:
			tw.tween_callback(_pose_fell.bind(copy, name, frame))
		tw.tween_interval(float(times[k]) / 1000.0)
		took += float(times[k]) / 1000.0
		last = frame
	if last == "":
		copy.queue_free()
		return []
	tw.tween_property(copy, "modulate:a", 0.0, FELL_FADE)
	tw.tween_callback(copy.queue_free)
	# The crown lies where the middle of the last picture is.
	var box: Array = fell[last]["box"]
	var at := _fell_anchor(name, last)
	var mid := Vector2(float(box[2]) * 0.5 - at.x, float(box[3]) * 0.5 - at.y)
	if flip:
		mid.x = -mid.x
	return [foot * land.MAP_UNIT + mid * land.UNIT, took]


## A painted tree comes down off its stump, away from whoever felled it: its own picture turned about its foot
## through the Art builder's angles and times for the old pine's fall (`fall_deg`, `fall_ms`), then faded. Returns
## [where its crown comes to lie, how long the fall takes], as `_fell`.
func _fell_painted(thing: Dictionary, right: bool) -> Array:
	var drawn := _fell_frames(thing, right)      # (version 138: the approved pictures)
	if not drawn.is_empty() or thing.has("bed"):
		return drawn if not drawn.is_empty() else farm.look.topple(thing["bed"], Vector2(-INF if right else INF, 0.0))
	var name := str(thing["n"])
	var foot := Vector2(float(thing["x"]), float(thing["y"])) * UNIT
	var flip := bool(thing.get("f", false))
	var s: Sprite2D = land.sprite_of(thing)
	var snow := s != null and bool(s.get_meta("snow", false))
	var copy := Sprite2D.new()
	copy.texture = land.thing_texture(name, 0, snow)
	copy.centered = false
	copy.flip_h = flip
	copy.offset = land.foot_offset(name, snow, flip, copy.texture.region.size.x) - Vector2(0, land.SORT_BIAS / land.UNIT)
	copy.scale = Vector2(land.UNIT, land.UNIT)
	copy.position = foot                  # (turned about its very foot)
	if s != null:
		copy.modulate = s.modulate
	land.world.add_child(copy)
	var rules: Dictionary = fx_rules.get("pines", {})
	var times: Array = rules.get("fall_ms", [70, 70, 70, 60, 60, 110])
	var degs: Array = rules.get("fall_deg", [5, 14, 28, 47, 68, 88])
	var dir := 1.0 if right else -1.0
	var tw := copy.create_tween()
	var took := 0.0
	for k in mini(times.size(), degs.size()):
		tw.tween_property(copy, "rotation", deg_to_rad(float(degs[k])) * dir, float(times[k]) / 1000.0)
		took += float(times[k]) / 1000.0
	tw.tween_property(copy, "modulate:a", 0.0, PAINTED_FADE)
	tw.tween_callback(copy.queue_free)
	# The crown lies where the middle of the picture comes to rest.
	var mid: Vector2 = (copy.offset + copy.texture.region.size * 0.5) * land.UNIT
	var last := deg_to_rad(float(degs[mini(times.size(), degs.size()) - 1])) * dir
	return [foot + mid.rotated(last), took]


## The struck thing shivers: a pine leans away from the blow and back (the Art builder's two pictures), a boulder
## jumps a pixel each way.
func _shake(thing: Dictionary, from: Vector2) -> void:
	var s := _sprite_of(thing)
	if s == null:
		return
	if s.has_meta("shake") and (s.get_meta("shake") as Tween).is_valid():
		(s.get_meta("shake") as Tween).kill()
	var name := str(thing["n"])
	var tw := s.create_tween()
	s.set_meta("shake", tw)
	if _painted_tree(name) or thing.has("bed"):
		var key := _fell_name(name, bool(s.get_meta("snow", false)))
		if key != "":
			# The approved pictures (version 138): a blow from the left sends it right first.
			var to_right := from.x <= float(thing["x"]) * UNIT
			var first := "r" if to_right != s.flip_h else "l"
			var ms := _fell_ms("shake_ms", FELL_SHAKE_MS)
			_pose_fell(s, name, "%s_shake_%s" % [key, first])
			tw.tween_interval(float(ms[0]) / 1000.0)
			tw.tween_callback(_pose_fell.bind(s, name, "%s_shake_%s" % [key, "l" if first == "r" else "r"]))
			tw.tween_interval(float(ms[1]) / 1000.0)
			tw.tween_callback(_unpose.bind(s, name))
			return
		# Its top leans away from the blow and back past upright, its foot kept where it stands.
		var away := 1.0 if from.x <= float(thing["x"]) * UNIT else -1.0
		s.skew = 0.0
		tw.tween_property(s, "skew", PAINTED_SWAY[0] * away, SWAY[0])
		tw.tween_property(s, "skew", PAINTED_SWAY[1] * away, SWAY[1])
		tw.tween_property(s, "skew", 0.0, PAINTED_SETTLE)
		return
	if fx.has(name + "_shake_r") and fx.has(name + "_shake_l"):
		# A blow from the left sends it right first. A pine that stands mirrored uses the other picture, mirrored.
		var right := from.x <= float(thing["x"]) * UNIT
		var first := "r" if right != s.flip_h else "l"
		_pose(s, "%s_shake_%s" % [name, first])
		tw.tween_interval(SWAY[0])
		tw.tween_callback(_pose.bind(s, "%s_shake_%s" % [name, "l" if first == "r" else "r"]))
		tw.tween_interval(SWAY[1])
		tw.tween_callback(_unpose.bind(s, name))
		return
	var home := float(thing["x"]) * UNIT
	tw.tween_property(s, "position:x", home + 2.0, 0.04)
	tw.tween_property(s, "position:x", home - 2.0, 0.05)
	tw.tween_property(s, "position:x", home, 0.04)


## The pine comes down off its stump, away from whoever felled it (the Art builder's six pictures: they hold the tree
## above the cut, so the stump is put down at once). Returns [where its crown comes to lie, how long the fall takes].
func _fell(thing: Dictionary, from: Vector2) -> Array:
	var name := str(thing["n"])
	var foot := Vector2(float(thing["x"]), float(thing["y"]))
	var flip := bool(thing.get("f", false))
	var right := float(thing["x"]) * UNIT >= from.x
	if _painted_tree(name) or thing.has("bed"):
		return _fell_painted(thing, right)
	var side := "r" if right != flip else "l"
	var times: Array = fx_rules.get("pines", {}).get("fall_ms", [])
	var s: Sprite2D = land.sprite_of(thing)
	var copy: Sprite2D = null
	var tw: Tween = null
	var took := 0.0
	var last := ""
	for k in times.size():
		var frame := "%s_fall_%s%d" % [name, side, k]
		if _fx_texture(frame) == null:
			break
		if copy == null:
			copy = Sprite2D.new()
			copy.centered = false
			copy.scale = Vector2(UNIT, UNIT)
			copy.flip_h = flip
			copy.position = foot * UNIT - Vector2(0, land.SORT_BIAS)
			if s != null:
				copy.modulate = s.modulate
			land.world.add_child(copy)
			tw = copy.create_tween()
			_pose(copy, frame)
		else:
			tw.tween_callback(_pose.bind(copy, frame))
		tw.tween_interval(float(times[k]) / 1000.0)
		took += float(times[k]) / 1000.0
		last = frame
	if copy == null:
		return [_middle({"thing": thing}), 0.0]
	tw.tween_callback(copy.queue_free)
	# The crown lies where the middle of the last picture is.
	var box: Array = fx[last]["box"]
	var f: Array = fx[last].get("foot", [0, 0])
	var mid := Vector2(float(box[2]) * 0.5 - float(f[0]), float(box[3]) * 0.5 - float(f[1]))
	if flip:
		mid.x = -mid.x
	return [(foot + mid) * UNIT, took]


func _process(delta: float) -> void:
	for c in chips:
		c["at"] += c["vel"] * delta
		c["vel"] = c["vel"] * maxf(1.0 - 3.0 * delta, 0.0) + Vector2(0, FALL * delta)
		c["life"] -= delta
	chips = chips.filter(func(c): return c["life"] > 0.0)
	for j in jolts:
		j["t"] += delta
	jolts = jolts.filter(func(j): return j["t"] < JOLT)
	for l in later:
		l["t"] -= delta
		if l["t"] <= 0.0:
			# The pine is down: its crown breaks up where it lies, and its shadow goes from the ground.
			_play("burst_wood", l["at"])
			_burst(l["at"], 6, _cols("wood"))
			Sounds.mix(game, "tree_lands", [["thud", -7.0, 0.8], ["click", -12.0, 0.45]])
			land.changed(l["tile"], true)
			if int(l["i"]) < players.size():
				players[int(l["i"])].shake = maxf(players[int(l["i"])].shake, 2.0)
	later = later.filter(func(l): return l["t"] > 0.0)
	for f in flies:
		f["t"] += delta
		if f["t"] >= HOP + float(f["wait"]) + FLY and int(f["i"]) < hands.size():
			(hands[int(f["i"])] as Hand).gained[str(f["item"])] = clock      # its count lights as it arrives
			Sounds.play(game, "pick_up", "click", -13.0, 1.5 + 0.12 * float(dice.randi() % 4))
	flies = flies.filter(func(f): return f["t"] < HOP + float(f["wait"]) + FLY)
	news.tick(self, clock)
	queue_redraw()
	over.queue_redraw()
	panel.queue_redraw()


## On the land: the cracks in rock and ore that have taken blows, and four corners round what a swinging tool will
## strike. Both show how far along the work is: the cracks spread with every blow, and the corners grow and would
## meet as it gives way. (When you dig up the screen from right against the rock, your own head hides most of the
## tile and its cracks; the corners stand outside the tile, so nothing ever hides them. A pine and a boulder have no
## cracks, only the corners.)
func _draw() -> void:
	for j in jolts:
		_draw_jolt(j)
	var live := {}
	for i in hands.size():
		var h: Hand = hands[i]
		if h.swing < 0.0 or h.target.is_empty() or h.target.get("fixed", false) or not _mine(i):
			continue
		live[_wear_key(h.target)] = [h.target, Art.PLAYER_COLORS[i % Art.PLAYER_COLORS.size()] if players.size() > 1 else INK]
	if game != null and "delver" in game and game.delver != null:
		for w in game.delver.crack_marks(clock):
			_draw_crack(w)
	for key in wear:
		var w: Dictionary = wear[key]
		if (w["target"] as Dictionary).has("tile"):
			_draw_crack(w)
		elif not live.has(key):
			_draw_corners(_mark(w["target"]), DIM, float(w["hits"]) / maxf(float(w["need"]), 1.0), 0.6 * clampf(FORGET - (clock - float(w["at"])), 0.0, 1.0))
	for key in live:
		var share := 0.0
		if wear.has(key):
			share = float(wear[key]["hits"]) / maxf(float(wear[key]["need"]), 1.0)
		_draw_corners(_mark(live[key][0]), live[key][1], share, 0.9)


## Marks a struck tile as granite, and as too hard for any pickaxe under bronze (granite.gd).
func _granite(t: Dictionary, h: Hand) -> void:
	var tile: Vector2i = t["tile"]
	if map.is_granite(tile.x, tile.y):
		t["granite"] = true
		if not Granite.breaks(str(h.belt.get("pickaxe", "")), POWER):
			t["fixed"] = true


## The words at the top of the screen when a lesser pickaxe rings off granite: not more than once in a while.
var _granite_said := -99.0
func _tell_granite() -> void:
	if clock - _granite_said < 12.0 or game == null or not ("loot" in game) or game.loot == null:
		return
	_granite_said = clock
	game.loot.say(Granite.WORDS)


## What a tile or a thing gives: [item, how many].
static func gives_of(t: Dictionary) -> Array:
	if t.has("gives"):
		return t["gives"]             # (Hollowoak Forest's iron, coal and oak: scripts/forest/forest_tools.gd)
	if t.get("granite", false) and int(t["kind"]) == LandMap.ROCK:
		return ["granite", 1]
	return TILE_GIVES[int(t["kind"])] if t.has("tile") else THING_GIVES[str(t["class"])]


## How many basic blows a struck tile or thing takes (NEED; never less than one).
func need_of(t: Dictionary) -> float:
	var name: String = TILE_NAME.get(int(t["kind"]), "rock") if t.has("tile") else str(t["class"])
	if t.get("granite", false):
		name = "granite"
	name = str(t.get("as", name))
	var share: float = game.delver.SHARE if t.has("tile") and _cracked(t["tile"]) else 1.0
	return maxf(float(NEED.get(name, 1)) * share, 1.0)      # (ore a Vein Breaker has cracked: delver.gd)


## Which crack a tile shows after so many blows: the Art builder's list for its stuff, the last one just before it
## gives way. "" before the first blow. (Blows are counted in basic blows: a bronze one is three.)
func crack_of(kind: int, hits: float, need: float) -> String:
	var list: Array = fx_rules.get("cracks", {}).get({LandMap.TIN: "tin", LandMap.COPPER: "copper"}.get(kind, "rock"), [])
	if list.is_empty() or hits <= 0.0 or need <= 0.0:
		return ""
	return str(list[clampi(floori(hits * float(list.size() + 1) / need + 0.001) - 1, 0, list.size() - 1)])


## The crack over a struck tile's 16 by 16 (turned over on every other tile, so that no two side by side match). It
## jolts with the tile, and fades as the tile is left alone and becomes whole again.
func _draw_crack(w: Dictionary) -> void:
	var t: Dictionary = w["target"]
	var tile: Vector2i = t["tile"]
	var tex := _fx_texture(crack_of(int(t["kind"]), float(w["hits"]), float(w["need"])))
	if tex == null:
		return
	var at := Vector2(tile) * TILE
	for j in jolts:
		if j["tile"] == tile:
			at += (j["dir"] as Vector2) * (1.0 if float(j["t"]) < JOLT * 0.5 else -1.0) * UNIT
	var turned := posmod(tile.x + tile.y, 2) == 1
	draw_set_transform(at + Vector2(TILE if turned else 0.0, 0.0), 0.0, Vector2(-UNIT if turned else UNIT, UNIT))
	draw_texture(tex, Vector2.ZERO, Color(1, 1, 1, clampf(FORGET - (clock - float(w["at"])), 0.0, 1.0)))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## A struck tile jolts: for a moment its picture is drawn again a pixel along the blow, then a pixel back.
## Not in the painted look (version 139): a painted chunk's picture keeps the rock's marks in its alpha and gets its
## light from the land's shader, so a piece of it drawn here came out see-through or unlit; the crack, the chips and
## the spark carry the blow there. And the piece is cut by the picture's own size (version 139: since the land's
## pictures became 40 px a tile, version 115, this cut a 16 px piece from the wrong place, and a struck tile flashed
## as a square of some other rock, often black).
func _draw_jolt(j: Dictionary) -> void:
	var tile: Vector2i = j["tile"]
	var cx := floori(float(tile.x) / LandMap.CHUNK)
	var cy := floori(float(tile.y) / LandMap.CHUNK)
	var c = land.chunks.get(LandMap.chunk_key(cx, cy))
	if c == null or c["sprite"] == null or (c["sprite"] as Sprite2D).texture == null or bool(c.get("painted", false)):
		return
	var tex: Texture2D = (c["sprite"] as Sprite2D).texture
	var px := LandMap.TILE_PX
	var push: Vector2 = (j["dir"] as Vector2) * (1.0 if float(j["t"]) < JOLT * 0.5 else -1.0)
	draw_texture_rect_region(tex, Rect2((Vector2(tile) * float(px) + push) * UNIT, Vector2(px, px) * UNIT), jolt_piece(tile, float(tex.get_width())))


## The piece of its chunk's picture a tile is, for a picture so many pixels wide (640 since version 115).
static func jolt_piece(tile: Vector2i, width: float) -> Rect2:
	var cut := width / float(LandMap.CHUNK)      # the picture's pixels to a tile
	return Rect2(float(posmod(tile.x, LandMap.CHUNK)) * cut, float(posmod(tile.y, LandMap.CHUNK)) * cut, cut, cut)


## The box the corners go round: the tile, or the foot of the thing.
func _mark(t: Dictionary) -> Rect2:
	if t.has("tile"):
		return Rect2(Vector2(t["tile"]) * TILE, Vector2(TILE, TILE))
	if t.has("extra"):
		return t["extra"]["box"]
	if t.has("plant"):
		var b := plant_box(t["plant"])
		return Rect2(b.position + Vector2(2.0, 8.0), b.size - Vector2(4.0, 8.0))
	var foot := Vector2(float(t["thing"]["x"]), float(t["thing"]["y"])) * UNIT
	return Rect2(foot - Vector2(14.0, 18.0), Vector2(28.0, 24.0))


## Four corners round a box, one art pixel thick. `share` is how far along the work is: at 0 they are short, at 1
## they would meet.
func _draw_corners(r: Rect2, col: Color, share: float, alpha: float) -> void:
	var c := Color(col.r, col.g, col.b, alpha)
	var nx := floorf(lerpf(6.0, r.size.x * 0.5, clampf(share, 0.0, 1.0)) / UNIT) * UNIT
	var ny := floorf(lerpf(6.0, r.size.y * 0.5, clampf(share, 0.0, 1.0)) / UNIT) * UNIT
	for corner in [[r.position, Vector2(1, 1)], [Vector2(r.end.x, r.position.y), Vector2(-1, 1)], [Vector2(r.position.x, r.end.y), Vector2(1, -1)], [r.end, Vector2(-1, -1)]]:
		var at: Vector2 = corner[0]
		var s: Vector2 = corner[1]
		draw_rect(Rect2(minf(at.x, at.x + s.x * nx), minf(at.y, at.y + s.y * UNIT), nx, UNIT), c)
		draw_rect(Rect2(minf(at.x, at.x + s.x * UNIT), minf(at.y, at.y + s.y * ny), UNIT, ny), c)


func _draw_over(ci: Node2D) -> void:
	for c in chips:
		var px: float = c.get("px", UNIT)
		ci.draw_rect(Rect2((c["at"] / px).floor() * px, (c["size"] as Vector2) * px), c["col"])
	for f in flies:
		if int(f["i"]) >= players.size():
			continue
		# Out of the tile with a hop, a moment on the ground, then up in an arc to whoever won it.
		var t: float = f["t"]
		if t < 0.0:
			continue
		var at: Vector2
		if t < HOP:
			var k := t / HOP
			at = (f["from"] as Vector2).lerp(f["spot"], k) + Vector2(0, -12.0 * sin(k * PI))
		elif t < HOP + float(f["wait"]):
			at = f["spot"]
		else:
			var k := clampf((t - HOP - float(f["wait"])) / FLY, 0.0, 1.0)
			var to: Vector2 = players[int(f["i"])].global_position + Vector2(0, -10)
			at = (f["spot"] as Vector2).lerp(to, k * k) + Vector2(0, -30.0 * sin(k * PI))
		if Rarity.fly(ci, str(f["item"]), at):
			continue
		var name := "drop_" + str(f["item"])
		_sprite(ci, name, ((at / UNIT).floor() - (_sprite_size(name) * 0.5).floor()) * UNIT, UNIT)


## One picture off the tool sheet, its top left corner at `at`. `px` is the size of one art pixel there.
func _sprite(ci: CanvasItem, name: String, at: Vector2, px: float, tint := Color.WHITE) -> Vector2:
	var info: Dictionary = boxes.get(name, {})
	var box: Array = info.get("box", [])
	if _tex(info) == null or box.size() != 4:
		return ItemArt.draw(ci, name, at, px, tint)      # (the bars' pictures are on the loot art's sheet)
	var size := Vector2(float(box[2]), float(box[3]))
	ci.draw_texture_rect_region(_tex(info), Rect2(at, size * px), Rect2(box[0], box[1], box[2], box[3]), tint)
	return size


## The sheet a tool picture is on: the basic tools', the tin and copper ones' or the bronze ones'.
func _tex(info: Dictionary) -> Texture2D:
	if bool(info.get("bronze", false)):
		return bronze_sheet
	if bool(info.get("iron", false)):
		return iron_sheet
	if bool(info.get("steel", false)):
		return steel_sheet
	return metal_sheet if bool(info.get("metal", false)) else sheet


## The picture of player h's tool of this kind ("hand" or "belt"): its make's own ("hand_tin_pickaxe"), or the basic
## one where there is none (the mallet, bronze).
func _pic(h: Hand, kind: String, tool: String) -> String:
	var make := look_of(str(h.belt.get(tool, "basic")))
	var own := "%s_%s_%s" % [kind, make, tool]
	return own if make != "basic" and boxes.has(own) else "%s_%s" % [kind, tool]


## What player i's tool of this kind is called: "Shoddy pickaxe" (Darren, 29 December 2026: "rename the basic tools to
## shoddy"; in the code and in saves that make stays "basic"), "Tin pickaxe". The Builder's Tool is of one make only.
func tool_name(i: int, tool: String) -> String:
	var make := str((hands[i] as Hand).belt.get(tool, "basic")) if i >= 0 and i < hands.size() else "basic"
	var plain := str(NAMES.get(tool, tool))
	if make == "" or tool == "mallet":
		return plain
	return "%s %s" % [SHODDY if make == "basic" else make.capitalize(), plain.to_lower()]


## What anything on player i's bar is called, a tool or a thing.
func word_of(i: int, what: String) -> String:
	return tool_name(i, what) if what in TOOLS else Bag.name_of(what)


## The make of player i's tool of this kind ("basic", "tin", ...; "" if they have none).
func make_of(i: int, tool: String) -> String:
	return str((hands[i] as Hand).belt.get(tool, "")) if i >= 0 and i < hands.size() else ""


## Gives player i a tool of this make, if it is better than the one they have (version 86: the anvil). Returns false,
## and changes nothing, if theirs is as good already. It takes the old one's slot on the bar; `from` is where in the world
## it was won, and it is seen flying from there to its slot (new_on_bar.gd).
func give_tool(i: int, tool: String, make: String, from := Vector2.INF) -> bool:
	if i < 0 or i >= hands.size() or not (tool in TOOLS) or not POWER.has(make):
		return false
	var h: Hand = hands[i]
	var now := str(h.belt.get(tool, ""))
	if now != "" and float(POWER.get(now, 1.0)) >= float(POWER[make]):
		return false
	news.add(i, tool, clock, from, _pic(h, "belt", tool) if now != "" else "")
	h.belt[tool] = make
	h.picked_at = clock
	return true


## Draws a tool picture by its name ("belt_tin_pickaxe") in the middle of `rect`, one art pixel to one pixel (the
## anvil's screen, version 86; the bar). It is the tool's painted icon where there is one: art/items/tool_tin_pickaxe_icon.png.
func draw_named(ci: CanvasItem, name: String, rect: Rect2, tint := Color.WHITE) -> void:
	var own := painted_tool(name)
	if own != "":
		ItemArt.draw_small(ci, own, rect, tint)
	else:
		_sprite(ci, name, (rect.position + (rect.size - _sprite_size(name)) * 0.5).floor(), 1.0, tint)


## The painted icon that stands for a belt picture ("" for none).
static func painted_tool(name: String) -> String:
	var its := name.trim_prefix("belt_")
	var own := "builders_tool" if its == "mallet" else "tool_" + (its if "_" in its else "plain_" + its)
	return own if ItemArt.painted(own) else ""


## How big a picture on the tool sheet is, in art pixels.
func _sprite_size(name: String) -> Vector2:
	var box: Array = boxes.get(name, {}).get("box", [])
	return Vector2(float(box[2]), float(box[3])) if box.size() == 4 else ItemArt.size(name)


## The tool in the hand of player i while it swings: drawn on the player's weapon layer (player.gd, tool_draw), in the
## player's own space. The pictures point up and are held at their `pivot`; the swing comes over the shoulder and
## down onto the work. The axe's blade leads, so its picture is turned over when the swing goes the other way.
func _draw_hand(layer: Node2D, i: int) -> void:
	var h: Hand = hands[i]
	if h.tool < 0:
		return
	var info: Dictionary = boxes.get(_pic(h, "hand", str(TOOLS[h.tool])), {})
	if h.swing < 0.0 or sheet == null or info.is_empty():
		return
	if not (players[i].tool_look as Dictionary).is_empty():
		return      # (the approved move's frame holds the tool and the hands: version 139)
	var side := 1.0 if h.dir.x >= 0.0 else -1.0
	var aim := h.dir.angle()
	var a: float
	var at := strike_at(swing_of(h))
	if h.swing < at:
		var t := h.swing / at
		a = aim + side * lerpf(RAISED, STRUCK_AT, t * t)
	else:
		# It springs back off the work and is carried up again for the next blow, so what it struck is seen at once
		# (its new crack, the pine leaning): a tool that lay on the tile after the blow hid them.
		var t := 1.0 - clampf((h.swing - at) / maxf(swing_of(h) - at, 0.001), 0.0, 1.0)
		a = aim + side * lerpf(RAISED, STRUCK_AT, t * t)
	var hand := HAND_PIVOT + Vector2.RIGHT.rotated(a) * HAND_RADIUS
	var box: Array = info["box"]
	var pivot: Array = info["pivot"]
	layer.draw_set_transform(hand, a + PI * 0.5, Vector2(-UNIT if side < 0.0 else UNIT, UNIT))
	layer.draw_texture_rect_region(_tex(info), Rect2(-float(pivot[0]), -float(pivot[1]), float(box[2]), float(box[3])), Rect2(box[0], box[1], box[2], box[3]))
	layer.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


# --- On the screen: the belt and the materials carried ---------------------------------------

func _head(text: String, pos: Vector2, col: Color, width := -1.0, align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	panel.draw_string(Art.font("Silkscreen-Regular"), pos, text.to_upper(), align, width, 8, col)


func _head_width(text: String) -> float:
	return ceilf(Art.font("Silkscreen-Regular").get_string_size(text.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x)


## Is the new look on (version 92: one player, the two bars side by side at the bottom centre)?
func fresh() -> bool:
	return Hud.fresh(players.size())


## Where player i's belt is drawn: above their swing path, at their side of the screen. In the new look (version
## 92): the row of slots on the equipment bar's plate, bottom centre.
func belt_rect(i: int) -> Rect2:
	var w := SLOT * float(HOTBAR) + 2.0 * float(HOTBAR - 1)
	if fresh():
		return Rect2(Hud.equip_slot(Hud.actives(players[i]), 0).position, Vector2(w, SLOT))
	var x := SIZE.x - MARGIN - w if i % 2 == 1 else MARGIN
	return Rect2(x, SIZE.y - 28.0 - 18.0 - SLOT, w, SLOT)


## The equipment bar's whole plate (the new look), or the old hotbar's backing.
func bar_plate(i: int) -> Rect2:
	if fresh():
		return Hud.equip_plate(Hud.actives(players[i]))
	var belt := belt_rect(i)
	return Rect2(belt.position - Vector2(4, 14), belt.size + Vector2(8, 18))


## Hotbar slot k of player i, on the screen.
func slot_rect(i: int, k: int) -> Rect2:
	var belt := belt_rect(i)
	return Rect2(belt.position + Vector2(float(k) * (SLOT + 2.0), 0.0), Vector2(SLOT, SLOT))


## Moves what is in slot `from` of player i's bar to slot `to` (both of the bar's own, 4 to 7). What was there
## changes places with it. False if either is the weapon's or a tool's slot, or `from` is empty.
func move_on(i: int, from: int, to: int) -> bool:
	var h: Hand = hands[i]
	if from < FIRST_ITEM or to < FIRST_ITEM or from >= HOTBAR or to >= HOTBAR:
		return false
	var a := str(h.items[from - FIRST_ITEM])
	if a == "":
		return false
	if from != to:
		h.items[from - FIRST_ITEM] = h.items[to - FIRST_ITEM]
		h.items[to - FIRST_ITEM] = a
	h.picked_at = clock
	return true


## The buttons, in words: what this player would press (two players' bars, which have words).
static func hint(pad: bool) -> String:
	return "X use   Select next" if pad else "Click use   C next"


## What the picked slot is called on the bar's line.
func slot_name(i: int) -> String:
	var h: Hand = hands[i]
	var what := slot_of(i, h.slot)
	if what == "":
		return "Empty slot"
	if h.slot == WEAPON_SLOT:
		return weapon_name(i)
	if h.tool >= 0:
		return tool_name(i, what)
	return Bag.name_of(what)


## What player i's weapon is called: its head part's name ("Iron broadsword"), as the Character page has it.
func weapon_name(i: int) -> String:
	if game != null and "builds" in game and i < game.builds.size() and game.builds[i] != null:
		var SwingBuild = load("res://scripts/weapon/swing_build.gd")
		return str(SwingBuild.head_part(game.builds[i].blade).get("name", "Weapon"))
	return "Weapon"


## Slot 1's picture: the very weapon player i has, small, from its own parts (version 177: bar_weapon.gd), taken off or not. If
## a part of it has no picture in the new look, the Art builder's bar icon of its kind (version 97: art/items/
## belt_weapon_<kind>.png), and the HUD's glyph after that.
func _draw_weapon_slot(ci: CanvasItem, i: int, r: Rect2, tint: Color) -> void:
	if BarWeapon.draw(ci, weapon_parts(i), r, tint):
		return
	var kind := weapon_kind(i)
	var pic := Art.texture("items/belt_weapon_%s.png" % kind)
	if pic == null:
		pic = Art.texture("hud/weapon_%s.png" % kind)
	if pic != null:
		ci.draw_texture(pic, (r.position + (r.size - pic.get_size()) * 0.5).floor(), tint)


## What player i's weapon is made of, as player.gd's `weapon` says it (which is empty while the weapon is taken off).
func weapon_parts(i: int) -> Dictionary:
	var b = game.builds[i] if game != null and "builds" in game and i < game.builds.size() else null
	return {"weapon": b.weapon(), "blade": b.blade, "grip": b.grip, "pommel": b.pommel, "arrows": b.arrows} if b != null else players[i].weapon


## The kind of weapon player i has ("sword", "bow", "hammer", "staff"), taken off or not.
func weapon_kind(i: int) -> String:
	if game != null and "builds" in game and i < game.builds.size() and game.builds[i] != null:
		return str(game.builds[i].weapon())
	return str(players[i].weapon.get("weapon", "sword"))


## What has just come in: how much room its picture takes beside its number, and the picture, its corner at `at` (a painted one is
## twenty dots, the old ones sixteen).
func _new_w(item: String) -> float:
	return 21.0 if ItemArt.painted(item) else 17.0


func _draw_new(item: String, at: Vector2) -> void:
	if ItemArt.painted(item):
		ItemArt.draw_small(panel, item, Rect2(at - Vector2(0, 2), Vector2(20, 20)), _f(Color.WHITE))
	elif FarmWork.takes(item) or Traces.MARK in item:
		ItemArt.draw_small(panel, item, Rect2(at, Vector2(16, 16)), _f(Color.WHITE))
	else:
		_sprite(panel, "item_" + item, at, 1.0, _f(Color.WHITE))


## How long what you win shows beside the hotbar (version 70: the hotbar takes the room the counts had, so they show
## only for a moment after more comes in; the inventory always has them).
const SHOW_GAINED := 4.0
const HIDE_UNDER := 0.3            # how much of the hotbar shows while an enemy in a fight is under it
var _fade := 1.0

func _draw_hud() -> void:
	if fresh():
		_draw_fresh()
		return
	for i in hands.size():
		var p = players[i]
		if not is_instance_valid(p) or p.is_down:
			continue
		var h: Hand = hands[i]
		var right := i % 2 == 1
		var belt := belt_rect(i)
		var name := slot_name(i)
		var words := hint(p.input.on_pad())
		# What has just come in, beside the hotbar: a picture and how many there are now.
		var held: Array = []
		var bag_w := 0.0
		for item in h.bag.listed():
			if clock - float(h.gained.get(item, -99.0)) < SHOW_GAINED and not item in h.items:
				held.append(item)
				bag_w += _new_w(item) + _head_width(str(h.bag.count(item))) + 5.0
		var words_w := _head_width(name) + 10.0 + _head_width(words)
		var back := Rect2(belt.position - Vector2(4, 14), Vector2(maxf(belt.size.x, words_w) + 8.0, belt.size.y + 18.0))
		if right:
			back.position.x = belt.end.x + 4.0 - back.size.x
		var x := back.end.x + 4.0 if not right else back.position.x - 4.0 - bag_w
		var mats := Rect2(x - 3.0, belt.position.y - 1.0, bag_w + 2.0, SLOT + 2.0)
		# No panel covers an enemy in a fight (the project's review of version 69): while one that is after
		# somebody stands under it, the hotbar fades to HIDE_UNDER and comes back when it has gone.
		var under := false
		if game != null and "folk" in game and game.folk != null:
			var boxes: Array = game.folk.foe_boxes()
			under = game.folk._covers(back, boxes) or (not held.is_empty() and game.folk._covers(mats, boxes))
		h.fade = move_toward(h.fade, HIDE_UNDER if under else 1.0, 0.08)
		_fade = h.fade
		panel.draw_rect(back, _f(Art.shade(SHADE)))
		# The picked slot's name, and the two buttons.
		var lit := clampf(1.0 - (clock - h.picked_at) / 0.5, 0.0, 1.0)
		var line := belt.position.y - 4.0
		_head(name, Vector2(back.position.x + 4.0, line), _f(INK.lerp(AMBER, lit)), back.size.x - 8.0, HORIZONTAL_ALIGNMENT_RIGHT if right else HORIZONTAL_ALIGNMENT_LEFT)
		_head(words, Vector2(back.position.x + 4.0, line), _f(DIM), back.size.x - 8.0, HORIZONTAL_ALIGNMENT_LEFT if right else HORIZONTAL_ALIGNMENT_RIGHT)
		# The slots: the picked one framed in amber, the others dimmed; each with its key, and a thing with how many.
		var silk := Art.font("Silkscreen-Regular")
		for k in HOTBAR:
			var r := slot_rect(i, k)
			var on: bool = k == h.slot
			panel.draw_rect(r, _f(PLATE))
			panel.draw_rect(Rect2(r.position + Vector2(0.5, 0.5), r.size - Vector2(1, 1)), _f(AMBER if on else FAINT), false, 1.0)
			if on:
				panel.draw_rect(Rect2(r.position + Vector2(1.5, 1.5), r.size - Vector2(3, 3)), _f(Color(AMBER.r, AMBER.g, AMBER.b, 0.35 + 0.5 * lit)), false, 1.0)
			var what := slot_of(i, k)
			var tint := _f(Color.WHITE if on else Color(0.55, 0.55, 0.6))
			if k == WEAPON_SLOT:
				if what != "":
					_draw_weapon_slot(panel, i, r, tint)
			elif k < FIRST_ITEM:
				if what != "":
					draw_named(panel, _pic(h, "belt", what), r, tint)
			elif what != "":
				var n := h.bag.count(what)
				ItemArt.draw_small(panel, what, r, tint if n > 0 else _f(Color(0.4, 0.4, 0.45)))
				_draw_wait(panel, h, what, r)
				var fresh := clampf(1.0 - (clock - float(h.gained.get(what, -9.0))) / 0.7, 0.0, 1.0)
				if silk != null:
					panel.draw_string(silk, Vector2(r.position.x, r.end.y - 1.0), str(n), HORIZONTAL_ALIGNMENT_RIGHT, SLOT - 1.0, 8, _f((INK if n > 0 else FAINT).lerp(AMBER, fresh)))
			if silk != null and not p.input.on_pad():
				panel.draw_string(silk, r.position + Vector2(2, 7), str(k + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 8, _f(AMBER if on else FAINT))
		# What has just come in, lit for a moment.
		if not held.is_empty():
			panel.draw_rect(mats, _f(Art.shade(SHADE)))
		for item in held:
			var n := str(h.bag.count(item))
			var fresh := clampf(1.0 - (clock - float(h.gained.get(item, -9.0))) / 0.7, 0.0, 1.0)
			_draw_new(item, Vector2(x, belt.position.y + 2.0))
			_head(n, Vector2(x + _new_w(item), belt.position.y + SLOT * 0.5 + 4.0), _f(INK.lerp(AMBER, fresh)))
			x += _new_w(item) + _head_width(n) + 5.0
		news.draw(self, panel, i, clock, h.fade)
	_fade = 1.0


## A colour as the hotbar being drawn shows it (faded while an enemy in a fight is under it).
func _f(c: Color) -> Color:
	return Color(c.r, c.g, c.b, c.a * _fade)


# --- The equipment bar (version 92) ------------------------------------------------------------
# Darren, 1 December 2026: "I want a clean ability bar and equipment bar at the bottom next to each other and when I
# open inventory the equipment bar is at the bottom that you can swap items in and out of". The hotbar on a plate of
# the ability bar's height, left of it (hud.gd has the sizes), with no words on it. ONE RULE FOR BUTTONS ON BOTH BARS:
# the button under a thing uses it. So the use button is under the picked slot and moves with the pick (since version
# 96 the attack button, X or a click: it was LT or F), and the button that picks the next slot (Select, or C) is at the
# bar's end with a small arrow. Slot 1 is the weapon (version 96), shown by the HUD's glyph of its kind.

const GAINED_ABOVE := 5.0          # what has just come in shows this far above the bar's plate

func _draw_fresh() -> void:
	var mine: int = mini(Hud.lead(), players.size() - 1)
	var p = players[mine]
	var hud = game.hud if game != null and "hud" in game else null
	if not is_instance_valid(p) or p.is_down:
		if hud != null:
			hud.bottom_fade = 1.0
		return
	var h: Hand = hands[mine]
	var n: int = Hud.actives(p)
	var plate: Rect2 = Hud.equip_plate(n)
	# What has just come in, over the bar: a picture and how many there are now.
	var held: Array = []
	var bag_w := 0.0
	for item in h.bag.listed():
		if clock - float(h.gained.get(item, -99.0)) < SHOW_GAINED and not item in h.items:
			held.append(item)
			bag_w += _new_w(item) + _head_width(str(h.bag.count(item))) + 5.0
	var mats := Rect2(plate.position.x, plate.position.y - GAINED_ABOVE - (SLOT + 2.0), bag_w + 5.0, SLOT + 2.0)
	# No panel covers an enemy in a fight: while one that is after somebody stands under the two bars, they fade.
	var under := false
	if game != null and "folk" in game and game.folk != null:
		var boxes: Array = game.folk.foe_boxes()
		var both: Rect2 = plate.merge(Hud.ability_plate(n)) if n > 0 else plate
		under = game.folk._covers(both, boxes) or (not held.is_empty() and game.folk._covers(mats, boxes))
	h.fade = move_toward(h.fade, HIDE_UNDER if under else 1.0, 0.08)
	if hud != null:
		hud.bottom_fade = h.fade
	if Hud.belt_up:
		return                    # (version 141: the open satchel's belt is the bar; nothing of this one shows under it)
	_fade = h.fade
	draw_bar(panel, mine)
	if not held.is_empty():
		panel.draw_rect(mats, _f(Art.shade(SHADE)))
	var x := mats.position.x + 3.0
	for item in held:
		var count := str(h.bag.count(item))
		var fresh_in := clampf(1.0 - (clock - float(h.gained.get(item, -9.0))) / 0.7, 0.0, 1.0)
		_draw_new(item, Vector2(x, mats.position.y + 3.0))
		_head(count, Vector2(x + _new_w(item), mats.position.y + SLOT * 0.5 + 5.0), _f(INK.lerp(AMBER, fresh_in)))
		x += _new_w(item) + _head_width(count) + 5.0
	news.draw(self, panel, mine, clock, h.fade)
	_fade = 1.0


## Above here nothing of player i's bar is drawn (the inventory's nudge goes over it).
func bar_top(i: int) -> float:
	if not fresh():
		return belt_rect(i).position.y - 14.0
	var h: Hand = hands[i]
	for item in h.bag.listed():
		if clock - float(h.gained.get(item, -99.0)) < SHOW_GAINED and not item in h.items:
			return bar_plate(i).position.y - GAINED_ABOVE - (SLOT + 2.0)
	return bar_plate(i).position.y


## The equipment bar of player i, drawn on `ci` (the HUD's own panel, or the open inventory's screen, where it stays
## lit). `hints`: the two buttons under it.
func draw_bar(ci: CanvasItem, i: int, hints := true) -> void:
	var p = players[i]
	var h: Hand = hands[i]
	var n: int = Hud.actives(p)
	var plate: Rect2 = Hud.equip_plate(n)
	var pad: bool = p.input.on_pad()
	# THE NO-PLATES LOOK (version 135; the build kit's screens/hud.png): soft rounded slots on the world, the picked
	# one in the pale gold cursor, the slot's number small in its corner, the buttons in pale stone.
	var lit := clampf(1.0 - (clock - h.picked_at) / 0.5, 0.0, 1.0)
	var fade := _f(Color.WHITE).a
	for k in HOTBAR:
		var r: Rect2 = Hud.equip_slot(n, k)
		var on: bool = k == h.slot
		Plain.hud_slot(ci, r, fade)
		if on:
			Plain.cursor(ci, r, Color(Plain.SEL, fade))
			if lit > 0.0:
				Plain.box(ci, r, 8, _f(Color(Plain.SEL.r, Plain.SEL.g, Plain.SEL.b, 0.25 * lit)))
		var tint := _f(Color.WHITE if on else Color(0.75, 0.75, 0.75))
		draw_slot(ci, i, k, r, tint)
		Plain.text(ci, r.position + Vector2(1.5, -0.5), str(k + 1), "small", _f(Color(Plain.DIM, 170.0 / 255.0)), HORIZONTAL_ALIGNMENT_LEFT, -1.0, false)        # (over the picture: a built piece's is a full square)
	if not hints:
		return
	var use := use_rect(i)
	var next := next_rect(i)
	var foot := plate.end.y - 3.0
	Plain.prompt(ci, use_button(pad), Vector2(use.get_center().x, foot), _f(Color.WHITE))
	Plain.prompt(ci, "pad_select" if pad else "c", Vector2(next.get_center().x, foot), _f(Color(0.8, 0.8, 0.8)))
	# A small arrow after it: the next one.
	var ax := next.end.x + 2.0
	var ay := next.position.y + floorf(next.size.y * 0.5) - 3.0
	for step in 3:
		ci.draw_rect(Rect2(ax + float(step), ay + float(step), 1.0, 5.0 - 2.0 * float(step)), _f(Plain.DIM))


## A potion's wait for the next one, on its slot: the dark wedge an ability has, and the seconds left.
func _draw_wait(ci: CanvasItem, h: Hand, what: String, r: Rect2) -> void:
	if what != "potion" or h.drink_wait <= 0.0:
		return
	var wedge: PackedVector2Array = Hud.wait_wedge(r.grow(-1.0), 1.0 - h.drink_wait / maxf(float(POTION_WAIT), 0.1))
	if wedge.size() >= 3:
		ci.draw_colored_polygon(wedge, _f(Color(0.02, 0.02, 0.03, 0.66)))
	Plain.text(ci, r.position + Vector2(0, floorf(r.size.y * 0.5) - 5.0), str(ceili(h.drink_wait)), "caps", _f(Plain.CREAM), HORIZONTAL_ALIGNMENT_CENTER, r.size.x)


## What is in slot k of player i's bar, drawn in `r` (a slot's size): the weapon's glyph, a tool, or a thing and how
## many of it there are. (Version 141: on its own, so that the open satchel's belt draws the same things in its loops.)
func draw_slot(ci: CanvasItem, i: int, k: int, r: Rect2, tint: Color) -> void:
	var h: Hand = hands[i]
	var what := slot_of(i, k)
	if what == "":
		return
	if k == WEAPON_SLOT:
		_draw_weapon_slot(ci, i, r, tint)
	elif k < FIRST_ITEM:
		var still := news.still(i, what, clock)      # (the old one, until the new one lands in the slot)
		draw_named(ci, _pic(h, "belt", what) if still.is_empty() else str(still[0]), r, tint)
	else:
		var count := h.bag.count(what)
		# (A pixel to the left of the slot's middle, as the mock-up has it: room for the count.)
		ItemArt.draw_small(ci, what, Rect2(r.position - Vector2(1, 0), r.size), _f(Color.WHITE) if count > 0 else _f(Color(0.4, 0.4, 0.45)))
		_draw_wait(ci, h, what, r)
		var fresh_in := clampf(1.0 - (clock - float(h.gained.get(what, -9.0))) / 0.7, 0.0, 1.0)
		if what == FarmWork.HOE:
			return
		if what == FarmWork.CAN:
			FarmWork.draw_water(ci, r, float(h.water) / maxf(float(farm.HOLDS) if farm != null else 10.0, 1.0), _fade, fresh_in)
			return
		Plain.text(ci, Vector2(r.position.x, r.end.y - 9.0), str(count), "small", _f((Plain.CREAM if count > 0 else Plain.DIM).lerp(AMBER, fresh_in)), HORIZONTAL_ALIGNMENT_RIGHT, SLOT - 1.0)


static func _prompt_size(name: String) -> Vector2:
	var got: Array = Hud.prompt_piece(name)
	return (got[1] as Rect2).size if not got.is_empty() else Vector2(14, 14)


## The button that uses what is in the hand: the attack button (version 96; it was LT or F). The cave's pictures of it.
static func use_button(pad: bool) -> String:
	return "pad_x" if pad else "mouse_left"


## Where the use button stands on player i's equipment bar: under the picked slot.
func use_rect(i: int) -> Rect2:
	var p = players[i]
	var n: int = Hud.actives(p)
	var plate: Rect2 = Hud.equip_plate(n)
	var size := _prompt_size(use_button(p.input.on_pad()))
	var slot: Rect2 = Hud.equip_slot(n, (hands[i] as Hand).slot)
	var x := maxf(slot.position.x + 10.0 - floorf(size.x * 0.5), plate.position.x + 3.0)
	return Rect2(x, plate.end.y - 3.0 - size.y, size.x, size.y)


## Where the button that picks the next slot stands: at the bar's end (with its arrow after it), or at its start
## while the use button is under one of the last slots and would stand on it.
func next_rect(i: int) -> Rect2:
	var p = players[i]
	var plate: Rect2 = Hud.equip_plate(Hud.actives(p))
	var size := _prompt_size("pad_select" if p.input.on_pad() else "c")
	var at_end := Rect2(plate.end.x - 4.0 - 6.0 - size.x, plate.end.y - 3.0 - size.y, size.x, size.y)
	if not at_end.grow_individual(2.0, 0.0, 6.0, 0.0).intersects(use_rect(i)):
		return at_end
	return Rect2(plate.position.x + 4.0, at_end.position.y, size.x, size.y)

