extends Node
## WHAT CAN BE DONE at Hollowoak Forest's roots, small sites and chests (Darren, 29 and 30 December 2026):
##   ancient roots   an axe strong enough goes through them, and the way stays open (forest_roots.gd lays them)
##   honey tree      its honey heals whoever takes it; the comb fills again. (Hornets come with the forest's enemies.)
##   mushroom ring   the great odd one is a gamble: quick feet and slow mending for some minutes, or poison that never kills
##   owl's roost     whatever shines, carried home. (The owl comes with the enemies, too.)
##   hollow log, hidden chests   something to take
## Everything here goes by the game's tick and its shared dice. In a world (`host`) what is used and struck is on the Highlands' own
## lists, its chests are the Highlands' (forest_life.gd), and what was cut and taken is in the world's save (forest_map.gd `changes`);
## in the lab's forest all of it is here and nothing is saved.
##
## THE ONE PLACE THAT SAYS HOW STRONG AN AXE ROOTS NEED is ROOT_AXE (Darren: "have ancient roots that need iron", "Ok can do
## this for now but I'm Gona have a think on it"): the worth of one of its blows, as tools.gd POWER has it. Iron's is 4; at 3
## a bronze axe does, at 1 any.

const Art := preload("res://scripts/art.gd")
const ForestMap := preload("res://scripts/forest/forest_map.gd")
const Net := preload("res://scripts/net/net.gd")
const Tools := preload("res://scripts/forest/forest_tools.gd")
const Trees := preload("res://scripts/forest/forest_trees.gd")
const Plain := preload("res://scripts/ui/plain.gd")
const Ills := preload("res://scripts/forest/foes/ills.gd")
const ItemArt := preload("res://scripts/highlands/item_art.gd")
const Sfx := preload("res://scripts/sfx.gd")
const Sim := preload("res://scripts/sim.gd")
const Sounds := preload("res://scripts/sounds.gd")

const TILE := 32.0
static var ROOT_AXE := 4.0            # how much a blow of an axe must be worth to cut ancient roots
static var ROOT_BLOWS := 24.0         # shoddy blows they take: three swings of an iron axe
static var LAB_AXE := 0               # the lab's: 1 gives everybody an iron axe in the forest (0: it is made, or taken from a rack: forest_yard.gd)
static var HONEY_HEALS := 0.5         # a share of full health
static var HONEY_BACK := 720.0        # seconds of play until the comb is full again (a day and a night)
static var MUSH_GOOD := 0.5           # how often the great mushroom does you good
static var MUSH_LASTS := 180.0        # seconds its good lasts
static var MUSH_PACE := 0.15          # so much faster on your feet
static var MUSH_MENDS := 0.004        # the share of full health that comes back each second
static var MUSH_POISON := 0.35        # a share of full health lost to a bad one ...
static var MUSH_ILL := 14.0           # ... over this many seconds
static var MUSH_BACK := 1440.0        # seconds of play until another has grown
const NEVER_KILLS := 0.1              # poison stops at this share of full health
const HARD := "These roots are as hard as iron."
const HARD_FOR := 4.0                 # seconds those words stay
const REACH := 54.0                   # world units from a thing you can take
const SICK := Color("9ec05a")
## What is found, each line as likely as it is long: [thing, fewest, most]. Stand-ins until the forest has things of its own.
const CHEST := [[["bronze_bar", 1, 2], ["swiftfoot", 1, 1]], [["bronze_bar", 1, 2], ["ironhide", 1, 1]], [["bronze_bar", 2, 3]], [["mending", 1, 2], ["copper_ore", 3, 5]]]
const SECRET := [[["bronze_bar", 3, 4], ["swiftfoot", 1, 2]], [["bronze_bar", 3, 4], ["mending", 1, 2]], [["bronze_bar", 2, 4], ["ironhide", 1, 2]]]
const HOARD := [[["tin_ore", 2, 4], ["copper_ore", 2, 4], ["bronze_bar", 1, 1]], [["bronze_bar", 1, 2], ["copper_ore", 2, 3]]]

var game
var map: ForestMap
var land
var solid
var tools: Tools
var ui
var host                              # the Highlands, where the forest is part of a world (null: the lab's)
var players: Array = []
var its: Array = []                   # what can be used, as the Highlands' interactables: [{at, radius, text, lift, can, use}]
var hits := {}                        # which roots -> the blows they have taken
var good: Array = []                  # each player's seconds of quick feet left ...
var ill: Array = []                   # ... and of poison
var _hard := 0.0
var _words := ""                       # ... and what they are


func setup() -> void:
	for p in players:
		good.append(0.0)
		ill.append(0.0)
	for k in map.roots.size():
		_roots(k)
	for s in map.spots:
		if s["kind"] == "chest" and host == null:
			_offer(Vector2(s["at"]) + Vector2(0.5, 0.8), "Open", 44.0, func(): return not s.has("open"), _open.bind(s))
	for q in map.small:
		var piece: Dictionary = q["stands"]
		if piece.is_empty():
			continue
		var there := func(): return not q.has("back")
		match str(q["kind"]):
			"honey":
				_offer(piece["at"] + Vector2(0, 0.4), "Take the honey", 76.0, there, _honey.bind(q))
			"ring":
				_offer(piece["at"], "Eat it", 50.0, there, _mushroom.bind(q))
			"roost":
				_offer(piece["at"], "Take", 36.0, there, _hoard.bind(q))
	for f in map.little:
		_offer(f["stands"]["at"], f["text"], 34.0, func(): return not f.has("taken"), _little.bind(f))
	(tools if host == null else host.tools).panel.draw.connect(_draw_how_you_feel)


func _offer(at: Vector2, text: String, lift: float, can: Callable, use: Callable) -> void:
	var it := {"at": at * TILE, "radius": REACH, "text": text, "lift": lift, "can": can, "use": use}
	it["can"] = func(_i): return can.call()          # (who asks makes no odds)
	if host == null:
		its.append(it)
		return
	host.interactables.append(it)


func tick(delta: float, busy: bool) -> void:
	if host != null:
		_grow_back()
		for i in players.size():
			_feel(i, delta)
		return
	_hard = maxf(_hard - delta, 0.0)
	ui.hint = _words if _hard > 0.0 else ""
	_grow_back()
	for i in players.size():
		_feel(i, delta)
		players[i].interact_ready = false
	ui.prompts.clear()
	if not busy:
		_use_what_is_near()


## How much faster player i goes for what they have eaten.
func pace(i: int) -> float:
	return 1.0 + (MUSH_PACE if good[i] > 0.0 else 0.0)


# --- Ancient roots ----------------------------------------------------------------------------------------------------------

## A line at the top of the screen for a few seconds.
func say(words: String) -> void:
	_words = words
	_hard = HARD_FOR


func _roots(k: int) -> void:
	var r: Dictionary = map.roots[k]
	var from: Vector2i = r["tiles"][0]
	var to := from
	for t: Vector2i in r.get("all", r["tiles"]):      # (the goblin's own are struck anywhere: stuck_goblin.gd)
		from = from.min(t)
		to = to.max(t)
	tools.extras.append({"box": Rect2(Vector2(from) * TILE, Vector2(to - from + Vector2i.ONE) * TILE), "tool": "axe",
		"can": func(): return not r["cut"],
		"blows": func(): return ceili(ROOT_BLOWS / maxf(ROOT_AXE, 1.0)),
		"strike": _strike.bind(k)})


func _strike(i: int, where: Vector2, worth: float, k: int) -> void:
	var r: Dictionary = map.roots[k]
	var power := float(Tools.POWER.get(tools.make_of(i, "axe"), 1.0))
	var n: Node2D = land.node_of(r["stands"])
	if power < ROOT_AXE:
		if host == null:
			say(HARD)
		elif not Net.online() or i == Net.me():
			host.loot.say(HARD)
		Sfx.play(game, "click", -6.0, 0.5)
		Sfx.play(game, "anvil", -20.0, 2.0)
		return
	hits[k] = float(hits.get(k, 0.0)) + power * worth
	Tools.lean(n, players[i].global_position)
	tools._chip(where, players[i].global_position, 7, tools._cols("wood"))
	tools._play("burst_wood", where)
	tools._sound("wood")
	if hits[k] < ROOT_BLOWS - 0.001:
		return
	map.cut_roots(k)
	land.restand(r["stands"])
	for t: Vector2i in r["tiles"]:
		land.changed(t)
		game.foes.nav.tile_changed(t)
		var at := (Vector2(t) + Vector2(0.5, 0.5)) * TILE
		tools._play("burst_wood", at)
		tools._burst(at, 6, tools._cols("wood"))
		tools._dust(at)
	Sfx.play(game, "slam", -11.0, 1.1)
	Sfx.play(game, "thud", -6.0, 0.7)
	players[i].shake = maxf(players[i].shake, 3.0)


# --- What is taken ------------------------------------------------------------------------------------------------------------

func _open(i: int, s: Dictionary) -> void:
	s["open"] = true
	s["stands"]["piece"] = "chest_open"
	land.restand(s["stands"])
	Sounds.play(game, "chest_open", "click", -6.0, 0.6)
	Sfx.play(game, "pickup", -8.0, 0.9)
	_give(i, SECRET if s["where"] == "secret" else CHEST, s["stands"]["at"] * TILE)


func _hoard(i: int, q: Dictionary) -> void:
	_taken(q, ForestMap.NEVER)
	Sounds.play(game, "pick_up", "pickup", -8.0, 1.3)
	_give(i, HOARD, q["stands"]["at"] * TILE)


## One of the small things in the glades: what it holds is its own (forest_little.gd), and it stays taken.
func _little(i: int, f: Dictionary) -> void:
	map.take_little(f)
	land.restand(f["stands"])
	land.changed(Vector2i(f["at"]))
	game.foes.nav.tile_changed(Vector2i(f["at"]))
	Sfx.play(game, "click", -8.0, 0.7)
	Sounds.play(game, "pick_up", "pickup", -9.0, 1.1)
	_fly_out(i, f["holds"], f["stands"]["at"] * TILE)


## One of these lots, by the game's dice: into the pack of whoever took it, and seen to fly there.
func _give(i: int, lots: Array, at: Vector2) -> void:
	_fly_out(i, lots[Sim.rng.randi() % lots.size()].map(func(e): return [e[0], Sim.rng.randi_range(e[1], e[2])]), at)


func _fly_out(i: int, what: Array, at: Vector2) -> void:
	var n := 0
	for e: Array in what:
		if e[0] == "coins":
			host.loot.give(i, "coins", e[1], at, 0.1)
			continue
		var got := tools.won(i, e[0], e[1], at)
		for k in got:
			tools.flies.append({"from": at + Vector2(0, -8), "spot": at + Vector2(-18 + 12 * (n % 4), 14 + 5 * (n % 2)), "i": i, "t": 0.0, "wait": 0.2 + 0.08 * n, "item": e[0]})
			n += 1


## Taken: the piece shows it. `back` seconds of play from now it is there again, once nobody is looking.
func _taken(q: Dictionary, back: float) -> void:
	map.empty(q, map.age + back)
	land.restand(q["stands"])


func _grow_back() -> void:
	for q in map.small:
		if q.has("back") and map.age >= float(q["back"]) and not tools.seen(q["stands"]["at"] * TILE / Tools.UNIT):
			q.erase("back")
			q["stands"]["piece"] = str(q["stands"]["piece"]).trim_suffix("_bare")
			land.restand(q["stands"])


func _honey(i: int, q: Dictionary) -> void:
	var p = players[i]
	_taken(q, HONEY_BACK)
	var more := minf(p.max_hp * HONEY_HEALS, p.max_hp - p.hp)
	p.hp += more
	ill[i] = 0.0                      # (and it settles a bad stomach)
	if more >= 1.0:
		p._label("+%d" % roundi(more), Color("#7fe0c0"))
	Sounds.say(p, "drink")


func _mushroom(i: int, q: Dictionary) -> void:
	var p = players[i]
	_taken(q, MUSH_BACK)
	Sounds.say(p, "drink", 0.8)
	if Sim.rng.randf() < MUSH_GOOD:
		good[i] = MUSH_LASTS
		ill[i] = 0.0
	else:
		ill[i] = MUSH_ILL


func _feel(i: int, delta: float) -> void:
	var p = players[i]
	good[i] = maxf(good[i] - delta, 0.0)
	if host == null:
		p.burden = pace(i)
	if p.is_down:
		return
	if Ills.of(p).proof > 0.0:
		ill[i] = 0.0                  # (the herbalist's cure is good for this, too)
	if good[i] > 0.0:
		p.hp = minf(p.hp + p.max_hp * MUSH_MENDS * delta, p.max_hp)
	if ill[i] > 0.0:
		ill[i] = maxf(ill[i] - delta, 0.0)
		p.hp = maxf(p.hp - p.max_hp * MUSH_POISON * delta / maxf(MUSH_ILL, 0.1), minf(p.hp, p.max_hp * NEVER_KILLS))


## The mushroom and the time it has left, beside the bar where a potion's stands (brews.gd).
func _draw_how_you_feel() -> void:
	var i: int = mini(tools.Hud.lead(), players.size() - 1)
	var s: float = maxf(good[i], ill[i])
	if players[i].is_down:
		return
	var bar = tools if host == null else host.tools
	var at: Vector2 = bar.bar_plate(i).position + Vector2(-24, 2 if host == null else -26)
	var proof: float = Ills.of(players[i]).proof
	if proof > 0.0:
		ItemArt.draw_small(bar.panel, "poison_cure", Rect2(at, Vector2(18, 16)))
		Plain.text(bar.panel, at + Vector2(-3, 17), "%d:%02d" % [ceili(proof) / 60, ceili(proof) % 60], "small", Plain.CREAM, HORIZONTAL_ALIGNMENT_CENTER, 24.0)
		at.x -= 26.0
	if s <= 0.0:
		return
	var r: Array = land.looks.book["mush_great"]["rect"]
	bar.panel.draw_texture_rect_region(Art.texture("forest/trees.png"), Rect2(at, Vector2(r[2], r[3]) * 0.4), Rect2(r[0], r[1], r[2], r[3]), Color.WHITE if good[i] > 0.0 else SICK)
	Plain.text(bar.panel, at + Vector2(-3, 17), "%d:%02d" % [ceili(s) / 60, ceili(s) % 60], "small", Plain.CREAM, HORIZONTAL_ALIGNMENT_CENTER, 24.0)


# --- Prompts (as highlands.gd `_update_interactions`) -----------------------------------------------------------------------

func _use_what_is_near() -> void:
	var shown := {}
	for i in players.size():
		var p = players[i]
		if p.is_down or p.frozen or p.input.menu:
			continue
		var best := {}
		var near := INF
		for it in its:
			var d: float = p.global_position.distance_to(it["at"])
			if d < it["radius"] and d < near and it["can"].call(i):
				best = it
				near = d
		if best.is_empty():
			continue
		var pad: bool = p.input.using_pad
		p.interact_ready = true
		p.use_on_dodge = true
		if not shown.has(best["at"]) and (not Net.online() or i == Net.me()):
			shown[best["at"]] = true
			ui.prompts.append({"at": best["at"] - Vector2(0, best["lift"]), "text": best["text"], "pad": pad, "side": 0})
		if p.input.interact_pressed or pad and p.input.dash_pressed:
			Net.doing = i
			best["use"].call(i)
			Net.doing = -1


## For two computers that play together: what must be the same on both.
func net_state() -> Array:
	return [map.little.map(func(f): return f.has("taken")), map.roots.map(func(r): return r["cut"]), hits.values(), good, ill, map.small.map(func(q): return q.has("back")), map.spots.map(func(s): return s.has("open"))]
