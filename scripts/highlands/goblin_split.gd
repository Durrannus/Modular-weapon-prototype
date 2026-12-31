extends Node2D
## THE GOBLINS SPLIT (31 December 2026; the Game Bible, Highlands doc, "After he falls: the goblins split"). The first time
## Rattlecrown falls in a world his goblins fall out over who comes after him. A big brute takes one half of the map and an old
## shaman the other, each with a gang in his own colour, and at the bottom end of the line between them they trade with everybody.
## Darren: "split the factions 50/50 making the trading hub at the center of the line"; "if you kill more red faction than blue it
## makes them friendly vise versa"; "Faction alliance slowly lowers if you haven't killed the other factions enemies recently";
## "I don't want the highlands to be just a big area with no fighting so they would become hostile again".
##
## Who goes where is goblin_deal.gd's, how a camp looks goblin_camp.gd's, the market goblin_market.gd's, the two gangs' fights
## scenes/gangs.gd's, how one of them behaves pack.gd's (`mood`). HERE: that it happened; how each gang FEELS about the players, one
## number from 0 to MOST, both 0 as he falls; whose each camp is and in what mood; the two kings and who comes after them. All of it
## once a world, for everybody; a world he fell in before this was made has it as it opens.
##
## Beat a whole band and its rivals like you better by one and its own gang worse; a would-be king counts KING. A gang whose rivals
## nobody has beaten for FADE days likes you one less each dawn. Up to WARY they fight you, up to FRIENDS they stand and watch you with
## their weapons up, from there on they are friends. Two camps a side (goblin_deal.gd, "stubborn") never care either way.
##
## A camp moves, or changes its rags and its mood, only while nobody could see it. Nothing players built, dropped or stored is
## touched. The Scrapyard, the Old Quarry, the Watchpost and the Slinger Roost stay the old king's, as they were.
##
## Claude's choices: every number; that a king counts as he falls and the rest of his camp then for nothing more; that his place is
## empty until AFTER days have gone by, when another has taken it; that a band somebody of you had a hand in counts, whoever ended it.

const LandMap := preload("res://scripts/highlands/land_map.gd")
const LandLight := preload("res://scripts/highlands/land_light.gd")
const Deal := preload("res://scripts/highlands/goblin_deal.gd")
const Camp := preload("res://scripts/highlands/goblin_camp.gd")
const Market := preload("res://scripts/highlands/goblin_market.gd")

static var ON := 1                   # the lab: 0 never, 1 once he has fallen, 2 as a world opens
static var WARY := 2                 # a gang that feels this much about you is wary ...
static var FRIENDS := 4              # ... and from here on friendly
static var KING := 3                 # what a would-be king counts
static var FADE := 3                 # days
static var AFTER := 5                # days until another has taken a beaten king's place
const MOST := 6

const TILE := 32.0
const UNSEEN := 950.0                # nobody this near a camp as it moves or changes (world units)
const GANGS := ["brute", "shaman"]
const CHECK := 0.5

var game
var map: LandMap
var world: Node2D
var players: Array = []
var foes
var crown
var on := false
var camps: Array = []                # {pocket, side, king, stubborn, pitches, mood, rags, band (its place in foes.plan, -1 until it has one), home (tiles), there}
var feels := {"brute": 0, "shaman": 0}
var beaten := {"brute": 0, "shaman": 0}      # the day one of that gang's RIVALS was last beaten
var kings := {}                      # "brute", "shaman" -> the day he fell, while nobody has his place
var dawn := 0                        # the last day that has been reckoned with
var said := {}                       # what Pip has told of each gang: its mood (folk.gd)
var _hands := {}                     # a band's number -> true: one of it fell to a player since it was last whole
var _waiting: Array = []             # camps that have still to move
var _creatures: Array = []           # and groups of the moor's creatures: [its place in foes.plan, its new pocket]
var _t := 0.0


func setup(saved, relaid := false) -> void:
	var told: Dictionary = saved if saved is Dictionary else {}
	for side in GANGS:
		feels[side] = clampi(int(_of(told, "feels", side, 0)), 0, MOST)
		beaten[side] = int(_of(told, "beaten", side, day()))
		var fell_on := int(_of(told, "kings", side, -1))
		if fell_on >= 0:
			kings[side] = fell_on
		var word := str(_of(told, "said", side, ""))
		if word != "":
			said[side] = word
	dawn = int(told.get("dawn", day()))
	if ON == 2 or ON == 1 and crown != null and int(crown.beaten) > 0:
		begin(told.get("camps") if not relaid else null)
		while not _waiting.is_empty():       # (nobody is looking yet)
			_arrive(_waiting.pop_front())
		for row in _creatures:
			_shift(row)
		_creatures.clear()


static func _of(told: Dictionary, what: String, side: String, other_: Variant) -> Variant:
	var row = told.get(what)
	return row.get(side, other_) if row is Dictionary else other_


# --- Who lives where -------------------------------------------------------------------------

func begin(saved = null) -> void:
	on = true
	camps = _read(saved)
	var plan: Array = foes.plan
	if camps.is_empty():
		dawn = day()
		var clear := _built()
		camps = Deal.deal(map, plan, func(at: Vector2, r: float): return _is_clear(clear, at, r), _free)["camps"]
		for c in camps:
			c["mood"] = "hostile"
			c["rags"] = Camp.rags_for(_middle(c), minf(float(map.pockets[c["pocket"]]["rx"]), float(map.pockets[c["pocket"]]["ry"])), _free, Market.ground(c["pitches"]))
		for side in GANGS:
			beaten[side] = dawn
	else:
		Deal.settle(map, plan, camps, Deal.bands(plan))
	for c in camps:
		c["home"] = Vector2(map.pockets[c["pocket"]]["at"])
	_creatures = Deal.moved(map, plan, camps)
	_waiting = camps.duplicate()


## The open tile a camp is round.
func _middle(c: Dictionary) -> Vector2i:
	return foes.nav.nearest_free(Vector2i((map.pockets[c["pocket"]]["at"] as Vector2).floor()), 6)


func _free(t: Vector2i) -> bool:
	return foes.nav.is_free(t) and map.kind(t.x, t.y) != LandMap.FLOOR and not _held(t)


## Is this tile some place's own ground?
func _held(t: Vector2i) -> bool:
	for name in ["cairns", "fault", "pages", "stashes", "sparks", "deep", "sites", "streams", "errands", "beacons", "cracks"]:
		var place = game.get(name)
		if place != null and place.holds(t):
			return true
	return false


## The camps as the world kept them, or none.
func _read(saved) -> Array:
	var out: Array = []
	for row in saved if saved is Array else []:
		if not (row is Array) or row.size() < 7 or int(row[0]) < 0 or int(row[0]) >= map.pockets.size() or not str(row[1]) in ["trade"] + GANGS:
			return []
		out.append({"band": -1, "pocket": int(row[0]), "side": str(row[1]), "king": bool(row[2]), "stubborn": bool(row[3]), "mood": str(row[4]),
			"rags": _tiles(row[5]), "pitches": _tiles(row[6])})
	return out


static func _tiles(rows) -> Array:
	return (rows as Array).map(func(v): return Vector2i(int(v[0]), int(v[1])))


static func _pairs(tiles: Array) -> Array:
	return tiles.map(func(t): return [t.x, t.y])


## Where players have built, laid, stored or dropped something, and what else is somebody's: {a square of eight tiles: true}.
func _built() -> Dictionary:
	var out := {}
	var add := func(x: int, y: int): out[Vector2i(x >> 3, y >> 3)] = true
	var by_key := func(k: int): add.call(k % LandMap.SIZE, k / LandMap.SIZE)
	var homes = game.homes
	if homes != null:
		for built: Dictionary in [homes.walls, homes.clads, homes.doors, homes.things, homes.benches, homes.tops]:
			for k in built:
				by_key.call(int(k))
		for k in homes.torches:              # (a torch's number is its wall's times four, and its side)
			by_key.call(int(k) / 4)
	for k in map.laid:
		by_key.call(int(k))
	for c in game.loot.chests:
		if c.get("tile") is Vector2i:
			add.call(c["tile"].x, c["tile"].y)
	for d in game.loot.drops.data():
		add.call(int(d["x"] / TILE), int(d["y"] / TILE))
	for t in game._stood_on():
		add.call(t.x, t.y)
	return out


static func _is_clear(built: Dictionary, at: Vector2, r: float) -> bool:
	var a := Vector2i(at - Vector2(r, r)) - Vector2i(2, 2)
	var b := Vector2i(at + Vector2(r, r)) + Vector2i(2, 2)
	for y in range(a.y >> 3, (b.y >> 3) + 1):
		for x in range(a.x >> 3, (b.x >> 3) + 1):
			if built.has(Vector2i(x, y)):
				return false
	return true


## A camp is where it is to be: its band's line in the plan of who lives where says so from now on.
func _arrive(c: Dictionary) -> void:
	var p: Dictionary = map.pockets[c["pocket"]]
	if c["band"] < 0:
		c["band"] = foes.plan.size()
		foes.plan.append({"id": foes.plan.size(), "what": "goblins", "site": "", "members": Deal.NEW_CAMP.get(c["side"], Deal.MARKET).duplicate(true)})
	var g: Dictionary = foes.plan[c["band"]]
	_off(c["band"])
	g.merge({"pocket": c["pocket"], "home": p["at"], "r": maxf(float(p["rx"]), float(p["ry"]))}, true)
	if c["king"]:
		g["members"] = (Deal.BRUTE_CAMP if c["side"] == "brute" else Deal.SHAMAN_CAMP).duplicate(true)
		if kings.has(c["side"]):
			g["members"][0] = ["goblin", false]      # (nobody has his place yet)
	c["mood"] = mood_of(c)
	g["side"] = c["side"]
	g["mood"] = c["mood"]
	var place := Camp.new()
	place.name = "Camp%d" % camps.find(c)
	for k in ["game", "map", "world", "players"]:
		place.set(k, get(k))
	place.split = self
	place.camp = c
	add_child(place)
	place.begin()
	c["there"] = place
	_marks(c)


func _shift(row: Array) -> void:
	var p: Dictionary = map.pockets[row[1]]
	_off(row[0])
	foes.plan[row[0]].merge({"pocket": row[1], "home": p["at"], "r": maxf(float(p["rx"]), float(p["ry"]))}, true)


## A group is taken off the land and begins afresh.
func _off(i: int) -> void:
	if foes.packs.has(i):
		foes._sleep(i)
	foes.fallen.erase(i)
	foes.quiet.erase(i)
	_hands.erase(i)


## Could a group move to that place now: is nobody near where it is or where it goes, and is it in no fight?
func _may_move(i: int, to: Vector2) -> bool:
	return _at_rest(i) and unseen(to) and (i < 0 or unseen(foes.plan[i]["home"]))


func _at_rest(i: int) -> bool:
	return not (foes.packs.has(i) and foes.packs[i].alert)


func unseen(at: Vector2) -> bool:
	return players.all(func(p): return not is_instance_valid(p) or p.global_position.distance_to(at * TILE) > UNSEEN)


# --- How they feel ---------------------------------------------------------------------------

static func rival(side: String) -> String:
	return "shaman" if side == "brute" else "brute"


## How a gang is towards the players: "hostile", "wary" or "friendly".
func mood(side: String) -> String:
	var n := int(feels.get(side, 0))
	return "friendly" if n >= FRIENDS else ("wary" if n >= WARY else "hostile")


## And one of its camps: what it will be as soon as nobody sees it change (`c["mood"]` is what it is).
func mood_of(c: Dictionary) -> String:
	if c["side"] == "trade":
		return "friendly"
	return "hostile" if c["stubborn"] else mood(c["side"])


func _feel(side: String, by: int) -> void:
	feels[side] = clampi(int(feels[side]) + by, 0, MOST)


## One of the land's enemies was beaten, by a player's hand (foes.gd, `credit`).
func fell(e) -> void:
	var pack = e.pack
	if not on or pack == null or not pack.side in GANGS:
		return
	_hands[pack.id] = true
	if e.get("king") == true:
		_king_fell(pack.side, e)
	gone(pack)


## Is that the last of a band somebody of you had a hand in? Its rivals like you better for it. (scenes/gangs.gd asks it too, when
## the last of one falls to the other gang.)
func gone(pack) -> void:
	if not _hands.has(pack.id) or pack.living().any(func(e): return not e.summoned):
		return
	_hands.erase(pack.id)
	if pack.plan.get("counted", -1) == day():          # (his king's fall was reckoned with already)
		return
	_count(pack.side, 1)


func _count(side: String, worth: int) -> void:
	_feel(rival(side), worth)
	_feel(side, -worth)
	beaten[rival(side)] = day()


## His place stays empty for a while. What he had lies there.
func _king_fell(side: String, e) -> void:
	kings[side] = day()
	e.pack.plan["counted"] = day()
	_count(side, KING)
	game.loot.drop_part(game.loot.roll_part("hidden"), e.global_position)
	for c in camps:
		if c["king"] and c["side"] == side and c["band"] >= 0:
			foes.plan[c["band"]]["members"][0] = ["goblin", false]
	_marks()
	game.save_now()


func day() -> int:
	return floori(map.age / LandLight.day_len())


## A new day: a gang whose rivals nobody has beaten lately cools, and an empty king's place is filled.
func _dawn() -> void:
	dawn += 1
	for side in GANGS:
		if dawn - int(beaten[side]) > FADE:
			_feel(side, -1)
		if kings.has(side) and dawn - int(kings[side]) >= AFTER:
			kings.erase(side)
			for c in camps:
				if c["king"] and c["side"] == side and c["band"] >= 0:
					c["heir"] = true     # (he is there as soon as nobody sees him come: _change)


# --- The game's ticks ----------------------------------------------------------------------------------

func tick(delta: float) -> void:
	_t -= delta
	if _t > 0.0:
		return
	_t = CHECK
	if not on:
		if ON > 0 and crown != null and int(crown.beaten) > 0:
			begin()
			game.save_now()
		return
	while dawn < day():
		_dawn()
	for c in _waiting.duplicate():
		if _may_move(c["band"], c["home"]):
			_waiting.erase(c)
			_arrive(c)
	for row in _creatures.duplicate():
		var taken := _waiting.any(func(c): return c["band"] >= 0 and foes.plan[c["band"]]["pocket"] == row[1])
		if not taken and _may_move(row[0], map.pockets[row[1]]["at"]):
			_creatures.erase(row)
			_shift(row)
	for c in camps:
		if c.has("there") and (c["mood"] != mood_of(c) or c.has("heir")) and _at_rest(c["band"]) and unseen(c["home"]):
			_change(c)


## A camp is in another mood from now on: other rags, other clothes, and whoever fell in it is back. And a new king has come.
func _change(c: Dictionary) -> void:
	var g: Dictionary = foes.plan[c["band"]]
	if c.has("heir"):
		c.erase("heir")
		g["members"] = (Deal.BRUTE_CAMP if c["side"] == "brute" else Deal.SHAMAN_CAMP).duplicate(true)
		foes.fallen.erase(c["band"])
	c["mood"] = mood_of(c)
	g["mood"] = c["mood"]
	if foes.packs.has(c["band"]):
		foes._sleep(c["band"])
	c["there"].dress()
	_marks(c)


func _marks(c := {}) -> void:
	if game.charts != null:
		if not c.is_empty():
			game.charts.marks.cleared.erase(Vector2i(c["home"]))      # (nobody has beaten whoever is there now)
		game.charts.marks.afresh()


## Is this tile one of theirs (nothing is built there)?
func holds(t: Vector2i) -> bool:
	return camps.any(func(c): return c.has("there") and c["there"].holds(t))


## The goblins' market, its middle (tiles); INF: there is none.
func market_at() -> Vector2:
	for c in camps:
		if c["side"] == "trade":
			return c["home"]
	return Vector2.INF


## What the map calls a camp of theirs (map_marks.gd): "" for a band that is nobody's.
func mark_of(i: int) -> String:
	for c in camps:
		if c["band"] == i and c.has("there"):
			if c["side"] == "trade":
				return "market"
			var name := "red" if c["side"] == "brute" else "blue"
			return name + ("_king" if c["king"] and not kings.has(c["side"]) else ("" if c["mood"] == "hostile" else "_" + str(c["mood"])))
	return ""


# --- What Pip tells (folk.gd, ui/shop.gd) --------------------------------------------------------------------------------

## His line for each mood of each gang. (Claude's; not voiced.)
const LINES := {
	"brute": {"hostile": "The red lot? They'd have your boots for soup.", "wary": "The red lot are thinking about you. Don't stand too close.",
		"friendly": "The red lot like you. Big, loud and on your side."},
	"shaman": {"hostile": "The blue lot? They've a pot on, and you're going in it.", "wary": "The blue lot are watching you. Keep your hands where they can see them.",
		"friendly": "The blue lot like you. Don't ask what's in the soup."},
}


## A gang has gone cold on you since he last spoke of it: his line for it, once; "" there is none. (On every computer, as he is spoken to.)
func news() -> String:
	var out := ""
	for side in GANGS:
		var now := mood(side)
		var was := str(said.get(side, "hostile"))
		said[side] = now
		if out == "" and _rank(now) < _rank(was):
			out = str(LINES[side][now])
	return out


static func _rank(of: String) -> int:
	return ["hostile", "wary", "friendly"].find(of)


# --- Kept ------------------------------------------------------------------------------------------------

func world_data() -> Dictionary:
	if not on:
		return {}
	return {"split": {"camps": camps.map(func(c): return [c["pocket"], c["side"], c["king"], c["stubborn"], c["mood"], _pairs(c["rags"]), _pairs(c["pitches"])]),
		"feels": feels.duplicate(), "beaten": beaten.duplicate(), "kings": kings.duplicate(), "dawn": dawn, "said": said.duplicate()}}


## Online: what must be the same on both computers.
func net_state() -> Array:
	return [on, feels, beaten, kings, dawn, said, _hands.keys(), _waiting.size(), _creatures.size(), camps.map(func(c): return [c["pocket"], c["band"], c["mood"], c.has("there"), c.has("heir")])]
