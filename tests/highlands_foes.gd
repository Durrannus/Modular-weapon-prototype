extends SceneTree
## The enemies of the Greystone Highlands (version 43): the Cliff Hound, the Pebble Slinger, the Scrap Brute, the
## Goblin Shaman and its bats, the elite of each, and where they live on the land. Prints PASS / FAIL lines.
##
##   godot --headless --path . --fixed-fps 60 -s tests/highlands_foes.gd
##
## Each kind is first tried alone in the test arena (a bare room), then the land is checked: who lives where,
## that a group wakes when you come near, fights when it sees you, gives up when you leave, and comes back after
## it is killed.
##
## With shots=/some/folder/ (needs a window, so leave out --headless) it saves 640x360 pictures instead.
## "seed=123456" picks the world for those.

const PlayerInput := preload("res://scripts/player_input.gd")
const FoeHarm := preload("res://scripts/foes/foe_harm.gd")   # ordinary enemies hit HARDER times as hard (version 172)
const LandMap := preload("res://scripts/highlands/land_map.gd")
const Painter := preload("res://scripts/highlands/land_painter.gd")
const Highlands := preload("res://scripts/highlands/highlands.gd")
const WorldGen := preload("res://scripts/highlands/world_gen.gd")
const WholeLand := preload("res://scripts/highlands/whole_land.gd")
const FoePlan := preload("res://scripts/highlands/foe_plan.gd")
const Foes := preload("res://scripts/highlands/foes.gd")
const Nav := preload("res://scripts/highlands/nav.gd")
const Make := preload("res://scripts/foes/make.gd")
const Foe := preload("res://scripts/foes/foe.gd")
const Hound := preload("res://scripts/foes/hound.gd")
const ScrapHound := preload("res://scripts/foes/scrap_hound.gd")
const Slinger := preload("res://scripts/foes/slinger.gd")
const Goblin := preload("res://scripts/foes/goblin.gd")
const ScrapBrute := preload("res://scripts/foes/scrap_brute.gd")
const ShieldPieces := preload("res://scripts/foes/shield_pieces.gd")
const Shaman := preload("res://scripts/foes/shaman.gd")
const Bat := preload("res://scripts/foes/bat.gd")
const Pack := preload("res://scripts/foes/pack.gd")
const EnemyScript := preload("res://scripts/enemy.gd")
const Snow := preload("res://scripts/highlands/snow.gd")
const LandLight := preload("res://scripts/highlands/land_light.gd")
const Night := preload("res://scripts/highlands/night.gd")
const Raids := preload("res://scripts/highlands/night_raids.gd")
const Art := preload("res://scripts/art.gd")
const SwingBuild := preload("res://scripts/weapon/swing_build.gd")
const Sim := preload("res://scripts/sim.gd")
const TILE := 32.0
const HOME := Vector2(900, 560)        # the middle of the arena, far from every wall

const SEEN_FROM := 150.0              # so near that even one asleep sees a player in the open (Pack.SIGHT times Foe.DOZE_SIGHT is 180)
const SPREAD_FAR := 1.6               # a pack is on more than one side of you: this far apart, seen from you

var fails := 0
var checks := 0
var shot_dir := ""
var shot_seed := 424242
var debug_seed := 0
var trace := 0                         # "-- trace=30": the long fights print where everybody is every 30 ticks (two runs must print the same)
var soak := 0                          # "-- soak=8": only the long fights, eight times over with different dice
var first_dice := 0                    # "-- soak=1 dice=43": the long fights with those dice (the suite's own are 43)
var m                                  # the arena
var p                                  # its player


func _init() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("shots="):
			shot_dir = a.substr(6)
		elif a.begins_with("seed="):
			shot_seed = int(a.substr(5))
		elif a.begins_with("soak="):
			soak = int(a.substr(5))
		elif a.begins_with("land="):
			debug_seed = int(a.substr(5))
		elif a.begins_with("dice="):
			first_dice = int(a.substr(5))
		elif a.begins_with("trace="):
			trace = int(a.substr(6))
	_run()


func _check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		fails += 1
		print("FAIL  " + what)


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _run() -> void:
	await physics_frame
	Painter.load_kit()
	if shot_dir != "":
		await _shots()
		quit()
		return
	if soak > 0:
		for k in range(1, soak + 1):
			await _long_fights(k if first_dice == 0 else first_dice + k - 1)
		print("%s  long fights, %d times: %d checks, %d failed" % ["PASS" if fails == 0 else "FAIL", soak, checks, fails])
		quit(1 if fails > 0 else 0)
		return
	_art()
	_no_marks()
	_plans()
	await _arena_open()
	await _hound()
	await _hound_pack()
	await _slinger()
	await _goblin()
	await _brute()
	await _brute_breaks()
	await _shaman()
	await _elite_hound()
	await _elite_slinger()
	await _elite_brute()
	await _elite_shaman()
	await _elites_bigger()
	await _scrap_hound()
	await _held_by_blows()
	await _arena_close()
	await _land()
	await _roaming()
	await _night()
	await _long_fights(43)
	print("%s  the Highlands' enemies: %d checks, %d failed" % ["PASS" if fails == 0 else "FAIL", checks, fails])
	quit(1 if fails > 0 else 0)


# --- The art ---------------------------------------------------------------------------------

## Every strip the enemies ask for is in the Art builder's book, with a box that lies on the sheet.
func _art() -> void:
	var book: Dictionary = Art.json(Foe.BOOK)
	var sheet := Art.texture(Foe.SHEET)
	_check(sheet != null and not book.is_empty(), "the enemies' sheet and its book are there")
	if sheet == null:
		return
	var want := {
		# (version 119: Darren's approved PixelLab hounds, drawn by facing; tests/goblin_backs.gd checks every side)
		"hound": ["idle", "move", "crouch", "lunge", "land", "hit", "death", "liedown", "sleep", "wake"],
		"hound_elite": ["idle", "move", "crouch", "lunge", "land", "howl", "hit", "death", "liedown", "sleep", "wake"],
		"scrap_hound": ["idle", "move", "crouch", "lunge", "land", "hit", "death", "liedown", "sleep", "wake"],
		# (round 8, version 79: every goblin, elites too, sits, gets busy and is startled)
		"goblin": ["idle", "move", "windup", "chop", "hit", "death", "sit", "busy", "notice"],
		"slinger": ["idle", "move", "windup", "throw", "hit", "death", "sit", "busy", "notice"],
		"slinger_elite": ["idle", "move", "windup", "throw", "hit", "death", "sit", "busy", "notice"],
		"brute": ["idle", "move", "windup", "swing", "open", "block", "hit", "death", "sit", "busy", "notice"],
		"brute_elite": ["idle", "move", "windup", "swing", "open", "block", "bash_windup", "bash", "hit", "death", "sit", "busy", "notice"],
		"shaman": ["idle", "move", "cast", "release", "hit", "death", "sit", "busy", "notice"],
		"shaman_elite": ["idle", "move", "cast", "release", "ward", "hit", "death", "sit", "busy", "notice"],
		"bat": ["fly", "dive", "puff", "roost"],
		"ward": ["back", "front"],
		"ward_big": ["back", "front"],
	}
	for name in want:
		var e: Dictionary = book.get("enemies", {}).get(name, {})
		_check(not e.is_empty(), "the book has " + name)
		for strip in want[name]:
			var s: Dictionary = e.get("strips", {}).get(strip, {})
			var ok := false
			if s.has("file"):
				# The new look (version 115): each strip a picture of its own, front, back and side.
				ok = true
				for view in (["", "_s", "_n"] if e.get("views", "") == "eight" else ["", "_back", "_front"]):
					var vs: Dictionary = e.get("strips", {}).get(strip + view, {})
					var tex := Art.texture(str(vs.get("file", "")).trim_prefix("res://art/")) if vs.has("file") else null
					ok = ok and tex != null and tex.get_width() == int(e["frame"][0]) * int(vs["frames"]) and tex.get_height() == int(e["frame"][1])
			else:
				var box: Array = s.get("box", [])
				ok = box.size() == 4 and int(box[0]) >= 0 and int(box[1]) >= 0 and int(box[0]) + int(box[2]) <= sheet.get_width() and int(box[1]) + int(box[3]) <= sheet.get_height()
				if ok:
					ok = int(box[2]) == int(e["frame"][0]) * int(s["frames"]) and int(box[3]) == int(e["frame"][1])
			_check(ok, "%s has its %s strip, the right size, on the sheet (or a picture of its own, from each side)" % [name, strip])
		if name == "hound_elite":   # (version 119: the art thread drew the leader bigger; the game draws it as drawn)
			_check(bool(e.get("drawn_big", false)) and float(e.get("drawn_share", 0.0)) > 1.0, "the leader is drawn bigger than its kind (%.2f) and drawn as drawn" % float(e.get("drawn_share", 0.0)))
		elif name.ends_with("_elite"):
			if bool(e.get("new_look", false)):   # (the new look's elites are drawn about their kind's size: version 115)
				_check(not bool(e.get("drawn_big", false)) and float(e.get("drawn_share", 0.0)) > 0.5, "%s says how tall it is drawn against its kind (%.2f), so the game makes it bigger" % [name, float(e.get("drawn_share", 0.0))])
			else:
				_check(bool(e.get("drawn_big", false)), "%s is drawn big by the Art builder (drawn as it is)" % name)
	for name in ["pebble", "rock", "shard", "pebble_puff", "rock_burst"]:
		_check(not Foe.shot(name).is_empty(), "the book has the " + name)


# --- Who lives where -------------------------------------------------------------------------

func _plans() -> void:
	var cave := Vector2(LandMap.MID + 0.5, LandMap.MID + 0.5)
	var totals := {}
	var groups := 0
	var seeds := [424242, 1, 7, 123456, 987654]
	for seed_value in seeds:
		var map: LandMap = WholeLand.make(seed_value)["map"]
		var plan := FoePlan.make(map)
		var again := FoePlan.make(WholeLand.make(seed_value)["map"])
		_check(str(plan) == str(again), "seed %d: the same land gives the same enemies" % seed_value)
		_check(plan.size() >= 8, "seed %d: the land has enemies (%d groups)" % [seed_value, plan.size()])
		groups += plan.size()
		var elites := {}
		for g in plan:
			if str(g["what"]) == "wildlife":
				continue             # (the shy wildlife, version 85, has a place but no pocket: highlands_wildlife.gd)
			var at: Vector2 = g["home"]
			var kinds: Array = (g["members"] as Array).map(func(mm): return str(mm[0]))
			_check(at.distance_to(cave) >= FoePlan.SAFE, "seed %d: nothing lives within %d tiles of the cave" % [seed_value, int(FoePlan.SAFE)])
			_check(not bool(map.pockets[int(g["pocket"])].get("sealed", false)), "seed %d: nothing lives in a sealed place" % seed_value)
			_check(kinds.count("scrap_brute") <= 1, "seed %d: never two Scrap Brutes together" % seed_value)
			# Two to four in the inner ring; out in the middle and outer rings the groups are bigger (version 49).
			var ring := int(map.pockets[int(g["pocket"])].get("ring", 1))
			var most: int = [0, 4, 5, 6][ring]
			if str(g["what"]) == "creatures":
				# The moor's creatures (version 63): one kind to a place, one to four, none an elite.
				_check(kinds.size() >= 1 and kinds.size() <= 4 and kinds.count(kinds[0]) == kinds.size() and kinds[0] in Make.CREATURES and not (g["members"] as Array).any(func(mm): return bool(mm[1])), "seed %d: a place of moor creatures has one to four of one kind (%s)" % [seed_value, str(kinds)])
				_check(kinds[0] != "capercaillie" or kinds.size() >= 2, "seed %d: capercaillies are never alone" % seed_value)
			else:
				_check(kinds.size() >= 2 and kinds.size() <= most, "seed %d: a group is two to %d in ring %d" % [seed_value, most, ring])
			if "shaman" in kinds:
				_check(kinds.count("shaman") == 1 and ("slinger" in kinds or "scrap_brute" in kinds), "seed %d: a shaman is with other goblins" % seed_value)
			if "hound" in kinds:
				_check(kinds.count("hound") == kinds.size(), "seed %d: hounds keep to themselves" % seed_value)
			if at.distance_to(cave) < FoePlan.NEAR and str(g["site"]) == "":
				_check(str(g["what"]) == "creatures" and kinds.size() <= 3, "seed %d: near the base only a few moor creatures (%s)" % [seed_value, str(kinds)])
			# Outside the goblin ground, the hound ground and the named places: only the moor's creatures (version 63).
			var yard_at: Vector2 = map.sites["scrapyard"]["at"] if map.sites.has("scrapyard") else Vector2.INF
			var snow_at := Snow.centre(map)
			var grounds := at.distance_to(yard_at) < FoePlan.SCRAP_REACH or (snow_at != Vector2.INF and at.distance_to(snow_at) < Snow.REACH + Snow.HOUNDS_NEAR)
			if str(g["site"]) in ["", "cairns", "gorge", "fault"] and not grounds:
				_check(str(g["what"]) == "creatures", "seed %d: away from the goblins' and the hounds' ground only moor creatures live (%s at %s)" % [seed_value, str(kinds), str(at)])
			if "scrap_hound" in kinds and str(g["site"]) != "watchpost":      # (the caravan's own dog guards its camp)
				_check(at.distance_to(yard_at) < FoePlan.SCRAP_REACH and str(g["what"]) == "goblins" and kinds.count("scrap_hound") <= 2 and "slinger" in kinds, "seed %d: war dogs live only with goblins round the Scrapyard, one or two to a group, beside a slinger (%s)" % [seed_value, str(kinds)])
			if "hound" in kinds:
				_check(str(g["what"]) == "hounds", "seed %d: wild hounds live in packs of their own" % seed_value)
			if "shaman" in kinds and bool(g["members"][0][1]):
				_check(at.distance_to(yard_at) < FoePlan.SCRAP_REACH, "seed %d: the elite shaman holds a place in the goblin ground" % seed_value)
			if str(g["site"]) == "watchpost":
				_check(kinds == ["slinger", "goblin", "goblin", "scrap_hound"] and bool(g["members"][0][1]) and bool(g.get("horn", false)), "seed %d: the scrap caravan camps at the Watchpost, its elite slinger with a piece of the horn" % seed_value)
			if str(g["site"]) == "quarry":
				_check(g["members"][0] == ["scrap_brute", true], "seed %d: the elite Scrap Brute guards the Old Quarry" % seed_value)
			for mm in g["members"]:
				if bool(mm[1]):
					elites[str(mm[0])] = int(elites.get(str(mm[0]), 0)) + 1
		for kind in ["hound", "slinger", "scrap_brute", "shaman"]:
			# (Two elite slingers since the scrap caravan camps at the Watchpost: its own, and the Scrapyard's.)
			var many := 2 if kind == "slinger" and map.sites.has("watchpost") else 1
			_check(int(elites.get(kind, 0)) == many, "seed %d: %d elite %s on the land (%d)" % [seed_value, many, kind, int(elites.get(kind, 0))])
		# Goblin ground round the Scrapyard (Darren, 25 November: "I want the goblins to spawn more around the scrap
		# boss area"; version 61): every open place near its gate has goblins, none has hounds.
		if map.sites.has("scrapyard"):
			var yard: Vector2 = map.sites["scrapyard"]["at"]
			var lived := {}
			var near_goblins := 0
			var near_groups := 0
			var far_goblins := 0
			var far_groups := 0
			var ok_kind := true
			for g in plan:
				if str(g["what"]) == "wildlife":
					continue
				lived[int(g["pocket"])] = true
				var ring := int(map.pockets[int(g["pocket"])].get("ring", 1))
				var n: int = (g["members"] as Array).filter(func(mm): return str(mm[0]) != "hound").size()
				if (g["home"] as Vector2).distance_to(yard) < FoePlan.SCRAP_REACH and not (str(g["site"]) in ["watchpost", "quarry", "den", "roost"]):
					if str(g["what"]) != "goblins":
						ok_kind = false
					near_groups += 1
					near_goblins += n
				elif ring == 3 and str(g["what"]) == "goblins":
					far_groups += 1
					far_goblins += n
			var empty := 0
			for i in map.pockets.size():
				var pk: Dictionary = map.pockets[i]
				if not bool(pk.get("sealed", false)) and (pk["at"] as Vector2).distance_to(yard) < FoePlan.SCRAP_REACH and (pk["at"] as Vector2).distance_to(cave) >= FoePlan.SAFE and not lived.has(i):
					empty += 1
			_check(ok_kind and near_groups > 0, "seed %d: round the Scrapyard every group is goblins (%d groups)" % [seed_value, near_groups])
			_check(empty == 0, "seed %d: and no open place there is left empty (%d empty)" % [seed_value, empty])
			_check(far_groups == 0 or float(near_goblins) / float(near_groups) > float(far_goblins) / float(far_groups), "seed %d: and its groups are bigger than the rest of the outer ring's goblins (%.1f against %.1f a place)" % [seed_value, float(near_goblins) / float(maxi(near_groups, 1)), float(far_goblins) / float(maxi(far_groups, 1))])
			var dogs := 0
			for g in plan:
				dogs += (g["members"] as Array).filter(func(mm): return str(mm[0]) == "scrap_hound").size()
			_check(dogs >= 3, "seed %d: some goblin groups round the Scrapyard keep war dogs (%d)" % [seed_value, dogs])
			var gate: Array = plan.filter(func(g): return str(g["site"]) == "scrapyard")
			_check(gate.size() == 1 and (gate[0]["members"] as Array).size() == 6 and ["goblin", false] in gate[0]["members"], "seed %d: a bigger watch on the Scrapyard gate, a Goblin Warrior with it (%s)" % [seed_value, str(gate[0]["members"]) if gate.size() == 1 else "none"])
			# Goblin Warriors (version 81): only on the goblin ground, about half its slingers; never an elite.
			var warriors := 0
			var slingers := 0
			var where_ok := true
			for g in plan:
				for mm in g["members"]:
					if str(mm[0]) == "goblin" and str(g["site"]) != "watchpost":      # (the caravan's two are their own)
						warriors += 1
						if bool(mm[1]) or str(g["what"]) != "goblins" or (g["home"] as Vector2).distance_to(yard) >= FoePlan.SCRAP_REACH or str(g["site"]) in ["quarry", "roost", "den", "watchpost"]:
							where_ok = false
					elif str(mm[0]) == "slinger" and (g["home"] as Vector2).distance_to(yard) < FoePlan.SCRAP_REACH and str(g["site"]) == "":
						slingers += 1
			_check(where_ok, "seed %d: Goblin Warriors live only on the goblin ground round the Scrapyard, none an elite" % seed_value)
			_check(warriors >= 4 and warriors <= 20, "seed %d: there are a few of them (%d, beside %d slingers there)" % [seed_value, warriors, slingers])
		var c := FoePlan.count(plan)
		for k in c:
			totals[k] = int(totals.get(k, 0)) + int(c[k])
	print("      over %d lands: %d groups; %s" % [seeds.size(), groups, str(totals)])


## Darren, 23 November: "Not every enemy has to have telegraph markers for its moves, only bosses."
func _no_marks() -> void:
	for f in ["foe", "hound", "slinger", "goblin", "scrap_brute", "shaman", "bat", "rock", "creature", "boar", "badger", "capercaillie", "scrap_hound"]:
		var src: String = (load("res://scripts/foes/%s.gd" % f) as GDScript).source_code
		_check(not src.contains("Warn.") and not src.contains("warn_ring") and not src.contains("func _draw_ground"), "%s.gd draws no warning mark (only bosses have them)" % f)


# --- Each kind alone, in the arena -----------------------------------------------------------

func _arena_open() -> void:
	m = load("res://scripts/main.gd").new()
	m.inputs = [PlayerInput.make("script")]
	root.add_child(m)
	await _frames(3)
	m.spawning = false
	m._set_invincible(false)
	m.clear_enemies()
	if is_instance_valid(m.home_dummy):
		m.home_dummy.queue_free()
	p = m.player
	await _frames(2)


func _arena_close() -> void:
	m.queue_free()
	await _frames(3)


func _reset(at := HOME) -> void:
	for e in get_nodes_in_group("foes"):
		e.queue_free()
	for h in get_nodes_in_group("hazards"):
		h.queue_free()
	p.input.move = Vector2.ZERO
	p.input.attack_held = false
	p.input.attack_pressed = false
	p.input.dash_pressed = false
	p.global_position = at
	p.reset_physics_interpolation()
	p.hp = p.max_hp
	p.invuln = 0.0
	p.unhurt = false
	p.hurt_vel = Vector2.ZERO
	await _frames(3)
	p.hp = p.max_hp
	p.invuln = 0.0


func _put(kind: String, offset: Vector2):
	var e = Make.make(kind)
	e.position = p.global_position + offset
	m.world.add_child(e)
	return e


## Runs until `until` says so, or `most` ticks have gone. Returns how many ticks it took (-1: it never did).
func _wait(until: Callable, most: int) -> int:
	for i in most:
		if until.call():
			return i
		await physics_frame
	return -1


## A blow on an enemy from where the player stands.
func _strike(e, dmg := 1.0, from := Vector2.INF) -> void:
	var src: Vector2 = p.global_position if from == Vector2.INF else from
	e.take_hit(dmg, (e.global_position - src).normalized(), 0.0, false, Color.WHITE)


func _hound() -> void:
	await _reset()
	var h = _put("hound", Vector2(260, 0))
	h.rest = 9.0                   # (version 74: no lunge as it arrives, which a short first rest allowed now and then)
	await _frames(2)
	_check(h.max_hp == Hound.HP and not h.elite, "a hound has a hound's health")
	_check(not h._sprite().is_empty(), "a hound is drawn from its pictures")
	# It runs up, then keeps its distance and goes round.
	var t := await _wait(func(): return h.global_position.distance_to(p.global_position) < Hound.RING + 40.0, 240)
	_check(t >= 0, "a hound runs up to its ring round you")
	h.rest = 9.0
	var a0: float = (h.global_position - p.global_position).angle()
	var near := INF
	var far := 0.0
	var swept := 0.0
	var last := a0
	for i in 150:
		await physics_frame
		var rel: Vector2 = h.global_position - p.global_position
		near = minf(near, rel.length())
		far = maxf(far, rel.length())
		swept += absf(angle_difference(last, rel.angle()))
		last = rel.angle()
	_check(near > 70.0 and far < Hound.RING + 70.0, "it circles at a few steps' distance (%d to %d)" % [int(near), int(far)])
	_check(swept > 1.5, "and goes round you (%.1f radians in 2.5 s)" % swept)
	_check(p.hp == p.max_hp, "circling hurts nobody")
	# The crouch is the warning, then the lunge bites.
	h.rest = 0.0
	t = await _wait(func(): return h.mode == "crouch", 60)
	_check(t >= 0, "it crouches before it lunges")
	var crouch := await _wait(func(): return h.mode != "crouch", 90)
	_check(absf(float(crouch) / 60.0 - Hound.CROUCH_TIME) < 0.06, "the crouch lasts its warning time (%.2f s)" % (float(crouch) / 60.0))
	_check(h.mode == "lunge", "then it lunges")
	await _wait(func(): return h.mode != "lunge", 60)
	_check(is_equal_approx(p.hp, p.max_hp - Hound.BITE * FoeHarm.HARDER), "the lunge bites a player who stood still (%.0f)" % (p.max_hp - p.hp))
	_check(h.mode == "recover", "after the lunge it stands a moment")
	# A lunge at a player who has stepped aside misses.
	await _reset()
	h = _put("hound", Vector2(Hound.RING, 0))
	h.rest = 0.0
	await _wait(func(): return h.mode == "crouch", 120)
	await _wait(func(): return h.mode == "crouch" and h.mode_t < Hound.LOCK_TIME, 60)
	p.global_position += Vector2(0, 90)
	p.reset_physics_interpolation()
	await _wait(func(): return h.mode == "recover", 90)
	_check(p.hp == p.max_hp, "a lunge misses a player who stepped aside once its aim was set")
	# A hit in the crouch knocks it out of the lunge.
	await _reset()
	h = _put("hound", Vector2(Hound.RING, 0))
	h.rest = 0.0
	await _wait(func(): return h.mode == "crouch", 120)
	_strike(h)
	await _frames(1)
	_check(h.mode == "recover", "a hit while it crouches stops the lunge")
	await _frames(60)
	_check(p.hp == p.max_hp, "and nobody is bitten")
	# It dies like anything else.
	_strike(h, 999.0)
	await _frames(2)
	_check(not is_instance_valid(h) or h.dead, "a hound can be killed")


## The goblins' war dog (version 64; Darren: "the wolfs at the goblin camp can have scrap armour and red eyes"): a
## hound in scrap armour, from the Art builder's hound sheet, that fights as a hound does.
func _scrap_hound() -> void:
	await _reset()
	var h = _put("scrap_hound", Vector2(260, 0))
	await _frames(2)
	_check(h.kind == "scrap_hound" and h.is_in_group("hounds") and not h.elite, "a scrap hound is a hound of its own kind")
	_check(is_equal_approx(h.max_hp, Hound.HP * ScrapHound.HP_MORE), "its plate gives it more health than a wild hound (%.0f against %.0f)" % [h.max_hp, Hound.HP])
	var sp: Dictionary = h._sprite()
	_check(not sp.is_empty() and Art.json(Foe.BOOK).get("enemies", {}).has("scrap_hound") and h._art_info().get("views", "") == "eight", "it is drawn from its own pictures (the approved war dog, version 119)")
	var wild = _put("hound", Vector2(-260, 0))
	await _frames(2)
	_check(wild._art_info() != h._art_info() and not wild._sprite().is_empty(), "and a wild hound keeps its own pictures")
	wild.queue_free()
	var t := await _wait(func(): return h.mode == "crouch", 400)
	_check(t >= 0, "it circles and crouches as a hound does")
	_check(str(h._sprite().get("anim", "")) == "crouch", "with its own crouch")
	_check(not Make.knows("scrap_hound_elite"), "it has no elite")


## Version 127 (Darren: enemies "annoying to fight rn with running away constantly"): a blow holds an ordinary enemy
## until the next one and pushes it only part of the way unless it is the finisher; for a moment after a hit a slinger
## or shaman stands its ground and a hound does not go back out to its circle.
func _held_by_blows() -> void:
	await _reset()
	p.unhurt = true
	var s = _put("slinger", Vector2(60, 0))
	s.max_hp = 9999.0
	s.hp = 9999.0
	await _frames(2)
	p.finishing = false
	p._hit_enemy(s, 1.0, Vector2.RIGHT, 240.0, 0.16, 0.05)
	_check(s.hit_stun >= EnemyScript.HIT_HOLD - 0.001, "a light blow holds a slinger at least %.2f s (%.2f)" % [EnemyScript.HIT_HOLD, s.hit_stun])
	_check(absf(s.knock.length() - 240.0 * EnemyScript.HIT_PUSH) < 1.0, "and pushes it only part of the way (%.0f of 240)" % s.knock.length())
	_check(s.pressed > EnemyScript.PRESSED - 0.01, "and keeps it from backing off for %.1f s" % EnemyScript.PRESSED)
	var most := 0.0
	for i in int((EnemyScript.PRESSED - 0.1) * 60.0):
		await physics_frame
		most = maxf(most, s.global_position.distance_to(p.global_position))
	_check(most < 90.0, "a slinger just hit stands its ground though you are near (at most %.0f away)" % most)
	var gone := await _wait(func(): return s.global_position.distance_to(p.global_position) > 110.0, 150)
	_check(gone >= 0, "and backs off again once you leave it alone")
	var f = _put("slinger", Vector2(0, 60))
	f.max_hp = 9999.0
	f.hp = 9999.0
	await _frames(2)
	p.finishing = true
	p._hit_enemy(f, 1.0, Vector2.DOWN, 400.0, 0.3, 0.09)
	p.finishing = false
	_check(absf(f.knock.length() - 400.0) < 1.0, "the combo's finisher pushes it the whole way (%.0f of 400)" % f.knock.length())
	await _reset()
	p.unhurt = true
	var sh = _put("shaman", Vector2(60, 0))
	sh.max_hp = 9999.0
	sh.hp = 9999.0
	await _frames(2)
	p._hit_enemy(sh, 1.0, Vector2.RIGHT, 240.0, 0.16, 0.05)
	most = 0.0
	for i in int((EnemyScript.PRESSED - 0.1) * 60.0):
		await physics_frame
		most = maxf(most, sh.global_position.distance_to(p.global_position))
	_check(most < 90.0, "so does a shaman (at most %.0f away)" % most)
	await _reset()
	p.unhurt = true
	var h = _put("hound", Vector2(70, 0))
	h.max_hp = 9999.0
	h.hp = 9999.0
	h.ring_off = 0.0      # (each keeps a distance of its own, thrown at birth; the nearest circle, 104, is short of the 105 below)
	await _frames(2)
	h.rest = 99.0
	p._hit_enemy(h, 1.0, Vector2.RIGHT, 240.0, 0.16, 0.05)
	h.rest = 99.0
	most = 0.0
	for i in int((EnemyScript.PRESSED - 0.1) * 60.0):
		await physics_frame
		most = maxf(most, h.global_position.distance_to(p.global_position))
	_check(most < 95.0, "a hound just hit does not go back out to its circle (at most %.0f away)" % most)
	gone = await _wait(func(): return h.global_position.distance_to(p.global_position) > 105.0, 150)
	_check(gone >= 0, "and does once you leave it alone")
	await _reset()
	var g = _put("goblin", Vector2(50, 0))
	await _frames(2)
	p._hit_enemy(g, 1.0, Vector2.RIGHT, 240.0, 0.16, 0.05)
	_check(g.hit_stun == 0.0 and g.knock.length() == 0.0, "a Goblin Warrior is still neither held nor pushed (it comes to you)")
	await _reset()


func _hound_pack() -> void:
	await _reset()
	var hounds: Array = []
	for i in 3:
		var h = _put("hound", Vector2.from_angle(float(i) * 2.1) * 150.0)
		h.rest = 0.0
		hounds.append(h)
	var most := 0
	var starts: Array = []         # the ticks a crouch began on
	var were := 0
	var bunched := 0               # (version 74: how long, in ticks, the pack stood bunched on one side of you once it had come up.
	var longest := 0               # One lunging, or getting up from it, does not count: a lunge carries it past you to where the others
	                               # are, and all three are on one side until it is up again, some 15 ticks: 1 try in 100)
	for i in 420:
		await physics_frame
		p.hp = p.max_hp
		var now := 0
		for h in hounds:
			if h.mode in ["crouch", "lunge"]:
				now += 1
		most = maxi(most, now)
		if now > were:
			starts.append(i)
		were = now
		if i >= 120:
			var spread := _spread(hounds)
			var busy := hounds.any(func(h): return h.mode in ["lunge", "recover"])
			bunched = bunched + 1 if spread < 0.8 and not busy else 0
			longest = maxi(longest, bunched)
	_check(most == 1, "in a pack of three, one hound lunges at a time (%d at once)" % most)
	_check(starts.size() >= 3 and _least_gap(starts) >= Hound.TURNS - 0.02, "and they take turns: at least 1.5 s from one crouch to the next (%d of them, %.2f s at the least)" % [starts.size(), _least_gap(starts)])
	_check(longest <= 8, "the pack stays on more than one side of you (bunched for %d ticks in a row at the longest)" % longest)
	# The surer way to see it: all three on one side, all circling the same way round and none about to lunge. They go
	# apart. (The check above lets most packs through that do not spread: 6 of 150 were caught with SPREAD_SHARE 0.)
	await _reset()
	hounds.clear()
	for i in 3:
		var h = _put("hound", Vector2.from_angle(-0.2 + float(i) * 0.2) * 150.0)
		h.side = 1.0
		h.rest = 99.0
		hounds.append(h)
	var apart := await _wait(func(): p.hp = p.max_hp; return _spread(hounds) > SPREAD_FAR, 75)
	_check(apart >= 0, "three hounds on one side of you go apart (%.1f of a half circle after %d ticks)" % [_spread(hounds) / PI, apart])
	# Four or more: two may go at once.
	await _reset()
	hounds.clear()
	for i in 4:
		var h = _put("hound", Vector2.from_angle(float(i) * 1.6) * 150.0)
		hounds.append(h)
	most = 0
	starts.clear()
	var was := {}
	for i in 600:
		await physics_frame
		p.hp = p.max_hp
		var now := 0
		for h in hounds:
			if h.mode in ["crouch", "lunge"]:
				now += 1
			if h.mode == "crouch" and was.get(h, "") != "crouch":
				starts.append(i)
			was[h] = h.mode
		most = maxi(most, now)
	_check(most <= 2, "in a pack of four, never more than two at once (%d)" % most)
	_check(starts.size() >= 4 and _least_gap(starts) >= Hound.TURNS - 0.02, "and they too take turns at one player (%d crouches, %.2f s apart at the least)" % [starts.size(), _least_gap(starts)])


## The shortest time between two of these ticks that follow each other, in seconds.
func _least_gap(ticks: Array) -> float:
	var least := INF
	for i in range(1, ticks.size()):
		least = minf(least, float(ticks[i] - ticks[i - 1]) / 60.0)
	return least


## The widest angle between two of them, seen from the player.
func _spread(hounds: Array) -> float:
	var most := 0.0
	for a in hounds.size():
		for b in range(a + 1, hounds.size()):
			most = maxf(most, absf(angle_difference((hounds[a].global_position - p.global_position).angle(), (hounds[b].global_position - p.global_position).angle())))
	return most


func _slinger() -> void:
	await _reset()
	var s = _put("slinger", Vector2(200, 0))
	s.reload = 0.2
	await _frames(2)
	_check(s.max_hp == Slinger.HP and not s._sprite().is_empty(), "a slinger has its health and its pictures")
	var t := await _wait(func(): return s.mode == "windup", 60)
	_check(t >= 0, "a slinger whirls its sling before it throws")
	var wind := await _wait(func(): return s.mode != "windup", 90)
	_check(absf(float(wind) / 60.0 - Slinger.WINDUP) < 0.06, "the whirl lasts its warning time (%.2f s)" % (float(wind) / 60.0))
	var rocks := get_nodes_in_group("hazards")
	_check(rocks.size() == 1 and rocks[0].kind == "pebble", "then a pebble is in the air")
	if rocks.size() == 1:
		_check(rocks[0].to.distance_to(p.global_position) < 4.0, "aimed at where you stand")
	_check(p.hp == p.max_hp, "a pebble in the air has hurt nobody yet")
	var land := await _wait(func(): return get_nodes_in_group("hazards").is_empty(), 90)
	_check(absf(float(land) / 60.0 - Slinger.FLIGHT) < 0.06, "it lands after its flight (%.2f s)" % (float(land) / 60.0))
	_check(is_equal_approx(p.hp, p.max_hp - Slinger.PEBBLE * FoeHarm.HARDER), "and hits a player who stood on the spot (%.0f)" % (p.max_hp - p.hp))
	# Step off the spot and it misses.
	await _reset()
	s = _put("slinger", Vector2(200, 0))
	s.reload = 0.1
	await _wait(func(): return not get_nodes_in_group("hazards").is_empty(), 120)
	p.global_position += Vector2(0, 80)
	p.reset_physics_interpolation()
	await _wait(func(): return get_nodes_in_group("hazards").is_empty(), 90)
	_check(p.hp == p.max_hp, "a pebble misses a player who stepped off the spot")
	# A hit while it whirls spoils the throw.
	await _reset()
	s = _put("slinger", Vector2(200, 0))
	s.reload = 0.1
	await _wait(func(): return s.mode == "windup", 60)
	_strike(s)
	await _frames(20)
	_check(s.mode == "move" and get_nodes_in_group("hazards").is_empty(), "a hit while it whirls spoils the throw")
	# Come close and it backs away, slower than you walk.
	await _reset()
	s = _put("slinger", Vector2(80, 0))
	s.reload = 99.0
	var d0: float = s.global_position.distance_to(p.global_position)
	await _frames(40)
	var d1: float = s.global_position.distance_to(p.global_position)
	_check(d1 > d0 + 30.0, "it backs away from a player who comes close (%d to %d)" % [int(d0), int(d1)])
	_check(Slinger.FLEE < p.MOVE_SPEED * 0.7, "and backs away slower than you walk")
	# Too far, it comes nearer; in between, it holds its ground.
	await _reset()
	s = _put("slinger", Vector2(420, 0))
	s.reload = 99.0
	await _frames(120)
	_check(s.global_position.distance_to(p.global_position) < 330.0, "it comes nearer a player who is too far to hit")
	await _wait(func(): return s.velocity.length() < 1.0, 240)
	var hold: float = s.global_position.distance_to(p.global_position)
	_check(hold >= Slinger.NEAR and hold <= Slinger.FAR + 10.0, "and stops a good throw away (%d)" % int(hold))


## The Goblin Warrior (version 81): it comes at you, raises its cleaver and chops; a hit while it is up spoils the chop;
## its buckler never blocks; at most CROWD of a group chop at one player at once.
func _goblin() -> void:
	await _reset()
	_check(Make.knows("goblin") and not Make.knows("goblin_elite"), "the Goblin Warrior can be made, and has no elite")
	var w = _put("goblin", Vector2(220, 0))
	w.wait = 0.0
	await _frames(2)
	_check(w.max_hp == Goblin.HP and not w._sprite().is_empty(), "a Goblin Warrior has its health and its pictures")
	var near := await _wait(func(): return w.global_position.distance_to(p.global_position) < Goblin.REACH + 8.0, 180)
	_check(near >= 0, "it comes straight at you")
	var t := await _wait(func(): return w.mode == "windup", 60)
	_check(t >= 0 and w._sprite()["anim"] == "windup", "close to you it raises its cleaver")
	_check(p.hp == p.max_hp, "nobody is hurt while the cleaver is up")
	var wind := await _wait(func(): return w.mode != "windup", 90)
	_check(absf(float(wind) / 60.0 - Goblin.WINDUP) < 0.06, "the cleaver is up for its warning time (%.2f s)" % (float(wind) / 60.0))
	await _frames(2)
	_check(w.mode == "chop" and w._sprite()["anim"] == "chop", "then it chops")
	_check(is_equal_approx(p.hp, p.max_hp - Goblin.CHOP * FoeHarm.HARDER), "and the chop hits a player in front of it (%.0f)" % (p.max_hp - p.hp))
	var rest := await _wait(func(): return w.mode == "close", 120)
	_check(rest >= 0 and absf(float(rest) / 60.0 - (Goblin.CHOP_TIME + Goblin.REST)) < 0.1, "the cleaver rests on the ground a moment after (%.2f s)" % (float(rest) / 60.0))
	_check(w.wait >= Goblin.WAIT_MIN - 0.02 and w.wait <= Goblin.WAIT_MAX + 0.02, "and it waits a little before the next chop (%.2f s)" % w.wait)
	# Its buckler is for looks: a blow from the front lands.
	var before: float = w.hp
	_strike(w, 5.0)
	_check(is_equal_approx(w.hp, before - 5.0), "its buckler never blocks: a blow from in front lands")
	# A hit while the cleaver is up spoils the chop.
	await _reset()
	w = _put("goblin", Vector2(36, 0))
	w.wait = 0.0
	await _wait(func(): return w.mode == "windup", 60)
	_strike(w, 1.0)
	_check(w.mode != "windup", "a hit while the cleaver is up spoils the chop")
	await _frames(int(Goblin.WINDUP * 60.0) + 10)
	_check(p.hp == p.max_hp, "and nobody is hurt")
	# A player who got behind it is not hit.
	await _reset()
	w = _put("goblin", Vector2(36, 0))
	w.wait = 0.0
	await _wait(func(): return w.mode == "windup" and w.mode_t < Goblin.LOCK_TIME - 0.02, 90)
	p.global_position = w.global_position + Vector2(40, 0)
	p.reset_physics_interpolation()
	await _wait(func(): return w.mode == "rest", 60)
	_check(p.hp == p.max_hp, "the chop misses a player who got behind it")
	# Four of them at one player: at most CROWD chop at once, the others go round to the sides.
	await _reset()
	p.unhurt = true
	var four: Array = []
	for k in 4:
		four.append(_put("goblin", Vector2(160, 0).rotated(TAU * float(k) / 4.0 + 0.3)))
	var most := 0
	var flanked := false
	for f in 360:
		await physics_frame
		var n := 0
		for e in four:
			if e.at_it(p):
				n += 1
			if e.mode == "flank":
				flanked = true
		most = maxi(most, n)
	_check(most <= Goblin.CROWD and most >= 1, "of four at one player at most %d are in to chop at once (%d)" % [Goblin.CROWD, most])
	_check(flanked, "and the others wait their turn at the sides")
	p.unhurt = false


func _brute() -> void:
	await _reset()
	var b = _put("scrap_brute", Vector2(200, 0))
	b.facing = Vector2.LEFT
	await _frames(2)
	_check(b.max_hp == ScrapBrute.HP and not b._sprite().is_empty(), "a Scrap Brute has its health and its pictures")
	# The shield stops a blow from the front; one from behind lands.
	b.cool = 99.0
	_strike(b, 10.0)
	_check(b.hp == b.max_hp, "a blow on the shield does nothing")
	_check(b._sprite()["anim"] == "block", "and shows on the shield")
	_strike(b, 10.0, b.global_position + Vector2(60, 0))
	_check(is_equal_approx(b.hp, b.max_hp - 10.0), "a blow from behind lands")
	_strike(b, 10.0, b.global_position + Vector2(0, 60))
	_check(is_equal_approx(b.hp, b.max_hp - 20.0), "and one from the side")
	var edge := Vector2.from_angle(deg_to_rad(ScrapBrute.GUARD - 5.0))
	_strike(b, 10.0, b.global_position + Vector2(-edge.x, edge.y) * 60.0)
	_check(is_equal_approx(b.hp, b.max_hp - 20.0), "the shield covers its arc to each side")
	# What rides on a blocked blow is stopped too.
	_strike(b, 10.0)
	b.apply_stun(2.0)
	_check(b.stun_time <= 0.0 and not b.add_stagger(99.0), "a blocked blow stuns and staggers nothing")
	await _frames(2)
	# Version 75 (Darren: "the snipe bow skill to be able to hit through the brutes shield for half damage"): an arrow
	# is still blocked, a Snipe goes through for half.
	b.hp = b.max_hp
	var shot: int = p._rune_arrow("volley", Vector2.RIGHT, 10.0, Color.WHITE).get_instance_id()
	await _wait(func(): return not is_instance_id_valid(shot) or b.hp < b.max_hp, 60)
	await _frames(2)
	_check(b.hp == b.max_hp, "an arrow on the shield does nothing")
	shot = p._rune_arrow("snipe", Vector2.RIGHT, 10.0, Color.WHITE).get_instance_id()
	await _wait(func(): return not is_instance_id_valid(shot) or b.hp < b.max_hp, 60)
	var through: float = b.max_hp - b.hp
	_check(through > 0.0 and b.facing.dot(Vector2.LEFT) > 0.9, "a Snipe on the shield goes through (%.1f)" % through)
	_check(b.stun_time <= 0.0, "with nothing riding on it (no stun)")
	await _frames(20)
	b.hp = b.max_hp
	b.facing = Vector2.RIGHT          # (its back to you: the whole Snipe lands)
	shot = p._rune_arrow("snipe", Vector2.RIGHT, 10.0, Color.WHITE).get_instance_id()
	await _wait(func(): return not is_instance_id_valid(shot) or b.hp < b.max_hp, 60)
	var whole: float = b.max_hp - b.hp
	_check(whole > 0.0 and absf(through - whole * SwingBuild.SNIPE_SHIELD) < whole * 0.06, "for half of what lands from behind (%.1f of %.1f)" % [through, whole])
	b.facing = Vector2.LEFT
	b.hp = b.max_hp - 20.0
	b.stun_time = 0.0
	await _frames(2)
	# It turns its shield to you, but slowly.
	p.global_position = b.global_position + Vector2(0, 150)
	p.reset_physics_interpolation()
	await _frames(6)
	_check(absf(b.facing.angle_to(Vector2.DOWN)) > 0.8, "it does not turn at once")
	await _frames(60)
	_check(absf(b.facing.angle_to((p.global_position - b.global_position).normalized())) < 0.3, "but it does turn its shield to you")
	# The swing: a warning, a blow in front of it, then it is open.
	await _reset()
	b = _put("scrap_brute", Vector2(48, 0))
	b.facing = Vector2.LEFT
	b.cool = 0.0
	var t := await _wait(func(): return b.mode == "windup", 60)
	_check(t >= 0, "close to you it raises its weapon")
	_strike(b, 10.0)
	_check(b.hp == b.max_hp, "the shield is still up while its weapon is raised")
	var wind := await _wait(func(): return b.mode != "windup", 90)
	_check(absf(float(wind) / 60.0 - ScrapBrute.WINDUP) < 0.06, "its weapon is up for its warning time (%.2f s)" % (float(wind) / 60.0))
	await _wait(func(): return b.mode == "open", 40)
	_check(is_equal_approx(p.hp, p.max_hp - ScrapBrute.CLUB * FoeHarm.HARDER), "the swing hits a player in front of it (%.0f)" % (p.max_hp - p.hp))
	_check(b.mode == "open" and not b.guarding(), "after the swing its shield is down")
	_strike(b, 10.0)
	_check(is_equal_approx(b.hp, b.max_hp - 10.0), "and a blow from the front lands")
	var open := await _wait(func(): return b.mode != "open", 120)
	_check(absf(float(open) / 60.0 - ScrapBrute.OPEN) < 0.1, "it is open for a second (%.2f s)" % (float(open) / 60.0))
	_check(b.guarding(), "then the shield is up again")
	# A player behind it when it swings is not hit.
	await _reset()
	b = _put("scrap_brute", Vector2(48, 0))
	b.facing = Vector2.LEFT
	b.cool = 0.0
	await _wait(func(): return b.mode == "windup" and b.mode_t < ScrapBrute.WINDUP - ScrapBrute.LOCK_TIME - 0.02, 90)
	p.global_position = b.global_position + Vector2(50, 0)
	p.reset_physics_interpolation()
	await _wait(func(): return b.mode == "open", 90)
	_check(p.hp == p.max_hp, "the swing misses a player who got behind it")
	# Stunned, its shield is down.
	await _reset()
	b = _put("scrap_brute", Vector2(120, 0))
	b.facing = Vector2.LEFT
	b.cool = 99.0
	b.stun_time = 1.0
	_strike(b, 10.0)
	_check(is_equal_approx(b.hp, b.max_hp - 10.0), "a stunned brute's shield is down")


## Version 130 (the Bible's rule, Darren 17 December): blows on the shield break it.
func _blows(b, n: int, weight: int) -> void:
	for i in n:
		b.blow_weight = weight
		_strike(b, 10.0)


func _brute_breaks() -> void:
	await _reset()
	var b = _put("scrap_brute", Vector2(120, 0))
	b.facing = Vector2.LEFT
	b.cool = 99.0
	await _frames(2)
	_blows(b, ScrapBrute.BREAK_HITS - 1, 1)
	_check(b.guarding() and not b.broken and b.hp == b.max_hp, "%d blows on a brute's shield do not break it" % (ScrapBrute.BREAK_HITS - 1))
	_blows(b, 1, 1)
	_check(b.broken and not b.guarding() and not b.carries_shield(), "the %dth breaks it" % ScrapBrute.BREAK_HITS)
	_check(b.hp == b.max_hp and absf(b.stun_time - ScrapBrute.BREAK_STUN) < 0.02, "the breaking blow does no harm but stuns it %.1f s" % b.stun_time)
	# THE APPROVED PICTURES WITHOUT THE SHIELD (version 141, Darren 22 December: "yes hes good"): from the blow that
	# breaks it a plain brute is drawn from `brute_broken`, its shattering strip first, played once.
	var book: Dictionary = Art.json(Foe.BOOK).get("enemies", {})
	var whole: Dictionary = book.get("brute", {})
	var bare: Dictionary = book.get(ScrapBrute.BROKEN_ART, {})
	_check(not bare.is_empty() and b.art_name() == ScrapBrute.BROKEN_ART, "a brute whose shield has broken is drawn from its own pictures, without the shield (%s)" % b.art_name())
	var twins := not bare.is_empty()
	var files := 0
	for name in whole.get("strips", {}):
		var w: Dictionary = whole["strips"][name]
		var t: Dictionary = bare.get("strips", {}).get(name, {})
		var tex := Art.texture(str(t.get("file", ""))) if t.has("file") else null
		if t.is_empty() or tex == null or int(t["frames"]) != int(w["frames"]) or float(t["fps"]) != float(w["fps"]) or t.get("ms") != w.get("ms") \
				or tex.get_width() != int(whole["frame"][0]) * int(w["frames"]) or tex.get_height() != int(whole["frame"][1]):
			twins = false
		files += 1
	_check(twins and files >= 33 and bare.get("frame") == whole.get("frame") and bare.get("origin_feet") == whole.get("origin_feet") and bare.get("stand_w") == whole.get("stand_w"),
		"every one of the brute's %d strips has its twin without the shield: the same frames, pace, picture size and feet, so nothing else about him changes" % files)
	var sp: Dictionary = b._sprite()
	_check(str(sp.get("anim", "")) == "crack" and str(sp.get("shown", "")).begins_with("crack") and int(sp.get("frames", 0)) == 1 and is_equal_approx(b.crack_len(), 0.07),
		"first the shield cracks: one frame, from the blow that broke it (%s, %.2f s)" % [sp.get("shown", ""), b.crack_len()])
	_check(not (bare.get("strips", {}) as Dictionary).has("break"), "(the old shattering strip, with flat pieces painted in, is not in the game)")
	# THE SHIELD'S PIECES (Darren, 22 December: "yeah go for it"): a thing of their own in the world, at his feet.
	var bits = b.pieces
	var feet: Vector2 = b.global_position + b._feet()
	_check(bits != null and is_instance_valid(bits) and bits.get_parent() == b.get_parent() and not bits.visible and is_equal_approx(bits.wait, 0.07),
		"its pieces are a thing of their own in the world, kept back while the crack shows")
	if bits != null and is_instance_valid(bits):
		_check(bits.at.distance_to(feet) < 0.01 and is_equal_approx(bits.px, b.art_px()) and bits.frames == 13 and is_equal_approx(bits.flight(), 0.65) and bits.origin == Vector2(66, 82),
			"they start at his feet, at his own pixel size: 13 frames in 0.65 s")
		_check(bits.flip == (b.left_now and not b.back_now and not b.front_now) and bits.behind == b.back_now, "mirrored as he is, and behind him only when he faces away (flip %s, behind %s)" % [bits.flip, bits.behind])
		var cracked := 0
		var flown: Array = []
		var over := true
		for k in 60:
			await physics_frame
			await process_frame
			if not is_instance_valid(bits):
				break
			sp = b._sprite()
			if str(sp.get("anim", "")) == "crack":
				cracked += 1
				if bits.visible:
					over = false
			if bits.visible and not bits.lying:
				if flown.is_empty() or int(flown[-1]) != bits.frame():
					flown.append(bits.frame())
				# (Over him: a hair further down the screen than he stands, so the world draws them after him.)
				if bits.global_position.y <= b.global_position.y or bits.z_index != 0:
					over = false
			if bits.lying:
				break
		sp = b._sprite()
		_check(cracked >= 3 and cracked <= 6 and str(sp.get("anim", "")) != "crack" and b._art_tex(str(sp.get("shown", ""))) == sp.get("tex"),
			"the crack shows for its 70 ms (%d ticks), then he stands stunned without the shield (%s)" % [cracked, sp.get("anim", "")])
		_check(flown.size() >= 10 and flown[0] == 0 and over, "then the pieces fly, each frame in turn, drawn over him as he faces the side (%s)" % str(flown))
		_check(is_instance_valid(bits) and bits.lying and bits.frame() == 12 and bits.z_index == ShieldPieces.LYING_Z and bits.z_index < 0 and bits.global_position.distance_to(feet) < 0.01,
			"landed, their last frame lies on the ground where his feet were, under everybody")
		# They are not his: he walks off, and dies, and they lie there.
		b.global_position += Vector2(60, 0)
		await _frames(2)
		_check(is_instance_valid(bits) and bits.global_position.distance_to(feet) < 0.01, "they do not follow him")
		bits.t = bits.flight() + bits.lie - 0.05
		await _frames(8)
		_check(is_instance_valid(bits) and bits.modulate.a < 1.0 and bits.modulate.a > 0.5 and is_equal_approx(bits.lie, 5.0) and is_equal_approx(bits.fade, 1.0), "after 5 s they begin to fade (%.2f)" % bits.modulate.a)
		bits.t = bits.flight() + bits.lie + bits.fade - 0.02
		await _frames(6)
		_check(not is_instance_valid(bits), "and a second later they are gone")
		b.global_position -= Vector2(60, 0)
	# Seen from behind, the pieces are behind him in every frame (the facing-away rule: the body is in front).
	var away = _put("scrap_brute", Vector2(120, 80))
	away.facing = Vector2.UP
	away.cool = 99.0
	await _frames(3)
	_blows(away, ScrapBrute.BREAK_HITS, 1)
	_check(away.broken, "(another, with its back to us; its shield breaks from the front it faces)")
	var back_bits = away.pieces
	_check(back_bits != null and is_instance_valid(back_bits) and back_bits.behind and not back_bits.flip and back_bits.texture == Art.texture("foes/new/brute_shards_back.png"),
		"a brute seen from behind throws the pieces drawn for that view")
	if back_bits != null and is_instance_valid(back_bits):
		var under := true
		var seen_fly := 0
		for k in 50:
			await physics_frame
			await process_frame
			if not is_instance_valid(back_bits) or back_bits.lying:
				break
			if back_bits.visible:
				seen_fly += 1
				if back_bits.global_position.y >= away.global_position.y:
					under = false
		_check(under and seen_fly >= 30, "and they are drawn behind him all the way down (%d ticks)" % seen_fly)
	if back_bits != null and is_instance_valid(back_bits):
		back_bits.queue_free()
	away.queue_free()
	await _frames(2)
	_check(is_equal_approx(b.body_w(), float(whole["stand_w"]) * b.art_px() * 0.8), "he takes the room he took and is drawn at the size he was")
	b.stun_time = 0.0
	_strike(b, 10.0)
	_check(is_equal_approx(b.hp, b.max_hp - 10.0), "after that a blow from the front lands")
	await _frames(int(ScrapBrute.OPEN * 60.0) + 10)
	_strike(b, 10.0)
	_check(is_equal_approx(b.hp, b.max_hp - 20.0), "and the shield stays broken")
	# A hammer's finisher counts twice.
	await _reset()
	b = _put("scrap_brute", Vector2(120, 0))
	b.facing = Vector2.LEFT
	b.cool = 99.0
	await _frames(2)
	_blows(b, ScrapBrute.BREAK_HITS / 2, 2)
	_check(b.broken, "%d hammer finishers break it" % (ScrapBrute.BREAK_HITS / 2))
	# A rune's effect counts once a use, however many of its pieces land.
	await _reset()
	b = _put("scrap_brute", Vector2(120, 0))
	b.facing = Vector2.LEFT
	b.cool = 99.0
	await _frames(2)
	_blows(b, 5, 0)
	await _frames(10)
	_blows(b, 3, 0)
	_check(b.shield_hits == 1, "a rune's hits close together count once (%d)" % b.shield_hits)
	await _frames(int(ScrapBrute.RUNE_USE * 60.0) + 6)
	_blows(b, 1, 0)
	_check(b.shield_hits == 2, "a later use counts again (%d)" % b.shield_hits)
	# What the player hands over.
	_check(p._blow_weight(null) == 1, "the player's plain blow counts 1")
	# The elite's bronze shield takes more, and once broken it never bashes and swings faster.
	await _reset()
	b = _put("scrap_brute_elite", Vector2(48, 0))
	b.facing = Vector2.LEFT
	b.cool = 99.0
	await _frames(2)
	_blows(b, ScrapBrute.ELITE_BREAK_HITS - 1, 1)
	_check(not b.broken, "%d blows do not break the elite's shield" % (ScrapBrute.ELITE_BREAK_HITS - 1))
	_blows(b, 1, 1)
	_check(b.broken, "the %dth does" % ScrapBrute.ELITE_BREAK_HITS)
	_check(b.art_name() == "brute_elite" and str(b._sprite().get("anim", "")) != "break", "the elite keeps his own pictures, shield and all, until his are drawn (%s)" % b.art_name())
	b.stun_time = 0.0
	b.attacks = ScrapBrute.BASH_EVERY - 1
	b.cool = 0.0
	await _wait(func(): return b.mode in ["windup", "bash_windup"], 120)
	_check(b.mode == "windup", "with its shield gone it swings instead of bashing (%s)" % b.mode)
	var wind := await _wait(func(): return b.mode != "windup", 90)
	var want: float = ScrapBrute.WINDUP / ScrapBrute.BROKEN_PACE
	_check(absf(float(wind) / 60.0 - want) < 0.05, "and its warning is shorter (%.2f s, want %.2f)" % [float(wind) / 60.0, want])


func _shaman() -> void:
	await _reset()
	var s = _put("shaman", Vector2(260, 0))
	await _frames(2)
	_check(s.max_hp == Shaman.HP and not s._sprite().is_empty(), "a shaman has its health and its pictures")
	s.cast_in = 0.1
	var t := await _wait(func(): return s.mode == "cast", 60)
	_check(t >= 0, "a shaman raises its staff")
	var cast := await _wait(func(): return s.mode != "cast", 120)
	_check(absf(float(cast) / 60.0 - Shaman.CAST_TIME) < 0.06, "for its warning time (%.2f s)" % (float(cast) / 60.0))
	_check(get_nodes_in_group("bats").size() == 1, "and a bat comes")
	# A hit while the staff is up spoils the call.
	s.cast_in = 0.0
	await _wait(func(): return s.mode == "cast", 30)
	_strike(s)
	await _frames(70)
	_check(get_nodes_in_group("bats").size() == 1, "a hit while the staff is up spoils the call")
	# It never keeps more than its number.
	for i in 8:
		s.cast_in = 0.0
		await _frames(int(Shaman.CAST_TIME * 60.0) + 8)
		p.hp = p.max_hp
	_check(get_nodes_in_group("bats").size() == Shaman.BATS, "it keeps %d bats and no more (%d)" % [Shaman.BATS, get_nodes_in_group("bats").size()])
	# The bats nip.
	s.cast_in = 99.0
	p.hp = p.max_hp
	p.invuln = 0.0
	t = await _wait(func(): return p.hp < p.max_hp, 400)
	_check(t >= 0 and is_equal_approx(p.max_hp - p.hp, Bat.NIP * FoeHarm.HARDER), "a bat swoops and nips (%.0f)" % (p.max_hp - p.hp))
	# One blow kills a bat.
	var bat = get_nodes_in_group("bats")[0]
	_strike(bat, 5.0)
	await _frames(2)
	_check(get_nodes_in_group("bats").size() == Shaman.BATS - 1, "one blow kills a bat")
	# It keeps away from you.
	p.global_position = s.global_position + Vector2(-70, 0)
	p.reset_physics_interpolation()
	var d0: float = s.global_position.distance_to(p.global_position)
	await _frames(40)
	_check(s.global_position.distance_to(p.global_position) > d0 + 20.0, "a shaman backs away from a player who comes close")
	# Kill the shaman and the bats scatter.
	_strike(s, 999.0)
	await _frames(3)
	_check(get_nodes_in_group("bats").is_empty(), "kill the shaman and its bats scatter")
	# It stands behind the other goblins.
	await _reset()
	var front = _put("slinger", Vector2(200, 0))
	front.reload = 99.0
	s = _put("shaman", Vector2(150, 60))
	s.cast_in = 99.0
	await _frames(240)
	_check(s.global_position.distance_to(p.global_position) > front.global_position.distance_to(p.global_position) + 30.0, "a shaman stands behind the other goblins")


## Version 69. Darren, 28 November 2026: "make the elites more unique ... like a meaner and bigger variant of the
## original enemie." Each elite is bigger than its kind (its reach and its picture, not its body against the rock) and
## walks faster.
func _elites_bigger() -> void:
	for kind in ["hound", "slinger", "scrap_brute", "shaman"]:
		await _reset()
		var a = _put(kind, Vector2(160, -60))
		var b = _put(kind + "_elite", Vector2(160, 60))
		await _frames(2)
		_check(is_equal_approx(b.radius, a.radius * Foe.ELITE_SIZE), "an elite %s reaches %.2f times as far as its kind (%.1f against %.1f)" % [kind, Foe.ELITE_SIZE, b.radius, a.radius])
		var shape_a: CircleShape2D = null
		var shape_b: CircleShape2D = null
		for c in a.get_children():
			if c is CollisionShape2D:
				shape_a = c.shape
		for c in b.get_children():
			if c is CollisionShape2D:
				shape_b = c.shape
		_check(shape_a != null and shape_b != null and is_equal_approx(shape_a.radius, shape_b.radius), "...but its body against the rock is its kind's, so it fits the same tunnels")
		var drawn_big := bool(b._art_info().get("drawn_big", false))
		var share := float(b._art_info().get("drawn_share", 1.0))   # (the new look's elites, version 115)
		var want := 1.0 if drawn_big else maxf(Foe.ELITE_SIZE / share, 1.0)
		_check(is_equal_approx(b.art_scale, want) and is_equal_approx(a.art_scale, 1.0), "its picture is drawn %s" % ("as the Art builder drew it, bigger" if drawn_big else "%.2f times bigger (a stand-in)" % want))
		_check(b._head_y() < a._head_y() - 4.0, "its health bar sits higher, over its bigger head (%.0f against %.0f)" % [b._head_y(), a._head_y()])
		_check(is_equal_approx(b.pace(), Foe.ELITE_SPEED) and is_equal_approx(a.pace(), 1.0), "it walks %.2f times as fast" % Foe.ELITE_SPEED)
		var va: Vector2 = a._go(a.global_position + Vector2(-200, 0), 100.0, 1.0 / 60.0)
		var vb: Vector2 = b._go(b.global_position + Vector2(-200, 0), 100.0, 1.0 / 60.0)
		_check(is_equal_approx(vb.length(), va.length() * Foe.ELITE_SPEED), "...on its way anywhere (%.0f against %.0f)" % [vb.length(), va.length()])
	# The lab's size follows at once.
	await _reset()
	var e = _put("hound_elite", Vector2(160, 0))
	await _frames(2)
	var was: float = e.radius
	Foe.ELITE_SIZE = 1.2
	m.lab_changed()
	_check(is_equal_approx(e.radius, was / 1.5 * 1.2), "the lab's size reaches an elite already there")
	Foe.ELITE_SIZE = 1.5
	m.lab_changed()
	await _reset()


func _elite_hound() -> void:
	await _reset()
	var h = _put("hound_elite", Vector2(140, 0))
	await _frames(2)
	_check(h.elite and h.max_hp == Hound.ELITE_HP, "the pack leader is an elite with more health")
	_check(h.art_name() == "hound_elite" and h._art_tex("howl") != null, "it has its own pictures (the approved red-maned leader, version 119)")
	h.rest = 99.0
	h.howl_in = 0.1
	var t := await _wait(func(): return h.mode == "howl", 60)
	_check(t >= 0, "the pack leader howls")
	var howl := await _wait(func(): return h.mode != "howl", 120)
	_check(absf(float(howl) / 60.0 - Hound.HOWL_TIME) < 0.06, "the howl takes its time (%.2f s)" % (float(howl) / 60.0))
	await _frames(2)
	_check(get_nodes_in_group("hounds").size() == 1 + Hound.HOWL_CALLS, "and hounds answer it (%d came)" % (get_nodes_in_group("hounds").size() - 1))
	# A hit cuts a howl off.
	for e in get_nodes_in_group("hounds"):
		if e != h:
			e.queue_free()
	await _frames(2)
	h.howl_in = 0.0
	await _wait(func(): return h.mode == "howl", 60)
	_strike(h)
	await _frames(90)
	_check(get_nodes_in_group("hounds").size() == 1, "a hit while it howls cuts the howl off")
	# It does not howl a pack bigger than its most.
	for i in Hound.PACK_MOST - 1:
		var x = _put("hound", Vector2(-200, float(i) * 30.0))
		x.rest = 99.0
	h.howl_in = 0.0
	await _frames(120)
	p.hp = p.max_hp
	_check(get_nodes_in_group("hounds").size() == Hound.PACK_MOST, "it does not call a pack bigger than %d" % Hound.PACK_MOST)
	# Its bite is harder.
	await _reset()
	h = _put("hound_elite", Vector2(Hound.RING, 0))
	h.howl_in = 99.0
	h.rest = 0.0
	await _wait(func(): return h.mode == "recover", 200)
	_check(is_equal_approx(p.hp, p.max_hp - Hound.ELITE_BITE * FoeHarm.HARDER), "the pack leader bites harder (%.0f)" % (p.max_hp - p.hp))


func _elite_slinger() -> void:
	await _reset()
	var s = _put("slinger_elite", Vector2(220, 0))
	s.reload = 0.1
	await _frames(2)
	_check(s.elite and s.max_hp == Slinger.ELITE_HP and s.art_name() == "slinger_elite", "the elite slinger has more health and its own pictures")
	await _wait(func(): return not get_nodes_in_group("hazards").is_empty(), 120)
	var rocks := get_nodes_in_group("hazards")
	_check(rocks.size() == 1 and rocks[0].kind == "rock", "it throws a big rock")
	s.reload = 99.0
	# Stand clear of the rock, in the way of a shard.
	var spot: Vector2 = rocks[0].to if rocks.size() == 1 else p.global_position
	p.global_position = spot + Vector2(0, Slinger.ELITE_SPLASH + 30.0)
	p.reset_physics_interpolation()
	await _wait(func(): return get_nodes_in_group("hazards").any(func(r): return r.kind == "shard"), 120)
	var shards := get_nodes_in_group("hazards").filter(func(r): return r.kind == "shard")
	_check(shards.size() == Slinger.SHARDS, "the rock bursts into %d shards (%d)" % [Slinger.SHARDS, shards.size()])
	_check(p.hp == p.max_hp, "the rock itself misses a player who stepped clear")
	# Point one shard straight at the player: it hurts the first player it meets, and no more.
	if not shards.is_empty():
		shards[0].global_position = spot
		shards[0].dir = (p.global_position - spot).normalized()
	await _wait(func(): return get_nodes_in_group("hazards").is_empty(), 120)
	_check(is_equal_approx(p.hp, p.max_hp - Slinger.SHARD_DAMAGE * FoeHarm.HARDER), "a shard hurts the player it meets (%.0f)" % (p.max_hp - p.hp))
	# Standing on the spot, the rock itself hits.
	await _reset()
	s = _put("slinger_elite", Vector2(220, 0))
	s.reload = 0.1
	await _wait(func(): return not get_nodes_in_group("hazards").is_empty(), 120)
	s.reload = 99.0
	await _wait(func(): return p.hp < p.max_hp, 120)
	_check(is_equal_approx(p.hp, p.max_hp - Slinger.ELITE_ROCK * FoeHarm.HARDER), "the big rock hits a player who stood on the spot (%.0f)" % (p.max_hp - p.hp))


func _elite_brute() -> void:
	await _reset()
	var b = _put("scrap_brute_elite", Vector2(48, 0))
	b.facing = Vector2.LEFT
	b.cool = 0.0
	await _frames(2)
	_check(b.elite and b.max_hp == ScrapBrute.ELITE_HP and b.art_name() == "brute_elite", "the elite brute has more health and its own pictures")
	var seen: Array = []
	var last := ""
	for i in 900:
		await physics_frame
		p.hp = p.max_hp
		p.invuln = 0.0
		if b.mode != last:
			last = b.mode
			if b.mode in ["swing", "bash"]:
				seen.append(b.mode)
		if seen.size() >= 6:
			break
		# Keep in front of it, close.
		if b.mode == "advance" and p.global_position.distance_to(b.global_position) > 70.0:
			p.global_position = b.global_position + b.facing * 50.0
			p.reset_physics_interpolation()
			p.hurt_vel = Vector2.ZERO
	_check(seen == ["swing", "swing", "bash", "swing", "swing", "bash"], "every third attack of the elite is a shield bash (%s)" % str(seen))
	# The bash knocks you a long way back.
	await _reset()
	b = _put("scrap_brute_elite", Vector2(120, 0))
	b.facing = Vector2.LEFT
	b.attacks = ScrapBrute.BASH_EVERY - 1
	b.cool = 0.0
	var t := await _wait(func(): return b.mode == "bash_windup", 60)
	_check(t >= 0, "it draws back for the bash from a little way off")
	var x0: float = p.global_position.x
	await _wait(func(): return p.hp < p.max_hp, 120)
	_check(is_equal_approx(p.hp, p.max_hp - ScrapBrute.BASH * FoeHarm.HARDER), "the bash hits (%.0f)" % (p.max_hp - p.hp))
	await _frames(30)
	_check(x0 - p.global_position.x > 90.0, "and knocks you a long way back (%d)" % int(x0 - p.global_position.x))
	await _wait(func(): return b.mode == "open", 120)
	_check(b.mode == "open", "after the bash it is open")


func _elite_shaman() -> void:
	await _reset()
	var g = _put("slinger", Vector2(120, 0))
	g.reload = 99.0
	var s = _put("shaman_elite", Vector2(260, 0))
	s.cast_in = 99.0
	s.ward_in = 0.1
	await _frames(2)
	_check(s.elite and s.max_hp == Shaman.ELITE_HP and s.art_name() == "shaman_elite", "the elite shaman has more health and its own pictures")
	var t := await _wait(func(): return s.mode == "ward", 60)
	_check(t >= 0, "the elite shaman levels its staff at another goblin")
	await _wait(func(): return g.warded > 0.0, 90)
	_check(g.warded > 0.0, "and that goblin is warded")
	_strike(g, 10.0)
	g.apply_stun(1.0)
	_check(g.hp == g.max_hp and g.stun_time <= 0.0, "a warded goblin cannot be hurt or stunned")
	var ward := await _wait(func(): return g.warded <= 0.0, 400)
	_check(absf(float(ward) / 60.0 - Shaman.WARD_TIME) < 0.1, "the ward lasts its time (%.2f s)" % (float(ward) / 60.0))
	_strike(g, 10.0)
	_check(is_equal_approx(g.hp, g.max_hp - 10.0), "then it can be hurt again")
	# It never wards itself, and with no other goblin it wards nobody.
	g.queue_free()
	await _frames(2)
	s.ward_in = 0.0
	await _frames(120)
	_check(s.warded <= 0.0 and s.mode != "ward", "it does not ward itself")
	# It calls two bats at a time and keeps more.
	for i in 6:
		s.cast_in = 0.0
		await _frames(int(Shaman.CAST_TIME * 60.0) + 8)
		p.hp = p.max_hp
		if i == 0:
			_check(get_nodes_in_group("bats").size() == Shaman.ELITE_A_CAST, "the elite calls %d bats at a time" % Shaman.ELITE_A_CAST)
	_check(get_nodes_in_group("bats").size() == Shaman.ELITE_BATS, "and keeps %d (%d)" % [Shaman.ELITE_BATS, get_nodes_in_group("bats").size()])


# --- On the land -----------------------------------------------------------------------------

func _game(seed_value: int):
	var g = Highlands.new()
	g.inputs = [PlayerInput.make("script")]
	g.world_seed = seed_value
	g.welcome = false
	g.with_events = false
	root.add_child(g)
	return g


func _land() -> void:
	var g = _game(424242)
	await _frames(3)
	var q = g.player
	var foes = g.foes
	print("      the way-finding grid for one land: %.0f ms; %d groups on it" % [foes.nav.made_ms, foes.plan.size()])
	_check(foes.nav.made_ms < 400.0, "the way-finding grid is made quickly (%.0f ms)" % foes.nav.made_ms)
	# At the cave nothing is awake, and the way from the cave to every group's home can be walked.
	await _frames(40)
	var quiet := true
	for e in get_nodes_in_group("foes"):
		if e.fighting() or e.global_position.distance_to(q.global_position) < 30.0 * TILE:
			quiet = false
	_check(quiet, "at the cave mouth no enemy is near and none has seen you")
	var walk := true
	for gr in foes.plan:
		if gr.has("room"):
			continue                  # (the Scrapyard's rooms are behind its gate and their barred doors)
		if str(gr.get("site", "")) == "fault_altar":
			continue                  # (nobody lives there: the altar brings them, past a rockfall)
		if str(gr.get("site", "")) == "hide_goat":
			continue                  # (a goat in a shut pen)
		if foes.nav.steps(q.global_position, (gr["home"] as Vector2) * TILE) < 0:
			walk = false
	_check(walk, "every group's home out on the land can be walked to from the cave")
	# The nearest group of hounds: come near and it is there, at home, calm.
	var hounds: Dictionary = _nearest(foes, q.global_position, "hounds")
	var home: Vector2 = (hounds["home"] as Vector2) * TILE
	q.unhurt = true
	q.global_position = _spot_off(foes, home, 1000.0)
	q.reset_physics_interpolation()
	g.rig.snap()
	await _wait(func(): return foes.packs.has(int(hounds["id"])), 600)      # (groups wake one at a time, the nearest first)
	await _frames(10)
	var pack = foes.packs.get(int(hounds["id"]))
	_check(pack != null and pack.members.size() == (hounds["members"] as Array).size(), "coming within reach of a group's home puts it on the land")
	if pack == null:
		g.queue_free()
		return
	_check(not pack.alert, "it has not seen you yet")
	var at_home := true
	for e in pack.members:
		if e.global_position.distance_to(pack.home) > pack.reach + 96.0 or not foes.nav.is_free(Nav.tile_of(e.global_position)):
			at_home = false
	_check(at_home, "everyone stands on open ground at its home")
	# Calm, they go about their day (version 79): some wander off a little, some sniff about or lie down.
	var was: Array = pack.members.map(func(e): return e.global_position)
	var did := {}
	for k in 12:
		await _frames(60)
		for e in pack.members:
			did[e.life] = true
	var moved := 0
	for i in pack.members.size():
		if pack.members[i].global_position.distance_to(was[i]) > 16.0:
			moved += 1
	_check(not pack.alert and moved >= 1 and (did.has("sniff") or did.has("sleep")), "a calm group goes about its day: %d of %d moved, doing %s" % [moved, pack.members.size(), str(did.keys())])
	_check(pack.members.all(func(e): return e.global_position.distance_to(e.home) < e.leash() + 8.0), "and stays near its home")
	# Walk into view and the whole pack fights.
	# (Near enough for one that sits or sleeps, which sees 180: from farther off a calm group may not look up for a while.)
	q.global_position = _spot_off(foes, pack.members[0].global_position, SEEN_FROM, true)
	q.reset_physics_interpolation()
	await _frames(30)
	_check(pack.alert, "it sees a player in the open and the whole group fights")
	await _frames(240)
	_check(pack.members.any(func(e): return e.global_position.distance_to(q.global_position) < 220.0), "the hounds close in")
	# Hurt one, go far away: they give up, go home and get their health back.
	var hurt = pack.members[0]
	hurt.take_hit(5.0, Vector2.RIGHT, 0.0, false, Color.WHITE)
	q.global_position = _spot_off(foes, home, 1200.0)
	q.reset_physics_interpolation()
	g.rig.snap()
	var t := await _wait(func(): return not pack.alert, 300)
	_check(t >= 0, "with everybody far away the group gives up")
	# (Home is inside its leash, the game's own word for it: one that lies down to sleep out at the leash's end is home. Until
	# version 147 this asked for all of them nearer than that at the same moment, and 2 tries in 100 failed on a sleeper.)
	t = await _wait(func(): return pack.members.all(func(e): return e.global_position.distance_to(e.home) < e.leash() + 8.0), 1500)
	_check(t >= 0, "and walks home (%s)" % str(pack.members.map(func(e): return "%d of %d" % [e.global_position.distance_to(e.home), e.leash()])))
	await _wait(func(): return not is_instance_valid(hurt) or hurt.hp == hurt.max_hp, 180)     # (it heals as it goes, 40% a second: one already home when it gave up needs a moment)
	_check(is_instance_valid(hurt) and hurt.hp == hurt.max_hp, "and gets its health back")
	# A hit wakes a group that has not seen you.
	hurt.take_hit(1.0, Vector2.RIGHT, 0.0, false, Color.WHITE)
	_check(pack.alert, "a hit wakes a calm group")
	await _wait(func(): return not pack.alert, 400)
	# Kill one: it stays dead, then comes back when nobody is near.
	var before: int = pack.members.size()
	Foes.BACK_AFTER = 2.0
	hurt.take_hit(999.0, Vector2.RIGHT, 0.0, false, Color.WHITE)
	await _frames(30)
	_check(pack.living().size() == before - 1 and foes.fallen.has(int(hounds["id"])), "a killed hound is gone")
	t = await _wait(func(): return pack.living().size() == before, 400)
	_check(t >= 0, "and is back after its time, with nobody near (%.1f s)" % (float(t) / 60.0))
	Foes.BACK_AFTER = 300.0
	# Far enough away the group is taken off the land again.
	var were: Array = pack.members.duplicate()
	q.global_position = _spot_off(foes, home, Foes.SLEEP + 300.0)
	q.reset_physics_interpolation()
	g.rig.snap()
	await _frames(40)
	_check(not foes.packs.has(int(hounds["id"])), "far from everybody a group is put away")
	_check(were.all(func(e): return not is_instance_valid(e)), "and none of it is left standing about")
	# Goblins: the slingers throw from behind what there is to stand behind, and find their way round the rock.
	# (A group with two or more: a lone slinger may spend the whole while finding a way round its own brute.)
	var goblins: Dictionary = _nearest(foes, q.global_position, "goblins", "", 2)
	home = (goblins["home"] as Vector2) * TILE
	q.global_position = _spot_off(foes, home, 260.0, true)
	q.reset_physics_interpolation()
	g.rig.snap()
	await _wait(func(): return foes.packs.has(int(goblins["id"])), 60)
	pack = foes.packs.get(int(goblins["id"]))
	_check(pack != null, "a goblin group is on the land when you come near")
	if pack != null and not pack.alert:
		# (Until version 147 the player stayed 260 from the group's home, and a group that was on the land already and
		# sat by its fire or slept did not see that far: 10 of 65 tries. Beside one of them it has to see you.)
		q.global_position = _spot_off(foes, pack.members[0].global_position, SEEN_FROM, true)
		q.reset_physics_interpolation()
		await _frames(30)
	_check(pack != null and pack.alert, "a goblin group wakes and sees you (%s)" % ("" if pack == null else str(pack.members.map(func(e): return "%s %s %d off" % [e.kind, e.life, e.global_position.distance_to(q.global_position)]))))
	if pack != null:
		t = await _wait(func(): return not get_nodes_in_group("hazards").is_empty(), 600)
		_check(t >= 0, "a slinger on the land throws at you")
	# Digging changes what can be walked.
	var rock := _rock_beside(g.map, Nav.tile_of(q.global_position))
	if rock.x >= 0:
		_check(not foes.nav.is_free(rock), "rock cannot be walked")
		var stamp: int = foes.nav.stamp
		g.map.dig(rock.x, rock.y)
		g.tools._tell_nav(rock, Vector2.INF)
		_check(foes.nav.is_free(rock) and foes.nav.stamp > stamp, "a dug tile can, and the way-finding knows at once")
	# With the enemies switched off the land is empty (the tests of other things).
	g.queue_free()
	await _frames(3)
	g = _game(424242)
	g.foes.on = false
	await _frames(3)
	g.player.global_position = (g.foes.plan[0]["home"] as Vector2) * TILE
	await _frames(60)
	_check(get_nodes_in_group("foes").is_empty(), "with enemies switched off nothing wakes")
	g.queue_free()
	await _frames(3)


## NIGHT (version 73, Darren: "add day and night cycle too. night time being more dangerous"). Day and night go round
## by themselves; the squad is told at dusk, when the dark falls and at dawn; in the dark the land's enemies see further
## and hit harder, the moor's creatures come at whoever they see, a hunting pack comes for a player out on the land
## (never in the safe hills), kills give more Memory, and under the Scrapyard's roof none of it counts.
func _night() -> void:
	var g = _game(424242)
	await _frames(3)
	var q = g.player
	var foes = g.foes
	var night = g.night
	q.unhurt = true
	_check(night != null and q.night == night, "the Highlands have a night, and the player feels it")
	_check(g.charts.day_shown(), "the day strip is under the small map")
	var strip: Rect2 = g.charts.day_rect()
	_check(strip.position.y > (g.charts.rect() as Rect2).end.y + 3.0 and g.folk.track_at().y > strip.end.y + 4.0, "between the small map and the quests, overlapping neither")
	# The words: dusk, the dark, dawn.
	var day := LandLight.day_len()
	LandLight.clock = day * 0.6 - 0.3
	await _frames(40)
	_check(g.loot.said == str(Night.WORDS["dusk"]) and night.phase == "dusk" and not night.dark, "dusk is said, before it is dark (%s)" % g.loot.said)
	LandLight.clock = day * 0.64
	await _frames(10)
	_check(g.loot.said == str(Night.WORDS["dark"]) and night.dark and Pack.wild and is_equal_approx(Pack.sight_share, Night.SIGHT), "then the dark falls, and is said (%s)" % g.loot.said)
	LandLight.clock = day * 0.9 + 0.2
	await _frames(10)
	_check(g.loot.said == str(Night.WORDS["dawn"]), "and dawn is said (%s)" % g.loot.said)
	LandLight.clock = 0.0
	await _frames(10)
	_check(not night.dark and Pack.sight_share == 1.0 and not Pack.wild, "by day the land is as it was")
	# Harder blows and more Memory, in the dark and out under the sky only.
	var e = Make.make("hound", false)
	e.pack = Pack.new()
	e.pack.plan = {"what": "hounds"}
	var roofed = Make.make("hound", false)
	roofed.pack = Pack.new()
	roofed.pack.plan = {"what": "goblins", "room": "furnace"}
	_check(night.harder(10.0, e) == 10.0 and night.memory_share(e) == 1.0, "by day a bite is a bite and a kill is a kill")
	LandLight.fixed = 1.0
	Raids.MOST = 0          # (none yet; the bats of the night and the clock: tests/highlands_finds.gd)
	await _frames(4)
	_check(is_equal_approx(night.harder(10.0, e), 10.0 * Night.HIT) and is_equal_approx(night.memory_share(e), Night.MEMORY), "in the dark the land's enemies hit harder and their kills give more Memory")
	_check(night.harder(10.0, roofed) == 10.0 and night.memory_share(roofed) == 1.0 and night.harder(10.0, null) == 10.0, "but not under the Scrapyard's roof, nor a trap's spikes")
	q.unhurt = false
	q.invuln = 0.0
	q.hp = q.max_hp
	q.take_damage(10.0, Vector2.INF, e)
	var dark_hit: float = q.max_hp - q.hp
	LandLight.fixed = 0.0
	await _frames(4)
	q.invuln = 0.0
	q.hp = q.max_hp
	q.take_damage(10.0, Vector2.INF, e)
	var day_hit: float = q.max_hp - q.hp
	_check(day_hit > 0.0 and is_equal_approx(dark_hit, day_hit * Night.HIT), "a bite in the dark takes more health (%.1f, by day %.1f)" % [dark_hit, day_hit])
	q.hp = q.max_hp
	q.unhurt = true
	e.free()
	roofed.free()
	# The land's enemies see further in the dark: a pack that does not see you by day does at night. (The hound groups
	# nearest the cave are tried in turn until one has such a spot round it.)
	var groups: Array = foes.plan.filter(func(gr): return str(gr["what"]) == "hounds" and not gr.has("room") and not (gr["members"] as Array).any(func(mm): return bool(mm[1])))
	var mouth0 := Vector2(g.map.mouth) * TILE
	groups.sort_custom(func(a, b): return ((a["home"] as Vector2) * TILE).distance_to(mouth0) < ((b["home"] as Vector2) * TILE).distance_to(mouth0))
	var home := Vector2.ZERO
	var pack = null
	var watch := Vector2.INF
	for gr in groups.slice(0, 6):
		home = (gr["home"] as Vector2) * TILE
		q.global_position = _spot_off(foes, home, 1000.0)
		q.reset_physics_interpolation()
		g.rig.snap()
		await _wait(func(): return foes.packs.has(int(gr["id"])), 600)
		await _frames(20)
		pack = foes.packs.get(int(gr["id"]))
		if pack == null or pack.alert:
			continue
		watch = _between_sights(foes, pack)
		if watch != Vector2.INF:
			break
	_check(watch != Vector2.INF, "there is a spot beyond a hound's sight by day and inside it at night")
	if pack != null and watch != Vector2.INF:
		q.global_position = watch
		q.reset_physics_interpolation()
		await _frames(30)
		_check(not pack.alert, "by day the hounds have not seen you there")
		LandLight.fixed = 1.0
		await _frames(30)
		_check(pack.alert, "at night they do")
	LandLight.fixed = 0.0
	# The moor's creatures come at whoever they see in the dark.
	# (The boars and the badgers: a capercaillie runs from the sight of you by day too since version 142.)
	var moor: Dictionary = _nearest(foes, q.global_position, "creatures", "capercaillie")
	home = (moor["home"] as Vector2) * TILE
	q.global_position = _spot_off(foes, home, 1000.0)
	q.reset_physics_interpolation()
	g.rig.snap()
	await _wait(func(): return foes.packs.has(int(moor["id"])), 600)      # (groups wake one at a time, the nearest first)
	await _frames(20)
	pack = foes.packs.get(int(moor["id"]))
	await _wait(func(): return pack == null or not pack.alert, 900)      # (it may have seen you while it was dark just now)
	_check(pack != null and pack.neutral, "a group of the moor's creatures is on the land")
	if pack != null and not pack.members.is_empty():
		q.global_position = _spot_off(foes, pack.members[0].global_position, 160.0, true)
		q.reset_physics_interpolation()
		await _frames(30)
		_check(not pack.alert, "by day they let you walk by")
		LandLight.fixed = 1.0
		await _frames(30)
		_check(pack.alert, "in the dark they wake at the sight of you")
	LandLight.fixed = 0.0
	# A hunting pack: never in the safe hills round the cave ...
	var mouth := Vector2(g.map.mouth) * TILE
	q.global_position = _spot_off(foes, mouth + Vector2(0, 40), 60.0)
	q.reset_physics_interpolation()
	g.rig.snap()
	await _frames(60)
	Raids.MOST = 2
	Raids.BATS = 0
	Raids.FIRST = 0.5
	Raids.LOOSE = 0.0
	night.dark = false
	LandLight.fixed = 1.0
	await _frames(300)
	_check(night.prowls == 0 and night.hunted() == null, "by the cave the night sends nobody")
	# ... but out on the land one comes: a howl first, then they come running from out of sight.
	var out := _out_on_land(g)
	_check(out != Vector2.INF, "there is open ground out on the land away from every group")
	q.global_position = out
	q.reset_physics_interpolation()
	g.rig.snap()
	LandLight.fixed = 0.0
	await _frames(4)
	LandLight.fixed = 1.0
	var t := await _wait(func(): return night.howl_left >= 0.0, 300)
	_check(t >= 0 and g.loot.said == Night.HOWL_WORD, "a howl warns of a hunting pack (%s)" % g.loot.said)
	_check(night.howl_at != Vector2.INF, "only once it is known where the pack can come from (never a howl and no pack)")
	t = await _wait(func(): return not night.prowlers.is_empty(), 400)
	_check(t >= 0 and night.prowls == 1, "then the pack comes (%.1f s after the howl)" % (float(t) / 60.0))
	if not night.prowlers.is_empty():
		var prowl = night.prowlers.values()[0]
		_check(prowl.members.size() == night.pack_size(q.global_position) and prowl.alert, "%d hounds, already hunting" % prowl.members.size())
		_check(prowl.members.all(func(h): return h.global_position.distance_to(q.global_position) > Night.PROWL_UNSEEN - 40.0), "out of sight when they came")
		_check(foes.all().has(prowl.members[0]), "they are the land's enemies like any other")
		t = await _wait(func(): return prowl.members.any(func(h): return h.global_position.distance_to(q.global_position) < 120.0), 900)
		_check(t >= 0, "and they run you down")
		await _frames(120)
		_check(night.prowlers.size() == 1 and night.howl_left < 0.0, "one pack at a time")
		# Dawn, and far away: they stop hunting and slip away unseen.
		LandLight.fixed = 0.0
		var were: Array = prowl.members.duplicate()
		q.global_position = _spot_off(foes, q.global_position, Foes.SLEEP + 400.0)
		q.reset_physics_interpolation()
		g.rig.snap()
		t = await _wait(func(): return night.prowlers.is_empty(), 900)
		_check(t >= 0 and were.all(func(h): return not is_instance_valid(h)), "after the dark, once they have stopped hunting and nobody sees them, they are gone")
		_check(not foes.packs.keys().any(func(k): return int(k) < 0), "and nothing of them is left among the land's groups")
	# Version 74 (the Overseer's note on 73): a pack chasing you gives up once everybody is back in the safe hills, even
	# with you in plain sight just inside them.
	q.global_position = out
	q.reset_physics_interpolation()
	g.rig.snap()
	LandLight.fixed = 1.0
	await _frames(4)
	night.raids.next_in = 0.0
	t = await _wait(func(): return not night.prowlers.is_empty(), 900)
	_check(t >= 0, "another night, another hunting pack")
	var inside := _just_inside(g)
	_check(inside != Vector2.INF, "there is open ground just inside the safe hills")
	if not night.prowlers.is_empty() and inside != Vector2.INF:
		var prowl = night.prowlers.values()[0]
		var bring := _spot_off(foes, inside, 110.0, true)
		q.global_position = inside
		q.reset_physics_interpolation()
		for h in prowl.members:
			h.global_position = bring
			h.reset_physics_interpolation()
		g.rig.snap()
		await _frames(2)
		_check(night.all_home() and prowl.members.any(func(h): return h.global_position.distance_to(q.global_position) < Night.PROWL_GONE), "you are back in the safe hills, the hounds right behind you")
		t = await _wait(func(): return not prowl.alert, 30)
		_check(t >= 0 and bool(prowl.plan.get("left", false)), "the pack gives up at once")
		await _frames(120)
		_check(not prowl.alert or night.prowlers.is_empty(), "and does not take up the hunt again though it sees you (night is still wild)")
		q.global_position = mouth + Vector2(0, 40)
		q.reset_physics_interpolation()
		g.rig.snap()
		t = await _wait(func(): return night.prowlers.is_empty(), 900)
		_check(t >= 0, "out of sight, it is gone")
	LandLight.fixed = 0.0
	# The time of day is the world's: it is saved, but alone it is no reason to write a save.
	LandLight.fixed = -1.0
	LandLight.clock = 123.46
	var w: Dictionary = g._world_now()
	_check(is_equal_approx(float(w.get("day", -1.0)), 123.5), "the time of day goes in the world's save (%s)" % w.get("day"))
	var other := w.duplicate()
	other["day"] = 400.0
	_check(Highlands._meat(w) == Highlands._meat(other), "the time of day alone does not make a save be written again")
	g.world_save = {}          # (this land is not saved: nothing is written when it closes)
	Raids.BATS = 1
	Raids.FIRST = 25.0
	Raids.LOOSE = 25.0
	g.queue_free()
	await _frames(3)
	_check(Pack.sight_share == 1.0 and not Pack.wild, "leaving the Highlands leaves the night behind")
	LandLight.reset()


## Where a player stands beyond every hound's sight by day but inside one's at night, in plain view of it. INF if none.
# --- Going about their day (version 79) -------------------------------------------------------

## Darren, 28 November: "Have them roaming about too and not just still, like they do things when not aware of you".
## The Roost's goblins: they wander, sit round its fire, get busy; busy, sitting or asleep they see less far; when they
## notice you, those that were dozing are startled first (not the one hit).
func _roaming() -> void:
	LandLight.fixed = 0.0
	var g = _game(1)
	await _frames(10)
	var foes = g.foes
	var gr := {}
	for x in foes.plan:
		if str(x["site"]) == "roost":
			gr = x
	_check(not gr.is_empty() and Foe.fires.size() == 2, "the Roost has a group, and its camp fire is the land's, beside the caravan's (%s)" % str(Foe.fires))
	if gr.is_empty() or Foe.fires.is_empty():
		g.queue_free()
		return
	var fire: Vector2 = Foe.fires[0]
	var home: Vector2 = (gr["home"] as Vector2) * TILE
	var q = g.players[0]
	q.unhurt = true
	q.global_position = _spot_off(foes, home, 900.0)
	q.reset_physics_interpolation()
	g.rig.snap()
	var pack = null
	for k in 30:
		await _frames(20)
		pack = foes.packs.get(int(gr["id"]))
		if pack != null:
			break
	_check(pack != null, "the Roost's group is on the land")
	if pack == null:
		g.queue_free()
		return
	var start: Array = pack.members.map(func(e): return e.global_position)
	var by_fire := false
	var busy := false
	var shown := {}
	var far_off := 0.0
	var close_before := {}
	var merged := 0
	for k in 30:
		await _frames(60)
		# Two of them standing still on top of each other, two looks running, read as one foe (the review of version 79).
		var close_now := {}
		for i in pack.members.size():
			for j in range(i + 1, pack.members.size()):
				var a = pack.members[i]
				var b = pack.members[j]
				if a.velocity.length() < 15.0 and b.velocity.length() < 15.0 and a.global_position.distance_to(b.global_position) < a._gap_to(b) * 0.45:
					close_now[Vector2i(i, j)] = true
					if close_before.has(Vector2i(i, j)):
						merged += 1
		close_before = close_now
		for e in pack.members:
			if e.life == "sit" and e.global_position.distance_to(fire) < Foe.FIRE_SIT * 1.8:
				by_fire = true
			busy = busy or e.life == "busy"
			if e.velocity.length() < 15.0:
				shown[e._anim()[0]] = true
			far_off = maxf(far_off, e.global_position.distance_to(e.home) - e.leash())
	var moved := 0
	for i in pack.members.size():
		if pack.members[i].global_position.distance_to(start[i]) > 24.0:
			moved += 1
	_check(not pack.alert, "with nobody near, they have not noticed anybody")
	_check(moved >= 2, "they wander about their camp (%d of %d moved)" % [moved, pack.members.size()])
	_check(by_fire, "some of them sit round the camp fire")
	_check(busy, "some of them get busy")
	_check(shown.has("sit") and shown.has("busy"), "and are drawn doing it (%s)" % str(shown.keys()))
	_check(far_off < 8.0, "nobody wanders off from home, or from its fire (%.0f)" % far_off)
	_check(merged == 0, "no two of them stand on top of each other for long (%d times)" % merged)
	# Busy, sitting or asleep, it sees less far.
	var e0 = pack.members[0]
	e0.life = "sit"
	_check(is_equal_approx(e0.wary(), Foe.DOZE_SIGHT), "sitting, it sees %d%% as far" % int(Foe.DOZE_SIGHT * 100.0))
	e0.life = "stand"
	_check(is_equal_approx(e0.wary(), 1.0), "standing about, it sees as far as ever")
	# A spot in plain view, nearer than it sees awake but further than it sees dozing.
	var spot := Vector2.INF
	for share in [0.85, 0.8, 0.9, 0.75]:
		for a in 48:
			var at: Vector2 = home + Vector2.from_angle(TAU * float(a) / 48.0) * Pack.SIGHT * share
			if not foes.nav.is_free(Nav.tile_of(at)):
				continue
			var near := INF
			var sees := false
			for e in pack.members:
				var d: float = e.global_position.distance_to(at)
				near = minf(near, d)
				sees = sees or (d < Pack.SIGHT - 20.0 and foes.nav.sees(e.global_position, at))
			if sees and near > Pack.SIGHT * Foe.DOZE_SIGHT + 20.0:
				spot = at
				break
		if spot != Vector2.INF:
			break
	_check(spot != Vector2.INF, "there is a spot in plain view of the camp, out of a dozing goblin's sight")
	if spot != Vector2.INF:
		for e in pack.members:
			e.life = "sleep"
			e.life_t = 99.0
		q.global_position = spot
		q.reset_physics_interpolation()
		await _frames(30)
		_check(not pack.alert, "with them all dozing, you stand there in plain view unseen")
		for e in pack.members:
			e.life = "stand"
			e.life_t = 99.0
		await _frames(30)
		_check(pack.alert, "awake, they see you there")
	# Startled: those dozing when the group notices you, not the one hit.
	q.global_position = _spot_off(foes, home, 900.0)
	q.reset_physics_interpolation()
	await _wait(func(): return not pack.alert, 600)
	_check(not pack.alert, "far off again, they settle")
	if not pack.alert and pack.members.size() >= 2:
		var a = pack.members[0]
		var b = pack.members[1]
		a.life = "busy"
		b.life = "sit"
		a.take_hit(1.0, Vector2.RIGHT, 0.0, false, Color.WHITE)
		_check(pack.alert and a.startled == 0.0 and b.startled > 0.2, "noticing you, the one hit fights at once, the one sitting is startled first (%.2f s)" % b.startled)
		_check(b._anim()[0] == "notice", "and is drawn startled")
		await _frames(40)
		_check(b.startled <= 0.0, "a moment later it fights")
	g.queue_free()
	LandLight.fixed = -1.0
	await _frames(5)


func _between_sights(foes, pack) -> Vector2:
	if pack == null or pack.members.is_empty():
		return Vector2.INF
	var day_sight := Pack.SIGHT + 24.0
	var night_sight := Pack.SIGHT * Night.SIGHT - 40.0
	for h in pack.members:
		for s in 32:
			for far in [night_sight, night_sight - 30.0, night_sight - 60.0]:
				var at: Vector2 = h.global_position + Vector2.from_angle(TAU * float(s) / 32.0) * far
				if not foes.nav.is_free(Nav.tile_of(at)) or not foes.nav.sees(h.global_position, at):
					continue
				at = Nav.middle_of(Nav.tile_of(at))
				if pack.members.all(func(o): return o.global_position.distance_to(at) > day_sight) and h.global_position.distance_to(at) < night_sight + 20.0 and foes.nav.sees(h.global_position, at):
					return at
	return Vector2.INF


## Open ground out on the land, past the safe hills, as far from every group's home as can be found (wide enough for
## a pack to come at you from out of sight).
func _out_on_land(g) -> Vector2:
	var mouth := Vector2(g.map.mouth) * TILE
	var foes = g.foes
	var best := Vector2.INF
	var best_d := 0.0
	for r in range(int(FoePlan.SAFE + 10.0), int(FoePlan.SAFE + 70.0), 2):
		for s in 48:
			var at := mouth + Vector2.from_angle(TAU * float(s) / 48.0) * float(r) * TILE
			var tile := Nav.tile_of(at)
			if not foes.nav.is_free(tile) or foes.nav.steps(at, mouth) < 0:
				continue
			var open := 0
			for j in range(-3, 4):
				for i in range(-3, 4):
					if foes.nav.is_free(tile + Vector2i(i, j)):
						open += 1
			if open < 30:
				continue
			var near := INF
			for gr in foes.plan:
				if str(gr["what"]) != "wildlife":       # (harmless: it only runs)
					near = minf(near, ((gr["home"] as Vector2) * TILE).distance_to(at))
			if near > best_d:
				best_d = near
				best = Nav.middle_of(tile)
	print("      out on the land: %.0f from the nearest group's home" % best_d)
	return best if best_d > 300.0 else Vector2.INF


## Open ground just inside the safe hills round the cave (a few tiles in from their edge), that can be walked to from
## the cave. INF if none.
func _just_inside(g) -> Vector2:
	var mouth := Vector2(g.map.mouth) * TILE
	var foes = g.foes
	for r in [FoePlan.SAFE - 3.0, FoePlan.SAFE - 5.0, FoePlan.SAFE - 8.0]:
		for s in 48:
			var at: Vector2 = mouth + Vector2.from_angle(TAU * float(s) / 48.0) * float(r) * TILE
			var tile := Nav.tile_of(at)
			if not foes.nav.is_free(tile) or foes.nav.steps(at, mouth) < 0:
				continue
			var open := 0
			for j in range(-3, 4):
				for i in range(-3, 4):
					if foes.nav.is_free(tile + Vector2i(i, j)):
						open += 1
			if open >= 30:
				return Nav.middle_of(tile)
	return Vector2.INF


## Long fights on the land with a player who cannot be hurt and keeps walking about: nobody ends up in the rock,
## nobody stands lost while there is somebody to fight, and the game keeps its pace.
func _long_fights(dice: int) -> void:
	var walks := [Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT, Vector2.UP, Vector2(1, 1), Vector2(-1, 1), Vector2(-1, -1), Vector2(1, -1)]
	for seed_value in ([424242, 77] if debug_seed == 0 else [debug_seed]):
		var g = _game(seed_value)
		await _frames(3)
		# The dice are set once the game is made (a game shuffles them when it starts, as it must for real play):
		# from here the same dice give the same fights on every run.
		Sim.seed_with(dice)
		var q = g.player
		q.unhurt = true
		# (A player set down beside the Watchpost has come as if by its waystone, and its camp does not look up for the
		# first seconds: watchpost.gd's own suite tries that. Here everybody is to look up at once.)
		preload("res://scripts/highlands/watchpost.gd").ARRIVE_CALM = 0.0
		var foes = g.foes
		var by_what := {"hounds": 0, "goblins": 0}
		var in_rock := 0
		var lost := 0
		var fights := 0
		var woke := 0
		var ticks := 0
		var t0 := Time.get_ticks_usec()
		for gr in foes.plan:
			if str(gr["what"]) in ["creatures", "wildlife", "mites", "forest"]:
				continue                 # (they never fight, or only when their ore is touched: their own suites try them)
			var elite: bool = (gr["members"] as Array).any(func(mm): return bool(mm[1]))
			if not elite and int(by_what[str(gr["what"])]) >= 3:
				continue
			by_what[str(gr["what"])] = int(by_what[str(gr["what"])]) + (0 if elite else 1)
			fights += 1
			var home: Vector2 = (gr["home"] as Vector2) * TILE
			q.global_position = _spot_off(foes, home, 220.0, true)
			q.reset_physics_interpolation()
			g.rig.snap()
			await _frames(30)
			var pack = foes.packs.get(int(gr["id"]))
			if pack == null or not pack.alert:
				var near := INF
				if pack != null:
					for e in pack.members:
						near = minf(near, e.global_position.distance_to(q.global_position))
				print("      not joined: group %d (%s, seed %d): %s, nearest member %.0f away, player %.0f from its home" % [int(gr["id"]), str(gr["what"]), seed_value, "not on the land" if pack == null else "calm", near, q.global_position.distance_to(home)])
				continue
			woke += 1
			var still := {}                      # enemy -> [where it was, for how many ticks]
			for f in 720:
				q.input.move = walks[(f / 80 + fights) % walks.size()] if (f / 80) % 3 != 2 else Vector2.ZERO
				await physics_frame
				ticks += 1
				if trace > 0 and f % trace == 0:
					var line := "T %d %d %d p %.2f,%.2f" % [seed_value, fights, f, q.global_position.x, q.global_position.y]
					for e in pack.members:
						if is_instance_valid(e):
							line += " | %s %s %.2f,%.2f" % [e.kind, e.mode, e.global_position.x, e.global_position.y]
					print(line)
				for e in pack.members:
					if not is_instance_valid(e) or e.dead or e.kind == "bat":
						continue
					var at: Vector2 = e.global_position
					var tile := Nav.tile_of(at)
					if not is_finite(at.x) or not is_finite(at.y) or g.map.is_rock(tile.x, tile.y):
						in_rock += 1
						if in_rock <= 6 or in_rock % 200 == 0:
							print("      in rock: a %s (%s, summoned %s) of group %d (seed %d) at %s tile %s, mode %s, tick %d, home %s" % [e.kind, "elite" if e.elite else "plain", str(e.summoned), int(gr["id"]), seed_value, str(at), str(tile), e.mode, f, str(Nav.tile_of(e.home))])
					var id: int = e.get_instance_id()
					var was: Array = still.get(id, [at, 0])
					if at.distance_to(was[0]) > 6.0:
						was = [at, 0]
					else:
						was[1] = int(was[1]) + 1
					still[id] = was
					# Standing on one spot for five seconds, far from the player and not able to see them: lost.
					if int(was[1]) == 300 and pack.alert and e.kind != "shaman" and at.distance_to(q.global_position) > 340.0 and not e.sees(q.global_position):
						lost += 1
						print("      lost: a %s of group %d (seed %d) at %s, player at %s" % [e.kind, int(gr["id"]), seed_value, str(Nav.tile_of(at)), str(Nav.tile_of(q.global_position))])
			q.input.move = Vector2.ZERO
		var ms := float(Time.get_ticks_usec() - t0) / 1000.0 / float(maxi(ticks, 1))
		# Where everybody ended up, as one number: the same dice must give the same fights on every run.
		var mark := 0.0
		for e in get_nodes_in_group("foes"):
			mark += e.global_position.x + e.global_position.y * 0.37
		print("      seed %d, dice %d: %d fights (%d joined), %.2f ms a tick, everybody ended at mark %.1f" % [seed_value, dice, fights, woke, ms, mark])
		_check(woke >= fights - 1 and fights >= 8, "seed %d: the groups come to fight (%d of %d)" % [seed_value, woke, fights])
		_check(in_rock == 0, "seed %d: nobody is ever inside the rock (%d)" % [seed_value, in_rock])
		_check(lost == 0, "seed %d: nobody stands lost while a fight goes on (%d)" % [seed_value, lost])
		_check(ms < 8.0, "seed %d: a fight keeps the game's pace (%.2f ms a tick)" % [seed_value, ms])
		g.queue_free()
		await _frames(3)


func _nearest(foes, from: Vector2, what: String, but := "", slingers := 0) -> Dictionary:
	var best := {}
	var best_d := INF
	for gr in foes.plan:
		if foes.quiet.has(int(gr["id"])):
			continue
		if str(gr["what"]) != what or (gr["members"] as Array).any(func(mm): return bool(mm[1]) or str(mm[0]) == but):
			continue
		if (gr["members"] as Array).filter(func(mm): return str(mm[0]) == "slinger").size() < slingers:
			continue
		var d: float = ((gr["home"] as Vector2) * TILE).distance_to(from)
		if d < best_d:
			best_d = d
			best = gr
	return best


## Open ground about `far` from a place (with `seen`: in plain view of it), the same one every time.
func _spot_off(foes, from: Vector2, far: float, seen := false) -> Vector2:
	for ring in [0.0, 60.0, -60.0, 120.0, -120.0, 200.0]:
		for s in 24:
			var at: Vector2 = from + Vector2.from_angle(TAU * float(s) / 24.0) * (far + ring)
			var tile := Nav.tile_of(at)
			if not foes.nav.is_free(tile) or foes.nav.steps(at, from) < 0:
				continue
			if seen and not (foes.nav.sees(at, from) and foes.nav.clear(at, from)):
				continue
			return Nav.middle_of(tile)
	return from


func _rock_beside(map: LandMap, c: Vector2i) -> Vector2i:
	for r in range(1, 12):
		for j in range(-r, r + 1):
			for i in range(-r, r + 1):
				var at := c + Vector2i(i, j)
				if map.kind(at.x, at.y) == LandMap.ROCK and not map.fixed(at.x, at.y):
					return at
	return Vector2i(-1, -1)


# --- Pictures --------------------------------------------------------------------------------

func _snap(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = root.get_texture().get_image()
	if img.get_width() != 640:
		img.resize(640, 360, Image.INTERPOLATE_NEAREST)
	img.save_png("%s/%s.png" % [shot_dir, name])
	print("saved %s/%s.png" % [shot_dir, name])


## Waits until `until` says so (or `most` ticks), then `after` ticks more, and takes the picture.
func _snap_when(name: String, until: Callable, most := 600, after := 0) -> void:
	await _wait(until, most)
	await _frames(after)
	await _snap(name)


func _hazard(kind: String) -> bool:
	for h in get_nodes_in_group("hazards"):
		if is_instance_valid(h) and h.kind == kind and not h.is_queued_for_deletion():
			return true
	return false


func _shots() -> void:
	DirAccess.make_dir_recursive_absolute(shot_dir)
	await _arena_open()
	m._set_invincible(true)
	# Everybody side by side, as they first stand.
	await _reset()
	var names := ["hound", "slinger", "scrap_brute", "shaman", "bat", "hound_elite", "slinger_elite", "scrap_brute_elite", "shaman_elite"]
	for i in names.size():
		var e = _put(names[i], Vector2(-230.0 + 115.0 * float(i % 5) + (58.0 if i >= 5 else 0.0), -150.0 if i < 5 else 130.0))
		e.held = true
	await _frames(2)
	await _snap("01_everyone")
	# Hounds.
	await _reset()
	var hounds: Array = [_put("hound", Vector2(150, -40)), _put("hound", Vector2(-140, 60)), _put("hound", Vector2(30, 160))]
	await _frames(70)
	await _snap("02_hounds_circle")
	await _snap_when("03_hound_crouch", func(): return hounds.any(func(h): return h.mode == "crouch"), 600, 14)
	await _snap_when("04_hound_lunge", func(): return hounds.any(func(h): return h.mode == "lunge"), 200, 5)
	await _snap_when("05_hound_after", func(): return hounds.any(func(h): return h.mode == "recover"), 200, 8)
	# A slinger.
	await _reset()
	var s = _put("slinger", Vector2(210, -30))
	s.reload = 0.3
	await _snap_when("06_slinger_whirl", func(): return s.mode == "windup", 300, 16)
	await _snap_when("07_pebble_up", func(): return _hazard("pebble"), 200, 14)
	await _snap_when("08_pebble_down", func(): return _hazard("pebble"), 10, 20)
	await _frames(8)
	await _snap("09_pebble_landed")
	# A Scrap Brute.
	await _reset()
	var b = _put("scrap_brute", Vector2(150, 0))
	b.facing = Vector2.LEFT
	await _frames(40)
	_strike(b, 5.0)
	await _frames(5)
	await _snap("10_brute_blocked")
	await _snap_when("11_brute_raised", func(): return b.mode == "windup", 600, 20)
	await _snap_when("12_brute_swing", func(): return b.mode == "swing", 200, 6)
	await _snap_when("13_brute_open", func(): return b.mode == "open", 200, 14)
	_strike(b, 5.0)
	await _frames(5)
	await _snap("14_brute_hit_while_open")
	# A shaman behind two slingers.
	await _reset()
	_put("slinger", Vector2(190, -50))
	_put("slinger", Vector2(190, 60))
	var sh = _put("shaman", Vector2(290, 0))
	sh.cast_in = 0.4
	await _snap_when("15_shaman_staff_up", func(): return sh.mode == "cast", 300, 30)
	await _snap_when("16_bat_called", func(): return sh.bats.size() >= 1, 300, 20)
	await _snap_when("17_bats", func(): return sh.bats.size() >= 2, 700, 40)
	await _snap_when("18_bat_swoop", func(): return sh.bats.any(func(x): return is_instance_valid(x) and x.mode == "dive"), 600, 6)
	sh.take_hit(999.0, Vector2.RIGHT, 0.0, false, Color.WHITE)
	await _frames(6)
	await _snap("19_shaman_dead_bats_scatter")
	# The pack leader.
	await _reset()
	var eh = _put("hound_elite", Vector2(170, 0))
	_put("hound", Vector2(-120, 120))
	eh.howl_in = 0.5
	await _snap_when("20_leader_howls", func(): return eh.mode == "howl", 400, 36)
	await _snap_when("21_hounds_answer", func(): return get_nodes_in_group("hounds").size() >= 4, 400, 50)
	# The elite slinger.
	await _reset()
	var es = _put("slinger_elite", Vector2(220, 20))
	es.reload = 0.3
	await _snap_when("22_big_rock_raised", func(): return es.mode == "windup", 300, 30)
	await _snap_when("23_big_rock_up", func(): return _hazard("rock"), 200, 26)
	await _snap_when("24_big_rock_coming_down", func(): return _hazard("rock"), 10, 20)
	p.global_position += Vector2(-20, 84)       # off the spot, so the shards are seen flying
	p.reset_physics_interpolation()
	await _snap_when("25_shards", func(): return _hazard("shard"), 100, 5)
	await _snap_when("26_shards_later", func(): return _hazard("shard"), 10, 8)
	# The elite brute.
	await _reset()
	var eb = _put("scrap_brute_elite", Vector2(170, 0))
	eb.attacks = ScrapBrute.BASH_EVERY - 1
	await _snap_when("27_elite_brute_draws_back", func(): return eb.mode == "bash_windup", 400, 30)
	await _snap_when("28_elite_brute_bash", func(): return eb.mode == "bash", 200, 6)
	await _snap_when("29_elite_brute_open", func(): return eb.mode == "open", 200, 10)
	# The elite shaman wards a brute.
	await _reset()
	var wb = _put("scrap_brute", Vector2(130, 30))
	var ws = _put("slinger", Vector2(200, -80))
	var esh = _put("shaman_elite", Vector2(300, 0))
	esh.ward_in = 0.4
	esh.cast_in = 3.0
	await _snap_when("30_elite_shaman_wards", func(): return esh.mode == "ward", 400, 26)
	await _snap_when("31_warded", func(): return wb.warded > 0.0 or ws.warded > 0.0, 200, 20)
	var warded = wb if wb.warded > 0.0 else ws
	warded.take_hit(8.0, Vector2.UP, 0.0, false, Color.WHITE)
	await _frames(6)
	await _snap("32_warded_blow")
	await _snap_when("33_elite_shaman_bats", func(): return esh.bats.size() >= 4, 900, 40)
	await _arena_close()
	# On the land.
	var g = _game(shot_seed)
	await _frames(5)
	var q = g.player
	q.unhurt = true
	var foes = g.foes
	_plan_picture(g.map, foes.plan)
	var n := 0
	for want in [["hounds", "", false], ["goblins", "", false], ["goblins", "watchpost", true], ["goblins", "quarry", true], ["hounds", "", true], ["goblins", "", true]]:
		for gr in _groups(foes, q.global_position, str(want[0]), str(want[1]), bool(want[2])):
			n += 1
			var home: Vector2 = (gr["home"] as Vector2) * TILE
			var kinds: Array = (gr["members"] as Array).map(func(mm): return str(mm[0]) + ("_elite" if bool(mm[1]) else ""))
			var tag := "%02d_%s%s" % [40 + n, str(want[0]) if str(want[1]) == "" else str(want[1]), "_elite" if bool(want[2]) else ""]
			print("      %s: %s at %s, %d tiles from the cave" % [tag, str(kinds), str(gr["home"]), int((gr["home"] as Vector2).distance_to(g.map.spawn))])
			q.global_position = _spot_off(foes, home, 340.0, true)
			q.reset_physics_interpolation()
			g.rig.snap()
			await _frames(30)
			await _snap(tag + "_a_at_home")
			q.global_position = _spot_off(foes, home, 230.0, true)
			q.reset_physics_interpolation()
			g.rig.snap()
			await _frames(110)
			await _snap(tag + "_b_fight")
			await _frames(120)
			await _snap(tag + "_c_fight")
			await _frames(150)
			await _snap(tag + "_d_fight")
	g.queue_free()
	await _frames(3)


## Up to two groups of a sort, nearest first.
func _groups(foes, from: Vector2, what: String, site: String, elite: bool) -> Array:
	var out: Array = []
	for gr in foes.plan:
		if str(gr["what"]) != what or str(gr["site"]) != site:
			continue
		if (gr["members"] as Array).any(func(mm): return bool(mm[1])) != elite:
			continue
		out.append(gr)
	out.sort_custom(func(a, b): return ((a["home"] as Vector2) * TILE).distance_to(from) < ((b["home"] as Vector2) * TILE).distance_to(from))
	return out.slice(0, 1 if site != "" or elite else 2)


## The whole land from above, a dot for every group: hounds pale, goblins dark, elites ringed.
func _plan_picture(map: LandMap, plan: Array) -> void:
	var r: Rect2i = map.region
	var img := Image.create(r.size.x * 2, r.size.y * 2, false, Image.FORMAT_RGB8)
	for y in r.size.y:
		for x in r.size.x:
			var k := map.kind(r.position.x + x, r.position.y + y)
			var c := Color("#3a3944")
			if k == LandMap.WATER:
				c = Color("#3f5f7a")
			elif k == LandMap.TIN or k == LandMap.COPPER:
				c = Color("#6a5a48")
			elif map.walkable(r.position.x + x, r.position.y + y):
				c = Color("#8f9a78")
			img.fill_rect(Rect2i(x * 2, y * 2, 2, 2), c)
	var cave := (Vector2i(map.spawn) - r.position) * 2
	for ring in [FoePlan.SAFE, FoePlan.NEAR]:
		for a in 720:
			var at := cave + Vector2i(Vector2.from_angle(TAU * float(a) / 720.0) * float(ring) * 2.0)
			if Rect2i(0, 0, img.get_width(), img.get_height()).has_point(at):
				img.set_pixelv(at, Color("#e8e2c8"))
	img.fill_rect(Rect2i(cave - Vector2i(3, 3), Vector2i(7, 7)), Color("#ffffff"))
	for gr in plan:
		var at := (Vector2i(gr["home"] as Vector2) - r.position) * 2
		var elite: bool = (gr["members"] as Array).any(func(mm): return bool(mm[1]))
		if elite or str(gr["site"]) != "":
			img.fill_rect(Rect2i(at - Vector2i(6, 6), Vector2i(13, 13)), Color("#ffd24a") if elite else Color("#ffffff"))
		img.fill_rect(Rect2i(at - Vector2i(4, 4), Vector2i(9, 9)), Color("#f2efe6") if str(gr["what"]) == "hounds" else Color("#7a2f2a"))
	img.save_png("%s/00_where_they_live.png" % shot_dir)
	print("saved %s/00_where_they_live.png" % shot_dir)
