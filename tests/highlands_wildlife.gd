extends SceneTree
## The Highlands' wildlife (version 85): the rock hare, the ptarmigan and the mountain goat, hunted for what they
## leave. Darren's list after version 50: "rock hares drop small hides + gut, mountain goats drop large hides + horn,
## ptarmigan drop feathers"; his go, 29 November: "Let's add the animal drops". Prints PASS / FAIL lines.
##
##   godot --headless --path . --fixed-fps 60 -s tests/highlands_wildlife.gd
##
## Their pictures and what they leave, where they live (and that adding them moved nobody else, and no chest), each
## one alone in the test arena (the hare bolts, the bird bursts up and flies off, the goat runs, and none of them hurts
## you), then on the land: coming near sets a group off, they run, they settle where they ended up, and a kill leaves
## its hide, gut, horn or feathers and a little Memory.
## Version 142 (Darren, 22 December: "animals need to be scared of you, and attempt to run away on sight or noise"):
## they run from the sight of you, and from a noise with no sight of you at all; one that has stopped runs again when
## you come on; running tires them, so a walking player still catches each one. And the cows and the crows, which were
## only pictures on the land, run and fly off too (scripts/highlands/herd.gd).

const PlayerScript := preload("res://scripts/player.gd")
const PlayerInput := preload("res://scripts/player_input.gd")
const LandMap := preload("res://scripts/highlands/land_map.gd")
const Painter := preload("res://scripts/highlands/land_painter.gd")
const Highlands := preload("res://scripts/highlands/highlands.gd")
const WorldGen := preload("res://scripts/highlands/world_gen.gd")
const WholeLand := preload("res://scripts/highlands/whole_land.gd")
const FoePlan := preload("res://scripts/highlands/foe_plan.gd")
const LootPlan := preload("res://scripts/highlands/loot_plan.gd")
const Nav := preload("res://scripts/highlands/nav.gd")
const Snow := preload("res://scripts/highlands/snow.gd")
const Loot := preload("res://scripts/highlands/loot.gd")
const Bag := preload("res://scripts/highlands/bag.gd")
const ItemArt := preload("res://scripts/highlands/item_art.gd")
const Make := preload("res://scripts/foes/make.gd")
const Creature := preload("res://scripts/foes/creature.gd")
const Wild := preload("res://scripts/foes/wild.gd")
const Hare := preload("res://scripts/foes/rock_hare.gd")
const Bird := preload("res://scripts/foes/ptarmigan.gd")
const Goat := preload("res://scripts/foes/goat.gd")
const Grouse := preload("res://scripts/foes/capercaillie.gd")
const Heard := preload("res://scripts/highlands/noise.gd")
const Herd := preload("res://scripts/highlands/herd.gd")
const HerdLook := preload("res://scripts/highlands/herd_look.gd")
const Art := preload("res://scripts/art.gd")
const TILE := 32.0
static var WALK: float = 220.0 * Highlands.PLAYER_PACE      # how fast you walk in the Highlands (player.gd MOVE_SPEED)
const START := Vector2(500, 560)       # the arena: the player stands left of the middle, and the animals run right
const SEEDS := [424242, 1, 7, 123456, 987654]
const LEAVES := {"rock_hare": {"hide_small": 1, "gut": 1, "meat": 1}, "goat": {"hide_large": 1, "goat_horn": 1, "meat": 2}, "ptarmigan": {"feather": 2}}

var fails := 0
var checks := 0
var m                                  # the arena
var p                                  # its player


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
	_art()
	_hare_sits()
	_items()
	_where()
	await _arena_open()
	await _hare()
	await _bird()
	await _goat()
	await _run_down()
	await _arena_close()
	await _land()
	await _herd()
	print("%s  the wildlife: %d checks, %d failed" % ["PASS" if fails == 0 else "FAIL", checks, fails])
	quit(1 if fails > 0 else 0)


# --- The art, and what they leave ------------------------------------------------------------

## The Art builder's wildlife sheet: every strip each animal asks for, with a box on the sheet, the right size.
func _art() -> void:
	var sheet := Art.texture(Wild.WILD_SHEET)
	_check(sheet != null, "the wildlife sheet is in the game (art/foes/wildlife.png)")
	var book: Dictionary = Art.json(Wild.WILD_BOOK).get("actors", {})
	var want := {"rock_hare": ["idle", "run", "hit", "death"], "ptarmigan": ["idle", "flush", "fly", "hit", "death"],
		"goat": ["idle", "graze", "move", "hit", "death"]}
	for kind in want:
		var info: Dictionary = book.get(kind, {})
		_check(not info.is_empty() and info.has("origin_feet"), "the book has the %s, with its feet" % kind)
		for strip in want[kind]:
			var s: Dictionary = info.get("strips", {}).get(strip, {})
			var box: Array = s.get("box", [])
			var ok := box.size() == 4 and int(s.get("frames", 0)) >= 1 and int(box[2]) == int(info["frame"][0]) * int(s["frames"]) and int(box[3]) == int(info["frame"][1])
			if ok and sheet != null:
				ok = float(box[0]) + float(box[2]) <= float(sheet.get_width()) and float(box[1]) + float(box[3]) <= float(sheet.get_height())
			_check(ok and Creature.strip_tex(box, Wild.WILD_SHEET) != null, "the %s's %s strip lies on the sheet" % [kind, strip])
	_check(Make.WILDLIFE.size() == 3, "three kinds of wildlife")
	for kind in Make.WILDLIFE:
		_check(Make.knows(kind) and not Make.knows(kind + "_elite"), "a %s can be made, and has no elite" % kind)
	# No marks on the floor (Darren, 23 November: only bosses), and nothing that hurts.
	for f in ["wild", "rock_hare", "ptarmigan", "goat"]:
		var src: String = (load("res://scripts/foes/%s.gd" % f) as GDScript).source_code
		_check(not src.contains("Warn.") and not src.contains("func _draw_ground"), "%s.gd draws no warning mark" % f)


## What each leaves (to every player, as an elite's ore), and those things in the inventory: names, a line each,
## stacks of 99, and their pictures in the bag and on the ground.
func _items() -> void:
	for kind in LEAVES:
		_check(str(Loot.DROPS.get(kind, {})) == str(LEAVES[kind]), "a %s leaves %s (%s)" % [kind, str(LEAVES[kind]), str(Loot.DROPS.get(kind, {}))])
		_check(int(Loot.MEMORY_FOR.get(kind, 0)) > 0, "and a little Memory (%d)" % int(Loot.MEMORY_FOR.get(kind, 0)))
	_check(int(Loot.MEMORY_FOR["goat"]) > int(Loot.MEMORY_FOR["rock_hare"]), "a goat, harder to catch, is worth more Memory than a hare")
	for id in ["hide_small", "hide_large", "gut", "goat_horn", "feather", "meat"]:
		_check(id in Bag.ORDER and Bag.NAMES.has(id) and Bag.name_of(id) != id, "the inventory knows %s (%s)" % [id, Bag.name_of(id)])
		_check(Bag.TEXTS.has(id) and Bag.text_of(id).length() > 10, "with a line about it")
		_check(Bag.stack_of(id) == Bag.STACK, "%s stacks to %d" % [id, Bag.STACK])
		_check(ItemArt.size("item_" + id) == Vector2(16, 16), "%s has its 16 by 16 picture in the bag (%s)" % [id, str(ItemArt.size("item_" + id))])
		_check(ItemArt.size("drop_" + id) != Vector2.ZERO, "and its picture on the ground")
	_check(Bag.name_of("goat_horn") != Bag.name_of("horn_body"), "a goat's horn is not the Warhorn")


# --- Where they live -------------------------------------------------------------------------

func _where() -> void:
	var cave := Vector2(LandMap.MID + 0.5, LandMap.MID + 0.5)
	var totals := {}
	for sv in SEEDS:
		var map: LandMap = WholeLand.make(sv)["map"]
		var plan := FoePlan.make(map)
		var yard: Vector2 = map.sites["scrapyard"]["at"]
		var snow := Snow.centre(map)
		var wrong := 0
		var not_heather := 0
		var not_ledge := 0
		var count := {}
		for g in plan:
			if str(g["what"]) != "wildlife":
				continue
			var kind := str(g["members"][0][0])
			count[kind] = int(count.get(kind, 0)) + (g["members"] as Array).size()
			var at: Vector2 = g["home"]
			var place := int(g.get("place", -1))
			var p: Dictionary = map.pockets[place] if place >= 0 and place < map.pockets.size() else {}
			var grounds := at.distance_to(yard) < FoePlan.SCRAP_REACH or (snow != Vector2.INF and at.distance_to(snow) < Snow.REACH + Snow.HOUNDS_NEAR)
			if int(g["pocket"]) != -1 or p.is_empty() or bool(p.get("sealed", false)) or str(p.get("site", "")) in FoePlan.WILD_NOT \
					or at.distance_to(cave) < FoePlan.SAFE or grounds or not (kind in Make.WILDLIFE) \
					or (g["members"] as Array).any(func(mm): return str(mm[0]) != kind or bool(mm[1])) \
					or not map.walkable(int(at.x), int(at.y)):
				wrong += 1
			if kind == "ptarmigan" and not _heather_at(map, Vector2i(int(at.x), int(at.y))):
				not_heather += 1
			if kind == "goat" and not map.is_rock(int(at.x), int(at.y) - 1):
				not_ledge += 1
		_check(wrong == 0, "seed %d: the wildlife lives in groups of one kind, in the moor's open places, away from the cave, the named places and the goblins' and hounds' ground (%d wrong)" % [sv, wrong])
		_check(not_heather == 0, "seed %d: ptarmigan live at a heather bush (%d not)" % [sv, not_heather])
		_check(not_ledge == 0, "seed %d: goats live at the foot of the rock (%d not)" % [sv, not_ledge])
		_check(int(count.get("goat", 0)) < int(count.get("rock_hare", 0)), "seed %d: goats are rarer than hares (%s)" % [sv, str(count)])
		for k in count:
			totals[k] = int(totals.get(k, 0)) + int(count[k])
		# Adding them moved nobody else, and no chest: everyone else's plan is what it is with no wildlife at all.
		if sv == SEEDS[0] or sv == SEEDS[1]:
			var shares := [FoePlan.HARE_SHARE, FoePlan.BIRD_SHARE, FoePlan.GOAT_SHARE]
			FoePlan.HARE_SHARE = 0.0
			FoePlan.BIRD_SHARE = 0.0
			FoePlan.GOAT_SHARE = 0.0
			var bare := FoePlan.make(map)
			FoePlan.HARE_SHARE = shares[0]
			FoePlan.BIRD_SHARE = shares[1]
			FoePlan.GOAT_SHARE = shares[2]
			var others := plan.filter(func(g): return str(g["what"]) != "wildlife")
			_check(str(others) == str(bare), "seed %d: with the wildlife, every other group is where it was without it" % sv)
			_check(str(LootPlan.make(map, plan)) == str(LootPlan.make(map, bare)), "seed %d: and every chest" % sv)
	for kind in Make.WILDLIFE:
		_check(int(totals.get(kind, 0)) > 0, "there are %ss on the land" % kind)
	print("      over %d lands: %s" % [SEEDS.size(), str(totals)])


func _heather_at(map: LandMap, t: Vector2i) -> bool:
	var span := LandMap.CHUNK * LandMap.TILE_PX
	var c := Vector2i(floori(float(t.x * LandMap.TILE_PX) / span), floori(float(t.y * LandMap.TILE_PX) / span))
	for pl in map.plants_in(c.x, c.y):
		if str(pl["n"]).begins_with("heath_") and floori(float(pl["x"]) / LandMap.TILE_PX) == t.x and floori(float(pl["y"]) / LandMap.TILE_PX) == t.y:
			return true
	return false


# --- Each alone, in the arena (where there is no group, so it runs at once) ------------------

func _arena_open() -> void:
	m = load("res://scripts/main.gd").new()
	m.inputs = [PlayerInput.make("script")]
	root.add_child(m)
	await _frames(3)
	m.spawning = false
	m._set_invincible(false)
	m.clear_enemies()
	if is_instance_valid(m.home_dummy):
		m.home_dummy.queue_free()
	p = m.player
	await _frames(2)


func _arena_close() -> void:
	m.queue_free()
	await _frames(3)


func _reset(at := START) -> void:
	for e in get_nodes_in_group("foes"):
		e.queue_free()
	p.input.move = Vector2.ZERO
	p.global_position = at
	p.reset_physics_interpolation()
	p.hp = p.max_hp
	p.invuln = 0.0
	p.unhurt = false
	p.hurt_vel = Vector2.ZERO
	await _frames(3)
	p.hp = p.max_hp
	p.invuln = 0.0


func _put(kind: String, offset: Vector2):
	var e = Make.make(kind)
	e.position = p.global_position + offset
	m.world.add_child(e)
	e.died.connect(m._on_enemy_died)       # (as the lab's Spawn page does)
	return e


func _wait(until: Callable, most: int) -> int:
	for i in most:
		if until.call():
			return i
		await physics_frame
	return -1


func _anim(e) -> String:
	return str(e._sprite().get("anim", ""))


func _hare() -> void:
	await _reset()
	var h = _put("rock_hare", Vector2(60, 0))
	await _frames(2)
	_check(h.max_hp == Hare.HP and h.timid and h.contact_damage == 0.0 and not h._sprite().is_empty(), "a rock hare has its health, is timid, hurts nobody, and is drawn from its pictures")
	_check(Hare.BOLT < WALK * 0.9, "it bolts slower than you walk (%d)" % int(Hare.BOLT))
	var hp0: float = p.hp
	var t := await _wait(func(): return h.mode == "bolt", 30)
	_check(t >= 0, "come near a rock hare and it bolts")
	await _frames(6)
	_check(_anim(h) == "run", "bolting, it shows its run strip (%s)" % _anim(h))
	t = await _wait(func(): return h.stopped, 600)
	var d: float = h.global_position.distance_to(p.global_position)
	_check(t >= 0 and h.mode == "look" and d >= Hare.SAFE - 4.0 and d < Hare.SAFE + 40.0, "it runs until it is %d away, then sits (%.0f)" % [int(Hare.SAFE), d])
	# Sat, it watches you; come on and it bolts again (version 142; from version 130 to 141 only a blow did that).
	await _stand_at(h, Hare.SHY * Wild.AGAIN + 20.0)
	var at: Vector2 = h.global_position
	await _frames(30)
	_check(h.stopped and h.global_position.distance_to(at) < 4.0, "%.0f away it stays sat" % (Hare.SHY * Wild.AGAIN + 20.0))
	_check(h.facing.dot(p.global_position - h.global_position) > 0.0, "watching you")
	await _stand_at(h, Hare.SHY * Wild.AGAIN - 20.0)
	t = await _wait(func(): return h.mode == "bolt", 30)
	_check(t >= 0 and not h.stopped, "come on and it bolts again")
	t = await _wait(func(): return h.stopped, 900)
	_check(t >= 0, "and stops again")
	h.take_hit(0.0, Vector2.RIGHT, 0.0, false, Color.WHITE)
	await _frames(2)
	_check(not h.stopped and h.mode == "bolt", "hit, it bolts again")
	_check(p.hp == hp0, "a hare never hurts you")
	var kills: int = m.kills
	h.take_hit(Hare.HP, Vector2.RIGHT, 0.0, false, Color.WHITE)
	await _frames(3)
	_check(m.kills == kills + 1, "one good blow is enough for a hare (%d health)" % int(Hare.HP))


func _bird() -> void:
	await _reset()
	var b = _put("ptarmigan", Vector2(40, 0))
	await _frames(2)
	_check(b.max_hp == Bird.HP and b.timid and b.contact_damage == 0.0 and not b._sprite().is_empty(), "a ptarmigan has its health, is timid, hurts nobody, and is drawn from its pictures")
	_check(Bird.FLY < WALK * 0.9, "it flies slower than you walk (%d)" % int(Bird.FLY))
	var hp0: float = p.hp
	var t := await _wait(func(): return b.mode == "flush", 30)
	_check(t >= 0, "come near a ptarmigan and it bursts up")
	await _frames(2)
	_check(_anim(b) == "flush", "bursting up, it shows its flush strip (%s)" % _anim(b))
	t = await _wait(func(): return b.mode == "fly", int(Bird.FLUSH * 60.0) + 6)
	_check(t >= 0, "then it flies off")
	await _frames(4)
	_check(_anim(b) == "fly", "flying, it shows its fly strip (%s)" % _anim(b))
	t = await _wait(func(): return b.mode == "down", int(Bird.FLY_TIME * 60.0) + 10)
	var d: float = b.global_position.distance_to(p.global_position)
	_check(t >= 0 and b.stopped and d > 100.0, "and comes down a little way off (%.0f world units)" % d)
	# Down, it sits tight till you are close again (version 142; from version 130 to 141 only a blow sent it up).
	await _stand_at(b, Bird.SHY * Wild.AGAIN + 20.0)
	var at: Vector2 = b.global_position
	await _frames(30)
	_check(b.mode == "down" and b.global_position.distance_to(at) < 4.0, "%.0f away it stays down" % (Bird.SHY * Wild.AGAIN + 20.0))
	await _stand_at(b, Bird.SHY * Wild.AGAIN - 20.0)
	t = await _wait(func(): return b.mode == "flush", 30)
	_check(t >= 0, "come on and it goes up again")
	t = await _wait(func(): return b.stopped, 300)
	_check(t >= 0, "and comes down again")
	b.take_hit(0.0, Vector2.RIGHT, 0.0, false, Color.WHITE)
	await _frames(2)
	_check(b.mode == "flush" and not b.stopped, "hit, it goes up again")
	_check(p.hp == hp0, "a ptarmigan never hurts you")
	var kills: int = m.kills
	b.take_hit(Bird.HP, Vector2.RIGHT, 0.0, false, Color.WHITE)
	await _frames(3)
	_check(m.kills == kills + 1, "one good blow is enough for a ptarmigan (%d health)" % int(Bird.HP))


func _goat() -> void:
	await _reset()
	var gt = _put("goat", Vector2(100, 0))
	await _frames(2)
	_check(gt.max_hp == Goat.HP and gt.timid and gt.contact_damage == 0.0 and not gt._sprite().is_empty(), "a mountain goat has its health, is timid, hurts nobody, and is drawn from its pictures")
	_check(Goat.HP >= Hare.HP * 3.0 and Goat.SHY > Hare.SHY and Goat.SHY > Bird.SHY, "it takes more blows than a hare and sees you coming from farther off")
	_check(Goat.RUN < WALK * 0.9, "even running it is slower than you walk (%d)" % int(Goat.RUN))
	var hp0: float = p.hp
	await _frames(10)
	var a: Vector2 = gt.global_position
	await _frames(30)
	var ran: float = gt.global_position.distance_to(a) * 2.0
	_check(ran > Goat.RUN * 0.8 and ran < Goat.RUN * 1.2, "it runs from the sight of you (%.0f a second; running %d)" % [ran, int(Goat.RUN)])
	_check(_anim(gt) == "move", "running, it shows its move strip (%s)" % _anim(gt))
	var t := await _wait(func(): return gt.stopped, 600)
	var d: float = gt.global_position.distance_to(p.global_position)
	_check(t >= 0 and d >= Goat.SAFE - 4.0, "%.0f away it stops" % d)
	_check(gt.facing.dot(p.global_position - gt.global_position) > 0.0, "and watches you")
	await _stand_at(gt, Goat.SHY * Wild.AGAIN + 20.0)
	a = gt.global_position
	await _frames(30)
	_check(gt.global_position.distance_to(a) < 4.0, "%.0f away it stays" % (Goat.SHY * Wild.AGAIN + 20.0))
	await _stand_at(gt, Goat.SHY * Wild.AGAIN - 20.0)
	t = await _wait(func(): return not gt.stopped, 30)
	_check(t >= 0, "come on and it is off again")
	await _frames(int(Creature.BREATH * 60.0))
	gt.take_hit(1.0, Vector2.RIGHT, 0.0, false, Color.WHITE)
	await _frames(10)
	a = gt.global_position
	await _frames(30)
	ran = gt.global_position.distance_to(a) * 2.0
	_check(ran > Goat.RUN * 0.8 and ran < Goat.RUN * 1.2, "hit, it has its legs back and runs (%.0f a second; running %d)" % [ran, int(Goat.RUN)])
	_check(not gt.dead and gt.hp < gt.max_hp, "one small blow does not finish it")
	_check(p.hp == hp0, "a goat never hurts you")


## Stand `d` from an animal, on its left or its right, whichever has the more room for it to run.
func _stand_at(e, d: float) -> void:
	var side := -1.0 if e.global_position.x < 900.0 else 1.0
	p.global_position = e.global_position + Vector2(side * d, 0)
	p.reset_physics_interpolation()
	await _frames(1)


## They can still be hunted: walking after one, never quicker than a walk, you are on it within this many seconds.
func _run_down() -> void:
	PlayerScript.PACE = Highlands.PLAYER_PACE      # (the arena's own walk is the faster one)
	for kind in Make.WILDLIFE + ["capercaillie"]:
		await _reset(Vector2(250, 560))
		var e = _put(kind, Vector2(150, 0))
		await _frames(2)
		var t := -1
		var ran := false
		for f in 60 * 12:
			var off: Vector2 = e.global_position - p.global_position
			p.input.move = off.normalized()
			ran = ran or e.velocity.length() > 60.0
			if off.length() < 34.0:
				t = f
				break
			await physics_frame
		p.input.move = Vector2.ZERO
		_check(ran and t > 60, "a %s runs from you and is not caught at once (%.1f s)" % [kind, t / 60.0])
		_check(t >= 0, "and walking after it you catch a %s within 12 seconds" % kind)
	PlayerScript.PACE = 1.0


# --- On the land -----------------------------------------------------------------------------

func _game(seed_value: int):
	var g = Highlands.new()
	g.inputs = [PlayerInput.make("script")]
	g.world_seed = seed_value
	g.welcome = false
	g.with_events = false
	root.add_child(g)
	return g


## The nearest group of one kind of wildlife to a place.
func _nearest(foes, from: Vector2, kind: String) -> Dictionary:
	var best := {}
	var best_d := INF
	for gr in foes.plan:
		if str(gr["what"]) != "wildlife" or str(gr["members"][0][0]) != kind:
			continue
		# (Not one with others of the moor's where the player will stand: a capercaillie put up there puts these up too.)
		var stand: Vector2 = (gr["home"] as Vector2) * TILE + Vector2(0, 700)
		if foes.plan.any(func(o): return str(o["members"][0][0]) == "capercaillie" and ((o["home"] as Vector2) * TILE).distance_to(stand) < 300.0):
			continue
		var d: float = ((gr["home"] as Vector2) * TILE).distance_to(from)
		if d < best_d:
			best_d = d
			best = gr
	return best


func _go_to(g, at: Vector2) -> void:
	var tile: Vector2i = g.foes.nav.nearest_free(Nav.tile_of(at), 8)
	g.player.global_position = Nav.middle_of(tile) if tile.x >= 0 else at
	g.player.reset_physics_interpolation()
	g.rig.snap()


## A place `d` from `e` that a player can stand on and that it can see (INF if there is none).
func _beside(g, e, d: float) -> Vector2:
	for k in 16:
		var at: Vector2 = e.global_position + Vector2.from_angle(float(k) * TAU / 16.0) * d
		if g.foes.nav.is_free(Nav.tile_of(at)) and g.foes.nav.sees(e.global_position, at):
			return at
	return Vector2.INF


## A free place at least `d` from `e`, in its sight or not.
func _far_from(g, e, d: float) -> Vector2:
	for k in 16:
		var at: Vector2 = e.global_position + Vector2.from_angle(float(k) * TAU / 16.0) * (d + 64.0)
		var tile: Vector2i = g.foes.nav.nearest_free(Nav.tile_of(at), 2)
		if tile.x >= 0 and Nav.middle_of(tile).distance_to(e.global_position) >= d:
			return Nav.middle_of(tile)
	return Vector2.INF


func _stand(g, at: Vector2) -> void:
	g.player.global_position = at
	g.player.reset_physics_interpolation()
	g.rig.snap()


func _in_rock(foes, pack) -> int:
	var n := 0
	for e in pack.living():
		var t := Nav.tile_of(e.global_position)
		if not foes.nav.map.walkable(t.x, t.y):
			n += 1
	return n


func _land() -> void:
	var g = _game(424242)
	await _frames(3)
	var q = g.player
	q.unhurt = true
	var foes = g.foes
	var in_rock := 0
	for kind in Make.WILDLIFE:
		var gr := _nearest(foes, q.global_position, kind)
		_check(not gr.is_empty(), "there are %ss on this land" % kind)
		if gr.is_empty():
			continue
		var home: Vector2 = (gr["home"] as Vector2) * TILE
		_go_to(g, home + Vector2(0, 700))
		await _wait(func(): return foes.packs.has(int(gr["id"])), 600)
		await _frames(10)
		var pack = foes.packs.get(int(gr["id"]))
		_check(pack != null and pack.neutral and not pack.alert, "a group of %ss is on the land as you come, calm" % kind)
		if pack == null or pack.living().is_empty():
			continue
		var e = pack.living()[0]
		var shy: float = e.shy
		# Standing still a good way off: nothing (unless one ambles right up to you).
		var off := _beside(g, e, shy + 110.0)
		if off == Vector2.INF:
			off = _far_from(g, e, shy + 110.0)
		_check(off != Vector2.INF, "%s: there is somewhere to stand off from it" % kind)
		if off == Vector2.INF:
			continue
		_stand(g, off)
		var nearest := INF
		for f in 120:
			await physics_frame
			for o in pack.living():
				nearest = minf(nearest, o.global_position.distance_to(q.global_position))
		_check(not pack.alert or nearest < shy, "%s: watched from %d away it goes about its day (nearest it came: %.0f)" % [kind, int(shy + 110.0), nearest])
		# A noise sets it off, seen or not (version 142): a tool's blow from past its sight.
		if not pack.alert:
			Heard.make(q.global_position, Heard.WORK + 200.0)
			var heard := await _wait(func(): return pack.alert, 30)
			_check(heard >= 0, "%s: a noise sets the group off with nobody near (%.0f away)" % [kind, e.global_position.distance_to(q.global_position)])
			_go_to(g, home + Vector2(0, 900))
			await _wait(func(): return not pack.alert, int((Creature.SETTLE + 8.0) * 60.0))
		# Come within its shy distance: the whole group is off, without a blow.
		var homes: Array = pack.living().map(func(o): return o.home)
		var near := _beside(g, e, shy * 0.5)
		if near == Vector2.INF:
			near = e.global_position + Vector2(shy * 0.5, 0)
		_stand(g, near)
		var t := await _wait(func(): return pack.alert, 30)
		_check(t >= 0, "%s: come within %d of one and the group is off, with no blow struck" % [kind, int(shy)])
		for o in foes.packs.values():        # (a boar that the noise woke is another matter)
			o.alert = o.alert and o == pack
		_check(not pack.hunting() and not g.folk.cannot_travel().contains("enemies"), "%s: running off they are not after you: a waystone still works" % kind)
		for f in 90:
			await physics_frame
			if f % 15 == 0:
				in_rock += _in_rock(foes, pack)
		_check(e.global_position.distance_to(q.global_position) > shy * 0.5 + 40.0, "%s: and away from you (%.0f away now)" % [kind, e.global_position.distance_to(q.global_position)])
		# Leave them alone: they settle where they ended up, and that is home now.
		_go_to(g, home + Vector2(0, 900))
		t = await _wait(func(): return not pack.alert, int((Creature.SETTLE + 6.0) * 60.0))
		_check(t >= 0, "%s: left alone a while, they settle (%.1f s)" % [kind, float(t) / 60.0])
		await _frames(30)
		var moved := false
		for k in pack.living().size():
			var o = pack.living()[k]
			if k < homes.size() and (o.home as Vector2).distance_to(homes[k]) > 24.0:
				moved = true
		_check(moved, "%s: they make their home where they stopped" % kind)
		# A kill: what it leaves goes into the bag, with its Memory.
		var bag = g.tools.bag_of(0)
		var before := {}
		for id in LEAVES[kind]:
			before[id] = bag.count(id)
		var mem0: int = g.loot.purses[0].memory
		var prey = pack.living()[0]
		_go_to(g, prey.global_position + Vector2(50, 0))
		await _frames(3)
		prey.take_hit(9999.0, Vector2.RIGHT, 0.0, false, Color.WHITE)
		await _frames(5)
		var got := {}
		for id in LEAVES[kind]:
			got[id] = bag.count(id) - int(before[id])
		_check(str(got) == str(LEAVES[kind]), "a %s killed leaves %s in your bag (%s)" % [kind, str(LEAVES[kind]), str(got)])
		_check(g.loot.purses[0].memory - mem0 == int(Loot.MEMORY_FOR[kind]), "and %d Memory (%d)" % [int(Loot.MEMORY_FOR[kind]), g.loot.purses[0].memory - mem0])
		_go_to(g, home + Vector2(0, 900))
		await _frames(10)
	_check(in_rock == 0, "running off, no animal ends up in the rock (%d times)" % in_rock)
	g.queue_free()
	await _frames(3)


# --- The cows and the crows (version 142) ----------------------------------------------------

func _beast_near(g, kind: String, free := 0.0) -> Dictionary:
	var best := {}
	var best_d := INF
	for b in g.herd.beasts:
		var d: float = (b["home"] as Vector2).distance_to(g.map.spawn * TILE)
		if b["kind"] == kind and d < best_d and _beside_at(g, b["home"], free) != Vector2.INF:
			best_d = d
			best = b
	return best


## A place `d` from `at` that a player can stand on and see it from.
func _beside_at(g, at: Vector2, d: float) -> Vector2:
	for k in 16:
		var to: Vector2 = at + Vector2.from_angle(float(k) * TAU / 16.0) * d
		if g.foes.nav.is_free(Nav.tile_of(to)) and g.foes.nav.sees(at, to):
			return to
	return Vector2.INF


func _herd() -> void:
	var g = _game(424242)
	await _frames(3)
	var q = g.player
	q.unhurt = true
	var left: Array = g.map.things.filter(func(t): return str(t["n"]) in Herd.KINDS)
	_check(g.herd != null and g.herd.beasts.size() > 10 and left.is_empty(), "the cows and the crows live on the land as animals, not as things of it (%d, %d left as things)" % [g.herd.beasts.size(), left.size()])
	_check(Herd.COW_RUN < WALK * 0.9, "a cow runs slower than you walk (%d)" % int(Herd.COW_RUN))
	# A cow: calm while you are off, running once it sees you, never into the rock, and grazing again after.
	var cow := _beast_near(g, "cow", Herd.COW_SEES * 0.5)
	_check(not cow.is_empty(), "there is a cow to walk up to")
	if not cow.is_empty():
		var at: Vector2 = cow["home"]
		_stand(g, _free_by(g, at, Herd.COW_SEES + 260.0))
		await _frames(30)
		var c = cow["node"]
		_check(c != null and c.mode == "calm", "a cow with nobody near stands and grazes")
		_stand(g, _beside_at(g, at, Herd.COW_SEES * 0.5))
		var t := await _wait(func(): return c.mode == "run", 30)
		_check(t >= 0, "it sees you and runs")
		var d0: float = c.feet.distance_to(q.global_position)
		var rock := 0
		for f in 180:
			await physics_frame
			var tile := Nav.tile_of(c.feet)
			if not g.foes.nav.map.walkable(tile.x, tile.y):
				rock += 1
		_check(c.feet.distance_to(q.global_position) > d0 + 60.0, "away from you (%.0f, now %.0f)" % [d0, c.feet.distance_to(q.global_position)])
		_check(rock == 0, "and never into the rock (%d ticks)" % rock)
		_stand(g, _free_by(g, at, 1000.0))
		t = await _wait(func(): return c.mode == "calm", 900)
		_check(t >= 0, "left alone, it looks back a while and grazes again")
		Heard.make(c.feet + Vector2(300, 0), Heard.WORK)
		t = await _wait(func(): return c.mode == "run", 30)
		_check(t >= 0, "a pickaxe out of its sight sets it off too")
	# A crow: up and away, and back later.
	var crow := _beast_near(g, "crow", Herd.CROW_SEES * 0.5)
	_check(not crow.is_empty(), "there is a crow to walk up to")
	if not crow.is_empty():
		var at: Vector2 = crow["home"]
		_stand(g, _free_by(g, at, Herd.CROW_SEES + 300.0))
		await _frames(30)
		var c = crow["node"]
		_check(c != null and c.mode == "calm", "a crow with nobody near hops about")
		_stand(g, _beside_at(g, at, Herd.CROW_SEES * 0.5))
		var t := await _wait(func(): return c.mode == "fly", 30)
		_check(t >= 0, "it sees you and flies off")
		await _frames(40)
		_check(c.lift > 20.0, "up into the air (%.0f)" % c.lift)
		t = await _wait(func(): return c.mode == "gone", 200)
		_check(t >= 0 and not c.visible, "and is gone")
		_stand(g, _free_by(g, at, Herd.CROW_SEES * 2.0 + 200.0))
		var was: float = Herd.CROW_BACK
		await _wait(func(): return c.mode == "calm", int((was + 6.0) * 60.0))
		_check(c.mode == "calm" and c.visible and c.feet == at, "it comes back once you have been gone a while (%s)" % c.mode)
	await _from_standing(g)
	await _old_pictures(g)
	g.queue_free()
	await _frames(3)


## Version 180, the painted cow and crow: after a fright each begins its calm life from standing. (Until then it went on
## with the step it was scared in: a cow scared as it grazed had its head on the ground at once when it calmed down.)
func _from_standing(g) -> void:
	for kind in ["cow", "crow"]:
		var b := _far_beast(g, kind)
		var n = b["node"]
		_check(n.look.there(), "the %s is drawn from the painted pictures" % kind)
		var low := func(): return n.look.strip == "chew" if kind == "cow" else n.look.strip == "peck"
		var t := await _wait(low, 600)
		_check(t >= 0, "left alone, the %s has its head down (%s)" % [kind, n.look.strip])
		var step: int = n.step
		n.scare(n.feet + Vector2(60, 0))
		n._look = 0.0
		if kind == "crow":
			await _wait(func(): return n.mode == "gone", 200)
			n.mode_t = 0.0
		await _wait(func(): return n.mode == ("look" if kind == "cow" else "land"), 300)
		n.mode_t = minf(n.mode_t, 0.2)
		await _wait(func(): return n.mode == "calm", 60)
		_check(step != 0 and n.step == 0 and n.look.strip == "idle" and n._frame() == 0, "after a fright the %s begins from standing (step %d, %s)" % [kind, n.step, n.look.strip])
		var stood := 0
		while n.mode == "calm" and n.look.strip == "idle" and stood < 300:
			await physics_frame
			stood += 1
		_check(stood > int(float(n.steps[0][1]) * 60.0) - 4, "and stands as long as it always does (%d ticks)" % stood)
		_check(not n.look.strip in ["chew", "rise", "peck"], "its head then goes down through the drawn move, or its tail swings (%s)" % n.look.strip)
		# A move plays to its end though the kit's step for it is over sooner.
		for step_name in {"cow": ["tail", "graze"], "crow": ["hop"]}[kind]:
			n.look.play("idle")
			n.look.begin(step_name)
			var seen := {}
			for i in int(n.look.long(step_name) * 60.0) + 2:
				if n.look.strip == step_name:
					seen[n.look.frame()] = true
				n.look.tick(1.0 / 60.0, true)
			_check(seen.size() == int(n.look.book["strips"][step_name]["frames"]) and n.look.strip != step_name, "the %s's %s is seen whole (%d frames), then it is over" % [kind, step_name, seen.size()])


## One of `kind` with its picture up, and nobody near enough to scare it.
func _far_beast(g, kind: String) -> Dictionary:
	var b := _beast_near(g, kind)
	_stand(g, _free_by(g, b["home"], 700.0))
	if b["node"] == null:
		g.herd.tick(0.0)
	return b


## Every cow and crow made anew when next somebody is near.
func _no_nodes(g) -> void:
	for b in g.herd.beasts:
		if b["node"] != null:
			b["node"].free()
			b["node"] = null


## Without the painted pictures (switched off, the sheet missing, or its book) the old ones are drawn, and nothing breaks.
func _old_pictures(g) -> void:
	for how in ["off", "no sheet", "no book"]:
		var tex = Art._cache.get(HerdLook.SHEET)
		var book = Art._json_cache.get(HerdLook.BOOK)
		match how:
			"off": HerdLook.ON = false
			"no sheet": Art._cache[HerdLook.SHEET] = null
			"no book": Art._json_cache[HerdLook.BOOK] = {}
		_no_nodes(g)
		for kind in ["cow", "crow"]:
			var n = _far_beast(g, kind)["node"]
			_check(not n.look.there() and HerdLook.of(kind).is_empty(), "%s: the %s is drawn from the old pictures" % [how, kind])
			var frames := {}
			for i in 400:
				await physics_frame
				frames[n._frame()] = true
			_check(frames.size() >= 3, "and lives its old life (%d pictures)" % frames.size())
			n.scare(n.feet + Vector2(60, 0))
			await _frames(30)
			_check(n.mode in ["run", "fly", "look"], "and runs or flies (%s)" % n.mode)
		_no_nodes(g)
		HerdLook.ON = true
		Art._cache[HerdLook.SHEET] = tex
		Art._json_cache[HerdLook.BOOK] = book
	_check(not HerdLook.of("cow").is_empty(), "and the painted ones are back")


## Version 180: the hare's frames are taller, for its ears as it runs. In every move it stands on its own feet's row
## (its shadow and its fall go by that), and standing, hit and dead its picture is as high as it was.
func _hare_sits() -> void:
	var info: Dictionary = Creature.actors_of(Creature.PAINTED_BOOK)["rock_hare"]
	var at := int(info["origin_feet"][1])
	var fw := int(info["frame"][0])
	for strip in ["idle", "hit", "death", "run"]:
		var tex := Creature.strip_tex(info["strips"][strip]["box"], str(info["sheet"]))
		var img := tex.get_image()
		var n := int(info["strips"][strip]["frames"])
		var low := 0
		var tops := {}
		for f in n:
			var r := img.get_region(Rect2i(f * fw, 0, fw, img.get_height())).get_used_rect()
			low = maxi(low, r.end.y - 1)
			tops[at - r.position.y] = true
			_check(r.position.y > 0, "the hare's %s %d isn't cut off at the top" % [strip, f])
		_check(low == at, "the hare's %s stands on its feet's row (%d, %d)" % [strip, low, at])
		if strip != "run":
			_check(tops.keys() == [30], "and is as tall as ever (%s)" % str(tops.keys()))
	_check(int(info["strips"]["run"]["frames"]) == 8, "its run is eight drawn frames")


func _free_by(g, at: Vector2, d: float) -> Vector2:
	for k in 16:
		var to: Vector2 = at + Vector2.from_angle(float(k) * TAU / 16.0) * d
		var tile: Vector2i = g.foes.nav.nearest_free(Nav.tile_of(to), 3)
		if tile.x >= 0:
			return Nav.middle_of(tile)
	return at + Vector2(0, d)
