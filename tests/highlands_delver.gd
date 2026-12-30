extends SceneTree
## Checks for the Delver's perks (delver.gd, ui/ore_page.gd): each perk asleep and awake, what forgetting it takes back,
## two players, the lists and the save.
##   godot --headless --path . --fixed-fps 60 -s tests/highlands_delver.gd [-- only=sense|vein|recall|anvil|laden|look|pockets|ore|two|saved]

const PlayerInput := preload("res://scripts/player_input.gd")
const Highlands := preload("res://scripts/highlands/highlands.gd")
const LandMap := preload("res://scripts/highlands/land_map.gd")
const LandLight := preload("res://scripts/highlands/land_light.gd")
const Delver := preload("res://scripts/highlands/delver.gd")
const Perks := preload("res://scripts/highlands/perks.gd")
const OrePage := preload("res://scripts/ui/ore_page.gd")
const Tools := preload("res://scripts/highlands/tools.gd")
const Make := preload("res://scripts/foes/make.gd")
const Threat := preload("res://scripts/foes/threat.gd")
const SwingBuild := preload("res://scripts/weapon/swing_build.gd")
const Sim := preload("res://scripts/sim.gd")
const Lab := preload("res://scripts/lab.gd")
const Save := preload("res://scripts/save.gd")

const WORLD := 424242
const TILE := 32.0

var fails := 0
var checks := 0
var only := ""


func _init() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("only="):
			only = a.substr(5)
	Save.root = "user://scratch_delver_checks"
	_run()


func _check(ok: bool, what: String) -> void:
	checks += 1
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok:
		fails += 1


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _game(players := 1, save := {}, who: Array = []):
	LandLight.fixed = 0.0
	LandLight.night = 0.0
	var g = Highlands.new()
	var inputs: Array = []
	for i in players:
		inputs.append(PlayerInput.make("script"))
	g.inputs = inputs
	g.world_seed = WORLD
	if not save.is_empty():
		save["seed"] = WORLD
	g.world_save = save
	g.with_foes = false
	if not who.is_empty():
		g.characters = who
	g.welcome = false
	g.with_events = false
	root.add_child(g)
	return g


func _end(g) -> void:
	root.remove_child(g)
	g.queue_free()
	await _frames(2)


## Player i has these perks, all awake.
func _perks(g, i: int, list: Array) -> void:
	g.levels.perks[i] = list.duplicate()
	g.levels.level = maxi(g.levels.level, list.size())


func _stand(p, at: Vector2) -> void:
	p.global_position = at
	p.velocity = Vector2.ZERO
	p.input.move = Vector2.ZERO
	p.reset_physics_interpolation()


## The nearest tile to `from` that `ok` says yes to.
func _find(from: Vector2i, far: int, ok: Callable) -> Vector2i:
	var best := Vector2i(-1, -1)
	var best_d := INF
	for y in range(-far, far + 1):
		for x in range(-far, far + 1):
			var t := from + Vector2i(x, y)
			if Vector2(x, y).length() < best_d and ok.call(t):
				best = t
				best_d = Vector2(x, y).length()
	return best


func _run() -> void:
	await _frames(2)
	for one in [["sense", _sense], ["vein", _vein], ["recall", _recall], ["anvil", _anvil], ["laden", _laden], ["look", _look], ["pockets", _pockets], ["ore", _ore], ["two", _two], ["saved", _saved]]:
		if only in ["", one[0]]:
			await one[1].call()
	LandLight.reset()
	print("%s  the Delver's perks: %d checks, %d failed" % ["PASS" if fails == 0 else "FAIL", checks, fails])
	quit(1 if fails > 0 else 0)


# --- Ore Sense -------------------------------------------------------------------------------------------------

func _sense() -> void:
	var g = _game()
	await _frames(4)
	var p = g.players[0]
	_check(Perks.TREE["delver"].all(func(id): return Perks.built(id)) and Perks.TREE["delver"][-1] == "ore_knowledge", "all eight of the Delver's perks can be learnt, Ore Knowledge the capstone")
	var chest := {}
	var hidden := {}
	for ch in g.loot.chests:
		if bool(ch["veiled"]):
			hidden = ch
		elif int(ch["state"]) == 0 and not bool(ch["store"]):
			chest = ch
	_stand(p, (Vector2(chest["plan"]["tile"]) + Vector2(3, 0)) * TILE)
	g.delver._sense_chests()
	var k: int = g.loot.chests.find(chest)
	_check(g.delver.sensed.is_empty(), "without Ore Sense nothing is sensed")
	_perks(g, 0, ["ore_sense"])
	g.delver._sense_chests()
	_check(k in g.delver.sensed, "with it a chest near you shimmers")
	chest["state"] = 2
	g.delver._sense_chests()
	_check(not k in g.delver.sensed, "not once it has been opened")
	chest["state"] = 0
	_stand(p, (Vector2(chest["plan"]["tile"]) + Vector2(25, 0)) * TILE)
	g.delver._sense_chests()
	_check(not k in g.delver.sensed, "nor from %d tiles off (it sees %d)" % [25, int(g.levels.ORE_SENSE_TILES)])
	_check(not hidden.is_empty(), "(this land has a hidden room)")
	if not hidden.is_empty():
		_stand(p, Vector2(hidden["plan"]["tile"]) * TILE)
		g.delver._sense_chests()
		_check(not g.loot.chests.find(hidden) in g.delver.sensed, "a hidden room's chest never does: that is Nib's and the rod's")
	await _end(g)


# --- Vein Breaker --------------------------------------------------------------------------------------------------

## A tile of ore with more of it touching it.
func _vein_at(g, kind := LandMap.TIN) -> Vector2i:
	return _find(g.map.mouth, 200, func(t):
		return g.map.inside(t.x, t.y) and g.map.kind(t.x, t.y) == kind and _touching(g, t).size() >= 2)


func _touching(g, t: Vector2i) -> Array:
	var out: Array = []
	for y in range(-1, 2):
		for x in range(-1, 2):
			var o := t + Vector2i(x, y)
			if o != t and g.map.inside(o.x, o.y) and g.map.kind(o.x, o.y) in [LandMap.TIN, LandMap.COPPER]:
				out.append(o)
	return out


## Player i's pickaxe breaks this tile, as a blow that is its last does.
func _break(g, i: int, t: Vector2i) -> void:
	var target := {"tile": t, "kind": g.map.kind(t.x, t.y), "fixed": false}
	g.tools._break(i, target, g.tools.gives_of(target))


func _vein() -> void:
	var g = _game()
	await _frames(4)
	var t := _vein_at(g)
	var by := _touching(g, t)
	var target := func(o): return {"tile": o, "kind": g.map.kind(o.x, o.y), "fixed": false}
	_stand(g.players[0], (Vector2(t) + Vector2(0.5, 0.5)) * TILE)
	var whole: float = g.tools.need_of(target.call(by[0]))
	_break(g, 0, by[-1])
	_check(g.delver.cracks.is_empty(), "without Vein Breaker the ore round a broken piece stays whole")
	_perks(g, 0, ["ore_sense", "vein_breaker"])
	by = _touching(g, t)
	_break(g, 0, t)
	_check(not by.is_empty() and by.all(func(o): return g.delver.cracked(o)), "with it the %d touching pieces are cracked" % by.size())
	_check(by.all(func(o): return g.map.is_rock(o.x, o.y)), "and still in the rock: the vein does not come out by itself")
	_check(is_equal_approx(g.tools.need_of(target.call(by[0])), whole * 0.5), "a cracked piece takes half the blows (%.1f of %.1f)" % [g.tools.need_of(target.call(by[0])), whole])
	g.tools.hands[0].tool = 0
	var full: Array = g.tools.plan(ceili(whole))
	_check(g.tools.length_for(g.tools.hands[0], target.call(by[0])) * float(g.tools.plan(g.tools.blows_for(g.tools.hands[0], target.call(by[0])))[0]) < float(full[0]) * float(full[1]), "and less time to mine")
	_check(g.delver.cracks.keys().all(func(k): return Vector2i(k % LandMap.SIZE, k / LandMap.SIZE) in by), "nothing but the ore touching it is")
	var seen: int = g.delver.crack_marks(0.0).size()
	_check(seen > 0 and g.delver.crack_marks(0.0).all(func(w): return g.tools.crack_of(int(w["target"]["kind"]), float(w["hits"]), float(w["need"])) != ""), "%d of them show their cracks" % seen)
	_perks(g, 0, ["ore_sense"])
	await _frames(3)
	_check(g.delver.cracks.is_empty() and is_equal_approx(g.tools.need_of(target.call(by[0])), whole), "the perk forgotten, the cracks close")
	await _through(g)
	await _end(g)


## A straight vein of `n` in deep rock, its first piece beside open ground dug for it: the tiles, the first one first.
func _straight(g, n: int) -> Array:
	var m = g.map
	var foot := _find(g.map.mouth + Vector2i(0, -20), 90, func(t):
		for y in range(-n - 2, 3):
			for x in range(-3, 4):
				var o: Vector2i = t + Vector2i(x, y)
				if not m.inside(o.x, o.y) or m.kind(o.x, o.y) != LandMap.ROCK or m.fixed(o.x, o.y) or m.is_granite(o.x, o.y):
					return false
		return true)
	m.dig(foot.x, foot.y)
	var out: Array = []
	for k in range(1, n + 1):
		out.append(foot + Vector2i(0, -k))
		m.kinds[(foot.y - k) * LandMap.SIZE + foot.x] = LandMap.TIN
	return out


## Player 0 walks no further and strikes up the vein until none of it is left: how many blows that took.
func _mine_out(g, vein: Array) -> int:
	var p = g.players[0]
	var h = g.tools.hands[0]
	var blows := 0
	var was: bool = h.struck
	g.tools.hold_tool(0, "pickaxe")
	p.input.stick_aim = Vector2.UP
	_stand(p, (Vector2(vein[0]) + Vector2(0.5, 1.5)) * TILE)
	await _frames(4)
	p.input.attack_held = true
	for k in 1500:
		var next := vein.filter(func(t): return g.map.is_rock(t.x, t.y))
		if next.is_empty():
			break
		_stand(p, (Vector2(next[0]) + Vector2(0.5, 1.5)) * TILE)
		await _frames(1)
		if h.struck and not was:
			blows += 1
		was = h.struck
	p.input.attack_held = false
	await _frames(70)
	return blows if vein.all(func(t): return not g.map.is_rock(t.x, t.y)) else -1


## One blow up at the vein's first piece: did it break?
func _one_blow(g, vein: Array) -> bool:
	var p = g.players[0]
	var h = g.tools.hands[0]
	g.tools.hold_tool(0, "pickaxe")
	p.input.stick_aim = Vector2.UP
	_stand(p, (Vector2(vein[0]) + Vector2(0.5, 1.5)) * TILE)
	await _frames(4)
	p.input.attack_held = true
	for k in 200:
		await _frames(1)
		if h.struck:
			break
	p.input.attack_held = false
	await _frames(70)
	return not g.map.is_rock(vein[0].x, vein[0].y)


## THE BLOW GOES ON (tools.gd `_go_on`, version 162): a bronze pickaxe breaks whole ore in one blow, so for it cracked
## ore comes out two pieces to a blow; no other pickaxe does that, nor one without the perk.
func _through(g) -> void:
	var hand = g.tools.hands[0]
	var got := {}
	for row in [["bronze", false], ["bronze", true], ["copper", true], ["basic", true]]:
		hand.belt["pickaxe"] = row[0]
		_perks(g, 0, ["ore_sense", "vein_breaker"] if row[1] else ["ore_sense"])
		var vein := _straight(g, 5)
		var had: int = g.tools.bag_of(0).count("tin_ore")
		got[row] = await _mine_out(g, vein)
		_check(g.tools.bag_of(0).count("tin_ore") == had + 5, "a vein of five gives its five ore (%s, %s)" % [row[0], "cracked" if row[1] else "whole"])
	_check(got[["bronze", false]] == 5, "a bronze pickaxe takes five whole pieces in five blows (%s)" % str(got))
	_check(got[["bronze", true]] == 3, "with Vein Breaker the first in one and the cracked ones two to a blow: half the blows, as the perk says")
	_check(got[["copper", true]] == 5 and got[["basic", true]] == 6, "a lesser pickaxe's blow stops where it lands: copper 1 slow swing and 4 quick, basic 2 and 4")
	# Ore struck once whole and then cracked: what that first blow did does not carry a copper one on (version 163).
	for make in ["copper", "bronze"]:
		hand.belt["pickaxe"] = make
		_perks(g, 0, ["ore_sense", "vein_breaker"])
		var two := _straight(g, 2)
		for t in two:
			g.delver.cracks[Delver.key(t)] = 0
		var struck := {"tile": two[0], "kind": LandMap.TIN, "fixed": false}
		g.tools.wear[g.tools._wear_key(struck)] = {"hits": 2.0, "at": g.tools.clock, "need": 3.0, "target": struck}
		_check(await _one_blow(g, two), "a %s blow breaks ore that was struck once whole and then cracked" % make)
		_check(g.map.is_rock(two[1].x, two[1].y) == (make == "copper"), "and %s" % ("stops there" if make == "copper" else "goes on to the next"))
	# Never a third. With no room for it the ore lies on the ground (Darren, 29 December).
	hand.belt["pickaxe"] = "bronze"
	_perks(g, 0, ["ore_sense", "vein_breaker"])
	var vein := _straight(g, 4)
	for t in vein:
		g.delver.cracks[Delver.key(t)] = 0
	g.tools._go_on(0, vein[0], 99.0)
	_check(vein.filter(func(t): return not g.map.is_rock(t.x, t.y)) == [vein[1]], "however strong the blow, it goes on to one more piece and never a third")
	var bag = g.tools.bag_of(0)
	bag.slots.clear()
	bag.add("stone", 99 * 200)
	g.tools._go_on(0, vein[1], 99.0)
	_check(not g.map.is_rock(vein[2].x, vein[2].y) and str(g.loot.drops.data()).contains("_ore"), "with no room for the ore it lies on the ground (%s)" % str(g.loot.drops.data()))
	bag.slots.clear()


# --- Recall --------------------------------------------------------------------------------------------------------

## Somewhere open with nothing to use in reach.
func _open_spot(g) -> Vector2:
	var t := _find(g.map.mouth + Vector2i(0, 14), 60, func(t):
		for y in range(-2, 3):
			for x in range(-2, 3):
				if not g.homes.open(t + Vector2i(x, y)) or g.homes.why_not("chair", t + Vector2i(x, y)) != "":
					return false
		var at := (Vector2(t) + Vector2(0.5, 0.5)) * TILE
		return g.interactables.all(func(it): return at.distance_to(it["at"]) > float(it["radius"]) + 60.0))
	return (Vector2(t) + Vector2(0.5, 0.5)) * TILE


## Player i holds Use for `n` ticks.
func _hold(g, i: int, n: int) -> void:
	var inp = g.players[i].input
	inp.interact_pressed = true
	inp.interact_held = true
	await _frames(1)
	inp.interact_pressed = false
	await _frames(n - 1)
	inp.interact_held = false
	await _frames(1)


func _recall() -> void:
	var g = _game()
	await _frames(4)
	var p = g.players[0]
	var purse = g.loot.purses[0]
	_stand(p, _open_spot(g))
	await _frames(3)
	purse.memory = 50
	await _hold(g, 0, 200)
	_check(purse.memory == 50, "without Recall holding Use sends nothing")
	_perks(g, 0, ["ore_sense", "recall"])
	g.levels.banked = 0.0
	await _hold(g, 0, 150)
	_check(purse.memory == 50, "nor does letting go before 3 seconds")
	await _hold(g, 0, 183)
	_check(purse.memory == 0 and is_equal_approx(g.levels.banked, 40.0), "3 seconds send it to the forge, a fifth lost (50 carried, %d banked)" % int(g.levels.banked))
	purse.memory = 50
	p.input.interact_held = true
	p.input.interact_pressed = true
	await _frames(1)
	p.input.interact_pressed = false
	await _frames(100)
	p.input.move = Vector2.RIGHT
	await _frames(3)
	p.input.move = Vector2.ZERO
	await _frames(120)
	p.input.interact_held = false
	await _frames(2)
	_check(purse.memory == 50, "walking stops it")
	p.input.interact_held = true
	p.input.interact_pressed = true
	await _frames(1)
	p.input.interact_pressed = false
	await _frames(100)
	g.gear.struck(p, null)
	await _frames(100)
	p.input.interact_held = false
	await _frames(2)
	_check(purse.memory == 50, "and so does being hit")
	_check(g.delver._may_call(0) == false, "(Use is not held)")
	var need: float = g.levels.need(g.levels.level)
	purse.memory = ceili(need * 2.0)
	g.levels.banked = 0.0
	var lv: int = g.levels.level
	g.delver.send(0)
	_check(g.levels.level > lv, "it can raise the squad a level, as pouring at the forge does")
	g.levels.level = g.levels.LEVEL_CAP - 1
	g.levels.banked = 0.0
	need = g.levels.need(g.levels.level)
	purse.memory = ceili(need) * 3
	var had: int = purse.memory
	var got: Dictionary = g.delver.send(0)
	_check(g.levels.level == g.levels.LEVEL_CAP and purse.memory == had - int(got["sent"]) - int(got["lost"]) and absf(float(got["lost"]) - float(got["sent"]) * 0.25) <= 1.0,
		"at the last level what the forge has no room for stays on you whole (%d of %d)" % [purse.memory, had])
	had = purse.memory
	await _hold(g, 0, 200)
	_check(purse.memory == had and "all it can" in str(g.loot.said), "and after it nothing is sent, and it says why")
	purse.memory = 0
	g.levels.level = 5
	await _hold(g, 0, 60)
	_check("no Memory" in str(g.loot.said), "nor with nothing on you")
	g.loot.said = ""
	await _hold(g, 0, 6)
	_check(g.loot.said == "", "(a tap of Use says nothing)")
	await _end(g)


# --- Field Anvil ------------------------------------------------------------------------------------------------------

func _anvil() -> void:
	var g = _game(1, {}, [{"id": "ann", "name": "Ann"}])
	await _frames(4)
	var p = g.players[0]
	_stand(p, _open_spot(g))
	await _frames(2)
	_check(not "field_anvil" in g.stations.keys_for("hand", 0), "without the perk the by-hand list has no Field Anvil")
	_check(g.stations.make(0, "field_anvil") != "", "and it cannot be made")
	_perks(g, 0, ["ore_sense", "vein_breaker", "field_anvil"])
	_check("field_anvil" in g.stations.keys_for("hand", 0) and g.stations.name_of("field_anvil") == "Field Anvil", "with it, it is in the list made by hand with the Builder's Tool")
	g.stations.open(0, "hand")
	g.stations.screen.row = g.stations.screen.keys().find("field_anvil")
	g.stations.screen.confirm()
	_check(g.delver.anvil_of(0) is Vector2i and not g.stations.screen.is_open, "picked, it stands and the list shuts")
	var t = g.delver.anvil_of(0)
	_check(t is Vector2i and g.delver.stands(t) and g.foes.nav.blocked.has(g.homes.key(t)), "a piece on the land that enemies go round")
	_check(Vector2(t - g.homes.tile_of(p.global_position)).length() <= 3.0 and not Rect2(Vector2(t) * TILE, Vector2(TILE, TILE)).has_point(p.global_position + Vector2(0, 8)), "by the player, not on them")
	var bag = g.tools.bag_of(0)
	var before := str(bag.data())
	_stand(p, _open_spot(g) + Vector2(0, 0))
	g.homes.aim_at[0] = t + Vector2i(1, 1)
	_check(g.delver.set_up(0) == "" and g.delver.anvil_of(0) != t and not g.delver.stands(t), "set up again it moves: there is only the one")
	g.homes.aim_at.clear()
	t = g.delver.anvil_of(0)
	_stand(p, g.delver._middle(t) + Vector2(0, 30))
	await _frames(3)
	_check(g.delver._near(0) == t and p.interact_ready, "you can use it standing by it")
	g.delver.use(0)
	_check(g.build_menu.is_open and not g.hall.is_open, "it opens weapons and runes")
	g.build_menu.close()
	await _frames(3)
	_perks(g, 0, ["ore_sense", "vein_breaker", "field_anvil", "laden", "second_look", "deep_pockets", "ore_knowledge"])
	g.delver.use(0)
	_check(g.hall.is_open and g.hall.view == "ore" and str(OrePage.rows(g.hall)[0]["do"]) == "weapons", "with Ore Knowledge it asks which: weapons and runes, or your ore")
	g.hall.confirm()
	_check(g.build_menu.is_open and not g.hall.is_open, "(weapons and runes go on to the forge's own screen)")
	g.build_menu.close()
	await _frames(3)
	g.delver.use(0)
	g.hall.go_back()
	_check(not g.hall.is_open, "back leaves: there is no forge behind it")
	await _frames(3)
	g.homes.take_down({"what": "thing", "k": g.homes.key(t), "tile": t}, 0)
	await _frames(2)
	_check(g.delver.anvil_of(0) == null and str(bag.data()) == before and not g.foes.nav.blocked.has(g.homes.key(t)), "taken down with the Builder's Tool it is gone, and gives nothing")
	_check(g.loot.drops.lying.all(func(d): return str(d["item"]) != "field_anvil"), "not on the ground either")
	g.delver.set_up(0)
	t = g.delver.anvil_of(0)
	_perks(g, 0, ["ore_sense"])
	await _frames(2)
	_check(t is Vector2i and g.delver.anvil_of(0) == null and not g.delver.stands(t), "the perk forgotten, it goes")
	await _no_anvil(g)
	await _end(g)


## Where it cannot stand, the list says why (version 162).
func _no_anvil(g) -> void:
	var p = g.players[0]
	_perks(g, 0, ["ore_sense", "vein_breaker", "field_anvil"])
	var yard: Rect2i = g.crown_plan["yard"]
	var inside := _find(yard.get_center(), 60, func(t): return yard.has_point(t) and g.homes.open(t))
	_stand(p, (Vector2(inside) + Vector2(0.5, 0.5)) * TILE)
	_check(g.stations.why_not(0, "field_anvil") == "Not in the Scrapyard." and g.stations.make(0, "field_anvil") == "Not in the Scrapyard.", "in the Scrapyard it says so (%s)" % g.stations.why_not(0, "field_anvil"))
	g.stations.open(0, "hand")
	_check(g.stations.screen.mark_of("field_anvil")[0] == "not here", "and its slip says \"not here\" at its foot, where it said nothing")
	g.stations.screen.close()
	await _frames(3)
	# Ground a place keeps, and the cave's door: the same tiles, kept for the check.
	_stand(p, _open_spot(g))
	var here: Vector2i = g.homes.tile_of(p.global_position)
	_check(g.delver.why_no_anvil(0) == "", "(it can stand here)")
	var kept: Array = g.map.keeps.duplicate()
	g.map.keeps.append(Rect2i(here - Vector2i(5, 5), Vector2i(11, 11)))
	_check(g.delver.why_no_anvil(0) == "Nothing can be built on this ground.", "on ground a place keeps it says that nothing can be built there")
	g.map.keeps = kept
	_stand(p, (Vector2(g.map.mouth) + Vector2(0.5, 1.5)) * TILE)
	var door: String = g.delver.why_no_anvil(0)
	_check(door in ["", "Not in front of the cave's door."], "in the cave's doorway it goes to one side, or says it is the door (%s)" % door)
	# Hemmed in: by rock, then by things.
	var pocket: Vector2i = _straight(g, 1)[0] + Vector2i(0, 1)
	_stand(p, (Vector2(pocket) + Vector2(0.5, 0.5)) * TILE)
	_check(g.delver.why_no_anvil(0) == "Something is in the way. Step into the open.", "in a hole just big enough for you, you are in the way (%s)" % g.delver.why_no_anvil(0))
	_stand(p, _open_spot(g))
	here = g.homes.tile_of(p.global_position)
	for y in range(-6, 7):
		for x in range(-6, 7):
			g.homes.standers[g.homes.key(here + Vector2i(x, y))] = 1
	_check(g.delver.why_no_anvil(0) == "Something is in the way. Step into the open.", "with things all round you it says to step into the open")


# --- Laden ---------------------------------------------------------------------------------------------------------------

func _laden() -> void:
	var g = _game()
	await _frames(4)
	var purse = g.loot.purses[0]
	purse.memory = 5000
	_check(g.delver.laden(0) == 0.0, "without Laden Memory is no weight behind a blow")
	_perks(g, 0, ["ore_sense", "vein_breaker", "laden"])
	var need: float = g.levels.need(g.levels.level)
	purse.memory = 0
	_check(g.delver.laden(0) == 0.0, "nor with none on you")
	purse.memory = roundi(need * 0.5)
	_check(absf(g.delver.laden(0) - 0.05) < 0.001, "half a level's worth: 5%% harder (%.3f)" % g.delver.laden(0))
	purse.memory = roundi(need * 4.0)
	_check(is_equal_approx(g.delver.laden(0), 0.10), "a whole one's or more: 10%, and no more")
	_check(is_equal_approx(g.levels.more(g.players[0], null), 0.10), "it is one of the damage perks that add up, a fifth at the most together")
	g.levels.level = g.levels.LEVEL_CAP
	_check(is_equal_approx(g.delver.laden(0), clampf(need * 4.0 / g.levels.need(g.levels.LEVEL_CAP - 1), 0.0, 1.0) * 0.10), "at the last level it goes by the last one's worth")
	await _end(g)


# --- Second Look ------------------------------------------------------------------------------------------------------------

func _look() -> void:
	var base := str(SwingBuild.BASE_ORDER[0])
	var low := SwingBuild.found_id(base, "common", "tin", 9)
	var high := SwingBuild.found_id(base, "common", "copper", -9)
	var rare := SwingBuild.found_id(base, "rare", "bronze", -10)
	var more := SwingBuild.found_id(base, "rare", "bronze", 4)
	_check(Delver.better(low, rare) == rare and Delver.better(rare, low) == rare, "the higher rarity wins, whatever was rolled")
	_check(Delver.better(rare, more) == more and Delver.better(more, rare) == more, "of the same one, the stronger roll")
	_check(Delver.better(low, high) == high, "(a common copper one is stronger than a common tin one)")
	var g = _game(2)
	await _frames(4)
	_perks(g, 0, ["ore_sense", "recall", "second_look"])
	var spot := _open_spot(g)
	var e = Make.make("goblin", true)
	g.world.add_child(e)
	e.global_position = spot
	await _frames(1)
	var asked := func() -> bool: return _rolled(g, e, low)
	Threat.dealer = g.players[1]
	e._apply_damage(1.0, false, Color.WHITE)
	_check(e.threat.hurt_by.has(1) and not e.threat.hurt_by.has(0), "an enemy remembers who has hurt it")
	_check(not asked.call(), "one the Delver has not touched drops what it rolled")
	Threat.dealer = g.players[0]
	e._apply_damage(1.0, false, Color.WHITE)
	e.threat.wipe()
	_check(asked.call(), "one the Delver has hurt is rolled twice, though somebody else fells it and whatever it forgets")
	var better := 0
	var worse := 0
	for k in 60:
		var got: String = g.delver.second_look(e, more, "elite")
		better += 1 if got != more else 0
		worse += 1 if Delver.better(got, more) != got else 0
	_check(worse == 0 and better > 0 and better < 60, "never a worse one (%d of 60 were better)" % better)
	_perks(g, 0, ["ore_sense"])
	_check(not asked.call(), "the perk forgotten, one roll")
	Threat.dealer = null
	await _end(g)


## Did second_look throw the shared dice? (The next chance is another than without it.)
func _rolled(g, e, part: String) -> bool:
	Sim.rng.seed = 77
	var plain := Sim.chance()
	Sim.rng.seed = 77
	g.delver.second_look(e, part, "elite")
	return not is_equal_approx(Sim.chance(), plain)


# --- Deep Pockets ------------------------------------------------------------------------------------------------------------

func _pockets() -> void:
	var g = _game()
	await _frames(4)
	var size: Vector2i = g.gear.size_of(0)
	_perks(g, 0, ["ore_sense", "vein_breaker", "laden", "deep_pockets"])
	_check(g.gear.size_of(0) == size + Vector2i(0, 1), "one row more in the satchel (%d by %d)" % [size.x, size.y + 1])
	var id := "hearthstone_pebble"
	var bag = g.tools.bag_of(0)
	bag.add(id, 1)
	_check(g.gear.wear(0, id, 0, size.y, 0) and g.gear.has(0, id), "an accessory works in it")
	while bag.add("stone", 1) > 0:
		pass
	_perks(g, 0, ["ore_sense"])
	await _frames(3)
	_check(g.gear.size_of(0) == size and not g.gear.has(0, id) and bag.count(id) == 1, "the perk forgotten, the row shuts and what was in it is in the inventory, even a full one")
	await _end(g)


# --- Ore Knowledge --------------------------------------------------------------------------------------------------------------

func _ore() -> void:
	var g = _game()
	await _frames(4)
	var p = g.players[0]
	var t := _vein_at(g)
	_check((g.delver.learnt[0] as Array).is_empty(), "a new character has mined nothing")
	_break(g, 0, t)
	_check(g.delver.learnt[0] == ["tin"], "tin mined is tin known, before there is any perk")
	_check(g.delver.pick(0, "tin") != "", "but it is no use without the capstone")
	var speed: float = p._speed()
	var crit: float = p._gift("crit")
	_perks(g, 0, ["ore_sense", "vein_breaker", "field_anvil", "laden", "second_look", "deep_pockets", "ore_knowledge"])
	_check(is_equal_approx(p._speed(), speed), "with the capstone and nothing picked, nothing yet")
	g.hall.open(0)
	_check(OrePage.ROW in g.hall.rows() and OrePage.to_do(g.hall) and OrePage.right(g.hall) == "Pick a bonus", "the forge has a row for it and says there is one to pick")
	g.hall.row = g.hall.rows().find(OrePage.ROW)
	g.hall.confirm()
	var rows: Array = OrePage.rows(g.hall)
	_check(g.hall.view == "ore" and rows.size() == Delver.ORES.size() and str(rows[0]["text"]) == "Tin: 5% quicker attacks" and str(rows[1]["do"]) == "unknown", "its page lists every ore, and what the ones you know give")
	g.hall.blank_row = 1
	g.hall.confirm()
	_check(g.delver.chosen[0] == "" and "Mine some first" in g.hall.note, "copper has to be mined first")
	g.hall.blank_row = 0
	g.hall.confirm()
	_check(g.delver.chosen[0] == "tin" and is_equal_approx(p._speed(), speed * 1.05), "tin picked: attacks 5% quicker")
	g.hall.go_back()
	_check(g.hall.view == "hall", "back goes to the forge's rows")
	g.hall.close()
	g.delver.mined(0, t, LandMap.COPPER)
	_check(g.delver.pick(0, "copper") == "" and is_equal_approx(p._gift("crit"), crit + 0.05) and is_equal_approx(p._speed(), speed), "copper instead: 5% more crit chance, and tin's is gone")
	_check(g.tools.bag_of(0).count("copper_ore") == 0, "(it uses up no ore)")
	_perks(g, 0, ["ore_sense"])
	_check(is_equal_approx(p._gift("crit"), crit) and g.delver.learnt[0] == ["tin", "copper"], "the perk forgotten, the bonus stops, and what you know you know")
	for r in Delver.ORES:
		_check(Lab.SCRIPTS.has("delver") and g.delver.worth(str(r["id"])) > 0.0 and g.delver.words(str(r["id"])).length() > 4, "%s: a number the lab can move, and words" % str(r["name"]))
	await _end(g)


# --- Two players ------------------------------------------------------------------------------------------------------------------

func _two() -> void:
	var g = _game(2, {}, [{"id": "ann", "name": "Ann"}, {"id": "bo", "name": "Bo"}])
	await _frames(4)
	_perks(g, 0, ["ore_sense", "vein_breaker", "field_anvil", "ore_knowledge"])
	var t := _vein_at(g)
	_break(g, 0, t)
	_check(not g.delver.cracks.is_empty() and g.delver.learnt[1].is_empty() and g.delver.learnt[0] == ["tin"], "what one mines the other has not learnt")
	var o: Vector2i = _touching(g, t)[0]
	_check(g.tools.need_of({"tile": o, "kind": g.map.kind(o.x, o.y)}) < float(Tools.NEED["tin"]), "but the ore one cracked is cracked for both")
	_break(g, 1, o)
	_check(g.delver.cracks.values().all(func(i): return i == 0), "the friend's own pickaxe cracks nothing")
	var spot := _open_spot(g)
	_stand(g.players[0], spot)
	_stand(g.players[1], spot + Vector2(64, 0))
	_check(g.delver.set_up(0) == "" and g.delver.anvil_of(1) == null, "one Delver sets up an anvil")
	_stand(g.players[1], g.delver._middle(g.delver.anvil_of(0)) + Vector2(0, 30))
	await _frames(3)
	_check(g.players[1].interact_ready, "the friend can use it")
	g.delver.use(1)
	_check(g.build_menu.is_open and g.players[1].with_spirit, "and has weapons and runes at it")
	g.build_menu.close()
	_perks(g, 1, ["ore_sense", "vein_breaker", "field_anvil"])
	_stand(g.players[1], spot + Vector2(-64, 32))
	_check(g.delver.set_up(1) == "" and g.delver.anvils.size() == 2, "two Delvers, two anvils")
	g.levels.perks[0] = ["ore_sense"]
	await _frames(2)
	_check(g.delver.anvil_of(0) == null and g.delver.anvil_of(1) != null and g.delver.cracks.is_empty(), "one forgets the perk: only their own goes")
	g.loot.purses[0].memory = 100
	g.loot.purses[1].memory = 100
	g.levels.banked = 0.0
	g.delver.send(1)
	_check(g.loot.purses[0].memory == 100 and g.loot.purses[1].memory == 0 and is_equal_approx(g.levels.banked, 40.0), "a Recall sends the Delver's own Memory, their share of the squad's meter")
	_check(g.net_state().size() > 0 and not g.delver.net_state().is_empty(), "both computers compare it")
	await _end(g)


# --- Saved -------------------------------------------------------------------------------------------------------------------------

func _saved() -> void:
	var g = _game(1, {}, [{"id": "ann", "name": "Ann"}])
	await _frames(4)
	_perks(g, 0, ["ore_sense", "vein_breaker", "field_anvil", "laden", "second_look", "deep_pockets", "ore_knowledge"])
	g.delver.learnt[0] = ["tin"]
	g.delver.pick(0, "tin")
	_stand(g.players[0], _open_spot(g))
	g.delver.set_up(0)
	var t = g.delver.anvil_of(0)
	var c: Dictionary = JSON.parse_string(JSON.stringify(g._character_now(0)))
	var w: Dictionary = JSON.parse_string(JSON.stringify(g._world_now()))
	await _end(g)
	g = _game(1, w.duplicate(true), [c.duplicate(true)])
	await _frames(4)
	_check(g.delver.learnt[0] == ["tin"] and g.delver.chosen[0] == "tin", "what is known and what was picked come back with the character")
	_check(t is Vector2i and g.delver.anvil_of(0) == t and g.delver.stands(t), "and the anvil with the world")
	await _end(g)
	var bo := {"id": "bo", "name": "Bo"}
	g = _game(1, w.duplicate(true), [bo])
	await _frames(4)
	_check(g.delver.stands(t) and g.delver._near(0) == null and g.delver.anvils.has("ann"), "somebody else in that world finds it standing")
	await _end(g)
	var less := c.duplicate(true)
	less["perks"] = ["ore_sense"]
	g = _game(1, w.duplicate(true), [less])
	await _frames(4)
	_check(not g.delver.stands(t), "its Delver back without the perk: it goes")
	await _end(g)
	var lost := w.duplicate(true)
	lost.erase("field_anvils")
	g = _game(1, lost, [c.duplicate(true)])
	await _frames(4)
	_check(not g.delver.stands(t), "one nobody owns is taken off the land")
	# Older characters: what they hold says what they have mined.
	for one in [["nothing but what everybody starts with", {}, []], ["copper ore in the inventory", {"item": "copper_ore"}, ["copper"]], ["a tin pickaxe", {"belt": "tin"}, ["tin"]], ["a bronze pickaxe", {"belt": "bronze"}, ["tin", "copper"]],
			["copper armour", {"item": "copper_helm"}, ["copper"]], ["a copper part made at the anvil", {"part": "copper"}, ["copper"]]]:
		var made: Dictionary = one[1]
		g.tools.bag_of(0).slots = []
		g.tools.hands[0].belt["pickaxe"] = str(made.get("belt", "basic"))
		g.owned[0] = SwingBuild.kit_owned(SwingBuild.TIN_KIT)
		if made.has("item"):
			g.tools.bag_of(0).add(str(made["item"]), 1)
		if made.has("part"):
			g.owned[0].append(SwingBuild.made_head("sword", "copper", str(SwingBuild.CRAFT_HEADS["sword"][0])))
		g.delver.set_data(0, {})
		_check(g.delver.learnt[0] == one[2], "an older character with %s: %s" % [one[0], str(g.delver.learnt[0])])
	await _end(g)
