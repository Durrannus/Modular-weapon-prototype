extends "res://scripts/highlands/place.gd"
## The Deep Quarry (the Game Bible, "Shale Wyrm and the Deep Quarry"): the Shale Wyrm's round chamber under the Old
## Quarry, behind a sealed shaft. Where it lies on a land is deep_quarry_plan.gd's; the Wyrm is scripts/foes/wyrm.gd's.
##
## "The lair sits behind a sealed shaft at the back of the Old Quarry, blocked by granite (needs a bronze pick), so
## players see it early and come back geared up." "A circular chamber walled in granite." "One of the Highlands' shuffled
## unique chest spots (a good loot chest when the unique isn't there), plus a big Memory payout."
##
## What the Bible does not say, and is Claude's (all of it in the README as Claude's choices):
##   - old timbers stand round the shaft's mouth, with boards nailed across it until somebody has dug through.
##   - the Wyrm sleeps under the floor. It stirs once somebody has walked well into the round, and comes a moment later.
##   - nothing shuts behind you. With everybody out of the round, or down, for GIVE_UP seconds, it goes back under and its
##     acid dries up; the next time it is whole again. Nothing of a fight is saved but its win.
##   - it falls once in a world. Then the wall it kept opens on a small room with the chest, and everybody gets MEMORY.
##   - it stays in its round however wide the walls are dug (what is dug is the players' room to stand back in), but
##     its acid comes as far as there is floor.
##   - nothing can be built in the round or by the shaft.
##   - the old cave boss's music plays (the Wyrm has none of its own yet).
##
## EVERY PICTURE HERE IS A STAND-IN (art/deep/, tools/new_art/make_deep.py, and the Wyrm's own).

const Sfx := preload("res://scripts/sfx.gd")
const Wyrm := preload("res://scripts/foes/wyrm.gd")
const WyrmArt := preload("res://scripts/foes/wyrm_art.gd")
const Plan := preload("res://scripts/highlands/deep_quarry_plan.gd")
const UniqueFx := preload("res://scripts/weapon/unique_fx.gd")

const WAKE_IN := 6.8                 # this near the round's middle (tiles), somebody is well into it
const IN := 13.0                     # and past this they are out of it: the round and a good few tiles dug round it
const STIRS := 1.7                   # seconds from its stirring to its first move
const OPENS := 1.3                   # and from its last ring's fall to the hoard's opening

static var GIVE_UP := 4.0            # seconds with nobody in the round, or everybody down: it goes back under
static var MEMORY := 150             # for each player, when it falls

const SAYS := {
	"first": "An old shaft, boarded up. Behind the boards it is filled with granite.",
	"boards": "A long thing is cut in the board, winding out of a hole. The rock behind it is granite.",
	"in": "Old lanterns, still burning. The whole floor has been broken open and filled in again.",
	"stirs": "The floor moves.",
	"left": "The Wyrm goes back under.",
	"won": "The Shale Wyrm is broken. Behind it, the wall gives way.",
}

var plan := {}
var home := Vector2.ZERO             # the round's middle (world units)
var stage := "asleep"                # asleep, stirring, fight, falling, quiet (it has fallen)
var stage_t := 0.0
var beaten := false
var wyrm = null
var frame: Piece
var boards: Piece
var litter: Array = []               # what lies in the round
var away := 0.0                      # seconds with nobody in it
var clock := 0.0
var _seen := false
var _was_open := false
var _shut := true


func ok() -> bool:
	return not plan.is_empty() and bool(plan.get("ok", false))


## Has somebody broken through to the round?
func is_open() -> bool:
	return ok() and map.opened.has(int(plan["veil"]))


func hoard_open() -> bool:
	return ok() and map.opened.has(int(plan["hoard"]["veil"]))


## Has somebody seen the shaft, with what is behind it still there? (Pip has a word to say about it: folk.gd.)
func warns() -> bool:
	return ok() and _seen and not beaten


func fighting() -> bool:
	return stage in ["stirring", "fight"]


## The middle of the shaft's mouth, on the ground at its foot (world units).
func mouth_at() -> Vector2:
	var g := Vector2(plan["front"])
	match plan["dir"]:
		Vector2i.UP:
			return Vector2(g.x + 1.0, g.y) * TILE
		Vector2i.DOWN:
			return Vector2(g.x + 1.0, g.y + 1.0) * TILE
		Vector2i.LEFT:
			return Vector2(g.x, g.y + 1.0) * TILE
	return Vector2(g.x + 1.0, g.y + 1.0) * TILE


func setup(plan_: Dictionary) -> void:
	plan = plan_
	if not ok():
		return
	_load("deep")
	home = (Vector2(plan["middle"]) + Vector2(0.5, 0.5)) * TILE
	var end := "_side" if (plan["dir"] as Vector2i).x != 0 else ""
	var at := mouth_at()
	# (Seen end on, the near prop is what stands before you: it is sorted by that one's foot.)
	var near := Vector2(0, 30) if end != "" else Vector2(0, 2)
	frame = _stand(at + near, func(n: Piece) -> void: _put(n, "shaft" + end, Vector2(0, SORT_BIAS) - near))
	boards = _stand(at + near + Vector2(0, 0.3), func(n: Piece) -> void: _put(n, "boards" + end, Vector2(0, SORT_BIAS - 0.3) - near))
	# (Where one comes to it from above, the shaft stands before whoever is near it: the words come a little sooner there.)
	_use(at - Vector2(plan["dir"]) * (44.0 if (plan["dir"] as Vector2i).y > 0 else 14.0), 46.0, 66.0, "Look at the boards", func(_i): return _shut and not fighting(), func(_i): _tell(SAYS["boards"]))
	# Where it has come up before: heaps of its own broken shale by the wall, between the lanterns.
	var lamps: Array = plan["lamps"]
	for k in lamps.size():
		if k % 3 == 2:
			continue
		var a := (Vector2(lamps[k]) - Vector2(plan["middle"])).angle() + (0.33 if k % 2 == 0 else 0.37)
		var spot := home + Vector2.from_angle(a) * (7.9 if k % 2 == 0 else 7.3) * TILE
		if (plan["way"] as Array).any(func(w): return (Vector2(w) + Vector2(0.5, 0.5)).distance_to(spot / TILE) < 2.6):
			continue
		litter.append(_lay(spot, func(n: Piece) -> void: WyrmArt.bit(n, "rubble_%d" % (k % 3), Vector2.ZERO, Color(0.86, 0.88, 0.92))))
	_show()


func _show() -> void:
	_was_open = is_open()
	for n in litter:
		n.visible = _was_open
	_shut = (plan["plug"] as Array).all(func(t): return LandMap.rocky(map.kind(t.x, t.y)))
	boards.visible = _shut


## How many are on their feet in the round, or in what has been dug out of its walls.
func inside() -> int:
	return players.filter(func(p): return is_instance_valid(p) and not p.is_down and p.global_position.distance_to(home) < IN * TILE).size()


# --- The fight --------------------------------------------------------------------------------------------------

func tick(delta: float) -> void:
	if not ok():
		return
	clock += delta
	stage_t += delta
	if _shut and (plan["plug"] as Array).any(func(t): return not LandMap.rocky(map.kind(t.x, t.y))):
		_show()
		UniqueFx.Bits.chips(world, mouth_at(), 8, false)
		Sfx.play(game, "thud", -8.0, 1.3)
	if _was_open != is_open():
		_show()
		if not beaten and stage == "asleep":
			_tell(SAYS["in"])
	if not _seen and _shut and _nearest(mouth_at()) < 4.0 * TILE:
		_seen = true
		_tell(SAYS["first"])
	match stage:
		"asleep":
			if beaten:
				# (An older save from between its fall and the hoard's opening, or one just loaded.)
				_open_hoard()
				_go_to("quiet")
			elif is_open() and _nearest_up() < WAKE_IN * TILE:
				start()
		"stirring":
			_stir(delta)
			if stage_t >= STIRS:
				_bring()
		"fight":
			away = 0.0 if inside() > 0 else away + delta
			if away >= float(GIVE_UP) or not is_instance_valid(wyrm):
				reset()
		"falling":
			if stage_t >= OPENS and not is_instance_valid(wyrm):
				_win()


func _go_to(s: String) -> void:
	stage = s
	stage_t = 0.0


func _nearest_up() -> float:
	var best := INF
	for p in players:
		if is_instance_valid(p) and not p.is_down:
			best = minf(best, p.global_position.distance_to(home))
	return best


## It stirs. False if there is nothing to fight here now.
func start() -> bool:
	if not ok() or not is_open() or stage in ["stirring", "fight", "falling"]:
		return false
	away = 0.0
	_go_to("stirring")
	_tell(SAYS["stirs"], 3.0)
	Sfx.play(game, "rumble", -5.0, 0.7)
	return true


func _stir(delta: float) -> void:
	if int(stage_t / 0.12) != int((stage_t - delta) / 0.12):
		var a := randf() * TAU
		UniqueFx.Bits.chips(world, home + Vector2(cos(a), sin(a) * 0.8) * randf_range(20.0, 190.0) * minf(stage_t, 1.0), 3, randf() < 0.4)
	for p in players:
		if is_instance_valid(p) and p.global_position.distance_to(home) < IN * TILE:
			p.shake = maxf(p.shake, 1.5 + 2.0 * stage_t)


func _bring() -> void:
	_go_to("fight")
	wyrm = Wyrm.new()
	wyrm.position = home
	wyrm.home = home
	wyrm.floor_at = _is_floor
	wyrm.add_to_group("unlit")           # (as he is, it is never dimmed by the light)
	world.add_child(wyrm)
	wyrm.show_bar = false                # (its health is the bar at the top of the screen, as Rattlecrown's)
	wyrm.died.connect(_on_fell)
	if game != null and "ui" in game and game.ui != null:
		game.ui.boss = wyrm
		game.ui.boss_shown = 1.0


func _is_floor(at: Vector2) -> bool:
	return map.walkable(floori(at.x / TILE), floori(at.y / TILE))


func _no_bar() -> void:
	if game != null and "ui" in game and game.ui != null and (game.ui.boss == wyrm or not is_instance_valid(game.ui.boss)):
		game.ui.boss = null


## Everybody has gone, or is down (or the lab ends it): back under with it, its acid too. It is whole the next time.
func reset() -> void:
	_no_bar()
	if is_instance_valid(wyrm):
		wyrm.go_under()
	wyrm = null
	away = 0.0
	_go_to("quiet" if beaten else "asleep")
	_tell(SAYS["left"])


func _on_fell(_e) -> void:
	_no_bar()
	beaten = true
	_go_to("falling")
	_save()


func _win() -> void:
	_go_to("quiet")
	if not hoard_open() and game != null and "loot" in game and game.loot != null:     # (its Blank stone, the first win: point 43, version 172)
		game.loot.drops.drop(game.loot.STONE, 1, (Vector2(plan["hoard"]["wall"]) + Vector2(0.5, 2.0)) * TILE)
	_open_hoard()
	_tell(SAYS["won"], 6.0)
	if game != null and "loot" in game and game.loot != null:
		for i in players.size():
			if is_instance_valid(players[i]):
				game.loot.give(i, "memory", int(MEMORY), (Vector2(plan["hoard"]["wall"]) + Vector2(0.5, 1.0)) * TILE, 0.2, true)
	_save()


func _open_hoard() -> void:
	if hoard_open():
		return
	if game != null and game.has_method("find_room"):
		game.find_room(int(plan["hoard"]["veil"]))
	UniqueFx.Bits.chips(world, (Vector2(plan["hoard"]["wall"]) + Vector2(0.5, 1.0)) * TILE, 14, true)


## Is somebody standing here in the fight? (highlands.gd: a controller's A dodges then, and does not use things.)
func near(at: Vector2) -> bool:
	return fighting() and at.distance_to(home) < IN * TILE


# --- The lab's Bosses page ---------------------------------------------------------------------------------------

func lab_row(can_back: bool) -> Dictionary:
	var state := "Asleep under its floor, waiting for somebody to walk in."
	match stage:
		"stirring", "fight":
			state = "Fighting."
		"falling":
			state = "Falling apart."
		"quiet":
			state = "Broken. (Start brings it back for one more fight.)"
	return {"id": "wyrm", "name": "The Shale Wyrm", "about": "The Deep Quarry, behind the Old Quarry's sealed shaft. Start takes everybody into its round, no digging needed. A win here counts as a win.",
		"state": state, "can_start": not fighting() and stage != "falling", "can_end": fighting(), "can_back": can_back}


## The round is there, dug to or not, and the squad may be put in it: where.
func lab_open() -> Vector2:
	if not is_open():
		game.find_room(int(plan["veil"]))
	return home + Vector2(0, 5.4 * TILE)


# --- The save ---------------------------------------------------------------------------------------------------

func world_data() -> Dictionary:
	if not ok() and not plan.has("moved"):
		return {}
	var out := {"beaten": beaten, "seen": _seen}
	if plan.has("moved"):
		out["at"] = Plan.kept(plan)          # (an older world: where it was found room)
	return {"deep": out}


func set_world_data(d) -> void:
	if not ok():
		return
	if d is Dictionary and (d as Dictionary).get("deep") is Dictionary:
		beaten = d["deep"].get("beaten") == true
		_seen = d["deep"].get("seen") == true
	if beaten and hoard_open():
		_go_to("quiet")
	_show()


## Is this ground the Deep Quarry's (build.gd: nothing is built on it)? The Bible: "No building in boss arenas."
func holds(t: Vector2i) -> bool:
	return ok() and Plan.grounds(plan).has(t)


## Online: what must be the same on both computers (README, "Playing online"; asked by the Highlands' own `net_state`).
func net_state() -> Array:
	var out: Array = [stage, stage_t, beaten, away]
	if is_instance_valid(wyrm):
		out.append_array(wyrm.net_state())
	return out
