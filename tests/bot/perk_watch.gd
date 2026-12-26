## The role trees measured (Darren, 23 December 2026: perks are small bonuses, never one-blow kills late on). Used by
## play.gd's fights (duels, the boss simulator) and by wyrm_duel.gd.
##
## BOT_PERKS="punish,flank" (or "tree:striker", every perk of a tree in its order; "tree:striker:3", the first three):
## player one learns them and the squad's level is raised so all of them are awake. Ids the game does not know are
## said once and left out. `give` does nothing when they are already given.
##
## `Blows` counts every blow that lands, from the damage numbers enemies put up: how many, how many crit, the biggest,
## crits a minute (how often perks that start on a crit, Hot Streak and Achilles Heel, would start).

const Perks := preload("res://scripts/highlands/perks.gd")

static var _said := {}


static func wanted(text := "") -> Array:
	var want: Array = []
	for one in (text if text != "" else OS.get_environment("BOT_PERKS")).split(",", false):
		var bits := one.split(":")
		if bits[0] == "tree" and bits.size() >= 2:
			var all: Array = Perks.TREE.get(bits[1], [])
			want.append_array(all.slice(0, int(bits[2]) if bits.size() >= 3 else all.size()))
		else:
			want.append(one)
	return want


## Gives player one BOT_PERKS (and player two BOT_PERKS2, when there is a player two); the perks given now to player
## one ([] when nothing changed or nothing was asked).
static func give(g) -> Array:
	if g == null or g.get("levels") == null:
		return []
	var out: Array = []
	for pair in [[0, "BOT_PERKS"], [1, "BOT_PERKS2"]]:
		var i: int = pair[0]
		if not OS.has_environment(pair[1]) or i >= g.players.size():
			continue
		var got := _give_one(g, i, wanted(OS.get_environment(pair[1])))
		if i == 0:
			out = got
	return out


static func _give_one(g, i: int, want: Array) -> Array:
	var lv = g.levels
	var ok: Array = []
	for id in want:
		if Perks.known(str(id)):
			ok.append(str(id))
		elif not _said.has(str(id)):
			_said[str(id)] = true
			print("BOT    THE GAME HAS NO PERK " + str(id))
	while lv.perks.size() <= i:
		lv.perks.append([])
	# BOT_ORE=tin|copper: the character has mined both and picked this one (the Delver's Ore Knowledge). BOT_MEMORY=n:
	# this much Memory carried, put back at every fight (Laden).
	if i == 0 and OS.has_environment("BOT_ORE") and g.get("delver") != null:
		g.delver.learnt[0] = ["tin", "copper"]
		g.delver.chosen[0] = OS.get_environment("BOT_ORE")
	if i == 0 and OS.has_environment("BOT_MEMORY") and g.get("loot") != null:
		g.loot.purses[0].memory = int(OS.get_environment("BOT_MEMORY"))
	if lv.perks[i] == ok and int(lv.level) >= ok.size():
		return []
	lv.perks[i] = ok
	lv.level = maxi(int(lv.level), ok.size())
	print("BOT    player %d has the perks %s (squad level %d); awake: %s" % [i + 1, ", ".join(ok), lv.level, ", ".join(lv.awake(i))])
	return ok


class Blows:
	const NUMBER := preload("res://scripts/fx/damage_number.gd")
	var tree: SceneTree
	var n := 0
	var crits := 0
	var biggest := 0.0
	var big_crit := 0.0
	var from := 0
	var executed := 0               # Execution's own finish (its number is in the Striker's pale gold)
	var g                           # the Highlands game, for the Striker's own counts (none in the arena)
	var close_calls := 0
	var winds := 0                  # Third Wind blown (the dodge brought back whole)
	var finishers := 0              # finishers that hit, as Third Wind counts them (only with Third Wind)
	var streaks := 0                # Hot Streaks begun
	var hot_sum := 0.0
	var hot_full := 0               # ticks at the most
	var ticks := 0
	var _called := -99.0
	var payback := 0.0
	var paybacks := 0
	var taunts := 0                  # player one's taunts begun ...
	var taunt_s := 0.0               # ... how long they held in all ...
	var rest_most := 0.0             # ... and the longest wait after one
	var sparks := 0                  # Sparks knocked out (anybody's)
	var _taunting := false
	var _sparks := 0
	var healed: Array = [0.0, 0.0, 0.0, 0.0]     # per player: health gained in small steps (perks, regen) ...
	var big_heals: Array = [0.0, 0.0, 0.0, 0.0]  # ... and in big ones, a fifth of their health or more at once (potions, getting up)
	var _hp: Array = [-1.0, -1.0, -1.0, -1.0]
	var _wind := 0
	var _streak := 0
	var foe_ticks := 0               # Achilles Heel: enemy-ticks of living enemies seen ...
	var heel_ticks := 0              # ... of them walking slowed by it
	var heeled := 0                  # times a slow began
	var boss_ticks := 0              # the same for a boss alone (Rattlecrown, the Wyrm)
	var boss_heel := 0
	var spark_taken: Array = [0, 0, 0, 0]   # the Mender's Sparks taken, by who took them (the nearest player when it went) ...
	var spark_lost := 0              # ... and those that lay there until they went out
	var drifted := 0                 # ... of them that moved (Drift) before they went
	var mends: Array = [0, 0, 0, 0]  # Mending Runes' heals, by who was healed
	var _spk := {}                   # bot id -> [first at, last at, left]
	var _spk_n := 0
	var _mended := {}
	var lit := {}                    # version 162's perk lights: perk id -> times it lit up on player one's screen
	var _lit: Array = []

	func _init(t: SceneTree, game = null) -> void:
		tree = t
		g = game
		from = Engine.get_physics_frames()
		tree.node_added.connect(_added)
		tree.physics_frame.connect(_tick)
		var s = _striker()
		if s != null and s.called.size() > 0:
			_called = float(s.called[0])

	func _striker():
		if g == null or not is_instance_valid(g) or g.get("levels") == null or g.levels.get("striker") == null:
			return null
		return g.levels.striker

	func _tick() -> void:
		if g != null and is_instance_valid(g) and g.get("players") != null:
			for k in mini(g.players.size(), 4):
				var q = g.players[k]
				if not is_instance_valid(q):
					continue
				var hp := float(q.hp)
				if float(_hp[k]) >= 0.0 and hp > float(_hp[k]) and not q.get("is_down"):
					var gain := hp - float(_hp[k])
					if gain >= float(q.max_hp) * 0.2:
						big_heals[k] = float(big_heals[k]) + gain
					else:
						healed[k] = float(healed[k]) + gain
				_hp[k] = hp
		if g != null and is_instance_valid(g) and g.get("levels") != null:
			var w = g.levels.get("warden")
			if w != null and w.get("taunted") != null and (w.taunted as Array).size() > 0:
				var on := not (w.taunted[0] as Array).is_empty()
				if on and not _taunting:
					taunts += 1
				if on:
					taunt_s += 1.0 / float(Engine.physics_ticks_per_second)
				rest_most = maxf(rest_most, float(w.rest[0]))
				_taunting = on
			var m = g.levels.get("mender")
			if m != null and m.get("sparks") != null:
				var now := {}
				for sp in m.sparks:
					if not (sp as Dictionary).has("bot_id"):
						_spk_n += 1
						sp["bot_id"] = _spk_n
						_spk[_spk_n] = [sp["at"], sp["at"], float(sp["left"])]
					var e: Array = _spk[int(sp["bot_id"])]
					e[1] = sp["at"]
					e[2] = float(sp["left"])
					now[int(sp["bot_id"])] = true
				for id in _spk.keys():
					if now.has(id):
						continue
					var e: Array = _spk[id]
					if (e[0] as Vector2).distance_to(e[1]) > 4.0:
						drifted += 1
					if float(e[2]) > 0.05:
						var best := -1
						var bd := INF
						for k in mini(g.players.size(), 4):
							var d: float = g.players[k].global_position.distance_to(e[1])
							if d < bd:
								bd = d
								best = k
						if best >= 0:
							spark_taken[best] = int(spark_taken[best]) + 1
					else:
						spark_lost += 1
					_spk.erase(id)
				if m.get("mended") != null:
					for i2 in (m.mended as Array).size():
						for k2 in (m.mended[i2] as Dictionary).keys():
							var key := "%d>%d" % [i2, k2]
							if float(m.mended[i2][k2]) > float(_mended.get(key, 0.0)) + 0.5 and int(k2) < 4:
								mends[int(k2)] = int(mends[int(k2)]) + 1
							_mended[key] = float(m.mended[i2][k2])
					for key in _mended.keys():
						var ab: PackedStringArray = key.split(">")
						if not (m.mended[int(ab[0])] as Dictionary).has(int(ab[1])):
							_mended[key] = 0.0
				if (m.sparks as Array).size() > _sparks:
					sparks += (m.sparks as Array).size() - _sparks
				_sparks = (m.sparks as Array).size()
		for e in tree.get_nodes_in_group("enemies"):
			if not is_instance_valid(e) or bool(e.get("dead")) or e.get("heel_left") == null:
				continue
			var w0 = e.get("whole")
			if w0 != null and w0 != e:
				continue
			foe_ticks += 1
			var is_boss := str(e.get("kind")) in ["rattlecrown", "wyrm"]
			if is_boss:
				boss_ticks += 1
				if float(e.heel_left) > 0.0:
					boss_heel += 1
			if float(e.heel_left) > 0.0:
				heel_ticks += 1
				if not e.has_meta("bot_heeled"):
					heeled += 1
					e.set_meta("bot_heeled", true)
			elif e.has_meta("bot_heeled"):
				e.remove_meta("bot_heeled")
		if g != null and is_instance_valid(g) and g.get("levels") != null and g.levels.get("lights") != null:
			var now: Array = g.levels.lights.lit(0)
			for id in now:
				if not id in _lit:
					lit[id] = int(lit.get(id, 0)) + 1
			_lit = now
		var s = _striker()
		if s == null or s.streak.size() == 0:
			return
		ticks += 1
		if float(s.called[0]) != _called:
			_called = float(s.called[0])
			close_calls += 1
		var w := int(s.winds[0])
		if w < _wind and g.levels.has(0, "third_wind"):
			winds += 1
			finishers += 1
		elif w > _wind:
			finishers += w - _wind
		_wind = w
		var st := int(s.streak[0])
		if st > 0 and _streak == 0:
			streaks += 1
		_streak = st
		var h: float = s.hot(0)
		hot_sum += h
		if h >= float(s.STREAK_MOST) - 0.0001 and h > 0.0:
			hot_full += 1

	func _added(node: Node) -> void:
		if node.get_script() != NUMBER or node.word:
			return
		var txt := str(node.text).trim_suffix("!")
		if not txt.is_valid_float() or float(txt) <= 0.0:
			return
		if node.color == Color("#fff0b4"):
			executed += 1
			return
		if node.color == Color("#d08a3c"):
			payback += float(txt)          # (the Warden's Payback: its number is in bronze)
			paybacks += 1
			return
		n += 1
		biggest = maxf(biggest, float(txt))
		if node.crit:
			crits += 1
			big_crit = maxf(big_crit, float(txt))

	func stop() -> Dictionary:
		if tree.node_added.is_connected(_added):
			tree.node_added.disconnect(_added)
		if tree.physics_frame.is_connected(_tick):
			tree.physics_frame.disconnect(_tick)
		var s := float(Engine.get_physics_frames() - from) / float(Engine.physics_ticks_per_second)
		return {"n": n, "crits": crits, "crit_share": float(crits) / float(maxi(n, 1)), "biggest": biggest,
			"biggest_crit": big_crit, "crits_a_minute": float(crits) * 60.0 / maxf(s, 0.01), "seconds": s,
			"executed": executed, "close_calls": close_calls, "third_winds": winds, "finishers_hit": finishers, "streaks": streaks,
			"hot_mean": hot_sum / float(maxi(ticks, 1)), "hot_full_share": float(hot_full) / float(maxi(ticks, 1)),
			"payback": payback, "paybacks": paybacks, "taunts": taunts, "taunt_seconds": taunt_s, "rest_most": rest_most,
			"sparks": sparks, "healed": healed.duplicate(), "heel_share": float(heel_ticks) / float(maxi(foe_ticks, 1)), "heeled": heeled, "boss_heel_share": float(boss_heel) / float(maxi(boss_ticks, 1)),
			"spark_taken": spark_taken.duplicate(), "spark_lost": spark_lost, "drifted": drifted, "mends": mends.duplicate(), "lit": lit.duplicate(), "big_heals": big_heals.duplicate(),
			"healed_a_minute": healed.map(func(h): return float(h) * 60.0 / maxf(s, 0.01))}
