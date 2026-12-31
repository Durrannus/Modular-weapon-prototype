extends Node2D
## POTIONS (the version after "getting around"): bottles filled with water, the brewing stand's four potions and what
## each does, and the moor moss one of them is brewed from.
##
## The Bible (Items doc, "Crafting, materials and potions", 15 December): short buffs only, all of them indirect, no
## damage potions. Each is brewed at the BREWING STAND from a bottle of water, heather and one special thing:
##   Swiftfoot   you walk a little faster          a hare's foot (about one rock hare in four leaves one)
##   Ironhide    hits hurt a little less           crushed granite
##   Mending     your health comes back slowly     moor moss
##   Night-eye   you see farther on the map        a ptarmigan feather
## Pip's empty bottles are filled at the water's edge or at a WELL. The stand and the well are pieces of base building
## (build_pieces.gd), made at the workbench. What the stand takes is with the other recipes (stations.gd, "brew").
##
## Moor moss is no part of how the land is made, so older worlds have it too: where it grows is worked out from the
## world's number a chunk at a time (`moss_in`), on damp ground beside water or under rock. It is gathered with the
## work button like the flowers (tools.gd), and grows back as they do (LandMap.picked).
##
## Claude's choices: every number here, how long a potion lasts, that different potions work side by side, that the
## bottle is used up, that one press fills every bottle you carry, where the moss grows, that time stands still for a
## potion while you are down. The healing potion is its own thing and keeps its own wait.
## Night-eye shows a Forge Spark's glow from farther off too: forge_sparks.gd asks `time_left`.

const Art := preload("res://scripts/art.gd")
const Bag := preload("res://scripts/highlands/bag.gd")
const BuildArt := preload("res://scripts/highlands/build_art.gd")
const Hud := preload("res://scripts/ui/hud.gd")
const ItemArt := preload("res://scripts/highlands/item_art.gd")
const LandLight := preload("res://scripts/highlands/land_light.gd")
const LandMap := preload("res://scripts/highlands/land_map.gd")
const Pieces := preload("res://scripts/highlands/build_pieces.gd")
const Plain := preload("res://scripts/ui/plain.gd")
const Sfx := preload("res://scripts/sfx.gd")
const Sounds := preload("res://scripts/sounds.gd")
const Snow := preload("res://scripts/highlands/snow.gd")

const TILE := 32.0                 # world units a tile
const PXU := Art.NEW_PX            # world units to one pixel of the pieces' pictures (40 to a tile)
const KINDS := ["swiftfoot", "ironhide", "mending", "night_eye"]
const COLOURS := {"swiftfoot": Color("fadc6a"), "ironhide": Color("c6cad8"), "mending": Color("9edc84"), "night_eye": Color("c4a4f0")}
const EMPTY := "bottle"
const FULL := "water_bottle"
const MOSS := "moor_moss"

static var LASTS := 180.0          # seconds a potion works
static var SWIFT := 0.05           # Swiftfoot: this much faster on your feet (0.10 until version 172)
static var IRON := 0.10            # Ironhide: this much off every hit, after armour
static var MEND := 0.005           # Mending: the share of full health that comes back each second
static var SIGHT := 1.5            # Night-eye: the map clears this many times as far round you
static var FOOT_CHANCE := 0.25     # how often a rock hare leaves its foot
static var MOSS_SHARE := 0.5       # of the chunks with damp ground, how many have moss
static var LAB_KIT := 0            # the lab's: 1 gives everybody each potion

const FULL_ENOUGH := 10.0          # drunk again with less than this gone, it would be wasted
const FILL_REACH := 62.0           # how near the water's edge or a well you fill a bottle
const STAND_REACH := 58.0
const MOSS_CLEAR := 14.0           # art pixels from anything else that grows or stands
const NEAR := 2                    # chunks round each player whose moss is shown

var game
var map: LandMap
var land
var tools
var players: Array = []
var left: Array = []               # a player -> {potion: seconds left}
var uses: Array = []               # a player -> what the interact button would do here: {} or {what, at, words, lift}
var hooks: Array = []              # a player -> their entry in the game's interactables
var _moss := {}                    # chunk key -> [{n, x, y}], worked out the first time it is asked for
var _shown := {}                   # chunk key -> [Sprite2D]
var _look := 0.0
var _frame := 0


func setup() -> void:
	z_index = -9                   # (on the ground, under everybody, as base building's rugs)
	BuildArt.load_art()
	if tools != null and tools.panel != null:
		tools.panel.draw.connect(_draw_buffs)


# --- What a potion does ---------------------------------------------------------------------

static func drinks(id: String) -> bool:
	return id in KINDS


func time_left(i: int, id: String) -> float:
	return float((left[i] as Dictionary).get(id, 0.0)) if i >= 0 and i < left.size() else 0.0


## How long a potion works in player i: a Forge Spark's boost at this world's forge makes it longer (forge_sparks.gd).
func lasts(i: int) -> float:
	return float(LASTS) * (float(game.sparks.lasting(i)) if game != null and "sparks" in game and game.sparks != null else 1.0)


func works(p, id: String) -> bool:
	return time_left(players.find(p), id) > 0.0


## Player i drinks one from their hand (tools.gd `use`). True if it was drunk.
func drink(i: int, id: String) -> bool:
	_room()
	if i < 0 or i >= left.size() or tools == null:
		return false
	var p = players[i]
	var h = tools.hands[i]
	if time_left(i, id) > lasts(i) - FULL_ENOUGH:
		tools._tell(p, h, "Still working", true)
		return false
	if not h.bag.take(id, 1):
		return false
	left[i][id] = lasts(i)
	p._label(Bag.name_of(id).trim_suffix(" potion").to_upper(), COLOURS[id])
	Sounds.say(p, "drink")
	h.gained[id] = tools.clock
	_sight()
	return true


## How much faster player p walks (gear.gd `pace`).
func pace(p) -> float:
	return 1.0 + (float(SWIFT) if works(p, "swiftfoot") else 0.0)


## What a hit on player p comes to (gear.gd `armoured`).
func softened(p, amount: float) -> float:
	return amount * (1.0 - clampf(float(IRON), 0.0, 1.0)) if works(p, "ironhide") else amount


## The map clears farther while anybody has Night-eye in them (the map is the whole squad's).
func _sight() -> void:
	if game == null or not ("charts" in game) or game.charts == null:
		return
	var far := false
	for i in left.size():
		far = far or time_left(i, "night_eye") > 0.0
	game.charts.sight = maxf(float(SIGHT), 1.0) if far else 1.0


func _room() -> void:
	while left.size() < players.size():
		left.append({})
		uses.append({})


func tick(delta: float) -> void:
	_room()
	_hook()
	for i in players.size():
		var p = players[i]
		uses[i] = {}
		if not is_instance_valid(p) or p.is_down:
			continue
		if int(LAB_KIT) > 0:
			for id in KINDS:
				if tools.bag_of(i).count(id) < 1:
					tools.bag_of(i).add(id, 1)
		if time_left(i, "mending") > 0.0:
			p.hp = minf(p.hp + p.max_hp * float(MEND) * delta, p.max_hp)
		for id in (left[i] as Dictionary).keys():
			left[i][id] = float(left[i][id]) - delta
			if float(left[i][id]) <= 0.0:
				left[i].erase(id)
				Sfx.play(game, "click", -14.0, 0.7)
		uses[i] = _use_for(i)
		if not uses[i].is_empty():
			hooks[i]["at"] = uses[i]["at"]
	_sight()
	_look -= delta
	if _look <= 0.0:
		_look = 0.3
		_show_moss()


# --- Filling a bottle, and the stand ----------------------------------------------------------

## The nearest open water to player i within reach (the middle of its tile, world units), or Vector2.INF.
func water_near(from: Vector2) -> Vector2:
	var t := Vector2i(floori(from.x / TILE), floori(from.y / TILE))
	var best := Vector2.INF
	for dy in range(-2, 3):
		for dx in range(-2, 3):
			if not map.inside(t.x + dx, t.y + dy) or map.kind(t.x + dx, t.y + dy) != LandMap.WATER:
				continue
			var at := (Vector2(t + Vector2i(dx, dy)) + Vector2(0.5, 0.5)) * TILE
			if from.distance_to(at) < minf(FILL_REACH, from.distance_to(best)):
				best = at
	if game != null and "streams" in game and game.streams != null:
		best = game.streams.nearer(from, best, FILL_REACH)       # (the moor's little streams: streams.gd)
	return best


func _use_for(i: int) -> Dictionary:
	var from: Vector2 = players[i].global_position
	var empties: int = tools.bag_of(i).count(EMPTY)
	var best := {}
	var best_d := INF
	if game.homes != null:
		for k in game.homes.things:
			var id := str(game.homes.things[k]["id"])
			if id != "brewing_stand" and (id != "well" or empties <= 0):
				continue
			var info: Dictionary = Pieces.PIECES[id]
			var at := Vector2(game.homes.tile_at(k)) * TILE + Vector2(float(info["foot"][0]), float(info["foot"][1]) - 8.0) * PXU
			var d := from.distance_to(at)
			if d < (STAND_REACH if id == "brewing_stand" else FILL_REACH + 12.0) and d < best_d:
				best_d = d
				best = {"what": "stand", "at": at, "words": "Use the brewing stand", "lift": 96.0} if id == "brewing_stand" else {"what": "fill", "at": at, "words": _fill_words(empties), "lift": 104.0}
	if best.is_empty() and empties > 0:
		var water := water_near(from)
		if water != Vector2.INF:
			best = {"what": "fill", "at": water, "words": _fill_words(empties), "lift": 34.0}
	return best


static func _fill_words(n: int) -> String:
	return "Fill your bottle" if n == 1 else "Fill your %d bottles" % n


## One entry for each player in the game's interactables, wherever what they could use is (as base building's).
func _hook() -> void:
	while hooks.size() < players.size():
		var i := hooks.size()
		var entry := {"at": Vector2(-99999, -99999), "radius": FILL_REACH + 14.0, "lift": 40.0, "text": "Fill your bottle",
			"can": func(who): return who == i and i < uses.size() and not uses[i].is_empty() and not game.homes._screen_open(),
			"words": func(_who): return str(uses[i].get("words", "")) if i < uses.size() else "",
			"lift_for": func(_who): return float(uses[i].get("lift", 40.0)) if i < uses.size() else 40.0,
			"use": func(who): use(who)}
		hooks.append(entry)
		game.interactables.append(entry)


func use(i: int) -> void:
	if i >= uses.size() or uses[i].is_empty():
		return
	if str(uses[i]["what"]) == "stand":
		game.stations.open(i, "brew")
	else:
		fill(i)


## Every empty bottle player i carries is filled. Returns how many.
func fill(i: int) -> int:
	var bag: Bag = tools.bag_of(i)
	var n := bag.count(EMPTY)
	if n <= 0:
		return 0
	bag.take(EMPTY, n)
	var got := bag.add(FULL, n)
	if got < n:
		bag.add(EMPTY, n - got)        # (no slot for them all: the rest stay empty, in the room they had)
	if got <= 0:
		tools._tell(players[i], tools.hands[i], "Inventory full", true)
		Sfx.play(game, "click", -10.0, 0.6)
		return 0
	tools.hands[i].gained[FULL] = tools.clock
	Sounds.say(players[i], "bottle_fill")
	return got


# --- Moor moss ------------------------------------------------------------------------------------

static func _hash(a: int, b: int, c: int) -> int:
	return Pieces.hash3(a, b, c)


## Is this open ground nobody dug, beside water or right under rock (dug or not: digging never moves the moss)?
func _damp(x: int, y: int) -> bool:
	if not map.walkable(x, y) or map.dug.has(y * LandMap.SIZE + x) or map.kind(x, y) == LandMap.FLOOR:
		return false
	for d in [[0, -1], [-1, 0], [1, 0], [0, 1]]:
		var nx: int = x + int(d[0])
		var ny: int = y + int(d[1])
		if not map.inside(nx, ny):
			return false
		if map.kind(nx, ny) == LandMap.WATER:
			return true
	return map.is_rock(x, y - 1) or map.dug.has((y - 1) * LandMap.SIZE + x)


## The moss in chunk (cx, cy): [{n, x, y (its foot, art pixels)}], none, one or two cushions.
func moss_in(cx: int, cy: int) -> Array:
	var ck := cy * LandMap.SIZE + cx
	if _moss.has(ck):
		return _moss[ck]
	var out: Array = []
	_moss[ck] = out
	var seed_ := map.seed_value
	if cx < 0 or cy < 0 or cx * LandMap.CHUNK >= LandMap.SIZE or cy * LandMap.CHUNK >= LandMap.SIZE or float(_hash(cx, cy, seed_ + 5) % 1000) >= float(MOSS_SHARE) * 1000.0:
		return out
	var spots: Array = []
	for y in range(cy * LandMap.CHUNK, (cy + 1) * LandMap.CHUNK):
		for x in range(cx * LandMap.CHUNK, (cx + 1) * LandMap.CHUNK):
			if _damp(x, y):
				spots.append([_hash(x, y, seed_ + 11), x, y])
	spots.sort()
	for s in spots.slice(0, 2):
		var x := int(s[1]) * LandMap.TILE_PX + 5 + int(s[0]) % 7
		var y := int(s[2]) * LandMap.TILE_PX + 9 + int(s[0] / 7) % 5
		if Snow.snowy_px(map, Vector2(x, y)) or not _alone(cx, cy, Vector2(x, y)):
			continue
		out.append({"n": "moss_%d" % (int(s[0] / 31) % 4), "x": x, "y": y})
	return out


func _alone(cx: int, cy: int, at: Vector2) -> bool:
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			for t in map.things_in(cx + dx, cy + dy) + map.plants_in(cx + dx, cy + dy):
				if at.distance_to(Vector2(float(t["x"]), float(t["y"]))) < MOSS_CLEAR:
					return false
	return true


## Does it still grow there (not gathered, its ground not dug or built over)?
func _grows(m: Dictionary) -> bool:
	return not map.is_picked(int(m["x"]), int(m["y"])) and open_ground(m)


## Is the ground this plant stands on still the moor's own: not laid or built over, nor one of the places' own?
func open_ground(m: Dictionary) -> bool:
	var t := Vector2i(int(m["x"]) / LandMap.TILE_PX, int(m["y"]) / LandMap.TILE_PX)
	for name in ["cairns", "fault", "pages", "stashes", "beacons", "split"]:      # (nor on the ground those keep for themselves)
		var place = game.get(name) if game != null else null
		if place != null and place.holds(t):
			return false
	var k := t.y * LandMap.SIZE + t.x
	return not map.laid.has(k) and not map.walled.has(k) and (game == null or game.homes == null or not game.homes.stands(t))


## The moss that can be gathered near `from`, for tools.gd's `plants_near`.
func moss_near(from: Vector2, reach: float) -> Array:
	var out: Array = []
	var c := from / (TILE * float(LandMap.CHUNK))
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			for m in moss_in(floori(c.x) + dx, floori(c.y) + dy):
				if (Vector2(float(m["x"]), float(m["y"])) * Art.PIXEL).distance_to(from) < reach and _grows(m):
					out.append({"n": m["n"], "x": m["x"], "y": m["y"], "class": "moss", "item": MOSS})
	return out


## Its pictures stand round the players only: made as you come, let go behind you.
func _show_moss() -> void:
	var want := {}
	for p in players:
		if not is_instance_valid(p):
			continue
		var c: Vector2 = p.global_position / (TILE * float(LandMap.CHUNK))
		for dy in range(-NEAR, NEAR + 1):
			for dx in range(-NEAR, NEAR + 1):
				want[Vector2i(floori(c.x) + dx, floori(c.y) + dy)] = true
	for c in _shown.keys():
		if not want.has(c):
			for s in _shown[c]:
				s.queue_free()
			_shown.erase(c)
	var made := 0
	for c: Vector2i in want:
		if not _shown.has(c):
			if made >= 6:
				continue                 # (the rest next time: a chunk's ground is looked over once)
			made += 1
			var all: Array = []
			for m in moss_in(c.x, c.y):
				var s := Sprite2D.new()
				s.texture = BuildArt.pic(str(m["n"]))
				s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
				s.scale = Vector2.ONE * PXU
				s.centered = false
				s.offset = Vector2(-19, -17)
				s.position = Vector2(float(m["x"]), float(m["y"])) * Art.PIXEL
				s.set_meta("moss", m)
				add_child(s)
				all.append(s)
			_shown[c] = all
		for s: Sprite2D in _shown[c]:
			s.visible = _grows(s.get_meta("moss"))


func _process(_delta: float) -> void:
	_frame += 1
	if _frame % 6 != 0 or land == null:
		return
	for c in _shown:
		for s: Sprite2D in _shown[c]:
			if s.visible:
				s.modulate = land.light_at(s.position) if LandLight.on else Color.WHITE


# --- On the screen ---------------------------------------------------------------------------------

## What works in each player, beside their bar: the potion's picture and the minutes left. In its last ten seconds it breathes.
func _draw_buffs() -> void:
	var ci: Control = tools.panel
	for i in mini(left.size(), players.size()):
		if (left[i] as Dictionary).is_empty() or not is_instance_valid(players[i]) or players[i].is_down or Hud.belt_up or (tools.fresh() and i != tools.Hud.lead()):
			continue
		var plate: Rect2 = tools.bar_plate(i)
		var fade := float(tools.hands[i].fade) if tools.fresh() else 1.0
		# (In the new look left of the bar, its first beside the first slot; in the old one over the bar's end.)
		var beside: bool = tools.fresh()
		var x := plate.position.x - 22.0 if beside else plate.end.x - 18.0
		for id in KINDS:
			var s := time_left(i, id)
			if s <= 0.0:
				continue
			var a := fade * (1.0 if s > 10.0 else 0.65 + 0.35 * cos(s * TAU * 0.5))
			var at := Vector2(x, plate.position.y + 3.0 if beside else plate.position.y - 27.0)
			ItemArt.draw(ci, "item_" + id, at, 1.0, Color(1, 1, 1, a))
			Plain.text(ci, at + Vector2(-3, 15), "%d:%02d" % [int(ceilf(s)) / 60, int(ceilf(s)) % 60], "small", Color(Plain.CREAM, a), HORIZONTAL_ALIGNMENT_CENTER, 22.0)
			x -= 24.0


# --- Saved with the character -----------------------------------------------------------------------

func data(i: int) -> Dictionary:
	var out := {}
	for id in KINDS:
		if time_left(i, id) > 0.0:
			out[id] = snappedf(time_left(i, id), 1.0)
	return {"brews": out}


func set_data(i: int, d: Dictionary) -> void:
	_room()
	left[i] = {}
	if d.get("brews") is Dictionary:
		for id in KINDS:
			var s = (d["brews"] as Dictionary).get(id)
			if (s is float or s is int) and float(s) > 0.0:
				left[i][id] = minf(float(s), float(LASTS) * 2.0)     # (a lasting boost may have made it longer)
