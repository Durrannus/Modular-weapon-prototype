extends SceneTree
## Hollowoak Forest: what can be DONE there (30 December 2026). Ancient roots cut by an iron axe and by no lesser one, its
## trees felled and their stumps left or taken out, the honey, the great mushroom, the owl's hoard, the log and the chests,
## with a controller and with keys.
##   godot --headless --path . --fixed-fps 60 -s tests/forest_finds.gd

const Forest := preload("res://scripts/forest/forest.gd")
const Finds := preload("res://scripts/forest/forest_finds.gd")
const Tools := preload("res://scripts/highlands/tools.gd")
const ForestMap := preload("res://scripts/forest/forest_map.gd")
const LandMap := preload("res://scripts/highlands/land_map.gd")
const PlayerInput := preload("res://scripts/player_input.gd")
const TILE := 32.0

var failed := 0
var g
var p
var tools
var finds


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	Forest.ForestFoes.ON = 0          # (its enemies are not what is tried here: tests/forest_foes.gd)
	g = Forest.new()
	g.number = 1
	g.inputs = [PlayerInput.make("script"), PlayerInput.make("script")]
	root.add_child(g)
	await _frames(20)
	p = g.players[0]
	tools = g.tools
	finds = g.finds
	await _roots()
	await _trees()
	await _thin()
	await _honey()
	await _mushroom()
	await _taken_once()
	print("%d failed" % failed)
	quit(1 if failed > 0 else 0)


func check(what: String, ok: bool) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	if not ok:
		failed += 1


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _put(tile: Vector2) -> void:
	for q in g.players:
		q.global_position = tile * TILE
		q.velocity = Vector2.ZERO
		q.reset_physics_interpolation()
	g.rig.snap()
	g.land.jumped()
	g.solid.settle()
	await _frames(10)


## Swings the axe `n` times this way, the button held between them.
func _swing(n: int, way: Vector2) -> void:
	tools.hold_tool(0, "axe")
	p.input.stick_aim = way
	p.aim_dir = way
	p.input.attack_held = true
	var h = tools.hands[0]
	for k in n:
		for i in 120:
			await physics_frame
			if h.swing >= 0.0:
				break
		if k == n - 1:
			p.input.attack_held = false
		for i in 200:
			await physics_frame
			if h.swing < 0.0 or k < n - 1 and h.chained:
				break
	p.input.attack_held = false
	await _frames(70)


func _uses() -> void:
	p.input.interact_pressed = true
	await physics_frame
	p.input.interact_pressed = false
	await _frames(3)


func _prompts() -> Array:
	return g.ui.prompts.map(func(q): return q["text"])


func _roots() -> void:
	var m = g.map
	check("nobody is given an iron axe: it is made, or taken from the yard's rack", Finds.LAB_AXE == 0 and tools.make_of(0, "axe") != "iron")
	var r: Dictionary = m.roots.filter(func(q): return q["secret"] != ForestMap.NOWHERE)[0]
	var up: float = signf(float(r["secret"].y - r["at"].y))
	var shut := func() -> bool: return (r["tiles"] as Array).all(func(t): return not m.walkable(t.x, t.y))
	await _put(Vector2(r["at"]) + Vector2(0.5, 1.7 if up < 0 else -1.4))
	tools.hands[0].belt["axe"] = "bronze"
	await _swing(4, Vector2(0, up))
	check("a bronze axe does nothing to ancient roots, and the screen says why (%s)" % g.ui.hint, shut.call() and finds.hits.is_empty() and g.ui.hint == Finds.HARD)
	await _frames(int(Finds.HARD_FOR * 60.0) + 5)
	check("... and the words go again", g.ui.hint == "")
	tools.hands[0].belt["axe"] = "iron"
	var swings := 0
	while not r["cut"] and swings < 12:
		await _swing(1, Vector2(0, up))
		swings += 1
	check("an iron axe cuts them in a few swings (%d)" % swings, r["cut"] and swings >= 2 and swings <= 5)
	check("the way is open", (r["tiles"] as Array).all(func(t): return m.walkable(t.x, t.y)))
	var from: Vector2 = p.global_position
	p.input.move = Vector2(0, up)
	await _frames(70)
	p.input.move = Vector2.ZERO
	check("and it is walked through (%.1f tiles)" % (absf(p.global_position.y - from.y) / TILE), absf(p.global_position.y - from.y) > TILE * 3.0)
	await _put(Vector2(m.roots[1]["at"]) + Vector2(0.5, 30.0))
	await _frames(130)
	check("they stay cut", r["cut"] and not shut.call())


func _tree(kind: String) -> Dictionary:
	for t in g.map.things:
		if str(t["n"]).begins_with(kind):
			return t
	return {}


func _at(t: Dictionary) -> Array:
	return g.map.things.filter(func(q): return q["x"] == t["x"] and q["y"] == t["y"]).map(func(q): return Tools.thing_class(q))


func _by(t: Dictionary) -> void:
	await _put(Vector2(t["x"], t["y"]) / 16.0 + Vector2(1.3, -0.3))


func _trees() -> void:
	var t := _tree("wood_oak")
	var wood := func() -> int: return tools.bag_of(0).count("oak_wood")
	await _by(t)
	var had: int = wood.call()
	tools.hands[0].belt["axe"] = "basic"
	var n := 0
	while _at(t) == ["oak"] and n < 20:
		await _swing(1, Vector2.LEFT)
		n += 1
	await _frames(120)
	check("a shoddy axe fells an oak (%d swings) for five wood, and its stump is left %s" % [n, _at(t)], wood.call() == had + 5 and _at(t) == ["stump"] and n >= 4)
	await _swing(1, Vector2.LEFT)
	check("one more blow leaves the stump there", _at(t) == ["stump"])
	await _frames(60)
	# Left alone, it grows back, once nobody sees it.
	var key := LandMap.thing_key(t)
	g.map.age += Tools.tree_wait() + 5.0
	await _frames(130)
	check("a stump somebody is looking at stays a stump", _at(t) == ["stump"])
	await _put(g.map.spawn)
	await _frames(130)
	check("left alone, the oak stands again (%s)" % [_at(t)], _at(t) == ["oak"] and not g.map.regrow.has(key))
	# Felled again, and its stump dug out: for good.
	tools.hands[0].belt["axe"] = "iron"
	await _by(t)
	for k in 12:
		if _at(t) == ["oak"]:
			await _swing(1, Vector2.LEFT)
	check("felled again", _at(t) == ["stump"])
	for k in 6:
		if _at(t) == ["stump"]:
			await _swing(1, Vector2.LEFT)
	var tile := Vector2i(int(t["x"]) >> 4, int(t["y"]) >> 4)
	check("a few more blows take its stump out", _at(t).is_empty() and g.map.walkable(tile.x, tile.y))
	await _put(Vector2(tile) + Vector2(2.0, 0.5))
	p.input.move = Vector2.LEFT
	await _frames(60)
	p.input.move = Vector2.ZERO
	check("the spot is walked over", p.global_position.x < (tile.x - 0.5) * TILE)
	await _put(g.map.spawn)
	g.map.age += Tools.tree_wait() * 4.0
	await _frames(130)
	check("and nothing ever grows there again", _at(t).is_empty())


func _thin() -> void:
	var t := _tree("wood_sap")
	await _by(t)
	var had: int = tools.bag_of(0).count("oak_wood")
	await _swing(1, Vector2.LEFT)
	await _frames(60)
	check("a thin tree falls for one wood and leaves no stump (%s)" % [_at(t)], _at(t).is_empty() and tools.bag_of(0).count("oak_wood") == had + 1)


func _site(kind: String) -> Dictionary:
	return g.map.small.filter(func(q): return q["kind"] == kind)[0]


func _honey() -> void:
	var q := _site("honey")
	await _put(q["stands"]["at"] + Vector2(0, 1.1))
	p.hp = p.max_hp * 0.2
	check("the honey is offered %s" % [_prompts()], _prompts() == ["Take the honey"])
	await _uses()
	check("honey heals half (%.0f of %.0f)" % [p.hp, p.max_hp], absf(p.hp - p.max_hp * 0.7) < 1.0)
	check("the comb is empty, and offers nothing", q["stands"]["piece"] == "honey_tree_bare" and _prompts().is_empty())
	g.map.age += Finds.HONEY_BACK + 1.0
	await _frames(5)
	check("it does not fill while somebody looks", q.has("back"))
	await _put(g.map.spawn)
	check("out of sight it fills again", not q.has("back") and q["stands"]["piece"] == "honey_tree")


func _mushroom() -> void:
	var q := _site("ring")
	var was := Finds.MUSH_GOOD
	p.input.using_pad = true
	Finds.MUSH_GOOD = 1.0
	await _put(q["stands"]["at"] + Vector2(0, 0.8))
	p.hp = p.max_hp * 0.5
	check("the great mushroom is offered %s" % [_prompts()], _prompts() == ["Eat it"] and g.ui.prompts[0]["pad"])
	p.input.dash_pressed = true                     # (a controller's A)
	await physics_frame
	p.input.dash_pressed = false
	await _frames(120)
	check("a good one: quicker feet, and slow mending", is_equal_approx(p.burden, 1.0 + Finds.MUSH_PACE) and p.hp > p.max_hp * 0.5)
	finds.good[0] = 0.05
	await _frames(10)
	check("and it wears off", is_equal_approx(p.burden, 1.0) and finds.good[0] == 0.0)
	g.map.age += Finds.MUSH_BACK + 1.0
	await _put(g.map.spawn)
	check("another has grown", not q.has("back"))
	Finds.MUSH_GOOD = 0.0
	await _put(q["stands"]["at"] + Vector2(0, 0.8))
	p.hp = p.max_hp
	p.input.using_pad = false
	await _uses()
	await _frames(int(Finds.MUSH_ILL * 60.0) + 10)
	check("a bad one takes its share (%.0f of %.0f left)" % [p.hp, p.max_hp], absf(p.hp - p.max_hp * (1.0 - Finds.MUSH_POISON)) < 2.0)
	finds.ill[0] = Finds.MUSH_ILL
	p.hp = p.max_hp * 0.15
	await _frames(int(Finds.MUSH_ILL * 60.0) + 10)
	check("poison never kills (%.0f left)" % p.hp, p.hp >= p.max_hp * Finds.NEVER_KILLS - 0.5 and not p.is_down)
	finds.ill[0] = 0.0
	Finds.MUSH_GOOD = was
	p.hp = p.max_hp


func _held() -> int:
	var n := 0
	for s in tools.bag_of(0).slots:
		n += int(s[1]) if s is Array and s.size() > 1 else 0
	return n


## The great log's pieces that are on the screen: how solid each is drawn.
func _log_parts() -> Dictionary:
	var out := {}
	for c in g.land.chunks.values():
		for n in c["node"].get_children():
			if str(n.get_meta("piece", "")).begins_with("log_great"):
				out[n.get_meta("piece")] = snappedf(n.get_node("Body").modulate.a, 0.01)
	return out


func _taken_once() -> void:
	var q := _site("roost")
	await _put(q["stands"]["at"] + Vector2(0, 0.7))
	check("the owl's hoard is offered %s" % [_prompts()], _prompts() == ["Take"])
	var had := _held()
	await _uses()
	check("and carried off, once (%d things)" % (_held() - had), _held() > had and q.has("back") and _prompts().is_empty())
	var log_chest: Dictionary = g.map.spots.filter(func(s): return s["kind"] == "chest" and s["where"] == "log")[0]
	await _put(Vector2(log_chest["at"]) + Vector2(-0.8, 0.6))
	check("a chest lies in the great log %s" % [_prompts()], _prompts() == ["Open"])
	await _frames(30)
	var over := _log_parts()
	check("only its roof is gone over them: its far side and its near rim stay %s" % [over], over.get("log_great", 1.0) < 0.05 and over.get("log_great_far", 0.0) == 1.0 and over.get("log_great_rim", 0.0) == 1.0)
	await _put(Vector2(log_chest["at"]) + Vector2(0.0, 4.6))
	await _frames(40)
	check("and it is whole again from outside", _log_parts().get("log_great", 0.0) == 1.0)
	var known: Array = g.land._known.keys().filter(func(c): return not g.land.chunks.has(c))
	check("what grows ahead of them is worked out before it is stood (%d chunks), the same as when it is asked for" % known.size(), known.size() > 4 and known.slice(0, 6).all(func(c): return str(g.land._known[c]) == str(g.land.looks.things_in(c))))
	for s in g.map.spots.filter(func(c): return c["kind"] == "chest"):
		had = _held()
		var t: Vector2i = s["at"]
		var side: Array = [Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP].filter(func(d): return g.map.walkable(t.x + d.x, t.y + d.y))
		if side.is_empty():
			check("the chest at %s can be stood by" % t, false)
			continue
		await _put(Vector2(t + side[0]) + Vector2(0.5, 0.6))
		var said := _prompts()
		await _uses()
		if not s.has("open") or said != ["Open"] or _held() <= had:
			check("the chest at %s (%s) opens and gives something (%s, %d)" % [t, s["where"], said, _held() - had], false)
	check("every chest opens once", g.map.spots.all(func(s): return s["kind"] != "chest" or s.has("open")) and _prompts().is_empty())
