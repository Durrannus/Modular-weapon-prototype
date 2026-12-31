extends "res://scripts/highlands/place.gd"
## THE GOBLINS' MARKET (goblin_split.gd), at the bottom end of the line between the two gangs, across the Highlands from Hollowoak
## Forest. It belongs to nobody, asks everybody the same and never turns on you. Darren, 31 December 2026: "let's make the goblin
## market upgrade as the game goes on so the more areas you explore means more traders appear"; "so it's worth coming back now and
## again to check the market".
##
## It is a wee street: two rows of stalls, all facing you. Where each may stand is worked out once, when the goblins split, and kept by
## the world. Who has a stall is TRADERS, below: one table, so that a later land only adds its own row at the end. A trader comes while
## nobody could see it, and stays. What he sells is goblin_trade.gd's, his screen ui/stall.gd.
##
## Somebody new is SEEN, not told (no help text): his lantern burns by day too, the market's mark on the map glints until
## somebody has been to him, he calls and waves as you come near, and Pip has one line about it (goblin_split.gd `news`).
##
## Every picture is a STAND-IN (art/split/, the art thread's). Claude's choices: the street, and when somebody counts as having been
## to a stall (a few steps from its counter is enough).

const Camp := preload("res://scripts/highlands/goblin_camp.gd")
const LandLight := preload("res://scripts/highlands/land_light.gd")
const Sfx := preload("res://scripts/sfx.gd")
const Snow := preload("res://scripts/highlands/snow.gd")
const Sounds := preload("res://scripts/sounds.gd")
const Trade := preload("res://scripts/highlands/goblin_trade.gd")

## Who trades here, in the order of their pitches: the stall's picture, and how many places of which land must have been found before he
## comes ("all": every one). A later land's traders go at the END (a world keeps which pitch is whose by the order here).
const TRADERS := [
	{"id": "kegs", "stall": "stall_kegs", "land": "highlands", "places": 0},
	{"id": "maps", "stall": "stall_maps", "land": "highlands", "places": 0},
	{"id": "hides", "stall": "stall_hides", "land": "highlands", "places": 0},
	{"id": "barrel", "stall": "stall_barrel", "land": "highlands", "places": 7},
	{"id": "trinkets", "stall": "stall_trinkets", "land": "highlands", "places": "all"},
	{"id": "peddler", "stall": "stall_peddler", "land": "forest", "places": 1},
	{"id": "brewer", "stall": "stall_brewer", "land": "forest", "places": 3},
]
static var EVERYBODY := 0            # the lab: 1, all of them have come
const REACH := 62.0
const BEEN := 80.0                   # so near a stall and somebody has been to it (world units)
const THERE := 320.0                 # and so near a marked place, there
const CALLS := 300.0                 # a new trader calls out to whoever comes so near
const WAVE_FOR := 2.4                # seconds he waves
const LANTERN := 70.0                # how far a lantern's light goes (the land's pixels)

const BOX := Rect2i(-1, -1, 4, 4)     # the ground a stall wants round the tile its foot is on: a row behind, itself, two before its counter
const NEXT := 10                     # ... and the nearer of them first
const PITCHES := 10                  # stalls there is ground kept for, at most (seven come in the Highlands and the forest)
const FAR := 14                      # tiles from its middle that a stall may stand
const IN_ROW := 4                    # stalls in a row, at most
const ROWS := [5, 6, 7]              # a street: two rows this far apart, all facing you, the back row's stalls showing between the front's


## Where the stalls go round this tile, the nearest to it first: a wee street of two rows as far as the ground has room for one, the
## rest where there is room. No two on each other's ground, and nothing that could be walked to is shut off. The same for the same
## ground. `free`: may it stand here?
static func pitches(home: Vector2i, free: Callable) -> Array:
	var open := {}
	for y in range(-FAR - 3, FAR + 4):
		for x in range(-FAR - 4, FAR + 5):
			if free.call(home + Vector2i(x, y)):
				open[home + Vector2i(x, y)] = true
	var can := _reach(home, open, {})
	var out: Array = []
	var shut := {}
	var taken := {}
	var near := can.keys()
	near.sort_custom(func(a, b): return _nearer(home, a, b))
	var street := _street(home, can)
	near = near.filter(func(t): return street.any(func(o): return o.y == t.y)) + near      # (a row goes on before another begins)
	for t: Vector2i in street + near.filter(func(t): return absi(t.x - home.x) < NEXT and absi(t.y - home.y) < NEXT) + near:
		if out.size() < PITCHES and _fits(t, BOX, can, taken) and _harmless(home, t, BOX, open, shut, can.size()):
			out.append(t)
			for y in range(BOX.position.y, BOX.end.y):
				for x in range(BOX.position.x, BOX.end.x):
					taken[t + Vector2i(x, y)] = true
			for x in range(BOX.position.x, BOX.end.x):
				shut[t + Vector2i(x, 0)] = true
	return out


static func _nearer(home: Vector2i, a: Vector2i, b: Vector2i) -> bool:
	var da := (a - home).length_squared()
	var db := (b - home).length_squared()
	return da < db or da == db and (a.y < b.y or a.y == b.y and a.x < b.x)


## The street with the most stalls in it, the nearest first: the best two rows that lie ROWS apart, those of the back one between those
## of the front one where the ground allows it.
static func _street(home: Vector2i, can: Dictionary) -> Array:
	var rows := {}                   # how far below its middle -> for each way to set them out, its stalls
	for y in range(-FAR + 4, FAR - 3):
		rows[y] = []
		for shift in BOX.size.x:
			var its := range(-3, 4).map(func(k): return home + Vector2i(k * BOX.size.x + shift, y)).filter(func(t): return _fits(t, BOX, can, {}))
			its.sort_custom(func(a, b): return _nearer(home, a, b))
			rows[y].append(its.slice(0, IN_ROW))
	var best: Array = []
	var most := 0.0
	for apart: int in ROWS:
		for y in range(-FAR + 4, FAR - 3 - apart):
			for way in BOX.size.x * BOX.size.x:
				var back := way / BOX.size.x
				var front := way % BOX.size.x
				var its: Array = rows[y][back] + rows[y + apart][front]
				var worth: float = its.reduce(func(sum, t): return sum - absf(t.x - home.x) * 0.04 - absf(t.y - home.y) * 0.05, float(its.size()))
				worth += 0.5 if absi(back - front) == 2 else 0.0
				if its.size() >= 3 and worth > most:
					most = worth
					best = its
	best.sort_custom(func(a, b): return _nearer(home, a, b))
	return best


## How far from one another the first seven stand (tiles from their middle to the last of them).
static func spread(on: Array) -> float:
	var its := on.slice(0, TRADERS.size())
	var mid: Vector2 = its.reduce(func(sum, t): return sum + Vector2(t), Vector2.ZERO) / maxf(its.size(), 1.0)
	return its.reduce(func(most, t): return maxf(most, Vector2(t).distance_to(mid)), 0.0)


## Every tile the stalls on these pitches want for themselves: {tile: true}.
static func ground(on: Array) -> Dictionary:
	var out := {}
	for t: Vector2i in on:
		for y in range(BOX.position.y, BOX.end.y):
			for x in range(BOX.position.x, BOX.end.x):
				out[t + Vector2i(x, y)] = true
	return out


static func _fits(t: Vector2i, box: Rect2i, can: Dictionary, taken: Dictionary) -> bool:
	for y in range(box.position.y, box.end.y):
		for x in range(box.position.x, box.end.x):
			var o := t + Vector2i(x, y)
			if not can.has(o) or taken.has(o):
				return false
	return true


## With a stall here too, can everything still be walked to that could be?
static func _harmless(home: Vector2i, t: Vector2i, box: Rect2i, open: Dictionary, shut: Dictionary, all: int) -> bool:
	var more := shut.duplicate()
	for x in range(box.position.x, box.end.x):
		more[t + Vector2i(x, 0)] = true
	return _reach(home, open, more).size() >= all - more.size()


static func _reach(home: Vector2i, open: Dictionary, shut: Dictionary) -> Dictionary:
	var seen := {home: true}
	var todo: Array[Vector2i] = [home]
	var k := 0
	while k < todo.size():
		var at := todo[k]
		k += 1
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var to: Vector2i = at + d
			if open.has(to) and not shut.has(to) and not seen.has(to):
				seen[to] = true
				todo.append(to)
	return seen


# --- The market itself ------------------------------------------------------------------------------------

var split                            # goblin_split.gd
var camp := {}                       # its line there
var came := {}                       # who has come: id -> has somebody been to him yet?
var sold := {}                       # what was the only one of its day: a trader's id -> the day it was sold
var told: Array = []                 # places he of the maps has marked for you (tiles): they count as found once somebody has been there
var stalls := {}                     # id -> {"node", "foot" (world units), "its" (its line of the art's book), "wave" (until when he waves)}
var _called := {}                    # who has called out since somebody came near
var _lit := []                       # whose lantern burns now: by day the new ones', by night everybody's
var _t := 0.0
var _frame := -1


func setup(kept) -> void:
	var d: Dictionary = kept if kept is Dictionary else {}
	for row in TRADERS:
		if (d.get("came") if d.get("came") is Dictionary else {}).has(row["id"]):
			came[row["id"]] = bool(d["came"][row["id"]])
	for id in d.get("sold") if d.get("sold") is Dictionary else {}:
		sold[str(id)] = int(d["sold"][id])
	for t in d.get("told") if d.get("told") is Array else []:
		told.append(Vector2i(int(t[0]), int(t[1])))


func data() -> Dictionary:
	return {"came": came.duplicate(), "sold": sold.duplicate(), "told": told.map(func(t): return [t.x, t.y])}


func begin() -> void:
	body = StaticBody2D.new()
	body.collision_layer = 4         # as the land's rock (land_view.gd)
	body.collision_mask = 0
	add_child(body)
	_arrivals()
	for id in came:
		_open(id)


static func row_of(id: String) -> Dictionary:
	return TRADERS.filter(func(r): return r["id"] == id)[0]


## Is it time for him?
func due(row: Dictionary) -> bool:
	if EVERYBODY > 0:
		return true
	return split.found_in(row["land"]) >= (split.named().size() if row["places"] is String else int(row["places"]))


## Whoever is due and has not come yet comes. Who did.
func _arrivals() -> Array:
	var new := TRADERS.filter(func(r): return not came.has(r["id"]) and TRADERS.find(r) < (camp["pitches"] as Array).size() and due(r) and split.unseen(Vector2(camp["pitches"][TRADERS.find(r)]))).map(func(r): return r["id"])
	split.new_face = split.new_face or not came.is_empty() and not new.is_empty()      # (Pip has a line about him)
	for id in new:
		came[id] = false
	return new


func _open(id: String) -> void:
	var row := row_of(id)
	var its: Dictionary = Camp.things().get(row["stall"], {})
	if stalls.has(id) or its.is_empty():
		return
	var tile: Vector2i = camp["pitches"][TRADERS.find(row)]
	var foot := (Vector2(tile) + Vector2(0.5, 0.6)) * TILE
	stalls[id] = {"foot": foot, "its": its, "wave": -1.0}
	stalls[id]["node"] = _stand(foot, func(ci): _draw_stall(ci, id))
	var box: Array = its["solid"]
	_solid(foot + Vector2(box[0], box[1]) * PX, Vector2(box[2], box[3]) * PX)
	for x in range(BOX.position.x, BOX.end.x - (0 if float(box[2]) > 95.0 else 1)):
		_block(tile + Vector2i(x, 0))
	var goods = Trade.of(self, id)
	_use(foot + Vector2(0, 14), REACH, 74.0, "Trade", func(_i): return minding(), func(i): split.stall.open_at(goods, i))


## Nobody of the market is fighting, and not all of them are dead.
func minding() -> bool:
	var i: int = camp["band"]
	var foes = split.foes
	return i >= 0 and not (foes.packs.has(i) and foes.packs[i].alert) and (foes.fallen.get(i, {}) as Dictionary).size() < (foes.plan[i]["members"] as Array).size()


## Is there anybody here nobody has been to yet?
func anybody_new() -> bool:
	return came.values().has(false)


## Is this tile the market's: a stall's ground, or kept for one that has still to come?
func holds(t: Vector2i) -> bool:
	return ground(camp["pitches"]).has(t)


## Twice a second (goblin_split.gd).
func look() -> void:
	told = told.filter(func(t): return _nearest(Vector2(t) * TILE) > THERE)
	var new := _arrivals()
	for id in new:
		_open(id)
	if not new.is_empty():
		split._marks()
		game.save_now()
	for id in stalls:
		if came[id]:
			continue
		var near := _nearest(stalls[id]["foot"])
		if near < BEEN:
			came[id] = true
			split._marks()
		elif near < CALLS and not _called.has(id) and minding():
			_called[id] = true
			_call_out(id)
		elif near > CALLS * 2.0:
			_called.erase(id)


func _call_out(id: String) -> void:
	stalls[id]["wave"] = _t + WAVE_FOR
	Sounds.say(self, "goblin_warrior_notice", 1.15, 0.0, stalls[id]["foot"])


func net_state() -> Array:
	return [came, sold, told, stalls.keys(), _called.keys()]


# --- As it is seen ----------------------------------------------------------------------------------------

func _process(delta: float) -> void:
	_t += delta
	var f := int(_t * 5.0)
	if f == _frame:
		return
	_frame = f
	_light()
	if _nearest(Vector2(camp["home"]) * TILE) < 1800.0:
		for id in stalls:
			(stalls[id]["node"] as Piece).queue_redraw()


## The lanterns: a new trader's by day too, everybody's by night.
func _light() -> void:
	var on := stalls.keys().filter(func(id): return minding() or not came[id])
	var key: Array = on.map(func(id): return [id, came[id]])
	if key == _lit:
		return
	_lit = key
	LandLight.extra = LandLight.extra.filter(func(l): return not l.has("stall"))
	for id in on:
		var at: Vector2 = stalls[id]["foot"] + Vector2(stalls[id]["its"]["light"][0], stalls[id]["its"]["light"][1]) * PX
		LandLight.extra.append({"x": at.x / 2.0, "y": at.y / 2.0, "r": LANTERN, "strength": 0.9, "fire": true, "night": bool(came[id]), "stall": id})
	if game.land != null:
		game.land.lights_changed()


func _exit_tree() -> void:
	LandLight.extra = LandLight.extra.filter(func(l): return not l.has("stall"))


func _draw_stall(n: CanvasItem, id: String) -> void:
	if not stalls.has(id):
		return
	var its: Dictionary = stalls[id]["its"]
	var name := "empty" if not minding() else ("wave" if _t < float(stalls[id]["wave"]) else "idle")
	if Snow.snowy_px(map, stalls[id]["foot"] / Art.PIXEL):
		name += "_snow"
	var row := maxi((its["rows"] as Array).find(name), 0)
	Camp.draw_thing(n, its, row, int(_t * float(its["fps"][row])) % int(its["frames"][row]), Vector2(0, SORT_BIAS))
