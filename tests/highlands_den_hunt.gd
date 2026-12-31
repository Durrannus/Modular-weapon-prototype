extends "res://tests/highlands_den_maze.gd"
## The hunt inside the Hound Den, played through (den_hunt.gd, foes/hunted.gd; version 167): the leader's strikes, her
## slipping off, her lair, and that there is only ever one of her. Cut from highlands_den_maze.gd in version 168, whose
## helpers it uses. Run it like the other checks (CLAUDE.md), or one part with `-- only=hunt|near|one|fight|where|left`.


func _parts() -> Array:
	return [["hunt", _hunt], ["near", _near_her], ["one", _one], ["fight", _fight], ["where", _where_on_lands], ["left", _left]]


func _what() -> String:
	return "the Hound Den's hunt"


# --- The hunt ----------------------------------------------------------------------------------------------------------------

func _hunt() -> void:
	var g = _game(WORLD, 1, true)
	await _frames(8)
	var h = g.den.hunt
	var p = g.players[0]
	p.unhurt = true
	_check(h.at == ["hall", "larder"] and h._trails.size() == 2 and h._trails.all(func(t): return t.size() > 12), "she strikes in the hall, then in the larder")
	_check(h._trails[0].all(func(n): return not n.visible), "and has left no trail yet")
	_check(await _come(g, "hall"), "whoever comes into the hall is struck at")
	var she = h.she
	# (Darren, 29 December: "just appears out of nowhere".)
	_check(she.after == p and not h._shows(she.global_position), "she sets out where no screen shows her (%.0f tiles off)" % (she.global_position.distance_to(p.global_position) / 32.0))
	var ran := await _until(func(): return she.after == null, 600)
	_check(ran > 30 and she._growl > 0.0 and she.global_position.distance_to(p.global_position) <= she.NEAR and p.hp == p.max_hp, "they see her run in for %.1f seconds, and she stops and growls before she goes for them" % (ran / 60.0))
	await _until(func(): return she._growl <= 0.0, 60)
	_check(she.elite and not she.has_meta("horn") and she.max_hp > 60.0 and is_equal_approx(she.hp, she.max_hp), "by the pack's leader, with all her health")
	_check(g.foes.packs[Hunt.KEY].hunting() and g.fight_near(0), "it is a fight like any other")
	_check(not she._may_howl(), "but she calls nobody")
	# Every way to hurt her stops where she slips off.
	she.take_hit(9999.0, Vector2.RIGHT, 0.0, true, Color.WHITE)
	_check(not she.dead and is_equal_approx(she.hp, she.max_hp * 0.75) and h.stage == 1, "no blow is hard enough to kill her out here: at three quarters she slips off")
	_check(she.fleeing and she.immune, "and nothing touches her any more")
	she.take_hit(9999.0, Vector2.RIGHT, 0.0, true, Color.WHITE)
	she._apply_damage(9999.0, false, Color.WHITE)
	she.apply_burn(500.0, 3.0)
	she._die()
	await _frames(6)
	_check(is_instance_valid(she) and not she.dead and is_equal_approx(she.hp, she.max_hp * 0.75), "no second blow, no fire and no Execution")
	_check(not g.loot.drops.has(Hunt.PIECE), "she leaves nothing behind but blood")
	_check(h._trails[0].all(func(n): return n.visible) and h._trails[1].all(func(n): return not n.visible), "which leads to where she waits next")
	var got := await _until(func(): return h.she == null, 400)
	_check(got >= 0 and not g.foes.packs.has(Hunt.KEY), "and is gone (%.1f seconds)" % (got / 60.0))
	_check(not await _come(g, "hall"), "she does not strike in the same place again")
	_check(await _come(g, "larder"), "but in the larder")
	she = h.she
	_check(is_equal_approx(she.hp, she.max_hp * 0.75), "with the health she got away with")
	she.apply_burn(500.0, 3.0)
	await _until(func(): return h.stage == 2, 60)
	_check(h.stage == 2 and is_equal_approx(she.hp, she.max_hp * 0.5), "burning, she slips off at a half")
	await _until(func(): return h.she == null, 400)
	# Her lair.
	_stand(p, h.middle("lair") + Vector2(0, 70))
	await _until(func(): return h._lair_pack() != null, 200)
	await _frames(5)
	var real: Array = h._lair_pack().members.filter(func(e): return e.has_meta("horn"))
	_check(real.size() == 1 and real[0].hp <= real[0].max_hp * 0.5 + 1.0 and h._lair_pack().members.size() == 4, "in her lair she has that half left, and her three (%s, %d)" % [real.map(func(e): return e.hp), h._lair_pack().members.size()])
	real[0].take_hit(9999.0, Vector2.RIGHT, 0.0, true, Color.WHITE)
	await _frames(5)
	_check(h.done and g.loot.drops.has(Hunt.PIECE), "there she dies, and leaves the horn's mouthpiece")
	_check(h._trails.all(func(t): return t.all(func(n): return not n.visible)) and h.health_left() == 1.0, "and the hunt is over in this world for good")
	h.stage = 0
	_check(not await _come(g, "hall"), "whoever comes back is not hunted")
	await _end(g)


## Lands where something lies near her lair: nothing done in any other place wakes her pack, both strikes come and last
## until she slips off, whatever her pack hears, and then she is in her lair with the half that is left.
func _near_her() -> void:
	for s: int in [10, 424242, 20, 27, 33, 46]:
		var g = _game(s, 1, true)
		await _frames(8)
		var h = g.den.hunt
		var p = g.players[0]
		p.unhurt = true
		var words := "land %d (%s): " % [s, str(h.at)]
		var woke := ""
		h.rest = INF                      # (she waits, so that every place can be stood in first)
		for name in g.den_plan["rooms"]:
			if name != "lair" and name != g.den_plan["nest"]:
				_stand(p, _middle(_nearest_to(g.den_plan["rooms"][name], h.middle("lair") / TILE)))
				await _until(func(): return h._lair_pack() != null, 120)
				await _frames(60)
				if h._lair_pack() != null and h._lair_pack().alert:
					woke += " " + name
		_check(h._lair_pack() != null and woke == "", words + "her pack hears nobody who works in another place%s" % woke)
		h.rest = 0.0
		for k in h.at.size():
			_check(await _come(g, h.at[k]), words + "she comes at whoever is in the %s" % h.at[k])
			_check(is_equal_approx(h.she.hp, 75.0 * Hunt.MORE * (1.0 - 0.25 * k)), "with so much health (%.0f)" % h.she.hp)
			if h._lair_pack() != null:   # (hers may be too far off to be on the land)
				h._lair_pack().wake(h._lair_pack().members[0])
			for blow in 40:
				if h.stage > k or h.she == null:
					break
				h.she.take_hit(9.0, Vector2.RIGHT, 0.0, false, Color.WHITE)
				await _frames(10)
			_check(h.stage == k + 1, "and stays until she has had enough, her pack awake or not")
			await _until(func(): return h.she == null and (h._lair_pack() == null or not h._lair_pack().alert), 500)
		_stand(p, h.middle("lair"))
		await _until(func(): return h._lair_pack() != null and h._lair_pack().alert, 120)
		var real: Array = h._lair_pack().members.filter(func(e): return e.has_meta("horn"))
		_check(h._lair_pack().alert and h._lair_pack().inside.size.x == 0.0 and real.size() == 1 and real[0].hp <= real[0].max_hp * (1.0 - 0.25 * h.at.size()) + 0.1 and is_equal_approx(real[0].max_hp, 75.0), "then she is in her lair, with what they left her of what she always had there")
		await _end(g)


func _nearest_to(tiles: Array, at: Vector2) -> Vector2i:
	var best: Vector2i = tiles[0]
	for t: Vector2i in tiles:
		if Vector2(t).distance_to(at) < Vector2(best).distance_to(at):
			best = t
	return best


## Every white leader there is on the land: the one that hunts, and the one in the lair.
func _leaders(g) -> Array:
	var out := get_nodes_in_group("enemies").filter(func(e): return e.has_meta("horn") and not e.dead and not e.is_queued_for_deletion() and e.pack == g.den.hunt._lair_pack())
	if is_instance_valid(g.den.hunt.she) and not g.den.hunt.she.is_queued_for_deletion():
		out.append(g.den.hunt.she)
	return out


## Walks somebody at a player's pace, or stands them still (`way` empty), until `done` or for so many ticks. What was
## wrong on the way, in words: two leaders at once, or one that was suddenly on somebody's screen, or off it (but faded away).
func _watch_her(g, i: int, way: PackedVector2Array, done: Callable, most: int) -> String:
	var bad := ""
	var last = null                      # where the one on the screen was, if there was one
	var there := 1.0                     # and how much of her was to be seen
	var k := 1                           # (the first is where they stand)
	for tick in most:
		if done.call():
			break
		if k < way.size():
			var p = g.players[i]
			var feet: Vector2 = p.global_position + Vector2(0, 14)
			p.input.move = (way[k] - feet).normalized()
			k += int(feet.distance_to(way[k]) < 14.0)
		await physics_frame
		var all := _leaders(g)
		if all.size() > 1 and not bad.contains("two"):
			bad += " two of her %.0f and %.0f away;" % [all[0].global_position.distance_to(g.players[i].global_position), all[1].global_position.distance_to(g.players[i].global_position)]
		var seen := all.filter(func(e): return Rect2(-Hunt.VIEW * 0.5, Hunt.VIEW).has_point(e.global_position - g.players[i].global_position))
		var at = seen[0].global_position if not seen.is_empty() else null
		var inner := Rect2(-Hunt.VIEW * 0.5, Hunt.VIEW).grow(-40.0)
		if at != null and last != null and at.distance_to(last) > 48.0:
			bad += " a leap of %.0f;" % at.distance_to(last)
		elif at == null and last != null and inner.has_point(last - g.players[i].global_position) and there > 0.1:
			bad += " gone from sight;"
		elif at != null and last == null and tick > 0 and inner.has_point(at - g.players[i].global_position) and g.den.hunt.she == null:
			bad += " there from nowhere;"
		last = at
		there = seen[0].modulate.a if not seen.is_empty() else 1.0
	g.players[i].input.move = Vector2.ZERO
	return bad


func _walk(g, i: int, to: Vector2) -> PackedVector2Array:
	return g.foes.nav.path(g.players[i].global_position + Vector2(0, 14), to)


## In her lair, alone, with what she carries and the health the strikes have left her.
func _back_in_bed(g, share: float) -> bool:
	var all := _leaders(g)
	return g.den.hunt.she == null and all.size() == 1 and all[0].has_meta("horn") and g.den.hunt._lair_pack().members.size() == 4 and absf(all[0].hp - all[0].max_hp * share) < 1.0


## Never two of her (the bot, 26 December: on these two lands both could be on one screen).
func _one() -> void:
	for s: int in [20, 46, 2, 7]:
		var g = _game(s, 1, true)
		await _frames(8)
		var h = g.den.hunt
		var p = g.players[0]
		p.unhurt = true
		var words := "land %d (%s): " % [s, str(h.at)]
		_check(h.at.size() == (1 if s == 20 and form == WorldGen.FIRST else 2) and h.at.all(func(n): return Hunt._seen_from(g.den_plan["rooms"][n], h.middle("lair") / TILE) <= Hunt.HARDLY), words + "her bed is out of sight from wherever she strikes, and a few steps round it")
		var bed: Vector2 = h.middle("lair")
		# Chased from the first place into her lair, with a wound that is no strike yet.
		_check(await _come_unseen(g, h.at[0]), "she comes")
		h.she.take_hit(22.5, Vector2.RIGHT, 0.0, false, Color.WHITE)
		var bad := await _watch_her(g, 0, _walk(g, 0, bed + Vector2(0, 30)), func(): return h.she == null and h._in_lair(), 2400)
		_check(bad == "" and h.stage == 0, words + "chased into her lair, nobody ever sees two of her or sees her vanish%s" % bad)
		bad = await _watch_her(g, 0, [], func(): return false, 60)
		_check(bad == "" and _back_in_bed(g, 0.9) and h._lair_pack().alert, "and it is the leader who has run in, hurt as she was, and fights there%s" % bad)
		# Away again, and both strikes, each followed to her bed.
		_stand(p, g.den.mouth_foot() + Vector2(0, 1500))
		await _until(func(): return h._lair_pack() == null or not h._lair_pack().alert, 900)
		_check(h.health_left() == 1.0, "once nobody is in the Den she is whole again")
		for k in h.at.size():
			h.rest = 0.0
			_check(await _come_unseen(g, h.at[k]), "she comes at whoever is in the %s" % h.at[k])
			_check(_leaders(g) == [h.she], "and is nowhere else")
			h.she.take_hit(9999.0, Vector2.RIGHT, 0.0, false, Color.WHITE)
			_check(h.stage == k + 1, "she slips off")
			h.rest = INF
			var last: bool = k == h.at.size() - 1
			var after: Vector2 = bed + Vector2(0, 30) if last else h.middle(h.at[k + 1])
			bad = await _watch_her(g, 0, _walk(g, 0, after), func(): return h.she == null and (not last or h._in_lair()), 2400)
			_check(bad == "", words + "followed after strike %d there is only ever one of her%s" % [k + 1, bad])
			await _frames(2)
			_check(h._lair_pack() == null or _back_in_bed(g, 1.0 - 0.25 * (k + 1)), "and she is in her bed again, with what health she has left (%s, her pack %d)" % [str(_leaders(g).map(func(e): return [e.hp, e.get_meta("horn")])), h._lair_pack().members.size() if h._lair_pack() != null else -1])
		await _end(g)
	await _always_back()


## A strike fought to its end by somebody who steps about, from the side of the place that is nearest her bed: 13 blows,
## one a second. After it the player stands where they are, or goes after her as fast as they can.
func _fight() -> void:
	for s: int in [20, 46, 2, 7]:
		var g = _game(s, 1, true)
		await _frames(8)
		var h = g.den.hunt
		var p = g.players[0]
		p.unhurt = true
		for k in h.at.size():
			var words := "land %d, the %s: " % [s, h.at[k]]
			var tiles: Array = (g.den_plan["rooms"][h.at[k]] as Array).filter(func(t): return g.foes.nav.is_free(t))
			var from := _middle(_nearest_to(tiles, h.middle("lair") / TILE))
			_stand(p, from)
			h.rest = 0.0
			await _until(func(): return h.she != null, 240)
			var home := h.she == null
			for tick in 900:
				if home or h.stage > k or h.she == null:
					break
				home = h.she.homing
				var to := from + Vector2.from_angle(float(tick) / 40.0) * 100.0      # (round and round, three tiles off)
				p.input.move = (to - p.global_position).limit_length(1.0)
				if tick % 60 == 59:
					h.she.take_hit(h.she.max_hp * 0.25 / 12.5, Vector2.RIGHT, 0.0, false, Color.WHITE)
				await physics_frame
			p.input.move = Vector2.ZERO
			_check(not home and h.stage == k + 1, words + "fought to its end, whoever steps about")
			var bad: String = await _watch_her(g, 0, PackedVector2Array(), func(): return h.she == null, 600)
			_check(bad == "" and h.she == null, words + "and whoever stands and looks after her sees her run out of sight%s" % bad)
		await _end(g)


## Which places she strikes in on many lands.
func _where_on_lands() -> void:
	var got := {0: 0, 1: 0, 2: 0}
	var poor: Array = []
	for s in range(1, 47):
		var g = _land(s)
		var at: Array = Hunt.places(g.den_plan) if g.den_plan.get("ok", false) == true else []
		got[at.size()] += 1
		if not at.is_empty():
			var lair: Vector2 = Hunt.DenThings.middle(g.den_plan["rooms"]["lair"])
			if at.any(func(n): return Hunt._seen_from(g.den_plan["rooms"][n], lair) > Hunt.HARDLY):
				poor.append(s)
			print("    land %d: %s" % [s, ", ".join(at)])
		g.free()
	_check(int(got[2]) >= 36 and poor.size() <= 2 and int(got[0]) <= 4, "of 46 lands %d have two strikes, %d one and %d none; her bed is near on %s" % [got[2], got[1], got[0], str(poor)])


## Whatever becomes of the hunt, she is in her lair afterwards with the horn's mouthpiece.
func _always_back() -> void:
	var g = _game(WORLD, 2, true)
	await _frames(8)
	var h = g.den.hunt
	for p in g.players:
		p.unhurt = true
	var see_her := func() -> bool:       # (whoever goes and looks finds her)
		for p in g.players:
			p.is_down = false
			_stand(p, h.middle("lair") + Vector2(0, 40))
		await _until(func(): return h.she == null and h._lair_pack() != null and h._lair_pack().members.size() == 4, 900)
		await _frames(3)
		var there := _back_in_bed(g, h.health_left())
		for p in g.players:
			_stand(p, g.den.mouth_foot() + Vector2(0, 1500))
		await _until(func(): return h._lair_pack() == null or not h._lair_pack().alert, 900)
		h.rest = 0.0
		return there
	for way in ["left", "fell", "saved", "alone", "off", "asleep"]:
		_stand(g.players[1], h.middle(h.at[0]) + Vector2(20, 40))
		_check(await _come_unseen(g, h.at[0]), "(%s) she comes" % way)
		h.she.take_hit(5.0, Vector2.RIGHT, 0.0, false, Color.WHITE)
		match way:
			"left":
				for p in g.players:
					_stand(p, g.den.mouth_foot() + Vector2(0, 1500))
				await _until(func(): return h.she == null, 900)
			"fell":
				for p in g.players:
					p.is_down = true
				await _until(func(): return h.she == null, 900)
			"saved":
				var data: Dictionary = JSON.parse_string(JSON.stringify(g.den.world_data()))
				g.den.set_world_data(data)
				await _frames(30)
			"alone":                     # (a friend who drops leaves the game's list)
				g.players[1].is_down = true
				_stand(g.players[1], g.den.mouth_foot() + Vector2(0, 2500))
				await _frames(60)
			"off":                       # (everything of hers taken off the land under the hunt)
				h.she.queue_free()
				await _frames(3)
			"asleep":
				if h._lair_pack() != null:
					g.foes._sleep(int(g.den.groups["deep"]))
				await _frames(3)
		_check(await see_her.call(), "(%s) and is in her lair again, whole, with the mouthpiece" % way)
	# She is out hunting when the world is saved and opened again.
	await _come_unseen(g, "hall")
	var kept: Dictionary = {"seed": WORLD, "land": WorldGen.GEN, "count": SaveCount.NOW, "den_maze": DenPlan.Maze.data(g.den_plan["maze"]), "den_mouth": DenPlan.data(g.den_plan)}
	kept.merge(JSON.parse_string(JSON.stringify(g.den.world_data())))
	await _end(g)
	g = _game(WORLD, 1, true, kept)
	await _frames(8)
	h = g.den.hunt
	g.players[0].unhurt = true
	_stand(g.players[0], h.middle("lair") + Vector2(0, 40))
	await _until(func(): return h._lair_pack() != null and h._lair_pack().members.size() == 4, 300)
	_check(_back_in_bed(g, 1.0), "a world left while she hunted has her in her lair")
	var her = _leaders(g)[0]
	her.take_hit(9999.0, Vector2.RIGHT, 0.0, true, Color.WHITE)
	await _frames(5)
	_check(g.loot.drops.has(Hunt.PIECE) and _leaders(g).is_empty(), "and killed there she leaves it, and is not put back")
	await _end(g)


## Leaving her, falling, and going round her.
func _left() -> void:
	var g = _game(WORLD, 1, true)
	await _frames(8)
	var h = g.den.hunt
	var p = g.players[0]
	p.unhurt = true
	await _come(g, "hall")
	h.she.take_hit(5.0, Vector2.RIGHT, 0.0, false, Color.WHITE)
	_stand(p, g.den.mouth_foot() + Vector2(0, 1500))
	var got := await _until(func(): return h.she == null, 900)
	_check(got >= 0 and h.stage == 0 and h.rest > 0.0, "whoever gets clean away from her has the whole of it before them still")
	h.rest = 0.0
	_check(await _come(g, "hall"), "she tries again")
	p.is_down = true
	got = await _until(func(): return h.she == null, 900)
	_check(got >= 0 and h.stage == 0, "and again after everybody fell")
	p.is_down = false
	h.rest = 0.0
	_stand(p, h.middle("lair") + Vector2(0, 70))
	await _until(func(): return h._lair_pack() != null, 200)
	await _frames(20)
	var real: Array = h._lair_pack().members.filter(func(e): return e.has_meta("horn"))
	_check(real.size() == 1 and is_equal_approx(real[0].hp, real[0].max_hp), "straight into her lair, she is there with all her health")
	h._lair_pack().wake()
	_check(not await _come(g, "hall") or not h._lair_pack().alert, "and never in two places")
	await _end(g)
	# A land where she keeps to the first tunnels: nobody is hunted.
	g = _game(24, 1, true)
	await _frames(8)
	_check(g.den.ok() and g.den.hunt.at.is_empty() and g.den.hunt.over(), "where there is no room for a maze there is no hunt")
	await _end(g)
	for s in [10, 20]:
		g = _game(s, 1, true)
		await _frames(8)
		g.players[0].unhurt = true
		var ok: bool = await _come(g, g.den.hunt.at[0])
		_check(ok and not g.den.hunt.she.fleeing, "land %d, with less room, has its hunt too (%s)" % [s, str(g.den.hunt.at)])
		await _end(g)
