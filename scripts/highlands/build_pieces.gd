extends RefCounted
## BASE BUILDING'S PIECES (version 143): what can be built, as plain data, and the thin wall's rule.
## Nothing here knows the game: build.gd (placing, taking down, saving), build_art.gd (a wall tile's picture),
## build_paint.gd (floors and rock coverings painted into the land, on the painting threads), tools.gd (the bar) and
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
# What a tile's entry in `laid` (floors) and `clad` (coverings on rock) says: WOOD or STONE.

## Every piece: the item's id -> what it is. "kind": wall (on open ground a wall, on standing rock a covering), floor,
## door, torch, thing (furniture and lights that stand on a tile), station. "size": the tiles a thing takes, from the
## aimed tile to the right and down. "solid": [w, h] in picture pixels, what stops you at its foot (none: walked over).
## "block": the enemies' way-finding goes round its tiles. "foot": where its picture's foot point stands, in picture
## pixels from the aimed tile's top left corner. "pic": its picture in art/build/. "flat": it lies on the ground, under
## everybody ("under": and under the other flat things). "light": it is a light (reach in the map's pixels, 16 to a tile). "floor": it stands only on a floor.
const PIECES := {
	"wall_wood": {"kind": "wall", "mat": WOOD},
	"wall_stone": {"kind": "wall", "mat": STONE},
	"floor_plank": {"kind": "floor", "mat": WOOD},
	"floor_stone": {"kind": "floor", "mat": STONE},
	"door_wood": {"kind": "door"},
	"wall_torch": {"kind": "torch", "light": 46.0},
	"tin_lantern": {"kind": "thing", "size": [1, 1], "pic": "tin_lantern_lit", "foot": [20, 30], "at": [6, 18], "solid": [9, 6], "light": 40.0, "floor": true},
	"table": {"kind": "thing", "size": [2, 1], "pic": "table", "foot": [40, 36], "at": [35, 49], "solid": [62, 16], "block": true},
	"chair": {"kind": "thing", "size": [1, 1], "pic": "chair_front", "back": "chair_back", "foot": [20, 32], "at": [9, 30], "solid": [14, 8]},
	"bed": {"kind": "thing", "size": [1, 2], "pic": "bed", "foot": [20, 78], "at": [20, 79], "solid": [34, 64], "block": true, "sleep": 480.0},
	"bedroll": {"kind": "thing", "size": [1, 2], "pic": "bedroll", "foot": [20, 73], "at": [23, 65], "flat": true, "sleep": 240.0},
	"workbench": {"kind": "station"},
	"smelter": {"kind": "station"},
	"anvil": {"kind": "station"},
	"goat_rug": {"kind": "thing", "size": [2, 1], "pic": "goat_rug", "foot": [40, 47], "at": [38, 53], "flat": true, "under": true},   # (Pip's: helpers.gd)
	# Potions (brews.gd): the stand opens its own screen, the well fills bottles.
	"brewing_stand": {"kind": "thing", "size": [1, 1], "pic": "brewing_stand", "foot": [20, 34], "at": [25, 64], "solid": [44, 16], "block": true},
	"well": {"kind": "thing", "size": [2, 1], "pic": "well", "foot": [40, 37], "at": [34, 71], "solid": [58, 26], "block": true},
	# The Delver's Field Anvil (delver.gd): it comes with the perk, so it is no item and gives none back ("gift").
	"field_anvil": {"kind": "thing", "size": [1, 1], "pic": "field_anvil", "foot": [20, 33], "at": [15, 31], "solid": [30, 12], "block": true, "gift": true},
}
## The same ids, in the order the workbench lists them (then the stations, and the goat-hide rug for Pip).
const ITEMS := ["wall_wood", "wall_stone", "floor_plank", "floor_stone", "door_wood", "wall_torch", "tin_lantern", "table", "chair", "bed", "bedroll",
	"workbench", "smelter", "anvil", "goat_rug", "brewing_stand", "well"]


static func has(id: String) -> bool:
	return PIECES.has(id)


static func kind_of(id: String) -> String:
	return str((PIECES.get(id, {}) as Dictionary).get("kind", ""))


## The item a wall, a covering or a floor of this material gives back.
static func wall_item(mat: int) -> String:
	return "wall_stone" if mat == STONE else "wall_wood"


static func floor_item(mat: int) -> String:
	return "floor_stone" if mat == STONE else "floor_plank"


static func key(x: int, y: int) -> int:
	return y * SIZE + x


## Is tile (x, y) a wall for the tiles beside it (a wall, or the door in a left-to-right wall)?
static func is_wall(walled: Dictionary, x: int, y: int) -> bool:
	var c := int(walled.get(y * SIZE + x, 0))
	return c >= WOOD and c <= DOOR


## Does an upright run go through tile (x, y) (a wall, or either door)?
static func is_run(walled: Dictionary, x: int, y: int) -> bool:
	return int(walled.get(y * SIZE + x, 0)) != 0


## THE THIN WALL (the art thread's scene.py `bars`): what of its tile a wall at (x, y) stands on.
## [left-to-right bar?, upright bar?, the left-to-right bar's first column, its last column + 1, the upright bar's first
## row (it ends at the tile's bottom), is there a wall south of it (then an upright bar shows no end face)].
## The left-to-right bar is the tile's bottom TH rows; the upright bar is columns BX0 to BX1 - 1.
static func bars(walled: Dictionary, x: int, y: int) -> Array:
	var n := is_run(walled, x, y - 1)
	var so := is_run(walled, x, y + 1)
	var e := is_wall(walled, x + 1, y)
	var w := is_wall(walled, x - 1, y)
	var hb := e or w or not (n or so)
	var vb := n or so
	var x0 := BX0 if (vb and not w) else 0
	var x1 := BX1 if (vb and not e) else T
	var v0 := 0 if n else (T - TH if hb else 0)
	return [hb, vb, x0, x1, v0, is_wall(walled, x, y + 1)]


## The first row of its tile a wall stands on in column cx (T: none), from `bars`' answer.
static func first_row(b: Array, cx: int) -> int:
	if bool(b[1]) and cx >= BX0 and cx < BX1:
		return int(b[4])
	if bool(b[0]) and cx >= int(b[2]) and cx < int(b[3]):
		return T - TH
	return T


## A wall's or a door's material: its own, else the wall's beside it, else wood.
static func mat_of(walled: Dictionary, x: int, y: int) -> int:
	var c := int(walled.get(y * SIZE + x, 0))
	if c == WOOD or c == STONE:
		return c
	for d in [[-1, 0], [1, 0], [0, -1], [0, 1]]:
		var o := int(walled.get((y + int(d[1])) * SIZE + x + int(d[0]), 0))
		if o == WOOD or o == STONE:
			return o
	return WOOD


## A number from three (the painter's own hash: the same pixel comes out the same in every chunk and every time).
static func hash3(a: int, b: int, c: int) -> int:
	var h := (a * 73856093) ^ (b * 19349663) ^ (c * 83492791)
	h = (h ^ (h >> 13)) * 1274126177
	return (h ^ (h >> 16)) & 0x7fffffff
