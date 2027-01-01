extends RefCounted
## BATCH 8, THE BALANCE NUMBERS (Darren, 17 December 2026: "add all that"; 18 December: "Go").
##
## One enemy at a time against one weapon at a time, on open ground, so each pairing has its own numbers: how long
## the kill takes, how many blows it needs, how much health the player loses, and whether the player falls first.
## The weapons are the ones a player starts with (broadsword, shortbow, maul, Crook) made in tin, copper and bronze,
## with the same metal's grip and pommel and the weapon's starting rune, the way the boss simulator builds them.
## The player is a new character: level 1, no perks, no armour, nothing in hand but the weapon. Every pairing is
## fought `RUNS` times. The fight is the bot's ordinary fight on the pretend controller (play.gd `_brawl`).
##
## Held still: daylight (the night makes enemies see further and hit harder), no land events, the land's own groups
## kept off the land (nobody wanders in), the same spot for every duel. A shaman's bats and the hounds a howl brings
## in are part of the duel, as they are in the game.
##
##   godot --headless --path . --fixed-fps 60 -s tests/bot/play.gd -- duels seed=424242 out=.. [part=k/n] [kinds=..] [foes=..]
##   tests/bot/duels.sh [--jobs 4]            (several side by side, then the page)

const Nav := preload("res://scripts/highlands/nav.gd")
const Pack := preload("res://scripts/foes/pack.gd")
const Make := preload("res://scripts/foes/make.gd")
const LandLight := preload("res://scripts/highlands/land_light.gd")
const Snow := preload("res://scripts/highlands/snow.gd")
const SwingBuild := preload("res://scripts/weapon/swing_build.gd")
const Debug := preload("res://tests/bot/debug.gd")

## Every enemy of the Highlands (not Rattlecrown, who has the boss simulator), plain ones first, then the elites. No bat:
## a bat is only ever called in by a shaman (and goes when nobody called it), so it is fought in the shaman's duels.
const FOES := ["goblin", "slinger", "scrap_brute", "shaman", "hound", "scrap_hound", "boar", "badger", "capercaillie",
	"slinger_elite", "scrap_brute_elite", "shaman_elite", "hound_elite"]
## The head a player starts with in each weapon, made in each metal.
const SHAPES := {"sword": "broadsword", "bow": "shortbow", "hammer": "maul", "staff": "apprentice"}
const METALS := ["tin", "copper", "bronze"]
const RUNE := {"sword": "whirlwind", "bow": "volley", "hammer": "quake", "staff": "lance"}
static var RUNS := int(OS.get_environment("DUEL_RUNS")) if OS.has_environment("DUEL_RUNS") else 2
const LIMIT := 90.0              # seconds of play a duel may take
const APART := 4                 # tiles between the player and the enemy as a duel starts (inside the open ground: a
                                 # longer walk catches the bot on a tree's corner)
const KEY := -7000               # the duel's group, in the land's list of groups (the night's packs use keys below 0 too)

var b                            # the bot (play.gd)
var spot := Vector2.INF
var results: Array = []          # one per duel
var lives := {}                  # enemy kind -> {near, far, median} tiles from the cave mouth where its groups live
var only_kinds: PackedStringArray = []
var only_foes: PackedStringArray = []
var part := [0, 1]
var n_duel := 0


func _init(bot, kinds: PackedStringArray, foes: PackedStringArray, part_: Array) -> void:
	b = bot
	only_kinds = kinds
	only_foes = foes
	part = part_


## The weapons fought with: [{name, kind, metal, data}].
static func weapons() -> Array:
	var out: Array = []
	if OS.has_environment("DUEL_NAMES"):
		var names := OS.get_environment("DUEL_NAMES").split(",")
		return Debug.test_weapons().filter(func(w): return names.has(str(w["name"])))
	for kind in SwingBuild.WEAPON_ORDER:
		for metal in (OS.get_environment("DUEL_METALS").split(",") if OS.has_environment("DUEL_METALS") else METALS):
			var head := SwingBuild.made_head(kind, metal, SHAPES[kind])
			var named := str(SwingBuild.part_entry(head).get("name", "%s %s" % [metal, SHAPES[kind]]))
			out.append({"name": named, "kind": kind, "metal": metal, "data": Debug._whole(kind, head, metal, "", RUNE[kind])})
	return out


func run() -> void:
	var g = b._game()
	if g.get("events") != null and g.events != null:
		g.events.on = false
	Snow.FALL = 0
	LandLight.fixed = 0.0
	b._put_lab()
	b._player().knocked_out.connect(func(_p): b.falls += 1)
	await b._clear_cards()
	await b._close_screens()
	_where_they_live()
	# The land's own groups off the land, and none to wake while the duels go on.
	g.foes.on = false
	for i in g.foes.packs.keys():
		g.foes._sleep(i)
	b._begin("Find open ground for the duels", "Fighting")
	spot = _arena()
	if spot == Vector2.INF:
		b._fail("no open ground wide enough for a duel on this land")
		b._end()
		return
	b._note("the duels are fought at tile %s, %.0f tiles from the cave mouth, open %d tiles all round" % [Nav.tile_of(spot), spot.distance_to(b._player().spawn_point) / 32.0, _open_round(g.foes.nav, Nav.tile_of(spot), 9)])
	b._end()
	var ws := weapons()
	if not only_kinds.is_empty():
		ws = ws.filter(func(w): return only_kinds.has(str(w["kind"])))
	var fs: Array = FOES.duplicate()
	if not only_foes.is_empty():
		fs = Array(only_foes)          # (any names: a mixed group too)
	var n := 0
	for w in ws:
		for f in fs:
			for k in RUNS:
				n += 1
				if (n - 1) % int(part[1]) != int(part[0]):
					continue
				b._begin("Duel: %s against %s, run %d" % [w["name"], _name(f), k + 1], "Fighting")
				await _duel(w, f, k)
				b._end()


## Where each kind of enemy lives: how far from the cave mouth its groups' homes are (in tiles, a straight line).
func _where_they_live() -> void:
	var g = b._game()
	var from: Vector2 = b._player().spawn_point
	var at := {}
	for e in g.foes.plan:
		if e.has("room"):
			continue
		var d: float = ((e["home"] as Vector2) * 32.0).distance_to(from) / 32.0
		for m in e["members"]:
			var k := str(m[0]) + ("_elite" if bool(m[1]) else "")
			if not at.has(k):
				at[k] = []
			at[k].append(d)
	for k in at:
		var ds: Array = at[k]
		ds.sort()
		lives[k] = {"near": ds[0], "far": ds[-1], "median": ds[ds.size() / 2], "groups": ds.size()}
	# The shamans' bats live nowhere: they are called in.


## Open ground near the cave mouth but clear of everything: the most open spot within about 100 tiles (the land's
## trees and plants leave no ground free more than about 4 tiles every way; free all
## round for up to 9 tiles, no rock to stand behind), the nearest of the most open.
func _arena() -> Vector2:
	var g = b._game()
	var nav = g.foes.nav
	var home: Vector2 = b._player().spawn_point
	var c := Nav.tile_of(home)
	var best := Vector2.INF
	var best_r := 2
	for r in range(10, 100, 3):
		for k in 32:
			var a := float(k) * TAU / 32.0
			var t := c + Vector2i(roundi(cos(a) * r), roundi(sin(a) * r))
			if not nav.is_free(t):
				continue
			var open := _open_round(nav, t, 9)
			if open <= best_r:
				continue
			var m := Nav.middle_of(t)
			var near_thing := false
			for it in g.interactables:
				if (it["at"] as Vector2).distance_to(m) < 10 * 32.0:
					near_thing = true
			if near_thing or nav.steps(home, m) < 0:
				continue
			best = m
			best_r = open
			if open >= 9:
				return best
	return best


## How many tiles round t are free every way (up to `most`).
func _open_round(nav, t: Vector2i, most: int) -> int:
	for rr in range(1, most + 1):
		for dy in range(-rr, rr + 1):
			for dx in range(-rr, rr + 1):
				var d2 := dx * dx + dy * dy
				if d2 <= rr * rr and d2 > (rr - 1) * (rr - 1) and not nav.is_free(t + Vector2i(dx, dy)):
					return rr - 1
	return most


func _name(f: String) -> String:
	var elite := f.ends_with("_elite")
	var base := f.trim_suffix("_elite").replace("_", " ")
	if base == "goblin":
		base = "goblin warrior"
	return ("elite " if elite else "") + base


func _duel(w: Dictionary, f: String, k: int) -> void:
	var g = b._game()
	var p = b._player()
	if not b.dbg.equip(0, b.lined(w["data"])):
		b._fail("the game would not take the weapon %s" % str(b.lined(w["data"])))
		return
	if OS.get_environment("DUEL_DRESS") == "1":          # (the armour set of the weapon's own metal; tin's under a tin weapon)
		b._dress(str(w["kind"]), str(w["metal"]))
	elif OS.has_environment("BOT_ARMOUR"):
		b._dress(str(w["kind"]))
	b.dbg.heal(0)
	b.dbg.teleport(0, spot)
	b._skip = 3
	await b.pad.frames(20)
	await b._clear_cards()
	# The enemy, alone in a group of its own, APART tiles away (to the right, then turning a little each run).
	n_duel += 1
	var pack := Pack.new()
	pack.id = KEY - n_duel
	var many := int(OS.get_environment("DUEL_PACK")) if OS.has_environment("DUEL_PACK") else 1     # (a pack of this many)
	var mix := f.split("+")       # (a mixed group: "goblin+slinger+slinger", one of each named)
	if mix.size() > 1:
		many = mix.size()
	var members: Array = []
	for m in many:
		var fm: String = mix[m % mix.size()]
		members.append([fm.trim_suffix("_elite"), fm.ends_with("_elite")])
	pack.plan = {"what": "duel", "members": members}
	pack.nav = g.foes.nav
	pack.reach = 200.0
	if OS.has_environment("DUEL_STEP"):          # (a gang's goblins grown so far: goblin_split.gd)
		pack.turn("brute")
		pack.step = int(OS.get_environment("DUEL_STEP"))
	pack.neutral = mix[0].trim_suffix("_elite") in Make.CREATURES
	var rune := OS.get_environment("DUEL_RUNE")          # (the goblin who has somebody's Memory, with this rune of theirs)
	var e = Make.make(mix[0]) if rune == "" else (load("res://scripts/foes/memory_goblin.gd") as GDScript).new()
	var at := _foe_spot(float(k) * 0.7)
	pack.home = at
	e.pack = pack
	e.nav = g.foes.nav
	e.home = at
	e.position = at
	e.facing = (spot - at).normalized()
	g.foes.world.add_child(e)
	pack.members.append(e)
	if rune != "":
		e.holds(rune, 0)
	for m in range(1, many):
		var e2 = Make.make(mix[m % mix.size()])
		var at2: Vector2 = _beside(at, float(m) * 2.1)
		e2.pack = pack
		e2.nav = g.foes.nav
		e2.home = at2
		e2.position = at2
		e2.facing = (spot - at2).normalized()
		g.foes.world.add_child(e2)
		pack.members.append(e2)
	g.foes.packs[pack.id] = pack
	await b.pad.frames(2)
	# DUEL_FROZEN=1 (a measurement): the pack stands still with health it cannot lose, and the duel is the damage done in
	# DUEL_LIMIT seconds: what a weapon's runes and threads are worth, without the noise of a fight.
	var frozen := OS.get_environment("DUEL_FROZEN") == "1"
	if frozen:
		for m in pack.members:
			m.max_hp = 1000000.0
			m.hp = 1000000.0
			m.set_physics_process(false)
	var max_hp := float(e.max_hp)
	var r := {"weapon": w["name"], "kind": w["kind"], "metal": w["metal"], "foe": f, "foe_name": _name(f), "run": k + 1,
		"foe_hp": max_hp, "player_hp": float(p.max_hp), "damage": float(p.weapon.get("damage", 0.0)), "hits": 0,
		"biggest": 0.0, "called": 0}
	# Hits on the enemy itself (each fall of its health is one blow landing), the biggest single loss of the player's.
	var last := [max_hp]
	var eid: int = e.get_instance_id()          # (the lambdas hold its id, not the node: it is freed when it dies)
	var from_frame := Engine.get_physics_frames()
	r["shield_s"] = -1.0          # (a shield's break: seconds from the start of the duel, -1 = never or no shield)
	var watch := func() -> bool:
		var en = instance_from_id(eid)
		var alive: bool = en != null and is_instance_valid(en) and not en.dead
		if alive and float(r["shield_s"]) < 0.0 and en.get("broken") == true:
			r["shield_s"] = float(Engine.get_physics_frames() - from_frame) / float(Engine.physics_ticks_per_second)
		if alive and float(en.hp) < float(last[0]):
			r["hits"] = int(r["hits"]) + 1
			last[0] = float(en.hp)
		elif not alive and float(last[0]) > 0.0:
			r["hits"] = int(r["hits"]) + 1
			last[0] = 0.0
		r["called"] = maxi(int(r["called"]), pack.members.size() - 1)
		return pack.living().is_empty()
	var hurt := func(amount: float) -> void:
		r["biggest"] = maxf(float(r["biggest"]), amount)
	if pack.neutral:
		b._note("(a %s leaves you alone until it is hit: the bot walks up and strikes first)" % _name(f))
	var limit := float(OS.get_environment("DUEL_LIMIT")) if OS.has_environment("DUEL_LIMIT") else LIMIT
	var out: Dictionary = await b._brawl(str(w["kind"]), func(): return pack.living(), limit, false, watch, hurt)
	if frozen:
		var done := 0.0
		for m in pack.members:
			if is_instance_valid(m):
				done += 1000000.0 - float(m.hp)
		r["frozen_damage"] = done
	for key in ["end", "seconds", "taken", "dealt", "dodges", "runes", "press_ins", "hp_left", "blows", "perks"]:
		r[key] = out.get(key)
	var en = instance_from_id(eid)
	r["killed"] = en == null or not is_instance_valid(en) or bool(en.dead)
	r["fled"] = en != null and is_instance_valid(en) and en.get("fled") == true
	r["kill_s"] = float(out["seconds"]) if r["killed"] else -1.0
	if r["killed"] and int(r["hits"]) > 0:
		r["per_hit"] = max_hp / float(r["hits"])
	results.append(r)
	var how := {"won": "won", "fell": "the player fell", "time": "out of time", "unreached": "could not reach it", "gone": "gone"}
	b._note("%s in %.1f s: %s, %d blow(s) landed on it (%.0f health), %.0f of %.0f health lost%s%s" % [
		how.get(out["end"], out["end"]), out["seconds"], "killed it" if r["killed"] else "it lived", r["hits"], max_hp,
		out["taken"], r["player_hp"], ", biggest hit %.0f" % r["biggest"] if float(r["biggest"]) > 0.0 else "",
		", %d more came in" % r["called"] if int(r["called"]) > 0 else ""])
	if out["end"] == "unreached":
		b._fail("for %.0f s no blow landed on the %s" % [b.NO_HIT_LIMIT, _name(f)])
	elif out["end"] == "time" and not r["killed"]:
		b._note("the %s was still standing after %.0f s" % [_name(f), LIMIT])
	# Clear up: whoever is left goes, and the group with them.
	for m in pack.members:
		if is_instance_valid(m):
			m.queue_free()
	pack.members.clear()
	g.foes.packs.erase(pack.id)
	b.pad.let_go()
	b.dbg.heal(0)
	await b.pad.frames(20)


## Where the enemy starts: APART tiles from the spot, turned by `turn`, on open ground with a straight clear walk to it
## (the bot walks straight at it; round a tree it can catch on a corner).
func _foe_spot(turn: float) -> Vector2:
	var nav = b._game().foes.nav
	for s in 16:
		var a := turn + float(s) * TAU / 16.0
		var t := Nav.tile_of(spot + Vector2.from_angle(a) * float(APART) * 32.0)
		var m := Nav.middle_of(t)
		var n: int = nav.steps(spot, m) if nav.is_free(t) else -1
		if n >= 0 and n <= APART + 1 and nav.clear(spot, m):
			return m
	return spot + Vector2(APART * 32.0, 0.0)


## A place for a packmate near the first one: a free tile it can see, else the first one's own place.
func _beside(at: Vector2, turn: float) -> Vector2:
	var nav = b._game().foes.nav
	for s in 12:
		var to := at + Vector2.from_angle(turn + float(s) * TAU / 12.0) * 40.0
		if nav.is_free(Nav.tile_of(to)) and nav.clear(at, to):
			return to
	return at


func report() -> Dictionary:
	return {"duels": results, "lives": lives, "spot": [spot.x, spot.y] if spot != Vector2.INF else []}
