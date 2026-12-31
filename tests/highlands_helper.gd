extends SceneTree
## THE LAND HELPER (version 142): the slow half of painting the land, in C (tools/land_helper/land.c, built into
## native/), beside the same sums in GDScript (painted_land.gd `_land`, `_put`, land_painter.gd `_light`). Darren, 22
## December: "when i walk around was still waiting on things loading". The two must give THE SAME PICTURE TO THE BYTE:
## a game without the helper beside it paints with the script, and nobody may be able to tell but by the wait.
## Prints PASS / FAIL lines.
##
##   godot --headless --path . --fixed-fps 60 -s tests/highlands_helper.gd
##   ... -- wide            every third chunk of two worlds, and every chunk a lamp lights (about 25 minutes: tests/run.sh wide)
##
## If "the helper is built from this land.c" fails, build it again (tools/land_helper/build.sh). If a chunk differs,
## somebody changed the painter's sums in one place only: change both.

const WorldGen := preload("res://scripts/highlands/world_gen.gd")
const WholeLand := preload("res://scripts/highlands/whole_land.gd")
const LandMap := preload("res://scripts/highlands/land_map.gd")
const Painter := preload("res://scripts/highlands/land_painter.gd")
const Painted := preload("res://scripts/highlands/painted_land.gd")
const Helper := preload("res://scripts/highlands/land_helper.gd")
const Pieces := preload("res://scripts/highlands/build_pieces.gd")
const Snow := preload("res://scripts/highlands/snow.gd")
const Granite := preload("res://scripts/highlands/granite.gd")
const VersionLabel := preload("res://scripts/ui/version_label.gd")
const CH := LandMap.CHUNK

var fails := 0
var checks := 0
var took := {true: 0, false: 0}
var painted := 0


func _init() -> void:
	_run()


func _check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		fails += 1
		print("FAIL  " + what)


func _run() -> void:
	await physics_frame
	Painter.load_kit()
	var on_this := OS.get_name() in ["Linux", "Windows"] and Engine.get_architecture_name() == "x86_64"
	_check(Helper.ready or not on_this, "the land helper is found, is this version's, and has the painter's kit")
	_files()
	if Helper.ready:
		if "wide" in OS.get_cmdline_user_args():
			_wide()
		else:
			_same()
		if painted > 0:
			print("      %d chunks painted both ways: %.0f ms each with the helper, %.0f ms with the script" % [painted, took[true] / 1000.0 / painted, took[false] / 1000.0 / painted])
			_check(took[true] * 4 < took[false], "the helper paints the land at least four times as fast")
	_without()
	_ore()
	print("%s  the land helper: %d checks, %d failed" % ["PASS" if fails == 0 else "FAIL", checks, fails])
	quit(1 if fails > 0 else 0)


## The helper's files, and that they are built from the land.c in this repo.
func _files() -> void:
	var c := FileAccess.get_file_as_bytes("res://tools/land_helper/land.c")
	if not c.is_empty():                        # (the tools are not in a packed copy)
		var h := HashingContext.new()
		h.start(HashingContext.HASH_SHA256)
		h.update(c)
		_check(h.finish().hex_encode().substr(0, 12).hex_to_int() == Helper.ID, "the helper is built from this land.c (tools/land_helper/build.sh writes its fingerprint into land_helper.gd)")
	for f in ["aldervast_land.dll", "aldervast_land.so"]:
		if not OS.has_feature("template"):
			_check(FileAccess.file_exists("res://native/" + f), "native/%s is there" % f)


## One chunk painted both ways, light and all: the same bytes?
func _pair(m: LandMap, c: Vector2i) -> bool:
	var got := {}
	for on in [true, false]:
		Helper.ON = on
		var glow: Array = []
		var t := Time.get_ticks_usec()
		var whole := Painter.paint(m, c.x, c.y)
		took[on] += Time.get_ticks_usec() - t
		var bare := Painted.paint(m, c.x, c.y, Painter.art, Painter.sheets, glow)
		got[on] = [whole.get_data(), (bare["img"] as Image).get_data(), bare["floor"], bare.get("snow"), glow]
	Helper.ON = true
	painted += 1
	for i in 5:
		if got[true][i] != got[false][i]:
			print("      chunk %s differs in its %s" % [str(c), ["lit picture", "picture", "floor", "snow", "ore's shine"][i]])
			return false
	return true


func _chunk_at(tile: Vector2) -> Vector2i:
	return Vector2i((tile / CH).floor())


## The first chunk that `has` says is one, outward from `from`.
func _find(m: LandMap, from: Vector2i, has: Callable) -> Vector2i:
	for r in range(0, 40):
		for j in range(-r, r + 1):
			for i in range(-r, r + 1):
				if maxi(absi(i), absi(j)) != r:
					continue
				var c := from + Vector2i(i, j)
				if Rect2i(m.region.position / CH, m.region.size / CH).grow(1).has_point(c) and has.call(m, c):
					return c
	return LandMap.NOWHERE


func _has_kind(kind: int, least: int) -> Callable:
	return func(m: LandMap, c: Vector2i) -> bool:
		var n := 0
		var open := false
		for j in CH:
			for i in CH:
				var k := m.kind(c.x * CH + i, c.y * CH + j)
				n += 1 if k == kind else 0
				open = open or not LandMap.rocky(k)
		return n >= least and open


## A chunk of every sort: open moor, a footpath, scree, the pond, both ores, the yard, dug floor by a lamp, the snow,
## its ragged edge, and the Hound Den's mouth with the way trodden out of it.
func _same() -> void:
	var m: LandMap = WholeLand.make(424242)["map"]
	var foot := Snow.stamp(m, [])
	_check(foot != Vector2.INF and not m.trodden.is_empty(), "the Hound Den has its mouth and the way trodden out of it")
	var mid := _chunk_at(m.spawn)
	var den := _chunk_at(m.sites["den"]["at"])
	var sorts := {
		"where you start": mid,
		"a footpath": _find(m, mid + Vector2i(2, 2), _has_kind(LandMap.PATH, 10)),
		"scree": _find(m, mid, _has_kind(LandMap.SCREE, 20)),
		"water": _find(m, mid, _has_kind(LandMap.WATER, 4)),
		"tin": _find(m, mid, _has_kind(LandMap.TIN, 6)),
		"copper": _find(m, mid, _has_kind(LandMap.COPPER, 6)),
		"dug floor": _find(m, mid, _has_kind(LandMap.FLOOR, 20)),
		"a lamp's light": _find(m, mid, func(mm, c): return not mm.lamps_in(c.x, c.y).is_empty()),
		"the snow": den,
		"the Den's mouth": _chunk_at(foot / 16.0),
		"the snow's edge": _find(m, den, func(mm, c): return Snow.chunk(mm, c.x, c.y) == 1 and _has_kind(LandMap.GRASS, 90).call(mm, c)),
		"tin in the snow": _find(m, den, _has_kind(LandMap.TIN, 4)),
	}
	for what in sorts:
		var c: Vector2i = sorts[what]
		_check(c != LandMap.NOWHERE, "there is a chunk with %s" % what)
		if c != LandMap.NOWHERE:
			_check(_pair(m, c), "%s (chunk %s) is painted the same by the helper and by the script, to the byte" % [what, str(c)])
	# (Only the first form of the land has a yard of its own kind of tile.)
	var old: LandMap = WorldGen.make(424242, WorldGen.FIRST)
	var yard := _find(old, _chunk_at(old.spawn), _has_kind(LandMap.YARD, 20))
	_check(yard != LandMap.NOWHERE and _pair(old, yard), "the Scrapyard's trodden yard (chunk %s)" % str(yard))
	# Dug since: a tile broken in the middle of rock, and one beside water, in the copy a painter is given.
	var f = m.frozen()
	var c2: Vector2i = sorts["tin"]
	for j in range(4, 9):
		f.dig(c2.x * CH + 7, c2.y * CH + j)
	_check(_pair(f, c2), "and with a tunnel dug through it")
	# Granite (granite.gd), laid over the grey rock after everything else.
	Granite.lay(f, [])
	var c3 := _find(f, mid, func(mm: LandMap, c: Vector2i) -> bool:
		var n := 0
		for i in CH * CH:
			n += 1 if mm.is_granite(c.x * CH + i % CH, c.y * CH + i / CH) else 0
		return n >= 12)
	_check(c3 != LandMap.NOWHERE and _pair(f, c3), "and granite (chunk %s)" % str(c3))
	f.granite = {}
	# Base building (build_paint.gd): a tunnel dug near where you start, its walls covered, its floor laid, a wall across it.
	var solid := func(mm: LandMap, c: Vector2i) -> bool:
		for j in range(2, 12):
			for i in range(5, 10):
				if not mm.is_rock(c.x * CH + i, c.y * CH + j):
					return false
		return true
	var c4 := _find(m, mid, solid)
	var clad := {}
	var laid := {}
	for j in range(4, 9):
		f.dig(c4.x * CH + 7, c4.y * CH + j)
	for j in range(3, 10):
		for i in [6, 7, 8]:
			var t := Vector2i(c4.x * CH + i, c4.y * CH + j)
			if f.is_rock(t.x, t.y):
				clad[LandMap.key(t.x, t.y)] = Pieces.WOOD if j < 7 else Pieces.STONE
			else:
				laid[LandMap.key(t.x, t.y)] = Pieces.STONE if j < 7 else Pieces.WOOD
	f.clad = clad
	f.laid = laid
	f.walled = {LandMap.key(c4.x * CH + 7, c4.y * CH + 6): Pieces.WOOD}
	_check(clad.size() >= 10 and laid.size() >= 5, "(a dug room with walls on its rock, floors and a wall in it: %d and %d)" % [clad.size(), laid.size()])
	for d in [Vector2i.ZERO, Vector2i(0, -1), Vector2i(-1, 0)]:
		_check(_pair(f, c4 + d), "and with that tunnel built out, by its chunk %s" % str(d))


func _wide() -> void:
	for sd in [424242, 777]:
		var m: LandMap = WholeLand.make(sd)["map"]
		Snow.stamp(m, [])
		Granite.lay(m, [])
		var bad := 0
		var n := 0
		for cy in range(2, LandMap.SIZE / CH - 2):
			for cx in range(2, LandMap.SIZE / CH - 2):
				var c := Vector2i(cx, cy)
				var lit := false
				for j in range(-1, 2):
					for i in range(-1, 2):
						lit = lit or not m.lamps_in(cx + i, cy + j).is_empty()
				if not lit and (cx % 3 != 0 or cy % 3 != 0):
					continue
				var open := false
				for k in CH * CH:
					open = open or not LandMap.rocky(m.kind(cx * CH + k % CH, cy * CH + k / CH))
				if not open:
					continue
				n += 1
				bad += 0 if _pair(m, c) else 1
		_check(bad == 0, "world %d: %d chunks painted the same both ways (%d differ)" % [sd, n, bad])


## With no helper beside the game the land is still painted, only slower, and the corner of the screen says so.
func _without() -> void:
	var was := [Helper.ready, Helper.missing]
	Helper.ready = false
	var m: LandMap = WholeLand.make(77)["map"]
	var c := _chunk_at(m.spawn)
	var img := Painter.paint(m, c.x, c.y)
	_check(img.get_width() == Painted.PX and img.has_meta("painted"), "without the helper the script paints the land")
	var corner = VersionLabel.new()
	Helper.missing = true
	_check(corner.helper_words() != "", "and the corner of the screen says what is missing (%s)" % corner.helper_words())
	Helper.missing = false
	_check(corner.helper_words() == "", "with it, it says nothing")
	corner.free()
	Helper.ready = was[0]
	Helper.missing = was[1]


## Darren, 22 December: "i want the ore too lock different from rock, so make it compoletely the ore colour": every
## pixel of an ore block's face is the ore's stone, not grey rock with ore in it.
func _ore() -> void:
	var m: LandMap = WholeLand.make(424242)["map"]
	for row in [["tin", LandMap.TIN], ["copper", LandMap.COPPER]]:
		var seen := 0
		var greys := 0.0
		var all := 0.0
		for i in m.kinds.size():
			if m.kinds[i] != row[1]:
				continue
			var t := LandMap.tile(i)
			if m.kind(t.x, t.y + 1) != LandMap.GRASS or m.kind(t.x - 1, t.y) != row[1] or m.kind(t.x + 1, t.y) != row[1] or m.kind(t.x - 1, t.y + 1) != LandMap.GRASS or m.kind(t.x + 1, t.y + 1) != LandMap.GRASS or posmod(t.y, CH) < 2 or Snow.depth(m, t.x, t.y) > -1.0:
				continue
			var c := Vector2i(t.x >> 4, t.y >> 4)
			var img: Image = Painted.paint(m, c.x, c.y, Painter.art, Painter.sheets)["img"]
			for y in range(8, 32):
				for x in Painted.T:
					var px := img.get_pixel(posmod(t.x, CH) * Painted.T + x, posmod(t.y, CH) * Painted.T + y)
					all += 1.0
					if _grey(px):
						greys += 1.0
			seen += 1
			if seen >= 6:
				break
		_check(seen > 0, "there are %s walls to look at (%d)" % [row[0], seen])
		_check(greys / maxf(all, 1.0) < 0.15, "a %s block's wall is %s all over, not grey rock with some in it (%.0f%% of it grey)" % [row[0], row[0], 100.0 * greys / maxf(all, 1.0)])


## The rock's own grey: blue-green to neutral, no warmth in it.
func _grey(px: Color) -> bool:
	return px.r <= px.b + 0.02
