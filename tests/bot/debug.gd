extends RefCounted
## THE BOT'S DEBUG MODE (17 December 2026, Darren: "Yeah, I would like that in the game", a hidden debug mode for
## the bot, off in the copy players get).
##
## It lives in tests/, and tests/ is never put in the game's pack (tools/make_exe.gd), so a player's copy cannot
## have it: it is off there because it is not there at all. The game itself is not changed for it (no version
## stamp), and nothing here presses a button: what the bot does in play it still does on the pretend controller.
## This only READS the game (health, bag, where everybody is) and SETS UP a test (puts the player somewhere, gives
## a thing, fills health, starts the boss), the way the lab does for Darren.
##
##   var dbg := Debug.new(game)
##   dbg.state(0)            # {hp, max_hp, at, tile, down, weapon, tool, bag: {...}, level}
##   dbg.foes_near(at, far)  # [{node, kind, elite, hp, max_hp, mode, at, d}], nearest first
##   dbg.teleport(0, at)     # the player put there, camera and land caught up
##   dbg.give(0, "stone", 5) dbg.heal(0)
##   dbg.groups("goblins")   # the plan's groups of that kind: [{i, home (world), what, room, members, elites}]
##   dbg.start_boss() / end_boss()

const Nav := preload("res://scripts/highlands/nav.gd")
const SwingBuild := preload("res://scripts/weapon/swing_build.gd")

var g


func _init(game) -> void:
	g = game


## How player i stands right now.
func state(i := 0) -> Dictionary:
	var p = g.players[i]
	var bag = g.tools.bag_of(i)
	var held := {}
	for it in ["stone", "wood", "tin_ore", "copper_ore", "tin_bar", "copper_bar", "bronze_bar", "healing_potion"]:
		var n: int = bag.count(it)
		if n > 0:
			held[it] = n
	return {
		"hp": float(p.hp), "max_hp": float(p.max_hp), "at": p.global_position, "tile": Nav.tile_of(p.global_position),
		"down": bool(p.is_down), "weapon": str(g.builds[i].weapon()), "in_hand": "weapon" if g.tools.weapon_in_hand(i) else str(g.tools.tool_of(i)),
		"bag": held, "level": g.levels.get("level") if g.levels != null else null,
	}


## The enemies on the land within `far` of `at`, nearest first. Neutral animals too, unless `fighters_only`.
func foes_near(at: Vector2, far := 600.0, fighters_only := false) -> Array:
	var out: Array = []
	var all: Array = g.foes.all()
	if g.crown != null:
		if g.crown.get("court") != null:
			all.append_array(g.crown.court.living())       # (his court and waves are a group of his own, not the land's)
		for e in g.crown.elites + g.crown.wave_out:
			if is_instance_valid(e) and not (e in all):
				all.append(e)
		if g.crown.get("boss") != null and is_instance_valid(g.crown.boss) and not g.crown.boss.dead:
			all.append(g.crown.boss)
	for e in all:
		if not is_instance_valid(e) or e.dead:
			continue
		var d: float = e.global_position.distance_to(at)
		if d > far:
			continue
		if fighters_only and e.get("pack") != null and e.pack.neutral and not e.pack.alert:
			continue
		out.append({"node": e, "kind": str(e.kind), "elite": bool(e.elite), "hp": float(e.hp), "max_hp": float(e.max_hp),
			"mode": str(e.get("mode")) if e.get("mode") != null else "", "at": e.global_position, "d": d})
	out.sort_custom(func(a, b): return a["d"] < b["d"])
	return out


## Puts player i at `at` (world units), the camera and the land caught up, as the lab's boss start does.
func teleport(i: int, at: Vector2) -> void:
	var p = g.players[i]
	p.get_up(at, 0.0)
	if g.rig != null:
		g.rig.snap()
	if g.land != null:
		g.land.settle()


## Puts `n` of a thing in player i's bag. How many went in.
func give(i: int, item: String, n := 1) -> int:
	return int(g.tools.bag_of(i).add(item, n))


func heal(i := 0) -> void:
	var p = g.players[i]
	if p.is_down:
		p.get_up(Vector2.INF, 1.0)
	p.hp = p.max_hp


## The map's groups of one kind ("goblins", "hounds", "creatures", "wildlife"), with where they live.
func groups(what: String) -> Array:
	var out: Array = []
	var plan: Array = g.foes.plan
	for i in plan.size():
		var e: Dictionary = plan[i]
		if str(e["what"]) != what:
			continue
		var elites := 0
		for m in e["members"]:
			if bool(m[1]):
				elites += 1
		out.append({"i": i, "home": (e["home"] as Vector2) * 32.0, "what": what, "room": e.has("room"),
			"members": (e["members"] as Array).size(), "elites": elites, "kinds": (e["members"] as Array).map(func(m): return str(m[0]))})
	return out


## Starts Rattlecrown's fight as the lab does (everybody in his room, health full). "" if it started, else why not.
func start_boss() -> String:
	return str(g.start_boss("rattlecrown"))


func end_boss() -> String:
	return str(g.end_boss("rattlecrown"))


## Where his fight stands: {stage, phase, boss_hp, boss_max, mode}.
func boss_state() -> Dictionary:
	var c = g.crown
	if c == null:
		return {}
	var b = c.get("boss")
	var alive: bool = b != null and is_instance_valid(b)
	return {"stage": str(c.stage), "phase": int(c.phase()), "boss_hp": float(b.hp) if alive else 0.0,
		"boss_max": float(b.max_hp) if alive else 0.0, "mode": str(b.get("mode")) if alive else "", "twice_out": bool(c.twice_out)}


## Puts a whole weapon (get_data's form: [head, grip, pommel, seats, shots]) in player i's hand, as the forge would.
## False if the game would not take it.
func equip(i: int, data: Array) -> bool:
	if not SwingBuild.valid_data(data):
		return false
	g.builds[i].set_data(data)
	g.builds[i].changed.emit()
	g.tools.hold_weapon(i)
	return _same(g.builds[i].get_data(), data)


## The same weapon, but for empty seats the build added (the Geode Crystal gives a staff a seat more).
static func _same(a: Array, b: Array) -> bool:
	var x := a.duplicate(true)
	var y := b.duplicate(true)
	for d in [x, y]:
		if d.size() > 3 and d[3] is Array:
			while not (d[3] as Array).is_empty() and str(d[3][-1]) == "":
				(d[3] as Array).pop_back()
	return str(x) == str(y)


## Every weapon head a player can make or find, each as a whole weapon to test (batch 3, Darren: "Do boss run each
## with different obtainable weapon type, so can judge based on damage"): the anvil's three heads of each weapon in
## tin, copper and bronze; the three found heads of each weapon as a common (copper) and a rare (bronze) find with an
## even roll; the four unique parts. The other parts are plain: the same metal's made grip and pommel (bronze for a
## found or unique head), the gut string, that metal's arrows or crystal, and the weapon's starting rune in its first seat.
## [{name, kind, source ("made", "found", "unique"), metal, data}]
static func test_weapons() -> Array:
	var out: Array = []
	var rune := {"sword": "whirlwind", "bow": "volley", "hammer": "quake", "staff": "lance"}
	for kind in SwingBuild.WEAPON_ORDER:
		for metal in SwingBuild.CRAFT_METALS:
			for shape in SwingBuild.CRAFT_HEADS.get(kind, []):
				var head := SwingBuild.made_head(kind, metal, shape)
				var named := str(SwingBuild.part_entry(head).get("name", "%s %s" % [metal.capitalize(), _shape_name(shape)]))
				out.append({"name": named, "kind": kind, "source": "made", "metal": metal,
					"data": _whole(kind, head, metal, "", rune[kind])})
		for base in SwingBuild.BASE_ORDER:
			var b: Dictionary = SwingBuild.BASES[base]
			if str(b["kind"]) != kind or str(b["part"]) != "head":
				continue
			for pick in [["common", "copper"], ["rare", "bronze"]]:
				var id := SwingBuild.found_id(base, pick[0], pick[1], 0)
				out.append({"name": "%s (found %s)" % [str(b["name"]), pick[0]], "kind": kind, "source": "found", "metal": pick[1],
					"data": _whole(kind, id, pick[1], "", rune[kind])})
		out.append_array(_found_wholes(kind, rune[kind]))
		for u in SwingBuild.UNIQUE_PARTS:
			SwingBuild.know(u)
			if SwingBuild.heads_of(kind).has(u):
				out.append({"name": _shape_name(u) + " (unique)", "kind": kind, "source": "unique", "metal": "bronze",
					"data": _whole(kind, u, "bronze", "", rune[kind])})
			elif SwingBuild.ranged(kind) and SwingBuild.shots_of(kind).has(u):
				out.append({"name": _shape_name(u) + " (unique) on a bronze head", "kind": kind, "source": "unique", "metal": "bronze",
					"data": _whole(kind, SwingBuild.made_head(kind, "bronze", SwingBuild.CRAFT_HEADS[kind][0]), "bronze", u, rune[kind])})
	return out


## Whole found weapons (head, grip and pommel all found, bronze): "rare mid" (roll 0) and "epic high" (roll +10, the head
## of Might, the grip of Haste, the pommel of Fury), the grip the fast lean and the pommel crit, for each head base.
static func _found_wholes(kind: String, rune: String) -> Array:
	var grip := {"sword": "cliffbone_grip", "hammer": "goathorn_haft", "bow": "ptarmigan_grip", "staff": "goathorn_shaft"}
	var butt := {"sword": "slingstone_pommel", "hammer": "boulder_weight", "bow": "twisted_sinew", "staff": "ptarmigan_cap"}
	var out: Array = []
	for base in SwingBuild.BASE_ORDER:
		var bb: Dictionary = SwingBuild.BASES[base]
		if str(bb["kind"]) != kind or str(bb["part"]) != "head":
			continue
		for pick in [["rare", 0, "", "", "", "rare mid"], ["epic", 10, "damage", "quickened", "crit_damage", "epic high"]]:
			var h := SwingBuild.found_id(base, pick[0], "bronze", pick[1], pick[2])
			var g := SwingBuild.found_id(grip[kind], pick[0], "bronze", pick[1], pick[3])
			var u := SwingBuild.found_id(butt[kind], pick[0], "bronze", pick[1], pick[4])
			for id in [h, g, u]:
				SwingBuild.know(id)
			var seats := int(SwingBuild.grip_part(g)["slots"]) + int(SwingBuild.head_part(h)["slots"])
			var line: Array = [rune]
			for n in seats - 1:
				line.append("")
			var data: Array = [h, g, u, line]
			if SwingBuild.ranged(kind):
				data.append(SwingBuild.made_shot(kind, "bronze", "plain" if kind == "bow" else "point"))
			out.append({"name": "%s (%s)" % [str(bb["name"]), pick[5]], "kind": kind, "source": "found", "metal": "bronze",
				"data": data})
	return out


static func _shape_name(s: String) -> String:
	return s.replace("_", " ").capitalize()


static func _whole(kind: String, head: String, metal: String, shot: String, rune: String) -> Array:
	var grip := {"sword": "_grip", "bow": "_bow_grip", "hammer": "_haft", "staff": "_shaft"}
	var butt := {"sword": "_knob", "hammer": "_weight", "staff": "_cap"}
	var g_id: String = metal + grip[kind]
	var b_id: String = "gut_string" if kind == "bow" else metal + butt[kind]
	var seats := int(SwingBuild.grip_part(g_id)["slots"]) + int(SwingBuild.head_part(head)["slots"])
	var line: Array = [rune]
	for n in seats - 1:
		line.append("")
	var data: Array = [head, g_id, b_id, line]
	if SwingBuild.ranged(kind):
		data.append(shot if shot != "" else SwingBuild.made_shot(kind, metal, "plain" if kind == "bow" else "point"))
	return data
