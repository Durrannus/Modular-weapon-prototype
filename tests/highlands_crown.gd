extends SceneTree
## Rattlecrown: his Scrapyard (the painted rooms, their gates and levers, the crane's puzzle, the fire-jet maze), the
## Throne Room, the horn, the four-phase fight and what it gives (version 122; the first of it versions 48 and 49).
## Prints PASS / FAIL lines.
##
##   godot --headless --path . --fixed-fps 60 -s tests/highlands_crown.gd
##
## "only=plans" runs one part (art, plans, seat, gate, gatefoes, rooms, crane, hazards, fight, burn, left, thrown, off, two, lab, saved).

const PlayerInput := preload("res://scripts/player_input.gd")
const LandMap := preload("res://scripts/highlands/land_map.gd")
const WorldGen := preload("res://scripts/highlands/world_gen.gd")
const WholeLand := preload("res://scripts/highlands/whole_land.gd")
const Painter := preload("res://scripts/highlands/land_painter.gd")
const Highlands := preload("res://scripts/highlands/highlands.gd")
const CrownPlan := preload("res://scripts/highlands/crown_plan.gd")
const Crown := preload("res://scripts/highlands/crown.gd")
const Rattlecrown := preload("res://scripts/foes/rattlecrown.gd")
const Yard := preload("res://scripts/highlands/yard.gd")
const Fx := preload("res://scripts/foes/crown_fx.gd")
const Make := preload("res://scripts/foes/make.gd")
const Hound := preload("res://scripts/foes/hound.gd")
const Burrower := preload("res://scripts/cave/burrower.gd")
const Folk := preload("res://scripts/highlands/folk.gd")
const Loot := preload("res://scripts/highlands/loot.gd")
const Bag := preload("res://scripts/highlands/bag.gd")
const ForgeHall := preload("res://scripts/ui/forge_hall.gd")
const Shop := preload("res://scripts/ui/shop.gd")
const Save := preload("res://scripts/save.gd")
const Nav := preload("res://scripts/highlands/nav.gd")
const Sim := preload("res://scripts/sim.gd")
const Art := preload("res://scripts/art.gd")
const SwingBuild := preload("res://scripts/weapon/swing_build.gd")
const PlayerScript := preload("res://scripts/player.gd")
const TILE := 32.0
const ROOT := "user://test_crown_saves"
const SEEDS := [424242, 515151, 123456, 777777, 31337, 202611]

var fails := 0
var checks := 0
var only := ""


func _init() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("only="):
			only = a.substr(5)
	_run()


func _check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		fails += 1
		print("FAIL  " + what)


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _wait(until: Callable, most: int) -> int:
	for i in most:
		if until.call():
			return i
		await physics_frame
	return -1


func _run() -> void:
	await physics_frame
	Painter.load_kit()
	var parts := [["art", _art], ["plans", _plans], ["seat", _trophy_seat], ["gate", _gate], ["gatefoes", _gate_foes], ["rooms", _rooms], ["crane", _crane],
		["hazards", _hazards], ["fight", _fight], ["burn", _burn], ["left", _left], ["thrown", _thrown_things], ["off", _called_off], ["two", _two_players],
		["lab", _lab_bosses], ["saved", _saved]]
	for part in parts:
		if only == "" or only == str(part[0]):
			await (part[1] as Callable).call()
	print("%s  Rattlecrown: %d checks, %d failed" % ["PASS" if fails == 0 else "FAIL", checks, fails])
	quit(1 if fails > 0 else 0)


## The spirit's trophy seat (version 55), on a weapon of its own, away from the fight.
func _trophy_seat() -> void:
	var b := SwingBuild.new()
	b.set_data(["iron_broadsword", "wrapped_grip", "plain_pommel", ["whirlwind", "", "twice", "shockwave"]])
	_check(b.slot_count() == 4 and b.line.size() == 4, "(a broadsword on a wrapped grip: four seats)")
	_check(b.add_trophy() and b.slot_count() == 5 and b.line == ["whirlwind", "", "twice", "shockwave", ""], "the trophy seat is a fifth, at the top of the ring")
	_check(not b.add_trophy() and b.slot_count() == 5, "once a character: a second does nothing")
	b.set_slot(4, "leap")
	b.set_grip("tin_grip")
	_check(b.line == ["whirlwind", "twice", "shockwave", "leap"], "a grip with fewer seats drops its own top seat, and the trophy seat keeps its rune (%s)" % str(b.line))
	b.set_blade("tin_blade")
	_check(b.line == ["whirlwind", "twice", "leap"], "a head with fewer seats likewise (%s)" % str(b.line))
	b.set_blade("iron_broadsword")
	_check(b.line == ["whirlwind", "twice", "", "leap"], "and back: an empty seat where the head's was (%s)" % str(b.line))
	_check(SwingBuild.valid_data(b.get_data()), "a weapon with its trophy seat is one the game could have made (it can be sent online)")
	var short: Array = b.get_data()
	(short[3] as Array).resize(3)
	_check(SwingBuild.valid_data(short), "(and one without it, from before)")
	var long: Array = b.get_data()
	(long[3] as Array).append("")
	_check(not SwingBuild.valid_data(long), "but not one with two")
	# Saved, and back.
	var c := SwingBuild.new()
	_check(c.from_save(b.to_save()).is_empty() and c.trophy == 1 and c.line == b.line, "the character save keeps the seat and what is in it")
	var old_save: Dictionary = b.to_save()
	old_save.erase("trophy")
	(old_save["hand"][3] as Array).resize(3)
	var d := SwingBuild.new()
	_check(d.from_save(old_save).is_empty() and d.trophy == 0 and d.line.size() == 3, "a save from before has no seat")
	# A weapon put away before the seat came gets it when it is taken up.
	var e := SwingBuild.new()
	e.set_data(["iron_broadsword", "wrapped_grip", "plain_pommel", ["whirlwind", "", "twice", "shockwave"]])
	e.stowed["bow"] = SwingBuild.TEST_BOW.duplicate(true)
	e.add_trophy()
	e.take("bow")
	_check(e.weapon() == "bow" and e.line.size() == e.slot_count() and e.slot_count() == e.grip_slots() + e.head_slots() + 1, "the seat is on every weapon: the bow taken up has it too")
	e.take("sword")
	_check(e.line == ["whirlwind", "", "twice", "shockwave", ""], "(and the sword put away kept its own)")
	# A preset saved before the seat.
	var f := SwingBuild.new()
	f.set_data(["iron_broadsword", "wrapped_grip", "plain_pommel", ["whirlwind", "", "twice", "shockwave"]])
	f.use_preset(1)
	f.add_trophy()
	f.set_slot(4, "leap")
	f.use_preset(0)
	_check(f.line.size() == 5 and f.line[4] == "", "a preset from before the seat has it, empty (%s)" % str(f.line))
	f.use_preset(1)
	_check(f.line[4] == "leap", "and the other preset kept what was in it")
	_check(b.compute() != null, "(a weapon with it is worked out)")


func _game(seed_value: int, players := 1, foes := false, characters: Array = [], world := {}):
	var g = Highlands.new()
	var inputs: Array = []
	for i in players:
		inputs.append(PlayerInput.make("script"))
	g.inputs = inputs
	g.characters = characters
	g.world_save = world
	g.world_seed = seed_value
	g.with_foes = foes
	g.welcome = false
	g.with_events = false
	root.add_child(g)
	return g


func _leave(g) -> void:
	if g.hall != null and g.hall.is_open:
		g.hall.close()
	if g.folk != null and g.folk.shop.is_open:
		g.folk.shop.close()
	paused = false
	g.queue_free()
	await _frames(3)


func _press(p, field: String) -> void:
	await physics_frame               # (so that the press lasts exactly one tick, wherever in a frame this is called)
	p.input.set(field, true)
	await physics_frame
	p.input.set(field, false)
	await physics_frame


func _put(g, p, at: Vector2) -> void:
	p.global_position = at
	p.velocity = Vector2.ZERO
	p.input.move = Vector2.ZERO
	g.rig.snap()


func _quest(folk, id: String) -> Dictionary:
	for q in folk.quests():
		if str(q["id"]) == id:
			return q
	return {}


func _prompt(g, text: String) -> bool:
	return (g.ui.prompts as Array).any(func(pr): return str(pr["text"]) == text)


## Frames while the game stands still (a screen is up): the pictures still have to be drawn.
func _idle(n: int) -> void:
	for i in n:
		await process_frame


## Everybody of the three elites, and whatever came to the howl, falls.
func _fell_court(crown) -> void:
	for e in crown.court.members.duplicate() + crown.elites.duplicate():
		if is_instance_valid(e) and not e.dead:
			e.take_hit(99999.0, Vector2.RIGHT, 0.0, false, Color.WHITE)


func _text_font() -> Font:
	return Art.font(Art.TEXT)


func _fits(g, line: String) -> bool:
	return 320.0 + (g.loot._head_width(line) + 12.0) * 0.5 <= g.folk.track_at().x - 2.0


func _fresh_folder(path: String) -> void:
	for sub in ["characters", "worlds", "deleted"]:
		var dir := DirAccess.open("%s/%s" % [path, sub])
		if dir != null:
			for f in dir.get_files():
				dir.remove(f)
	Save.root = path


## A killing blow from behind, so that a Scrap Brute's shield never stops it
## (which way he faces depends on how fast he walks: Darren's lab made him faster in version 57).
func _kill(e) -> void:
	var dir := Vector2.RIGHT
	if "facing" in e and (e.facing as Vector2).length() > 0.01:
		dir = (e.facing as Vector2).normalized()
	e.take_hit(99999.0, dir, 0.0, false, Color.WHITE)


# --- The books and their pictures ---------------------------------------------------------------

func _art() -> void:
	var b: Dictionary = CrownPlan.book()
	_check(not b.is_empty() and int(b["tile"]) == 40 and b.has("floor") and b.has("blocks"), "the dungeon has its book")
	var missing: Array = []
	var files: Array = []
	for g in b["ground"] + b.get("halo", []):
		files.append(g["file"])
	for name in b["gates"]:
		files.append(b["gates"][name]["frame"]["file"])
		files.append(b["gates"][name]["bars"]["file"])
	for name in b["covers"]:
		files.append(b["covers"][name]["file"])
	for name in b["levers"]:
		for f in b["levers"][name]["frames"]:
			files.append(f["file"])
	for f in b["jets"]["flames"]:
		files.append(f["file"])
	for key in ["skull_bare", "chest_open", "bars_open", "door_left", "door_right"]:
		files.append(b["throne"][key]["file"])
	for f in b["throne"]["bars_rise"]:
		files.append(f["file"])
	for name in ["brute", "slinger"]:
		files.append(b["seats"][name]["file"])
	for f in files:
		if Art.texture(str(f)) == null:
			missing.append(f)
	_check(missing.is_empty() and files.size() > 30, "every picture the dungeon's book names is there (%s)" % str(missing))
	_check((b["gates"] as Dictionary).size() == 8 and (b["levers"] as Dictionary).size() == 3 and (b["jets"]["pairs"] as Array).size() == 6 and (b["crane"]["poses"] as Array).size() == 8,
		"eight gates, three levers, six pairs of fire jets, the crane's eight turns")
	var rc: Dictionary = Art.json(Rattlecrown.RC_BOOK)
	var strips: Dictionary = rc.get("strips", {})
	var bad: Array = []
	for name in strips:
		var s: Dictionary = strips[name]
		if Art.texture(str(s["file"])) == null or (s["ms"] as Array).size() != int(s["frames"]):
			bad.append(name)
	_check(strips.size() >= 130 and bad.is_empty(), "his book: %d strips, each with its picture and a time for every frame (%s)" % [strips.size(), str(bad)])
	for form in ["g", "r"]:
		for move in ["idle", "walk"]:
			for f in ["s", "n", "e", "w", "se", "sw", "ne", "nw"]:
				if not strips.has("%s_%s_%s" % [form, move, f]):
					bad.append("%s_%s_%s" % [form, move, f])
		for move in ["dizzy", "grab_lunge", "grab_throw", "grab_windup", "pound", "pound_windup", "roar", "spin", "spin_windup", "war_cry"]:
			for f in ["s", "n", "e", "w"]:
				if not strips.has("%s_%s_%s" % [form, move, f]):
					bad.append("%s_%s_%s" % [form, move, f])
	_check(bad.is_empty(), "green and red, every move in every view it is drawn in (%s)" % str(bad))
	var gb: Dictionary = Art.json("body/grabbed/grabbed.json")
	var held: Array = []
	for who in ["man", "woman"]:
		for move in ["grabbed", "thrown", "landing"]:
			var s: Dictionary = gb.get("strips", {}).get("%s_%s_east" % [who, move], {})
			if s.is_empty() or Art.texture(str(s["file"])) == null or (s["pts"] as Array).size() != int(s["frames"]):
				held.append("%s_%s" % [who, move])
		if Art.texture("body/grabbed/grip_%s.png" % who) == null:
			held.append("grip_" + who)
		# (Version 124: the same hand in his red form, on the same canvas.)
		var red: Texture2D = Art.texture("body/grabbed/grip_red_%s.png" % who)
		if red == null or red.get_size() != Art.texture("body/grabbed/grip_%s.png" % who).get_size():
			held.append("grip_red_" + who)
	_check(held.is_empty(), "both bodies grabbed, thrown and landing, and his hand round each (%s)" % str(held))
	for k in range(1, 9):
		if Art.texture("scrapyard/new/chunk_%d.png" % k) == null:
			held.append(k)
	_check(held.is_empty(), "eight lumps of falling scrap")
	# Version 140: each lump turning as it falls (the sprite thread's tumble-approved-v1), 16 square cells in a row.
	var turning := 0
	var as_lies := 0
	for k in range(1, 9):
		var lump: Texture2D = Art.texture("scrapyard/new/chunk_%d.png" % k)
		var strip: Texture2D = Art.texture("scrapyard/new/chunk_%d_turn.png" % k)
		if lump == null or strip == null:
			continue
		var side := strip.get_height()
		if strip.get_width() == side * Fx.Drop.STEPS and side >= maxi(lump.get_width(), lump.get_height()):
			turning += 1
		# (Cell 0 is the lump itself where the falling code puts it, so nothing changes as it lands.)
		var pad: Vector2 = Fx.Drop.turn_pad(float(side), lump.get_size(), false)
		var cell: Image = strip.get_image().get_region(Rect2i(0, 0, side, side))
		var lies: Image = lump.get_image()
		cell.convert(Image.FORMAT_RGBA8)
		lies.convert(Image.FORMAT_RGBA8)
		var same := true
		for y in side:
			for x in side:
				var lx := x - int(pad.x)
				var ly := y - int(pad.y)
				var want := lies.get_pixel(lx, ly) if lx >= 0 and ly >= 0 and lx < lies.get_width() and ly < lies.get_height() else Color(0, 0, 0, 0)
				var got := cell.get_pixel(x, y)
				if (want.a > 0.0 or got.a > 0.0) and not got.is_equal_approx(want):
					same = false
		# (Mirrored, the lump sits the same way from the cell's other side.)
		var there: Vector2 = Fx.Drop.turn_pad(float(side), lump.get_size(), true)
		if same and is_equal_approx(there.x, float(side) - lump.get_size().x - pad.x) and is_equal_approx(there.y, pad.y):
			as_lies += 1
	_check(turning == 8 and as_lies == 8, "each lump has its turning strip of %d square cells, and the first cell is the lump as it lies (%d, %d of 8)" % [Fx.Drop.STEPS, turning, as_lies])
	var cells := []
	var one_way := true
	for i in 101:
		var raw := (1.0 - float(i) / 100.0) * Fx.Drop.TURNS * float(Fx.Drop.STEPS)
		var c: int = Fx.Drop.turn_cell(float(i) / 100.0)
		if c != posmod(int(round(raw)), Fx.Drop.STEPS):
			one_way = false
		if cells.is_empty() or cells[-1] != c:
			if not cells.is_empty() and posmod(int(cells[-1]) - c, Fx.Drop.STEPS) != 1:
				one_way = false                # (it never skips a cell or turns back)
			cells.append(c)
	_check(one_way and Fx.Drop.turn_cell(1.0) == 0 and cells.size() == int(Fx.Drop.TURNS * float(Fx.Drop.STEPS)) + 1, "a lump turns one way, a cell at a time, %.1f times round in its fall, and lands on the lump as it lies (%d steps)" % [Fx.Drop.TURNS, cells.size() - 1])


# --- Where it stands on the land ----------------------------------------------------------------

func _plans() -> void:
	var b: Dictionary = CrownPlan.book()
	for seed_value in SEEDS:
		var map: LandMap = WholeLand.make(seed_value)["map"]
		var plan: Dictionary = CrownPlan.make(map)
		if not bool(plan.get("ok", false)):
			_check(false, "seed %d: there is a Scrapyard" % seed_value)
			continue
		var yard: Rect2i = plan["yard"]
		var corner: Vector2i = plan["corner"]
		var wide := int(ceilf(float(b["size"][0]) / 40.0))
		_check(corner.x >= yard.position.x and corner.x + wide <= yard.end.x and corner.y >= yard.position.y and corner.y + int(b["rows"]) == yard.end.y,
			"seed %d: the picture lies inside the block of rock the land keeps, its gate row on the block's bottom edge (%s in %s)" % [seed_value, str(corner), str(yard)])
		_check((plan["gate"] as Vector2i).x == corner.x + int(b["gate_col"]), "seed %d: the gate is where the land put it" % seed_value)
		var before := 0
		for t in b["floor"]:
			before += int(map.walkable(corner.x + int(t[0]), corner.y + int(t[1])))
		var cut: int = CrownPlan.stamp(map, plan)
		var walk := 0
		for t in b["floor"]:
			walk += int(map.walkable(corner.x + int(t[0]), corner.y + int(t[1])))
		_check(before == 0 and cut >= (b["floor"] as Array).size() and walk == (b["floor"] as Array).size(), "seed %d: its %d floor tiles are cut from solid rock" % [seed_value, (b["floor"] as Array).size()])
		var off: Array = []
		for name in b["gates"]:
			var f: Array = b["gates"][name]["foot"]
			if not map.walkable(corner.x + int(float(f[0]) / 40.0), corner.y + int((float(f[1]) - 4.0) / 40.0)):
				off.append(name)
		for name in b["levers"]:
			var f: Array = b["levers"][name]["foot"]
			if not map.walkable(corner.x + int(float(f[0]) / 40.0), corner.y + int((float(f[1]) + 12.0) / 40.0)):
				off.append("lever " + name)
		for c in plan["chests"]:
			if not map.walkable((c["tile"] as Vector2i).x, (c["tile"] as Vector2i).y + 1):
				off.append("chest")
		for g in plan["groups"]:
			var home: Vector2 = g["home"]
			if not map.walkable(int(home.x), int(home.y)):
				off.append("group " + str(g["room"]))
		_check(off.is_empty(), "seed %d: every gate, lever, chest and group stands where feet can go (%s)" % [seed_value, str(off)])
		var way: Rect2i = plan["approach"]
		var open_way := true
		for y in range(way.position.y, way.end.y):
			open_way = open_way and map.walkable(way.position.x + 1, y)
		_check(open_way and map.walkable((plan["gate"] as Vector2i).x, yard.end.y - 1), "seed %d: the way in runs from the land up to the gate" % seed_value)
		_check((plan["groups"] as Array).size() == 5 and (plan["chests"] as Array).size() == 2 and (plan["cover"] as Array).size() == 1, "seed %d: five groups, two side-room chests, the Crane Yard's pile for cover" % seed_value)
	var g0: Array = CrownPlan.GROUPS[0]
	_check(str(g0[0]) == "gatehouse" and (g0[4] as Array).size() == 5 and str(g0[4][4][0]) == "slinger" and bool(g0[4][4][1]), "the Gatehouse: four war dogs and their elite handler")
	var kinds := func(row: Array, kind: String) -> int: return (row[4] as Array).filter(func(m): return str(m[0]) == kind).size()
	var g1: Array = CrownPlan.GROUPS[1]
	_check(str(g1[0]) == "crane" and (g1[4] as Array).size() == 6 and kinds.call(g1, "slinger") == 4 and kinds.call(g1, "goblin") == 2, "the Crane Yard: four slingers and two warriors (version 125)")
	var g2: Array = CrownPlan.GROUPS[2]
	_check(str(g2[0]) == "furnace" and (g2[4] as Array).size() == 6 and kinds.call(g2, "shaman") == 3 and kinds.call(g2, "goblin") == 2 and kinds.call(g2, "scrap_brute") == 1, "the Furnace: three shamans, two warriors and a brute (version 125)")
	_check(str(g1[4][0][0]) == "slinger" and str(g1[4][3][0]) == "slinger" and str(g2[4][0][0]) == "shaman" and str(g2[4][1][0]) == "shaman" and str(g2[4][2][0]) == "goblin" and str(g2[4][3][0]) == "goblin", "(the new ones are at the end of their lists: an older world's fallen stay who they were)")


# --- The gate and the horn ------------------------------------------------------------------------

func _gate() -> void:
	var g = _game(424242)
	await _frames(5)
	var crown = g.crown
	var yard = crown.yard
	var folk = g.folk
	var p = g.players[0]
	var bag = g.tools.bag_of(0)
	var nav = g.foes.nav
	_check(crown != null and crown.ok() and yard != null, "the game has his Scrapyard")
	_check(not crown.gate_open and not yard.is_open("main") and not yard.is_open("throne") and crown.seated.visible and crown.seat_move == "seat_idle", "the gate is shut, his door is shut, and he sits on his throne")
	_check(crown.seats.size() == 3 and crown.seats.values().all(func(s): return s.visible), "his three champions sit by him")
	# The moving fires (22 December).
	var fires: Array = yard.fires.loops
	_check(fires.size() == 32 and fires.all(func(l): return l["s"].texture != null and l["s"].z_index == -9 and l["s"].is_in_group("unlit") and (l["s"] as Sprite2D).region_rect.end.y <= l["s"].texture.get_height() and l["w"] * l["frames"] <= l["s"].texture.get_width()), "nine torches, eighteen firepits, the molten forge and two totems move over the painted ground (%d loops)" % fires.size())
	yard.fires.tick(1.0, Rect2())
	_check(fires.all(func(l): return l["now"] == int(l["fps"]) % int(l["frames"]) and is_equal_approx(l["s"].region_rect.position.x, l["now"] * l["w"])), "each at its own pace, a frame at a time")
	yard.fires.tick(1.5, Rect2(0, 0, 10, 10))
	_check(fires.all(func(l): return l["now"] == int(l["fps"]) % int(l["frames"])), "and only while it is on the screen")
	var gt: Vector2i = crown.plan["gate"]
	_check(not nav.is_free(gt), "no enemy finds a way through the shut gate")
	_check(crown.traps.size() == 12 + 12 + 6 + 6 + 7 and crown.traps.all(func(tr): return tr.state == "down" and tr.is_in_group("unlit")), "its %d spike traps lie in the floor, down, never dimmed by the light" % crown.traps.size())
	var spikes: Texture2D = Art.texture("scrapyard/new/spikes.png")
	_check(spikes != null and spikes.get_size() == Vector2(160, 64) and crown.traps.all(func(tr): return tr.rows.size() == 2 and tr.rows[0].tex == spikes and tr.rows[0].frame == 0 and tr.rows[1].frame == 0 and tr.rows[0].position.y > tr.position.y and tr.rows[0].position.y < tr.rows[1].position.y and tr.rows[1].position.y < tr.position.y + TILE and tr.rows[0].is_in_group("unlit")), "each one's spikes are the approved picture, down: a back pair and a front pair, each standing at its own holes (version 124)")
	_check(crown.hoard == "" and not crown.bars.visible and not crown.chest.visible, "his hoard stands behind its bars")
	folk.pip = 3
	folk.kept_open = true          # (his shop open without a room: tests/highlands_rooms.gd has the room)
	folk.found["room_asked"] = true
	folk._show()
	var q := _quest(folk, "crown")
	_check(str(q.get("name", "")) == "The Scrap Crown" and str(q.get("text", "")).contains("0 of 3"), "the quest is The Scrap Crown: \"%s\"" % str(q.get("text", "")))
	_check(crown.sign_target() == Vector2.INF, "(it has no mark at the screen's edge)")
	# At the gate without the horn.
	_put(g, p, crown.gate_feet() + Vector2(0, 40))
	await _frames(4)
	_check(_prompt(g, "The Scrapyard gate: only the Rusted Warhorn opens it"), "at the gate without the horn, it says what opens it")
	await _press(p, "interact_pressed")
	_check(not crown.gate_open, "and stays shut")
	p.input.move = Vector2.UP
	await _frames(90)
	p.input.move = Vector2.ZERO
	_check(p.global_position.y > crown.gate_feet().y - 8.0, "nobody walks through it")
	# The pieces, and the horn made at the forge.
	bag.put_back("horn_body")
	_check(str(_quest(folk, "crown").get("text", "")).contains("1 of 3") and not crown.can_mend(), "a piece is counted")
	bag.put_back("horn_bell")
	bag.put_back("horn_mouthpiece")
	q = _quest(folk, "mend")
	_check(_quest(folk, "crown").is_empty() and str(q.get("name", "")) == "Make the Horn" and str(q.get("text", "")).contains("forge"), "with all three the quest is Make the Horn, at the forge")
	var hall = g.hall
	hall.open(0)
	_check(hall.is_open and hall.rows().has(ForgeHall.HORN_ROW), "the forge has a row to make the Rusted Warhorn")
	await _frames(12)
	hall.row = hall.rows().find(ForgeHall.HORN_ROW)
	hall.confirm()
	_check(not crown.horn and g.loot.pieces_of(0).size() == 3, "without the bars: nothing")
	bag.add("tin_bar", Crown.MEND_TIN)
	bag.add("copper_bar", Crown.MEND_COPPER + 2)
	hall.confirm()
	_check(crown.horn and bag.count("tin_bar") == 0 and bag.count("copper_bar") == 2 and g.loot.pieces_of(0).is_empty(), "with them: the horn is made, for its bars and the three pieces")
	_check(crown.mend(0) != "", "(it cannot be made twice)")
	hall.close()
	await _frames(3)
	# What Pip says of the horn fits his panel, whatever has happened.
	var pix := _text_font()
	var wide: float = Shop.line_width()
	var most := 0
	for state in [[true, false, 0], [true, true, 0], [false, true, 1]]:
		crown.horn = bool(state[0])
		crown.gate_open = bool(state[1])
		crown.beaten = int(state[2])
		for have in [[], ["horn_body"], ["horn_body", "horn_bell", "horn_mouthpiece"]]:
			for name in Loot.KEPT:
				bag.take(name, bag.count(name))
			for name in have:
				bag.put_back(name)
			most = maxi(most, Shop.lines_of(pix, "\"" + folk.crown_words(0) + "\"", Art.TEXT_SIZE, wide).size())
	_check(most <= 4, "what Pip says about the horn always fits his panel (%d lines at most)" % most)
	for name in Loot.KEPT:
		bag.take(name, bag.count(name))
	crown.horn = true
	crown.gate_open = false
	crown.beaten = 0
	crown._show(true)
	q = _quest(folk, "horn")
	_check(str(q.get("name", "")) == "Blow the Horn" and str(q.get("text", "")).contains("Scrapyard gate") and str(q.get("text", "")).contains(crown.side_word()), "the quest is Blow the Horn, and says which way the gate lies")
	crown.found = false
	_put(g, p, folk.pip_home() + Vector2(0, 60))
	await _frames(4)
	_check(crown.sign_target() == crown.mouth(), "its mark points to the mouth of the way in")
	_put(g, p, crown.mouth() + Vector2(0, 8))
	await _frames(4)
	_check(crown.found and crown.sign_target().distance_to(crown.gate_feet()) < 40.0, "once somebody has been there it points to the gate")
	# At the gate with the horn.
	_put(g, p, crown.gate_feet() + Vector2(0, 40))
	await _frames(4)
	_check(_prompt(g, "Blow the Rusted Warhorn"), "at the gate with the horn: blow it")
	await _press(p, "interact_pressed")
	_check(crown.gate_open and not yard.is_open("main") and g.loot.said == "The Scrapyard gate is open", "the horn sounds, and the screen says so")
	_check(not crown.use_gate(0), "(blown once is enough)")
	await _wait(func(): return yard.is_open("main"), int(Crown.HORN_WAIT * 60.0) + 10)
	_check(yard.is_open("main"), "the gate opens to it")
	await _wait(func(): return float(yard.gates["main"]["t"]) >= 1.0, 120)
	_check(float(yard.gates["main"]["t"]) >= 1.0 and (yard.gates["main"]["shape"] as CollisionShape2D).disabled and nav.is_free(gt), "its bars go up, and the way is clear")
	await _frames(3)
	_check(not _prompt(g, "Blow the Rusted Warhorn") and not _prompt(g, "Raise the Scrapyard gate"), "the open gate asks nothing more")
	await _frames(int(Crown.GATE_WAITS * 60.0) + 60)
	_check(crown.gate_up, "with somebody standing by it, it stays up")
	p.input.move = Vector2.UP
	await _frames(60)
	p.input.move = Vector2.ZERO
	_check(p.global_position.y < crown.gate_feet().y - 60.0 and _room_rect(crown, "gatehouse").grow(40.0).has_point(p.global_position), "and you walk through it, into the Gatehouse")
	_put(g, p, crown.gate_feet() - Vector2(0, 150))
	var n: int = await _wait(func(): return not crown.gate_up and float(yard.gates["main"]["t"]) <= 0.0, 200)
	_check(n >= 0 and not (yard.gates["main"]["shape"] as CollisionShape2D).disabled and not nav.is_free(gt), "and the bars come down behind you (%.1f s)" % (float(n) / 60.0))
	# Nobody is locked in, and nobody out.
	crown.horn = false
	for side in [-1.0, 1.0]:
		var from: Vector2 = crown.gate_feet() + Vector2(0, 40.0 if side > 0.0 else -44.0)
		_put(g, p, from)
		await _frames(4)
		_check(_prompt(g, "Raise the Scrapyard gate"), "%s: anybody raises it, with no horn" % ("from inside" if side < 0.0 else "from outside"))
		await _press(p, "interact_pressed")
		_check(crown.gate_up, "and up it goes")
		await _wait(func(): return float(yard.gates["main"]["t"]) >= 1.0, 120)
		p.input.move = Vector2.DOWN if side < 0.0 else Vector2.UP
		await _wait(func(): return (p.global_position.y - crown.gate_feet().y) * side < -60.0, 150)
		p.input.move = Vector2.ZERO
		_check((p.global_position.y - crown.gate_feet().y) * side < -60.0, "and they walk through")
		_put(g, p, crown.gate_feet() + Vector2(0, -150.0 * side))
		await _wait(func(): return not crown.gate_up, int(Crown.GATE_WAITS * 60.0) + 60)
		_check(not crown.gate_up, "and it comes down again")
	crown.horn = true
	_put(g, p, crown.gate_feet() - Vector2(0, 150))
	await _frames(3)
	q = _quest(folk, "horn")
	_check(crown.sign_target() == Vector2.INF, "(inside, no mark points to it)")
	_check(str(q.get("text", "")).contains("0 of 3") and str(q.get("text", "")).contains("levers") and crown.sign_target() == Vector2.INF, "now the quest counts the levers: \"%s\"" % str(q.get("text", "")))
	_check(crown.world_data()["crown"]["gate"] == true, "the world remembers that the horn opened the gate")
	await _leave(g)


## With the enemies there (Darren, 22 December: "the enemies also spawned a few seconds too late once the door was
## open", "the door shuts behind them so enemies don't come out").
func _gate_foes() -> void:
	var g = _game(424242, 1, true)
	for i in g.foes.plan.size():
		if not g.foes.plan[i].has("room"):
			g.foes.quiet[i] = true          # (nobody of the moor's walks into the line of the arrows)
	await _frames(5)
	var crown = g.crown
	var p = g.players[0]
	crown.horn = true
	_put(g, p, crown.gate_feet() + Vector2(0, 60))
	await _frames(120)
	var many: int = (g.foes.plan[crown.group_of["gatehouse"]]["members"] as Array).size()
	_check(_of_room(g, "gatehouse").size() == many, "with the horn at the shut gate, the Gatehouse's %d stand behind it already" % many)
	_check(_of_room(g, "gatehouse").all(func(e): return e.global_position.y < crown.gate_feet().y - 30.0) and not g.foes.packs[crown.group_of["gatehouse"]].alert, "calm, and inside")
	crown.use_gate(0)
	await _wait(func(): return crown.gate_up, 120)
	var wall: StaticBody2D = crown.gate_wall
	_check(_of_room(g, "gatehouse").all(func(e): return e.collision_mask & wall.collision_layer != 0) and p.collision_mask & wall.collision_layer == 0, "no goblin can cross the gateway, any player can")
	# In to wake them, then out through the open gate with all of them after them.
	p.max_hp = 100000.0
	p.hp = p.max_hp
	_put(g, p, crown.gate_feet() - Vector2(0, 40))
	await _wait(func(): return g.foes.packs[crown.group_of["gatehouse"]].alert, 300)
	_check(g.foes.packs[crown.group_of["gatehouse"]].alert, "somebody comes in: they are after them")
	await _frames(60)
	_put(g, p, crown.gate_feet() + Vector2(0, 50))
	var out := 0
	for n in 600:
		await physics_frame
		for e in _of_room(g, "gatehouse"):
			if e.global_position.y > crown.gate_feet().y + 6.0:
				out += 1
	_check(out == 0 and crown.gate_up, "ten seconds of an open gate with somebody just outside: not one gets out")
	_put(g, p, crown.gate_feet() + Vector2(0, 320))
	await _wait(func(): return not crown.gate_up, 600)
	_check(not crown.gate_up, "nobody near it: it comes down")
	# Somebody falls inside, and comes back to a shut gate: up it goes again.
	_put(g, p, crown.gate_feet() + Vector2(0, 40))
	crown.horn = false
	await _frames(4)
	await _press(p, "interact_pressed")
	_check(crown.gate_up, "back at it from outside, without the horn: it goes up again")
	await _gate_shots(g)
	await _leave(g)


## A bow in front of the open gate (the Overseer, 23 December): the first arrow that hits shuts it, nobody falls to it,
## and whoever stands in the doorway itself is fought.
func _gate_shots(g) -> void:
	var crown = g.crown
	var p = g.players[0]
	var gi: int = crown.group_of["gatehouse"]
	var foot: Vector2 = crown.gate_feet()
	var bow := SwingBuild.new()
	bow.set_data(["iron_broadsword", "wrapped_grip", "plain_pommel", ["", "", "", ""]])
	bow.stowed["bow"] = SwingBuild.TEST_BOW.duplicate(true)
	bow.take("bow")
	p.set_weapon(bow.compute())
	for far in [16.0, 60.0, 180.0]:
		_put(g, p, foot + Vector2(0, 230))
		await _wait(func(): return not crown.gate_up and g.foes.packs.has(gi) and not g.foes.packs[gi].alert and _of_room(g, "gatehouse").all(func(e): return e.hp >= e.max_hp), 900)
		var many := _of_room(g, "gatehouse").size()
		_put(g, p, foot + Vector2(0, far))
		crown.use_gate(0)
		await _wait(func(): return crown.gate_up, 120)
		var e = _of_room(g, "gatehouse")[0]
		var struck := -1
		var shut := -1
		for n in 150:
			p.global_position = foot + Vector2(0, far)
			p.input.stick_aim = Vector2.UP
			p.input.attack_held = true
			p.input.attack_pressed = n % 20 == 0
			if struck < 0:
				e.global_position = foot - Vector2(0, 70)      # (one of them in line with the gateway)
				# (And nobody else near it: an arrow glances off one onto the next, a tick after the bars are down. That
				# wound is gone when the pack has calmed down, as the third check asks of them all.)
				for m in _of_room(g, "gatehouse"):
					if m != e and m.global_position.distance_to(e.global_position) < 130.0:
						m.global_position = foot + Vector2(150.0 * (1.0 if m.global_position.x > foot.x else -1.0), -200)
			await physics_frame
			if struck < 0 and g.foes.packs[gi].alert:
				struck = n
			if struck >= 0 and not crown.gate_up:
				shut = n
				break
		_check(struck >= 0 and shut >= 0 and shut - struck <= 2, "an arrow through the open gate from %d outside: the bars come down on it (hit at tick %d, shut at %d)" % [int(far), struck, shut])
		_check(_of_room(g, "gatehouse").all(func(m): return m.hp >= m.max_hp), "and the one it hit is whole behind them at once")
		for n in 240:
			p.global_position = foot + Vector2(0, far)
			p.input.attack_pressed = n % 20 == 0
			await physics_frame
		p.input.attack_held = false
		p.input.attack_pressed = false
		await _wait(func(): return _of_room(g, "gatehouse").all(func(m): return m.hp >= m.max_hp), 600)
		_check(not crown.gate_up and _of_room(g, "gatehouse").size() == many and _of_room(g, "gatehouse").all(func(m): return m.hp >= m.max_hp), "four seconds of arrows more stop at the bars: nobody in there has fallen, and they are whole again")
	# In the doorway, the bars' own ground: they fight, and it stays up.
	_put(g, p, foot + Vector2(0, 40))
	crown.use_gate(0)
	await _wait(func(): return crown.gate_up, 120)
	var lost := 0.0
	for n in 1200:                       # (they cannot cross the gateway, so a blow lands only now and then: at 7 seconds one stand in ten had cost nothing yet)
		p.global_position = foot + Vector2(0, 8)
		var was: float = p.hp
		await physics_frame
		lost += maxf(was - p.hp, 0.0)
		if n >= 420 and lost > 0.0:
			break
	_check(crown.gate_up and g.foes.packs[gi].alert and lost > 0.0, "somebody in the doorway: it stays up over them, and they are fought there (%.0f lost)" % lost)


## Who stands in one of the Scrapyard's rooms now.
func _of_room(g, room: String) -> Array:
	var i: int = g.crown.group_of[room]
	return (g.foes.packs[i].members as Array).filter(func(e): return is_instance_valid(e) and not e.dead) if g.foes.packs.has(i) else []


func _room_rect(crown, name: String) -> Rect2:
	var r: Rect2i = crown.plan["rooms"][name]
	return Rect2(Vector2(r.position) * TILE, Vector2(r.size) * TILE)


## Every member of a room's group falls (as far as the room's rules can tell).
func _fall(g, room: String, members: Array = []) -> void:
	var gi: int = g.crown.group_of[room]
	if not g.foes.fallen.has(gi):
		g.foes.fallen[gi] = {}
	var all: Array = members
	if all.is_empty():
		all = range((g.foes.plan[gi]["members"] as Array).size())
	for k in all:
		g.foes.fallen[gi][k] = 9999.0


# --- The rooms: each door opens when its room is beaten; the levers open his ----------------------

func _rooms() -> void:
	var g = _game(424242)
	await _frames(5)
	var crown = g.crown
	var yard = crown.yard
	var p = g.players[0]
	crown.horn = true
	crown.use_gate(0)
	_check(["gatehouse", "crane", "furnace", "side_a", "side_b"].all(func(n): return crown.group_of.has(n)), "the five rooms' groups are in the enemies' plan")
	_check(["gatehouse", "crane", "furnace", "pen", "maze", "house", "throne"].all(func(n): return not yard.is_open(n)), "every door inside is shut")
	_check(yard.hidden("maze") and yard.hidden("upper"), "the maze and the rooms past the Furnace are not seen yet")
	# The Gatehouse: its door when everybody is down, the kennel pen when the handler is.
	_fall(g, "gatehouse", [0, 1, 2, 3])
	await _frames(3)
	_check(not yard.is_open("gatehouse") and not yard.is_open("pen"), "the four dogs down, the handler standing: the door and the pen stay shut")
	_put(g, p, yard.gate_feet("gatehouse") + Vector2(0, 40))
	p.input.move = Vector2.UP
	await _frames(60)
	p.input.move = Vector2.ZERO
	_check(p.global_position.y > yard.gate_feet("gatehouse").y - 8.0, "nobody walks through a shut door")
	_fall(g, "gatehouse", [4])
	await _frames(3)
	_check(yard.is_open("gatehouse") and yard.is_open("pen"), "the handler down: the door to the next room opens, and the kennel pen")
	await _wait(func(): return float(yard.gates["gatehouse"]["t"]) >= 1.0, 90)
	p.input.move = Vector2.UP
	await _frames(60)
	p.input.move = Vector2.ZERO
	_check(p.global_position.y < yard.gate_feet("gatehouse").y - 40.0, "and you walk through")
	_put(g, p, yard.at(Vector2(1196, 3236)) + Vector2(0, 14))
	await _frames(4)
	_check(_prompt(g, "Pull the lever"), "the lever stands in the pen")
	await _press(p, "interact_pressed")
	_check(yard.pulled.has("gatehouse") and not yard.is_open("throne") and str(g.loot.said).contains("2 more levers"), "pulled: two more for Rattlecrown's door (\"%s\")" % str(g.loot.said))
	await _frames(3)
	_check(not _prompt(g, "Pull the lever"), "(a pulled lever asks nothing more)")
	# The Crane Yard's door.
	_fall(g, "crane")
	await _frames(3)
	_check(yard.is_open("crane") and not yard.is_open("furnace"), "the Crane Yard beaten: its door opens")
	# The Furnace: the maze's gate when its three shamans are down.
	_fall(g, "furnace", [2, 3, 5])
	await _frames(3)
	_check(not yard.is_open("maze") and not yard.is_open("furnace") and yard.hidden("maze") and yard.shamans_left(g.crown.group_of["furnace"]) == 3, "the Furnace's warriors and its brute down, its shamans standing: nothing opens")
	_check(not yard._lever_shown("furnace"), "(the lever at the maze's end is not to be seen or pulled yet)")
	_fall(g, "furnace", [0, 1])
	await _frames(3)
	_check(not yard.is_open("maze") and not yard.is_open("furnace") and yard.hidden("maze") and yard.shamans_left(g.crown.group_of["furnace"]) == 1, "two shamans down, the third standing: still nothing opens (version 125)")
	_fall(g, "furnace", [4])
	await _frames(3)
	_check(yard.is_open("maze") and not yard.hidden("maze") and yard.is_open("furnace") and not yard.hidden("upper"), "the shamans down: the maze's gate opens and the maze is seen; the room beaten, its door opens")
	await _frames(int(yard.FADE * 60.0) + 10)
	_check(not yard.covers.has("maze") and not yard.covers.has("upper"), "(the dark over them has faded)")
	# The levers.
	yard.pull("crane")
	_check(not yard.is_open("throne") and str(g.loot.said).contains("1 more lever "), "two levers: one more (\"%s\")" % str(g.loot.said))
	yard.pull("furnace")
	_check(yard.all_pulled() and yard.is_open("throne") and g.loot.said == "Rattlecrown's door is open", "the third: Rattlecrown's door opens")
	_check(str(_quest(g.folk, "horn").get("text", "")).contains("door is open") or g.folk.pip < 3, "(the quest says so)")
	_check(crown.sign_target().distance_to(crown.inner_feet()) < 40.0, "and its mark points to his door")
	# Saved.
	var data: Dictionary = crown.world_data()
	data["seed"] = 424242              # (a world save without its seed is a new world)
	await _leave(g)
	var g2 = _game(424242, 1, false, [], data.duplicate(true))
	await _frames(5)
	var y2 = g2.crown.yard
	_check(g2.crown.gate_open and not y2.is_open("main") and ["gatehouse", "pen", "crane", "furnace", "maze", "throne"].all(func(n): return y2.is_open(n)) and not y2.is_open("house"), "a world opened again keeps its open doors")
	_check(y2.all_pulled() and not y2.covers.has("maze") and not y2.covers.has("upper"), "its pulled levers, and what has been seen")
	await _leave(g2)


# --- The Crane Yard's puzzle ------------------------------------------------------------------------

func _crane() -> void:
	var g = _game(424242)
	await _frames(5)
	var crown = g.crown
	var yard = crown.yard
	var p = g.players[0]
	var b: Dictionary = CrownPlan.book()["crane"]
	var start: Vector2 = yard.crate_at
	var stood: Vector2 = yard.crate.position + yard.crate.offset * yard.PX      # the picture's own top left corner
	_check(yard.stage == 0 and yard.pose == 0 and start == Vector2(float(b["crate"]["ground"][0]), float(b["crate"]["ground"][1])), "the crate stands where the art put it, the crane pointing right")
	# Pushed by walking against it.
	var r: Rect2 = yard._crate_rect(start)
	_put(g, p, yard.at(Vector2(r.position.x, r.position.y + r.size.y * 0.5)) + Vector2(-19, 0))
	p.input.move = Vector2.RIGHT
	await _frames(40)
	p.input.move = Vector2.ZERO
	_check(yard.crate_at.x > start.x + 10.0 and absf(yard.crate_at.y - start.y) < 0.01, "walking against the crate pushes it (%.0f pixels in 40 ticks)" % (yard.crate_at.x - start.x))
	var was: Vector2 = yard.crate_at
	await _frames(20)
	_check(yard.crate_at == was, "and it stands still when nobody pushes")
	_check((yard.crate.position + yard.crate.offset * yard.PX - stood).distance_to((was - start) * yard.PX) < 0.01 and yard.crate_shape.position.distance_to(yard.at(yard._crate_rect(was).get_center())) < 0.01, "its picture went with it (Darren, 22 December: it stayed behind), and so did what stops you")
	_check(yard.book["blocks"].has([664.0, 2522.0, 798.0, 2590.0]), "the crane is solid over its whole turntable (nobody walks through its foot)")
	_check(not yard.crate_fits(Vector2(float(b["foot"][0]), float(b["foot"][1]))) and not yard.crate_fits(yard.gates["crane"]["foot"]), "it cannot be pushed into the crane's foot, or left in a doorway")
	# The crane without the crate under it does nothing.
	_put(g, p, yard.at(Vector2(float(b["capstan_at"][0]), float(b["capstan_at"][1]))) + Vector2(0, 30))
	await _frames(4)
	_check(g.ui.prompts.size() > 0, "the capstan can be worked")
	_check(yard.turn(), "the capstan swings the crane")
	await _wait(func(): return yard.pose == yard.poses.size() - 1, 200)
	_check(yard.pose == yard.poses.size() - 1, "over the marks, through its eight turns")
	await _frames(90)
	_check(yard.stage == 0, "with no crate on the marks the load hangs")
	_check(yard.turn(), "and swings back")
	await _wait(func(): return yard.pose == 0, 200)
	# Onto the marks.
	var spot := Vector2(float(b["crate_placed"]["ground"][0]), float(b["crate_placed"]["ground"][1]))
	yard.crate_at = spot + Vector2(yard.SNAP + 6.0, 0.0)
	yard._crane_look()
	r = yard._crate_rect(yard.crate_at)
	_put(g, p, yard.at(Vector2(r.end.x, r.position.y + r.size.y * 0.5)) + Vector2(19, 0))
	p.input.move = Vector2.LEFT
	await _wait(func(): return yard.stage == 1, 120)
	p.input.move = Vector2.ZERO
	_check(yard.stage == 1 and yard.crate_at == spot, "pushed near the marks, the crate locks onto them")
	_check((yard.crate.position + yard.crate.offset * yard.PX).distance_to(yard.at(Vector2(float(b["crate_placed"]["x"]), float(b["crate_placed"]["y"])))) < 0.01, "where its picture was painted to stand")
	_put(g, p, yard.at(spot) + Vector2(160, 60))
	yard.turn()
	var n: int = await _wait(func(): return yard.stage == 3, 400)
	_check(n >= 0, "the crane swung over it, the load drops and breaks the crate open")
	_check(not yard.is_open("house") and not yard.unlock(), "the crane house is padlocked: no key yet")
	_check(yard.take_key() and yard.stage == 4, "the key is picked up")
	_check(yard.unlock() and yard.is_open("house"), "and opens the crane house")
	_check(yard.pull("crane") and yard.pulled.has("crane"), "where the Crane Yard's lever is")
	var data: Dictionary = crown.world_data()
	data["seed"] = 424242              # (a world save without its seed is a new world)
	await _leave(g)
	var g2 = _game(424242, 1, false, [], data.duplicate(true))
	await _frames(5)
	_check(g2.crown.yard.stage == 4 and g2.crown.yard.is_open("house") and g2.crown.yard.pulled.has("crane"), "the world remembers the puzzle done")
	await _leave(g2)


# --- The fire jets, and the spike traps ----------------------------------------------------------------

func _hazards() -> void:
	var g = _game(424242)
	await _frames(5)
	var crown = g.crown
	var yard = crown.yard
	var p = g.players[0]
	var jet: Dictionary = yard.jets[0]
	_put(g, p, (jet["at"] as Vector2) - Vector2(0, 8))
	await _frames(100)
	_check(is_equal_approx(p.hp, p.max_hp) and not (jet["sprite"] as Sprite2D).visible, "the maze unseen, its jets are out")
	yard.set_gate("maze", true)
	yard.reveal("maze", true)
	_put(g, p, (jet["at"] as Vector2) + Vector2(200, 0))
	await _wait(func(): return yard.jet_time(int(jet["beat"])) < 0.0, 200)
	_put(g, p, (jet["at"] as Vector2) - Vector2(0, 8))
	await _frames(20)
	_check(is_equal_approx(p.hp, p.max_hp), "a jet at rest can be walked over")
	var n: int = await _wait(func(): return p.hp < p.max_hp, 200)
	_check(n >= 0 and (jet["sprite"] as Sprite2D).visible and absf(p.max_hp - p.hp - Yard.JET * PlayerScript.HURT_SHARE) < 0.01, "burning, it burns whoever stands on it (%.0f)" % (p.max_hp - p.hp))
	var pairs: Array = CrownPlan.book()["jets"]["pairs"]
	var beats := {}
	for pr in pairs:
		beats[int(pr["beat"])] = true
	_check(beats.size() == 2 and absf(float(CrownPlan.book()["jets"]["burn"]) - 1.5) < 0.01 and absf(float(CrownPlan.book()["jets"]["rest"]) - 1.5) < 0.01, "the pairs burn a second and a half and rest as long, neighbours in turn")
	# The spike traps.
	p.hp = p.max_hp
	var patch: Array = CrownPlan.book()["traps"][0]
	var tile: Vector2i = (crown.plan["corner"] as Vector2i) + Vector2i(int(patch[0]) + 1, int(patch[1]) + 1)
	var tr = crown.trap_at.get(tile)
	var mid: Vector2 = (Vector2(tile) + Vector2(0.5, 0.5)) * TILE
	_check(tr != null and tr.roll < 0.0 and tr.state == "down", "a big patch's trap waits to be stepped on")
	_put(g, p, mid + Vector2(0, -8))
	await _frames(60)
	p.hp = p.max_hp
	_put(g, p, mid + Vector2(0, 200))
	await _wait(func(): return tr.state == "down" and tr.rest <= 0.0, 300)
	await _frames(90)                # (the hurt's own moment of safety is over)
	var hp0: float = p.hp
	_put(g, p, mid + Vector2(0, -8))
	n = await _wait(func(): return tr.state == "warn", 10)
	_check(n >= 0 and p.hp == hp0 and tr.frame() <= 1 and tr.rows.all(func(r): return r.frame == tr.frame()), "standing on one: its tips flicker first, and it does not hurt yet")
	n = await _wait(func(): return p.hp < hp0, 120)
	_check(n >= 0 and absf(float(n) / 60.0 - Crown.SPIKE_WARN) < 0.12 and absf(hp0 - p.hp - Crown.SPIKES * PlayerScript.HURT_SHARE) < 0.01, "half a second later the spikes are up and hurt whoever is on it (%.0f, after %.2f s)" % [hp0 - p.hp, float(n) / 60.0])
	_check(tr.frame() >= 2 and tr.rows.all(func(r): return r.frame == tr.frame()), "(drawn coming up: the approved frames)")
	n = await _wait(func(): return tr.state == "up", 20)
	_check(n >= 0 and tr.frame() == 3 and tr.rows.all(func(r): return r.frame == 3), "(and up: the last of them)")
	n = await _wait(func(): return tr.state == "lower" or tr.state == "down", 120)
	_check(n >= 0 and float(n) / 60.0 <= Crown.SPIKE_UP + 0.2, "and they go down again quickly (%.2f s)" % (float(n) / 60.0))
	# (Version 126, Darren: "spike traps dont constantly go off only when u stand on them after small delay".)
	_check(crown.traps.all(func(t): return t.roll < 0.0), "no trap fires by itself any more: the small patches and the row inside the door wait too")
	_put(g, p, crown.room_rect().get_center() + Vector2(0, 150))
	await _wait(func(): return crown.traps.all(func(t): return t.state == "down"), 300)
	var fired := {}
	for i in 300:
		for t in crown.traps:
			if t.state != "down":
				fired[t] = true
		await physics_frame
	_check(crown.tile_under(p) not in crown.trap_at and fired.is_empty(), "with somebody in the room but on no trap, five seconds pass and none stirs (%d did)" % fired.size())
	var door_row: Array = crown.traps.filter(func(t): return t.tile.y == (crown.plan["corner"] as Vector2i).y + 22)
	door_row.sort_custom(func(a, c): return a.tile.x < c.tile.x)
	var small = door_row[3]
	var small_mid: Vector2 = (Vector2(small.tile) + Vector2(0.5, 0.5)) * TILE
	p.hp = p.max_hp
	await _frames(60)
	hp0 = p.hp
	_put(g, p, small_mid + Vector2(0, -8))
	n = await _wait(func(): return small.state == "warn", 10)
	var others_still: bool = door_row.all(func(t): return t == small or t.state == "down")
	_check(door_row.size() == 7 and n >= 0 and p.hp == hp0 and others_still, "the row inside the door: the one stood on flickers, its neighbours stay down")
	n = await _wait(func(): return p.hp < hp0, 120)
	_check(n >= 0 and absf(float(n) / 60.0 - Crown.SPIKE_WARN) < 0.12, "and after that small delay it comes up under them (%.2f s)" % (float(n) / 60.0))
	await _leave(g)


# --- The fight ----------------------------------------------------------------------------------------

## The squad's horn is made, the Scrapyard's gate open and the three levers pulled.
func _ready_for_him(g) -> void:
	g.crown.horn = true
	g.crown.gate_open = true
	for name in ["gatehouse", "crane", "furnace"]:
		g.crown.yard.pulled[name] = true
	g.crown._show(true)


func _fell_wave(crown) -> void:
	for e in crown.wave_out.duplicate():
		if is_instance_valid(e) and not e.dead:
			_kill(e)


func _fight() -> void:
	var g = _game(424242)
	await _frames(5)
	var crown = g.crown
	var yard = crown.yard
	var p = g.players[0]
	var bag = g.tools.bag_of(0)
	var purse = g.loot.purses[0]
	g.folk.pip = 3
	g.folk.kept_open = true
	_ready_for_him(g)
	_check(yard.is_open("throne") and crown.stage == "wait", "the three levers pulled: his door stands open, and he waits")
	_put(g, p, crown.inner_feet() + Vector2(0, -50))
	await _frames(5)
	_check(crown.stage == "wait", "just inside the door, nothing yet")
	_put(g, p, crown.blow_spot())
	await _frames(3)
	_check(crown.stage == "call" and crown.fighting() and crown.phase() == 1 and crown.shut_in and not yard.is_open("throne"), "walking in on him begins the fight: his door shuts behind the squad")
	_check(g.ui.hint == Crown.SAYS["open"] and str(_quest(g.folk, "horn").get("text", "")) == "Beat Rattlecrown, the Scrap King.", "he says his piece: %s" % str(g.ui.hint))
	_check(crown.seated.visible and crown.seats.values().all(func(s): return s.visible) and crown.elites.is_empty(), "he and his champions still sit")
	var n: int = await _wait(func(): return crown.called_out, int(Crown.OPEN_TIME * 60.0) + 20)
	_check(n >= 0 and g.ui.hint == Crown.SAYS["call"] and crown.seat_move == "seat_shout", "then: \"Get 'em, boys!\"")
	_check(g.ui.hint_aside and [0, 1].any(func(k): return not g.ui.aside_plate(k).intersects(g.ui.hint_off())), "his words stand at a side of the screen, clear of him (Darren, 22 December)")
	n = await _wait(func(): return crown.stage == "elites", 120)
	_check(n >= 0 and crown.elites.size() == 3 and crown.chain_cut and crown.seats.values().all(func(s): return not s.visible), "the three get up (the hound snaps its chain)")
	var kinds: Array = crown.elites.map(func(e): return str(e.kind))
	_check(kinds == ["scrap_brute", "slinger", "hound"] and crown.elites.all(func(e): return e.elite and e.summoned), "the Elite Scrap Brute, the Elite Pebble Slinger and the white hound, with nothing to drop (%s)" % str(kinds))
	_check(crown.seated.visible and crown.boss == null and crown.phase() == 1, "he stays on his throne")
	p.unhurt = true
	_fell_court(crown)
	n = await _wait(func(): return crown.stage == "leap", 30)
	_check(n >= 0 and crown.seat_move == "leap" and g.ui.hint == Crown.SAYS["foot"], "all three down: he leaps from his throne")
	n = await _wait(func(): return crown.stage == "fight", 200)
	var boss = crown.boss
	_check(n >= 0 and is_instance_valid(boss) and not crown.seated.visible and crown.phase() == 2 and g.ui.boss == boss, "and stands in the room: phase 2, his health across the top")
	_check(boss.global_position.distance_to(crown.at(Vector2(757, 517))) < 40.0 and absf(boss.max_hp - Rattlecrown.HP) < 0.01 and boss.is_in_group("unlit"), "where the leap landed, with %.0f health" % boss.max_hp)
	_check(boss.immune and boss.mode == "war_cry", "nothing hurts him through his war cry")
	n = await _wait(func(): return not boss.immune, 200)
	_check(n >= 0 and boss.scrapping, "then scrap begins to fall")
	n = await _wait(func(): return get_nodes_in_group("hazards").size() > 0, 200)
	_check(n >= 0, "a lump's shadow grows on the floor")
	# His attacks: the spin and the grab, in turn; no pound yet.
	n = await _wait(func(): return boss.mode == "spin_windup", 300)
	_check(n >= 0 and g.ui.hint == Crown.TIPS["spin"], "the spin comes first, named in the tip line")
	n = await _wait(func(): return boss.mode == "spin", 200)
	n = await _wait(func(): return boss.mode == "dizzy", int(Rattlecrown.SPIN_TIME * 60.0) + 30)
	_check(n >= 0 and absf(float(n) / 60.0 - Rattlecrown.SPIN_TIME) < 0.2 and absf(boss.mode_len - Rattlecrown.DIZZY) < 0.05, "he spins about %.0f seconds, then is dizzy: his one opening (%.2f s)" % [Rattlecrown.SPIN_TIME, float(n) / 60.0])
	# The plain blow (version 126, Darren: "think rattle crown needs an auto attack also for inbetween moves"): after
	# a big move and his rest he walks up and brings the hammer down on whoever is by him. No tip line, no rings.
	n = await _wait(func(): return boss.mode == "rest", 120)
	_put(g, p, boss.global_position + Vector2(70.0 if boss.room.get_center().x >= boss.global_position.x else -70.0, 14))
	p.unhurt = false
	p.max_hp = 500.0
	p.hp = 500.0
	var rings0: int = get_nodes_in_group("crown_shots").filter(func(sh): return sh is Fx.Ring).size()
	n = await _wait(func(): return boss.mode == "smash_windup", 200)
	_check(n >= 0 and boss.smash_view in ["e", "w"] and str(boss._sprite().get("anim", "")) == "pound_windup" and absf(boss.mode_len - Rattlecrown.SMASH_WINDUP) < 0.01, "between his big moves he lifts the hammer at whoever is by him: the plain blow, drawn from the pound's own lift (%s)" % boss.smash_view)
	_check(g.ui.hint != Crown.TIPS["pound"], "with no tip line of its own")
	var hp0: float = p.hp
	for i in 120:
		if boss.mode == "smash":
			break
		hp0 = p.hp
		await physics_frame
	_check(boss.mode == "smash" and hp0 - p.hp > 1.0 and hp0 - p.hp <= Rattlecrown.SMASH_HURT + 0.01 and str(boss._sprite().get("anim", "")) == "pound", "it comes down on them (%.0f of their health, of the blow's %.0f)" % [hp0 - p.hp, Rattlecrown.SMASH_HURT])
	_check(get_nodes_in_group("crown_shots").filter(func(sh): return sh is Fx.Ring).size() == rings0, "and sends no ring out")
	p.unhurt = true
	p.hp = p.max_hp
	n = await _wait(func(): return boss.mode == "grab_windup", 400)
	_check(n >= 0 and g.ui.hint == Crown.TIPS["grab"], "then the grab")
	Rattlecrown.SMASH_COUNT = 0            # (the rest of this fight is about his big moves)
	# The grab given up (Darren, 14 December): not near in time, he stops, with no wind-up and no dive.
	n = await _wait(func(): return boss.mode in ["rest", "idle"] and boss.held_player == null and str(p.carried) == "", 600)
	var gave: Array = []
	var begun: Array = []
	boss.gave_up.connect(func(again): gave.append(again))
	boss.attack_started.connect(func(kind, twice): begun.append([kind, twice]))
	var chase: float = Rattlecrown.GRAB_CHASE
	var back: Vector2 = p.global_position
	Rattlecrown.GRAB_CHASE = 0.5
	p.hp = p.max_hp
	_put(g, p, _far_from(boss))
	_force_grab(boss)
	n = await _wait(func(): return gave.size() > 0, 120)
	_check(n >= 0 and p.global_position.distance_to(boss.global_position) > Rattlecrown.GRAB_NEAR and absf(float(n) / 60.0 - 0.5) < 0.1, "kept away from, he walks after you for the grab's time (%.2f s of 0.5)" % (float(n) / 60.0))
	_check(gave == [false] and begun.is_empty() and boss.mode == "rest" and boss.next == "", "then gives the grab up: no wind-up, no dive, and in the green form no second try")
	Rattlecrown.GRAB_CHASE = chase
	# The grab really grabs (version 126, Darren: "his grab doesn't actually grab the character"): he dived his whole
	# length whatever was in the way, so anybody nearer than that was dived through. From close by, from farther off
	# and from below him, a player standing there is caught.
	var in_x: float = 1.0 if boss.room.get_center().x >= boss.global_position.x else -1.0
	var in_y: float = 1.0 if boss.room.get_center().y >= boss.global_position.y else -1.0
	var caught: Array = []
	for off in [Vector2(in_x * 60.0, 0), Vector2(in_x * 150.0, 0), Vector2(0, in_y * 90.0)]:
		n = await _wait(func(): return boss.mode in ["rest", "idle"] and boss.held_player == null and str(p.carried) == "", 900)
		in_x = 1.0 if boss.room.get_center().x >= boss.global_position.x else -1.0
		in_y = 1.0 if boss.room.get_center().y >= boss.global_position.y else -1.0
		_put(g, p, boss.global_position + Vector2(absf(off.x) * in_x, absf(off.y) * in_y))
		_force_grab(boss)
		n = await _wait(func(): return boss.held_player == p or boss.mode == "rest", 400)
		caught.append(boss.held_player == p)
	_check(caught == [true, true, true], "standing close by him, farther off, or below him: his grab catches you (%s)" % str(caught))
	# A dodge as he dives is a miss, for the whole of the dive.
	n = await _wait(func(): return boss.mode in ["rest", "idle"] and boss.held_player == null and str(p.carried) == "", 900)
	in_x = 1.0 if boss.room.get_center().x >= boss.global_position.x else -1.0
	_put(g, p, boss.global_position + Vector2(in_x * 80.0, 0))
	p.dodge_charges = 1
	_force_grab(boss)
	n = await _wait(func(): return boss.mode == "grab_lunge", 200)
	await _frames(6)
	p.input.move = Vector2.UP
	p.input.dash_pressed = true
	await _frames(1)
	p.input.dash_pressed = false
	p.input.move = Vector2.ZERO
	var slipped := true
	for i in 120:
		if boss.mode != "grab_lunge":
			break
		slipped = slipped and boss.held_player == null
		await physics_frame
	_check(n >= 0 and slipped and boss.mode == "rest" and str(p.carried) == "", "a dodge as he dives: he misses, and his hand does not find you again")
	_put(g, p, back)
	# He cannot fall before phase 4.
	boss.hp = 5.0
	_kill(boss)
	_check(not boss.dead and boss.hp >= 1.0, "he cannot fall before he has worn the crown")
	boss.hp = boss.max_hp * 0.8
	await _frames(30)
	_check(boss.stage == 2, "at four fifths of his health he is still in phase 2")
	boss.hp = boss.max_hp * 0.7
	n = await _wait(func(): return boss.stage == 3, 900)
	_check(n >= 0 and boss.mode == "roar" and boss.immune and crown.waves == 1 and g.ui.hint == Crown.SAYS["wave"] and not boss.scrapping, "at three quarters of his health he roars for his boys (phase 3): nothing hurts him while he shouts, and the scrap stops")
	_check(crown.doors.all(func(d): return d.visible), "the two side doors stand open")
	n = await _wait(func(): return crown.wave_out.size() == Crown.WAVE.size(), 400)
	var wave_kinds: Array = crown.wave_out.map(func(e): return str(e.kind))
	_check(n >= 0 and wave_kinds.count("goblin") == 4 and wave_kinds.count("slinger") == 2 and wave_kinds.count("shaman") == 1 and crown.wave_out.all(func(e): return e.summoned), "four goblins, two slingers and a shaman come through them (%s)" % str(wave_kinds))
	# (The land's own went up on 26 December; his fight is not to get harder by it.)
	var whole: float = crown.wave_out.reduce(func(sum, e): return sum + e.max_hp, 0.0)
	_check(is_equal_approx(whole, 178.0) and crown.wave_out.all(func(e): return e.for_boss), "together they have the health his fight was made with (%.0f)" % whole)
	n = await _wait(func(): return not crown.doors[0].visible, 200)
	_check(n >= 0, "and the doors shut behind them")
	n = await _wait(func(): return boss.mode == "pound", 1500)
	_check(n >= 0 and g.ui.hint == Crown.TIPS["pound"], "from phase 3 he pounds the ground")
	n = await _wait(func(): return get_nodes_in_group("crown_shots").any(func(s): return s is Fx.Ring), 60)
	_check(n >= 0, "a ring rolls out from each slam")
	_fell_wave(crown)
	_check(crown.waves == 1, "(the wave cleared)")
	n = await _wait(func(): return crown.waves == 2, int(Crown.WAVE_AGAIN * 60.0) + 1200)
	_check(n >= int(Crown.WAVE_AGAIN * 60.0) - 5, "a little later he calls one more (%.1f s)" % (float(n) / 60.0))
	await _wait(func(): return crown.wave_out.size() == Crown.WAVE.size() * 2, 400)
	_fell_wave(crown)
	await _frames(int(Crown.WAVE_AGAIN * 60.0) + 300)
	_check(crown.waves == 2, "only once")
	# Phase 4.
	boss.hp = boss.max_hp * 0.49
	n = await _wait(func(): return boss.mode == "knee_down", 1500)
	_check(n >= 0 and boss.immune and g.ui.hint == Crown.SAYS["knee"], "at half he drops to one knee: \"Where's my crown?\"")
	_put(g, p, boss.global_position + Vector2(40, 30))
	n = await _wait(func(): return boss.mode == "to_skull", 300)
	_check(n >= 0 and p.hurt_vel.length() > 100.0, "getting up, he bursts whoever is near away from him")
	n = await _wait(func(): return boss.mode == "crown_on", 900)
	_check(n >= 0 and boss.global_position.distance_to(crown.at(Vector2(824, 509))) < 40.0, "he walks to the skull on the floor")
	# (Version 126, Darren: "RATTLECROWN STRUGGLES TO PICK UP CROWN TOO": his place by the skull is hard against the
	# throne's step, so he pushed at it for ten seconds and took the crown off thin air beside the skull.)
	var skull_spot: Vector2 = boss.skull_at - boss._feet()
	_check(n >= 0 and n < 420 and boss.global_position.distance_to(skull_spot) < 1.5, "straight there, and right at it (%.1f s, %.1f off)" % [float(n) / 60.0, boss.global_position.distance_to(skull_spot)])
	await _frames(30)
	_check(boss.global_position.distance_to(skull_spot) < 1.5, "where he stays while he takes the rings")
	n = await _wait(func(): return boss.skull_bare, 300)
	_check(n >= 0 and crown.skull.visible, "takes its gold rings (the skull lies bare)")
	n = await _wait(func(): return boss.stage == 4, 600)
	_check(n >= 0 and boss.form == "r" and crown.phase() == 4 and boss.immune, "turns crowned, and goes red: phase 4")
	_check(is_equal_approx(boss._hard(Rattlecrown.SMASH_HURT), Rattlecrown.SMASH_HURT * 1.5), "in it every hit of his is half as hard again")
	n = await _wait(func(): return not boss.immune, 300)
	_check(n >= 0 and g.ui.hint == Crown.SAYS["crown"] and boss.scrapping, "after his war cry everything comes twice, and the scrap is back")
	n = await _wait(func(): return boss.collision_mask != 0 and boss._out_to == Vector2.INF, 120)
	_check(n >= 0 and boss.global_position.distance_to(skull_spot) > 12.0, "and he has stepped back out onto clear floor, the walls holding him again")
	for at in [Vector2(-150, 0), Vector2(150, 0), Vector2(0, -120), Vector2(0, 90)]:
		var stand: Vector2 = boss.global_position
		boss.global_position = p.global_position + at
		g.ui.pick_side()
		_check(not g.ui.aside_plate(g.ui._hint_side).intersects(g.ui.hint_off()), "with him at %s of you his words are not over him" % str(at))
		boss.global_position = stand
	n = await _wait(func(): return boss.mode == "spin", 600)
	n = await _wait(func(): return boss.mode == "dizzy", int(Rattlecrown.SPIN_TIME * 120.0) + 30)
	_check(n >= 0 and absf(float(n) / 60.0 - Rattlecrown.SPIN_TIME * 2.0) < 0.3, "one spin twice as long (%.2f s)" % (float(n) / 60.0))
	# The red form's second grab (Darren, 14 December): after one given up, and after a throw.
	n = await _wait(func(): return boss.mode in ["rest", "idle"] and boss.held_player == null and str(p.carried) == "", 600)
	back = p.global_position
	Rattlecrown.GRAB_CHASE = 0.5
	gave.clear()
	begun.clear()
	p.hp = p.max_hp
	_put(g, p, _far_from(boss))
	_force_grab(boss)
	n = await _wait(func(): return gave.size() >= 2, 200)
	_check(n >= 0 and gave == [true, false] and begun.is_empty() and boss.mode == "rest", "red, and kept away from: he gives the grab up, tries once more, and gives that up too (%s)" % str(gave))
	gave.clear()
	_put(g, p, _far_from(boss))
	_force_grab(boss)
	n = await _wait(func(): return gave.size() >= 1, 120)
	var inward: float = 1.0 if boss.room.get_center().x >= boss.global_position.x else -1.0
	_put(g, p, boss.global_position + Vector2(inward * 150.0, 0))
	n = await _wait(func(): return boss.mode == "grab_windup", 120)
	_check(n >= 0 and gave == [true] and begun == [["grab", false]] and boss.goes == 1, "given up once, then near enough on the second try: one grab, and no third (%s)" % str(begun))
	n = await _wait(func(): return boss.mode in ["rest", "idle"] and boss.held_player == null and str(p.carried) == "", 900)
	Rattlecrown.GRAB_CHASE = chase
	gave.clear()
	begun.clear()
	p.hp = p.max_hp
	inward = 1.0 if boss.room.get_center().x >= boss.global_position.x else -1.0
	_put(g, p, boss.global_position + Vector2(inward * 260.0, 0))
	_force_grab(boss)
	n = await _wait(func(): return boss.held_player == p, 400)
	_check(n >= 0 and begun == [["grab", true]] and boss.goes == 2, "red and in reach: the grab is named as coming twice, and it catches (%s)" % str(begun))
	var who: String = str(p.carried_who())
	_check(n >= 0 and p.carried_grip == Art.texture("body/grabbed/grip_red_%s.png" % who) and p.carried_grip != Art.texture("body/grabbed/grip_%s.png" % who), "the hand round them is his red one (version 124)")
	boss.form = "g"
	_check(boss.grip_for(who) == Art.texture("body/grabbed/grip_%s.png" % who), "(green, it is the green hand)")
	boss.form = "r"
	n = await _wait(func(): return str(p.carried) == "thrown", 200)
	var flew: bool = n >= 0
	n = await _wait(func(): return boss.mode == "grab_windup", 500)
	_check(flew and n >= 0 and begun.size() == 1 and boss.goes == 1 and gave.is_empty(), "and after the throw he comes for his second grab")
	n = await _wait(func(): return boss.mode in ["rest", "idle"] and boss.held_player == null and str(p.carried) == "", 900)
	_check(n >= 0 and boss.goes <= 0, "which is the last of it")
	p.hp = p.max_hp
	_put(g, p, back)
	# Beaten.
	var coins0: int = purse.coins
	boss.immune = false
	var fell: Vector2 = boss.global_position
	var fell_red: bool = str(boss.form) == "r"
	_kill(boss)
	await _frames(3)
	_check(crown.stage == "won" and crown.beaten == 1 and not crown.horn and crown.hoard == "first" and crown.boss == null, "he falls: beaten, and the horn is cracked")
	_check(fell_red and crown.thread_in > 1.0 and not crown.twice_out and g.loot.thread_about() == "", "his rings are still rolling: nothing lies there yet")
	_check(not crown.shut_in and yard.is_open("throne") and not crown.skull.visible and get_nodes_in_group("crown_shots").all(func(s): return s.is_queued_for_deletion()), "his door opens, the rings are back on the skull, and nothing of the fight is left in the air")
	_check(crown.bars.visible and crown.bars_t >= 0.0 and g.ui.hint == Crown.SAYS["fall"], "the bars of his hoard lift, and he says his last words (version 136)")
	n = await _wait(func(): return g.ui.hint == Crown.HOARD_TIP, int(Crown.fall_time() * 60.0) + 20)
	_check(n >= 0 and not g.ui.hint_aside, "then the tip sends you to his hoard, back in its own place")
	# (Version 126, Darren: "hoard chest gate doesnt open when hes been beat": the shut bars are painted into the
	# floor's own picture, so the lifting ones were drawn over bars that never went away.)
	_check(crown.bars_mouth != null and crown.bars_mouth.visible and crown.bars_mouth.texture != null and crown.bars_mouth.get_index() < crown.bars.get_index(), "over the gate's open mouth, which covers the shut bars painted on the floor")
	await _frames(int(Crown.WON_TIME * 60.0) + 20)
	_check(crown.stage == "wait" and not crown.seated.visible and crown.bars_t < 0.0, "his throne stands empty")
	_check(str(_quest(g.folk, "hoard").get("name", "")) == "The King's Hoard" and crown.sign_target().distance_to(crown.hoard_feet()) < 40.0, "the quest and its mark send you to the hoard")
	_put(g, p, crown.hoard_feet() + Vector2(0, 30))
	await _frames(4)
	_check(_prompt(g, "Open Rattlecrown's hoard"), "at the bars, the hoard can be opened")
	await _press(p, "interact_pressed")
	await _frames(60)
	_check(crown.hoard == "" and crown.chest.visible and purse.coins >= coins0 + Crown.FIRST_COINS and bag.count("tin_bar") == Crown.FIRST_BARS and bag.count("copper_bar") == Crown.FIRST_BARS, "opened: its coins and bars")
	_check(not (g.owned[0] as Array).has("twice") and g.builds[0].trophy == 0, "no Twice out of the hoard, and no seat on anybody's spirit (version 124)")
	var stone: Array = g.loot.drops.lying.filter(func(l): return str(l["item"]) == "blank_stone")
	_check(stone.size() == 1 and (stone[0]["at"] as Vector2).distance_to(crown.hoard_feet()) < 120.0, "and ONE Blank stone on the ground in front of it")
	_check(not crown.open_hoard(0), "an empty hoard gives nothing more")
	# His rings come to rest: the Twice thread, carried to the forge (version 124).
	n = await _wait(func(): return crown.twice_out, 600)
	var rings: Array = g.loot.drops.lying.filter(func(l): return str(l["item"]) == Loot.THREAD)
	var lies: float = (rings[0]["at"] as Vector2).distance_to(fell) if rings.size() == 1 else -1.0
	_check(n >= 0 and rings.size() == 1 and lies > 30.0 and lies < 140.0, "his rings come to rest as the Twice thread, lying where his fall left them (%.0f from where he stood)" % lies)
	_check(g.loot.drops.look_of(Loot.THREAD).get("size") == Vector2(25, 9) and Art.texture("items/twice_thread_icon.png") != null and Bag.is_boss(Loot.THREAD), "drawn as his own rings, and a boss thing in the inventory")
	_check(str(_quest(g.folk, "twice").get("text", "")).contains("Pick up Rattlecrown's rings"), "the quest says to pick them up")
	_check(rings.size() == 1 and g.loot.drops.take(rings[0], 0) and bag.count(Loot.THREAD) == 1 and g.loot.thread_about() == "carried", "picked up: it is in their inventory")
	_check(str(_quest(g.folk, "twice").get("text", "")).contains("forge") and (g.forge_words(0).contains("Twice thread") or g.levels.points(0) > 0 or g.levels.share(0) >= 1.0), "the quest and the cave mouth send it to the forge")
	_check(not (g.owned[0] as Array).has("twice"), "(carrying it is not having it)")
	_check(g.loot.hand_in_thread(0) == "" and (g.owned[0] as Array).has("twice") and bag.count(Loot.THREAD) == 0 and _quest(g.folk, "twice").is_empty(), "handed in at the forge: Twice is theirs to thread, and the rings are gone")
	_check(g.loot.hand_in_thread(0) != "", "(once)")
	crown._drop_thread(fell)
	_check(g.loot.thread_about() == "" and bool(crown.world_data()["crown"]["twice"]), "one Twice a world: no more rings, and the world save says so")
	# No horn, no fight; with a new horn he is back.
	_put(g, p, crown.blow_spot())
	await _frames(10)
	_check(crown.stage == "wait" and not crown.fighting(), "without a horn, walking in starts nothing")
	_put(g, p, crown.inner_feet() + Vector2(0, 200))
	crown.horn = true
	crown._show()
	_check(crown.seated.visible and crown.seats.values().all(func(s): return s.visible) and not crown.chest.visible, "the horn made again: he and his champions are back")
	Rattlecrown.SMASH_COUNT = 1
	await _leave(g)


## A fight begun from the lab, with him on his feet and hurtable: [the game, him].
func _on_his_feet() -> Array:
	var g = _game(424242)
	await _frames(5)
	g.players[0].unhurt = true
	g.start_boss("rattlecrown")
	await _wait(func(): return g.crown.stage == "elites", int(Crown.OPEN_TIME * 60.0) + 200)
	_fell_court(g.crown)
	await _wait(func(): return g.crown.stage == "fight" and not g.crown.boss.immune, 600)
	return [g, g.crown.boss]


## Fire on him takes nothing while nothing else can (version 166: a burn went past `immune`), and burns down meanwhile.
func _burn() -> void:
	var got: Array = await _on_his_feet()
	var g = got[0]
	var boss = got[1]
	boss.apply_burn(10.0, 30.0)
	var hp: float = boss.hp
	await _frames(40)
	_check(boss.hp <= hp - 10.0, "fire burns him while he can be hurt (%.0f)" % (hp - boss.hp))
	for cry in ["roar", "war_cry"]:
		if cry == "roar":
			boss._call_wave()
		else:                              # (as crowned, on his way to the red form)
			boss.stage = 4
			boss.immune = true
			boss._set_mode("war_cry", boss._len("war_cry"))
		hp = boss.hp
		var left: float = boss.burn_time
		var ticks := 0
		var lost := 0.0                    # (up to his last tick of it: the first tick after may burn him again)
		while boss.immune and ticks < 400:
			lost = hp - boss.hp
			await physics_frame
			ticks += 1
		_check(ticks > 60 and ticks < 400 and lost == 0.0, "in his %s nothing hurts him, fire neither (%.0f lost in %.1f s)" % [cry.replace("_", " "), lost, ticks / 60.0])
		_check(absf(left - boss.burn_time - ticks / 60.0) < 0.1, "but the fire burns down meanwhile")
		hp = boss.hp
		await _frames(40)
		_check(boss.hp <= hp - 10.0, "and hurts him again once it is over")
	# The cave's burrower is the same: a mound underground cannot be hurt.
	var b = Burrower.new()
	b.position = g.players[0].global_position + Vector2(0, 60)
	g.world.add_child(b)
	b.mode_t = 2.0
	b.apply_burn(3.0, 1.4)
	hp = b.hp
	await _frames(80)
	_check(b.immune and b.hp == hp, "fire does not reach a burrower under the ground")
	await _leave(g)


## Everybody leaves his room between the red form's two grabs: what he does when somebody is back is a new move, told and
## counted like any other (version 166: it came as "the same grab again", without its line).
func _left() -> void:
	var got: Array = await _on_his_feet()
	var g = got[0]
	var boss = got[1]
	var p = g.players[0]
	await _wait(func(): return boss.mode in ["rest", "idle"] and boss.held_player == null and str(p.carried) == "", 900)
	var inside: Vector2 = _far_from(boss)
	_put(g, p, inside)
	await _frames(2)
	var blows: int = Rattlecrown.SMASH_COUNT
	Rattlecrown.SMASH_COUNT = 0
	boss.plain_left = 0
	boss.target = p
	boss.goes = 2
	boss._rest_or_again()
	_check(boss._again and boss.next == "grab", "(his second grab is due)")
	_put(g, p, p.spawn_point)
	await _frames(60)
	_check(boss.target == null and boss.mode == "idle" and boss.next == "" and not boss._again, "nobody in his room: he forgets the second grab")
	var told: Array = []
	boss.attack_started.connect(func(kind, _twice): told.append(kind))
	var moves: int = boss.threat.moves
	g.ui.hint = ""
	_put(g, p, inside)
	var n: int = await _wait(func(): return boss.mode in ["spin_windup", "grab_windup", "pound_windup"], 900)
	_check(n >= 0 and told.size() == 1 and boss.mode == str(told[0]) + "_windup" and g.ui.hint == Crown.TIPS[told[0]], "somebody back: his next big move is told of (%s, %s)" % [boss.mode, str(told)])
	_check(boss.threat.moves == moves + 1, "and counted, for whose turn the next one is")
	Rattlecrown.SMASH_COUNT = blows
	await _leave(g)


## The open floor of his room farthest from him.
func _far_from(boss) -> Vector2:
	var r: Rect2 = (boss.room as Rect2).grow(-70.0)
	var best: Vector2 = boss.global_position
	for i in 10:
		for j in 6:
			var c := r.position + Vector2(r.size.x * (i + 0.5) / 10.0, r.size.y * (j + 0.5) / 6.0)
			if boss._on_floor(c, Vector2(20, 14)) and c.distance_to(boss.global_position) > best.distance_to(boss.global_position):
				best = c
	return best


## His next attack is a grab, starting now.
func _force_grab(boss) -> void:
	boss.plain_left = 0
	boss._again = false
	boss._retry = false
	boss.next = "grab"
	boss.walk_t = 0.0
	boss._set_mode("idle")


## What his fight throws: a ring's gaps, a falling lump, the burst, and being grabbed.
func _thrown_things() -> void:
	var g = _game(424242)
	await _frames(5)
	var crown = g.crown
	var p = g.players[0]
	_put(g, p, crown.room_rect().get_center() + Vector2(0, 120))
	await _frames(5)
	var mid: Vector2 = p.global_position + Vector2(0, 10)
	# A ring: its line hurts, its gaps do not.
	for gap in [true, false]:
		p.hp = p.max_hp
		p.invuln = 0.0
		var ring := Fx.Ring.new()
		ring.r = 60.0
		ring.speed = 80.0
		ring.share = 0.2
		ring.rot = 0.0 if gap else deg_to_rad(45.0)
		crown.floor.add_child(ring)
		ring.global_position = mid - Vector2(100.0 * 0.8, 0)      # (the player stands due east of its middle: in a gap when the gaps are not turned)
		await _frames(60)
		if gap:
			_check(is_equal_approx(p.hp, p.max_hp), "standing in a ring's gap, it passes")
		else:
			_check(absf(p.max_hp - p.hp - p.max_hp * 0.2 * PlayerScript.HURT_SHARE) < 0.01, "on its line it takes a fifth of your health (%.0f)" % (p.max_hp - p.hp))
		ring.queue_free()
		await _frames(90)
	# (Version 126, Darren: "the fram rate drops a lot when shockwave is going off". A ring threw its dice for every
	# stone on every frame, was drawn whole though most of it lay under the walls, and rolled on for 14 seconds to
	# the room's far diagonal. Its stones are thrown once and kept, only the part on the floor is drawn, and it is
	# over once it is wholly off the floor.)
	var wide := Fx.Ring.new()
	wide.most = 99999.0
	wide.share = 0.0
	wide.damage = 0.0
	crown.floor.add_child(wide)
	wide.global_position = crown.room_rect().get_center()
	await _frames(3)
	var diagonal: float = crown.room_rect().size.length() / Fx.PX
	_check(wide.most < diagonal * 0.8 and wide.most > 100.0, "a ring from the room's middle is over at the room's corners, not at the room's whole diagonal (%.0f of %.0f px)" % [wide.most, diagonal])
	var kept: int = wide._stones.size()
	wide.r = wide.most * 0.85
	await _frames(3)
	var seen: int = wide._seen.count(true)
	_check(kept > 0 and wide._stones.size() >= kept and seen > 0 and seen < Fx.Ring.PARTS, "its stones are kept from frame to frame, and near the walls only the slices on the floor are drawn (%d of %d)" % [seen, Fx.Ring.PARTS])
	wide.queue_free()
	await _frames(3)
	# A lump of scrap.
	p.hp = p.max_hp
	p.invuln = 0.0
	var d := Fx.Drop.new()
	d.fall = 0.5
	d.damage = 14.0
	d.chunk = Art.texture("scrapyard/new/chunk_1.png")
	d.turn = Art.texture("scrapyard/new/chunk_1_turn.png")
	d.flip = true                                                 # (the mirrored one: the one that was drawn a lump aside)
	g.world.add_child(d)
	d.global_position = p.global_position + Vector2(0, 10)       # (the ring knocked the player back: where they stand now)
	await _frames(20)
	_check(is_equal_approx(p.hp, p.max_hp), "a falling lump's shadow does not hurt")
	await _frames(20)
	_check(absf(p.max_hp - p.hp - 14.0 * PlayerScript.HURT_SHARE) < 0.01, "where it lands it does (%.0f)" % (p.max_hp - p.hp))
	await _frames(90)
	_check(not is_instance_valid(d), "and it breaks up and is gone: it never blocks the way")
	# Grabbed, thrown, landed.
	p.hp = p.max_hp
	p.invuln = 0.0
	var feet: Vector2 = p.FEET * p.SIZE                           # (a carried player is put down by their ground point)
	var at: Vector2 = p.global_position + feet
	p.carry("grabbed", true, null)
	_check(str(p.carried) == "grabbed" and p.carried_who() in ["man", "woman"], "grabbed: the body's own grabbed frames (%s)" % p.carried_who())
	p.input.move = Vector2.RIGHT
	for i in 20:
		p.carried_at(at, 30.0, float(i) / 60.0)
		await physics_frame
	p.input.move = Vector2.ZERO
	_check(p.global_position.distance_to(at - feet) < 1.0 and not p.can_be_hit(null), "held, you cannot move, and nothing else hurts you")
	p.carry("thrown", true, null)
	p.carried_at(at + Vector2(100, 0), 20.0, 0.1)
	p.land(20.0, at, null)
	_check(str(p.carried) == "landing" and absf(p.max_hp - p.hp - 20.0 * PlayerScript.HURT_SHARE) < 0.01, "landing hurts (%.0f)" % (p.max_hp - p.hp))
	p.input.move = Vector2.RIGHT
	await _frames(int(PlayerScript.LAND_STUN * 60.0) - 4)
	_check(str(p.carried) == "landing" and p.global_position.distance_to(at - feet + Vector2(100, 0)) < 2.0, "and you lie there half a second")
	await _frames(40)
	p.input.move = Vector2.ZERO
	_check(str(p.carried) == "" and p.global_position.x > at.x - feet.x + 104.0, "then you are up and away")
	# Let go of by nobody (the fight called off mid-grab): you are put down.
	p.carry("grabbed", true, null)
	await _frames(50)
	_check(str(p.carried) == "", "a hold nobody keeps lets go by itself")
	await _leave(g)


## Nobody in the room: the fight is called off.
func _called_off() -> void:
	var g = _game(424242)
	await _frames(5)
	var crown = g.crown
	var p = g.players[0]
	_ready_for_him(g)
	_put(g, p, crown.blow_spot())
	await _frames(3)
	await _wait(func(): return crown.stage == "elites", int(Crown.OPEN_TIME * 60.0) + 200)
	_check(crown.stage == "elites", "(a fight is on)")
	_put(g, p, crown.inner_feet() + Vector2(0, 300))
	await _frames(int(Crown.RESET_AFTER * 60.0) - 30)
	_check(crown.fighting(), "nobody in the room: he waits a few seconds")
	await _frames(60)
	_check(crown.stage == "wait" and not crown.shut_in and crown.elites.is_empty() and crown.boss == null and g.loot.said == "Rattlecrown sits back down", "then the fight is called off")
	_check(crown.seated.visible and crown.seat_move == "seat_idle" and crown.seats.values().all(func(s): return s.visible) and not crown.chain_cut and crown.yard.is_open("throne"), "he and his champions sit again, and his door is open")
	# On his feet, the same.
	_put(g, p, crown.blow_spot())
	await _frames(3)
	await _wait(func(): return crown.stage == "elites", int(Crown.OPEN_TIME * 60.0) + 200)
	p.unhurt = true
	_fell_court(crown)
	await _wait(func(): return crown.stage == "fight", 300)
	var boss = crown.boss
	_put(g, p, crown.inner_feet() + Vector2(0, 300))
	await _frames(int(Crown.RESET_AFTER * 60.0) + 30)
	_check(crown.stage == "wait" and not is_instance_valid(boss) and g.ui.boss == null and crown.seated.visible, "called off with him on his feet: he sits back down with all his health")
	await _leave(g)


# --- Two players ------------------------------------------------------------------------------------------

func _two_players() -> void:
	var g = _game(424242, 2)
	await _frames(5)
	var crown = g.crown
	var a = g.players[0]
	var b = g.players[1]
	_ready_for_him(g)
	_put(g, b, crown.inner_feet() + Vector2(0, 90))
	_put(g, a, crown.blow_spot())
	await _frames(3)
	_check(crown.fighting() and crown.room_rect().has_point(b.global_position), "one walks in: whoever is just outside is brought in before the door shuts")
	await _wait(func(): return crown.stage == "elites", int(Crown.OPEN_TIME * 60.0) + 200)
	a.unhurt = true
	b.unhurt = true
	_fell_court(crown)
	await _wait(func(): return crown.stage == "fight", 300)
	var boss = crown.boss
	_check(absf(boss.max_hp - Rattlecrown.HP * (1.0 + Rattlecrown.HP_PER_PLAYER)) < 0.01, "two players: he has %.0f health" % boss.max_hp)
	await _wait(func(): return not boss.immune, 300)
	boss.hp = boss.max_hp * 0.45
	await _wait(func(): return crown.wave_out.size() == Crown.WAVE.size(), 1500)
	var plain = Make.make("goblin")
	plain.for_boss = true
	root.add_child(plain)
	var gob: Array = crown.wave_out.filter(func(e): return str(e.kind) == "goblin")
	_check(crown.wave_out.size() == Crown.WAVE.size() and not gob.is_empty() and absf(gob[0].max_hp - plain.max_hp * (1.0 + Crown.WAVE_HP)) < 0.01, "the wave is the same size, each with a little more health (%.0f against %.0f)" % [gob[0].max_hp if not gob.is_empty() else 0.0, plain.max_hp])
	plain.queue_free()
	await _leave(g)


# --- The lab's Bosses page ------------------------------------------------------------------------------

func _lab_bosses() -> void:
	var g = _game(424242)
	await _frames(5)
	var crown = g.crown
	var p = g.players[0]
	var home: Vector2 = p.global_position
	var fights: Array = g.boss_fights()
	_check(fights.size() == 2 and str(fights[0]["id"]) == "rattlecrown" and bool(fights[0]["can_start"]) and not bool(fights[0]["can_end"]), "the Highlands' Bosses page: Rattlecrown, ready to start")
	_check(not crown.horn and not crown.gate_open and not crown.yard.all_pulled(), "(nobody has the horn, the gate is shut, no lever is pulled)")
	p.hp = 10.0
	_check(g.start_boss("rattlecrown") == "", "Start: his fight begins with no horn and no levers")
	_check(crown.fighting() and crown.phase() == 1 and crown.shut_in, "phase 1, with his door shut behind the squad")
	_check(crown.room_rect().has_point(p.global_position) and is_equal_approx(p.hp, p.max_hp), "the squad is in the Throne Room, at full health")
	_check(g.start_boss("rattlecrown") != "", "it cannot be started twice")
	fights = g.boss_fights()
	_check(bool(fights[0]["can_end"]) and bool(fights[0]["can_back"]) and not bool(fights[0]["can_start"]) and str(fights[0]["state"]).contains("phase 1"), "now the page offers End and Take everybody back (%s)" % str(fights[0]["state"]))
	await _wait(func(): return crown.stage == "elites", int(Crown.OPEN_TIME * 60.0) + 200)
	_check(crown.stage == "elites" and crown.elites.size() == 3, "his champions get up, as in a fight walked into")
	_check(g.folk.quests_shown() == "none", "during a boss fight the quest list is put away")
	_check(g.end_boss("rattlecrown") != "", "End")
	await _frames(3)
	_check(crown.stage == "wait" and not crown.shut_in and crown.elites.is_empty() and crown.boss == null, "he sits back down")
	_check(p.global_position.distance_to(home) < 1.0, "and the squad is back where it stood")
	_check(crown.yard.is_open("throne"), "(his door is left open after a fight the lab began: nobody is shut in)")
	g.open_lab()
	var s = g.lab_screen
	_check(s._page_buttons.has("Bosses"), "the Highlands' lab has a Bosses page")
	s._show_page("Bosses")
	_check(s._boss_rows.has("rattlecrown") and not s._boss_rows["rattlecrown"]["start"].disabled, "...with Rattlecrown, ready to start")
	s._start_boss("rattlecrown")
	_check(not s.is_open and not paused and crown.fighting(), "its Start closes the lab and the fight is on")
	await _leave(g)


# --- Saved with the world -------------------------------------------------------------------------------

func _saved() -> void:
	var g = _game(424242)
	await _frames(5)
	var crown = g.crown
	crown.horn = true
	crown.gate_open = true
	crown.beaten = 2
	crown.found = true
	crown.hoard = "again"
	crown.twice_out = true
	var data: Dictionary = crown.world_data()
	_check(data.has("crown") and data["crown"]["yard"] is Dictionary, "the world save has his part")
	data["seed"] = 424242              # (a world save without its seed is a new world)
	await _leave(g)
	var text := JSON.stringify(data)
	var back = JSON.parse_string(text)
	var g2 = _game(424242, 1, false, [], back)
	await _frames(5)
	var c2 = g2.crown
	_check(c2.horn and c2.gate_open and c2.beaten == 2 and c2.found and c2.hoard == "again" and not c2.yard.is_open("main") and c2.gate_words() == "Raise the Scrapyard gate", "written out and read back, it is as it was")
	_check(c2.twice_out and g2.loot.thread_about() == "", "(and its Twice thread has been out: no rings)")
	_check(c2.bars.visible and c2.seated.visible, "(beaten before, with a new horn: his hoard's bars are up, and he is back on his throne)")
	await _leave(g2)
	# A save from before the dungeon was painted (version 121) has no rooms' part.
	var g3 = _game(424242, 1, false, [], {"seed": 424242, "crown": {"horn": true, "gate": true, "beaten": 0, "found": true, "hoard": ""}})
	await _frames(5)
	_check(g3.crown.gate_open and not g3.crown.yard.is_open("main") and not g3.crown.yard.all_pulled() and g3.crown.yard.stage == 0, "an older world's save: the gate as it was, the rooms as new")
	await _leave(g3)
	# Worlds where he was beaten before version 124 (no "twice" in the save).
	var g5 = _game(424242, 1, false, [], {"seed": 424242, "crown": {"horn": false, "gate": true, "beaten": 1, "found": true, "hoard": "first"}})
	await _frames(5)
	var owed: Array = g5.loot.drops.lying.filter(func(l): return str(l["item"]) == Loot.THREAD)
	_check(g5.crown.twice_out and owed.size() == 1 and (owed[0]["at"] as Vector2).distance_to(g5.crown.hoard_feet()) < 140.0, "beaten before version 124, the first hoard unopened: the Twice thread lies by the hoard")
	await _leave(g5)
	var g6 = _game(424242, 1, false, [], {"seed": 424242, "crown": {"horn": false, "gate": true, "beaten": 1, "found": true, "hoard": ""}})
	await _frames(5)
	_check(g6.crown.twice_out and g6.loot.thread_about() == "", "the first hoard opened then: Twice was given the old way, and there are no rings")
	await _leave(g6)
	var g4 = _game(424242, 1, false, [], {"crown": "nonsense"})
	await _frames(5)
	_check(g4.crown.ok() and not g4.crown.gate_open and not g4.crown.horn, "a damaged save: nothing opened, nothing broken")
	await _leave(g4)
