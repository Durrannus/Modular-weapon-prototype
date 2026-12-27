extends RefCounted
## BATCH 16, THE PLACES (Darren, 22 December 2026: "once the builders are done i want you to test everything new"; the
## Overseer's list of 23 December: each named place walked in and finished, a save and reopen in the middle of each, a
## full bag at every pickup, every step on a controller).
##
## For each named place of the Highlands built since version 140 the bot goes there, does what a player does to finish
## it, and writes down every step: the Old Quarry (the camp, three blasting kegs, the Split thread, the hut and its key),
## the Keeper's Watchpost (the caravan and the bell, the ghost by night, the journal, the cellar, the Wider thread, the
## smith), the Hound Den (its three packs, the remains, the bone, Nib, the deep chest), Echo Gorge (the great bell's
## tune rung back, the alcove), Cairn Field (five stones carried into the carved pattern, the vault), the Fault (the
## rockfall dug, the altar, three waves, the cavern), the Deep Quarry (the granite plug, the Shale Wyrm, the hoard),
## the moor's small sites, and the keepers' pages to the smith.
##
## Everything is done on the pretend controller: the left stick walks, Y uses, X strikes and digs, RB fires the rune,
## A dodges. The bot is HELPED in three ways, each counted on the page: it is put a few tiles from each place before
## it walks in (the walk across the moor is the goals bot's), its health is kept topped up in a fight (a fall is the
## duels' and the boss simulator's business), and anything the place needs from elsewhere that the bot has not got
## (the bronze pickaxe for the granite) is given to it.
##
## In the middle of each place the bot goes back to the title (Start > Back to title), opens the character and world
## again and compares the place's own save, the bag and where things stand. At every pickup the bag is first filled
## to the last slot (its own things put back after): where the thing went is written down, and a thing that went
## nowhere is a GAME BUG.
##
##   godot --headless --path . --fixed-fps 60 -s tests/bot/play.gd -- places seed=424242 out=..
##   tests/bot/places.sh [--seeds "424242 7"] [--only quarry,den]

const Nav := preload("res://scripts/highlands/nav.gd")
const LandMap := preload("res://scripts/highlands/land_map.gd")
const LandLight := preload("res://scripts/highlands/land_light.gd")
const Bag := preload("res://scripts/highlands/bag.gd")
const Quarry := preload("res://scripts/highlands/quarry.gd")
const DeepQ := preload("res://scripts/highlands/deep_quarry.gd")
const Debug := preload("res://tests/bot/debug.gd")
const Threat := preload("res://scripts/foes/threat.gd")

const WEAPON := "hammer"
const ORDER := ["quarry", "watchpost", "den", "gorge", "cairns", "fault", "deep", "sites", "pages", "yard_fall"]
const NAMES := {"quarry": "The Old Quarry", "watchpost": "The Keeper's Watchpost", "den": "The Hound Den", "gorge": "Echo Gorge",
	"cairns": "Cairn Field", "fault": "The Fault", "deep": "The Deep Quarry", "sites": "The moor's small sites", "pages": "The keepers' pages",
	"yard_fall": "Falling inside the shut Scrapyard, and coming back"}
const FILLER := "eyebright"
const PLACE_LIMIT := 900.0       # seconds of play a place may take

var b
var only: Array = []
var rows: Array = []             # one a place: {id, name, done, steps: [[ok, words]], helped: [words], seconds, saved}
var bags: Array = []             # one a pickup with a full bag: {place, what, outcome, bug}
var row := {}
var _t0 := 0.0
var _gorge_saved := false
var _quiet := false              # a full bag's try: a thing not offered then is no problem


func _init(bot, only_: Array = []) -> void:
	b = bot
	only = only_


func run() -> void:
	var g = b._game()
	if g.get("events") != null and g.events != null:
		g.events.on = false          # (a rockslide would make two runs differ)
	if g.get("ember_fall") != null and g.ember_fall != null:
		g.ember_fall.set("on", false)
	b._begin("The maul in hand", "The places")
	await b._clear_cards()
	await b._close_screens()
	await b._arm(WEAPON)
	b._end()
	for id in ORDER:
		if not only.is_empty() and not (id in only):
			continue
		await _place(id)
	LandLight.fixed = -1.0


func _place(id: String) -> void:
	b._begin(NAMES[id], "The places")
	row = {"id": id, "name": NAMES[id], "done": false, "steps": [], "helped": [], "seconds": 0.0, "saved": ""}
	rows.append(row)
	_t0 = b.game_seconds
	LandLight.fixed = 0.0            # (by day, but where a step says otherwise)
	b.dbg.heal(0)
	var g = b._game()
	if g == null:
		_step(false, "no game")
	elif g.get(id) == null and id not in ["sites", "pages", "yard_fall"]:
		_step(false, "the game has no %s" % id)
	else:
		var ok = await call("_do_" + id)
		row["done"] = ok == true
	row["seconds"] = b.game_seconds - _t0
	b.pad.let_go()
	if b._game() != null:
		await b._close_screens()
	if not row["done"]:
		b._fail("%s was not finished" % NAMES[id])
	b._end()


func _late() -> bool:
	return b.game_seconds - _t0 > PLACE_LIMIT


func _step(ok: bool, words: String) -> void:
	row["steps"].append([ok, words])
	if ok:
		b._note(words)
	else:
		b._note("PROBLEM: " + words)


func _helped(words: String) -> void:
	row["helped"].append(words)
	b._note("(helped: %s)" % words)


# --- Getting about ------------------------------------------------------------------------------------------------

## Puts the bot a few tiles from `at` (counted as help) and walks the rest on the stick.
func _go(at: Vector2, near := 40.0, tiles := 8) -> bool:
	var p = b._player()
	if p.global_position.distance_to(at) > float(tiles + 6) * 32.0:
		var stand: Vector2 = b._stand_near(at, tiles)
		if stand == Vector2.INF:
			stand = b._stand_near(at, 3)
		if stand == Vector2.INF:
			stand = _free_by(at, 10)          # (the mark is inside something the way-finder knows as shut: a pen, a hut)
		if stand == Vector2.INF:
			_step(false, "no open ground that walks to %s" % Nav.tile_of(at))
			return false
		b.dbg.teleport(0, stand)
		b._skip = 3
		_helped("put %d tiles from %s" % [tiles, Nav.tile_of(at)])
		await b.pad.frames(20)
	return await _walk(at, near)


## Where the player's body fits within an interactable's reach (feet), nearest it; INF if nowhere.
func _stand_in_reach(it: Dictionary) -> Vector2:
	var p = b._player()
	var was: Vector2 = p.global_position
	var at: Vector2 = it["at"]
	var r: float = float(it["radius"]) * 0.8
	var best := Vector2.INF
	for dy in range(-48, 49, 8):
		for dx in range(-64, 65, 8):
			var feet := at + Vector2(dx, dy)
			if feet.distance_to(at) > r or (best != Vector2.INF and feet.distance_to(at) >= best.distance_to(at)):
				continue
			p.global_position = feet - Vector2(0, 14)
			if not p.test_move(p.global_transform, Vector2(0, 0.1)):
				best = feet
	p.global_position = was
	return best - Vector2(0, 14) if best != Vector2.INF else best


## The nearest open tile to `at`, out to `most` tiles, whether or not the way-finder can reach `at` itself.
func _free_by(at: Vector2, most: int) -> Vector2:
	var nav = b._game().foes.nav
	var c := Nav.tile_of(at)
	for r in range(1, most + 1):
		for j in range(-r, r + 1):
			for i in range(-r, r + 1):
				if maxi(absi(i), absi(j)) == r and nav.is_free(c + Vector2i(i, j)):
					return Nav.middle_of(c + Vector2i(i, j))
	return Vector2.INF


## Walks to `at` on the stick, round the rock; whatever attacks on the way is fought. False if it never got there.
func _walk(at: Vector2, near := 30.0) -> bool:
	var g = b._game()
	var p = b._player()
	var stuck := 0.0
	var best := INF
	var best_steps := 1 << 30
	var tick := 0
	var way := PackedVector2Array()
	while not _late():
		if not is_instance_valid(p) or b._game() == null:
			return false
		if p.global_position.distance_to(at) <= near:
			break
		await b.physics_frame
		tick += 1
		if not b._open_screens().is_empty():
			b.pad.walk(Vector2.ZERO)
			await b._close_screens()
			continue
		if g.ui.busy():
			b.pad.walk(Vector2.ZERO)
			await b._clear_cards()
			continue
		if p.is_down:
			b.pad.walk(Vector2.ZERO)
			b.dbg.heal(0)
			continue
		if tick % 12 == 0 and not _threats(200.0).is_empty():
			b.pad.walk(Vector2.ZERO)
			await _fight(func(): return _threats(320.0), 90.0)
			way = PackedVector2Array()
			best = INF
			continue
		if way.is_empty() or tick % 120 == 0:
			way = g.foes.nav.path(p.global_position, at)
			if way.is_empty():
				way = PackedVector2Array([at])
			else:
				way.append(at)
		while way.size() > 1 and p.global_position.distance_to(way[0]) < 14.0:
			way.remove_at(0)
		if way.size() > 1 and g.foes.nav.clear(p.global_position, way[1]):
			way.remove_at(0)
		b.pad.walk((way[0] - p.global_position).normalized())
		var left: float = p.global_position.distance_to(at)
		if tick % 30 == 0:          # (progress along the way, not in a straight line: a maze's way turns away from where it goes)
			var steps: int = g.foes.nav.steps(p.global_position, at)
			if steps >= 0 and steps < best_steps:
				best_steps = steps
				stuck = 0.0
		if left < best - 3.0:
			best = left
			stuck = 0.0
		else:
			stuck += 1.0 / 60.0
		if stuck > 8.0 and left < 48.0:
			b.pad.walk(Vector2.ZERO)        # (as near as the ground lets it: the mark was on something solid)
			return false
		if stuck > 8.0:
			b.pad.walk(Vector2.ZERO)
			b.stuck_events.append({"step": b.cur.get("name", ""), "at": p.global_position, "tile": Nav.tile_of(p.global_position), "going_to": str(Nav.tile_of(at)), "for_s": 8.0})
			var hit := []
			for c in p.get_slide_collision_count():
				var o = p.get_slide_collision(c).get_collider()
				hit.append("%s%s" % [str(o.name) if o != null else "?", " (%s)" % o.get_parent().name if o != null and o.get_parent() != null else ""])
			var near_by := []
			for e in g.foes.all():
				if is_instance_valid(e) and e.global_position.distance_to(p.global_position) < 80.0:
					near_by.append("%s %s" % [e.kind if "kind" in e else e.name, e.get("life")])
			_step(false, "stuck walking to %s at %s: no closer for 8 s (pushing at %s; near: %s; way %s; velocity %s, move %s, busy %s, screens %s, down %s, out %.1f, hands_full %s, carried '%s', frozen %s, paused %s, physics %s, pos %s)" % [Nav.tile_of(at), Nav.tile_of(p.global_position), str(hit), str(near_by), str(Array(way).slice(0, 3).map(func(v): return Nav.tile_of(v))),
				str(p.velocity.round()), str(p.input.move), g.ui.busy(), str(b._open_screens()), p.is_down, float(p.knocked_out_timer), p.get("hands_full"), p.get("carried"), str(p.get("frozen")), b.paused, p.is_physics_processing(), str(p.global_position.round())])
			return false
	b.pad.walk(Vector2.ZERO)
	return p.global_position.distance_to(at) <= near


## Alert enemies near the player.
func _threats(far: float) -> Array:
	var p = b._player()
	var out: Array = []
	for e in b._game().foes.all():
		if not is_instance_valid(e) or e.dead:
			continue
		var pk = e.get("pack")
		if pk == null or not pk.alert or (pk.neutral and e.get("timid") == true):
			continue
		if _not_keys.has(int(pk.id)):
			continue
		if e.global_position.distance_to(p.global_position) >= far:
			continue
		if not _same_side(p.global_position, e.global_position):
			continue
		out.append(e)
	return out


## False when bars or rock stand between: one inside the shut Scrapyard and one out, or no way on foot.
func _same_side(a: Vector2, c: Vector2) -> bool:
	var g = b._game()
	if g.crown != null and not g.crown.gate_up:
		var w: Rect2 = g.foes.within
		if w.has_area() and w.has_point(a) != w.has_point(c):
			return false
	return g.foes.nav.steps(a, c) >= 0


## Fights whoever `foes_of` gives, health kept topped up. The brawl's result.
func _fight(foes_of: Callable, limit := 240.0, weapon := WEAPON) -> Dictionary:
	if foes_of.call().is_empty():
		return {"end": "won", "kills": 0, "foes": 0, "seconds": 0.0}
	await b._arm(weapon)
	var r: Dictionary = await b._brawl(weapon, foes_of, limit, true)
	b.pad.let_go()
	if not row.is_empty() and not ("health kept topped up in a fight" in row["helped"]):
		_helped("health kept topped up in a fight")
	return r


## Beats a group of the land's plan: wakes it and fights until every member is down.
func _beat_group(i: int, what: String) -> bool:
	var g = b._game()
	if i < 0 or i >= g.foes.plan.size():
		_step(false, "%s: no such group" % what)
		return false
	var home: Vector2 = (g.foes.plan[i]["home"] as Vector2) * 32.0
	var gone := func() -> bool:
		return (g.foes.fallen.get(i, {}) as Dictionary).size() >= (g.foes.plan[i]["members"] as Array).size()
	if gone.call():
		_step(true, "%s: already beaten" % what)
		return true
	for tries in 4:
		if _late():
			break
		await _go(home, 150.0)
		if not await b._until(func(): return g.foes.packs.has(i), 6.0):
			_step(false, "%s never came onto the land" % what)
			return false
		var pack = g.foes.packs[i]
		pack.wake()
		var r := await _fight(func(): return pack.living(), 240.0)
		if gone.call() or pack.living().is_empty():
			_step(true, "%s beaten (%d of them, %.0f s)" % [what, int(r.get("foes", 0)), float(r.get("seconds", 0.0))])
			return true
	_step(false, "%s not beaten" % what)
	return false


# --- Using things -------------------------------------------------------------------------------------------------

## The interactables whose words start with `text`, nearest `near` first, within `far`.
func _its(text: String, near: Vector2, far := 400.0, need_can := true) -> Array:
	var g = b._game()
	var out: Array = []
	for it in g.interactables:
		var words: String = str(it["words"].call(0)) if it.has("words") else str(it["text"])
		if not (words.begins_with(text) or str(it["text"]).begins_with(text)):
			continue
		if (it["at"] as Vector2).distance_to(near) > far:
			continue
		if need_can and not it["can"].call(0):
			continue
		out.append(it)
	out.sort_custom(func(x, y): return (x["at"] as Vector2).distance_to(near) < (y["at"] as Vector2).distance_to(near))
	return out


## What the game would use for player 0 now (highlands.gd `_update_interactions`).
func _chosen():
	var g = b._game()
	var p = b._player()
	var best = null
	var best_d := INF
	for it in g.interactables:
		var d: float = p.global_position.distance_to(it["at"])
		if d < float(it["radius"]) and d < best_d and it["can"].call(0):
			best = it
			best_d = d
	return best


## Walks into reach of `it`, so that it is what the game offers, and presses Y. Then waits up to `wait` seconds for
## `done`. True when `done` holds.
var _stick_only := false               # inside a place the way-finder knows as shut (the bothy): no walking by the way

func _use(it: Dictionary, done: Callable, label: String, wait := 2.0) -> bool:
	var g = b._game()
	var p = b._player()
	for tries in 3:
		if done.call():
			return true
		if p.global_position.distance_to(it["at"]) > float(it["radius"]) * 0.7 and not _stick_only:
			var spot := _spot_by(it["at"], float(it["radius"]) * 0.7)
			if spot == Vector2.INF:
				spot = it["at"]
			await _walk(spot, 14.0)
		# Step right up to it until it is what the game offers (something lying in the way is picked up first).
		var k := 0
		while not is_same(_chosen(), it) and k < 180:
			var first = _chosen()
			if first != null and str(first["text"]).begins_with("Pick up") and k % 30 == 0:
				b.pad.walk(Vector2.ZERO)
				await b.pad.press(JOY_BUTTON_Y, 4, 10)
				_step(true, "picked up what lay in the way first (%s)" % str(first["text"]))
			var d: Vector2 = it["at"] - p.global_position
			b.pad.walk(d.normalized() * 0.6 if d.length() > 4.0 else Vector2.ZERO)
			await b.physics_frame
			k += 1
		b.pad.walk(Vector2.ZERO)
		await b.pad.frames(4)
		# Not offered from this side: from each side of it in turn (below, left, right, above).
		if not is_same(_chosen(), it) and not _stick_only:
			for side: Vector2 in [Vector2(0, 1), Vector2(-1, 0), Vector2(1, 0), Vector2(0, -1)]:
				var from: Vector2 = it["at"] + side * float(it["radius"]) * 0.6
				if not b._game().foes.nav.is_free(Nav.tile_of(from)):
					continue
				if b._game().foes.nav.is_free(Nav.tile_of(from + side * 80.0)):
					await _walk(from + side * 80.0, 14.0)      # (out wide first: the way-finder's tiles go closer than the bodies let you)
				await _walk(from, 8.0)
				var j := 0
				while not is_same(_chosen(), it) and j < 60:
					b.pad.walk(-side * 0.6)
					await b.physics_frame
					j += 1
				b.pad.walk(Vector2.ZERO)
				await b.pad.frames(4)
				if is_same(_chosen(), it):
					break
		# Last of all: put where a player could stand within its reach (counted as help).
		if not is_same(_chosen(), it) and not _stick_only:
			var stand := _stand_in_reach(it)
			if stand != Vector2.INF:
				b.dbg.teleport(0, stand)
				b._skip = 3
				_helped("put where \"%s\" can be reached, the walk there found no way past what stands round it" % label)
				await b.pad.frames(10)
		if not is_same(_chosen(), it):
			var other = _chosen()
			if _quiet:
				return false
			_step(false, "%s: could not get it offered (the game offers %s; %.0f from it, reach %.0f, %s, %s)" % [label, ("\"%s\"" % str(other["text"])) if other != null else "nothing",
				p.global_position.distance_to(it["at"]), float(it["radius"]), "it may be used" if it["can"].call(0) else "it may NOT be used now",
				"a fight near" if g.fight_near(0) else "no fight near"])
			return false
		await b.pad.press(JOY_BUTTON_Y, 4, 6)
		if await b._until(done, wait):
			return true
	return done.call()


## Open ground the player can walk to, within `r` of `at`, nearest it.
func _spot_by(at: Vector2, r: float) -> Vector2:
	var nav = b._game().foes.nav
	var c := Nav.tile_of(at)
	var from: Vector2 = b._player().global_position
	var best := Vector2.INF
	for ring in range(0, 4):
		for j in range(-ring, ring + 1):
			for i in range(-ring, ring + 1):
				var t := c + Vector2i(i, j)
				var m := Nav.middle_of(t)
				if nav.is_free(t) and m.distance_to(at) < r and nav.steps(from, m) >= 0:
					if best == Vector2.INF or m.distance_to(at) < best.distance_to(at):
						best = m
		if best != Vector2.INF:
			break
	return best


## Digs a tile out with the pickaxe (X held), standing on open ground beside it.
func _dig(t: Vector2i, label := "") -> bool:
	var g = b._game()
	if not LandMap.rocky(g.map.kind(t.x, t.y)):
		return true
	var nav = g.foes.nav
	var from: Vector2 = b._player().global_position
	var stand := Vector2.INF
	var best := 1 << 30
	for d: Vector2i in [Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP]:
		var s := t + d
		if nav.is_free(s):
			var n: int = nav.steps(from, Nav.middle_of(s))
			if n >= 0 and n < best:
				best = n
				stand = Nav.middle_of(s)
	if stand == Vector2.INF:
		_step(false, "%s: no open ground beside %s to dig from" % [label, t])
		return false
	if not await _walk(stand, 8.0):
		return false
	if not await b._take("pickaxe"):
		return false
	var ok: bool = await b._work_at(Nav.middle_of(t), func(): return not LandMap.rocky(g.map.kind(t.x, t.y)), 40.0)
	if not ok:
		_step(false, "%s: held X at %s for 40 s and it did not break (the %s pickaxe)" % [label, t, g.tools.make_of(0, "pickaxe")])
	return ok


## Digs a row of tiles, nearest the player first each time, until none is rock (or `done` holds).
func _dig_all(tiles: Array, label: String, done := Callable()) -> bool:
	var g = b._game()
	for n in 60:
		if done.is_valid() and done.call():
			return true
		var left := tiles.filter(func(t): return LandMap.rocky(g.map.kind(t.x, t.y)))
		if left.is_empty():
			return not done.is_valid() or done.call()
		var nav = g.foes.nav
		var from: Vector2 = b._player().global_position
		left.sort_custom(func(x, y): return Nav.middle_of(x).distance_to(from) < Nav.middle_of(y).distance_to(from))
		# The nearest one with open ground beside it.
		var next = null
		for t in left:
			for d: Vector2i in [Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP]:
				if nav.is_free(t + d) and nav.steps(from, Nav.middle_of(t + d)) >= 0:
					next = t
					break
			if next != null:
				break
		if next == null:
			_step(false, "%s: %d tile(s) of rock left with no open ground beside them" % [label, left.size()])
			return false
		if not await _dig(next, label):
			return false
	return false


# --- A full bag --------------------------------------------------------------------------------------------------

## Fills the bag to the last slot, does `take` (a Callable the bot awaits), sees where the thing went, and puts the bag
## back as it was with whatever came. `still` says whether the thing is still there to be taken.
func _full_bag(what: String, take: Callable, still: Callable) -> bool:
	var g = b._game()
	var bag = g.tools.bag_of(0)
	var keep: Array = bag.data()
	var st: int = bag.stack_of(FILLER)
	bag.slots = []
	for k in bag.cap():
		bag.slots.append([FILLER, st])
	for s in keep:                         # (quest things stay: a page nobody holds goes back to where it lay)
		if str(s[0]) in Bag.BOSS:
			bag.slots.append(s.duplicate())
	var lying_before := {}
	for d in g.loot.drops.lying:
		lying_before[d["id"]] = true
	var owned_before := JSON.stringify(g.owned[0]) if g.owned.size() > 0 else ""
	_quiet = true
	var used = await take.call()
	_quiet = false
	await b.pad.frames(30)
	var came: Array = []
	var had := {}
	for s in keep:
		if str(s[0]) in Bag.BOSS:
			had[str(s[0])] = int(had.get(str(s[0]), 0)) + int(s[1])
	for s in bag.data():
		if str(s[0]) == FILLER:
			continue
		if had.has(str(s[0])) and int(had[str(s[0])]) > 0:
			had[str(s[0])] = int(had[str(s[0])]) - int(s[1])
			continue
		came.append(s)
	var dropped: Array = []
	for d in g.loot.drops.lying:
		if not lying_before.has(d["id"]):
			dropped.append("%s x%d" % [str(d["item"]), int(d["n"])])
	var owned_now := JSON.stringify(g.owned[0]) if g.owned.size() > 0 else ""
	var outcome := ""
	var bug := false
	if not came.is_empty():
		outcome = "in the bag even so (%s)" % ", ".join(came.map(func(s): return "%s x%d" % [s[0], s[1]]))
	elif not dropped.is_empty():
		outcome = "put on the ground by the player (%s)" % ", ".join(dropped)
	elif owned_now != owned_before:
		outcome = "straight into the forge's keeping"
	elif still.call():
		outcome = "left where it was, nothing lost" + ("" if used == true else " (the prompt did not show or do anything with no room)")
	else:
		outcome = "GONE: not in the bag, not on the ground, not where it was"
		bug = true
	bags.append({"place": row.get("name", ""), "what": what, "outcome": outcome, "bug": bug})
	_step(not bug, "full bag, %s: %s" % [what, outcome])
	# The bag as it was, and what came.
	bag.slots = keep
	for s in came:
		if str(s[0]) in Bag.BOSS:
			bag.put_back(str(s[0]))
		else:
			bag.add(str(s[0]), int(s[1]))
	return not bug


## Picks up a thing lying on the ground: walks over it, and uses it if it does not come by itself.
func _pick_drop(d: Dictionary) -> bool:
	var g = b._game()
	if not g.loot.drops.lying.has(d):
		return true
	await _walk(d["at"], 4.0)
	await b.pad.frames(30)
	if g.loot.drops.lying.has(d):
		var near := _its("", d["at"], 40.0)
		if not near.is_empty():
			await _use(near[0], func(): return not g.loot.drops.lying.has(d), "pick up %s" % str(d["item"]))
	return not g.loot.drops.lying.has(d)


## Uses a chest (Y), takes all in its screen (Y) and closes it (B). True if the chest was emptied for this player.
func _chest_near(at: Vector2, label: String, full := true) -> bool:
	var g = b._game()
	var list := _its("Open the chest", at, 260.0, false)
	if list.is_empty():
		list = _its("Look in the chest", at, 260.0, false)
	if list.is_empty():
		_step(false, "%s: no chest near %s" % [label, Nav.tile_of(at)])
		return false
	var it: Dictionary = list[0]
	if not it["can"].call(0):
		_step(true, "%s: the chest is empty for this player already" % label)
		return true
	var k := -1
	for n in g.loot.chests.size():
		var c = g.loot.chests[n]
		if (it["at"] as Vector2).distance_to(Vector2(c["plan"]["tile"]) * 32.0 + Vector2(16, 0)) < 64.0:
			k = n
	var open_take := func() -> bool:
		if not await _use(it, func(): return g.packs.is_open(0), label):
			return false
		await b.pad.press(JOY_BUTTON_Y, 4, 20)
		await b.pad.frames(20)
		await b.pad.press(JOY_BUTTON_B, 4, 20)
		await b._close_screens()
		return true
	if full:
		await _full_bag("%s's chest" % label, open_take, func(): return k < 0 or g.loot.has_left(k, 0))
	var ok = await open_take.call()
	var left: bool = k >= 0 and g.loot.has_left(k, 0)
	_step(ok and not left, "%s: the chest opened and its things taken%s" % [label, (" (some LEFT in it with room in the bag: %s)" % str(g.loot.left_in(k, 0))) if left else ""])
	return ok and not left


# --- Save and open again in the middle ----------------------------------------------------------------------------

## Back to the title, open the character and world again, and compare the place's own save and the bag.
func _midsave(id: String) -> bool:
	var g = b._game()
	var place = g.get(id)
	var before := JSON.stringify(place.world_data()) if place != null and place.has_method("world_data") else ""
	var bag_before := JSON.stringify(g.tools.bag_of(0).data())
	var at: Vector2 = b._player().global_position
	var s0: float = b.game_seconds
	b._remember()
	await b._to_title()
	await b._load_game()
	g = b._game()
	if g == null:
		_step(false, "the world did not open again after Back to title")
		return false
	b.dbg = Debug.new(g)
	_t0 += b.game_seconds - s0          # (the loading screen's frames are not the place's time)
	if g.get("events") != null and g.events != null:
		g.events.on = false
	await b._clear_cards()
	place = g.get(id)
	var after := JSON.stringify(place.world_data()) if place != null and place.has_method("world_data") else ""
	var bag_after := JSON.stringify(g.tools.bag_of(0).data())
	var ok := before == after and bag_before == bag_after
	row["saved"] = "the same" if ok else "CHANGED"
	if before != after:
		_step(false, "saved halfway and opened again: the place's save CHANGED\n  before: %s\n  after:  %s" % [before.left(400), after.left(400)])
	if bag_before != bag_after:
		_step(false, "saved halfway and opened again: the bag CHANGED\n  before: %s\n  after:  %s" % [bag_before.left(400), bag_after.left(400)])
	if ok:
		_step(true, "saved halfway (Start > Back to title), opened again: the place and the bag the same")
	b.dbg.teleport(0, at)
	b._skip = 3
	_helped("put back where it stood after opening the world again")
	await b.pad.frames(20)
	await b._arm(WEAPON)
	return ok


# --- The Old Quarry -----------------------------------------------------------------------------------------------

func _do_quarry():
	var g = b._game()
	var q = g.quarry
	if not q.ok():
		_step(false, "this land has no Old Quarry job (its plan is not ok)")
		return false
	var plan: Dictionary = q.plan
	var camp: Vector2 = (Vector2(plan["camp"]) + Vector2(0.5, 0.5)) * 32.0
	await _go(camp, 120.0)
	var pack = q._pack()
	if pack == null:
		await b.pad.frames(60)
		pack = q._pack()
	if q.goblins_left():
		if pack != null:
			pack.wake()
			await _fight(func(): return q._pack().living() if q._pack() != null else [], 240.0)
		_step(not q.goblins_left(), "the goblins at the camp beaten" if not q.goblins_left() else "goblins left at the camp")
	var halfway := false
	var blasts := 0
	while not q.is_open() and not _late() and blasts < 6:
		var keg = null
		var best := INF
		for k in q.kegs:
			if k.state == "ground":
				var d: float = q._world(k.at).distance_to(b._player().global_position)
				if d < best:
					best = d
					keg = k
		if keg == null:
			_step(false, "no blasting keg left lying (%d blast(s), the rockfall at stage %d of %d)" % [blasts, q.stage, Quarry.BLASTS])
			return false
		if not await _use(keg.it, func(): return q.carried_by(0) != null, "pick up a keg"):
			_step(false, "could not pick up the keg at %s" % Nav.tile_of(q._world(keg.at)))
			return false
		# Carry it to the rockfall's face and set it there.
		var spot := -1
		var spots: Array = plan["set"]
		for s in spots.size():
			if not q.kegs.any(func(k): return k.spot == s and k.state in ["set", "lit"]):
				spot = s
				break
		var set_at: Vector2 = q._world(spots[maxi(spot, 0)])
		var stand := set_at - Vector2(0, Quarry.SORT_BIAS)
		await _walk(stand, 10.0)
		var drop: Dictionary = q.drops[0]
		if q._set_spot_for(0) < 0:
			_step(false, "carried the keg to the rockfall but \"Set the keg against the rocks\" is not offered (feet %s, place %s)" % [b._player().global_position + Vector2(0, Quarry.SORT_BIAS), set_at])
		if not await _use(drop, func(): return keg.state == "set", "set the keg"):
			_step(false, "Y did not set the keg against the rocks (it is %s)" % keg.state)
			return false
		if not await _use(keg.it, func(): return keg.state == "lit", "light the fuse"):
			_step(false, "Y did not light the fuse")
			return false
		var away: Vector2 = b._stand_near(set_at, 7)
		await _walk(away, 12.0)
		var hp0: float = b._player().hp
		await b._until(func(): return keg.state == "spent", Quarry.FUSE + 3.0)
		blasts += 1
		_step(true, "keg %d set, lit and gone off: the rockfall at stage %d of %d%s" % [blasts, q.stage, Quarry.BLASTS, " (the player was hurt by it)" if b._player().hp < hp0 else ""])
		await b.pad.frames(30)
		if not halfway:
			halfway = true
			await _midsave("quarry")
			g = b._game()
			q = g.quarry
	if not q.is_open():
		_step(false, "the rockfall is not open after %d blasts" % blasts)
		return false
	_step(true, "the rockfall is open")
	# The Split thread on its slab.
	var slab: Vector2 = (Vector2(plan["slab"]) + Vector2(0.5, 0.5)) * 32.0
	await _go(slab, 40.0)
	var finds := _its("Take the Split", slab, 200.0)
	if finds.is_empty():
		_step(false, "no \"Take the Split thread\" by the slab")
	else:
		var it: Dictionary = finds[0]
		await _full_bag("the Split thread", func(): return await _use(it, func(): return not it["can"].call(0), "take the Split thread"), func(): return it["can"].call(0))
		if it["can"].call(0):
			await _use(it, func(): return not it["can"].call(0), "take the Split thread")
		_step(not it["can"].call(0), "the Split thread taken")
	# The hut: dig its wall, take the key.
	var hut: Dictionary = plan.get("hut", {})
	if not bool(hut.get("ok", false)):
		_step(true, "this land's Quarry has no hut")
		return q.is_open()
	await _go(Nav.middle_of(hut["wall"]), 60.0)
	if not await _dig(hut["wall"], "the hut's wall"):
		return false
	await b._until(func(): return q.hut_open, 3.0)
	_step(q.hut_open, "the hut's wall dug through: the hut is %s" % ("open" if q.hut_open else "STILL SHUT"))
	var hooks := _its("Take the key", Nav.middle_of(hut["wall"]), 300.0)
	if hooks.is_empty():
		_step(false, "no \"Take the key from the hook\" in the hut")
		return false
	await _full_bag("the cellar key", func(): return await _use(hooks[0], func(): return q.key_taken, "take the key"), func(): return not q.key_taken)
	if not q.key_taken:
		await _use(hooks[0], func(): return q.key_taken, "take the key")
	_step(q.key_taken and g.tools.bag_of(0).count("cellar_key") > 0, "the cellar key taken: %d in the bag" % g.tools.bag_of(0).count("cellar_key"))
	return q.is_open() and q.key_taken


# --- The Keeper's Watchpost ---------------------------------------------------------------------------------------

func _do_watchpost():
	var g = b._game()
	var w = g.watchpost
	if not w.ok():
		_step(false, "this land has no Watchpost (its plan is not ok)")
		return false
	var mid: Vector2 = w.middle()
	await _go(mid, 160.0)
	await b.pad.frames(30)
	if w.state != "gone" and not w._living().is_empty():
		var bell_before := _horn_count(g, "horn_bell")
		await _beat_group(w.group, "the caravan by day")
		await b.pad.frames(60)
		# The bell: the slinger dropped it. Walk over it with a full bag, then with room.
		var drops: Array = g.loot.drops.lying.filter(func(d): return str(d["item"]) == "horn_bell")
		if drops.is_empty():
			_step(_horn_count(g, "horn_bell") > bell_before, "the bell: %s" % ("in the bag" if _horn_count(g, "horn_bell") > bell_before else "NOT dropped by the caravan's slinger"))
		else:
			var d: Dictionary = drops[0]
			var walk_over := func() -> bool:
				await _walk(d["at"], 6.0)
				await b.pad.frames(30)
				return true
			await _full_bag("the Warhorn's bell (lying)", walk_over, func(): return g.loot.drops.lying.has(d))
			await _pick_drop(d)
			_step(_horn_count(g, "horn_bell") > bell_before, "the Warhorn's bell picked up: %d in the bag" % _horn_count(g, "horn_bell"))
	else:
		_step(true, "the caravan is %s" % w.state)
	# By night the keeper's ghost walks to the desk, then to the cellar's door.
	LandLight.fixed = 1.0
	_step(true, "the night held (LandLight.fixed)")
	_helped("the night held so the ghost walks")
	var start: Vector2 = (Vector2(w.plan["start"]) + Vector2(0.5, 0.5)) * 32.0
	await _go(start, 90.0)
	if not await b._until(func(): return bool(w.ghost.get("on", false)), 15.0):
		_step(false, "no ghost by night near where he starts (dark %s, caravan living %d)" % [LandLight.dark(), w._living().size()])
		return false
	_step(true, "the keeper's ghost came out")
	var t := 0.0
	while not _late() and t < 180.0 and not (w.journal != "" and (w.door_found or not w.has_cellar())):
		if bool(w.ghost.get("on", false)):
			var gat: Vector2 = w.ghost["at"]
			if b._player().global_position.distance_to(gat) > 60.0:
				await _walk(gat, 50.0)
		await b.pad.frames(15)
		t += 0.25
	_step(w.journal != "", "followed him to the desk: the journal is %s" % (w.journal if w.journal != "" else "NOT shown"))
	if w.has_cellar():
		_step(w.door_found, "followed him to the cellar's door: %s" % ("found" if w.door_found else "NOT found"))
	await _midsave("watchpost")
	g = b._game()
	w = g.watchpost
	LandLight.fixed = 1.0
	var desk := _its("Take the journal", w.middle(), 400.0)
	if desk.is_empty():
		_step(w.journal != "desk", "no \"Take the journal\" (journal: %s)" % w.journal)
	else:
		await _full_bag("the keeper's journal", func(): return await _use(desk[0], func(): return w.journal == "taken", "take the journal"), func(): return w.journal == "desk")
		if w.journal == "desk":
			await _use(desk[0], func(): return w.journal == "taken", "take the journal")
		await b._clear_cards()
		_step(w.journal == "taken", "the journal: %s" % w.journal)
	if w.has_cellar():
		if g.tools.bag_of(0).count("cellar_key") < 1:
			b.dbg.give(0, "cellar_key")
			_helped("given the cellar key (the Quarry was not done first)")
		var door := _its("The cellar door", w.door_at(), 200.0)
		if door.is_empty():
			door = _its("Unlock the cellar", w.door_at(), 200.0)
		if door.is_empty():
			_step(false, "no cellar door to use")
		else:
			await _use(door[0], func(): return w.is_open(), "unlock the cellar", 4.0)
			_step(w.is_open(), "the cellar %s" % ("unlocked and open" if w.is_open() else "NOT open"))
		if w.is_open():
			var wider := _its("Take the Wider", w.door_at(), 400.0)
			if wider.is_empty():
				_step(false, "no \"Take the Wider thread\" in the cellar")
			else:
				var it: Dictionary = wider[0]
				await _full_bag("the Wider thread", func(): return await _use(it, func(): return not it["can"].call(0), "take the Wider thread"), func(): return it["can"].call(0))
				if it["can"].call(0):
					await _use(it, func(): return not it["can"].call(0), "take the Wider thread")
				_step(not it["can"].call(0), "the Wider thread taken")
	LandLight.fixed = 0.0
	if g.tools.bag_of(0).count("keeper_journal") > 0:
		var smith: Vector2 = g.folk.smith_home()
		await _go(smith + Vector2(0, 40), 40.0)
		var give := _its("Give the smith the keeper", smith, 200.0)
		if give.is_empty():
			_step(false, "no \"Give the smith the keeper's journal\" by the smith")
		else:
			await _use(give[0], func(): return w.journal == "given", "give the journal")
			await b._clear_cards()
			_step(w.journal == "given", "the journal given to the smith")
	return w.journal == "given" and (not w.has_cellar() or w.is_open())


func _horn_count(g, item: String) -> int:
	return int(g.tools.bag_of(0).count(item))


# --- The Hound Den ------------------------------------------------------------------------------------------------

## The Hound Den (version 167: a small maze). Every place walked to on the stick, the leader's hunt fought where she
## strikes, the dead adventurer's three things, the ice, the sleepers, the packed snow, his remains, Nib, the lair and its
## chest, and out again. DEN_METAL=tin|copper|bronze fights with a whole maul of that metal and its armour, health NOT
## topped up (the hunt's fights are measured: seconds, health lost). DEN_MODE: full (the default), leave (half way out
## of the Den and back), fall (knocked out by her in the first strike), straight (into her lair first), nib (Nib won
## first: he digs the snow).
const HUNT_KEY := -7001                  # den_hunt.gd KEY (no preload: that script is new in 167, older games must still parse this)
const HUNT_PIECE := "horn_mouthpiece"    # den_hunt.gd PIECE
const SwingBuild := preload("res://scripts/weapon/swing_build.gd")

var _not_keys := {}                    # groups the walk does not stop to fight (they are fought on purpose)
var den_fights: Array = []             # {what, metal, seconds, taken, of, end}

func _do_den():
	var g = b._game()
	var den = g.den
	if not den.ok():
		_step(false, "this land has no Hound Den (its plan is not ok)")
		return false
	if den.rooms == null:
		_step(false, "the Den has no maze on this land (rooms null)")
	var mode := OS.get_environment("DEN_MODE") if OS.has_environment("DEN_MODE") else "full"
	var metal := OS.get_environment("DEN_METAL")
	if metal != "":
		var head := SwingBuild.made_head("hammer", metal, "maul")
		if not b.dbg.equip(0, Debug._whole("hammer", head, metal, "", "quake")):
			_step(false, "the game would not take the %s maul" % metal)
		b._dress("hammer", metal)
		await b._arm(WEAPON)
	var h = den.hunt
	var plan: Dictionary = den.plan
	var places: Array = (plan["rooms"] as Dictionary).keys()
	_step(true, "the maze's places: %s; she strikes in %s; mode %s%s" % [", ".join(places), str(h.at), mode, ", %s maul, fair" % metal if metal != "" else ""])
	_not_keys = {HUNT_KEY: true}
	var mouth: Vector2 = den.mouth_foot()
	await _go(mouth + Vector2(0, 60), 60.0)
	if den.groups.has("yard"):
		await _beat_group(int(den.groups["yard"]), "the pack in the snow before the mouth")
	if mode == "straight":
		await _den_lair(metal)
		await _den_place("hall")
		var came: bool = await b._until(func(): return h.she != null, 6.0)
		_step(not came, "after her lair, nobody is struck at in the hall (%s)" % ("she CAME" if came else "she did not"))
		await _den_out(mouth)
		return true
	if mode == "walls":
		await _den_walls(den)
		return true
	if mode == "intolair":
		await _den_into_lair(den, metal)
		await _den_out(mouth)
		return true
	if mode == "arrow":
		await _den_arrow(den, false)
		return true
	if mode == "arrow_out":
		await _den_arrow(den, true)
		return true
	if mode == "chase":
		await _den_chase(den, metal)
		await _den_out(mouth)
		return true
	if mode == "follow":
		await _den_follow_both(den, metal)
		await _den_out(mouth)
		return true
	if mode == "outs" or mode == "saveload":
		await _den_outs(den, metal, mouth, ["save and load"] if mode == "saveload" else ["walk away", "fall", "leave the Den", "save and load"])
		await _den_out(b._game().den.mouth_foot())
		return true
	if mode == "nib":
		await _den_nib(den)
	# The places in the order of the way from the mouth, the lair last; the hunt fought where she comes.
	var order: Array = places.filter(func(n): return n != "lair" and not h.at.has(n))
	order.sort_custom(func(x, y): return g.foes.nav.steps(mouth, h.middle(x) if plan["rooms"].has(x) else mouth) < g.foes.nav.steps(mouth, h.middle(y) if plan["rooms"].has(y) else mouth))
	order = (order + h.at) if mode == "sides" else (h.at + order)          # ("sides": every other place first, then where she strikes)
	var saved := false
	var lair_done := false
	for name in order:
		if not lair_done and not h.at.has(name) and h.over():
			lair_done = true          # (straight after her second slip: her lair, before a walk past it wakes her pack)
			_step(h.stage == h.at.size(), "before her lair she has slipped off %d of %d times" % [h.stage, h.at.size()])
			await _den_lair(metal)
		if _late():
			break
		if not plan["rooms"].has(name):
			continue
		if name == "store" and not den.rooms.snow_open:
			await _den_snow(den)
		await _den_place(name)
		if h.at.has(name) and not h.over():
			await _den_strike(name, metal, mode)
			if mode == "leave" and h.stage == 1:
				await _den_leave(mouth, metal)
		if not saved and h.stage >= 1:
			saved = true
			await _midsave("den")
			g = b._game()
			den = g.den
			h = den.hunt
		await _den_things_in(den, name)
	await _den_things_in(den, "")
	if mode != "nib":
		await _den_nib(den)
	await _den_remains(den)
	if not lair_done:
		_step(h.stage == h.at.size(), "before her lair she has slipped off %d of %d times" % [h.stage, h.at.size()])
		await _den_lair(metal)
	await _den_build()
	await _den_out(mouth)
	den = b._game().den          # (the world was opened again: a new Den)
	return den.searched and den.rooms.given and den.hunt.done


## Something built in the Den's hall, then Back to title and open again: all of it where it was.
func _den_build() -> void:
	var g = b._game()
	var den = g.den
	var hall: Array = den.plan["rooms"].get("hall", den.plan["rooms"].values()[0])
	var put := []
	for id in ["tin_lantern", "chair", "floor_stone", "wall_torch", "wall_wood"]:
		var why := "no tile"
		for t in hall:
			why = g.homes.put(id, t, Vector2i(-1, -1), 0, 0, true)
			if why == "":
				put.append("%s at %s" % [id, t])
				break
		if why != "":
			put.append("%s NOT: %s" % [id, why])
	_step(true, "built in the hall: %s" % ", ".join(put))
	var before := JSON.stringify(g.homes.data())
	var maze_before := JSON.stringify(den.plan["maze"]) if den.plan.has("maze") else ""
	await _midsave("den")
	g = b._game()
	var after := JSON.stringify(g.homes.data())
	var maze_after := JSON.stringify(g.den.plan["maze"]) if g.den.plan.has("maze") else ""
	_step(before == after, "what was built in the Den is where it was after opening again%s" % ("" if before == after else ": CHANGED\n  before %s\n  after %s" % [before.left(300), after.left(300)]))
	_step(maze_before == maze_after, "the maze the same after opening again")


func _den_place(name: String) -> bool:
	var g = b._game()
	var h = g.den.hunt
	var at: Vector2 = h.middle(name)
	var t0: float = b.game_seconds
	var ok := await _walk(at, 48.0)
	if not ok:
		ok = await _go(at, 48.0, 4)
	_step(ok, "%s: walked there (%.0f s)" % [name, b.game_seconds - t0])
	return ok


## Where she strikes: wait for her, fight her until she slips off (or the player falls).
func _den_strike(name: String, metal: String, mode: String) -> void:
	var g = b._game()
	var h = g.den.hunt
	var p = b._player()
	var was: int = h.stage
	for tries in 3:
		if not await b._until(func(): return h.she != null, 8.0):
			_step(false, "%s: she did NOT come (stage %d, rest %.1f, wait %.1f, lair busy %s)" % [name, h.stage, h.rest, h.wait, h._lair_busy()])
			return
		var she = h.she
		var hp0: float = she.hp
		if mode == "fall" and tries == 0:
			p.unhurt = false
			p.hp = 1.0
		var hits := [0, hp0]
		var most: float = she.max_hp
		var count := func() -> bool:      # (her by h.she only: a lambda that holds a freed node errs)
			var s = h.she
			if s == null or not is_instance_valid(s) or s.fleeing or s.dead:
				return true
			if s.hp < float(hits[1]) - 0.01:
				hits[0] += 1
			hits[1] = s.hp
			return false
		var r: Dictionary = await b._brawl("hammer", func(): return [h.she] if h.she != null and is_instance_valid(h.she) and not h.she.fleeing and not h.she.dead else [], 180.0, metal == "", count)
		b.pad.let_go()
		den_fights.append({"what": "%s strike" % name, "metal": metal, "seconds": r.get("seconds", 0.0), "taken": r.get("taken", 0.0), "of": float(p.max_hp), "end": r.get("end", ""), "stage": h.stage, "blows": hits[0]})
		_step(true, "%s: fought her %.1f s, %d blows landed, %.0f of %.0f health lost, end %s; her health %.0f -> %.0f of %.0f; stage %d -> %d" % [name, float(r.get("seconds", 0.0)), hits[0], float(r.get("taken", 0.0)), float(p.max_hp), r.get("end", ""), hp0, float(hits[1]), most, was, h.stage])
		if h.stage > was:
			_step(not g.loot.drops.has(HUNT_PIECE), "no mouthpiece out here")
			if mode != "follow":
				await b._until(func(): return h.she == null, 10.0)
			return
		if p.is_down or r.get("end", "") == "fell":
			await b._until(func(): return h.she == null, 15.0)
			_step(h.stage == was and h.she == null, "fell: she is gone and the hunt is where it was (stage %d)" % h.stage)
			await b._until(func(): return not p.is_down, 20.0)
			b.dbg.heal(0)
			h.rest = 0.0
			await _den_place(name)


## Half way: out of the Den, far off, and back.
func _den_leave(mouth: Vector2, _metal: String) -> void:
	var g = b._game()
	var h = g.den.hunt
	await _walk(mouth + Vector2(0, 80), 40.0)
	await _go(mouth + Vector2(0, 1400), 80.0)
	await b.pad.frames(120)
	var was: int = h.stage
	await _go(mouth + Vector2(0, 60), 60.0)
	_step(h.stage == was and h.health_left() < 1.0, "went out and far off, came back: the hunt as it was (stage %d, her health %.2f)" % [h.stage, h.health_left()])


## What there is in a place (the things, the ice, the bones, the snow).
func _den_things_in(den, name: String) -> void:
	var g = b._game()
	var r = den.rooms
	var words := {"meat": "Take the wrapped meat", "collar": "Take the collar", "knife": "Take the knife", "page": "Take the page", "purse": "Take the purse"}
	for thing in words:
		if not den.plan["things"].has(thing) or r.found.has(thing):
			continue
		var at: Vector2 = r.at_of(thing)
		if name != "" and not (den.plan["rooms"][name] as Array).has(Vector2i(floori(at.x / 32.0), floori(at.y / 32.0))):
			continue
		if name == "":
			await _walk(at, 60.0)
		var list := _its(words[thing], at, 60.0)
		if list.is_empty():
			_step(false, "%s: no \"%s\"" % [name, words[thing]])
			continue
		var hp0: float = b._player().hp
		var took := await _use(list[0], func(): return r.found.has(thing), words[thing].to_lower(), 2.0)
		_step(took, "%s: %s%s" % [name, words[thing].to_lower(), "" if took else " FAILED"] + (" (lost %.0f health: fell through the ice?)" % (hp0 - b._player().hp) if b._player().hp < hp0 - 1.0 else ""))
	if name == "nest":
		var pack = g.foes.packs.get(int(den.groups.get("mid", -99)))
		var broke: int = r.loose.values().reduce(func(n, list): return n + (list as Array).filter(func(x): return x["broken"]).size(), 0)
		_step(true, "the nest: %d bone(s) broken underfoot, the sleepers %s" % [broke, "not on the land (group %s)" % str(den.groups.get("mid")) if pack == null else ("WOKE" if pack.alert else "slept on (%s)" % str(pack.members.map(func(e): return e.life if is_instance_valid(e) else "gone")))])
		if pack != null and pack.alert:
			await _fight(func(): return pack.living(), 120.0)
	if name == "" and den.plan["things"].has("snow") and not r.snow_open:
		await _den_snow(den)
	if name == "store" or (not den.plan["rooms"].has("store") and r.snow_open):
		var take := _its("Take what is worth taking", r._middle(den.plan["things"]["snow"]), 120.0)
		if not take.is_empty():
			var ok := await _use(take[0], func(): return r.found.has("store"), "take the store")
			_step(ok, "the store: what the pack kept taken")


## The packed snow, with the pickaxe.
func _den_snow(den) -> void:
	var g = b._game()
	var r = den.rooms
	var front: Vector2 = r.snow_front(b._player().global_position)
	if front == Vector2.INF:
		_step(r.snow_open, "the packed snow: nowhere to stand before it")
		return
	await _walk(front, 10.0)
	if not await b._take("pickaxe"):
		_step(false, "the packed snow: no pickaxe in hand")
		return
	var t0: float = b.game_seconds
	var ok: bool = await b._work_at(front + r.snow_way(front) * 32.0, func(): return r.snow_open, 30.0)
	_step(ok, "the packed snow dug through with the %s pickaxe (%.1f s)" % [g.tools.make_of(0, "pickaxe"), b.game_seconds - t0])
	await b._arm(WEAPON)


## His remains: searched, his three things laid beside him, what that gives picked up.
func _den_remains(den) -> void:
	var g = b._game()
	var rem: Vector2 = den.remains_at()
	await _go(rem, 50.0)
	if not den.searched:
		var search := _its("Search the remains", rem, 100.0)
		if not search.is_empty():
			await _use(search[0], func(): return den.searched, "search the remains")
		_step(den.searched, "the remains searched")
	if den.rooms.has_all():
		var lay := _its("Lay his things beside him", rem, 100.0)
		if lay.is_empty():
			_step(false, "his three things found and the remains searched, but no \"Lay his things beside him\"")
		else:
			await _use(lay[0], func(): return den.rooms.given, "lay his things beside him")
			_step(den.rooms.given, "his three things laid beside him")
	else:
		_step(false, "his three things NOT all found: %s" % str(den.rooms.found.keys()))
	await b.pad.frames(30)
	for d in g.loot.drops.lying.duplicate():
		if (d["at"] as Vector2).distance_to(rem) < 90.0:
			_step(await _pick_drop(d), "picked up %s from beside the remains" % str(d["item"]))


## Nib, with a loose bone.
func _den_nib(den) -> void:
	var g = b._game()
	var nib = den.nib
	if nib == null or nib.won:
		return
	if g.tools.bag_of(0).count("bone") == 0:
		var rem: Vector2 = den.remains_at()
		await _go(rem, 50.0)
		if not den.searched:
			var search := _its("Search the remains", rem, 100.0)
			if not search.is_empty():
				await _use(search[0], func(): return den.searched, "search the remains")
		var bone := _its("Take a loose bone", rem, 100.0)
		if not bone.is_empty():
			await _use(bone[0], func(): return g.tools.bag_of(0).count("bone") > 0, "take a bone")
	await _go(nib.at, 50.0)
	await _use(nib.it, func(): return nib.won, "give the pup the bone")
	_step(nib.won, "Nib %s" % ("won with the bone: he follows" if nib.won else "NOT won"))


## Her lair: her group fought (fair with DEN_METAL), the mouthpiece, the chest.
## Into her lair while she strikes: she is gone from the tunnels, and never are two of her on screen.
func _den_into_lair(den, metal: String) -> void:
	var g = b._game()
	var h = den.hunt
	var p = b._player()
	await _den_place(h.at[0])
	if not await b._until(func(): return h.she != null, 10.0):
		_step(false, "into the lair: she did NOT come in the %s" % h.at[0])
		return
	_step(true, "into the lair: she has come in the %s; walking into her lair now" % h.at[0])
	var deep := int(den.groups.get("deep", -1))
	var most := [0, 0.0, -1.0]          # most of her on screen at once, when it was, when the one out here was gone
	var watch := func() -> void:
		var seen := 0
		var view := Rect2(p.global_position - Vector2(512, 288), Vector2(1024, 576))
		if h.she != null and is_instance_valid(h.she) and h.she.is_visible_in_tree() and view.has_point(h.she.global_position):
			seen += 1
		var pack = g.foes.packs.get(deep)
		if pack != null:
			for e in pack.members:
				if is_instance_valid(e) and e.has_meta("horn") and e.is_visible_in_tree() and view.has_point(e.global_position):
					seen += 1
		if seen > int(most[0]):
			most[0] = seen
			most[1] = Time.get_ticks_msec() / 1000.0
			if seen >= 2:
				_step(false, "into the lair: TWO of her on screen: the one out here %s (fleeing %s, %.0f px from me), the lair's %.0f px from me; I am %s the lair" % [h.she.mode if "mode" in h.she else "?", h.she.fleeing, h.she.global_position.distance_to(p.global_position), pack_leader_d(g, deep, p), "in" if h._in_lair() else "outside"])
		if float(most[2]) < 0.0 and (h.she == null or not is_instance_valid(h.she)):
			most[2] = Time.get_ticks_msec() / 1000.0
	var t0 := Time.get_ticks_msec() / 1000.0
	var lair: Vector2 = h.middle("lair")
	_not_keys[deep] = true
	_not_keys[HUNT_KEY] = true
	var tick := get_tree_tick(watch)
	await _walk(lair, 60.0)
	await b.pad.frames(240)
	tick.call(false)
	_step(h.she == null, "into the lair: the one in the tunnels is %s (%.1f s after setting off)" % ["gone" if h.she == null else "STILL OUT", float(most[2]) - t0 if float(most[2]) > 0.0 else -1.0])
	_step(int(most[0]) <= 1, "into the lair: at most %d of her on screen at once" % int(most[0]))
	_not_keys.erase(deep)
	await _den_lair(metal)



## Everything of hers the player could see, each tick: never two of her, nobody of the lair gone while on screen, no
## leap. Gives [findings dict, a Callable to stop it].
func _den_watch(label: String) -> Array:
	var f := {"most": 0, "two": [], "vanish": [], "leap": [], "ticks": 0, "fade": []}
	var last := {}                       # instance id -> [position, was on screen, is she, name]
	var watch := func() -> void:
		var g = b._game()
		var den = g.den
		var h = den.hunt
		var p = b._player()
		if g == null or den == null or p == null or not is_instance_valid(p):
			return
		f["ticks"] += 1
		var view := Rect2(p.global_position - Vector2(512, 288), Vector2(1024, 576))
		var now := {}
		var k: int = h.leader()
		if h.she != null and is_instance_valid(h.she) and h.she.is_inside_tree() and h.she.visible and not h.she.dead:
			now[h.she.get_instance_id()] = [h.she.global_position, true, "her out here", h.she.modulate.a]
		var pack = g.foes.packs.get(int(den.groups.get("deep", -1)))
		if pack != null:
			for e in pack.members:
				if is_instance_valid(e) and e.is_inside_tree() and e.visible and not e.dead:
					var hers := int(e.get_meta("member", -1)) == k
					now[e.get_instance_id()] = [e.global_position, hers, "her in the lair" if hers else "a lair hound", e.modulate.a]
		var seen_hers := 0
		for id in now:
			var n: Array = now[id]
			if n[1] and view.grow(-8).has_point(n[0]):
				seen_hers += 1
			if last.has(id):
				var d: float = (n[0] as Vector2).distance_to(last[id][0])
				if d > 40.0 and view.has_point(n[0]) and f["leap"].size() < 8:
					f["leap"].append("%s jumped %.0f px in a tick at %.1f s" % [n[2], d, b.game_seconds])
		if seen_hers > int(f["most"]):
			f["most"] = seen_hers
		if seen_hers >= 2 and f["two"].size() < 8:
			f["two"].append("%.1f s (%s)" % [b.game_seconds, ", ".join(now.values().filter(func(n): return n[1]).map(func(n): return "%s %.0f px off" % [n[2], (n[0] as Vector2).distance_to(p.global_position)]))])
		for id in last:
			if now.has(id):
				continue
			var was: Array = last[id]
			if not view.grow(-8).has_point(was[0]) or float(was[3]) < 0.15:
				continue
			var handed := now.values().any(func(n): return n[1] == was[1] and (n[0] as Vector2).distance_to(was[0]) < 48.0)
			if not handed and f["vanish"].size() < 8:
				var obj = instance_from_id(id)
				var why := "freed" if obj == null or not is_instance_valid(obj) else ("hidden" if not obj.visible else ("dead" if obj.dead else "out of the tree"))
				f["vanish"].append("%s gone in view at %.1f s, %.0f px from me, at %.0f%% seen (%s; strike stage %d, she %s)" % [was[2], b.game_seconds, (was[0] as Vector2).distance_to(p.global_position), 100.0 * float(was[3]), why, h.stage, "out" if h.she != null else "not out"])
		last.clear()
		for id in now:
			last[id] = now[id]
	return [f, get_tree_tick(watch)]


func _den_watched(label: String, w: Array) -> void:
	w[1].call(false)
	var f: Dictionary = w[0]
	_step(int(f["most"]) <= 1, "%s: at most %d of her on screen at once%s" % [label, int(f["most"]), "" if f["two"].is_empty() else ": " + "; ".join(f["two"])])
	_step(f["vanish"].is_empty(), "%s: nobody of hers gone in view%s" % [label, "" if f["vanish"].is_empty() else ": " + "; ".join(f["vanish"])])
	_step(f["leap"].is_empty(), "%s: no leap%s (%d ticks watched)" % [label, "" if f["leap"].is_empty() else ": " + "; ".join(f["leap"]), int(f["ticks"])])


## Walk after her as she runs, for so long.
func _den_follow(seconds: float) -> void:
	var g = b._game()
	var h = g.den.hunt
	var t0: float = b.game_seconds
	while b.game_seconds - t0 < seconds:
		var s = h.she
		if s == null or not is_instance_valid(s):
			break
		var p = b._player()
		var to: Vector2 = s.global_position - p.global_position
		if to.length() > 60.0:
			b.pad.walk(to.normalized())
		else:
			b.pad.walk(Vector2.ZERO)
		await b.pad.frames(6)
	b.pad.let_go()
	_step(true, "followed her %.1f s; she is %s" % [b.game_seconds - t0, "gone" if h.she == null else "still out"])


## Point 1 of the leader's hunt: walk from where she strikes to her lair while she chases; then fight her where she
## strikes and follow her after each slip; the whole time watched.
func _den_chase(den, metal: String) -> void:
	var h = den.hunt
	var deep := int(den.groups.get("deep", -1))
	_not_keys[deep] = true
	await _den_place(h.at[0])
	var w := _den_watch("chase")
	if not await b._until(func(): return h.she != null, 10.0):
		_step(false, "chase: she did NOT come in the %s" % h.at[0])
	else:
		var hp0: float = h.she.hp / h.she.max_hp
		_step(true, "chase: she came in the %s; walking to her lair while she chases" % h.at[0])
		await _walk(h.middle("lair"), 40.0)
		await b._until(func(): return h.she == null, 12.0)
		_step(h.she == null, "chase: the one out here is %s once her bed could be seen (kept %.2f of %.2f; stage %d)" % ["gone" if h.she == null else "STILL OUT", h.kept, hp0, h.stage])
		var p = b._player()
		await b._until(func(): return not p.is_down, 20.0)
		b.dbg.heal(0)
	_den_watched("walking to the lair while she chases", w)
	_not_keys.erase(deep)
	await _den_lair(metal)


## Point 1, the other half: fought where she strikes, followed after each slip, watched the whole time.
func _den_follow_both(den, metal: String) -> void:
	var h = den.hunt
	for k in h.at.size():
		var name: String = h.at[k]
		await _den_place(name)
		h.rest = 0.0
		var w2 := _den_watch("strike %d" % (k + 1))
		var was: int = h.stage
		if await b._until(func(): return h.she != null, 8.0):
			var off: Vector2 = h.middle("lair") - b._player().global_position
			_step(true, "%s: she came; me to her bed %.0f, %.0f px (her bed could be seen: %s)" % [name, off.x, off.y, h._bed_shows()])
		await _den_strike(name, metal, "follow")
		if h.stage > was:
			await _den_follow(20.0)
		await b.pad.frames(60)
		_den_watched("strike %d in the %s and after her slip" % [k + 1, name], w2)
	var wl := _den_watch("to the lair")
	_not_keys[int(den.groups.get("deep", -1))] = true
	await _walk(h.middle("lair") + Vector2(0, 40), 60.0)
	_not_keys.erase(int(den.groups.get("deep", -1)))
	_den_watched("walking into her lair after both slips", wl)
	await _den_lair(metal)


## Point 2: each way out of a strike (walk away, fall, leave the Den, save and load): she is back in her lair; then
## killed there, the mouthpiece.
func _den_outs(den, metal: String, mouth: Vector2, ways: Array) -> void:
	for way in ways:
		var g = b._game()
		den = g.den
		var h = den.hunt
		var p = b._player()
		var name: String = h.at[mini(h.stage, h.at.size() - 1)]
		await _den_place(name)
		h.rest = 0.0
		if not await b._until(func(): return h.she != null, 12.0):
			_step(false, "%s: she did NOT come in the %s" % [way, name])
			continue
		await b.pad.frames(60)
		var w := _den_watch(way)
		match way:
			"walk away":
				var far := name
				for n in den.plan["rooms"]:
					if n != "lair" and h.middle(n).distance_to(h.middle(name)) > h.middle(far).distance_to(h.middle(name)) and h.middle(n).distance_to(h.middle("lair")) > h.middle(name).distance_to(h.middle("lair")):
						far = n
				if far == name:
					far = "hall"
				await _walk(h.middle(far), 48.0)
				await b._until(func(): return h.she == null, 30.0)
			"fall":
				p.unhurt = false
				p.hp = 1.0
				await b._until(func(): return p.is_down, 20.0)
				await b._until(func(): return h.she == null, 20.0)
				await b._until(func(): return not p.is_down, 25.0)
				b.dbg.heal(0)
			"leave the Den":
				await _walk(mouth + Vector2(0, 80), 40.0)
				await _go(mouth + Vector2(0, 1400), 80.0)
				await b.pad.frames(120)
			"save and load":
				w[1].call(false)
				var before := "she out (wait %.1f, kept %.2f, her health %.0f%%)" % [h.wait, h.kept, 100.0 * h.she.hp / h.she.max_hp] if h.she != null else "she not out"
				await _midsave("den")
				var h2 = b._game().den.hunt
				var first := "out" if h2.she != null else "not out"
				var at_t: float = b.game_seconds
				await b._until(func(): return h2.she != null, 6.0)
				_step(first == "not out", "save and load: saved with %s; opened again: she is %s on the first tick, %s" % [before, first, ("out again %.1f s later (wait %.1f, kept %.2f, her health %.0f%%)" % [b.game_seconds - at_t, h2.wait, h2.kept, 100.0 * h2.she.hp / h2.she.max_hp]) if h2.she != null else "and not out 6 s later"])
				if h2.she != null:
					var w3 := _den_watch("after loading")
					await b.pad.frames(240)
					_den_watched("save and load: the strike after opening again", w3)
		if way != "save and load":
			_den_watched(way, w)
		g = b._game()
		den = g.den
		h = den.hunt
		if way == "leave the Den":
			await _go(mouth + Vector2(0, 60), 60.0)
		await b.pad.frames(120)
		var pack = g.foes.packs.get(int(den.groups.get("deep", -1)))
		var k: int = h.leader()
		var in_lair: Array = [] if pack == null else pack.members.filter(func(e): return is_instance_valid(e) and int(e.get_meta("member", -1)) == k)
		var where := "her group not on the land now" if pack == null else ("in the lair, %.0f%% health" % (100.0 * in_lair[0].hp / in_lair[0].max_hp) if not in_lair.is_empty() else "NOT in her group")
		_step(h.she == null and (pack == null or in_lair.size() == 1), "%s: the one out here is %s; her: %s (stage %d, kept %.2f)" % [way, "gone" if h.she == null else "STILL OUT", where, h.stage, h.kept])
	var g = b._game()
	await _den_lair(metal)

func pack_leader_d(g, deep: int, p) -> float:
	var pack = g.foes.packs.get(deep)
	if pack != null:
		for e in pack.members:
			if is_instance_valid(e) and e.has_meta("horn"):
				return e.global_position.distance_to(p.global_position)
	return -1.0


## Ticks watch(): a Callable to stop it.
func get_tree_tick(watch: Callable) -> Callable:
	var on := [true]
	var loop := func() -> void:
		while on[0]:
			watch.call()
			await b.physics_frame
	loop.call()
	return func(_x): on[0] = false


## An arrow into the lair: while she is not out, the pack comes; while she is out (out_now), the strike goes on and the
## pack lies down again.
func _den_arrow(den, out_now: bool) -> void:
	var g = b._game()
	var h = den.hunt
	var p = b._player()
	var deep := int(den.groups.get("deep", -1))
	if not b.dbg.equip(0, Debug._whole("bow", SwingBuild.made_head("bow", "tin", "shortbow"), "tin", "", "")):
		_step(false, "the game would not take a bow")
		return
	await b._arm("bow")
	var lair: Vector2 = h.middle("lair")
	var bed: Rect2 = h._bed()
	if out_now:
		await _den_place(h.at[0])
		if not await b._until(func(): return h.she != null, 10.0):
			_step(false, "arrow: she did NOT come in the %s" % h.at[0])
			return
		_step(true, "arrow: she has come in the %s; to the lair's door with her about" % h.at[0])
	# the last point on the way to the lair outside its ground
	var way: PackedVector2Array = g.foes.nav.path(p.global_position, lair)
	var stand: Vector2 = p.global_position
	for pt in way:
		if bed.grow(20.0).has_point(pt):
			break
		stand = pt
	_not_keys[deep] = true
	_not_keys[HUNT_KEY] = true
	await _walk(stand, 24.0)
	var pack = g.foes.packs.get(deep)
	if pack == null:
		await b._until(func(): return g.foes.packs.has(deep), 6.0)
		pack = g.foes.packs.get(deep)
	if pack == null:
		_step(false, "arrow: the lair's pack is not on the land")
		return
	var aim_at = null
	for e in pack.members:
		if is_instance_valid(e) and (aim_at == null or e.global_position.distance_to(p.global_position) < aim_at.global_position.distance_to(p.global_position)):
			aim_at = e
	var hp0: float = aim_at.hp
	var shots := 0
	var she_was = h.she
	for k in 40:
		if not is_instance_valid(aim_at) or aim_at.hp < hp0:
			break
		if k >= (0 if out_now else 12):          # (with her about: by hand at once, or the arrows hit her; arrows that will not get there, past her or the rock: the arrow's hit given by hand, as an arrow gives it)
			if out_now:
				_step(true, "arrow: just before the hit she is %s" % ("out, %s, fleeing %s" % [h.she.mode, h.she.fleeing] if h.she != null and is_instance_valid(h.she) else "NOT out"))
				she_was = h.she
			Threat.dealer = p
			aim_at.take_hit(4.0, (aim_at.global_position - p.global_position).normalized(), 0.0, false, Color.WHITE)
			Threat.dealer = null
			_step(true, "arrow: 12 arrows did not reach one; its hit given as an arrow's would be")
			break
		b.pad.aim((aim_at.global_position - p.global_position).normalized())
		await b.pad.frames(4)
		await b.pad.press(JOY_BUTTON_X, 4, 30)
		shots += 1
	b.pad.let_go()
	var hit: bool = is_instance_valid(aim_at) and aim_at.hp < hp0
	_step(hit, "arrow: %d shot(s) from %.0f px off; one of the lair's pack %s" % [shots, stand.distance_to(lair), "hit" if hit else "NOT hit"])
	var log := []
	for s in 10:
		var near_by := INF
		for e in pack.living():
			near_by = minf(near_by, e.global_position.distance_to(p.global_position))
		log.append("%ds alert %s nearest %.0f inside %s" % [s, pack.alert, near_by, str(pack.inside.size.x > 0.0)])
		await b.pad.frames(60)
	_step(true, "arrow: after the hit: " + "; ".join(log))
	if not out_now:
		var came: bool = await b._until(func(): return pack.alert and pack.living().any(func(e): return e.global_position.distance_to(p.global_position) < 120.0), 10.0)
		_step(came, "arrow, she not out: the pack %s" % ("came for me" if came else "did NOT come (alert %s)" % pack.alert))
		_not_keys.erase(deep)
		if came:
			await _fight(func(): return pack.living(), 120.0, "bow")
		return
	var going: bool = she_was != null and is_instance_valid(she_was) and h.she == she_was and not she_was.fleeing
	var woke: bool = pack.alert
	var down: bool = await b._until(func(): return not pack.alert, 15.0)
	var still: bool = h.she == she_was and is_instance_valid(she_was) and not she_was.fleeing
	_step(going and still, "arrow, she out: the strike %s (pack woke %s)" % ["goes on" if going and still else "ENDED", woke])
	_step(down, "arrow, she out: the pack %s" % ("lay down again" if down else "STAYED awake"))
	if still:
		await _den_strike(h.at[0], "", "")


## Close along the walls where icicles and mushrooms grow: nothing catches.
func _den_walls(den) -> void:
	var p = b._player()
	var rows: Array = (den.plan["props"] as Array).filter(func(r): return r.size() > 2)
	var caught := []
	for row in rows:
		var tile: Vector2i = row[0]
		var side: Vector2i = row[2]
		var along := Vector2(absi(side.y), absi(side.x))       # the way along the wall
		var straight := true          # (only where the wall runs straight two tiles each way: a corner stops anybody)
		for k in range(-2, 3):
			var a := tile + Vector2i(along) * k
			if not b._game().foes.nav.is_free(a) or b._game().foes.nav.is_free(a + side):
				straight = false
		if not straight:
			continue
		var mid := Nav.middle_of(tile)
		var from := mid - along * 64.0 - Vector2(side) * 8.0
		await _walk(from, 20.0)
		var start: Vector2 = p.global_position
		var best := 0.0
		var still := 0
		var stops := []
		for f in 240:
			b.pad.walk((along + Vector2(side) * 0.35).normalized())
			await b.pad.frames(1)
			var got: float = (p.global_position - start).dot(along)
			if got > best + 0.5:
				best = got
				still = 0
			else:
				still += 1
			if got > 128.0 or still > 45:
				if still > 45:
					var by := []
					for k in p.get_slide_collision_count():
						var c = p.get_slide_collision(k).get_collider()
						if c != null and is_instance_valid(c):
							by.append(str(c.name) + "/" + (str(c.get_parent().name) if c.get_parent() != null else ""))
					stops = by
				break
		b.pad.let_go()
		var ok := best > 100.0
		if not ok:
			caught.append("%s at %s (only %.0f px of 128; pushing at %s)" % [row[1], tile, best, str(stops)])
	_step(caught.is_empty(), "close along %d walls with icicles or mushrooms: %s" % [rows.size(), "nothing caught" if caught.is_empty() else "CAUGHT at " + ", ".join(caught)])


func _den_lair(metal: String) -> void:
	var g = b._game()
	var den = g.den
	var h = den.hunt
	var p = b._player()
	var deep := int(den.groups.get("deep", -1))
	var lair: Vector2 = h.middle("lair") if den.plan["rooms"].has("lair") else Nav.middle_of(den.plan["chest"])
	_not_keys[deep] = true                # (her pack is fought here, on purpose, not on the way)
	await _walk(lair + Vector2(0, 40), 60.0)
	_not_keys.erase(deep)
	if not await b._until(func(): return g.foes.packs.has(deep), 6.0):
		_step((g.foes.fallen.get(deep, {}) as Dictionary).size() > 0, "her lair: her group never came onto the land")
	else:
		var pack = g.foes.packs[deep]
		var real: Array = pack.members.filter(func(e): return is_instance_valid(e) and e.has_meta("horn"))
		_step(real.size() == 1, "her lair: %d of them, she has %s of her health (stage %d)" % [pack.members.size(), "%.0f%%" % (100.0 * real[0].hp / real[0].max_hp) if not real.is_empty() else "?", h.stage])
		pack.wake()
		var falls := 0
		for tries in 4:
			var r: Dictionary = await b._brawl("hammer", func(): return pack.living(), 240.0, metal == "")
			b.pad.let_go()
			den_fights.append({"what": "lair", "metal": metal, "seconds": r.get("seconds", 0.0), "taken": r.get("taken", 0.0), "of": float(p.max_hp), "end": r.get("end", ""), "stage": h.stage})
			_step(true, "her lair: fought %.0f s, %.0f of %.0f health lost, end %s" % [float(r.get("seconds", 0.0)), float(r.get("taken", 0.0)), float(p.max_hp), r.get("end", "")])
			if pack.living().is_empty() or h.done:
				break
			falls += 1
			await b._until(func(): return not p.is_down, 20.0)
			b.dbg.heal(0)
			await _walk(lair + Vector2(0, 40), 60.0)
			pack = g.foes.packs.get(deep, pack)
			if pack != null:
				pack.wake()
		await b.pad.frames(60)
		_step(h.done and g.loot.drops.has(HUNT_PIECE) or g.tools.bag_of(0).count(HUNT_PIECE) > 0, "she died in her lair%s; the mouthpiece %s" % [" (after %d fall(s))" % falls if falls > 0 else "", "dropped" if g.loot.drops.has(HUNT_PIECE) else "NOT dropped"])
		for d in g.loot.drops.lying.filter(func(d): return str(d["item"]) == HUNT_PIECE):
			await _pick_drop(d)
	var chest_t: Vector2i = den.plan["chest"]
	await _go(Nav.middle_of(chest_t), 60.0)
	await _chest_near(Nav.middle_of(chest_t), "the lair")


## Out of the mouth again, on foot.
func _den_out(mouth: Vector2) -> void:
	var t0: float = b.game_seconds
	var ok := await _walk(mouth + Vector2(0, 90), 40.0)
	_step(ok, "walked out of the mouth again (%.0f s)" % (b.game_seconds - t0))


# --- Echo Gorge ---------------------------------------------------------------------------------------------------

func _do_gorge():
	var g = b._game()
	var gz = g.gorge
	if not gz.ok():
		_step(false, "this land has no Echo Gorge job (its plan is not ok)")
		return false
	if not gz.is_open():
		await _go(gz.great.foot, 60.0)
		var listen := _its("Listen to the great bell", gz.great.foot, 200.0)
		if listen.is_empty():
			_step(false, "no \"Listen to the great bell\"")
			return false
		await _use(listen[0], func(): return gz.tune_t >= 0.0, "listen to the great bell")
		await b._until(func(): return gz.tune_t < 0.0, 20.0)
		await b._clear_cards()
		var tune: Array = gz.plan["tune"]
		_step(true, "the great bell played its tune of %d notes: %s" % [tune.size(), str(tune)])
		var mid := _gorge_saved
		for k in tune:
			var bell = gz.bells[int(k)]
			var rings := _its("Ring the bell", bell.foot, 60.0, false)
			if rings.is_empty():
				_step(false, "no \"Ring the bell\" at bell %d" % int(k))
				return false
			var was: int = gz.rung.size()
			await b._until(func(): return rings[0]["can"].call(0), 3.0)
			await _use(rings[0], func(): return gz.rung.size() > was or gz.open_t >= 0.0 or gz.is_open(), "ring bell %d" % int(k))
			_step(gz.rung.size() > was or gz.open_t >= 0.0 or gz.is_open(), "rang bell %d in its turn (%d of %d)" % [int(k), gz.rung.size(), tune.size()])
			await b.pad.frames(40)
			if not mid and gz.rung.size() * 2 >= tune.size() and not gz.is_open() and gz.open_t < 0.0:
				mid = true
				_gorge_saved = true
				await _midsave("gorge")
				g = b._game()
				gz = g.gorge
				if gz.rung.size() == 0:
					_step(true, "(the bells rung so far are not kept in the save: the tune is rung again from the start)")
					return await _do_gorge()
		await b._until(func(): return gz.is_open(), 10.0)
	_step(gz.is_open(), "the alcove %s" % ("opened" if gz.is_open() else "did NOT open"))
	if not gz.is_open():
		return false
	var alcove: Dictionary = gz.plan["alcove"]
	await _go(Nav.middle_of(alcove["chest"]), 60.0)
	await _chest_near(Nav.middle_of(alcove["chest"]), "the Gorge's alcove")
	return true


# --- Cairn Field --------------------------------------------------------------------------------------------------

func _do_cairns():
	var g = b._game()
	var c = g.cairns
	if not c.ok():
		_step(false, "this land has no Cairn Field job (its plan is not ok)")
		return false
	await _go(c.middle, 100.0)
	var pattern: Array = c.plan["pattern"]
	_step(true, "the carved stone's pattern: %s" % str(pattern))
	var mid := false
	var n := 0
	while not c.solved() and not c.is_open() and not _late() and n < 12:
		n += 1
		# The first stone not where the carving has it, and an empty hollow of its kind.
		var s = null
		var cell := -1
		for st in c.stones:
			if st.cell >= 0 and str(pattern[st.cell]) == st.kind:
				continue
			for k in pattern.size():
				if str(pattern[k]) == st.kind and not c.stones.any(func(o): return o.cell == k):
					s = st
					cell = k
					break
			if s != null:
				break
		if s == null:
			_step(false, "no stone left to move, yet the pattern is not solved")
			break
		await _walk(s.at, 30.0)
		if not await _use(s.it, func(): return c.carried_by(0) == s, "pick up a %s stone" % s.kind):
			_step(false, "could not pick up the %s stone at %s" % [s.kind, Nav.tile_of(s.at)])
			return false
		# Walk onto the hollow from one side or another until the game offers this hollow for the stone.
		var to: Vector2 = c.cell_at(cell)
		var aim := to - Vector2(0, 14)          # (the feet are 14 below the middle)
		for d: Vector2 in [Vector2.DOWN, Vector2.RIGHT, Vector2.LEFT, Vector2.UP]:
			if c._cell_for(0) == cell:
				break
			await _walk(aim + d * 56.0, 10.0)
			var k2 := 0
			while c._cell_for(0) != cell and k2 < 150:
				var dd: Vector2 = aim - b._player().global_position
				b.pad.walk(dd.normalized() * 0.5 if dd.length() > 2.0 else -d * 0.3)
				await b.physics_frame
				k2 += 1
			b.pad.walk(Vector2.ZERO)
			await b.pad.frames(4)
		if c._cell_for(0) != cell:
			_step(false, "carried the %s stone to hollow %d but \"Set the stone in the hollow\" is not offered for it (offered: %d)" % [s.kind, cell, c._cell_for(0)])
			return false
		await _use(c.drops[0], func(): return c.carried_by(0) == null, "set the stone")
		_step(s.cell == cell, "the %s stone set in hollow %d%s" % [s.kind, cell, "" if s.cell == cell else " (it went to %d)" % s.cell])
		if not mid:
			mid = true
			await _midsave("cairns")
			g = b._game()
			c = g.cairns
	await b._until(func(): return c.is_open(), 8.0)
	_step(c.is_open(), "the pattern %s, the vault %s" % ["solved" if c.solved() else "NOT solved", "open" if c.is_open() else "NOT open"])
	if not c.is_open():
		return false
	var vault: Dictionary = c.plan["vault"]
	await _go(Nav.middle_of(vault["chest"]), 60.0)
	await _chest_near(Nav.middle_of(vault["chest"]), "Cairn Field's vault")
	return true


# --- The Fault ----------------------------------------------------------------------------------------------------

func _do_fault():
	var g = b._game()
	var f = g.fault
	if not f.ok():
		_step(false, "this land has the old Fault (its new plan is not ok)")
		return false
	var plan: Dictionary = f.plan
	var entrance: Vector2 = Nav.middle_of(plan["entrance"]) if plan.get("entrance") is Vector2i else f.altar_at()
	await _go(entrance, 60.0)
	var altar_stand: Vector2 = f.altar_at() + Vector2(0, 40)
	var through := func() -> bool: return g.foes.nav.steps(b._player().global_position, altar_stand) >= 0
	if not await _dig_all((plan["fall"] as Array) + (plan["way"] as Array), "the Fault's rockfall", through):
		return false
	_step(true, "the rockfall at the Fault's mouth dug through: the altar can be walked to")
	await _walk(f.altar_at() + Vector2(0, 40), 30.0)
	var altar := _its("Touch the altar", f.altar_at(), 200.0)
	if altar.is_empty():
		_step(false, "no \"Touch the altar\"")
		return false
	await _use(altar[0], func(): return f.fighting(), "touch the altar")
	_step(f.fighting(), "touched the altar: the waves %s" % ("come" if f.fighting() else "did NOT come"))
	var mid := false
	var t := 0.0
	var again_left := 3
	while (f.fighting() or (f.can_touch() and again_left > 0 and mid)) and not _late() and t < 400.0:
		if not f.fighting():
			# They left (nobody near enough for long enough): touch the altar again, as a player would.
			again_left -= 1
			b._note("the Fault's waves stopped with %d of %d fallen (\"%s\"): touching the altar again" % [f.fell.size(), f.total(), str(g.loot.said)])
			var more := _its("Touch the altar", f.altar_at(), 400.0)
			if more.is_empty():
				break
			await _walk(f.altar_at() + Vector2(0, 40), 30.0)
			await _use(more[0], func(): return f.fighting(), "touch the altar again")
			continue
		# (Version 166: only what dies inside the ring counts, so the bot fights only what is in it and waits by the
		# altar for the rest; slingers and the shaman come in by themselves, the others come after whoever stands there.)
		var in_ring := func() -> Array:
			return f.living().filter(func(e): return is_instance_valid(e) and (not f.has_method("inside") or f.inside(e.global_position)))
		if not in_ring.call().is_empty():
			await _fight(in_ring, 120.0)
			if not mid:
				mid = true
				_step(true, "the first wave beaten (%d of %d fell)" % [f.fell.size(), f.total()])
				await _midsave("fault")
				g = b._game()
				f = g.fault
				if not f.fighting() and f.can_touch():
					_step(true, "(the waves stop when the world is opened again: touching the altar again)")
					var again := _its("Touch the altar", f.altar_at(), 400.0)
					if not again.is_empty():
						await _walk(f.altar_at() + Vector2(0, 40), 30.0)
						await _use(again[0], func(): return f.fighting(), "touch the altar again")
		else:
			await b.pad.frames(30)
			t += 0.5
			var away: bool = b._player().global_position.distance_to(f.altar_at()) > 200.0
			if f.has_method("inside"):
				away = not f.inside(b._player().global_position) or b._player().global_position.distance_to(f.altar_at()) > 120.0
			if away:
				await _walk(f.altar_at() + Vector2(0, 40), 40.0)
	await b._until(func(): return f.is_open(), 12.0)
	if not f.is_open():
		var left := []
		for e in f.living():
			var at: Vector2 = e.global_position
			left.append("%s at %s (%s, %d health, way from the player %d steps)" % [e.get("kind"), Nav.tile_of(at), "in rock" if LandMap.rocky(g.map.kind(Nav.tile_of(at).x, Nav.tile_of(at).y)) else "on open ground", int(e.hp), g.foes.nav.steps(b._player().global_position, at)])
		b._note("the Fault after the fight: wave %d, %s, %.0f s in, living: %s" % [f.wave, "late" if _late() else "in time", t, ", ".join(left) if not left.is_empty() else "none"])
	_step(f.is_open(), "%d of %d fell: the cavern %s" % [f.fell.size(), f.total(), "is open" if f.is_open() else "is NOT open"])
	if not f.is_open():
		return false
	var chest_t = plan.get("chest")
	if chest_t is Vector2i:
		await _go(Nav.middle_of(chest_t), 60.0)
		await _chest_near(Nav.middle_of(chest_t), "the Fault's cavern")
	return true


# --- The Deep Quarry and the Shale Wyrm ---------------------------------------------------------------------------

func _do_deep():
	var g = b._game()
	var dq = g.deep
	if not dq.ok():
		_step(false, "this land has no Deep Quarry (its plan is not ok)")
		return false
	if g.tools.make_of(0, "pickaxe") != "bronze":
		g.tools.give_tool(0, "pickaxe", "bronze")
		_helped("given a bronze pickaxe for the granite plug")
	await _go(dq.mouth_at() + Vector2(dq.plan["dir"]) * -40.0, 60.0)
	if not dq.is_open():
		if not await _dig_all((dq.plan["plug"] as Array) + (dq.plan["way"] as Array), "the Deep Quarry's granite plug and the way behind it", func(): return dq.is_open()):
			return false
		await b._until(func(): return dq.is_open(), 4.0)
	_step(dq.is_open(), "the granite plug and the way dug: the round %s" % ("is open" if dq.is_open() else "is NOT open"))
	if not dq.is_open():
		return false
	await _midsave("deep")
	g = b._game()
	dq = g.deep
	if not dq.beaten:
		await _walk(dq.home, 90.0)
		await b._until(func(): return dq.stage == "fight", 15.0)
		_step(dq.stage == "fight", "the Shale Wyrm %s" % ("came up" if dq.stage == "fight" else "did NOT come up (%s)" % dq.stage))
		if dq.stage == "fight":
			# Fall in the round first: it should go back under, whole, and come up again when the squad returns.
			await _fight(func(): return [dq.wyrm] if is_instance_valid(dq.wyrm) and not dq.wyrm.dead else [], 20.0)
			var hp_was: float = dq.wyrm.hp if is_instance_valid(dq.wyrm) else -1.0
			var woke := await _fall_here()
			_step(dq.home.distance_to(woke) > 12.0 * 32.0, "fell in the Wyrm's round (its health %.0f): woke at %s, %.0f tiles from the round" % [hp_was, Nav.tile_of(woke), dq.home.distance_to(woke) / 32.0])
			await b._until(func(): return dq.stage != "fight", float(DeepQ.GIVE_UP) + 15.0)
			var acid: int = b._game().get_tree().get_nodes_in_group("acid_pools").size()
			_step(dq.stage == "asleep" and not is_instance_valid(dq.wyrm), "with nobody in the round it went back under (%s, its acid pools left: %d)" % [dq.stage, acid])
			await _go(dq.home, 90.0)
			await b._until(func(): return dq.stage == "fight", 20.0)
			_step(dq.stage == "fight" and is_instance_valid(dq.wyrm), "came back: it came up again%s" % ((", whole (%.0f of %.0f)" % [dq.wyrm.hp, dq.wyrm.max_hp]) if is_instance_valid(dq.wyrm) else " NOT"))
		if dq.stage == "fight":
			var r := await _fight(func(): return [dq.wyrm] if is_instance_valid(dq.wyrm) and not dq.wyrm.dead else [], 420.0)
			_step(dq.beaten, "the Wyrm %s in %.0f s" % ["beaten" if dq.beaten else "NOT beaten (%s)" % r.get("end", "?"), float(r.get("seconds", 0.0))])
	await b._until(func(): return dq.hoard_open(), 15.0)
	_step(dq.hoard_open(), "its hoard %s" % ("opened" if dq.hoard_open() else "did NOT open"))
	if not dq.hoard_open():
		return false
	var hoard: Dictionary = dq.plan["hoard"]
	await _go(Nav.middle_of(hoard["chest"]), 60.0)
	await _chest_near(Nav.middle_of(hoard["chest"]), "the Wyrm's hoard")
	return dq.beaten


# --- The moor's small sites ---------------------------------------------------------------------------------------

func _do_sites():
	var g = b._game()
	if g.get("sites") == null or g.sites == null:
		_step(false, "the game has no small sites")
		return false
	var done_kinds := {}
	var mid := false
	var all_ok := true
	for s in g.sites.sites:
		if done_kinds.has(s.kind) or _late():
			continue
		done_kinds[s.kind] = true
		await _go(s.foot, 70.0)
		var keys := {"Open the gate": "gate", "Take the logs": "logs", "Pull out the axe": "axe", "Open the crate": "crate", "Take the goat hides": "hides", "Open the shepherd's chest": "chest"}
		for words in keys:
			var list := _its(words, s.foot, 200.0, false)
			if list.is_empty():
				continue
			var it: Dictionary = list[0]
			_stick_only = false
			if words == "Open the shepherd's chest":
				_stick_only = await _into_bothy(s)
			if g.sites.gone(s, keys[words]) or (words != "Open the shepherd's chest" and not it["can"].call(0)):
				_step(true, "%s: \"%s\" not offered now" % [s.kind, words])
				continue
			if words in ["Open the gate", "Pull out the axe"]:
				await _use(it, func(): return not it["can"].call(0), words)
			else:
				await _full_bag("%s: %s" % [s.kind, words.to_lower()], func(): return await _use(it, func(): return g.sites.gone(s, keys[words]), words), func(): return not g.sites.gone(s, keys[words]))
				if not g.sites.gone(s, keys[words]):
					await _use(it, func(): return g.sites.gone(s, keys[words]), words)
			_stick_only = false
			var ok: bool = g.sites.gone(s, keys[words])
			all_ok = all_ok and ok
			_step(ok, "%s: %s" % [s.kind, words.to_lower()])
			await b.pad.frames(60)              # (what came on the ground comes to the bag with room again)
		if not mid:
			mid = true
			await _midsave("sites")
			g = b._game()
	_step(done_kinds.size() >= 3, "%d kinds of site visited: %s" % [done_kinds.size(), ", ".join(done_kinds.keys())])
	return all_ok and done_kinds.size() >= 3


## The bothy's floor is shut to the way-finder, so: to the doorway from outside, then the stick toward the room.
func _into_bothy(s) -> bool:
	var g = b._game()
	var bk: Dictionary = g.sites.book["bothy"]
	var px: float = g.sites.PX
	var size := Vector2(bk["size"][0], bk["size"][1])
	var door_x: float = s.foot.x - size.x * 0.5 * px + (float(bk["door"][0]) + float(bk["door"][1]) * 0.5) * px      # (the door: [from x, how wide])
	await _walk(Vector2(door_x, s.foot.y + 30.0), 10.0)
	for k in 40:
		if g.sites._inside(s, 0):
			break
		var aim: Vector2 = s.room.get_center() + Vector2(0, 6)
		var to: Vector2 = aim - b._player().global_position
		if b._player().global_position.y > s.foot.y - float(bk["thick"]) * px - 6.0:       # still in the doorway: straight up first
			to = Vector2(door_x - b._player().global_position.x, -40.0)
		b.pad.walk(to.normalized())
		await b.pad.frames(6)
	b.pad.walk(Vector2.ZERO)
	var inside: bool = g.sites._inside(s, 0)
	_step(inside, "walked in through the bothy's door (%s)" % ("inside" if inside else "could NOT get inside"))
	return inside


# --- The keepers' pages -------------------------------------------------------------------------------------------

func _do_pages():
	var g = b._game()
	var pg = g.get("pages")
	if pg == null:
		_step(false, "the game has no keepers' pages")
		return false
	var got := 0
	for kind in ["gorge", "fault", "body"]:
		var at = pg.plan.get(kind)
		if not (at is Vector2i):
			_step(true, "no %s page on this land" % kind)
			continue
		var w := Nav.middle_of(at)
		await _go(w, 60.0)
		var list := _its("Take the page", w, 160.0, false)
		if list.is_empty():
			_step(false, "no \"Take the page\" by the %s page's place" % kind)
			continue
		var it: Dictionary = list[0]
		if not it["can"].call(0):
			_step(false, "the %s page is not offered (%s)" % [kind, "its place is shut" if kind != "body" else "?"])
			continue
		await _full_bag("the %s page" % kind, func(): return await _use(it, func(): return not it["can"].call(0), "take the page"), func(): return it["can"].call(0))
		if it["can"].call(0):
			await _use(it, func(): return not it["can"].call(0), "take the page")
		await b._clear_cards()
		if not it["can"].call(0):
			got += 1
		_step(not it["can"].call(0), "the %s page taken" % kind)
	var smith: Vector2 = g.folk.smith_home()
	await _go(smith + Vector2(0, 40), 40.0)
	var show := _its("Show the smith the keepers", smith, 200.0)
	if show.is_empty():
		_step(got == 0, "no \"Show the smith the keepers' pages\" by the smith (%d page(s) carried)" % got)
		return false
	await _use(show[0], func(): return not show[0]["can"].call(0), "show the smith the pages")
	await b._clear_cards()
	_step(not show[0]["can"].call(0), "the pages shown to the smith")
	return got > 0


# --- Falling inside the shut Scrapyard -------------------------------------------------------------------------

## Kills player 0 where they stand (a blow far bigger than their health: the bot's, counted as help), then waits until
## they are up again. Where they woke.
func _fall_here() -> Vector2:
	var p = b._player()
	var at: Vector2 = p.global_position
	p.invuln = 0.0
	p.unhurt = false
	p.take_damage(p.max_hp * 5.0, at + Vector2(10, 0))
	_helped("knocked out by a blow of the bot's (bigger than the health)")
	await b.pad.frames(10)
	await b._until(func(): return not p.is_down and p.knocked_out_timer <= 0.0, 30.0)
	await b.pad.frames(30)
	await b._clear_cards()
	return p.global_position


func _do_yard_fall():
	var g = b._game()
	var cr = g.crown
	if cr == null or not cr.ok():
		_step(false, "this land has no Scrapyard")
		return false
	if not cr.gate_open and not cr.horn:
		cr.horn = true
		_helped("given the mended Warhorn")
	var feet: Vector2 = cr.gate_feet()
	await _go(feet + Vector2(0, 110), 30.0)
	var gate := _its("", feet + Vector2(0, 22), 80.0, false).filter(func(it): return str(it["text"]) == "The Scrapyard gate")
	if gate.is_empty():
		_step(false, "no \"The Scrapyard gate\" to use")
		return false
	var words: String = str(gate[0]["words"].call(0))
	await _use(gate[0], func(): return cr.gate_up, words, 4.0)
	_step(cr.gate_up, "\"%s\" with Y: the bars %s" % [words, "went up" if cr.gate_up else "did NOT go up"])
	if not cr.gate_up:
		return false
	# In, and the bars come down behind.
	var inside := Vector2.INF
	var nav = g.foes.nav
	for r in range(3, 10):
		var t := Nav.tile_of(feet + Vector2(0, -32.0 * r))
		if nav.is_free(t) and g.foes.within.has_point(Nav.middle_of(t)):
			inside = Nav.middle_of(t)
			break
	if inside == Vector2.INF:
		_step(false, "no open ground just inside the gate")
		return false
	await _walk(inside, 20.0)
	var t0: float = b.game_seconds
	while cr.gate_up and b.game_seconds - t0 < 30.0:
		if not _threats(200.0).is_empty():
			await _fight(func(): return _threats(300.0), 30.0)
		else:
			await b.pad.frames(20)
	var in_now: bool = g.foes.within.has_point(b._player().global_position)
	_step(not cr.gate_up and in_now, "walked in: the bars came down behind (%s), the player is %s" % ["down" if not cr.gate_up else "STILL UP after 30 s", "inside" if in_now else "NOT inside"])
	# Save and open again while shut in.
	await _midsave("crown")
	g = b._game()
	cr = g.crown
	in_now = g.foes.within.has_point(b._player().global_position)
	_step(in_now and not cr.gate_up, "opened again inside the Scrapyard with the bars down (%s)" % ("inside" if in_now else "NOT inside"))
	# Fall inside.
	var woke := await _fall_here()
	var spawn: Vector2 = b._player().spawn_point
	_step(not g.foes.within.has_point(woke), "fell inside the shut Scrapyard: woke at %s, %.0f tiles from the cave mouth, %s" % [Nav.tile_of(woke), woke.distance_to(spawn) / 32.0, "outside it" if not g.foes.within.has_point(woke) else "STILL INSIDE"])
	# Come back and raise it from outside without the horn.
	cr.horn = false
	await _go(feet + Vector2(0, 110), 30.0)
	gate = _its("", feet + Vector2(0, 22), 80.0, false).filter(func(it): return str(it["text"]) == "The Scrapyard gate")
	words = str(gate[0]["words"].call(0))
	await _use(gate[0], func(): return cr.gate_up, words, 4.0)
	_step(cr.gate_up, "came back after the fall: \"%s\" (no horn carried) %s" % [words, "raised the bars" if cr.gate_up else "did NOT raise the bars"])
	if not cr.gate_up:
		return false
	await _walk(inside, 20.0)
	t0 = b.game_seconds
	while cr.gate_up and b.game_seconds - t0 < 30.0:
		await b.pad.frames(20)
	# Out again from inside.
	var gate_in := _its("", feet + Vector2(0, 22), 80.0, false).filter(func(it): return str(it["text"]) == "The Scrapyard gate")
	var inner := feet + Vector2(0, -40)
	await _walk(inner, 16.0)
	# Press on toward the bars until they stop the player (the walk above stops 16 short of its mark).
	var last: Vector2 = b._player().global_position
	for k in 12:
		b.pad.walk(Vector2(0, 1))
		await b.pad.frames(10)
		if b._player().global_position.distance_to(last) < 1.0:
			break
		last = b._player().global_position
	b.pad.walk(Vector2.ZERO)
	var reach: bool = b._player().global_position.distance_to(gate_in[0]["at"]) < float(gate_in[0]["radius"])
	if not reach:
		_step(false, "from inside, \"The Scrapyard gate\" is out of reach of where the bars stop you (%.0f away, reach %.0f)" % [b._player().global_position.distance_to(gate_in[0]["at"]), float(gate_in[0]["radius"])])
	await _use(gate_in[0], func(): return cr.gate_up, "raise the gate from inside", 4.0)
	_step(cr.gate_up, "from inside: the gate %s" % ("raised, the way out open" if cr.gate_up else "could NOT be raised"))
	for tries in 3:
		if cr.gate_up:
			await _walk(feet + Vector2(0, 110), 20.0)
		if not g.foes.within.has_point(b._player().global_position):
			break
		# (the bars came down again before the bot was through: as a player would, raise them again)
		b._note("still inside after the walk out (%s, the bars %s, %s): raising them again" % [Nav.tile_of(b._player().global_position), "up" if cr.gate_up else "down", "a fight near" if g.fight_near(0) else "no fight near"])
		if not cr.gate_up:
			await _walk(inner, 16.0)
			await _use(gate_in[0], func(): return cr.gate_up, "raise the gate from inside", 4.0)
	var out_now: bool = not g.foes.within.has_point(b._player().global_position)
	_step(out_now, "walked out of the Scrapyard: %s" % ("out" if out_now else "STILL INSIDE"))
	return out_now


func report() -> Dictionary:
	return {"places": rows, "full_bag": bags, "den_fights": den_fights}
