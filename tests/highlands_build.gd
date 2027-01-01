extends SceneTree
## Base building (the Bible's "Building and homes"; build.gd, build_pieces.gd, build_paint.gd, build_art.gd).
## Prints PASS / FAIL lines.
##
##   godot --headless --path . --fixed-fps 60 -s tests/highlands_build.gd
##
## The pieces' table (each has its name, words, icon, picture and recipe; the painter's own numbers agree); the thin
## wall's rule; that the land's painter changes nothing while nothing is built, and paints floors and the ground round walls when
## something is; then in a game: every piece is built from the bar and taken down with the Builder's Tool, a wall on
## standing rock leaves the rock rock, a door wants a wall each side and opens and shuts, a torch hangs on a wall, on a wall on rock and
## on bare rock and lights the tile it was put up from (a dug tunnel), the lantern wants a floor, digging the rock
## behind a wall and a torch drops them, the room check and sleeping, the stations the player makes, a
## controller's aim, and all of it in the world's save (and a world saved before base building still opens).

const PlayerInput := preload("res://scripts/player_input.gd")
const LandMap := preload("res://scripts/highlands/land_map.gd")
const LandLight := preload("res://scripts/highlands/land_light.gd")
const Painter := preload("res://scripts/highlands/land_painter.gd")
const Painted := preload("res://scripts/highlands/painted_land.gd")
const Highlands := preload("res://scripts/highlands/highlands.gd")
const WorldGen := preload("res://scripts/highlands/world_gen.gd")
const WholeLand := preload("res://scripts/highlands/whole_land.gd")
const Stations := preload("res://scripts/highlands/stations.gd")
const Bag := preload("res://scripts/highlands/bag.gd")
const Tools := preload("res://scripts/highlands/tools.gd")
const ItemArt := preload("res://scripts/highlands/item_art.gd")
const Build := preload("res://scripts/highlands/build.gd")
const Front := preload("res://scripts/highlands/build_front.gd")
const Steps := preload("res://scripts/highlands/station_steps.gd")
const Pieces := preload("res://scripts/highlands/build_pieces.gd")
const Settle := preload("res://scripts/highlands/settle.gd")
const Loot := preload("res://scripts/highlands/loot.gd")
const BuildPaint := preload("res://scripts/highlands/build_paint.gd")
const BuildArt := preload("res://scripts/highlands/build_art.gd")
const Save := preload("res://scripts/save.gd")
const Art := preload("res://scripts/art.gd")
const TILE := 32.0
const ROOT := "user://test_build_saves"

var fails := 0
var checks := 0


func _init() -> void:
	_run()


func _check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		fails += 1
		print("FAIL  " + what)


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _run() -> void:
	await physics_frame
	Painter.load_kit()
	# "only=" runs one part, so that several can run side by side.
	var only := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("only="):
			only = a.substr(5)
	for part in [["table", _table], ["walls", _thin_walls], ["painter", _painter], ["placing", _placing], ["whole", _whole], ["tables", _tables], ["stone", _raw_stone], ["front", _rock_in_front], ["ground", _on_the_ground], ["light", _rock_and_light], ["room", _room],
			["house", _closed_house], ["stations", _made_stations], ["controller", _controller], ["saved", _saved], ["older", _older_world]]:
		if only == "" or only == str(part[0]):
			await (part[1] as Callable).call()
	print("%s  base building: %d checks, %d failed" % ["PASS" if fails == 0 else "FAIL", checks, fails])
	quit(1 if fails > 0 else 0)


# --- The table -------------------------------------------------------------------------------

func _table() -> void:
	_check(Pieces.ITEMS.size() == Pieces.PIECES.size() - 3 and not "ground_torch" in Pieces.ITEMS and Pieces.ITEMS.size() == 25 and not "field_anvil" in Pieces.ITEMS and not "stone" in Pieces.ITEMS, "twenty-five pieces, each listed once; the Delver's Field Anvil, raw stone and the torch as it stands in the ground are no items of their own (%d, %d)" % [Pieces.ITEMS.size(), Pieces.PIECES.size()])
	for id in Pieces.ITEMS:
		_check(Pieces.PIECES.has(id), "%s: a piece" % id)
		_check(Bag.NAMES.has(id) and Bag.TEXTS.has(id), "%s: its name and its words in the inventory (none for a plain piece since 30 December)" % id)
		_check(ItemArt.icon(id) != null, "%s: its icon (art/items/%s_icon.png)" % [id, id])
		_check(id in Tools.USABLE, "%s: goes on the bar" % id)
		var r: Dictionary = Stations.recipe(id if Steps.step_of(id) < 2 else Steps.UP + id)
		if Steps.step_of(id) > 1:      # (a better station: made where the plain one stands, tests/highlands_steps.gd)
			_check(str(r["gives"]) == "station" and Steps.NEEDS.has(id), "%s: a station made better" % id)
			continue
		_check(not r.is_empty() and str(r.get("gives", "")) == "item" and str(r.get("id", "")) == id and int(r.get("n", 0)) >= 1 and Stations.NEEDS.has(id) and not (Stations.NEEDS[id] as Dictionary).is_empty(),
			"%s: it can be made, and takes something" % id)
		var info: Dictionary = Pieces.PIECES.get(id, {})
		if str(info.get("kind", "")) == "thing":
			var tex: Texture2D = BuildArt.pic(str(info["pic"]))
			_check(tex != null and info.has("foot") and info.has("size") and info.has("at"), "%s: its picture (art/build/%s.png) and where its foot stands" % [id, str(info["pic"])])
	_check(Stations.recipe("workbench") in Stations.RECIPES["hand"] and Stations.RECIPES["hand"].filter(func(r): return not r.has("perk")).size() == 1, "the workbench is made by hand, and nothing else is but a Delver's Field Anvil")
	_check(Stations.PAGES.get("workbench") == ["", "build"] and Stations.PAGE_NAMES.has("build") and Stations.PAGE_NAMES.has("workbench:"), "the workbench has a second page, Building")
	var build_keys: Array = Stations.new().keys_for("workbench", -1, "build")
	_check(build_keys.size() == 16 and "well" in build_keys and "brewing_stand" in build_keys and "chest" in build_keys and not ("workbench" in build_keys) and "wall_wood" in build_keys and "anvil" in build_keys, "which lists the other fifteen pieces and the chest (%d)" % build_keys.size())
	for bar in ["tin_bar", "copper_bar", "bronze_bar"]:
		_check(int((Stations.NEEDS[bar] as Dictionary).get("wood", 0)) == 1, "%s: the smelter burns a piece of wood for it" % bar)
	_check(str(Tools.NAMES.get("mallet", "")) == "Builder's Tool", "the mallet is called the Builder's Tool")
	# The painter's own numbers, which build_paint.gd keeps a copy of.
	_check(BuildPaint.T == Painted.T and BuildPaint.CH == Painted.CH and BuildPaint.PX == Painted.PX and BuildPaint.PL == Painted.PL and BuildPaint.PB == Painted.PB
			and BuildPaint.RW == Painted.RW and BuildPaint.RH == Painted.RH, "build_paint.gd's sizes are painted_land.gd's")
	_check(Pieces.T == Painted.T and Pieces.TH == 12 and Pieces.BX1 - Pieces.BX0 == Pieces.TH, "a wall is a 12 pixel bar of its 40 pixel tile, either way it runs")
	BuildPaint.load_art()
	for name in ["plank_floor", "stone_floor"]:
		_check(BuildPaint.tex.has(name) and int(BuildPaint.tex[name][1]) > 0, "the painter has %s" % name)
	for name in ["door_front", "door_open_front", "door_leaf", "wall_torch_0", "wall_torch_3", "chair_back", "bedroll", "tin_lantern_lit"]:
		_check(BuildArt.pic(name) != null, "the picture %s" % name)


# --- The thin wall ---------------------------------------------------------------------------

func _thin_walls() -> void:
	var k := func(x: int, y: int) -> int: return LandMap.key(x, y)
	# One wall alone: a bar across the bottom of its tile; turned, one down its middle.
	var one := {k.call(10, 10): Pieces.WOOD}
	_check(Pieces.shape(one, 10, 10) == [28, 28, 28], "a wall alone runs from side to side, on the bottom 12 rows of its tile")
	_check(Pieces.shape({k.call(10, 10): Pieces.WOOD | Pieces.TURN_UP}, 10, 10) == [40, 0, 40], "turned, it runs up and down the middle")
	_check(Pieces.shape({k.call(10, 10): Pieces.WOOD | Pieces.LEAN_UP}, 10, 10) == [40, 0, 40], "and so it does by itself with rock above and below it")
	# A run up the screen: a 12 pixel bar in the middle of each tile.
	var up := {k.call(10, 10): Pieces.WOOD, k.call(10, 11): Pieces.WOOD, k.call(10, 12): Pieces.WOOD}
	_check(Pieces.shape(up, 10, 11) == [40, 0, 40] and Pieces.goes_on(up, 10, 11) == [false, true, false], "a wall in a run up the screen is a bar down its tile's middle, and the rest of the tile is clear")
	_check(Pieces.shape(up, 10, 12)[1] == 0 and Pieces.goes_on(up, 10, 12) == [false, false, false], "the run's last wall shows its end")
	# A corner: both bars, the level one only from the upright one outward.
	var corner := {k.call(10, 10): Pieces.STONE, k.call(11, 10): Pieces.STONE, k.call(10, 11): Pieces.STONE}
	_check(Pieces.shape(corner, 10, 10) == [40, 28, 28], "a corner's level bar starts at the upright one")
	# A door's tile is part of the wall it stands in.
	var gap := {k.call(10, 10): Pieces.WOOD, k.call(11, 10): Pieces.DOOR, k.call(12, 10): Pieces.WOOD}
	_check(Pieces.shape(gap, 11, 10) == [28, 28, 28] and Pieces.mat_of(gap, 11, 10) == Pieces.WOOD, "a door in a level wall keeps the wall's top over it, in the wall's own material")
	gap[k.call(11, 10)] = Pieces.SIDE_DOOR
	_check(not Pieces.joins(Pieces.WOOD, Pieces.SIDE_DOOR, Pieces.E) and Pieces.joins(Pieces.WOOD, Pieces.SIDE_DOOR, Pieces.S), "a door seen end on is part of an upright run only")
	# The wall's picture: 40 by 96, something drawn, nothing outside the tile's columns.
	var img: Image = BuildArt.tile_image(up, 10, 11, true)
	_check(img != null and img.get_width() == 40 and img.get_height() == 96 and not img.is_invisible(), "a wall's picture is 40 by 96 and not empty")
	var side := 0
	for y in 96:
		for x in [0, 1, 2, 37, 38, 39]:
			side += 1 if img.get_pixel(x, y).a > 0.0 else 0
	_check(side == 0, "an upright wall's picture leaves the sides of its tile clear (%d pixels there)" % side)
	_every_way()


## Does the footprint of the walls (each tile in three parts across and two down) reach from the middle of tile a to
## the middle of tile b, over those two tiles alone? (Every top is drawn the same 56 px up, so what joins on the ground
## joins at the top.)
func _touch(walled: Dictionary, a: Vector2i, b: Vector2i) -> bool:
	var has := func(c: Vector2i) -> bool:
		var t := Vector2i(floori(c.x / 3.0), floori(c.y / 2.0))
		return (t == a or t == b) and int(Pieces.shape(walled, t.x, t.y)[c.x - t.x * 3]) <= (0 if c.y - t.y * 2 == 0 else 28)
	var todo: Array = [Vector2i(a.x * 3 + 1, a.y * 2 + 1)]
	var seen := {todo[0]: true}
	while not todo.is_empty():
		var c: Vector2i = todo.pop_back()
		if c == Vector2i(b.x * 3 + 1, b.y * 2 + 1):
			return true
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			if not seen.has(c + d) and has.call(c + d):
				seen[c + d] = true
				todo.append(c + d)
	return false


## EVERY WAY WALLS CAN STAND TOGETHER (Darren, 29 December 2026: "get it to trry all possible ways walls could go
## together and fix it"): all 256 ways the eight tiles round a wall can be filled, in wood, stone, a mix and beside a
## door; then every pair of turned walls, either way round. Whatever joins is one top without a gap; every wall's top
## line is at one height; and no picture leaves its tile's columns.
func _every_way() -> void:
	var round_ := [Vector2i(-1, -1), Vector2i(0, -1), Vector2i(1, -1), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1), Vector2i(-1, 1), Vector2i(-1, 0)]
	var at := Vector2i(20, 20)
	var apart := 0
	var crooked := 0
	var none := 0
	for mats: Array in [[Pieces.WOOD, Pieces.WOOD], [Pieces.STONE, Pieces.STONE], [Pieces.WOOD, Pieces.STONE], [Pieces.WOOD, Pieces.DOOR]]:
		for n in 256:
			var w := {LandMap.key(at.x, at.y): mats[0]}
			for b in 8:
				if n & (1 << b):
					w[LandMap.key(at.x + round_[b].x, at.y + round_[b].y)] = mats[1] if b % 2 == 1 or mats[1] != Pieces.DOOR else mats[0]
			for b in [1, 3, 5, 7]:
				if n & (1 << b) and not _touch(w, at, at + round_[b]):
					apart += 1
			var img: Image = BuildArt.tile_image(w, at.x, at.y, true)
			if img == null:
				none += 1
				continue
			var form := Pieces.shape(w, at.x, at.y)
			for part in 3:
				var top := 0
				while top < 96 and img.get_pixel([5, 20, 35][part], top).a == 0.0:
					top += 1
				if top != (96 if int(form[part]) == 40 else int(form[part])):
					crooked += 1
	_check(apart == 0, "every way the tiles round a wall can be filled: every wall beside it joins it at the top (%d do not)" % apart)
	_check(crooked == 0 and none == 0, "and the tops are all at one height, the same line all along (%d are not, %d with no picture)" % [crooked, none])
	apart = 0
	var close := 0
	for one in [0, Pieces.TURN_AC, Pieces.TURN_UP]:
		for two in [0, Pieces.TURN_AC, Pieces.TURN_UP]:
			for way: int in Pieces.WAYS:
				var o := at + Vector2i(int(Pieces.WAYS[way][0]), int(Pieces.WAYS[way][1]))
				var w := {LandMap.key(at.x, at.y): Pieces.WOOD | one, LandMap.key(o.x, o.y): Pieces.STONE | two}
				if Pieces.joins(Pieces.WOOD | one, Pieces.STONE | two, way) != _touch(w, at, o):
					if _touch(w, at, o):
						close += 1
					else:
						apart += 1
	_check(apart == 0 and close == 0, "turned by hand, two walls join at the top or stand clear of each other, as the rule says (%d apart, %d touching)" % [apart, close])


# --- The painter -----------------------------------------------------------------------------

func _hash(got: Dictionary) -> String:
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_MD5)
	ctx.update((got["img"] as Image).get_data())
	return ctx.finish().hex_encode()


func _painter() -> void:
	var m: LandMap = WholeLand.make(424242)["map"]
	m.index()
	_check(m.laid.is_empty() and m.clad.is_empty() and m.walled.is_empty(), "a new land has nothing built on it")
	# With nothing built, the two calls painted_land.gd makes do nothing at all.
	var O := PackedByteArray()
	O.resize(BuildPaint.RW * BuildPaint.RH)
	for i in O.size():
		O[i] = (i * 7 + i / 13) & 1
	var out := PackedByteArray()
	out.resize(BuildPaint.PX * BuildPaint.PX * 4)
	for i in range(0, out.size(), 97):
		out[i] = i & 255
	var o0 := O.duplicate()
	var out0 := out.duplicate()
	var f = m.frozen()
	BuildPaint.fill(O, BuildPaint.squares(f, 300, 300))
	BuildPaint.lay(f, 20, 20, out, O)
	_check(O == o0 and out == out0, "with nothing built, the painter's two calls change not a byte")
	# A chunk with open ground and rock in it, near where you come out.
	var c := Vector2i(m.spawn.x / 16, m.spawn.y / 16)
	var site := Vector2i(-1, -1)
	var rock := Vector2i(-1, -1)
	for y in range(c.y * 16 + 2, c.y * 16 + 13):
		for x in range(c.x * 16 + 2, c.x * 16 + 13):
			if site.x < 0 and m.walkable(x, y) and m.walkable(x + 1, y) and m.walkable(x, y + 1) and m.walkable(x + 1, y + 1):
				site = Vector2i(x, y)
	for dc in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, -1), Vector2i(0, 1), Vector2i(1, 1), Vector2i(-1, -1)]:
		if rock.x >= 0:
			break
		for y in range((c.y + dc.y) * 16 + 2, (c.y + dc.y) * 16 + 13):
			for x in range((c.x + dc.x) * 16 + 2, (c.x + dc.x) * 16 + 13):
				if rock.x < 0 and m.is_rock(x, y) and m.walkable(x, y + 1) and m.is_rock(x - 1, y) and m.is_rock(x + 1, y):
					rock = Vector2i(x, y)
	_check(site.x >= 0 and rock.x >= 0, "(open ground and a rock face near the cave: %s, %s)" % [str(site), str(rock)])
	if site.x < 0 or rock.x < 0:
		return
	var before: Dictionary = Painted.paint(m.frozen(), c.x, c.y, Painter.art, Painter.sheets, null)
	var again: Dictionary = Painted.paint(m.frozen(), c.x, c.y, Painter.art, Painter.sheets, null)
	_check(_hash(before) == _hash(again), "(a chunk paints the same twice)")
	# A plank floor: its tile's pixels are the planks' own.
	m.laid = {LandMap.key(site.x, site.y): Pieces.WOOD, LandMap.key(site.x + 1, site.y): Pieces.STONE}
	var after: Dictionary = Painted.paint(m.frozen(), c.x, c.y, Painter.art, Painter.sheets, null)
	var a: PackedByteArray = (after["img"] as Image).get_data()
	var bfr: PackedByteArray = (before["img"] as Image).get_data()
	var planks: Array = BuildPaint.tex["plank_floor"]
	var same := 0
	var changed_out := 0
	var px := (site.x - c.x * 16) * 40
	var py := (site.y - c.y * 16) * 40
	for y in range(py + 4, py + 36):
		for x in range(px + 4, px + 36):
			var wx := site.x * 40 + (x - px)
			var wy := site.y * 40 + (y - py)
			var q := ((wy % int(planks[2])) * int(planks[1]) + wx % int(planks[1])) * 4
			var o := (y * 640 + x) * 4
			if a[o] == (planks[0] as PackedByteArray)[q] and a[o + 1] == (planks[0] as PackedByteArray)[q + 1] and a[o + 2] == (planks[0] as PackedByteArray)[q + 2]:
				same += 1
	for y in 640:
		for x in 640:
			if (x < px - 12 or x >= px + 92 or y < py - 12 or y >= py + 52) and a[(y * 640 + x) * 4] != bfr[(y * 640 + x) * 4]:
				changed_out += 1
	_check(same >= 32 * 32 * 9 / 10, "a plank floor's tile is painted with the planks, where they lie on the land (%d of 1024 pixels)" % same)
	_check(changed_out == 0, "and nothing further than 12 pixels from the two floors is painted differently (%d)" % changed_out)
	_check(a[((py + 20) * 640 + px + 20) * 4 + 3] == 255, "a floor is ground to the light (its mark is the ground's)")
	m.laid = {}
	# A wall on a rock face: the painter only squares the rock under it (the wall itself is a picture of its own).
	var rc := Vector2i(rock.x / 16, rock.y / 16)
	var bare: Dictionary = Painted.paint(m.frozen(), rc.x, rc.y, Painter.art, Painter.sheets, null)
	m.clad = {LandMap.key(rock.x, rock.y): Pieces.WOOD}
	m.walled = {LandMap.key(rock.x, rock.y): Pieces.WOOD | Pieces.ON_ROCK}
	var clad: Dictionary = Painted.paint(m.frozen(), rc.x, rc.y, Painter.art, Painter.sheets, null)
	_check(BuildPaint.squares(m, rc.x * 16, rc.y * 16).size() >= 10, "under a wall on rock the rock is square")
	_check(m.is_rock(rock.x, rock.y) and (bare["floor"] as PackedByteArray).size() == (clad["floor"] as PackedByteArray).size(), "and still rock")
	m.walled = {}
	m.clad = {}
	var back: Dictionary = Painted.paint(m.frozen(), c.x, c.y, Painter.art, Painter.sheets, null)
	_check(_hash(back) == _hash(before), "with it all taken away, the chunk is painted as it was before")


# --- In a game -------------------------------------------------------------------------------

func _game(seed_value: int, characters: Array = [], world := {}, kind := "script"):
	var g = Highlands.new()
	g.inputs = [PlayerInput.make(kind)]
	g.characters = characters
	g.world_save = world
	g.world_seed = seed_value
	g.with_foes = false
	g.welcome = false
	g.with_events = false
	root.add_child(g)
	return g


func _leave(g) -> void:
	if g.stations != null and g.stations.screen.is_open:
		g.stations.screen.close()
	paused = false
	g.queue_free()
	await _frames(3)


func _put(g, tile: Vector2i) -> void:
	g.player.global_position = (Vector2(tile) + Vector2(0.5, 0.5)) * TILE
	g.player.reset_physics_interpolation()
	g.rig.snap()


## The top left tile of a block of w by h open tiles near the cave that nothing stands on and anything may be built on.
var _told_tree := false

func _site(g, w: int, h: int, not_near: Array = []) -> Vector2i:
	var b = g.homes
	var from: Vector2i = g.map.spawn
	for r in range(4, 90):
		for y in range(from.y - r, from.y + r + 1):
			for x in range(from.x - r, from.x + r + 1):
				if maxi(absi(x - from.x), absi(y - from.y)) != r:
					continue
				var ok := true
				for spot in (g.stations.spots if g.stations != null else []):
					ok = ok and not Rect2i(x - 1, y, w + 2, h).has_point(spot["tile"])
				for o in not_near:
					if Vector2(Vector2i(x, y) - (o as Vector2i)).length() < 16.0:
						ok = false
				for dy in h:
					if not ok:
						break
					for dx in w:
						var t := Vector2i(x + dx, y + dy)
						if not g.map.walkable(t.x, t.y) or (b._free(t, false) != "" and not b._stands_on(t)) or b._zone(t) != "" or g.map.kind(t.x, t.y) == LandMap.FLOOR:
							ok = false
							break
				if ok:
					# (Trees and boulders on it are cleared first, as a player would: nothing is built on their feet.)
					for dy in h:
						for dx in w:
							var t := Vector2i(x + dx, y + dy)
							if not b._stands_on(t):
								continue
							if not _told_tree:
								_told_tree = true
								_check(b.why_not("wall_wood", t, t + Vector2i(0, 1)) == "Something is in the way", "nothing is built on a tree's or a boulder's foot")
							for cy in [-1, 0, 1]:
								for cx in [-1, 0, 1]:
									for th in g.map.things_in(t.x / LandMap.CHUNK + cx, t.y / LandMap.CHUNK + cy).duplicate():
										if b._stands_on(t) and Vector2(float(th["x"]) / 16.0 - t.x - 0.5, float(th["y"]) / 16.0 - t.y - 0.5).length() < 2.5 and Painter.things.get(str(th["n"]), {}).has("solid"):
											g.map.remove_thing(th)
											g.foes.nav.things_changed(Vector2(float(th["x"]), float(th["y"])))
							g.land.changed(t)
					return Vector2i(x, y)
	return Vector2i(-1, -1)


## A rock tile that can be dug, in a level face (rock left and right of it, and two tiles of rock behind), with open
## ground under it to stand on.
func _face(g) -> Vector2i:
	var b = g.homes
	var from: Vector2i = g.map.spawn
	for r in range(3, 70):
		for y in range(from.y - r, from.y + r + 1):
			for x in range(from.x - r, from.x + r + 1):
				if maxi(absi(x - from.x), absi(y - from.y)) != r:
					continue
				var ok := true
				for dy in [0, -1, -2, -3]:
					for dx in [-1, 0, 1]:
						ok = ok and g.map.kind(x + dx, y + dy) == LandMap.ROCK and not g.map.fixed(x + dx, y + dy) and b._zone(Vector2i(x + dx, y + dy)) == ""
				for dx in [-1, 0, 1]:
					ok = ok and g.map.walkable(x + dx, y + 1) and g.map.walkable(x + dx, y + 2) and b._free(Vector2i(x + dx, y + 1), false) == ""
				if ok:
					return Vector2i(x, y)
	return Vector2i(-1, -1)


## Player one builds piece `id` from the bar on `tile`, as the button does (tools.gd `use`). True if it was built.
func _build(g, id: String, tile: Vector2i) -> bool:
	var slot: int = g.tools.put_on(0, id, Tools.FIRST_ITEM)
	g.tools._choose(0, slot)
	var was: Vector2 = g.player.global_position
	_stand_by(g, id, tile)
	g.homes.aim_at[0] = tile
	var done: bool = g.tools.use(0)
	g.player.global_position = was
	return done


## Pieces go only on the tiles round you (version 172): player one steps to the one beside `tile` nearest to where they
## are; a piece of more than one tile is put down from above, so that the tile aimed at is its first (its middle).
func _stand_by(g, id: String, tile: Vector2i) -> void:
	var b = g.homes
	var here: Vector2i = b.tile_of(g.player.global_position)
	if maxi(absi(tile.x - here.x), absi(tile.y - here.y)) <= 1 and not id in ["table", "bed", "workbench"]:
		return
	var best := Vector2i(-1, -1)
	var best_d := INF
	for dy in [-1, 0, 1]:
		for dx in [-1, 0, 1]:
			var t := tile + Vector2i(dx, dy)
			var d := Vector2(t - here).length() + (50.0 if id in ["table", "bed", "workbench"] and (dx != 0 or dy == 1) else 0.0)
			if t != tile and b.clear(t) and d < best_d:
				best = t
				best_d = d
	if best.x >= 0:
		g.player.global_position = (Vector2(best) + Vector2(0.5, 0.5)) * TILE


## Player one's Builder's Tool strikes what stands on `tile`. True if something came down.
func _strike(g, tile: Vector2i) -> bool:
	g.tools.hold_tool(0, "mallet")
	g.homes.aim_at[0] = tile
	var t: Dictionary = g.homes.tool_target(g.player)
	if t.is_empty():
		return false
	(t["extra"]["strike"] as Callable).call(0, t["at"], 1.0)
	return true


func _placing() -> void:
	var g = _game(424242)
	await _frames(6)
	var b = g.homes
	_check(b != null and g.map.laid.is_empty() and b.walls.is_empty() and b.data()["walls"].is_empty(), "the Highlands has its builder, with nothing built")
	if b == null:
		await _leave(g)
		return
	var s := _site(g, 9, 8)
	_check(s.x >= 0, "(somewhere open to build near the cave: %s)" % str(s))
	if s.x < 0:
		await _leave(g)
		return
	var bag = g.tools.bag_of(0)
	_put(g, s + Vector2i(4, 6))
	await _frames(3)
	# A wall.
	bag.add("wall_wood", 6)
	bag.add("wall_stone", 3)
	await _frames(2)
	_check(g.tools.hotbar_slot(0, "wall_wood") >= Tools.FIRST_ITEM, "a piece that comes into the inventory goes on the bar")
	var w0 := s + Vector2i(3, 3)
	_check(_build(g, "wall_wood", w0) and bag.count("wall_wood") == 5 and b.walls.has(Build.key(w0)), "a wooden wall is built on the tile aimed at, and one is used up")
	# It settles as it is put down (22 December): it drops the last pixels, and what stops you is there at once.
	var fresh = b.walls[Build.key(w0)]["node"]
	_check(fresh.get_children().any(func(c): return c is Settle) and b.walls[Build.key(w0)]["shape"] != null, "it drops into place, and stops you at once")
	await _frames(ceili((Settle.FALL + Settle.EASE) * 60.0) + 4)
	_check(is_zero_approx(fresh.lift) and fresh.scale.is_equal_approx(Vector2.ONE) and not fresh.get_children().any(func(c): return c is Settle), "then stands as it was drawn")
	_check(int(g.map.walled.get(Build.key(w0), 0)) == Pieces.WOOD and not b.clear(w0) and b.open(w0), "the land knows a wall stands there; the ground under it is still ground")
	_check(g.tools.hands[0].put.t < 0.0, "a wall is laid without bending")
	# A thing that stands by itself is set down (23 December): the player bends, and it is seen once it is in their hands.
	bag.add("chair", 2)
	var c0 := s + Vector2i(5, 6)
	_check(_build(g, "chair", c0) and g.tools.hands[0].put.t >= 0.0, "a chair is put down with the move of putting a thing down")
	var chair = b.things[Build.key(c0)]["node"]
	await _frames(2)
	_check(is_zero_approx(chair.self_modulate.a) and not (g.player.tool_look as Dictionary).is_empty() and g.player.tool_dir.x > 0.5, "the player bends to it; it is not seen yet")
	await _frames(12)
	_check(is_equal_approx(chair.self_modulate.a, 1.0), "then it is")
	await _frames(24)
	_check(g.tools.hands[0].put.t < 0.0 and g.player.tool_dir == Vector2.ZERO, "and they stand up again")
	_check(not _build(g, "chair", c0) and g.tools.hands[0].put.t < 0.0, "nobody bends to a thing that may not stand there")
	_strike(g, c0)
	_strike(g, c0)
	_strike(g, c0)
	bag.take("chair", bag.count("chair"))
	await _frames(2)
	_check(not _build(g, "wall_wood", w0) and bag.count("wall_wood") == 5, "not a second on the same tile (and none is used up)")
	_check(not _build(g, "wall_wood", s + Vector2i(4, 6)), "nor on the tile you stand in")
	b.aim_at[0] = s + Vector2i(40, 40)
	_check(b.place(0, "wall_wood") == "Too far", "nor further away than you can reach")
	await _frames(3)
	var rec: Dictionary = b.walls[Build.key(w0)]
	_check(rec["node"] != null and is_instance_valid(rec["node"]) and rec["shape"] != null, "it stands in the world, and stops you")
	# It stops a walk.
	_put(g, w0 + Vector2i(0, 2))
	await _frames(2)
	var y0: float = g.player.global_position.y
	g.player.input.move = Vector2(0, -1)
	await _frames(50)
	g.player.input.move = Vector2.ZERO
	_check(g.player.global_position.y > (w0.y + 1) * TILE - 4.0 and g.player.global_position.y < y0 - 8.0, "walking up into it, you stop at its foot (%.0f, the tile ends at %.0f)" % [g.player.global_position.y, (w0.y + 1) * TILE])
	_put(g, s + Vector2i(4, 6))
	# Taken down with the Builder's Tool.
	_check(_strike(g, w0) and not b.walls.has(Build.key(w0)) and bag.count("wall_wood") == 6 and not g.map.walled.has(Build.key(w0)) and b.clear(w0), "the Builder's Tool takes it down with one blow, and the piece comes back")
	_check(not _strike(g, w0), "there is nothing left to strike there")
	# A door: a wall each side.
	var d0 := s + Vector2i(4, 3)
	_check(not _build(g, "door_wood", d0) or bag.count("door_wood") == 0, "(no door in the inventory yet)")
	bag.add("door_wood", 2)
	_check(not _build(g, "door_wood", d0) and b.why_not("door_wood", d0) == "Needs a wall each side", "a door cannot stand alone: it needs a wall each side")
	_check(_build(g, "wall_wood", d0 + Vector2i(-1, 0)) and _build(g, "wall_stone", d0 + Vector2i(1, 0)), "(a wall each side)")
	_check(_build(g, "door_wood", d0) and b.doors.has(Build.key(d0)) and not bool(b.doors[Build.key(d0)]["side"]) and int(g.map.walled[Build.key(d0)]) == Pieces.DOOR, "then it stands in the gap, facing you")
	_check(not b.clear(d0), "shut, it stops you")
	_put(g, d0 + Vector2i(0, 1))
	await _frames(3)
	_check(not b.uses[0].is_empty() and str(b.uses[0]["what"]) == "door" and str(b.uses[0]["words"]) == "Open the door", "standing by it, the button would open it")
	g.player.input.interact_pressed = true
	await _frames(1)
	g.player.input.interact_pressed = false
	await _frames(2)
	_check(bool(b.doors[Build.key(d0)]["open"]) and b.clear(d0), "pressing it opens the door, and the way is clear")
	_put(g, d0)
	await _frames(2)
	_check(not b.use_door(Build.key(d0), 0) and bool(b.doors[Build.key(d0)]["open"]), "it does not shut on somebody standing in it")
	_put(g, d0 + Vector2i(0, 1))
	await _frames(2)
	_check(b.use_door(Build.key(d0), 0) and not bool(b.doors[Build.key(d0)]["open"]), "it shuts again")
	# A door in an upright wall is seen end on.
	var d1 := s + Vector2i(7, 4)
	_check(_build(g, "wall_wood", d1 + Vector2i(0, -1)) and _build(g, "wall_wood", d1 + Vector2i(0, 1)) and _build(g, "door_wood", d1) and bool(b.doors[Build.key(d1)]["side"]), "a door between a wall above and a wall below stands end on")
	_check(_strike(g, d1) and not b.doors.has(Build.key(d1)) and bag.count("door_wood") == 1, "a door is taken down like a wall")
	# Floors: only the look.
	bag.add("floor_plank", 4)
	bag.add("floor_stone", 2)
	var f0 := s + Vector2i(1, 6)
	_check(_build(g, "floor_plank", f0) and int(g.map.laid[Build.key(f0)]) == Pieces.WOOD and b.clear(f0) and b.floored(f0), "a plank floor is laid; the tile is as open as before")
	_check(not _build(g, "floor_plank", f0), "not the same floor twice")
	_check(_build(g, "floor_stone", f0) and int(g.map.laid[Build.key(f0)]) == Pieces.STONE and bag.count("floor_plank") == 4, "a stone floor laid over it gives the planks back")
	_check(_build(g, "floor_plank", s + Vector2i(4, 6)), "a floor can be laid under your own feet")
	# The lantern (anywhere since version 173: tests/highlands_dark.gd); furniture.
	bag.add("tin_lantern", 2)
	bag.add("table", 1)
	bag.add("chair", 2)
	bag.add("bed", 1)
	bag.add("bedroll", 1)
	_check(_build(g, "tin_lantern", s + Vector2i(1, 5)) and b.things.has(Build.key(s + Vector2i(1, 5))), "a tin lantern stands on bare grass")
	_check(_build(g, "tin_lantern", f0) and b.things.has(Build.key(f0)), "and on a floor")
	var t0 := s + Vector2i(1, 1)
	_check(_build(g, "table", t0) and b.taken.get(Build.key(t0 + Vector2i(1, 0))) == Build.key(t0), "a table takes two tiles")
	_check(not _build(g, "chair", t0 + Vector2i(1, 0)), "nothing else goes where it stands")
	_check(_build(g, "chair", t0 + Vector2i(2, 0)) and int(b.things[Build.key(t0 + Vector2i(2, 0))]["v"]) == 0, "a chair, facing you when it is above you")
	_put(g, s + Vector2i(6, 0))
	await _frames(2)
	_check(_build(g, "chair", s + Vector2i(6, 1)) and int(b.things[Build.key(s + Vector2i(6, 1))]["v"]) == 1, "and its back to you when it is below you")
	_put(g, s + Vector2i(4, 6))
	await _frames(2)
	var bed0 := s + Vector2i(8, 6)
	_check(_build(g, "bed", bed0) and b.taken.has(Build.key(bed0 + Vector2i(0, 1))), "a bed takes two tiles, head to foot")
	_check(_build(g, "bedroll", s + Vector2i(6, 6)), "a bedroll lies on the ground")
	await _frames(3)
	_check(b.things[Build.key(s + Vector2i(6, 6))]["node"].get_parent() == b.flat and b.things[Build.key(bed0)]["node"].get_parent() == g.world, "the bedroll lies under everybody; the bed stands among them")
	if g.foes != null and g.foes.nav != null:
		_check(g.foes.nav.blocked.has(Build.key(t0)) and g.foes.nav.blocked.has(Build.key(bed0)) and not g.foes.nav.blocked.has(Build.key(s + Vector2i(6, 6))), "the enemies' way-finding goes round the table and the bed, not the bedroll")
	_put(g, s + Vector2i(2, 3))
	await _frames(2)
	_check(_strike(g, t0 + Vector2i(1, 0)) and not b.things.has(Build.key(t0)) and not b.taken.has(Build.key(t0 + Vector2i(1, 0))) and bag.count("table") == 1, "struck on either of its tiles, the table comes back whole")
	if g.foes != null and g.foes.nav != null:
		_check(not g.foes.nav.blocked.has(Build.key(t0)), "and the way is open again")
	# Held down, the button builds on as the aim moves (walls and floors).
	_put(g, s + Vector2i(4, 6))
	await _frames(2)
	g.tools.put_on(0, "floor_plank", Tools.FIRST_ITEM)
	g.tools._choose(0, Tools.FIRST_ITEM)
	var had: int = bag.count("floor_plank")
	b.aim_at[0] = s + Vector2i(3, 7)
	_check(g.tools.use(0), "(a floor)")
	g.player.input.attack_held = true
	b.aim_at[0] = s + Vector2i(4, 7)
	await _frames(3)
	b.aim_at[0] = s + Vector2i(5, 7)
	await _frames(3)
	g.player.input.attack_held = false
	await _frames(2)
	_check(g.map.laid.has(Build.key(s + Vector2i(4, 7))) and g.map.laid.has(Build.key(s + Vector2i(5, 7))) and bag.count("floor_plank") == had - 3, "with the button held, a floor is laid on each tile the aim moves to (%d used)" % (had - bag.count("floor_plank")))
	# No building by the cave's door, nor in the Scrapyard.
	_check(b.why_not("wall_wood", g.map.mouth + Vector2i(0, 1)) == "Not by the door", "nothing is built in the cave's doorway")
	if g.crown_plan.get("yard") is Rect2i:
		var yard: Rect2i = g.crown_plan["yard"]
		_check(b._zone(yard.position + yard.size / 2) != "" and b._zone(yard.position - Vector2i(2, 2)) == "Not in the Scrapyard" and b._zone(yard.position - Vector2i(4, 4)) != "Not in the Scrapyard",
			"nor in the Scrapyard, nor within two tiles of it (\"%s\" in its middle)" % b._zone(yard.position + yard.size / 2))
	# Nor on what the named places need (version 143): the Hound Den's mouth, a buried cache, the cellar's doorstep.
	if g.den != null and g.den.plan.get("mouth") is Vector2i:
		var den_mouth: Vector2i = g.den.plan["mouth"]
		_check(b.why_not("wall_wood", den_mouth) == "Not here" and b.why_not("wall_wood", den_mouth + Vector2i(0, 1)) == "Not here", "nor in the Hound Den's mouth")
	if g.den != null and g.den.nib != null and not g.den.nib.caches.is_empty():
		var hole: Dictionary = g.den.nib.caches[0]
		_check(b.why_not("wall_wood", hole["tile"]) == "Not here" and b.why_not("floor_plank", hole["tile"]) == "Not here", "nor over a cache nobody has dug up")
		hole["state"] = "dug"
		_check(b._zone(hole["tile"]) == "", "dug up, the ground is anybody's")
		hole["state"] = ""
	if g.gorge != null and g.gorge.ok():
		var bell: Vector2i = g.gorge.plan["bells"][0]["tile"]
		_check(b.why_not("wall_wood", bell) == "Not here" and b.why_not("wall_wood", g.gorge.plan["great"]) == "Not here"
			and b.why_not("floor_plank", g.gorge.plan["alcove"]["front"]) == "Not here", "nor by a bell of Echo Gorge, or before its alcove")
	if g.watchpost != null and g.watchpost.ok():
		var step := Vector2i((g.watchpost.door_at() / TILE).floor())
		_check(b.why_not("wall_wood", step + Vector2i(0, 1)) == "Not here", "nor on the step of the Watchpost's cellar door")
		# (Not every land has room for the cellar: there the ground is anybody's, and what comes after it is still asked. Version 155.)
		var cellar: Dictionary = g.watchpost.plan["cellar"]
		g.watchpost.plan["cellar"] = {"ok": false}
		_check(not b._of_places(step + Vector2i(0, 1)) and b._of_places(g.waystone_plan[0]["tile"]), "where the Watchpost has no cellar the other places are still kept clear")
		g.watchpost.plan["cellar"] = cellar
	b.aim_at.clear()
	await _leave(g)


# --- Rock: walls on it, torches, a dug tunnel ----------------------------------------------------

## How many of a thing player one has, in the inventory and lying on the ground.
func _have(g, id: String) -> int:
	var n: int = g.tools.bag_of(0).count(id)
	for d in g.loot.drops.lying:
		if str(d["item"]) == id:
			n += int(d["n"])
	return n


func _lum(c: Color) -> float:
	return c.r * 0.3 + c.g * 0.59 + c.b * 0.11


func _rock_and_light() -> void:
	var g = _game(424242)
	await _frames(6)
	var b = g.homes
	var r := _face(g)
	_check(r.x >= 0, "(a rock face to work on near the cave: %s)" % str(r))
	if r.x < 0:
		await _leave(g)
		return
	var bag = g.tools.bag_of(0)
	bag.add("wall_wood", 4)
	bag.add("wall_stone", 2)
	bag.add("wall_torch", 6)
	_put(g, r + Vector2i(0, 1))
	await _frames(3)
	# A wall on standing rock.
	var dug0: int = g.map.dug.size()
	_check(_build(g, "wall_wood", r) and int(g.map.clad[Build.key(r)]) == Pieces.WOOD and bag.count("wall_wood") == 3, "a wall is built on standing rock too")
	_check(g.map.is_rock(r.x, r.y) and not g.map.walkable(r.x, r.y) and g.map.dug.size() == dug0 and not b.walls.has(Build.key(r)), "the rock is still rock: no room is made, nothing is dug, no wall stands")
	_check(not _build(g, "wall_wood", r) and b.why_not("wall_wood", r) == "Something is here", "not the same wall twice")
	_check(_build(g, "wall_stone", r) and int(g.map.clad[Build.key(r)]) == Pieces.STONE and bag.count("wall_wood") == 4, "stone over wood gives the wood back")
	_check(b.why_not("wall_wood", r + Vector2i(0, -2)) == "No open side", "no wall goes on rock with rock all round it (nobody would see it)")
	var keep_ok := true
	for k in g.map.keeps:
		var kr: Rect2i = k
		var kt := kr.position + kr.size / 2
		if g.map.is_rock(kt.x, kt.y):
			keep_ok = keep_ok and b.why_not("wall_wood", kt) != ""
	_check(keep_ok, "rock that is kept for good takes no wall")
	_check(_strike(g, r) and not g.map.clad.has(Build.key(r)) and bag.count("wall_stone") == 2 and g.map.is_rock(r.x, r.y), "the Builder's Tool takes the wall off and gives it back; the rock stands")
	# A torch on bare rock: it lights the open tile it was put up from.
	LandLight.fixed = 1.0
	g.land.lights_changed()
	await _frames(20)
	var foot := (Vector2(r + Vector2i(0, 1)) + Vector2(0.5, 0.5)) * TILE
	var dark := _lum(g.land.light_at(foot))
	var lamps0: int = g.map.lamps.size()
	_check(_build(g, "wall_torch", r) and b.torches.has(Build.key(r) * 4 + 2) and bag.count("wall_torch") == 5, "a wall torch hangs on bare rock, on the side you put it up from (the south)")
	await _frames(20)
	var mine: Array = b.lamps_put
	_check(mine.size() == 1 and g.map.lamps.size() == lamps0 + 1 and g.map.lamps.has(mine[0]) and g.map.frozen().lamps_in(r.x / 16, (r.y + 1) / 16).has(mine[0]), "it is one of the land's lamps, like a lantern post (the painter sees it)")
	if mine.size() == 1:
		var at := Vector2(float(mine[0]["x"]), float(mine[0]["y"]))
		_check(Vector2i((at / 16.0).floor()) == r + Vector2i(0, 1), "the light comes from the open tile, not from inside the rock (%s)" % str(at / 16.0))
	var lit := _lum(g.land.light_at(foot))
	var far := _lum(g.land.light_at(foot + Vector2(0, 7.0 * TILE)))
	_check(lit > dark + 0.15, "at night the ground under it is lit (%.2f, without it %.2f)" % [lit, dark])
	# It fades: no step along the way out.
	var step := 0.0
	var last := lit
	for n in range(1, 57):
		var v := _lum(g.land.light_at(foot + Vector2(0, float(n) * 4.0)))
		step = maxf(step, absf(v - last))
		last = v
	_check(step < 0.12 and last <= lit, "and the light falls away softly, never cut off (the biggest step in 4 world units: %.3f; far off %.2f)" % [step, far])
	_check(not _build(g, "wall_torch", r), "not a second torch on the same side")
	# Digging the rock behind it drops the torch (and a wall) as things on the ground.
	_check(_build(g, "wall_wood", r) and g.map.clad.has(Build.key(r)), "(a wall on it again, the torch still there)")
	g.map.dig(r.x, r.y)
	g.land.changed(r)
	g.dug_at(r)
	await _frames(3)
	_check(not g.map.clad.has(Build.key(r)) and b.torches.is_empty() and b.lamps_put.is_empty() and g.map.lamps.size() == lamps0, "the rock dug out from behind them, the wall and the torch are gone from it, and its light with them")
	_check(_have(g, "wall_torch") == 6 and _have(g, "wall_wood") == 4 and _have(g, "wall_stone") == 2, "and both lie on the ground to pick up, or are picked up already: nothing is lost (%d torches, %d wooden walls)" % [_have(g, "wall_torch"), _have(g, "wall_wood")])
	# A tunnel dug into the hill, lit by a torch on its bare wall.
	for n in [1, 2]:
		g.map.dig(r.x, r.y - n)
		g.land.changed(r + Vector2i(0, -n))
		g.dug_at(r + Vector2i(0, -n))
	_put(g, r + Vector2i(0, -1))
	await _frames(30)
	var deep := (Vector2(r + Vector2i(0, -2)) + Vector2(0.5, 0.5)) * TILE
	var before := _lum(g.land.light_at(deep))
	_check(_build(g, "wall_torch", r + Vector2i(1, -2)), "a torch goes up on the bare wall of a tunnel you dug")
	await _frames(30)
	var after := _lum(g.land.light_at(deep))
	_check(b.torches.has(Build.key(r + Vector2i(1, -2)) * 4 + 3) and after > before + 0.15, "it hangs on the side the tunnel is on (the west), and the tunnel is lit: %.2f, before %.2f" % [after, before])
	_check(_build(g, "wall_torch", r + Vector2i(0, -3)) and b.torches.has(Build.key(r + Vector2i(0, -3)) * 4 + 2), "another on the tunnel's end wall, facing down it")
	_check(_strike(g, r + Vector2i(0, -3)) and _have(g, "wall_torch") == 5 and b.torches.size() == 1, "the Builder's Tool takes a torch off the rock, and it comes back")
	# A torch on a built wall goes with the wall.
	var s := _site(g, 5, 5)
	if s.x >= 0:
		_put(g, s + Vector2i(2, 3))
		await _frames(2)
		_check(_build(g, "wall_wood", s + Vector2i(2, 1)) and _build(g, "wall_torch", s + Vector2i(2, 1)) and b.torches.has(Build.key(s + Vector2i(2, 1)) * 4 + 2), "a torch hangs on a built wall")
		var n0: int = bag.count("wall_torch")
		_check(_strike(g, s + Vector2i(2, 1)) and b.torches.has(Build.key(s + Vector2i(2, 1)) * 4 + 2) == false and bag.count("wall_torch") == n0 + 1 and b.walls.has(Build.key(s + Vector2i(2, 1))), "struck, the torch comes off first; the wall still stands")
		_check(_build(g, "wall_torch", s + Vector2i(2, 1)) and _strike(g, s + Vector2i(2, 1)) and _strike(g, s + Vector2i(2, 1)) and not b.walls.has(Build.key(s + Vector2i(2, 1))) and b.torches.size() == 1, "then the wall")
	LandLight.fixed = -1.0
	b.aim_at.clear()
	await _leave(g)


# --- A room, and sleeping ------------------------------------------------------------------------

## Walls round a block of `inside` by `inside` tiles whose top left corner (of the walls) is `s`, with a door in the
## middle of its bottom wall.
func _walls_round(g, s: Vector2i, inside: int, door := true) -> void:
	var b = g.homes
	var n := inside + 2
	for i in n:
		for t in [s + Vector2i(i, 0), s + Vector2i(i, n - 1), s + Vector2i(0, i), s + Vector2i(n - 1, i)]:
			if not b.walls.has(Build.key(t)) and not (door and t == s + Vector2i(n / 2, n - 1)):
				b.put("wall_wood", t, LandMap.NOWHERE, 0, -1, true)
	if door:
		b.put("door_wood", s + Vector2i(n / 2, n - 1), LandMap.NOWHERE, 0, -1, true)


func _room() -> void:
	var g = _game(424242)
	await _frames(6)
	var b = g.homes
	var s := _site(g, 9, 9)
	_check(s.x >= 0, "(room for a house near the cave: %s)" % str(s))
	if s.x < 0:
		await _leave(g)
		return
	var bag = g.tools.bag_of(0)
	var mid := s + Vector2i(4, 4)
	_put(g, mid)
	await _frames(3)
	_check(not bool(b.room_at(mid)["ok"]) and str(b.room_at(mid)["why"]) == "Not a closed room", "open land is not a room")
	_walls_round(g, s, 6, false)
	var room: Dictionary = b.room_at(mid)
	_check(bool(room["closed"]) and (room["tiles"] as Dictionary).size() == 36 and not bool(room["ok"]) and str(room["why"]) == "The room needs a door", "walled in all round, it is a closed room of 36 tiles, and wants a door")
	var door := s + Vector2i(4, 7)
	b.take_down({"what": "wall", "k": Build.key(door), "tile": door})
	_check(not bool(b.room_at(mid)["closed"]), "a gap in the wall, and it is no room at all")
	_check(b.put("door_wood", door) == "" and str(b.room_at(mid)["why"]) == "The room needs a light", "a door in the gap: now it wants a light")
	b.use_door(Build.key(door), -1)
	_check(bool(b.room_at(mid)["closed"]) and bool(b.room_at(mid)["door"]), "an open door is still the room's door")
	b.use_door(Build.key(door), -1)
	_check(b.put("wall_torch", s + Vector2i(4, 0), mid) == "" and bool(b.room_at(mid)["ok"]), "a torch on the wall inside, and the room is finished")
	_check(not bool(b.room_at(s + Vector2i(4, 8))["ok"]), "the ground outside the door is not in it")
	# A torch outside does not light the room; a lantern inside does.
	b.take_down({"what": "torch", "k": Build.key(s + Vector2i(4, 0)) * 4 + 2, "tile": s + Vector2i(4, 0)})
	_check(b.put("wall_torch", s + Vector2i(4, 0), s + Vector2i(4, -1)) == "" and b.torches.has(Build.key(s + Vector2i(4, 0)) * 4 + 0) and not bool(b.room_at(mid)["light"]), "a torch on the wall's outside lights no room")
	b.put("floor_plank", s + Vector2i(1, 1))
	_check(b.put("tin_lantern", s + Vector2i(1, 1)) == "" and bool(b.room_at(mid)["ok"]), "a tin lantern on a floor inside does")
	# Sleeping.
	_check(b.put("bed", s + Vector2i(6, 1)) == "" and b.put("bedroll", s + Vector2i(2, 4)) == "", "(a bed and a bedroll in it)")
	_check(bool(b.room_at(mid)["ok"]) and (b.room_at(mid)["tiles"] as Dictionary).size() == 36, "furniture does not make the room smaller")
	g.player.hp = 10.0
	_check(b.sleep(0, Build.key(s + Vector2i(6, 1))) == "" and g.player.hp == g.player.max_hp and float(b.rested[0]) == 480.0, "sleeping in the bed: full health, and Rested for eight minutes")
	_check(b.sleep(0, Build.key(s + Vector2i(2, 4))) == "" and float(b.rested[0]) == 240.0, "the bedroll: Rested for four")
	g.player.hp = g.player.max_hp * 0.5
	await _frames(120)
	_check(g.player.hp > g.player.max_hp * 0.5 + g.player.max_hp * Build.RESTED_HEAL * 1.5 and float(b.rested[0]) < 239.0, "Rested, health comes back slowly (%.1f of %.0f after two seconds)" % [g.player.hp, g.player.max_hp])
	_put(g, s + Vector2i(6, 3))
	await _frames(3)
	_check(not b.uses[0].is_empty() and str(b.uses[0]["what"]) == "sleep", "standing at the bed's foot, the button would sleep")
	# A smaller room is closed but not a home.
	var s2 := _site(g, 7, 7, [s])
	if s2.x >= 0:
		_walls_round(g, s2, 5)
		b.put("wall_torch", s2 + Vector2i(3, 0), s2 + Vector2i(3, 3))
		b.put("bedroll", s2 + Vector2i(1, 1))
		var small: Dictionary = b.room_at(s2 + Vector2i(3, 3))
		_check(bool(small["closed"]) and bool(small["door"]) and bool(small["light"]) and not bool(small["ok"]) and str(small["why"]).begins_with("Too small"), "five by five inside is too small to finish (%s)" % str(small["why"]))
		_check(b.sleep(0, Build.key(s2 + Vector2i(1, 1))).begins_with("Too small"), "and nobody sleeps there")
	b.aim_at.clear()
	await _leave(g)


# --- A closed house at night, behind its walls, and a chest in it ---------------------------------

func _closed_house() -> void:
	var g = _game(424242)
	await _frames(6)
	var b = g.homes
	var s := _site(g, 9, 11)
	_check(s.x >= 0, "(room for a house: %s)" % str(s))
	if s.x < 0:
		await _leave(g)
		return
	var bag = g.tools.bag_of(0)
	_put(g, s + Vector2i(4, 4))
	LandLight.fixed = 1.0
	g.land.lights_changed()
	await _frames(20)
	# The points looked at: two tiles inside each wall, and the same way just outside it.
	var mid := (Vector2(s) + Vector2(4.5, 4.0)) * TILE
	var out := {"west": Vector2(s) + Vector2(-0.4, 3.5), "east": Vector2(s) + Vector2(8.4, 3.5), "south": Vector2(s) + Vector2(2.5, 8.4)}
	var bare := {}
	for side in out:
		bare[side] = _lum(g.land.light_at((out[side] as Vector2) * TILE))
	_walls_round(g, s, 6)
	# Lanterns by the west, east and south walls.
	for t in [Vector2i(1, 3), Vector2i(6, 3), Vector2i(2, 6), Vector2i(4, 6)]:
		b.put("floor_plank", s + t)
		b.put("tin_lantern", s + t)
	await _frames(40)
	var dark := true
	var says := ""
	for side in out:
		var v := _lum(g.land.light_at((out[side] as Vector2) * TILE))
		dark = dark and v < float(bare[side]) + 0.04
		says += "%s %.2f (%.2f with no house) " % [side, v, bare[side]]
	_check(dark, "a closed house keeps its light in at night: just outside, %s" % says)
	_check(_lum(g.land.light_at((Vector2(s) + Vector2(2.5, 3.5)) * TILE)) > float(bare["west"]) + 0.2, "and is lit inside")
	# Across the wall it dies away softly, never cut off.
	var step := 0.0
	var last := _lum(g.land.light_at((Vector2(s) + Vector2(1.5, 3.5)) * TILE))
	for n in range(1, 41):
		var v := _lum(g.land.light_at((Vector2(s) + Vector2(1.5, 3.5)) * TILE - Vector2(float(n) * 2.0, 0)))
		step = maxf(step, absf(v - last))
		last = v
	_check(step < 0.09, "it fades across the wall (the biggest step in 2 world units: %.3f)" % step)
	var door := Build.key(s + Vector2i(4, 7))
	var doorstep := (Vector2(s) + Vector2(4.5, 8.3)) * TILE
	var shut := _lum(g.land.light_at(doorstep))
	b.use_door(door)
	await _frames(3)
	var wide := _lum(g.land.light_at(doorstep))
	_check(wide > shut + 0.1, "an open door lets it out (%.2f on the doorstep, %.2f with it shut)" % [wide, shut])
	b.use_door(door)
	await _frames(3)
	_check(absf(_lum(g.land.light_at(doorstep)) - shut) < 0.01, "and shut again it does not")
	# A picture painted afresh knows it from its first frame.
	var ck: int = g.land.chunks.keys()[0]
	for key in g.land.chunks:
		if (g.land.chunks[key]["at"] as Vector2i) == (s + Vector2i(0, 3)) / 16:
			ck = key
	var c: Dictionary = g.land.chunks[ck]
	var made: Array = g.land.paint_one(g.map.frozen(), c["at"].x, c["at"].y)
	g.land._show(ck, made[0], made[1], int(c.get("ask", 0)) + 1)
	b._light_kept()
	_check((c["light"]["stops"] as PackedByteArray).count(1) > 0 and is_equal_approx((c["light"]["tiles"] as Image).get_pixel(8 + posmod(s.x, 16), 8 + posmod(s.y + 3, 16)).a, 0.0 if c["at"] == s / 16 else (c["light"]["tiles"] as Image).get_pixel(8 + posmod(s.x, 16), 8 + posmod(s.y + 3, 16)).a), "a chunk painted again is given its walls at once")
	LandLight.fixed = -1.0
	# A built wall takes a light whole across its own 5.5 pixel bar (30 December): all of it reaches the bar, none gets past.
	var one := PackedByteArray()
	one.resize(LandLight.W * LandLight.W)
	for j in LandLight.W:
		one[j * LandLight.W + LandLight.PADT + 6] = 1
	var none := PackedByteArray()
	none.resize(one.size())
	var way := func(x: float) -> float: return LandLight.past_rock(none, Vector2(40, 40), Vector2(x, 40), one)
	_check(is_equal_approx(way.call(100.9), 1.0) and way.call(104.0) > 0.3 and way.call(104.0) < 0.7 and way.call(106.6) == 0.0 and way.call(120.0) == 0.0, "a wall takes a light across its own width (%.2f, %.2f, %.2f)" % [way.call(100.9), way.call(104.0), way.call(106.6)])
	# Behind the south wall: it fades, with nobody there it is whole.
	var south := Build.key(s + Vector2i(2, 7))
	var far := Build.key(s + Vector2i(7, 7))
	_put(g, s + Vector2i(2, 6))
	g.player.global_position = (Vector2(s) + Vector2(2.5, 6.6)) * TILE
	await _frames(30)
	_check(b.walls[south]["node"].modulate.a < 0.45 and b.walls[far]["node"].modulate.a == 1.0, "a wall you stand behind fades (%.2f), one further off does not" % b.walls[south]["node"].modulate.a)
	_put(g, s + Vector2i(2, 9))
	await _frames(30)
	_check(b.walls[south]["node"].modulate.a == 1.0 and b._faded.is_empty(), "and in front of it it is whole again")
	# A chest from the workbench stands on a floor of yours, and not where something of yours stands.
	bag.add("wood", 8)
	bag.add("tin_bar", 1)
	_check(g.stations.make(0, "chest") == "" and bag.count("chest") == 1 and bag.count("wood") == 0 and bag.count("tin_bar") == 0, "8 wood and a tin bar make a chest")
	_check(g.loot._room_for(s + Vector2i(1, 3)) == "Something is here" and g.loot._room_for(s + Vector2i(0, 3)) != "", "it cannot stand on a lantern or in a wall")
	Loot.STORE_REACH = 0.0
	_put(g, s + Vector2i(4, 4))
	g.player.face_dir = Vector2.RIGHT
	b.aim_at[0] = s + Vector2i(5, 4)
	_check(g.loot.put_down(0) == "Only at your base", "far from the cave it does not stand on open ground")
	b.put("floor_plank", s + Vector2i(5, 4))
	var n0: int = g.loot.chests.size()
	_check(g.loot.put_down(0) == "" and g.loot.chests.size() == n0 + 1 and g.loot.is_store(n0), "but it does on a floor you laid")
	_check(b.why_not("wall_wood", s + Vector2i(5, 4)) != "", "and nothing is built on top of it")
	Loot.STORE_REACH = 24.0
	b.aim_at.clear()
	await _leave(g)


# --- The stations the player makes -----------------------------------------------------------------

func _made_stations() -> void:
	var g = _game(424242)
	await _frames(6)
	var b = g.homes
	var st = g.stations
	var bag = g.tools.bag_of(0)
	var s := _site(g, 7, 5)
	_check(s.x >= 0 and st != null, "(room for stations: %s)" % str(s))
	if s.x < 0 or st == null:
		await _leave(g)
		return
	_put(g, s + Vector2i(3, 3))
	await _frames(3)
	# By hand, with the Builder's Tool out.
	g.tools.hold_tool(0, "mallet")
	await _frames(3)
	_check(not b.uses[0].is_empty() and str(b.uses[0]["what"]) == "hand", "with the Builder's Tool in hand, the button makes by hand")
	g.player.input.interact_pressed = true
	await _frames(1)
	g.player.input.interact_pressed = false
	await _frames(2)
	_check(st.screen.is_open and st.screen.kind == "hand" and st.keys_for("hand", 0) == ["workbench"], "its screen lists the workbench")
	_check(st.why_not(0, "workbench") != "", "which cannot be made from nothing")
	bag.add("wood", 40)
	bag.add("stone", 40)
	_check(st.make(0, "workbench") == "" and bag.count("workbench") == 1 and bag.count("wood") == 30 and bag.count("stone") == 35, "10 wood and 5 stone make it")
	st.screen.close()
	await _frames(3)
	var spots0: int = st.spots.size()
	var w := s + Vector2i(2, 1)
	_check(_build(g, "workbench", w) and b.benches.has(Build.key(w)) and bag.count("workbench") == 0, "the workbench is stood from the bar")
	await _frames(4)
	_check(st.spots.size() == spots0 + 1 and bool(b.benches[Build.key(w)]["spot"].get("built", false)), "it is one of the land's stations")
	_put(g, w + Vector2i(0, 1))
	await _frames(3)
	_check(not b.uses[0].is_empty() and str(b.uses[0]["what"]) == "station", "standing by it, the button uses it")
	g.tools.hold_weapon(0)
	g.player.input.interact_pressed = true
	await _frames(1)
	g.player.input.interact_pressed = false
	await _frames(2)
	_check(st.screen.is_open and st.screen.kind == "workbench" and st.screen.pages().size() == 2, "its screen opens, with its two pages")
	_check(st.make(0, "wall_wood") == "" and bag.count("wall_wood") == 4 and bag.count("wood") == 28, "2 wood make four wooden walls")
	_check(st.make(0, "smelter") == "" and bag.count("smelter") == 1, "the smelter is made at it")
	st.screen.close()
	await _frames(3)
	# Wood is the smelter's fuel.
	bag.take("wood", bag.count("wood"))
	bag.add("tin_ore", 4)
	_check(st.why_not(0, "tin_bar").begins_with("It needs fuel"), "the smelter wants fuel: \"%s\"" % st.why_not(0, "tin_bar"))
	bag.add("wood", 1)
	_check(st.make(0, "tin_bar") == "" and bag.count("wood") == 0 and bag.count("tin_bar") == 1 and bag.count("tin_ore") == 2, "a piece of wood is burned for each bar")
	# Taken down, it comes back.
	_put(g, s + Vector2i(3, 3))
	await _frames(2)
	_check(_strike(g, w) and b.benches.is_empty() and bag.count("workbench") == 1 and st.spots.size() == spots0, "the Builder's Tool takes the workbench up again")
	_check(st.spots.size() == 3 or Build.TEST_STATIONS == 0, "the three test stations still stand (the lab can open a world without them)")
	b.aim_at.clear()
	await _leave(g)
	# The lab's switch: a world without the test stations.
	Build.TEST_STATIONS = 0
	g = _game(424242)
	await _frames(6)
	_check(g.stations == null or g.stations.spots.is_empty(), "with the lab's switch at 0, a world opens without the three test stations")
	Build.TEST_STATIONS = 1
	await _leave(g)


# --- Version 172: whole outlines, tables, raw stone, the ground ------------------------------------

## A piece's outline is every tile it takes; it goes one tile from you and never on anything.
func _whole() -> void:
	var g = _game(424242)
	await _frames(6)
	var b = g.homes
	var s := _site(g, 9, 9)
	var me := s + Vector2i(4, 4)
	_put(g, me)
	await _frames(3)
	_check(b.tiles_of("table", me) == [me, me + Vector2i(1, 0)] and b.tiles_of("bed", me) == [me, me + Vector2i(0, 1)] and b.tiles_of("anvil", me).size() == 3 and b.tiles_of("wall_wood", me) == [me], "a table takes two tiles, a bed two, a station three, a wall one")
	# Whichever side it is put down on, the tile pointed at is part of it, and it lies away from you.
	var all_ok := true
	for id in ["table", "bed", "bedroll", "anvil", "chair", "wall_wood", "floor_plank"]:
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(-1, -1)]:
			var t: Vector2i = b.fit(id, me + d, me)
			var tiles: Array = b.tiles_of(id, t)
			if not me + d in tiles or me in tiles or b.why_not(id, t, me) != "":
				all_ok = false
				print("      %s toward %s: %s, \"%s\"" % [id, str(d), str(tiles.map(func(o): return o - me)), b.why_not(id, t, me)])
	_check(all_ok, "whichever way you put it down, it has the tile pointed at and not yours")
	# One tile from you, whoever aims how.
	b.aim_at[0] = me + Vector2i(2, 0)
	_check(b.place(0, "wall_wood") == "Too far" and b.place(0, "table") == "Too far", "two tiles off is too far, for a wall and for a table")
	# One blocked tile stops all of it, and is the one marked.
	_check(b.put("wall_wood", me + Vector2i(2, 0)) == "", "(a wall two to the right)")
	b.aim_at[0] = me + Vector2i(1, 0)
	_check(b.why_not("table", me + Vector2i(1, 0), me) == "Something is here" and b._blocked("table", me + Vector2i(2, 0)) and not b._blocked("table", me + Vector2i(1, 0)), "a table half on a wall may not stand, and the wall's half is the red one")
	_check(b.why_not("anvil", me + Vector2i(1, 0), me) != "" and b.why_not("anvil", me + Vector2i(1, 1), me) == "", "nor a station with an end in it")
	_check(b.put("anvil", me + Vector2i(0, -2)) == "" and b.stands(me + Vector2i(-1, -2)) and b.stands(me + Vector2i(1, -2)) and b.why_not("wall_wood", me + Vector2i(1, -2)) == "Something is here", "nothing goes on the ends of a station")
	# Every piece against every other: nothing stands on anything, but a small thing on a table.
	var over: Array = []
	var at := me + Vector2i(-2, 2)
	for a in Pieces.ITEMS:
		if Pieces.kind_of(a) in ["floor", "torch", "door"]:
			continue
		b.put("floor_plank", at)
		if b.put(a, at) != "":
			over.append(a + " would not stand")
			continue
		for o in Pieces.ITEMS + ["stone"]:
			if Pieces.kind_of(o) in ["floor", "torch"]:
				continue
			var may: bool = b.why_not(o, at, me) == ""
			if may != (a == "table" and o == "tin_lantern" or Pieces.kind_of(a) == "wall" and Pieces.kind_of(o) == "wall" and a != o):
				over.append("%s on %s" % [o, a])
		b.take_down(b._built_on(at, me))
	_check(over.is_empty(), "nothing goes on top of anything else, but a lantern on a table, and one kind of wall in another's place (%s)" % str(over))
	b.put("wall_wood", at)
	_check(b.put("wall_torch", at, at + Vector2i(1, 0)) == "" and b.why_not("wall_wood", at + Vector2i(1, 0)) == "A torch hangs here", "no wall is built over a torch")
	await _leave(g)


func _tables() -> void:
	var old_root := Save.root
	_fresh_folder(ROOT)
	var where := Save.fresh(Save.WORLDS)
	where["seed"] = 424242
	var who := Save.fresh(Save.CHARACTERS)
	var g = _game(0, [who], where)
	await _frames(6)
	var b = g.homes
	var bag = g.tools.bag_of(0)
	var s := _site(g, 9, 9)
	var t := s + Vector2i(3, 3)
	_put(g, t + Vector2i(0, 1))
	await _frames(3)
	b.put("table", t)
	bag.add("tin_lantern", 3)
	var lamps0: int = b.lamps_put.size()
	_check(_build(g, "tin_lantern", t) and _build(g, "tin_lantern", t + Vector2i(1, 0)) and b.tops.size() == 2 and bag.count("tin_lantern") == 1, "a tin lantern stands on each half of a table, with no floor under it")
	_check(b.lamps_put.size() == lamps0 + 2, "and both light the land")
	_check(not _build(g, "tin_lantern", t), "not two on one half")
	_check(not _build(g, "chair", t), "and nothing bigger on a table")
	_check(_strike(g, t) and b.tops.size() == 1 and b.things.has(Build.key(t)) and bag.count("tin_lantern") == 2, "the Builder's Tool takes the lantern first")
	_check(_build(g, "tin_lantern", t), "(put back)")
	g.save_now()
	await _leave(g)
	g = _game(0, [Save.read(Save.CHARACTERS, str(who["id"]))], Save.read(Save.WORLDS, str(where["id"])))
	await _frames(6)
	b = g.homes
	bag = g.tools.bag_of(0)
	_check(b.tops.size() == 2 and b.lost == 0 and b.lamps_put.size() == lamps0 + 2, "saved with the world, they stand there and light again")
	b.take_down({"what": "thing", "k": Build.key(t), "tile": t}, 0)
	_check(b.tops.is_empty() and b.things.is_empty() and bag.count("tin_lantern") == 3 and bag.count("table") == 1 and b.lamps_put.size() == lamps0, "the table taken down gives back what stood on it")
	await _leave(g)
	Save.root = old_root


## Rock below a wall stands in front of it, half way up its face (version 173; Darren, 30 December: "you can see the top
## but not the bottom of the wall").
func _rock_in_front() -> void:
	var g = _game(424242)
	await _frames(6)
	var b = g.homes
	var s := _site(g, 9, 9)
	_put(g, s + Vector2i(4, 1))
	g.land.prime()
	g.land.settle()
	var c := (s + Vector2i(3, 3)) / 16
	var bare: Dictionary = Painted.paint(g.map.frozen(), c.x, c.y, Painter.art, Painter.sheets, null)
	for x in range(1, 7):
		b.put("wall_stone" if x < 4 else "wall_wood", s + Vector2i(x, 3), LandMap.NOWHERE, 0, -1, true)
	await _frames(20)
	_check(b.fronts.is_empty() and Front.boxes(g.map.frozen(), c.x * 16, c.y * 16, 16, 0, 0).is_empty(), "a wall on open ground has nothing in front of it")
	var saved := JSON.stringify(b.data())
	var state := JSON.stringify(b.net_state())
	var kinds: Array = range(2, 5).map(func(x): return g.map.kind(s.x + x, s.y + 4))
	for x in range(2, 5):
		g.map.fill(s.x + x, s.y + 4, LandMap.ROCK)
		g.land.changed(s + Vector2i(x, 4))
	g.land.settle()
	await _frames(30)
	g.land.settle()
	await _frames(10)
	var on: Array = b.fronts.keys().map(func(k): return Build.tile_at(k).x - s.x)
	on.sort()
	_check(on == [2, 3, 4], "rock below three walls of a run: it stands in front of those three (%s)" % str(on))
	var e := Front.edge(g.map, s.x + 3, s.y + 3)
	var mid := 0.0
	for i in Pieces.T:
		mid += float(Pieces.T - e[Front.OVER + i]) / float(Pieces.T)
	_check(absf(mid - 28.0) < 5.0, "about half way up the 56 pixel face (%.1f)" % mid)
	var side := Front.edge(g.map, s.x + 4, s.y + 3)
	_check(side[Front.OVER + 38] > side[Front.OVER + 20] + 8, "and it falls away where the rock ends")
	# The land's own picture has that rock, by the helper and without it, and the piece in front shows that picture.
	var m = g.map.frozen()
	var quick: Dictionary = Painted.paint(m, c.x, c.y, Painter.art, Painter.sheets, null)
	var had: bool = Painted.Helper.ON
	Painted.Helper.ON = false
	var slow: Dictionary = Painted.paint(m, c.x, c.y, Painter.art, Painter.sheets, null)
	Painted.Helper.ON = had
	_check(_hash(quick) == _hash(slow), "the land helper paints it the same to the byte")
	var node = b.fronts.get(Build.key(s + Vector2i(3, 3)))
	var t := s + Vector2i(3, 3)
	var ground := 0
	var img: Image = Painted.paint(m, t.x / 16, t.y / 16, Painter.art, Painter.sheets, null)["img"]
	for r: Array in node.runs:
		for y in range(int(r[2]), Pieces.T):
			for x in range(int(r[0]), int(r[0]) + int(r[1])):
				if img.get_pixel(posmod(t.x, 16) * Pieces.T + x, posmod(t.y, 16) * Pieces.T + y).a8 == 255:
					ground += 1
	_check(ground == 0, "every pixel of it is rock (%d of ground)" % ground)
	var pic = g.land.chunks[LandMap.chunk_key(t.x / 16, t.y / 16)]["sprite"]
	_check(node.tex == pic.texture and node.material == pic.material, "it shows its chunk's own picture, through its own light")
	var wall: Node2D = b.walls[Build.key(t)]["node"]
	_check(node.position.y > wall.position.y + 0.2 and node.position.y < wall.position.y + 0.4, "it is sorted between a door's leaf and a torch")
	_check(JSON.stringify(b.data()) == saved and JSON.stringify(b.net_state()) == state, "a look only: nothing of it is saved or kept in step")
	# Dug out, it is gone at once; put back as raw stone, it is there again; and it goes with its wall.
	g.map.set_kind(s.x + 3, s.y + 4, LandMap.FLOOR)
	g.land.changed(s + Vector2i(3, 4))
	b.dug(s + Vector2i(3, 4))
	await _frames(3)
	_check(not b.fronts.has(Build.key(t)), "dug out, nothing stands before the wall")
	g.map.set_kind(s.x + 3, s.y + 4, LandMap.GRASS)
	b.put("stone", s + Vector2i(3, 4))
	await _frames(3)
	g.land.settle()
	await _frames(20)
	_check(b.fronts.has(Build.key(t)), "a raw stone put down there stands before it")
	b.take_down({"what": "wall", "k": Build.key(t), "tile": t})
	await _frames(3)
	_check(not b.fronts.has(Build.key(t)), "and it goes with its wall")
	for x in range(1, 7):
		var o := s + Vector2i(x, 3)
		if b.walls.has(Build.key(o)):
			b.take_down({"what": "wall", "k": Build.key(o), "tile": o})
	for x in range(2, 5):
		g.map.set_kind(s.x + x, s.y + 4, kinds[x - 2])
	var after: Dictionary = Painted.paint(g.map.frozen(), c.x, c.y, Painter.art, Painter.sheets, null)
	_check(_hash(after) == _hash(bare), "with the walls gone the land is painted as it was")
	g.queue_free()
	await _frames(3)


func _raw_stone() -> void:
	var g = _game(424242)
	await _frames(6)
	var b = g.homes
	var bag = g.tools.bag_of(0)
	var s := _site(g, 9, 9)
	var me := s + Vector2i(4, 4)
	_put(g, me)
	await _frames(3)
	bag.add("stone", 40)
	await _frames(3)
	_check(g.tools.hotbar_slot(0, "stone") < 0, "stone never goes on the hotbar by itself")
	_check(g.tools.put_on(0, "stone", Tools.FIRST_ITEM) == Tools.FIRST_ITEM, "put there by hand, it stays")
	var t := me + Vector2i(1, 0)
	_check(_build(g, "stone", t) and g.map.kind(t.x, t.y) == LandMap.ROCK and bag.count("stone") == 39, "a stone becomes a tile of rock beside you, and one is used up")
	_check(not g.foes.nav.is_free(t) and g.map.changes().get("filled", []).size() > 0, "it stops everybody, and is saved with the land")
	_check(not b.fit("stone", me + Vector2i(1, 0), me) == LandMap.NOWHERE and b.why_not("stone", t) != "", "not twice on one tile")
	g.tools.hold_tool(0, "pickaxe")
	g.tools._break(0, {"tile": t, "kind": LandMap.ROCK, "fixed": false}, ["stone", 1])
	_check(g.map.walkable(t.x, t.y) and bag.count("stone") == 40, "mined again, it gives its stone back")
	_check(_build(g, "stone", t), "and it can go there again")
	g.tools._break(0, {"tile": t, "kind": LandMap.ROCK, "fixed": false}, ["stone", 1])
	b.put("floor_plank", t)
	_check(b.why_not("stone", t) == "Not on a floor", "not over a laid floor")
	b.take_down({"what": "floor", "k": Build.key(t), "tile": t})
	# Nobody shuts in a helper, a chest or a player who cannot dig. (A ring of walls with one gap.)
	_walls_round(g, s, 7, false)
	var gap := s + Vector2i(4, 8)
	b.take_down({"what": "wall", "k": Build.key(gap), "tile": gap})
	_check(b.why_not("stone", gap) == "", "a player with a pickaxe may wall themselves in with rock")
	var had: Dictionary = g.tools.hands[0].belt.duplicate()
	g.tools.hands[0].belt["pickaxe"] = ""
	b.touched += 1
	_check(not g.tools._has(0, 1) and b.why_not("stone", gap) == "It would shut the way", "one without a pickaxe may not")
	g.tools.hands[0].belt = had
	b.standers[Build.key(s + Vector2i(2, 2))] = true
	b.touched += 1
	_check(b.why_not("stone", gap) == "It would shut the way", "nor where a helper stands behind it")
	b.standers.erase(Build.key(s + Vector2i(2, 2)))
	b.touched += 1
	_check(b.why_not("stone", me + Vector2i(1, 1)) == "", "a rock in the open shuts nothing")
	var bad := 0
	for y in range(-6, 7):
		for x in range(-6, 7):
			var o: Vector2i = g.map.mouth + Vector2i(x, y)
			if b._zone(o) != "" and g.map.walkable(o.x, o.y) and b.why_not("stone", o) == "":
				bad += 1
	_check(bad == 0, "none by the cave's door")
	await _leave(g)


## What lies on the ground, and a full inventory.
func _on_the_ground() -> void:
	var g = _game(424242)
	await _frames(6)
	var b = g.homes
	var bag = g.tools.bag_of(0)
	var drops = g.loot.drops
	var s := _site(g, 9, 9)
	var me := s + Vector2i(4, 4)
	_put(g, me)
	await _frames(3)
	# Into and behind every built thing: what falls there lies in the open.
	b.put("wall_stone", me + Vector2i(2, 0))
	b.put("table", me + Vector2i(-3, 0))
	b.put("anvil", me + Vector2i(0, -3))
	var hid := 0
	for t in [me + Vector2i(2, 0), me + Vector2i(2, -1), me + Vector2i(-3, 0), me + Vector2i(-2, -1), me + Vector2i(1, -3), me + Vector2i(0, -4)]:
		var d: Dictionary = drops.drop("horn_mouthpiece", 1, (Vector2(t) + Vector2(0.5, 0.5)) * TILE)
		var lies: Vector2i = b.tile_of(d["at"])
		if b.stands(lies) or b.stands(lies + Vector2i(0, 1)) or not b.open(lies) or (d["at"] as Vector2).distance_to((Vector2(t) + Vector2(0.5, 0.5)) * TILE) > 150.0:
			hid += 1
		drops._lift(d)
	_check(hid == 0, "nothing falls into a wall, a table or a station, nor out of sight behind one (%d did)" % hid)
	var under: Dictionary = drops.drop("horn_mouthpiece", 1, (Vector2(me + Vector2i(1, 2)) + Vector2(0.5, 0.5)) * TILE)
	var its: Vector2i = b.tile_of(under["at"])
	b.put("wall_wood", its)
	_check(b.tile_of(under["at"]) != its and is_equal_approx((under["it"]["at"] as Vector2).x, (under["at"] as Vector2).x), "a wall built where something lies moves it aside")
	drops._lift(under)
	# By somebody who talks: the thing on the ground is what the button takes.
	var near := {"at": g.player.global_position + Vector2(4, 0), "radius": 60.0, "lift": 10.0, "text": "Talk", "can": func(_i): return true, "use": func(_i): pass}
	g.interactables.append(near)
	var gift: Dictionary = drops.drop("part:rapier~rare~bronze~5", 1, g.player.global_position + Vector2(0, 36))
	await _frames(20)
	_check(g.ui.prompts.any(func(p): return str(p["text"]).begins_with("Pick up")) and not g.ui.prompts.any(func(p): return str(p["text"]) == "Talk"), "beside somebody who talks, the button picks up what lies there")
	while bag.slots.size() < bag.cap():
		bag.slots.append(["horn_body", 1])
	await _frames(3)
	_check(g.ui.prompts.any(func(p): return str(p["text"]) == "Talk"), "with no room for it, the talk comes first")
	g.interactables.erase(near)
	drops._lift(gift)
	# A full inventory: everything still breaks, and lies there.
	var r := _face(g)
	_put(g, r + Vector2i(0, 1))
	g.tools.hold_tool(0, "pickaxe")
	for item in ["stone", "tin_ore", "wood", "granite", "heather"]:
		g.tools.won(0, item, 3, g.player.global_position + Vector2(90, 0))
	var kinds: Array = drops.lying.map(func(d): return str(d["item"]))
	_check(["stone", "tin_ore", "wood", "granite", "heather"].all(func(i): return i in kinds) and str(g.loot.said).begins_with("Your inventory is full"), "with a full inventory, what is won lies on the ground, and the screen says so (%s)" % str(kinds))
	var n0: int = drops.lying.size()
	for k in 40:
		g.tools.won(0, "stone", 1, g.player.global_position + Vector2(90 + k % 7, 0))
	_check(drops.lying.size() == n0 and drops.lying.any(func(d): return str(d["item"]) == "stone" and int(d["n"]) == 43), "a long dig leaves one pile")
	g.tools._break(0, {"tile": r, "kind": LandMap.ROCK, "fixed": false}, ["stone", 1])
	_check(g.map.walkable(r.x, r.y), "rock gives way as ever")
	var kept: Array = drops.data()
	drops.set_data(kept)
	_check(drops.lying.size() == kept.size() and drops.lying.any(func(d): return str(d["item"]) == "tin_ore" and int(d["n"]) == 3 and bool(d["walk"])), "it is saved with the world")
	bag.slots = bag.slots.slice(0, bag.slots.size() - 6)
	for d in drops.lying.duplicate():
		if bool(d["walk"]):
			g.player.global_position = d["at"]
			await _frames(3)
	_check(not drops.lying.any(func(d): return bool(d["walk"])) and bag.count("tin_ore") >= 3, "with room again, you walk over it and have it")
	await _leave(g)


# --- A controller ------------------------------------------------------------------------------------

func _controller() -> void:
	var g = _game(424242)
	await _frames(6)
	var b = g.homes
	var s := _site(g, 9, 9)
	if s.x < 0:
		await _leave(g)
		return
	var bag = g.tools.bag_of(0)
	var me := s + Vector2i(4, 4)
	_put(g, me)
	await _frames(3)
	var inp = g.player.input
	_check(not inp.uses_mouse(), "(no mouse: aiming as a controller does)")
	# No stick pushed: the tile in front of you.
	g.player.aim_dir = Vector2.RIGHT
	g.player.face_dir = Vector2.RIGHT
	inp.stick_aim = Vector2.ZERO
	_check(b.aim_tile(0) == me + Vector2i(1, 0), "with no stick pushed, the aim is the tile in front of you (%s)" % str(b.aim_tile(0) - me))
	# The right stick picks one of the eight tiles round you, however far it is pushed (version 172).
	inp.stick_aim = Vector2(0, -0.65)
	_check(b.aim_tile(0) == me + Vector2i(0, -1), "the right stick pushed a little up: the tile above")
	inp.stick_aim = Vector2(0, -1.0)
	_check(b.aim_tile(0) == me + Vector2i(0, -1), "pushed all the way: still the tile above, one from you (%s)" % str(b.aim_tile(0) - me))
	inp.stick_aim = Vector2(-1.0, 0)
	_check(b.aim_tile(0) == me + Vector2i(-1, 0), "and to the side")
	# The use button builds there; the ghost says where and whether.
	bag.add("wall_wood", 3)
	await _frames(2)
	g.tools._choose(0, g.tools.hotbar_slot(0, "wall_wood"))
	await _frames(2)
	_check(not b.aims[0].is_empty() and b.aims[0]["tile"] == me + Vector2i(-1, 0) and str(b.aims[0]["why"]) == "" and str(b.aims[0]["id"]) == "wall_wood", "with a piece in hand, its ghost shows on the tile aimed at")
	_check(g.tools.use(0) and b.walls.has(Build.key(me + Vector2i(-1, 0))), "the use button builds it there")
	await _frames(2)
	_check(str(b.aims[0].get("why", "")) != "", "aimed at it again, the ghost shows it cannot go there (\"%s\")" % str(b.aims[0].get("why", "")))
	# The Builder's Tool: the same aim; the game's own swing takes it down.
	g.tools.hold_tool(0, "mallet")
	await _frames(2)
	_check(not b.aims[0].is_empty() and b.aims[0].has("box"), "with the Builder's Tool in hand, what would come down is marked")
	var found: Dictionary = g.tools.find(g.player, g.tools.hands[0], Vector2.LEFT)
	_check(found.has("extra") and found["extra"].has("strike"), "the tool's swing finds the wall")
	inp.attack_pressed = true
	inp.attack_held = true
	await _frames(2)
	inp.attack_pressed = false
	await _frames(90)
	inp.attack_held = false
	await _frames(4)
	_check(not b.walls.has(Build.key(me + Vector2i(-1, 0))) and bag.count("wall_wood") == 3, "swung with the button, the Builder's Tool takes the wall down and gives it back")
	# Pushed all the way it reaches three tiles, and takes the first built thing on the way.
	_check(b.put("wall_wood", me + Vector2i(-2, 0)) == "" and b.target(0).get("tile") == me + Vector2i(-2, 0), "with nothing built beside you, the Builder's Tool finds the wall two tiles off")
	inp.stick_aim = Vector2.ZERO
	await _leave(g)


# --- A world built in before version 172 --------------------------------------------------------------------

## The parts of a closed 8 by 8 house without its corners, as version 170 saved them.
func _old_house(s: Vector2i, rows: Dictionary) -> void:
	for y in 8:
		for x in 8:
			if x in [0, 7] and y in [0, 7]:
				continue
			if x == 4 and y == 7:
				rows["doors"].append([s.x + x, s.y + y, 0, 0])
			elif x in [0, 7] or y in [0, 7]:
				rows["walls"].append([s.x + x, s.y + y, Pieces.STONE])
			else:
				rows["floors"].append([s.x + x, s.y + y, Pieces.WOOD])
	rows["things"].append(["tin_lantern", s.x + 2, s.y + 2, 0])


## A site for such a house with a tree or a boulder on one of its corners: [the site, the corner's tile].
func _tree_corner(g, not_near: Vector2i) -> Array:
	var b = g.homes
	var free := {}
	var is_free := func(t: Vector2i) -> bool:
		if not free.has(t):
			free[t] = b.open(t) and b._zone(t) == "" and not b._stands_on(t)
		return free[t]
	for y in range(int(g.map.spawn.y) - 70, int(g.map.spawn.y) + 70):
		for x in range(int(g.map.spawn.x) - 70, int(g.map.spawn.x) + 70):
			var tree := Vector2i(x, y)
			if Vector2(tree - not_near).length() < 20.0 or not b.open(tree) or not b._stands_on(tree) or b._zone(tree) != "":
				continue
			for corner in [Vector2i(0, 0), Vector2i(7, 0), Vector2i(0, 7), Vector2i(7, 7)]:
				var s: Vector2i = tree - corner
				var fits := true
				for n in 72:
					var t := s + Vector2i(n % 8, n / 8)
					if fits and t != tree and not is_free.call(t):
						fits = false
				if fits:
					return [s, tree]
	return [Vector2i(-1, -1), Vector2i(-1, -1)]


## The Overseer, 29 December: the coverings of an old world (walls painted flat on rock, until 171) become real walls; no closed room may open, nobody may stand in
## a wall, nothing may be lost, and rock may not be got through by putting a wall up and taking it down.
func _older_world() -> void:
	var g = _game(77)
	await _frames(6)
	var b = g.homes
	var rows := {"v": 1, "walls": [], "floors": [], "covers": [], "doors": [], "torches": [], "things": [], "stations": []}
	var house := _site(g, 9, 9)
	_old_house(house, rows)
	var tree: Array = _tree_corner(g, house)
	var by_tree: Vector2i = tree[0]
	_check(by_tree.x >= 0, "a site with a tree on a house's corner")
	_old_house(by_tree, rows)
	# Every tile of rock it could cover then (beside open ground, not kept for good, not a place's): two deep and thicker,
	# ore, granite, rock against rock that is never dug, the walls of hidden places.
	var c := Vector2i(g.map.spawn)
	var told := {"deep": 0, "ore": 0, "granite": 0, "kept": 0, "veil": 0}
	var covered := {}
	for y in range(c.y - 75, c.y + 75):
		for x in range(c.x - 75, c.x + 75):
			var t := Vector2i(x, y)
			if g.map.is_rock(x, y) and not g.map.fixed(x, y) and b._zone(t) == "" and Build.SIDES.any(func(d): return not g.map.is_rock(x + d.x, y + d.y)):
				rows["covers"].append([x, y, 1 + (x / 5 + y / 5) % 2])
				covered[t] = true
				told["ore"] += int(g.map.kind(x, y) != LandMap.ROCK)
				told["granite"] += int(g.map.granite.has(Build.key(t)))
				told["veil"] += int(g.map.veil_at(x, y) >= 0)
				told["kept"] += int(Build.SIDES.any(func(d): return g.map.is_rock(x + d.x, y + d.y) and g.map.fixed(x + d.x, y + d.y)))
	for t: Vector2i in covered:
		told["deep"] += int(covered.has(t + Vector2i(0, 1)) and covered.has(t + Vector2i(1, 0)) and covered.has(t + Vector2i(1, 1)))
	var world: Dictionary = g._world_now().duplicate(true)
	world["built"] = rows
	await _leave(g)
	g = _game(77, [], world)
	await _frames(6)
	b = g.homes
	var was: PackedByteArray = g.map.kinds.duplicate()
	_check(b.lost == 0 and rows["covers"].all(func(r): return b.clads.has(LandMap.key(int(r[0]), int(r[1]))) and int(b.clads[LandMap.key(int(r[0]), int(r[1]))]["mat"]) == int(r[2])),
		"version 170's world opens: all %d coverings are walls of their own stuff, nothing lost (%s)" % [rows["covers"].size(), told])
	_check(b.clads.keys().all(func(k): return g.map.is_rock(LandMap.tile(k).x, LandMap.tile(k).y) and not g.map.fixed(LandMap.tile(k).x, LandMap.tile(k).y)), "and every one stands on rock, that is still rock")
	_check(bool(b.room_at(house + Vector2i(4, 4))["ok"]) and b.walls.has(Build.key(house)), "a house without its corners has been given them, and is a finished room still")
	_check(bool(b.room_at(by_tree + Vector2i(4, 4))["ok"]) and not b.walls.has(Build.key(tree[1])), "one with a tree on its corner is a finished room still, the tree left as it is")
	_check(b.clear(b.tile_of(g.player.global_position)), "nobody stands in a wall")
	# A place hidden in the rock opens: the walls on what is open ground now come down as items.
	var veils := {}
	for k in b.clads:
		if g.map.veil_at(LandMap.tile(k).x, LandMap.tile(k).y) >= 0:
			veils[g.map.veil_at(LandMap.tile(k).x, LandMap.tile(k).y)] = true
	for v in veils:
		g.find_room(v)
	_check(b.clads.keys().all(func(k): return g.map.is_rock(LandMap.tile(k).x, LandMap.tile(k).y)), "a hidden place opens (%d did): no wall is left standing in its way in" % veils.size())
	was = g.map.kinds.duplicate()
	for k in b.clads.keys().slice(0, 400):
		b.take_down({"what": "cover", "k": k, "tile": b.tile_at(k)}, -1)
	_check(was == g.map.kinds, "taken down, the rock under each is what it was: nobody gets through it that way")
	await _leave(g)


# --- Saved with the world --------------------------------------------------------------------------------

## How many of an item a saved character carries.
func _have_saved(id: String, item: String) -> int:
	var n := 0
	for slot in Save.read(Save.CHARACTERS, id).get("bag", []):
		if str(slot[0]) == item:
			n += int(slot[1])
	return n


func _fresh_folder(path: String) -> void:
	for sub in ["characters", "worlds", "deleted"]:
		var dir := DirAccess.open("%s/%s" % [path, sub])
		if dir != null:
			for f in dir.get_files():
				dir.remove(f)
	Save.root = path


func _saved() -> void:
	var old_root := Save.root
	_fresh_folder(ROOT)
	var who := Save.fresh(Save.CHARACTERS)
	var where := Save.fresh(Save.WORLDS)
	where["seed"] = 424242
	# A world saved before base building: no "built" in it.
	var g = _game(0, [who], where)
	await _frames(6)
	g.save_now()
	var old := Save.read(Save.WORLDS, str(where["id"]))
	_check(old.has("built") and (old["built"] as Dictionary).get("walls") == [], "a world's save has its (empty) list of what is built")
	old.erase("built")
	await _leave(g)
	g = _game(0, [Save.read(Save.CHARACTERS, str(who["id"]))], old)
	await _frames(6)
	var b = g.homes
	_check(b != null and b.walls.is_empty() and g.map.laid.is_empty() and b.lost == 0, "a world saved before base building opens, with nothing built")
	# Build a little of everything, save, come back.
	var s := _site(g, 9, 9)
	var r := _face(g)
	_check(s.x >= 0 and r.x >= 0, "(a site and a rock face)")
	if s.x < 0 or r.x < 0:
		await _leave(g)
		Save.root = old_root
		return
	_put(g, s + Vector2i(4, 4))
	await _frames(2)
	_walls_round(g, s, 6)
	b.put("wall_stone", s + Vector2i(8, 8))
	b.put("wall_torch", s + Vector2i(4, 0), s + Vector2i(4, 4))
	for dy in range(1, 7):
		for dx in range(1, 7):
			b.put("floor_stone" if (dx + dy) % 5 == 0 else "floor_plank", s + Vector2i(dx, dy))
	b.put("tin_lantern", s + Vector2i(1, 1))
	b.put("table", s + Vector2i(3, 2))
	b.put("chair", s + Vector2i(5, 2), LandMap.NOWHERE, 1)
	b.put("bed", s + Vector2i(6, 1))
	b.put("bedroll", s + Vector2i(1, 4))
	b.use_door(Build.key(s + Vector2i(4, 7)), -1)
	b.put("wall_wood", r)
	b.put("wall_torch", r, r + Vector2i(0, 1))
	var bench := _site(g, 5, 3, [s])
	if bench.x >= 0:
		b.put("anvil", bench + Vector2i(2, 1))
	var was: Dictionary = b.data()
	_check(was["walls"].size() == 28 and was["doors"] == [[s.x + 4, s.y + 7, 1, 0]] and was["floors"].size() == 36 and was["covers"] == [[r.x, r.y, Pieces.WOOD, 0]]
			and was["torches"].size() == 2 and was["things"].size() == 5 and was["stations"].size() == (1 if bench.x >= 0 else 0), "what is built, as the save holds it: %d walls, %d floors, %d things" % [was["walls"].size(), was["floors"].size(), was["things"].size()])
	g.save_now()
	await _leave(g)
	var kept := Save.read(Save.WORLDS, str(where["id"]))
	_check(kept.get("built") is Dictionary and JSON.stringify(kept["built"]).length() > 100, "it is in the world's save, under \"built\"")
	g = _game(0, [Save.read(Save.CHARACTERS, str(who["id"]))], kept)
	await _frames(8)
	b = g.homes
	var now: Dictionary = b.data()
	var same: bool = b.lost == 0
	for key in ["walls", "floors", "covers", "doors", "torches", "things", "stations"]:
		var x: Array = (was[key] as Array).duplicate()
		var y: Array = (now[key] as Array).duplicate()
		x.sort()
		y.sort()
		if str(x) != str(y):
			same = false
			print("      %s: was %s, now %s" % [key, str(x).left(160), str(y).left(160)])
	_check(same, "played again, everything stands as it was left (nothing lost: %d)" % b.lost)
	_check(bool(b.doors[Build.key(s + Vector2i(4, 7))]["open"]) and b.clear(s + Vector2i(4, 7)), "the door is open as it was left")
	_check(int(b.things[Build.key(s + Vector2i(5, 2))]["v"]) == 1, "the chair's back is to you as it was")
	_check(bool(b.room_at(s + Vector2i(4, 4))["ok"]), "the room is still a finished room")
	_check(b.lamps_put.size() == 3 and g.map.lamps.has(b.lamps_put[0]) and g.map.lamps.has(b.lamps_put[2]), "its torch, the torch on the rock and the lantern are lit again")
	_check(int(g.map.clad.get(Build.key(r), 0)) == Pieces.WOOD and g.map.is_rock(r.x, r.y), "the rock is covered, and is rock")
	if bench.x >= 0:
		_check(g.stations.spots.size() == 4 and b.benches.has(Build.key(bench + Vector2i(2, 1))), "the anvil the player stood is one of the stations again")
	_check(not b.clear(s + Vector2i(0, 0)) and b.walls[Build.key(s)]["shape"] != null, "the walls stop you again")
	# A save that no longer fits the land: what cannot stand is left out, nothing breaks.
	await _leave(g)
	var odd: Dictionary = kept.duplicate(true)
	(odd["built"]["walls"] as Array).append([r.x, r.y - 2, 1])          # a wall in solid rock
	(odd["built"]["things"] as Array).append(["dragon", 3, 3, 0])       # no such piece
	(odd["built"]["floors"] as Array).append("nonsense")
	g = _game(0, [Save.read(Save.CHARACTERS, str(who["id"]))], odd)
	await _frames(6)
	_check(g.homes.lost == 3 and g.homes.walls.size() == 28, "a save holding what no longer fits the land opens without it (%d left out)" % g.homes.lost)
	_check(_have(g, "wall_wood") == 1 and g.built_back.ends_with("your inventory."), "and gives it back as an item (the Overseer's review): \"%s\"" % g.built_back)
	# On a land laid out again: what does not fit any more goes to the inventory, the rest to a chest by the cave.
	var inside: Array = []
	for y in range(4, 200):
		if inside.size() < 60 and g.map.is_rock(r.x, r.y - y):
			inside.append([r.x, r.y - y, 1 + y % 2])
	await _leave(g)
	odd = kept.duplicate(true)
	odd["land"] = 1
	(odd["built"]["walls"] as Array).append_array(inside)
	var me := Save.read(Save.CHARACTERS, str(who["id"]))
	g = _game(0, [me], odd)
	await _frames(6)
	var fits: int = g.homes.lost
	_check(g.relaid and fits >= inside.size() and _have(g, "wall_wood") + _have(g, "wall_stone") >= inside.size(), "a land laid out again: %d pieces do not fit it, and all are in the inventory" % fits)
	_check(Save.read(Save.WORLDS, str(where["id"]))["built"]["walls"].size() + fits >= 28 and _have_saved(str(who["id"]), "wall_wood") == _have(g, "wall_wood"), "both saves are written at once, so nothing is given back twice")
	var chests0: int = g.loot.chests.size()
	var bag = g.tools.bag_of(0)
	bag.slots.clear()                  # (no stack of a piece begun: it would take some of them in)
	while bag.slots.size() < bag.cap():
		bag.slots.append(["horn_body", 1])
	g.homes.back = {"wall_torch": 250, "table": 2}
	var said: String = g.homes.give_back()
	_check(g.loot.chests.size() == chests0 + 1 and g.loot.is_store(chests0) and said.ends_with("chest by the cave."), "with a full inventory, a chest stands by the cave: \"%s\"" % said)
	var held := {}
	for slot in g.loot.chests[-1]["slots"]:
		held[slot[0]] = int(held.get(slot[0], 0)) + int(slot[1])
	_check(held == {"wall_torch": 250, "table": 2} and Vector2((g.loot.chests[-1]["plan"]["tile"] as Vector2i) - g.map.mouth).length() < 18.0, "with every piece in it (%s)" % str(held))
	await _leave(g)
	Save.root = old_root
