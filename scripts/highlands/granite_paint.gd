extends RefCounted
## GRANITE PAINTED INTO THE LAND: the art thread's approved granite wall and rock top (batch 2, Darren 16 December 2026:
## "Push them in"; art/highlands/painted/face_granite.png and top_granite.png, cut by tools/new_art/cut_granite.py), laid
## over the plain rock of a chunk's picture where the rock is granite (granite.gd says where).
##
## Static, and run on the PAINTING THREADS: painted_land.gd `paint` calls `lay` once its rock is painted and before
## anything is dressed over it, on its own frozen copy of the map. Every pixel is gone over, which took GDScript up to a
## tenth of a second a chunk, so the land helper does it where there is one (land.c `granite`, the same bytes; change
## both or neither), and `_stone` here only without it. Each pixel of rock keeps the shade the painter gave it (the fade into black,
## the lip, the lit rim, the shadow at a foot) and takes granite's stone in place of grey rock's, so no light, edge or
## outline moves, and the alpha the light is worked out from is not touched. A wall is granite by the tile it hangs from,
## a top by the tile it is or, over a wall, by the wall's: the painter's own rule for ore. Snow lies over granite as over
## any rock. With no granite near a chunk nothing is done and not a pixel of the land changes.

const LandMap := preload("res://scripts/highlands/land_map.gd")
const Art := preload("res://scripts/art.gd")
const Helper := preload("res://scripts/highlands/land_helper.gd")

const T := 40                     # (painted_land.gd's own numbers: tests/highlands_getabout.gd checks they agree)
const CH := 16
const PX := CH * T
const PL := 80
const PB := 140
const RW := PX + PL * 2
const RH := PX + PL + PB
const W := CH + 2                  # the tiles looked at: one before the chunk to one past it, and six below
const H := CH + 6
const FACE_H := 64
const FOOT := 12
const ORE_UP := 110               # how far above a wall's foot its own top reaches
const TOP_LOW := 200              # a top's alpha is this or more (and under 255), a wall's 1 to 199
const DARK := 7.0                 # the black deep in the rock

static var ON := true                       # (a switch for the tests: false and `_stone` here does it)
static var ready := false
static var wall := PackedByteArray()        # 512 x 64 RGBA
static var top := PackedByteArray()         # 512 x 512 RGBA


## Reads the two pictures (on the main thread, with the painter's own).
static func load_art() -> void:
	if ready:
		return
	for name in ["face_granite", "top_granite"]:
		var im := Art.image("res://art/highlands/painted/%s.png" % name)
		if im == null:
			return
		im.convert(Image.FORMAT_RGBA8)
		if name == "face_granite":
			wall = im.get_data()
		else:
			top = im.get_data()
	ready = true


## `out` is chunk (cx, cy)'s picture (PX x PX RGBA), `O` the painter's open-or-rock mask (RW x RH, from PL pixels up and
## left of it), `floor_px` which of its pixels are dug floor (2), `snow_px` which are snow (1; may be empty). `painter`
## has the pictures it painted with: {face, tops: [grey, copper, tin], noise (the wobble's), wob}.
static func lay(m, cx: int, cy: int, out: PackedByteArray, O: PackedByteArray, floor_px: PackedByteArray, snow_px: PackedByteArray, painter: Dictionary) -> void:
	var granite: Dictionary = m.granite
	if granite.is_empty() or not ready:
		return
	var x0 := cx * CH
	var y0 := cy * CH
	# Which tiles round the chunk (from one before it) are granite, and which are rock at all.
	var G := PackedByteArray()
	G.resize(W * H)
	var any := false
	for j in H:
		for i in W:
			if granite.has((y0 - 1 + j) * LandMap.SIZE + x0 - 1 + i) and m.is_granite(x0 - 1 + i, y0 - 1 + j):
				G[j * W + i] = 1
				any = true
	if not any:
		return
	var R := PackedByteArray()
	R.resize(W * H)
	for j in H:
		for i in W:
			R[j * W + i] = 1 if m.is_rock(x0 - 1 + i, y0 - 1 + j) else 0
	var tops: Array = painter["tops"]
	if ON and Helper.quick() and Helper.granite([PackedInt64Array([x0 * T, y0 * T, 0 if snow_px.is_empty() else 1]), PackedFloat64Array([painter["wob"]]), G, R,
			out, O, floor_px, snow_px, painter["face"], tops[0], tops[1], tops[2], painter["noise"], wall, top]):
		return
	_stone(x0 * T, y0 * T, G, R, out, O, floor_px, snow_px, painter)


## The same, pixel by pixel, for a chunk whose first pixel is (ox, oy) of the land.
static func _stone(ox: int, oy: int, G: PackedByteArray, R: PackedByteArray, out: PackedByteArray, O: PackedByteArray, floor_px: PackedByteArray, snow_px: PackedByteArray, painter: Dictionary) -> void:
	var grey_face: PackedByteArray = painter["face"]
	var tops: Array = painter["tops"]
	var grey: PackedByteArray = tops[0]
	var tin_top: PackedByteArray = tops[2]
	var copper_top: PackedByteArray = tops[1]
	var nC: PackedByteArray = painter["noise"]
	var a_wob: float = painter["wob"]
	var snowy := not snow_px.is_empty()
	for ty in CH:
		for tx in CH:
			var c := (ty + 1) * W + tx + 1
			# (A wall and the top over it reach up to three tiles above their foot; the wobble reaches a neighbour.)
			var near := false
			for j in range(-1, 4):
				for i in range(-1, 2):
					if G[c + j * W + i] == 1:
						near = true
			# (Version 173: or whose foot hangs into this tile of open ground from the rock over it. Passed by until then, that
			# strip kept grey rock's paint, cut off along the tile's edge.)
			if not near or R[c] == 0 and R[c + W] == 0 and R[c - W] == 0:
				continue
			for u in T:
				var x := tx * T + u
				var rx := x + PL
				# The first open pixel under the tile in this column: the foot of the wall there.
				var bottom := (ty + 1) * T + PL
				var foot := -1
				var last := mini(bottom + ORE_UP, RH)
				for ry in range(bottom, last):
					if O[ry * RW + rx] == 1:
						foot = ry
						break
				for v in range(T - 1, -1, -1):
					var y := ty * T + v
					var ry := y + PL
					if O[ry * RW + rx] == 1:
						foot = ry
						continue
					var p := y * PX + x
					var o := p * 4
					var a := int(out[o + 3])
					if a == 255 or a == 0:
						continue
					var is_top := a >= TOP_LOW
					var cr := int(out[o])
					var cg := int(out[o + 1])
					var cb := int(out[o + 2])
					if is_top and cr + cg + cb <= 24:
						continue                     # (deep in the rock: black)
					if snowy and snow_px[p] == 1:
						continue
					# Whose rock it is: the wall's tile, or the top's own, an edge between the two never straight.
					var wx := ox + x
					var wy := oy + y
					var ni := (((wy & 511) << 9) | (wx & 511)) * 3
					var wob := roundi(float(int(nC[ni]) - 128) * a_wob)
					var up := foot - ry if foot >= 0 else ORE_UP + 1
					var gx := clampi(x + wob + T, 0, W * T - 1) / T
					var gy := 0
					if up <= (ORE_UP - 14 + roundi(float(int(nC[ni + 1]) - 128) * 0.1) if is_top else ORE_UP):
						gy = clampi((foot - 1 - PL) / T + 1, 0, H - 1)
						if R[gy * W + gx] == 0:
							gx = tx + 1        # (the wall bulges a little past its tile)
							if R[gy * W + gx] == 0:
								gy = maxi(gy - 1, 0)
					else:
						gy = clampi(y + roundi(float(int(nC[ni + 1]) - 128) * a_wob) + T, 0, H * T - 1) / T
					if G[gy * W + gx] == 0:
						continue
					if is_top:
						var ti := ((((wy + 133) & 511) << 9) | ((wx + 71) & 511)) * 4
						# The shade the painter gave this pixel: how far its grey (or its ore) had faded into the black.
						var now := float(cr + cg + cb) / 3.0 - DARK
						var was := float(int(grey[ti]) + int(grey[ti + 1]) + int(grey[ti + 2])) / 3.0 - DARK
						if cr > cb + 10:              # (an ore's own top)
							var t2 := float(int(tin_top[ti]) + int(tin_top[ti + 1]) + int(tin_top[ti + 2])) / 3.0 - DARK
							var t3 := float(int(copper_top[ti]) + int(copper_top[ti + 1]) + int(copper_top[ti + 2])) / 3.0 - DARK
							was = t2 if absf(now - t2) < absf(now - t3) else t3
						var k := clampf(now / maxf(was, 4.0), 0.0, 1.25)
						out[o] = mini(int(float(top[ti]) * k + DARK * maxf(1.0 - k, 0.0)), 255)
						out[o + 1] = mini(int(float(top[ti + 1]) * k + DARK * maxf(1.0 - k, 0.0)), 255)
						out[o + 2] = mini(int(float(top[ti + 2]) * k + DARK * maxf(1.0 - k, 0.0)), 255)
					else:
						var row := clampi(FACE_H - up, 0, FACE_H - 1)
						var s := (row * 512 + ((wx + 300) & 511)) * 4
						var gone := foot - PL < PX and foot >= PL and floor_px[(foot - PL) * PX + x] == 2
						if row >= FACE_H - FOOT and not gone and cg > cb + 12 and cg >= cr - 4:
							continue                 # (the grass at its foot stays)
						var was := maxf(float(int(grey_face[s]) + int(grey_face[s + 1]) + int(grey_face[s + 2])), 24.0)
						var k := clampf(float(cr + cg + cb) / was, 0.45, 1.15)
						if row > 6:
							k = 1.0                  # (only its lip is shaded into the top behind it)
						var nr := float(wall[s]) * k
						var ng := float(wall[s + 1]) * k
						var nb := float(wall[s + 2]) * k
						if gone and ng > nb + 12.0:
							nr = nb * 0.9            # (no grass on a wall that stands on dug floor)
							ng = nb * 0.92
						out[o] = int(nr)
						out[o + 1] = int(ng)
						out[o + 2] = int(nb)
