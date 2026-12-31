extends RefCounted
## Where the chests stand on a Highlands map, and what is in each (version 44). The same map always gives the same
## plan: it has its own dice, started from the map's number, and it changes nothing on the land (so a world saved
## before chests existed is still the same land, and nothing has to be laid out again). It must be made from the
## land AS IT WAS MADE, before a save's digging and felling are done to it again: otherwise a felled pine could
## move a chest.
##
## The rules, from the Game Bible:
##   - "Random chests, scattered around": "usually tin or copper bars, coins and Memory". Darren, 25 November 2026:
##     "take the bars out of it because it makes it skip the smelter. Add a small amount of ore instead." So since
##     version 60 a chest holds a little tin or copper ore, never bars.
##   - "Not every place is a quest. Some places are just enemies plus a chest with a random, modest reward."
##   - Chests opened are saved with the world.
##   - FAR FEWER CHESTS (Darren, 24 November, from his test of version 50): "About 272 chests in the Highlands is far
##     too many; chests should feel worth finding. Cut to about 60 to 80 chests across the whole Highlands."
##   - Passive blank stones in chests (Darren, 24 November): about 4% a chest, until the world has given its cap
##     (loot.gd counts them: 12 alone, 4 more for each other player).
## And Claude's choices, until Darren says otherwise (since version 55):
##   - A quarter of the inner ring's places somebody lives in have a chest, at the back of the place (the far side
##     from the cave), and a few of the empty ones (and until version 72 half its sealed places had a richer one: now
##     the hidden rooms below have the best). The middle and outer rings have far more places, so a smaller
##     share of them have one (RING_FEWER). About 65 chests a land in all.
##   - Every chest holds about three times what one held before version 55 (coins, Memory, more bars, and an
##     accessory more often), so the Memory on the way to Rattlecrown stays about what the level curve was set for.
##   - The Keeper's Watchpost and the Old Quarry each have a richer one.
##   - The open place nearest the cave always has a small one, so the first chest is met in the safe hills.
##   - Nearer the cave the ore is mostly tin; farther out mostly copper. A richer chest holds both. (Bars until
##     version 60: the same dice, so a chest holds the same kind of ore as it held bars, two to four of it, and a
##     richer one three to five of each.)
##   - Since version 49 a chest in the middle ring holds about half as much again as one at the inner ring's edge,
##     and one in the outer ring about twice as much, with more copper ore (RING_SHARE, RING_COPPER). The Slinger Roost,
##     the Hound Den, Cairn Field, Echo Gorge and the Fault's mouth each have a richer one, like the Quarry's.
##   - ACCESSORIES are in some chests since version 47 (the Bible: "sometimes a tier 1 accessory"): the first chest
##     always holds one, so the satchel is met in the safe hills; a richer chest holds one about half the time
##     and any other about one time in seven. Which one is the chest's own roll (`gift`).
##   - FOUND WEAPON PARTS (the 9 December plan, version 121; version 105's named parts are retired): some chests hold
##     one (PART_ODDS: a chest 40% of the time, a hidden room's always; a named place's richer chest 60%, Claude's),
##     ROLLED (roll_part): its rarity by the source's weights (PART_RARITY), then any found base, the rarity's hidden
##     metal, a roll of up to a tenth either way and, for an epic one, an effect. Rolled after the armour, when the
##     world's chests are planned. One for the squad. The unique parts are not in chests.
##   - HEALING POTIONS are in some chests since version 70 (Darren, 28 November: "things like potions for healing";
##     until they can be brewed they come from chests and Pip's shop): the first chest always holds one, a richer
##     chest two about POTION_RICH of the time, and any other one about POTION of the time. Rolled after everything
##     else, so what chests held before is what they hold now.
##   - HIDDEN ROOMS since version 72 (Darren, 28 November: "want chests harder to find with better chest being more
##     hidden behind a fake wall or something. the chest area would be covered in FOW and then when u mine the
##     entrance the FOW lifts"): every hidden room (world_gen.gd _veil) has a chest, and it is the best kind there is:
##     HIDDEN times the coins and Memory, more ore, always an accessory, and armour more often (ARMOUR_HIDDEN). It
##     stands where the land put it (`chest`), under the veil until the room is found. The other places sealed in the
##     rock have no chest now (half of them had a richer one before): only ore. Claude's choices, these numbers too.
##   - SCRAP ARMOUR is in some chests since version 71 (Darren chose "First scrap armour set now" on 28 November: a
##     helm, a jerkin and boots of goblin scrap, found in chests and sold by Pip): a richer chest holds a piece about
##     ARMOUR_RICH of the time and any other about ARMOUR of the time (not the first chest). Which piece is the
##     chest's own roll. Rolled after the potions. Whoever has that piece already gets coins in its place (loot.gd).
##
## A chest: {id (its place's number: what the world save keeps), pocket, kind: "first", "plain", "guarded", "hidden"
## or "site", tile, foot (art pixels), coins, memory, items: [[what, how many]], gift: an accessory or "", blank: true
## if it holds a passive blank stone (while the world has not given its cap), armour: a piece of armour or "", part: a
## found weapon part or "" (version 105)}.

const LandMap := preload("res://scripts/highlands/land_map.gd")
const WorldGen := preload("res://scripts/highlands/world_gen.gd")
const Painter := preload("res://scripts/highlands/land_painter.gd")
const FoePlan := preload("res://scripts/highlands/foe_plan.gd")
const Accessories := preload("res://scripts/highlands/accessories.gd")
const Armour := preload("res://scripts/highlands/armour.gd")
const SwingBuild := preload("res://scripts/weapon/swing_build.gd")

static var GUARDED_SHARE := 0.17   # of the inner ring's places somebody lives in, how many have a chest
static var EMPTY_SHARE := 0.04     # of the places nobody lives in, beyond the safe hills
static var RING_FEWER := [1.0, 1.0, 0.65, 0.6]   # in the middle and outer ring, those shares times this
## Coins are about a third of what they were since version 93 (24 to 50 before; Darren, 1 December 2026: "you get way
## too many coins i have 1k and things only cost like 10 in the shop"), and about a third of that again since version 172
## (8 to 16 before; Darren, 29 December: "feel like coins are still too pleny/plenty"). A whole Highlands run gives about
## three times what Pip's one-time goods cost, not nine (tests/highlands_loot.gd adds it up). The numbers are Claude's.
static var COINS_MIN := 2
static var COINS_MAX := 4
static var ORE_MIN := 2             # a little ore (Darren, 25 November: "a small amount of ore")
static var ORE_MAX := 4
static var COPPER_MOST := 2          # a chest's copper ore is only 1 to this (version 130, Darren: "cut it down to a small amount in chests")
static var MEMORY := 40
static var BLANK := 0.04           # how often a chest holds a Blank stone (Darren: "about 4% per chest", of the passive blanks; one stone since version 172)
static var RICH := 2.5             # a named place's chest holds this many times the coins and Memory ...
static var HIDDEN := 3.5           # ... and a hidden room's (version 72) this many
static var FIRST := 0.6            # and the first one, by the cave, this share
static var RING_SHARE := [1.0, 1.0, 1.25, 1.55]    # in the middle and outer ring, coins and Memory this many times the inner ring's far chests'
static var RING_COPPER := [0.0, 0.0, 0.75, 0.9]    # and the chance that a plain chest's ore is copper
static var GIFT := 0.35            # how often a chest holds an accessory ...
static var RICH_GIFT := 0.6        # ... and a named place's (the first chest and a hidden room's always do)
static var POTION := 0.3           # how often a chest holds a healing potion ...
static var POTION_RICH := 0.7      # ... and a named place's or a hidden room's two (the first chest always holds one)
static var ARMOUR := 0.1           # how often a chest holds a piece of scrap armour ...
static var ARMOUR_RICH := 0.35     # ... and a named place's (never the first chest) ...
static var ARMOUR_HIDDEN := 0.35   # ... and a hidden room's
## Found weapon parts (the 9 December plan's drop odds, Darren's): how often each source gives one, and how the
## rarity falls, common / rare / epic in hundredths. "site" (a named place's richer chest) is not in the plan: it is
## as good as an elite (Claude's). The first chest never holds one.
static var PART_ODDS := {"chest": 0.4, "site": 0.6, "hidden": 1.0}      # (enemies: loot.gd ELITE_PART, ENEMY_PART)
static var PART_RARITY := {"enemy": [90.0, 9.0, 1.0], "chest": [75.0, 22.0, 3.0], "site": [65.0, 30.0, 5.0],
	"elite": [65.0, 30.0, 5.0], "hidden": [40.0, 45.0, 15.0]}
const FIRST_FROM := 12.0           # tiles from the cave: the first chest is in the nearest place at least this far out
const TALL := 30                   # a thing at least this tall (art pixels) would hide a chest standing behind it


## `groups` is the enemies' plan for the same map (foe_plan.gd): a chest knows whether somebody guards it.
static func make(map: LandMap, groups: Array) -> Array:
	Painter.load_kit()
	var rng := RandomNumberGenerator.new()
	rng.seed = WorldGen._mix(map.seed_value & 0xffffffff, map.seed_value >> 32, 4400)
	var cave := Vector2(LandMap.MID + 0.5, LandMap.MID + 0.5)
	var lived := {}
	for g in groups:
		lived[int(g["pocket"])] = true
	# The first chest: the nearest plain open place that is not right at the cave's door.
	var first := -1
	var first_d := INF
	for i in map.pockets.size():
		var p: Dictionary = map.pockets[i]
		var d: float = (p["at"] as Vector2).distance_to(cave)
		if bool(p.get("sealed", false)) or str(p.get("site", "")) != "" or lived.has(i) or d < FIRST_FROM:
			continue
		if d < first_d:
			first_d = d
			first = i
	var out: Array = []
	for i in map.pockets.size():
		var p: Dictionary = map.pockets[i]
		# Every place rolls its dice whether or not it is used, so one place changing does not move the rest.
		var roll := rng.randf()
		var at: Vector2 = p["at"]
		var d := at.distance_to(cave)
		var kind := ""
		var fewer := float(RING_FEWER[clampi(int(p.get("ring", 1)), 0, RING_FEWER.size() - 1)])
		if str(p.get("site", "")) in ["watchpost", "quarry", "roost", "den", "cairns", "gorge", "fault"]:
			kind = "site"
		elif str(p.get("site", "")) == "scrapyard":
			continue               # (the Scrapyard's chests are in its own rooms)
		elif bool(p.get("sealed", false)):
			if bool(p.get("hidden", false)):
				kind = "hidden"
		elif i == first:
			kind = "first"
		elif d < FoePlan.SAFE:
			continue
		elif lived.has(i):
			if roll < GUARDED_SHARE * fewer:
				kind = "guarded"
		elif roll < EMPTY_SHARE * fewer:
			kind = "plain"
		if kind == "":
			continue
		# At the back of the place, as seen coming from the cave. A hidden room's is where the land put it, under its veil.
		var want := at
		if d > 0.5:
			want = at + (at - cave) / d * minf(float(p["rx"]), float(p["ry"])) * 0.55
		var tile: Vector2i = p.get("chest", LandMap.NOWHERE) if kind == "hidden" else _stand(map, at, want, maxf(float(p["rx"]), float(p["ry"])))
		if tile == LandMap.NOWHERE:
			continue
		var c := {"id": i, "pocket": i, "kind": kind, "tile": tile, "foot": Vector2(tile.x * 16 + 8, tile.y * 16 + 12)}
		c.merge(_holds(map.seed_value, i, kind, d >= FoePlan.NEAR, int(p.get("ring", 1)), d >= map.copper_from, str(p.get("site", ""))))
		out.append(c)
	if map.form != WorldGen.FIRST:
		_fill_gaps(map, groups, out)
	return out


## (The small land, version 168; Darren, 26 December: "to much boring empty space ... that does nothing".) No long way
## with nothing on it: the open place that lies farthest from every chest, fight and named place gets a chest, and then
## the next, until none is more than GAP tiles from one. No dice: the land alone decides.
const GAP := 30.0                   # tiles ...
const GAP_HOME := 36.0              # ... and in the inner ring, which had enough: what you find first is not to come sooner

static func _fill_gaps(map: LandMap, groups: Array, out: Array) -> void:
	var cave := Vector2(LandMap.MID + 0.5, LandMap.MID + 0.5)
	var worth := PackedVector2Array()
	for c in out:
		if c["kind"] != "hidden":
			worth.append(Vector2(c["tile"]))
	for g in groups:
		if str(g["what"]) in ["goblins", "hounds"]:
			worth.append(g["home"])
	for name in map.sites:
		worth.append(map.sites[name]["at"])
	var left := {}                       # the places that hold nothing: number -> tiles to the nearest thing that is worth the walk
	for i in map.pockets.size():
		var p: Dictionary = map.pockets[i]
		var at: Vector2 = p["at"]
		if bool(p.get("sealed", false)) or bool(p.get("gate", false)) or str(p.get("site", "")) != "" or at.distance_to(cave) < FoePlan.SAFE or out.any(func(c): return int(c["pocket"]) == i):
			continue
		left[i] = INF
		for w in worth:
			left[i] = minf(left[i], at.distance_to(w))
		if left[i] <= (GAP_HOME if int(p.get("ring", 1)) < 2 else GAP):
			left.erase(i)
	while not left.is_empty():
		var best := -1
		for i: int in left:
			if best < 0 or left[i] > left[best]:
				best = i
		var p: Dictionary = map.pockets[best]
		var at: Vector2 = p["at"]
		left.erase(best)
		var want := at + (at - cave).normalized() * minf(float(p["rx"]), float(p["ry"])) * 0.55
		var tile := _stand(map, at, want, maxf(float(p["rx"]), float(p["ry"])))
		if tile == LandMap.NOWHERE:
			continue
		var c := {"id": best, "pocket": best, "kind": "plain", "tile": tile, "foot": Vector2(tile.x * 16 + 8, tile.y * 16 + 12)}
		var d := at.distance_to(cave)
		c.merge(_holds(map.seed_value, best, "plain", d >= FoePlan.NEAR, int(p.get("ring", 1)), d >= map.copper_from))
		out.append(c)
		for i: int in left.keys():
			left[i] = minf(left[i], (map.pockets[i]["at"] as Vector2).distance_to(at))
			if left[i] <= (GAP_HOME if int(map.pockets[i].get("ring", 1)) < 2 else GAP):
				left.erase(i)


## What one chest holds: {coins, memory, items}. Each chest has dice of its own, so one chest's roll never moves
## another's.
static func _holds(seed_value: int, id: int, kind: String, far: bool, ring := 1, copper_here := true, site := "") -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = WorldGen._mix(seed_value & 0xffffffff, id, 4401)
	var share := HIDDEN if kind == "hidden" else (RICH if kind == "site" else (FIRST if kind == "first" else 1.0))
	var out_there := float(RING_SHARE[ring]) if ring >= 2 else 1.0
	var coins := roundi(float(rng.randi_range(COINS_MIN, COINS_MAX)) * share * (1.3 if far else 1.0) * out_there)
	var memory := roundi(float(MEMORY) * share * (1.3 if far else 1.0) * out_there)
	var copper := rng.randf() < (float(RING_COPPER[ring]) if ring >= 2 else (0.6 if far else 0.3))
	var ore := rng.randi_range(ORE_MIN, maxi(ORE_MAX, ORE_MIN))
	var more := rng.randi_range(ORE_MIN, maxi(ORE_MAX, ORE_MIN))
	var items: Array = []
	var little := clampi(more - ORE_MIN + 1, 1, maxi(COPPER_MOST, 1))      # (version 130: copper only a little)
	if kind == "hidden":
		items = [["tin_ore", ore + 2], ["copper_ore", little]]
	elif kind == "site":
		items = [["tin_ore", ore + 1], ["copper_ore", little]]
	elif kind == "first":
		items = [["tin_ore", ORE_MIN]]
	else:
		items = [["copper_ore", clampi(ore - ORE_MIN + 1, 1, maxi(COPPER_MOST, 1))] if copper else ["tin_ore", ore]]
	if not copper_here:
		# Nearer the cave than the Old Quarry there is no copper (version 94): the chest holds that much tin in its place.
		var tin := 0
		for it in items:
			tin += int(it[1])
		items = [["tin_ore", tin]]
	# The accessory: rolled last, so that what chests held before version 47 is what they hold now.
	var roll := rng.randf()
	var pick := rng.randi_range(0, Accessories.POOL.size() - 1)
	var chance := 1.0 if kind in ["first", "hidden"] else (RICH_GIFT if kind == "site" else GIFT)
	# A passive blank stone: rolled last of all. (Whether the world still gives one is asked when it is opened.)
	var blank := rng.randf() < BLANK
	# Healing potions (version 70): rolled after all that, for the same reason.
	var sip := rng.randf()
	if kind == "first":
		items.append(["potion", 1])
	elif kind in ["hidden", "site"]:
		if sip < POTION_RICH:
			items.append(["potion", 2])
	elif sip < POTION:
		items.append(["potion", 1])
	# Scrap armour (version 71): rolled after the potions.
	var dress := rng.randf()
	var piece := str(Armour.ORDER[rng.randi_range(0, Armour.ORDER.size() - 1)])
	var dressed := dress < (0.0 if kind == "first" else (ARMOUR_HIDDEN if kind == "hidden" else (ARMOUR_RICH if kind == "site" else ARMOUR)))
	# A found weapon part (version 105): rolled after the armour.
	var find := rng.randf()
	var dice: Array = [rng.randf(), rng.randf(), rng.randf(), rng.randf(), rng.randf()]
	var source := "hidden" if kind == "hidden" else ("site" if kind == "site" else "chest")
	var part_chance := 0.0 if kind == "first" else float(PART_ODDS[source])
	return {"coins": maxi(coins, 1), "memory": maxi(memory, 1), "items": items, "gift": str(Accessories.POOL[pick]) if roll < chance else "", "blank": blank,
		"armour": piece if dressed else "", "part": roll_part(source, dice) if find < part_chance else ""}


## A found part, rolled from five numbers 0 to 1 (the plan: "rarity, then a random found base, then that rarity's
## rules"): its rarity by the source's weights, any of the found bases, the rarity's hidden metal (a common part tin or
## copper, a rare or an epic one bronze), a roll of up to SwingBuild.ROLL either way in whole hundredths and, for an
## epic one, one of the effects its kind of part can have. Returns the part's id (SwingBuild.found_id).
static func roll_part(source: String, dice: Array) -> String:
	var weights: Array = PART_RARITY.get(source, PART_RARITY["chest"])
	var total := 0.0
	for w in weights:
		total += float(w)
	var at := float(dice[0]) * total
	var rarity := "common"
	for k in weights.size():
		at -= float(weights[k])
		if at < 0.0:
			rarity = str(SwingBuild.RARITIES[k])
			break
	var base := str(_one_of(SwingBuild.BASE_ORDER, float(dice[1])))
	var metal := str(_one_of(SwingBuild.FOUND_METALS[rarity], float(dice[2])))
	var most := roundi(float(SwingBuild.ROLL) * 100.0)
	# (A rare or an epic rolls 0 to +ROLL since version 172, point 12: with no seat more than a common one it is never
	# weaker than its metal made. A common one still rolls either way.)
	var roll := clampi(roundi(lerpf(0.0 if rarity != "common" else -float(most), float(most), float(dice[3]))), -most, most)
	var effect := SwingBuild.effect_rolled(base, metal, float(dice[4])) if rarity == "epic" else ""
	return SwingBuild.found_id(base, rarity, metal, roll, effect)


static func _one_of(from: Array, x: float):
	return from[clampi(floori(x * float(from.size())), 0, from.size() - 1)] if not from.is_empty() else ""



## The tile for a chest in an open place: one that can be walked to from the place's middle, with open ground all
## round it (so it never plugs a narrow way, and can always be walked round), clear of everything that stands there,
## and not hidden behind a pine. The one nearest to `want`. (-1, -1) if the place has none. `need` is how many of
## the nine tiles at and round it must be open ground: all of them, unless told otherwise. `avoid` is tiles that
## are spoken for (other chests, and what folk_plan.gd stands): nothing goes within two tiles of one. `wide` is how
## much farther to the right than a chest the thing reaches (art pixels): that ground is kept clear as well. `fits`: asked
## of a tile last of all, may it be this one (chests_aside.gd).
static func _stand(map: LandMap, middle: Vector2, want: Vector2, r: float, need := 9, avoid: Array = [], wide := 0.0, fits := Callable()) -> Vector2i:
	var far := clampi(ceili(r) + 2, 4, 12)
	var c := Vector2i(floori(middle.x), floori(middle.y))
	# The place's own ground: what can be walked to from its middle without leaving it.
	var start := LandMap.NOWHERE
	for ring in range(0, 4):
		for j in range(-ring, ring + 1):
			for i in range(-ring, ring + 1):
				if start == LandMap.NOWHERE and maxi(absi(i), absi(j)) == ring and map.walkable(c.x + i, c.y + j):
					start = c + Vector2i(i, j)
	if start == LandMap.NOWHERE:
		return LandMap.NOWHERE
	var seen := {start: true}
	var stack: Array = [start]
	while not stack.is_empty():
		var at: Vector2i = stack.pop_back()
		for step in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n: Vector2i = at + step
			if seen.has(n) or maxi(absi(n.x - c.x), absi(n.y - c.y)) > far or not map.walkable(n.x, n.y):
				continue
			seen[n] = true
			stack.append(n)
	# What stands near, and the plants.
	var things: Array = []
	var plants: Array = []
	var c0 := Vector2i(floori(float(c.x - far - 6) / LandMap.CHUNK), floori(float(c.y - far - 6) / LandMap.CHUNK))
	var c1 := Vector2i(floori(float(c.x + far + 6) / LandMap.CHUNK), floori(float(c.y + far + 10) / LandMap.CHUNK))
	for cy in range(c0.y, c1.y + 1):
		for cx in range(c0.x, c1.x + 1):
			things.append_array(map.things_in(cx, cy))
			plants.append_array(map.plants_in(cx, cy))
	var best := LandMap.NOWHERE
	var best_d := INF
	var tiles: Array = seen.keys()
	tiles.sort()      # (a dictionary keeps the order things went in, which is already the same every time; this says so)
	for t: Vector2i in tiles:
		var d := (Vector2(t) + Vector2(0.5, 0.5)).distance_to(want)
		if d >= best_d:
			continue
		var open := 0
		for j in range(-1, 2):
			for i in range(-1, 2):
				if map.walkable(t.x + i, t.y + j):
					open += 1
		if open < need:
			continue
		var near := false
		for other: Vector2i in avoid:
			if maxi(absi(other.x - t.x), absi(other.y - t.y)) <= 2:
				near = true
		if near:
			continue
		var foot := Vector2(t.x * 16 + 8, t.y * 16 + 12)
		var box := Rect2(foot.x - 12.0, foot.y - 16.0, 24.0 + wide, 20.0)      # the chest and a little room round it
		var clear := true
		for th in things:
			var info: Dictionary = Painter.thing_info(str(th["n"]))
			if info.is_empty():
				continue
			var tf := Vector2(float(th["x"]), float(th["y"]))
			var ground := Rect2(tf.x - 7.0, tf.y - 8.0, 14.0, 10.0)
			if info.has("solid"):
				var s: Array = info["solid"]
				ground = Rect2(tf.x - float(s[0]) * 0.5 - 4.0, tf.y - float(s[1]) - 4.0, float(s[0]) + 8.0, float(s[1]) + 8.0)
			if ground.intersects(box):
				clear = false
				break
			# Something tall that stands in front of it would hide it.
			var rect: Array = info.get("rect", [0, 0, 0, 0])
			if int(rect[3]) >= TALL and tf.y > foot.y and tf.y - float(rect[3]) < foot.y and absf(tf.x - foot.x) < float(rect[2]) * 0.5 + 8.0:
				clear = false
				break
		if not clear:
			continue
		for pl in plants:
			var dx := float(pl["x"]) - foot.x
			if dx > -12.0 and dx < 12.0 + wide and absf(float(pl["y"]) - foot.y) < 9.0:
				clear = false
				break
		if not clear or fits.is_valid() and not bool(fits.call(t)):
			continue
		best = t
		best_d = d
	return best


## How many chests of each kind a plan holds, for the tests and the README: {"guarded": n, ...}.
static func count(plan: Array) -> Dictionary:
	var out := {}
	for c in plan:
		out[str(c["kind"])] = int(out.get(str(c["kind"]), 0)) + 1
	return out
