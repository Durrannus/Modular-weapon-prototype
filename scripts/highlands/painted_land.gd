extends RefCounted
## THE PAINTED HIGHLANDS (version 128). Darren, 15 December: "we need to work on the world look because the dungeon looks
## great but the world still uses old code art"; the simplified walls and ore "Yep that's fine"; the objects "ok push
## these in for me to test". The art thread's hand-off (highlands-world-pl-v1/handoff-v1, baked into
## art/highlands/painted/ by tools/new_art/cut_world.py) and its rules, worked out here for one chunk at a time:
##   open ground or rock: the tiles blurred (15 px) plus noise anchored to the world, so the edges are chipped off the
##     tile grid (what stops you stays on the tiles);
##   the ground: three 512 px grass paintings that join in any order, earth on paths and the yard, the dug floor, scree
##     a little darker;
##   rock with open ground below it shows its painted face (64 px, a little taller or shorter by noise), its foot
##     dithered into the ground with a contact shadow; every other rock shows its painted top fading to black: 18 px of
##     lit rock, then 44 px of fade in 9 dithered steps, its outermost 2 px a step brighter; past that the rock is black;
##   ore is the same wall in its own stone: an ore tile's face is the ore piece (look a or b), its top the ore's own top,
##     reaching about a tile up from the face, its join following the grey top's painted cracks;
##   dressing painted into the grass: tufts (more by a wall's foot), heather where the heather you can gather grows,
##     gorse on scrub, rubble on scree and by walls; the flower beds' clumps (what you gather) are the crisp flowers;
##   the crisp objects stand on the land (land_view.gd), each over a soft oval of the ground's shadow drawn here.
## VERSION 129 (Darren, 16 December: "You pick", then "Push them in"; the art thread's batch2-v1): the pond's water
## (`_water`: the water tiles' soft noisy edge, a dark wet bank, a dithered darker rim of grass, two bands of paler
## shallows, the north bank's shadow on the water), the snow where it lies round the Hound Den (`SN`: the snow
## painting for the grass, slush on paths, the snowy rock top, a cornice along every face's top with broken flecks and a
## thin shadow under it, snow banked at the foot of walls and over the foot's grass, no moor dressing), the heather you
## can gather as the crisp heather bushes, small drifts of thistles, toadstools, bracken and cotton grass (no fern since
## 17 December) (`drift`), and each standing object seated where it meets the ground (`_oval`: a tight contact shadow; `_seat`:
## trodden earth at the stations' feet, ash under the smelter, chips under the anvil).
## Cairns, standing stones and the rest not painted yet keep their old pictures (land_painter.gd). Darren's rules kept: no clustered or pitted ore; no loose rocks at walls or ore; walls and ore
## are mined as before; tin is the dark weapon tin.

const LandMap := preload("res://scripts/highlands/land_map.gd")
const LandGrow := preload("res://scripts/highlands/land_grow.gd")
const Snow := preload("res://scripts/highlands/snow.gd")
const Art := preload("res://scripts/art.gd")
const BuildPaint := preload("res://scripts/highlands/build_paint.gd")   # (base building: floors and coverings on rock)
const GranitePaint := preload("res://scripts/highlands/granite_paint.gd")
const Helper := preload("res://scripts/highlands/land_helper.gd")

const DIR := "res://art/highlands/painted/"
const T := 40                     # a tile, in art pixels
const CH := LandMap.CHUNK         # tiles a chunk
const PX := CH * T                # a chunk's picture, 640
const UP := 2.5                   # art pixels to one of the map's
const PL := 80                    # pixels looked at past the chunk's left, right and top
const PB := 140                   # and past its bottom (a face's foot can be 72 px under it, and a top reaches 62 px)
const RW := PX + PL * 2
const RH := PX + PL + PB
const TPL := 4                    # tiles looked at past the chunk's left, right and top (two for the blur)
const TPB := 6
const TW := CH + TPL * 2
const TH := CH + TPL + TPB
const RTW := RW / T               # the region's tiles across (20) and down (22, the last one half)
const RTH := (RH + T - 1) / T
const FACE_H := 64                # the painted face's height
const BAND := 18                  # lit rock on top before the fade
const RTOP := 62                  # where the top is black
const LIP := 8                    # a face's top rows blend into the top behind
const SIDE_IN := 5                # where a face ends sideways against rock, how far in its uneven edge lies as a rule ...
const SIDE_WOB := 8               # ... how far the noise moves that edge from row to row ...
const SIDE_MOST := 12             # ... and the most it takes off
const SIDE_BACK := 4              # that much rock stays between a side and open ground beyond it (a sliver isn't widened)
const SIDE_THIN := 28             # a face narrower than this along a row tapers away there (at 14 it is gone)
const FOOT := 12                  # the face's foot rows dithered into the ground
const SHADE := 7                  # and the contact shadow under it
const FLOOR_RAG := 1.6            # how far the paths' noise moves a dug floor's edge against open ground (version 138:
                                  # up to 12 px each way, 7 as a rule; the floor's own "floor" noise is about 1 px)
const FLOOR_DITHER := 0.7         # ... and how wide the edge is dithered there (about 8 px, as a path's: the path's 0.35
                                  # on a slope half as steep)
const FLOOR_WORN := 0.32          # and how far outside that edge the ground is worn (dithered a tenth darker, as a path's rim)
const ORE_UP := 110               # how far above a face's foot the ore tile's own top can reach (64 + 46)
const BLACK := [7, 6, 9]
const BAYER := [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]
const DRESS := {"tufts": [34, 26], "heather": [36, 28], "gorse": [38, 30], "rubble": [40, 22]}
const BLOBS := [[64, 64], [192, 64], [64, 192], [192, 192]]
const SNOW_PATH := [0.74, 0.76, 0.80]   # a path through snow: trodden slush (the art thread's stand-in) ...
const SNOW_CORE := [0.50, 0.56, 0.66]   # ... its middle dark wet earth
const DRIFT_EVERY := 34                 # a drift of small plants on about one grass tile in this many (LandGrow's moor)
const DRIFTS := {
	"lee": ["bracken_a", "bracken_b", "thistle_a", "thistle_b"],   # by the foot of the rock
	"wet": ["cotton_grass_a", "cotton_grass_b"],                   # by water
	"open": ["thistle_a", "thistle_b", "thistle_b", "toadstools"],  # out on the moor
}   # (no fern: Darren 17 December, "don't like the fern"; its places went to bracken and thistles, Claude's choice)
const SHADOW_K := 0.74            # the ground under an object's shadow
const SHADOW_IN := 0.64           # and under its middle (version 129)
## The rock's top (seen from above, and the black past it) is marked in the picture's alpha, so the light's shader
## knows it pixel by pixel (shaders/highlands_light.gdshader `painted`): lamps do not light it.
## Version 138 (Darren, 22 December: "we don't want it to be cut off like the lantern was. We want to keep that for
## all lighting"): the same alpha says how deep in the rock each pixel of a top's RIM is, and how high up its wall
## each pixel of a FACE is, so every light follows what is painted (the chipped edge, the face down to its own foot)
## and never stops on a tile's line:
##   255                  ground (open ground, paths, dug floor, water) and anything laid over the land;
##   TOP_A (254)          the rock's top deeper than RIM_D in;
##   RIM_A - (d - 1)      the top's rim, d steps (four ways, 1 to RIM_D) from open ground or a face: 253 down to 214;
##   1 to FACE_MOST       a face, as many steps (four ways, over the face) from open ground: its height above its
##                        own foot, or less beside a step in the wall, where the higher foot is nearer.
## `is_top`, `rim_depth` and `face_up` read it back; the shader and land_painter.gd `_light` do the same.
const TOP_A := 254
const RIM_D := 40
const RIM_A := 253
const TOP_LOW := 200
const FACE_MOST := 120


## Is this alpha (0 to 255) the mark of a rock's top?
static func is_top(a8: int) -> bool:
	return a8 >= TOP_LOW and a8 < 255


## How deep in the rock a top pixel with this alpha is: 1 to RIM_D on the rim, 0 deeper (or not a top).
static func rim_depth(a8: int) -> int:
	if a8 <= RIM_A and a8 > RIM_A - RIM_D:
		return RIM_A - a8 + 1
	return 0


## How many pixels up its wall, from the open ground at its foot, a face pixel with this alpha is (0: not a face).
static func face_up(a8: int) -> int:
	return a8 if a8 > 0 and a8 < TOP_LOW else 0

static var ON := true             # (a switch for the tests: false paints the old 40 px kit's land everywhere)
static var ready := false
static var grass: Array = []      # the three grass paintings (Images)
static var _black := PackedByteArray()      # the heart of a hill: a chunk of nothing but the rock's black, marked as its top
static var earth := PackedByteArray()
static var floor_ := PackedByteArray()
static var face := PackedByteArray()
static var foot := PackedByteArray()
static var tops: Array = []       # grey, copper, tin: PackedByteArray each, 512 x 512 RGBA
static var grey_l := PackedByteArray()      # the grey top's lightness, 8th to 92nd percentile made 0..255
static var ore_face: Array = []   # copper, tin: the whole wall in the ore's stone, 512 x 64 RGBA (version 142)
static var noise: Array = []      # three 512 x 512 RGB noises
static var amount := {}           # noise name -> [file, channel, amount]
static var dress := {}            # dressing name -> 256 x 256 RGBA
static var water := PackedByteArray()      # the pond's painting (version 129), 512 x 512 RGB(A)
static var snow := PackedByteArray()       # the snow ground (version 129)
static var top_snow := PackedByteArray()   # the snowy rock top (version 129)
static var objects: Image         # the crisp objects' sheet
static var obj_data := PackedByteArray()
static var pieces := {}           # piece name -> {rect, foot, stands_x, ground_shadow, low}
static var piece_of := {}         # a thing's name on the map -> its piece (set by land_painter.gd)
static var bay := PackedFloat32Array()
static var kk := PackedFloat32Array()       # the top's fade: [dist * 16 + bayer step]
static var wt := {}               # blur size -> PackedFloat32Array(40 * 5): a pixel's share of each of five tiles
static var painted_in := {}       # a thing's name on the map -> true: a low plant painted into the ground, not stood
                                  # (land_painter.gd: the kit's things with no picture of their own; version 129)

## GROWN IN, NOT STUCK ON (version 129, Darren 16 December 19:51Z: "The plants and trees looked placed ontop fix this
## it's a rule I made that every object needs to join the world not look like it's stuck ontop"). The moor's own grass
## blades (1 px, no outline, in the colours of the art thread's tufts) stand in front of every plant's, bush's, tree's,
## stump's and boulder's foot, rooted in the ground before it; in the snow a little bank of snow lies against it instead.
## Round a tree, stump or boulder the ground is damper and greener, a tree's crown shades the ground beside it, and
## what falls from it lies there (needles, berries, twigs, chips, pebbles). Claude's, from Darren's rule.
## Version 131: the moor green ground (Darren 18 December, "I like green ground B"): the same six colours put
## through the art thread's B tone (grass hue +30 degrees, saturation x 0.60, value x 0.74), which are the colours
## of its re-toned tufts.png (the ochre ones were 91,90,35 102,95,36 135,116,53 145,117,51 178,148,66 192,158,71).
const BLADE := [[55, 67, 42], [64, 75, 46], [90, 100, 63], [99, 107, 66], [120, 132, 82], [130, 142, 88]]
const BANK := [[206, 213, 224], [163, 168, 176], [151, 157, 167]]   # the drift's lit rim, its snow in the object's shade, a fleck
const DAMP := [0.78, 0.85, 0.74]  # the ground round a foot: darker and greener
const CROWN := [0.84, 0.85, 0.88] # under a tree's crown
const NEAR := [0.74, 0.80, 0.72]  # right under a small plant
const LITTER := {
	"pine": [[124, 74, 46], [152, 98, 60]], "pine_b": [[124, 74, 46], [152, 98, 60]],   # needles
	"rowan": [[178, 38, 42], [96, 104, 46]],                                               # berries, leaves
	"dead_tree": [[118, 104, 92], [84, 74, 68]], "log": [[198, 164, 112], [150, 112, 76]], # twigs, chips
	"stump": [[198, 164, 112], [150, 112, 76]], "boulder": [[150, 150, 156], [104, 104, 112]],   # chips, pebbles
	"stump_pine": [[198, 164, 112], [150, 112, 76]], "stump_pine_b": [[198, 164, 112], [150, 112, 76]],
	"stump_rowan": [[190, 178, 150], [132, 124, 108]], "lantern": [[150, 150, 156], [104, 104, 112]],
	"boulder_b": [[150, 150, 156], [104, 104, 112]], "boulder_c": [[150, 150, 156], [104, 104, 112]],
	"cairn_a": [[150, 150, 156], [104, 104, 112]], "cairn_b": [[150, 150, 156], [104, 104, 112]],
	"stone_a": [[150, 150, 156], [104, 104, 112]], "stone_b": [[150, 150, 156], [104, 104, 112]],
}
const TREES := ["pine", "pine_b", "rowan", "dead_tree"]
## Low things painted into the ground that come in more than one shape: which one is by where it lies (the map only says
## "rubble" or "bones"). Stand-ins: tools/new_art/make_moor.py.
const VARIED := {"rubble_a": ["rubble_a", "rubble_b", "rubble_c"], "bones_a": ["bones_a", "bones_b", "bones_c"]}
const FEET_OF := ["pine", "pine_b", "rowan", "dead_tree", "stump", "log", "boulder", "boulder_b", "boulder_c",
		"cairn_a", "cairn_b", "stone_a", "stone_b", "barrel", "scrap_a", "scrap_b", "scrap_c", "post",
		"stump_pine", "stump_pine_b", "stump_rowan"]   # the standing pieces with grass at their feet (version 138: each tree's own stump)
## Lantern post A (version 138) stands on dug floor, where no grass grows: the floor round its foot is a little
## darker (SOOT) with a few chips of stone, and its contact shadow lies under it, but no grass is laid over its foot.
const SET_IN := ["lantern"]
const SOOT := [0.80, 0.80, 0.83]
## ... and dust is heaped a pixel or three up its foot, as grass grows up a tree's (the art thread's hand-off: "Grow
## its foot into the ground like the other painted pieces"). A lantern is never dimmed and always stands in its own
## lamp's light, so the dust is the dug floor's colour AS THAT LIGHT SHOWS IT (read off the game's own picture, by
## day in a tunnel): the heap's lit top, the dust in the post's shade, a darker grain. Claude's stand-in.
const DUST := [[214, 152, 100], [178, 124, 78], [146, 100, 62]]
## The crisp cairns and standing stones (version 129, the art thread's batch 3: Darren "Do all but animals", "Yes"), in
## place of the 4 December teal ones; pebbles lie round them as round the boulders.
const STONES := ["cairn_a", "cairn_b", "stone_a", "stone_b"]
## SNOW ON THINGS (batch 3): a piece with a picture "<piece>_snow" (the same size and foot, snow lying on it) shows that
## picture where it stands in the snow: standing ones by land_view.gd (land_painter.gd `painted_snow`), the low plants
## and heather painted into the snow here with a bank of snow at their foot. Those without one (reeds, cotton grass,
## the small plants) are under the snow.
const SNOWY := "_snow"
## The boulders' types (Darren 17 December: "Need another type of boulder or two"): the world's six kinds of boulder
## (the map's boulder_0 to boulder_5) take them in turn, as many as there are pictures (land_painter.gd `_piece_for`).
const BOULDERS := ["boulder", "boulder_b", "boulder_c"]
const FEET_M := 24                # an overlay's room past its piece each side
const FEET_UP := 12               # its rows over the foot's row ...
const FEET_H := 17                # ... its height (4 rows under the foot's row)
const FEET_N := 4                 # overlays for each piece: which one by where it stands
static var bottoms := {}          # piece -> PackedInt32Array: each column's lowest drawn row (-1: nothing drawn)
static var feet: Image            # the overlays drawn over a standing piece's foot (land_view.gd `_feet`): grass, then snow
static var feet_at := {}          # piece -> [x of its first overlay, an overlay's width, the foot's x in it]


static func load_art() -> void:
	if ready:
		return
	var book: Dictionary = Art.json("highlands/painted/painted.json")
	if book.is_empty():
		return
	for n in ["grass_a", "grass_b", "grass_c"]:
		grass.append(_img(n))
	earth = _img("path_earth").get_data()
	floor_ = _img("dug_floor").get_data()
	face = _img("face_grey").get_data()
	foot = _img("face_grey_foot").get_data()
	for n in ["top_grey", "top_copper", "top_tin"]:
		tops.append(_top(n).get_data())
	for n in ["face_copper_full", "face_tin_full"]:
		ore_face.append(_img(n).get_data())
	for n in ["noise_a", "noise_b", "noise_c"]:
		var im := Art.image(DIR + n + ".png")
		im.convert(Image.FORMAT_RGB8)
		noise.append(im.get_data())
	amount = book.get("noise", {})
	for n in DRESS:
		dress[n] = _img(n).get_data()
	objects = _img("objects")
	obj_data = objects.get_data()
	if Art.image(DIR + "water.png") != null:
		water = _img("water").get_data()
		snow = _img("snow").get_data()
		top_snow = _top("top_snow").get_data()
	pieces = book.get("objects", {})
	_make_feet()
	# The grey top's lightness, so an ore top's join runs along the painted cracks (the thread's "SNAP").
	var g: PackedByteArray = tops[0]
	var l := PackedInt32Array()
	l.resize(512 * 512)
	for i in 512 * 512:
		l[i] = int(g[i * 4]) + int(g[i * 4 + 1]) + int(g[i * 4 + 2])
	var sorted := l.duplicate()
	sorted.sort()
	var lo := float(sorted[int(sorted.size() * 0.08)])
	var hi := float(sorted[int(sorted.size() * 0.92)])
	grey_l.resize(512 * 512)
	for i in 512 * 512:
		grey_l[i] = clampi(roundi((float(l[i]) - lo) / maxf(hi - lo, 1.0) * 255.0), 0, 255)
	bay.resize(16)
	for i in 16:
		bay[i] = (float(BAYER[i]) + 0.5) / 16.0
	kk.resize((RTOP + 1) * 16)
	for d in RTOP + 1:
		for b in 16:
			var k := clampf(1.0 - float(d - 1 - BAND) / float(RTOP - BAND) + (bay[b] - 0.5) * 0.12, 0.0, 1.0)
			k = pow(k, 1.3)
			kk[d * 16 + b] = floorf(k * 9.0) / 9.0
	for s in [15, 13, 16, 12, 10, 8]:
		wt[s] = _weights(float(s))
	var hill := PackedByteArray()
	hill.resize(PX * PX * 4)
	hill.fill(TOP_A)
	for i in PX * PX:
		hill[i * 4] = BLACK[0]
		hill[i * 4 + 1] = BLACK[1]
		hill[i * 4 + 2] = BLACK[2]
	_black = hill
	GranitePaint.load_art()
	_lay_helper()
	ready = true


## The land helper's kit (version 142, land_helper.gd): every picture and table of steps 1 to 6.
static func _lay_helper() -> void:
	var at := {
		Helper.NA: noise[0], Helper.NB: noise[1], Helper.NC: noise[2],
		Helper.GRASS_A: (grass[0] as Image).get_data(), Helper.GRASS_B: (grass[1] as Image).get_data(), Helper.GRASS_C: (grass[2] as Image).get_data(),
		Helper.EARTH: earth, Helper.FLOOR: floor_, Helper.FACE: face, Helper.FOOT: foot,
		Helper.TOP_G: tops[0], Helper.TOP_C: tops[1], Helper.TOP_T: tops[2], Helper.GREY_L: grey_l,
		Helper.WATER: water, Helper.SNOW: snow, Helper.TOP_S: top_snow if not top_snow.is_empty() else tops[0],
		Helper.BAY: bay, Helper.KK: kk,
		Helper.W15: wt[15], Helper.W13: wt[13], Helper.W16: wt[16], Helper.W12: wt[12], Helper.W10: wt[10], Helper.W8: wt[8],
	}
	for i in 2:
		at[Helper.ORE0 + i] = ore_face[i]
	Helper.lay_kit(at, PackedInt64Array([LandMap.WATER, LandMap.ROCK, LandMap.TIN, LandMap.COPPER, LandMap.PATH, LandMap.YARD, LandMap.FLOOR, LandMap.SCREE]), PX, RW * RH)


## ... and the numbers they are worked out with (land.c's A_ names, in their order).
static func _nums() -> PackedFloat64Array:
	return PackedFloat64Array([
		float(amount["open"][2]) / 127.0, float(amount["hvar"][2]) / 127.0, float(amount["ore"][2]) / 127.0,
		float(amount["path"][2]) / 127.0, float(amount["floor"][2]) / 127.0, FLOOR_RAG / 127.0, float(amount["scree"][2]) / 127.0,
		float(amount["wob"][2]) / 127.0, float(amount["reach"][2]) / 127.0,
		FLOOR_DITHER, FLOOR_WORN, WATER_WOB,
		SNOW_PATH[0], SNOW_PATH[1], SNOW_PATH[2], SNOW_CORE[0], SNOW_CORE[1], SNOW_CORE[2],
	])


static func _img(name: String) -> Image:
	var im := Art.image(DIR + name + ".png")
	im.convert(Image.FORMAT_RGBA8)
	return im


## A rock top's painting: the one joined to meet itself where there is one (version 139). The approved grey top is four
## 256 px pieces that do not match along its middle row and column, and the snowy top does not meet itself at its
## edges, so laid edge to edge each drew a dead straight level and upright step across the rock every 512 px (the
## Overseer, 22 December: "dead straight and at exactly the same height in the rock on BOTH sides of the tunnel").
## `tools/new_art/join_tops.py` makes "<name>_joined.png" beside the approved painting, which is not changed: a band
## along each bad line is the same painting from half a picture away, cut in along the paths where the two differ
## least, so every pixel is still one of the painting's own.
static func _top(name: String) -> Image:
	return _img(name + "_joined") if FileAccess.file_exists(DIR + name + "_joined.png") else _img(name)


## A pixel's share of the five tiles round its own (-2 .. 2) under a blur of size s: the blur of a tile map worked out
## from the tiles, not the pixels.
static func _weights(s: float) -> PackedFloat32Array:
	var w := PackedFloat32Array()
	w.resize(T * 5)
	for u in T:
		for a in 5:
			var lo := float((a - 2) * T) - (float(u) + 0.5)
			w[u * 5 + a] = _phi((lo + float(T)) / s) - _phi(lo / s)
	return w


static func _phi(z: float) -> float:
	var x := absf(z) / sqrt(2.0)
	var t := 1.0 / (1.0 + 0.3275911 * x)
	var y := 1.0 - (((((1.061405429 * t - 1.453152027) * t) + 1.421413741) * t - 0.284496736) * t + 0.254829592) * t * exp(-x * x)
	return 0.5 * (1.0 + (y if z >= 0.0 else -y))


## One tile of the region blurred: `mask` holds 1 where the kind is, on the tile grid; (gi, gj) is the tile there.
static func _blur(mask: PackedByteArray, w: PackedFloat32Array, gi: int, gj: int, out: PackedFloat32Array, hx: PackedFloat32Array) -> void:
	for b in 5:
		var row := (gj + b - 2) * TW + gi - 2
		var m0 := float(mask[row])
		var m1 := float(mask[row + 1])
		var m2 := float(mask[row + 2])
		var m3 := float(mask[row + 3])
		var m4 := float(mask[row + 4])
		for u in T:
			var o := u * 5
			hx[b * T + u] = m0 * w[o] + m1 * w[o + 1] + m2 * w[o + 2] + m3 * w[o + 3] + m4 * w[o + 4]
	for v in T:
		var o := v * 5
		var w0 := w[o]
		var w1 := w[o + 1]
		var w2 := w[o + 2]
		var w3 := w[o + 3]
		var w4 := w[o + 4]
		for u in T:
			out[v * T + u] = hx[u] * w0 + hx[T + u] * w1 + hx[2 * T + u] * w2 + hx[3 * T + u] * w3 + hx[4 * T + u] * w4


## How many of the 25 tiles round (gi, gj) the mask holds.
static func _around(mask: PackedByteArray, gi: int, gj: int) -> int:
	var n := 0
	for b in range(-2, 3):
		var row := (gj + b) * TW + gi
		for a in range(-2, 3):
			n += mask[row + a]
	return n


static func _h(a: int, b: int, c: int) -> int:
	var h := (a * 73856093) ^ (b * 19349663) ^ (c * 83492791)
	h = (h ^ (h >> 13)) * 1274126177
	return (h ^ (h >> 16)) & 0x7fffffff


## The picture of chunk (cx, cy): {"img": PX x PX Image, "floor": PackedByteArray PX x PX (1 path, 2 dug floor, 3
## water: version 129), "snow": PackedByteArray PX x PX (1 under the snow painting; empty away from the snow)}.
## `art` and `sheets` are the painter's (for the old shadows of things not painted yet); `glow` gets the ore faces'
## shining pixels as Vector3i(x, y, 1 copper / 0 tin), like the old veins (land_light.gd).
static func paint(m: LandMap, cx: int, cy: int, art: Dictionary, sheets: Dictionary, glow = null) -> Dictionary:
	var x0 := cx * CH
	var y0 := cy * CH
	var ox := x0 * T
	var oy := y0 * T
	# The tiles in and round the chunk.
	var KG := PackedByteArray()
	KG.resize(TW * TH)
	var n_open := 0
	for gj in TH:
		for gi in TW:
			var k := m.kind(x0 - TPL + gi, y0 - TPL + gj)
			if not LandMap.rocky(k):
				n_open += 1
				if not m.trodden.is_empty() and k != LandMap.FLOOR and m.trodden.has(Vector2i(x0 - TPL + gi, y0 - TPL + gj)):
					k = LandMap.PATH      # (version 142: trodden to slush in front of the Hound Den's mouth; only painted so)
			KG[gj * TW + gi] = k
	if n_open == 0:
		# The heart of a hill: black.
		var hill := Image.create_empty(PX, PX, false, Image.FORMAT_RGBA8)
		hill.set_data(PX, PX, false, Image.FORMAT_RGBA8, _black)
		var none := PackedByteArray()
		none.resize(PX * PX)
		return {"img": hill, "floor": none}
	# How deep the snow is at the chunk's tile corners (version 129; empty away from the snow).
	var snowy := not snow.is_empty() and Snow.chunk(m, cx, cy) > 0
	var DP := PackedFloat32Array()
	if snowy:
		var W1 := CH + 1
		DP.resize(W1 * W1)
		for j in W1:
			for i in W1:
				DP[j * W1 + i] = Snow.depth(m, float(x0 + i), float(y0 + j))
	# Steps 1 to 6: by the land helper where there is one (version 142: the same sums in C, land_helper.gd), else here.
	var SQ := BuildPaint.squares(m, x0, y0)
	var got: Dictionary = Helper.land(KG, x0, y0, T, DP, _nums(), SQ) if Helper.quick() else {}
	if got.is_empty():
		got = _land(KG, x0, y0, DP, glow, SQ)
	elif glow != null:
		Helper.glowing(got["glow"], glow)
	var out: PackedByteArray = got["out"]
	var FL: PackedByteArray = got["floor"]
	var SN: PackedByteArray = got["snow"]
	var O: PackedByteArray = got["open"]
	var FY0: PackedByteArray = got["foot"]
	GranitePaint.lay(m, cx, cy, out, O, FL, SN if snowy else PackedByteArray(), {"face": face, "tops": tops, "noise": noise[2], "wob": float(amount["wob"][2]) / 127.0})
	# 7. Dressing painted into the grass, never on paths or dug floor.
	var world := int(m.seed_value & 0xffff) * 31
	for gty in range(y0 - 2, y0 + CH + 2):
		for gtx in range(x0 - 2, x0 + CH + 2):
			var k := m.kind(gtx, gty)
			var h := _h(gtx, gty, 7 + world)
			var px := gtx * T + 8 + h % 24
			var py := gty * T + 10 + (h >> 5) % 22
			var ri := (py - oy + PL) * RW + px - ox + PL
			if py - oy + PL < 0 or py - oy + PL >= RH or px - ox + PL < 0 or px - ox + PL >= RW or O[ri] == 0:
				continue
			if px - ox >= 0 and px - ox < PX and py - oy >= 0 and py - oy < PX:
				if snowy and SN[(py - oy) * PX + px - ox] == 1:
					continue      # (no moor dressing on snow)
			elif not snow.is_empty() and snow_px(m, px, py):
				continue          # (the same test for a neighbour's dressing that reaches in: no seam at the chunk's edge)
			var near_foot := int(FY0[ri]) < 30
			if k == LandMap.SCRUB and not m.tidy.has(Vector2i(gtx, gty)):
				_put(out, O, FL, "gorse", h >> 9, px - ox, py - oy, ox, oy)
			elif k == LandMap.SCREE:
				# (the places builder, 23 December, for the Overseer: "scattered so evenly it looks stamped")
				for q in _fallen(gtx, gty, world):
					if not snow.is_empty() and snow_px(m, int(q[0]), int(q[1])):
						continue      # (its own spot is under the snow, though the tile's is not)
					_put(out, O, FL, "rubble", int(q[2]), int(q[0]) - ox, int(q[1]) - oy, ox, oy)
			elif k == LandMap.GRASS:
				if near_foot and h % 5 < 2:
					_put(out, O, FL, "rubble" if h % 7 == 0 else "tufts", h >> 9, px - ox, py - oy, ox, oy)
				elif h % 9 == 0:
					_put(out, O, FL, "tufts", h >> 9, px - ox, py - oy, ox, oy)
				# A drift of small plants (version 129), but those that have been gathered.
				for q in drift(m, gtx, gty):
					if not m.is_picked(int(q["x"]), int(q["y"])):
						_plant(out, O, q["n"], int(q["px"]) - ox, int(q["py"]) - oy, q["f"], ox, oy)
	# The heather you can gather, where it grows (land_map's plants): a heather bush each, gone once picked.
	for dj in range(-1, 2):
		for di in range(-1, 2):
			for pl in m.plants_in(cx + di, cy + dj):
				if not str(pl["n"]).begins_with("heath_") or m.is_picked(int(pl["x"]), int(pl["y"])):
					continue
				var fx := roundi(float(pl["x"]) * UP) - ox
				var fy := roundi(float(pl["y"]) * UP) - oy
				var hh := _h(int(pl["x"]), int(pl["y"]), 3)
				if pieces.has("heather_a"):
					# the crisp heather bushes (version 129), seated in the ground like the objects
					var hn := "heather_a" if hh % 2 == 0 else "heather_b"
					var hf := (hh >> 1) % 2 == 1
					_oval(out, O, pieces[hn], fx, fy, hf)
					if not snow.is_empty() and pieces.has(hn + SNOWY) and snow_px(m, fx + ox, fy + oy):
						_piece(out, hn + SNOWY, fx, fy, hf)       # (batch 3: snow on it, and banked at its foot)
						_bank(out, PX, PX, hn, fx, fy, _h(fx + ox, fy + oy, 37), hf)
					else:
						_piece(out, hn, fx, fy, hf)
						_tufts(out, PX, PX, O, hn, fx, fy, hf, _h(fx + ox, fy + oy, 5))
				else:
					_put(out, O, FL, "heather", hh, fx, fy - 10, ox, oy)
	# The flower beds' clumps (what you gather as flowers): the crisp flowers, their feet where the clumps stand.
	for ty in range(y0 - 1, y0 + CH + 1):
		for tx in range(x0 - 1, x0 + CH + 1):
			for cl in LandGrow.flower_clumps(m, tx, ty):
				var fx := int(cl[0])
				var fy := int(cl[1])
				if m.is_picked(fx, fy) or Snow.snowy_px(m, Vector2(fx, fy)):
					continue
				var n := int(str(cl[2]).trim_prefix("flower_"))
				var fn: String = ["flowers_a", "flowers_b", "flowers_c"][n % 3]
				var px := roundi(float(fx) * UP) - ox
				var py := roundi(float(fy) * UP) - oy
				_near(out, O, fn, px, py, false, ox, oy)
				_piece(out, fn, px, py, false)
				_tufts(out, PX, PX, O, fn, px, py, false, _h(px + ox, py + oy, 5))
	# 8. What stands on the land: first the ground under the things that stand (a tree's crown's shade, the damp round
	# a foot, what falls from it, the contact shadow; the stations' seats; the old shadow for the old pictures), then
	# the low plants painted into the ground (version 129: bracken, gorse, juniper, reeds, cotton grass), nearer over
	# farther, each with the moor's grass over its foot.
	var stood: Array = []
	for dj in range(-1, 2):
		for di in range(-1, 2):
			stood.append_array(m.things_in(cx + di, cy + dj))
	stood.sort_custom(func(a, b): return float(a["y"]) < float(b["y"]))
	var low: Array = []
	for t in stood:
		var name := str(t["n"])
		var fx := roundi(float(t["x"]) * UP) - ox
		var fy := roundi(float(t["y"]) * UP) - oy
		if piece_of.has(name):
			if painted_in.has(name):
				low.append(t)
				continue
			var pn := str(piece_of[name])
			var pc: Dictionary = pieces[pn]
			var flip := bool(t.get("f", false))
			_seat(out, O, FL, pn, pc, fx, fy, flip, ox, oy)
			var in_snow := not snow.is_empty() and snow_px(m, fx + ox, fy + oy)
			_root(out, O, pn, fx, fy, flip, in_snow, ox, oy)
			if bool(pc["ground_shadow"]):
				_oval(out, O, pc, fx, fy, flip)
			continue
		if Snow.snowy_px(m, Vector2(float(t["x"]), float(t["y"]))):
			continue
		var info: Dictionary = art.get(name, {})
		if not info.has("shadow"):
			continue
		var sh: Image = sheets.get(str(info.get("shadow_sheet", "art_things")))
		if sh == null:
			continue
		var s: Array = info["shadow"]
		var sat: Array = info["shadow_at"]
		_shadow(out, O, sh, Rect2i(s[0], s[1], s[2], s[3]), fx + int(sat[0]), fy + int(sat[1]))
	for t in low:
		if m.is_picked(int(t["x"]), int(t["y"])):
			continue              # (gathered: wild_plants.gd)
		var pn := str(piece_of[str(t["n"])])
		if VARIED.has(pn):
			pn = str(VARIED[pn][_h(int(t["x"]), int(t["y"]), 61) % 3])
		var pc: Dictionary = pieces[pn]
		var fx := roundi(float(t["x"]) * UP) - ox
		var fy := roundi(float(t["y"]) * UP) - oy
		var flip := bool(t.get("f", false))
		if not snow.is_empty() and snow_px(m, fx + ox, fy + oy):
			if not pieces.has(pn + SNOWY):
				continue          # (a low plant with no snowy picture is under the snow)
			_oval(out, O, pc, fx, fy, flip)
			_piece(out, pn + SNOWY, fx, fy, flip)          # (batch 3: snow on it, and banked at its foot)
			_bank(out, PX, PX, pn, fx, fy, _h(fx + ox, fy + oy, 37), flip)
			continue
		if bool(pc["ground_shadow"]):
			_oval(out, O, pc, fx, fy, flip)
		else:
			_near(out, O, pn, fx, fy, flip, ox, oy)
		_piece(out, pn, fx, fy, flip)
		_tufts(out, PX, PX, O, pn, fx, fy, flip, _h(fx + ox, fy + oy, 5))
	BuildPaint.lay(m, cx, cy, out, O)        # (base building: laid floors, built walls' shade, coverings on rock)
	return {"img": Image.create_from_data(PX, PX, false, Image.FORMAT_RGBA8, out), "floor": FL, "snow": SN}


## Steps 1 to 6 of a chunk's picture, all from its tiles `KG` (TW x TH, TPL past its left, right and top) and, in the
## snow, the snow's depth at its tile corners `DP`: {"out": the picture so far, "floor", "snow", "open": the region's
## open pixels, "foot": how far below a wall's foot each is}. THE SAME SUMS STAND IN C in tools/land_helper/land.c,
## which paints instead of this wherever its file is found (about twenty times as fast): change both or neither, and
## tests/highlands_helper.gd holds them to the same bytes.
## `SQ`: the boxes made open or rock whatever the noise says (base building's coverings: build_paint.gd `squares`).
static func _land(KG: PackedByteArray, x0: int, y0: int, DP: PackedFloat32Array, glow = null, SQ := PackedInt64Array()) -> Dictionary:
	var ox := x0 * T
	var oy := y0 * T
	var snowy := not DP.is_empty()
	# The tiles, as masks on the grid.
	var NG := TW * TH
	var RK := PackedByteArray()
	var NR := PackedByteArray()
	var MP := PackedByteArray()
	var MY := PackedByteArray()
	var MF := PackedByteArray()
	var MO := PackedByteArray()
	var MS := PackedByteArray()
	var MC := PackedByteArray()
	var MT_ := PackedByteArray()
	var MW := PackedByteArray()
	# (Packed arrays are copied into an Array, so each is sized by name.)
	RK.resize(NG); NR.resize(NG); MP.resize(NG); MY.resize(NG); MF.resize(NG)
	MO.resize(NG); MS.resize(NG); MC.resize(NG); MT_.resize(NG); MW.resize(NG)
	var n_ore := 0
	var n_water := 0
	for gj in TH:
		for gi in TW:
			var g := gj * TW + gi
			var k := int(KG[g])
			var r := LandMap.rocky(k)
			RK[g] = 1 if r else 0
			NR[g] = 0 if r else 1
			MP[g] = 1 if k == LandMap.PATH else 0
			MY[g] = 1 if k == LandMap.YARD else 0
			MF[g] = 1 if k == LandMap.FLOOR else 0
			MO[g] = 1 if (not r and k != LandMap.FLOOR) else 0
			MS[g] = 1 if k == LandMap.SCREE else 0
			MC[g] = 1 if k == LandMap.COPPER else 0
			MT_[g] = 1 if k == LandMap.TIN else 0
			if k == LandMap.WATER:
				MW[g] = 1
				n_water += 1
			if k == LandMap.COPPER or k == LandMap.TIN:
				n_ore += 1
	var out := PackedByteArray()
	out.resize(PX * PX * 4)
	var FL := PackedByteArray()          # the output's ground: 1 path, 2 dug floor
	FL.resize(PX * PX)
	var N := RW * RH
	var nA: PackedByteArray = noise[0]
	var nB: PackedByteArray = noise[1]
	var nC: PackedByteArray = noise[2]
	var a_open := float(amount["open"][2]) / 127.0
	var a_hvar := float(amount["hvar"][2]) / 127.0
	var buf := PackedFloat32Array()
	buf.resize(T * T)
	var buf2 := PackedFloat32Array()
	buf2.resize(T * T)
	var hx := PackedFloat32Array()
	hx.resize(T * 5)
	# 1. Open ground or rock, the edges chipped off the tile grid.
	var O := PackedByteArray()
	O.resize(N)
	var CA := PackedByteArray()          # each region tile's open tiles among the 25 round it
	CA.resize(RTW * RTH)
	var w15: PackedFloat32Array = wt[15]
	for rty in RTH:
		for rtx in RTW:
			var gi := rtx + TPL - PL / T
			var gj := rty + TPL - PL / T
			var c := _around(NR, gi, gj)
			CA[rty * RTW + rtx] = c
			if c == 0:
				continue
			var py0 := rty * T
			var px0 := rtx * T
			var rows := mini(T, RH - py0)
			if c == 25:
				for v in rows:
					var r := (py0 + v) * RW + px0
					for u in T:
						O[r + u] = 1
				continue
			_blur(NR, w15, gi, gj, buf, hx)
			for v in rows:
				var r := (py0 + v) * RW + px0
				var wy := (oy - PL + py0 + v) & 511
				for u in T:
					var ni := ((wy << 9) | ((ox - PL + px0 + u) & 511)) * 3
					if buf[v * T + u] + float(int(nA[ni]) - 128) * a_open > 0.5:
						O[r + u] = 1
	BuildPaint.fill(O, SQ)                   # (base building: the rock is square round a covered tile)
	# QUICKER, NOTHING PAINTED DIFFERENTLY (version 140): most tiles of a chunk are nowhere near the rock's edge, and
	# every pixel of such a tile comes out the same whatever is worked out for it. TC classes each region tile:
	#   1 OPEN: all 25 tiles round it are open ground. Every pixel is open, and rock is at least two tiles above.
	#   2 DEEP: rock with no tile that may hold an open pixel (CA > 0) in the two tiles each side and above and the
	#     four below (a face stands at most FACE_H + the noise, under two tiles, over the open pixel at its foot).
	#     Every pixel is rock, no face, and more than RTOP from open ground and from any face: black.
	#   0: worked out pixel by pixel, as before.
	# Steps 2, 3 and 6 step over the tiles of classes 1 and 2 whole. (Checked: the pictures, marks, floor, snow and
	# glow of 456 chunks of three worlds are the same to the byte as before.)
	var up_most := FACE_H + roundi(128.0 * a_hvar)       # no face pixel is further above its foot than this
	var TC := PackedByteArray()
	TC.resize(RTW * RTH)
	for rty in RTH:
		for rtx in RTW:
			var c := int(CA[rty * RTW + rtx])
			if c == 25:
				TC[rty * RTW + rtx] = 1
			elif c == 0 and up_most <= 2 * T:
				var deep := true
				for b in range(maxi(rty - 2, 0), mini(rty + 5, RTH)):
					for a in range(maxi(rtx - 2, 0), mini(rtx + 3, RTW)):
						if CA[b * RTW + a] > 0:
							deep = false
							break
					if not deep:
						break
				if deep:
					TC[rty * RTW + rtx] = 2
	# 2. Down each column: how much rock is above (RUN), how far below the rock an open pixel is (FY0); then up each
	# column: how far above its foot a rock pixel is (UPA), where its foot is (FOOTA), and whether it is face (F),
	# with TDA how far below the face's top it is. (An OPEN or DEEP tile is crossed in one step: nothing of these is
	# read in a DEEP tile, and an OPEN tile's FY0 is 80 or more, which reads as none: 255.)
	var RUN := PackedInt32Array()
	RUN.resize(N)
	var FY0 := PackedByteArray()
	FY0.resize(N)
	FY0.fill(255)
	var UPA := PackedInt32Array()
	UPA.resize(N)
	var FOOTA := PackedInt32Array()
	FOOTA.resize(N)
	FOOTA.fill(-1)
	var F := PackedByteArray()
	F.resize(N)
	var TDA := PackedByteArray()
	TDA.resize(N)
	for x in RW:
		var rtx := x / T
		var run := 0
		var f := -1
		var i := x
		for rty in RTH:
			var rows := mini(T, RH - rty * T)
			var tc := TC[rty * RTW + rtx]
			if tc == 1:
				run = 0
				if f == -2:
					f = rows - 1
				elif f >= 0:
					f = mini(f + rows, 254)
				i += rows * RW
				continue
			if tc == 2:
				run += rows
				f = -2
				i += rows * RW
				continue
			for v in rows:
				if O[i] == 0:
					run += 1
					RUN[i] = run
					f = -2
				else:
					run = 0
					if f == -2:
						f = 0
					elif f >= 0:
						f = mini(f + 1, 254)
					if f >= 0:
						FY0[i] = f
				i += RW
		var up := 0
		var ft := -1
		for rty in range(RTH - 1, -1, -1):
			var rows := mini(T, RH - rty * T)
			var tc := TC[rty * RTW + rtx]
			if tc == 1:
				up = 0
				ft = rty * T
				continue
			if tc == 2:
				if ft >= 0:
					up += rows
				continue
			i = (rty * T + rows - 1) * RW + x
			for y in range(rty * T + rows - 1, rty * T - 1, -1):
				if O[i] == 1:
					up = 0
					ft = y
				elif ft >= 0:
					up += 1
					UPA[i] = up
					FOOTA[i] = ft
					if up <= up_most:
						var wx := (ox - PL + x) & 511
						var wy := (oy - PL + y) & 511
						var hv := roundi(float(int(nA[((wy << 9) | wx) * 3 + 1]) - 128) * a_hvar)
						var hcol := mini(FACE_H + hv, RUN[(ft - 1) * RW + x] - 12)
						if up <= hcol:
							F[i] = 1
							TDA[i] = mini(hcol - up, 255)
				i -= RW
	# A face is at least 14 px wide along its row; thinner is a side edge, drawn as the top.
	# Where it ends sideways against rock: `_face_ends` (its rounded corner) and `_uneven_sides` (after step 3). SDA
	# is how far a face pixel is, along its row, from such a side (255: none within LIP): there the face's last LIP
	# pixels blend into the top behind as its top rows do.
	var ends := PackedInt32Array()      # the sides, four numbers each (`_face_ends`)
	var SDA := PackedByteArray()
	SDA.resize(N)
	SDA.fill(255)
	for y in RH:
		var r := y * RW
		var trow := (y / T) * RTW
		var x := 0
		while x < RW:
			if x % T == 0 and TC[trow + x / T] != 0:
				x += T            # (no face in an OPEN or DEEP tile)
				continue
			if F[r + x] == 0:
				x += 1
				continue
			var s := x
			while x < RW and F[r + x] == 1:
				x += 1
			if x - s < 14:
				for q in range(s, x):
					F[r + q] = 0
				continue
			_face_ends(ends, O, F, TDA, r, s, x)
	# 3. How far each rock pixel is (steps, four ways) from open ground or a face: the top's fade (D). And in the same
	# two passes, how far each FACE pixel is from open ground going over the face itself, the rock's top in the way
	# (G): the face's mark for the light (version 138). Straight up a wall that is its height above its foot; where a
	# wall steps back a tile, the pixels beside the step are near the higher foot too, so the mark has no jump on the
	# tile's line as the plain height (UPA) has, and neither has the light that climbs the wall by it. (From the
	# bottom right first: a face's ground is below it, so the second pass carries it sideways and up.)
	# (Version 140: a DEEP tile keeps 255, which reads as black like any distance over RTOP, and no distance of RTOP
	# or less is counted through one; of an OPEN tile only the outermost pixels are ever read, by the tiles beside it.)
	var D := PackedByteArray()
	D.resize(N)
	D.fill(255)
	var G := PackedByteArray()
	G.resize(N)
	G.fill(255)
	for rty in RTH:
		var rows := mini(T, RH - rty * T)
		for rtx in RTW:
			var tc := TC[rty * RTW + rtx]
			if tc == 2:
				continue
			var base := rty * T * RW + rtx * T
			if tc == 1:
				var last := base + (rows - 1) * RW
				for u in T:
					D[base + u] = 0
					G[base + u] = 0
					D[last + u] = 0
					G[last + u] = 0
				for v in rows:
					var r := base + v * RW
					D[r] = 0
					G[r] = 0
					D[r + T - 1] = 0
					G[r + T - 1] = 0
				continue
			for v in rows:
				var r := base + v * RW
				for u in T:
					if O[r + u] == 1:
						D[r + u] = 0
						G[r + u] = 0
					elif F[r + u] == 1:
						D[r + u] = 0
	for y in range(RH - 1, -1, -1):
		var r := y * RW
		var trow := (y / T) * RTW
		for rtx in range(RTW - 1, -1, -1):
			if TC[trow + rtx] != 0:
				continue
			for x in range(rtx * T + T - 1, rtx * T - 1, -1):
				var i := r + x
				var v := int(D[i])
				if v == 0:
					if F[i] == 1:
						var g := 255
						if x < RW - 1:
							g = mini(g, int(G[i + 1]) + 1)
						if y < RH - 1:
							g = mini(g, int(G[i + RW]) + 1)
						G[i] = g
					continue
				if x < RW - 1:
					v = mini(v, int(D[i + 1]) + 1)
				if y < RH - 1:
					v = mini(v, int(D[i + RW]) + 1)
				D[i] = mini(v, 255)
	for y in RH:
		var r := y * RW
		var trow := (y / T) * RTW
		for rtx in RTW:
			if TC[trow + rtx] != 0:
				continue
			for x in range(rtx * T, rtx * T + T):
				var i := r + x
				var v := int(D[i])
				if v == 0:
					if F[i] == 1:
						var g := int(G[i])
						if x > 0:
							g = mini(g, int(G[i - 1]) + 1)
						if y > 0:
							g = mini(g, int(G[i - RW]) + 1)
						G[i] = g
					continue
				if x > 0:
					v = mini(v, int(D[i - 1]) + 1)
				if y > 0:
					v = mini(v, int(D[i - RW]) + 1)
				D[i] = mini(v, 255)
	_uneven_sides(ends, O, F, D, SDA, TDA, nC, ox, oy)
	# 4. Where the rock is copper or tin, for its top: each ore's tiles blurred (8 px) with noise, only near them.
	var FC := PackedFloat32Array()
	var FT := PackedFloat32Array()
	if n_ore > 0:
		FC.resize(N)
		FT.resize(N)
		var w8: PackedFloat32Array = wt[8]
		var a_ore := float(amount["ore"][2]) / 127.0
		for pair in [[MC, FC], [MT_, FT]]:
			var mask: PackedByteArray = pair[0]
			var fld: PackedFloat32Array = pair[1]
			for rty in RTH:
				for rtx in RTW:
					var gi := rtx + TPL - PL / T
					var gj := rty + TPL - PL / T
					if _around(mask, gi, gj) == 0:
						continue
					_blur(mask, w8, gi, gj, buf, hx)
					var py0 := rty * T
					var px0 := rtx * T
					for v in mini(T, RH - py0):
						var r := (py0 + v) * RW + px0
						var wy := (oy - PL + py0 + v) & 511
						for u in T:
							if O[r + u] == 0:
								var ni := ((wy << 9) | ((ox - PL + px0 + u) & 511)) * 3 + 2
								fld[r + u] = buf[v * T + u] + float(int(nB[ni]) - 128) * a_ore
	# 5. The ground under the chunk: the grass paintings, each a 512 px cell of the world.
	var ground := Image.create_empty(PX, PX, false, Image.FORMAT_RGBA8)
	var c0x := floori(float(ox + 100) / 512.0)
	var c1x := floori(float(ox + PX - 1 + 100) / 512.0)
	var c0y := floori(float(oy + 60) / 512.0)
	var c1y := floori(float(oy + PX - 1 + 60) / 512.0)
	for gy in range(c0y, c1y + 1):
		for gx in range(c0x, c1x + 1):
			var pick := posmod(gx * 7 + gy * 13 + posmod(gx * gy, 5), 3)
			var r := Rect2i(gx * 512 - 100, gy * 512 - 60, 512, 512).intersection(Rect2i(ox, oy, PX, PX))
			if r.size.x <= 0 or r.size.y <= 0:
				continue
			ground.blit_rect(grass[pick], Rect2i(posmod(r.position.x + 100, 512), posmod(r.position.y + 60, 512), r.size.x, r.size.y), r.position - Vector2i(ox, oy))
	# (Version 140: the black of the DEEP tiles is laid here in one go. Not in a snowy chunk: the snow is laid over the
	# ground next, so there step 6 lays the black pixel by pixel as before.)
	var black_laid := not snowy
	if black_laid:
		var ink := Color8(BLACK[0], BLACK[1], BLACK[2], TOP_A)
		for cty in CH:
			for ctx in CH:
				if TC[(cty + PL / T) * RTW + ctx + PL / T] == 2:
					ground.fill_rect(Rect2i(ctx * T, cty * T, T, T), ink)
	out = ground.get_data()
	# Where snow lies (version 129): the snow's depth at the tile corners, each pixel's from the four round it with a
	# jitter of its own so the edge is ragged (as the old painter's _snow_edge); there the snow painting is the ground.
	var SN := PackedByteArray()
	if snowy:
		SN.resize(PX * PX)
		var W1 := CH + 1
		for py in PX:
			var j := py / T
			var fy := (float(py % T) + 0.5) / T
			var wy := oy + py
			for px in PX:
				var k := j * W1 + px / T
				var fx := (float(px % T) + 0.5) / T
				var v := lerpf(lerpf(DP[k], DP[k + 1], fx), lerpf(DP[k + W1], DP[k + W1 + 1], fx), fy)
				if v + float(_h((ox + px) >> 1, wy >> 1, 41) & 63) * 0.0006 - 0.02 > 0.0:
					SN[py * PX + px] = 1
					var s := ((((wy + 60) & 511) << 9) | ((ox + px + 100) & 511)) * 4
					var o := (py * PX + px) * 4
					out[o] = snow[s]
					out[o + 1] = snow[s + 1]
					out[o + 2] = snow[s + 2]
	# Paths and the yard (earth, dithered edges, a worn rim), dug floor, scree.
	var w13: PackedFloat32Array = wt[13]
	var w16: PackedFloat32Array = wt[16]
	var w10: PackedFloat32Array = wt[10]
	var a_path := float(amount["path"][2]) / 127.0
	var a_floor := float(amount["floor"][2]) / 127.0
	var a_rag := FLOOR_RAG / 127.0
	var a_scree := float(amount["scree"][2]) / 127.0
	var bufs := PackedFloat32Array()
	bufs.resize(T * T)
	for ty in CH:
		for tx in CH:
			var gi := tx + TPL
			var gj := ty + TPL
			var near_p := _around(MP, gi, gj) + _around(MY, gi, gj) > 0
			var near_f := _around(MF, gi, gj) > 0
			var near_s := _around(MS, gi, gj) > 0
			if not (near_p or near_f or near_s):
				continue
			if near_p:
				_blur(MP, w13, gi, gj, buf, hx)
				_blur(MY, w16, gi, gj, buf2, hx)
			if near_f:
				_blur(MF, w10, gi, gj, bufs, hx)
			var other := PackedFloat32Array()
			if near_f:
				other.resize(T * T)
				_blur(MO, w10, gi, gj, other, hx)
			var scree := PackedFloat32Array()
			if near_s:
				scree.resize(T * T)
				_blur(MS, w10, gi, gj, scree, hx)
			for v in T:
				var y := ty * T + v
				var wy := oy + y
				var ri := (y + PL) * RW + PL + tx * T
				for u in T:
					var x := tx * T + u
					if O[ri + u] == 0:
						continue
					var wx := ox + x
					var b := bay[((wy & 3) << 2) | (wx & 3)]
					var ni := (((wy & 511) << 9) | (wx & 511)) * 3
					var o := (y * PX + x) * 4
					var e := ((((wy + 211) & 511) << 9) | ((wx + 37) & 511)) * 4
					var path := false
					if near_p:
						var pa := buf[v * T + u] * 1.35 + buf2[v * T + u] * 0.9 + float(int(nA[ni + 2]) - 128) * a_path
						if pa > 0.5 + (b - 0.5) * 0.35:
							path = true
							FL[y * PX + x] = 1
							if snowy and SN[y * PX + x] == 1:
								if pa > 0.86 + (b - 0.5) * 0.4:
									out[o] = int(float(earth[e]) * SNOW_CORE[0])
									out[o + 1] = int(float(earth[e + 1]) * SNOW_CORE[1])
									out[o + 2] = int(float(earth[e + 2]) * SNOW_CORE[2])
								else:
									var s := ((((wy + 60) & 511) << 9) | ((wx + 100) & 511)) * 4
									out[o] = int(float(snow[s]) * SNOW_PATH[0])
									out[o + 1] = int(float(snow[s + 1]) * SNOW_PATH[1])
									out[o + 2] = int(float(snow[s + 2]) * SNOW_PATH[2])
							else:
								out[o] = earth[e]
								out[o + 1] = earth[e + 1]
								out[o + 2] = earth[e + 2]
						elif pa > 0.3 and b < 0.5:
							out[o] = int(out[o] * 0.9)
							out[o + 1] = int(out[o + 1] * 0.9)
							out[o + 2] = int(out[o + 2] * 0.9)
					var flr := false
					if near_f:
						# (Version 138, the Overseer: at a tunnel's mouth "the lit floor also ends in a near-straight
						# vertical line against the grass ... the floor edge should be ragged like the paths' edges".
						# The floor's own noise moves its edge about a pixel. Where open ground is near, the edge takes
						# the paths' noise, as far as theirs goes (FLOOR_RAG), and the same dithered worn rim outside
						# it; under the hill, with no open ground near, nothing changes.)
						var ot := other[v * T + u]
						var by := clampf(minf(ot, bufs[v * T + u]) * 4.0, 0.0, 1.0)      # (only where the two meet: no islands further off)
						var fv := bufs[v * T + u] + float(int(nB[ni]) - 128) * a_floor * (1.0 - by) + float(int(nA[ni + 2]) - 128) * a_rag * by + (b - 0.5) * lerpf(0.06, FLOOR_DITHER, by) - ot
						if fv > 0.0:
							flr = true
							FL[y * PX + x] = 2
							out[o] = floor_[e]
							out[o + 1] = floor_[e + 1]
							out[o + 2] = floor_[e + 2]
						elif fv > -FLOOR_WORN and b < 0.5 and not path and not (snowy and SN[y * PX + x] == 1):
							out[o] = int(out[o] * 0.9)
							out[o + 1] = int(out[o + 1] * 0.9)
							out[o + 2] = int(out[o + 2] * 0.9)
					if near_s and not flr and not path and b < 0.6 and not (snowy and SN[y * PX + x] == 1) \
							and scree[v * T + u] + float(int(nB[ni + 1]) - 128) * a_scree > 0.5:
						out[o] = int(out[o] * 0.88)
						out[o + 1] = int(out[o + 1] * 0.88)
						out[o + 2] = int(out[o + 2] * 0.88)
	# 5b. The pond (version 129, the art thread's water): its tiles blurred (12 px) with noise, so the edge is soft and
	# never tile-straight; outside it a dark wet bank (the path's earth, darker) and a dithered darker rim of grass;
	# inside, the water painting with two bands of paler shallows along the edge, and the north bank's shadow on the
	# first 4 px under it. FL 3 marks it: no dressing on water.
	if n_water > 0 and not water.is_empty():
		_water(MW, O, FL, out, ox, oy)
	# 6. The rock over the ground: faces, tops, black; and the foot of each face set into the ground.
	var a_wob := float(amount["wob"][2]) / 127.0
	var a_reach := float(amount["reach"][2]) / 127.0
	var top_g: PackedByteArray = tops[0]
	var top_c: PackedByteArray = tops[1]
	var top_t: PackedByteArray = tops[2]
	var top_s: PackedByteArray = top_snow if not top_snow.is_empty() else top_g
	var gl := grey_l
	var fc := face
	var ft := foot
	var KK := kk
	var BY := bay
	for y in PX:
		var ry := y + PL
		var wy := oy + y
		var trow := (ry / T) * RTW + PL / T
		for ctx in CH:
			# (Version 140: nothing is laid on an OPEN tile here, and a DEEP tile is black already unless snow was laid.)
			var tc := TC[trow + ctx]
			if tc == 1 or (tc == 2 and black_laid):
				continue
			for x in range(ctx * T, ctx * T + T):
				var rx := x + PL
				var i := ry * RW + rx
				var wx := ox + x
				var bi := ((wy & 3) << 2) | (wx & 3)
				var b := BY[bi]
				var o := (y * PX + x) * 4
				if O[i] == 1:
					var f := int(FY0[i])
					if snowy and f < 12 and SN[y * PX + x] == 1:
						continue      # (in the snow no ochre foot and no shadow: the snow lies up to the wall)
					if f < FOOT:
						if FL[y * PX + x] < 2 and b > float(f) / float(FOOT):
							var s := (f * 512 + ((wx + 300) & 511)) * 4
							out[o] = ft[s]
							out[o + 1] = ft[s + 1]
							out[o + 2] = ft[s + 2]
						if f < SHADE:
							var k := 0.72 + 0.04 * float(f)
							out[o] = int(out[o] * k)
							out[o + 1] = int(out[o + 1] * k)
							out[o + 2] = int(out[o + 2] * k)
					continue
				var ti := (((wy + 133) & 511) << 9) | ((wx + 71) & 511)
				if F[i] == 1:
					var row := clampi(FACE_H - UPA[i], 0, FACE_H - 1)
					var s := (row * 512 + ((wx + 300) & 511)) * 4
					var cr := int(fc[s])
					var cg := int(fc[s + 1])
					var cb := int(fc[s + 2])
					var lip_ore := -1
					var ftp := FOOTA[i]
					if n_ore > 0:
						# Version 142 (Darren: "i want the ore too lock different from rock, so make it compoletely the ore
						# colour"): an ore tile's wall is ore from side to side, the same wall crack for crack.
						var wob := clampi(rx + roundi(float(int(nC[(((wy & 511) << 9) | (wx & 511)) * 3]) - 128) * a_wob), 0, RW - 1)
						var kind := _ore_of(KG, RK, ftp, wob)
						if kind != 0:
							lip_ore = 1 if kind == LandMap.COPPER else 2
							var on_floor := ftp - PL < PX and FL[mini(ftp - PL, PX - 1) * PX + x] == 2
							if row < FACE_H - FOOT or on_floor or not (cg > cb + 12 and cg >= cr - 4):
								var pc: PackedByteArray = ore_face[lip_ore - 1]      # (the grass at its foot stays)
								cr = int(pc[s])
								cg = int(pc[s + 1])
								cb = int(pc[s + 2])
							if glow != null:
								glow.append(Vector3i(x, y, 1 if kind == LandMap.COPPER else 0))
					var td := int(TDA[i])
					# (Version 140: how far inside its lip the pixel is, by its top or by a side against rock, round the corner.)
					var in_lip := float(td)
					var sd := int(SDA[i])
					if sd < LIP:
						in_lip = float(sd) if td >= LIP else maxf(float(LIP) - sqrt(float((LIP - td) * (LIP - td) + (LIP - sd) * (LIP - sd))), 0.0)
					if in_lip < float(LIP):
						var k := 0.55 + floorf(clampf(in_lip / float(LIP) + (b - 0.5) * 0.14, 0.0, 1.0) * 4.0) / 4.0 * 0.45
						var tp: PackedByteArray = top_s if snowy and SN[y * PX + x] == 1 else (top_g if lip_ore < 0 else (top_c if lip_ore == 1 else top_t))
						cr = int(float(cr) * k + float(tp[ti * 4]) * (1.0 - k))
						cg = int(float(cg) * k + float(tp[ti * 4 + 1]) * (1.0 - k))
						cb = int(float(cb) * k + float(tp[ti * 4 + 2]) * (1.0 - k))
					# A face standing on dug floor is fresh cut: no grass on it.
					var fy := ftp - PL
					if lip_ore < 0 and fy < PX and FL[fy * PX + x] == 2 and cr > cb + 40:
						var gr := int(float(cr + cg + cb) / 3.0 * 0.8)
						cr = gr
						cg = gr
						cb = gr
					if snowy and SN[y * PX + x] == 1:
						# Snow on the face (version 129): a cornice along its top (about 5 px, wobbling) with a thin
						# shadow under it, broken flecks below, and snow banked 1 to 4 px against its foot.
						var wob := float(int(nC[(((wy & 511) << 9) | (wx & 511)) * 3]) - 128) / 127.0 * 2.5
						var sq := ((((wy + 60) & 511) << 9) | ((wx + 100) & 511)) * 4
						var up := UPA[i]
						if float(td) < 5.0 + wob or float(up) <= 4.0 + wob * 1.2:
							cr = snow[sq]
							cg = snow[sq + 1]
							cb = snow[sq + 2]
						elif float(td) < 6.0 + wob:
							cr = int(float(cr) * 0.7)
							cg = int(float(cg) * 0.7)
							cb = int(float(cb) * 0.7)
						elif float(td) < 16.0 + wob * 2.4 and (_h(wx >> 1, wy >> 1, 93) & 255) > 185:
							cr = int(float(snow[sq]) * 0.9)
							cg = int(float(snow[sq + 1]) * 0.9)
							cb = int(float(snow[sq + 2]) * 0.9)
					out[o] = cr
					out[o + 1] = cg
					out[o + 2] = cb
					out[o + 3] = clampi(mini(UPA[i], int(G[i])), 1, FACE_MOST)      # (how far up its wall, for the light: version 138)
					continue
				var d := int(D[i])
				out[o + 3] = TOP_A if d > RIM_D else RIM_A - (d - 1)      # (the rim's depth, for the light: version 138)
				if d > RTOP:
					out[o] = BLACK[0]
					out[o + 1] = BLACK[1]
					out[o + 2] = BLACK[2]
					continue
				var tp := top_s if snowy and SN[y * PX + x] == 1 else top_g
				if n_ore > 0:
					var thr := 0.40 + (b - 0.5) * 0.08 + (0.5 - float(gl[ti]) / 255.0) * 0.30
					var vc := FC[i]
					var vt := FT[i]
					var ftp := FOOTA[i]
					if ftp > 0:
						var ni := (((wy & 511) << 9) | (wx & 511)) * 3
						if UPA[i] <= ORE_UP + roundi(float(int(nC[ni + 1]) - 128) * a_reach):
							var wob := clampi(rx + roundi(float(int(nC[ni]) - 128) * a_wob), 0, RW - 1)
							# (The top over an ore wall is its ore, just as wide as the wall: version 142.)
							var kind := _ore_of(KG, RK, ftp, wob)
							if kind == LandMap.COPPER:
								vc = 1.0
								vt = 0.0
							elif kind == LandMap.TIN:
								vt = 1.0
								vc = 0.0
					if vc > thr:
						tp = top_c
					if vt > thr:
						tp = top_t
					if snowy and SN[y * PX + x] == 1:
						tp = top_s       # (snow hides the ore on the top; the face still shows it)
				var k := KK[d * 16 + bi]
				var cr := float(tp[ti * 4]) * k + float(BLACK[0]) * (1.0 - k)
				var cg := float(tp[ti * 4 + 1]) * k + float(BLACK[1]) * (1.0 - k)
				var cb := float(tp[ti * 4 + 2]) * k + float(BLACK[2]) * (1.0 - k)
				if d <= 2 and _rim_lit(O, F, i):
					cr = cr * 1.22 + 6.0
					cg = cg * 1.22 + 6.0
					cb = cb * 1.22 + 6.0
				out[o] = mini(int(cr), 255)
				out[o + 1] = mini(int(cg), 255)
				out[o + 2] = mini(int(cb), 255)
	return {"out": out, "floor": FL, "snow": SN, "open": O, "foot": FY0}


## The two ends of a face's run along a row (pixels `s` to `x` - 1 of the row that starts at `r`), where rock is past
## them. Version 140 (the Overseer, of a tunnel dug along a thin ridge of rock: "a pale straight upright line with a
## square corner ... reads as a box"): where a face ended sideways against rock, not against open ground, it stopped in
## a dead straight upright edge, square at the top, with the top's bright rim drawn round it. Its top corner is rounded
## off here (those pixels are top), and the rim is not drawn down a face's side (step 6, `_rim_lit`). `ends` gets four
## numbers a side: its outermost pixel, 1 or -1 (which way the face is), how wide the face is there, and how many of
## the run's two ends are sides.
static func _face_ends(ends: PackedInt32Array, O: PackedByteArray, F: PackedByteArray, TDA: PackedByteArray, r: int, s: int, x: int) -> void:
	var on_l := s > 0 and O[r + s - 1] == 0
	var on_r := x < RW and O[r + x] == 0
	for step: int in [1, -1]:
		if not (on_l if step == 1 else on_r):
			continue
		var from := r + s if step == 1 else r + x - 1
		ends.append_array([from, step, x - s, 2 if on_l and on_r else 1])
		for sd in LIP:
			var td := int(TDA[from + sd * step])
			if td < LIP and (LIP - td) * (LIP - td) + (LIP - sd) * (LIP - sd) > LIP * LIP:
				F[from + sd * step] = 0


## 3b. A FACE'S SIDE IS UNEVEN ROCK (version 167). Where a wall steps a tile forward, its face stopped sideways on the
## tile's own line: in the dark that was a dead straight upright line against the lit top (just inside the Hound Den's
## mouth). Now noise moves that edge in and out from row to row, as it does a face's top, and a face that grows narrow
## toward its foot tapers away instead of stopping square. What is taken off is the rock's top: F 2, one step deep
## (D 1), so that no other pixel's depth, and nothing painted by it, changes. Run after the depths are known. The new
## edge blends into the top (SDA) as before.
static func _uneven_sides(ends: PackedInt32Array, O: PackedByteArray, F: PackedByteArray, D: PackedByteArray, SDA: PackedByteArray, TDA: PackedByteArray, nC: PackedByteArray, ox: int, oy: int) -> void:
	for e in range(0, ends.size(), 4):
		var from := ends[e]
		var step := ends[e + 1]
		var wide := ends[e + 2]
		var wx := ox - PL + from % RW
		var wy := oy - PL + from / RW
		var ni := (((wy & 511) << 9) | (wx & 511)) * 3 + 1
		var cut := maxi(SIDE_THIN - wide, 0) / ends[e + 3] + clampi(SIDE_IN + (int(nC[ni]) - 128) * SIDE_WOB / 128, 0, SIDE_MOST)
		cut += _h(wx, wy >> 2, 167) & 3         # (crumbs, four rows each)
		cut = mini(mini(cut, wide), maxi(int(TDA[from]) - LIP, 0))      # (nothing off where the face's top itself runs down)
		var room := 0
		var x := from % RW - step
		while room < cut + SIDE_BACK and x >= 0 and x < RW and O[from - (room + 1) * step] == 0:
			room += 1
			x -= step
		cut = mini(cut, maxi(room - SIDE_BACK, 0))
		for k in mini(cut + LIP, wide):
			var q := from + k * step
			if F[q] == 1 and k < cut:
				F[q] = 2
				D[q] = 1
			elif F[q] == 1:
				SDA[q] = mini(int(SDA[q]), k - cut)


## The ore of the tile a face hangs from (its foot is row `ftp` of the region) at the region's column `rx`: its kind, or
## 0. Where the wall bulges a little past its tile over open ground, the tile it bulges from (version 142).
static func _ore_of(KG: PackedByteArray, RK: PackedByteArray, ftp: int, rx: int) -> int:
	var gj := (ftp - 1) / T + TPL - PL / T
	var gi := rx / T + TPL - PL / T
	if RK[gj * TW + gi] == 0:
		var side := -1 if rx % T < T / 2 else 1
		if RK[(gj - 1) * TW + gi] == 1:
			gj -= 1
		elif RK[gj * TW + gi + side] == 1:
			gi += side
		elif RK[(gj - 1) * TW + gi + side] == 1:
			gj -= 1
			gi += side
	var kind := KG[gj * TW + gi]
	return kind if kind == LandMap.COPPER or kind == LandMap.TIN else 0


## A blob of dressing (painted into grass b) with its middle at (px, py) of the chunk, a dithered round edge, only on
## open ground that is neither path nor dug floor.
## Is the top's outermost rim a step brighter at region pixel i (a pixel of the chunk itself, so two pixels each way
## are inside the region)? Along open ground and along the crest over a face, yes. Version 140: not down a face's
## side, where the only thing within two pixels is the face beside it: that was a straight upright pale line at
## every wall's end.
static func _rim_lit(O: PackedByteArray, F: PackedByteArray, i: int) -> bool:
	if F[i - 1] == 0 and F[i + 1] == 0 and F[i - 2] == 0 and F[i + 2] == 0:
		return true
	if F[i + RW] == 1 or F[i + 2 * RW] == 1:
		return true
	for dy in range(-2, 3):
		var n := 2 - absi(dy)
		for dx in range(-n, n + 1):
			if O[i + dy * RW + dx] == 1:
				return true
	return false


static func _put(out: PackedByteArray, O: PackedByteArray, FL: PackedByteArray, name: String, i: int, px: int, py: int, ox: int, oy: int) -> void:
	var r: Array = DRESS[name]
	var rx := int(r[0])
	var ry := int(r[1])
	var c: Array = BLOBS[posmod(i, 4)]
	var src: PackedByteArray = dress[name]
	if Helper.quick():
		Helper.put(PackedInt64Array([rx, ry, int(c[0]), int(c[1]), px, py, ox, oy]), src, out, O, FL)
		return
	for yy in range(-ry, ry):
		var y := py + yy
		if y < 0 or y >= PX:
			continue
		for xx in range(-rx, rx):
			var x := px + xx
			if x < 0 or x >= PX:
				continue
			var q := sqrt(pow(float(xx) / float(rx), 2.0) + pow(float(yy) / float(ry), 2.0))
			if q >= 1.0:
				continue
			if q >= 0.62 and bay[(((y + oy) & 3) << 2) | ((x + ox) & 3)] <= (q - 0.62) / 0.38:
				continue
			if O[(y + PL) * RW + x + PL] == 0 or FL[y * PX + x] != 0:
				continue
			var s := ((int(c[1]) + yy) * 256 + int(c[0]) + xx) * 4
			var o := (y * PX + x) * 4
			out[o] = src[s]
			out[o + 1] = src[s + 1]
			out[o + 2] = src[s + 2]


## A crisp piece drawn into the picture with its foot (the middle of what touches the ground) at (fx, fy).
static func _piece(out: PackedByteArray, name: String, fx: int, fy: int, flip: bool) -> void:
	var pc: Dictionary = pieces[name]
	var r: Array = pc["rect"]
	var w := int(r[2])
	var hgt := int(r[3])
	var sx := int(pc["stands_x"])
	var sy := int(pc["foot"][1])
	var sw := objects.get_width()
	var left := fx - (w - 1 - sx if flip else sx)     # (mirrored about its foot, as land_view.gd stands a mirrored piece)
	for yy in hgt:
		var y := fy - sy + yy
		if y < 0 or y >= PX:
			continue
		for xx in w:
			var x := left + xx
			if x < 0 or x >= PX:
				continue
			var s := ((int(r[1]) + yy) * sw + int(r[0]) + (w - 1 - xx if flip else xx)) * 4
			if obj_data[s + 3] < 128:
				continue
			var o := (y * PX + x) * 4
			out[o] = obj_data[s]
			out[o + 1] = obj_data[s + 1]
			out[o + 2] = obj_data[s + 2]


## The shadow under a painted object standing with its foot at (fx, fy): an oval of the ground as wide as its lowest
## rows and 4 px more each side, 5 px tall, 3 px to the right, darker in its middle (version 129: tighter than version
## 128's soft oval from the thread's obj_place.py, so the object sits on the ground), on open ground only.
static func _oval(out: PackedByteArray, O: PackedByteArray, pc: Dictionary, fx: int, fy: int, flip: bool) -> void:
	var low: Array = pc["low"]
	var sx := int(pc["stands_x"])
	var mid := float(int(low[0]) + int(low[1])) * 0.5 - float(sx)
	if flip:
		mid = -mid
	var cxp := float(fx) + mid + 3.0
	var cyp := float(fy) + 1.0
	var rx := float(int(low[1]) - int(low[0])) * 0.5 + 4.0
	var ry := 5.0
	for y in range(floori(cyp - ry), ceili(cyp + ry) + 1):
		if y < 0 or y >= PX:
			continue
		for x in range(floori(cxp - rx), ceili(cxp + rx) + 1):
			if x < 0 or x >= PX:
				continue
			var q := pow((float(x) - cxp) / rx, 2.0) + pow((float(y) - cyp) / ry, 2.0)
			if q >= 1.0:
				continue
			if O[(y + PL) * RW + x + PL] == 0:
				continue
			var k := SHADOW_IN if q < 0.36 else SHADOW_K
			var o := (y * PX + x) * 4
			out[o] = int(out[o] * k)
			out[o + 1] = int(out[o + 1] * k)
			out[o + 2] = int(out[o + 2] * k)


## Where a station meets the ground (version 129; the Overseer's review of version 128, from Darren's "part of the
## world, not placed onto"): trodden earth round its foot, dithered at the edge, but not under its base, whose notches
## show the grass; ash before the smelter and chips round the anvil, crisp, in a few flat colours.
const SEATED := ["smelter", "anvil", "workbench"]
const ASH := [[54, 49, 46], [38, 35, 34], [78, 72, 66]]
const CHIP := [[172, 170, 168], [96, 94, 98]]

static func _seat(out: PackedByteArray, O: PackedByteArray, FL: PackedByteArray, piece: String, pc: Dictionary, fx: int, fy: int, flip: bool, ox: int, oy: int) -> void:
	if not (piece in SEATED):
		return
	var low: Array = pc["low"]
	var sx := int(pc["stands_x"])
	var l0 := int(low[0]) - sx
	var l1 := int(low[1]) - sx
	if flip:
		var t0 := -l1
		l1 = -l0
		l0 = t0
	var cxp := float(fx) + float(l0 + l1) * 0.5
	var cyp := float(fy) + 3.0
	var rx := float(l1 - l0) * 0.5 + 16.0
	var ry := 10.0
	for y in range(floori(cyp - ry), ceili(cyp + ry) + 1):
		if y < 0 or y >= PX:
			continue
		for x in range(floori(cxp - rx), ceili(cxp + rx) + 1):
			if x < 0 or x >= PX:
				continue
			var q := sqrt(pow((float(x) - cxp) / rx, 2.0) + pow((float(y) - cyp) / ry, 2.0))
			if q >= 1.0:
				continue
			if q >= 0.55 and bay[(((y + oy) & 3) << 2) | ((x + ox) & 3)] <= (q - 0.55) / 0.45:
				continue
			if y <= fy and x >= fx + l0 - 1 and x <= fx + l1 + 1:
				continue
			if O[(y + PL) * RW + x + PL] == 0 or FL[y * PX + x] != 0:
				continue
			var e := ((((y + oy + 211) & 511) << 9) | ((x + ox + 37) & 511)) * 4
			var o := (y * PX + x) * 4
			out[o] = earth[e]
			out[o + 1] = earth[e + 1]
			out[o + 2] = earth[e + 2]
	if piece == "smelter":
		var ay := float(fy) + 3.5
		for y in range(fy + 1, fy + 7):
			if y < 0 or y >= PX:
				continue
			for x in range(int(cxp) - 11, int(cxp) + 12):
				if x < 0 or x >= PX or O[(y + PL) * RW + x + PL] == 0:
					continue
				var q := pow((float(x) - cxp) / 11.0, 2.0) + pow((float(y) - ay) / 3.5, 2.0)
				if q >= 1.0 or (q >= 0.5 and bay[(((y + oy) & 3) << 2) | ((x + ox) & 3)] <= (q - 0.5) / 0.5):
					continue
				var c: Array = ASH[_h(x + ox, y + oy, 77) % 3]
				var o := (y * PX + x) * 4
				out[o] = int(c[0])
				out[o + 1] = int(c[1])
				out[o + 2] = int(c[2])
	elif piece == "anvil":
		for k in 7:
			var hk := _h(fx + ox, fy + oy, 500 + k)
			var x := int(cxp) + hk % 29 - 14
			var y := fy + 1 + (hk >> 5) % 6
			for d in 2:
				if x >= 0 and x < PX and y + d >= 0 and y + d < PX and O[(y + d + PL) * RW + x + PL] == 1:
					var o := ((y + d) * PX + x) * 4
					out[o] = int(CHIP[d][0])
					out[o + 1] = int(CHIP[d][1])
					out[o + 2] = int(CHIP[d][2])


## The pond (version 129; the art thread's composer, section "water"). FL 3 marks the water's pixels.
static var WATER_WOB := 0.26        # how far the noise moves a pond's edge (the art thread's 0.16: version 129, Claude's, so a small pond is less of a box)


static func _water(MW: PackedByteArray, O: PackedByteArray, FL: PackedByteArray, out: PackedByteArray, ox: int, oy: int) -> void:
	var WA := PackedFloat32Array()
	WA.resize(RW * RH)
	var buf := PackedFloat32Array()
	buf.resize(T * T)
	var hx := PackedFloat32Array()
	hx.resize(T * 5)
	var w12: PackedFloat32Array = wt[12]
	var nA: PackedByteArray = noise[0]
	var nB: PackedByteArray = noise[1]
	for rty in RTH:
		for rtx in RTW:
			var gi := rtx + TPL - PL / T
			var gj := rty + TPL - PL / T
			if _around(MW, gi, gj) == 0:
				continue
			_blur(MW, w12, gi, gj, buf, hx)
			var py0 := rty * T
			var px0 := rtx * T
			for v in mini(T, RH - py0):
				var r := (py0 + v) * RW + px0
				var wy := (oy - PL + py0 + v) & 511
				for u in T:
					var ni := ((wy << 9) | ((ox - PL + px0 + u) & 511)) * 3
					WA[r + u] = buf[v * T + u] + float(int(nA[ni]) - 128) / 127.0 * WATER_WOB + float(int(nB[ni + 1]) - 128) / 127.0 * 0.05
	for y in PX:
		var wy := oy + y
		for x in PX:
			var i := (y + PL) * RW + x + PL
			var a := WA[i]
			if a <= 0.36 or O[i] == 0:
				continue
			var wx := ox + x
			var b := bay[((wy & 3) << 2) | (wx & 3)]
			var o := (y * PX + x) * 4
			var e := ((((wy + 211) & 511) << 9) | ((wx + 37) & 511)) * 4
			if a > 0.5:
				FL[y * PX + x] = 3
				var cr := int(water[e])
				var cg := int(water[e + 1])
				var cb := int(water[e + 2])
				if a < 0.525:
					cr += 44
					cg += 58
					cb += 48
				elif a < 0.57 + (b - 0.5) * 0.05:
					cr += 20
					cg += 30
					cb += 26
				var k := 0.62 if WA[i - 4 * RW] <= 0.5 else 1.0      # the north bank's shadow on the water
				out[o] = mini(int(float(cr) * k), 255)
				out[o + 1] = mini(int(float(cg) * k), 255)
				out[o + 2] = mini(int(float(cb) * k), 255)
			elif a > 0.41:
				if FL[y * PX + x] == 0:
					out[o] = int(float(earth[e]) * 0.6)
					out[o + 1] = int(float(earth[e + 1]) * 0.6)
					out[o + 2] = int(float(earth[e + 2]) * 0.6)
			elif b < 0.5:
				out[o] = int(out[o] * 0.86)
				out[o + 1] = int(out[o + 1] * 0.86)
				out[o + 2] = int(out[o + 2] * 0.86)


## Is this picture pixel of the world under the snow painting? The same test as `SN` in `paint` (the depth at its
## tile's corners, then the pixel's jitter), for a pixel outside the chunk being painted.
static func snow_px(m: LandMap, wx: int, wy: int) -> bool:
	var tx := floori(float(wx) / T)
	var ty := floori(float(wy) / T)
	var fx := (float(posmod(wx, T)) + 0.5) / T
	var fy := (float(posmod(wy, T)) + 0.5) / T
	var v := lerpf(lerpf(Snow.depth(m, float(tx), float(ty)), Snow.depth(m, float(tx + 1), float(ty)), fx),
			lerpf(Snow.depth(m, float(tx), float(ty + 1)), Snow.depth(m, float(tx + 1), float(ty + 1)), fx), fy)
	return v + float(_h(wx >> 1, wy >> 1, 41) & 63) * 0.0006 - 0.02 > 0.0


## THE DRIFTS OF SMALL PLANTS (version 129): what a drift that starts on the grass tile (gtx, gty) holds, [] for the most
## tiles: two to four plants, thistles and now and then toadstools out on the moor (no fern: Darren 17 December), bracken
## and thistles by the rock's foot, cotton grass by water, each with its foot on open grass, heath or scrub (no path,
## floor, water or rock a tile round it, no snow). Worked out from the tiles alone, so every chunk a drift reaches paints
## the same plants, and what can be gathered (wild_plants.gd, 26 December) is what is painted. Each is {n: its piece,
## px, py: its foot in the world's picture pixels, x, y: the same in the map's, f: mirrored}, from the farthest to the
## nearest.
static func drift(m: LandMap, gtx: int, gty: int) -> Array:
	var h := _h(gtx, gty, 401 + int(m.seed_value & 0xffff) * 31)
	if h % DRIFT_EVERY != 0 or m.kind(gtx, gty) != LandMap.GRASS:
		return []
	var kind := "lee" if LandMap.rocky(m.kind(gtx, gty - 1)) else "open"
	for dj in range(-2, 3):
		for di in range(-2, 3):
			if m.kind(gtx + di, gty + dj) == LandMap.WATER:
				kind = "wet"
	var names: Array = DRIFTS[kind]
	var n := 2 + (h >> 7) % 3
	var placed: Array = []
	for j in n * 2:
		if placed.size() >= n:
			break
		var hj := _h(h, j + 10, 403)
		var x := gtx * T + 20 + hj % 53 - 26
		var y := gty * T + 24 + (hj >> 6) % 25 - 12
		var tx := floori(float(x) / T)
		var ty := floori(float(y) / T)
		var ok := not m.tidy.has(Vector2i(tx, ty))     # (nothing wild in a hut, a pen or a stream)
		for dj in range(-1, 2):
			for di in range(-1, 2):
				var k := m.kind(tx + di, ty + dj)
				if not (k == LandMap.GRASS or k == LandMap.HEATH or k == LandMap.SCRUB):
					ok = false
		if not ok or Snow.snowy_px(m, Vector2(float(x), float(y)) / UP):
			continue
		for q in placed:
			if absi(int(q["px"]) - x) < 12 and absi(int(q["py"]) - y) < 7:
				ok = false
		if not ok:
			continue
		placed.append({"n": str(names[(hj >> 12) % names.size()]), "px": x, "py": y, "x": roundi(float(x) / UP), "y": roundi(float(y) / UP), "f": (hj >> 16) & 1 == 1})
	placed.sort_custom(func(p, q): return int(p["py"]) < int(q["py"]))
	return placed


## One of a drift's plants painted into the ground, its foot at (cx, cy) of the chunk.
static func _plant(out: PackedByteArray, O: PackedByteArray, name: String, cx: int, cy: int, flip: bool, ox: int, oy: int) -> void:
	if not pieces.has(name):
		return
	var pc: Dictionary = pieces[name]
	if bool(pc["ground_shadow"]):
		_oval(out, O, pc, cx, cy, flip)
	else:
		_near(out, O, name, cx, cy, flip, ox, oy)
	_piece(out, name, cx, cy, flip)
	_tufts(out, PX, PX, O, name, cx, cy, flip, _h(cx + ox, cy + oy, 5))


## An old thing's shadow (its picture's shadow from the kit) as the ground darkened, on open ground only.
static func _shadow(out: PackedByteArray, O: PackedByteArray, sheet: Image, src: Rect2i, dx: int, dy: int) -> void:
	for yy in src.size.y:
		var y := dy + yy
		if y < 0 or y >= PX:
			continue
		for xx in src.size.x:
			var x := dx + xx
			if x < 0 or x >= PX:
				continue
			if sheet.get_pixel(src.position.x + xx, src.position.y + yy).a < 0.5 or O[(y + PL) * RW + x + PL] == 0:
				continue
			var o := (y * PX + x) * 4
			out[o] = int(out[o] * SHADOW_K)
			out[o + 1] = int(out[o + 1] * SHADOW_K)
			out[o + 2] = int(out[o + 2] * SHADOW_K)


## A piece's entry and its lowest rows: the land's (`pieces`, `bottoms`), or a one-off picture's (`ones`, a name
## starting "_": `feet_for`, on the main thread only, so the painting threads never meet it).
static var ones := {}

static func _pc(name: String) -> Dictionary:
	return ones[name]["pc"] if name.begins_with("_") else pieces[name]


static func _bot(name: String) -> PackedInt32Array:
	return ones[name]["bot"] if name.begins_with("_") else bottoms[name]


## GROWN IN, NOT STUCK ON (version 129; the rule at the top of the file). Which columns of a piece touch the ground:
## [first, last] (those whose lowest drawn row is within 4 of the foot's row), or [] if none do.
static func _span(name: String) -> Array:
	var bot: PackedInt32Array = _bot(name)
	var sy := int(_pc(name)["foot"][1])
	var g0 := -1
	var g1 := -1
	for c in bot.size():
		if bot[c] >= sy - 4:
			if g0 < 0:
				g0 = c
			g1 = c
	return [] if g0 < 0 else [g0, g1]


## Where column c of a piece standing with its foot at x fx is (mirrored about its foot, as land_view.gd stands it).
static func _col(pc: Dictionary, fx: int, c: int, flip: bool) -> int:
	return fx + (int(pc["stands_x"]) - c if flip else c - int(pc["stands_x"]))


## One pixel of a picture dw x dh; with O (the chunk's open ground) only where the ground is open and never over a
## rock's top.
static func _px(dst: PackedByteArray, dw: int, dh: int, x: int, y: int, c: Array) -> void:
	if x < 0 or x >= dw or y < 0 or y >= dh:
		return
	var o := (y * dw + x) * 4
	var a8 := dst[o + 3]
	if a8 >= TOP_LOW and a8 < 255:      # (`is_top`, written out: this runs for every pixel laid)
		return
	dst[o] = int(c[0])
	dst[o + 1] = int(c[1])
	dst[o + 2] = int(c[2])
	dst[o + 3] = 255


## The pebbles on a tile of scree: [[x, y, which of the painted four]] in the world's pixels. They lie as stone falls,
## thick in some places and thin in others: how many a tile has goes by a smooth lie of the land about three tiles across
## (none, or one to three groups, and here and there one by itself), and each lies anywhere on it.
static func _fallen(gtx: int, gty: int, world: int) -> Array:
	var u := float(gtx) / 3.0
	var v := float(gty) / 3.0
	var i := floori(u)
	var j := floori(v)
	u = smoothstep(0.0, 1.0, u - float(i))
	v = smoothstep(0.0, 1.0, v - float(j))
	var c: Array = []
	for k in 4:
		c.append(float(_h(i + (k & 1), j + (k >> 1), 71 + world) % 1000) / 1000.0)
	var thick := lerpf(lerpf(c[0], c[1], u), lerpf(c[2], c[3], u), v)
	var n := int(thick > 0.66) + int(thick > 0.72) + int(thick > 0.8)
	if n == 0 and _h(gtx, gty, 75 + world) % 16 == 0:
		n = 1                         # (a few that rolled on their own)
	var out: Array = []
	for k in n:
		var h := _h(gtx * 3 + k, gty, 73 + world)
		out.append([gtx * T + (h >> 3) % T, gty * T + (h >> 11) % T, h >> 18])
	return out


## Is (x, y) of the chunk (or just past it) open ground?
static func _open(O: PackedByteArray, x: int, y: int) -> bool:
	var rx := x + PL
	var ry := y + PL
	return rx >= 0 and rx < RW and ry >= 0 and ry < RH and O[ry * RW + rx] == 1


## The moor's grass in front of a piece's foot: a few tufts across what touches the ground, each a dark knot on the
## ground with 1 px blades fanning up from it over the foot (3 to 9 px for a tall piece, 3 to 5 for a small plant),
## dark at the root, lit at the tip. Into dst (dw x dh) with the piece's foot at (fx, fy); O (the chunk's open ground)
## keeps a tuft off rock, and is empty for the overlays (`_make_feet`). `seed` comes from where it stands in the world,
## so a plant across two chunks gets the same grass in both.
static func _tufts(dst: PackedByteArray, dw: int, dh: int, O: PackedByteArray, name: String, fx: int, fy: int, flip: bool, seed: int) -> void:
	var sp := _span(name)
	if sp.is_empty():
		return
	var pc: Dictionary = _pc(name)
	var s := clampf(float(pc["rect"][3]) / 60.0, 0.5, 1.6)     # a tree's tufts are bigger than a thistle's
	var g0 := int(sp[0])
	var width := int(sp[1]) - g0 + 1
	var n := clampi(roundi(float(width) / (8.0 if s > 1.2 else 11.0)), 1, 7)
	var knot := roundi(3.0 + 5.0 * s)
	var rows := 1 + int(s >= 0.7) + int(s >= 1.3)
	var spread := roundi(2.0 + 3.0 * s)
	# First the ground over the foot's lowest drawn rows (1 to 3 of them, unevenly), so it stands in the ground and its
	# outline does not end in a hard line: in the chunk the ground's own colour just in front of it, in an overlay the
	# shaded ground's dark olive.
	var bot: PackedInt32Array = _bot(name)
	var sy := int(pc["foot"][1])
	for c in range(g0, int(sp[1]) + 1):
		if bot[c] < sy - 4:
			continue
		var dep := 1 + (_h(seed, c / 3, 919) % 3 if s >= 0.7 else _h(seed, c / 2, 919) % 2)
		var x := _col(pc, fx, c, flip)
		var y0 := fy - (sy - bot[c])
		var tone: Array = BLADE[(_h(seed, c, 921) >> 3) & 1]
		if not O.is_empty():
			if not _open(O, x, fy + 3) or x < 0 or x >= dw or fy + 3 >= dh or fy + 3 < 0:
				continue
			var g := ((fy + 3) * dw + x) * 4
			tone = [dst[g], dst[g + 1], dst[g + 2]]
		for r in dep:
			_px(dst, dw, dh, x, y0 - r, tone)
	var sides := 2 if s >= 0.7 else 0          # and a tuft beside the foot each side
	for k in n + sides:
		var hk := _h(seed, k, 911)
		var cc := g0 - 1 + roundi((float(k) + 0.5) / float(n) * float(width + 2)) + hk % 5 - 2
		if k >= n:
			cc = (g0 - 3 - spread if k == n else int(sp[1]) + 3 + spread) + hk % 3 - 1
		if not O.is_empty() and not _open(O, _col(pc, fx, cc, flip), fy + 1):
			continue
		# the tuft's dark heart on the ground, over the foot's lowest rows
		for r in rows:
			var half := (knot - r * 2) / 2
			for d in range(-half, half + 1):
				_px(dst, dw, dh, _col(pc, fx, cc + d, flip), fy + 1 - r, BLADE[(_h(seed, k * 64 + r * 16 + d, 915) >> 4) & 1])
		var blades := roundi(3.0 + 5.0 * s) + (hk >> 3) % 3
		for b in blades:
			var hb := _h(seed, k * 16 + b, 913)
			var c := cc + hb % (spread * 2 + 1) - spread
			var root := 1 + (hb >> 5) % 2
			var tall := 3 + (hb >> 7) % maxi(roundi(3.0 + 7.0 * s), 1)
			var lean := (signi(c - cc) * (1 + (hb >> 12) % 2)) if c != cc else ((hb >> 12) % 3 - 1)
			var lit := (hb >> 14) % 2 == 0
			var pick := (hb >> 16) & 1
			for i in tall:
				var t := float(i) / float(maxi(tall - 1, 1))
				var tone: Array = BLADE[pick + (0 if t < 0.34 else (2 if t < 0.7 or not lit else 4))]
				_px(dst, dw, dh, _col(pc, fx, c + roundi(float(lean) * t * t), flip), fy + root - i, tone)


## In the snow: snow drifted against the foot instead of grass, over its lowest rows (2 to 6 px, in soft humps, lower
## at its ends): the snow painting's colour in the object's shade (as the ground's shadow there), its top lit. For the
## overlays only (a sprite mirrors it).
## `tones` DUST and `low`: the dug floor's dust heaped 1 to 3 px up a lantern post's foot (version 138).
static func _bank(dst: PackedByteArray, dw: int, dh: int, name: String, fx: int, fy: int, seed: int, flip := false, tones: Array = BANK, low := false) -> void:
	var sp := _span(name)
	if sp.is_empty():
		return
	var pc: Dictionary = _pc(name)
	var x0 := int(sp[0]) - 2
	var x1 := int(sp[1]) + 2
	var p1 := float(seed % 628) / 100.0
	var p2 := float((seed >> 10) % 628) / 100.0
	for c in range(x0, x1 + 1):
		var hump := 0.5 + 0.5 * sin(float(c) * 0.42 + p1)
		var fine := 0.5 + 0.5 * sin(float(c) * 0.95 + p2)
		var up := 1 + roundi(1.3 * hump + 0.9 * fine) if low else 2 + roundi(2.6 * hump + 1.4 * fine)
		var hgt := mini(up, 1 + mini(c - x0, x1 - c))
		for r in hgt:
			var y := fy - r
			var tone: Array = tones[0] if r == hgt - 1 else (tones[1] if _h(seed, c * 8 + r, 923) % 5 != 0 else tones[2])
			_px(dst, dw, dh, _col(pc, fx, c, flip), y, tone)


## The overlays drawn over a standing piece's foot (land_view.gd `_feet`): for each piece of FEET_OF, FEET_N of grass
## in the top row and FEET_N of snow under them; and every piece's lowest drawn row in each column.
static func _make_feet() -> void:
	bottoms.clear()
	feet_at.clear()
	var sw := objects.get_width()
	for name in pieces:
		var r: Array = pieces[name]["rect"]
		var bot := PackedInt32Array()
		bot.resize(int(r[2]))
		for c in int(r[2]):
			bot[c] = -1
			for yy in range(int(r[3]) - 1, -1, -1):
				if obj_data[((int(r[1]) + yy) * sw + int(r[0]) + c) * 4 + 3] >= 128:
					bot[c] = yy
					break
		bottoms[name] = bot
	var x := 0
	for name in FEET_OF + SET_IN:
		if not pieces.has(name):
			continue
		var fw := int(pieces[name]["rect"][2]) + FEET_M * 2
		feet_at[name] = [x, fw, int(pieces[name]["stands_x"]) + FEET_M]
		x += fw * FEET_N
	feet = null
	if x == 0:
		return
	var buf := PackedByteArray()
	buf.resize(x * FEET_H * 2 * 4)
	for name in feet_at:
		var at: Array = feet_at[name]
		for v in FEET_N:
			var fx := int(at[0]) + v * int(at[1]) + int(at[2])
			if name in SET_IN:
				# (On dug floor: dust against the foot, in both rows. No grass grows there and no snow lies.)
				_bank(buf, x, FEET_H * 2, name, fx, FEET_UP, _h(v, str(name).hash() & 0xffff, 41), false, DUST, true)
				_bank(buf, x, FEET_H * 2, name, fx, FEET_H + FEET_UP, _h(v, str(name).hash() & 0xffff, 41), false, DUST, true)
				continue
			_tufts(buf, x, FEET_H * 2, PackedByteArray(), name, fx, FEET_UP, false, _h(v, str(name).hash() & 0xffff, 31))
			_bank(buf, x, FEET_H * 2, name, fx, FEET_H + FEET_UP, _h(v, str(name).hash() & 0xffff, 37))
	feet = Image.create_from_data(x, FEET_H * 2, false, Image.FORMAT_RGBA8, buf)


## The same overlay for a picture that is not one of the land's pieces (version 132: the Roost's cage post, fire, pot,
## barrel and banner, folk.gd): the moor's grass over its foot, or in the snow a bank of snow, as for a tree or a
## boulder. `foot` is where it stands in the picture; the overlay is FEET_H tall and FEET_M wider each side, its foot at
## {fx, FEET_UP}. {} when nothing of the picture touches the ground.
static func feet_for(img: Image, foot: Vector2i, seed: int, snow := false) -> Dictionary:
	const ONE := "_one"
	var w := img.get_width()
	var bot := PackedInt32Array()
	bot.resize(w)
	for c in w:
		bot[c] = -1
		for yy in range(img.get_height() - 1, -1, -1):
			if img.get_pixel(c, yy).a >= 0.5:
				bot[c] = yy
				break
	ones[ONE] = {"pc": {"rect": [0, 0, w, img.get_height()], "foot": [foot.x, foot.y], "stands_x": foot.x}, "bot": bot}
	var out := {}
	if not _span(ONE).is_empty():
		var fw := w + FEET_M * 2
		var buf := PackedByteArray()
		buf.resize(fw * FEET_H * 4)
		var fx := foot.x + FEET_M
		if snow:
			_bank(buf, fw, FEET_H, ONE, fx, FEET_UP, seed)
		else:
			_tufts(buf, fw, FEET_H, PackedByteArray(), ONE, fx, FEET_UP, false, seed)
		out = {"img": Image.create_from_data(fw, FEET_H, false, Image.FORMAT_RGBA8, buf), "fx": fx, "fy": FEET_UP}
	ones.erase(ONE)
	return out


## The ground multiplied by k (per colour) inside an oval, its outer part (past `edge` of the way out) dithered away;
## on open ground only, never on a rock's top.
static func _ellipse(out: PackedByteArray, O: PackedByteArray, cxp: float, cyp: float, rx: float, ry: float, k: Array, edge: float, ox: int, oy: int) -> void:
	for y in range(floori(cyp - ry), ceili(cyp + ry) + 1):
		if y < 0 or y >= PX:
			continue
		for x in range(floori(cxp - rx), ceili(cxp + rx) + 1):
			if x < 0 or x >= PX:
				continue
			var q := sqrt(pow((float(x) - cxp) / rx, 2.0) + pow((float(y) - cyp) / ry, 2.0))
			if q >= 1.0:
				continue
			if q >= edge and bay[(((y + oy) & 3) << 2) | ((x + ox) & 3)] <= (q - edge) / (1.0 - edge):
				continue
			if O[(y + PL) * RW + x + PL] == 0:
				continue
			var o := (y * PX + x) * 4
			if out[o + 3] >= TOP_LOW and out[o + 3] < 255:      # (`is_top`)
				continue
			out[o] = int(float(out[o]) * float(k[0]))
			out[o + 1] = int(float(out[o + 1]) * float(k[1]))
			out[o + 2] = int(float(out[o + 2]) * float(k[2]))


## Right under a small plant with no shadow of its own: the ground a little darker, where its stems go in.
static func _near(out: PackedByteArray, O: PackedByteArray, name: String, fx: int, fy: int, flip: bool, ox: int, oy: int) -> void:
	var sp := _span(name)
	if sp.is_empty():
		return
	var pc: Dictionary = pieces[name]
	var cxp := (float(_col(pc, fx, int(sp[0]), flip)) + float(_col(pc, fx, int(sp[1]), flip))) * 0.5
	_ellipse(out, O, cxp, float(fy) + 1.0, float(int(sp[1]) - int(sp[0])) * 0.5 + 4.0, 3.2, NEAR, 0.55, ox, oy)


## The ground round a standing tree, stump or boulder (FEET_OF): a tree's crown shades the ground beside it (the light
## comes from the upper left); round the foot the ground is damper and greener; and what falls from it lies about:
## needles under a pine, berries and leaves under the rowan, twigs, chips, pebbles. In the snow only the crown's shade.
static func _root(out: PackedByteArray, O: PackedByteArray, piece: String, fx: int, fy: int, flip: bool, in_snow: bool, ox: int, oy: int) -> void:
	if not (piece in FEET_OF or piece in SET_IN):
		return
	var sp := _span(piece)
	if sp.is_empty():
		return
	var pc: Dictionary = pieces[piece]
	var w := int(pc["rect"][2])
	var cxp := (float(_col(pc, fx, int(sp[0]), flip)) + float(_col(pc, fx, int(sp[1]), flip))) * 0.5
	var half := float(int(sp[1]) - int(sp[0])) * 0.5
	var tree := piece in TREES
	if tree:
		_ellipse(out, O, cxp + 8.0, float(fy) + 3.0, float(w) * 0.40, 13.0, CROWN, 0.55, ox, oy)
	if in_snow:
		return
	_ellipse(out, O, cxp, float(fy) + 1.0, half + (14.0 if tree else 7.0), 9.0 if tree else 5.0, SOOT if piece in SET_IN else DAMP, 0.45, ox, oy)
	var lit: Array = LITTER.get(piece, [])
	if lit.is_empty():
		return
	var rx := half + (20.0 if tree else 9.0)
	var ry := 9.0 if tree else 5.0
	for k in (10 if tree else 4):
		var hk := _h(fx + ox, fy + oy, 600 + k)
		var a := float(hk % 628) / 100.0
		var r := sqrt(float((hk >> 10) % 1000) / 1000.0)
		var x := roundi(cxp + cos(a) * r * rx)
		var y := roundi(float(fy) + 2.0 + sin(a) * r * ry)
		if not _open(O, x, y):
			continue
		var c0: Array = lit[0]
		var c1: Array = lit[1]
		if piece == "rowan":
			if k % 3 != 0:
				_px(out, PX, PX, x, y, c0)                       # a berry ...
				_px(out, PX, PX, x, y + 1, [110, 22, 28])         # ... its shaded side
			else:
				_px(out, PX, PX, x, y, c1)                       # a leaf
				_px(out, PX, PX, x + 1, y, c1)
		elif piece in BOULDERS or piece in STONES or piece in SET_IN or piece == "log" or piece.begins_with("stump"):
			_px(out, PX, PX, x, y, c0)                           # a pebble or a chip: lit above, dark under
			_px(out, PX, PX, x + 1, y, c0)
			_px(out, PX, PX, x, y + 1, c1)
			_px(out, PX, PX, x + 1, y + 1, c1)
		else:
			var dy := 1 if (hk >> 20) & 1 == 1 else -1           # a needle or a twig, slanting
			_px(out, PX, PX, x, y, c0)
			_px(out, PX, PX, x + 1, y + dy, c1)
			if (hk >> 21) & 1 == 1:
				_px(out, PX, PX, x + 2, y + dy, c1)
