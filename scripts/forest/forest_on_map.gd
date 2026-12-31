extends RefCounted
## HOLLOWOAK FOREST ON THE MAPS: what colour each of its tiles has. The lab's own map of a forest (forest_charts.gd) and
## the world's map (highlands/charts.gd) both ask here, so the two look the same.
##
## In a world only the forest's own things have its colours; its moor, its bare rock, its ways and its water are the
## Highlands' on the paper too, so that the one land goes over into the other as it does under your feet; and at its outer
## edges the woods thin out raggedly into the hills. Only the map and plain values: `lay` runs on the forest's own thread.

const ForestMap := preload("res://scripts/forest/forest_map.gd")

## The ground's colours, by ForestMap's grounds: open, and under close trees. Then what is the same on every ground.
const OPEN := ["6f8f52", "6d8468", "7a6a4c", "9a8f66", "83a25a", "8fae66", "899266"]
const SHUT := ["2f4632", "35503f", "3f3a34", "2f4632", "3f5d3f", "48663f", "48663f"]
enum { WAY = 7, POOL, STONES, IRON, COAL, THORN, SCORCH, WALLS }
const REST := {WAY: "dcc888", POOL: "35565a", STONES: "6b4f36", IRON: "b8764a", COAL: "24201f", THORN: "6e4a3e", SCORCH: "6b625c", WALLS: "d8cdb4"}
const UNDER := 16                    # added to a ground's number where trees stand close on it
const RAGGED := [3.0, 24.0]          # tiles in from its outer edges that the woods begin on the world's map

var box := Rect2i()                  # the ground it is of
var codes := PackedByteArray()       # a byte a tile of it: 0 the Highlands' own colour, else 1 + `of` (and UNDER)
var bare := PackedInt32Array()       # tiles (ForestMap.key) at its outer edges shown as rock


## Which of the colours tile `i` has.
static func of(map: ForestMap, i: int) -> int:
	var k: int = map.kinds[i]
	if map.thick[i] in [ForestMap.WALL, ForestMap.TRUNK]:
		return WALLS
	if map.ores[i] > 0 and ForestMap.rocky(k):
		return IRON if map.ores[i] == 1 else COAL
	if ForestMap.rocky(k):
		return STONES
	if k == ForestMap.WATER:
		return POOL
	if k == ForestMap.PATH:
		return WAY
	if map.thick[i] == ForestMap.BRAMBLES:
		return THORN
	return SCORCH if map.burn[i] > 150 else map.grounds[i]


## The same in a world: 0 where the Highlands' colours do.
static func in_world(map: ForestMap, i: int) -> int:
	var c := of(map, i)
	if c in [WAY, POOL, STONES] or c < WAY and map.grounds[i] == ForestMap.MOOR:
		return 0
	return 1 + c + (UNDER if c < WAY and map.thick[i] != ForestMap.CLEAR else 0)


static func lay(map: ForestMap):
	var its = new()
	its.box = map.region
	its.codes.resize(map.region.size.x * map.region.size.y)
	var noise := FastNoiseLite.new()
	noise.seed = map.seed_value
	noise.frequency = 0.05
	var n := 0
	for y in range(map.region.position.y, map.region.end.y):
		var i := ForestMap.key(map.region.position.x, y)
		for x in range(map.region.position.x, map.region.end.x):
			var off := mini(mini(x - map.region.position.x, map.region.end.x - 1 - x), map.region.end.y - 1 - y if map.below else y - map.region.position.y)
			if off < RAGGED[1] and off < lerpf(RAGGED[0], RAGGED[1], clampf(noise.get_noise_2d(x, y) * 1.2 + 0.4, 0.0, 1.0)) and not map.walkable(x, y):
				its.bare.append(i)
			else:
				its.codes[n] = in_world(map, i)
			i += 1
			n += 1
	return its


## For the shader: the colour of every number in `codes`.
static func colours() -> Image:
	var out := Image.create(1 + UNDER * 2, 1, false, Image.FORMAT_RGBA8)
	for k in WAY:
		out.set_pixel(1 + k, 0, Color(OPEN[k]))
		out.set_pixel(1 + k + UNDER, 0, Color(SHUT[k]))
	for k: int in REST:
		out.set_pixel(1 + k, 0, Color(REST[k]))
	return out
