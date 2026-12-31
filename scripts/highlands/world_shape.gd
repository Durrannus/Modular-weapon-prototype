extends RefCounted
## WHOSE GROUND IS WHOSE: the shape every biome of a world has. "Have it more like an area like we did in the map ... don't want
## just empty space" and "the whole world is going to be explored but just with different biomes" (Darren, 31 December 2026). The
## Highlands lie in the middle, as far out as their own ground goes; round them the four others, each in one ragged piece that touches them
## along a whole quarter and its two neighbours along borders that wander. Nothing lies between one and the next.
##
## Everything here comes from the world's number, the way the forest lies (forest_side.gd) and how far out the Highlands go
## (`rim`), so a biome that is built later touches the same border from its other side, and nothing of the first one moves.
## Only plain values: it runs on the threads that lay the land.
##
## WHO OWNS A TILE is asked a chunk at a time (`chunks`): whole chunks are the forest's, none with anything of the Highlands' in it, and
## which they are goes by the shape alone. Nobody sees where one chunk ends: there it is the same hills on both sides. Where
## the woods begin on them goes tile by tile (`look`: forest_plan.gd).

const LandMap := preload("res://scripts/highlands/land_map.gd")

enum { HIGHLANDS, FOREST, NEXT, FAR, LAST, BEYOND }      # (the three others in the order they lie round the Highlands, clockwise from the forest)
const RIMS := 180                    # directions from the cave that `rim` tells of: one every two degrees
const MID := Vector2(LandMap.MID, LandMap.MID)
const ROOM := 8.0                    # tiles from the Highlands' outermost ground to where another biome's may begin
const AREA := 112000.0               # tiles of ground a biome has, about: what 290 by 355 were
const QUARTER := [0.46, 0.54]        # how much of a half turn the forest takes: a quarter of the ring, a little more or less
const LEAN := 0.35                   # radians its middle may lie from its way in, so as to fill its corner: the way in is never near a border
const WANDER := [30.0, 9.0]          # tiles a border swings to either side, over long stretches and over short ones
const STRAY := [15.0, 4.0]           # tiles every edge is ragged by: big bays, small nicks
const LOBES := 58.0                  # tiles its far edge comes and goes
const MOST := 740.0                  # tiles from the cave, however wide the Highlands: the sheet's end
const WAYS := 3600                   # the parts of a turn a way's direction is told in: whole numbers, which a save keeps as they are
const LAB_RIM := 215.0               # how far out the Highlands would go round a forest that is a land of its own (the lab's)
const C := LandMap.CHUNK
const CHUNKS := LandMap.ROW / C      # chunks along a side of the whole land
const OFF_THEM := 4.0                # tiles at least between the Highlands' outermost ground and another biome's chunk
const PAST := 6.0                    # tiles past its outer edges that a biome's chunks reach at least
const SEAM_MOST := 12.0              # tiles in from the Highlands' chunks that `seam_at` still tells apart
enum { NOBODY, OURS, SEAM }          # what `chunks` says: another's, the forest's, the forest's right beside the Highlands'

var number := 0
var rim := PackedFloat32Array()      # how far out the Highlands go, tiles from the cave, by direction
var turns := PackedFloat32Array()    # the four borders' directions, clockwise from the forest's first one
var chunks := PackedByteArray()      # by `chunk_no`: NOBODY, OURS or SEAM (`lay_chunks`)
var box := Rect2i()                  # the ground all of those take
var seams: Array = []                # the chunks that are SEAM
# What `look` found: tiles out from the Highlands' edge, in from the first border and the second, and in from the far edge (about; below 0: past it).
var out := 0.0
var first := 0.0
var second := 0.0
var far := 0.0
var _noise: Array = []
var _way := 0
var _theirs := PackedByteArray()     # by `chunk_no`: 1 where it is the Highlands'


## `way`: which way its main way in lies from the cave, in WAYS parts of a turn.
func _init(number_: int, way_: int, rim_: PackedFloat32Array) -> void:
	number = number_
	rim = rim_
	_way = way_
	var way := float(way_) / WAYS * TAU
	for salt: Array in [[1, 95.0], [2, 26.0], [3, 46.0], [4, 9.0], [5, 60.0]]:
		var n := FastNoiseLite.new()
		n.seed = number * 53 + salt[0]
		n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		n.fractal_octaves = 2
		n.frequency = 1.0 / salt[1]
		_noise.append(n)
	var dice := RandomNumberGenerator.new()
	dice.seed = number * 97 + 11
	var corner := (floorf(way / (PI * 0.5)) + 0.5) * PI * 0.5            # (the corner of the world it fills)
	var middle := way + clampf(corner - way, -LEAN, LEAN)
	var wide := dice.randf_range(QUARTER[0], QUARTER[1]) * PI
	turns.append(middle - wide * 0.5)
	var at := middle + wide * 0.5
	var left := TAU - wide
	for i in 3:
		turns.append(at)
		at += left / (3 - i) * (dice.randf_range(0.8, 1.2) if i < 2 else 1.0)
		left = turns[0] + TAU - at


## A forest's that is a land of its own, no world round it (the lab's).
static func alone(number_: int) -> RefCounted:
	var even := PackedFloat32Array()
	even.resize(RIMS)
	even.fill(LAB_RIM)
	var its = new(number_, posmod(number_ * 1931, WAYS), even)
	its.lay_chunks()
	return its


## The same once more, for another thread: `look` leaves what it finds in it.
func twin() -> RefCounted:
	var its = new(number, _way, rim)
	its.chunks = chunks
	its._theirs = _theirs
	its.box = box
	its.seams = seams
	return its


## How far out the Highlands go in each direction: `reach` tiles from the cave for the outermost of their ground there; evened out, and never
## nearer than ROOM to any of it.
static func rims(reach: PackedFloat32Array) -> PackedFloat32Array:
	var most := PackedFloat32Array()
	var evened := PackedFloat32Array()
	for i in RIMS:
		var m := 0.0
		for k in range(-4, 5):
			m = maxf(m, reach[posmod(i + k, RIMS)])
		most.append(m)
	for i in RIMS:
		var sum := 0.0
		for k in range(-3, 4):
			sum += most[posmod(i + k, RIMS)]
		evened.append(ceilf(sum / 7.0 + ROOM))
	return evened


static func direction(turn: float) -> int:
	return posmod(floori(turn / TAU * RIMS), RIMS)


func rim_at(turn: float) -> float:
	var at := fposmod(turn / TAU * RIMS - 0.5, RIMS)
	var i := floori(at)
	return lerpf(rim[i % RIMS], rim[(i + 1) % RIMS], at - i)


func _n(which: int, x: float, y: float) -> float:
	return clampf(_noise[which].get_noise_2d(x, y) * 1.6, -1.0, 1.0)


## Where a tile counts as lying: every edge is ragged because of it.
func strayed(at: Vector2) -> Vector2:
	return at + Vector2(_n(2, at.x, at.y), _n(2, at.x + 900.0, at.y)) * STRAY[0] + Vector2(_n(3, at.x, at.y), _n(3, at.x + 900.0, at.y)) * STRAY[1]


## How far out the four biomes go in this direction.
func far_at(turn: float) -> float:
	var from := rim_at(turn)
	var on := Vector2.from_angle(turn) * 210.0
	return minf(sqrt(from * from + 4.0 * AREA / PI) + _n(4, on.x, on.y) * LOBES, MOST)


## How far tile-wise a place `r` out in direction `turn` lies past border `i`, clockwise.
func past(i: int, turn: float, r: float) -> float:
	var off := _n(0, r, 300.0 * i) * WANDER[0] + _n(1, r, 300.0 * i) * WANDER[1]
	return wrapf(turn - turns[i], -PI, PI) * r - off * clampf((r - 120.0) / 80.0, 0.0, 1.0)


## Whose tile it is, once all five are there.
func of(at: Vector2) -> int:
	var d := strayed(at) - MID
	var r := d.length()
	var turn := d.angle()
	if r < rim_at(turn):
		return HIGHLANDS
	if r > far_at(turn):
		return BEYOND
	for i in 4:
		if past(i, turn, r) >= 0.0 and past((i + 1) % 4, turn, r) < 0.0:
			return FOREST + i
	return FOREST


## Where a place lies in the forest: `out`, `first`, `second` and `far` say so afterwards.
func look(at: Vector2) -> void:
	var d := strayed(at) - MID
	var turn := d.angle()
	var r := d.length()
	out = r - rim_at(turn)
	first = past(0, turn, r)
	second = -past(1, turn, r)
	far = far_at(turn) - r


## Tiles in from the nearest of its edges that isn't the Highlands' (below 0: past it), as `look` found it.
func within() -> float:
	return minf(far, minf(first, second))


## How deep in the forest a place lies: 0 by the Highlands, 1 at its far edge.
func share(at: Vector2) -> float:
	look(at)
	return clampf(out / maxf(out + far, 1.0), 0.0, 1.0)


## The place a share `across` from its first border to its second, and a share `deep` from the Highlands to its far edge.
func at(across: float, deep: float) -> Vector2:
	var turn := turns[0] + across * wrapf(turns[1] - turns[0], 0.0, TAU)
	return MID + Vector2.from_angle(turn) * lerpf(rim_at(turn), far_at(turn), deep)


# --- Its chunks --------------------------------------------------------------------------------------------------------------

static func chunk_no(cx: int, cy: int) -> int:
	return (cy - LandMap.LOW / C) * CHUNKS + cx - LandMap.LOW / C


static func chunk_at(no: int) -> Vector2i:
	return Vector2i(no % CHUNKS + LandMap.LOW / C, no / CHUNKS + LandMap.LOW / C)


## Which chunks are the forest's: those with any of it in them, all in one piece.
func lay_chunks() -> void:
	chunks.resize(CHUNKS * CHUNKS)
	_theirs.resize(CHUNKS * CHUNKS)
	var least := INF
	var most := 0.0
	for r in rim:
		least = minf(least, r)
		most = maxf(most, r)
	for no in chunks.size():
		var c := chunk_at(no)
		var mid := (Vector2(c) + Vector2(0.5, 0.5)) * C - MID
		if absf(wrapf(mid.angle() - (turns[0] + turns[1]) * 0.5, -PI, PI)) > PI * 0.5 and mid.length() > least - ROOM - C:
			continue
		if mid.length() < least - ROOM - C or mid.length() < most + C and _is_theirs(c):
			_theirs[no] = 1
		elif c.x > LandMap.LOW / C and c.y > LandMap.LOW / C and c.x < LandMap.END / C - 1 and c.y < LandMap.END / C - 1 and _is_ours(c):
			chunks[no] = OURS
	_one_piece()
	var lo := LandMap.WHOLE.end
	var hi := LandMap.WHOLE.position
	for no in chunks.size():
		if chunks[no] != NOBODY:
			var c := chunk_at(no)
			lo = lo.min(c * C)
			hi = hi.max(c * C + Vector2i(C, C))
			for d: Vector2i in LandMap.ROUND:
				if _theirs[chunk_no(c.x + d.x, c.y + d.y)] == 1:
					chunks[no] = SEAM
			if chunks[no] == SEAM:
				seams.append(c)
	box = Rect2i(lo, hi - lo)


func _is_theirs(c: Vector2i) -> bool:
	for y in 5:
		for x in 5:
			var d := Vector2(c * C) + Vector2(x, y) * C * 0.25 - MID
			if d.length() < rim_at(d.angle()) - ROOM + OFF_THEM:
				return true
	return false


func _is_ours(c: Vector2i) -> bool:
	for y in 5:
		for x in 5:
			look(Vector2(c * C) + Vector2(x, y) * C * 0.25)
			if within() > -PAST:
				return true
	return false


func _one_piece() -> void:
	var seen := PackedByteArray()
	seen.resize(chunks.size())
	var most: Array = []
	for no in chunks.size():
		if chunks[no] == NOBODY or seen[no] == 1:
			continue
		var line := [no]
		seen[no] = 1
		var n := 0
		while n < line.size():
			for d: int in [1, -1, CHUNKS, -CHUNKS]:
				if chunks[line[n] + d] != NOBODY and seen[line[n] + d] == 0:
					seen[line[n] + d] = 1
					line.append(line[n] + d)
			n += 1
		if line.size() > most.size():
			most = line
	chunks.fill(NOBODY)
	for no: int in most:
		chunks[no] = OURS


## What `chunks` says of a tile's.
func owner_of(x: int, y: int) -> int:
	if x < LandMap.LOW or y < LandMap.LOW or x >= LandMap.END or y >= LandMap.END:
		return NOBODY
	return chunks[chunk_no(x >> 4, y >> 4)]


## Is this chunk the forest's, and no neighbour of the Highlands'?
func apart(cx: int, cy: int) -> bool:
	var no := chunk_no(cx, cy)
	return no >= 0 and no < chunks.size() and cx >= LandMap.LOW / C and cx < LandMap.END / C and chunks[no] == OURS


## Its tiles in row `y`: [(the first, the one after the last), ...], from left to right.
func runs(y: int) -> Array:
	var them: Array = []
	var no := chunk_no(LandMap.LOW / C, y >> 4)
	var from := -1
	for k in CHUNKS:
		if chunks[no + k] != NOBODY:
			from = k if from < 0 else from
		elif from >= 0:
			them.append(Vector2i(from * C + LandMap.LOW, k * C + LandMap.LOW))
			from = -1
	return them


## Is this chunk the Highlands' own?
func is_theirs(c: Vector2i) -> bool:
	return _theirs[chunk_no(c.x, c.y)] == 1


## How far in from the Highlands' chunks tile (x, y), one of the forest's, lies: about 0 at the first row beside a straight side of theirs, SEAM_MOST that many
## tiles in or farther. It goes by how much of the ground round it is theirs, so that a line of the same number is smooth, however their chunks step;
## and it is never under SEAM_MOST / 2 past the very corner of one.
func seam_at(x: int, y: int) -> float:
	var c := Vector2i(x >> 4, y >> 4)
	if chunks[chunk_no(c.x, c.y)] != SEAM:
		return SEAM_MOST
	var round_it := Rect2(x + 0.5 - SEAM_MOST, y + 0.5 - SEAM_MOST, SEAM_MOST * 2.0, SEAM_MOST * 2.0)
	var much := 0.0
	for d: Vector2i in LandMap.ROUND:
		if _theirs[chunk_no(c.x + d.x, c.y + d.y)] == 1:
			much += round_it.intersection(Rect2((c + d) * C, Vector2(C, C))).get_area()
	return clampf(1.0 - 2.0 * much / round_it.get_area(), 0.0, 1.0) * SEAM_MOST


## Tiles from place `at` to the nearest of its ground (0: on it).
func off(at: Vector2) -> float:
	if owner_of(floori(at.x), floori(at.y)) != NOBODY:
		return 0.0
	var least := INF
	for s: Vector2i in seams:
		var from := Vector2(s * C)
		least = minf(least, at.distance_to(at.clamp(from, from + Vector2(C, C))))
	return least
