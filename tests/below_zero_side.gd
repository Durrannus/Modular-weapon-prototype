extends SceneTree
## One side of tests/below_zero.gd, run inside one of its two copies of the game (not a suite of its own).
const PlayerInput := preload("res://scripts/player_input.gd")
const Highlands := preload("res://scripts/highlands/highlands.gd")
const LandMap := preload("res://scripts/highlands/land_map.gd")
const LandView := preload("res://scripts/highlands/land_view.gd")
const Save := preload("res://scripts/save.gd")
const Sim := preload("res://scripts/sim.gd")
const PLANS := ["foe_groups", "station_spots", "uniques", "home_trees", "relaid", "map_lay"]
var arg := {}
var out := {}


func _init() -> void:
	for a in OS.get_cmdline_user_args():
		var c := a.find("=")
		arg[a.left(c)] = a.substr(c + 1)
	_go.call_deferred()


func _go() -> void:
	seed(5)
	Save.root = "user://below_zero_%d" % OS.get_process_id()
	var land := int(arg["seed"])
	var w := Save.fresh(Save.WORLDS)
	w["seed"] = land
	var g = await _open(w, Save.fresh(Save.CHARACTERS))
	out["map"] = _plain(g.map)
	out["plans"] = _plans(g)
	out["ways"] = _ways(g)
	out["painted"] = _painted(g.map)
	out["played"] = await _play(g)
	out["saved"] = _saved(g)
	out["opened"] = await _again(g)
	var f := FileAccess.open(arg["to"], FileAccess.WRITE)
	f.store_var(out)
	f.close()
	quit()


func _open(w: Dictionary, c: Dictionary):
	var g = Highlands.new()
	g.inputs = [PlayerInput.make("script")]
	g.with_foes = false
	g.with_events = false
	g.welcome = false
	g.world_seed = int(w["seed"])
	g.world_save = w
	g.characters = [c]
	root.add_child(g)
	for i in 3:
		await physics_frame
	return g


func _plans(g) -> Dictionary:
	var plans := {}
	for p in g.get_property_list():
		var n: String = p["name"]
		if n.ends_with("_plan") or n in PLANS:
			plans[n] = _plain(g.get(n))
	return plans


## A value as numbers and words alone (an object as its own variables), so that it can be written down.
func _plain(v, deep := 0):
	if deep > 14:
		return null
	if v is Dictionary:
		var d := {}
		for k in v:
			d[k if not k is Object else str(k)] = _plain(v[k], deep + 1)
		return d
	if v is Array:
		return Array(v).map(func(e): return _plain(e, deep + 1))
	if v is Object:
		if not v is RefCounted or v.get_script() == null or deep > 0 and v is LandMap:
			return null
		var own := {}
		for p in v.get_property_list():
			if p["usage"] & PROPERTY_USAGE_SCRIPT_VARIABLE:
				own[p["name"]] = _plain(v.get(p["name"]), deep + 1)
		return own
	return null if v is Callable or v is RID or v is Signal else v


func _ways(g) -> Dictionary:
	var nav = g.foes.nav
	var ways := {"blocked": _plain(nav.blocked), "covered": _plain(nav.covered)}
	for name_: String in g.map.sites:
		var to: Vector2 = g.map.sites[name_]["at"]
		ways[name_] = [_plain(nav.path(g.map.spawn * 32.0, to * 32.0)), nav.steps(g.map.spawn * 32.0, to * 32.0)]
	return ways


func _painted(m) -> Dictionary:
	var done := {}
	var a := Vector2i((Vector2(m.region.position) / 16.0).floor())
	var b := Vector2i((Vector2(m.region.end) / 16.0).floor())
	var home := Vector2i((m.spawn / 16.0).floor())
	var n := 0
	for cy in range(a.y, b.y + 1):
		for cx in range(a.x, b.x + 1):
			n += 1
			if n % 6 == 0 or maxi(absi(cx - home.x), absi(cy - home.y)) <= 1:
				var got: Array = LandView.paint_one(m.frozen(), cx, cy)
				done[Vector2i(cx, cy)] = _look(got)
	return done


## A picture and its light, each as a short number.
func _look(got: Array) -> Array:
	var looks: Array = [_sum((got[0] as Image).get_data())]
	for k in got[1]:
		var v = got[1][k]
		looks.append([k, _sum(v.get_data()) if v is Image else _plain(v)])
	return looks


func _sum(b: PackedByteArray) -> String:
	var h := HashingContext.new()
	h.start(HashingContext.HASH_MD5)
	h.update(b)
	return h.finish().hex_encode().left(12)


# --- Playing there -----------------------------------------------------------------------------------

## A little of everything whose code asks which tile it is on, by the same buttons and places in both.
func _play(g) -> Dictionary:
	var did := {}
	did["the land's own work"] = _work(g)
	did["built"] = _build(g)
	did["walked and dug by hand"] = await _by_hand(g)
	await _frames(20)
	g.players[0].global_position = (g.map.spawn.floor() + Vector2(3.5, 10.5)) * 32.0
	g.rig.snap()
	g.land.settle()
	await _frames(4)
	did["lit"] = _lit(g)
	did["painted again"] = _painted_near(g)
	did["drops"] = g.loot.drops.lying.map(func(d): return [d["item"], d["n"], d["at"]])
	did["seen"] = _seen_boxes(g)
	# (What two computers hold against each other: some of it is places put through a hash, which rightly differ here.)
	did["counted alike online"] = Array(_plain(g.net_state())).filter(func(v): return not v is int or absi(v) < 1 << 24)
	did["enemies"] = await _enemies(g)
	return did


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


## Rock dug, trees felled, hidden rooms opened, rock slid, plants gathered.
func _work(g) -> Array:
	var m = g.map
	var at := Vector2i(m.spawn.floor())
	var did: Array = []
	for r in range(6, 60):
		for k in range(-r, r + 1):
			for t: Vector2i in [at + Vector2i(k, -r), at + Vector2i(-r, k), at + Vector2i(r, k)]:
				if did.size() < 60 and (k * 7 + r) % 5 == 0 and m.is_rock(t.x, t.y) and not m.fixed(t.x, t.y) and m.dig(t.x, t.y) >= 0:
					g.land.changed(t)
					g.foes.nav.tile_changed(t)
					g.dug_at(t)
					did.append(t)
	for t in (m.things as Array).filter(func(o): return str(o["n"]).begins_with("pine_") and not str(o["n"]).contains("stump")).slice(0, 9):
		m.remove_thing(t)
		m.add_thing({"n": "pine_stump", "x": int(t["x"]), "y": int(t["y"]), "f": false})
		m.regrow_at(t, m.age + 50.0)
		g.land.things_changed(Vector2(t["x"], t["y"]))
		did.append([t["x"], t["y"]])
	for v in range(0, m.veils.size(), 4):
		if not v in m.opened:
			g.find_room(v)
	for i in 6:
		did.append(m.fill(at.x + i - 3, at.y + 9, LandMap.ROCK if i % 2 else LandMap.TIN))
	for pl in (m.plants as Array).slice(0, 12):
		m.pick(int(pl["x"]), int(pl["y"]), 40.0)
		did.append([pl["x"], pl["y"]])
	did.append(_plain(m.net_state() if m.has_method("net_state") else []))
	m.age += 60.0
	did.append(m.grow_back())
	did.append(g.tools.regrow_trees())
	return did


## A hut with a door, floor, torches in and out, a lantern, a chair and a chest; and one wall of it down again.
func _build(g) -> Array:
	var at := Vector2i(g.map.spawn.floor()) + Vector2i(5, 3)
	var did: Array = []
	for t in (g.map.things as Array).filter(func(o): return Rect2i(at, Vector2i(8, 7)).has_point(LandMap.tile_at(int(o["x"]), int(o["y"])))):
		g.map.remove_thing(t)
		g.land.things_changed(Vector2(t["x"], t["y"]))
		g.foes.nav.stood(t)
	var put := func(id: String, x: int, y: int, from := LandMap.NOWHERE): did.append([id, at + Vector2i(x, y), g.homes.put(id, at + Vector2i(x, y), from)])
	for y in 6:
		for x in 7:
			if x in [0, 6] or y in [0, 5]:
				if x != 3 or y != 5:
					put.call("wall_wood" if x < 3 else "wall_stone", x, y)
			else:
				put.call("floor_plank", x, y)
	put.call("door_wood", 3, 5)
	for side in [[2, 0, 2, 1], [0, 2, 1, 2], [6, 3, 5, 3], [1, 5, 1, 6]]:
		put.call("wall_torch", side[0], side[1], at + Vector2i(side[2], side[3]))
	for t: Vector2i in g.map.dug.keys().slice(0, 6).map(func(k): return LandMap.tile(int(k))):
		for d: Vector2i in [Vector2i.UP, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.DOWN]:
			did.append([t + d, g.homes.put("wall_torch", t + d, t)])
	put.call("tin_lantern", 2, 2)
	put.call("chair", 4, 2)
	put.call("bed", 1, 3)
	did.append(_plain(g.homes.room_at(at + Vector2i(3, 3))))
	g.loot._store_at(at + Vector2i(9, 2))
	g.loot.chests[-1]["slots"] = [["stone", 12], ["tin_ore", 7]]
	for i in 12:
		g.loot.drops.drop("stone", 3, (Vector2(at) + Vector2(1.3 * i - 9.0, -2.0 - i * 0.7)) * 32.0)
	did.append(g.homes.take_down(g.homes._built_on(at + Vector2i(6, 1), at + Vector2i(7, 1))))
	did.append(_plain(g.homes.data()))
	return did


## Walks and strikes with the pickaxe and the axe, by the buttons: where the player is every half second, and what came of it.
func _by_hand(g) -> Array:
	var p = g.players[0]
	var did: Array = []
	for n in 6:
		var to: Vector2 = Vector2(g.map.spawn.floor()) + [Vector2(-9.5, 4.5), Vector2(-20, 12), Vector2(12.5, -3.5), Vector2(25, 20), Vector2(-3, 30), Vector2(3, 9)][n]
		p.global_position = to * 32.0
		g.rig.snap()
		g.tools.hold_tool(0, "pickaxe" if n % 2 == 0 else "axe")
		p.input.move = Vector2.RIGHT.rotated(1.1 * n)
		p.input.stick_aim = p.input.move
		p.input.attack_held = true
		for k in 6:
			await _frames(30)
			did.append(p.global_position)
		p.input.move = Vector2.ZERO
		p.input.attack_held = false
		await _frames(40)
	did.append(g.map.dug.keys())
	did.append(_plain(g.tools.bag_of(0).slots))
	return did


## The light on whoever stands there, in and round the hut and the dug ways.
func _lit(g) -> Array:
	var at := Vector2(g.map.spawn.floor())
	var did: Array = [_plain(g.map.lamps)]
	for y in range(-14, 24):
		for x in range(-24, 26):
			did.append(g.land.light_at((at + Vector2(x, y) + Vector2(0.5, 0.5)) * 32.0))
	return did


func _painted_near(g) -> Dictionary:
	var home := Vector2i((g.map.spawn / 16.0).floor())
	var done := {}
	for cy in range(-2, 3):
		for cx in range(-2, 3):
			done[home + Vector2i(cx, cy)] = _look(LandView.paint_one(g.map.frozen(), home.x + cx, home.y + cy))
	return done


func _seen_boxes(g) -> Array:
	var box: Rect2i = g.charts._seen_box()
	var did: Array = [box]
	for y in range(box.position.y, box.end.y, 3):
		for x in range(box.position.x, box.end.x, 3):
			did.append(g.charts.seen(x, y))
	did.append(_plain(g.charts.pins()))
	return did


## A pack of goblins and one of hounds woken by somebody who walks off: where each of them is, for some seconds.
func _enemies(g) -> Array:
	var p = g.players[0]
	var did: Array = []
	g.foes.on = true
	Sim.seed_with(11)
	for what in ["goblins", "hounds", "creatures"]:
		var i := 0
		while i < g.foe_groups.size() and (str(g.foe_groups[i]["what"]) != what or str(g.foe_groups[i]["site"]) == "scrapyard"):
			i += 1
		if i == g.foe_groups.size():
			continue
		p.hp = p.max_hp
		p.global_position = (g.foe_groups[i]["home"] as Vector2) * 32.0 + Vector2(0, 40)
		g.rig.snap()
		for n in 16:
			p.input.move = Vector2.RIGHT.rotated(float(n / 4) * 2.1)
			for k in 20:
				g.land.settle()                # (looks throw dice too, and when a picture is done goes by the computer's own pace)
				seed(n * 100 + k)
				await physics_frame
			did.append([what, p.global_position, p.hp, g.foes.all().map(func(e): return e.global_position)])
	p.input.move = Vector2.ZERO
	g.foes.on = false
	return did


# --- Saved, and opened again ---------------------------------------------------------------------------

func _saved(g) -> Dictionary:
	g.save_now(true)
	var w: Dictionary = _plain(Save.read(Save.WORLDS, str(g.world_save["id"])))
	for k in ["made", "played", "seen"]:       # (the wall clock's; and what has been seen is packed: `opened` holds it)
		w.erase(k)
	return w


func _again(g) -> Dictionary:
	var w: Dictionary = Save.read(Save.WORLDS, str(g.world_save["id"]))
	var c: Dictionary = Save.read(Save.CHARACTERS, str(g.characters[0]["id"]))
	g.queue_free()
	await _frames(3)
	g = await _open(w, c)
	return {"map": _plain(g.map), "built": _plain(g.homes.data()), "seen": _seen_boxes(g), "chests": _plain(g.loot.stores_data()), "drops": _plain(g.loot.drops.data())}
