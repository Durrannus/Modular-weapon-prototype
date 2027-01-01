extends Node
## The Scrapyard's painted rooms (version 122): the approved PixelLab dungeon laid on the land, its gates, its three
## levers and its puzzles. crown.gd owns it (the horn, the Throne Room and the fight are there).
##
## The picture and its book come from tools/new_art/cut_scrapyard.py (art/scrapyard/new/dungeon.json; every place in
## the book is in the picture's pixels, 40 a tile, `at()` turns one into the world's units):
##
##   - THE GROUND is the picture with every gate open, drawn over the land's own dug floor and never dimmed (its
##     torchlight is painted in). What is solid on it are the book's `blocks`, boxes on crown.gd's body.
##   - A GATE is a small picture of its bars standing in the doorway and its posts and lintel drawn again over
##     whoever walks through (so they pass under it). Bars slide up into the lintel. Once open a gate stays open,
##     and the world's save keeps which are.
##   - A COVER hides a part of the picture nobody has been in yet (the room behind the Furnace's gate, the maze),
##     and fades when its gate opens.
##
## The rules (the Game Bible, 13 and 14 December): a room's door to the next opens when that room's enemies are
## beaten. Three levers, one in each main room, open Rattlecrown's door together:
##   - GATEHOUSE: the lever is in the kennel pen, whose gate opens when the hounds' handler falls.
##   - CRANE YARD: a barred crate holds a key. Push the crate (walk into it) onto the mud marks, turn the capstan
##     to swing the crane over it, and the load drops and breaks it open. The key unlocks the crane house, where
##     the lever is.
##   - SHAMAN'S FURNACE: the maze's gate opens when every shaman of the room has fallen (three since version 125). Its fire jets burn in pairs, a second and a
##     half on and off, each pair out of step with the next along the way. The lever is at the end.
##
## Claude's (the Bible does not say): how fast the crate is pushed and that it locks on the marks; that the capstan
## swings the crane back as well; what a fire jet does (lab numbers below); the load drops by itself once the crane
## is over a crate on the marks.

const Art := preload("res://scripts/art.gd")
const Sfx := preload("res://scripts/sfx.gd")
const Sounds := preload("res://scripts/sounds.gd")
const Foe := preload("res://scripts/foes/foe.gd")
const CrownPlan := preload("res://scripts/highlands/crown_plan.gd")
const Fires := preload("res://scripts/highlands/yard_fires.gd")

const PX := 0.8                    # the picture's pixels in world units (Art.NEW_PX)
const SORT_BIAS := 14.0            # as the land's things: players sort by their middle, things by their feet
const GATE_TIME := 0.55            # seconds a gate's bars take to go up or come down
const LEVER_TIME := 0.4
const FADE := 0.7                  # a cover fades this fast
const TURN_STEP := 0.24            # seconds the crane takes from one of its eight drawn turns to the next
const DROP_WAIT := 0.5             # the load hangs this long over the crate, then drops
const DROP_TIME := 0.35
const SNAP := 14.0                 # the crate locks onto the marks within this many of the picture's pixels
const REACH := 56.0                # how near a lever, the capstan or the key you stand to use it (world units)

static var JET := 12.0             # what a fire jet does to whoever stands in it
static var JET_AGAIN := 0.7        # and how soon it can burn the same player again
static var JET_REACH := 16.0       # how near a grate's middle burns (world units)
static var PUSH := 40.0            # how fast the crate is pushed (world units a second)

var crown                          # crown.gd
var book := {}
var origin := Vector2.ZERO         # the picture's top left corner, in world units
var gates := {}                    # name -> {node, bars: Sprite2D, shape, open, t (0 shut .. 1 open), h, tiles}
var covers := {}                   # name -> Sprite2D (gone once seen)
var levers := {}                   # name -> {sprite, frames, t}
var opened := {}                   # gate name -> true (saved)
var pulled := {}                   # lever name -> true (saved)
var seen := {}                     # cover name -> true (saved)
var blocks: Array = []             # the book's solid boxes, in the picture's pixels (Rect2): what the crate must not be pushed into
var clock := 0.0
var fires := Fires.new()           # the moving torches, firepits, lava and totems (22 December)

# The Crane Yard's puzzle.
var poses: Array = []
var pose := 0                      # which of the crane's eight turns is drawn (0 east, 7 west: over the marks)
var pose_to := 0
var pose_t := 0.0
var stage := 0                     # 0 the crate is free, 1 on the marks, 2 the load is dropping, 3 broken open (the key lies there), 4 the key is taken
var stage_t := 0.0
var crate_at := Vector2.ZERO       # the crate's ground point (the picture's pixels)
var crane_node: Node2D
var crane_bits := {}               # crane, load, mast_front: Sprite2D
var shadow: Sprite2D
var capstan: Sprite2D
var capstan_frames: Array = []
var crate: Sprite2D
var crate_shape: CollisionShape2D
var key: Sprite2D
var padlock: Sprite2D
var falling: Sprite2D
var crate_room := Rect2()

# The maze's fire jets.
var jets: Array = []               # [{at (world), beat, n, sprite}]
var flames: Array = []             # [{tex, w, h}]
var burnt := {}                    # player index -> seconds until a jet can burn them again


func at(px: Vector2) -> Vector2:
	return origin + px * PX


func _v(a) -> Vector2:
	return Vector2(float(a[0]), float(a[1]))


func setup(crown_, plan: Dictionary) -> void:
	crown = crown_
	book = CrownPlan.book()
	origin = Vector2(plan["corner"]) * 32.0
	var world: Node2D = crown.world
	# Under the ground, the rooms' dark fading out into the land's own rock (the picture's canvas round the rooms is
	# clear: a flat black edge against the rock looked laid on top).
	for h in book.get("halo", []):
		var s := _flat(str(h["file"]), Vector2(float(h["x"]), float(h["y"])), -9)
		s.set_meta("land", true)
	for g in book["ground"]:
		var s := _flat(str(g["file"]), Vector2(0, float(g["y"])), -9)
		s.set_meta("land", true)
	fires.setup(self)
	for r in book["blocks"]:
		var box := Rect2(float(r[0]), float(r[1]), float(r[2]) - float(r[0]), float(r[3]) - float(r[1]))
		blocks.append(box)
		_box(box)
	var nav = crown.foes.nav if crown.foes != null else null
	if nav != null:
		for t in book.get("nav_stop", []):
			nav.block((plan["corner"] as Vector2i) + Vector2i(int(t[0]), int(t[1])))
		for r in book.get("no_nav", []):
			for y in range(int(r[1]), int(r[1]) + int(r[3])):
				for x in range(int(r[0]), int(r[0]) + int(r[2])):
					nav.block((plan["corner"] as Vector2i) + Vector2i(x, y))
	for name in book["gates"]:
		_make_gate(name, book["gates"][name], plan)
	for name in book["covers"]:
		var c: Dictionary = book["covers"][name]
		var s := _flat(str(c["file"]), Vector2(float(c["x"]), float(c["y"])), 20)
		covers[name] = s
	var its: Array = crown.game.interactables if crown.game != null and "interactables" in crown.game else []
	for name in book["levers"]:
		var l: Dictionary = book["levers"][name]
		var foot := _v(l["foot"])
		var s := _stood(l["frames"][0], foot)
		levers[name] = {"sprite": s, "frames": l["frames"], "foot": foot, "t": -1.0}
		its.append({"at": at(foot) - Vector2(0, 10), "radius": REACH, "lift": 60.0, "text": "Pull the lever",
			"can": func(_i): return not pulled.has(name) and _lever_shown(name), "use": func(_i): pull(name)})
	_make_crane(its, plan)
	_make_jets()
	if world != null:
		_show(true)


## A picture lying on the ground (or over everything: a cover), with its top left corner at `px`.
func _flat(file: String, px: Vector2, z: int) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = Art.texture(file)
	s.centered = false
	s.scale = Vector2(PX, PX)
	s.position = at(px)
	s.z_index = z
	s.add_to_group("unlit")
	crown.world.add_child(s)
	return s


## A picture standing in the world (sorted with whoever walks round it by `foot`): `info` is {file, x, y}.
func _stood(info: Dictionary, foot: Vector2) -> Sprite2D:
	var s := Sprite2D.new()
	s.centered = false
	s.scale = Vector2(PX, PX)
	s.add_to_group("unlit")
	crown.world.add_child(s)
	_lay(s, info, foot)
	return s


## `painted`: the ground point the picture was painted at, where the thing has moved since (the caged crate: without it
## the picture stayed where it was painted while the crate itself was pushed away; Darren, 22 December).
func _lay(s: Sprite2D, info: Dictionary, foot: Vector2, painted := Vector2.INF) -> void:
	var from := foot if painted == Vector2.INF else painted
	s.texture = Art.texture(str(info["file"]))
	s.position = at(foot) - Vector2(0, SORT_BIAS)
	s.offset = Vector2(float(info["x"]) - from.x, float(info["y"]) - from.y + SORT_BIAS / PX)


## A solid box (the picture's pixels) on the Scrapyard's body.
func _box(r: Rect2) -> CollisionShape2D:
	var shape := CollisionShape2D.new()
	var box := RectangleShape2D.new()
	box.size = r.size * PX
	shape.shape = box
	shape.position = at(r.get_center())
	crown.body.add_child(shape)
	return shape


# --- Gates ---------------------------------------------------------------------------------------

func _make_gate(name: String, g: Dictionary, plan: Dictionary) -> void:
	var foot := _v(g["foot"])
	var node := Node2D.new()
	node.position = at(foot) - Vector2(0, SORT_BIAS)
	node.add_to_group("unlit")
	crown.world.add_child(node)
	var b: Dictionary = g["bars"]
	var bars := Sprite2D.new()
	bars.texture = Art.texture(str(b["file"]))
	bars.centered = false
	bars.region_enabled = true
	bars.scale = Vector2(PX, PX)
	bars.position = (Vector2(float(b["x"]), float(b["y"])) - foot) * PX + Vector2(0, SORT_BIAS)
	node.add_child(bars)
	var f: Dictionary = g["frame"]
	var frame := Sprite2D.new()
	frame.texture = Art.texture(str(f["file"]))
	frame.centered = false
	frame.scale = Vector2(PX, PX)
	frame.position = (Vector2(float(f["x"]), float(f["y"])) - foot) * PX + Vector2(0, SORT_BIAS)
	node.add_child(frame)
	var k: Array = g["block"]
	var block := Rect2(float(k[0]), float(k[1]), float(k[2]) - float(k[0]), float(k[3]) - float(k[1]))
	var tiles: Array = []
	for ty in range(floori(block.position.y / 40.0), floori((block.end.y - 1.0) / 40.0) + 1):
		for tx in range(floori(block.position.x / 40.0), floori((block.end.x - 1.0) / 40.0) + 1):
			tiles.append((plan["corner"] as Vector2i) + Vector2i(tx, ty))
	gates[name] = {"node": node, "bars": bars, "shape": _box(block), "open": false, "t": 0.0, "h": float(b["h"]), "w": float(b["w"]),
		"tiles": tiles, "foot": foot}
	_gate_look(gates[name])


func _gate_look(g: Dictionary) -> void:
	var up: float = float(g["t"]) * float(g["h"])
	var bars: Sprite2D = g["bars"]
	bars.visible = float(g["t"]) < 1.0
	bars.region_rect = Rect2(0, floorf(up), float(g["w"]), float(g["h"]) - floorf(up))


func is_open(name: String) -> bool:
	return gates.has(name) and bool(gates[name]["open"])


func gate_feet(name: String) -> Vector2:
	return at(gates[name]["foot"]) if gates.has(name) else Vector2.ZERO


## Opens or shuts a gate. `keep` is whether the world remembers it (every gate but Rattlecrown's own door, which
## shuts behind the squad and opens again by the levers).
func set_gate(name: String, open: bool, at_once := false, keep := true) -> void:
	if not gates.has(name):
		return
	var g: Dictionary = gates[name]
	if keep:
		if open:
			opened[name] = true
		else:
			opened.erase(name)
	if bool(g["open"]) == open and not at_once:
		return
	g["open"] = open
	(g["shape"] as CollisionShape2D).set_deferred("disabled", open)
	var nav = crown.foes.nav if crown.foes != null else null
	if nav != null:
		for t in g["tiles"]:
			if open:
				nav.unblock(t)
			else:
				nav.block(t)
	if at_once:
		g["t"] = 1.0 if open else 0.0
		_gate_look(g)
	else:
		Sfx.play(crown.game, "gate", -9.0, 1.1 if open else 0.8)


func reveal(name: String, at_once := false) -> void:
	seen[name] = true
	if not covers.has(name):
		return
	var s: Sprite2D = covers[name]
	if at_once:
		s.queue_free()
		covers.erase(name)
	else:
		s.set_meta("fading", true)


func hidden(name: String) -> bool:
	return covers.has(name) and not (covers[name] as Sprite2D).has_meta("fading")


# --- Levers --------------------------------------------------------------------------------------

func _lever_shown(name: String) -> bool:
	return name != "furnace" or not hidden("maze")


func pull(name: String) -> bool:
	if pulled.has(name) or not levers.has(name):
		return false
	pulled[name] = true
	levers[name]["t"] = 0.0
	Sfx.play(crown.game, "click", -5.0, 0.6)
	Sfx.play(crown.game, "anvil", -14.0, 0.7)
	var left := 3 - pulled.size()
	if crown.loot != null:
		crown.loot.say("Rattlecrown's door is open" if left <= 0 else ("%d more lever%s for Rattlecrown's door" % [left, "" if left == 1 else "s"]))
	crown.on_lever()
	return true


func all_pulled() -> bool:
	return pulled.size() >= levers.size()


func _lever_look(name: String) -> void:
	var l: Dictionary = levers[name]
	var frames: Array = l["frames"]
	var k := frames.size() - 1 if pulled.has(name) else 0
	if float(l["t"]) >= 0.0:
		k = mini(int(float(l["t"]) / LEVER_TIME * float(frames.size())), frames.size() - 1)
	_lay(l["sprite"], frames[k], l["foot"])
	(l["sprite"] as Sprite2D).visible = _lever_shown(name)


# --- The room rules ------------------------------------------------------------------------------

func _tick_rules() -> void:
	var foes = crown.foes
	if foes == null:
		return
	var of: Dictionary = crown.group_of
	for name in ["gatehouse", "crane", "furnace"]:
		if name == "gatehouse" and crown.peace():
			continue                 # (Rattlecrown's own gate now: his_gate.gd)
		if not opened.has(name) and of.has(name) and crown.beaten_all(int(of[name])):
			set_gate(name, true)
			if name == "furnace":
				reveal("upper")
			crown.keep()
	if not opened.has("pen") and of.has("gatehouse") and (foes.fallen.get(int(of["gatehouse"]), {}) as Dictionary).has(4):
		set_gate("pen", true)
		crown.keep()
	if not opened.has("maze") and of.has("furnace"):
		if shamans_left(int(of["furnace"])) == 0:
			set_gate("maze", true)
			reveal("maze")
			crown.keep()


## How many of a room's shamans still stand (the Furnace's maze opens when none do: three of them since version 125).
func shamans_left(g: int) -> int:
	var foes = crown.foes
	if foes == null or g < 0 or g >= foes.plan.size():
		return 0
	var gone: Dictionary = foes.fallen.get(g, {})
	var members: Array = foes.plan[g]["members"]
	var n := 0
	for k in members.size():
		if str(members[k][0]) == "shaman" and not gone.has(k):
			n += 1
	return n


# --- The Crane Yard ------------------------------------------------------------------------------

func _make_crane(its: Array, plan: Dictionary) -> void:
	var c: Dictionary = book["crane"]
	poses = c["poses"]
	var foot := _v(c["foot"])
	crane_node = Node2D.new()
	crane_node.position = at(foot) - Vector2(0, SORT_BIAS)
	crane_node.add_to_group("unlit")
	crown.world.add_child(crane_node)
	for bit in ["crane", "load", "mast_front"]:
		var s := Sprite2D.new()
		s.centered = false
		s.scale = Vector2(PX, PX)
		crane_node.add_child(s)
		crane_bits[bit] = s
	shadow = _flat(str(poses[0]["load_shadow"]["file"]), Vector2.ZERO, -7)
	for f in c["capstan"]:
		capstan_frames.append(f)
	capstan = _stood(capstan_frames[0], _v(c["capstan_at"]))
	crate_at = _v(c["crate"]["ground"])
	crate = _stood(c["crate"], crate_at)
	var size := _v(c["crate_box"])
	crate_shape = _box(Rect2(crate_at - Vector2(size.x * 0.5, size.y), size))
	var k: Dictionary = c["key"]
	key = _stood(k, Vector2(float(k["x"]) + float(k["w"]) * 0.5, float(k["y"]) + float(k["h"])))
	falling = _flat(str(c["fall_top"]["file"]), Vector2.ZERO, 3)
	var pad: Dictionary = c["padlock"]
	padlock = Sprite2D.new()
	padlock.texture = Art.texture(str(pad["file"]))
	padlock.centered = false
	padlock.scale = Vector2(PX, PX)
	var house: Dictionary = gates["house"]
	padlock.position = (Vector2(float(pad["x"]), float(pad["y"])) - (house["foot"] as Vector2)) * PX + Vector2(0, SORT_BIAS)
	(house["node"] as Node2D).add_child(padlock)
	var room: Array = book["rooms"]["crane"]
	crate_room = Rect2(float(room[0]) * 40.0 + 4.0, float(room[1]) * 40.0 + 4.0, float(room[2]) * 40.0 - 8.0, float(room[3]) * 40.0 - 8.0)
	its.append({"at": at(_v(c["capstan_at"])) - Vector2(0, 30), "radius": REACH + 14.0, "lift": 96.0, "text": "Turn the capstan",
		"can": func(_i): return stage < 2 and pose == pose_to, "use": func(_i): turn()})
	its.append({"at": at(_v(c["crate_placed"]["ground"])) + Vector2(0, 24), "radius": REACH + 10.0, "lift": 40.0, "text": "Take the key",
		"can": func(_i): return stage == 3, "use": func(_i): take_key()})
	its.append({"at": at(house["foot"]) + Vector2(0, 18), "radius": REACH, "lift": 110.0, "text": "Unlock the crane house",
		"words": func(_i): return "Unlock the crane house" if stage >= 4 else "Padlocked: the key is in the barred crate",
		"can": func(_i): return not opened.has("house"), "use": func(_i): unlock()})


func _crate_rect(ground: Vector2) -> Rect2:
	var size := _v(book["crane"]["crate_box"])
	return Rect2(ground - Vector2(size.x * 0.5, size.y), size)


## May the crate stand with its ground point here (the picture's pixels)? Inside the yard's floor and clear of
## everything solid on it.
func crate_fits(ground: Vector2) -> bool:
	var r := _crate_rect(ground)
	if not crate_room.encloses(r):
		return false
	for b: Rect2 in blocks:
		if b.intersects(r):
			return false
	for name in ["crane", "house"]:
		if (gates[name]["foot"] as Vector2).distance_to(ground) < 110.0:
			return false          # (never left standing in a doorway)
	return true


func _tick_crate(delta: float) -> void:
	if stage != 0:
		return
	var r := _crate_rect(crate_at)
	var w := Rect2(at(r.position), r.size * PX)
	var reach := 16.0 + 5.0
	var push := Vector2.ZERO
	for p in crown.players:
		if not is_instance_valid(p) or p.is_down or p.frozen or p.input == null:
			continue
		var mv: Vector2 = p.input.move
		if mv.length() < 0.4:
			continue
		var d := Vector2(signf(mv.x), 0) if absf(mv.x) > absf(mv.y) else Vector2(0, signf(mv.y))
		var c: Vector2 = p.global_position
		var against := false
		if d.x > 0.0:
			against = c.x < w.position.x and w.position.x - c.x <= reach and c.y > w.position.y - 8.0 and c.y < w.end.y + 8.0
		elif d.x < 0.0:
			against = c.x > w.end.x and c.x - w.end.x <= reach and c.y > w.position.y - 8.0 and c.y < w.end.y + 8.0
		elif d.y > 0.0:
			against = c.y < w.position.y and w.position.y - c.y <= reach and c.x > w.position.x - 8.0 and c.x < w.end.x + 8.0
		else:
			against = c.y > w.end.y and c.y - w.end.y <= reach and c.x > w.position.x - 8.0 and c.x < w.end.x + 8.0
		if against:
			push = d
			break
	if push == Vector2.ZERO:
		return
	var to := crate_at + push * float(PUSH) * delta / PX
	if not crate_fits(to):
		return
	crate_at = to
	if int(clock * 6.0) != int((clock - delta) * 6.0):
		var puff := Foe.play_shot(crate, "pebble_puff", at(crate_at - push * 50.0) + Vector2(0, -6))
		if puff != null:
			puff.z_index = 0
	var spot := _v(book["crane"]["crate_placed"]["ground"])
	if crate_at.distance_to(spot) <= SNAP:
		crate_at = spot
		stage = 1
		Sfx.play(crown.game, "thud", -6.0, 0.8)
		crown.keep()
	_crane_look()


## The capstan swings the crane over the marks, or back.
func turn() -> bool:
	if stage >= 2 or pose != pose_to:
		return false
	pose_to = 0 if pose > 0 else poses.size() - 1
	pose_t = 0.0
	Sfx.play(crown.game, "gate", -12.0, 1.5)
	return true


func take_key() -> bool:
	if stage != 3:
		return false
	stage = 4
	Sounds.play(crown.game, "pick_up", "pickup", -8.0, 1.0)
	if crown.loot != null:
		crown.loot.say("The crane house key")
	_crane_look()
	crown.keep()
	return true


func unlock() -> bool:
	if opened.has("house"):
		return false
	if stage < 4:
		Sounds.play(crown.game, "ui_no", "click", -8.0, 0.6)
		return false
	Sfx.play(crown.game, "click", -5.0, 1.3)
	set_gate("house", true)
	_crane_look()
	crown.keep()
	return true


func _tick_crane(delta: float) -> void:
	if pose != pose_to:
		pose_t += delta
		capstan.visible = true
		_lay(capstan, capstan_frames[int(clock * 12.0) % capstan_frames.size()], _v(book["crane"]["capstan_at"]))
		if pose_t >= TURN_STEP:
			pose_t -= TURN_STEP
			pose += 1 if pose_to > pose else -1
			Sfx.play(crown.game, "click", -16.0, 0.8)
			_crane_look()
	if stage == 1 and pose == poses.size() - 1 and pose_to == pose:
		stage_t += delta
		if stage_t >= DROP_WAIT:
			stage = 2
			stage_t = 0.0
			_crane_look()
	elif stage == 1:
		stage_t = 0.0
	elif stage == 2:
		stage_t += delta
		var c: Dictionary = book["crane"]
		var k := clampf(stage_t / DROP_TIME, 0.0, 1.0)
		falling.position = at(Vector2(float(c["fall_top"]["x"]), lerpf(float(c["fall_top"]["y"]), float(c["fall_bottom"]["y"]), k * k)))
		if stage_t >= DROP_TIME:
			stage = 3
			Sfx.play(crown.game, "slam", -3.0, 0.8)
			Sfx.play(crown.game, "anvil", -10.0, 0.5)
			for n in 5:
				var puff := Foe.play_shot(crate, "pebble_puff", at(crate_at + Vector2(-70.0 + 35.0 * float(n), -10.0 - 8.0 * float(n % 2))))
				if puff != null:
					puff.z_index = 0
			for p in crown.players:
				if is_instance_valid(p) and p.rig != null:
					p.rig.add_shake(5.0)
					break
			if crown.loot != null:
				crown.loot.say("The crate is broken open")
			_crane_look()
			crown.keep()


## Every piece of the Crane Yard as the puzzle stands.
func _crane_look() -> void:
	var c: Dictionary = book["crane"]
	var p: Dictionary = poses[pose]
	var foot := _v(c["foot"])
	var order: Array = p["order"]
	for bit in crane_bits:
		var s: Sprite2D = crane_bits[bit]
		s.visible = order.has(bit) and p.has(bit) and (bit != "load" or stage < 2)
		if s.visible:
			s.texture = Art.texture(str(p[bit]["file"]))
			s.position = (Vector2(float(p[bit]["x"]), float(p[bit]["y"])) - foot) * PX + Vector2(0, SORT_BIAS)
			s.reset_physics_interpolation()        # each turn is another picture at another place: it must not slide there
			crane_node.move_child(s, mini(order.find(bit), crane_node.get_child_count() - 1))
	shadow.visible = stage < 2
	shadow.texture = Art.texture(str(p["load_shadow"]["file"]))
	shadow.position = at(Vector2(float(p["load_shadow"]["x"]), float(p["load_shadow"]["y"])))
	shadow.reset_physics_interpolation()
	falling.visible = stage == 2
	if stage == 2:
		falling.position = at(Vector2(float(c["fall_top"]["x"]), float(c["fall_top"]["y"])))
	if stage >= 3:
		_lay(crate, c["smashed"], _v(c["crate_placed"]["ground"]) + Vector2(0, 30))
	elif stage >= 1:
		_lay(crate, c["crate_placed"], crate_at, _v(c["crate_placed"]["ground"]))
	else:
		_lay(crate, c["crate"], crate_at, _v(c["crate"]["ground"]))
	var r := _crate_rect(crate_at)
	crate_shape.position = at(r.get_center())
	key.visible = stage == 3
	padlock.visible = not opened.has("house")
	if pose == pose_to:
		_lay(capstan, capstan_frames[0], _v(c["capstan_at"]))


# --- The fire jets -------------------------------------------------------------------------------

func _make_jets() -> void:
	var j: Dictionary = book["jets"]
	for f in j["flames"]:
		flames.append({"tex": Art.texture(str(f["file"])), "w": float(f["w"]), "h": float(f["h"])})
	var n := 0
	for pair in j["pairs"]:
		for g in pair["grates"]:
			var s := Sprite2D.new()
			s.centered = false
			s.region_enabled = true
			s.scale = Vector2(PX, PX)
			s.add_to_group("unlit")
			s.position = at(_v(g) + Vector2(0, 4)) - Vector2(0, SORT_BIAS)
			s.visible = false
			crown.world.add_child(s)
			jets.append({"at": at(_v(g)), "beat": int(pair["beat"]), "n": n, "sprite": s})
		n += 1


## How far through its burn a pair on this beat is: under 0 while it rests.
func jet_time(beat: int) -> float:
	var j: Dictionary = book["jets"]
	var burn := float(j["burn"])
	var whole := burn + float(j["rest"])
	var t := fposmod(clock + (0.0 if beat == 1 else burn), whole)
	return t if t < burn else -1.0


func _tick_jets(delta: float) -> void:
	for i in burnt.keys():
		burnt[i] = float(burnt[i]) - delta
		if float(burnt[i]) <= 0.0:
			burnt.erase(i)
	if hidden("maze"):
		return
	var j: Dictionary = book["jets"]
	var grow: Array = j["grow"]
	var fps := float(j["fps"])
	for jet in jets:
		var s: Sprite2D = jet["sprite"]
		var t := jet_time(int(jet["beat"]))
		s.visible = t >= 0.0
		if t < 0.0:
			continue
		var k := int(t * fps)
		var f: Dictionary = flames[(k + int(jet["n"])) % flames.size()]
		var share := float(grow[mini(k, grow.size() - 1)])
		var h := roundf(float(f["h"]) * share)
		s.texture = f["tex"]
		s.flip_h = int(jet["n"]) % 2 == 1
		s.region_rect = Rect2(0, float(f["h"]) - h, float(f["w"]), h)
		s.offset = Vector2(-floorf(float(f["w"]) * 0.5), -h + SORT_BIAS / PX)
		if k < 1:
			continue
		for p in crown.players:
			if is_instance_valid(p) and not p.is_down and not burnt.has(int(p.index)) and p.invuln <= 0.0 \
					and (p.global_position + Vector2(0, 8)).distance_to(jet["at"]) <= float(JET_REACH) + 6.0:
				burnt[int(p.index)] = float(JET_AGAIN)
				p.take_damage(float(JET), jet["at"], null)


# --- Each tick, and the save ---------------------------------------------------------------------

func tick(delta: float) -> void:
	clock += delta
	for name in gates:
		var g: Dictionary = gates[name]
		var to := 1.0 if bool(g["open"]) else 0.0
		if float(g["t"]) != to:
			g["t"] = move_toward(float(g["t"]), to, delta / GATE_TIME)
			_gate_look(g)
	for name in covers.keys():
		var s: Sprite2D = covers[name]
		if s.has_meta("fading"):
			s.modulate.a = maxf(s.modulate.a - delta / FADE, 0.0)
			if s.modulate.a <= 0.0:
				s.queue_free()
				covers.erase(name)
	for name in levers:
		var l: Dictionary = levers[name]
		if float(l["t"]) >= 0.0:
			l["t"] = float(l["t"]) + delta
			if float(l["t"]) >= LEVER_TIME:
				l["t"] = -1.0
		_lever_look(name)
	_tick_rules()
	_tick_crate(delta)
	_tick_crane(delta)
	_tick_jets(delta)
	fires.tick(clock, _view())


## What the screen shows, with a little to spare (nothing known: an empty box, and every fire is stepped).
func _view() -> Rect2:
	for p in crown.players:
		if is_instance_valid(p) and p.rig != null and p.rig.has_method("view_rect"):
			return (p.rig.view_rect() as Rect2).grow(Fires.EDGE)
	return Rect2()


## Everything as the saved state has it, at once.
func _show(at_once := true) -> void:
	for name in gates:
		if name != "throne" and name != "main":
			set_gate(name, opened.has(name), at_once)
	for name in ["upper", "maze"]:
		if seen.has(name):
			reveal(name, true)
	for name in levers:
		_lever_look(name)
	_crane_look()


func data() -> Dictionary:
	return {"opened": opened.keys(), "pulled": pulled.keys(), "seen": seen.keys(), "stage": stage, "pose": pose_to,
		"crate": [crate_at.x, crate_at.y]}


func set_data(d) -> void:
	opened = {}
	pulled = {}
	seen = {}
	stage = 0
	pose = 0
	pose_to = 0
	crate_at = _v(book["crane"]["crate"]["ground"])
	if d is Dictionary:
		for pair in [["opened", opened, gates], ["pulled", pulled, levers], ["seen", seen, book["covers"]]]:
			if d.get(pair[0]) is Array:
				for name in d[pair[0]]:
					if (pair[2] as Dictionary).has(str(name)):
						(pair[1] as Dictionary)[str(name)] = true
		if d.get("stage") is int or d.get("stage") is float:
			stage = clampi(int(d["stage"]), 0, 4)
			if stage == 2:
				stage = 1              # (saved mid-drop: it drops again)
		if d.get("pose") is int or d.get("pose") is float:
			pose = clampi(int(d["pose"]), 0, poses.size() - 1)
			pose_to = pose
		var c = d.get("crate")
		if stage == 0 and c is Array and (c as Array).size() == 2 and crate_fits(Vector2(float(c[0]), float(c[1]))):
			crate_at = Vector2(float(c[0]), float(c[1]))
		elif stage >= 1:
			crate_at = _v(book["crane"]["crate_placed"]["ground"])
	_show(true)
