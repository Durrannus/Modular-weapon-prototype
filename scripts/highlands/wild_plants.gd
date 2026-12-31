## THE MOOR'S SMALL PLANTS CAN BE GATHERED (26 December 2026). Darren: "we should be able to dig up the mushrooms and
## thistles etc for ingredients later if not used now". Thistles, toadstools, bog cotton, bracken and reeds are gathered
## by hand like heather and the flowers (tools.gd: any tool in hand, one blow, one each), and grow back as they do, after
## a whole day and night. Nothing is made of them yet, and each says so. The Game Bible names no use for any of them, so
## the names and the choice of these five are Claude's. Gorse and juniper stay as they are: whole bushes, not something
## you would pull up.
##
## Where they are is the land's own: the drifts the painter paints (painted_land.gd `drift`) and the low plants laid down
## with the land (`map.things`: bracken, cotton grass, reeds). A gathered one is kept in `map.picked`, as a flower is.
extends RefCounted

const LandMap := preload("res://scripts/highlands/land_map.gd")
const Painted := preload("res://scripts/highlands/painted_land.gd")
const Snow := preload("res://scripts/highlands/snow.gd")

const ITEMS := ["thistle", "toadstool", "bog_cotton", "bracken", "reeds"]
## A painted plant (a piece of painted_land.gd, its last letter only which of its pictures) and what it gives.
const GIVES := {"thistle": "thistle", "toadstools": "toadstool", "cotton_grass": "bog_cotton", "bracken": "bracken", "reeds": "reeds"}
const TILES := 4                     # how far round (tiles) the drifts are looked for


## What this painted plant gives, or "".
static func item_of(piece: String) -> String:
	return str(GIVES.get(piece.trim_suffix("_a").trim_suffix("_b").trim_suffix("_c").trim_suffix("_d"), ""))


## The plants that can be gathered within `reach` of `from` (world units): [{n, x, y (the foot, map pixels), size (its
## picture's, map pixels), class: "wild", item}]. Not one already gathered, nor one the snow lies over.
static func near(m: LandMap, from: Vector2, reach: float) -> Array:
	var out: Array = []
	if not Painted.ON:
		return out                   # (the old look paints none of them)
	var unit := 32.0 / float(LandMap.TILE_PX)
	var c := Vector2i((from / 32.0).floor())
	for dy in range(-TILES, TILES + 1):
		for dx in range(-TILES, TILES + 1):
			for q in Painted.drift(m, c.x + dx, c.y + dy):
				_add(out, m, str(q["n"]), int(q["x"]), int(q["y"]), from, reach / unit, unit)
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			for t in m.things_in(floori(float(c.x) / LandMap.CHUNK) + dx, floori(float(c.y) / LandMap.CHUNK) + dy):
				var name := str(t["n"])
				if not Painted.painted_in.has(name):
					continue
				var piece := str(Painted.piece_of.get(name, ""))
				# (One with no snowy picture is under the snow, and is not seen.)
				if Snow.snowy_px(m, Vector2(float(t["x"]), float(t["y"]))) and not Painted.pieces.has(piece + Painted.SNOWY):
					continue
				_add(out, m, piece, int(t["x"]), int(t["y"]), from, reach / unit, unit)
	return out


static func _add(out: Array, m: LandMap, piece: String, x: int, y: int, from: Vector2, reach: float, unit: float) -> void:
	var item := item_of(piece)
	if item == "" or m.is_picked(x, y) or not Painted.pieces.has(piece) or Vector2(x, y).distance_to(from / unit) > reach:
		return
	var t := LandMap.tile_at(x, y)
	if m.own_map(t.x, t.y) != null:
		return                       # (another biome's ground: none of the moor's drifts are painted there)
	var r: Array = Painted.pieces[piece]["rect"]
	out.append({"n": piece, "x": x, "y": y, "size": Vector2(float(r[2]), float(r[3])) / Painted.UP, "class": "wild", "item": item})
