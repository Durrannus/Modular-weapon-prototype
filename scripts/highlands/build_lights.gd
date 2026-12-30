extends RefCounted
## TORCHES AND LANTERNS PUT DOWN ANYWHERE (version 173; Darren, 30 December 2026: "I want torches and lanterns to be
## placeable, as a lot of places in the game are just lit by lanterns placed. I want the player to have to light up caves
## etc so make it dark I. Those areas and torches easy made on the go"). The dark itself is land_dark.gd's.
##
## One item, two ways to stand: aimed at a wall or at rock the torch hangs, as before (build.gd `torches`); aimed at open
## ground it is stuck in it (`GROUND`, a small thing of base building's). A lantern stands on any open ground or a table.
## They stop nobody, and nothing walks round them. A light is not a wall: it may go into the places where nothing is
## built (`why_here`). One blow of any tool takes it up again (`find`). Static: what stands is build.gd's own.
##
## The pictures are the art thread's (art/build/torch_lantern.json, frozen), and stand-ins.

const LandMap := preload("res://scripts/highlands/land_map.gd")
const Pieces := preload("res://scripts/highlands/build_pieces.gd")
const BuildArt := preload("res://scripts/highlands/build_art.gd")
const LandLight := preload("res://scripts/highlands/land_light.gd")
const Snow := preload("res://scripts/highlands/snow.gd")
const Art := preload("res://scripts/art.gd")

const BOOK := "build/torch_lantern.json"
const GROUND := "ground_torch"       # the torch stuck in the ground, as it is saved; in the bag it is ...
const TORCH := "wall_torch"          # ... this
const LANTERN := "tin_lantern"
const WOOD := "wood"
const MAKES := 3                     # torches from one piece of wood, by hand or at the workbench
const SIZE := LandMap.SIZE
const TILE := 32.0
const PXU := Art.NEW_PX
const NEAR := 6.0                    # a tool finds a light from this far in front of whoever holds it ...
const FEET_EVERY := 6                # frames between two looks at the light and the ground at their feet
## The places nothing is built in that take a light all the same (build.gd `_of_places` asks each by its name).
const OPEN := ["fault", "deep", "cracks"]


static func is_light(id: String) -> bool:
	return (Pieces.PIECES.get(id, {}) as Dictionary).has("light")


## The item a piece is in the bag.
static func item_of(id: String) -> String:
	return str((Pieces.PIECES.get(id, {}) as Dictionary).get("item", id))


## What piece `id` becomes on this tile: a torch aimed at open ground stands in it.
static func as_placed(homes, id: String, t: Vector2i) -> String:
	return GROUND if id == TORCH and homes.map != null and homes.map.inside(t.x, t.y) and homes.open(t) and not homes.torch_host(t) else id


## Why no light may go on this tile ("" if one may): the cave's door, the Scrapyard, what a place needs clear, and
## whatever can be used or struck there.
static func why_here(homes, t: Vector2i) -> String:
	var why: String = homes._zone(t, true)
	return why if why != "" else ("Not here" if _in_use(homes, t) else "")


static func _in_use(homes, t: Vector2i) -> bool:
	var game = homes.game
	if game == null or homes.torch_host(t):
		return false
	var tile := Rect2(Vector2(t) * TILE, Vector2(TILE, TILE))
	for ch in game.loot.chests if "loot" in game and game.loot != null else []:
		if ch["plan"].get("tile") == t:
			return true
	var with_them: Array = (game.delver.hooks if "delver" in game and game.delver != null else []) + (game.quarry.drops if "quarry" in game and game.quarry != null else [])
	for it in game.interactables if "interactables" in game else []:
		# (What lies about moves aside, and an entry that goes about with a player says nothing of the ground.)
		if tile.has_point(it["at"]) and not it.has("lift_for") and not with_them.any(func(o): return is_same(o, it)):
			return true
	for e in homes.tools.extras if homes.tools != null else []:
		if bool((e["can"] as Callable).call()) and tile.grow(-8.0).intersects(e["box"]):
			return true
	return false


# --- Their feet ---------------------------------------------------------------------------------------

## What the ground is under a light's foot: "grass", "earth", "snow", "dug" (a dug floor or a cave's) or "floor".
static func ground(map: LandMap, t: Vector2i) -> String:
	if map.laid.has(t.y * SIZE + t.x):
		return "floor"
	var kind := map.kind(t.x, t.y)
	if kind == LandMap.FLOOR:
		return "dug"
	if Snow.snowy_px(map, (Vector2(t) + Vector2(0.5, 0.75)) * 16.0):
		return "snow"
	return "grass" if kind in [LandMap.GRASS, LandMap.SCRUB, LandMap.HEATH] else "earth"


## The torches' flames, and the piece of ground over the foot of every light that stands in it: which one (the tile may
## be dug or floored since), and the light it stands in. (build.gd, every frame.)
static func keep(homes, frame: int) -> void:
	var hands := PackedFloat32Array()
	for i in homes.players.size():
		hands.append(reach_in_hand(homes, i))
	LandLight.in_hand = hands
	var f := int(Time.get_ticks_msec() / float(homes.FLAME_MS))
	for tk in homes.torches:
		var s: Sprite2D = homes.torches[tk]["node"]
		if s != null:
			s.texture = BuildArt.pic("wall_torch_%d" % ((f + int(tk)) % 4))
	for k in homes.things:
		var id := str(homes.things[k]["id"])
		if not is_light(id) or homes.things[k]["node"] == null:
			continue
		var s: Sprite2D = homes.things[k]["node"]
		if id == GROUND:
			s.texture = BuildArt.pic("ground_torch_%d" % ((f + int(k)) % 4))
		var foot: Sprite2D = s.get_node_or_null("foot")
		if foot == null or (frame + int(k)) % FEET_EVERY == 0:
			foot = _foot(homes, k, id, s, foot)
		foot.modulate.a = s.self_modulate.a          # (not seen before it is set down: settle.gd)
		foot.offset = foot.get_meta("off") + s.offset - s.get_meta("off")


static func _foot(homes, k: int, id: String, s: Sprite2D, foot: Sprite2D) -> Sprite2D:
	var info: Dictionary = Pieces.PIECES[id]
	if foot == null:
		foot = Sprite2D.new()
		foot.name = "foot"
		foot.centered = false
		s.add_child(foot)
		s.set_meta("off", Vector2(-float(info["at"][0]), -float(info["at"][1]) + homes.SORT_BIAS / PXU))
	var t: Vector2i = homes.tile_at(k)
	var name := "%s_foot_%s" % [id, ground(homes.map, t)]
	var row: Dictionary = Art.json(BOOK)["pieces"].get(name, {})
	foot.texture = BuildArt.pic(name) if not row.is_empty() else null
	foot.set_meta("off", Vector2(-float(row["foot"][0]), -float(row["foot"][1]) + homes.SORT_BIAS / PXU) if not row.is_empty() else Vector2.ZERO)
	var see: Color = homes.land.light_at((Vector2(t) + Vector2(0.5, 0.8)) * TILE) if homes.land != null else Color.WHITE
	foot.modulate = Color(see.r, see.g, see.b, foot.modulate.a)
	return foot


# --- Taken up with any tool -----------------------------------------------------------------------------

## The light a tool swung along `dir` from `from` meets first, nearer than `most`: what tools.gd `find` answers, or {}.
## (The pickaxe breaks the rock a torch hangs on, and the torch falls.)
static func find(homes, from: Vector2, dir: Vector2, tool: String, most: float) -> Dictionary:
	var own: Vector2i = homes.tile_of(from)
	var d := NEAR
	while d < most:
		var q := from + dir * d
		var t: Vector2i = homes.tile_of(q)
		var got := _light_on(homes, t, q, own, tool)
		if not got.is_empty():
			return {"extra": {"box": got["box"], "strike": func(by, _where = null, _worth = 1.0): homes.take_down(got, by)}, "at": from + dir * (d + 4.0)}
		d += 3.0
	return {}


static func _light_on(homes, t: Vector2i, q: Vector2, own: Vector2i, tool: String) -> Dictionary:
	var k: int = homes.key(t)
	var box := Rect2(Vector2(t) * TILE, Vector2(TILE, TILE))
	if homes.tops.has(k):
		return {"what": "top", "k": k, "tile": t, "box": box} if is_light(str(homes.tops[k]["id"])) else {}
	if homes.things.has(k):
		return {"what": "thing", "k": k, "tile": t, "box": box} if is_light(str(homes.things[k]["id"])) and box.grow(-6.0).has_point(q) else {}
	if tool == "pickaxe" and homes.map.is_rock(t.x, t.y):
		return {}
	for s in 4:
		if homes.torches.has(k * 4 + s) and Vector2(t + homes.SIDES[s] - own).length() < 1.5:
			return {"what": "torch", "k": k * 4 + s, "tile": t, "box": box}
	return {}


# --- In the hand ---------------------------------------------------------------------------------------

## The tool and make tools.gd carries for this item ([] for anything else): it goes to `carry`.
static func carried(id: String) -> Array:
	return ["torch", ""] if id == TORCH else (["lantern", ""] if id == LANTERN else [])


## The sheet of a torch or a lantern carried at the side: laid out as the tools' own.
static func sheet(who: String, tool: String) -> String:
	return "body/tools/%s_%s_carry.png" % [who, tool]


## And of what burns in it alone, in the same frames: drawn over the body at full brightness (player.gd `_draw_rim`), so the
## flame does not go dark in a cave.
static func fire(who: String, tool: String) -> Texture2D:
	return Art.texture("body/tools/%s_%s_fire.png" % [who, tool])


## LIT IN THE HAND (Darren, 30 December 2026: "The torch in hand needs to be lit as a portable light source"): how far the
## light in player i's hand reaches (the map's pixels), 0 with none. It burns while it is the thing picked on the bar,
## whatever its bearer does, as far and as bright as when it is put down, and is never used up; with both arms full (a
## keg) it is put away. It follows from the hand alone, so nothing is sent or saved for it, and no rule reads it.
static func reach_in_hand(homes, i: int) -> float:
	var p = homes.players[i]
	if homes.tools == null or i >= homes.tools.hands.size() or not is_instance_valid(p) or p.hands_full:
		return 0.0
	var held: Array = homes.tools.in_hand(i)
	if held.is_empty() or not held[0] in ["torch", "lantern"]:
		return 0.0
	return float(homes.TORCH_REACH if held[0] == "torch" else homes.LANTERN_REACH)


## HELD OUT TO A FUSE: with a torch or a lantern in the hand, the keg is lit with it (the art thread's <body>_torch_light.png,
## laid out as the tools' moves are). Only a picture: the fuse burns from the press on, as with empty hands, and walking on
## ends it. tools.gd holds one of these for each player, beside the move of putting a thing down.
class Touch:
	const MS := [90, 90, 300, 120]
	const OF := 0.18             # seconds until the flame is at the fuse: from then on walking ends it
	var t := -1.0
	var tool := ""
	var dir := Vector2.DOWN

	func start(p, held: Array, way: Vector2) -> void:
		if not held.is_empty() and held[0] in ["torch", "lantern"]:
			t = 0.0
			tool = held[0]
			dir = way.normalized() if way.length() > 0.1 else p.face_dir

	func tick(p, delta: float) -> void:
		if t < 0.0:
			return
		t += delta
		var tex: Texture2D = p.dressed("body/tools/%s_%s_light.png" % [str(p.character), tool])
		var col := 0
		var till := 0.0
		for ms in MS:
			till += ms / 1000.0
			col += 1 if t >= till else 0
		if col >= MS.size() or tex == null or p.is_down or p.frozen or p.hands_full or p.dodge_timer > 0.0 or p.current_step >= 0 or not p.stowed or (t > OF and p.input.move.length() > 0.3):
			t = -1.0
			p.tool_dir = Vector2.ZERO
			return
		var carry: Dictionary = Art.json("body/tools/carry.json")
		p.tool_dir = dir
		p.tool_look = {"tex": tex, "col": col, "rest": true, "cell": Vector2(carry["cell"][0], carry["cell"][1]), "feet": Vector2(carry["feet"][0], carry["feet"][1]),
			"fire": Art.texture("body/tools/%s_%s_light_fire.png" % [str(p.character), tool])}


# --- Made on the go -------------------------------------------------------------------------------------

static func can_make(tools, i: int) -> bool:
	return tools != null and i >= 0 and i < tools.hands.size() and tools.bag_of(i).count(WOOD) > 0


## Player i makes torches from a piece of wood, wherever they are: into the bag, and onto the bar if none are there and
## a place on it is free. What the screen says of it; [words, whether they were made].
static func make(tools, i: int) -> Array:
	var bag = tools.bag_of(i)
	if bag.count(WOOD) <= 0:
		return ["Torches are made from wood.", false]
	bag.take(WOOD, 1)
	if bag.room(TORCH) < MAKES:
		bag.add(WOOD, 1)
		return ["No room for torches.", false]
	bag.add(TORCH, MAKES)
	tools.hands[i].gained[TORCH] = tools.clock
	var k: int = tools.hotbar_slot(i, TORCH)
	if k < 0 and (tools.hands[i].items as Array).has(""):
		k = tools.put_on(i, TORCH)
	return ["%d torches made%s." % [MAKES, ", in slot %d" % (k + 1) if k >= 0 else ""], true]
