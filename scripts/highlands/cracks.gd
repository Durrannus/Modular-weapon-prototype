extends "res://scripts/highlands/place.gd"
## THE CRACKS IN THE ROCK AND THE GROTTOS BEHIND THEM (cracks_plan.gd says where; the Game Bible, Highlands doc, "Filling
## the empty stretches"; Darren's pick of 29 December 2026). A split in a rock face beside a way. Nothing says what it is:
## a soft warm light comes out of it, or something in it glints now and then, or a cold breath with motes in it. Dig
## in after it (any pickaxe): the split runs on through the few tiles of rock behind, and then the rock gives way and a
## small grotto lies open.
##
##   crystal   smoky crystals that light the place, a little ore in its walls
##   bats      bats asleep on the wall, who wake as you break in; what some traveller lost there
##   cache     a keepers' store: their old chest, and a little Memory for whoever finds it
##   frozen    only in the snow: ice down its walls, and something frozen into a hump of it, to be chipped out
##
## What stands in each is in grottos.gd.
##
## What a grotto's digging changes is the land's own ("dug", "filled"); the world's save keeps where the cracks lie and
## what has been taken ("cracks"). Everything here is worked out on the game's own ticks, from places and dice every
## machine shares. Every number and word is Claude's.
##
## EVERY PICTURE HERE IS A STAND-IN (art/fill/, tools/new_art/make_fill.py).

const LandLight := preload("res://scripts/highlands/land_light.gd")
const Pocket := preload("res://scripts/highlands/pocket.gd")
const CracksPlan := preload("res://scripts/highlands/cracks_plan.gd")
const Grottos := preload("res://scripts/highlands/grottos.gd")
const LootPlan := preload("res://scripts/highlands/loot_plan.gd")
const Sfx := preload("res://scripts/sfx.gd")

const TELLS := {"crystal": "glow", "cache": "glint", "bats": "breath", "frozen": "breath"}
const SEEN := 900.0                  # one farther from everybody than this stands still
const ORE := [4, 6]                  # tiles of ore in a crystal grotto's walls
static var MEMORY := 15              # in a keepers' cache, for each player there
const CHEST_ID := 9300               # a cache's chest's own number in the world's save: this and the crack's own in its list

const SAYS := {
	"crystal": "A hollow full of smoky crystals.",
	"bats": "Bats. You have woken them.",
	"cache": "A keepers' cache, shut up long ago.",
	"frozen": "A hollow of old ice. There is something in it.",
}


class Spot:
	var plan := {}
	var way: Array = []              # the rock between the face and the grotto, from the face in
	var room: Array = []             # the grotto's tiles
	var open := false
	var shape := 0
	var crack: Piece                 # the split, on the nearest rock still standing in the way
	var seam: Piece                  # and what shows in it
	var foot := Vector2.ZERO
	var taken := false               # what lay in it is gone (a cache's chest keeps its own count: loot.gd)
	var hits := 0.0                  # how far its ice is chipped
	var shook := -9.0
	var waking: Array = []           # its bats still asleep on the wall: [{in (seconds), at, node}]
	var glows: Array = []            # its soft lights, which breathe
	var lights: Array = []           # [[where (world units), how far (map pixels), how strong, warm]]


var land
var spots: Array = []
var clock := 0.0


func setup(plan_: Array) -> void:
	if plan_.is_empty():
		return
	_load("fill")
	for c in plan_:
		var s := Spot.new()
		s.plan = c
		s.way = CracksPlan.way(c)
		s.room = CracksPlan.room(c)
		s.taken = bool(c.get("taken", false))
		s.shape = posmod((c["tile"] as Vector2i).x + (c["tile"] as Vector2i).y * 3, 3)
		s.open = s.room.any(func(t): return not LandMap.rocky(map.kind(t.x, t.y)))
		s.crack = _stand(Vector2.ZERO, func(n: Piece) -> void: _put(n, "crack_%d" % s.shape, Vector2(0, SORT_BIAS)))
		s.seam = _stand(Vector2.ZERO, func(n: Piece) -> void: _draw_seam(n, s), true)
		spots.append(s)
		_move_crack(s)
		if s.open:
			Grottos.furnish(self, s)
	_lights()


## The split shows on the face of the first rock still standing in the way in; once the way is through there is none.
func _move_crack(s: Spot) -> void:
	var left: Array = s.way.filter(func(t): return LandMap.rocky(map.kind(t.x, t.y)))
	var there: bool = not left.is_empty() and not s.open
	s.crack.visible = there
	s.seam.visible = there
	if there:
		s.foot = Vector2(float(left[0].x) + 0.5, float(left[0].y) + 1.0) * TILE
		s.crack.position = s.foot - Vector2(0, SORT_BIAS)
		s.seam.position = s.crack.position + Vector2(0, 0.1)


## A tile was dug (highlands.gd `dug_at`).
func dug(tile: Vector2i) -> void:
	for s: Spot in spots:
		if s.open:
			continue
		if tile in s.room or tile == s.way[-1]:
			s.open = true
			Pocket.open(game, map, land, s.room, tile)
			_ore(s)
			Grottos.furnish(self, s)
			_lights()
			_tell(SAYS[s.plan["kind"]])
			Grottos.found(self, s)
			Sfx.play(game, "rumble", -14.0, 1.3)
			_move_crack(s)
			_save()
		elif tile in s.way:
			_move_crack(s)


## A little ore in a crystal grotto's back wall and sides, copper only where the land has copper.
func _ore(s: Spot) -> void:
	if s.plan["kind"] != "crystal":
		return
	var rng := _dice(s)
	var walls: Array = []
	for t: Vector2i in s.room:
		for o: Vector2i in [Vector2i.UP, Vector2i.LEFT, Vector2i.RIGHT]:
			var u := t + o
			if not (u in s.room) and not (u in s.way) and not (u in walls) and map.kind(u.x, u.y) == LandMap.ROCK and not map.is_granite(u.x, u.y) and not map.fixed(u.x, u.y):
				walls.append(u)
	if walls.is_empty():
		return
	var kind := LandMap.COPPER if map.copper_at(walls[0].x, walls[0].y) and rng.randf() < 0.5 else LandMap.TIN
	var from: Vector2i = walls[rng.randi() % walls.size()]
	walls.sort_custom(func(a, b): return Vector2(a).distance_to(Vector2(from)) < Vector2(b).distance_to(Vector2(from)))
	var lump: Array = []
	for t: Vector2i in walls.slice(0, rng.randi_range(ORE[0], ORE[1])):
		if map.dig(t.x, t.y) >= 0 and map.fill(t.x, t.y, kind):
			lump.append(t)
			if land != null:
				land.changed(t)
	map.add_vein(lump, kind)
	Pocket.show(land, lump)


func _dice(s: Spot) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([map.seed_value, "a grotto", s.plan["tile"]])
	return rng


## What shows in the split: by its kind.
func _draw_seam(n: Piece, s: Spot) -> void:
	var foot := Vector2(0, SORT_BIAS - 0.1)
	var beat := 0.86 + 0.14 * sin(clock * 1.2 + float(s.shape))
	match TELLS[s.plan["kind"]]:
		"glow":
			_put(n, "spill", foot + Vector2(0, 4), Color(1, 1, 1, beat))
			_put(n, "glow", foot + Vector2(0, -4), Color(1, 1, 1, beat))
			_put(n, "seam_%d" % s.shape, foot, Color(1, 1, 1, 0.55 + 0.45 * beat))
		"glint":
			_draw_glint(n, s, foot)
		"breath":
			_draw_breath(n, foot)


## Something in there catches the light: a spark that comes, grows a cross and goes, now here, now there.
func _draw_glint(n: Piece, s: Spot, foot: Vector2) -> void:
	var round_ := fmod(clock + float(s.shape), 3.4)
	var at := (foot + Vector2(float(posmod(int(clock / 3.4) * 5 + s.shape, 5) - 2), -9.0 - float(posmod(int(clock / 3.4) * 7, 9))) * PX).snapped(Vector2(PX, PX))
	var up := clampf(1.0 - absf(round_ - 0.35) / 0.35, 0.0, 1.0)
	if up <= 0.0:
		return
	n.draw_rect(Rect2(at, Vector2(PX, PX)), Color(1.0, 0.98, 0.88, up))
	for d: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
		for k in range(1, 3):
			n.draw_rect(Rect2(at + d * PX * float(k), Vector2(PX, PX)), Color(1.0, 0.96, 0.82, clampf(up * 1.6 - 0.5 * float(k), 0.0, 1.0) * 0.8))


## A cold draught comes out in slow breaths, with motes in it: it spreads over the grass and is gone.
func _draw_breath(n: Piece, foot: Vector2) -> void:
	for k in 3:
		var t := fmod(clock / 4.2 + float(k) / 3.0, 1.0)
		_put(n, "mist", foot + Vector2(sin(t * 3.0 + float(k)) * 5.0, -9.0 + t * 24.0), Color(1, 1, 1, sin(t * PI)))
	for k in 7:
		var t := fmod(clock / 3.1 + float(k) * 0.37, 1.0)
		var at := (foot + Vector2(sin(t * 4.0 + float(k) * 2.1) * (3.0 + 15.0 * t), -12.0 + 30.0 * t - 10.0 * sin(t * PI))).snapped(Vector2(PX, PX))
		n.draw_rect(Rect2(at, Vector2(PX, PX)), Color(0.90, 0.95, 1.0, 0.75 * sin(t * PI)))


func tick(delta: float) -> void:
	clock += delta
	for s: Spot in spots:
		if not s.waking.is_empty():
			Grottos.rouse(self, s, delta)
		if _nearest(s.foot) > SEEN:
			continue
		if s.open:
			for t in s.glows:
				t.queue_redraw()
		else:
			s.seam.queue_redraw()


func _lights() -> void:
	LandLight.extra = LandLight.extra.filter(func(l): return not l.has("grotto"))
	for k in spots.size():
		for l in spots[k].lights:
			LandLight.extra.append({"x": l[0].x / 2.0, "y": l[0].y / 2.0, "r": l[1], "strength": l[2], "fire": l[3], "grotto": k})
	if land != null and is_instance_valid(land) and land.has_method("lights_changed"):
		land.lights_changed()


func _exit_tree() -> void:
	LandLight.extra = LandLight.extra.filter(func(l): return not l.has("grotto"))


## Is this ground a grotto's, or before a crack (build.gd: nothing is built on it)?
func holds(t: Vector2i) -> bool:
	return spots.any(func(s): return t in s.room or t in s.way or (absi(t.x - s.plan["tile"].x) <= 1 and t.y == s.plan["tile"].y))


func world_data() -> Dictionary:
	return {"cracks": CracksPlan.data(spots.map(func(s): return s.plan.merged({"taken": s.taken}, true)))}


## The chests of the keepers' caches, for the world's others (loot.gd): in the rock until the grotto is open.
static func chests(map_: LandMap, plan: Array) -> Array:
	var out: Array = []
	for k in plan.size():
		if plan[k]["kind"] != "cache":
			continue
		var tile := CracksPlan.corner(plan[k]) + Vector2i(int(plan[k]["wide"]) / 2, 0)
		var c := {"id": CHEST_ID + k, "pocket": -1, "kind": "plain", "tile": tile, "foot": Vector2(tile.x * 16 + 8, tile.y * 16 + 13), "plain": true, "buried": true}
		c.merge(LootPlan._holds(map_.seed_value, CHEST_ID + k, "plain", false, 1, map_.copper_at(tile.x, tile.y)))
		c["blank"] = false               # (no more Blank stones than the world gives already)
		out.append(c)
	return out


## Online: what must be the same on both computers.
func net_state() -> Array:
	return spots.map(func(s): return [s.open, s.taken, snappedf(s.hits, 0.01), s.waking.size()])
