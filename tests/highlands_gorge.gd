extends SceneTree
## Checks for Echo Gorge's bells (gorge_plan.gd, gorge.gd): where the great bell, the four small ones and the sealed
## alcove are put on a land, that they shut no way, the tune and the signs that light with it, a wrong bell and the
## hounds it wakes, the alcove opened with its chest and its find, the echo, two players, and what the save keeps.
##   godot --headless --path . --fixed-fps 60 -s tests/highlands_gorge.gd [-- only=plans|tune|wrong|open|two|saved]

const GrownFoot := preload("res://scripts/highlands/grown_foot.gd")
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
const Gorge := preload("res://scripts/highlands/gorge.gd")
const Settings := preload("res://scripts/settings.gd")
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
	Save.root = "user://scratch_gorge_checks"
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
	if only in ["", "tune"]:
		await _tune()
	if only in ["", "wrong"]:
		await _wrong()
	if only in ["", "open"]:
		await _open()
	if only in ["", "two"]:
		await _two()
	if only in ["", "saved"]:
		await _saved()
	LandLight.fixed = -1.0
	print("%s  Echo Gorge: %d checks, %d failed" % ["PASS" if fails == 0 else "FAIL", checks, fails])
	quit(1 if fails > 0 else 0)


# --- Where it all stands ------------------------------------------------------------------------------------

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
	var n := {"ok": 0, "same": 0, "tune": 0, "sizes": 0, "ways": 0, "bells": 0, "sealed": 0, "locked": 0, "inside": 0, "chest": 0, "veil": 0, "first": 0, "sleep": 0}
	var tunes := {}
	var words := ""
	for seed_value in SEEDS:
		var m: LandMap = WholeLand.make(seed_value)["map"]
		var groups := FoePlan.make(m)
		var chests := LootPlan.make(m, groups)
		var folk := FolkPlan.make(m, groups, chests)
		var before := m.kinds.duplicate()
		var plan := GorgePlan.make(m, chests, folk)
		n["same"] += 1 if str(plan) == str(GorgePlan.make(m, chests, folk)) and before == m.kinds else 0
		if not plan["ok"]:
			words += " %d has none" % seed_value
			continue
		n["ok"] += 1
		var tune: Array = plan["tune"]
		tunes[str(tune)] = true
		var sorted := tune.duplicate()
		sorted.sort()
		n["tune"] += 1 if sorted == [0, 1, 2, 3] and tune != [0, 1, 2, 3] and tune != [3, 2, 1, 0] else 0
		var sizes: Array = (plan["bells"] as Array).map(func(b): return int(b["size"]))
		sizes.sort()
		n["sizes"] += 1 if sizes == [0, 1, 2, 3] else 0
		# Everything could be walked to before; nothing is cut off by what now stands there.
		var c := Vector2i(plan["great"])
		var box := Rect2i(c - Vector2i(50, 50), Vector2i(101, 101))
		var shut: Array = [c, c + Vector2i(-1, 0), c + Vector2i(1, 0)]
		for b in plan["bells"]:
			shut.append(b["tile"])
		var from := Vector2i.ZERO
		for t: Vector2i in [Vector2i(0, 2), Vector2i(0, 1), Vector2i(0, -1)]:
			if m.walkable(c.x + t.x, c.y + t.y):
				from = c + t
				break
		var was := _reach(m, from, [], box)
		var now := _reach(m, from, shut, box)
		n["ways"] += 1 if was.size() - now.size() == shut.filter(func(t): return was.has(t)).size() else 0
		n["bells"] += 1 if (plan["bells"] as Array).all(func(b): return now.has(b["tile"] + Vector2i(0, 1)) or now.has(b["tile"] + Vector2i(-int(b["side"]), 0))) else 0
		n["sleep"] += 1 if now.has(plan["sleepers"]) else 0
		var alcove: Dictionary = plan["alcove"]
		var room: Rect2i = alcove["room"]
		var qplan := QuarryPlan.make(m, chests, folk)
		var wplan := WatchpostPlan.make(m, chests, folk)
		var dplan := DenPlan.make(m, chests)
		QuarryPlan.stamp(m, qplan)
		WatchpostPlan.stamp(m, wplan)
		DenPlan.stamp(m, dplan)
		var veils := m.veils.size()
		GorgePlan.stamp(m, plan)
		n["veil"] += 1 if int(alcove["veil"]) == veils and m.veils.size() == veils + 1 else 0
		var rock := true
		var held := true
		for y in range(room.position.y - 1, room.end.y + 1):
			for x in range(room.position.x - 1, room.end.x + 1):
				rock = rock and LandMap.rocky(m.kind(x, y))
				held = held and m.fixed(x, y)
		n["sealed"] += 1 if rock else 0
		n["locked"] += 1 if held and m.fixed(alcove["wall"].x, alcove["wall"].y) else 0
		var own := GorgePlan.chests(m, plan)
		n["chest"] += 1 if own.size() == 1 and room.has_point(own[0]["tile"]) and not chests.any(func(o): return int(o["id"]) == int(own[0]["id"])) else 0
		m.unveil(int(alcove["veil"]))
		var inside := _reach(m, alcove["front"], shut, box)
		n["inside"] += 1 if now.has(alcove["front"]) and own.size() == 1 and inside.has(alcove["slab"]) and [Vector2i(0, 1), Vector2i(1, 0), Vector2i(-1, 0)].any(func(d): return inside.has(own[0]["tile"] + d)) else 0
	var all := SEEDS.size()
	_check(n["ok"] == all, "every land's gorge has its bells and its alcove%s" % words)
	_check(n["same"] == all, "the plan is the same every time, and making it changes nothing on the land")
	_check(n["tune"] == all and tunes.size() >= 3, "the tune is all four bells once each, never plainly up or down, and differs from land to land (%s)" % str(tunes.keys()))
	_check(n["sizes"] == all, "the four bells are four sizes")
	_check(n["ways"] == all, "neither the great bell nor the small ones shut any way (%d of %d)" % [n["ways"], all])
	_check(n["bells"] == all, "every bell can be walked up to (%d of %d)" % [n["bells"], all])
	_check(n["sleep"] == all, "the hounds lie on open ground")
	_check(n["sealed"] == all and n["locked"] == all, "the alcove is rock all round, and nobody can dig into it (%d, %d of %d)" % [n["sealed"], n["locked"], all])
	_check(n["veil"] == all, "its veil comes after all the others, so older worlds' found rooms keep their numbers")
	_check(n["inside"] == all, "open, its chest and its slab can be walked to (%d of %d)" % [n["inside"], all])
	_check(n["chest"] == all, "one chest stands in it, with a number of its own")


# --- The great bell, its tune and the echo --------------------------------------------------------------------

func _by(q, k: int) -> Vector2:
	var b = q.bells[k]
	return b.foot + Vector2(-20.0 * float(b.side), 16)


## The grass over whatever stands on the land takes the ground's own light: none by day, all of it by night (30 December).
func _feet_by_night(g) -> void:
	var was := LandLight.fixed
	var want := []
	for night: float in [0.0, 1.0]:
		LandLight.fixed = night
		_stand(g.players[0], _great_foot(g) + Vector2(40, 20))
		await _frames(30)
		var ground: Color = g.land.light_at(_great_foot(g))
		var foot: Sprite2D = g.gorge.great.node.get_node_or_null("Feet")
		var same: bool = foot != null and foot.material == GrownFoot.material() and foot.self_modulate.is_equal_approx(Color(ground.r, ground.g, ground.b))
		want.append(same and (ground.is_equal_approx(Color.WHITE) if night == 0.0 else ground.g < 0.6))
	var marked := 0
	var loose := 0
	for n in g.world.get_children():
		if n is CanvasItem and n.has_node("Feet"):
			marked += 1
			loose += int((n.get_node("Feet") as Sprite2D).material != GrownFoot.material() or not (n.has_meta(GrownFoot.MARK) or n.has_meta("land")))
	LandLight.fixed = was
	await _frames(8)
	_check(want == [true, true] and marked > 20 and loose == 0, "the grass at a foot has the ground's own light, by day and by night, and so has every other thing's (%s; %d of them, %d without)" % [want, marked, loose])


func _great_foot(g) -> Vector2:
	return g.gorge.great.foot


func _tune() -> void:
	var g = _game(WORLD, 1, false)
	await _frames(8)
	var q = g.gorge
	var p = g.players[0]
	_check(q.ok() and q.bells.size() == 4 and not q.is_open() and not q.heard, "the bells hang in the gorge, and nobody has heard them")
	_check(Gorge.voice().get_length() > 2.0, "the bells have a voice")
	_stand(p, Vector2(g.map.spawn) * 32.0)
	await _frames(100)
	var bus := AudioServer.get_bus_index(Settings.bus("Sounds"))
	_check(q.echo == 0.0, "outside the gorge nothing echoes")
	_stand(p, q.great.foot + Vector2(0, 34))
	await _frames(120)
	_check(g.loot.said == Gorge.SAYS["first"], "whoever first comes to the great bell is told of the signs in the rock")
	_check(q.echo == 1.0 and range(AudioServer.get_bus_effect_count(bus)).any(func(e): return AudioServer.get_bus_effect(bus, e) is AudioEffectDelay and AudioServer.get_bus_effect(bus, e).tap1_active), "in the gorge every sound comes back")
	_check(_prompt(g, "Listen to the great bell"), "it can be listened to")
	p.input.interact_pressed = true
	await _frames(2)
	p.input.interact_pressed = false
	_check(q.tune_t >= 0.0 and q.heard, "the interact button has it play")
	var order: Array = []
	for i in 60 * 6:
		for k in 4:
			if q.bells[k].lit > 0.95 and (order.is_empty() or order.back() != k):
				order.append(k)
		if q.tune_t < 0.0:
			break
		await _frames(1)
	_check(order == q.plan["tune"], "each note lights its sign and stirs its bell, in the tune's order (%s, %s)" % [str(order), str(q.plan["tune"])])
	_check(q.tune_t < 0.0 and g.loot.said == Gorge.SAYS["tune"] and q.rung.is_empty(), "then it is over, and nobody has rung anything yet")
	await _frames(60)
	_check(_prompt(g, "Listen to the great bell"), "and it can be asked again")
	_check(q.play_tune(0) and not q.play_tune(0), "but not twice at once")
	_stand(p, Vector2(g.map.spawn) * 32.0)
	await _frames(150)
	_check(q.echo == 0.0, "the echo stays behind in the gorge")
	await _feet_by_night(g)
	await _end(g)
	_check(not range(AudioServer.get_bus_effect_count(bus)).any(func(e): return AudioServer.get_bus_effect(bus, e) is AudioEffectDelay), "and is off the sounds once the land is shut")


# --- A wrong bell -------------------------------------------------------------------------------------------

func _wrong() -> void:
	var g = _game(WORLD, 1, true)
	await _frames(8)
	var q = g.gorge
	var p = g.players[0]
	p.unhurt = true
	var tune: Array = q.plan["tune"]
	var ids: Array = g.foes.plan.filter(func(o): return str(o["what"]) != "mites" and str(o.get("site", "")) != "hide_goat").map(func(o): return int(o["id"]))     # (the Ore Mites come after them, and the penned goats last of all)
	_check(ids.count(q.group) == 1 and str(g.foes.plan[ids.find(q.group)]["site"]) == "gorge_hounds" and ids.find(q.group) >= ids.size() - 2, "the hounds are a group of their own, after the land's")
	_stand(p, _by(q, tune[0]))
	await _frames(60)
	var pack = g.foes.packs.get(q.group)
	_check(pack != null and pack.living().size() == 3 and pack.living().all(func(e): return str(e.life) == "sleep"), "three hounds lie asleep in the gorge")
	# Right up to them, by day: they sleep on.
	_stand(p, pack.members[0].global_position + Vector2(40, 14))
	await _frames(240)
	_check(not pack.alert and pack.living().all(func(e): return str(e.life) == "sleep"), "they sleep on with somebody beside them")
	_stand(p, _by(q, tune[0]))
	await _frames(10)
	_check(_prompt(g, "Ring the bell"), "a bell can be rung")
	q.ring(tune[0])
	_check(q.rung == [tune[0]] and q.bells[tune[0]].held, "the tune's first bell stays lit")
	await _frames(80)
	q.ring(tune[0])
	_check(q.rung == [tune[0]] and not pack.alert, "rung again it only rings")
	q.ring(tune[1])
	_check(q.rung.size() == 2 and not pack.alert, "the second follows")
	q.ring(tune[3])
	_check(q.rung.is_empty() and q.bells.all(func(b): return not b.held) and g.loot.said == Gorge.SAYS["wrong"], "a wrong bell puts them all out")
	await _frames(30)
	_check(pack.alert and pack.living().all(func(e): return str(e.life) != "sleep"), "and the hounds are up and after you")
	var near := INF
	var far0: float = pack.living()[0].global_position.distance_to(p.global_position)
	for i in 300:
		await _frames(1)
		for e in pack.living():
			near = minf(near, e.global_position.distance_to(p.global_position))
	_check(near < 90.0 or near < far0 * 0.5, "they come (%.0f from %.0f away)" % [near, far0])
	# All beaten: the next wrong bell brings others, from out of sight, and not again at once.
	for e in pack.living():
		e.take_hit(9999.0, Vector2.RIGHT, 0.0, false, Color.WHITE)
	await _frames(60)
	_check(pack.living().is_empty(), "they can be beaten")
	pack = g.foes.packs.get(q.group)
	_stand(p, _by(q, tune[0]))
	q._come = 0.0
	q.ring(tune[1])
	pack = g.foes.packs.get(q.group)
	var up: Array = pack.living()
	_check(up.size() >= 2 and up.all(func(e): return absf(e.global_position.x - p.global_position.x) > 600.0 or absf(e.global_position.y - p.global_position.y) > 340.0), "a wrong bell with none left brings others, from out of sight (%d)" % up.size())
	near = INF
	for i in 900:
		await _frames(1)
		for e in pack.living():
			near = minf(near, e.global_position.distance_to(p.global_position))
		if near < 100.0:
			break
	_check(near < 100.0, "and they find their way to you (%.0f)" % near)
	for e in pack.living():
		e.take_hit(9999.0, Vector2.RIGHT, 0.0, false, Color.WHITE)
	await _frames(60)
	q.ring(tune[1])
	_check(pack.living().is_empty() and g.loot.said == Gorge.SAYS["wrong_quiet"], "but not at every wrong bell")
	await _end(g)


# --- The alcove opens ---------------------------------------------------------------------------------------

func _open() -> void:
	var g = _game(WORLD, 1, false)
	await _frames(8)
	var q = g.gorge
	var p = g.players[0]
	var tune: Array = q.plan["tune"]
	var k := -1
	for i in g.loot.chests.size():
		if int(g.loot.chests[i]["plan"]["id"]) == GorgePlan.CHEST_ID:
			k = i
	_check(k > 0 and k >= g.loot.chests.filter(func(c): return not c["plan"].has("buried") and not (int(c["plan"]["id"]) in range(9400, 11000))).size() - 6 and g.loot.veiled(k), "its chest comes after the land's own, and is not seen")
	_stand(p, q.door_at() + Vector2(0, 20))
	await _frames(5)
	_check(_prompt(g, "Look at the stone"), "the stone in the gorge's wall can be looked at")
	for i in 4:
		_stand(p, _by(q, tune[i]))
		await _frames(4)
		_check(_prompt(g, "Ring the bell"), "bell %d can be reached" % (i + 1))
		p.input.interact_pressed = true
		await _frames(2)
		p.input.interact_pressed = false
		_check(q.rung.size() == i + 1, "and rung with the interact button")
		await _frames(20)
	_check(q.open_t >= 0.0 and not q.is_open(), "the last one rung, they all answer")
	var was: int = g.map.opened.size()
	await _frames(150)
	_check(q.is_open() and g.map.opened.size() == was + 1 and not g.loot.veiled(k), "and the alcove opens")
	await _frames(120)
	_check(q.bells.all(func(b): return not b.held) and q.rung.is_empty(), "the signs go out again")
	_stand(p, _by(q, tune[2]))
	await _frames(4)
	_check(q.ring(tune[2]) and q.rung.is_empty() and q.is_open(), "the bells still ring, and nothing comes of it")
	_stand(p, q.great.foot + Vector2(0, 34))
	await _frames(70)
	_check(_prompt(g, "Ring the great bell") and q.play_tune(0) and q.tune_t < 0.0, "the great bell only rings now")
	# In at the door.
	_stand(p, q.door_at() + Vector2(0, 20))
	p.input.move = Vector2.UP
	await _frames(50)
	p.input.move = Vector2.ZERO
	_check((q.plan["alcove"]["room"] as Rect2i).grow(0).has_point(Vector2i(((p.global_position + Vector2(0, 14)) / 32.0).floor())), "it can be walked into")
	var c: Dictionary = g.loot.chests[k]
	_stand(p, (Vector2(c["plan"]["tile"]) + Vector2(0.5, 1.4)) * 32.0)
	await _frames(5)
	_check(_prompt(g, "Open the chest"), "its chest can be opened")
	await _end(g)


# --- Two players, and the save --------------------------------------------------------------------------------

func _two() -> void:
	var g = _game(WORLD, 2, false)
	await _frames(8)
	var q = g.gorge
	var tune: Array = q.plan["tune"]
	for i in 4:
		_stand(g.players[i % 2], _by(q, tune[i]))
		await _frames(3)
		q.ring(tune[i], i % 2)
	await _frames(150)
	_check(q.is_open(), "two players can ring the bells between them")
	await _end(g)


func _saved() -> void:
	var g = _game(WORLD, 1, false)
	await _frames(8)
	var q = g.gorge
	var tune: Array = q.plan["tune"]
	_check(q.world_data() == {"gorge": {"heard": false}}, "the save says nothing has happened")
	q.play_tune(0)
	q.ring(tune[0])
	var part: Dictionary = g._world_now().duplicate(true)
	for i in range(1, 4):
		q.ring(tune[i])
	await _frames(150)
	var world: Dictionary = g._world_now().duplicate(true)
	await _end(g)
	g = _game(WORLD, 1, false, part)
	await _frames(8)
	_check(g.gorge.heard and g.gorge.rung.is_empty() and not g.gorge.is_open(), "saved half way, the great bell is remembered and the gorge starts from silence")
	await _end(g)
	g = _game(WORLD, 1, false, JSON.parse_string(JSON.stringify(world)))
	await _frames(8)
	var wall: Vector2i = g.gorge.plan["alcove"]["wall"]
	_check(g.gorge.is_open() and g.map.walkable(wall.x, wall.y), "opened, the alcove is open when the world is opened again")
	await _end(g)
	# An older world's save (no gorge in it), and damaged ones.
	for odd in [null, 3, "x", [], {"heard": "yes"}]:
		var save := {"seed": WORLD}
		if odd != null:
			save["gorge"] = odd
		g = _game(WORLD, 1, false, save)
		await _frames(4)
		_check(g.gorge.ok() and not g.gorge.heard and not g.gorge.is_open(), "a save with %s for the gorge opens with the bells unheard" % str(odd))
		await _end(g)
