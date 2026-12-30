extends Node2D
## FORGE SPARKS (the Game Bible, Progression doc, "Core loop, Memory and Forge Sparks"): about five a world, each in a
## small open pocket buried in the rock (spark_plan.gd says where). "The spark's soft glow lights its pocket", seen
## faintly through the rock when you are close; dig in, take it, and carry it to the forge. "Whoever finds one returns
## it to the forge", it counts for the whole squad, and every player picks a lasting boost for themselves: more health,
## more mana, more arrows, or potions that last longer. Never damage, and nothing that touches a rune.
##
## What the Bible does not say, and is Claude's (all of it in the README as Claude's choices):
##   - a boost belongs to the world's forge, as Twice and the chosen runes do (Darren, 15 December, of those: "It's forge
##     unlocks so need an upgraded forge"): a character has it in this world, and whoever joins the world later may
##     choose as many as have been handed in.
##   - ARROWS: the Bible's one more arrow was for a quiver of three. Bows hold 5 to 26 by their kind now, so a boost is
##     ARROWS (a tenth) of the bow's own quiver, never less than one arrow: 1 more for a 5, 1 for a 12, 3 for a 26.
##   - the light through the rock is seen from SEEN tiles away, and comes up as you get nearer.
##   - a pocket that has been emptied keeps its ring of stones, gone cold.
##   - (version 146) a world's forge burns only as many Sparks as that world's own land has given up. One carried to
##     another world stays in your inventory there: carrying them about would have given one world more than its five.
##
## FOR OTHER SYSTEMS: `lasting(i)` is the one number to multiply a potion's (or any other buff's) time by for player i.
##
## The world's save keeps ("sparks"): where this world's Sparks lie and which are taken, how many were handed in, and what
## each character chose. Everything a pocket's digging changes is the land's own ("dug").
##
## EVERY PICTURE HERE IS A STAND-IN (art/fx/sparks.png, tools/new_art/make_sparks.py).

const Art := preload("res://scripts/art.gd")
const LandMap := preload("res://scripts/highlands/land_map.gd")
const LandLight := preload("res://scripts/highlands/land_light.gd")
const LandHelper := preload("res://scripts/highlands/land_helper.gd")
const SparkPlan := preload("res://scripts/highlands/spark_plan.gd")
const Sfx := preload("res://scripts/sfx.gd")

const PX := Art.NEW_PX               # world units to one of the pictures' pixels
const TILE := 32.0
const SORT_BIAS := 14.0              # as land_view.gd: players sort by their middle, things by their feet
const OVER_HEAD := 56.0             # the prompt over your own head, when the Spark lies in front of you (as drops.gd)
const ITEM := "forge_spark"          # what it is in the inventory (bag.gd)
const REACH := 44.0                  # how near one you stand to take it
const LIGHT := 46.0                  # map pixels its light reaches round it once its pocket is open (three tiles, near enough)
const SEEN := 8.0                    # tiles: from this near its light is seen through the rock ...
const SEEN_FULL := 3.5               # ... and from this near all of it
const SEEN_BY_NIGHT_EYE := 16.0      # (with a potion of Night-eye in you: brews.gd) from twice as far, ...
const FULL_BY_NIGHT_EYE := 9.0       # ... and all of it from this near
const FADE := 1.4                    # seconds its light takes to go once it is taken ...
const LEAVES := 0.6                  # ... and it rises out of its stones and fades in the first of them (no flash: that is a weapon's)

## The boosts, in the order the forge offers them: what each is called there.
const BOOSTS := ["health", "mana", "arrows", "lasting"]
const NAMES := {"health": "More health", "mana": "More mana", "arrows": "More arrows", "lasting": "Potions last longer"}

static var HEALTH := 0.10            # each health boost: this share of the health everybody starts with
static var MANA := 0.10              # each mana boost: this share of the mana everybody starts with
static var ARROWS := 0.10            # each arrows boost: this share of the bow's own quiver, one arrow at least
static var LASTING := 0.10           # each lasting boost: potions work this much longer

const SAYS := {
	"pocket": "A hollow in the rock, and a light in it.",
	"taken": "%s found a Forge Spark: take it to the forge",
	"full": "Your inventory is full",
	"elsewhere": "This Spark burns for another world's forge.",
	"given": "A Forge Spark at the forge: everyone may choose a lasting boost there",
	"arrive": "This world's forge has burned Forge Sparks: choose your boosts there",
}


## A node that draws what it is told to.
class Piece extends Node2D:
	var draws := Callable()
	func _draw() -> void:
		if draws.is_valid():
			draws.call(self)


## One Forge Spark's pocket.
class Spot:
	var tile := Vector2i.ZERO        # the pocket's middle
	var room: Array = []             # its tiles
	var open := false                # dug into
	var taken := false
	var at := Vector2.ZERO           # the middle of its floor (world units)
	var nest: Piece                  # the ring of stones, and the Spark in it
	var seep: Piece                  # its light through the rock while it is shut
	var glow := 0.0                  # how much of that is seen now
	var going := 0.0                 # seconds its light still has to fade


var game                             # the Highlands scene
var map: LandMap
var land                             # land_view.gd
var world: Node2D                    # the y-sorted layer everything stands in
var players: Array = []
var spots: Array = []                # [Spot]
var given := 0                       # Forge Sparks handed in at this world's forge
var boosts := {}                     # a character's id -> {boost: how many}
var told: Array = []                 # the characters who have been told there is something to choose
var clock := 0.0
var sheet: Texture2D
var book := {}


## `plan`: spark_plan.gd's. `saved`: the world save's "sparks" ({} or null: none yet). `fits`: is the land still the one
## that save was made on? If not, the Sparks nobody has taken are laid out again.
func setup(plan: Dictionary, saved = null, fits := true) -> void:
	sheet = Art.texture("fx/sparks.png")
	book = Art.json("fx/sparks.json").get("pieces", {})
	var known := _read(saved)
	var gone := known.filter(func(s): return bool(s[1])).size()
	if known.is_empty():
		for t in SparkPlan.pick(map, plan):
			_make(t, false)
	elif fits:
		var used: Array = known.map(func(s): return s[0])
		for s in known:
			var t: Vector2i = s[0]
			if not bool(s[1]) and _built_over(t):
				t = _another(plan, used)
				if t.x < 0:
					t = s[0]
				used.append(t)
			_make(t, bool(s[1]))
	else:
		for t in SparkPlan.pick(map, plan, maxi(SparkPlan.SPARKS - gone, 0)):
			_make(t, false)
		spent = gone
	_lights()


## Has a later version put a place of its own where this Spark lies buried (the Deep Quarry, version 146: older worlds have
## it too)? Its rock belongs to a sealed place now, only a bronze pickaxe breaks it, or none does (the rock a stream comes
## out of: `LandMap.keeps`). One already dug free stays.
func _built_over(tile: Vector2i) -> bool:
	if not LandMap.rocky(map.kind(tile.x, tile.y)):
		return false
	for t: Vector2i in SparkPlan.room(tile):
		if map.veil_at(t.x, t.y) >= 0 or map.is_granite(t.x, t.y) or map.fixed(t.x, t.y):
			return true
	return false


## Another of the land's places for it, one no other Spark of this world has. (-1, -1) if none is left.
func _another(plan: Dictionary, used: Array) -> Vector2i:
	for n: int in plan.get("order", []):
		var t: Vector2i = plan["spots"][n]["tile"]
		if SparkPlan.untouched(map, t) and not used.any(func(u): return Vector2(u).distance_to(Vector2(t)) < SparkPlan.APART_LEAST):
			return t
	return Vector2i(-1, -1)


var spent := 0                       # Sparks taken on this world's land before it was laid out again


func _make(tile: Vector2i, taken: bool) -> void:
	var s := Spot.new()
	s.tile = tile
	s.room = SparkPlan.room(tile)
	s.taken = taken
	s.open = not LandMap.rocky(map.kind(tile.x, tile.y))
	s.at = (Vector2(tile) + Vector2(0.5, 0.5)) * TILE
	spots.append(s)
	var k := spots.size() - 1
	if world != null:
		s.nest = Piece.new()
		s.nest.position = s.at + Vector2(0, 6.0 - SORT_BIAS)
		s.nest.draws = func(n): _draw_nest(n, k)
		world.add_child(s.nest)
		s.seep = Piece.new()
		s.seep.position = s.at
		s.seep.z_index = -9                # (on the rock, under everybody)
		s.seep.add_to_group("unlit")
		s.seep.draws = func(n): _draw_seep(n, k)
		world.add_child(s.seep)
	_show(k)
	if game != null and "interactables" in game:
		game.interactables.append({"at": s.at, "radius": REACH, "lift_for": func(i): return lift_for(k, i), "text": "Take the Forge Spark",
			"can": func(_i): return lies(k), "use": func(i): take(i, k)})


## How far over the Spark its prompt stands for player i: just over it, or, when they stand behind it (up the screen),
## over their own head, so the words never cover who reads them (as a drop's: drops.gd).
func lift_for(k: int, i: int) -> float:
	var base := 40.0
	if i < 0 or i >= players.size() or not is_instance_valid(players[i]):
		return base
	var gap: Vector2 = (spots[k].at as Vector2) - (players[i].global_position as Vector2)
	return maxf(base, gap.y + OVER_HEAD) if gap.y > 4.0 else base


## Does the Spark of spot k lie there to be taken?
func lies(k: int) -> bool:
	return spots[k].open and not spots[k].taken


func _show(k: int) -> void:
	var s: Spot = spots[k]
	if s.nest == null:
		return
	s.nest.visible = s.open
	if s.taken:
		s.nest.remove_from_group("unlit")
	else:
		s.nest.add_to_group("unlit")       # (it is lit by what lies in it)
	s.nest.queue_redraw()
	s.seep.visible = false


## A tile was dug (highlands.gd `dug_at`): if it was a pocket's, the rest of the pocket is open too.
func dug(tile: Vector2i) -> void:
	for k in spots.size():
		var s: Spot = spots[k]
		if s.open or not (tile in s.room):
			continue
		s.open = true
		var nav = game.foes.nav if game != null and "foes" in game and game.foes != null else null
		var seen := {}
		for t: Vector2i in s.room:
			if t != tile and map.dig(t.x, t.y) >= 0:
				if land != null:
					land.changed(t)
				if nav != null:
					nav.tile_changed(t)
		if game != null and "homes" in game and game.homes != null:
			game.homes.opened(s.room)           # (a wall built on the pocket's rock drops as an item)
		for t: Vector2i in s.room:
			# (Painted at once: with the land helper a whole chunk at a time, once for each the pocket reaches into.)
			var key := LandMap.chunk_key(floori(float(t.x) / LandMap.CHUNK), floori(float(t.y) / LandMap.CHUNK))
			if land != null and land.has_method("dug_now") and (not seen.has(key) or not LandHelper.quick()):
				seen[key] = true
				land.dug_now(t)
		_show(k)
		_lights()
		_say(SAYS["pocket"])
		Sfx.play(game, "rumble", -14.0, 1.4)
		Sfx.play(game, "forged", -13.0, 1.3)


## Player i takes the Spark of spot k. False if it is not there or their inventory is full.
func take(i: int, k: int) -> bool:
	if not lies(k):
		return false
	if game.tools == null or game.tools.bag_of(i).add(ITEM, 1) < 1:
		_say(SAYS["full"])
		return false
	var s: Spot = spots[k]
	s.taken = true
	s.going = FADE
	_show(k)
	_say(str(SAYS["taken"]) % ("You" if players.size() == 1 else "Player %d" % (i + 1)))
	Sfx.play(game, "pickup", -6.0, 0.9)
	Sfx.play(game, "click", -10.0, 1.6)
	_keep()
	return true


## Every tick (highlands.gd).
func tick(delta: float) -> void:
	clock += delta
	var lit := false
	for k in spots.size():
		var s: Spot = spots[k]
		if s.going > 0.0:
			var was := ceili(s.going * 10.0)
			s.going = maxf(s.going - delta, 0.0)
			if s.nest != null:
				s.nest.queue_redraw()      # (the last of it too)
			lit = lit or ceili(s.going * 10.0) != was
		if s.seep == null:
			continue
		var want := 0.0
		if not s.open:
			for i in players.size():
				if is_instance_valid(players[i]) and players[i].visible:
					var d: float = players[i].global_position.distance_to(s.at) / TILE
					var far := _sight(i)
					want = maxf(want, smoothstep(far, FULL_BY_NIGHT_EYE if far > SEEN else SEEN_FULL, d))
		s.glow = move_toward(s.glow, want, delta * 0.8)
		s.seep.visible = s.glow > 0.004
		if s.seep.visible:
			s.seep.modulate.a = s.glow * (0.84 + 0.16 * sin(clock * 1.3 + float(k)))
		if s.nest.visible and (not s.taken or s.going > 0.0):
			s.nest.queue_redraw()
	if lit:
		_lights()


## From how far (tiles) player i sees a Spark's light through the rock.
func _sight(i: int) -> float:
	if game != null and "brews" in game and game.brews != null and game.brews.has_method("time_left") and game.brews.time_left(i, "night_eye") > 0.0:
		return SEEN_BY_NIGHT_EYE
	return SEEN


## The light of every open pocket whose Spark lies there, or has just gone (LandLight.extra).
func _lights() -> void:
	LandLight.extra = LandLight.extra.filter(func(l): return not l.has("spark"))
	for k in spots.size():
		var s: Spot = spots[k]
		var strength := 1.0 if lies(k) else (s.going / FADE if s.open else 0.0)
		if strength > 0.0:
			LandLight.extra.append({"x": s.at.x / 2.0, "y": s.at.y / 2.0, "r": LIGHT, "strength": 0.95 * strength, "fire": true, "spark": k})
	if land != null and is_instance_valid(land) and land.has_method("lights_changed"):
		land.lights_changed()


func _exit_tree() -> void:
	LandLight.extra = LandLight.extra.filter(func(l): return not l.has("spark"))


## May nothing be built on tile t: a pocket's own floor while its Spark lies there (build.gd).
func holds(t: Vector2i) -> bool:
	return spots.any(func(s): return s.open and not s.taken and t in s.room)


# --- At the forge --------------------------------------------------------------------------------------------

## How many Forge Sparks player i carries.
func carried(i: int) -> int:
	return game.tools.bag_of(i).count(ITEM) if game != null and game.tools != null and i >= 0 and i < players.size() else 0


## How many boosts player i may still choose here.
func picks(i: int) -> int:
	var n := given
	for what in BOOSTS:
		n -= count(i, what)
	return maxi(n, 0)


## How many Sparks this forge may still take: those the land of this world has given up and nobody has handed in yet.
func owed() -> int:
	return maxi(spent + spots.filter(func(s): return s.taken).size() - given, 0)


## How many of those player i carries this forge takes. (One found in another world is not told from the others: all that
## counts is that this forge never burns more of them than its own land has given up.)
func to_hand(i: int) -> int:
	return mini(carried(i), owed())


## Is there something of player i's to see to about Sparks at the forge?
func at_forge(i: int) -> bool:
	return to_hand(i) > 0 or picks(i) > 0


## How many of this world's Sparks nobody has taken from the land yet.
func left() -> int:
	return spots.filter(func(s): return not s.taken).size()


## Player i hands a Spark in: everybody in this world, now or later, may choose one more boost. "" if it was done,
## otherwise why not.
func hand_in(i: int) -> String:
	if carried(i) <= 0:
		return "You carry no Forge Spark."
	if owed() <= 0:
		return SAYS["elsewhere"]
	game.tools.bag_of(i).take(ITEM, 1)
	given += 1
	for k in players.size():
		_tell_once(k)
	if players.size() > 1:
		_say(SAYS["given"])                # (whoever is at the forge reads it there)
	_keep()
	return ""


## Player i chooses a boost. "" if it was done, otherwise why not.
func choose(i: int, what: String) -> String:
	if not (what in BOOSTS):
		return "There is no such boost."
	if picks(i) <= 0:
		return "You have no boost to choose."
	if what == "lasting" and not potions():
		return "There are no potions yet."
	var who := _name(i)
	if not (boosts.get(who) is Dictionary):
		boosts[who] = {}
	boosts[who][what] = count(i, what) + 1
	apply(i)
	_keep()
	return ""


## The boosts the forge offers: the potions' only in a game that has potions.
func offers() -> Array:
	return BOOSTS.filter(func(b): return b != "lasting" or potions())


func potions() -> bool:
	return game != null and "brews" in game and game.brews != null


## How many of a boost player i has in this world.
func count(i: int, what: String) -> int:
	var mine = boosts.get(_name(i))
	return int((mine as Dictionary).get(what, 0)) if mine is Dictionary else 0


## Health player i has for their boosts (gear.gd `refresh`).
func health(i: int) -> float:
	return roundf(float(count(i, "health")) * HEALTH * float(players[i].MAX_HP)) if i >= 0 and i < players.size() else 0.0


## How long a potion (or any other passing help) lasts for player i, as a multiple of its own time.
func lasting(i: int) -> float:
	return 1.0 + LASTING * float(count(i, "lasting"))


## Puts what player i chose on their character.
func apply(i: int) -> void:
	if i < 0 or i >= players.size() or not is_instance_valid(players[i]):
		return
	var p = players[i]
	p.spark_mana = MANA * float(count(i, "mana"))
	p.spark_arrows = count(i, "arrows")
	p.spark_arrow_share = ARROWS
	if game != null and "gear" in game and game.gear != null:
		game.gear.refresh(i)


## Everybody playing has just arrived in the world: what they chose here is theirs again.
func arrive() -> void:
	var any := false
	for i in players.size():
		apply(i)
		if is_instance_valid(players[i]):
			players[i].hp = players[i].max_hp          # (a character comes into a world whole: gear.gd `set_kit_data`)
		if picks(i) > 0 and _tell_once(i):
			any = true
	if any and game != null and game.loot != null and game.loot.said == "":
		_say(SAYS["arrive"])


func _tell_once(i: int) -> bool:
	var who := _name(i)
	if who in told:
		return false
	told.append(who)
	return true


## What a boost is worth to player i, in words: [what one more gives, what they have].
func worth(i: int, what: String) -> Array:
	var n := count(i, what)
	var p = players[i]
	match what:
		"health":
			return ["+%d health" % roundi(HEALTH * float(p.MAX_HP)), "you have +%d" % roundi(health(i)) if n > 0 else ""]
		"mana":
			return ["+%d%% mana" % roundi(MANA * 100.0), "you have +%d%%" % roundi(MANA * 100.0 * float(n)) if n > 0 else ""]
		"arrows":
			var one: int = p.spark_each()
			return ["+%d with this bow" % one if one > 0 else "+%d%%, 1 at least" % roundi(ARROWS * 100.0), "chosen %s" % _times(n) if n > 0 else ""]
	return ["+%d%% time" % roundi(LASTING * 100.0), "you have +%d%%" % roundi(LASTING * 100.0 * float(n)) if n > 0 else ""]


static func _times(n: int) -> String:
	return "once" if n == 1 else ("twice" if n == 2 else "%d times" % n)


func _name(i: int) -> String:
	return game.loot._forge_name(i) if game != null and "loot" in game and game.loot != null else "player %d" % i


# --- What is saved -------------------------------------------------------------------------------------------

func data() -> Dictionary:
	return {"sparks": {"spots": spots.map(func(s): return [s.tile.x, s.tile.y, 1 if s.taken else 0]), "spent": spent, "given": given,
		"boosts": boosts.duplicate(true), "told": told.duplicate()}}


## Reads the save's `given`, `boosts` and `told`, and returns its spots: [[tile, taken]]. Whatever is misshapen is left out.
func _read(d) -> Array:
	var out: Array = []
	if not (d is Dictionary):
		return out
	if d.get("given") is int or d.get("given") is float:
		given = clampi(int(d["given"]), 0, 99)
	if d.get("spent") is int or d.get("spent") is float:
		spent = clampi(int(d["spent"]), 0, SparkPlan.SPARKS)
	if d.get("told") is Array:
		told = (d["told"] as Array).filter(func(w): return w is String)
	if d.get("boosts") is Dictionary:
		for who in d["boosts"]:
			if who is String and d["boosts"][who] is Dictionary:
				var mine := {}
				for what in BOOSTS:
					var n = d["boosts"][who].get(what)
					if (n is int or n is float) and int(n) > 0:
						mine[what] = clampi(int(n), 0, 99)
				boosts[who] = mine
	if d.get("spots") is Array:
		for s in d["spots"]:
			if s is Array and s.size() == 3 and (s as Array).all(func(v): return v is int or v is float):
				var t := Vector2i(int(s[0]), int(s[1]))
				if map.inside(t.x, t.y) and not out.any(func(o): return o[0] == t):
					out.append([t, int(s[2]) > 0])
	for n in spent:
		pass                         # (counted by `setup`: they are on no land any more)
	return out


func _keep() -> void:
	if game != null and game.has_method("save_now"):
		game.save_now()


func _say(text: String) -> void:
	if game != null and "loot" in game and game.loot != null:
		game.loot.say(text)


# --- The pictures --------------------------------------------------------------------------------------------

func _put(n: CanvasItem, name: String, at: Vector2, frame := 0, tint := Color.WHITE) -> void:
	var e: Dictionary = book.get(name, {})
	if sheet == null or e.is_empty():
		return
	var b: Array = e["box"]
	var w := float(b[2])
	var h := float(b[3])
	n.draw_texture_rect_region(sheet, Rect2(at - Vector2(float(e["foot"][0]), float(e["foot"][1])) * PX, Vector2(w, h) * PX),
		Rect2(float(b[0]) + w * float(posmod(frame, int(e["frames"]))), float(b[1]), w, h), tint)


func _draw_nest(n: Piece, k: int) -> void:
	var s: Spot = spots[k]
	var foot := Vector2(0, SORT_BIAS)
	if s.going > 0.0 or not s.taken:
		_put(n, "halo_spark", foot + Vector2(0, -4.0 * PX), 0, Color(1, 1, 1, (0.88 + 0.12 * sin(clock * 1.7 + float(k))) * (s.going / FADE if s.taken else 1.0)))
	_put(n, "nest_cold" if s.taken else "nest", foot)
	if s.taken and s.going > FADE - LEAVES:
		var gone := (FADE - s.going) / LEAVES
		_put(n, "spark", foot + Vector2(0, (-8.0 - roundf(14.0 * gone)) * PX), 0, Color(1, 1, 1, 1.0 - gone))
	if not s.taken:
		# It hangs a hand over the stones and rises and sinks by a pixel; its points glint now and then.
		var up := roundf(sin(clock * 1.7 + float(k)) * 1.0)
		var beat := fmod(clock * 2.4 + float(k) * 0.7, 6.0)
		_put(n, "spark", foot + Vector2(0, (-8.0 + up) * PX), int(beat) if beat < 4.0 else 0)


func _draw_seep(n: Piece, _k: int) -> void:
	_put(n, "seep", Vector2.ZERO)
