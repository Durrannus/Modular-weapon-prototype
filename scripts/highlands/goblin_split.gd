extends Node2D
## THE GOBLINS SPLIT (31 December 2026; the Game Bible, Highlands doc, "After he falls: the goblins split"). The first time
## Rattlecrown falls in a world his goblins fall out over who comes after him. A big brute takes one half of the map and an old
## shaman the other, each with a gang in his own colour, and at the end of the line between them, in the Scrapyard's Gatehouse, they
## trade with everybody. Darren: "The scrap yard gatehouse is the market now and from the market the world is split into two factions
## and at the other end is the entrance to hollowoak"; "if you kill more red faction than blue it
## makes them friendly vise versa"; "Faction alliance slowly lowers if you haven't killed the other factions enemies recently";
## "I don't want the highlands to be just a big area with no fighting so they would become hostile again".
##
## Who goes where is goblin_deal.gd's, how a camp looks goblin_camp.gd's, the market goblin_market.gd's, the two gangs' fights
## scenes/gangs.gd's, how one of them behaves pack.gd's (`mood`), the way to a rematch with him his_gate.gd's. HERE: that it happened; how each gang FEELS about the players, one
## number from 0 to MOST, both 0 as he falls; whose each camp is and in what mood; the two kings and who comes after them. All of it
## once a world, for everybody; a world he fell in before this was made has it as it opens.
##
## Beat a whole band and its rivals like you better by one and its own gang worse; a would-be king counts KING. A gang whose rivals
## nobody has beaten for FADE days likes you one less each dawn. Up to WARY they fight you, up to FRIENDS they stand and watch you with
## their weapons up, from there on they are friends. Two camps a side (goblin_deal.gd, "stubborn") never care either way.
##
## A camp moves, or changes its rags and its mood, only while nobody could see it. Nothing players built, dropped or stored is
## touched. The Scrapyard behind his own gate, the Old Quarry, the Watchpost and the Slinger Roost stay the old king's, as they were;
## the Gatehouse's hounds and the watch outside it are gone for good.
##
## Claude's choices: every number; that a king counts as he falls and the rest of his camp then for nothing more; that his place is
## empty until AFTER days have gone by, when another has taken it; that a band somebody of you had a hand in counts, whoever ended it.

const LandMap := preload("res://scripts/highlands/land_map.gd")
const LandLight := preload("res://scripts/highlands/land_light.gd")
const Deal := preload("res://scripts/highlands/goblin_deal.gd")
const Camp := preload("res://scripts/highlands/goblin_camp.gd")
const Market := preload("res://scripts/highlands/goblin_market.gd")
const HisGate := preload("res://scripts/highlands/his_gate.gd")
const Stall := preload("res://scripts/ui/stall.gd")

static var ON := 1                   # the lab: 0 never, 1 once he has fallen, 2 as a world opens
static var WARY := 2                 # a gang that feels this much about you is wary ...
static var FRIENDS := 4              # ... and from here on friendly
static var KING := 3                 # what a would-be king counts
static var FADE := 3                 # days
static var AFTER := 5                # days until another has taken a beaten king's place
static var MORE := 0                 # the lab: so many steps stronger than the world says
static var SEEN := {}                # the tests: a land -> how many of its places somebody has seen
const MOST := 6

const TILE := 32.0
const UNSEEN := 950.0                # nobody this near a camp as it moves or changes (world units)
const GANGS := ["brute", "shaman"]
const CHECK := 0.5
const NET_NAME := "split"
const NET_ACTS := ["buy", "sell"]

var game
var map: LandMap
var world: Node2D
var players: Array = []
var foes
var crown
var on := false
var camps: Array = []                # {pocket, side, king, stubborn, mood, rags, band (its place in foes.plan, -1 until it has one), home (tiles), there}
var feels := {"brute": 0, "shaman": 0}
var beaten := {"brute": 0, "shaman": 0}      # the day one of that gang's RIVALS was last beaten
var kings := {}                      # "brute", "shaman" -> the day he fell, while nobody has his place
var dawn := 0                        # the last day that has been reckoned with
var found := {}                      # the lands whose goblin somebody has found (a stall's id), also while there is no market yet
var said := {}                       # what Pip has told of each gang: its mood (folk.gd)
var market                           # goblin_market.gd, once it is there
var gate                             # and with it the gate behind it, Rattlecrown's own (his_gate.gd)
var stall: Stall                     # the traders' screen (ui/stall.gd)
var new_face := false                # somebody new trades there and Pip has not told of him
var _kept_market = null              # the market as the world kept it
var _kept_gate = null                # and his gate
var _hands := {}                     # a band's number -> true: one of it fell to a player since it was last whole
var _waiting: Array = []             # camps that have still to move
var _creatures: Array = []           # and groups of the moor's creatures: [its place in foes.plan, its new pocket]
var _t := 0.0


func setup(saved, relaid := false) -> void:
	stall = Stall.new()
	stall.split = self
	add_child(stall)
	var told: Dictionary = saved if saved is Dictionary else {}
	_kept_market = told.get("market")
	_kept_gate = told.get("gate")
	new_face = bool(told.get("new_face", false))
	for id in told.get("found") if told.get("found") is Array else []:
		found[str(id)] = true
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
		_open_market()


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
		camps = Deal.deal(map, plan, func(at: Vector2, r: float): return _is_clear(clear, at, r), forest_ways())["camps"]
		for c in camps:
			c["mood"] = "hostile"
			c["rags"] = Camp.rags_for(_middle(c), minf(float(map.pockets[c["pocket"]]["rx"]), float(map.pockets[c["pocket"]]["ry"])), _free)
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
	return foes.nav.is_free(t) and map.kind(t.x, t.y) != LandMap.FLOOR and not _held(t) and not (game.farm != null and game.farm.beds.has(t))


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
		if not (row is Array) or row.size() < 6 or int(row[0]) < 0 or int(row[0]) >= map.pockets.size() or not str(row[1]) in GANGS:
			return []
		out.append({"band": -1, "pocket": int(row[0]), "side": str(row[1]), "king": bool(row[2]), "stubborn": bool(row[3]), "mood": str(row[4]),
			"rags": _tiles(row[5])})
	return out


static func _tiles(rows) -> Array:
	return (rows as Array).map(func(v): return Vector2i(int(v[0]), int(v[1])))


static func _pairs(tiles: Array) -> Array:
	return tiles.map(func(t): return [t.x, t.y])


## Where players have built, laid, stored or dropped something, and what else is somebody's: {a square of eight tiles: true}.
func _built() -> Dictionary:
	var out := {}
	var add := func(x: int, y: int): out[Vector2i(x >> 3, y >> 3)] = true
	var by_key := func(k: int):
		var t := LandMap.tile(k)
		add.call(t.x, t.y)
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
		add.call(floori(d["x"] / TILE), floori(d["y"] / TILE))
	for t in game._stood_on() + (game.farm.beds.keys() if game.farm != null else []):      # (and what somebody has dug and planted)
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
		foes.plan.append({"id": foes.plan.size(), "what": "goblins", "site": "", "members": Deal.NEW_CAMP[c["side"]].duplicate(true)})
	var g: Dictionary = foes.plan[c["band"]]
	_off(c["band"])
	g.merge({"pocket": c["pocket"], "home": p["at"], "r": maxf(float(p["rx"]), float(p["ry"]))}, true)
	_fill(c)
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


## The market, in the Scrapyard's Gatehouse: whoever kept it is gone, and the watch on the ground outside, and its front bars stay up
## for good (crown.gd `peace`). Only while nobody could see it: as a rule while whoever beat him is still in his room.
func _open_market() -> void:
	if crown == null or not crown.ok() or not crown.group_of.has("gatehouse"):
		return
	var its: int = crown.group_of["gatehouse"]
	var watch: Array = range(foes.plan.size()).filter(func(i): return str(foes.plan[i].get("site", "")) == "scrapyard" and not foes.plan[i].has("room"))
	if not ([its] + watch).all(func(i): return _may_move(i, foes.plan[i]["home"])):
		return
	for i in [its] + watch:
		_off(i)
	for i in watch:
		foes.plan[i].merge({"what": "nobody", "members": []}, true)
	foes.plan[its].erase("room")
	foes.plan[its].merge({"what": "goblins", "members": Deal.MARKET.duplicate(true), "side": "trade", "mood": "friendly", "step": 0}, true)
	market = Market.new()
	market.name = "Market"
	for k in ["game", "map", "world", "players"]:
		market.set(k, get(k))
	market.split = self
	market.setup(_kept_market)
	market.found.merge(found)
	add_child(market)
	market.begin()
	gate = HisGate.new()
	gate.name = "HisGate"
	for k in ["game", "crown", "foes", "players"]:
		gate.set(k, get(k))
	gate.setup(_kept_gate)
	add_child(gate)
	gate.begin()
	foes.keep_out(Rect2(foes.yard.position.x, gate.at().y, foes.yard.size.x, foes.yard.end.y - gate.at().y))
	_marks()


## That land's goblin is found, or freed (its own code says so, as often as it likes): he has his stall, from its first day if there
## is no market yet. (On the tick, on every computer.)
func find(id: String) -> void:
	if found.has(id):
		return
	found[id] = true
	if market != null:
		market.find(id)
	game.save_now()


## Player i buys one of the things a trader has: "" it is theirs, else why not. (On both computers, on the same tick.)
func buy(i: int, whose: String, item: String) -> String:
	return market.stalls[whose]["goods"].buy(i, item) if market != null and market.stalls.has(whose) else "He's gone."


func sell(i: int, whose: String, item: String) -> String:
	return market.stalls[whose]["goods"].sell(i, item) if market != null and market.stalls.has(whose) else "He's gone."


## Who lives in a camp: a king and his, or the band as it was, and one goblin more for each step they have grown.
func _fill(c: Dictionary) -> void:
	var g: Dictionary = foes.plan[c["band"]]
	if not c.has("base"):
		c["base"] = (g["members"] as Array).duplicate(true)
	if c["king"]:
		c["base"] = (Deal.BRUTE_CAMP if c["side"] == "brute" else Deal.SHAMAN_CAMP).duplicate(true)
		if kings.has(c["side"]):
			c["base"][0] = ["goblin", false]         # (nobody has his place yet)
	c["step"] = step()
	g["step"] = c["step"]
	g["members"] = (c["base"] as Array).duplicate(true) + Deal.more(c["step"])


## How far the goblins have grown: once with the first place found in Hollowoak Forest, then with each later land's story boss
## beaten (none is made yet). Darren, 31 December 2026: "the goblins get stronger as the game goes on too". Never by days, and not
## when Rattlecrown falls: the split is change enough. The market's never grow.
func step() -> int:
	return clampi((1 if found_in("forest") > 0 else 0) + MORE, 0, 9)


## Has this land's story boss fallen? (A later land's says so itself, once there is one.)
func boss_down(boss: String) -> bool:
	return on if boss == "rattlecrown" else bool(game.boss_fell(boss)) if game.has_method("boss_fell") else false


## How many places with a name somebody has seen: of the Highlands ("highlands"), or of Hollowoak Forest ("forest": the joined land
## counts them itself, 0 until it does). One the market's goblin marked for you counts once somebody has been there.
func found_in(land: String) -> int:
	if SEEN.has(land):
		return int(SEEN[land])
	if land == "forest":
		return int(game.forest_places()) if game.has_method("forest_places") else 0
	return named().filter(func(at): return game.charts != null and game.charts.seen(int(at.x), int(at.y)) and not (market != null and market.told.has(Vector2i(at)))).size()


## Where the Highlands' places with a name are (tiles).
func named() -> Array:
	var out: Array = game.charts.PLACE_NAMES.keys().filter(func(n): return map.sites.has(n)).map(func(n): return Vector2(map.sites[n]["at"])) if game.charts != null else []
	if game.deep_plan.get("ok", false):
		out.append(Vector2(game.deep_plan["front"]))
	return out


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
	if gate != null:
		gate.tick(delta)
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
		if c.has("there") and (c["mood"] != mood_of(c) or c.has("heir") or c["step"] != step()) and _at_rest(c["band"]) and unseen(c["home"]):
			_change(c)
	if market != null:
		market.look()
	else:
		_open_market()


## A camp is in another mood from now on: other rags, other clothes, and whoever fell in it is back. And a new king has come.
func _change(c: Dictionary) -> void:
	var g: Dictionary = foes.plan[c["band"]]
	if c.has("heir"):
		c.erase("heir")
		foes.fallen.erase(c["band"])
	_fill(c)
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


## Is this tile one of theirs, or of a camp's that is still to come (nothing is built or dug there)?
func holds(t: Vector2i) -> bool:
	return camps.any(func(c): return Camp.by_a_rag(c.get("rags", []), t)) or market != null and market.holds(t)


## The two ends of the line, where the gangs leave everybody alone (tiles): the market, and the ways into Hollowoak Forest.
func quiet() -> Array:
	return [Deal.market(map), Deal.far_end(map)] + forest_ways()


## (The joined land says where they are; none until it does.)
func forest_ways() -> Array:
	return game.forest_ways() if game.has_method("forest_ways") else []


## What the map calls a camp of theirs (map_marks.gd): "" for a band that is nobody's.
func mark_of(i: int) -> String:
	for c in camps:
		if c["band"] == i and c.has("there"):
			var name := "red" if c["side"] == "brute" else "blue"
			return name + ("_king" if c["king"] and not kings.has(c["side"]) else ("" if c["mood"] == "hostile" else "_" + str(c["mood"])))
	return ""


# --- What Pip tells (folk.gd, ui/shop.gd) --------------------------------------------------------------------------------

## His line for each mood of each gang (the Bible's), and the one for a new face at the market. Not voiced.
const LINES := {
	"brute": {"hostile": "The brute's lot want your head on a spear. Red rag means run, or swing first.",
		"wary": "Brute's lot are sharpening things when your name comes up. I'd thin out a few blue rags, if I were you.",
		"friendly": "The brute's lot are calling you a friend. Don't let it go to your head, they call their rocks friends too."},
	"shaman": {"hostile": "The shaman's lot want you in a pot. Blue rag's up. Don't say I didn't tell you.",
		"wary": "Shaman's lot are muttering about you. Muttering's how it starts with them. Go knock over a few red rags.",
		"friendly": "The old shaman's lot have been burning something nice-smelling for you. That's goblin for welcome."},
}
const NEW_FACE := "Heard there's a new face at the market. Goblins talk."


## How both feel now, a line for each: the first time he speaks of it, right after the split. (Both are told of by that.)
func how_they_feel() -> Array:
	for side in GANGS:
		said[side] = mood(side)
	return GANGS.map(func(side): return LINES[side][mood(side)])


## A gang has gone cold on you since he last spoke of it, or somebody new trades at the market whom nobody has been to: his line for it, once; "" there is none. (On every computer, as he is spoken to.)
func news() -> String:
	var out := ""
	for side in GANGS:
		var now := mood(side)
		var was := str(said.get(side, "hostile"))
		said[side] = now
		if out == "" and _rank(now) < _rank(was):
			out = str(LINES[side][now])
	if out == "" and new_face:
		new_face = false
		out = NEW_FACE if market != null and market.anybody_new() else ""
	if out == "" and market != null:
		out = market.clue()
	return out


static func _rank(of: String) -> int:
	return ["hostile", "wary", "friendly"].find(of)


# --- Kept ------------------------------------------------------------------------------------------------

func world_data() -> Dictionary:
	if not on:
		return {} if found.is_empty() else {"split": {"found": found.keys()}}
	return {"split": {"found": found.keys(), "camps": camps.map(func(c): return [c["pocket"], c["side"], c["king"], c["stubborn"], c["mood"], _pairs(c["rags"])]),
		"feels": feels.duplicate(), "beaten": beaten.duplicate(), "kings": kings.duplicate(), "dawn": dawn, "said": said.duplicate(),
		"market": market.data() if market != null else _kept_market, "gate": gate.data() if gate != null else _kept_gate, "new_face": new_face}}


## Online: what must be the same on both computers.
func net_state() -> Array:
	return [on, found.keys(), feels, beaten, kings, dawn, said, _hands.keys(), _waiting.size(), _creatures.size(), new_face, market.net_state() if market != null else [], gate.net_state() if gate != null else [], camps.map(func(c): return [c["pocket"], c["band"], c["mood"], c.has("there"), c.has("heir")])]
