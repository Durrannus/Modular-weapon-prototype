extends RefCounted
## What people and beasts have left in Hollowoak Forest: a stand-in for everything the named places will hold, so that each
## can be seen where it will be and at its size; the carved stones; the ancient trees; and a peg with a strip of cloth
## wherever a fight, a trap or a find will be. Looks only: what stops you is the map's (forest_places.gd). The plants that can be
## gathered are the map's `herbs` (forest_plants.gd).
##
## All stand-ins: the big pieces are the art thread's first go, the small ones borrowed from the Highlands.

const ForestMap := preload("res://scripts/forest/forest_map.gd")
const Looks := preload("res://scripts/forest/forest_looks.gd")
const Places := preload("res://scripts/forest/forest_places.gd")
const Art := preload("res://scripts/art.gd")

const UNIT := Art.NEW_PX
const TILE := 32.0
const PEG_WIDE := 16.0
const PEGS := ["fight", "trap", "find", "site", "gather", "stag", "spark"]        # the cloths' order in art/forest/pegs.png
## What a peg stands for: its words, and its colour on the maps.
const KINDS := {
	"fight": ["A fight", "e0402c"], "trap": ["A trap", "f08a2c"], "find": ["A find", "ffe05a"], "chest": ["A hidden chest", "ffe05a"],
	"site": ["A small site", "ff8ad0"], "honey": ["A honey tree", "ffb84a"], "log": ["A hollow log", "ff8ad0"], "ring": ["A mushroom ring", "ff8ad0"], "roost": ["An owl's roost", "ff8ad0"], "roots": ["Ancient roots", "c8a070"], "gather": ["Something to gather", "7fe06a"], "ancient": ["An ancient tree", "7fe06a"],
	"stag": ["A sign of the Stag", "7fd6ee"], "spark": ["A Forge Spark", "a060ff"], "stone": ["A carved stone", "f4ead0"]}
## Small things about a place, borrowed: [book, piece, tiles from its middle, flipped]. ("#" is the forest's own book.) The
## big ones, which stop you, are the map's `stood`.
const ABOUT := {
	"woodcutter": [["sites/sites", "logs", Vector2(5, 1.4), false], ["sites/sites", "stump_axe", Vector2(-5, 2.6), false], ["#", "stump_oak", Vector2(5.4, 4), false]],
	"herbalist": [["highlands/painted/painted", "heather_a", Vector2(-4.6, 2), false], ["highlands/painted/painted", "thistle_a", Vector2(-5.4, 3.2), false],
		["highlands/painted/painted", "flowers_a", Vector2(-3.6, 3.4), false], ["highlands/painted/painted", "flowers_c", Vector2(5.6, 3.6), false], ["folk/new/folk", "cook_pot", Vector2(4, 3.6), false]],
	"cart": [["#", "crate_a", Vector2(-3.4, 1.4), false], ["#", "crate_b", Vector2(-4.6, 2.7), false], ["#", "crate_a", Vector2(4.8, -1.2), true]],
	"ruin": [["cairns/cairns", "carved", Places.WELD + Vector2(0.5, 0.8), false], ["watchpost/watchpost", "lectern", Vector2(-13, -8), false]],
	"camp": [["folk/new/folk", "camp_fire", Vector2(0.5, 1.6), false], ["sites/sites", "rack", Vector2(-4, 5), false], ["sites/sites", "rack_bare", Vector2(4, 6), false],
		["folk/new/folk", "barrel", Vector2(9.4, 3.2), false]],
	"bear": [["den/rooms", "heap", Vector2(-7, -3), false]],
	"hideout": [["folk/new/folk", "camp_fire", Vector2(0.4, 1.4), false]],
}

var map: ForestMap
var looks: Looks
var chunks := {}                 # chunk -> [what to stand there: {book, piece, at (tiles), flip}, {stone} or {peg}]


func _init(map_: ForestMap, looks_: Looks) -> void:
	map = map_
	looks = looks_
	for p in map.places:
		_place(p)
	for t in map.stood:
		t["book"] = "#"                      # (the map's own entry: when its piece changes, forest_view.gd stands it anew)
		_put(t["at"], t)
	for f in map.little:
		_put(f["stands"]["at"], f["stands"])
	for h in map.herbs:
		h["book"] = "#"
		_put(h["at"], h)
	for s in map.spots:
		_spot(s)


## The sheets that these are cut from (read ahead by forest_ready.gd; and each one's shadow is drawn): the first of a sheet
## would read its picture as it is stood, which takes too long for a frame.
func sheets() -> Array:
	var out := {"forest/pegs.png": true, "forest/stones.png": true, "smoke/new/smoke.png": true}
	looks.draw_shadow(PEG_WIDE)
	for all: Array in chunks.values() + [[{"book": "sites/sites", "piece": "chest"}]]:
		for t: Dictionary in all:
			if str(t.get("book", "#")) != "#":
				var cut := _cut_of(t["book"], t["piece"])
				if not cut.is_empty():
					out[cut[0]] = true
					looks.draw_shadow(float(cut[1][2]))
			elif t.has("stone"):
				var box: Array = Art.json("forest/signs.json")["stones"].get(t["stone"], [])
				if not box.is_empty():
					looks.draw_shadow(float(box[2]))
	return out.keys()


func _put(at: Vector2, what: Dictionary) -> void:
	what["at"] = at
	var t := Vector2i(at.floor())
	chunks.get_or_add(Vector2i(floori(float(t.x) / ForestMap.CHUNK), floori(float(t.y) / ForestMap.CHUNK)), []).append(what)


func _place(p: Dictionary) -> void:
	for e in ABOUT.get(p["id"], []):
		_put(Vector2(p["at"]) + e[2], {"book": e[0], "piece": e[1], "flip": e[3]})


func _spot(s: Dictionary) -> void:
	var at := Vector2(s["at"]) + Vector2(0.5, 0.8)
	match str(s["kind"]):
		"stone":
			_put(at, {"stone": s["what"]})
		"ancient", "site", "roots", "gather":
			pass                             # (they stand there themselves)
		"chest":
			if map.joined:
				return                       # (in a world it is one of the Highlands' own: forest_life.gd)
			s["stands"] = {"book": "sites/sites", "piece": "chest_open" if s.has("open") else "chest", "flip": false}
			_put(at, s["stands"])
		_:
			if s["where"] != "pocket" and not s.has("lives") and not map.joined:      # (somebody lives there: foes/forest_plan.gd; and in a world there are no pegs)
				peg(s)


func peg(s: Dictionary) -> Dictionary:
	var it := {"peg": PEGS.find(s["kind"]), "says": s["kind"]}
	_put(Vector2(s["at"]) + Vector2(0.5, 0.8), it)
	return it


# --- Each as something to draw --------------------------------------------------------------------------------------------

func stand(t: Dictionary) -> Node2D:
	var at: Vector2 = t["at"] * TILE
	var n: Node2D
	if t.has("stone"):
		n = _stone(str(t["stone"]))
	elif t.has("peg"):
		n = _node([Looks._cut("forest/pegs.png", [18 * int(t["peg"]), 0, 18, 30], Vector2(-5, -28), Color.WHITE)], PEG_WIDE)
	elif t["book"] == "#":
		n = looks.stand({"name": t["piece"], "at": at, "flip": t["flip"]})
		if looks.book[t["piece"]].has("smoke"):
			var from: Array = looks.book[t["piece"]]["smoke"]
			var smoke := Smoke.new()
			smoke.position = Vector2(from[0], from[1])
			n.add_child(smoke)
	else:
		n = _piece(t["book"], t["piece"], t["flip"])
	n.position = at.round()
	if t.has("says"):
		n.set_meta("says", KINDS[t["says"]][0])
	return n


func _node(parts: Array, wide: float) -> Node2D:
	var n := Node2D.new()
	n.scale = Vector2(UNIT, UNIT)
	if wide > 0.0:
		var under := Sprite2D.new()
		under.texture = looks.shadow_of(wide)
		under.z_index = -5
		n.add_child(under)
	for s in parts:
		n.add_child(s)
	return n


## A piece of one of the game's other sheets: whichever way its book tells where it lies and stands.
func _piece(sheet: String, piece: String, flip: bool) -> Node2D:
	var cut := _cut_of(sheet, piece)
	if cut.is_empty():
		return Node2D.new()
	var n := _node([Looks._cut(cut[0], cut[1], -cut[2], Color.WHITE)], float(cut[1][2]))
	n.scale.x *= -1.0 if flip else 1.0
	return n


## [its picture's file, its box there, its foot in the box], or [].
static func _cut_of(sheet: String, piece: String) -> Array:
	var book := Art.json(sheet + ".json")
	var p: Dictionary = {}
	for group: String in ["pieces", "objects", "actors"]:
		p = book[group].get(piece, p) if book.has(group) else p
	var box: Array = p.get("box", p.get("rect", []))
	var foot: Array = p.get("foot", p.get("origin_feet", []))
	if box.is_empty() and p.has("strips"):
		var strip: Dictionary = (p["strips"] as Dictionary).values()[0]
		box = [strip["box"][0], strip["box"][1], p["cell"][0], p["cell"][1]]
	if box.is_empty():
		return []
	return [{"highlands/painted/painted": "highlands/painted/objects.png"}.get(sheet, sheet + ".png"), box, Vector2(foot[0], foot[1])]


func _stone(what: String) -> Node2D:
	var book := Art.json("forest/signs.json")
	var box: Array = book["stones"].get(what, [])
	if box.is_empty():
		return Node2D.new()
	return _node([Looks._cut("forest/stones.png", box, Vector2(-book["foot"][0], -book["foot"][1]), Color.WHITE)], float(box[2]))


## The thin smoke of one chimney: the Roost's approved puffs, one behind the other, up and off to the side.
class Smoke extends Node2D:
	const BOOK := "smoke/new/smoke.json"
	const EVERY := 0.55              # a puff this often (seconds),
	const LIFE := 13.0               # which is gone after this long
	const RISE := 17.0               # picture pixels a second
	const DRIFT := 5.0
	const SIZE := Vector2(0.55, 1.1)         # its size at the chimney and at its end

	var clock := LIFE

	func _ready() -> void:
		z_index = 5

	func _process(delta: float) -> void:
		clock += delta
		queue_redraw()

	func _draw() -> void:
		var book := Art.json(BOOK)
		var cell := Vector2(book["cell"][0], book["cell"][1])
		var mid := Vector2(book["origin"][0], book["origin"][1])
		for k in range(int(clock / EVERY), int((clock - LIFE) / EVERY), -1):
			var age := clock - float(k) * EVERY
			var share := age / LIFE
			var at := Vector2(-DRIFT * age * share + 2.0 * sin(age * 0.6 + float(k) * 2.4), -RISE * age).round()
			draw_set_transform(at, 0.0, Vector2.ONE * lerpf(SIZE.x, SIZE.y, share) * Vector2(-1.0 if k % 2 else 1.0, 1.0))
			draw_texture_rect_region(Art.texture("smoke/new/smoke.png"), Rect2(-mid, cell), Rect2(cell * Vector2(1 + int(share * 5.0), k % 3), cell), Color(1, 1, 1, minf(1.0, 2.0 * (1.0 - share))))
