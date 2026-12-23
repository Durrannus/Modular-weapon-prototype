extends Node2D
## The Hound Den's tunnels (the Game Bible, Highlands doc, "Places and quests"): the way in, who lives where in them,
## the fallen adventurer and the loose bones. Where they run is den_plan.gd's; Nib the pup and his buried caches are
## nib.gd's, which this makes (`nib`).
##
## What the Bible does not say, and is Claude's (all of it in the README as Claude's choices):
##   - two hounds lie in the snow outside, two sleep in the middle chamber, and the pack's leader with its three is in
##     the deepest, where the Den's chest now stands. The leader still carries the Warhorn's mouthpiece.
##   - the fallen adventurer lies in the middle chamber. Searching the remains drops one found weapon part, rolled as a
##     hidden room's, once a world and the same one whoever searches.
##   - the bones by the remains give one bone at a time, while you have none: a second way to win Nib for whoever has
##     no meat.
##   - the mouth in the rock is seen through while somebody stands behind it.
##
## EVERY PICTURE HERE IS A STAND-IN (art/den/, tools/new_art/make_den.py).

const Art := preload("res://scripts/art.gd")
const LandMap := preload("res://scripts/highlands/land_map.gd")
const LootPlan := preload("res://scripts/highlands/loot_plan.gd")
const DenPlan := preload("res://scripts/highlands/den_plan.gd")
const Nib := preload("res://scripts/highlands/nib.gd")
const Sfx := preload("res://scripts/sfx.gd")

const PX := Art.NEW_PX
const TILE := 32.0
const SORT_BIAS := 14.0              # as land_view.gd: players sort by their middle, things by their feet
const REACH := 46.0
const BONE := "bone"
const OUTSIDE := 2                   # hounds in the snow before the mouth ...
const MIDDLE := 2                    # ... and asleep in the middle chamber
const SEE_THROUGH := 0.3

const SAYS := {
	"first": "Somebody came this far, and no further.",
	"searched": "The pack still held a weapon part.",
	"bone": "You took a loose bone.",
}


class Piece extends Node2D:
	var draws := Callable()
	func _draw() -> void:
		if draws.is_valid():
			draws.call(self)


var game                             # the Highlands scene
var map: LandMap
var world: Node2D
var players: Array = []
var plan := {}
var sheet: Texture2D
var book := {}
var mouth: Piece
var remains: Piece
var nib                              # nib.gd
var searched := false
var groups := {}                     # "deep", "mid", "yard" -> its number in the enemies' plan
var inside := {}                     # every tile of the tunnels
var _laid := {}                      # the packs already told to sleep
var _told := false


func ok() -> bool:
	return bool(plan.get("ok", false))


func setup(plan_: Dictionary) -> void:
	plan = plan_
	if plan.is_empty():
		return
	book = Art.json("den/den.json")
	sheet = Art.texture("den/den.png")
	if ok():
		for t in DenPlan.tiles(plan):
			inside[t] = true
		_make_mouth()
		_make_bones()
	_make_groups()
	_make_remains()
	nib = Nib.new()
	nib.name = "Nib"
	nib.game = game
	nib.map = map
	nib.world = world
	nib.players = players
	nib.den = self
	add_child(nib)
	nib.setup(plan)


func _foes():
	return game.foes if game != null and "foes" in game else null


func _tools():
	return game.tools if game != null and "tools" in game else null


func put(n: CanvasItem, name: String, at: Vector2, tint := Color.WHITE) -> void:
	var e: Dictionary = (book.get("pieces", {}) as Dictionary).get(name, {})
	if sheet == null or e.is_empty():
		return
	var b: Array = e["box"]
	n.draw_texture_rect_region(sheet, Rect2(at - Vector2(e["foot"][0], e["foot"][1]) * PX, Vector2(b[2], b[3]) * PX), Rect2(b[0], b[1], b[2], b[3]), tint)


static func middle_of(t: Vector2i) -> Vector2:
	return (Vector2(t) + Vector2(0.5, 0.5)) * TILE


# --- The way in -------------------------------------------------------------------------------------------

## Where the mouth's foot is: on the line where the rock's face meets the ground (world units).
func mouth_foot() -> Vector2:
	var m: Vector2i = plan["mouth"]
	return Vector2(float(m.x * 16 + 8), float(m.y * 16 + 2)) * 2.0


func _make_mouth() -> void:
	mouth = Piece.new()
	mouth.position = mouth_foot() - Vector2(0, SORT_BIAS)
	mouth.draws = func(n: Piece) -> void: put(n, "mouth", Vector2(0, SORT_BIAS))
	world.add_child(mouth)


## Gnawed bones along the walls, half sunk in the floor (flat on it: whoever walks there walks over them).
func _make_bones() -> void:
	for t: Vector2i in plan["bones"]:
		var n := Piece.new()
		n.z_index = -8
		n.position = (Vector2(t) + Vector2(0.3 + 0.4 * DenPlan._hash(t, 5), 0.45 + 0.35 * DenPlan._hash(t, 6))) * TILE
		var name_ := "bones_%d" % int(DenPlan._hash(t, 3) * 3.0)
		n.scale.x = -1.0 if DenPlan._hash(t, 4) < 0.5 else 1.0
		n.draws = func(p: Piece) -> void: put(p, name_, Vector2.ZERO)
		world.add_child(n)


func in_tunnels(at: Vector2) -> bool:
	return inside.has(Vector2i(floori(at.x / TILE), floori(at.y / TILE)))


func _tick_mouth(delta: float) -> void:
	if mouth == null:
		return
	var foot := mouth_foot()
	var behind := false
	for p in players:
		if is_instance_valid(p):
			var d: Vector2 = p.global_position + Vector2(0, SORT_BIAS) - foot
			if d.y < 0.0 and d.y > -100.0 and absf(d.x) < 60.0 and in_tunnels(p.global_position):
				behind = true
	mouth.modulate.a = move_toward(mouth.modulate.a, SEE_THROUGH if behind else 1.0, delta * 4.0)


# --- Who lives there ----------------------------------------------------------------------------------------

func _make_groups() -> void:
	var foes = _foes()
	if foes == null or not ok():
		return
	for g in foes.plan.size():
		if str((foes.plan[g] as Dictionary).get("site", "")) == "den":
			groups["deep"] = g
	if not groups.has("deep"):
		return
	var den: Dictionary = foes.plan[int(groups["deep"])]
	var outside: Vector2 = den["home"]
	var deep: Rect2i = plan["deep"]
	var mid: Rect2i = plan["mid"]
	den["home"] = Vector2(deep.position) + Vector2(deep.size) * 0.5
	den["r"] = 4.0
	# (At the end of the list: what every other group is numbered stays as it was.)
	for row in [["mid", Vector2(mid.position) + Vector2(mid.size) * 0.5, 3.0, MIDDLE], ["yard", outside, 5.0, OUTSIDE]]:
		var members: Array = []
		for k in int(row[3]):
			members.append(["hound", false])
		groups[row[0]] = foes.plan.size()
		foes.plan.append({"id": foes.plan.size(), "pocket": int(den["pocket"]), "home": row[1], "r": row[2], "members": members, "what": "hounds", "site": "den_" + str(row[0])})


## The two in the middle chamber are asleep when you come: once each time they are put on the land.
func _tick_sleepers() -> void:
	var foes = _foes()
	if foes == null or not groups.has("mid"):
		return
	var pack = foes.packs.get(int(groups["mid"]))
	if pack == null:
		_laid.erase("mid")
		return
	if _laid.has("mid") or pack.alert:
		return
	_laid["mid"] = true
	for e in pack.members:
		e._set_life("sleep", 240.0)


# --- The fallen adventurer ---------------------------------------------------------------------------------------

func remains_at() -> Vector2:
	var t: Vector2i = plan["remains"]
	return Vector2(float(t.x) + 0.5, float(t.y) + 0.8) * TILE


func _make_remains() -> void:
	if not ok():
		return
	remains = Piece.new()
	remains.position = remains_at() - Vector2(0, SORT_BIAS)
	remains.draws = func(n: Piece) -> void:
		put(n, "bone_pile", Vector2(-28, SORT_BIAS + 6))
		put(n, "remains_bare" if searched else "remains", Vector2(0, SORT_BIAS))
	world.add_child(remains)
	if game == null or not ("interactables" in game):
		return
	game.interactables.append({"at": remains_at() - Vector2(-6, 6), "radius": REACH, "lift": 34.0, "text": "Search the remains",
		"can": func(_i): return not searched, "use": func(i): search(i)})
	game.interactables.append({"at": remains_at() + Vector2(-28, 0), "radius": REACH, "lift": 28.0, "text": "Take a loose bone",
		"can": func(i): return searched and _tools() != null and _tools().bag_of(i).count(BONE) < 1 and _tools().bag_of(i).room(BONE) > 0,
		"use": func(i): take_bone(i)})


## The part in the pack: worked out from the land's number, so it is the same one for whoever searches.
func part() -> String:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([map.seed_value, "the fallen adventurer"])
	return LootPlan.roll_part("hidden", [rng.randf(), rng.randf(), rng.randf(), rng.randf(), rng.randf()])


func search(i: int) -> bool:
	if searched or i < 0 or i >= players.size():
		return false
	searched = true
	game.loot.drop_part(part(), remains_at() + Vector2(4, 24), remains_at())
	tell(SAYS["searched"])
	Sfx.play(game, "pickup", -8.0, 0.8)
	remains.queue_redraw()
	save()
	return true


func take_bone(i: int) -> bool:
	if _tools() == null or _tools().bag_of(i).count(BONE) > 0:
		return false
	game.loot.give(i, BONE, 1, remains_at() + Vector2(-28, 0))
	tell(SAYS["bone"])
	return true


func tell(text: String) -> void:
	if game != null and "loot" in game and game.loot != null:
		game.loot.say(text, 4.5)


func save() -> void:
	if game != null and game.has_method("save_now"):
		game.save_now()


# --- Each tick, and the save ----------------------------------------------------------------------------------------

func tick(delta: float) -> void:
	if plan.is_empty():
		return
	_tick_mouth(delta)
	_tick_sleepers()
	if not _told and not searched and ok():
		for p in players:
			if is_instance_valid(p) and p.global_position.distance_to(remains_at()) < 4.0 * TILE:
				_told = true
				tell(SAYS["first"])
	if nib != null:
		nib.tick(delta)


func world_data() -> Dictionary:
	if plan.is_empty():
		return {}
	return {"den": {"searched": searched, "nib": nib.data()}}


func set_world_data(d) -> void:
	if plan.is_empty() or not (d is Dictionary) or not ((d as Dictionary).get("den") is Dictionary):
		return
	var w: Dictionary = d["den"]
	searched = w.get("searched") is bool and bool(w["searched"])
	nib.set_data(w.get("nib"))
	if remains != null:
		remains.queue_redraw()


## Online: what must be the same on both computers (README, "Playing online"; asked by the Highlands' own `net_state`).
func net_state() -> Array:
	return [searched] + (nib.net_state() if nib != null else [])
