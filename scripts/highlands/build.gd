extends Node2D
## BASE BUILDING (version 143). The Bible (Items doc, "Building and homes"): there is no build mode.
## Walls, floors, doors, torches, lanterns, furniture and the three stations are ITEMS (build_pieces.gd), made at the
## workbench (stations.gd), carried in the inventory, put on the bar and placed on the AIMED TILE with the use button;
## a preview shows where, red where it cannot go. The BUILDER'S TOOL (the bar's third tool, the old mallet) takes a
## placed piece down again, and it comes back as its item. Nothing is owned: anybody places, anybody takes down.
##
## What stands where:
##   walls      a wall item on OPEN ground is a thin wall (build_art.gd draws its tile; the whole tile stops you). On
##              STANDING ROCK beside open ground the same item is a COVERING: the rock stays rock (a room is no bigger
##              or smaller for it: Darren, 22 December 2026), only its look changes (build_paint.gd).
##   floors     lie on open ground, under everything (painted into the land: build_paint.gd).
##   the door   in a gap with wall or rock on both sides, left and right (seen from the front) or above and below
##              (seen end on). Use it to open or shut it. Shut, it stops everybody; the enemies never open one.
##   wall torch on a built wall, a covering or bare rock, lighting the open tile on the side it was put up from.
##   lantern    stands on any floor, dug or laid. Both are lamps of the land like its lantern posts (`_relight`): they fade as every
##              light does (Darren, 22 December: no light is ever cut off), and light a cave the players dug.
##   furniture  table (2 x 1 tiles), chair, bed (1 x 2), bedroll (1 x 2, flat). A bed or a bedroll in a FINISHED ROOM
##              can be slept in: full health and "Rested" (health comes back slowly for a while).
##   stations   a workbench, a smelter and an anvil, stood like the land's own (the three test ones are still by the
##              cave: `TEST_STATIONS`).
## A FINISHED ROOM (`room_at`): open ground closed in all round by rock, walls and doors, with a door, a light, and
## room for a square of 6 by 6 tiles inside.
##
## The land's own dictionaries (LandMap `laid`, `clad`, `walled`) hold what a paint job needs; everything is saved
## with the world under one key, "built" (`data`, `set_data`): a world saved before this has none and opens as it was.
##
## CLAUDE'S CHOICES (nobody has confirmed them; the README lists them): what each piece costs, how far you can reach,
## the door's two ways, where a torch hangs on bare rock, what Rested does, that a piece comes back to whoever took
## it down, and that built walls do not stop light.
## ALL PICTURES ARE STAND-INS (tools/new_art/cut_build.py).

const LandMap := preload("res://scripts/highlands/land_map.gd")
const Settle := preload("res://scripts/highlands/settle.gd")
const LandLight := preload("res://scripts/highlands/land_light.gd")
const Pieces := preload("res://scripts/highlands/build_pieces.gd")
const PutMove := preload("res://scripts/highlands/put_move.gd")
const BuildArt := preload("res://scripts/highlands/build_art.gd")
const BuildPaint := preload("res://scripts/highlands/build_paint.gd")
const Bag := preload("res://scripts/highlands/bag.gd")
const Painter := preload("res://scripts/highlands/land_painter.gd")
const Art := preload("res://scripts/art.gd")
const Sfx := preload("res://scripts/sfx.gd")
const Net := preload("res://scripts/net/net.gd")

const TILE := 32.0                # world units a tile
const PXU := Art.NEW_PX           # world units to one pixel of the pieces' pictures (40 to a tile)
const MAPU := Art.PIXEL           # world units to one of the map's own pixels (16 to a tile)
const SORT_BIAS := 14.0           # as the land's things: sorted by their feet, players by their middle
const SIZE := LandMap.SIZE
const GIVE := 4.0                 # a solid tile stands back this far from open ground (as the land's rock)
const SIDES := [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]      # a torch's side: north, east, south, west
const ROOM_MOST := 600            # a room is at most this many tiles (more is "outside")
const ROOM_SIDE := 6              # and holds a square this big
const FLAME_MS := 140.0
const HIDES_UP := 65.0            # a wall's face hides whoever stands less than this far up the screen from its foot ...
const HIDES_SIDE := 30.0          # ... and this far to a side of its tile's middle
const INK := Color("#f1e3c0")
const BAD := Color("#e0503a")

static var REACH := 3.5           # how many tiles away a piece can be placed or taken down
static var RESTED_HEAL := 0.004   # the share of full health that comes back each second while Rested
static var TORCH_REACH := 46.0    # a wall torch's light (the map's pixels, 16 to a tile)
static var LANTERN_REACH := 40.0  # a tin lantern's
static var LAB_KIT := 0           # the lab: 1 gives everybody the building kit (some of every piece), topped up
static var TEST_STATIONS := 1     # the lab: 0 opens a world without the three test stations by the cave mouth


## A built wall tile (or a door's lintel) in the world: its picture drawn with the light at the tile's four corners,
## so a run of walls takes the light smoothly and never in steps a tile wide.
class Wall extends Node2D:
	var tex: Texture2D
	var lift := 0.0                # how far off the ground it still is, just built (settle.gd)
	var lights := [Color.WHITE, Color.WHITE, Color.WHITE, Color.WHITE]      # the tile's top left, top right, bottom left, bottom right

	func _draw() -> void:
		if tex == null:
			return
		var w := 40.0 * PXU
		var top := -96.0 * PXU + SORT_BIAS
		var mid := top + 40.0 * PXU
		var bot := SORT_BIAS
		if lift != 0.0:
			draw_set_transform(Vector2(0, -lift))
		var k := 40.0 / 96.0
		# The top 40 rows are the tile's own ground lifted 56 px (a bar's top); under them the face, standing on the tile's bottom edge.
		draw_polygon(PackedVector2Array([Vector2(0, top), Vector2(w, top), Vector2(w, mid), Vector2(0, mid)]),
			PackedColorArray([lights[0], lights[1], lights[3], lights[2]]), PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, k), Vector2(0, k)]), tex)
		draw_polygon(PackedVector2Array([Vector2(0, mid), Vector2(w, mid), Vector2(w, bot), Vector2(0, bot)]),
			PackedColorArray([lights[2], lights[3], lights[3], lights[2]]), PackedVector2Array([Vector2(0, k), Vector2(1, k), Vector2(1, 1), Vector2(0, 1)]), tex)


## The previews, over the land.
class Ghost extends Node2D:
	var build

	func _draw() -> void:
		build._draw_ghost(self)


## The furniture's shadows, on the ground.
class Shade extends Node2D:
	var build

	func _draw() -> void:
		build._draw_shade(self)


var game                          # the Highlands scene
var map: LandMap
var land                          # land_view.gd
var tools                         # tools.gd
var players: Array = []
var world: Node2D                 # the y-sorted layer everybody stands in

var walls := {}                   # tile number -> {mat, node: Wall, shape}
var doors := {}                   # tile number -> {open, side, node: Wall or null (the lintel), leaf: Sprite2D, edge: Sprite2D or null, shape}
var torches := {}                 # host tile number * 4 + side -> {node: Sprite2D}
var things := {}                  # a thing's first tile's number -> {id, v, node, shapes: []}
var taken := {}                   # every tile a thing stands on -> its first tile's number
var benches := {}                 # a placed station's tile number -> {kind, thing: the map's entry, spot: stations.gd's}
var body: StaticBody2D
var flat: Node2D                  # what lies on the ground (the bedroll)
var shade: Shade
var ghost: Ghost
var aims: Array = []              # a player -> {} or {tile, why, id} (a piece in hand) or {tile, box} (the Builder's Tool on something)
var aim_at := {}                  # a player -> the tile they aim at, whatever their controls say (the checks and the bot)
var rested: Array = []            # a player -> seconds of Rested left
var uses: Array = []              # a player -> what the interact button would use: {} or {what, k, at, words}
var hooks: Array = []             # a player -> their entry in the game's interactables
var last_put: Array = []          # a player -> the tile they last built on with the button held
var _wait := 0.0                  # seconds until what is being built now is seen: the player bends to put it down (put_move.gd)
var _reach := 0.0                 # and how far toward the player it starts
var clock := 0.0
var lost := 0                     # pieces of a save that no longer fit the land (it was laid out again) ...
var back := {}                    # ... as items: item -> how many (give_back)
var _want := {}                   # wall tiles whose picture is to be made (again)
var _frame := 0
var lamps_put: Array = []         # the land's lamps that are ours (LandMap.stamp_lamp): one for each built light
var _lists := {}                  # chunk key -> the shown picture's light data, as last looked at (_light_kept)
var _stopped := {}                # chunk key -> the `_shut` its light was last given our walls at
var _shut := 0                    # goes up with every wall or door built, taken down, opened or shut (they stop light)
var touched := 0                  # goes up whenever something is built or taken down, or a rock is dug (a room may be another one)
var lived_in := {}                # a helper's bed: a bedroll's first tile's number -> whose it is (folk.gd). No player sleeps in it
var standers := {}                # a tile somebody lives on -> true: nothing is built there (folk.gd: Pip in his room)
var _faded := {}                  # walls and doors somebody stands behind, or did a moment ago (_see_behind)


func _ready() -> void:
	BuildPaint.load_art()
	BuildArt.load_art()
	z_index = -9                   # (its own drawing is the furniture's shadows: on the land, under everybody)
	body = StaticBody2D.new()
	body.collision_layer = 4       # as the land's rock (land_view.gd)
	body.collision_mask = 0
	add_child(body)
	shade = Shade.new()
	shade.build = self
	add_child(shade)
	flat = Node2D.new()
	add_child(flat)
	ghost = Ghost.new()
	ghost.build = self
	ghost.z_index = 48             # (over the land and everybody: 39 from here)
	add_child(ghost)


# --- Where things are ----------------------------------------------------------------------

static func tile_of(at: Vector2) -> Vector2i:
	return Vector2i(floori(at.x / TILE), floori(at.y / TILE))


static func key(t: Vector2i) -> int:
	return t.y * SIZE + t.x


static func tile_at(k: int) -> Vector2i:
	return Vector2i(k % SIZE, k / SIZE)


## Open ground somebody could stand on (no rock, no water).
func open(t: Vector2i) -> bool:
	return map.walkable(t.x, t.y)


## Open ground with nothing built on it that stops you.
func clear(t: Vector2i) -> bool:
	var k := key(t)
	return open(t) and not walls.has(k) and not (doors.has(k) and not bool(doors[k]["open"]))


func _nav():
	return game.foes.nav if game != null and "foes" in game and game.foes != null else null


## The tile player i aims at: under the mouse (no further than REACH), or on a controller the tile in front, or up to
## three tiles out the way the right stick is pushed.
func aim_tile(i: int) -> Vector2i:
	if aim_at.has(i):
		return aim_at[i]
	var p = players[i]
	var from: Vector2 = p.global_position
	var here := tile_of(from)
	var inp = p.input
	if inp != null and inp.uses_mouse():
		var d: Vector2 = p.mouse_point() - from
		if d.length() > REACH * TILE:
			d = d.normalized() * REACH * TILE
		return tile_of(from + d)
	var stick: Vector2 = inp.stick_aim if inp != null else Vector2.ZERO
	if stick.length() > 0.6:
		var t := tile_of(from + stick.normalized() * TILE * (1.0 + 2.0 * clampf((stick.length() - 0.6) / 0.35, 0.0, 1.0)))
		if t != here:
			return t
	var dir: Vector2 = p.aim_dir if p.aim_dir.length() > 0.1 else p.face_dir
	var step := Vector2i(roundi(dir.x), roundi(dir.y))
	return here + (step if step != Vector2i.ZERO else Vector2i(0, 1))


## Is anybody (a player, an enemy, an animal) standing in this tile?
func _somebody_in(t: Vector2i) -> bool:
	var box := Rect2(Vector2(t) * TILE, Vector2(TILE, TILE)).grow(-3.0)
	if world == null:
		return false
	for n in world.get_children():
		if n is CharacterBody2D and box.has_point((n as Node2D).global_position + Vector2(0, 8)):
			return true
	return false


## Why nothing may be built on this tile at all ("" if it may): the cave's door, rock locked for good, the Scrapyard.
func _zone(t: Vector2i) -> String:
	if absi(t.x - map.mouth.x) <= 1 and t.y >= map.mouth.y and t.y - map.mouth.y <= 2:
		return "Not by the door"
	# (Before the ground kept by places: the Scrapyard's is kept too, so inside it only said "Not here" until 162.)
	var plan: Dictionary = game.crown_plan if game != null and "crown_plan" in game else {}
	if plan.get("yard") is Rect2i and (plan["yard"] as Rect2i).grow(2).has_point(t):
		return "Not in the Scrapyard"
	for r in map.keeps:
		if (r as Rect2i).grow(1).has_point(t):
			return "Not here"
	return "Not here" if _of_places(t) else ""


## The ground the named places need: the Hound Den's mouth (den.gd), a buried cache nobody has dug yet (nib.gd), the step
## in front of the Watchpost's cellar door (watchpost.gd), Echo Gorge's bells and the ground before its alcove (gorge.gd),
## a waystone (waystones.gd), and what the later places say themselves (`holds`).
func _of_places(t: Vector2i) -> bool:
	var den = game.den if game != null and "den" in game else null
	if den != null and den.plan.get("mouth") is Vector2i:
		var m: Vector2i = den.plan["mouth"]
		var cols: Vector2i = den.plan.get("cols", Vector2i.ZERO)
		if t.x >= m.x + cols.x - 1 and t.x <= m.x + cols.y + 1 and absi(t.y - m.y) <= 2 or den.holds(t):
			return true
	if den != null and den.nib != null:
		for c in den.nib.caches:
			if c["tile"] == t and str(c["state"]) != "dug":
				return true
	var post = game.watchpost if game != null and "watchpost" in game else null
	if post != null and post.has_cellar():          # (not every land has room for the cellar)
		var d: Vector2 = post.door_at() / TILE
		if absi(t.x - floori(d.x)) <= 1 and absi(t.y - floori(d.y)) <= 1:
			return true
	var gorge = game.gorge if game != null and "gorge" in game else null
	if gorge != null and gorge.ok():
		var there: Array = [gorge.plan["great"], gorge.plan["alcove"]["front"]]
		for b in gorge.plan["bells"]:
			there.append(b["tile"])
		for at in there:
			if absi(t.x - int(at.x)) <= 1 and absi(t.y - int(at.y)) <= 1:
				return true
	if game != null and "waystone_plan" in game:
		for s in game.waystone_plan:
			var w: Vector2i = s["tile"]
			if absi(t.x - w.x) <= 1 and absi(t.y - w.y) <= 1:
				return true
	# (Each of these knows its own ground: Cairn Field's grid and stones, the Fault's way and altar, a keeper's page, a Forge Spark's pocket, the Wyrm's round.)
	for name in ["cairns", "fault", "pages", "stashes", "sparks", "deep", "sites", "streams", "errands"]:
		var place = game.get(name) if game != null else null
		if place != null and place.holds(t):
			return true
	return false


## Does one of the land's own things that stops you (a tree, a boulder, a stump, a cairn) stand on this tile?
func _stands_on(t: Vector2i) -> bool:
	for th in map.things_in(t.x / LandMap.CHUNK, t.y / LandMap.CHUNK):
		if int(th["x"]) / LandMap.TILE_PX == t.x and int(th["y"]) / LandMap.TILE_PX == t.y and (Painter.things.get(str(th["n"]), {}) as Dictionary).has("solid"):
			return true
	return false


## Does anything somebody built stand on this tile (a wall, a door, furniture, a station; not a floor)?
func stands(t: Vector2i) -> bool:
	var k := key(t)
	return walls.has(k) or doors.has(k) or taken.has(k) or benches.has(k)


## Why a piece cannot stand on this open tile ("" if it can). `solid`: it will stop people, so nobody may be in it.
func _free(t: Vector2i, solid: bool) -> String:
	if not open(t):
		return "No room here"
	var k := key(t)
	if stands(t):
		return "Something is here"
	if standers.has(k):
		return "Somebody is there"
	var nav = _nav()
	if nav != null and (nav.covered.has(k) or nav.blocked.has(k)):
		return "Something is in the way"
	if _stands_on(t):
		return "Something is in the way"
	if solid and _somebody_in(t):
		return "Somebody is there"
	return ""


## Which way a door would stand in this gap: Pieces.DOOR (wall or rock left and right), Pieces.SIDE_DOOR (above and
## below), or 0.
func door_way(t: Vector2i) -> int:
	var side := func(d: Vector2i) -> bool:
		var o := t + d
		return walls.has(key(o)) or map.is_rock(o.x, o.y)
	if side.call(Vector2i(-1, 0)) and side.call(Vector2i(1, 0)):
		return Pieces.DOOR
	if side.call(Vector2i(0, -1)) and side.call(Vector2i(0, 1)):
		return Pieces.SIDE_DOOR
	return 0


## Can a torch hang on this tile (a built wall, or rock, covered or bare)?
func torch_host(t: Vector2i) -> bool:
	return walls.has(key(t)) or map.is_rock(t.x, t.y)


## The side of `host` a torch put up from `from` (a tile) would light: the open side nearest to it without a torch,
## or -1.
func torch_side(host: Vector2i, from: Vector2i) -> int:
	var best := -1
	var best_d := INF
	for s in SIDES.size():
		var lit: Vector2i = host + SIDES[s]
		if not clear(lit) or torches.has(key(host) * 4 + s):
			continue
		var d := Vector2(lit - from).length()
		if d < best_d:
			best = s
			best_d = d
	return best


## Is this tile floor (dug, or laid)?
func floored(t: Vector2i) -> bool:
	return map.laid.has(key(t)) or map.kind(t.x, t.y) == LandMap.FLOOR


func _thing_tiles(id: String, t: Vector2i) -> Array:
	var size: Array = Pieces.PIECES[id].get("size", [1, 1])
	var out: Array = []
	for dy in int(size[1]):
		for dx in int(size[0]):
			out.append(t + Vector2i(dx, dy))
	return out


## Why piece `id` cannot be built on `tile` ("" if it can). `from`: the tile it is built from (a torch's side).
func why_not(id: String, tile: Vector2i, from := Vector2i(-1, -1)) -> String:
	if not Pieces.has(id) or map == null:
		return "That cannot be built"
	if not map.inside(tile.x, tile.y):
		return "Not here"
	var zone := _zone(tile)
	if zone != "":
		return zone
	var info: Dictionary = Pieces.PIECES[id]
	var k := key(tile)
	match str(info["kind"]):
		"wall":
			if map.is_rock(tile.x, tile.y):
				if map.fixed(tile.x, tile.y):
					return "Too hard to build on"
				if int(map.clad.get(k, 0)) == int(info["mat"]):
					return "Covered already"
				for d in SIDES:
					if not map.is_rock(tile.x + d.x, tile.y + d.y):
						return ""
				return "No open side"
			return _free(tile, true)
		"floor":
			if not open(tile):
				return "No room here"
			if int(map.laid.get(k, 0)) == int(info["mat"]):
				return "Floored already"
			return ""
		"door":
			var why := _free(tile, true)
			if why != "":
				return why
			return "" if door_way(tile) != 0 else "Needs a wall each side"
		"torch":
			if not torch_host(tile):
				return "Needs a wall or rock"
			if from.x < 0:
				from = tile + Vector2i(0, 1)
			return "" if torch_side(tile, from) >= 0 else "No open side"
		"thing":
			for t in _thing_tiles(id, tile):
				var why := _free(t, bool(info.get("block", false)))
				if why != "":
					return why
				if _zone(t) != "":
					return _zone(t)
			if bool(info.get("floor", false)) and not floored(tile):
				return "Needs a floor"
			return ""
		"station":
			for dx in [-1, 0, 1]:
				var why := _free(tile + Vector2i(dx, 0), dx == 0)
				if why != "":
					return why
			return ""
	return "That cannot be built"


# --- Building ------------------------------------------------------------------------------

## Player i builds the piece in their hand on the tile they aim at. "" if it was built, otherwise why not. (tools.gd
## takes it out of the inventory.)
func place(i: int, id: String) -> String:
	if i < 0 or i >= players.size() or not is_instance_valid(players[i]):
		return "Nowhere to build"
	var tile := aim_tile(i)
	var here := tile_of(players[i].global_position)
	if Vector2(tile - here).length() > REACH + 1.0:
		return "Too far"
	var v := 0
	if id == "chair":
		v = 1 if tile.y > here.y else 0          # (below you it shows its back, as you see it from behind)
	_wait = PutMove.seen_after(players[i]) if Pieces.kind_of(id) in PutMove.KINDS else 0.0
	_reach = PutMove.toward(players[i], (Vector2(tile) + Vector2(0.5, 0.5)) * TILE) if _wait > 0.0 else 0.0
	var why := put(id, tile, here, v, i)
	_wait = 0.0
	_reach = 0.0
	return why


## Builds piece `id` on `tile`. `from`: the tile it is built from; `v`: which of its pictures (a chair's back);
## `by`: who gets back what it replaces (-1: nobody). "" if built.
func put(id: String, tile: Vector2i, from := Vector2i(-1, -1), v := 0, by := -1, quiet := false) -> String:
	var why := why_not(id, tile, from)
	if why != "":
		return why
	var info: Dictionary = Pieces.PIECES[id]
	var k := key(tile)
	match str(info["kind"]):
		"wall":
			if map.is_rock(tile.x, tile.y):
				if map.clad.has(k):
					_give(by, Pieces.wall_item(int(map.clad[k])), tile)
				map.clad = _with(map.clad, k, int(info["mat"]))
				_patch_cover(tile)
			else:
				walls[k] = {"mat": int(info["mat"]), "node": null, "shape": null}
				map.walled = _with(map.walled, k, int(info["mat"]))
				_stand_wall(k)
		"floor":
			if map.laid.has(k):
				_give(by, Pieces.floor_item(int(map.laid[k])), tile)
			map.laid = _with(map.laid, k, int(info["mat"]))
			_patch_floor(tile)
			_remake(tile + Vector2i(0, -1))        # (a wall standing north of it: no grass at its foot any more)
		"door":
			var way := door_way(tile)
			doors[k] = {"open": false, "side": way == Pieces.SIDE_DOOR, "node": null, "leaf": null, "edge": null, "shape": null}
			map.walled = _with(map.walled, k, way)
			_stand_door(k)
		"torch":
			if from.x < 0:
				from = tile + Vector2i(0, 1)
			var tk := k * 4 + torch_side(tile, from)
			torches[tk] = {"node": null}
			_stand_torch(tk)
		"thing":
			things[k] = {"id": id, "v": v, "node": null, "shapes": []}
			for t in _thing_tiles(id, tile):
				taken[key(t)] = k
			_stand_thing(k)
		"station":
			benches[k] = {"kind": id, "thing": {}, "spot": {}}
			_stand_station(k)
	touched += 1
	if str(info["kind"]) in ["wall", "floor", "door"] and land != null:
		land.changed(tile)
	if info.has("light"):
		_relight()
	if not quiet:
		_settle(str(info["kind"]), k, tile, from)
	return ""


## What was just built settles where it stands (settle.gd): it drops the last pixels, dust comes up, and it thuds.
func _settle(kind: String, k: int, tile: Vector2i, from: Vector2i) -> void:
	var foot := (Vector2(tile) + Vector2(0.5, 0.92)) * TILE
	match kind:
		"wall", "door":
			var d: Dictionary = walls.get(k, doors.get(k, {}))
			for bit in ["node", "leaf", "edge"]:
				if d.get(bit) != null and (d[bit] as Node2D).visible:
					Settle.down(d[bit], [foot] if bit == "node" or d.get("node") == null else [], tools, "thud" if bit == "node" or bit == "edge" else "", 0.7, _wait)
			if d.is_empty():
				Settle.puff(tools, foot, "thud")           # (a covering: it is part of the rock's picture)
		"thing":
			var wide := maxf(float((Pieces.PIECES[str(things[k]["id"])] as Dictionary).get("solid", [16, 0])[0]) * PXU * 0.5, 8.0)
			var mid := (things[k]["node"] as Node2D).global_position.x
			Settle.down(things[k]["node"], [Vector2(mid - wide, foot.y), Vector2(mid + wide, foot.y)], tools, "thud", 1.0 if _wait <= 0.0 else 0.5, _wait, _reach, shade.queue_redraw)
		"station":
			var pic: Sprite2D = land.sprite_of(benches[k]["thing"]) if land != null else null
			if pic != null:
				Settle.down(pic, [foot + Vector2(-13, 0), foot + Vector2(13, 0)], tools, "thud", 1.0 if _wait <= 0.0 else 0.5, _wait, _reach, shade.queue_redraw)
			else:
				Settle.puff(tools, foot, "thud")
		"torch":
			Sfx.play(game, "thud", -12.0, 1.4)
		_:
			Settle.puff(tools, foot - Vector2(0, 8), "click")


static func _with(d: Dictionary, k: int, v: int) -> Dictionary:
	var out := d.duplicate()      # (a new dictionary: a painter may be reading the old one)
	if v == 0:
		out.erase(k)
	else:
		out[k] = v
	return out


## Gives a piece back: into player `by`'s inventory, or onto the ground at `tile` when there is no room (or nobody).
func _give(by: int, item: String, tile: Vector2i) -> void:
	if (Pieces.PIECES.get(item, {}) as Dictionary).has("gift"):
		return                       # (the Delver's Field Anvil: no item)
	if by >= 0 and tools != null and by < players.size():
		if tools.bag_of(by).add(item, 1) > 0:
			tools.hands[by].gained[item] = tools.clock
			return
	if game != null and "loot" in game and game.loot != null and game.loot.drops != null:
		var at := (Vector2(tile) + Vector2(0.5, 0.5)) * TILE
		if not open(tile) and by >= 0 and by < players.size():
			at = players[by].global_position
		game.loot.drops.drop(item, 1, at, true, at)


# --- What stands in the world ----------------------------------------------------------------

func _box(centre: Vector2, size: Vector2) -> CollisionShape2D:
	var shape := CollisionShape2D.new()
	var box := RectangleShape2D.new()
	box.size = size
	shape.shape = box
	shape.position = centre
	body.add_child(shape)
	return shape


## The box that stops you on a solid tile: the whole tile, standing back by GIVE from each side that is open ground
## (a gap one tile wide must be wide enough to walk, as a dug tunnel is).
func _tile_box(t: Vector2i) -> CollisionShape2D:
	var r := Rect2(Vector2(t) * TILE, Vector2(TILE, TILE))
	if clear(t + Vector2i(-1, 0)):
		r.position.x += GIVE
		r.size.x -= GIVE
	if clear(t + Vector2i(1, 0)):
		r.size.x -= GIVE
	if clear(t + Vector2i(0, -1)):
		r.position.y += GIVE
		r.size.y -= GIVE
	if clear(t + Vector2i(0, 1)):
		r.size.y -= GIVE
	return _box(r.get_center(), r.size)


## What stops you on tile k and on the four beside it, made again (a wall's box depends on what is beside it).
func _rebox(k: int) -> void:
	var t := tile_at(k)
	for d in [Vector2i.ZERO] + SIDES:
		var o: Vector2i = t + d
		var ok := key(o)
		for set_ in [walls, doors]:
			if not set_.has(ok):
				continue
			var rec: Dictionary = set_[ok]
			if rec["shape"] != null and is_instance_valid(rec["shape"]):
				(rec["shape"] as Node).queue_free()
			rec["shape"] = null
			if is_same(set_, walls) or not bool(rec["open"]):
				rec["shape"] = _tile_box(o)


func _wall_node(t: Vector2i) -> Wall:
	var w := Wall.new()
	w.position = Vector2(float(t.x) * TILE, float(t.y + 1) * TILE - SORT_BIAS)
	w.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	w.add_to_group("unlit")        # (it takes the light itself, corner by corner: `_light_walls`)
	world.add_child(w)
	return w


## The walls whose pictures change when tile t's wall does: remade over the next frames (`_process`).
func _remake_round(t: Vector2i) -> void:
	for dy in range(-3, 3):
		for dx in range(-2, 3):
			_remake(t + Vector2i(dx, dy))


func _remake(t: Vector2i) -> void:
	var k := key(t)
	if walls.has(k) or (doors.has(k) and not bool(doors[k]["side"])):
		_want[k] = true


## Makes the picture of the wall (or lintel) on tile k now.
func _make(k: int) -> void:
	var t := tile_at(k)
	var rec: Dictionary = walls[k] if walls.has(k) else doors.get(k, {})
	if rec.is_empty() or rec["node"] == null:
		return
	var south := t + Vector2i(0, 1)
	var img := BuildArt.tile_image(map.walled, t.x, t.y, open(south) and not floored(south))
	var node: Wall = rec["node"]
	node.tex = ImageTexture.create_from_image(img) if img != null else null
	node.queue_redraw()


func _stand_wall(k: int) -> void:
	var t := tile_at(k)
	walls[k]["node"] = _wall_node(t)
	var nav = _nav()
	if nav != null:
		nav.block(t)
	_shut += 1
	_rebox(k)
	_remake_round(t)


func _sprite(name: String, at: Vector2, off: Vector2, into: Node = null) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = BuildArt.pic(name)
	s.centered = false
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	s.scale = Vector2(PXU, PXU)
	s.position = at
	s.offset = off
	(into if into != null else world).add_child(s)
	return s


func _stand_door(k: int) -> void:
	var t := tile_at(k)
	var d: Dictionary = doors[k]
	var foot := Vector2(float(t.x) * TILE, float(t.y + 1) * TILE - SORT_BIAS)
	var lift := SORT_BIAS / PXU
	if bool(d["side"]):
		# Seen end on: 7 px wide at the tile's column 16, its top 96 px above the tile's bottom edge.
		d["edge"] = _sprite("door_edge", foot, Vector2(16, -96 + lift))
		d["leaf"] = _sprite("door_leaf", foot + Vector2(0, 0.2), Vector2(23, -96 + lift))
	else:
		d["node"] = _wall_node(t)
		d["leaf"] = _sprite("door_front", foot + Vector2(0, 0.2), Vector2(0, -56 + lift))
	_show_door(k)
	_remake_round(t)


## A door as it stands now: its picture, whether it stops you, and the enemies' way-finding.
func _show_door(k: int) -> void:
	var d: Dictionary = doors[k]
	var open_now := bool(d["open"])
	if bool(d["side"]):
		(d["leaf"] as Sprite2D).visible = open_now
	else:
		(d["leaf"] as Sprite2D).texture = BuildArt.pic("door_open_front" if open_now else "door_front")
	var nav = _nav()
	if nav != null:
		if open_now:
			nav.unblock(tile_at(k))
		else:
			nav.block(tile_at(k))
	_shut += 1
	_rebox(k)


## Player i opens or shuts the door on tile k. False if it cannot shut (somebody stands in it).
func use_door(k: int, _i := -1) -> bool:
	if not doors.has(k):
		return false
	var d: Dictionary = doors[k]
	if bool(d["open"]) and _somebody_in(tile_at(k)):
		return false
	d["open"] = not bool(d["open"])
	_show_door(k)
	Sfx.play(game, "click", -8.0, 0.7 if bool(d["open"]) else 0.55)
	return true


## Where a torch's picture goes: its top left corner, in picture pixels from its host tile's top left corner.
func torch_place(tk: int) -> Vector2:
	var host := tile_at(tk / 4)
	var s := tk % 4
	if s == 2:
		return Vector2(16, -4)            # on the face (a wall's, a covering's or the rock's own)
	if walls.has(key(host)):
		# No face shows on this side: it stands on the wall's thin top.
		return Vector2(16, -50) if bool(Pieces.bars(map.walled, host.x, host.y)[1]) else Vector2(16, -44)
	# Bare or covered rock: on the rock's edge beside the open tile.
	return [Vector2(16, -16), Vector2(30, 2), Vector2(16, -4), Vector2(1, 2)][s]


## Where a torch's light comes from (the map's pixels): the tile it lights, a little toward its wall.
func torch_light(tk: int) -> Vector2:
	var host := tile_at(tk / 4)
	var d: Vector2i = SIDES[tk % 4]
	return (Vector2(host + d) + Vector2(0.5, 0.5)) * 16.0 - Vector2(d) * 5.0


func _stand_torch(tk: int) -> void:
	var host := tile_at(tk / 4)
	var at := torch_place(tk)
	var corner := Vector2(host) * TILE
	# Sorted just after its wall's tile (a face or a top), or by its own foot on rock.
	var sort_y := float(host.y + 1) * TILE - SORT_BIAS + 0.4
	if not walls.has(key(host)) and tk % 4 != 2:
		sort_y = corner.y + (at.y + 24.0) * PXU - SORT_BIAS
	var s := _sprite("wall_torch_0", Vector2(corner.x, sort_y), Vector2(at.x, (corner.y + at.y * PXU - sort_y) / PXU))
	s.add_to_group("unlit")        # (a light itself: the dark never dims it)
	torches[tk]["node"] = s


func _stand_thing(k: int) -> void:
	var t := tile_at(k)
	var rec: Dictionary = things[k]
	var info: Dictionary = Pieces.PIECES[str(rec["id"])]
	var foot := Vector2(t) * TILE + Vector2(float(info["foot"][0]), float(info["foot"][1])) * PXU
	var at := Vector2(float(info["at"][0]), float(info["at"][1]))
	var name := str(info["back"]) if int(rec["v"]) == 1 and info.has("back") else str(info["pic"])
	if bool(info.get("flat", false)):
		rec["node"] = _sprite(name, foot, -at, flat)
		if bool(info.get("under", false)):
			flat.move_child(rec["node"], 0)
	else:
		rec["node"] = _sprite(name, foot - Vector2(0, SORT_BIAS), Vector2(-at.x, -at.y + SORT_BIAS / PXU))
		if info.has("light"):
			(rec["node"] as Node).add_to_group("unlit")
	if info.has("solid"):
		var size := Vector2(float(info["solid"][0]), float(info["solid"][1])) * PXU
		rec["shapes"] = [_box(foot - Vector2(0, size.y * 0.5), size)]
	var nav = _nav()
	if nav != null and bool(info.get("block", false)):
		for o in _thing_tiles(str(rec["id"]), t):
			nav.block(o)
	shade.queue_redraw()


## A station stands on the land as the three test ones do (a thing of the map: the land paints its seat and shadow
## and stands its picture), and stations.gd knows it as one of its spots.
func _stand_station(k: int) -> void:
	var t := tile_at(k)
	var kind := str(benches[k]["kind"])
	var thing := {"n": kind, "x": t.x * LandMap.TILE_PX + 8, "y": t.y * LandMap.TILE_PX + 13, "f": false}
	map.stamp_thing(thing)
	var foot := Vector2(float(thing["x"]), float(thing["y"]))
	var spot := {"kind": kind, "tile": t, "foot": foot, "thing": thing, "built": true}
	benches[k]["thing"] = thing
	benches[k]["spot"] = spot
	_station_changed(t, foot)


func _station_changed(t: Vector2i, foot: Vector2) -> void:
	if land != null:
		land.things_changed(foot)
		land.changed(t)
	var nav = _nav()
	if nav != null:
		nav.things_changed(foot)


# --- The floor or covering shown at once -------------------------------------------------------

## A square of the floor's picture over the tile until the land under it is painted again (as a dug floor shows at
## once: land_view.gd `dug_now`).
func _patch_floor(t: Vector2i) -> void:
	if land == null or not land.has_method("patch"):
		return
	var mat := int(map.laid.get(key(t), 0))
	var tex := Art.texture("build/%s.png" % ("stone_floor" if mat == Pieces.STONE else "plank_floor"))
	if tex == null:
		return
	var s := Sprite2D.new()
	s.texture = tex
	s.centered = false
	s.region_enabled = true
	s.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	s.region_rect = Rect2(Vector2(t * Pieces.T), Vector2(Pieces.T, Pieces.T))
	s.scale = Vector2(PXU, PXU)
	s.position = Vector2(t) * TILE
	s.modulate = land.light_at(s.position + Vector2(TILE, TILE) * 0.5) if LandLight.on else Color.WHITE
	land.patch(t, s)


## The same for a covering on a rock face (the other sides' thin strips wait for the paint: about half a second).
func _patch_cover(t: Vector2i) -> void:
	if land == null or not land.has_method("patch") or map.is_rock(t.x, t.y + 1):
		return
	var mat := int(map.clad.get(key(t), 0))
	var tex := Art.texture("build/%s.png" % ("stone_cover_face" if mat == Pieces.STONE else "wood_cover_face"))
	if tex == null:
		return
	var h := 64 if map.is_rock(t.x, t.y - 1) else Pieces.T
	var s := Sprite2D.new()
	s.texture = tex
	s.centered = false
	s.region_enabled = true
	s.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	s.region_rect = Rect2(float(t.x * Pieces.T), float(64 - h), float(Pieces.T), float(h))
	s.scale = Vector2(PXU, PXU)
	s.position = Vector2(float(t.x) * TILE, float(t.y + 1) * TILE - float(h) * PXU)
	s.modulate = land.light_at(Vector2(float(t.x) + 0.5, float(t.y) + 1.2) * TILE) if LandLight.on else Color.WHITE
	land.patch(t, s)


# --- Taking down -------------------------------------------------------------------------------

## What the Builder's Tool in player i's hand would take down on the tile they aim at: {} or {what, k, tile, box}.
## A torch first, then what stands on the tile, then a covering, then the floor.
func target(i: int) -> Dictionary:
	if i < 0 or i >= players.size() or map == null:
		return {}
	var tile := aim_tile(i)
	var here := tile_of(players[i].global_position)
	if Vector2(tile - here).length() > REACH + 1.0:
		return {}
	var k := key(tile)
	var box := Rect2(Vector2(tile) * TILE, Vector2(TILE, TILE))
	var best := -1
	var best_d := INF
	for s in 4:
		if torches.has(k * 4 + s):
			var d := Vector2(tile + SIDES[s] - here).length()
			if d < best_d:
				best = s
				best_d = d
	if best >= 0:
		return {"what": "torch", "k": k * 4 + best, "tile": tile, "box": box}
	if walls.has(k):
		return {"what": "wall", "k": k, "tile": tile, "box": box}
	if doors.has(k):
		return {"what": "door", "k": k, "tile": tile, "box": box}
	if taken.has(k):
		var first := int(taken[k])
		var tiles := _thing_tiles(str(things[first]["id"]), tile_at(first))
		return {"what": "thing", "k": first, "tile": tile, "box": Rect2(Vector2(tiles[0]) * TILE, Vector2(tiles[-1] - tiles[0] + Vector2i.ONE) * TILE)}
	for bk in benches:
		if absi(tile_at(bk).x - tile.x) <= 1 and tile_at(bk).y == tile.y and bool(benches[bk]["spot"].get("built", false)):
			return {"what": "station", "k": bk, "tile": tile, "box": Rect2(Vector2(tile_at(bk) + Vector2i(-1, -1)) * TILE, Vector2(3, 2) * TILE)}
	if map.clad.has(k) and map.is_rock(tile.x, tile.y):
		return {"what": "cover", "k": k, "tile": tile, "box": box}
	if map.laid.has(k):
		return {"what": "floor", "k": k, "tile": tile, "box": box}
	return {}


## What tools.gd's `find` gets for the Builder's Tool: something to strike ({} when nothing built is aimed at).
func tool_target(p) -> Dictionary:
	var i := players.find(p)
	var t := target(i)
	if t.is_empty():
		return {}
	var box: Rect2 = t["box"]
	return {"extra": {"box": box, "strike": Callable(self, "strike")}, "at": box.get_center()}


## The Builder's Tool's blow lands (tools.gd `_strike`; `_worth`: what the blow counts for, version 141's slower swing.
## One blow takes a piece down whatever it counts for).
func strike(by: int, _where = null, _worth = 1.0) -> void:
	take_down(target(by), by)


## Takes down what `target` found; it comes back to player `by` as its item. False if there was nothing.
func take_down(t: Dictionary, by := -1) -> bool:
	if t.is_empty():
		return false
	var k := int(t["k"])
	var tile: Vector2i = t["tile"]
	match str(t["what"]):
		"torch":
			_drop_torch(k, by)
		"wall":
			if not walls.has(k):
				return false
			for s in 4:
				_drop_torch(k * 4 + s, by)
			var rec: Dictionary = walls[k]
			_free_nodes([rec["node"], rec["shape"]])
			walls.erase(k)
			map.walled = _with(map.walled, k, 0)
			_gone_solid(k)
			_give(by, Pieces.wall_item(int(rec["mat"])), tile)
		"door":
			if not doors.has(k):
				return false
			var rec: Dictionary = doors[k]
			_free_nodes([rec["node"], rec["leaf"], rec["edge"], rec["shape"]])
			doors.erase(k)
			map.walled = _with(map.walled, k, 0)
			_gone_solid(k)
			_give(by, "door_wood", tile)
		"thing":
			if not things.has(k):
				return false
			var rec: Dictionary = things[k]
			var id := str(rec["id"])
			_free_nodes([rec["node"]] + (rec["shapes"] as Array))
			var nav = _nav()
			for o in _thing_tiles(id, tile_at(k)):
				taken.erase(key(o))
				if nav != null and bool(Pieces.PIECES[id].get("block", false)):
					nav.unblock(o)
			things.erase(k)
			shade.queue_redraw()
			_give(by, id, tile)
			if Pieces.PIECES[id].has("light"):
				_relight()
		"station":
			if not benches.has(k):
				return false
			var rec: Dictionary = benches[k]
			var thing: Dictionary = rec["thing"]
			map.things.erase(thing)
			LandMap._take_out(map._things_by_chunk, LandMap.chunk_key(int(thing["x"]) / (LandMap.CHUNK * LandMap.TILE_PX), int(thing["y"]) / (LandMap.CHUNK * LandMap.TILE_PX)), thing)
			if game != null and "stations" in game and game.stations != null:
				game.stations.spots.erase(rec["spot"])
			benches.erase(k)
			_station_changed(tile_at(k), Vector2(float(thing["x"]), float(thing["y"])))
			_give(by, str(rec["kind"]), tile)
		"cover":
			if not map.clad.has(k):
				return false
			var mat := int(map.clad[k])
			map.clad = _with(map.clad, k, 0)
			if land != null:
				land.changed(tile)
			_give(by, Pieces.wall_item(mat), tile)
		"floor":
			if not map.laid.has(k):
				return false
			var mat := int(map.laid[k])
			map.laid = _with(map.laid, k, 0)
			if land != null:
				land.changed(tile)
			_remake(tile + Vector2i(0, -1))
			_give(by, Pieces.floor_item(mat), tile)
		_:
			return false
	touched += 1
	Sfx.play(game, "thud", -10.0, 1.3)
	return true


func _free_nodes(nodes: Array) -> void:
	for n in nodes:
		if n != null and is_instance_valid(n):
			(n as Node).queue_free()


## A wall or a door is gone from tile k: the way is open, the boxes and pictures round it are made again, and the
## ground under it is painted again (its shade).
func _gone_solid(k: int) -> void:
	var t := tile_at(k)
	_want.erase(k)
	var nav = _nav()
	if nav != null:
		nav.unblock(t)
	_shut += 1
	_rebox(k)
	_remake_round(t)
	if land != null:
		land.changed(t)


func _drop_torch(tk: int, by: int) -> void:
	if not torches.has(tk):
		return
	_free_nodes([torches[tk]["node"]])
	torches.erase(tk)
	_give(by, "wall_torch", tile_at(tk / 4) + SIDES[tk % 4])
	_relight()


## A rock tile was dug out (highlands.gd `dug_at`): a covering on it, and the torches that hung on it, drop as items.
func dug(tile: Vector2i) -> void:
	touched += 1
	var k := key(tile)
	if map.clad.has(k):
		var mat := int(map.clad[k])
		map.clad = _with(map.clad, k, 0)
		_give(-1, Pieces.wall_item(mat), tile)
	for s in 4:
		_drop_torch(k * 4 + s, -1)
	# The solid tiles beside it stand back from the new open ground; a wall's foot there is on floor now.
	for d in SIDES:
		if walls.has(key(tile + d)) or doors.has(key(tile + d)):
			_rebox(key(tile + d))
	_remake(tile + Vector2i(0, -1))


# --- Rooms, and sleeping -------------------------------------------------------------------------

## The room tile `tile` is in: {ok, why, tiles: {tile number: true}, closed, door, light, big}. A room is open ground
## closed in all round by rock (and water), built walls and doors.
func room_at(tile: Vector2i) -> Dictionary:
	var out := {"ok": false, "why": "Not in a room", "tiles": {}, "closed": false, "door": false, "light": false, "big": false}
	if map == null or not clear(tile) or doors.has(key(tile)):
		return out
	var seen := {key(tile): true}
	var todo: Array = [tile]
	var closed := true
	while not todo.is_empty():
		var t: Vector2i = todo.pop_back()
		for d in SIDES:
			var o: Vector2i = t + d
			var ok := key(o)
			if seen.has(ok):
				continue
			if doors.has(ok):
				out["door"] = true
				continue
			if not clear(o):
				continue
			seen[ok] = true
			todo.append(o)
		if seen.size() > ROOM_MOST:
			closed = false
			break
	out["tiles"] = seen
	out["closed"] = closed
	if not closed:
		out["why"] = "Not a closed room"
		return out
	for tk in torches:
		if seen.has(key(tile_at(int(tk) / 4) + SIDES[int(tk) % 4])):
			out["light"] = true
	for k in things:
		if Pieces.PIECES[str(things[k]["id"])].has("light") and seen.has(k):
			out["light"] = true
	for k in seen:
		var t := tile_at(k)
		var fits := true
		for dy in ROOM_SIDE:
			for dx in ROOM_SIDE:
				if not seen.has(key(t + Vector2i(dx, dy))):
					fits = false
					break
			if not fits:
				break
		if fits:
			out["big"] = true
			break
	if not bool(out["door"]):
		out["why"] = "The room needs a door"
	elif not bool(out["light"]):
		out["why"] = "The room needs a light"
	elif not bool(out["big"]):
		out["why"] = "Too small: 6 by 6 inside"
	else:
		out["ok"] = true
		out["why"] = ""
	return out


## Player i lies down on the bed or bedroll whose first tile is k: in a finished room, with nobody hunting them, they
## get up at full health and Rested. "" if they slept, otherwise why not.
func sleep(i: int, k: int) -> String:
	if not things.has(k) or i < 0 or i >= players.size():
		return "Nothing to sleep on"
	var info: Dictionary = Pieces.PIECES[str(things[k]["id"])]
	if not info.has("sleep"):
		return "Nothing to sleep on"
	if lived_in.has(k):
		return "That is %s's bed" % str(lived_in[k])
	var room := room_at(tile_at(k))
	if not bool(room["ok"]):
		return str(room["why"])
	if game != null and game.has_method("fight_near") and game.fight_near(i):
		return "Not while hunted"
	var p = players[i]
	p.hp = p.max_hp
	while rested.size() <= i:
		rested.append(0.0)
	rested[i] = float(info["sleep"])
	p._label("RESTED", Color("#7fe0c0"))
	Sfx.play(game, "pickup", -8.0, 0.8)
	return ""


# --- Each tick ---------------------------------------------------------------------------------

## What is in player i's hand that this script answers for: a piece's id, "tool" for the Builder's Tool, or "".
func _held(i: int) -> String:
	if tools == null or i >= tools.hands.size():
		return ""
	var h = tools.hands[i]
	if tools.tool_of(i) == "mallet":
		return "tool"
	if int(h.slot) < int(tools.FIRST_ITEM):
		return ""
	var id: String = tools.slot_of(i, h.slot)
	return id if Pieces.has(id) and tools.bag_of(i).count(id) > 0 else ""


func tick(delta: float) -> void:
	clock += delta
	while aims.size() < players.size():
		aims.append({})
		uses.append({})
		last_put.append(Vector2i(-1, -1))
		rested.append(0.0)
	_hook()
	if game != null and "stations" in game and game.stations != null:
		for k in benches:                # (stations.gd lists its spots afresh when the world opens: ours stay among them)
			if not (game.stations.spots as Array).has(benches[k]["spot"]):
				game.stations.spots.append(benches[k]["spot"])
	if LAB_KIT > 0 and tools != null:
		for i in players.size():
			var bag: Bag = tools.bag_of(i)
			for id in Pieces.ITEMS:
				var most := 40 if Pieces.kind_of(id) in ["wall", "floor"] else (8 if Pieces.kind_of(id) == "torch" else 2)
				if bag.count(id) < most:
					bag.add(id, most - bag.count(id))
	for i in players.size():
		var p = players[i]
		aims[i] = {}
		uses[i] = {}
		if not is_instance_valid(p) or p.is_down:
			continue
		if float(rested[i]) > 0.0:
			rested[i] = float(rested[i]) - delta
			p.hp = minf(p.hp + p.max_hp * RESTED_HEAL * delta, p.max_hp)
		var held := _held(i)
		if held == "tool":
			var t := target(i)
			if not t.is_empty():
				aims[i] = {"tile": t["tile"], "box": t["box"]}
		elif held != "":
			var tile := aim_tile(i)
			var here := tile_of(p.global_position)
			var why := why_not(held, tile, here)
			if why == "" and Vector2(tile - here).length() > REACH + 1.0:
				why = "Too far"
			aims[i] = {"tile": tile, "why": why, "id": held}
			# The button held down goes on building along the way you move your aim (walls and floors).
			var inp = p.input
			if inp != null and inp.attack_held and not inp.attack_pressed and not p.need_release and not p.frozen and why == "" \
					and tile != last_put[i] and last_put[i].x >= 0 and Pieces.kind_of(held) in ["wall", "floor"]:
				tools.use(i)
			if inp != null and not inp.attack_held:
				last_put[i] = Vector2i(-1, -1)
		uses[i] = _use_for(i, held)
		if not uses[i].is_empty():
			hooks[i]["at"] = uses[i]["at"]
	ghost.queue_redraw()


## tools.gd built something for player i (`use`): the held button builds on from here.
func built_by(i: int) -> void:
	if i < last_put.size():
		last_put[i] = aim_tile(i)


## What the interact button would do for player i now: {} or {what, k, at, words}. A door, a bed or bedroll, a station
## they built; with the Builder's Tool in hand and none of those in reach, making by hand.
func _use_for(i: int, held: String) -> Dictionary:
	var p = players[i]
	var from: Vector2 = p.global_position
	var best := {}
	var best_d := 46.0
	for k in doors:
		var at := (Vector2(tile_at(k)) + Vector2(0.5, 0.5)) * TILE
		if from.distance_to(at) < best_d:
			best_d = from.distance_to(at)
			best = {"what": "door", "k": k, "at": at, "words": "Shut the door" if bool(doors[k]["open"]) else "Open the door", "lift": 40.0}
	for k in things:
		var info: Dictionary = Pieces.PIECES[str(things[k]["id"])]
		if not info.has("sleep") or lived_in.has(k):
			continue
		var at := (Vector2(tile_at(k)) + Vector2(0.5, 1.0)) * TILE
		if from.distance_to(at) - 8.0 < best_d:        # (two tiles long: from its foot, its middle is a tile and a half off)
			best_d = from.distance_to(at) - 8.0
			best = {"what": "sleep", "k": k, "at": at, "words": "Sleep", "lift": 30.0}
	for k in benches:
		var foot: Vector2 = benches[k]["spot"]["foot"]
		var at := foot * MAPU - Vector2(0, 6)
		if from.distance_to(at) < 56.0 and (best.is_empty() or from.distance_to(at) < best_d):
			best_d = from.distance_to(at)
			best = {"what": "station", "k": k, "at": at, "words": "Use the " + str(benches[k]["kind"]), "lift": 64.0}
	if best.is_empty() and held == "tool" and game != null and "stations" in game and game.stations != null:
		best = {"what": "hand", "k": 0, "at": from + Vector2(0, 54), "words": "Make by hand", "lift": 96.0}
	return best


## One entry for each player in the game's interactables: it stands wherever what they could use is.
func _hook() -> void:
	if game == null or not ("interactables" in game):
		return
	while hooks.size() < players.size():
		var i := hooks.size()
		var entry := {"at": Vector2(-99999, -99999), "radius": 58.0, "lift": 40.0, "text": "Use",
			"can": func(who): return who == i and i < uses.size() and not uses[i].is_empty() and not _screen_open(),
			"words": func(_who): return str(uses[i].get("words", "Use")) if i < uses.size() else "Use",
			"lift_for": func(_who): return float(uses[i].get("lift", 40.0)) if i < uses.size() else 40.0,
			"use": func(who): use(who)}
		hooks.append(entry)
		game.interactables.append(entry)


func _screen_open() -> bool:
	return not Net.online() and game != null and "stations" in game and game.stations != null and game.stations.screen.is_open


## Player i presses interact on what `_use_for` found.
func use(i: int) -> void:
	if i >= uses.size() or uses[i].is_empty():
		return
	var u: Dictionary = uses[i]
	match str(u["what"]):
		"door":
			if not use_door(int(u["k"]), i):
				players[i]._word_up("SOMEBODY IS IN IT", INK)
		"sleep":
			var why := sleep(i, int(u["k"]))
			if why != "":
				players[i]._word_up(why.to_upper(), INK)
		"station":
			game.stations.open(i, str(benches[int(u["k"])]["kind"]))
		"hand":
			game.stations.open(i, "hand")


# --- Light ---------------------------------------------------------------------------------------

## Every built light: {x, y (the map's pixels, 16 to a tile), r}. A torch's is in the open tile it lights, never in the
## rock or the wall it hangs on.
func lights() -> Array:
	var out: Array = []
	for tk in torches:
		var at := torch_light(int(tk))
		out.append({"x": roundi(at.x), "y": roundi(at.y), "r": roundi(TORCH_REACH)})
	for k in things:
		var info: Dictionary = Pieces.PIECES[str(things[k]["id"])]
		if info.has("light"):
			var t := tile_at(k)
			var at := Vector2(t) * 16.0 + Vector2(float(info["foot"][0]), float(info["foot"][1]) - 8.0) * 0.4
			out.append({"x": roundi(at.x), "y": roundi(at.y), "r": roundi(LANTERN_REACH)})
	return out


## The built lights are the land's own lamps, like its lantern posts (LandMap.stamp_lamp: the painter paints their
## light into the dug floor, the light's shader gives each its pool by the one rule for every light, so none is cut
## off, and whoever stands by one is lit). What no longer burns is taken off the land, what burns now is put on.
func _relight() -> void:
	var want := lights()
	var keep: Array = []
	for l in lamps_put:
		var still := false
		for w in want:
			if int(w["x"]) == int(l["x"]) and int(w["y"]) == int(l["y"]) and int(w["r"]) == int(l["r"]):
				still = true
		if still:
			keep.append(l)
		else:
			map.lamps.erase(l)
			LandMap._take_out(map._lamps_by_chunk, LandMap.chunk_key(int(l["x"]) / (LandMap.CHUNK * LandMap.TILE_PX), int(l["y"]) / (LandMap.CHUNK * LandMap.TILE_PX)), l)
			_lamp_shown(l, false)
	for w in want:
		var have := false
		for l in keep:
			if int(w["x"]) == int(l["x"]) and int(w["y"]) == int(l["y"]) and int(w["r"]) == int(l["r"]):
				have = true
		if not have:
			map.stamp_lamp(w)
			keep.append(w)
			_lamp_shown(w, true)
	lamps_put = keep
	if land != null:
		land.lights_changed()


## A lamp of ours came or went: the chunks on show take it at once (each keeps the list of the lamps that reach it,
## made when it was painted), and are painted again for the light on their dug floor.
func _lamp_shown(l: Dictionary, on: bool) -> void:
	if land == null:
		return
	var at := Vector2(float(l["x"]), float(l["y"]))
	var r := float(l["r"])
	for key in land.chunks:
		_lamp_in(land.chunks[key], at, r, on)
	var t := Vector2i(int(at.x) / LandMap.TILE_PX, int(at.y) / LandMap.TILE_PX)
	for d in [Vector2i(0, 0), Vector2i(-3, -3), Vector2i(3, -3), Vector2i(-3, 3), Vector2i(3, 3)]:
		if map.inside(t.x + d.x, t.y + d.y):
			land.changed(t + d)


## Puts a lamp on one shown chunk's list, or takes it off. True if that changed anything.
static func _lamp_in(c: Dictionary, at: Vector2, r: float, on: bool) -> bool:
	if not c.has("light") or not (c["light"] is Dictionary) or not c["light"].has("lamps"):
		return false
	var d: Dictionary = c["light"]
	var o: Vector2 = d["origin"]
	if not Rect2(o, Vector2(LandLight.PX, LandLight.PX)).grow_individual(r * 1.05, r * 0.82, r * 1.05, r * 0.82).has_point(at):
		return false
	var list: Array = d["lamps"]
	var found := -1
	for n in list.size():
		if float(list[n][0]) == at.x and float(list[n][1]) == at.y and float(list[n][2]) == r:
			found = n
	if on and found < 0:
		list.append([at.x, at.y, r, false])
		return true
	if not on and found >= 0:
		list.remove_at(found)
		return true
	return false


## A picture asked for before a torch went up (the tile dug a moment earlier) can be shown after it, and brings the
## list of lamps as it was: ours go back on it the frame it is shown, so the light never blinks out. The same for the
## walls and doors that stop light (`_stops_in`), which no painter knows of.
func _light_kept() -> void:
	if land == null or (lamps_put.is_empty() and _shut == 0):
		return
	var any := false
	for key in land.chunks:
		var c: Dictionary = land.chunks[key]
		if not c.has("light") or not (c["light"] is Dictionary):
			continue
		var fresh := not is_same(_lists.get(key), c["light"])
		if fresh or int(_stopped.get(key, 0)) != _shut:
			_stopped[key] = _shut
			_stops_in(c)
		if not fresh:
			continue
		_lists[key] = c["light"]
		for l in lamps_put:
			any = _lamp_in(c, Vector2(float(l["x"]), float(l["y"])), float(l["r"]), true) or any
	for key in _lists.keys():
		if not land.chunks.has(key):
			_lists.erase(key)
			_stopped.erase(key)
	if any:
		land.lights_changed()


## Marks on one shown chunk's light the tiles where a built wall or a shut door stands: a light dies away across them
## as it does in rock (the shader's `stops`, LandLight.rock_between), so none shines on the grass outside a closed
## house, and an open door lets it out.
func _stops_in(c: Dictionary) -> void:
	var d: Dictionary = c["light"]
	if not d.has("tiles"):
		return
	var n := LandLight.W
	var first: Vector2i = (c["at"] as Vector2i) * LandLight.CH - Vector2i(LandLight.PADT, LandLight.PADT)
	var now := PackedByteArray()
	for set_ in [walls, doors]:
		for k in set_:
			var t := tile_at(k) - first
			if t.x < 0 or t.y < 0 or t.x >= n or t.y >= n or bool(set_[k].get("open", false)):
				continue
			if now.is_empty():
				now.resize(n * n)
			now[t.y * n + t.x] = 1
	var was: PackedByteArray = d.get("stops", PackedByteArray())
	if now == was:
		return
	d["stops"] = now
	var img: Image = d["tiles"]
	for i in n * n:
		var on := not now.is_empty() and now[i] > 0
		if on != (not was.is_empty() and was[i] > 0):
			var px := img.get_pixel(i % n, i / n)
			px.a = 0.0 if on else 1.0
			img.set_pixel(i % n, i / n, px)
	land.stops_changed(c)


## A wall fades while somebody stands behind it, as the land's trees do (land_view.gd): the tiles that cover them, and
## less so the ones beside those, with the torches that hang there. Only a wall that shows its face hides anybody.
func _see_behind(delta: float) -> void:
	var want := {}
	for p in players:
		if not is_instance_valid(p) or not p.visible:
			continue
		var at: Vector2 = p.global_position
		var here := tile_of(at)
		for dy in 3:
			for dx in range(-2, 3):
				var t := here + Vector2i(dx, dy)
				var k := key(t)
				if not (walls.has(k) or (doors.has(k) and not bool(doors[k]["side"]))) or Pieces.is_wall(map.walled, t.x, t.y + 1):
					continue
				var up := float(t.y + 1) * TILE - at.y        # how far up the screen from the wall's foot they are
				var off := absf(at.x - (float(t.x) + 0.5) * TILE)
				if up <= SORT_BIAS + 6.0 or up >= HIDES_UP or off >= HIDES_SIDE * 2.0:
					continue
				want[k] = minf(float(want.get(k, 1.0)), 0.4 if off < HIDES_SIDE else 0.7)
	for k in want:
		_faded[k] = true
	for k in _faded.keys():
		var rec: Dictionary = walls.get(k, doors.get(k, {}))
		if rec.is_empty() or rec["node"] == null:
			_faded.erase(k)
			continue
		var to := float(want.get(k, 1.0))
		var a := move_toward((rec["node"] as Node2D).modulate.a, to, delta * 4.0)
		var bits: Array = [rec["node"], rec.get("leaf")]
		for s in 4:
			if torches.has(int(k) * 4 + s):
				bits.append(torches[int(k) * 4 + s]["node"])
		for b in bits:
			if b != null:
				(b as Node2D).modulate.a = a
		if a >= 1.0:
			_faded.erase(k)


func _process(delta: float) -> void:
	_frame += 1
	_light_kept()
	_see_behind(delta)
	# The wall pictures waiting to be made: a few a frame, the nearest to the first player first.
	if not _want.is_empty():
		var keys: Array = _want.keys()
		if keys.size() > 4 and not players.is_empty() and is_instance_valid(players[0]):
			var near := tile_of(players[0].global_position)
			keys.sort_custom(func(a, b): return Vector2(tile_at(a) - near).length_squared() < Vector2(tile_at(b) - near).length_squared())
		for n in mini(keys.size(), 4):
			_want.erase(keys[n])
			_make(keys[n])
	if _frame % 6 == 0:
		_light_walls()
	# The torches' flames.
	var f := int(Time.get_ticks_msec() / FLAME_MS)
	for tk in torches:
		var s: Sprite2D = torches[tk]["node"]
		if s != null:
			s.texture = BuildArt.pic("wall_torch_%d" % ((f + int(tk)) % 4))


## Every wall in view takes the light at its tile's four corners (the corners of neighbouring tiles are the same
## points, so the light runs along a wall without a step); what lies flat takes the light where it lies.
func _light_walls() -> void:
	if land == null:
		return
	var view := Rect2(-1e9, -1e9, 2e9, 2e9)
	if land.rig != null:
		view = (land.rig.view_rect() as Rect2).grow(160.0)
	var seen := {}
	var corner := func(x: int, y: int) -> Color:
		var ck := y * SIZE + x
		if not seen.has(ck):
			seen[ck] = land.light_at(Vector2(float(x), float(y)) * TILE) if LandLight.on else Color.WHITE
		return seen[ck]
	for set_ in [walls, doors]:
		for k in set_:
			var node = set_[k]["node"]
			if node == null or not view.has_point((node as Node2D).position):
				continue
			var t := tile_at(k)
			var now := [corner.call(t.x, t.y), corner.call(t.x + 1, t.y), corner.call(t.x, t.y + 1), corner.call(t.x + 1, t.y + 1)]
			if now != (node as Wall).lights:
				(node as Wall).lights = now
				(node as Wall).queue_redraw()
	for n in flat.get_children():
		if view.has_point((n as Node2D).position):
			(n as CanvasItem).modulate = land.light_at((n as Node2D).position) if LandLight.on else Color.WHITE


# --- Drawn here ------------------------------------------------------------------------------------

## Whether a thing is still being put down (settle.gd: its picture is not seen yet, so neither is its shadow).
func _unseen(pic) -> bool:
	return pic != null and is_instance_valid(pic) and pic.self_modulate.a <= 0.0


## The furniture's oval shadows.
func _draw_shade(ci: CanvasItem) -> void:
	for k in things:
		var info: Dictionary = Pieces.PIECES[str(things[k]["id"])]
		if _unseen(things[k]["node"]) or not info.has("solid") or bool(info.get("flat", false)) or str(things[k]["id"]) == "bed":
			continue
		var foot := Vector2(tile_at(k)) * TILE + Vector2(float(info["foot"][0]), float(info["foot"][1])) * PXU
		var rx := float(info["solid"][0]) * PXU * 0.56
		var pts := PackedVector2Array()
		for a in 16:
			var ang := TAU * float(a) / 16.0
			pts.append(foot + Vector2(cos(ang) * rx, sin(ang) * rx * 0.34 - 2.0))
		ci.draw_colored_polygon(pts, Color(0, 0, 0, 0.24))


## The previews: the aimed tile's frame (pale where the piece can go, red where it cannot, with why), the piece's
## icon in it; with the Builder's Tool, a frame round what it would take down.
func _draw_ghost(ci: CanvasItem) -> void:
	for i in aims.size():
		var a: Dictionary = aims[i]
		if a.is_empty():
			continue
		if a.has("box"):
			_frame_rect(ci, a["box"], Color(INK, 0.85))
			continue
		var id := str(a["id"])
		var tile: Vector2i = a["tile"]
		var ok := str(a["why"]) == ""
		var col := INK if ok else BAD
		var tiles: Array = _thing_tiles(id, tile) if Pieces.kind_of(id) == "thing" else [tile]
		var r := Rect2(Vector2(tiles[0]) * TILE, Vector2(tiles[-1] - tiles[0] + Vector2i.ONE) * TILE)
		ci.draw_rect(r, Color(col, 0.16 if ok else 0.26))
		_frame_rect(ci, r, Color(col, 0.9))
		var icon: Texture2D = Art.texture("items/%s_icon.png" % id)
		if icon != null:
			ci.draw_texture_rect(icon, Rect2(r.get_center() - Vector2(12, 12), Vector2(24, 24)), false, Color(1, 1, 1, 0.8) if ok else Color(1.0, 0.55, 0.5, 0.75))


func _frame_rect(ci: CanvasItem, r: Rect2, col: Color) -> void:
	var w := PXU * 2.0
	ci.draw_rect(Rect2(r.position, Vector2(r.size.x, w)), col)
	ci.draw_rect(Rect2(r.position + Vector2(0, r.size.y - w), Vector2(r.size.x, w)), col)
	ci.draw_rect(Rect2(r.position, Vector2(w, r.size.y)), col)
	ci.draw_rect(Rect2(r.position + Vector2(r.size.x - w, 0), Vector2(w, r.size.y)), col)


# --- Saved with the world ----------------------------------------------------------------------------

## Everything built, as plain data (the world save's "built").
## Online: what must be the same on both computers (README, "Playing online"; asked by the Highlands' own `net_state`).
func net_state() -> Array:
	return [data(), rested]


func data() -> Dictionary:
	var out := {"v": 1, "walls": [], "floors": [], "covers": [], "doors": [], "torches": [], "things": [], "stations": []}
	for k in walls:
		out["walls"].append([k % SIZE, k / SIZE, int(walls[k]["mat"])])
	for k in map.laid:
		out["floors"].append([int(k) % SIZE, int(k) / SIZE, int(map.laid[k])])
	for k in map.clad:
		out["covers"].append([int(k) % SIZE, int(k) / SIZE, int(map.clad[k])])
	for k in doors:
		out["doors"].append([k % SIZE, k / SIZE, 1 if bool(doors[k]["open"]) else 0, 1 if bool(doors[k]["side"]) else 0])
	for tk in torches:
		out["torches"].append([(int(tk) / 4) % SIZE, (int(tk) / 4) / SIZE, int(tk) % 4])
	for k in things:
		out["things"].append([str(things[k]["id"]), k % SIZE, k / SIZE, int(things[k]["v"])])
	for k in benches:
		out["stations"].append([str(benches[k]["kind"]), k % SIZE, k / SIZE])
	return out


static func _row(r, n: int) -> bool:
	if not (r is Array) or (r as Array).size() < n:
		return false
	return true


## Puts back what a save holds (nothing when it holds none: a world from before base building). Each piece must still
## fit the land (a world whose land was laid out again may have rock where a wall stood): what does not is counted in
## `lost` and kept in `back`, for `give_back`.
func set_data(d) -> void:
	lost = 0
	back = {}
	if not (d is Dictionary) or map == null:
		return
	var laid := {}
	var clad := {}
	for r in d.get("floors", []):
		if _row(r, 3) and _still(Vector2i(int(r[0]), int(r[1])), false) and int(r[2]) in [Pieces.WOOD, Pieces.STONE]:
			laid[int(r[1]) * SIZE + int(r[0])] = int(r[2])
		else:
			_lose(Pieces.floor_item(int(r[2])) if _row(r, 3) else "")
	for r in d.get("covers", []):
		if _row(r, 3) and map.inside(int(r[0]), int(r[1])) and map.is_rock(int(r[0]), int(r[1])) and int(r[2]) in [Pieces.WOOD, Pieces.STONE]:
			clad[int(r[1]) * SIZE + int(r[0])] = int(r[2])
		else:
			_lose(Pieces.wall_item(int(r[2])) if _row(r, 3) else "")
	map.laid = laid
	map.clad = clad
	var walled := {}
	for r in d.get("walls", []):
		if _row(r, 3) and _still(Vector2i(int(r[0]), int(r[1]))) and int(r[2]) in [Pieces.WOOD, Pieces.STONE]:
			var k := int(r[1]) * SIZE + int(r[0])
			walls[k] = {"mat": int(r[2]), "node": null, "shape": null}
			walled[k] = int(r[2])
		else:
			_lose(Pieces.wall_item(int(r[2])) if _row(r, 3) else "")
	for r in d.get("doors", []):
		if _row(r, 4) and _still(Vector2i(int(r[0]), int(r[1]))) and not walled.has(int(r[1]) * SIZE + int(r[0])):
			var k := int(r[1]) * SIZE + int(r[0])
			doors[k] = {"open": int(r[2]) == 1, "side": int(r[3]) == 1, "node": null, "leaf": null, "edge": null, "shape": null}
			walled[k] = Pieces.SIDE_DOOR if int(r[3]) == 1 else Pieces.DOOR
		else:
			_lose("door_wood")
	map.walled = walled
	for k in walls:
		_stand_wall(k)
	for k in doors:
		_stand_door(k)
	for r in d.get("torches", []):
		if _row(r, 3) and torch_host(Vector2i(int(r[0]), int(r[1]))) and int(r[2]) >= 0 and int(r[2]) < 4:
			var tk := (int(r[1]) * SIZE + int(r[0])) * 4 + int(r[2])
			torches[tk] = {"node": null}
			_stand_torch(tk)
		else:
			_lose("wall_torch")
	for r in d.get("things", []):
		if _row(r, 4) and Pieces.kind_of(str(r[0])) == "thing":
			var t := Vector2i(int(r[1]), int(r[2]))
			var fits := true
			for o in _thing_tiles(str(r[0]), t):
				if not _still(o) or walls.has(key(o)) or doors.has(key(o)) or taken.has(key(o)):
					fits = false
			if fits:
				things[key(t)] = {"id": str(r[0]), "v": int(r[3]), "node": null, "shapes": []}
				for o in _thing_tiles(str(r[0]), t):
					taken[key(o)] = key(t)
				_stand_thing(key(t))
				continue
		_lose(str(r[0]) if _row(r, 4) else "")
	for r in d.get("stations", []):
		if _row(r, 3) and Pieces.kind_of(str(r[0])) == "station" and _still(Vector2i(int(r[1]), int(r[2]))):
			var k := int(r[2]) * SIZE + int(r[1])
			benches[k] = {"kind": str(r[0]), "thing": {}, "spot": {}}
			_stand_station(k)
		else:
			_lose(str(r[0]) if _row(r, 3) else "")
	# The pictures of the walls near where everybody comes out are made before the world is seen.
	var made := 0
	for k in _want.keys():
		if made >= 240:
			break
		if Vector2(tile_at(k)).distance_to(map.spawn) < 40.0:
			_want.erase(k)
			_make(k)
			made += 1
	_relight()


## Is this tile of a save's still one to build on? On a land laid out again it may also be by the cave's door or the
## Scrapyard now, or have a tree or a boulder on it (`solid`: that matters to what stands there, not to a floor).
func _still(t: Vector2i, solid := true) -> bool:
	if not open(t):
		return false
	if game == null or not ("relaid" in game) or not bool(game.relaid):
		return true
	return _zone(t) == "" and not (solid and _stands_on(t))


func _lose(item: String) -> void:
	lost += 1
	if Pieces.has(item) and not (Pieces.PIECES[item] as Dictionary).has("gift"):
		back[item] = int(back.get(item, 0)) + 1


## The pieces that no longer fit the land go back to the players as items: into the first player's inventory, and what
## does not fit there into chests put down by the cave (on the ground there if no chest finds room). What was said of
## it ("" if there was nothing).
func give_back() -> String:
	if back.is_empty() or tools == null or players.is_empty():
		return ""
	var bag: Bag = tools.bag_of(0)
	var rest: Array = []
	var bagged := false
	for item in back:
		var n := int(back[item])
		var put_in := bag.add(item, n)
		bagged = bagged or put_in > 0
		n -= put_in
		while n > 0:
			rest.append([item, mini(n, Bag.stack_of(item))])
			n -= int(rest[-1][1])
	back = {}
	if rest.is_empty():
		return "What you built that no longer fits the land is back in your inventory."
	while not rest.is_empty():
		var took: int = game.loot.store_by_cave(rest) if game != null and "loot" in game and game.loot != null else 0
		if took <= 0:
			for slot in rest:
				game.loot.drops.drop(str(slot[0]), int(slot[1]), (Vector2(map.mouth) + Vector2(0.5, 3.5)) * TILE, false, (Vector2(map.mouth) + Vector2(0.5, 2.5)) * TILE)
			return "What you built that no longer fits the land lies by the cave."
		rest = rest.slice(took)
	return "What you built that no longer fits the land is in %sa chest by the cave." % ("your inventory and " if bagged else "")
