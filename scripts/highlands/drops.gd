extends Node
## Loot that lies on the ground and glows (version 120).
##
## Darren, 8 December 2026: "I want the 'quest items' and parts to drop on the ground and glow the colour of their
## rarity and not be automatically picked up so there's a excitement point if you see something good or item you need,
## same with accessories". And from the Game Bible (Items, 8 and 9 December):
##   - "Parts and accessories wait on the ground in their beam until someone presses E (the interact button on a
##     controller). No inspecting on the ground: hover it once it's in your inventory."
##   - The beam's colour is the thing's rarity (rarity.gd): common white, rare blue, epic purple, legendary orange, and
##     a soft green for quest items. "Keep the beams soft, to suit the 'part of the world, no neon' rule."
##   - "All loot is world loot": ONE drop for the whole group. Whoever picks it up has it, and passes it on by dropping
##     it on the ground for the other player ("No trade screen").
##   - "Coins, Memory, ore and other materials go straight into your inventory automatically."
##
## So this keeps everything that lies on the land: what an elite leaves (its accessory, its weapon part, its piece of
## the Rusted Warhorn), what a player drops from the inventory (scripts/ui/pack_screen.gd), what was in a chest that
## was taken up with the pickaxe, and a material that did not fit in anybody's bag. It is saved with the world, so
## nothing is lost by leaving (quest items least of all).
##
## Claude's choices, until Darren says otherwise (in the README and the Game Bible):
##   - A thing with a rarity stands in a BEAM and waits for the interact button; the prompt over it names it in its
##     rarity's colour. A thing somebody dropped by hand waits for the button too, whatever it is (or it would jump
##     straight back into the bag of whoever dropped it). Only a material that did not FIT lies there as before: it
##     comes to the first player who walks over it with room (`walk`).
##   - A material with no rarity glows no colour: a small pale glint, no beam.
##   - The beam is taller the rarer the thing; it breathes slowly, and a few motes rise in it. It is never dimmed by
##     the night (it is a light).
##   - A weapon part goes into the inventory of whoever picks it up (version 137, Darren: "all items should show in
##     inventory including parts, where you take them to the forge storage to keep"); using the forge puts it in the
##     forge's keeping (loot.gd `keep_parts`). Until then it can be dropped for a friend like anything else.
##
## THE RULES AND THE LOOKS ARE KEPT APART: what lies where, and who takes it, change on the tick (drop(), take(),
## tick()) and use no dice; the hop, the beam and the motes are looks only.

const Art := preload("res://scripts/art.gd")
const Sfx := preload("res://scripts/sfx.gd")
const Sounds := preload("res://scripts/sounds.gd")
const LandMap := preload("res://scripts/highlands/land_map.gd")
const Rarity := preload("res://scripts/highlands/rarity.gd")
const ItemArt := preload("res://scripts/highlands/item_art.gd")
const Accessories := preload("res://scripts/highlands/accessories.gd")
const Bag := preload("res://scripts/highlands/bag.gd")
const Taught := preload("res://scripts/highlands/taught.gd")     # (tips taught once, per character)
const Landing := preload("res://scripts/highlands/landing.gd")
const SwingBuild := preload("res://scripts/weapon/swing_build.gd")

const UNIT := Art.PIXEL
const PX := Art.NEW_PX             # a drop is drawn in the new look's pixels (one to a window pixel)
const TILE := 16.0 * UNIT
const SORT_BIAS := 14.0            # as land_view.gd
const REACH := 48.0                # how near a drop you stand to pick it up
const WALK := 44.0                 # how near you come to a material that did not fit, for it to come to you
const LET_GO := 44.0               # how far in front of you a thing you drop lies (clear of your own picture, within REACH)
const OVER_HEAD := 56.0            # the prompt of a thing lying right in front of you stands this far over your feet
const OVER_W := 70.0               # ... when you are no further to its side than this
const APART := 38.0                # two drops lie at least this far apart (their beams stand clear of each other)
const PILE := 104.0                # a material that did not fit joins what lies within this of it (world units)
const BODY := Vector2(18, 20)      # what must be seen of a thing on the ground
const HOP := 0.3                   # looks: it hops out to where it lies
const HOVER := 5.0                 # looks: a thing in a beam hovers this far over the beam's foot, in our pixels
const GROUND_PX := 2.0             # looks: a pixel of a picture made for the ground ("drop_<it>") is this many of ours
const MOST := 400                  # what a world's save may hold at the very most
const INK := Color("#e8e4bc")
## How tall each rarity's beam is, in window pixels (a player is about 54 tall).
const BEAM := {"common": 84.0, "rare": 100.0, "epic": 116.0, "legendary": 136.0, "quest": 116.0, "accessory": 84.0}
const BEAM_STEP := 14.0            # ... and an accessory's this much more for each step it has been combined (none can be yet)

var loot                           # loot.gd (the purses, the bags, what is said)
var game                           # the Highlands scene (its interactables, save_now)
var map: LandMap
var world: Node2D                  # the y-sorted layer everything stands in
var players: Array = []
var tools                          # tools.gd: the bags
var lying: Array = []              # the rules: [{id, item, n, at: Vector2, walk, born, from, node, it}]
var next_id := 1
var clock := 0.0
var _looks := {}                   # look_of()'s memory


## Puts `n` of a thing on the ground at (or near) `where`: one drop, for whoever takes it. `walk`: a material that did
## not fit in a bag, which comes to whoever walks over it. `from` (looks only): where it is seen to hop out from.
## Returns the drop ({} if there is nothing to drop). A thing this game does not know (out of an inventory, a chest or a
## save) lies there like any other: it is never lost.
func drop(item: String, n: int, where: Vector2, walk := false, from = null) -> Dictionary:
	item = Bag.now(item)      # (an older stone's name: version 172)
	if n <= 0 or item == "" or item == "coins":
		return {}
	var d := {"id": next_id, "item": item, "n": n, "at": _spot(where), "walk": walk, "born": clock, "from": from if from is Vector2 else where}
	next_id += 1
	lying.append(d)
	_stand(d)
	return d


## A material somebody won with a full inventory (tools.gd `won`): it joins what lies there of the same thing, so that a
## long dig leaves a pile and not a carpet. `after`: it is not there yet (a tree still falling).
func pile(item: String, n: int, where: Vector2, after := 0.0) -> void:
	for d in lying:
		if bool(d["walk"]) and str(d["item"]) == item and (d["at"] as Vector2).distance_to(where) < PILE:
			d["n"] = int(d["n"]) + n
			return
	var made := drop(item, n, where, true, where)
	if not made.is_empty() and after > 0.0:
		made["born"] = clock + after


## Something solid was built on these tiles: what lay there lies beside it from now on.
func move_off(tiles: Array) -> void:
	for d in lying.duplicate():
		var at: Vector2 = d["at"]
		var t := Vector2i(floori(at.x / TILE), floori(at.y / TILE))
		if not t in tiles and not t + Vector2i(0, 1) in tiles:
			continue
		lying.erase(d)                 # (its own place is free while it looks for one)
		var to := _spot(at)
		lying.append(d)
		if to == at:
			continue
		d["at"] = to
		if d.has("node") and is_instance_valid(d["node"]):
			(d["node"] as Node2D).position = to - Vector2(0, SORT_BIAS)
		if d.has("it"):
			d["it"]["at"] = to + Vector2(0, -6)


## A clear place for a drop at or near `where`: on open ground and APART from every other drop; not in anything solid,
## nor out of sight behind it (Darren, 29 December 2026: "cant pick upm pommel behind lectern"). Where there is no such
## place near, one that is only not solid. Round where it fell, each in a place of its own (no dice: where it lies is
## part of the rules).
func _spot(where: Vector2) -> Vector2:
	var near: Array = Landing._things(game, where) if game != null and "map" in game and game.map != null and map != null else []
	for strict in [true, false]:
		for k in 40:
			var at := where if k == 0 else where + Vector2.from_angle(0.5 + float(k) * 2.4) * (APART * (1.1 + floorf(float(k - 1) / 6.0) * 0.9)) * Vector2(1.0, 0.8)
			if _clear(at) and _in_reach(at, near) and not (strict and _hidden(at, near)) and _same_side(where, at):
				return at
	return where


func _clear(at: Vector2) -> bool:
	if map != null:
		var t := Vector2i(floori(at.x / TILE), floori(at.y / TILE))
		if not map.walkable(t.x, t.y) or map.is_rock(t.x, t.y) or map.kind(t.x, t.y) == LandMap.WATER:
			return false
	for d in lying:
		if (d["at"] as Vector2).distance_to(at) < APART:
			return false
	return true


## Is this spot clear of everything solid that stands there (the land's things, what the squad built, a station)?
func _in_reach(at: Vector2, near: Array) -> bool:
	var t := Vector2i(floori(at.x / TILE), floori(at.y / TILE))
	var homes = game.homes if game != null and "homes" in game else null
	if homes != null and homes.stands(t):
		return false
	var nav = Landing._nav(game) if game != null else null
	if nav != null and nav.blocked.has(LandMap.key(t.x, t.y)):
		return false
	if game != null and "stations" in game and game.stations != null:
		for spot in game.stations.spots:
			if spot["tile"].y == t.y and absi(spot["tile"].x - t.x) <= 1:
				return false
	for row in near:
		if (row["solid"] as Rect2).size.x > 0.0 and (row["solid"] as Rect2).grow(6.0).has_point(at):
			return false
	return true


## Would something that stands in front hide a small thing lying here?
func _hidden(at: Vector2, near: Array) -> bool:
	var body := Rect2(at - Vector2(BODY.x * 0.5, BODY.y), BODY)
	for row in near:
		if float(row["foot"].y) > at.y and body.intersects((row["picture"] as Rect2).grow_individual(-4.0, 0.0, -4.0, 0.0)):
			return true
	var t := Vector2i(floori(at.x / TILE), floori(at.y / TILE) + 1)
	var homes = game.homes if game != null and "homes" in game else null
	if homes != null and homes.stands(t):
		return true
	var nav = Landing._nav(game) if game != null else null
	return nav != null and nav.blocked.has(LandMap.key(t.x, t.y))


## No rock and no wall between the two (a thing that falls in a room stays in the room). A place that is itself in
## something solid has no side.
func _same_side(a: Vector2, b: Vector2) -> bool:
	var homes = game.homes if game != null and "homes" in game else null
	var n := int(ceilf(a.distance_to(b) / 12.0))
	for k in range(1, n):
		var at := a.lerp(b, float(k) / float(n))
		var t := Vector2i(floori(at.x / TILE), floori(at.y / TILE))
		if t == Vector2i(floori(a.x / TILE), floori(a.y / TILE)):
			continue
		if map != null and LandMap.rocky(map.kind(t.x, t.y)) or homes != null and (homes.walls.has(homes.key(t)) or homes.doors.has(homes.key(t))):
			return false
	return true


## The drop's picture in the world, and the button that picks it up.
func _stand(d: Dictionary) -> void:
	if world != null:
		var n := Node2D.new()
		n.position = (d["at"] as Vector2) - Vector2(0, SORT_BIAS)
		n.add_to_group("unlit")        # (a light: never dimmed by the dark)
		world.add_child(n)
		n.draw.connect(func() -> void: _draw_drop(n, d))
		d["node"] = n
	if game != null and "interactables" in game and not bool(d["walk"]):
		var rarity := Rarity.of(str(d["item"]))
		var it := {"at": (d["at"] as Vector2) + Vector2(0, -6), "radius": REACH, "lift": 30.0 if rarity == "" else 44.0, "text": words(d),
			"ink": Rarity.ink_of(rarity) if rarity != "" else INK,
			"lift_for": func(i): return lift_for(d, i),
			"first": func(i): return may_take(d, i),
			"can": func(_i): return lying.has(d), "use": func(i): take(d, i)}
		game.interactables.append(it)
		d["it"] = it


## Would the button pick it up for player i? Then it comes before whoever and whatever else is in reach (Darren, 29
## December 2026: "cant pick this up", of a thing between the smith and the smelter); with no room for it, it comes after.
func may_take(d: Dictionary, i: int) -> bool:
	if tools == null or not lying.has(d) or bool(d["walk"]):
		return false
	var item := str(d["item"])
	if Bag.is_boss(item):
		return not (item in loot.KEPT and loot.holds_piece(i, item))
	return tools.bag_of(i).room(item) > 0


## How far over a drop its prompt stands for player i: just over the thing, or, when they stand right behind it (up
## the screen: a thing dropped facing down lies there), over their own head, so the words never cover who reads them.
func lift_for(d: Dictionary, i: int) -> float:
	var base := 30.0 if Rarity.of(str(d["item"])) == "" else 44.0
	if i < 0 or i >= players.size() or not is_instance_valid(players[i]):
		return base
	return clear_of(d["at"], base, players[i])


## How high the prompt over this spot must be to clear the head of somebody standing right behind it.
static func clear_of(at: Vector2, base: float, p: Node2D) -> float:
	var gap := at - p.global_position
	if gap.y > 4.0 and absf(gap.x) < OVER_W:
		return maxf(base, gap.y + OVER_HEAD)
	return base


## What the prompt over a drop says.
func words(d: Dictionary) -> String:
	var name := Rarity.name_of(str(d["item"]))
	return "Pick up %s" % name if int(d["n"]) <= 1 else "Pick up %s x %d" % [name, int(d["n"])]


## The drop is no longer on the land.
func _lift(d: Dictionary) -> void:
	lying.erase(d)
	if d.has("node") and is_instance_valid(d["node"]):
		(d["node"] as Node2D).queue_free()
	if d.has("it") and game != null and "interactables" in game:
		var its: Array = game.interactables
		for k in its.size():
			if is_same(its[k], d["it"]):
				its.remove_at(k)
				break


## Is one of these lying somewhere?
func has(item: String) -> bool:
	for d in lying:
		if str(d["item"]) == item:
			return true
	return false


## Player i picks drop `d` up (the interact button): a weapon part is theirs at the forge; anything else goes into
## their inventory, as much of it as fits (the rest stays lying). True if they took any of it.
func take(d: Dictionary, i: int) -> bool:
	if not lying.has(d) or i < 0 or i >= players.size() or not is_instance_valid(players[i]) or tools == null:
		return false
	var item := str(d["item"])
	var n := int(d["n"])
	var got := 0
	if Rarity.is_part(item):
		# Into the inventory (version 137); the forge keeps it once it is taken there.
		got = tools.bag_of(i).add(item, n)
		if got <= 0:
			loot.say("Your inventory is full")
			Sounds.play(game, "ui_no", "click", -14.0, 0.7)
			return false
		if Taught.once(i, "part_to_forge"):      # (30 December, Darren: a find says nothing unless it is a quest thing; the rule once)
			loot.say("Found the %s: take it to the forge to keep it" % Rarity.name_of(item))
	elif Bag.is_boss(item):
		if item in loot.KEPT:
			if loot.holds_piece(i, item):
				loot.say("You carry that piece already")
				return false
			tools.bag_of(i).put_back(item)      # (a boss thing is never lost: with no room it lies past the last slot)
			loot.say("%s the Rusted Warhorn's %s (%d of 3)" % ["You have" if players.size() == 1 else "Player %d has" % (i + 1),
				str(loot.KEPT_NAMES[item]).trim_prefix("the Warhorn's "), loot.pieces_of(i).size()])
		else:
			# The Twice thread (version 124): whoever picks it up carries it to the forge.
			tools.bag_of(i).put_back(item)
			loot.say("%s the %s: take it to the forge" % ["You have" if players.size() == 1 else "Player %d has" % (i + 1), Bag.name_of(item)])
		got = n
	else:
		got = tools.bag_of(i).add(item, n)
		if got <= 0:
			loot.say("Your inventory is full")
			Sounds.play(game, "ui_no", "click", -14.0, 0.7)
			return false
		if Accessories.has(item):
			if loot._gear() != null:
				loot._gear().nudge(i)      # the screen tells whoever it is for which button opens the inventory
	if i < tools.hands.size():
		tools.hands[i].gained[item] = tools.clock
	Sounds.play(game, "pick_up", "pickup", -8.0, 1.2 if Rarity.of(item) != "" else 1.0)
	if got >= n:
		_lift(d)
	else:
		d["n"] = n - got
		if d.has("it"):
			d["it"]["text"] = words(d)
		loot.say("Your inventory is full: the rest stays on the ground")
	_keep()
	return true


## Player i drops `n` of a thing out of their inventory onto the ground in front of them (the inventory screen asks):
## one drop, for whoever picks it up. `way`: which side of them, if not the one they face. How many left the bag.
func let_go(i: int, item: String, n: int, way := Vector2.ZERO) -> int:
	if i < 0 or i >= players.size() or not is_instance_valid(players[i]) or tools == null or n <= 0:
		return 0
	var bag: Bag = tools.bag_of(i)
	n = mini(n, bag.count(item))
	if n <= 0 or not bag.take(item, n):
		return 0
	var p = players[i]
	var dir: Vector2 = p.face_dir.normalized() if p.face_dir.length() > 0.1 else Vector2.DOWN
	if way.length() > 0.1:
		dir = way.normalized()
	drop(item, n, p.global_position + dir * LET_GO * Vector2(1.0, 0.8), false, p.global_position + Vector2(0, -10))
	Sounds.play(game, "ui_put", "click", -9.0, 0.8)
	_keep()
	return n


## What moved between a character and the land is written down at once: both saves together, so nothing is in both or
## in neither.
func _keep() -> void:
	if game != null and game.has_method("save_now"):
		game.save_now()


## Once a tick: a material that did not fit comes to the first player who walks over it with room.
func tick(delta: float) -> void:
	clock += delta
	if tools == null:
		return
	for d in lying.duplicate():
		if not bool(d["walk"]) or clock < float(d["born"]):
			continue
		var best := -1
		var best_d := WALK
		for i in players.size():
			if not is_instance_valid(players[i]) or players[i].is_down:
				continue
			var gap: float = players[i].global_position.distance_to(d["at"])
			if gap <= best_d and tools.bag_of(i).room(str(d["item"])) > 0:
				best = i
				best_d = gap
		if best < 0:
			continue
		var got: int = tools.bag_of(best).add(str(d["item"]), int(d["n"]))
		if got <= 0:
			continue
		for m in mini(got, 5):
			loot.flies.append({"item": str(d["item"]), "i": best, "from": d["at"], "spot": d["at"], "t": loot.HOP, "wait": 0.04 * float(m), "mote": false})
		if got >= int(d["n"]):
			_lift(d)
		else:
			d["n"] = int(d["n"]) - got


## What lies on the land, for the world save: [{item, n, x, y, walk}].
func data() -> Array:
	var out: Array = []
	for d in lying:
		out.append({"item": str(d["item"]), "n": int(d["n"]), "x": snappedf((d["at"] as Vector2).x, 0.1), "y": snappedf((d["at"] as Vector2).y, 0.1), "walk": bool(d["walk"])})
	return out


## And back (coins never lie there); a drop that would now lie in rock is moved to the nearest open ground.
func set_data(d) -> void:
	for old in lying.duplicate():
		_lift(old)
	if not (d is Array):
		return
	for e in d:
		if not (e is Dictionary) or not (e.get("item") is String) or str(e["item"]) == "coins":
			continue
		var n := int(e.get("n", 1)) if (e.get("n", 1) is int or e.get("n", 1) is float) else 1
		if n <= 0 or not ((e.get("x") is int or e.get("x") is float) and (e.get("y") is int or e.get("y") is float)):
			continue
		if lying.size() >= MOST and bool(e.get("walk", false)):
			continue                   # (materials only: a part or a boss's thing is never lost)
		var made := drop(str(e["item"]), mini(n, 9999), Vector2(float(e["x"]), float(e["y"])), bool(e.get("walk", false)))
		if not made.is_empty():
			made["born"] = -9.0        # (it has lain there a while: no hop)


func _process(_delta: float) -> void:
	for d in lying:
		if d.has("node") and is_instance_valid(d["node"]):
			(d["node"] as Node2D).queue_redraw()


# --- How a drop looks ---------------------------------------------------------------------

## One drop, in window pixels from where it lies: the pool of light on the ground and the beam (a thing with a
## rarity), its shadow, and its picture floating a little over the ground.
func _draw_drop(n: Node2D, d: Dictionary) -> void:
	var item := str(d["item"])
	var rarity := Rarity.of(item)
	var age := clock - float(d["born"])
	if age < 0.0:
		return                         # (a tree still falling: its wood is not there yet)
	var phase := float(int(d["id"]) % 17) * 0.61
	var off := Vector2.ZERO
	if age < HOP:
		var k := clampf(age / HOP, 0.0, 1.0)
		off = (((d["from"] as Vector2) - (d["at"] as Vector2)) * (1.0 - k) + Vector2(0, -22.0 * sin(k * PI))) / PX
	n.draw_set_transform(Vector2(0, SORT_BIAS), 0.0, Vector2(PX, PX))
	var landed := age >= HOP
	var breath := 0.86 + 0.14 * sin(clock * 1.7 + phase)
	if rarity != "" and landed:
		var col: Color = Rarity.INK[rarity]
		var grow := clampf((age - HOP) / 0.35, 0.0, 1.0)      # the beam rises as the thing lands
		# The pool of light on the ground.
		_oval(n, Vector2(0, -1), 22.0, 8.0, Color(col, 0.16 * breath))
		_oval(n, Vector2(0, -1), 15.0, 5.0, Color(col, 0.26 * breath))
		_oval(n, Vector2(0, -1), 8.0, 3.0, Color(col.lightened(0.4), 0.55 * breath))
		_beam(n, col, beam_high(item) * grow, breath, phase)
	else:
		_oval(n, off * Vector2(1, 0) + Vector2(0, -1), 8.0, 3.0, Color(0.05, 0.04, 0.07, 0.4))
	# Its picture, small (`_picture`): a thing with a rarity hovers just over the foot of its beam and bobs a pixel; a
	# material lies on the ground.
	if rarity != "":
		var bob := roundf(sin(clock * 2.1 + phase)) if landed else 0.0
		_oval(n, Vector2(0, -1), clampf(_wide(item) * 0.4, 4.0, 9.0), 2.0, Color(0.05, 0.04, 0.07, 0.35))
		_picture(n, item, off + Vector2(0, -HOVER + bob))
	else:
		_picture(n, item, off, 1 if fmod(clock + phase, 1.7) < 0.14 else 0)
		# The pale glint, now and then, so that it can be found.
		var g := fmod(clock + phase, 2.2)
		if landed and g < 0.24:
			var s := 3.0 if g < 0.12 else 2.0
			var c := Vector2(5, -12)
			n.draw_rect(Rect2(c.x - s, c.y, s * 2.0 + 1.0, 1), Color(1.0, 0.97, 0.85, 0.9))
			n.draw_rect(Rect2(c.x, c.y - s, 1, s * 2.0 + 1.0), Color(1.0, 0.97, 0.85, 0.9))
	n.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


static func beam_high(item: String) -> float:
	return float(BEAM.get(Rarity.of(item), 0.0)) + BEAM_STEP * float(Accessories.grade(item) - 1)


## How a thing is drawn on the ground: {tex, size} for its small picture (Rarity.small: accessories, parts, armour),
## or {name, px, size} for a picture of the loot sheets: the one made for the ground ("drop_<it>": the Warhorn's
## pieces, the blank stones, ore, bars, hides) drawn GROUND_PX to a pixel, else the bag's own as it is. `size` is
## what it fills in our pixels. Empty if it has no picture at all.
func look_of(item: String) -> Dictionary:
	var key := Rarity.part_of(item) if Rarity.is_part(item) else item
	if _looks.has(key):
		return _looks[key]
	var got := {}
	# A ground picture made in the new look's own pixels says so ("px" in its book) and is drawn as it is, before any
	# icon made small: the Twice thread is Rattlecrown's rings exactly as his fall leaves them (version 124).
	var own := ItemArt.find("drop_" + item)
	var tex: Texture2D = null if not own.is_empty() and (own[1] as Dictionary).has("px") else Rarity.small(item)
	if tex != null:
		got = {"tex": tex, "size": tex.get_size()}
	else:
		for pair in [["drop_" + item, GROUND_PX], ["item_" + item, 1.0]]:
			var one := ItemArt.size(str(pair[0]))
			if one != Vector2.ZERO:
				var px := float((ItemArt.find(str(pair[0]))[1] as Dictionary).get("px", pair[1]))
				got = {"name": str(pair[0]), "px": px, "size": one * px}
				break
	_looks[key] = got
	return got


func _wide(item: String) -> float:
	return (look_of(item).get("size", Vector2(14, 0)) as Vector2).x


## Draws it standing on `foot` (the middle of its bottom edge).
func _picture(n: Node2D, item: String, foot: Vector2, frame := 0) -> void:
	var look := look_of(item)
	if look.is_empty():
		return
	var size: Vector2 = look["size"]
	var at := (foot - Vector2(size.x * 0.5, size.y)).floor()
	if look.has("tex"):
		n.draw_texture(look["tex"], at)
	else:
		ItemArt.draw(n, str(look["name"]), at, float(look["px"]), Color.WHITE, frame)


## The beam: a soft column of the rarity's colour rising from the thing and fading out at its top, in steps (pixel art:
## no smooth blur), with a paler core, and a few motes rising in it.
func _beam(n: Node2D, col: Color, tall: float, breath: float, phase: float) -> void:
	if tall < 4.0:
		return
	var step := 4.0
	var steps := int(tall / step)
	var core := col.lightened(0.55)
	var edge := col.darkened(0.45)
	for k in steps:
		var up := float(k) / float(steps)
		var fade := pow(1.0 - up, 1.15) * breath
		var y := -4.0 - float(k + 1) * step
		# Narrower as it rises: a wide soft foot, a thin top. A darker hem each side keeps a pale beam off pale ground.
		var wide := roundf(lerpf(10.0, 4.0, up))
		n.draw_rect(Rect2(-wide - 1.0, y, 1, step), Color(edge, 0.14 * fade))
		n.draw_rect(Rect2(wide, y, 1, step), Color(edge, 0.14 * fade))
		n.draw_rect(Rect2(-wide, y, wide * 2.0, step), Color(col, 0.2 * fade))
		var mid := roundf(lerpf(6.0, 2.0, up))
		n.draw_rect(Rect2(-mid, y, mid * 2.0, step), Color(col, 0.42 * fade))
		n.draw_rect(Rect2(-1, y, 2, step), Color(core, 0.95 * fade))
	for j in 5:
		var rise := fmod(clock * (11.0 + 2.0 * float(j)) + float(j) * tall * 0.23 + phase * 9.0, tall)
		var x := roundf(sin(clock * 1.1 + float(j) * 2.3 + phase) * 6.0)
		var big := rise < tall * 0.5
		n.draw_rect(Rect2(x, -6.0 - rise, 2 if big else 1, 2 if big else 1), Color(core, 0.85 * (1.0 - rise / tall) * breath))


## A flat oval on the ground, in rows of a pixel.
func _oval(n: Node2D, c: Vector2, rx: float, ry: float, col: Color) -> void:
	var rows := int(ry)
	for j in range(-rows, rows + 1):
		var w := roundf(rx * sqrt(maxf(1.0 - pow(float(j) / (ry + 0.5), 2.0), 0.0)))
		if w > 0.0:
			n.draw_rect(Rect2(roundf(c.x) - w, roundf(c.y) + float(j), w * 2.0, 1), col)
