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
## The snow round the Hound Den, water, cairns, standing stones and the rest not painted yet keep their old pictures
## (land_painter.gd). Darren's rules kept: no clustered or pitted ore; no loose rocks at walls or ore; walls and ore
## are mined as before; tin is the dark weapon tin.

const LandMap := preload("res://scripts/highlands/land_map.gd")
const LandGrow := preload("res://scripts/highlands/land_grow.gd")
const Snow := preload("res://scripts/highlands/snow.gd")
const Art := preload("res://scripts/art.gd")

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
const FOOT := 12                  # the face's foot rows dithered into the ground
const SHADE := 7                  # and the contact shadow under it
const ORE_UP := 110               # how far above a face's foot the ore tile's own top can reach (64 + 46)
const BLACK := [7, 6, 9]
const BAYER := [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]
const DRESS := {"tufts": [34, 26], "heather": [36, 28], "gorse": [38, 30], "rubble": [40, 22]}
const BLOBS := [[64, 64], [192, 64], [64, 192], [192, 192]]
const SHADOW_K := 0.74            # the ground under an object's shadow
## The rock's top (seen from above, and the black past it) is marked in the picture's alpha, so the light's shader
## knows it pixel by pixel (shaders/highlands_light.gdshader `painted`): lamps do not light it.
const TOP_A := 254

static var ON := true             # (a switch for the tests: false paints the old 40 px kit's land everywhere)
static var ready := false
static var grass: Array = []      # the three grass paintings (Images)
static var earth := PackedByteArray()
static var floor_ := PackedByteArray()
static var face := PackedByteArray()
static var foot := PackedByteArray()
static var tops: Array = []       # grey, copper, tin: PackedByteArray each, 512 x 512 RGBA
static var grey_l := PackedByteArray()      # the grey top's lightness, 8th to 92nd percentile made 0..255
static var ore_face: Array = []   # copper a, copper b, tin a, tin b: 125 x 64 RGBA
static var ore_mask: Array = []   # the same: 1 where the piece is ore stone
static var noise: Array = []      # three 512 x 512 RGB noises
static var amount := {}           # noise name -> [file, channel, amount]
static var dress := {}            # dressing name -> 256 x 256 RGBA
static var objects: Image         # the crisp objects' sheet
static var obj_data := PackedByteArray()
static var pieces := {}           # piece name -> {rect, foot, stands_x, ground_shadow, low}
static var piece_of := {}         # a thing's name on the map -> its piece (set by land_painter.gd)
static var bay := PackedFloat32Array()
static var kk := PackedFloat32Array()       # the top's fade: [dist * 16 + bayer step]
static var wt := {}               # blur size -> PackedFloat32Array(40 * 5): a pixel's share of each of five tiles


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
		tops.append(_img(n).get_data())
	for n in ["face_copper_a", "face_copper_b", "face_tin_a", "face_tin_b"]:
		ore_face.append(_img(n).get_data())
		var mk := Art.image(DIR + n + "_oremask.png")
		mk.convert(Image.FORMAT_L8)
		ore_mask.append(mk.get_data())
	for n in ["noise_a", "noise_b", "noise_c"]:
		var im := Art.image(DIR + n + ".png")
		im.convert(Image.FORMAT_RGB8)
		noise.append(im.get_data())
	amount = book.get("noise", {})
	for n in DRESS:
		dress[n] = _img(n).get_data()
	objects = _img("objects")
	obj_data = objects.get_data()
	pieces = book.get("objects", {})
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
	for s in [15, 13, 16, 10, 8]:
		wt[s] = _weights(float(s))
	ready = true


static func _img(name: String) -> Image:
	var im := Art.image(DIR + name + ".png")
	im.convert(Image.FORMAT_RGBA8)
	return im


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


## The picture of chunk (cx, cy): {"img": PX x PX Image, "floor": PackedByteArray PX x PX (1 where dug floor shows)}.
## `art` and `sheets` are the painter's (for the old shadows of things not painted yet); `glow` gets the ore faces'
## shining pixels as Vector3i(x, y, 1 copper / 0 tin), like the old veins (land_light.gd).
static func paint(m: LandMap, cx: int, cy: int, art: Dictionary, sheets: Dictionary, glow = null) -> Dictionary:
	var x0 := cx * CH
	var y0 := cy * CH
	var ox := x0 * T
	var oy := y0 * T
	# The tiles, as masks on the grid.
	var NG := TW * TH
	var KG := PackedByteArray()
	KG.resize(NG)
	var RK := PackedByteArray()
	var NR := PackedByteArray()
	var MP := PackedByteArray()
	var MY := PackedByteArray()
	var MF := PackedByteArray()
	var MO := PackedByteArray()
	var MS := PackedByteArray()
	var MC := PackedByteArray()
	var MT_ := PackedByteArray()
	# (Packed arrays are copied into an Array, so each is sized by name.)
	RK.resize(NG); NR.resize(NG); MP.resize(NG); MY.resize(NG); MF.resize(NG)
	MO.resize(NG); MS.resize(NG); MC.resize(NG); MT_.resize(NG)
	var n_open := 0
	var n_ore := 0
	for gj in TH:
		for gi in TW:
			var k := m.kind(x0 - TPL + gi, y0 - TPL + gj)
			var g := gj * TW + gi
			KG[g] = k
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
			if not r:
				n_open += 1
			if k == LandMap.COPPER or k == LandMap.TIN:
				n_ore += 1
	var out := PackedByteArray()
	out.resize(PX * PX * 4)
	var FL := PackedByteArray()          # the output's ground: 1 path, 2 dug floor
	FL.resize(PX * PX)
	if n_open == 0:
		# The heart of a hill: black.
		for i in PX * PX:
			out[i * 4] = BLACK[0]
			out[i * 4 + 1] = BLACK[1]
			out[i * 4 + 2] = BLACK[2]
			out[i * 4 + 3] = TOP_A
		return {"img": Image.create_from_data(PX, PX, false, Image.FORMAT_RGBA8, out), "floor": FL}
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
	var w15: PackedFloat32Array = wt[15]
	for rty in RTH:
		for rtx in RTW:
			var gi := rtx + TPL - PL / T
			var gj := rty + TPL - PL / T
			var c := _around(NR, gi, gj)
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
	# 2. Down each column: how much rock is above (RUN), how far below the rock an open pixel is (FY0); then up each
	# column: how far above its foot a rock pixel is (UPA), where its foot is (FOOTA), and whether it is face (F),
	# with TDA how far below the face's top it is.
	var RUN := PackedInt32Array()
	RUN.resize(N)
	var FY0 := PackedByteArray()
	FY0.resize(N)
	var UPA := PackedInt32Array()
	UPA.resize(N)
	var FOOTA := PackedInt32Array()
	FOOTA.resize(N)
	var F := PackedByteArray()
	F.resize(N)
	var TDA := PackedByteArray()
	TDA.resize(N)
	for x in RW:
		var run := 0
		var f := -1
		var i := x
		for y in RH:
			if O[i] == 0:
				run += 1
				RUN[i] = run
				f = -2
				FY0[i] = 255
			else:
				run = 0
				if f == -2:
					f = 0
				elif f >= 0:
					f = mini(f + 1, 254)
				FY0[i] = f if f >= 0 else 255
			i += RW
		var up := 0
		var ft := -1
		i = (RH - 1) * RW + x
		for y in range(RH - 1, -1, -1):
			if O[i] == 1:
				up = 0
				ft = y
				FOOTA[i] = -1
			elif ft < 0:
				FOOTA[i] = -1
			else:
				up += 1
				UPA[i] = up
				FOOTA[i] = ft
				var wx := (ox - PL + x) & 511
				var wy := (oy - PL + y) & 511
				var hv := roundi(float(int(nA[((wy << 9) | wx) * 3 + 1]) - 128) * a_hvar)
				var hcol := mini(FACE_H + hv, RUN[(ft - 1) * RW + x] - 12)
				if up <= hcol:
					F[i] = 1
					TDA[i] = mini(hcol - up, 255)
			i -= RW
	# A face is at least 14 px wide along its row; thinner is a side edge, drawn as the top.
	for y in RH:
		var r := y * RW
		var x := 0
		while x < RW:
			if F[r + x] == 0:
				x += 1
				continue
			var s := x
			while x < RW and F[r + x] == 1:
				x += 1
			if x - s < 14:
				for q in range(s, x):
					F[r + q] = 0
	# 3. How far each rock pixel is (steps, four ways) from open ground or a face: the top's fade.
	var D := PackedByteArray()
	D.resize(N)
	for i in N:
		D[i] = 0 if (O[i] == 1 or F[i] == 1) else 255
	for y in RH:
		var r := y * RW
		for x in RW:
			var i := r + x
			var v := int(D[i])
			if v == 0:
				continue
			if x > 0:
				v = mini(v, int(D[i - 1]) + 1)
			if y > 0:
				v = mini(v, int(D[i - RW]) + 1)
			D[i] = mini(v, 255)
	for y in range(RH - 1, -1, -1):
		var r := y * RW
		for x in range(RW - 1, -1, -1):
			var i := r + x
			var v := int(D[i])
			if v == 0:
				continue
			if x < RW - 1:
				v = mini(v, int(D[i + 1]) + 1)
			if y < RH - 1:
				v = mini(v, int(D[i + RW]) + 1)
			D[i] = mini(v, 255)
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
	out = ground.get_data()
	# Paths and the yard (earth, dithered edges, a worn rim), dug floor, scree.
	var w13: PackedFloat32Array = wt[13]
	var w16: PackedFloat32Array = wt[16]
	var w10: PackedFloat32Array = wt[10]
	var a_path := float(amount["path"][2]) / 127.0
	var a_floor := float(amount["floor"][2]) / 127.0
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
							out[o] = earth[e]
							out[o + 1] = earth[e + 1]
							out[o + 2] = earth[e + 2]
						elif pa > 0.3 and b < 0.5:
							out[o] = int(out[o] * 0.9)
							out[o + 1] = int(out[o + 1] * 0.9)
							out[o + 2] = int(out[o + 2] * 0.9)
					var flr := false
					if near_f and bufs[v * T + u] + float(int(nB[ni]) - 128) * a_floor + (b - 0.5) * 0.06 > other[v * T + u]:
						flr = true
						FL[y * PX + x] = 2
						out[o] = floor_[e]
						out[o + 1] = floor_[e + 1]
						out[o + 2] = floor_[e + 2]
					if near_s and not flr and not path and b < 0.6 and scree[v * T + u] + float(int(nB[ni + 1]) - 128) * a_scree > 0.5:
						out[o] = int(out[o] * 0.88)
						out[o + 1] = int(out[o + 1] * 0.88)
						out[o + 2] = int(out[o + 2] * 0.88)
	# 6. The rock over the ground: faces, tops, black; and the foot of each face set into the ground.
	var a_wob := float(amount["wob"][2]) / 127.0
	var a_reach := float(amount["reach"][2]) / 127.0
	var a_under := float(amount["under"][2]) / 127.0
	var top_g: PackedByteArray = tops[0]
	var top_c: PackedByteArray = tops[1]
	var top_t: PackedByteArray = tops[2]
	var gl := grey_l
	var fc := face
	var ft := foot
	var KK := kk
	var BY := bay
	for y in PX:
		var ry := y + PL
		var wy := oy + y
		for x in PX:
			var rx := x + PL
			var i := ry * RW + rx
			var wx := ox + x
			var bi := ((wy & 3) << 2) | (wx & 3)
			var b := BY[bi]
			var o := (y * PX + x) * 4
			if O[i] == 1:
				var f := int(FY0[i])
				if f < FOOT:
					if FL[y * PX + x] != 2 and b > float(f) / float(FOOT):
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
					# The nearest ore tile in the row of tiles this face hangs from: its piece, centred on it.
					var gj := (ftp - 1) / T + TPL - PL / T
					var gi := rx / T + TPL - PL / T
					if RK[gj * TW + gi] == 0:
						gj -= 1
					var best := 999
					var bk := 0
					var bgi := 0
					for dt in range(-1, 2):
						var k2 := KG[gj * TW + gi + dt]
						if k2 == LandMap.COPPER or k2 == LandMap.TIN:
							var off := rx - ((gi + dt - TPL + PL / T) * T + 20)
							if absi(off) < absi(best):
								best = off
								bk = k2
								bgi = gi + dt
					if absi(best) <= 62:
						var tile_x := x0 - TPL + bgi
						var p := (0 if bk == LandMap.COPPER else 2) + posmod(tile_x * 7 + 3, 2)
						var pc: PackedByteArray = ore_face[p]
						var q := row * 125 + 62 + best
						cr = int(pc[q * 4])
						cg = int(pc[q * 4 + 1])
						cb = int(pc[q * 4 + 2])
						if (ore_mask[p] as PackedByteArray)[q] > 127:
							lip_ore = 1 if bk == LandMap.COPPER else 2
							if glow != null:
								glow.append(Vector3i(x, y, 1 if bk == LandMap.COPPER else 0))
				var td := int(TDA[i])
				if td < LIP:
					var k := 0.55 + floorf(clampf(float(td) / float(LIP) + (b - 0.5) * 0.14, 0.0, 1.0) * 4.0) / 4.0 * 0.45
					var tp: PackedByteArray = top_g if lip_ore < 0 else (top_c if lip_ore == 1 else top_t)
					cr = int(float(cr) * k + float(tp[ti * 4]) * (1.0 - k))
					cg = int(float(cg) * k + float(tp[ti * 4 + 1]) * (1.0 - k))
					cb = int(float(cb) * k + float(tp[ti * 4 + 2]) * (1.0 - k))
				# A face standing on dug floor is fresh cut: no grass on it.
				var fy := ftp - PL
				if fy < PX and FL[fy * PX + x] == 2 and cr > cb + 40:
					var gr := int(float(cr + cg + cb) / 3.0 * 0.8)
					cr = gr
					cg = gr
					cb = gr
				out[o] = cr
				out[o + 1] = cg
				out[o + 2] = cb
				continue
			var d := int(D[i])
			out[o + 3] = TOP_A
			if d > RTOP:
				out[o] = BLACK[0]
				out[o + 1] = BLACK[1]
				out[o + 2] = BLACK[2]
				continue
			var tp := top_g
			if n_ore > 0:
				var thr := 0.40 + (b - 0.5) * 0.08 + (0.5 - float(gl[ti]) / 255.0) * 0.30
				var vc := FC[i]
				var vt := FT[i]
				var ftp := FOOTA[i]
				if ftp > 0:
					var ni := (((wy & 511) << 9) | (wx & 511)) * 3
					if UPA[i] <= ORE_UP + roundi(float(int(nC[ni + 1]) - 128) * a_reach):
						var wob := clampi(rx + roundi(float(int(nC[ni]) - 128) * a_wob), 0, RW - 1)
						var at := (ftp - 1) * RW + wob
						var und := float(int(nC[ni + 2]) - 128) * a_under
						vc = maxf(vc, FC[at] + und)
						vt = maxf(vt, FT[at] + und)
				if vc > thr:
					tp = top_c
				if vt > thr:
					tp = top_t
			var k := KK[d * 16 + bi]
			var cr := float(tp[ti * 4]) * k + float(BLACK[0]) * (1.0 - k)
			var cg := float(tp[ti * 4 + 1]) * k + float(BLACK[1]) * (1.0 - k)
			var cb := float(tp[ti * 4 + 2]) * k + float(BLACK[2]) * (1.0 - k)
			if d <= 2:
				cr = cr * 1.22 + 6.0
				cg = cg * 1.22 + 6.0
				cb = cb * 1.22 + 6.0
			out[o] = mini(int(cr), 255)
			out[o + 1] = mini(int(cg), 255)
			out[o + 2] = mini(int(cb), 255)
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
			var near_foot := int(FY0[ri]) < 30
			if k == LandMap.SCRUB:
				_put(out, O, FL, "gorse", h >> 9, px - ox, py - oy, ox, oy)
			elif k == LandMap.SCREE and h % 3 != 0:
				_put(out, O, FL, "rubble", h >> 9, px - ox, py - oy, ox, oy)
			elif k == LandMap.GRASS:
				if near_foot and h % 5 < 2:
					_put(out, O, FL, "rubble" if h % 7 == 0 else "tufts", h >> 9, px - ox, py - oy, ox, oy)
				elif h % 9 == 0:
					_put(out, O, FL, "tufts", h >> 9, px - ox, py - oy, ox, oy)
	# The heather you can gather, where it grows (land_map's plants): a heather bush each, gone once picked.
	for dj in range(-1, 2):
		for di in range(-1, 2):
			for pl in m.plants_in(cx + di, cy + dj):
				if not str(pl["n"]).begins_with("heath_") or m.is_picked(int(pl["x"]), int(pl["y"])):
					continue
				var fx := roundi(float(pl["x"]) * UP) - ox
				var fy := roundi(float(pl["y"]) * UP) - oy - 10
				_put(out, O, FL, "heather", _h(int(pl["x"]), int(pl["y"]), 3), fx, fy, ox, oy)
	# The flower beds' clumps (what you gather as flowers): the crisp flowers, their feet where the clumps stand.
	for ty in range(y0 - 1, y0 + CH + 1):
		for tx in range(x0 - 1, x0 + CH + 1):
			for cl in LandGrow.flower_clumps(m, tx, ty):
				var fx := int(cl[0])
				var fy := int(cl[1])
				if m.is_picked(fx, fy) or Snow.snowy_px(m, Vector2(fx, fy)):
					continue
				var n := int(str(cl[2]).trim_prefix("flower_"))
				_piece(out, ["flowers_a", "flowers_b", "flowers_c"][n % 3], roundi(float(fx) * UP) - ox, roundi(float(fy) * UP) - oy, false)
	# 8. Shadows of what stands on the land: an oval of the ground for the painted objects, the old shadow for the rest.
	for dj in range(-1, 2):
		for di in range(-1, 2):
			for t in m.things_in(cx + di, cy + dj):
				var name := str(t["n"])
				var fx := roundi(float(t["x"]) * UP) - ox
				var fy := roundi(float(t["y"]) * UP) - oy
				if piece_of.has(name):
					var pc: Dictionary = pieces[piece_of[name]]
					if bool(pc["ground_shadow"]):
						_oval(out, O, pc, fx, fy, bool(t.get("f", false)))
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
	return {"img": Image.create_from_data(PX, PX, false, Image.FORMAT_RGBA8, out), "floor": FL}


## A blob of dressing (painted into grass b) with its middle at (px, py) of the chunk, a dithered round edge, only on
## open ground that is neither path nor dug floor.
static func _put(out: PackedByteArray, O: PackedByteArray, FL: PackedByteArray, name: String, i: int, px: int, py: int, ox: int, oy: int) -> void:
	var r: Array = DRESS[name]
	var rx := int(r[0])
	var ry := int(r[1])
	var c: Array = BLOBS[posmod(i, 4)]
	var src: PackedByteArray = dress[name]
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
	for yy in hgt:
		var y := fy - sy + yy
		if y < 0 or y >= PX:
			continue
		for xx in w:
			var x := fx - sx + xx
			if x < 0 or x >= PX:
				continue
			var s := ((int(r[1]) + yy) * sw + int(r[0]) + (w - 1 - xx if flip else xx)) * 4
			if obj_data[s + 3] < 128:
				continue
			var o := (y * PX + x) * 4
			out[o] = obj_data[s]
			out[o + 1] = obj_data[s + 1]
			out[o + 2] = obj_data[s + 2]


## The soft oval of shadow under a painted object standing with its foot at (fx, fy) (the thread's obj_place.py: as wide
## as its lowest rows and 8 px more each side, 6.5 px tall, 5 px to the right), on open ground only.
static func _oval(out: PackedByteArray, O: PackedByteArray, pc: Dictionary, fx: int, fy: int, flip: bool) -> void:
	var low: Array = pc["low"]
	var sx := int(pc["stands_x"])
	var mid := float(int(low[0]) + int(low[1])) * 0.5 - float(sx)
	if flip:
		mid = -mid
	var cxp := float(fx) + mid + 5.0
	var cyp := float(fy) + 1.0
	var rx := float(int(low[1]) - int(low[0])) * 0.5 + 8.0
	var ry := 6.5
	for y in range(floori(cyp - ry), ceili(cyp + ry) + 1):
		if y < 0 or y >= PX:
			continue
		for x in range(floori(cxp - rx), ceili(cxp + rx) + 1):
			if x < 0 or x >= PX:
				continue
			if pow((float(x) - cxp) / rx, 2.0) + pow((float(y) - cyp) / ry, 2.0) >= 1.0:
				continue
			if O[(y + PL) * RW + x + PL] == 0:
				continue
			var o := (y * PX + x) * 4
			out[o] = int(out[o] * SHADOW_K)
			out[o + 1] = int(out[o + 1] * SHADOW_K)
			out[o + 2] = int(out[o + 2] * SHADOW_K)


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
