extends RefCounted
## The Highlands' light (version 68, step 3 of the new look: the Art builder's light concept v2 and v4, Darren's "Go"
## of 25 November).
##
## Out in the open it is daylight, and the land looks as it is painted. Under the hill it grows dark: a tunnel or a
## room somebody dug goes darker the further it is from open ground (in three hard steps until version 138; since then
## in the pools' fine dithered steps, so no band's edge is drawn across a tunnel: the shader's `dark_steps`, and
## `sample` here), and its lamps light pools.
## Since version 78 (Darren, 28 November: "can we smooth the rings? They look quite harsh") a pool is bright out to the
## old inner ring, then fades straight down to nothing just past the old rim, in RING_STEPS fine steps that a 4 x 4
## ordered dither blends into each other (`pool`); before, it was three hard steps with a one-pixel checker where two
## met (RING_SOFT 0 brings them back). Never a smooth gradient, never bloom. The undug rock's
## top stops light and takes none; the cut face of a wall catches it. Ore on a lit face shines in its own colour with a
## small halo (copper warm, tin cool), and the glowing fungi of the old tunnels glow gold. The snow round the Hound Den
## is a little cooler. Day and night go round (always since version 73; a lab switch before): night falls on the open
## land too, and the Roost's fire and the cave mouth light their own pools. What the dark does to the land's enemies
## is night.gd's.
##
## The land is drawn through shaders/highlands_light.gdshader, a chunk at a time, from what `make` works out for that
## chunk (on the painting thread). The things standing on the land and everybody on it take the same light as a tint
## (`sample`), and nobody is ever drawn darker than ACTOR_MIN. Danger marks, the HUD, hits and the boss stay unlit.

const LandMap := preload("res://scripts/highlands/land_map.gd")
const Snow := preload("res://scripts/highlands/snow.gd")
const LandGrow := preload("res://scripts/highlands/land_grow.gd")
const LandDark := preload("res://scripts/highlands/land_dark.gd")

const T := 16                       # a tile, in the map's own pixels (the light works in those)
const CH := LandMap.CHUNK
const PX := CH * T
## Version 115: the land is painted at 40 art pixels a tile (land_painter.gd); what glows is found in its pixels, so the
## glow's picture is at that size (ART_PX a side), UP of them to one of the map's.
const UP := 2.5
const ART_PX := 640
const PADT := 8                     # tiles looked at round a chunk (a fire's pool reaches about seven)
const W := CH + PADT * 2            # the light's own picture of a chunk: W x W tiles
const DARK_IN := 5.0                # tiles into the hill over which the daylight dies away (from the first)
const SEE := 6                      # how far (tiles) the way out to open ground is looked for
const MAX_LAMPS := 64               # (the shader's own limit; 24 until version 173, when torches came to stand anywhere)
const GLOW_IN := 3                  # a shining pixel's halo: two steps, this far and ...
const GLOW_OUT := 7                 # ... this far (art pixels)
const PLANT_IN := 4                 # and a clump of glowing fungi's
const PLANT_OUT := 9
const FIRE_REACH := 118.0           # the Roost's fire lights this far at night (art pixels; the concept's camp fire)
const MOUTH_REACH := 60.0           # and the cave mouth, the forge's light spilling out of it
const PLAYER_REACH := 46.0          # how far round a player the ground is made out in the dark under the hill (map pixels) ...
const PLAYER_LIGHT := 0.42          # ... and how much of the dark that lifts, at their feet. Nowhere else, and never on the body (version 142)
const NEAR := 16                    # lights a two tiles square of a chunk may have (`near_lists`) ...
const NEAR_FROM := 6                # ... which only a chunk with more than this many asks for
const RIM := 1.05                   # where a smooth pool's light runs out (a share of its reach; the hard rings ended at 1)
const FADE := 0.85                  # (it fades a touch under a straight line, so it reaches about as far as the rings did)
const FAINT_FULL := 0.85            # (how far out the glow of a whole room's lanterns is even: land_dark.gd `round_glow`)
const LAMP_FULL := 0.42             # out to here a lamp's pool is at its brightest (the hard rings' inner ring) ...
const BAYER := [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]   # the 4 x 4 ordered dither
const BLOCK_FREE := 3.0             # a light goes through this much rock (map pixels) on its way untouched ...
const WALL_FREE := 5.0              # a built wall's bar stands in the middle of its tile: a light comes to it whole ...
const WALL_FADE := 5.5              # ... and dies away across it (the shader's own numbers)
const BLOCK_FADE := 14.0            # ... and dies away over this much more (the shader's own numbers)
const BLOCK_OUT := 8.0              # a point this far inside a tile of rock is taken as the open tile's beside it
const ACTOR_MIN := 0.72             # nobody is drawn darker than this (readability first; the concept's 0.7)
const ACTOR_KEEP := 0.35            # and everybody keeps this much of their own colour whatever the light
const THING_MIN := 0.36             # what stands about under the hill (a chest, bones, a heap of rock) goes darker, down to this ...
const THING_KEEP := 0.2             # ... and keeps this much of its colour beside a player ...
const THING_FAR := 0.16             # ... and down to this, keeping FAR_KEEP, away from them (version 173, or it shone in the deeper dark):
const FAR_KEEP := 0.06
const THING_NEAR := Vector2(48.0, 128.0)     # beside is up to the first, away from the second (world units, 32 to a tile)

## The light's colours (the concept's): what the open land takes at night (its dusk blue-violet), lamplight and a
## fire's warmer light, and the snow's cool.
const NIGHT := Vector3(0.46, 0.46, 0.72)
const LAMP_WARM := Vector3(1.0, 0.96, 0.88)
const FIRE_WARM := Vector3(1.10, 0.90, 0.70)
const SNOW_DAY := Vector3(0.90, 0.95, 1.0)
const SNOW_NIGHT := Vector3(1.3, 1.43, 1.19)      # (the snow at night is lighter than the moor: the concept's 0.60, 0.66, 0.86)
const YARD_DIM := 0.34              # the Scrapyard's rooms grow no darker than one step (its fights must read)

## The lab's numbers ("Light in the Highlands").
static var ALWAYS_DAY := 0          # 0: day and night go round (always since version 73, Darren's "add day and night cycle too"); 1: always day
static var DAY_MINUTES := 12.0      # one whole day and night, in minutes
static var DEEP := 0.9              # how dark the deepest tunnels get (0.9: a tenth of the light is left; 0.7 until version 173)
static var RING_SOFT := 1.0         # how smooth a pool of light is: 0 the hard rings of version 68, 1 its steps dithered right into each other (version 78), up to 2 further still
static var RING_STEPS := 6          # how many steps a pool has when smooth (the hard rings had three)
## Version 137 (Darren, 19 December: "ore glows at night for some reason, only with delver perk it should sparkle a
## little like spelunker potion from terraria"): ore on a lit face no longer shines; only the Delver's Ore Sense shows
## it (levels.gd, its glints). True brings the old shine back (a switch, not in the lab).
static var ORE_SHINES := false

static var clock := 0.0             # seconds into the day (it starts in the morning)
static var night := 0.0             # 0 day, 1 night (what is shown now)
static var fixed := -1.0            # a check or a picture can hold the night here (-1: by the clock)
static var on := true               # (a check can switch the light off, to compare)
## The torches and lanterns in people's hands (version 173, Darren: "The torch in hand needs to be lit as a portable light
## source"): how far each player's lights, by their place in the game (0 none: build_lights.gd says so each frame), and where
## those burning are now: x, y (the map's pixels), reach, strength (land_view.gd `_burn`).
static var in_hand: PackedFloat32Array = []
static var carried: PackedVector4Array = []
static var walking: PackedVector4Array = []     # lights somebody else carries about, as `carried` (memory_rival.gd)
static var extra: Array = []        # lights the map does not hold: [{x, y (art pixels), r, fire, night}]


## Moves the day on (the game calls it every frame in the Highlands).
static func tick(delta: float) -> void:
	if fixed >= 0.0:
		night = fixed
		return
	if ALWAYS_DAY > 0:
		night = 0.0
		return
	clock = fmod(clock + delta, day_len())
	night = night_at(share())


## A whole day and night, in seconds.
static func day_len() -> float:
	return maxf(DAY_MINUTES, 1.0) * 60.0


## How far through the day it is (0 morning ... 1 the next morning).
static func share() -> float:
	return clock / day_len()


## Is it dark now (version 73: night.gd makes the land more dangerous then)? From the middle of dusk to the middle of
## dawn, or whenever a check holds the night at a half or more.
static func dark() -> bool:
	return on and night >= 0.5


## The part of the day it is: "day", "dusk", "night" or "dawn" (the same shares as `night_at`). Always "day" with day
## and night switched off; a check holding the night gets "night" or "day".
static func phase() -> String:
	if fixed >= 0.0:
		return "night" if fixed >= 0.5 else "day"
	if ALWAYS_DAY > 0:
		return "day"
	var t := share()
	if t < 0.6:
		return "day"
	if t < 0.7:
		return "dusk"
	if t < 0.9:
		return "night"
	return "dawn"


## How much it is night a share `t` of the way through a day: six tenths of day, a tenth of dusk, two of night, a
## tenth of dawn (dusk and dawn in three steps, so the light changes now and then, not all the time).
static func night_at(t: float) -> float:
	var n := 0.0
	if t < 0.6:
		n = 0.0
	elif t < 0.7:
		n = (t - 0.6) / 0.1
	elif t < 0.9:
		n = 1.0
	else:
		n = 1.0 - (t - 0.9) / 0.1
	return roundf(n * 4.0) / 4.0


## The colour the deepest dark takes.
static func deep_col() -> Vector3:
	var d := clampf(DEEP, 0.0, 0.95)
	return Vector3(1.0 - d, 1.0 - d, 1.0 - d * 0.95)     # (0.8 until version 173: with less light left it was too blue)


## Starts the light for a new game: morning, and no lights of the last one.
static func reset() -> void:
	clock = 0.0
	night = 0.0
	extra = []
	in_hand = []
	carried = []
	walking = []


## What the light of chunk (cx, cy) needs (worked out on the painting thread, beside the picture):
##   tiles: W x W tiles round the chunk (an Image): r how dark (by the way out to open ground), g the rock (0 open,
##     40 a dug or a cave's floor, 128 rock with open ground south of it: its lower part is the lit face; 255 the rock's
##     top all through), b snow;
##   dark, snow (floats) and rock (bytes) for each of those tiles, for `sample`;
##   lamps: the map's lamps that reach the chunk, as [x, y (art pixels on the map), reach, fire?];
##   glow: the shining ore and fungi (a PX x PX Image: r 255 shines in its own colour, 170 and 85 its halo; g which
##     glow: 0 copper, 128 tin, 255 fungi), or null.
## `ore` is what the painter found: [x, y (the chunk's own pixels), copper?] for each pixel of ore on a lit face.
static func make(m: LandMap, cx: int, cy: int, ore: Array, fungi := true) -> Dictionary:
	var x0 := cx * CH - PADT
	var y0 := cy * CH - PADT
	# How far each tile is from open ground (out under the sky: not rock, not dug floor), up to SEE tiles: a chamfer
	# distance over a window SEE tiles wider each side.
	var n := W + SEE * 2
	var far := PackedFloat32Array()
	far.resize(n * n)
	for j in n:
		for i in n:
			var k := m.kind(x0 - SEE + i, y0 - SEE + j)
			far[j * n + i] = 0.0 if (not LandMap.rocky(k) and k != LandMap.FLOOR) else 99.0
	var D := 1.4142
	for j in n:
		for i in n:
			var v := far[j * n + i]
			if v == 0.0:
				continue
			if i > 0:
				v = minf(v, far[j * n + i - 1] + 1.0)
			if j > 0:
				v = minf(v, far[(j - 1) * n + i] + 1.0)
				if i > 0:
					v = minf(v, far[(j - 1) * n + i - 1] + D)
				if i < n - 1:
					v = minf(v, far[(j - 1) * n + i + 1] + D)
			far[j * n + i] = v
	for j in range(n - 1, -1, -1):
		for i in range(n - 1, -1, -1):
			var v := far[j * n + i]
			if v == 0.0:
				continue
			if i < n - 1:
				v = minf(v, far[j * n + i + 1] + 1.0)
			if j < n - 1:
				v = minf(v, far[(j + 1) * n + i] + 1.0)
				if i < n - 1:
					v = minf(v, far[(j + 1) * n + i + 1] + D)
				if i > 0:
					v = minf(v, far[(j + 1) * n + i - 1] + D)
			far[j * n + i] = v
	var yard := Rect2i()
	if m.sites.has("scrapyard") and m.sites["scrapyard"].has("rect"):
		yard = m.sites["scrapyard"]["rect"]
	var snowy := false
	for dj in range(-1, 2):
		for di in range(-1, 2):
			snowy = snowy or Snow.chunk(m, cx + di, cy + dj) > 0
	var dark := PackedFloat32Array()
	var snow := PackedFloat32Array()
	var rock := PackedByteArray()
	for a in [dark, snow, rock]:
		a.resize(W * W)
	var img := Image.create_empty(W, W, false, Image.FORMAT_RGBA8)
	var data := PackedByteArray()
	data.resize(W * W * 4)
	for j in W:
		for i in W:
			var x := x0 + i
			var y := y0 + j
			var t := j * W + i
			# (Until version 173 a straight line down to the full dark, four tiles in. The deep is a tenth of the light now, and
			# there the end of that line showed as an edge: the last of the daylight runs out softly instead.)
			var dk := 1.0 - pow(1.0 - clampf((far[(j + SEE) * n + i + SEE] - 1.0) / DARK_IN, 0.0, 1.0), 2.0)
			dk = minf(dk, YARD_DIM if yard.size.x > 0 and yard.has_point(Vector2i(x, y)) else LandDark.round_dark(m, x, y))
			var kind := m.kind(x, y)
			var r := 0
			if LandMap.rocky(kind):
				r = 1 if not LandMap.rocky(m.kind(x, y + 1)) else 2
			var s := 0.0
			if snowy:
				s = clampf(Snow.depth(m, float(x) + 0.5, float(y) + 0.5) * 0.5 + 0.5, 0.0, 1.0)
			dark[t] = dk
			snow[t] = s
			rock[t] = r
			data[t * 4] = int(round(dk * 255.0))
			data[t * 4 + 1] = [40 if kind == LandMap.FLOOR else 0, 128, 255][r]
			data[t * 4 + 2] = int(round(s * 255.0))
			data[t * 4 + 3] = 255
	img.set_data(W, W, false, Image.FORMAT_RGBA8, data)
	# The map's lamps that reach this chunk.
	var lamps: Array = []
	var box := Rect2(cx * PX, cy * PX, PX, PX)
	for dj in range(-1, 2):
		for di in range(-1, 2):
			for l in m.lamps_in(cx + di, cy + dj):
				var at := Vector2(float(l["x"]), float(l["y"]))
				var r := float(l["r"])
				if box.grow_individual(r * 1.05, r * 0.82, r * 1.05, r * 0.82).has_point(at):
					lamps.append([at.x, at.y, r, false])
	# What glows: the ore on the lit faces, and the fungi of the old tunnels (their halos reach a little past the chunk).
	# (Version 128: the painted look draws no fungi, so a painted chunk asks for none: `fungi` false.)
	var plants: Array = LandGrow.glow_spots(m, cx * CH - 1, cy * CH - 1, cx * CH + CH + 1, cy * CH + CH + 1) if fungi else []
	if not ORE_SHINES:
		ore = []
	var glow: Image = null
	if not ore.is_empty() or not plants.is_empty():
		var lv := PackedByteArray()
		lv.resize(ART_PX * ART_PX * 2)
		var g_out := roundi(GLOW_OUT * UP)
		var g_in := roundi(GLOW_IN * UP)
		for o: Vector3i in ore:
			var hue := 0 if o.z == 1 else 128
			if (o.x + o.y) % 5 == 0:        # (fewer halos than pixels: there are K x K as many of those)
				_halo(lv, o.x, o.y, g_out, 85, hue)
				_halo(lv, o.x, o.y, g_in, 170, hue)
		for o: Vector3i in ore:
			if o.x >= 0 and o.y >= 0 and o.x < ART_PX and o.y < ART_PX:
				lv[(o.y * ART_PX + o.x) * 2] = 255
				lv[(o.y * ART_PX + o.x) * 2 + 1] = 0 if o.z == 1 else 128
		for p: Vector2 in plants:
			var px := floori(p.x * UP) - cx * ART_PX
			var py := floori(p.y * UP) - cy * ART_PX
			_halo(lv, px, py, roundi(PLANT_OUT * UP), 85, 255)
			_halo(lv, px, py, roundi(PLANT_IN * UP), 170, 255)
		glow = Image.create_from_data(ART_PX, ART_PX, false, Image.FORMAT_RG8, lv)
	return {"at": Vector2i(cx, cy), "origin": Vector2(cx * PX, cy * PX), "tiles": img, "dark": dark, "snow": snow,
			"rock": rock, "lamps": lamps, "glow": glow, "faint": LandDark.round_glow(m)}


## One step of a halo: every pixel within `r` of (x, y) (the chunk's own pixels) glows at least `level`.
static func _halo(lv: PackedByteArray, x: int, y: int, r: int, level: int, hue: int) -> void:
	for j in range(maxi(y - r, 0), mini(y + r + 1, ART_PX)):
		var dy := j - y
		for i in range(maxi(x - r, 0), mini(x + r + 1, ART_PX)):
			var dx := i - x
			if dx * dx + dy * dy > r * r:
				continue
			var o := (j * ART_PX + i) * 2
			if lv[o] < level:
				lv[o] = level
				lv[o + 1] = hue


## Every light that reaches chunk data `d` now: the map's own lamps and the game's own (`extra`), as the shader's
## [x, y (the chunk's own pixels), reach, strength (+2 for a fire's warmer light)], at most MAX_LAMPS (`_thinned`).
static func lamps_now(d: Dictionary) -> PackedVector4Array:
	var o: Vector2 = d["origin"]
	var box := Rect2(o, Vector2(PX, PX))
	var all: Array = []
	for l in d["lamps"]:
		all.append(Vector4(float(l[0]) - o.x, float(l[1]) - o.y, float(l[2]), 1.0))
	for e in extra:
		var at := Vector2(float(e["x"]), float(e["y"]))
		var r := float(e["r"])
		var s := float(e.get("strength", 1.0)) * (night if bool(e.get("night", false)) else 1.0)
		if s <= 0.0 or not box.grow_individual(r * 1.05, r * 0.82, r * 1.05, r * 0.82).has_point(at):
			continue
		all.append(Vector4(at.x - o.x, at.y - o.y, r, s + (2.0 if bool(e.get("fire", false)) else 0.0)))
	if all.size() > MAX_LAMPS:
		all = _thinned(all)
	var out := PackedVector4Array()
	out.resize(MAX_LAMPS)
	for i in all.size():
		out[i] = all[i]
	return out


## More lights than a chunk's shader takes: those that stand closest to another go first, as another lights their ground
## already (version 173). The rule asks nothing of the chunk (only the lights' own places and a distance that grows half a
## tile at a time), so two chunks side by side leave out the same ones and no line shows between them.
static func _thinned(all: Array) -> Array:
	var reach := func(l: Vector4) -> bool: return (Vector2(l.x, l.y) - Vector2(l.x, l.y).clamp(Vector2.ZERO, Vector2(PX, PX))).length() < l.z * RIM
	all.sort_custom(func(a: Vector4, b: Vector4): return a.x < b.x if a.x != b.x else a.y < b.y)
	var kept := all.filter(reach)
	var apart := 0.0
	while kept.size() > MAX_LAMPS and apart < 6.0 * T:
		apart += T * 0.5
		kept = []
		for l: Vector4 in all:
			if not kept.any(func(k: Vector4): return Vector2(k.x - l.x, k.y - l.y).length() < apart):
				kept.append(l)
		kept = kept.filter(reach)
	return kept.slice(0, MAX_LAMPS)


## Which of a chunk's lights reach each two tiles square of it, the brightest there first, at most NEAR of them (version
## 173): with many torches about, a pixel then asks after the few by it and not all 64. As the shader's `near`: 16 bytes a
## square (255: no more). Empty while the lights are few, when it is not worth it.
static func near_lists(lamps: PackedVector4Array, n: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	if n <= NEAR_FROM:
		return out
	var bytes := PackedByteArray()
	bytes.resize(64 * NEAR)
	bytes.fill(255)
	for sq in 64:
		var lo := Vector2(sq % 8, sq / 8) * 32.0
		var found := []
		for k in n:
			var l := lamps[k]
			var at := Vector2(l.x, l.y)
			if ((at - at.clamp(lo, lo + Vector2(32, 32))) * Vector2(1.0, 1.3)).length() < l.z * RIM:
				found.append([((at - lo - Vector2(16, 16)) * Vector2(1.0, 1.3)).length() / l.z, k])
		found.sort()
		for j in mini(found.size(), NEAR):
			bytes[sq * NEAR + j] = found[j][1]
	return bytes.to_int32_array()


## How many of `lamps_now`'s entries are lights.
static func lamp_count(v: PackedVector4Array) -> int:
	var k := 0
	for l in v:
		if l.z > 0.0:
			k += 1
	return k


## How much of a pool reaches a point dd out (a share of its reach) while the rings are smooth (version 78): all of it
## out to `full`, then less and less (a touch under a straight line: FADE) down to nothing at RIM, in RING_STEPS steps.
## At the map's pixel (x, y) it takes the step above or below by the ordered dither, as much as RING_SOFT says; with
## `dither` false (somebody's tint, which is one colour all over) it is what the dither averages to. As the shader's
## `pool`.
static func pool(dd: float, full: float, x: int, y: int, dither := true) -> float:
	var c := pow(clampf((RIM - dd) / (RIM - full), 0.0, 1.0), FADE)
	var n := float(maxi(RING_STEPS, 1))
	var soft := clampf(RING_SOFT, 0.0, 2.0)
	if not dither:
		return lerpf(clampf(floorf(c * n + 0.5), 0.0, n) / n, c, soft)
	var t := 0.5 + ((float(BAYER[posmod(x, 4) + posmod(y, 4) * 4]) + 0.5) / 16.0 - 0.5) * soft
	return clampf(floorf(c * n + t), 0.0, n) / n


## Are the rings smooth (RING_SOFT above 0), or the hard rings of version 68?
static func smooth() -> bool:
	return RING_SOFT > 0.0


## The light at a point (art pixels on the map) as a tint, from chunk data `d` (null: out in the open) and the
## lights `lamps` (lamps_now of that chunk): as the shader works it out, without its checker and its greying.
## (`hands` false leaves out what people carry.)
static func sample(d, lamps: PackedVector4Array, at: Vector2, hands := true) -> Color:
	var away := Vector3.ONE.lerp(NIGHT, night)
	if d == null or not on:
		return Color(away.x, away.y, away.z)
	var o: Vector2 = d["origin"]
	var p := at - o
	var q := p / float(T) - Vector2(0.5, 0.5) + Vector2(PADT, PADT)
	var dk := _bilinear(d["dark"], q)
	var sn := _bilinear(d["snow"], q)
	# (The dark in the shader's steps: the three bands of version 68 when the rings are hard; soft, what its dither
	# averages to, the dark itself: version 138.)
	var steps := clampf(dk, 0.0, 1.0) if smooth() else clampf(floorf(dk * 3.0 + 0.09) / 3.0, 0.0, 1.0)
	away = away.lerp(deep_col(), steps)
	var cool := SNOW_DAY.lerp(SNOW_NIGHT, night)
	sn = sn * sn * (3.0 - 2.0 * sn)
	away *= Vector3.ONE.lerp(cool, sn)
	var L := 0.0
	var warm := LAMP_WARM
	var rock: PackedByteArray = d["rock"]
	var walls: PackedByteArray = d.get("stops", PackedByteArray())      # (what the players built: build.gd `_stops_in`)
	for l in lamps:
		if l.z <= 0.0:
			continue
		var s := l.w
		var wc := LAMP_WARM
		if s >= 2.0:
			s -= 2.0
			wc = FIRE_WARM
		var dd := Vector2(p.x - l.x, (p.y - l.y) * 1.3).length() / l.z
		if dd >= (RIM if smooth() else 1.0) or s <= 0.0:
			continue
		var lv := pool(dd, LAMP_FULL, 0, 0, false) * s if smooth() else float(3 if dd < 0.42 else (2 if dd < 0.72 else 1)) / 3.0 * s
		if lv <= L:
			continue
		lv *= past_rock(rock, _out_of_rock(rock, Vector2(l.x, l.y)), _out_of_rock(rock, p), walls)
		if lv > L:
			L = lv
			warm = wc
	var all: Vector4 = d.get("faint", Vector4.ZERO)
	if all.w > 0.0:
		L += (1.0 - L) * all.w * smoothstep(1.0, FAINT_FULL, at.distance_to(Vector2(all.x, all.y)) / all.z)
	for l in carried if hands else PackedVector4Array():
		var lv := _share_of(d, Vector2(l.x, l.y) - o, l.z, p) * l.w
		if lv > L:
			L = lv
			warm = LAMP_WARM
	var col := away.lerp(warm, L)
	return Color(col.x, col.y, col.z)


## How much of the land's own lamps' light (0 to 1, the brightest) reaches a point of chunk data `d` (the map's pixels):
## what the painter lays into a dug floor there, for a floor that is no part of the land's picture (den_floor.gd).
static func lamp_share(d: Dictionary, at: Vector2) -> float:
	var o: Vector2 = d["origin"]
	var most := 0.0
	for l in d["lamps"]:
		most = maxf(most, _share_of(d, Vector2(float(l[0]), float(l[1])) - o, float(l[2]), at - o))
	return most


## How much of one soft pool of this reach, standing at `from`, there is at `p` (both the chunk's own pixels).
static func _share_of(d: Dictionary, from: Vector2, reach: float, p: Vector2) -> float:
	var dd := Vector2(p.x - from.x, (p.y - from.y) * 1.3).length() / maxf(reach, 1.0)
	if dd >= RIM:
		return 0.0
	return pool(dd, LAMP_FULL, 0, 0, false) * past_rock(d["rock"], _out_of_rock(d["rock"], from), _out_of_rock(d["rock"], p), d.get("stops", PackedByteArray()))


## How dark it is at a point of chunk data `d` (the map's pixels) without a lamp: 0 by day in the open, 1 deep under the hill.
static func dimness(d: Dictionary, at: Vector2) -> float:
	var dk := _bilinear(d["dark"], (at - (d["origin"] as Vector2)) / float(T) - Vector2(0.5, 0.5) + Vector2(PADT, PADT))
	return clampf(maxf(dk * 1.5, night * 0.8), 0.0, 1.0)


## The tint for somebody standing in light `c`: they keep some of their own colour, and never go darker than
## ACTOR_MIN.
static func actor_tint(c: Color) -> Color:
	var k := 1.0 - ACTOR_KEEP
	return Color(maxf(lerpf(1.0, c.r, k), ACTOR_MIN), maxf(lerpf(1.0, c.g, k), ACTOR_MIN), maxf(lerpf(1.0, c.b, k), ACTOR_MIN))


## The same for a thing that is nobody (a chest, bones on the floor): by night on the moor as `actor_tint`, and darker the
## deeper it stands under the hill and the further from every player (`off`, world units).
static func thing_tint(c: Color, off: float) -> Color:
	var deep := clampf((NIGHT.z - maxf(c.r, maxf(c.g, c.b))) / (maxf(NIGHT.z - 1.0 + clampf(DEEP, 0.0, 0.95), 0.05)), 0.0, 1.0)
	var far := smoothstep(THING_NEAR.x, THING_NEAR.y, off)
	var k := 1.0 - lerpf(ACTOR_KEEP, lerpf(THING_KEEP, FAR_KEEP, far), deep)
	var low := lerpf(ACTOR_MIN, lerpf(THING_MIN, THING_FAR, far), deep)
	return Color(maxf(lerpf(1.0, c.r, k), low), maxf(lerpf(1.0, c.g, k), low), maxf(lerpf(1.0, c.b, k), low))


static func _bilinear(a: PackedFloat32Array, q: Vector2) -> float:
	var i0 := clampi(floori(q.x), 0, W - 1)
	var j0 := clampi(floori(q.y), 0, W - 1)
	var i1 := clampi(floori(q.x) + 1, 0, W - 1)
	var j1 := clampi(floori(q.y) + 1, 0, W - 1)
	var fx := clampf(q.x - floorf(q.x), 0.0, 1.0)
	var fy := clampf(q.y - floorf(q.y), 0.0, 1.0)
	return lerpf(lerpf(a[j0 * W + i0], a[j0 * W + i1], fx), lerpf(a[j1 * W + i0], a[j1 * W + i1], fx), fy)


## Is tile (i, j) of the chunk rock? (`rock` is the chunk's own picture of itself, PADT tiles wider each way.)
static func _rock_tile(rock: PackedByteArray, i: int, j: int) -> bool:
	return rock[clampi(j + PADT, 0, W - 1) * W + clampi(i + PADT, 0, W - 1)] > 0


## How much rock (map pixels) lies on the straight way from a to b (the chunk's own pixels), walked tile by tile: the
## shader's `rock_between`. (Asked for the tiles with a built wall or shut door, it says how much of those.)
static func rock_between(rock: PackedByteArray, a: Vector2, b: Vector2) -> float:
	var d := b - a
	var far := d.length()
	if far < 0.01:
		return 0.0
	var dir := d / far
	var ti := floori(a.x / T)
	var tj := floori(a.y / T)
	var si := 1 if dir.x >= 0.0 else -1
	var sj := 1 if dir.y >= 0.0 else -1
	var per_x := float(T) / absf(dir.x) if absf(dir.x) > 0.00001 else 1.0e9
	var per_y := float(T) / absf(dir.y) if absf(dir.y) > 0.00001 else 1.0e9
	var next_x := (float(ti + 1) * T - a.x if dir.x >= 0.0 else a.x - float(ti) * T) / float(T) * per_x
	var next_y := (float(tj + 1) * T - a.y if dir.y >= 0.0 else a.y - float(tj) * T) / float(T) * per_y
	var at := 0.0
	var sum := 0.0
	for n in 28:
		var to := minf(minf(next_x, next_y), far)
		if _rock_tile(rock, ti, tj):
			sum += to - at
		if to >= far:
			break
		at = to
		if next_x < next_y:
			ti += si
			next_x += per_x
		else:
			tj += sj
			next_y += per_y
	return sum


## A point in a tile of rock, moved just out into the nearest open tile beside it (if one is within BLOCK_OUT): the
## shader's `out_of_rock`.
static func _out_of_rock(rock: PackedByteArray, q: Vector2) -> Vector2:
	var ti := floori(q.x / T)
	var tj := floori(q.y / T)
	if not _rock_tile(rock, ti, tj):
		return q
	var fx := q.x - float(ti * T)
	var fy := q.y - float(tj * T)
	var best := BLOCK_OUT
	var r := q
	if float(T) - fy <= best and not _rock_tile(rock, ti, tj + 1):
		best = float(T) - fy
		r = Vector2(q.x, float(tj + 1) * T + 0.5)
	if fy <= best and not _rock_tile(rock, ti, tj - 1):
		best = fy
		r = Vector2(q.x, float(tj) * T - 0.5)
	if fx <= best and not _rock_tile(rock, ti - 1, tj):
		best = fx
		r = Vector2(float(ti) * T - 0.5, q.y)
	if float(T) - fx <= best and not _rock_tile(rock, ti + 1, tj):
		best = float(T) - fx
		r = Vector2(float(ti + 1) * T + 0.5, q.y)
	return r


## How much of a light gets past the rock on its way from `from` to `to` (1 all of it, 0 none): all of it through
## BLOCK_FREE map pixels of rock, less and less through the next BLOCK_FADE. The shader's `past_rock`, so somebody's
## tint dies away behind a wall as the ground under them does (version 138, Darren: "we don't want it to be cut off
## like the lantern was. We want to keep that for all lighting"; before, a tint was lit or not). `walls`: the tiles with a
## built wall or shut door (none: empty), which take it all in one tile, across the wall's own bar.
static func past_rock(rock: PackedByteArray, from: Vector2, to: Vector2, walls := PackedByteArray()) -> float:
	var past := clampf(1.0 - maxf(rock_between(rock, from, to) - BLOCK_FREE, 0.0) / BLOCK_FADE, 0.0, 1.0)
	if past <= 0.0 or walls.is_empty():
		return past
	return past * clampf(1.0 - (rock_between(walls, from, to) - WALL_FREE) / WALL_FADE, 0.0, 1.0)
