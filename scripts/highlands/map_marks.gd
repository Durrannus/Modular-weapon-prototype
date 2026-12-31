extends RefCounted
## THE SMALL MARKS ON THE WHOLE MAP (version 172): the small sites, the waterfalls, the tarns, the goblins'
## camps, the accessory stashes already opened, the keepers' beacons and the grottos dug into, each once somebody has seen the ground it stands on. Darren, 29
## December 2026, of the map: "still seems quite empty like theres alot of space just with nothing really"; and of this
## pick: "Do your picks etc". They are not on the small map (Claude's choice).
##
## `charts.gd` owns one and asks `pins` for what to draw; the places' own icons never move for a small mark, which goes
## aside for them, or is left out where there is no room. `tick` runs on the game's own clock: a camp whose whole band
## has fallen is crossed out from then on (`cleared`, in the world's save as "camps"), though goblins live there again later.
##
## Every picture here is a STAND-IN drawn from the letters below; every number and word is Claude's.

const LandMap := preload("res://scripts/highlands/land_map.gd")
const Art := preload("res://scripts/art.gd")
const CracksPlan := preload("res://scripts/highlands/cracks_plan.gd")

const INK := Color("#e8e4bc")
const DIM := Color("#8ba688")
const EDGE := Color("#2a2030")
const RED := Color("#a8483a")
const BLUE := Color("#5f7fb4")
const SIDE := 9                      # a mark's picture, its dark edge with it, in dots
const WHOSE := ["memory", "smeller", "rival"]
const FROM_WHOSE := 13.0             # dots between one of those and another mark, and how far it may be moved
const WHOSE_ASIDE := 26.0
const UNDYED := Color("#b4a88c")
const REACH := 4.0                   # how near the cursor must be
const FROM_ICON := 12.5              # dots between a small mark's middle and a place's icon's ...
const FROM_MARK := 9.0               # ... a waystone's or another small mark's
const ASIDE := 10.0                  # how far one may be moved from where it is
const CAMP_APART := 26.0            # goblins' camps nearer than this to one another (tiles) are one camp on the map
const GLINT := 2.2                   # seconds the glint on the market's mark takes to come and go
const TARN_LEAST := 5                # tiles of still water that make a tarn
const BESIDE_YARD := Vector2(11, 5)  # where the market's lantern hangs, from the middle of the Scrapyard's icon (dots)
const TEXTS := {
	"bothy": "Bothy", "shelter": "Woodcutter's shelter", "cart": "Broken cart", "hide": "Hunter's hide", "fall": "Waterfall",
	"tarn": "Tarn", "camp": "Goblin camp", "cleared": "Goblin camp (cleared)", "stash": "Stash (opened)",
	"market": "Goblin market", "market_new": "Goblin market", "red": "Red goblins", "blue": "Blue goblins",
	"red_wary": "Red goblins (wary of you)", "blue_wary": "Blue goblins (wary of you)", "red_friendly": "Red goblins (friends)", "blue_friendly": "Blue goblins (friends)",
	"red_king": "Red goblins: the big brute", "blue_king": "Blue goblins: the old shaman",
	"beacon": "Keepers' beacon (unlit)", "burning": "Keepers' beacon (burning)", "grotto": "Grotto",
}
## `#` the pale ink, `+` the dimmer, `x` red, `b` blue.
const LETTERS := {
	"bothy": ["...#...", "..###..", ".#####.", "#######", ".#+++#.", ".#+.+#.", ".#+.+#."],
	"shelter": [".....#.", "....##.", "...#+#.", "..#++#.", ".#+++#.", "#++++#.", "......."],
	"cart": ["..###..", ".#.#.#.", "#..#..#", "#######", "#..#..#", ".#.#.#.", "..###.."],
	"hide": ["#######", "#.....#", "#.+.+.#", "#..+..#", "#.+.+.#", "#.....#", "#.....#"],
	"fall": ["...#...", "...#...", "..###..", ".#####.", ".###+#.", ".##+##.", "..###.."],
	"tarn": [".......", ".##..##", "#..##..", ".......", ".##..##", "#..##..", "......."],
	"camp": ["...#...", "...#...", "..###..", "..#+#..", ".##+##.", ".#+.+#.", "##+.+##"],
	"cleared": ["x..#..x", ".x.#.x.", "..x+x..", "..+x+..", ".+x.x+.", ".x+.+x.", "x+...+x"],
	# (Since the goblins split, goblin_split.gd: a rag in the gang's colour, a king's with his mark over it; with a small lamp beside it
	# where they are friends; and the market's lantern beside the Scrapyard. How the wary ones feel is told by how they stand, and by Pip.)
	"red": ["#......", "#xxxxxx", "#xxxxx.", "#xxxxxx", "#......", "#......", "#......"],
	"blue": ["#......", "#bbbbbb", "#bbbbb.", "#bbbbbb", "#......", "#......", "#......"],
	"red_wary": ["#......", "#xxxxxx", "#xxxxx.", "#xxxxxx", "#......", "#......", "#......"],
	"blue_wary": ["#......", "#bbbbbb", "#bbbbb.", "#bbbbbb", "#......", "#......", "#......"],
	"red_friendly": ["#......", "#xxxxxx", "#xxxxx.", "#xxxxxx", "#...#..", "#..###.", "#..###."],
	"blue_friendly": ["#......", "#bbbbbb", "#bbbbb.", "#bbbbbb", "#...#..", "#..###.", "#..###."],
	"red_king": ["#..#.#.", "#..###.", "#xxxxxx", "#xxxxxx", "#xxxxx.", "#xxxxxx", "#......"],
	"blue_king": ["#..#.#.", "#..###.", "#bbbbbb", "#bbbbbb", "#bbbbb.", "#bbbbbb", "#......"],
	"market": ["...#...", "..#.#..", ".#####.", ".#+++#.", ".#+#+#.", ".#+++#.", ".#####."],
	"market_new": ["...#...", "..#.#..", ".#####.", ".#+++#.", ".#+#+#.", ".#+++#.", ".#####."],      # (and a glint: `draw`)
	"beacon": ["#.#.#.#", ".#####.", "..+++..", "..###..", "..#+#..", "..###..", ".#####."],
	"burning": ["...#...", "..#.#..", "..###..", ".#####.", "..+++..", "..###..", ".#####."],
	"grotto": ["..###..", ".#...#.", "#..+..#", "#.+++.#", "#+.+.+#", "#..+..#", "##...##"],
	# (The Memory somebody dropped, the goblin who goes for it, and the one who has it: memory_rival.gd. `p`: that player's colour.)
	# Bigger than the others, laid before them and drawn over everything, for it is these one opens the map for.
	"memory": [".....#.....", ".....#.....", "....###....", "....#p#....", "..##ppp##..", "###ppppp###", "..##ppp##..", "....#p#....", "....###....", ".....#.....", ".....#....."],
	"smeller": ["...........", "...#####...", "#.#######.#", "###########", ".#########.", ".##..#..##.", ".##..#..##.", "..#######..", "..#.....#..", "...#####...", "....###...."],
	"rival": ["...ppppp...", "..ppppppp..", "#.ppppppp.#", "##ppppppp##", ".#########.", ".##..#..##.", ".##..#..##.", "..#######..", "..#.....#..", "...#####...", "....###...."],
	"stash": ["...#...", "...#...", ".#.#.#.", "..###..", "#######", "..###..", ".#.#.#."],
}

var _pics := {}

var game
var charts
var map: LandMap
var cleared := {}                    # a beaten band's home (tile) -> true
var _down := {}                      # the bands that have been beaten since the game was opened
var _still: Array = []               # what never changes: [[what, tile]], worked out once
var _camps: Array = []               # [[the bands of it (index in foes.plan), its home (the first band's)]]
var _made := false
var _key := []
var _last: Array = []


## A mark's picture (`of`: the player whose colour it has; -1, who is not playing: undyed).
func picture(what: String, of := 0) -> Texture2D:
	var key := what if not what in WHOSE else "%s %d" % [what, of]
	if not _pics.has(key):
		var rows: Array = LETTERS[what]
		var side := maxi(rows.size() + 2, SIDE)
		var img := Image.create(side, side, false, Image.FORMAT_RGBA8)
		var dots := {}                # a dot -> its ink
		for y in rows.size():
			for x in str(rows[y]).length():
				var ink = {"#": INK, "+": DIM, "x": RED, "b": BLUE, "p": Art.PLAYER_COLORS[of % Art.PLAYER_COLORS.size()] if of >= 0 else UNDYED}.get(rows[y][x])
				if ink != null:
					dots[Vector2i(x + 1, y + 1)] = ink
		for at: Vector2i in dots:
			for d in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				img.set_pixelv(at + d, Color(EDGE, 0.8))
		for at: Vector2i in dots:
			img.set_pixelv(at, dots[at])
		_pics[key] = ImageTexture.create_from_image(img)
	return _pics[key]


## What stands on the land for good, and where the goblins live: once, when it is first asked for.
func _make() -> void:
	_made = true
	var plan: Dictionary = game.sites_plan if game != null and "sites_plan" in game else {}
	for s in plan.get("sites", []):
		_still.append([str(s["kind"]), Vector2(s["tile"]) + Vector2(0.5, 0.0)])
	for s in plan.get("streams", []):
		_still.append(["fall", Vector2(s["tile"]) + Vector2(0.5, 0.0)])
	var falls: Array = _still.filter(func(s): return s[0] == "fall").map(func(s): return s[1])
	for at: Vector2 in tarns(map):
		if not falls.any(func(f): return f.distance_to(at) < 12.0):
			_still.append(["tarn", at])
	var foes = game.foes if game != null and "foes" in game else null
	if foes != null:
		for i in foes.plan.size():
			var g: Dictionary = foes.plan[i]
			if str(g["what"]) == "goblins" and not g.has("room") and str(g.get("site", "")) == "" and not (g["members"] as Array).is_empty():
				var what := _whose(i)
				var by: Array = _camps.filter(func(c): return c[2] == "camp" and what == "camp" and (c[1] as Vector2).distance_to(g["home"]) < CAMP_APART)
				if by.is_empty():
					_camps.append([[i], g["home"], what])
				else:
					by[0][0].append(i)


## What the mark of band i is: a goblin camp, or since they split whose it is (goblin_split.gd).
func _whose(i: int) -> String:
	var split = game.split if game != null and "split" in game else null
	var said: String = split.mark_of(i) if split != null else ""
	return said if said != "" else "camp"


## Who lives where has changed: everything is looked up again.
func afresh() -> void:
	_made = false
	_still.clear()
	_camps.clear()
	_down.clear()
	_key = []


## The middle of each piece of still water (tiles).
static func tarns(m: LandMap) -> Array:
	var out: Array = []
	var seen := {}
	var from := m.kinds.find(LandMap.WATER)
	while from >= 0:
		if not seen.has(from):
			var water := _water(m, from, seen)
			if water.size() >= TARN_LEAST:
				out.append(water.reduce(func(sum, k): return sum + Vector2(LandMap.tile(k)), Vector2.ZERO) / float(water.size()) + Vector2(0.5, 0.5))
		from = m.kinds.find(LandMap.WATER, from + 1)
	return out


## Every tile of the water that tile `from` is part of (`seen`: those already counted).
static func _water(m: LandMap, from: int, seen: Dictionary) -> Array:
	var size := LandMap.ROW
	var all := [from]
	seen[from] = true
	var next := 0
	while next < all.size():
		for d in [-1, 1, -size, size, size - 1, size + 1, 1 - size, -1 - size]:
			var o: int = all[next] + d
			if o >= 0 and o < m.kinds.size() and m.kinds[o] == LandMap.WATER and not seen.has(o):
				seen[o] = true
				all.append(o)
		next += 1
	return all


## On the game's own clock (charts.gd `tick`): is a camp's every band down? Each counts from when it fell, as the first
## may be back before the last has gone (`_down`; not in the save: a camp half beaten is begun afresh).
func tick() -> void:
	if not _made:
		_make()
	var foes = game.foes if game != null and "foes" in game else null
	if foes == null or foes.fallen.is_empty():
		return
	for c in _camps:
		var home := Vector2i(Vector2(c[1]).floor())
		if cleared.has(home):
			continue
		for i in c[0]:
			if not _down.has(i) and foes.fallen.has(i) and (foes.fallen[i] as Dictionary).size() >= (foes.plan[i]["members"] as Array).size():
				_down[i] = true
		if (c[0] as Array).all(func(i): return _down.has(i)):
			cleared[home] = true


func net_state() -> Array:
	var out: Array = cleared.keys()
	out.sort()
	return out


func data() -> Array:
	return net_state().map(func(t): return [t.x, t.y])


func set_data(rows) -> void:
	cleared.clear()
	for r in rows if rows is Array else []:
		if r is Array and r.size() == 2:
			cleared[Vector2i(int(r[0]), int(r[1]))] = true


## Every mark whose ground has been seen: [[what, where (tiles)]].
func known() -> Array:
	if not _made:
		_make()
	var out: Array = _still.duplicate()
	for c in _camps:
		out.append(["cleared" if cleared.has(Vector2i(Vector2(c[1]).floor())) else c[2], c[1]])
	var stashes = game.stashes if game != null and "stashes" in game else null
	if stashes != null:
		for k in stashes.plan.size():
			if stashes.is_undone(k):
				out.append(["stash", Vector2(stashes.plan[k]["tile"]) + Vector2(0.5, 0.5)])
	for s in game.beacons.spots if game != null and "beacons" in game and game.beacons != null else []:
		out.append(["burning" if s.lit else "beacon", Vector2(s.tile) + Vector2(0.5, 0.5)])
	for s in game.cracks.spots if game != null and "cracks" in game and game.cracks != null else []:
		if s.open:                       # (a crack nobody has dug into is not told: Claude's choice)
			out.append(["grotto", CracksPlan.middle(s.plan)])
	var split = game.split if game != null and "split" in game else null
	if split != null and split.market != null:
		out.append(["market_new" if split.market.anybody_new() else "market", split.quiet()[0]])
	return out.filter(func(o): return charts.shows(int(o[1].x), int(o[1].y))) + whose()


## Dropped Memory and who is after it, wherever it is (memory_rival.gd): to a tile, so the map is not laid out afresh each step.
func whose() -> Array:
	var rival = game.rival if game != null and "rival" in game else null
	return rival.marks().map(func(m): return [m[0], (m[1] as Vector2).floor(), m[2], m[3]]) if rival != null else []


## The small marks as the map's pins, clear of `big` (the places' pins, already where they are drawn). `l`: charts.gd's
## `layout`. Worked out again only when something has changed.
func pins(big: Array, l: Array) -> Array:
	var all := known()
	var key := [l, all, big.map(func(b): return b["at"])]
	if key == _key:
		return _last
	_key = key
	_last = []
	var dest: Rect2 = l[0]
	all = all.filter(func(o): return o[0] in WHOSE) + all.filter(func(o): return not o[0] in WHOSE)
	for o in all:
		var home: Vector2 = dest.position + ((o[1] as Vector2) - (l[1] as Rect2).position) * float(l[2])
		if not dest.has_point(home):
			continue
		var yard: Array = big.filter(func(b): return str(b["id"]) == "scrapyard") if str(o[0]).begins_with("market") else []
		var at: Vector2 = _clear(home, big, dest, o[0] in WHOSE) if yard.is_empty() else ((yard[0]["at"] as Vector2) + BESIDE_YARD).round()
		if at != Vector2.INF:
			_last.append({"id": o[0], "text": TEXTS[o[0]] if o.size() < 3 else o[2], "of": 0 if o.size() < 4 else o[3], "at": at, "reach": REACH, "icon": false, "small": true})
	return _last


## The nearest spot to `home` that keeps clear of the big pins and the small ones laid already; INF: none near enough.
func _clear(home: Vector2, big: Array, dest: Rect2, whose_ := false) -> Vector2:
	for r in int(WHOSE_ASIDE if whose_ else ASIDE) + 1:
		for n in 1 if r == 0 else 12:
			var at := (home + Vector2(float(r), 0.0).rotated(TAU * float(n) / 12.0)).round()
			if not dest.grow(-3.0).has_point(at):
				continue
			if big.all(func(b): return at.distance_to(b["at"]) >= (FROM_ICON if b["icon"] else FROM_MARK)) and _last.all(func(b): return at.distance_to(b["at"]) >= (FROM_WHOSE if whose_ or b["id"] in WHOSE else FROM_MARK)):
				return at
	return Vector2.INF


func _put(ci: CanvasItem, what: String, of: int, at: Vector2) -> void:
	var pic := picture(what, of)
	ci.draw_texture(pic, at.round() - (pic.get_size() * 0.5).floor())


func draw(ci: CanvasItem, pin: Dictionary) -> void:
	_put(ci, str(pin["id"]), int(pin.get("of", 0)), pin["at"])
	if str(pin["id"]) == "market_new":
		_glint(ci, (pin["at"] as Vector2) + Vector2(4, -4))


## A small four-pointed light at the market's corner, coming and going: somebody trades there whom nobody has been to (goblin_market.gd).
func _glint(ci: CanvasItem, at: Vector2) -> void:
	var up := 0.5 + 0.5 * sin(float(Time.get_ticks_msec()) / 1000.0 * TAU / GLINT)
	var far := roundi(1.0 + 2.0 * up)
	for d in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		for n in range(1, far + 1):
			ci.draw_rect(Rect2(at + d * n, Vector2.ONE), Color(INK, (0.35 + 0.65 * up) * (1.0 - float(n - 1) / 3.5)))
	ci.draw_rect(Rect2(at, Vector2.ONE), INK)
