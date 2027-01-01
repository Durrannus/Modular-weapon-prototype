extends Node2D
## The Old Quarry's jobs (the Game Bible, Highlands doc, "Places and quests", Old Quarry). Where they are on a land
## is quarry_plan.gd's; this is what happens there.
##
## THE BLASTING JOB (Darren, 2 December 2026): "Split's keepers' shrine is sealed behind a big natural rockfall of a
## few huge rounded boulders, clearly bigger than rock tiles. No pickaxe breaks it. Old goblin blasting kegs lie around
## the Quarry, some in camps, some in awkward spots. Carrying a keg you move slowly and can't attack; one button drops
## or picks it up at any time (needs a controller binding). Kegs don't explode when hit. A goblin may grab a keg left
## behind and drag it back to camp; with no goblins left, a keg left off screen goes back where it started. Place a
## keg against the rockfall and light it: each blast cracks the boulders further, the third breaks them open. Split
## sits on the shrine."
##
## DARREN'S TEST, 29 December: kegs "needed to be really specificall placed to be able to light", "moved back and enemies
## spawned back within one night which seemed fast", the room behind the rocks "has to be hidden" and holds "just a decenmt
## chest" (Split went to the Shale Wyrm), and the foreman's hut "needs top be a keg job".
##
## AND 30 December: "don't snap kegs into place from 6 tiles away, the range of explosion on kegs is big so just make them
## placeable again and to light them you use a torch or lantern."
##
## THE CELLAR KEY "hangs on an old foreman's hook inside a collapsed hut". A keg blown up near its doorway opens it. It opens
## the Watchpost's cellar (that place's own batch); here it is found and carried.
##
## What the Bible does not say, and is Claude's (all of it in the README as Claude's choices):
##   - the one button is the use button (A on a controller, F): on a keg it picks it up, with a keg in your arms it
##     puts it down wherever you stand. A dodge puts it down too, so in a fight (where A is only the dodge) A still
##     lets go of it. Carrying, you have no weapon, rune or tool.
##   - put down, a keg stands a step before you, wherever that is open ground, else at your feet.
##   - any keg is lit anywhere: with a wall torch or a tin lantern picked on the hotbar the use button lights the fuse (nothing
##     is used up); with anything else in hand it picks the keg up.
##     You step up to it and hold the flame to the fuse (light_move.gd).
##   - what counts is the blast: if BLAST reaches the rockfall's face with no rock, wall or shut door between, the boulders
##     crack; if it reaches the hut's doorway, that opens; one keg can do both. The prompt says when a keg stands (or the one
##     in your arms would stand) near enough. No goblin fetches such a keg and it goes nowhere.
##   - five lie about, three break the rockfall and one opens the hut. Whenever fewer whole ones are left than are still
##     needed, a spent one lies where it started again (out of sight of everybody). So none is ever wasted for good.
##   - looking at the rockfall or at the doorway says what they want.
##   - the fuse burns FUSE seconds; the blast hurts and throws back whoever it reaches, players and enemies. It breaks
##     nothing that was built, and lights no other keg.
##   - goblins: a keg that lies about, away from the camp, with nobody near for GRAB_AFTER seconds is fetched by one of the
##     Quarry's own goblins that is not fighting (never the elite), who walks to it and drags it to the camp. A fight
##     stops the errand and the keg lies where it was dropped.
##   - a keg nobody is near (OFF_SCREEN tiles) for HOME_AFTER seconds (a whole day and night) goes back where it started,
##     unless it lies in the goblins' camp while goblins live there.
##   - the world's save keeps how far the rockfall is broken, which kegs are spent, where the others lie, and whether
##     the key was taken. The key itself is a thing of the taker's inventory (a quest thing: green, one to a slot).
##
## EVERY PICTURE HERE IS A STAND-IN (art/quarry/, tools/new_art/make_quarry.py): the rockfall is the approved
## boulders piled up with cracks drawn on, the keg is the Roost's approved barrel made small with a fuse, the hut's
## timbers, the hook and the key are drawn by code, and nobody has a picture for carrying or dragging a keg (it is
## drawn in front of whoever carries it, and behind them when they face away).

const GrownFoot := preload("res://scripts/highlands/grown_foot.gd")
const LightMove := preload("res://scripts/highlands/light_move.gd")
const CarryLook := preload("res://scripts/highlands/carry_look.gd")
const PaintedLand := preload("res://scripts/highlands/painted_land.gd")
const Threat := preload("res://scripts/foes/threat.gd")
const Art := preload("res://scripts/art.gd")
const UniqueFx := preload("res://scripts/weapon/unique_fx.gd")
const LandMap := preload("res://scripts/highlands/land_map.gd")
const Sim := preload("res://scripts/sim.gd")
const Sfx := preload("res://scripts/sfx.gd")
const Sounds := preload("res://scripts/sounds.gd")
const Rumble := preload("res://scripts/rumble.gd")
const Drops := preload("res://scripts/highlands/drops.gd")
const Warn := preload("res://scripts/fx/warn.gd")
const Heard := preload("res://scripts/highlands/noise.gd")

const KEY := "cellar_key"
const BLASTS := 3                    # blasts that break the rockfall open (its pictures: whole, cracked, cracked through)
const MAP_UNIT := 2.0                # world units to one of the map's pixels
const BOUGHT := 100               # a bought keg's number is this or more
const PX := Art.NEW_PX               # world units to one of the pictures' pixels
const TILE := 32.0
const SORT_BIAS := 14.0              # as land_view.gd: players sort by their middle, things by their feet
const REACH := 50.0                  # how near a keg you stand to pick it up or light it
const ROLLS := 0.4                   # seconds a keg takes up into your arms
const LIGHTERS := ["wall_torch", "tin_lantern"]     # in the hand, one of these lights a fuse
const HOOK_REACH := 44.0
const HEARD := 1100.0                # how far a keg going up is heard by the land's animals (world units)
const CAMP_NEAR := 4.5               # tiles: a keg this near the camp's middle is in the camp

static var KEG_PACE := 0.55          # carrying a keg you walk at this share of your speed
static var FUSE := 3.0               # seconds a lit fuse burns
static var BLAST := 92.0             # world units: what a blast reaches
static var BLAST_HURT := 22.0        # what a blast does to a player in it
static var BLAST_FOE := 60.0         # and to an enemy
static var BLAST_STUN := 1.2         # seconds an enemy caught in it is stunned
static var BLAST_PUSH := 300.0       # how hard an enemy is thrown back
static var GRAB_AFTER := 60.0        # seconds a keg lies with nobody near before a goblin goes for it
static var GRAB_NEAR := 7.0          # tiles: "near"
static var GRAB_FAR := 40.0          # tiles: a goblin goes no further than this for a keg
static var HOME_AFTER := 720.0       # seconds a keg lies off screen before it goes back where it started (a day and a night)
static var OFF_SCREEN := 16.0        # tiles from everybody: off screen

const SAYS := {
	"crack_1": "The boulders crack.",
	"crack_2": "The boulders are split through. One more blast.",
	"open": "The rockfall breaks open!",
	"hut": "The doorway blows clear. There is a small room behind it.",
	"look": "Boulders, wedged tight. No pickaxe will shift them. Put one of the goblins' blasting kegs down near them, and light it with a torch or lantern.",
	"look_door": "The doorway has come down, beams and rock together. A blasting keg put down near it would clear it. A torch or lantern lights one.",
	"near": "Near enough. Light it with a torch or lantern in your hand, then get well back.",
	"key": "The cellar key, off the foreman's hook. Something is locked with it.",
	"dragged": "A goblin is dragging a keg back to camp.",
}


## A node that draws what it is told to.
class Piece extends Node2D:
	var draws := Callable()
	func _draw() -> void:
		if draws.is_valid():
			draws.call(self)


class Keg extends RefCounted:
	var id := 0
	var bought := false              # a goblin trader's (goblin_trade.gd): it stays where it is put, and there is no other when it is spent
	var home := Vector2.ZERO         # where it started, the map's pixels (its foot)
	var at := Vector2.ZERO           # where it is now
	var state := "ground"            # ground, carried, dragged, lit, spent
	var who := -1                    # the player carrying it
	var by = null                    # the goblin dragging it
	var fuse := 0.0
	var alone := 0.0                 # seconds with nobody near
	var far := 0.0                   # seconds off screen
	var node: Piece
	var ring: Piece                  # the danger ring's node while its fuse burns (nothing is drawn since version 172: fx/warn.gd)
	var it := {}                     # its entry in the game's interactables
	var earth: Sprite2D              # the way's earth over its foot where it stands now (null: none), ...
	var earth_at := Vector2.INF      # ... worked out for this place
	var from := Vector2.ZERO         # picked up: where it stood (the map's pixels), ...
	var roll := 0.0                  # ... and the seconds its way up into your arms still takes


var game                             # the Highlands scene (interactables, tools, loot, foes, save_now)
var map: LandMap
var world: Node2D                    # the y-sorted layer everything stands in
var players: Array = []
var plan := {}
var kegs: Array = []                 # of Keg
var arms: Array = []                 # one CarryLook for each player
var lighting: Array = []             # one LightMove for each player
var stage := 0                       # blasts the rockfall has taken
var key_taken := false
var clock := 0.0
var sheet: Texture2D
var book := {}
var body: StaticBody2D               # what stops you at the rockfall
var under: Piece                     # on the ground under everything: shadows, the danger ring
var fall: Piece                      # the rockfall (open: the half of what is left that lies nearer you)
var fall_back: Piece                 # open: the half that lies further off
var fall_rect := Rect2()             # world units
var hut: Piece
var hook: Piece
var hut_open := false
var drops: Array = []                # each player's "put it down" entry in the interactables
var errand := {}                     # a goblin fetching a keg: {foe, keg, home (its own), to (world), drag}
var told_drag := false
var told_near := false

func ok() -> bool:
	return not plan.is_empty() and bool(plan.get("ok", false))


func setup(plan_: Dictionary) -> void:
	plan = plan_
	if plan.is_empty():
		return
	book = (Art.json("quarry/quarry.json").get("pieces", {}) as Dictionary)
	sheet = Art.texture("quarry/quarry.png")
	under = Piece.new()
	under.z_index = -9
	under.draws = _draw_under
	add_child(under)
	if ok():
		_make_fall()
		for k in (plan["kegs"] as Array).size():
			_make_keg(k, plan["kegs"][k]["foot"])
		for i in players.size():
			_make_drop(i)
	if bool((plan["hut"] as Dictionary).get("ok", false)):
		_make_hut()
	_show()


## Is the hut's doorway a keg's to open? (Without a rockfall there are no kegs, and a pickaxe opens it as before.)
func door_job() -> bool:
	return ok() and bool((plan["hut"] as Dictionary).get("ok", false))


# --- The rockfall ------------------------------------------------------------------------------------

func _make_fall() -> void:
	var lo := Vector2i(1 << 20, 1 << 20)
	var hi := -lo
	for t: Vector2i in plan["fall"]:
		lo = Vector2i(mini(lo.x, t.x), mini(lo.y, t.y))
		hi = Vector2i(maxi(hi.x, t.x), maxi(hi.y, t.y))
	fall_rect = Rect2(Vector2(lo) * TILE, Vector2(hi - lo + Vector2i.ONE) * TILE)
	body = StaticBody2D.new()
	body.collision_layer = 4         # as the land's rock (land_view.gd)
	body.collision_mask = 0
	var shape := CollisionShape2D.new()
	var box := RectangleShape2D.new()
	box.size = fall_rect.size
	shape.shape = box
	shape.position = fall_rect.get_center()
	body.add_child(shape)
	add_child(body)
	fall_back = Piece.new()
	fall_back.draws = func(n: Piece) -> void: _draw_fall(n, true)
	world.add_child(fall_back)
	fall = Piece.new()
	fall.draws = func(n: Piece) -> void: _draw_fall(n, false)
	fall.position = Vector2(fall_rect.get_center().x, fall_rect.end.y - 1.0) - Vector2(0, SORT_BIAS)
	world.add_child(fall)
	_block(true)
	_look_at(Vector2(plan["front"]) * MAP_UNIT - Vector2(plan["dir"]) * 14.0, 62.0, "Look at the boulders", "look", func(): return not is_open())


## Words for whoever stops at something shut, with no keg in their arms and none standing there.
func _look_at(at: Vector2, radius: float, text: String, says: String, shut_: Callable) -> void:
	if game == null or not ("interactables" in game):
		return
	game.interactables.append({"at": at, "radius": radius, "lift": 58.0, "text": text,
		"can": func(i): return shut_.call() and carried_by(i) == null and not _any_keg_by(at), "use": func(_i): _tell(SAYS[says])})


func _any_keg_by(at: Vector2) -> bool:
	return kegs.any(func(keg): return keg.state in ["ground", "lit"] and _world(keg.at).distance_to(at) < 90.0)


func is_open() -> bool:
	return stage >= BLASTS


## The rockfall's tiles are shut to whoever finds a way by the tiles (the enemies), or open again.
func _block(on: bool) -> void:
	if game == null or not ("foes" in game) or game.foes == null or game.foes.nav == null:
		return
	for t: Vector2i in plan["fall"]:
		if on:
			game.foes.nav.block(t)
		else:
			game.foes.nav.unblock(t)


func _open_name() -> String:
	return "rockfall_open_across" if (plan["dir"] as Vector2i).x != 0 else "rockfall_open"


## What shows of the rockfall and the hut for how things stand now.
func _show() -> void:
	if body != null:
		var open := is_open()
		for c in body.get_children():
			if c is CollisionShape2D:
				(c as CollisionShape2D).set_deferred("disabled", open)
		if open:
			_block(false)
		var e: Dictionary = book.get(_open_name(), {})
		var back_foot := float((e.get("back_foot", 60)))
		var foot: Array = e.get("foot", [52, 104])
		fall_back.visible = open
		fall_back.position = fall.position + Vector2(0, (back_foot - float(foot[1])) * PX)
		fall.queue_redraw()
		fall_back.queue_redraw()
	if hut != null:
		hut.queue_redraw()
		hook.visible = hut_open
		hook.queue_redraw()


func _draw_fall(n: Piece, back: bool) -> void:
	if sheet == null:
		return
	var name := "rockfall_%d" % stage if not is_open() else _open_name()
	var e: Dictionary = book.get(name, {})
	if e.is_empty():
		return
	var b: Array = e["box"]
	var foot: Array = e["foot"]
	var src := Rect2(b[0], b[1], b[2], b[3])
	var origin := Vector2(-float(foot[0]), -float(foot[1])) * PX + Vector2(0, SORT_BIAS)
	if is_open():
		# What is left lies in two halves, each sorted by its own foot, so you walk between them.
		var split := float(e.get("split", b[3] / 2))
		var back_foot := float(e.get("back_foot", split))
		if back:
			src = Rect2(b[0], b[1], b[2], split)
			origin = Vector2(-float(foot[0]), -back_foot) * PX + Vector2(0, SORT_BIAS)
		else:
			src = Rect2(b[0], b[1] + split, b[2], b[3] - split)
			origin += Vector2(0, split * PX)
	elif back:
		return
	Art.saw(n, Rect2(origin, src.size * PX))
	n.draw_texture_rect_region(sheet, Rect2(origin, src.size * PX), src)


## A keg blew against it.
func _crack() -> void:
	if is_open():
		return
	stage += 1
	if is_open():
		if game != null and game.has_method("find_room"):
			game.find_room(int(plan.get("veil", -1)))
		_tell(SAYS["open"])
		Sfx.play(game, "rumble", -6.0, 0.7)
		Sfx.play(game, "gate", -8.0, 0.7)
		for k in 14:
			_chip(fall_rect.get_center() + Vector2(randf_range(-28, 28), randf_range(-28, 28)), 1.6)
	else:
		_tell(SAYS["crack_%d" % stage])
		Sfx.play(game, "rumble", -9.0, 1.1)
	_show()


# --- The kegs ------------------------------------------------------------------------------------------

## What a blast at this place (the map's pixels, a keg's foot) opens: {fall, hut}. It is measured to the nearest edge of the
## rockfall's face, or of the hut's doorway, that nothing solid stands before.
func reaches(at: Vector2) -> Dictionary:
	var out := {"fall": false, "hut": false}
	if ok() and not is_open():
		var dir := Vector2(plan["dir"])
		out["fall"] = _touches(at, _world(plan["front"]), dir, 30.0)
	if door_job() and not hut_open:
		var wall: Vector2i = plan["hut"]["wall"]
		out["hut"] = _touches(at, Vector2(wall.x + 0.5, wall.y + 1.0) * TILE, Vector2.UP, 14.0)
	return out


## Does a blast at `at` touch an edge that is `half` long either side of `mid`, and faces away from `into`?
func _touches(at: Vector2, mid: Vector2, into: Vector2, half: float) -> bool:
	var foot := _world(at)
	var from := foot - Vector2(0, 8)          # (as `_blast`)
	if from.distance_to(mid) > float(BLAST) + half:
		return false
	var along := Vector2(absf(into.y), absf(into.x))
	for k in range(-6, 7):
		var edge := mid + along * half * float(k) / 6.0
		if from.distance_to(edge) <= float(BLAST) and _in_sight(foot, edge - into * 3.0):
			return true
	return false


func _near_enough(at: Vector2) -> bool:
	var r := reaches(at)
	return r["fall"] or r["hut"]


## The same in a prompt's few words: " (boulders in reach)", or "" if it opens nothing.
func _reach_words(at: Vector2, more := "") -> String:
	var r := reaches(at)
	var what := " and ".join(["boulders", "doorway"].filter(func(w): return r["fall" if w == "boulders" else "hut"]))
	var bits: Array = ([what + " in reach"] if what != "" else []) + ([more] if more != "" else [])
	return " (%s)" % ": ".join(bits) if not bits.is_empty() else ""


## How many whole kegs are still needed: for the boulders, and one for the hut.
func needed() -> int:
	return (BLASTS - stage) + (1 if door_job() and not hut_open else 0)


## Never fewer kegs than are needed: a spent one lies where it started again, once nobody is by to see it.
func _tick_enough() -> void:
	var whole := 0
	for keg: Keg in kegs:
		whole += 1 if keg.state != "spent" and keg.state != "lit" and not keg.bought else 0
	for keg: Keg in kegs:
		if whole >= needed():
			return
		if keg.state == "spent" and not keg.bought and _nearest_player(keg.home) > float(OFF_SCREEN):
			keg.state = "ground"
			keg.at = keg.home
			whole += 1
			_place(keg)


func _make_keg(k: int, foot: Vector2) -> Keg:
	var keg := Keg.new()
	keg.id = k
	keg.home = foot
	keg.at = keg.home
	keg.node = Piece.new()
	keg.node.draws = func(n: Piece) -> void: _draw_keg(n, keg)
	world.add_child(keg.node)
	# The ring is a node of its own at the keg: the danger art sets its own place when drawn (warn.gd).
	keg.ring = Piece.new()
	keg.ring.z_index = -9
	keg.ring.visible = false
	keg.ring.draws = func(n: Piece) -> void:
		var burnt := 1.0 - keg.fuse / maxf(float(FUSE), 0.01)
		if not Warn.circle(n, float(BLAST), burnt):
			n.draw_arc(Vector2.ZERO, float(BLAST), 0.0, TAU, 48, Color(Warn.HOT, 0.8), 2.0)
	add_child(keg.ring)
	keg.it = {"at": Vector2.ZERO, "radius": REACH, "text": "Pick up the blasting keg",
		"lift_for": func(i): return Drops.clear_of(_world(keg.at), float(book["keg"]["foot"][1]) * PX + 14.0, players[i]),
		"words": func(i): return _keg_words(keg, i),
		"can": func(i): return keg.state == "ground" and carried_by(i) == null,
		"use": func(i): _use_keg(keg, i)}
	if game != null and "interactables" in game:
		game.interactables.append(keg.it)
	kegs.append(keg)
	_place(keg)
	return keg


## A KEG BOUGHT OF A GOBLIN TRADER stands at `at` (world units) from now on. It is a keg like the others, only nobody fetches it, it
## goes nowhere by itself, and once it is spent it is gone.
func add_keg(at: Vector2) -> void:
	var most: int = kegs.reduce(func(n, keg): return maxi(n, keg.id), BOUGHT - 1)
	_make_keg(most + 1, at / MAP_UNIT).bought = true


## How many bought ones stand within `near` of a place (world units).
func bought_near(at: Vector2, near := 260.0) -> int:
	return kegs.filter(func(keg): return keg.bought and keg.state == "ground" and _world(keg.at).distance_to(at) < near).size()


## Those that are spent are gone.
func _clear_spent() -> void:
	for keg: Keg in kegs.filter(func(k): return k.bought and k.state == "spent"):
		kegs.erase(keg)
		keg.node.queue_free()
		keg.ring.queue_free()
		game.interactables.erase(keg.it)


## With a keg in your arms the use button puts it down, wherever you stand: an entry that goes about with you.
func _make_drop(i: int) -> void:
	var it := {"at": Vector2.ZERO, "radius": 60.0, "lift": 62.0, "text": "Put the keg down",
		"words": func(j): return _drop_words(j),
		"can": func(j): return j == i and carried_by(i) != null,
		"use": func(j): put_down(j)}
	drops.append(it)
	if game != null and "interactables" in game:
		game.interactables.append(it)


func _drop_words(i: int) -> String:
	return "Put the keg down" + _reach_words(_lands(i))


func _keg_words(keg: Keg, i: int) -> String:
	if lighter(i):
		return "Light the fuse" + _reach_words(keg.at)
	return "Pick up the keg" + _reach_words(keg.at, "a torch or lantern lights it")


## Has player i something in their hand that lights a fuse?
func lighter(i: int) -> bool:
	if game == null or not ("tools" in game) or game.tools == null or i < 0 or i >= game.tools.hands.size():
		return false
	return game.tools.slot_of(i, game.tools.hands[i].slot) in LIGHTERS


## The keg player i carries, or null.
func carried_by(i: int):
	for keg: Keg in kegs:
		if keg.state == "carried" and keg.who == i:
			return keg
	return null


func _foot_of(p) -> Vector2:
	return (p.global_position + Vector2(0, SORT_BIAS)) / MAP_UNIT


func _world(at: Vector2) -> Vector2:
	return at * MAP_UNIT


## The node and the prompt follow where a keg is.
func _place(keg: Keg) -> void:
	var w := _world(keg.at)
	keg.node.visible = keg.state != "spent"
	if keg.state == "carried" and keg.who >= 0 and keg.who < players.size() and is_instance_valid(players[keg.who]):
		# In front of whoever carries it; behind them when they face away (the body is in front then).
		var p = players[keg.who]
		keg.node.position = p.global_position + Vector2(0, -1.0 if str(p.facing) == "up" else 1.0)
	else:
		keg.node.position = _world(keg.at) - Vector2(0, SORT_BIAS)
	keg.it["at"] = w - Vector2(0, 12)
	keg.ring.position = w - Vector2(0, 6)
	keg.ring.visible = keg.state == "lit"
	keg.ring.queue_redraw()
	keg.node.queue_redraw()
	_in_earth(keg)


## How much of its way up into the arms a keg has still to go (1 at the start, 0 there).
func _rolling(keg: Keg) -> float:
	var k := clampf(keg.roll / ROLLS, 0.0, 1.0)
	return k * k * (3.0 - 2.0 * k)


func _use_keg(keg: Keg, i: int) -> void:
	if keg.state != "ground" or carried_by(i) != null:
		return
	if lighter(i):
		keg.state = "lit"
		keg.fuse = float(FUSE) + _reach_out(i).start(players[i], _world(keg.at), game.tools.slot_of(i, game.tools.hands[i].slot), SORT_BIAS, func(feet): return _open_at(feet / MAP_UNIT))
		if not errand.is_empty() and errand["keg"] == keg:
			_end_errand()
		return
	keg.state = "carried"
	keg.who = i
	keg.roll = ROLLS
	_arms(i).lift(players[i], _world(keg.at) - _feet_of(players[i]))
	keg.from = keg.at
	keg.alone = 0.0
	keg.far = 0.0
	if not errand.is_empty() and errand["keg"] == keg:
		_end_errand()
	if game != null and "tools" in game and game.tools != null:
		game.tools.hold_weapon(i)          # (whatever tool was in the hand is put away)
	Sounds.play(game, "pick_up", "pickup", -8.0, 0.7)
	_place(keg)


## How player i lifts, carries and puts down a keg (carry_look.gd).
func _arms(i: int) -> CarryLook:
	while arms.size() <= i:
		arms.append(CarryLook.new())
	return arms[i]


## Player i holding a torch or a lantern out to a fuse (light_move.gd).
func _reach_out(i: int) -> LightMove:
	while lighting.size() <= i:
		lighting.append(LightMove.new())
	return lighting[i]


## Does its fuse burn yet? (Not while the torch is still on its way to it.)
func _burns(keg: Keg) -> bool:
	return keg.state == "lit" and keg.fuse <= float(FUSE)


## Is player i's torch or lantern for a fuse here (asked by the building preview, for the tile it aims at)?
func lights_here(i: int, tile: Vector2i) -> bool:
	if not lighter(i):
		return false
	if _reach_out(i).t >= 0.0:
		return true
	for keg: Keg in kegs:
		if keg.state in ["ground", "lit"] and Rect2(Vector2(tile) * TILE, Vector2(TILE, TILE)).grow(12.0).has_point(_world(keg.at)):
			return true
	return false


func _feet_of(p) -> Vector2:
	return p.global_position + Vector2(0, SORT_BIAS)


## Is there nothing solid between two places (world units): no rock, no wall that was built, no shut door?
func _in_sight(from: Vector2, to: Vector2) -> bool:
	var n := maxi(ceili(from.distance_to(to) / 12.0), 1)
	for k in range(1, n):
		var at := from.lerp(to, float(k) / float(n)) / TILE
		if _solid(Vector2i(at.floor())):
			return false
	return true


func _solid(t: Vector2i) -> bool:
	if map != null and LandMap.rocky(map.kind(t.x, t.y)):
		return true
	var homes = game.homes if game != null and "homes" in game else null
	return homes != null and map.walkable(t.x, t.y) and not homes.clear(t)


## Where player i would put a keg down now (the map's pixels): a step the way they look, if that is open ground; else at
## their feet.
func _lands(i: int) -> Vector2:
	var p = players[i]
	var feet := _foot_of(p)
	var ahead: Vector2 = feet + (p.face_dir as Vector2).normalized() * 9.0
	return ahead if _open_at(ahead) else feet


## Player i puts down what they carry: it stands where they put it.
func put_down(i: int) -> void:
	var keg: Keg = carried_by(i)
	if keg == null:
		return
	keg.at = _lands(i)
	_arms(i).put(players[i], _world(keg.at) - _feet_of(players[i]))
	keg.who = -1
	keg.alone = 0.0
	keg.far = 0.0
	keg.state = "ground"
	keg.roll = 0.0
	Sounds.play(game, "build_wood", "thud", -10.0, 1.1)
	if not told_near and _near_enough(keg.at):
		told_near = true
		_tell(SAYS["near"])
	_place(keg)


func _open_at(at: Vector2) -> bool:
	var t := Vector2i(floori(at.x / 16.0), floori(at.y / 16.0))
	if map == null or not map.walkable(t.x, t.y) or _solid(t):
		return false
	if game != null and "foes" in game and game.foes != null and game.foes.nav != null and not game.foes.nav.is_free(t):
		return false                     # (a post, a chest or a tree stands there)
	var h: Dictionary = plan["hut"]
	if bool(h.get("ok", false)) and (t == h["wall"] or (h["room"] as Rect2i).has_point(t)):
		return false                     # (no keg in the hut, or in its doorway)
	return is_open() or not fall_rect.grow(4.0).has_point(_world(at))


## The keg's picture: [its sheet, its box there, its foot's row in it, its box with the fuse lying down (held before the face),
## the middle of the barrel, which is the point the hands' places in keg.json are for].
func _keg_part() -> Array:
	var b: Array = book["keg"]["box"]
	var h: Array = book.get("keg_held", book["keg"])["box"]
	var foot: Array = book["keg"]["foot"]
	var mid: Array = book["keg"].get("middle", [foot[0], int(foot[1]) - 14])
	return [sheet, Rect2(b[0], b[1], b[2], b[3]), foot[1], Rect2(h[0], h[1], h[2], h[3]), Vector2(mid[0], mid[1])]


func _draw_keg(n: Piece, keg: Keg) -> void:
	if sheet == null or keg.state == "spent":
		return
	var name := "keg_lit" if _burns(keg) else "keg"
	var e: Dictionary = book.get(name, {})
	if e.is_empty():
		return
	var b: Array = e["box"]
	var foot: Array = e["foot"]
	var at := Vector2(0, SORT_BIAS)
	if keg.state == "carried" and keg.who >= 0 and keg.who < players.size() and is_instance_valid(players[keg.who]):
		var p = players[keg.who]
		if _arms(keg.who).holds():
			return                       # (it is drawn in their arms, with the body)
		# Held low in front of the body (its foot a little above theirs), to the side they face.
		at = Vector2(0, SORT_BIAS - 9.0)
		match str(p.facing):
			"left":
				at.x = -11.0
			"right":
				at.x = 11.0
			"up":
				at.y = SORT_BIAS - 12.0
		if (p.velocity as Vector2).length() > 20.0:
			at.y += roundf(sin(clock * 11.0))
		# Up into their arms, from where it stood.
		at += ((_world(keg.from) - (p.global_position as Vector2)) - at) * _rolling(keg)
	elif keg.state == "dragged":
		at.x += roundf(sin(clock * 14.0))
	Art.saw(n, Rect2(at - Vector2(float(foot[0]), float(foot[1])) * PX, Vector2(b[2], b[3]) * PX))
	n.draw_texture_rect_region(sheet, Rect2(at - Vector2(float(foot[0]), float(foot[1])) * PX, Vector2(b[2], b[3]) * PX), Rect2(b[0], b[1], b[2], b[3]))
	if _burns(keg):
		# The spark on the fuse: two or three bright pixels that flicker, and a wisp of smoke.
		var sp: Array = e.get("spark", [24, 10])
		var c := at + (Vector2(float(sp[0]), float(sp[1])) - Vector2(float(foot[0]), float(foot[1]))) * PX
		var f := int(clock * 18.0) % 3
		# (It spits harder as it burns down, and the keg itself flickers bright in its last second.)
		var burnt := 1.0 - keg.fuse / maxf(float(FUSE), 0.01)
		n.modulate = Color(1.5, 1.35, 1.2) if keg.fuse < 1.0 and int(keg.fuse * 12.0) % 2 == 0 else Color.WHITE
		for k in int(burnt * 5.0):
			var fly := fmod(clock * 2.6 + float(k) * 0.37, 1.0)
			var way := Vector2.from_angle(float(k) * 2.4 + floorf(clock * 2.6 + float(k) * 0.37)) * (4.0 + 11.0 * fly) - Vector2(0, 5.0 * sin(fly * PI))
			n.draw_rect(Rect2((c + way).snapped(Vector2(1.6, 1.6)), Vector2(1.6, 1.6)), Color(1.0, 0.78 - 0.4 * fly, 0.35, 1.0 - fly))
		n.draw_rect(Rect2(c - Vector2(1.6, 1.6), Vector2(3.2, 3.2)), Color("#ffe9a8"))
		n.draw_rect(Rect2(c + Vector2([-3.2, 1.6, -1.6][f], [-1.6, -3.2, 1.6][f]), Vector2(1.6, 1.6)), Color("#ffb347"))
		n.draw_rect(Rect2(c + Vector2([1.6, -3.2, 1.6][f], [1.6, 0.0, -3.2][f]), Vector2(1.6, 1.6)), Color("#ff7a2e"))
		var up := fmod(clock * 1.6, 1.0)
		n.draw_rect(Rect2(c + Vector2(roundf(sin(clock * 5.0)) * 1.6, -4.8 - up * 12.0), Vector2(1.6, 1.6)), Color(0.75, 0.75, 0.72, 0.7 * (1.0 - up)))


## A keg standing on a way or a yard is in its earth, as every other thing there (painted_land.gd `_on_way`).
func _in_earth(keg: Keg) -> void:
	var stands: bool = keg.state in ["ground", "lit"]
	if stands and keg.earth_at != keg.at and not book.is_empty() and sheet != null:
		keg.earth_at = keg.at
		if keg.earth != null:
			keg.earth.free()
			keg.earth = null
		var b: Array = book["keg"]["box"]
		var foot: Array = book["keg"]["foot"]
		var where := _world(keg.at) / PX
		if PaintedLand.ON and PaintedLand.near_way(map, where):
			var img := sheet.get_image()
			if img == null:
				return
			if img.is_compressed():
				img.decompress()
			img = img.get_region(Rect2i(b[0], b[1], b[2], b[3]))
			img.convert(Image.FORMAT_RGBA8)
			var f := PaintedLand.feet_for(img, Vector2i(int(foot[0]), int(foot[1])), (int(keg.at.x) * 7 + int(keg.at.y) * 13) & 0xffff, false, map, where, true)
			keg.earth = GrownFoot.over(keg.node, f, Vector2(0, SORT_BIAS), PX)
	if keg.earth != null:
		keg.earth.visible = stands


## On the ground under everything: each keg's shadow. (A lit one's danger ring is its own node: `Keg.ring`.)
func _draw_under(n: Piece) -> void:
	for keg: Keg in kegs:
		if keg.state == "spent" or not keg.node.visible:
			continue
		var w := _world(keg.at)
		if keg.state == "carried":
			continue
		_oval(n, w + Vector2(0, -1.0), Vector2(11.0, 4.0), Color(0.03, 0.03, 0.05, 0.38))


func _oval(n: CanvasItem, at: Vector2, half: Vector2, col: Color) -> void:
	var pts := PackedVector2Array()
	for a in 14:
		pts.append(at + Vector2(cos(float(a) * TAU / 14.0) * half.x, sin(float(a) * TAU / 14.0) * half.y))
	n.draw_colored_polygon(pts, col)


## The fuse is out.
func _blast(keg: Keg) -> void:
	var w := _world(keg.at) - Vector2(0, 8)
	var opens := reaches(keg.at)
	keg.state = "spent"
	_place(keg)
	Sounds.say(game, "keg_blast", 1.0, 0.0, w)
	Rumble.near(w, "keg")
	Heard.make(w, HEARD)           # (every animal within earshot is off: version 142)
	for p in players:
		if not is_instance_valid(p):
			continue
		var d: float = p.global_position.distance_to(w)
		if d < float(BLAST) * 6.0:
			p.shake = maxf(p.shake, 7.0 if d < float(BLAST) * 2.5 else 3.0)
		if d < float(BLAST) and not p.is_down:
			p.take_damage(float(BLAST_HURT), w, null)
	if game != null and "foes" in game and game.foes != null:
		for pack in game.foes.packs.values():
			for e in pack.members:
				if not is_instance_valid(e) or bool(e.dead):
					continue
				var rel: Vector2 = e.global_position - w
				if rel.length() < float(BLAST):
					Threat.dealer = null       # (nobody's: threat.gd)
					e.take_hit(float(BLAST_FOE), rel.normalized() if rel.length() > 1.0 else Vector2.UP, float(BLAST_PUSH), false, Color("#ffd9a0"), float(BLAST_STUN), 0.06)
	var boom := Boom.new()
	boom.position = w
	boom.seed_value = keg.id * 13 + stage
	world.add_child(boom)
	if opens["hut"]:
		_open_hut()
	if opens["fall"]:
		_crack()
	if game != null and game.has_method("save_now"):
		game.save_now()


func _chip(at: Vector2, size := 1.0) -> void:
	var boom := Boom.new()
	boom.position = at
	boom.small = true
	boom.size = size
	boom.seed_value = int(at.x * 3.0 + at.y)
	world.add_child(boom)


## The blast (a stand-in): a flash of stepped pixel rings drawn by code, dust rolling out and up in the Roost's
## approved smoke puffs (art/smoke/new, as they are), and stone thrown up and down again. In the world, over what
## stands there, never dimmed.
class Boom extends Node2D:
	var t := 0.0
	var seed_value := 0
	var small := false
	var size := 1.0
	var bits: Array = []
	var puffs: Array = []
	var smoke: Texture2D
	var fire: Texture2D
	var fire_box: Dictionary
	const LIFE := 1.25
	const FLASH := [0.03, 0.04, 0.05, 0.05, 0.06, 0.06, 0.07]     # seconds each picture of its fire stays
	const STEP := 1.6                # two of the new look's pixels: the flash's and the stones' grain
	const CELL := Vector2(62, 44)    # the smoke sheet's cell and its middle (art/smoke/new/smoke.json)
	const MID := Vector2(31, 22)
	const GREYS := [Color("#3b4148"), Color("#5d666c"), Color("#8b969a"), Color("#b9c2c2")]

	func _ready() -> void:
		z_index = 30
		add_to_group("unlit")
		var dice := RandomNumberGenerator.new()
		dice.seed = seed_value + 5
		for k in (5 if small else 22):
			var a := dice.randf() * TAU
			var sp := dice.randf_range(60.0, 250.0) * (0.5 if small else 1.0)
			bits.append({"v": Vector2(cos(a) * sp, sin(a) * sp * 0.6), "up": dice.randf_range(150.0, 330.0) * (0.6 if small else 1.0), "c": dice.randi() % 4,
				"s": STEP * float(dice.randi_range(1, 3)) * size})
		if small:
			return
		smoke = Art.texture("smoke/new/smoke.png")
		fire = Art.texture("quarry/quarry.png")
		fire_box = Art.json("quarry/quarry.json")["flash"]
		for k in 9:
			var a := float(k) / 9.0 * TAU + dice.randf_range(-0.3, 0.3)
			var far := dice.randf_range(18.0, 50.0) if k < 7 else dice.randf_range(0.0, 10.0)
			puffs.append({"to": Vector2(cos(a) * far, sin(a) * far * 0.55), "rise": dice.randf_range(14.0, 34.0), "shape": k % 3,
				"flip": dice.randf() < 0.5, "late": dice.randf_range(0.0, 0.12)})
		puffs.sort_custom(func(x, y): return (x["to"] as Vector2).y < (y["to"] as Vector2).y)

	func _process(delta: float) -> void:
		t += delta
		if t >= LIFE:
			queue_free()
		queue_redraw()

	## Which picture of the fire is up `at` seconds in, or -1: it is out.
	static func fire_frame(at: float) -> int:
		for k in FLASH.size():
			at -= float(FLASH[k])
			if at < 0.0:
				return k
		return -1

	func _draw() -> void:
		var k := t / LIFE
		if not small and smoke != null:
			for p in puffs:
				var age := (t - float(p["late"])) / (LIFE - 0.12)
				if age < 0.0 or age >= 1.0:
					continue
				var out := 1.0 - pow(1.0 - age, 3.0)
				var at: Vector2 = (p["to"] as Vector2) * out + Vector2(0, -float(p["rise"]) * age * age - 6.0)
				var px := Art.NEW_PX
				draw_set_transform(at.snapped(Vector2(px, px)), 0.0, Vector2(-px if bool(p["flip"]) else px, px))
				draw_texture_rect_region(smoke, Rect2(-MID, CELL), Rect2(CELL.x * float(mini(int(age * 7.0), 6)), CELL.y * float(int(p["shape"])), CELL.x, CELL.y))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		var f := fire_frame(t) if not small else -1
		if f >= 0 and fire != null:
			var box: Array = fire_box["box"]
			var px := Art.NEW_PX
			var cell := Vector2(float(box[2]), float(box[3]))
			draw_texture_rect_region(fire, Rect2(-Vector2(float(fire_box["at"][0]), float(fire_box["at"][1])) * px, cell * px), Rect2(Vector2(float(box[0]) + cell.x * f, float(box[1])), cell))
		for b in bits:
			var at: Vector2 = (b["v"] as Vector2) * t * (1.0 - 0.45 * k)
			var lift := float(b["up"]) * t - 620.0 * t * t
			if lift < 0.0 and k > 0.25:
				continue                 # (down again: it lies where it fell, then is gone)
			var p := (at + Vector2(0, -maxf(lift, 0.0))).snapped(Vector2(STEP, STEP))
			var s := float(b["s"])
			if s > STEP * 1.5:
				UniqueFx.Bits.draw_rock(self, 0 if s < STEP * 2.5 else 1, (int(t * 14.0) + int(b["c"])) % 4, p)
				continue
			draw_rect(Rect2(p, Vector2(s, s)), GREYS[int(b["c"])])
			draw_rect(Rect2(p + Vector2(0, s), Vector2(s, STEP)), Color(0.04, 0.03, 0.05, 0.8))


# --- The goblins and the kegs left behind -----------------------------------------------------------------

## The Quarry's own group, if it is on the land now.
func _pack():
	if game == null or not ("foes" in game) or game.foes == null:
		return null
	for key in game.foes.packs:
		var pack = game.foes.packs[key]
		if str((pack.plan as Dictionary).get("site", "")) == "quarry":
			return pack
	return null


## Does any goblin of the Quarry's group still live (on the land now, or due back where nobody is)?
func goblins_left() -> bool:
	if game == null or not ("foes" in game) or game.foes == null:
		return false
	var pack = _pack()
	if pack != null:
		for e in pack.members:
			if is_instance_valid(e) and not bool(e.dead):
				return true
		return false
	var plan_: Array = game.foes.plan
	for g in plan_.size():
		if str((plan_[g] as Dictionary).get("site", "")) == "quarry":
			return (game.foes.fallen.get(g, {}) as Dictionary).size() < ((plan_[g] as Dictionary).get("members", []) as Array).size()
	return false


func _in_camp(keg: Keg) -> bool:
	return (keg.at / 16.0).distance_to(plan["camp"]) < CAMP_NEAR


## How far the nearest player on their feet is from a spot of the map, in tiles.
func _nearest_player(at: Vector2) -> float:
	var best := INF
	for p in players:
		if is_instance_valid(p):
			best = minf(best, (_foot_of(p)).distance_to(at) / 16.0)
	return best


## A place in the camp for a keg that is brought back: one of the camp's own, if free, else beside its middle.
func _camp_spot() -> Vector2:
	for keg: Keg in kegs:
		if keg.bought or str(plan["kegs"][keg.id]["where"]) != "camp":
			continue
		var free := true
		for other: Keg in kegs:
			if other.state != "spent" and other.at.distance_to(keg.home) < 10.0:
				free = false
		if free:
			return keg.home
	return (plan["camp"] as Vector2) * 16.0 + Vector2(Sim.between(-20, 20), Sim.between(-12, 12))


func _tick_left(delta: float) -> void:
	var pack = _pack()
	var calm: bool = pack != null and not bool(pack.alert)
	for keg: Keg in kegs:
		if keg.state != "ground" or keg.bought:
			continue
		if _near_enough(keg.at):
			keg.alone = 0.0              # (it is where somebody wants it)
			keg.far = 0.0
			continue
		var d := _nearest_player(keg.at)
		keg.alone = keg.alone + delta if d > float(GRAB_NEAR) else 0.0
		keg.far = keg.far + delta if d > float(OFF_SCREEN) else 0.0
		var at_home := keg.at.distance_to(keg.home) < 8.0
		if at_home:
			continue
		var kept := _in_camp(keg) and goblins_left()
		if keg.far > float(HOME_AFTER) and not kept:
			# Nobody saw it go.
			keg.at = keg.home
			keg.far = 0.0
			_place(keg)
			continue
		if errand.is_empty() and calm and keg.alone > float(GRAB_AFTER) and not _in_camp(keg):
			var who = null
			var best := float(GRAB_FAR) * TILE
			for e in pack.members:
				if not is_instance_valid(e) or bool(e.dead) or bool(e.get("elite")) or bool(e.get("summoned")):
					continue
				var far_: float = e.global_position.distance_to(_world(keg.at))
				if far_ < best:
					best = far_
					who = e
			if who != null:
				errand = {"foe": who, "keg": keg, "home": who.home, "to": _world(_camp_spot()), "drag": false}


## The goblin's errand: to the keg, then with it to the camp. Its own code walks it "home"; home is where we say.
func _tick_errand() -> void:
	if errand.is_empty():
		return
	var e = errand["foe"]
	var keg: Keg = errand["keg"]
	if not is_instance_valid(e) or bool(e.dead) or e.fighting() or not (keg.state in ["ground", "dragged"]):
		_end_errand()
		return
	var goal: Vector2 = errand["to"] if bool(errand["drag"]) else _world(keg.at)
	e.home = goal
	e.life = "home"
	e.life_t = 30.0
	var d: float = e.global_position.distance_to(goal)
	if not bool(errand["drag"]):
		if d < 40.0:
			errand["drag"] = true
			keg.state = "dragged"
			keg.by = e
			Sfx.play(game, "thud", -12.0, 1.2)
			if not told_drag and _nearest_player(keg.at) < 14.0:
				told_drag = true
				_tell(SAYS["dragged"])
	else:
		# The keg comes along behind it.
		var behind: Vector2 = -(e.facing as Vector2).normalized() * 18.0 if (e.facing as Vector2).length() > 0.1 else Vector2(0, -10)
		keg.at = (e.global_position + Vector2(0, SORT_BIAS) + behind) / MAP_UNIT
		_place(keg)
		if d < 34.0:
			keg.at = goal / MAP_UNIT
			_end_errand()


func _end_errand() -> void:
	if errand.is_empty():
		return
	var e = errand["foe"]
	var keg: Keg = errand["keg"]
	if is_instance_valid(e):
		e.home = errand["home"]
		if not bool(e.dead) and not e.fighting():
			e.life = "home"
			e.life_t = 30.0
	if keg.state == "dragged":
		keg.state = "ground"
		keg.by = null
		keg.alone = 0.0
		keg.far = 0.0
		_place(keg)
	errand = {}


# --- The foreman's hut and the cellar key -------------------------------------------------------------------

func _make_hut() -> void:
	var h: Dictionary = plan["hut"]
	hut = Piece.new()
	hut.draws = _draw_hut
	hut.position = _world(h["mark"]) - Vector2(0, SORT_BIAS)
	world.add_child(hut)
	var tile: Vector2i = h["hook"]
	hook = Piece.new()
	hook.draws = _draw_hook
	# (On the rock's face behind the room's top row: sorted by that row's top edge, so whoever is in the room is in front.)
	hook.position = Vector2(tile.x * TILE + TILE * 0.5, tile.y * TILE + 2.0) - Vector2(0, SORT_BIAS)
	world.add_child(hook)
	if game != null and "interactables" in game:
		game.interactables.append({"at": Vector2(tile.x * TILE + TILE * 0.5, tile.y * TILE + TILE * 0.5), "radius": HOOK_REACH, "lift": 54.0,
			"text": "Take the key from the hook", "can": func(_i): return hut_open and not key_taken, "use": func(i): take_key(i)})
	if door_job():
		_look_at(_world(h["front"]), 54.0, "Look at the doorway", "look_door", func(): return not hut_open)
	_look_at_hut()


## A keg has gone off near enough to the doorway.
func _open_hut() -> void:
	if hut_open:
		return
	if game != null and game.has_method("find_room"):
		game.find_room(int(plan["hut"]["veil"]))
	_look_at_hut()
	Sfx.play(game, "gate", -8.0, 0.8)
	for k in 9:
		_chip(_world(plan["hut"]["mark"]) + Vector2(randf_range(-20, 20), randf_range(-26, 0)), 1.3)
	_tell(SAYS["hut"])


func _look_at_hut() -> void:
	var h: Dictionary = plan["hut"]
	var w: Vector2i = h["wall"]
	var open := map != null and map.veil_at(w.x, w.y) < 0 and map.kind(w.x, w.y) != LandMap.ROCK
	if open != hut_open:
		hut_open = open
		_show()


func _draw_hut(n: Piece) -> void:
	_put(n, "hut_open" if hut_open else "hut_shut", Vector2(0, SORT_BIAS))


func _draw_hook(n: Piece) -> void:
	# The board hangs a little under the top of the rock's face.
	_put(n, "hook" if key_taken else "hook_key", Vector2(0, SORT_BIAS - 30.0))


func _put(n: CanvasItem, name: String, at: Vector2) -> void:
	var e: Dictionary = book.get(name, {})
	if sheet == null or e.is_empty():
		return
	var b: Array = e["box"]
	var foot: Array = e["foot"]
	Art.saw(n, Rect2(at - Vector2(float(foot[0]), float(foot[1])) * PX, Vector2(b[2], b[3]) * PX))
	n.draw_texture_rect_region(sheet, Rect2(at - Vector2(float(foot[0]), float(foot[1])) * PX, Vector2(b[2], b[3]) * PX), Rect2(b[0], b[1], b[2], b[3]))


## Player i takes the key off the hook. False if it is gone, or the hut is shut.
func take_key(i: int) -> bool:
	if key_taken or not hut_open or game == null or not ("tools" in game) or game.tools == null:
		return false
	game.tools.bag_of(i).put_back(KEY)
	key_taken = true
	_tell(SAYS["key"])
	Sounds.play(game, "pick_up", "pickup", -6.0, 1.0)
	Sfx.play(game, "click", -8.0, 1.3)
	hook.queue_redraw()
	if game.has_method("save_now"):
		game.save_now()
	return true


func _tell(text: String) -> void:
	if game != null and "loot" in game and game.loot != null:
		game.loot.say(text, 4.5)


# --- Each tick, and the save ---------------------------------------------------------------------------------

func tick(delta: float) -> void:
	if plan.is_empty():
		return
	clock += delta
	if hut != null:
		_look_at_hut()
	for i in players.size():
		var p = players[i]
		if not is_instance_valid(p):
			continue
		p.hands_full = false
		p.burden = 1.0
		if i < drops.size():
			drops[i]["at"] = p.global_position
	_clear_spent()
	for keg: Keg in kegs:
		if keg.roll > 0.0:
			keg.roll = maxf(keg.roll - delta, 0.0)
			_place(keg)
		match keg.state:
			"carried":
				var p = players[keg.who] if keg.who >= 0 and keg.who < players.size() else null
				if p == null or not is_instance_valid(p) or p.is_down or str(p.carried) != "" or float(p.dodge_timer) > 0.0:
					if p != null and is_instance_valid(p):
						put_down(keg.who)
					else:
						keg.state = "ground"
						keg.who = -1
						_place(keg)
					continue
				p.hands_full = true
				p.burden = float(KEG_PACE)
				p.stowed = true
				keg.at = _foot_of(p)
				_place(keg)
			"lit":
				var waits := not _burns(keg)
				keg.fuse -= delta
				if _burns(keg):
					Sounds.hum(game, "fuse_loop", Sounds.nearness(_world(keg.at), 14.0 * TILE))
					if waits:
						Sfx.play(game, "click", -4.0, 1.5)
				keg.node.queue_redraw()
				keg.ring.visible = true
				keg.ring.queue_redraw()
				if keg.fuse <= 0.0:
					_blast(keg)
	for i in players.size():
		if is_instance_valid(players[i]):
			var keg: Keg = carried_by(i)
			_reach_out(i).tick(players[i], delta)
			_arms(i).tick(players[i], delta, _keg_part() if keg != null else [], _world(keg.from) - _feet_of(players[i]) if keg != null else Vector2.ZERO)
	if ok():
		_tick_left(delta)
		_tick_errand()
		_tick_enough()
	under.queue_redraw()


func world_data() -> Dictionary:
	if plan.is_empty():
		return {}
	var spent: Array = []
	var lying: Array = []
	var more: Array = []
	for keg: Keg in kegs:
		if keg.bought:
			if not keg.state in ["spent", "lit"]:
				more.append([snappedf(keg.at.x, 0.1), snappedf(keg.at.y, 0.1)])
		elif keg.state == "spent" or keg.state == "lit":
			spent.append(keg.id)          # (a fuse burning as the world is saved has burnt)
		elif keg.at.distance_to(keg.home) > 1.0:
			lying.append([keg.id, snappedf(keg.at.x, 0.1), snappedf(keg.at.y, 0.1)])
	var st := stage
	for keg: Keg in kegs:
		if keg.state == "lit" and reaches(keg.at)["fall"]:
			st = mini(st + 1, BLASTS)
	return {"quarry": {"stage": st, "spent": spent, "kegs": lying, "key": key_taken, "bought": more}}


func set_world_data(d) -> void:
	if plan.is_empty() or not (d is Dictionary) or not ((d as Dictionary).get("quarry") is Dictionary):
		return
	var q: Dictionary = d["quarry"]
	stage = clampi(int(q.get("stage", 0)), 0, BLASTS)
	key_taken = bool(q.get("key", false))
	var spent: Array = q.get("spent", []) if q.get("spent") is Array else []
	for id in spent:
		if int(id) >= 0 and int(id) < kegs.size():
			(kegs[int(id)] as Keg).state = "spent"
	var lying: Array = q.get("kegs", []) if q.get("kegs") is Array else []
	for row in lying:
		if not (row is Array) or (row as Array).size() < 3 or int(row[0]) < 0 or int(row[0]) >= kegs.size():
			continue
		var keg: Keg = kegs[int(row[0])]
		if keg.state == "spent":
			continue
		keg.at = Vector2(float(row[1]), float(row[2]))
	for row in q.get("bought", []) if q.get("bought") is Array and ok() else []:
		if row is Array and row.size() == 2:
			add_keg(Vector2(float(row[0]), float(row[1])) * MAP_UNIT)
	if hut != null:
		_look_at_hut()
	for keg: Keg in kegs:
		_place(keg)
	_show()


## Online: what must be the same on both computers (README, "Playing online"; asked by the Highlands' own `net_state`).
func net_state() -> Array:
	var out: Array = [stage, key_taken, hut_open, int(errand["keg"].id) if errand.get("keg") is Keg else -1]
	for keg: Keg in kegs:
		out.append_array([keg.at, keg.state, keg.who, keg.fuse, keg.alone, keg.far])
	for l: LightMove in lighting:           # (it walks the player there)
		out.append_array([snappedf(l.t, 0.001), l.to])
	return out
