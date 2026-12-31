extends SceneTree
## Checks for Cairn Field (cairn_plan.gd, cairns.gd): where the grid, the carved stone, the loose stones and the vault
## are put on a land and that they shut no way, carrying a stone and setting it, right and wrong hollows, the vault
## opened, a stone left behind, two players, and what the save keeps.
##   godot --headless --path . --fixed-fps 60 -s tests/highlands_cairns.gd [-- only=plans|carry|open|two|saved]

const PlayerInput := preload("res://scripts/player_input.gd")
const Highlands := preload("res://scripts/highlands/highlands.gd")
const LandMap := preload("res://scripts/highlands/land_map.gd")
const LandLight := preload("res://scripts/highlands/land_light.gd")
const WorldGen := preload("res://scripts/highlands/world_gen.gd")
const WholeLand := preload("res://scripts/highlands/whole_land.gd")
const FoePlan := preload("res://scripts/highlands/foe_plan.gd")
const LootPlan := preload("res://scripts/highlands/loot_plan.gd")
const FolkPlan := preload("res://scripts/highlands/folk_plan.gd")
const QuarryPlan := preload("res://scripts/highlands/quarry_plan.gd")
const WatchpostPlan := preload("res://scripts/highlands/watchpost_plan.gd")
const DenPlan := preload("res://scripts/highlands/den_plan.gd")
const GorgePlan := preload("res://scripts/highlands/gorge_plan.gd")
const CairnPlan := preload("res://scripts/highlands/cairn_plan.gd")
const Cairns := preload("res://scripts/highlands/cairns.gd")
const Finds := preload("res://scripts/highlands/finds.gd")
const Save := preload("res://scripts/save.gd")

const SEEDS := [1, 2, 3, 52, 77, 4242, 424242]
const WORLD := 424242

var fails := 0
var checks := 0
var only := ""


func _init() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("only="):
			only = a.substr(5)
	Save.root = "user://scratch_cairn_checks"
	_run()


func _check(ok: bool, what: String) -> void:
	checks += 1
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok:
		fails += 1


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _game(seed_value: int, players := 1, foes := false, save := {}, night := 0.0, who := {}):
	LandLight.fixed = night
	LandLight.night = night
	var g = Highlands.new()
	var inputs: Array = []
	for i in players:
		inputs.append(PlayerInput.make("script"))
	g.inputs = inputs
	g.world_seed = seed_value
	g.world_save = save
	g.with_foes = foes
	if not who.is_empty():
		g.characters = [who]
	g.welcome = false
	g.with_events = false
	root.add_child(g)
	return g


func _end(g) -> void:
	root.remove_child(g)
	g.queue_free()
	await _frames(2)


func _stand(p, feet: Vector2) -> void:
	p.global_position = feet - Vector2(0, 14)
	p.velocity = Vector2.ZERO
	p.input.move = Vector2.ZERO


func _prompt(g, text: String) -> bool:
	for it in g.interactables:
		var words: String = str(it["words"].call(0)) if it.has("words") else str(it["text"])
		if words == text and bool(it["can"].call(0)) and (it["at"] as Vector2).distance_to(g.players[0].global_position + Vector2(0, 14)) < float(it["radius"]) + 14.0:
			return true
	return false


func _run() -> void:
	await _frames(2)
	if only in ["", "plans"]:
		_plans()
	if only in ["", "carry"]:
		await _carry()
	if only in ["", "open"]:
		await _open()
	if only in ["", "two"]:
		await _two()
	if only in ["", "saved"]:
		await _saved()
	LandLight.fixed = -1.0
	print("%s  Cairn Field: %d checks, %d failed" % ["PASS" if fails == 0 else "FAIL", checks, fails])
	quit(1 if fails > 0 else 0)


# --- Where it all lies --------------------------------------------------------------------------------------

## The open tiles that can be walked to from `from` inside `box`, with `shut` stood in the way.
func _reach(m: LandMap, from: Vector2i, shut: Array, box: Rect2i) -> Dictionary:
	var seen := {from: true}
	var todo: Array = [from]
	while not todo.is_empty():
		var t: Vector2i = todo.pop_back()
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var u: Vector2i = t + d
			if not seen.has(u) and box.has_point(u) and m.walkable(u.x, u.y) and not (u in shut):
				seen[u] = true
				todo.append(u)
	return seen


func _plans() -> void:
	var n := {"ok": 0, "same": 0, "pattern": 0, "ways": 0, "loose": 0, "sealed": 0, "veil": 0, "inside": 0, "chest": 0, "clear": 0, "apart": 0}
	var patterns := {}
	var words := ""
	for seed_value in SEEDS:
		var m: LandMap = WholeLand.make(seed_value)["map"]
		var groups := FoePlan.make(m)
		var chests := LootPlan.make(m, groups)
		var folk := FolkPlan.make(m, groups, chests)
		var before := m.kinds.duplicate()
		var plan := CairnPlan.make(m, chests, folk)
		n["same"] += 1 if str(plan) == str(CairnPlan.make(m, chests, folk)) and before == m.kinds else 0
		if not plan["ok"]:
			words += " %d has none" % seed_value
			continue
		n["ok"] += 1
		var pattern: Array = plan["pattern"]
		patterns[str(pattern)] = true
		n["pattern"] += 1 if pattern.size() == 9 and pattern.count("tall") == 2 and pattern.count("stack") == 3 and not CairnPlan._plain(pattern) else 0
		var grid: Vector2i = plan["grid"]
		var box := Rect2i(grid - Vector2i(40, 40), Vector2i(81, 81))
		var shut: Array = [plan["stone"], plan["stone"] + Vector2i(1, 0), plan["stone"] + Vector2i(-1, 0)]
		var was := _reach(m, grid, [], box)
		var now := _reach(m, grid, shut, box)
		n["ways"] += 1 if was.size() - now.size() == shut.filter(func(t): return was.has(t)).size() else 0
		var loose: Array = plan["loose"]
		var kinds := loose.map(func(l): return l["kind"])
		n["loose"] += 1 if loose.size() == 5 and kinds.count("tall") == 2 and loose.all(func(l): return now.has(l["tile"]) and Vector2(l["tile"] - grid).length() >= CairnPlan.LOOSE_NEAR) else 0
		var gplan := GorgePlan.make(m, chests, folk)
		QuarryPlan.stamp(m, QuarryPlan.make(m, chests, folk))
		GorgePlan.stamp(m, gplan)
		var veils := m.veils.size()
		CairnPlan.stamp(m, plan)
		# (asked once the stamp has cleared the land's own stones away from round a loose one)
		n["apart"] += 1 if loose.all(func(l): return not m.things.any(func(t): return CairnPlan.like_stone(str(t["n"])) and Vector2(l["tile"]).distance_to(Vector2(int(t["x"]) / 16, int(t["y"]) / 16)) < 2.0)) else 0
		var vault: Dictionary = plan["vault"]
		n["veil"] += 1 if int(vault["veil"]) == veils and m.veils.size() == veils + 1 else 0
		n["clear"] += 1 if not m.things.any(func(t): return CairnPlan._on_grid(grid, Vector2i(int(t["x"]) / 16, int(t["y"]) / 16))) else 0
		var room: Rect2i = vault["room"]
		var sealed := m.fixed(vault["wall"].x, vault["wall"].y)
		for y in range(room.position.y - 1, room.end.y + 1):
			for x in range(room.position.x - 1, room.end.x + 1):
				sealed = sealed and LandMap.rocky(m.kind(x, y)) and m.fixed(x, y)
		n["sealed"] += 1 if sealed else 0
		var own := CairnPlan.chests(m, plan)
		n["chest"] += 1 if own.size() == 1 and room.has_point(own[0]["tile"]) and int(own[0]["id"]) == 9202 and not chests.any(func(o): return int(o["id"]) == 9202) else 0
		m.unveil(int(vault["veil"]))
		var inside := _reach(m, grid, shut, box)
		n["inside"] += 1 if own.size() == 1 and [Vector2i(0, 1), Vector2i(1, 0), Vector2i(-1, 0)].any(func(d): return inside.has(own[0]["tile"] + d)) else 0
	var all := SEEDS.size()
	_check(n["ok"] == all, "every land's Cairn Field has its grid, its stones and its vault%s" % words)
	_check(n["same"] == all, "the plan is the same every time, and making it changes nothing on the land")
	_check(n["pattern"] == all and patterns.size() >= all - 1, "the pattern is two standing stones and three stacked ones, never a plain row, and differs from land to land")
	_check(n["apart"] == all, "no loose stone lies beside one of the field's own (%d of %d)" % [n["apart"], all])
	_check(n["ways"] == all, "the carved stone shuts no way (%d of %d)" % [n["ways"], all])
	_check(n["loose"] == all, "five loose stones lie round the field where they can be walked to (%d of %d)" % [n["loose"], all])
	_check(n["clear"] == all, "nothing stands on the grid, or right before it")
	_check(n["sealed"] == all, "the vault is rock all round, and nobody can dig into it")
	_check(n["veil"] == all, "its veil comes after all the others, so older worlds' found rooms keep their numbers")
	_check(n["inside"] == all and n["chest"] == all, "open, its one chest can be walked to (%d, %d of %d)" % [n["inside"], n["chest"], all])


# --- Carrying a stone ---------------------------------------------------------------------------------------

func _press(p) -> void:
	await physics_frame
	p.input.interact_pressed = true
	await physics_frame
	p.input.interact_pressed = false
	await physics_frame


func _carry() -> void:
	var g = _game(WORLD, 1, false)
	await _frames(8)
	var q = g.cairns
	var p = g.players[0]
	_check(q.ok() and q.stones.size() == 5 and not q.is_open(), "the stones lie round the grid")
	var b = g.homes
	var grid: Vector2i = g.cairn_plan["grid"]
	_check(b.why_not("wall_wood", grid) != "" and b._of_places(grid + Vector2i(2, 1)) and b._of_places(g.cairn_plan["vault"]["front"]) and b._of_places(g.cairn_plan["loose"][0]["tile"]) and not b._of_places(grid + Vector2i(0, 9)),
		"nothing is built on the grid, before the vault or where a stone lies")
	var s = q.stones[0]
	_stand(p, s.at + Vector2(0, 14))
	await _frames(5)
	_check(_prompt(g, "Pick up the stone"), "a stone can be picked up")
	await _press(p)
	await _frames(2)
	_check(s.who == 0 and p.hands_full and p.stowed and is_equal_approx(p.burden, Cairns.STONE_PACE), "carried, the hands are full and the walk is slower")
	_check(not _prompt(g, "Pick up the stone") and _prompt(g, "Put the stone down"), "a second cannot be taken, and this one can be put down")
	var other = q.stones[1]
	q.pick_up(other, 0)
	_check(other.who < 0, "one stone at a time")
	# A hollow it does not belong in, then one it does.
	var wrong := -1
	var right := -1
	for k in 9:
		if q.plan["pattern"][k] == s.kind and right < 0:
			right = k
		elif q.plan["pattern"][k] == "" and wrong < 0:
			wrong = k
	p.face_dir = Vector2.UP
	_stand(p, q.cell_at(wrong) + Vector2(0, 14))
	await _frames(4)
	_check(_prompt(g, "Set the stone in the hollow"), "by an empty hollow the same button sets it there")
	await _press(p)
	await _frames(40)
	_check(s.cell == wrong and s.who < 0 and q.glow[wrong] == 0.0 and not p.hands_full, "in the wrong hollow it stands and nothing lights")
	_check(_prompt(g, "Pick up the stone"), "and can be taken out again")
	await _press(p)
	p.face_dir = Vector2.UP
	_stand(p, q.cell_at(right) + Vector2(0, 14))
	await _frames(4)
	await _press(p)
	await _frames(40)
	_check(s.cell == right and q.glow[right] == 1.0, "in its right hollow the hollow and its mark light")
	q.pick_up(s, 0)
	await _frames(40)
	_check(q.glow[right] == 0.0, "taken out, the light goes")
	# A dodge lets it fall.
	_stand(p, s.home + Vector2(0, 40))
	await _frames(3)
	p.input.move = Vector2.LEFT
	p.input.dash_pressed = true
	await _frames(2)
	p.input.dash_pressed = false
	await _frames(4)
	p.input.move = Vector2.ZERO
	_check(s.who < 0 and s.cell < 0 and not p.hands_full, "a dodge lets the stone fall")
	await _frames(60)
	_check(is_equal_approx(p.burden, 1.0), "and the walk is as before")
	# Carried off and left: it comes home once nobody can see it.
	q.pick_up(s, 0)
	_stand(p, Vector2(g.map.spawn) * 32.0)
	await _frames(3)
	q.put_down(0)
	_check(s.at.distance_to(s.home) > 500.0, "a stone can be carried off")
	await _frames(int(60.0 * Cairns.HOME_AFTER) + 30)
	_check(s.at.distance_to(s.home) > 500.0, "while somebody is by it, it stays")
	_stand(p, q.middle)
	await _frames(int(60.0 * Cairns.HOME_AFTER) + 30)
	_check(s.at == s.home, "left out of sight it is back where it first lay")
	await _end(g)


## Has player i set every stone but `leave` where the carving has it.
func _set_all(g, q, leave := 0, players := 1) -> void:
	var todo: Array = range(9).filter(func(k): return q.plan["pattern"][k] != "" and not q.stones.any(func(s): return s.cell == k and s.kind == q.plan["pattern"][k]))
	while todo.size() > leave:
		var k: int = todo.pop_front()
		var i := todo.size() % players
		for s in q.stones:
			if s.cell < 0 and s.who < 0 and s.kind == q.plan["pattern"][k]:
				q.pick_up(s, i)
				break
		g.players[i].face_dir = Vector2.UP
		_stand(g.players[i], q.cell_at(k) + Vector2(0, 10))
		await _frames(2)
		q.put_down(i)
		await _frames(2)


# --- The vault -----------------------------------------------------------------------------------------------

func _open() -> void:
	var g = _game(WORLD, 1, false)
	await _frames(8)
	var q = g.cairns
	var p = g.players[0]
	var k := -1
	for i in g.loot.chests.size():
		if int(g.loot.chests[i]["plan"]["id"]) == CairnPlan.CHEST_ID:
			k = i
	_check(k > 0 and k >= g.loot.chests.filter(func(c): return not c["plan"].has("buried") and not (int(c["plan"]["id"]) in range(9400, 11000))).size() - 5 and g.loot.veiled(k), "its chest comes after the land's own, and is not seen")
	_stand(p, q.door_at() + Vector2(0, 20))
	await _frames(5)
	_check(_prompt(g, "Look at the stone"), "the vault's door can be looked at")
	_stand(p, q.middle + Vector2(0, -50))
	await _frames(5)
	_check(_prompt(g, "Look at the carved stone"), "and the carved stone")
	await _set_all(g, q, 1)
	await _frames(90)
	_check(not q.is_open() and q.glow.filter(func(v): return v == 1.0).size() == 4, "with four of the five right it stays shut")
	await _set_all(g, q)
	await _frames(90)
	_check(q.is_open() and not g.loot.veiled(k), "with the fifth the vault opens")
	_check(q.stones.all(func(s): return not bool(s.it["can"].call(0))), "and the stones stay where they are")
	_stand(p, q.door_at() + Vector2(0, 20))
	p.input.move = Vector2.UP
	await _frames(50)
	p.input.move = Vector2.ZERO
	_check((q.plan["vault"]["room"] as Rect2i).has_point(Vector2i(((p.global_position + Vector2(0, 14)) / 32.0).floor())), "it can be walked into")
	_stand(p, (Vector2(g.loot.chests[k]["plan"]["tile"]) + Vector2(0.5, 1.4)) * 32.0)
	await _frames(5)
	_check(_prompt(g, "Open the chest"), "its chest can be opened")
	await _end(g)


# --- Two players, and the save --------------------------------------------------------------------------------

func _two() -> void:
	var g = _game(WORLD, 2, false)
	await _frames(8)
	var q = g.cairns
	q.pick_up(q.stones[0], 0)
	q.pick_up(q.stones[1], 1)
	await _frames(3)
	_check(q.stones[0].who == 0 and q.stones[1].who == 1 and g.players[0].hands_full and g.players[1].hands_full, "two players carry a stone each")
	q.pick_up(q.stones[0], 1)
	_check(q.stones[0].who == 0, "nobody takes one out of the other's hands")
	q.put_down(0)
	q.put_down(1)
	for i in 2:
		_stand(g.players[i], q.middle + Vector2(-20 + 40 * i, 60))
	await _frames(30)
	await _set_all(g, q, 0, 2)
	await _frames(90)
	_check(q.is_open(), "and open the vault between them")
	await _end(g)


func _saved() -> void:
	var g = _game(WORLD, 1, false)
	await _frames(8)
	var q = g.cairns
	_check(q.world_data() == {"cairns": {"stones": []}}, "the save says nothing has been moved")
	await _set_all(g, q, 3)
	q.pick_up(q.stones.filter(func(s): return s.cell < 0)[0], 0)
	_stand(g.players[0], q.middle + Vector2(0, 110))
	await _frames(3)
	q.put_down(0)
	var cells: Array = q.stones.map(func(s): return [s.cell, s.at.round()])
	var part: Dictionary = JSON.parse_string(JSON.stringify(g._world_now()))
	await _set_all(g, q)
	await _frames(90)
	var world: Dictionary = JSON.parse_string(JSON.stringify(g._world_now()))
	await _end(g)
	g = _game(WORLD, 1, false, part)
	await _frames(8)
	_check(str(g.cairns.stones.map(func(s): return [s.cell, s.at.round()])) == str(cells) and not g.cairns.is_open(), "saved half way, every stone is where it was left")
	await _end(g)
	g = _game(WORLD, 1, false, world)
	await _frames(8)
	_check(g.cairns.is_open() and g.cairns.solved(), "opened, the vault is open and the stones stand when the world is opened again")
	await _end(g)
	world["cairns"] = {"stones": "none"}
	g = _game(WORLD, 1, false, world)
	await _frames(8)
	_check(g.cairns.is_open() and g.cairns.solved(), "even with its stones lost from the save")
	await _end(g)
	for odd in [null, 3, [], {"stones": [[9, 1, 1, 1], ["a", 2, 3, 4], [0, 10.0, 10.0, -1], [1, 0.0, 0.0, 44], 7]}]:
		var save := {"seed": WORLD}
		if odd != null:
			save["cairns"] = odd
		g = _game(WORLD, 1, false, save)
		await _frames(4)
		_check(g.cairns.ok() and g.cairns.stones.all(func(s): return s.at == s.home and s.cell < 0), "a save with %s for the stones opens with them where they first lay" % str(odd))
		await _end(g)
