extends RefCounted
## THE ROCK AS HILLS ON THE WHOLE MAP: a picture the size of the land, for charts.gd's shader (`hills`). Every body of
## rock rises from its edge to its middle, lit from the top left as the land's boulders are (Darren, 29 December 2026,
## "Do your picks etc"; the pick: "hills on the paper map"). A pixel is a tile: red is the light on it (128 level), green
## the ink of a ridge.
##
## Worked out on a thread, from a copy of the land's kinds, once as the world starts and again when the map is opened after
## rock was dug (the picture before is shown meanwhile). What nobody has seen stays hidden by the shader, and a place
## hidden in the rock is rock in the kinds too, so nothing shows that should not. Every number is Claude's.

const LandMap := preload("res://scripts/highlands/land_map.gd")

const HIGH := 26                     # tiles in from the open ground that a hill goes on rising
const STEP := 3                      # a tile straight on counts this in the distances, one aslant 4
const LIGHT := 15.0                  # how strongly a slope takes the light or the shade
const RIDGE := 9                     # a ridge is inked from this height on (in STEPs)

var tex: ImageTexture
var _job := -1
var _of := PackedByteArray()         # the kinds the picture was made of
var _out := [PackedByteArray()]       # where the thread puts the picture (its own list: the thread never touches this object)


func _init() -> void:
	var blank := PackedByteArray()
	blank.resize(LandMap.SIZE * LandMap.SIZE * 2)
	for n in LandMap.SIZE * LandMap.SIZE:
		blank[n * 2] = 128
	tex = ImageTexture.create_from_image(Image.create_from_data(LandMap.SIZE, LandMap.SIZE, false, Image.FORMAT_RG8, blank))


## The picture is made afresh if the land has changed since.
func ask(map: LandMap) -> void:
	if _job >= 0 or map.kinds == _of:
		return
	_of = map.kinds.duplicate()
	var region := map.region
	var kinds := _of
	var out := _out
	_job = WorkerThreadPool.add_task(func(): out[0] = work(kinds, region), false, "the hills on the map")


## Asked every frame: puts the finished picture up.
func look() -> void:
	if _job >= 0 and WorkerThreadPool.is_task_completed(_job):
		settle()


## Waits for the picture (as the game closes, and for the checks).
func settle() -> void:
	if _job < 0:
		return
	WorkerThreadPool.wait_for_task_completion(_job)
	_job = -1
	tex.update(Image.create_from_data(LandMap.SIZE, LandMap.SIZE, false, Image.FORMAT_RG8, _out[0]))


## The picture's bytes, two a tile.
static func work(kinds: PackedByteArray, region: Rect2i) -> PackedByteArray:
	var size := LandMap.SIZE
	var high := _heights(kinds, region)
	var out := PackedByteArray()
	out.resize(size * size * 2)
	for n in size * size:
		out[n * 2] = 128
	for y in range(maxi(region.position.y, 1), mini(region.end.y, size - 1)):
		for x in range(maxi(region.position.x, 1), mini(region.end.x, size - 1)):
			var k := LandMap.key(x, y)
			var h := high[k]
			if h == 0:
				continue
			# (Two tiles to each side as well as one: a softer slope than the bare distances have.)
			var east := high[k + 1] - high[k - 1]
			var south := high[k + size] - high[k - size]
			var aslant := high[k + size + 1] - high[k - size - 1]
			out[k * 2] = clampi(roundi(128.0 + float(east + south + aslant) * LIGHT / float(STEP)), 0, 255)
			if h >= RIDGE and (h > high[k - 1] and h >= high[k + 1] or h > high[k - size] and h >= high[k + size]):
				out[k * 2 + 1] = 255
	return out


## How high each tile of rock stands: its way to the nearest open ground, STEP to a tile, HIGH tiles at most.
static func _heights(kinds: PackedByteArray, region: Rect2i) -> PackedInt32Array:
	var size := LandMap.SIZE
	var out := PackedInt32Array()
	out.resize(size * size)
	var most := HIGH * STEP
	var x0 := maxi(region.position.x, 1)
	var x1 := mini(region.end.x, size - 1)
	var y0 := maxi(region.position.y, 1)
	var y1 := mini(region.end.y, size - 1)
	for y in range(y0 - 1, y1 + 1):      # (the land goes on past its edge: no slope there)
		for x in [x0 - 1, x1] if y >= y0 and y < y1 else range(x0 - 1, x1 + 1):
			out[LandMap.key(x, y)] = most
	for y in range(y0, y1):
		for k in range(LandMap.key(x0, y), LandMap.key(x1, y)):
			if LandMap.rocky(kinds[k]):
				out[k] = mini(most, mini(mini(out[k - 1], out[k - size]) + STEP, mini(out[k - size - 1], out[k - size + 1]) + STEP + 1))
	for y in range(y1 - 1, y0 - 1, -1):
		for k in range(LandMap.key(x1 - 1, y), LandMap.key(x0 - 1, y), -1):
			if out[k] > 0:
				out[k] = mini(out[k], mini(mini(out[k + 1], out[k + size]) + STEP, mini(out[k + size + 1], out[k + size - 1]) + STEP + 1))
	return out
