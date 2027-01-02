extends RefCounted
## WHERE A JOURNEY BY WAYSTONE PUTS THE SQUAD (version 146). It ended on one point in front of the stone, whatever stood
## there: at Cairn Field that was behind a cairn, half hidden. Now everybody lands beside the stone (or the cave mouth) on
## open ground, where nothing stops them and nothing that stands further down the screen hides them.
##
## A thing "hides" somebody when its feet are lower on the screen than theirs and its picture lies over theirs: the
## land's own things (cairns, stones, trees), the waystones, Pip and the smith, and whatever the squad has built.

const LandMap := preload("res://scripts/highlands/land_map.gd")
const Painter := preload("res://scripts/highlands/land_painter.gd")
const LandView := preload("res://scripts/highlands/land_view.gd")
const Nav := preload("res://scripts/highlands/nav.gd")

const REACH := 104.0                 # world units: how far from the old point somebody may land (just over three tiles)
const STEP := 8.0
const APART := 28.0                  # two players' places are never nearer to each other than this
const FEET := 14.0                   # a player's feet under their middle (player.gd FEET)
const ROOM := 18.0                   # what a body needs round its middle
const BODY := Vector2(22, 40)        # what is drawn of somebody, up from their feet


## Where each of `n` players lands on a journey to `to` (world units), the nearest good places to it first. Where there
## is none (a stone built in all round), the nearest place they can stand; and `to` itself if there is not even that.
static func places(game, to: Vector2, n: int) -> Array:
	var out: Array = []
	var near := _things(game, to)
	for k in n:
		var want := to + Vector2((float(k) - float(n - 1) * 0.5) * APART, 0.0)
		var best := Vector2.INF
		for strict in [true, false]:
			var best_d := INF
			var m := int(REACH / STEP)
			for y in range(-m, m + 1):
				for x in range(-m, m + 1):
					var at := want + Vector2(x, y) * STEP
					var d := at.distance_to(want) + (0.5 if x < 0 else 0.0)
					if d >= best_d or at.distance_to(to) > REACH or out.any(func(o): return at.distance_to(o) < APART - 0.1):
						continue
					if stands(game, at, near) and (not strict or not hidden(game, at, near)) and _same_ground(game, to, at):
						best = at
						best_d = d
			if best != Vector2.INF:
				break
		out.append(best if best != Vector2.INF else want)
	return out


## Can somebody stand with their middle at `at`?
static func stands(game, at: Vector2, near := []) -> bool:
	var nav = _nav(game)
	for off in [Vector2.ZERO, Vector2(-ROOM, 0), Vector2(ROOM, 0), Vector2(0, -ROOM), Vector2(0, ROOM)]:
		var t := Nav.tile_of(at + off)
		if not game.map.walkable(t.x, t.y) or nav != null and nav.blocked.has(LandMap.key(t.x, t.y)):
			return false
	for row in near:
		var solid: Rect2 = row["solid"]
		if solid.size.x > 0.0 and at.distance_to(at.clamp(solid.position, solid.end)) < ROOM:
			return false
	return true


## Is somebody with their middle at `at` behind a thing, or behind something the squad has built?
static func hidden(game, at: Vector2, near: Array) -> bool:
	var feet := at + Vector2(0, FEET)
	var body := Rect2(feet - Vector2(BODY.x * 0.5, BODY.y), BODY)
	for row in near:
		if float(row["foot"].y) > feet.y and body.intersects(row["picture"]):
			return true
	var nav = _nav(game)
	var under := Nav.tile_of(feet) + Vector2i(0, 1)
	return nav != null and nav.blocked.has(LandMap.key(under.x, under.y))


## What stands near `to`: [{foot, picture, solid}] in world units.
static func _things(game, to: Vector2) -> Array:
	var out: Array = []
	var map: LandMap = game.map
	var side := float(LandMap.CHUNK) * Nav.TILE
	var from := ((to - Vector2.ONE * 320.0) / side).floor()
	var last := ((to + Vector2.ONE * 320.0) / side).floor()
	for cy in range(int(from.y), int(last.y) + 1):
		for cx in range(int(from.x), int(last.x) + 1):
			for t in map.things_in(cx, cy):
				var row := _row(map, t)
				if not row.is_empty() and (row["foot"] as Vector2).distance_to(to) < 320.0:
					out.append(row)
	# Whoever and whatever stands there without being the land's: the stones, Pip and the smith.
	var folk = game.folk if "folk" in game else null
	if folk != null:
		for a in [folk.stone, folk.pip_actor, folk.smith] + (game.waystones.stones.map(func(s): return s.actor) if "waystones" in game and game.waystones != null else []):
			if a != null and is_instance_valid(a) and a.visible:
				var foot: Vector2 = a.position + Vector2(0, LandView.SORT_BIAS)
				var size := Vector2(52, 72) if a != folk.pip_actor and a != folk.smith else Vector2(28, 48)
				out.append({"foot": foot, "picture": Rect2(foot - Vector2(size.x * 0.5, size.y), size), "solid": Rect2()})
	return out


static func _row(map: LandMap, t: Dictionary) -> Dictionary:
	var name := str(t["n"])
	var info: Dictionary = Painter.things.get(name, Painter.snow_things.get(name, {}))
	if not info.has("rect"):
		return {}                    # (a small plant painted into the ground)
	var foot := Vector2(float(t["x"]), float(t["y"])) * LandView.MAP_UNIT
	var solid := Rect2()
	if info.has("solid"):
		var s := Vector2(float(info["solid"][0]), float(info["solid"][1])) * LandView.MAP_UNIT
		solid = Rect2(foot - Vector2(s.x * 0.5, s.y), s)
	return {"foot": foot, "solid": solid, "picture": _picture(map, t, name, info, foot)}


## Where a thing's picture lies in the world, from the books' numbers alone (the same for everybody in a game). Another
## biome's tree is not in the land's own book of pictures and says itself what it hides (forest_trees.gd `know`).
static func _picture(map: LandMap, t: Dictionary, name: String, info: Dictionary, foot: Vector2) -> Rect2:
	var flip := bool(t.get("f", false))
	if info.has("hides"):
		var h: Array = info["hides"]
		return Rect2(foot + Vector2(-float(h[0]) - float(h[2]) if flip else float(h[0]), float(h[1])) * LandView.MAP_UNIT, Vector2(float(h[2]), float(h[3])) * LandView.MAP_UNIT)
	var snow := Painter.snowy_thing(map, t)
	var r: Array = Painter.art_info(name, snow).get("rect", info["rect"])
	var size := Vector2(float(r[2]), float(r[3]))
	var off := LandView.foot_offset(name, snow and not Painter.art_info(name, true).is_empty(), flip, size.x)
	return Rect2(foot + off * LandView.UNIT - Vector2(0, LandView.SORT_BIAS), size * LandView.UNIT)


## No rock between the two: nobody lands in the next hollow.
static func _same_ground(game, a: Vector2, b: Vector2) -> bool:
	var d := b - a
	var n := int(ceilf(d.length() / 12.0))
	for k in range(1, n):
		var t := Nav.tile_of(a + d * float(k) / float(n))
		if LandMap.rocky(game.map.kind(t.x, t.y)):
			return false
	return true


static func _nav(game):
	return game.foes.nav if "foes" in game and game.foes != null else null
