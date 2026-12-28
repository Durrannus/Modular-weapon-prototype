extends RefCounted
## What people and beasts have left in Hollowoak Forest: a stand-in for everything the named places will hold, so that each
## can be seen where it will be and at its size; the carved stones; the ancient trees; and a peg with a strip of cloth
## wherever a fight, a trap, a find or something to gather will be. Looks only: what stops you is the map's (forest_places.gd).
##
## All stand-ins: the big pieces are the art thread's first go, the small ones borrowed from the Highlands.

const ForestMap := preload("res://scripts/forest/forest_map.gd")
const Looks := preload("res://scripts/forest/forest_looks.gd")
const Art := preload("res://scripts/art.gd")

const UNIT := Art.NEW_PX
const TILE := 32.0
const PEGS := ["fight", "trap", "find", "site", "gather", "stag", "spark"]        # the cloths' order in art/forest/pegs.png
## What a peg stands for: its words, and its colour on the maps.
const KINDS := {
	"fight": ["A fight", "e0402c"], "trap": ["A trap", "f08a2c"], "find": ["A find", "ffe05a"], "chest": ["A hidden chest", "ffe05a"],
	"site": ["A small site", "ff8ad0"], "gather": ["Something to gather", "7fe06a"], "ancient": ["An ancient tree", "7fe06a"],
	"stag": ["A sign of the Stag", "7fd6ee"], "spark": ["A Forge Spark", "a060ff"], "stone": ["A carved stone", "f4ead0"]}
## Small things about a place, borrowed: [book, piece, tiles from its middle, flipped]. ("#" is the forest's own book.) The
## big ones, which stop you, are the map's `stood`.
const ABOUT := {
	"woodcutter": [["sites/sites", "logs", Vector2(5, 1.4), false], ["sites/sites", "stump_axe", Vector2(-5, 2.6), false], ["#", "stump_oak", Vector2(5.4, 4), false]],
	"herbalist": [["highlands/painted/painted", "heather_a", Vector2(-4.6, 2), false], ["highlands/painted/painted", "thistle_a", Vector2(-5.4, 3.2), false],
		["highlands/painted/painted", "flowers_a", Vector2(-3.6, 3.4), false], ["highlands/painted/painted", "flowers_c", Vector2(5.6, 3.6), false], ["folk/new/folk", "cook_pot", Vector2(4, 3.6), false]],
	"cart": [["sites/sites", "crate", Vector2(-3.4, 1.4), false], ["sites/sites", "crate_open", Vector2(-4.6, 2.7), false], ["sites/sites", "crate", Vector2(4.8, -1.2), true]],
	"ruin": [["cairns/cairns", "carved", Vector2(3.5, -9), false], ["watchpost/watchpost", "lectern", Vector2(-13, -8), false]],
	"camp": [["folk/new/folk", "camp_fire", Vector2(0.5, 1.6), false], ["sites/sites", "rack", Vector2(-4, 5), false], ["sites/sites", "rack_bare", Vector2(4, 6), false],
		["folk/new/folk", "barrel", Vector2(9.4, 3.2), false]],
	"bear": [["den/rooms", "heap", Vector2(-7, -3), false], ["den/rooms", "hides", Vector2(6, 0), false]],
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
		_put(t["at"], {"book": "#", "piece": t["piece"], "flip": t["flip"]})
	for s in map.spots:
		_spot(s)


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
		"ancient":
			pass                             # (it stands there itself)
		"chest":
			_put(at, {"book": "sites/sites", "piece": "chest", "flip": false, "says": "chest"})
		_:
			if s["where"] != "pocket":
				_put(at, {"peg": PEGS.find(s["kind"]), "says": s["kind"]})


# --- Each as something to draw --------------------------------------------------------------------------------------------

func stand(t: Dictionary) -> Node2D:
	var at: Vector2 = t["at"] * TILE
	var n: Node2D
	if t.has("stone"):
		n = _stone(str(t["stone"]))
	elif t.has("peg"):
		n = _node([Looks._cut("forest/pegs.png", [18 * int(t["peg"]), 0, 18, 30], Vector2(-5, -28), Color.WHITE)], 16.0)
	elif t["book"] == "#":
		n = looks.stand({"name": t["piece"], "at": at, "flip": t["flip"]})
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
		return Node2D.new()
	var file := {"highlands/painted/painted": "highlands/painted/objects.png"}.get(sheet, sheet + ".png") as String
	var n := _node([Looks._cut(file, box, Vector2(-foot[0], -foot[1]), Color.WHITE)], float(box[2]))
	n.scale.x *= -1.0 if flip else 1.0
	return n


func _stone(what: String) -> Node2D:
	var book := Art.json("forest/signs.json")
	var box: Array = book["stones"].get(what, [])
	if box.is_empty():
		return Node2D.new()
	return _node([Looks._cut("forest/stones.png", box, Vector2(-book["foot"][0], -book["foot"][1]), Color.WHITE)], float(box[2]))
