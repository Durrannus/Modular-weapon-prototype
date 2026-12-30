extends "res://scripts/highlands/place.gd"
## Cairn Field (the Game Bible, Highlands doc, "Cairn Field (7 Dec)"). Where everything lies on a land is
## cairn_plan.gd's; this is what happens there.
##
## "A grid puzzle: the cairn stones lie scattered round the field, a grid is etched into the ground, and a carved
## standing stone nearby shows the pattern. Set the stones on the grid to match and the vault opens. The vault holds
## good loot, rolled like other chests, and is one of the unique chest spots. No guardian."
##
## What the Bible does not say, and is Claude's (all of it in the README as Claude's choices):
##   - nine hollows and five stones of two kinds: two that stand and three stacked ones; the carving has a mark for each.
##   - a stone is carried like the Quarry's kegs: hands full, a slower walk, the use button picks up and puts down, and a
##     dodge or a knock-down lets it fall. Near an empty hollow the same button sets it there.
##   - a stone in its right hollow lights the hollow and its mark on the carved stone, so nobody has to guess what is
##     wrong. A wrong one just stands there and can be taken out again.
##   - a stone carried off and left out of sight goes back where it first lay, so none can be lost.
##   - when the last is right the stones stay for good and the vault's door opens.
##   - the world's save keeps where each stone is. The open vault is the land's own (a lifted veil: land_map.gd).
##
## EVERY PICTURE HERE IS A STAND-IN (art/cairns/, tools/new_art/make_cairns.py), most of it copied from approved stone.

const Sfx := preload("res://scripts/sfx.gd")
const CairnPlan := preload("res://scripts/highlands/cairn_plan.gd")

const REACH := 40.0                  # how near a stone you stand to pick it up
const SET_REACH := 34.0              # how near an empty hollow your feet are for a stone to be set in it

static var STONE_PACE := 0.62        # how fast you walk carrying one, as a share of your walk
static var HOME_AFTER := 14.0        # seconds a stone lies out of sight before it is back where it first lay
static var HOME_FAR := 16.0          # tiles from everybody: out of sight

const SAYS := {
	"first": "Nine hollows cut in the rock, and a carved stone watching over them.",
	"carved": "Nine squares, five of them marked. Some stones stand, some are stacked.",
	"open": "Every stone in its place. Something heavy slides in the rock.",
	"door": "A stone door with nine squares cut in it. No pickaxe marks it.",
}


class Stone:
	var id := 0
	var kind := "tall"
	var home := Vector2.ZERO         # where it first lay (its foot, world units)
	var at := Vector2.ZERO           # and where it is
	var cell := -1                   # the hollow it stands in
	var who := -1                    # the player carrying it
	var far := 0.0                   # seconds out of sight
	var node: Piece
	var it := {}


var plan := {}
var stones: Array = []               # [Stone]
var drops: Array = []                # each player's "put the stone down" entry
var slab: Piece
var rings: Piece                     # the light in the hollows
var marks: Piece                     # and on the carving
var middle := Vector2.ZERO           # the grid's middle (world units)
var glow: Array = []                 # how much each hollow is lit, 0 to 1
var clock := 0.0
var open_t := -1.0                   # seconds since the last stone was set right, or -1
var _told := false


func ok() -> bool:
	return not plan.is_empty() and bool(plan.get("ok", false))


func is_open() -> bool:
	return ok() and map.opened.has(int(plan["vault"]["veil"]))


func setup(plan_: Dictionary) -> void:
	plan = plan_
	if not ok():
		return
	_load("cairns")
	middle = (Vector2(plan["grid"]) + Vector2(0.5, 0.5)) * TILE
	for k in CairnPlan.CELLS:
		glow.append(0.0)
	_lay(middle, func(n: Piece) -> void: _put(n, "grid", Vector2.ZERO))
	rings = _lay(middle, _draw_rings, GROUND_Z + 1, true)
	_make_carved()
	for k in (plan["loose"] as Array).size():
		_make_stone(k)
	for i in players.size():
		_make_drop(i)
	slab = _stand(door_at(), func(n: Piece) -> void: _put(n, "slab_open" if is_open() else "slab", Vector2(0, SORT_BIAS)))
	_use(door_at() + Vector2(0, 10), 44.0, 62.0, "Look at the stone", func(i): return not is_open() and open_t < 0.0 and carried_by(i) == null, func(_i): _tell(SAYS["door"]))


func door_at() -> Vector2:
	return (plan["vault"]["mark"] as Vector2) * 2.0


## Where hollow k's middle is (world units).
func cell_at(k: int) -> Vector2:
	return middle + _in("grid", book["grid"]["cells"][k])


func _make_carved() -> void:
	var tile: Vector2i = plan["stone"]
	var foot := (Vector2(tile) + Vector2(0.5, 0.6)) * TILE
	var n := _stand(foot, func(c: Piece) -> void:
		_oval(c, Vector2(0, SORT_BIAS - 1.0), Vector2(34, 7))
		_put(c, "carved", Vector2(0, SORT_BIAS))
		for k in CairnPlan.CELLS:
			if plan["pattern"][k] != "":
				_put(c, "mark_" + str(plan["pattern"][k]), _in("carved", book["carved"]["cells"][k]) + Vector2(0, SORT_BIAS)))
	_grow_in(n, "carved", foot)
	marks = _stand(foot + Vector2(0, 0.2), func(c: Piece) -> void:
		for k in CairnPlan.CELLS:
			if plan["pattern"][k] != "" and glow[k] > 0.02:
				_put(c, "mark_%s_lit" % plan["pattern"][k], _in("carved", book["carved"]["cells"][k]) + Vector2(0, SORT_BIAS - 0.2), Color(1, 1, 1, glow[k])), true)
	_solid(foot + Vector2(-26, -9), Vector2(52, 10))
	_block(tile)
	for d: int in [-1, 1]:
		if absf((float(tile.x + d) + 0.5) * TILE - foot.x) < 26.0 + 8.0:
			_block(tile + Vector2i(d, 0))
	_use(foot + Vector2(0, 8), 46.0, 84.0, "Look at the carved stone", func(i): return not is_open() and carried_by(i) == null, func(_i): _tell(SAYS["carved"]))


func _make_stone(k: int) -> void:
	var row: Dictionary = plan["loose"][k]
	var s := Stone.new()
	s.id = k
	s.kind = str(row["kind"])
	s.home = (Vector2(row["tile"]) + Vector2(0.5, 0.7)) * TILE
	s.at = s.home
	# (bare earth where it always lay, and none of the grass that grows round the field's own stones)
	GrownFoot.ground(_lay(s.home, func(n: Piece) -> void: _put(n, "bare", Vector2(0, -3))))
	s.node = _stand(s.at, func(n: Piece) -> void: _draw_stone(n, s))
	s.it = _use(s.at, REACH, 50.0, "Pick up the stone", func(i): return s.who < 0 and carried_by(i) == null and open_t < 0.0 and not is_open() and not bool(players[i].hands_full), func(i): pick_up(s, i))
	s.it["lift_for"] = func(_j): return _clear_of_grid(s.it["at"], 50.0)
	stones.append(s)
	_place(s)


## The entry that goes about with player i while they carry a stone.
func _make_drop(i: int) -> void:
	var it := _use(Vector2.ZERO, 60.0, 62.0, "Put the stone down", func(j): return j == i and carried_by(i) != null, func(j): put_down(j),
			func(j): return "Set the stone in the hollow" if _cell_for(j) >= 0 else "Put the stone down")
	it["lift_for"] = func(j): return _clear_of_grid(players[j].global_position, 62.0)
	drops.append(it)


## How high over `at` its words stand: `lift`, but on the grid below it, so that no hollow is ever covered.
func _clear_of_grid(at: Vector2, lift: float) -> float:
	var half := Vector2(float(book["pieces"]["grid"]["box"][2]), float(book["pieces"]["grid"]["box"][3])) * 0.5 * PX
	if absf(at.x - middle.x) > half.x + 40.0 or at.y < middle.y - half.y - 24.0 or at.y - lift > middle.y + half.y + 14.0:
		return lift
	return at.y - (middle.y + half.y + 26.0)


func carried_by(i: int):
	for s: Stone in stones:
		if s.who == i:
			return s
	return null


func _feet(p) -> Vector2:
	return p.global_position + Vector2(0, SORT_BIAS)


## The empty hollow player i would set their stone in, or -1.
func _cell_for(i: int) -> int:
	if i < 0 or i >= players.size() or not is_instance_valid(players[i]):
		return -1
	var from: Vector2 = _feet(players[i]) + (players[i].face_dir as Vector2).normalized() * 8.0
	var best := -1
	var best_d := SET_REACH
	for k in CairnPlan.CELLS:
		if stones.any(func(s): return s.cell == k):
			continue
		var d := cell_at(k).distance_to(from)
		if d < best_d:
			best_d = d
			best = k
	return best


func pick_up(s: Stone, i: int) -> void:
	if s.who >= 0 or carried_by(i) != null or is_open() or open_t >= 0.0:
		return
	s.who = i
	s.cell = -1
	s.far = 0.0
	if game != null and "tools" in game and game.tools != null:
		game.tools.hold_weapon(i)          # (whatever tool was in the hand is put away)
	Sfx.play(game, "pickup", -8.0, 0.65)
	_place(s)


func put_down(i: int) -> void:
	var s: Stone = carried_by(i)
	if s == null:
		return
	var k := _cell_for(i)
	s.who = -1
	s.far = 0.0
	var p = players[i]
	p.hands_full = false
	p.burden = 1.0
	if k >= 0:
		s.cell = k
		s.at = cell_at(k) + Vector2(0, 2)
		Sfx.play(game, "thud", -8.0, 0.8)
		if s.kind == str(plan["pattern"][k]):
			Sfx.play(game, "click", -6.0, 0.8)
	else:
		var ahead: Vector2 = _feet(p) + (p.face_dir as Vector2).normalized() * 10.0
		s.at = ahead if map.walkable(floori(ahead.x / TILE), floori(ahead.y / TILE)) else _feet(p)
		Sfx.play(game, "thud", -10.0, 1.0)
	_place(s)
	if solved():
		open_t = 0.0


## Is every stone where the carving has it?
func solved() -> bool:
	return stones.all(func(s): return s.who < 0 and s.cell >= 0 and s.kind == str(plan["pattern"][s.cell]))


func _place(s: Stone) -> void:
	if s.who >= 0 and s.who < players.size() and is_instance_valid(players[s.who]):
		# In front of whoever carries it; behind them when they face away (the body is in front then).
		var p = players[s.who]
		s.node.position = p.global_position + Vector2(0, -1.0 if str(p.facing) == "up" else 1.0)
		s.at = _feet(p)
	else:
		s.node.position = s.at - Vector2(0, SORT_BIAS)
	s.it["at"] = s.at - Vector2(0, 6)
	s.node.queue_redraw()


func _draw_stone(n: Piece, s: Stone) -> void:
	var at := Vector2(0, SORT_BIAS)
	if s.who >= 0 and s.who < players.size() and is_instance_valid(players[s.who]):
		var p = players[s.who]
		# Held low in front of the body, to the side they face.
		at = Vector2(0, SORT_BIAS - 18.0)
		match str(p.facing):
			"left":
				at.x = -11.0
			"right":
				at.x = 11.0
			"up":
				at.y = SORT_BIAS - 20.0
		if (p.velocity as Vector2).length() > 20.0:
			at.y += roundf(sin(clock * 11.0))
	else:
		_oval(n, at - Vector2(0, 1), Vector2(17, 5))
	_put(n, s.kind, at)


## The light in the hollows: full where the right stone stands, and a slow beat where a carried stone would go.
func _draw_rings(n: Piece) -> void:
	for k in CairnPlan.CELLS:
		if glow[k] > 0.02:
			_put(n, "lit", _in("grid", book["grid"]["cells"][k]), Color(1, 1, 1, glow[k]))
	for i in players.size():
		if carried_by(i) != null:
			var k := _cell_for(i)
			if k >= 0:
				_put(n, "lit", _in("grid", book["grid"]["cells"][k]), Color(0.92, 0.95, 1.0, 0.72 + 0.2 * sin(clock * 5.0)))


## The last stone is right: a breath, and the door gives.
func _tick_open(delta: float) -> void:
	if open_t < 0.0:
		return
	var was := open_t
	open_t += delta
	if was < 0.9 and open_t >= 0.9:
		game.find_room(int(plan["vault"]["veil"]))
		Sfx.play(game, "gate", -6.0, 0.8)
		_tell(SAYS["open"])
		slab.queue_redraw()
		_save()
	if open_t >= 2.0:
		open_t = -1.0


func tick(delta: float) -> void:
	if not ok():
		return
	clock += delta
	var moved := false
	for s: Stone in stones:
		if s.who >= 0:
			moved = true
			var p = players[s.who] if s.who < players.size() else null
			if p == null or not is_instance_valid(p):
				s.who = -1
				_place(s)
			elif p.is_down or str(p.carried) != "" or float(p.dodge_timer) > 0.0:
				_let_fall(s)
			else:
				p.hands_full = true
				p.burden = float(STONE_PACE)
				p.stowed = true
				_place(s)
		elif s.cell < 0 and s.at.distance_to(s.home) > 1.0:
			s.far = s.far + delta if _nearest(s.at) > float(HOME_FAR) * TILE else 0.0
			if s.far > float(HOME_AFTER):
				s.at = s.home            # (nobody saw it go)
				s.far = 0.0
				_place(s)
	for i in mini(drops.size(), players.size()):
		if is_instance_valid(players[i]):
			drops[i]["at"] = players[i].global_position
	_tick_open(delta)
	for k in CairnPlan.CELLS:
		var right := stones.any(func(s): return s.who < 0 and s.cell == k and s.kind == str(plan["pattern"][k]))
		var was: float = glow[k]
		glow[k] = move_toward(was, 1.0 if right else 0.0, delta * 2.5)
		moved = moved or was != glow[k]
	if moved or rings.has_meta("on"):
		rings.queue_redraw()
		marks.queue_redraw()
		if moved:
			rings.set_meta("on", true)
		else:
			rings.remove_meta("on")
	if not _told and not is_open() and _nearest(middle) < 4.0 * TILE:
		_told = true
		_tell(SAYS["first"])


## A dodge or a blow: the stone falls where they stand, never into a hollow.
func _let_fall(s: Stone) -> void:
	var p = players[s.who]
	s.who = -1
	s.at = _feet(p)
	s.far = 0.0
	p.hands_full = false
	p.burden = 1.0
	Sfx.play(game, "thud", -10.0, 1.0)
	_place(s)


# --- The save -------------------------------------------------------------------------------------------------

func world_data() -> Dictionary:
	if not ok():
		return {}
	var out: Array = []
	for s: Stone in stones:
		if s.cell >= 0 or s.at.distance_to(s.home) > 1.0:
			out.append([s.id, snappedf(s.at.x, 0.1), snappedf(s.at.y, 0.1), s.cell])
	return {"cairns": {"stones": out}}


func set_world_data(d) -> void:
	if not ok():
		return
	var rows = []
	if d is Dictionary and (d as Dictionary).get("cairns") is Dictionary and d["cairns"].get("stones") is Array:
		rows = d["cairns"]["stones"]
	for row in rows:
		if not (row is Array) or (row as Array).size() < 4 or row.any(func(v): return not (v is float or v is int)):
			continue
		var id := int(row[0])
		var cell := int(row[3])
		if id < 0 or id >= stones.size() or cell >= CairnPlan.CELLS or (cell >= 0 and stones.any(func(s): return s.cell == cell)):
			continue
		var s: Stone = stones[id]
		var at := Vector2(float(row[1]), float(row[2]))
		if cell >= 0:
			s.cell = cell
			s.at = cell_at(cell) + Vector2(0, 2)
		elif map.walkable(floori(at.x / TILE), floori(at.y / TILE)):
			s.at = at
	if is_open() and not solved():
		# (opened, the stones stand as the carving has them, whatever a damaged save says)
		var free: Array = range(CairnPlan.CELLS).filter(func(k): return plan["pattern"][k] != "")
		for s: Stone in stones:
			for k in free:
				if plan["pattern"][k] == s.kind:
					s.cell = k
					s.at = cell_at(k) + Vector2(0, 2)
					free.erase(k)
					break
	for s: Stone in stones:
		_place(s)
	for k in CairnPlan.CELLS:
		glow[k] = 1.0 if stones.any(func(s): return s.cell == k and s.kind == str(plan["pattern"][k])) else 0.0
	slab.queue_redraw()
	if solved() and not is_open():
		open_t = 0.0                     # (saved in the moment before the door gave)


## Is this ground the field's (build.gd: nothing is built on it)? The grid with a tile round it, the carved stone, the
## ground before the vault, and wherever a loose stone lies.
func holds(t: Vector2i) -> bool:
	if not ok():
		return false
	var g: Vector2i = plan["grid"]
	if absi(t.x - g.x) <= CairnPlan.HALF.x + 1 and absi(t.y - g.y) <= CairnPlan.HALF.y + 1:
		return true
	for c in [plan["stone"], plan["vault"]["front"]]:
		if absi(t.x - c.x) <= 1 and absi(t.y - c.y) <= 1:
			return true
	return stones.any(func(s): return s.who < 0 and Vector2i((s.at / TILE).floor()) == t)


## Online: what must be the same on both computers (README, "Playing online"; asked by the Highlands' own `net_state`).
func net_state() -> Array:
	var out: Array = [open_t]
	for s: Stone in stones:
		out.append_array([s.at, s.cell, s.who, s.far])
	return out
