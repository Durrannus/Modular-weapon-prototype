extends "res://scripts/highlands/place.gd"
## THE GOBLINS' MARKET (goblin_split.gd), in the Gatehouse of Rattlecrown's Scrapyard once he has fallen. It belongs to nobody, asks
## everybody the same and never turns on you. Darren, 31 December 2026: "The scrap yard gatehouse is the market now"; "let's make the
## goblin market upgrade as the game goes on so the more areas you explore means more traders appear"; "so it's worth coming back now
## and again to check the market".
##
## Two rows of stalls, all facing you, and the way through from the front gate to Rattlecrown's own (his_gate.gd) between them. Nobody
## fights in here: its goblins duck from a blow and nothing hurts them (pack.gd), and nobody outside or behind the gate is after
## anybody in it. Who has a stall is TRADERS, below: one table, so that a later land only adds its own row at the end. A trader comes
## while nobody could see it, and stays. What he sells is goblin_trade.gd's, his screen ui/stall.gd.
##
## Somebody new is SEEN, not told (no help text): his lantern burns brighter than the others, the lantern by the Scrapyard on the map
## glints until somebody has been to him, he calls and waves as you come near, and Pip has one line about it (goblin_split.gd `news`).
##
## Every picture is a STAND-IN (art/split/, the art thread's). Claude's choices: where each stall stands, and when somebody counts as
## having been to one (a few steps from its counter is enough).

const Camp := preload("res://scripts/highlands/goblin_camp.gd")
const Sfx := preload("res://scripts/sfx.gd")
const Sounds := preload("res://scripts/sounds.gd")
const Trade := preload("res://scripts/highlands/goblin_trade.gd")
const Dress := preload("res://scripts/highlands/market_dress.gd")

## Who trades here: his stall's picture, where it stands (the Scrapyard picture's pixels, crown.gd `at`) and how many places of which land must have been found before he
## comes ("all": every one). A later land's traders go at the END.
const TRADERS := [
	{"id": "kegs", "stall": "stall_kegs", "at": Vector2(660, 3472), "land": "highlands", "places": 0},
	{"id": "maps", "stall": "stall_maps", "at": Vector2(500, 3590), "land": "highlands", "places": 0},
	{"id": "hides", "stall": "stall_hides", "at": Vector2(920, 3432), "land": "highlands", "places": 0},
	{"id": "barrel", "stall": "stall_barrel", "at": Vector2(492, 3344), "land": "highlands", "places": 7},
	{"id": "trinkets", "stall": "stall_trinkets", "at": Vector2(1010, 3590), "land": "highlands", "places": "all"},
	{"id": "peddler", "stall": "stall_peddler", "at": Vector2(350, 3460), "land": "forest", "places": 1},
	{"id": "brewer", "stall": "stall_brewer", "at": Vector2(340, 3580), "land": "forest", "places": 3},
]
static var EVERYBODY := 0            # the lab: 1, all of them have come
const REACH := 62.0
const BEEN := 80.0                   # so near a stall and somebody has been to it (world units)
const THERE := 320.0                 # and so near a marked place, there
const CALLS := 300.0                 # a new trader calls out to whoever comes so near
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
var came := {}                       # who has come: id -> has somebody been to him yet?
var sold := {}                       # what was the only one of its day: a trader's id -> the day it was sold
var told: Array = []                 # places he of the maps has marked for you (tiles): they count as found once somebody has been there
var stalls := {}                     # id -> {"node", "foot" (world units), "its" (its line of the art's book), "wave" and "duck" (until when he does), "glow" (its lantern's), "goods"}
var _called := {}                    # who has called out since somebody came near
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
	if d.get("rags") is Array:
		rags["rags"] = split._tiles(d["rags"])


func data() -> Dictionary:
	return {"came": came.duplicate(), "sold": sold.duplicate(), "told": told.map(func(t): return [t.x, t.y]), "rags": split._pairs(rags["rags"])}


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
	for id in came:
		_open(id)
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


## Is it time for him?
func due(row: Dictionary) -> bool:
	if EVERYBODY > 0:
		return true
	return split.found_in(row["land"]) >= (split.named().size() if row["places"] is String else int(row["places"]))


## Whoever is due and has not come yet comes. Who did.
func _arrivals() -> Array:
	var new := TRADERS.filter(func(r): return not came.has(r["id"]) and due(r) and split.unseen(foot_of(r) / TILE)).map(func(r): return r["id"])
	split.new_face = split.new_face or not came.is_empty() and not new.is_empty()      # (Pip has a line about him)
	for id in new:
		came[id] = false
	return new


func _open(id: String) -> void:
	var row := row_of(id)
	var its: Dictionary = Camp.things().get(row["stall"], {})
	if stalls.has(id) or its.is_empty():
		return
	var foot := foot_of(row)
	stalls[id] = {"foot": foot, "its": its, "wave": -1.0, "duck": -1.0, "glow": 0.0}
	stalls[id]["node"] = _stand(foot, func(ci): _draw_stall(ci, id), true)
	var box: Array = its["solid"]
	var ground := Rect2(foot + Vector2(box[0], box[1]) * PX, Vector2(box[2], box[3]) * PX)
	_solid(ground.position, ground.size)
	for t in Dress.tiles_under(ground):
		_block(t)
	var goods = Trade.of(self, id)
	_use(foot + Vector2(0, 14), REACH, 74.0, "Trade", func(_i): return true, func(i): split.stall.open_at(goods, i))


## Is there anybody here nobody has been to yet?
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
		if came[id]:
			continue
		var near := _nearest(stalls[id]["foot"])
		if near < BEEN:
			came[id] = true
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
	return [came, sold, told, stalls.keys(), _called.keys()]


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
		its["glow"] = move_toward(its["glow"], GLOW if came[id] else NEW_GLOW, 0.1 * (NEW_GLOW - GLOW) / GLOWS)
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
	var box: Array = its["solid"]
	_oval(n, foot + Vector2(float(box[0]) + float(box[2]) * 0.5, float(box[1]) + float(box[3])) * PX, Vector2(float(box[2]) * 0.56, 7.0) * PX)
	Camp.draw_thing(n, its, row, int(_t * float(its["fps"][row])) % int(its["frames"][row]), foot)
	var at := foot + Vector2(its["light"][0], its["light"][1]) * PX
	n.draw_texture_rect(halo(), Rect2(at - Vector2.ONE * HALO, Vector2.ONE * HALO * 2.0), false, Color(1, 1, 1, float(stalls[id]["glow"]) * (1.0 + 0.06 * sin(_t * 2.1 + foot.x))))
