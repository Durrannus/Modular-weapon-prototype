extends RefCounted
## Finds STRAIGHT CUTS in a picture of light (version 138, Darren 22 December 2026: "we don't want it to be cut off
## like the lantern was. We want to keep that for all lighting."): a run of pixels along one row or one column where
## the light jumps at once, as it did on the tiles' lines before. Shared by `tests/light_cuts.gd` (every kind of light
## through the real shader, in a window) and `tests/highlands.gd` `_lamp_light` (the lamps' light painted into the
## ground, without a window).

const STEP := 0.18          # the light jumps this much between two 4 x 4 blocks of pixels side by side ...
const SHARP := 0.10         # ... and that much more than it changes just before and just after (a ramp does not)
const RUN := 24             # so many pixels in a row (a tile is 40)
const BAND := 0.10          # the dark under the hill never changes this much between two blocks side by side: `steepest`
const SEAM := 0.5           # no row or column of a painting laid edge to edge changes along more than this share: `seam`


## The straight cuts: [[x, y, length, "row" or "column"]]. `d`: the light, a byte a pixel (0 none, 255 the most).
## `kd`: what is painted on each pixel (below 64 the rock's top, below 192 a painted face, else ground). A jump is let
## be where the light follows the painted rock and not a tile's line: with `any_kind` false only where a face meets a
## top (the top edge of a wall, or the corner where a side wall begins); with it true wherever two different kinds
## meet (painted lamp light is softer on rock than on the floor, so it steps down at the rock's own painted edge).
static func cuts(d: PackedByteArray, kd: PackedByteArray, w: int, h: int, any_kind := false) -> Array:
	# Every 4 x 4 block's sum (the pools' dither is 4 x 4, so a block holds the light it stands for).
	var iw := w + 1
	var I := PackedInt32Array()
	I.resize(iw * (h + 1))
	for y in h:
		var row := 0
		for x in w:
			row += d[y * w + x]
			I[(y + 1) * iw + x + 1] = I[y * iw + x + 1] + row
	var bw := w - 3
	var bh := h - 3
	var B := PackedInt32Array()
	B.resize(bw * bh)
	for y in bh:
		for x in bw:
			B[y * bw + x] = I[(y + 4) * iw + x + 4] - I[y * iw + x + 4] - I[(y + 4) * iw + x] + I[y * iw + x]
	var step := int(STEP * 4080.0)
	var sharp := int(SHARP * 4080.0)
	var found: Array = []
	# Across a row's line (the light jumps going down the picture), then across a column's.
	for y in range(4, bh - 8):
		var run := 0
		for x in bw:
			var s := absi(B[(y + 4) * bw + x] - B[y * bw + x])
			var cut := s >= step and s - maxi(absi(B[y * bw + x] - B[(y - 4) * bw + x]), absi(B[(y + 8) * bw + x] - B[(y + 4) * bw + x])) >= sharp
			if cut and _let_be(kd, w, h, x + 1, y + 1, x + 1, y + 6, any_kind):
				cut = false
			if cut:
				run += 1
			if (not cut or x == bw - 1) and run > 0:
				if run >= RUN:
					found.append([x - run, y + 4, run, "row"])
				run = 0
	for x in range(4, bw - 8):
		var run := 0
		for y in bh:
			var s := absi(B[y * bw + x + 4] - B[y * bw + x])
			var cut := s >= step and s - maxi(absi(B[y * bw + x] - B[y * bw + x - 4]), absi(B[y * bw + x + 8] - B[y * bw + x + 4])) >= sharp
			if cut and _let_be(kd, w, h, x + 1, y + 1, x + 6, y + 1, any_kind):
				cut = false
			if cut:
				run += 1
			if (not cut or y == bh - 1) and run > 0:
				if run >= RUN:
					found.append([x + 4, y - run, run, "column"])
				run = 0
	return found


## The cuts as words, for a check's line.
static func words(found: Array, most := 8) -> String:
	if found.is_empty():
		return ""
	var s := " (%d:" % found.size()
	for i in mini(found.size(), most):
		var c: Array = found[i]
		s += " %s at (%d, %d) for %d px;" % [c[3], c[0], c[1], c[2]]
	return s + (" ...)" if found.size() > most else ")")


## Do two points (each looked at with its neighbours) lie on two kinds of painted rock or ground that may differ?
static func _let_be(kd: PackedByteArray, w: int, h: int, ax: int, ay: int, bx: int, by: int, any_kind: bool) -> bool:
	var a := _kind(kd, w, h, ax, ay)
	var b := _kind(kd, w, h, bx, by)
	if any_kind:
		return a != b
	return (a == 1 and b == 0) or (a == 0 and b == 1)


## What a 2 x 2 block of the kinds' picture mostly is: 0 a top, 1 a face, 2 ground.
static func _kind(kd: PackedByteArray, w: int, h: int, x: int, y: int) -> int:
	var n := [0, 0, 0]
	for dy in 2:
		for dx in 2:
			var v: int = kd[mini(y + dy, h - 1) * w + mini(x + dx, w - 1)]
			n[0 if v < 64 else (1 if v < 192 else 2)] += 1
	return 0 if n[0] >= n[1] and n[0] >= n[2] else (1 if n[1] >= n[2] else 2)


## The biggest change between two 4 x 4 blocks of pixels side by side, or one over the other, as a share of the whole
## range (0 to 1). For the dark under the hill: it fades, in steps dithered 4 x 4 into each other, so no two blocks
## differ by much (about 0.03 at its steepest); the three bands it came on in before version 138 stepped a sixth of
## the range at each edge's checker, and a third without one. `BAND` is the most let through.
static func steepest(d: PackedByteArray, w: int, h: int) -> float:
	var iw := w + 1
	var I := PackedInt32Array()
	I.resize(iw * (h + 1))
	for y in h:
		var row := 0
		for x in w:
			row += d[y * w + x]
			I[(y + 1) * iw + x + 1] = I[y * iw + x + 1] + row
	var most := 0
	for y in range(0, h - 7, 4):
		for x in range(0, w - 7, 4):
			var a := I[(y + 4) * iw + x + 4] - I[y * iw + x + 4] - I[(y + 4) * iw + x] + I[y * iw + x]
			var right := I[(y + 4) * iw + x + 8] - I[y * iw + x + 8] - I[(y + 4) * iw + x + 4] + I[y * iw + x + 4]
			var below := I[(y + 8) * iw + x + 4] - I[(y + 4) * iw + x + 4] - I[(y + 8) * iw + x] + I[(y + 4) * iw + x]
			most = maxi(most, maxi(absi(right - a), absi(below - a)))
	return float(most) / 4080.0


## A faint straight edge in the dark (version 173, the Overseer, 30 December: judged "as a share of the light there, not
## only its size"): the biggest jump of the light across a row's or a column's line between two 8 x 8 blocks, as a share of
## the dimmer of the two, that keeps on along RUN pixels of that line. `d`: the light, a byte a pixel (0 the deepest
## dark, 255 the open); `deepest`: how much light the deepest dark still has (LandLight.DEEP). FAINT is the most let through:
## a soft fade comes to about 0.16, and the end of the straight ramp of version 172 to 0.4.
const FAINT := 0.28

static func faint(d: PackedByteArray, w: int, h: int, deepest: float) -> Array:
	var bw := w / 8
	var bh := h / 8
	var B := PackedFloat32Array()
	B.resize(bw * bh)
	for by in bh:
		for bx in bw:
			var sum := 0
			for y in range(by * 8, by * 8 + 8):
				for x in range(bx * 8, bx * 8 + 8):
					sum += d[y * w + x]
			B[by * bw + bx] = deepest + (1.0 - deepest) * float(sum) / 16320.0
	var worst := [0.0, 0, 0, ""]
	for down in [false, true]:
		for by in bh - (1 if down else 3):
			for bx in bw - (3 if down else 1):
				var least := INF
				var way := 0.0
				for k in 3:          # (three blocks along the line: RUN pixels)
					var a := B[(by + (0 if down else k)) * bw + bx + (k if down else 0)]
					var b := B[(by + (1 if down else k)) * bw + bx + (k if down else 1)]
					var s := (b - a) / minf(a, b)
					least = minf(least, absf(s) if way == 0.0 or signf(s) == way else 0.0)
					way = signf(s)
				if least > worst[0]:
					worst = [least, bx * 8 + (0 if down else 8), by * 8 + (8 if down else 0), "row" if down else "column"]
	return worst


## The straightest line in a painting laid edge to edge (the 512 px rock tops, version 139; the Overseer, 22 December:
## a level step in the rock "dead straight and at exactly the same height in the rock on BOTH sides of the tunnel",
## which was the grey top's four pieces not meeting along its middle row and column). For every row and every column:
## the share of its pixels whose colour differs by more than `step` (the three channels together) from the pixel just
## across the line before it, wrapping round the picture's edges. A painting's own cracks and stones' edges cross a
## row and change part of it (a third at most in these); where two pieces meet without matching, two thirds or more
## of the row changes at once. `data`: RGBA8, n x n. Returns {"row", "row_share", "column", "column_share"}.
static func seam(data: PackedByteArray, n: int, step := 36) -> Dictionary:
	var rows := PackedInt32Array()
	rows.resize(n)
	var cols := PackedInt32Array()
	cols.resize(n)
	for y in n:
		var up := ((y + n - 1) % n) * n * 4
		var r := y * n * 4
		for x in n:
			var o := r + x * 4
			var u := up + x * 4
			var l := r + ((x + n - 1) % n) * 4
			if absi(data[o] - data[u]) + absi(data[o + 1] - data[u + 1]) + absi(data[o + 2] - data[u + 2]) > step:
				rows[y] += 1
			if absi(data[o] - data[l]) + absi(data[o + 1] - data[l + 1]) + absi(data[o + 2] - data[l + 2]) > step:
				cols[x] += 1
	var found := {"row": 0, "row_share": 0.0, "column": 0, "column_share": 0.0}
	for i in n:
		if float(rows[i]) / n > found["row_share"]:
			found["row"] = i
			found["row_share"] = float(rows[i]) / n
		if float(cols[i]) / n > found["column_share"]:
			found["column"] = i
			found["column_share"] = float(cols[i]) / n
	return found
