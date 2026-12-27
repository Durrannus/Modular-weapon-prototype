extends SceneTree
## Checks for the keepers' finds (version 110): the Split thread on each of the 23 runes it works on (run in the
## arena with a scripted player, each rune fired as the game fires it, once without Split and once with), the Cliffstone
## Limbs (Volley fires boulders, and they split), and where the finds lie in the Highlands and how a
## character takes one.
##   godot --headless --path . --fixed-fps 60 -s tests/split_thread.gd

const EnemyScript := preload("res://scripts/enemy.gd")
const SwingBuild := preload("res://scripts/weapon/swing_build.gd")
const RuneFx := preload("res://scripts/fx/rune_fx.gd")
const Lab := preload("res://scripts/lab.gd")
const Words := preload("res://scripts/fx/words.gd")
const ArrowScript := preload("res://scripts/arrow.gd")
const Art := preload("res://scripts/art.gd")
const WorldGen := preload("res://scripts/highlands/world_gen.gd")
const LandMap := preload("res://scripts/highlands/land_map.gd")
const WholeLand := preload("res://scripts/highlands/whole_land.gd")
const WatchpostPlan := preload("res://scripts/highlands/watchpost_plan.gd")
const FoePlan := preload("res://scripts/highlands/foe_plan.gd")
const LootPlan := preload("res://scripts/highlands/loot_plan.gd")
const FolkPlan := preload("res://scripts/highlands/folk_plan.gd")
const Finds := preload("res://scripts/highlands/finds.gd")

const SWORD := ["iron_broadsword", "wrapped_grip", "plain_pommel"]
const BOW := ["iron_shortbow", "wrapped_bow_grip", "plain_string"]
const HAMMER := ["iron_maul", "bound_haft", "plain_weight"]
const STAFF := ["iron_apprentice", "carved_shaft", "plain_cap"]
const RUNES := {
	"sword": ["shockwave", "shards", "leap", "weak_point", "whirlwind"],
	"bow": ["pierce", "ricochet", "steady_aim", "volley", "snipe", "arrow_rain"],
	"hammer": ["momentum", "stagger", "aftershock", "quake", "bulwark", "hook"],
	"staff": ["orbit", "chain", "overflow", "nova", "lance", "spectre"],
}
const HOME := Vector2(900, 560)      # the middle of the arena's room, far from every wall

var m
var p
var fails := 0
var made: Array = []


## A stand-in for the Highlands scene, as much of it as the finds use.
class FakeGame extends Node2D:
	var owned = [[]]
	var interactables: Array = []
	var loot = null
	var saved := 0

	func save_now() -> void:
		saved += 1


class FakeLoot extends RefCounted:
	var said: Array = []

	func say(line: String) -> void:
		said.append(line)


func _init() -> void:
	m = load("res://scripts/main.gd").new()
	root.add_child(m)
	_run()


func _check(ok: bool, what: String) -> void:
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok:
		fails += 1


func _near(a: float, b: float, slack := 0.01) -> bool:
	return absf(a - b) <= slack


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


## A slime that stands where it's put (from the player) and can't be killed or shoved. `stuns`: it can be stunned.
func _slime(offset: Vector2, stuns := false):
	var e = EnemyScript.new()
	e.kind = "slime"
	e.position = p.global_position + offset
	m.world.add_child(e)
	e.max_hp = 500000.0
	e.hp = 500000.0
	e.speed = 0.0
	e.contact_damage = 0.0
	e.knock_resist = 0.001 if stuns else 0.0
	made.append(e)
	return e


func _lost(e) -> float:
	return e.max_hp - e.hp


func _clear() -> void:
	for e in made:
		if is_instance_valid(e):
			e.queue_free()
	made.clear()
	for c in p.get_parent().get_children():
		if c.get_script() == ArrowScript:
			c.queue_free()
	await _frames(2)


## Puts this weapon in the hand: `base` (its three parts), these fittings bottom to top, and `tail` (arrows, a crystal).
func _arm(base: Array, line: Array, tail := "") -> void:
	await _clear()
	var l := line.duplicate()
	while l.size() < 4:
		l.append("")
	var data: Array = base.duplicate()
	data.append(l)
	if tail != "":
		data.append(tail)
	m.build.set_data(data)
	m.build.changed.emit()
	p.input.move = Vector2.ZERO
	p.input.attack_held = false
	p.input.attack_pressed = false
	p.input.dash_pressed = false
	p.input.ability_held = [false, false, false]
	p.input.ability_pressed = [false, false, false]
	p.input.stick_aim = Vector2.RIGHT
	p._reset_combo()
	await _frames(30)
	p._reset_combo()
	p.global_position = HOME
	p.reset_physics_interpolation()
	p.aim_dir = Vector2.RIGHT
	p.dodge_charges = 1
	p.ability_charge = [1.0, 1.0, 1.0]
	p.ability_wait = [0.0, 0.0, 0.0]
	p.hp = p.max_hp
	p.invuln = 0.0
	p.mana = SwingBuild.MANA
	p.rains.clear()
	p.rumbles.clear()
	p.quakes.clear()
	p.orbs.clear()
	p.split_later.clear()
	p.weak_marks.clear()
	await _frames(2)
	p.weapon["crit"] = 0.0
	p.aim_dir = Vector2.RIGHT


func _sword(rune: String, split: bool) -> void:
	await _arm(SWORD, (["split", rune] if split else [rune]))


func _bow(rune: String, split: bool, limbs := "iron_shortbow") -> void:
	await _arm([limbs, BOW[1], BOW[2]], (["split", rune] if split else [rune]), "iron_arrows")


func _hammer(rune: String, split: bool) -> void:
	await _arm(HAMMER, (["split", rune] if split else [rune]))


func _staff(rune: String, split: bool) -> void:
	await _arm(STAFF, (["split", rune] if split else [rune]), "iron_crystal")


## What fires the rune in seat `effect`, as the game hands it on: once, at full size and strength.
func _q(extra := {}) -> Dictionary:
	var q := {"effect": 0, "ghost": false, "merged": [], "size": 1.0, "power": 1.0, "hits": [], "nth": 0,
		"where": p.global_position + Vector2(60, 0), "held": false}
	q.merge(extra, true)
	return q


## The rune effects of this kind on screen now.
func _fx(kind: String) -> Array:
	var out: Array = []
	for c in p._fx_root().get_children():
		if c.get_script() == RuneFx and c.kind == kind and not c.is_queued_for_deletion():
			out.append(c)
	return out


func _new(now: Array, before: Array) -> Array:
	var out: Array = []
	for c in now:
		if not (c in before):
			out.append(c)
	return out


## The player's arrows and bolts in flight (`rune`: only a rune's own; "*": all).
func _arrows(rune := "*") -> Array:
	var out: Array = []
	for c in p.get_parent().get_children():
		if c.get_script() == ArrowScript and not c.is_queued_for_deletion() and (rune == "*" or c.rune == rune):
			out.append(c)
	return out


## Watches `frames` ticks and gathers every new thing `find` turns up.
func _gather(find: Callable, frames: int) -> Array:
	var seen: Array = find.call()
	var out: Array = []
	for i in frames:
		await _frames(1)
		for c in find.call():
			if not (c in seen) and not (c in out):
				out.append(c)
	return out


func _angles(things: Array) -> Array:
	var out: Array = []
	for t in things:
		out.append(roundi(rad_to_deg((t.dir as Vector2).angle())))
	out.sort()
	return out


func _run() -> void:
	await process_frame
	await _frames(5)
	p = m.player
	p.input.kind = "script"
	m.spawning = false
	m.min_hp = 100.0
	m.invincible = false       # (the arena starts with nobody hurt: Bulwark's checks need hits that land)
	for e in get_nodes_in_group("enemies"):
		e.queue_free()
	await _frames(5)
	p.auto_respawn = true
	p.global_position = HOME
	p.reset_physics_interpolation()
	await _frames(2)

	_rules()
	_readable()
	await _no_words()
	await _sword_runes()
	await _bow_runes()
	await _hammer_runes()
	await _staff_runes()
	await _shale()
	await _finds()

	print("")
	print("ALL PASSED" if fails == 0 else "%d FAILED" % fails)
	quit(1 if fails > 0 else 0)


# --- Read on bright grass (version 112) ------------------------------------------------------------------------------

## Split's small whirlwinds have a dark edge under their pale arcs and stay solid until near their end, and a floating
## word (a rune's name, MARKED) keeps its letters and outline whole until its last third.
func _readable() -> void:
	var whole := RuneFx.held_fade(0.0) == 1.0 and RuneFx.held_fade(RuneFx.HOLD) == 1.0
	var going := RuneFx.held_fade(0.8) > 0.0 and RuneFx.held_fade(0.8) < 1.0 and RuneFx.held_fade(1.0) == 0.0
	_check(whole and going, "a floating word is solid, outline and all, until %d%% of its life, then fades out" % roundi(RuneFx.HOLD * 100.0))
	_check(RuneFx.EDGE_W >= 4.0 and RuneFx.EDGE_SHARE >= 0.75 and RuneFx.EDGE_INK.get_luminance() < 0.1,
		"Split's small whirlwinds have a dark edge, an art pixel either side of their pale arcs")


## Versions 113 and 114 (Darren: "I want them removed, it was just for testing", then "No remove except potions
## text"): no rune names, perks' words, enemies' words or tools' notes float up in play; the lab's switch (All weapons
## > Testing) brings them back. A potion's words go straight through `_label` and always show.
func _no_words() -> void:
	var words := func(start: String) -> Array: return _fx("text").filter(func(c): return str(c.text).begins_with(start))
	_check(Words.SHOWN == 0, "the words over heads are off in the game's own numbers")
	await _sword("shockwave", true)
	p._fire_rune_now(_q())
	p._word_up("CLOSE CALL", Color.WHITE)
	var e = _slime(Vector2(60, 0))
	e._word("CHALLENGED", Color.WHITE)
	p._label("+20", Color.WHITE)
	await _frames(3)
	var over_enemy := func(who) -> int: return who.get_parent().get_children().filter(func(c): return str(c.get("text")) == "CHALLENGED").size()
	_check(words.call("SHOCKWAVE").is_empty() and words.call("CLOSE CALL").is_empty() and over_enemy.call(e) == 0,
		"with the words off: no rune's name, no perk's word, no word over an enemy")
	_check(words.call("+20").size() == 1, "but what a potion shows (straight through _label) still floats up")
	await _frames(60)
	Words.SHOWN = 1
	await _sword("shockwave", true)
	e = _slime(Vector2(60, 0))
	p._fire_rune_now(_q())
	p._word_up("CLOSE CALL", Color.WHITE)
	e._word("CHALLENGED", Color.WHITE)
	await _frames(3)
	_check(words.call("SHOCKWAVE").size() == 1 and words.call("CLOSE CALL").size() == 1 and over_enemy.call(e) == 1,
		"with the lab's switch on: SHOCKWAVE!, CLOSE CALL and CHALLENGED all float up, as before")
	Words.SHOWN = 0
	await _frames(60)
	Lab.setup()
	var lab_row: Dictionary = Lab.by_id.get("words:SHOWN", {})
	_check(not lab_row.is_empty() and str(lab_row.get("page", "")) == "All weapons" and str(lab_row.get("group", "")) == "Testing",
		"the switch is in the lab: All weapons > Testing")


# --- The rules ----------------------------------------------------------------------------------------------------

func _rules() -> void:
	var f: Dictionary = SwingBuild.FITTINGS.get("split", {})
	_check(f.get("kind", "") == "band" and f.get("name", "") == "Split" and "split" in SwingBuild.FITTING_ORDER, "Split is a thread in the forge")
	_check(Art.texture("spirit/threads/split_icon.png") != null, "Split has its ring's picture")
	var all := 0
	var worded := 0
	for weapon in RUNES:
		var base: Array = {"sword": SWORD, "bow": BOW, "hammer": HAMMER, "staff": STAFF}[weapon]
		for id in RUNES[weapon]:
			var data: Array = base.duplicate()
			data.append(["split", id, "", ""])
			if weapon in ["bow", "staff"]:
				data.append("iron_arrows" if weapon == "bow" else "iron_crystal")
			var r := SwingBuild.resolve(["split", id])
			var e: Dictionary = r["effects"][0]
			if SwingBuild.valid_data(data) and e.get("split", false) and not (r["slots"] as Dictionary).get(0, {}).get("unused", false):
				all += 1
			var line := SwingBuild._thread_text(e, "split")
			var said := SwingBuild.sentence(e)
			if line != "" and said.ends_with("Split: %s." % line) and SwingBuild.thread_lines(e).size() == 1 and SwingBuild.thread_lines(e)[0]["name"] == "Split":
				worded += 1
			else:
				print("      %s: \"%s\"" % [id, said])
	_check(all == 23, "Split works on all 23 runes (%d)" % all)
	_check(worded == 23, "each of them says what Split does to it, in the forge's words (%d)" % worded)
	var g := SwingBuild.resolve(["split", "ghostwield"])
	_check(not (g["effects"][0] as Dictionary).get("split", false) and str(g["slots"][0].get("why", "")).begins_with("Split has no Ghostwield"), "Ghostwield has no Split yet: the thread does nothing and says so")
	var two := SwingBuild.resolve(["split", "split", "shockwave"])
	_check((two["effects"][0] as Dictionary).get("split", false) and str(two["slots"][1].get("why", "")).contains("doesn't stack"), "two Splits are one: the second does nothing")
	var mixed := SwingBuild.resolve(["twice", "split", "shockwave"])
	_check(int(mixed["effects"][0]["count"]) == 2 and mixed["effects"][0].get("split", false), "Split goes with the other threads (Twice and Split on one Shockwave)")
	_check(SwingBuild.sentence(SwingBuild.resolve(["shockwave"])["effects"][0]).find("Split") < 0, "a rune without Split says nothing of it")
	# The Cliffstone Limbs (version 121; they were version 110's Shale Limbs): a unique find, never in a chest.
	var shale: Dictionary = SwingBuild.LIMBS.get("cliffstone_limbs", {})
	_check(shale.get("found", "") == "legendary" and SwingBuild.rarity("cliffstone_limbs") == "legendary" and SwingBuild.rarity_words("legendary") == "Legendary", "the Cliffstone Limbs are a unique part: legendary")
	_check("cliffstone_limbs" in SwingBuild.UNIQUE_PARTS and not SwingBuild.BASES.has("cliffstone_limbs") and not SwingBuild.LIMBS.has("shale_limbs") and SwingBuild.renew("shale_limbs") == "cliffstone_limbs",
		"they are never in a chest or dropped (not among the bases loot rolls), and an older save's Shale Limbs become them")
	_check(SwingBuild.valid_data(["cliffstone_limbs", "wrapped_bow_grip", "plain_string", ["volley", "", "", ""], "iron_arrows"]), "they make a bow")


# --- The sword ----------------------------------------------------------------------------------------------------

func _sword_runes() -> void:
	# Shockwave: three smaller waves in a spread, each at 60%.
	var counts := []
	var dmgs := []
	var sizes := []
	var dirs := []
	for split in [false, true]:
		await _sword("shockwave", split)
		var before := _fx("wave")
		p._fire_rune_now(_q())
		var waves := _new(_fx("wave"), before)
		counts.append(waves.size())
		dmgs.append(waves[0].damage if not waves.is_empty() else 0.0)
		sizes.append(waves[0].size if not waves.is_empty() else 0.0)
		dirs.append(_angles(waves))
	_check(counts == [1, 3], "Shockwave: one wave, three with Split (%s)" % str(counts))
	_check(_near(dmgs[1], dmgs[0] * SwingBuild.SPLIT_POWER) and _near(sizes[1], sizes[0] * SwingBuild.SPLIT_SIZE), "each of the three hits at 60%% and is smaller (%.1f of %.1f)" % [dmgs[1], dmgs[0]])
	var spread := roundi(SwingBuild.SPLIT_SPREAD)
	_check(dirs[1] == [-spread, 0, spread], "they spread %d degrees apart (%s)" % [spread, str(dirs[1])])

	# Shards: the shards spray three ways. Enemies 60 degrees off the aim are clear of one burst, not of three.
	var hit_sides := []
	var ahead := []
	for split in [false, true]:
		await _sword("shards", split)
		var front = _slime(Vector2(100, 0))
		var up = _slime(Vector2(100, 0).rotated(deg_to_rad(-60.0)))
		var down = _slime(Vector2(100, 0).rotated(deg_to_rad(60.0)))
		p._fire_rune_now(_q())
		await _frames(20)
		hit_sides.append([_lost(up) > 0.0, _lost(down) > 0.0])
		ahead.append(_lost(front))
	_check(hit_sides == [[false, false], [true, true]], "Shards: with Split they spray three ways, hitting what is 60 degrees off the aim (%s)" % str(hit_sides))
	_check(ahead[0] > 0.0 and _near(ahead[1], ahead[0] * SwingBuild.SPLIT_POWER, 0.5), "each burst at 60%% (%.1f of %.1f)" % [ahead[1], ahead[0]])

	# Leap: the landing bursts out three ways.
	var bursts := []
	for split in [false, true]:
		await _sword("leap", split)
		_slime(Vector2(140, 0))
		p._fire_rune_now(_q())
		var found := await _gather(func(): return _fx("wave"), 60)
		bursts.append(found.size())
	_check(bursts == [0, 3], "Leap: with Split the landing bursts out three ways (%s waves)" % str(bursts))

	# Weak Point: marks three enemies, the ones nearest the first, each a smaller crit.
	var marks := []
	var power := []
	for split in [false, true]:
		await _sword("weak_point", split)
		var first = _slime(Vector2(60, 0))
		_slime(Vector2(110, 50))
		_slime(Vector2(110, -50))
		_slime(Vector2(60, 400))           # too far from the first
		p._fire_rune_now(_q({"hits": [first]}))
		marks.append(p.weak_marks.size())
		power.append(float(p.weak_marks[0][1].get("power", 0.0)) if not p.weak_marks.is_empty() else 0.0)
	_check(marks == [1, 3], "Weak Point: one mark, three with Split (%s)" % str(marks))
	_check(_near(power[1], power[0] * SwingBuild.SPLIT_POWER), "each mark at 60%% (%.2f of %.2f)" % [power[1], power[0]])

	# Whirlwind: as the spin ends, three small whirlwinds drift out from you.
	var shed := []
	for split in [false, true]:
		await _sword("whirlwind", split)
		p._fire_rune_now(_q())
		var found := await _gather(func():
			var out: Array = []
			for w in _fx("spin"):
				if w.drift != Vector2.ZERO:
					out.append(w)
			return out, 40)
		shed.append(found.size())
	_check(shed == [0, 3], "Whirlwind: with Split three small whirlwinds drift out as the spin ends (%s)" % str(shed))
	var caught := []
	for split in [false, true]:
		await _sword("whirlwind", split)
		var out = _slime(Vector2(135, 0))       # past the spin's own reach
		p._fire_rune_now(_q())
		await _frames(75)
		caught.append(_lost(out))
	_check(caught[0] == 0.0 and caught[1] > 0.0, "they hit what they drift into, past the spin's own reach (%s)" % str(caught))


# --- The bow ------------------------------------------------------------------------------------------------------

func _bow_runes() -> void:
	# Pierce: at the first enemy the arrow splits in three that fan out.
	var copies := []
	for split in [false, true]:
		await _bow("pierce", split)
		var e = _slime(Vector2(80, 0))
		var a = ArrowScript.new()
		a.shooter = p
		a.stamp = p.weapon_stamp
		a.dir = Vector2.RIGHT
		a.damage = 10.0
		a.pierce = 1
		a.pierce_power = 1.0
		a.split = "pierce" if split else ""
		p.get_parent().add_child(a)
		a.global_position = e.global_position
		var before := _arrows()
		p.arrow_hit(a, e)
		var more := _new(_arrows(), before)
		copies.append([more.size(), _angles(more)])
	var spread := roundi(SwingBuild.SPLIT_SPREAD)
	_check(copies[0][0] == 0 and copies[1][0] == 2 and copies[1][1] == [-spread, spread], "Pierce: with Split the arrow splits in three after the first enemy (%s)" % str(copies))
	await _bow("pierce", true)
	var fitted = ArrowScript.new()
	p._fit_arrow(fitted, true)
	_check(fitted.split == "pierce", "the finisher's arrow carries Split's Pierce")
	fitted.free()

	# Ricochet (On Dodge's: from you): three bounces at three enemies.
	var went := []
	for split in [false, true]:
		await _bow("ricochet", split)
		_slime(Vector2(90, 0))
		_slime(Vector2(0, 90))
		_slime(Vector2(-90, 0))
		var before := _arrows("ricochet")
		p._fire_rune_now(_q({"why": "dodge"}))
		went.append(_new(_arrows("ricochet"), before).size())
	_check(went == [1, 3], "Ricochet: one bounce, three at three enemies with Split (%s)" % str(went))

	# Steady Aim: once full, each arrow splits in three.
	var loosed := []
	var arrow_dmg := []
	for split in [false, true]:
		await _bow("steady_aim", split)
		p.steady = float(p.steady_rune.get("cap", 0.3))
		var before := _arrows()
		p._loose(p.MOVES[str(p._steps()[0]["move"])])
		var shot := _new(_arrows(), before)
		loosed.append(shot.size())
		arrow_dmg.append(shot[0].damage if not shot.is_empty() else 0.0)
		p.steady = 0.0
	_check(loosed == [1, 3], "Steady Aim: once full, an arrow, or three with Split (%s)" % str(loosed))
	_check(_near(arrow_dmg[1], arrow_dmg[0] * SwingBuild.SPLIT_POWER), "each at 60%% (%.2f of %.2f)" % [arrow_dmg[1], arrow_dmg[0]])
	await _bow("steady_aim", true)
	p.steady = 0.0
	var before_slow := _arrows()
	p._loose(p.MOVES[str(p._steps()[0]["move"])])
	_check(_new(_arrows(), before_slow).size() == 1, "not before it is full")

	# Volley: each arrow splits in three as it hits.
	var pieces := []
	for split in [false, true]:
		await _bow("volley", split)
		_slime(Vector2(110, 0))
		p._fire_rune_now(_q())
		var found := await _gather(func(): return _arrows("volley_split"), 40)
		pieces.append(found.size())
	_check(pieces[0] == 0 and pieces[1] >= 3 and pieces[1] % 3 == 0, "Volley: with Split each arrow that hits splits in three (%s pieces)" % str(pieces))

	# Snipe: three faster shots in quick succession.
	var shots := []
	var snipe_dmg := []
	var speed := []
	for split in [false, true]:
		await _bow("snipe", split)
		p._fire_rune_now(_q())
		var first := _arrows("snipe")
		snipe_dmg.append(first[0].damage if not first.is_empty() else 0.0)
		speed.append(first[0].speed if not first.is_empty() else 0.0)
		var later := await _gather(func(): return _arrows("snipe"), 30)
		shots.append(first.size() + later.size())
	_check(shots == [1, 3], "Snipe: one shot, three in quick succession with Split (%s)" % str(shots))
	_check(_near(snipe_dmg[1], snipe_dmg[0] * SwingBuild.SPLIT_POWER) and _near(speed[1], speed[0] * SwingBuild.SPLIT_SPEED, 0.5), "each at 60%% and faster (%.1f of %.1f)" % [snipe_dmg[1], snipe_dmg[0]])

	# Arrow Rain: three smaller showers round the spot.
	var showers := []
	var rain_dmg := []
	for split in [false, true]:
		await _bow("arrow_rain", split)
		p._fire_rune_now(_q())
		showers.append(p.rains.size())
		rain_dmg.append(float(p.rains[0]["dmg"]) if not p.rains.is_empty() else 0.0)
	_check(showers == [1, 3], "Arrow Rain: one shower, three round the spot with Split (%s)" % str(showers))
	_check(_near(rain_dmg[1], rain_dmg[0] * SwingBuild.SPLIT_POWER), "each at 60%")


# --- The hammer ---------------------------------------------------------------------------------------------------

func _hammer_runes() -> void:
	# Momentum: at its most, a swing that lands also hits the two enemies nearest what it hit, for a third.
	var side_hits := []
	for split in [false, true]:
		await _hammer("momentum", split)
		var first = _slime(Vector2(60, 0))
		var a = _slime(Vector2(60, 90))
		var b = _slime(Vector2(60, -90))
		var far = _slime(Vector2(60, 400))
		p.momentum = SwingBuild.MOMENTUM_STEPS - 1
		p._momentum_split([first], 30.0, Vector2.RIGHT)
		var early := _lost(a) + _lost(b)
		p.momentum = SwingBuild.MOMENTUM_STEPS
		p._momentum_split([first], 30.0, Vector2.RIGHT)
		side_hits.append([early, _lost(a), _lost(b), _lost(far)])
		p.momentum = 0
	_check(side_hits[0] == [0.0, 0.0, 0.0, 0.0], "Momentum: without Split nothing else is hit")
	_check(side_hits[1][0] == 0.0 and _near(side_hits[1][1], 30.0 * SwingBuild.SPLIT_MOMENTUM, 0.2) and _near(side_hits[1][2], 30.0 * SwingBuild.SPLIT_MOMENTUM, 0.2) and side_hits[1][3] == 0.0,
		"with Split, at its most, a swing that lands also hits the two nearest for a third (%s)" % str(side_hits[1]))

	# Stagger: the stun spreads to the three nearest, shorter.
	var stuns := []
	for split in [false, true]:
		await _hammer("stagger", split)
		var first = _slime(Vector2(60, 0), true)
		var near: Array = [_slime(Vector2(60, 70), true), _slime(Vector2(60, -70), true), _slime(Vector2(130, 0), true)]
		var far = _slime(Vector2(60, 400), true)
		p._add_stagger(first, 10000.0)
		var them := []
		for o in near:
			them.append(snappedf(o.stun_time, 0.01))
		stuns.append([snappedf(first.stun_time, 0.01), them, far.stun_time])
	var full := SwingBuild.STAGGER_STUN
	_check(_near(stuns[0][0], full) and stuns[0][1] == [0.0, 0.0, 0.0], "Stagger: one enemy stunned without Split (%s)" % str(stuns[0]))
	var short := snappedf(full * SwingBuild.SPLIT_STUN, 0.01)
	_check(_near(stuns[1][0], full) and stuns[1][1] == [short, short, short] and stuns[1][2] == 0.0, "with Split the three nearest are stunned too, for less (%s)" % str(stuns[1]))

	# Aftershock: three smaller rumbles round the hit.
	var rumbles := []
	var rumble_dmg := []
	for split in [false, true]:
		await _hammer("aftershock", split)
		p._fire_rune_now(_q())
		rumbles.append(p.rumbles.size())
		rumble_dmg.append(float(p.rumbles[0]["dmg"]) if not p.rumbles.is_empty() else 0.0)
	_check(rumbles == [1, 3], "Aftershock: one rumble, three round the hit with Split (%s)" % str(rumbles))
	_check(_near(rumble_dmg[1], rumble_dmg[0] * SwingBuild.SPLIT_POWER), "each at 60%")

	# Quake: the crack forks three ways.
	var cracks := []
	var crack_dmg := []
	var crack_dirs := []
	for split in [false, true]:
		await _hammer("quake", split)
		p._fire_rune_now(_q())
		cracks.append(p.quakes.size())
		crack_dmg.append(float(p.quakes[0]["dmg"]) if not p.quakes.is_empty() else 0.0)
		var ds := []
		for c in p.quakes:
			ds.append(roundi(rad_to_deg((c["dir"] as Vector2).angle())))
		ds.sort()
		crack_dirs.append(ds)
	var spread := roundi(SwingBuild.SPLIT_SPREAD)
	_check(cracks == [1, 3] and crack_dirs[1] == [-spread, 0, spread], "Quake: the crack forks three ways with Split (%s)" % str(crack_dirs))
	_check(_near(crack_dmg[1], crack_dmg[0] * SwingBuild.SPLIT_POWER, 0.05), "each at 60%% (%.1f of %.1f)" % [crack_dmg[1], crack_dmg[0]])

	# Bulwark: three small shields go round you, each blocking one side.
	await _hammer("bulwark", false)
	p._fire_rune_now(_q())
	var whole: bool = p.bulwark_left > 0.0 and not p.bulwark_split
	await _hammer("bulwark", true)
	p._fire_rune_now(_q())
	_check(whole and p.bulwark_split and p.bulwark_shields.size() == 3, "Bulwark: with Split three small shields instead of one (%s)" % str(p.bulwark_shields))
	var on: float = p.split_shield_angle(0)
	var gap: float = on + PI / 3.0        # halfway between two of them
	var hits_left := int(p.bulwark_shields[0])
	var hp0: float = p.hp
	p.invuln = 0.0
	p.take_damage(10.0, p.global_position + Vector2.RIGHT.rotated(on) * 60.0)
	_check(p.hp == hp0 and int(p.bulwark_shields[0]) == hits_left - 1, "a shield blocks a hit from its side")
	p.invuln = 0.0
	p.take_damage(10.0, p.global_position + Vector2.RIGHT.rotated(gap) * 60.0)
	_check(p.hp < hp0, "a hit from between two of them gets through")
	p.invuln = 0.0
	p.hp = p.max_hp

	# Hook: three chains at three enemies.
	var held := []
	for split in [false, true]:
		await _hammer("hook", split)
		_slime(Vector2(120, 0))
		_slime(Vector2(120, 50))
		_slime(Vector2(120, -50))
		p._fire_rune_now(_q())
		held.append(p.hook_targets.size())
		await _frames(30)
	_check(held == [1, 3], "Hook: one chain, three at three enemies with Split (%s)" % str(held))


# --- The staff ----------------------------------------------------------------------------------------------------

func _staff_runes() -> void:
	# Orbit: an orb that strikes splits into three small ones at the enemies nearest it.
	var struck := []
	for split in [false, true]:
		await _staff("orbit", split)
		var first = _slime(Vector2(40, 0))
		var others: Array = [_slime(Vector2(140, 60)), _slime(Vector2(140, -60))]
		p._fire_rune_now(_q())
		var flagged: bool = not p.orbs.is_empty() and p.orbs[-1].get("split", false)
		await _frames(20)
		struck.append([flagged, _lost(first) > 0.0, _lost(others[0]) > 0.0, _lost(others[1]) > 0.0])
	_check(struck[0] == [false, true, false, false] and struck[1] == [true, true, true, true], "Orbit: with Split an orb that strikes splits into small ones at the nearest enemies (%s)" % str(struck))

	# Chain: the lightning forks into three branches.
	var jumps := []
	for split in [false, true]:
		await _staff("chain", split)
		_slime(Vector2(90, 0))
		_slime(Vector2(-60, 70))
		_slime(Vector2(-60, -70))
		jumps.append(p._chain_lightning(p.global_position, {}, 1, SwingBuild.CHAIN_RANGE, 10.0, Color.WHITE, SwingBuild.SPLIT_WAYS if split else 1))
	_check(jumps == [1, 3], "Chain: one jump, three branches with Split (%s)" % str(jumps))
	await _staff("chain", true)
	for k in 5:
		_slime(Vector2(70, 0).rotated(TAU * float(k) / 5.0))
	p._fire_rune_now(_q({"why": "dodge"}))
	var lit := 0
	for e in made:
		if _lost(e) > 0.0:
			lit += 1
	_check(lit == 5, "and each branch goes on jumping (%d of 5 hit)" % lit)

	# Overflow: the big bolt splits into three.
	var bolts := []
	for split in [false, true]:
		await _staff("overflow", split)
		p.mana = SwingBuild.MANA
		var before := _arrows()
		p._cast(p.MOVES[str(p._steps()[0]["move"])])
		var cast := _new(_arrows(), before)
		bolts.append(cast.size())
	_check(bolts == [1, 3], "Overflow: one big bolt, three with Split (%s)" % str(bolts))
	await _staff("overflow", true)
	p.mana = 0.0
	var plain := _arrows()
	p._cast(p.MOVES[str(p._steps()[0]["move"])])
	_check(_new(_arrows(), plain).size() == 1, "not when the mana isn't full")

	# Nova: three smaller bursts round you. Something just past the ring's edge, the way you aim, is caught by one.
	var outside := []
	for split in [false, true]:
		await _staff("nova", split)
		var e = _slime(Vector2(SwingBuild.NOVA_RADIUS * 1.15 + 14.0, 0))
		var mid = _slime(Vector2(-40, 0))
		p._fire_rune_now(_q())
		await _frames(2)
		outside.append([_lost(e), _lost(mid)])
	_check(outside[0][0] == 0.0 and outside[1][0] > 0.0, "Nova: with Split the bursts reach past the one ring's edge (%s)" % str(outside))
	_check(_near(outside[1][0], outside[0][1] * SwingBuild.SPLIT_POWER, 0.5), "each burst at 60%% (%.1f of %.1f)" % [outside[1][0], outside[0][1]])

	# Lance: three thinner beams in a fan.
	var beams := []
	var spread := deg_to_rad(SwingBuild.SPLIT_SPREAD)
	for split in [false, true]:
		await _staff("lance", split)
		var front = _slime(Vector2(150, 0))
		var up = _slime(Vector2(150, 0).rotated(-spread))
		var down = _slime(Vector2(150, 0).rotated(spread))
		p._lance_pulse(1.0, 1.0, Color.WHITE, 1, split)
		beams.append([p.lance_sides.size(), _lost(front) > 0.0, _lost(up) > 0.0, _lost(down) > 0.0, _lost(front)])
		p._end_lance()
	_check(beams[0].slice(0, 4) == [0, true, false, false] and beams[1].slice(0, 4) == [2, true, true, true], "Lance: with Split two more beams either side hit what they find (%s)" % str(beams))
	_check(_near(beams[1][4], beams[0][4] * SwingBuild.SPLIT_POWER, 0.2), "each at 60%")

	# Spectre: three ghosts that spread out, each a third of the attack.
	var ghosts := []
	for split in [false, true]:
		await _staff("spectre", split)
		p._summon_spectre([0])
		ghosts.append([p.spectre_count, p.spectre_split, snappedf(p.spectre_power, 0.001)])
		p.spectre_left = 0.0
		await _frames(2)
	_check(ghosts[0][0] == 1 and not ghosts[0][1], "Spectre: one ghost without Split (%s)" % str(ghosts[0]))
	_check(ghosts[1][0] == 3 and ghosts[1][1] and _near(ghosts[1][2], ghosts[0][2] * SwingBuild.SPECTRE_SPLIT, 0.002), "three with Split, each copying a third of the attack (%s)" % str(ghosts[1]))
	_check(p._spectre_turn(Vector2.RIGHT, 0) == Vector2.RIGHT, "with no Split the ghosts copy straight")


# --- The Cliffstone Limbs (they were the Shale Limbs) ------------------------------------------------------------

## Volley fires boulders, and Split works on them (more of the four uniques: tests/uniques.gd).
func _shale() -> void:
	for limbs in ["recurve~rare~bronze~0", "cliffstone_limbs"]:
		await _bow("volley", true, limbs)
		_slime(Vector2(110, 0))
		p._fire_rune_now(_q())
		var flying := get_nodes_in_group("arrows")
		_check(flying.size() == SwingBuild.volley_arrows(1.0) and flying.all(func(a): return (float(a.boulder) == 1.0) == (limbs == "cliffstone_limbs") and a.split == "volley"), "%s: Volley's %d are %s" % [limbs, flying.size(), "boulders" if limbs == "cliffstone_limbs" else "arrows"])
		var split := 0
		for i in 50:
			await _frames(1)
			for a in get_nodes_in_group("arrows"):
				split += 1 if a.rune == "volley_split" and (float(a.boulder) == 0.5) == (limbs == "cliffstone_limbs") else 0
		_check(split > 0, "and what they hit splits them")
	await _clear()


# --- The finds in the Highlands -----------------------------------------------------------------------------------

func _finds() -> void:
	var all := 0
	var placed := 0
	var by_place := 0
	var clear := 0
	var in_cellar := 0
	for seed_value in [13, 25, 52, 72, 4242]:
		var whole: Dictionary = WholeLand.make(seed_value)
		var map: LandMap = whole["map"]
		in_cellar += 1 if WatchpostPlan.find_spots(whole["watchpost"]).has("wider") else 0
		var groups := FoePlan.make(map)
		var chests := LootPlan.make(map, groups)
		var folk := FolkPlan.make(map, groups, chests)
		var plan := Finds.plan(map, chests, folk)
		var again := Finds.plan(map, chests, folk)
		if plan.size() == 2 and str(plan) == str(again):
			all += 1
		var taken: Array = []
		for c in chests:
			taken.append(c.get("tile"))
		for key in ["stone", "pip"]:
			taken.append((folk.get(key, {}) as Dictionary).get("tile"))
		for f in plan:
			var t: Vector2i = f["tile"]
			if map.walkable(t.x, t.y):
				placed += 1
			if not (t in taken):
				clear += 1
			var s: Dictionary = map.sites[str(f["site"])]
			var pk: Dictionary = map.pockets[int(s["pocket"])]
			var middle: Vector2 = pk["at"]
			var want := middle
			if str(f["id"]) == "split" and s.has("cut"):
				var cut: Rect2i = s["cut"]
				want = Vector2(cut.position) + Vector2(cut.size) * 0.5
			else:
				var none := true
				for by in ["cairn", "post"]:
					var best := maxf(float(pk["rx"]), float(pk["ry"])) + Finds.BY_REACH
					for th in map.things:
						if none and str(th["n"]).begins_with(by):
							var at := Vector2(float(th["x"]) / 16.0, float(th["y"]) / 16.0)
							if at.distance_to(middle) < best:
								best = at.distance_to(middle)
								want = at
					none = none and want == middle
				# (A place too cramped for a cairn and for its posts, world 52: by the place's middle, as finds.gd says. Until the
				# signs along the ways went, a sign's post stood in for them here.)
				if none:
					print("      seed %d: no cairn or post at the %s: by its middle" % [seed_value, f["site"]])
			var in_cut: bool = str(f["id"]) == "split" and s.has("cut") and (s["cut"] as Rect2i).grow(2).has_point(t)
			if in_cut or Vector2(t).distance_to(want) <= 6.0:
				by_place += 1
			else:
				print("      seed %d: %s at %s, %.1f tiles from %s" % [seed_value, f["id"], str(t), Vector2(t).distance_to(want), str(want)])
	_check(all == 5, "every world has its two finds, the same each time it is made (%d of 5)" % all)
	_check(placed == 10 and clear == 10, "each lies on open ground, clear of the chests, the waystone and Pip (%d, %d of 10)" % [placed, clear])
	_check(in_cellar == 5, "in the game the Wider thread lies in the Watchpost's cellar, which every new world has (%d of 5)" % in_cellar)
	_check(by_place == 10, "the Wider thread by its place's cairn, the Split thread in the Quarry's old cut (%d of 10)" % by_place)

	# Taking one: a stand-in for the Highlands scene.
	var game := FakeGame.new()
	var loot := FakeLoot.new()
	game.loot = loot
	root.add_child(game)
	var world := Node2D.new()
	game.add_child(world)
	var finds = Finds.new()
	finds.game = game
	finds.world = world
	finds.players = [Node2D.new()]
	game.add_child(finds.players[0])
	game.add_child(finds)
	var plan := [{"id": "wider", "name": "the Wider thread", "site": "watchpost", "tile": Vector2i(10, 10), "foot": Vector2(168, 172)},
		{"id": "split", "name": "the Split thread", "site": "quarry", "tile": Vector2i(20, 10), "foot": Vector2(328, 172)},
		{"id": "cliffstone_limbs", "name": "the Cliffstone Limbs", "site": "gorge", "tile": Vector2i(30, 10), "foot": Vector2(488, 172)}]
	finds.setup(plan)
	await _frames(2)
	_check(game.interactables.size() == 3 and str(game.interactables[1]["text"]) == "Take the Split thread", "each find is something to take where it lies (E or F, or Y on a pad)")
	_check(finds.lies(1) and finds.spots[1]["node"].visible and (game.interactables[1]["can"] as Callable).call(0), "it shows while the character has not taken it")
	var stands := game.get_child_count()
	(game.interactables[1]["use"] as Callable).call(0)
	var going: float = finds.spots[1]["leaving"]
	_check(going > 0.0 and game.get_child_count() == stands, "taken, it rises off its slab and fades: no white burst, which is a weapon's")
	await _frames(2)
	_check("split" in game.owned[0] and game.saved == 1, "taking it gives it to the character, who keeps it in their save")
	_check(not finds.lies(1) and not (game.interactables[1]["can"] as Callable).call(0) and not finds.take(0, 1), "then it is gone for them, and can't be taken twice")
	_check(loot.said.size() == 1 and str(loot.said[0]).contains("the Split thread") and str(loot.said[0]).contains("forge"), "and they are told where to use it (\"%s\")" % (loot.said[0] if not loot.said.is_empty() else ""))
	await _frames(ceili(Finds.LEAVES * 60.0) + 2)
	_check(finds.spots[1]["leaving"] == 0.0 and finds.spots[1]["node"].visible, "in %.1f seconds it is gone, and the bare slab stays where it is" % Finds.LEAVES)
	finds.take(0, 2)
	_check("cliffstone_limbs" in game.owned[0] and str(loot.said[-1]).contains("unique bow part"), "the Cliffstone Limbs go to the parts they can fit at the forge")
	_check(finds.lies(0), "what they have not taken still lies there")
	game.owned = [null]
	_check(finds.has(0, 0) and not finds.wanted(0), "a character who can use every part (the test ones) has them all already")
	game.queue_free()
	await _frames(2)
