extends SceneTree
## Checks for the weapons batch of 22 December 2026 (Darren's test notes 13, 14, 16, 17, 18 and 29):
##  - 18: the types of every weapon are far apart in how fast and how hard they hit, how far they reach, how you walk
##    and how they push, with a fair share of damage a second each; an active rune is worth about the same on them all;
##  - 13: a bow's Volley and Arrow Rain are drawn and shot; a dodge drops the shot without using it up;
##  - 14: the body never leans or stretches under a hammer, and its approved blow is moved so the feet stay put;
##  - 16: every weapon, whatever its parts, is drawn at one scale at the forge and on the Character page;
##  - 17: every seat's circle has an arrow the way it works; a thread at work points at its rune;
##  - 29: a move with frames of its own is drawn with them, and with the approved blow while it has none.
##   godot --headless --path . --fixed-fps 60 -s tests/weapon_feel.gd

const SwingBuild := preload("res://scripts/weapon/swing_build.gd")
const SwordArt := preload("res://scripts/weapon/sword_art.gd")
const BowArt := preload("res://scripts/weapon/bow_art.gd")
const HeldArt := preload("res://scripts/weapon/held_art.gd")
const HandArt := preload("res://scripts/weapon/hand_art.gd")
const Player := preload("res://scripts/player.gd")
const Forge := preload("res://scripts/ui/swing_forge.gd")
const Art := preload("res://scripts/art.gd")
const Highlands := preload("res://scripts/highlands/highlands.gd")

const KINDS := {"sword": "SHAPES", "bow": "BOW_SHAPES", "hammer": "HAMMER_SHAPES", "staff": "STAFF_SHAPES"}
const MIDDLE := {"sword": "broadsword", "bow": "shortbow", "hammer": "maul", "staff": "apprentice"}

var m
var p
var fails := 0
var done := 0


func _init() -> void:
	m = load("res://scripts/main.gd").new()
	root.add_child(m)
	_run()


func _check(ok: bool, what: String) -> void:
	print(("PASS  " if ok else "FAIL  ") + what)
	done += 1
	if not ok:
		fails += 1


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


## No blow hits clearly beyond its streak (the Overseer, 22 December 2026): each move with pictures of its own, for
## every type that uses it, against how far its streak is drawn on the way to the right, within `PAST` window pixels, in the Highlands (where the player is three quarters the size).
## The approved slash and slam stay as they are drawn; how far those hit past their pictures is only told.
const PAST := 10.0
func _streaks() -> void:
	var tables := {"sword": SwingBuild.SHAPES, "hammer": SwingBuild.HAMMER_SHAPES}
	for kind in tables:
		for shape in tables[kind]:
			var type: Dictionary = tables[kind][shape]
			var told := {}
			for k in (type["chain"] as Array).size():
				var move: String = type["chain"][k]
				var names: Array = Player.BLOW_ART.get(move, [])
				if names.is_empty():
					continue
				var blow: String = names[k % names.size()]
				var info: Dictionary = Player.MOVES[move]
				var hits: float = (Player.BASE_REACH + Player.REACH_MARGIN) * float(type.get("reach", 1.0)) * float(info.get("reach", 1.0)) * Highlands.PLAYER_SIZE / Art.NEW_PX
				var own: Dictionary = HandArt.blow_info("man", kind, blow)
				if own.is_empty() or told.has(blow):
					continue
				told[blow] = true
				var file := HandArt.DIR + "man_%s_%s_fx" % [kind, blow]
				if shape in (own.get("fx_shapes", []) as Array):
					file += "_" + str(shape)
				var img: Image = Art.texture(file + ".png").get_image()
				var cell: Array = own["cell"]
				var drawn := 0
				for c in 10:
					var box := img.get_region(Rect2i(c * int(cell[0]), int(cell[1]), int(cell[0]), int(cell[1]))).get_used_rect()
					if box.size.x > 0:
						drawn = maxi(drawn, box.end.x - int(own["feet"]["east"][0]))
				_check(hits <= float(drawn) + PAST, "%s, %s: hits %d picture pixels out, drawn to %d" % [type["name"], blow, roundi(hits), drawn])


func _run() -> void:
	await _frames(20)
	p = m.players[0]
	p.input = preload("res://scripts/player_input.gd").make("script")
	p.unhurt = true
	p.character = "man"
	_types()
	_streaks()
	await _runes_worth()
	await _bow_runes()
	await _steady()
	await _own_blows()
	_one_scale()
	await _ways()
	print("the weapons' feel: %d checks, %d failed" % [done, fails])
	quit(1 if fails > 0 else 0)


# --- 18: the types ---------------------------------------------------------------------------------------------

func _shapes(kind: String) -> Dictionary:
	return {"sword": SwingBuild.SHAPES, "bow": SwingBuild.BOW_SHAPES, "hammer": SwingBuild.HAMMER_SHAPES, "staff": SwingBuild.STAFF_SHAPES}[kind]


## What a shape's chain does a second, at its own speed.
func _dps(s: Dictionary) -> float:
	var power := 0.0
	var time := 0.0
	for mv in s["chain"]:
		power += float(Player.MOVES[mv]["power"])
		time += float(Player.MOVES[mv]["time"])
	return power / time * float(s["damage"]) * float(s["speed"])


func _types() -> void:
	for kind in KINDS:
		var all := _shapes(kind)
		var mid: Dictionary = all[MIDDLE[kind]]
		var far := true
		var fair := true
		var said := []
		var quick := 0.0
		var slow := 99.0
		var hard := 0.0
		var soft := 99.0
		for id in all:
			if id == "storm":        # (in the lab only)
				continue
			var s: Dictionary = all[id]
			var speed := float(s["speed"])
			var ratio := _dps(s) / _dps(mid)
			quick = maxf(quick, speed)
			slow = minf(slow, speed)
			hard = maxf(hard, float(s["damage"]))
			soft = minf(soft, float(s["damage"]))
			said.append("%s %.2f" % [id, ratio])
			fair = fair and ratio > 0.87 and ratio < 1.13
			if id != MIDDLE[kind] and id != "rapier" and id != "greathaft":
				far = far and absf(log(speed / float(mid["speed"]))) > log(1.25)
			if id in ["rapier", "greathaft"]:      # (these two are told apart by how far they reach)
				far = far and float(s["reach"]) >= float(mid["reach"]) * 1.4
		_check(far, "%s: every type is at least a quarter quicker or slower than the middle one, or reaches half as far again" % kind)
		_check(quick / slow >= 3.0 and hard / soft >= 3.0, "%s: the quickest is %.1f times the slowest, the hardest hits %.1f times the softest" % [kind, quick / slow, hard / soft])
		_check(fair, "%s: a fair share of damage a second each, against the %s's (%s)" % [kind, MIDDLE[kind], ", ".join(said)])
		var walks := {}
		for id in all:
			walks[float((all[id] as Dictionary).get("swing_move", 0.8))] = true
		_check(walks.size() >= 4, "%s: you walk at %d different speeds while attacking" % [kind, walks.size()])


func _give(kind: String, data := []) -> void:
	m.swap_weapon(0, kind)
	await _frames(1)
	var d: Array = (SwingBuild.TIN_KIT[kind] as Array).duplicate(true)
	for k in data.size():
		if not (data[k] is String and data[k] == ""):
			d[k] = data[k]
	m.builds[0].set_data(d)
	m.builds[0].changed.emit()
	p._reset_combo()
	await _frames(3)


func _runes_worth() -> void:
	for kind in ["sword", "bow", "hammer", "staff"]:
		var low := 999.0
		var high := 0.0
		var hits := []
		for id in {"sword": ["dagger", "rapier", "greatsword"], "bow": ["recurve", "longbow", "greatbow"],
				"hammer": ["mallet", "greathaft", "sledge"], "staff": ["shard", "spire", "orb"]}[kind]:
			SwingBuild.know(id + "~common~tin~0")
			await _give(kind, [id + "~common~tin~0"])
			var w: Dictionary = p.weapon
			low = minf(low, float(w["rune_damage"]))
			high = maxf(high, float(w["rune_damage"]))
			hits.append(float(w["damage"]))
		_check(high / low < float(hits.max()) / float(hits.min()) * 0.6 and high / low < 2.7, "%s: a rune on a button is worth %.1f times as much on the heaviest type as the lightest, where a blow is %.1f times" % [kind, high / low, hits.max() / hits.min()])
	await _give("bow")
	var plain: int = p.quiver_most()
	await _give("bow", ["recurve~common~tin~0"])
	var many: int = p.quiver_most()
	_check(p.quiver_left() == many and many == roundi(Player.QUIVER * 2.2), "a recurve's quiver is %d arrows, full when it is taken up (a shortbow's %d)" % [many, plain])
	await _give("bow", ["greatbow~common~tin~0"])
	_check(p.quiver_most() == roundi(Player.QUIVER * 0.4) and p.quiver_left() == p.quiver_most(), "and a greatbow's %d" % p.quiver_most())


# --- 13: a bow's runes are drawn and shot --------------------------------------------------------------------------

func _tap(b := 0) -> void:
	var on := [false, false, false]
	on[b] = true
	p.input.ability_pressed = on
	p.input.ability_held = on.duplicate()
	await _frames(1)
	p.input.ability_pressed = [false, false, false]
	p.input.ability_held = [false, false, false]


func _arrows() -> int:
	return get_nodes_in_group("arrows").filter(func(a): return is_instance_valid(a) and not a.is_queued_for_deletion()).size()


func _bow_runes() -> void:
	for rune in ["volley", "arrow_rain"]:
		await _give("bow", ["", "", "", [rune, ""]])
		p.input.stick_aim = Vector2.RIGHT
		await _frames(40)
		p.ability_charge[0] = 1.0
		await _frames(1)
		_check(p.ability_ready(0), "(%s is ready)" % rune)
		await _tap()
		var cols := {}
		var t := 0
		while p._drawing_rune() and t < 60:
			cols[int(p._body_now().get("frame", -1))] = true
			_check(not (_arrows() > 0 or p.rains.size() > 0), "%s: nothing leaves before the bow is drawn" % rune) if t == 8 else null
			await _frames(1)
			t += 1
		_check(absf(t / 60.0 - Player.RUNE_DRAW) < 0.04, "%s: the bow is drawn for %.2f s" % [rune, t / 60.0])
		_check(cols.has(8) or cols.has(9), "%s: the bow comes up (columns %s)" % [rune, str(cols.keys())])
		_check(cols.has(12) and cols.has(13), "%s: and is drawn to the jaw" % rune)
		await _frames(1)
		_check(_arrows() > 0 or p.rains.size() > 0 or not p.rune_queue.is_empty(), "%s: then it is shot" % rune)
		_check(int(p._body_now()["frame"]) >= 14, "%s: with the shot's own follow-through (column %d)" % [rune, int(p._body_now()["frame"])])
		_check(not p.ability_ready(0), "%s: and is used up only now" % rune)
		await _frames(80)
	# A dodge in the middle of the draw.
	await _give("bow", ["", "", "", ["volley", ""]])
	await _frames(40)
	p.ability_charge[0] = 1.0
	await _tap()
	await _frames(4)
	p.dodge_charges = 1
	p.input.move = Vector2.RIGHT
	p.input.dash_pressed = true
	await _frames(1)
	p.input.dash_pressed = false
	p.input.move = Vector2.ZERO
	await _frames(3)
	_check(not p._drawing_rune() and _arrows() == 0 and p.ability_ready(0), "a dodge drops a Volley being drawn, and it isn't used up")
	await _frames(40)


# --- 14: a steady body under the hammer ----------------------------------------------------------------------------

func _steady() -> void:
	for who in ["man", "woman"]:
		p.character = who
		await _give("hammer")
		for d in [Vector2.RIGHT, Vector2.DOWN, Vector2.UP]:
			p.input.stick_aim = d
			p.face_dir = d
			await _frames(30)
			p.input.attack_held = true
			p.input.attack_pressed = true
			await _frames(1)
			p.input.attack_pressed = false
			var still := true
			var moved := true
			var struck := false
			for i in 330:
				var b: Dictionary = p._body_now()
				still = still and float(b["angle"]) == 0.0 and is_equal_approx(absf(b["scale"].x), p._body_px()) and is_equal_approx(b["scale"].y, p._body_px())
				if p.current_step >= 0:
					struck = true
					var row := int(HeldArt.DIRS[p.facing])
					var want: Vector2 = (p._held()["feet"][HeldArt.dir_name(p.facing)] as Vector2) - HeldArt.steady(who, "hammer", row, int(b["frame"]))
					moved = moved and b["origin"] == want
				await _frames(1)
			p.input.attack_held = false
			_check(struck and still, "%s, hammer, facing %s: a whole chain without a lean or a stretch" % [who, p.facing])
			_check(moved, "%s, hammer, facing %s: each frame moved so the feet stay where they stood" % [who, p.facing])
			await _frames(60)
	p.character = "man"
	_check(HeldArt.steady("man", "hammer", 1, 16) == Vector2(4, 1) and HeldArt.steady("man", "sword", 1, 16) == Vector2.ZERO and HeldArt.steady("man", "hammer", 0, 3) == Vector2.ZERO and HeldArt.steady("man", "hammer", 4, 9) == Vector2.ZERO,
		"(only the hammer's approved blow is moved: not its standing or walking frames, nor another weapon)")


# --- 29: a move's own frames ---------------------------------------------------------------------------------------

func _own_blows() -> void:
	# The rules: every move of every shape is shown with a blow of its kind.
	var known := {"sword": ["", "thrust", "lunge", "sweep", "back"], "hammer": ["", "swing", "back", "jab", "spin"], "bow": [""], "staff": [""]}
	var ok := true
	for kind in KINDS:
		for id in _shapes(kind):
			for mv in _shapes(kind)[id]["chain"]:
				for blow in Player.BLOW_ART.get(mv, [""]):
					ok = ok and blow in known[kind]
	_check(ok, "every move of every type names a drawn blow of its own weapon")
	var lines := true
	for mv in Player.MOVES:
		var line: bool = str(Player.MOVES[mv]["shape"]) == "line" and not mv in ["stab", "lunge"]
		if line:
			lines = lines and Player.BLOW_ART.get(mv, [""])[0] in ["thrust", "lunge", "jab"]
	_check(lines, "every move that hits in a line is a thrust, a lunge or a jab")
	# With no pictures of its own a move is the approved blow. (`BLOWS` off is the same whatever is in the folder.)
	SwingBuild.know("rapier~common~tin~0")
	HandArt.BLOWS = false
	await _give("sword", ["rapier~common~tin~0"])
	p.input.stick_aim = Vector2.RIGHT
	p.current_step = 0
	_check(p._blow_name(0) == "thrust" and p._blow_name(2) == "lunge", "a rapier thrusts, thrusts and lunges (%s, %s, %s)" % [p._blow_name(0), p._blow_name(1), p._blow_name(2)])
	_check(is_same(p._blow_look(p._held()), p._held()), "while a thrust has no pictures it is the approved blow")
	p.current_step = -1
	HandArt.BLOWS = true
	# And with them it is drawn from them. (Made up here: the approved blow's own ten columns under another name, in a book of the checks'.)
	var rig: Dictionary = HandArt.book()["bodies"]["man"]["sword"]
	var track := []
	for r in 3:
		track.append((rig["track"][r] as Array).slice(8, 18))
	var cell: Array = rig["cell"]
	for s in ["under", "over", "fx"]:
		var img: Image = Art.texture(HandArt.DIR + "man_sword_%s.png" % s).get_image()
		img.decompress() if img.is_compressed() else null
		Art._cache[HandArt.DIR + "man_sword_thrust_%s.png" % s] = ImageTexture.create_from_image(img.get_region(Rect2i(8 * int(cell[0]), 0, 10 * int(cell[0]), 3 * int(cell[1]))))
	HandArt.blow_book_now = {"bodies": {"man": {"sword": {"thrust": {"cell": cell, "feet": {"south": [51, 80], "east": [51, 80], "north": [48, 77]}, "hit": 13, "track": track, "fx": true}}}}}
	await _give("sword", ["rapier~common~tin~0"])
	p.face_dir = Vector2.RIGHT
	p.current_step = 0
	var h: Dictionary = p._blow_look(p._held())
	_check(str(h.get("blow", "")) == "thrust" and not is_same(h, p._held()), "with pictures of its own a thrust is drawn from them")
	p.current_step = -1
	if h.has("blow"):
		var same := true
		for row in 3:
			for col in range(8, 18):
				var a: Array = HandArt.layers(p._held()["hand"], row, col)
				var b: Array = HandArt.layers(h["hand"], row, col)
				same = same and a.size() == b.size()
				for k in mini(a.size(), b.size()):
					same = same and a[k][2 if a[k].size() == 3 else 3] == b[k][2 if b[k].size() == 3 else 3] and (a[k][1] as Rect2).size == (b[k][1] as Rect2).size
		_check(same, "its ten columns are asked for as 8 to 17, each laid as its own track says")
	# Really striking: the first two blows of the chain use it, the lunge (which has none here) the approved one.
	p.input.stick_aim = Vector2.RIGHT
	p.input.attack_held = true
	p.input.attack_pressed = true
	await _frames(1)
	p.input.attack_pressed = false
	var seen := {}
	var land := {}
	var before := {}
	for i in 100:
		if p.current_step >= 0:
			var b: Dictionary = p._body_now()
			seen["%d:%s" % [p.current_step, is_same(p._blow_look(p._held()), h)]] = true
			if p.step_elapsed >= p.step_hit_at and not land.has(p.current_step):
				land[p.current_step] = int(b["frame"])
			elif not land.has(p.current_step):
				before[p.current_step] = int(b["frame"])
		await _frames(1)
	p.input.attack_held = false
	_check(seen.has("0:true") and seen.has("1:true") and seen.has("2:false") and not seen.has("0:false") and not seen.has("2:true"), "a chain shows each move's own blow (%s)" % str(seen.keys()))
	# (A quick thrust's hit picture can be over within the tick: it is then the next one that is seen.)
	_check(int(before.get(0, 99)) < 13 and int(before.get(1, 99)) < 13 and land.get(0, 0) in [13, 14] and land.get(1, 0) in [13, 14], "and lands as its own hit column comes (%s, then %s)" % [str(before), str(land)])
	HandArt.blow_book_now = {}
	await _frames(60)
	# What is in the folder now, whole.
	for who in HandArt.blow_book().get("bodies", {}):
		for kind in HandArt.blow_book()["bodies"][who]:
			for blow in HandArt.blow_book()["bodies"][who][kind]:
				var l := HandArt.look(who, _weapon(kind), blow)
				_check(not l.is_empty() and l["track"].size() == 3 and l["track"][0].size() == 10, "%s, %s: the %s's frames are all there" % [who, kind, blow])


func _weapon(kind: String) -> Dictionary:
	var b = SwingBuild.new()
	b.set_data((SwingBuild.TIN_KIT[kind] as Array).duplicate(true))
	return b.compute()


# --- 16: one scale -------------------------------------------------------------------------------------------------

func _one_scale() -> void:
	# The longest build of every kind, and every part of each kind's lists, inside the ring at the one size.
	SwordArt.Joined.hero = true
	var sets := {"sword": [Forge.ARENA_BLADES + Forge.ALL_BLADES, Forge.ARENA_GRIPS + Forge.ALL_GRIPS, Forge.ARENA_POMMELS + Forge.ALL_POMMELS],
		"bow": [Forge.ARENA_LIMBS + Forge.ALL_LIMBS, Forge.ARENA_BOW_GRIPS + Forge.ALL_BOW_GRIPS],
		"hammer": [Forge.ARENA_HEADS + Forge.ALL_HEADS, Forge.ARENA_HAFTS + Forge.ALL_HAFTS, Forge.ARENA_WEIGHTS + Forge.ALL_WEIGHTS],
		"staff": [Forge.ARENA_STAFF_HEADS + Forge.ALL_STAFF_HEADS, Forge.ARENA_SHAFTS + Forge.ALL_SHAFTS, Forge.ARENA_CAPS + Forge.ALL_CAPS]}
	for kind in sets:
		var worst := 0.0
		var longest := []
		var base := []
		for list in sets[kind]:
			base.append((list as Array).filter(func(x): return str(x).begins_with("tin_"))[0])
		for part in (sets[kind] as Array).size():
			var best := ""
			var most := 0.0
			for id in sets[kind][part]:
				if str(id).begins_with("iron_"):
					continue
				var ids := base.duplicate()
				ids[part] = id
				var d := _half(kind, ids)
				if d > most:
					most = d
					best = id
			longest.append(best)
		worst = _half(kind, longest)
		_check(worst > 0.0 and worst * Forge.NL_ZOOM <= Forge.NL_FIT, "%s: the longest build there is (%s) fits the ring at the one size (%.0f of %.0f)" % [kind, ", ".join(longest), worst * Forge.NL_ZOOM, Forge.NL_FIT])
	SwordArt.Joined.hero = false


func _half(kind: String, ids: Array) -> float:
	for id in ids:
		SwingBuild.know(str(id))
	var w: Dictionary = BowArt.joined(ids[0], ids[1]) if kind == "bow" else SwordArt.joined(ids[0], ids[1], ids[2], "tin_crystal" if kind == "staff" else "")
	return ((w["solid"] as Rect2).merge(w["used"] as Rect2)).size.length() * 0.5 if not w.is_empty() else 0.0


# --- 17: which way it works ------------------------------------------------------------------------------------------

func _ways() -> void:
	Forge.NEW_LOOK = true
	await _give("hammer", ["", "bound_haft", "", ["twice", "", "quake", ""]])
	m.open_forge(0) if m.has_method("open_forge") else null
	await _frames(2)
	await process_frame
	var forge = m.build_menu
	var n: int = forge.build.line.size()
	var stats: Dictionary = forge.build.compute()
	_check(n >= 4 and forge.links(stats) == [[0, 2]], "(a Twice, an empty seat, then the Quake it doubles: %s)" % str(forge.links(stats)))
	var good := true
	for i in n:
		var pts: PackedVector2Array = forge.nl_arrow(i)
		if i == n - 1:
			good = good and pts.is_empty()
			continue
		var here: Vector2 = forge.nl_seat_at(i)
		var there: Vector2 = forge.nl_seat_at(i + 1)
		# Its foot is under the circle's rim and its tip out on the band, nearer the next seat, short of its rim.
		good = good and pts.size() == 3 and pts[1].distance_to(here) < Forge.NL_SOCKET + 2.5 and pts[2].distance_to(here) < Forge.NL_SOCKET + 2.5 \
			and pts[0].distance_to(here) > Forge.NL_SOCKET + 3.0 and pts[0].distance_to(there) < pts[1].distance_to(there) and pts[0].distance_to(there) > Forge.NL_SOCKET
	_check(good, "each of the %d seats has an arrow growing out of its circle towards the next; the last has none" % n)
	var into: PackedVector2Array = forge.nl_arrow(2, true)
	_check(into.size() == 3 and into[0].distance_to(forge.nl_seat_at(2)) < into[1].distance_to(forge.nl_seat_at(2)), "the changed rune's circle has one coming in, its tip at the circle")
	_check((into[1] - into[2]).length() * 2.0 >= 16.0, "an arrow is %.0f window pixels wide on a Steam Deck" % ((into[1] - into[2]).length() * 2.0))
