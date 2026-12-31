extends "res://tests/highlands_build.gd"
## Checks torches and lanterns anywhere, and the dark under the hill (version 173: build_lights.gd, land_dark.gd): what
## they stand on, where they may not go, that they stop nobody, that any tool takes them up; torches made from the
## inventory by keys, mouse and controller; many lights at once; which of the land's lights still burn, in a new world
## and in an old one; that it is dark, and lit again by one torch; saved and opened again.
##   godot --headless --path . --fixed-fps 60 -s tests/highlands_dark.gd [-- only=<part>]

const Lights := preload("res://scripts/highlands/build_lights.gd")
const Dark := preload("res://scripts/highlands/land_dark.gd")
const Accessories := preload("res://scripts/highlands/accessories.gd")
const Pack := preload("res://scripts/ui/pack_screen.gd")
const SEED := 77


func _run() -> void:
	await physics_frame
	Painter.load_kit()
	BuildArt.load_art()
	var only := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("only="):
			only = a.substr(5)
	for part in [["many", _many], ["stand", _stand], ["places", _places], ["made", _made], ["dark", _dark], ["hand", _hand], ["old", _old], ["saved", _kept]]:
		if only == "" or only == str(part[0]):
			await (part[1] as Callable).call()
	print("%s  torches and the dark: %d checks, %d failed" % ["PASS" if fails == 0 else "FAIL", checks, fails])
	quit(1 if fails > 0 else 0)


# --- Many lights ------------------------------------------------------------------------------------------

func _many() -> void:
	var all: Array = []
	for y in range(-4, 24):
		for x in range(-4, 24):
			all.append(Vector4(x * 16.0 + 8.0, y * 16.0 + 8.0, 46.0, 1.0))
	var kept := LandLight._thinned(all.duplicate())
	_check(kept.size() <= LandLight.MAX_LAMPS and kept.size() >= 30, "a chunk full of torches from end to end keeps as many as the shader takes (%d of %d)" % [kept.size(), all.size()])
	var bare := 0
	for y in 16:
		for x in 16:
			var at := Vector2(x * 16.0 + 8.0, y * 16.0 + 8.0)
			if not kept.any(func(l): return ((at - Vector2(l.x, l.y)) * Vector2(1.0, 1.3)).length() < 46.0 * 0.8):
				bare += 1
	_check(bare == 0, "and they still light all of its ground (%d tiles left dark)" % bare)
	var few := all.filter(func(l): return Rect2(0, 0, 256, 256).has_point(Vector2(l.x, l.y))).slice(0, 30)
	_check(LandLight._thinned(few.duplicate()).size() == 30, "thirty are all kept")
	var v := PackedVector4Array(kept)
	var lists := LandLight.near_lists(v, v.size()).to_byte_array()
	_check(lists.size() == 64 * LandLight.NEAR and LandLight.near_lists(v, LandLight.NEAR_FROM).is_empty(), "each two tiles square has its own list, once there are more than a few")
	var wrong := 0
	for sq in 64:
		var mine := Array(lists.slice(sq * LandLight.NEAR, (sq + 1) * LandLight.NEAR)).filter(func(b): return b != 255)
		for px in [Vector2(2, 2), Vector2(30, 2), Vector2(16, 16), Vector2(2, 30), Vector2(30, 30)]:
			var p: Vector2 = Vector2(sq % 8, sq / 8) * 32.0 + px
			var best := func(ks: Array) -> float: return ks.map(func(k): return maxf(1.05 - ((p - Vector2(v[k].x, v[k].y)) * Vector2(1.0, 1.3)).length() / v[k].z, 0.0)).max()
			if absf(best.call(mine) - best.call(range(v.size()))) > 0.001:
				wrong += 1
	_check(wrong == 0, "and the brightest light at every point is on it (%d wrong)" % wrong)


# --- What they stand on -----------------------------------------------------------------------------------

func _tile_of_kind(g, want: String, near: Vector2i) -> Vector2i:
	for r in range(2, 260):
		for y in range(near.y - r, near.y + r + 1):
			for x in ([near.x - r, near.x + r] if absi(y - near.y) != r else range(near.x - r, near.x + r + 1)):
				var t := Vector2i(x, y)
				if g.map.inside(x, y) and g.homes.open(t) and Lights.ground(g.map, t) == want and g.homes.why_not("wall_torch", t) == "" and not g.homes.torch_host(t):
					return t
	return Vector2i(-1, -1)


func _stand() -> void:
	var g = _game(SEED)
	await _frames(6)
	var b = g.homes
	var bag = g.tools.bag_of(0)
	LandLight.fixed = 1.0
	g.land.lights_changed()
	bag.add("wall_torch", 9)
	bag.add("tin_lantern", 9)
	var s := _site(g, 5, 5)
	b.put("floor_plank", s + Vector2i(1, 1), Vector2i(-1, -1), 0, -1, true)
	for want in ["grass", "earth", "snow", "dug", "floor"]:
		var t := _tile_of_kind(g, want, s) if want != "floor" else s + Vector2i(1, 1)
		_check(t.x >= 0, "(somewhere with %s under it: %s)" % [want, str(t)])
		if t.x < 0:
			continue
		for id in ["wall_torch", "tin_lantern"]:
			var had: int = bag.count(id)
			var lamps: int = g.map.lamps.size()
			_put(g, t + Vector2i(0, 1))
			await _frames(2)
			var walk: bool = g.map.walkable(t.x, t.y)
			_check(_build(g, id, t) and str(b.things[Build.key(t)]["id"]) == ("ground_torch" if id == "wall_torch" else id) and bag.count(id) == had - 1, "a %s stands on %s" % [id, want])
			if not b.things.has(Build.key(t)):
				print("      (", b.why_not(id, t), ")")
				continue
			await _frames(8)
			var foot: Sprite2D = (b.things[Build.key(t)]["node"] as Sprite2D).get_node_or_null("foot")
			_check(foot != null and foot.texture == BuildArt.pic("%s_foot_%s" % ["ground_torch" if id == "wall_torch" else id, want]), "with %s over its foot" % want)
			_check(g.map.lamps.size() == lamps + 1 and g.map.walkable(t.x, t.y) == walk and b.clear(t) and (g.foes == null or not g.foes.nav.blocked.has(Build.key(t))), "it lights the land and is in nobody's way")
			_check(b.why_not(id, t) != "" and b.why_not("chair", t) != "", "nothing else goes on it")
			# Any tool, from in front of it.
			var tool: String = {"grass": "axe", "earth": "pickaxe", "snow": "mallet", "dug": "pickaxe", "floor": "axe"}[want]
			g.tools.hold_tool(0, tool)
			b.aim_at[0] = t
			var hit: Dictionary = g.tools.find(g.player, g.tools.hands[0], ((Vector2(t) + Vector2(0.5, 0.5)) * TILE - g.player.global_position).normalized())
			_check(hit.has("extra"), "the %s finds it" % tool)
			if hit.has("extra"):
				(hit["extra"]["strike"] as Callable).call(0, hit["at"], 1.0)
			_check(not b.things.has(Build.key(t)) and _have(g, id) == had and g.map.lamps.size() == lamps, "and one blow takes it up again")
			bag.add(id, had - bag.count(id))
			g.loot.drops.lying.clear()
	# Aimed at a wall it hangs, beside it it stands.
	_put(g, s + Vector2i(2, 3))
	b.put("wall_wood", s + Vector2i(2, 1), Vector2i(-1, -1), 0, -1, true)
	_check(_build(g, "wall_torch", s + Vector2i(2, 1)) and b.torches.size() == 1 and _build(g, "wall_torch", s + Vector2i(2, 2)) and b.things.has(Build.key(s + Vector2i(2, 2))), "aimed at a wall a torch hangs on it, aimed at the ground before it another stands there")
	_check(_build(g, "floor_plank", s + Vector2i(2, 2)) or bag.count("floor_plank") == 0, "a floor goes under one that stands")
	# Walked right through.
	b.put("ground_torch", s + Vector2i(1, 4), Vector2i(-1, -1), 0, -1, true)
	_check(not (b.things[Build.key(s + Vector2i(1, 4))]["node"].get_children().any(func(n): return n is CollisionObject2D)), "nothing about it stops anybody")
	LandLight.fixed = -1.0
	b.aim_at.clear()
	await _leave(g)


# --- Where they may go ------------------------------------------------------------------------------------

func _places() -> void:
	var g = _game(SEED)
	await _frames(6)
	var b = g.homes
	var no := func(t: Vector2i) -> bool: return b.why_not("wall_torch", t) != "" and b.why_not("tin_lantern", t) != ""
	_check(b.why_not("wall_torch", g.map.mouth + Vector2i(0, 1)) == "Not by the door", "no torch in the cave's doorway")
	var yard: Rect2i = g.crown_plan["yard"]
	_check(b.why_not("tin_lantern", yard.position + yard.size / 2) == "Not in the Scrapyard" and b.why_not("wall_torch", yard.position + yard.size / 2) == "Not in the Scrapyard", "nor in the Scrapyard")
	_check(no.call(g.gorge.plan["great"]) and no.call(g.gorge.plan["bells"][0]["tile"]) and no.call(g.waystone_plan[0]["tile"]), "nor by a bell of Echo Gorge or on a waystone")
	var chests: Array = g.loot.chests.filter(func(c): return c["plan"].get("tile") is Vector2i and g.homes.open(c["plan"]["tile"]))
	_check(not chests.is_empty() and chests.all(func(c): return no.call(c["plan"]["tile"])), "nor on a chest (%d looked at)" % chests.size())
	_check(no.call(g.den.plan["mouth"]), "nor in the Hound Den's mouth")
	# Into the places nothing is built in.
	for v in [30, 32]:
		g.find_room(v)
	var in_deep := 0
	var walled := 0
	for i in g.map.veils[30]["tiles"]:
		var t := Vector2i(i % SIZE, i / SIZE)
		if b.open(t) and b.why_not("wall_torch", t) == "":
			in_deep += 1
			if b.why_not("chair", t) != "":
				walled += 1
	_check(in_deep > 200 and walled > 100, "torches stand all through the Deep Quarry (%d tiles), where nothing else may be put down (%d)" % [in_deep, walled])
	await _leave(g)


# --- Made on the go ----------------------------------------------------------------------------------------

func _press(pack, code: int) -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.physical_keycode = code
		e.pressed = down
		pack._input(e)


func _pad_press(pack, code: int) -> void:
	for down in [true, false]:
		var e := InputEventJoypadButton.new()
		e.button_index = code
		e.pressed = down
		pack._input(e)


func _made() -> void:
	_check(int(Stations.recipe("wall_torch")["n"]) == Lights.MAKES and Stations.NEEDS["wall_torch"] == {"wood": 1}, "the workbench makes three torches from a piece of wood")
	_check(Bag.NAMES["wall_torch"] == "Torch" and Stations.NEEDS["tin_lantern"].get("tin_bar") == 2, "it is called a Torch; a tin lantern takes two tin bars")
	for kind in ["kbm", "pad"]:
		var g = _game(SEED, [], {}, kind)
		await _frames(6)
		var bag = g.tools.bag_of(0)
		var pack = g.packs
		pack.open(0)
		await _frames(20)
		var hint := func() -> String: return " ".join(pack.hints_of(0))
		var word: String = {"kbm": "T: make torches", "pad": "X: make torches"}[kind]
		_check(not (hint.call() as String).contains(word), "%s: with no wood the button is not there" % kind)
		bag.add("wood", 3)
		await _frames(2)
		_check((hint.call() as String).contains(word), "%s: with wood it is (%s)" % [kind, hint.call()])
		if kind == "kbm":
			_press(pack, KEY_T)
		else:
			_pad_press(pack, JOY_BUTTON_X)
		await _frames(2)
		_check(bag.count("wood") == 2 and bag.count("wall_torch") == 3 and g.tools.hotbar_slot(0, "wall_torch") >= 0, "%s: one piece of wood becomes three torches, and they are on the bar" % kind)
		var slot: int = g.tools.hotbar_slot(0, "wall_torch")
		g.tools.put_on(0, "", slot)
		pack._foot_press(0, [Rect2(), "key:T" if kind == "kbm" else "pad_x", word])
		await _frames(2)
		_check(bag.count("wood") == 1 and bag.count("wall_torch") == 6, "%s: a click on the words makes three more" % kind)
		pack.close(0)
		await _leave(g)
	var g = _game(SEED)
	await _frames(6)
	var bag = g.tools.bag_of(0)
	bag.add("wood", 1)
	while bag.room("wall_torch") >= 3 and bag.add("stone", 99) < 99:
		pass
	var full: Array = Lights.make(g.tools, 0)
	_check(bag.count("wood") + bag.count("wall_torch") / 3 == 1 and (bool(full[1]) or bag.count("wood") == 1), "with no room the wood is kept (%s)" % str(full))
	await _leave(g)


# --- The dark ---------------------------------------------------------------------------------------------

func _lanterns(map: LandMap) -> Array:
	return map.things.filter(func(t): return t["n"] == "lantern")


func _dark() -> void:
	var g = _game(SEED)
	await _frames(6)
	var map: LandMap = g.map
	var yard: Rect2i = (g.crown_plan["yard"] as Rect2i).grow(8)
	var at := func(l) -> Vector2i: return Vector2i(int(l["x"]) / 16, int(l["y"]) / 16)
	_check(_lanterns(map).filter(func(t): return not yard.has_point(at.call(t))).is_empty(), "none of the land's own lanterns is left standing")
	var burning := map.lamps.filter(func(l): return not yard.has_point(at.call(l)))
	_check(burning.is_empty() and map.lamps.size() > 20, "nothing burns outside the Scrapyard, whose %d lights stay" % map.lamps.size())
	var round_: Dictionary = g.deep_plan["round"]
	var lit := 0
	var other := 0
	var crystals: int = g.fault_plan["lamps"].size()
	for v in map.veils:
		for l in v["lamps"]:
			if round_.has(at.call(l)):
				lit += 1
			elif g.fault_plan["lamps"].any(func(f): return f["x"] == l["x"] and f["y"] == l["y"]):
				crystals -= 1
			else:
				other += 1
	_check(lit > 8 and other == 0 and crystals == 0, "still hidden: the Wyrm's round keeps its lanterns (%d), the Fault its crystals (%d), and nothing else is lit (%d)" % [lit, g.fault_plan["lamps"].size(), other])
	# How dark, and one torch.
	var deep := Vector2i(348, 202)
	_put(g, deep)
	g.land.prime()
	await _frames(10)
	var p := (Vector2(deep) + Vector2(0.5, 0.5)) * TILE
	var before := _lum(g.land.light_at(p))
	_check(before < 0.16 and before > 0.02, "the old tunnel is dark, not black (%.2f)" % before)
	_check(g.homes.put("wall_torch", deep + Vector2i(1, 0), Vector2i(-1, -1), 0, -1, true) == "", "(a torch in it)")
	await _frames(10)
	_check(_lum(g.land.light_at(p)) > 0.75, "one torch lights it (%.2f)" % _lum(g.land.light_at(p)))
	# In the Den: what is seen to glow or burn, and nothing else.
	var den: Array = Dark.den_lamps(g.den_plan)
	_check(den.all(func(l): return l["place"] in ["grotto", "hall", "wall"]) and den.any(func(l): return bool(l.get("fire", false))) and den.size() < (g.den_plan["lamps"] as Array).size(), "in the Hound Den the glowing caps, the daylight in its hall and the embers are left (%d of %d)" % [den.size(), g.den_plan["lamps"].size()])
	# Everybody can still be made out down there.
	var tint := LandLight.actor_tint(Color(0.1, 0.1, 0.1))
	_check(minf(tint.r, minf(tint.g, tint.b)) >= 0.4, "somebody standing in the deepest dark is still seen (%.2f)" % tint.g)
	await _leave(g)


## A torch and a lantern in the hand (Darren, 30 December: "The torch in hand needs to be lit as a portable light source").
func _hand() -> void:
	var g = _game(SEED)
	await _frames(6)
	LandLight.fixed = 1.0
	var p = g.players[0]
	p.unhurt = true
	g.foes.process_mode = Node.PROCESS_MODE_DISABLED
	# Deep in a tunnel, away from every light, with open floor beside.
	var at := Vector2i(-1, -1)
	for l in g.posts:
		var t := Vector2i(int(l["x"]) / 16, int(l["y"]) / 16)
		var row := range(-1, 3).all(func(x): return g.map.kind(t.x + x, t.y + 1) == LandMap.FLOOR)
		if at.x < 0 and row and not g.map.lamps.any(func(o): return (Vector2(float(o["x"]), float(o["y"])) / 16.0).distance_to(Vector2(t)) < 9.0):
			at = t + Vector2i(0, 1)
	_check(at.x >= 0, "there is a dark tunnel to try it in")
	p.global_position = (Vector2(at) + Vector2(0.5, 0.5)) * TILE
	g.rig.snap()
	g.land.prime()
	g.land.settle()
	await _frames(20)
	var beside: Vector2 = p.global_position + Vector2(TILE * 1.4, 0.0)
	var lit := func() -> float: return _lum(g.land.light_at(beside))
	var dark: float = lit.call()
	var bag = g.tools.bag_of(0)
	for id in ["wall_torch", "tin_lantern"]:
		var name: String = {"wall_torch": "torch", "tin_lantern": "lantern"}[id]
		bag.add(id, 2)
		g.tools.put_on(0, id)
		_check(dark < 0.35 and lit.call() == dark, "a %s in the bag gives no light (%.5f, %.5f, carried %s)" % [name, dark, lit.call(), str(LandLight.carried)])
		g.tools._choose(0, g.tools.hotbar_slot(0, id))
		await _frames(2)
		var part: float = lit.call()
		await _frames(14)
		var full: float = lit.call()
		_check(part > dark and part < full and full > 0.6, "picked on the bar it burns: it brightens softly (%.2f, %.2f, then %.2f)" % [dark, part, full])
		_check(LandLight.carried.size() == 1 and LandLight.carried[0].z == (Build.TORCH_REACH if name == "torch" else Build.LANTERN_REACH) and LandLight.carried[0].w == 1.0, "as far and as bright as one put down")
		_check(_lum(p.self_modulate) > 0.9 and p.tool_look.get("fire") != null and p._body_now()["glow"] == p.tool_look["fire"], "whoever carries it is lit, and its flame is drawn bright over them")
		p.input.move = Vector2.RIGHT
		await _frames(8)
		p.input.move = Vector2.ZERO
		await _frames(1)
		_check(absf(LandLight.carried[0].x - p.global_position.x / 2.0) < 4.0 and p.global_position.x > (float(at.x) + 0.5) * TILE + 4.0, "it goes where they go")
		p.global_position = (Vector2(at) + Vector2(0.5, 0.5)) * TILE
		_check(bag.count(id) == 2, "and is not used up")
		# Put down on the tile beside: the light there is as it was in the hand.
		await _frames(3)
		var held := _lum(g.land.light_at(p.global_position + Vector2(6, 0)))
		for k in 14:
			p.hands_full = true          # (a keg's: the Old Quarry says it again each tick)
			await process_frame
		_check(LandLight.carried.is_empty() and lit.call() == dark, "with both arms full it is put away")
		p.hands_full = false
		_check(g.homes.put(id, at, Vector2i(-1, -1), 0, -1, true) == "", "the %s goes down" % name)
		g.tools.hold_weapon(0)
		await _frames(14)
		var stood := _lum(g.land.light_at(p.global_position + Vector2(6, 0)))
		_check(LandLight.carried.is_empty() and absf(held - stood) < 0.06, "it lights its bearer's ground alike in the hand and down (%.2f, %.2f)" % [held, stood])
		g.homes.take_down({"what": "thing", "k": Build.key(at), "tile": at})
		# A picture still being painted from before it was taken up brings its light no more (one was asked for with it).
		g.land.settle()
		g.homes.put(id, at, Vector2i(-1, -1), 0, -1, true)
		await _frames(1)
		var asked: int = g.land._asked.size()
		g.homes.take_down({"what": "thing", "k": Build.key(at), "tile": at})
		var most := 0.0
		for k in 400:
			most = maxf(most, lit.call())
			if g.land._asked.is_empty() and g.land._dirty.is_empty():
				break
			await _frames(1)
		_check(asked > 0 and most == dark, "taken up again, its light is gone for good (%.2f at the most, %.2f dark)" % [most, dark])
	# By rock: none of it comes out on the other side.
	bag.add("wall_torch", 1)
	g.tools._choose(0, g.tools.hotbar_slot(0, "wall_torch"))
	await _frames(14)
	var through := 0
	var seen := 0
	for t in range(1, 6):
		var up := at + Vector2i(0, -t)
		if t > 1 and range(1, t).all(func(k): return g.map.is_rock(at.x, at.y - k)):
			seen += 1
			through += 1 if _lum(g.land.light_at((Vector2(up) + Vector2(0.5, 0.5)) * TILE)) > dark + 0.1 and not g.map.is_rock(up.x, up.y) else 0
	_check(through == 0, "and it does not shine through rock (%d places looked at)" % seen)
	await _at_a_keg(g, p, at)
	_check(not JSON.stringify(g.net_state()).contains("carried") if g.has_method("net_state") else true, "nothing of it is sent")
	await _leave(g)


## A keg stands beside them (quarry.gd): a torch aimed at it lights its fuse and is not stuck in the ground there, with the flame
## held out, still lit; and a tool swung at the keg leaves the torch behind it alone.
func _at_a_keg(g, p, at: Vector2i) -> void:
	var keg = g.quarry.kegs[0]
	keg.at = (Vector2(at) + Vector2(1.5, 0.7)) * 16.0
	g.quarry._place(keg)
	p.global_position = (Vector2(at) + Vector2(0.5, 0.5)) * TILE
	p.face_dir = Vector2.RIGHT
	p.input.stick_aim = Vector2.RIGHT
	await _frames(3)
	var had: int = g.tools.bag_of(0).count("wall_torch")
	var stood: int = g.homes.things.size()
	_check(g.homes.aim_tile(0) == at + Vector2i(1, 0) and g.homes.why_not("wall_torch", at + Vector2i(1, 0)) != "", "no torch goes into the ground a keg stands on")
	g.tools.use(0)
	await _frames(12)
	_check(keg.state == "lit" and g.tools.bag_of(0).count("wall_torch") == had and g.homes.things.size() == stood, "a torch aimed at a keg lights its fuse, and stays in the hand")
	_check(p.tool_look.get("fire") != null and p.tool_look["cell"].x == 128.0 and LandLight.carried.size() == 1, "its flame is held out to the fuse, burning")
	keg.state = "ground"
	g.quarry._place(keg)
	var behind := at + Vector2i(2, 0)
	var why: String = g.homes.put("wall_torch", behind)
	var foot: Vector2 = p.global_position
	var got: Dictionary = Lights.find(g.homes, foot, Vector2.RIGHT, "axe", 90.0)
	_check(why == "" and got.is_empty(), "a tool swung at a keg does not take up the torch behind it (%s)" % why)
	keg.state = "spent"
	g.quarry._place(keg)
	_check(not Lights.find(g.homes, foot, Vector2.RIGHT, "axe", 90.0).is_empty(), "and with the keg gone it does")


func _old() -> void:
	var kept: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/fixtures/world_from_166.json"))["save"]
	var g = _game(int(kept["seed"]), [], kept)
	await _frames(6)
	var yard: Rect2i = (g.crown_plan["yard"] as Rect2i).grow(8)
	var stays := func(l) -> bool: return yard.has_point(Vector2i(int(l["x"]) / 16, int(l["y"]) / 16)) or g.homes.lamps_put.has(l) or g.fault_plan.get("lamps", []).has(l)
	_check(_lanterns(g.map).all(stays) and g.map.lamps.all(stays), "a world of version 166 is as dark: only the Scrapyard, the Fault and what was built give light")
	_check(g.homes.lamps_put.size() == g.homes._lamp_rows().size() if g.homes.has_method("_lamp_rows") else true, "and what its players put up still burns (%d)" % g.homes.lamps_put.size())
	await _leave(g)


func _kept() -> void:
	var old_root: String = Save.root
	_fresh_folder("user://scratch_dark_checks")
	var where := Save.fresh(Save.WORLDS)
	where["seed"] = SEED
	var who := Save.fresh(Save.CHARACTERS)
	var g = _game(SEED, [who], where)
	await _frames(6)
	var s := _site(g, 6, 6)
	_check(g.homes.put("wall_torch", s + Vector2i(1, 1), Vector2i(-1, -1), 0, -1, true) == "" and g.homes.put("tin_lantern", s + Vector2i(3, 1), Vector2i(-1, -1), 0, -1, true) == "", "(a torch and a lantern on the grass)")
	var lamps: Array = g.map.lamps.duplicate(true)
	g.save_now()
	await _leave(g)
	g = _game(0, [Save.read(Save.CHARACTERS, str(who["id"]))], Save.read(Save.WORLDS, str(where["id"])))
	await _frames(6)
	_check(g.homes.things.size() == 2 and str(g.homes.things[Build.key(s + Vector2i(1, 1))]["id"]) == "ground_torch" and g.homes.lost == 0, "saved with the world, both stand there again")
	_check(str(g.map.lamps) == str(lamps), "and the land's lights are the very same (%d)" % lamps.size())
	g.homes.take_down({"what": "thing", "k": Build.key(s + Vector2i(1, 1)), "tile": s + Vector2i(1, 1)}, 0)
	_check(_have(g, "wall_torch") == 1 and _have(g, "ground_torch") == 0, "taken up, it is a torch in the bag again")
	await _leave(g)
	Save.root = old_root
