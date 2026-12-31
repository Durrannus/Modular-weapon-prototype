extends Node2D
## The snowy section round the Hound Den (version 62).
##
## Darren, 25 November 2026: "let's have a snowy section for the wolfs to spawn in and near. The snowy section is to be
## pretty much the same but with a snow effect to the screen and snow on things in the area with the wolf den."
## ("Wolfs" read as the Cliff Hounds: Claude's reading.)
##
## The land is the same land: nothing here changes a tile or what stands on it, so no world is laid out again. What
## changes is how it looks round the Den, and who lives there:
##   - Snow lies on the land within REACH tiles of the Den's middle, thinning out over EDGE tiles at its edge, in
##     patches, so the section never stops at a hard line. `depth()` says how far into the snow a point is; the painter
##     (land_painter.gd) paints the snow kit there (art/highlands/snow/, baked from the Art builder's hl3_snow.py by
##     tools/highlands_kit/bake.py --snow), and the view stands the snowy picture of every thing whose foot is in it.
##   - The Den's mouth stands against the rock at the north side of the Den, with the ground trodden to slush in front
##     of it and paw prints leading off (`stamp`, every time the world is opened, like the Scrapyard: no save holds it).
##   - Snow falls over the snow (this node): the Art builder's two layers, drawn over the land and under everything that
##     stands on it, so it can never hide a player, an enemy or a mark. It falls IN THE WORLD (version 142; Darren, 22
##     December: "the snow fall moves with character rather than character walking through it"): each flake has its place
##     on the land and drifts down over it, wherever the camera goes, and only where the snow lies.
##   - Every open place in the snow, and near it (HOUNDS_NEAR), is hound ground (foe_plan.gd).
##
## The numbers are first guesses (Claude's), and the lab has them.

const LandMap := preload("res://scripts/highlands/land_map.gd")
const Art := preload("res://scripts/art.gd")
const Painted := preload("res://scripts/highlands/painted_land.gd")

static var REACH := 60.0        # tiles from the middle of the Hound Den that lie under snow (70 before version 72: the land is about 15% smaller)
static var EDGE := 6.0          # how many tiles the snow takes to thin out to nothing at its edge
static var FALL := 1            # how thick the falling snow is: 1 as the Art builder drew it, 2 twice that, 0 none
static var HOUNDS_NEAR := 15.0  # every open place within this many tiles of the snow's edge is hound ground (foe_plan.gd; 20 before version 72)
const WOBBLE := 3.0             # how far the edge wanders in and out, in EDGEs (big, slow bends)
const PATCHES := 2.0            # and how patchy it is there, in EDGEs (patches about four tiles across) ...
const FRINGE := 0.8             # ... with ragged edges of their own (bumps a tile or two across)
const FADE := 1.0               # seconds for the falling snow to come and go
## The two layers of falling snow (the Art builder's README): art pixels a second down and sideways, and the sway.
const LAYERS := [["far", Vector2(4.0, 14.0), 2.0, 5.0], ["near", Vector2(8.0, 30.0), 3.0, 4.0]]
## The way trodden out of the Den's mouth, in tiles from the one it stands on (version 142). From its end it goes on to
## the nearest footpath, if one lies within TROD_FAR steps (version 143: it used to stop two or three tiles short).
const TROD: Array[Vector2i] = [Vector2i(0, 0), Vector2i(0, 1), Vector2i(0, 2), Vector2i(1, 2), Vector2i(1, 3)]
const TROD_FAR := 14
const UNIT := Art.PIXEL
const TILE := 16.0 * UNIT

var map: LandMap
var rig                          # the camera rig: where the view is
var shown := 0.0                 # how much the falling snow shows now (0 to 1)
var clock := 0.0
var _tex := {}                   # "far" / "near" -> Texture2D
var _runs: Array = []            # version 129: where the flakes fall in the view, as runs of tiles (Rect2, in art pixels of the world)
var _runs_at := Vector2i(-99999, -99999)
var _runs_age := 0.0


## The middle of the snow, in tiles (INF if there is none: the lab turned it off, or a land made without the Den).
static func centre(m: LandMap) -> Vector2:
	if REACH <= 0.0 or m == null or not m.sites.has("den"):
		return Vector2.INF
	return m.sites["den"]["at"]


## How far into the snow a point of the land is, in EDGEs: above 0 is snow. x and y are in tiles (a pixel is 1/16).
static func depth(m: LandMap, x: float, y: float) -> float:
	var c := centre(m)
	if c == Vector2.INF:
		return -100.0
	var d := Vector2(x, y).distance_to(c)
	var s := (REACH - d) / maxf(EDGE, 0.5)
	if absf(s) > (WOBBLE + PATCHES + FRINGE) * 0.5 + 1.0:
		return s
	var salt := int(m.seed_value & 0xffff)
	return s + WOBBLE * (_noise(x, y, 24.0, salt + 11) - 0.5) + PATCHES * (_noise(x, y, 4.0, salt + 23) - 0.5) \
			+ FRINGE * (_noise(x, y, 1.5, salt + 37) - 0.5)


## Is this point (art pixels on the map) under snow?
static func snowy_px(m: LandMap, at: Vector2) -> bool:
	return depth(m, at.x / 16.0, at.y / 16.0) > 0.0


## How much of chunk (cx, cy) is under snow: 0 none of it, 2 all of it, 1 some.
static func chunk(m: LandMap, cx: int, cy: int) -> int:
	var c := centre(m)
	if c == Vector2.INF:
		return 0
	var r := Rect2(cx * LandMap.CHUNK, cy * LandMap.CHUNK, LandMap.CHUNK, LandMap.CHUNK)
	var near := Vector2(clampf(c.x, r.position.x, r.end.x), clampf(c.y, r.position.y, r.end.y)).distance_to(c)
	var far := 0.0
	for corner in [r.position, Vector2(r.end.x, r.position.y), Vector2(r.position.x, r.end.y), r.end]:
		far = maxf(far, (corner as Vector2).distance_to(c))
	var spread := (WOBBLE + PATCHES + FRINGE) * 0.5 + 0.1      # (and the painter's pixel jitter)
	if (REACH - far) / maxf(EDGE, 0.5) - spread > 0.0:
		return 2
	if (REACH - near) / maxf(EDGE, 0.5) + spread < 0.0:
		return 0
	return 1


## Smooth noise from 0 to 1, `period` tiles from one bump to the next, at any point (not only whole tiles).
static func _noise(x: float, y: float, period: float, salt: int) -> float:
	var fx := x / period
	var fy := y / period
	var ix := floori(fx)
	var iy := floori(fy)
	var tx := fx - ix
	var ty := fy - iy
	tx = tx * tx * (3.0 - 2.0 * tx)
	ty = ty * ty * (3.0 - 2.0 * ty)
	var a := _h(ix, iy, salt)
	var b := _h(ix + 1, iy, salt)
	var c := _h(ix, iy + 1, salt)
	var d := _h(ix + 1, iy + 1, salt)
	return lerpf(lerpf(a, b, tx), lerpf(c, d, tx), ty)


static func _h(x: int, y: int, s: int) -> float:
	var n := (x * 73856093) ^ (y * 19349663) ^ (s * 83492791)
	n = (n ^ (n >> 15)) * 2246822519
	n = (n ^ (n >> 13)) * 3266489917
	return float(((n ^ (n >> 16)) & 0x7fffffff) & 0xffff) / 65535.0


## The Den's mouth, the trodden ground in front of it and the paw prints, put on the land every time it is opened
## (they are the land's, not changes: no save holds them). The mouth stands against the rock at the north side of the
## Den, its whole width against rock, on open grass clear of anything else and of the chests (`keep_clear`: tiles).
## Returns where its feet are (art pixels), or Vector2.INF if there was no room for it (then the snow still lies).
static func stamp(m: LandMap, keep_clear: Array = []) -> Vector2:
	if centre(m) == Vector2.INF or not m.sites.has("den"):
		return Vector2.INF
	var site: Dictionary = m.sites["den"]
	var p: Dictionary = m.pockets[int(site["pocket"])] if site.has("pocket") and int(site["pocket"]) < m.pockets.size() else {}
	var at: Vector2 = site["at"]
	var rx := float(p.get("rx", 8.0))
	var ry := float(p.get("ry", 6.0))
	var want := Vector2(at.x, at.y - ry)            # the middle of the Den's north side
	var best := LandMap.NOWHERE
	var best_d := 1e9
	for ty in range(floori(at.y - ry - 6.0), floori(at.y + 2.0)):
		for tx in range(floori(at.x - rx - 2.0), floori(at.x + rx + 3.0)):
			var d := Vector2(tx + 0.5, ty + 0.5).distance_to(want)
			var backed := Painted.ON and _den_backed(m, tx, ty)
			if Painted.ON and not backed:
				d += 100.0           # (only where nowhere in the Den has whole rock behind it)
			if d >= best_d or not _den_fits(m, tx, ty, keep_clear, backed):
				continue
			best = Vector2i(tx, ty)
			best_d = d
	var tunnels: bool = site.has("den_mouth")         # (den_plan.gd cut the Den's tunnels: their mouth is den.gd's, and can be walked into)
	if tunnels:
		best = site["den_mouth"]
	if best == LandMap.NOWHERE:
		return Vector2.INF
	var foot := Vector2(best.x * 16 + 8, best.y * 16 + (2 if Painted.ON else 12))      # (the painted mouth is set into the rock's foot, not out on the snow: version 142)
	if not tunnels:
		m.stamp_thing({"n": "den", "x": floori(foot.x), "y": floori(foot.y), "f": false})
	# The trodden ground in front of the mouth, and three lines of paw prints leading off from it (the Art builder's
	# own preview lays them like this).
	m.stamp_decal({"n": "trample", "x": floori(foot.x) - 5, "y": floori(foot.y) + 7})
	m.stamp_decal({"n": "tracks_e", "x": floori(foot.x) + 26, "y": floori(foot.y) + 12})
	m.stamp_decal({"n": "tracks_se", "x": floori(foot.x) + 16, "y": floori(foot.y) + 18})
	m.stamp_decal({"n": "tracks_ne", "x": floori(foot.x) - 76, "y": floori(foot.y) + 4})
	# The painted look has no such prints: there the way out of the mouth is trodden to slush instead (version 142; the
	# painter reads it, the land itself is the same land).
	var way := {}
	var last := best
	for step in TROD:
		var t: Vector2i = best + step
		if _in_the_way(m, t) == INF:
			break                        # (nobody trod through a boulder)
		if m.kind(t.x, t.y) in TREAD:
			way[t] = true
			last = t
		if _by_a_path(m, t):
			break                        # (joined already)
	for t in _to_the_path(m, last):
		way[t] = true
	m.trodden = way
	site["den_foot"] = foot
	return foot


## The ground feet tread to slush: everything open that is not a path or a floor already.
const TREAD := [LandMap.GRASS, LandMap.SCREE, LandMap.SCRUB, LandMap.HEATH]


## The tiles from `from` to the footpath nearest by foot, the path's own not among them ([] if none is within TROD_FAR
## steps). The way bends a little, as feet do, and goes round whatever stands in it.
static func _to_the_path(m: LandMap, from: Vector2i) -> Array:
	var salt := int(m.seed_value & 0xffff) + 53
	var cost := {from: 0.0}
	var came := {}
	var steps := {from: 0}
	var open: Array[Vector2i] = [from]
	while not open.is_empty():
		var k := 0
		for i in range(1, open.size()):
			if float(cost[open[i]]) < float(cost[open[k]]):
				k = i
		var t := open[k]
		open.remove_at(k)
		if _by_a_path(m, t):
			var out: Array = []
			while came.has(t):
				out.push_front(t)
				t = came[t]
			return out
		if int(steps[t]) >= TROD_FAR:
			continue
		for d: Vector2i in [Vector2i.DOWN, Vector2i.RIGHT, Vector2i.LEFT, Vector2i.UP]:
			var n := t + d
			if not (m.kind(n.x, n.y) in TREAD):
				continue
			var c := float(cost[t]) + 1.0 + 0.7 * _h(n.x, n.y, salt) + _in_the_way(m, n)
			if c < float(cost.get(n, INF)):
				if not cost.has(n):
					open.append(n)
				cost[n] = c
				came[n] = t
				steps[n] = int(steps[t]) + 1
	return []


static func _by_a_path(m: LandMap, t: Vector2i) -> bool:
	return [Vector2i.DOWN, Vector2i.RIGHT, Vector2i.LEFT, Vector2i.UP].any(func(d): return m.kind(t.x + d.x, t.y + d.y) == LandMap.PATH)


## How much stands in the way of feet on this tile: INF a boulder, some for anything else that stands or grows there.
static func _in_the_way(m: LandMap, t: Vector2i) -> float:
	var middle := Vector2(t.x * 16 + 8, t.y * 16 + 8)
	var cx := floori(float(t.x) / LandMap.CHUNK)
	var cy := floori(float(t.y) / LandMap.CHUNK)
	var out := 0.0
	for dj in range(-1, 2):
		for di in range(-1, 2):
			for o in m.things_in(cx + di, cy + dj):
				var off := Vector2(float(o["x"]), float(o["y"])).distance_to(middle)
				if str(o["n"]).begins_with("boulder") and off < 22.0:
					return INF
				if off < 14.0:
					out = 4.0
			for o in m.plants_in(cx + di, cy + dj):
				if Vector2(float(o["x"]), float(o["y"])).distance_to(middle) < 10.0:
					out = maxf(out, 1.5)
	return out


## Is there whole rock right behind a mouth standing here, as wide as it is and two tiles deep? (Version 142: the painted
## mouth is set into the rock's face, so at a step in the rock half of it would stand out on the snow.)
static func _den_backed(m: LandMap, tx: int, ty: int) -> bool:
	for dx in range(-1, 2):
		if not LandMap.rocky(m.kind(tx + dx, ty - 1)) or not LandMap.rocky(m.kind(tx + dx, ty - 2)):
			return false
	return true


## The mouth stands on grass or the stones at the rock's foot, three tiles wide, with rock or those stones all along
## the row above it and rock behind that (against the hillside); open ground in front of it for the trodden snow; no
## footpath under it or beside it (it must never block a way); nothing standing near it and no chest within three tiles.
## Where whole rock stands behind it (`backed`), the painted mouth, which is narrower than the old one and has no prints
## painted round it, may come a tile nearer to a footpath and to a boulder or some bones.
static func _den_fits(m: LandMap, tx: int, ty: int, keep_clear: Array, backed := false) -> bool:
	var behind := 0
	for dx in range(-1, 2):
		var k := m.kind(tx + dx, ty)
		if k != LandMap.GRASS and k != LandMap.SCREE:
			return false
		var up := m.kind(tx + dx, ty - 1)
		if not (LandMap.rocky(up) or up == LandMap.SCREE):
			return false
		if LandMap.rocky(m.kind(tx + dx, ty - 2)):
			behind += 1
		for dy in range(1, 3):
			if not m.walkable(tx + dx, ty + dy):
				return false
	if behind < 2:
		return false
	var side := 2 if backed else 3
	for dy in range(-1, 3):
		for dx in range(-side, side + 1):
			if m.kind(tx + dx, ty + dy) == LandMap.PATH:
				return false
	var foot := Vector2(tx * 16 + 8, ty * 16 + 12)
	var clear := Vector2(34, 28) if backed else Vector2(44, 36)
	var cx := floori(foot.x / (LandMap.CHUNK * 16))
	var cy := floori(foot.y / (LandMap.CHUNK * 16))
	for dj in range(-1, 2):
		for di in range(-1, 2):
			for t in m.things_in(cx + di, cy + dj) + m.plants_in(cx + di, cy + dj):
				var tf := Vector2(float(t["x"]), float(t["y"]))
				if absf(tf.x - foot.x) < clear.x and absf(tf.y - foot.y) < clear.y:
					return false
	for k in keep_clear:
		if (k as Vector2i).distance_to(Vector2i(tx, ty)) < 3.5:
			return false
	return true


# --- The falling snow ---------------------------------------------------------------------------------------------

func _ready() -> void:
	z_index = -9                 # over the land (-10), under everything that stands on it, every mark and the HUD
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	for layer in LAYERS:
		var tex: Texture2D = Art.texture("highlands/snow/snow_%s.png" % layer[0])
		if tex != null:
			_tex[layer[0]] = tex


## Could any of the snow be in view now?
func wanted() -> bool:
	if FALL <= 0 or rig == null or map == null or centre(map) == Vector2.INF:
		return false
	var view: Rect2 = rig.view_rect()
	return (view.get_center() / TILE).distance_to(centre(map)) < REACH + EDGE * 4.0 + view.size.length() * 0.5 / TILE


func _process(delta: float) -> void:
	clock += delta
	_runs_age += delta
	shown = move_toward(shown, 1.0 if wanted() else 0.0, delta / FADE)
	visible = shown > 0.0
	if visible:
		queue_redraw()


func _draw() -> void:
	if rig == null or shown <= 0.0:
		return
	var view: Rect2 = rig.view_rect()
	# On the land's own art pixels: a flake's place is where it is over the land, and only its own drift moves it.
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(UNIT, UNIT))
	var runs := _sky(view)
	for k in clampi(FALL, 0, 2):
		for layer in LAYERS:
			var tex: Texture2D = _tex.get(layer[0])
			if tex == null:
				continue
			var off := drift(layer, k)
			for r: Rect2 in runs:
				draw_texture_rect_region(tex, r, Rect2((r.position - off).posmodv(tex.get_size()), r.size), Color(1, 1, 1, shown))


## How far a layer's flakes have come by now, in the land's art pixels. The clock alone moves them, never the view: what
## `_draw` takes from the sheet at a place is that place less this, so whoever walks, walks through them (version 142;
## Darren: "the snow fall moves with character rather than character walking through it").
func drift(layer: Array, k: int) -> Vector2:
	var v: Vector2 = layer[1]
	var off := Vector2(clock * v.x + float(layer[2]) * sin(clock * TAU / float(layer[3]) + k * 2.0), clock * v.y).floor()
	return off + Vector2(53, 71) * k            # (thick: the same flakes again, half a sheet over)


## Where the snow falls in this view (version 129): only over open sky and the rock's edge beside it, a tile at a
## time. Over the black of the rock's top flakes read as stars (the Overseer's note on version 129's pictures).
## A tile shows them if it or one of its eight neighbours is open ground (not rock, not dug floor), and only where
## the snow lies (version 142). Worked out again when the view moves a tile or every half second (digging changes it).
func _sky(view: Rect2) -> Array:
	var t0 := Vector2i((view.position / TILE).floor())
	if t0 == _runs_at and _runs_age < 0.5 and not _runs.is_empty():
		return _runs
	_runs_at = t0
	_runs_age = 0.0
	_runs.clear()
	var t1 := Vector2i(((view.position + view.size) / TILE).floor()) + Vector2i(1, 1)     # (a tile spare: the view moves inside its first tile)
	var w := t1.x - t0.x + 3
	var h := t1.y - t0.y + 3
	var sky := PackedByteArray()
	sky.resize(w * h)
	for j in h:
		for i in w:
			var k := map.kind(t0.x - 1 + i, t0.y - 1 + j)
			sky[j * w + i] = 0 if LandMap.rocky(k) or k == LandMap.FLOOR or not _snows(t0.x - 1 + i, t0.y - 1 + j) else 1
	var px := TILE / UNIT
	for j in range(1, h - 1):
		var start := -1
		for i in range(1, w):
			var on := false
			if i < w - 1:
				for b in range(-1, 2):
					var r := (j + b) * w + i
					on = on or sky[r - 1] == 1 or sky[r] == 1 or sky[r + 1] == 1
			if on and start < 0:
				start = i
			elif not on and start >= 0:
				var at := Vector2(t0.x - 1 + start, t0.y - 1 + j) * TILE / UNIT
				_runs.append(Rect2(at, Vector2((i - start) * px, px)))
				start = -1
	return _runs


## Does snow lie on this tile? (Asked over and over for the tiles in view, so each answer is kept.)
var _lies := {}
var _lies_for := Vector2.ZERO

func _snows(tx: int, ty: int) -> bool:
	if _lies_for != Vector2(REACH, EDGE):       # (the lab changed where the snow lies)
		_lies_for = Vector2(REACH, EDGE)
		_lies.clear()
	var t := Vector2i(tx, ty)
	if not _lies.has(t):
		if _lies.size() > 20000:
			_lies.clear()
		_lies[t] = depth(map, tx + 0.5, ty + 0.5) > 0.0
	return _lies[t]
