extends "res://scripts/highlands/place.gd"
## THE GOBLINS' MARKET (goblin_split.gd), in the Gatehouse of Rattlecrown's Scrapyard once he has fallen. It belongs to nobody, asks
## everybody the same and never turns on you. Darren, 31 December 2026: "The scrap yard gatehouse is the market now"; "let's make the
## goblin market upgrade as the game goes on so the more areas you explore means more traders appear"; "so it's worth coming back now
## and again to check the market".
##
## FIVE STALLS, ONE FOR EACH LAND (Darren, 31 December: "I only want one stand per biome so have the others empty till you find the
## hidden goblins in each biome. Some u save and some are hidden etc"; "Yes stall for each biome total"). The Highlands' is open from
## the first day, one trader with all there is of that land, and has more as you find its places (`more`). The others stand bare, and
## are nothing but wood to anybody, until that land's own goblin has been found: how is that land's own code, which then calls
## goblin_split.gd `find`.
## He comes while nobody could see it, and stays. "Each biome stall sell boss item after boss is defeated": a row's `boss`.
##
## They all face you, and the way through from the front gate to Rattlecrown's own (his_gate.gd) is between them. Nobody fights in
## here: its goblins duck from a blow and nothing hurts them (pack.gd), and nobody outside or behind the gate is after anybody in it.
## What a trader sells is goblin_trade.gd's, his screen ui/stall.gd.
##
## Somebody new, or something new he has, is SEEN, not told (no help text): his lantern burns brighter than the others, the lantern by the Scrapyard on the map
## glints until somebody has been to him, he calls and waves as you come near, and Pip has one line about it (goblin_split.gd `news`).
##
## Every picture is a STAND-IN (art/split/, the art thread's). Claude's choices: where each stall stands, how many places the day's part
## and the trinket wait for, and when somebody counts as having been to one (a few steps from its counter is enough).

const Camp := preload("res://scripts/highlands/goblin_camp.gd")
const Sfx := preload("res://scripts/sfx.gd")
const Sounds := preload("res://scripts/sounds.gd")
const Trade := preload("res://scripts/highlands/goblin_trade.gd")
const Dress := preload("res://scripts/highlands/market_dress.gd")

## The stalls, one for each land: where it stands (the Scrapyard picture's pixels, crown.gd `at`), its picture once somebody has it, and which
## of the two cuts of the empty one it is until then (`bare`; none: open from the first day). `more`: what he has later, and how many places of
## his land must have been found by then ("all": every one). `boss`: the thing that calls his land's boss back, and which boss must have fallen
## (goblin_split.gd `boss_down`). The last three lands are not made yet: their rows are only their places.
const TRADERS := [
	{"id": "highlands", "land": "highlands", "at": Vector2(660, 3472), "stall": "stall_highlands", "more": [["barrel", 7], ["trinkets", "all"]], "boss": [Trade.HORN, "rattlecrown"]},
	{"id": "hollowoak", "land": "forest", "at": Vector2(350, 3460), "stall": "stall_hollowoak", "bare": 0, "boss": []},
	{"id": "east", "land": "", "at": Vector2(920, 3432), "stall": "", "bare": 1, "boss": []},
	{"id": "front_left", "land": "", "at": Vector2(500, 3590), "stall": "", "bare": 1, "boss": []},
	{"id": "front_right", "land": "", "at": Vector2(1000, 3590), "stall": "", "bare": 0, "boss": []},
]
const BARE := "stall_waiting"
## The Highlands' stall as it fills: which of its pictures shows once he has that.
const LOOKS := [["trinkets", "charms"], ["barrel", "barrel"], ["", "open"]]
## What Pip says, once, when somebody has seen a place of a land whose goblin nobody has found yet: a stall's id -> his line. (None for a
## land whose goblin is not made yet: a line about nobody would send you looking for nothing.)
static var CLUES := {"hollowoak": "Forest stall’s still empty. Heard the peddler went after mushrooms in them woods and never came back."}
static var EVERYBODY := 0            # the lab: 1, everybody there is has come, with all he can have
const REACH := 62.0
const BEEN := 80.0                   # so near a stall and somebody has been to it (world units)
const THERE := 320.0                 # and so near a marked place, there
const CALLS := 300.0                 # one with something new calls out to whoever comes so near
const WAVE_FOR := 2.4                # seconds he waves
const DUCKS := 1.2                   # ... and stays down after a blow beside his stall
const HALO := 88.0                   # how far a lantern's glow goes (world units), and how strong it is: somebody new's, anybody's
const NEW_GLOW := 0.42
const GLOW := 0.14
const GLOWS := 0.8                   # seconds from the one to the other: it never jumps
const MIDDLE := Vector2(760, 3440)   # of the Gatehouse (the Scrapyard picture's pixels)


# --- The market itself ------------------------------------------------------------------------------------

var split                            # goblin_split.gd
var rags := {}                       # its undyed rags by the way in, as a camp's (goblin_camp.gd)
var _there                           # ... that camp
var dress                            # the bunting and what stands about (market_dress.gd)
var came := {}                       # who has come (a stall's id), and what he has had since (`more`) -> has somebody been to him since?
var found := {}                      # the lands whose goblin somebody has found: a stall's id -> true
var hinted := {}                     # ... and those Pip has said his line about
var sold := {}                       # what was the only one of its day ("barrel", "trinkets") -> the day it was sold
var told: Array = []                 # places he of the maps has marked for you (tiles): they count as found once somebody has been there
var stalls := {}                     # id -> {"node", "foot" (world units), "its" (its line of the art's book), "wave" and "duck" (until when he does), "glow" (its lantern's), "goods"}
var bare := {}                       # the empty ones: id -> {"node", "box"}
var _called := {}                    # who has called out since somebody came near
var _t := 0.0
var _frame := -1


func setup(kept) -> void:
	var d: Dictionary = kept if kept is Dictionary else {}
	var been: Dictionary = d.get("came") if d.get("came") is Dictionary else {}
	for row in TRADERS:
		for key in keys_of(row["id"]):
			if been.has(key):
				came[key] = bool(been[key])
	for pair in [[found, d.get("found")], [hinted, d.get("hinted")]]:
		for id in pair[1] if pair[1] is Array else []:
			pair[0][str(id)] = true
	for id in d.get("sold") if d.get("sold") is Dictionary else {}:
		sold[str(id)] = int(d["sold"][id])
	for t in d.get("told") if d.get("told") is Array else []:
		told.append(Vector2i(int(t[0]), int(t[1])))
	if d.get("rags") is Array:
		rags["rags"] = split._tiles(d["rags"])


func data() -> Dictionary:
	return {"came": came.duplicate(), "found": found.keys(), "hinted": hinted.keys(), "sold": sold.duplicate(), "told": told.map(func(t): return [t.x, t.y]), "rags": split._pairs(rags["rags"])}


func begin() -> void:
	body = StaticBody2D.new()
	body.collision_layer = 4         # as the land's rock (land_view.gd)
	body.collision_mask = 0
	add_child(body)
	_hang()
	dress = Dress.new()
	dress.name = "MarketDress"
	for k in ["game", "map", "world", "players"]:
		dress.set(k, get(k))
	dress.market = self
	add_child(dress)
	dress.begin()
	_arrivals()
	for row in TRADERS:
		if came.has(row["id"]):
			_open(row["id"])
		else:
			_leave_bare(row)
	dress.hang()


## Its rags stand on the open ground before the Scrapyard's gate, where the old king's watch stood.
func _hang() -> void:
	var out: Vector2 = split.crown.mouth() / TILE
	if not rags.has("rags"):
		rags["rags"] = Camp.rags_for(Vector2i(out), 5.0, split._free).slice(0, 2)
	rags.merge({"side": "trade", "mood": "friendly", "home": out})
	_there = Camp.new()
	_there.name = "MarketRags"
	for k in ["game", "map", "world", "players", "split"]:
		_there.set(k, get(k))
	_there.camp = rags
	add_child(_there)
	_there.begin()


## Where a trader's stall stands (world units).
func foot_of(row: Dictionary) -> Vector2:
	return split.crown.at(row["at"])


static func row_of(id: String) -> Dictionary:
	return TRADERS.filter(func(r): return r["id"] == id)[0]


## What `came` keeps of one stall: himself, and what he has later.
static func keys_of(id: String) -> Array:
	return [id] + row_of(id).get("more", []).map(func(m): return m[0])


## That land's goblin has been found, or freed: he has his stall from the next time nobody is looking. (goblin_split.gd `find`, which keeps it.)
func find(id: String) -> void:
	found[id] = true


## Has he a stall here to come to, and is he free to come?
func is_found(row: Dictionary) -> bool:
	return row["stall"] != "" and (not row.has("bare") or found.has(row["id"]) or EVERYBODY > 0)


## What of his is due by now: himself, and whatever his land's places have brought him.
func due(row: Dictionary) -> Array:
	if not is_found(row):
		return []
	return [row["id"]] + row.get("more", []).filter(func(m): return EVERYBODY > 0 or split.found_in(row["land"]) >= (split.named().size() if m[1] is String else int(m[1]))).map(func(m): return m[0])


## Whatever is due and has not come yet comes, while nobody could see it. Whose stalls that changes.
func _arrivals() -> Array:
	var new := TRADERS.filter(func(r): return due(r).any(func(k): return not came.has(k)) and split.unseen(foot_of(r) / TILE))
	split.new_face = split.new_face or not came.is_empty() and new.any(func(r): return not came.has(r["id"]))      # (Pip has a line about him)
	for row in new:
		for key in due(row):
			came[key] = came.get(key, false)
	return new.map(func(r): return r["id"])


## Somebody has this stall now, or something more lies on it.
func _open(id: String) -> void:
	var row := row_of(id)
	var its: Dictionary = Camp.things().get(row["stall"], {}).duplicate()
	if its.is_empty():
		return
	if its.has("files"):
		its["file"] = its["files"][LOOKS.filter(func(l): return l[0] == "" or came.has(l[0]))[0][1]]
	if stalls.has(id):
		stalls[id]["its"] = its
		return
	if bare.has(id):
		bare[id]["node"].queue_free()
		bare[id]["box"].queue_free()
		bare.erase(id)
	var foot := foot_of(row)
	stalls[id] = {"foot": foot, "its": its, "wave": -1.0, "duck": -1.0, "glow": 0.0}
	stalls[id]["node"] = _stand(foot, func(ci): _draw_stall(ci, id), true)
	_stop(foot, its)
	var goods = Trade.of(self, id)
	_use(foot + Vector2(0, 14), REACH, 74.0, "Trade", func(_i): return true, func(i): split.stall.open_at(goods, i))


## A stall nobody has: bare wood in your way, with nothing to use and no light.
func _leave_bare(row: Dictionary) -> void:
	var its: Dictionary = Camp.things().get(BARE, {})
	var foot := foot_of(row)
	bare[row["id"]] = {"node": _stand(foot, func(ci): _draw_bare(ci, its, row["bare"]), true), "box": _stop(foot, its)}


## Nobody walks through it, and nobody is sent through it.
func _stop(foot: Vector2, its: Dictionary) -> CollisionShape2D:
	var box: Array = its["solid"]
	var ground := Rect2(foot + Vector2(box[0], box[1]) * PX, Vector2(box[2], box[3]) * PX)
	for t in Dress.tiles_under(ground):
		_block(t)
	return _solid(ground.position, ground.size)


## Has this trader something nobody has been to him for yet (himself, the first time)?
func is_new(id: String) -> bool:
	return keys_of(id).any(func(k): return came.get(k, true) == false)


## Pip's line about somebody still to be found, once for each; "" there is none. (On every computer, as he is spoken to.)
func clue() -> String:
	for row in TRADERS:
		var id: String = row["id"]
		if CLUES.has(id) and not hinted.has(id) and not is_found(row) and split.found_in(row["land"]) > 0:
			hinted[id] = true
			return str(CLUES[id])
	return ""


## Is there anything here nobody has been to yet?
func anybody_new() -> bool:
	return came.values().has(false)


## Is this tile one of its rags'? (Nothing is built in the Scrapyard.)
func holds(t: Vector2i) -> bool:
	return _there.holds(t)


## Twice a second (goblin_split.gd).
func look() -> void:
	told = told.filter(func(t): return _nearest(Vector2(t) * TILE) > THERE)
	var new := _arrivals()
	for id in new:
		_open(id)
	if not new.is_empty():
		dress.hang()
		split._marks()
		game.save_now()
	for id in stalls:
		if not is_new(id):
			continue
		var near := _nearest(stalls[id]["foot"])
		if near < BEEN:
			for key in keys_of(id):
				if came.has(key):
					came[key] = true
			_called.erase(id)
			split._marks()
		elif near < CALLS and not _called.has(id):
			_called[id] = true
			_call_out(id)
		elif near > CALLS * 2.0:
			_called.erase(id)


func _call_out(id: String) -> void:
	stalls[id]["wave"] = _t + WAVE_FOR
	var foot: Vector2 = stalls[id]["foot"]
	Sounds.say(self, "goblin_warrior_notice", 1.15, 0.0, foot)


func net_state() -> Array:
	return [came, found, hinted, sold, told, stalls.keys(), _called.keys()]


# --- As it is seen ----------------------------------------------------------------------------------------

func _process(delta: float) -> void:
	_t += delta
	var f := int(_t * 10.0)
	if f == _frame:
		return
	_frame = f
	if _nearest(split.crown.at(MIDDLE)) > 1800.0:
		return
	for id in stalls:
		var its: Dictionary = stalls[id]
		its["glow"] = move_toward(its["glow"], NEW_GLOW if is_new(id) else GLOW, 0.1 * (NEW_GLOW - GLOW) / GLOWS)
		if players.any(func(p): return is_instance_valid(p) and p.current_step >= 0 and p.global_position.distance_to(its["foot"]) < REACH + 30.0):
			its["duck"] = _t + DUCKS
		(its["node"] as Piece).queue_redraw()


static var _halo: GradientTexture2D


## A lantern's glow: from its middle out to nothing.
static func halo() -> Texture2D:
	if _halo == null:
		_halo = GradientTexture2D.new()
		_halo.fill = GradientTexture2D.FILL_RADIAL
		_halo.fill_from = Vector2(0.5, 0.5)
		_halo.fill_to = Vector2(1.0, 0.5)
		_halo.gradient = Gradient.new()
		_halo.gradient.offsets = PackedFloat32Array([0.0, 0.25, 0.6, 1.0])
		_halo.gradient.colors = PackedColorArray([Color(1, 0.76, 0.45, 1), Color(1, 0.7, 0.38, 0.55), Color(1, 0.62, 0.3, 0.14), Color(1, 0.6, 0.3, 0)])
	return _halo


func _draw_stall(n: CanvasItem, id: String) -> void:
	if not stalls.has(id):
		return
	var its: Dictionary = stalls[id]["its"]
	var name := "empty" if _t < float(stalls[id]["duck"]) else ("wave" if _t < float(stalls[id]["wave"]) else "idle")
	var row := maxi((its["rows"] as Array).find(name), 0)
	var foot := Vector2(0, SORT_BIAS)
	_shade(n, its, foot)
	Camp.draw_thing(n, its, row, int(_t * float(its["fps"][row])) % int(its["frames"][row]), foot)
	var at := foot + Vector2(its["light"][0], its["light"][1]) * PX
	n.draw_texture_rect(halo(), Rect2(at - Vector2.ONE * HALO, Vector2.ONE * HALO * 2.0), false, Color(1, 1, 1, float(stalls[id]["glow"]) * (1.0 + 0.06 * sin(_t * 2.1 + foot.x))))


func _draw_bare(n: CanvasItem, its: Dictionary, cut: int) -> void:
	_shade(n, its, Vector2(0, SORT_BIAS))
	Camp.draw_thing(n, its, 0, cut, Vector2(0, SORT_BIAS))


## A stall's shadow on the ground.
func _shade(n: CanvasItem, its: Dictionary, foot: Vector2) -> void:
	var box: Array = its["solid"]
	_oval(n, foot + Vector2(float(box[0]) + float(box[2]) * 0.5, float(box[1]) + float(box[3])) * PX, Vector2(float(box[2]) * 0.56, 7.0) * PX)
