extends RefCounted
## BASE BUILDING'S PIECES (version 143): what can be built, as plain data, and the thin wall's rule.
## Nothing here knows the game: build.gd (placing, taking down, saving), build_art.gd (a wall tile's picture),
## build_paint.gd (floors, and the ground round the walls, painted into the land on the painting threads), tools.gd (the bar) and
## stations.gd (the recipes) all read it.
##
## The Bible (Items doc, "Building and homes"): there is no build mode. Walls, floors, doors, torches and furniture are
## ITEMS, made at the workbench, put on the bar and placed on the aimed tile; the Builder's Tool takes a placed piece
## down and it comes back as its item.
##
## ALL OF ITS PICTURES ARE STAND-INS (Darren, 22 December 2026: "All art we make here are standins unless I say
## otherwise"), from the art threads' hand-offs, copied by tools/new_art/cut_build.py into art/build/.

const T := 40                     # a tile, in the pictures' pixels
const FH := 56                    # a wall's face
const TH := 12                    # a wall's thickness (Darren, 22 December: "Walls are good and yes I want it like this")
const BX0 := 14                   # an upright wall's columns in its tile: BX0 to BX1 - 1
const BX1 := 26
const SIZE := 768                 # LandMap.SIZE (a tile's number is y * SIZE + x)

# What a tile's entry in `walled` says (LandMap.walled: tile number -> one of these).
const WOOD := 1                   # a wooden wall
const STONE := 2                  # a stone wall
const DOOR := 3                   # the wooden door in a wall running left to right (its tile keeps the wall's top as a lintel)
const SIDE_DOOR := 4              # the wooden door in a wall running up the screen (seen end on)
const OAK := 5                    # an oak wall bound in iron (the better workbench's, 31 December 2026)
const MATS := [WOOD, STONE, OAK]  # what a wall is made of
# What a tile's entry in `laid` (floors) and `clad` (walls on standing rock) says: WOOD or STONE.

## Every piece: the item's id -> what it is. "kind": wall (on open ground, or on standing rock beside it), floor,
## door, torch, thing (furniture and lights that stand on a tile), station. "size": the tiles a thing takes, from the
## aimed tile to the right and down. "solid": [w, h] in picture pixels, what stops you at its foot (none: walked over).
## "block": the enemies' way-finding goes round its tiles. "foot": where its picture's foot point stands, in picture
## pixels from the aimed tile's top left corner. "pic": its picture in art/build/. "flat": it lies on the ground, under
## everybody ("under": and under the other flat things). "light": it is a light (reach in the map's pixels, 16 to a tile). "floor": it stands only on a floor.
## "shade": how wide its shadow is where nothing of it stops you. "item": what it is in the bag, where that is not its own id.
## "small": it also stands on a table; "holds": where on this piece's top one stands, for each of its tiles, in picture pixels from its first tile.
const PIECES := {
	"wall_wood": {"kind": "wall", "mat": WOOD},
	"wall_stone": {"kind": "wall", "mat": STONE},
	"floor_plank": {"kind": "floor", "mat": WOOD},
	"floor_stone": {"kind": "floor", "mat": STONE},
	"door_wood": {"kind": "door"},
	"wall_torch": {"kind": "torch", "light": 46.0},
	"tin_lantern": {"kind": "thing", "size": [1, 1], "pic": "tin_lantern_lit", "foot": [20, 30], "at": [6, 18], "shade": 9, "light": 46.0, "small": true},
	"table": {"kind": "thing", "size": [2, 1], "pic": "table", "foot": [40, 36], "at": [35, 49], "solid": [62, 16], "block": true, "holds": [[22, 4], [58, 4]]},
	"chair": {"kind": "thing", "size": [1, 1], "pic": "chair_front", "back": "chair_back", "foot": [20, 32], "at": [9, 30], "solid": [14, 8]},
	"bed": {"kind": "thing", "size": [1, 2], "pic": "bed", "foot": [20, 78], "at": [20, 79], "solid": [34, 64], "block": true, "sleep": 480.0},
	"bedroll": {"kind": "thing", "size": [1, 2], "pic": "bedroll", "foot": [20, 73], "at": [23, 65], "flat": true, "sleep": 240.0},
	"workbench": {"kind": "station"},
	"smelter": {"kind": "station"},
	"anvil": {"kind": "station"},
	"goat_rug": {"kind": "thing", "size": [2, 1], "pic": "goat_rug", "foot": [40, 47], "at": [38, 53], "flat": true, "under": true},   # (Pip's: helpers.gd)
	# Potions (brews.gd): the stand opens its own screen, the well fills bottles.
	"brewing_stand": {"kind": "thing", "size": [1, 1], "pic": "brewing_stand", "snowy": "brewing_stand_snow", "foot": [20, 34], "at": [25, 64], "solid": [44, 16], "block": true},
	"well": {"kind": "thing", "size": [2, 1], "pic": "well", "foot": [40, 37], "at": [34, 71], "solid": [58, 26], "block": true},
	# The Delver's Field Anvil (delver.gd): it comes with the perk, so it is no item and gives none back ("gift").
	"field_anvil": {"kind": "thing", "size": [1, 1], "pic": "field_anvil", "foot": [20, 33], "at": [15, 31], "solid": [30, 12], "block": true, "gift": true},
	# Raw stone (version 172): not made and no item of its own, the stone in the bag put back into the land as rock.
	"stone": {"kind": "rock"},
	# A torch stuck in open ground (version 173, build_lights.gd): in the bag it is the wall torch.
	"ground_torch": {"kind": "thing", "size": [1, 1], "pic": "ground_torch_0", "foot": [20, 30], "at": [4, 35], "shade": 5, "light": 46.0, "item": "wall_torch"},
	# The crafting stations made better where they stand (station_steps.gd): pieces of their own, never made in the hand.
	"workbench_2": {"kind": "station"},
	"smelter_2": {"kind": "station"},
	"anvil_2": {"kind": "station"},
	"brewing_stand_2": {"kind": "thing", "size": [1, 1], "pic": "brewing_stand_2", "snowy": "brewing_stand_2_snow", "foot": [20, 34], "at": [25, 78], "solid": [44, 16], "block": true},
	# What the better workbench builds: oak bound in iron (the fence and its gate: build_fence.gd).
	"wall_oak": {"kind": "wall", "mat": OAK},
	"door_oak": {"kind": "door"},
	"fence_oak": {"kind": "thing", "size": [1, 1], "pic": "fence_oak_0", "foot": [20, 30], "at": [20, 65], "shade": 9, "block": true, "fence": "fence"},
	"gate_oak": {"kind": "thing", "size": [1, 1], "pic": "gate_oak", "foot": [20, 30], "at": [20, 65], "shade": 9, "block": true, "fence": "gate"},
}
## The same ids, in the order the workbench lists them (then the stations, and the goat-hide rug for Pip).
const ITEMS := ["wall_wood", "wall_stone", "floor_plank", "floor_stone", "door_wood", "wall_torch", "tin_lantern", "table", "chair", "bed", "bedroll",
	"workbench", "smelter", "anvil", "goat_rug", "brewing_stand", "well", "workbench_2", "smelter_2", "anvil_2", "brewing_stand_2",
	"wall_oak", "door_oak", "fence_oak", "gate_oak"]


static func has(id: String) -> bool:
	return PIECES.has(id)


static func kind_of(id: String) -> String:
	return str((PIECES.get(id, {}) as Dictionary).get("kind", ""))


## Is it built in a row, one beside another (the held button goes on, and nobody bends to put each one down)?
static func runs(id: String) -> bool:
	return kind_of(id) in ["wall", "floor", "rock"] or str((PIECES.get(id, {}) as Dictionary).get("fence", "")) == "fence"


## The item a wall (on open ground or on rock) or a floor of this material gives back.
static func wall_item(mat: int) -> String:
	return "wall_stone" if mat == STONE else ("wall_oak" if mat == OAK else "wall_wood")


static func floor_item(mat: int) -> String:
	return "floor_stone" if mat == STONE else "floor_plank"


static func key(x: int, y: int) -> int:
	return y * SIZE + x


## What a tile of `walled` holds besides its piece (added to the numbers above):
const TURN_AC := 8                # turned by hand: left to right
const TURN_UP := 16               # turned by hand: up and down the screen
const LEAN_UP := 32               # with no wall beside it, it stands up and down (rock above and below it: build.gd `_lean`)
const ON_ROCK := 64               # it stands on standing rock (a wall put on a rock tile: the tile stays rock)
# The sides of a tile, as bits, and the way to each.
const N := 1
const E := 2
const S := 4
const W := 8
const WAYS := {N: [0, -1], E: [1, 0], S: [0, 1], W: [-1, 0]}
const BACK := {N: S, E: W, S: N, W: E}


static func code(walled: Dictionary, x: int, y: int) -> int:
	return int(walled.get(y * SIZE + x, 0))


## The piece itself: 0 nothing, WOOD, STONE, OAK, DOOR or SIDE_DOOR.
static func piece(walled: Dictionary, x: int, y: int) -> int:
	return int(walled.get(y * SIZE + x, 0)) & 7


## The sides a piece was turned to by hand (a door always has its own two; 0: it joins whatever stands beside it).
static func _own(c: int) -> int:
	if c & 7 == DOOR or c & TURN_AC:
		return E | W
	if c & 7 == SIDE_DOOR or c & TURN_UP:
		return N | S
	return 0


## Do the tops of the pieces `a` and `b` meet, `b` standing on side `way` of `a`? A wall nobody turned joins every wall
## beside it; two that were turned join when one of them points at the other. A door seen end on joins only the walls
## above and below it.
static func joins(a: int, b: int, way: int) -> bool:
	if a & 7 == 0 or b & 7 == 0:
		return false
	if (a & 7 == SIDE_DOOR or b & 7 == SIDE_DOOR) and way & (E | W):
		return false
	var oa := _own(a)
	var ob := _own(b)
	return oa == 0 or ob == 0 or oa & way != 0 or ob & int(BACK[way]) != 0


## The sides the wall on tile (x, y) runs to (bits N, E, S, W): to every piece it joins; with one or none, straight on
## through its tile. One turned by hand keeps its own two ends, but for a loose one at a corner.
static func arms(walled: Dictionary, x: int, y: int) -> int:
	var c := code(walled, x, y)
	var met := 0
	var n := 0
	for way: int in WAYS:
		if joins(c, code(walled, x + int(WAYS[way][0]), y + int(WAYS[way][1])), way):
			met |= way
			n += 1
	var own := _own(c)
	if own != 0:
		return met if n >= 2 and met & own != 0 and c & 7 != DOOR else met | own
	if n == 0:
		return N | S if c & LEAN_UP else E | W
	if n == 1:
		return N | S if met & (N | S) else E | W
	return met


## THE THIN WALL: what of its tile a wall at (x, y) stands on, as the first row it stands on (it goes on to the tile's
## bottom; T: none) in the tile's left columns, its middle ones (BX0 to BX1 - 1) and its right ones.
## A wall running left to right is the tile's bottom TH rows; one running up the screen is its middle columns, down to
## the tile's bottom. Four walls in a square are filled between them.
static func shape(walled: Dictionary, x: int, y: int) -> Array:
	var a := arms(walled, x, y)
	var level := T - TH
	var out := [level if a & W else T, 0 if a & N else (level if a & (E | W) else 0), level if a & E else T]
	if a & N:
		for side: Array in [[W, -1, 0], [E, 1, 2]]:
			if a & int(side[0]) and arms(walled, x, y - 1) & int(side[0]) and arms(walled, x + int(side[1]), y) & N \
					and piece(walled, x + int(side[1]), y - 1) != 0:
				out[int(side[2])] = 0
	return out


## Which of the three parts of a tile's columns column `cx` is in.
static func part(cx: int) -> int:
	return 0 if cx < BX0 else (1 if cx < BX1 else 2)


## In which of those parts the wall goes on into the tile below (so no face shows there).
static func goes_on(walled: Dictionary, x: int, y: int) -> Array:
	var below := piece(walled, x, y + 1)
	if below == 0 or below == SIDE_DOOR:
		return [false, false, false]
	var s := shape(walled, x, y + 1)
	return [int(s[0]) == 0, int(s[1]) == 0, int(s[2]) == 0]


## Does this wall run up and down only (no part of it shows its face from side to side)?
static func upright(walled: Dictionary, x: int, y: int) -> bool:
	return arms(walled, x, y) & (E | W) == 0


## A wall's or a door's material: its own, else the wall's beside it, else wood.
static func mat_of(walled: Dictionary, x: int, y: int) -> int:
	var c := piece(walled, x, y)
	if c in MATS:
		return c
	for d in [[-1, 0], [1, 0], [0, -1], [0, 1]]:
		var o := piece(walled, x + int(d[0]), y + int(d[1]))
		if o in MATS:
			return o
	return WOOD


## A number from three (the painter's own hash: the same pixel comes out the same in every chunk and every time).
static func hash3(a: int, b: int, c: int) -> int:
	var h := (a * 73856093) ^ (b * 19349663) ^ (c * 83492791)
	h = (h ^ (h >> 13)) * 1274126177
	return (h ^ (h >> 16)) & 0x7fffffff
