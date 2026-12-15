extends RefCounted
## Rattlecrown's Scrapyard on a Highlands map (version 122: the approved PixelLab dungeon).
##
## The art thread painted the whole dungeon as two pictures (the Scrapyard's rooms and the Throne Room), and
## tools/new_art/cut_scrapyard.py joins them into one picture, 40 pixels a tile, with a book
## (art/scrapyard/new/dungeon.json) of everything on it: where feet may go, what is solid, every gate, lever, lamp and
## moving piece, all in that picture's pixels. This reads the book and lays the picture on the land:
##
##   - The land's maker (world_gen.gd) keeps a block of rock for the Scrapyard that nothing opens and nobody can dig
##     (52 by 98 tiles), with the ground in front of its gate below it. The picture's tile column `gate_col` is the
##     gate's column and its row `rows` is the first row under the block, so the Scrapyard gate stands on the block's
##     bottom edge as it always has, and the rooms can change without the land being made differently.
##   - From the gate up: the GATEHOUSE (the hounds, their handler and the kennel pen), a linking room with a side
##     room, the CRANE YARD (the crane, the crate and the crane house), a short linking room, the SHAMAN'S FURNACE
##     with the fire-jet MAZE cut into its right wall, a linking room with a side room, and the THRONE ROOM.
##   - Every tile any part of which can be walked is cut as dug floor; what stands on it (walls' faces, piles, the
##     throne) is kept out by exact boxes (crown.gd puts the book's `blocks` on its own body).
##
## Who lives in which room and where the side rooms' chests stand are Claude's choices (the Bible names the
## Gatehouse's hounds and handler, and the Furnace's shamans).

const LandMap := preload("res://scripts/highlands/land_map.gd")
const LootPlan := preload("res://scripts/highlands/loot_plan.gd")
const Art := preload("res://scripts/art.gd")

const BOOK := "scrapyard/new/dungeon.json"
const PX_TILE := 40.0              # the picture's pixels to a tile
const HALL := 3                    # the way in below the gate is this many tiles wide
const CHEST_ID := 100000           # the side rooms' chests are numbered from here (the land's are numbered by their place)
## Who is in the rooms: [room, what, where they live (the picture's tiles), how far round it, members]. A member may
## say who it stands in for ("handler": the Gatehouse's elite, who has no piece of the horn). Version 125 (Darren): two
## warriors with the Crane Yard's slingers; the Furnace has three shamans, two warriors and a brute. The new ones are
## at the END of their lists, so what an older world remembers fallen (by a member's place in the list) still means
## the same enemy.
const GROUPS := [
	["gatehouse", "hounds", Vector2(17.0, 86.0), 5.0, [["scrap_hound", false], ["scrap_hound", false], ["scrap_hound", false], ["scrap_hound", false], ["slinger", true, "handler"]]],
	["crane", "goblins", Vector2(14.0, 60.0), 5.0, [["slinger", false], ["slinger", false], ["slinger", false], ["slinger", false], ["goblin", false], ["goblin", false]]],
	["furnace", "goblins", Vector2(21.0, 43.0), 5.0, [["shaman", false], ["shaman", false], ["goblin", false], ["goblin", false], ["shaman", false], ["scrap_brute", false]]],
	["side_a", "goblins", Vector2(30.0, 75.0), 2.0, [["scrap_brute", false], ["goblin", false], ["slinger", false]]],
	["side_b", "goblins", Vector2(7.0, 32.0), 2.0, [["scrap_brute", false], ["goblin", false], ["slinger", false]]],
]
const COVER := [[1008.0, 2700.0, 72.0]]      # the Crane Yard's big pile, for its slingers to throw from behind: its front's middle and half its width (the picture's pixels)


static func book() -> Dictionary:
	return Art.json(BOOK)


static func make(map: LandMap) -> Dictionary:
	if not map.sites.has("scrapyard"):
		return {"ok": false}
	var b := book()
	if b.is_empty():
		return {"ok": false}
	var site: Dictionary = map.sites["scrapyard"]
	var yard: Rect2i = site["rect"]
	var cx: int = (site["gate"] as Vector2i).x
	var corner := Vector2i(cx - int(b["gate_col"]), yard.end.y - int(b["rows"]))
	var rooms := {}
	for name in b["rooms"]:
		var r: Array = b["rooms"][name]
		rooms[name] = Rect2i(corner.x + int(r[0]), corner.y + int(r[1]), int(r[2]), int(r[3]))
	# Outside the gate, the rock that the land keeps round the block (nothing is opened within two tiles of it) is
	# cut away down to the ground in front, so that the gate stands at the back of a short way in.
	var down := 0
	while down < 8 and LandMap.rocky(map.kind(cx, yard.end.y + down)):
		down += 1
	var gate := Vector2i(cx, yard.end.y - 1)
	var plan := {"ok": true, "yard": yard, "corner": corner, "rooms": rooms, "room": rooms["room"], "gate": gate,
		"gate_foot": Vector2(gate.x * 16 + 8, gate.y * 16 + 16),
		"approach": Rect2i(cx - HALL / 2, yard.end.y, HALL, down),
		"meet": Vector2i(floori((site["at"] as Vector2).x), floori((site["at"] as Vector2).y)), "keeps": [yard]}
	var a := (Vector2(cx, yard.end.y) - Vector2(LandMap.MID, LandMap.MID)).angle()
	plan["compass"] = ["east", "south-east", "south", "south-west", "west", "north-west", "north", "north-east"][posmod(roundi(a / (PI / 4.0)), 8)]
	var cover: Array = []
	for c in COVER:
		cover.append([map_px(plan, Vector2(float(c[0]), float(c[1]))), float(c[2]) * 16.0 / PX_TILE])
	plan["cover"] = cover
	plan["groups"] = groups(plan)
	plan["chests"] = chests(map, plan)
	return plan


## A place on the picture (its pixels) in the map's own pixels (16 a tile), and in world units (32 a tile).
static func map_px(plan: Dictionary, px: Vector2) -> Vector2:
	return Vector2(plan["corner"]) * 16.0 + px * (16.0 / PX_TILE)


static func world_at(plan: Dictionary, px: Vector2) -> Vector2:
	return Vector2(plan["corner"]) * 32.0 + px * (32.0 / PX_TILE)


## Who is in the rooms: groups as the enemies' plan has them (foe_plan.gd), with no place of the land's (pocket -1)
## and the room they are in.
static func groups(plan: Dictionary) -> Array:
	var out: Array = []
	var corner := Vector2(plan["corner"])
	for row in GROUPS:
		out.append({"id": -1, "pocket": -1, "home": corner + (row[2] as Vector2), "r": float(row[3]), "members": row[4],
			"what": row[1], "site": "scrapyard", "room": row[0]})
	return out


## The side rooms' chests: a richer one in each (the land's "site" kind), each with its own number.
static func chests(map: LandMap, plan: Dictionary) -> Array:
	var out: Array = []
	var n := 0
	for at in book().get("chests", []):
		var tile := (plan["corner"] as Vector2i) + Vector2i(int(at[0]), int(at[1]))
		var c := {"id": CHEST_ID + n, "pocket": -1, "kind": "site", "tile": tile, "foot": Vector2(tile.x * 16 + 8, tile.y * 16 + 12)}
		c.merge(LootPlan._holds(map.seed_value, CHEST_ID + n, "site", true, 3))
		out.append(c)
		n += 1
	return out


## Cuts the rooms into the land, lights them, and locks the rock round them. Call it once, right after the land and
## the other plans are made and before a save's changes are done to it. Returns how many tiles of rock it cut.
static func stamp(map: LandMap, plan: Dictionary) -> int:
	if not bool(plan.get("ok", false)):
		return 0
	var b := book()
	var corner: Vector2i = plan["corner"]
	var cut := 0
	for t in b.get("floor", []):
		var x := corner.x + int(t[0])
		var y := corner.y + int(t[1])
		if LandMap.rocky(map.kind(x, y)):
			map.set_kind(x, y, LandMap.FLOOR)
			cut += 1
	var way: Rect2i = plan.get("approach", Rect2i())
	for y in range(way.position.y, way.end.y):
		for x in range(way.position.x, way.end.x):
			if LandMap.rocky(map.kind(x, y)):
				map.set_kind(x, y, LandMap.YARD if x == way.position.x + way.size.x / 2 else LandMap.GRASS)
				cut += 1
	# The painted fires, for the light on whoever stands near them (the picture itself is never dimmed).
	for l in b.get("lamps", []):
		var at := map_px(plan, Vector2(float(l[0]), float(l[1])))
		map.stamp_lamp({"x": int(at.x), "y": int(at.y), "r": int(float(l[2]) * 16.0 / PX_TILE)})
	for k in plan["keeps"]:
		if not map.keeps.has(k):
			map.keeps.append(k)
	return cut


## Is this place (world units) inside the Scrapyard's walls?
static func in_yard(plan: Dictionary, at: Vector2, grow := 0.0) -> bool:
	if not bool(plan.get("ok", false)):
		return false
	var r: Rect2i = plan["yard"]
	return Rect2(Vector2(r.position) * 32.0, Vector2(r.size) * 32.0).grow(grow).has_point(at)


## Is this place (world units) inside the Throne Room?
static func in_room(plan: Dictionary, at: Vector2, grow := 0.0) -> bool:
	if not bool(plan.get("ok", false)):
		return false
	var room: Rect2i = plan["room"]
	return Rect2(Vector2(room.position) * 32.0, Vector2(room.size) * 32.0).grow(grow).has_point(at)
