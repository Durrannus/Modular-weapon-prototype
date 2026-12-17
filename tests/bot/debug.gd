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
