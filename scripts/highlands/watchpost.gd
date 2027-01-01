extends Node2D
## The Keeper's Watchpost's night secret and its caravan (the Game Bible, Highlands doc, "Places and quests"). Where
## everything stands on a land is watchpost_plan.gd's; this is what happens there.
##
## BY DAY a goblin scrap caravan camps before the ruined lookout, and its slinger is the elite that carries the
## Rusted Warhorn's bell. AT DARK it packs up and leaves, "nobody stays there after dark". THE KEEPER'S JOURNAL lies
## open on a lectern in the ruin, day and night, for whoever gets to it (Darren, 26 December 2026: "The smiths journal
## can be there all the time but the ghost only comes at night to show you the to the door. The journal can be on a
## lectern at the watchtower"). Only at night does THE KEEPER'S ECHO, a ghost with a lantern, walk his old watch: past
## the lectern, and on to a cellar nobody sees until he has shown it. The journal goes to the old smith, who knows the
## hand; the cellar's lock takes the key from the Old Quarry foreman's hook, and the Wider thread lies inside. No
## guardian. "The rock round the cellar is undiggable keeper brickwork."
##
## What the Bible does not say, and is Claude's (all of it in the README as Claude's choices):
##   - the caravan is the elite slinger, two goblin warriors and a war dog, with a cart of scrap. They pack up when
##     the dark comes (never in a fight: they finish it, then go), walk off and drag the cart with them, and are back
##     in the morning, unless somebody stands about there: then they walk in once the way they come by is out of sight.
##   - with its elite beaten the caravan stays away while the squad has the bell or the horn, until the horn is blown
##     (the Bible: then it "comes back ... with a new bell elite"). If the bell is ever missing (the horn cracked when Rattlecrown fell, or whoever carried the bell is not playing) it camps there
##     again the next morning, so the horn can always be made.
##   - the ghost only walks with somebody near, passes the lectern without stopping, waits when you fall behind, and
##     shows you the door only when you are there to see it. Seen once, it stays, by day too, for the whole world.
##   - he walks again every night, as long as anybody comes; on a land with no cellar he has nothing to show.
##   - the smith pays for the journal with a passive blank rune stone, for whoever hands it in.
##   - neither the journal nor the key can be lost: with nobody carrying it and none on the ground, it is back where
##     it was found.
##   - coming by the waystone you have a few seconds before the camp notices you.
##   - the world's save keeps: the caravan beaten, the journal, the door, the ghost seen. The open cellar is the land's
##     own (a lifted veil: land_map.gd).
##
## EVERY PICTURE HERE IS A STAND-IN (art/watchpost/, tools/new_art/make_watchpost.py) but the camp's fire, banner,
## barrel and cooking pot, which are the approved ones of the Slinger Roost's camp.

const Art := preload("res://scripts/art.gd")
const LandMap := preload("res://scripts/highlands/land_map.gd")
const LandLight := preload("res://scripts/highlands/land_light.gd")
const Foe := preload("res://scripts/foes/foe.gd")
const Sfx := preload("res://scripts/sfx.gd")
const Sounds := preload("res://scripts/sounds.gd")

const KEY := "cellar_key"            # quarry.gd's
const JOURNAL := "keeper_journal"
const BELL := "horn_bell"
const PX := Art.NEW_PX               # world units to one of the pictures' pixels
const TILE := 32.0
const SORT_BIAS := 14.0              # as land_view.gd: players sort by their middle, things by their feet
const UNSEEN := 760.0                # world units from everybody: nobody sees it (foes.gd's own number)
const SCREEN := Vector2(600, 390)    # half the screen and a little more: further than this either way is out of one player's sight
const OFF_SCREEN := 26.0             # tiles from everybody: the whole camp is out of sight
const REACH := 46.0                  # how near the lectern, the door or the smith you stand to use it
const BODY := 14.0                   # nobody stands with their middle nearer to a wall or a cart than this (a player is 16 round)

static var GHOST_PACE := 54.0        # world units a second
static var GHOST_SEES := 12.0        # tiles: somebody this near the start of his walk, and he appears
static var GHOST_WAITS := 7.0        # further off than this he waits for you
static var GHOST_GOES := 4.5         # and goes on once you are this near
static var GHOST_STANDS := 2.6       # seconds he stands at the door
static var GHOST_AGAIN := 30.0       # seconds between two walks
static var ARRIVE_CALM := 5.0        # seconds the camp does not notice somebody who came by the waystone

const SAYS := {
	"leave": "The caravan is packing up. Nobody stays here after dark.",
	"ghost": "A pale figure walks the old ruin with a lantern.",
	"door": "He went through the rock. There is a door there.",
	"journal": "An old journal. The smith might know the hand it is written in.",
	"locked": "Locked. A watchtower is stamped on the lock.",
	"open": "The foreman's key turns. The cellar is open.",
	"given": "The smith gave you a Blank stone for the journal.",
}


## A node that draws what it is told to.
class Piece extends Node2D:
	var draws := Callable()
	func _draw() -> void:
		if draws.is_valid():
			draws.call(self)


## The approved smoke puffs (art/smoke/new, as they are) where a piece of the camp is packed away or stood up.
class Puff extends Node2D:
	const CELL := Vector2(62, 44)
	const MID := Vector2(31, 22)
	var t := 0.0
	var seed_value := 0

	func _ready() -> void:
		z_index = 30

	func _process(delta: float) -> void:
		t += delta
		if t > 0.9:
			queue_free()
		queue_redraw()

	func _draw() -> void:
		var tex := Art.texture("smoke/new/smoke.png")
		if tex == null:
			return
		for k in 4:
			var age := (t - 0.05 * float(k)) / 0.7
			if age < 0.0 or age >= 1.0:
				continue
			var way := float(posmod(seed_value + k * 5, 7)) - 3.0
			var at := (Vector2(way * 5.0 * age, -8.0 - 16.0 * age)).snapped(Vector2(PX, PX))
			draw_set_transform(at, 0.0, Vector2(PX if k % 2 == 0 else -PX, PX))
			draw_texture_rect_region(tex, Rect2(-MID, CELL), Rect2(CELL.x * float(mini(int(age * 7.0), 6)), CELL.y * float(posmod(seed_value + k, 3)), CELL.x, CELL.y))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


var game                             # the Highlands scene
var map: LandMap
var world: Node2D                    # the y-sorted layer everything stands in
var players: Array = []
var plan := {}
var clock := 0.0
var sheet: Texture2D
var book := {}
var body: StaticBody2D               # what stops you: the walls and the lectern
var origin := Vector2.ZERO           # the ruin's corner, world units
var lectern: Piece
var stone := {}                      # tiles the ruin and the lectern shut to the way-finder: nothing of the caravan's opens one again
var door: Piece
# The caravan.
var state := "camp"                  # camp, leaving, gone, coming
var group := -1                      # its number in the enemies' plan (foe_plan.gd)
var beaten := false                  # its elite has fallen: it stays away while the squad has the bell
var camp: Array = []                 # [{name, node, shape, tile, fires}] of its pieces; the cart is `cart`
var cart := {}                       # {node, shape, at (its foot, world units), home, who (the goblin dragging it), left}
var pack_t := 0.0                    # seconds since they began to pack up, or to unpack
var told_leave := false
# The journal, and what the ghost has shown.
var journal := ""                    # "" lying on the lectern, "taken", "given"
var door_found := false
var ghost_seen := false
var ghost := {}                      # {on, node, at, way, k, stand, alpha, going, alone, look, flip}
var ghost_rest := 0.0
var _last: Array = []                # where each player was last tick (a jump: they came by the waystone)
var _calm := 0.0
var _look := 0.0


func ok() -> bool:
	return not plan.is_empty() and bool(plan.get("ok", false))


func has_cellar() -> bool:
	return not plan.is_empty() and bool((plan.get("cellar", {}) as Dictionary).get("ok", false)) and int(plan["cellar"].get("veil", -1)) >= 0


func setup(plan_: Dictionary) -> void:
	plan = plan_
	if plan.is_empty():
		return
	book = Art.json("watchpost/watchpost.json")
	sheet = Art.texture("watchpost/watchpost.png")
	body = StaticBody2D.new()
	body.collision_layer = 4         # as the land's rock (land_view.gd)
	body.collision_mask = 0
	add_child(body)
	if ok():
		_make_ruin()
	if has_cellar():
		_make_door()
	_make_ghost()
	if _foes() != null:
		for g in _foes().plan.size():
			if str((_foes().plan[g] as Dictionary).get("site", "")) == "watchpost":
				group = g
	if ok():
		_make_camp()
	if game != null and "folk" in game and game.folk != null and game.folk.smith != null:
		game.interactables.append({"at": game.folk.smith_home() + Vector2(0, 6), "radius": REACH + 8.0, "lift": 74.0,
			"text": "Give the smith the keeper's journal", "can": func(i): return _holds(i, JOURNAL), "use": func(i): give_journal(i)})
	_start()


func _foes():
	return game.foes if game != null and "foes" in game else null


func _tools():
	return game.tools if game != null and "tools" in game else null


# --- The ruin ------------------------------------------------------------------------------------------

func _make_ruin() -> void:
	origin = Vector2((plan["ruin"] as Rect2i).position) * TILE
	var paving := Piece.new()
	paving.z_index = -9              # on the ground, under whoever walks there
	paving.position = origin
	paving.draws = func(n: Piece) -> void: _put(n, "paving", Vector2.ZERO)
	world.add_child(paving)
	for name in book.get("pieces", {}):
		var e: Dictionary = book["pieces"][name]
		if not str(name).begins_with("ruin_") or not e.has("at"):
			continue
		var n := Piece.new()
		n.position = origin + Vector2(float(e["at"][0]), float(e["at"][1])) * PX - Vector2(0, SORT_BIAS)
		n.draws = func(p: Piece) -> void: _put(p, str(name), Vector2(0, SORT_BIAS))
		world.add_child(n)
	for r in book.get("ruin", {}).get("solid", []):
		_solid(origin + Vector2(r[0], r[1]) * PX, Vector2(r[2], r[3]) * PX)
	for t: Vector2i in plan["solid"]:
		_block_for_good(t)
	# The hole in the right wall is half a tile high: a player can squeeze through, but the camp's war dog stood
	# against it all night. Whoever finds a way by the tiles goes round by the doorway.
	_block_for_good((plan["ruin"] as Rect2i).position + Vector2i((plan["ruin"] as Rect2i).size.x - 1, 2))
	lectern = Piece.new()
	lectern.position = lectern_foot() - Vector2(0, SORT_BIAS)
	lectern.draws = func(n: Piece) -> void:
		_oval(n, Vector2(0, SORT_BIAS - 1.0), Vector2(22, 4), Color(0.03, 0.03, 0.05, 0.3))
		_put(n, "lectern_journal" if journal == "" else "lectern", Vector2(0, SORT_BIAS))
	world.add_child(lectern)
	_solid(lectern_foot() - Vector2(19, 12), Vector2(38, 12))
	for t in _tiles_of(Rect2(lectern_foot() - Vector2(19, 12), Vector2(38, 12))):
		_block_for_good(t)
	if game != null and "interactables" in game:
		game.interactables.append({"at": lectern_foot() - Vector2(0, 4), "radius": REACH, "lift": 62.0, "text": "Take the journal",
			"can": func(_i): return journal == "", "use": func(i): take_journal(i)})
	if _foes() != null:
		_foes().cover_extra.append([origin + Vector2(80, 8), 40.0])


func lectern_foot() -> Vector2:
	return (plan["lectern"] as Vector2) * 2.0


func _solid(at: Vector2, size: Vector2) -> CollisionShape2D:
	var shape := CollisionShape2D.new()
	var box := RectangleShape2D.new()
	box.size = size
	shape.shape = box
	shape.position = at + size * 0.5
	body.add_child(shape)
	return shape


## The tiles nobody can stand in the middle of for this box: its own, and any whose middle it comes too near.
func _tiles_of(box: Rect2) -> Array:
	var out: Array = []
	var wide := box.grow(BODY)
	for y in range(floori(wide.position.y / TILE), floori(wide.end.y / TILE) + 1):
		for x in range(floori(wide.position.x / TILE), floori(wide.end.x / TILE) + 1):
			if wide.has_point((Vector2(x, y) + Vector2(0.5, 0.5)) * TILE):
				out.append(Vector2i(x, y))
	return out


func _block(tile: Vector2i, on := true) -> void:
	if _foes() == null or _foes().nav == null:
		return
	if on:
		_foes().nav.block(tile)
	elif not stone.has(tile):
		_foes().nav.unblock(tile)


func _block_for_good(tile: Vector2i) -> void:
	stone[tile] = true
	_block(tile)


func _put(n: CanvasItem, name: String, at: Vector2, flip := false, tint := Color.WHITE) -> void:
	var e: Dictionary = (book.get("pieces", {}) as Dictionary).get(name, {})
	if sheet == null or e.is_empty():
		return
	var b: Array = e["box"]
	var foot := Vector2(float(e["foot"][0]), float(e["foot"][1])) * PX
	var size := Vector2(b[2], b[3]) * PX
	var corner := at - foot
	if flip:
		corner.x = at.x - (size.x - foot.x)
		size.x = -size.x             # (a negative width mirrors the picture where it stands)
	Art.saw(n, Rect2(Vector2(at.x - (size.abs().x - foot.x) if flip else corner.x, corner.y), size.abs()))
	n.draw_texture_rect_region(sheet, Rect2(corner, size), Rect2(b[0], b[1], b[2], b[3]), tint)


func _oval(n: CanvasItem, at: Vector2, half: Vector2, col: Color) -> void:
	var pts := PackedVector2Array()
	for a in 14:
		pts.append(at + Vector2(cos(float(a) * TAU / 14.0) * half.x, sin(float(a) * TAU / 14.0) * half.y))
	n.draw_colored_polygon(pts, col)


# --- The caravan -----------------------------------------------------------------------------------------

func _make_camp() -> void:
	var folk = game.folk if game != null and "folk" in game else null
	var spots: Dictionary = plan["camp"]
	for pair in [["fire", "camp_fire"], ["banner", "banner"], ["barrel", "barrel"], ["pot", "cook_pot"]]:
		if not spots.has(pair[0]) or folk == null or not folk._new.has(pair[1]):
			continue
		var tile: Vector2i = spots[pair[0]]
		var feet := (Vector2(tile) + Vector2(0.5, 0.75)) * TILE
		var burns: bool = pair[0] in ["fire", "pot"]
		var a = folk._new_actor(Art.texture(folk.NEW_SHEET), str(pair[1]), feet)
		a.play("burn" if burns else "still")
		folk._grow_in(a, str(pair[1]), "burn" if burns else "still")
		if burns:
			a.add_to_group("unlit")      # (a fire is a light itself, as the Roost's)
			a.at = 0.37 * float(camp.size())
		else:
			a.shadow = Vector2(15, 4)
			a.shadow_at = Vector2(1, 0)
		var shape: CollisionShape2D = _solid(feet - Vector2(11, 9), Vector2(22, 9)) if pair[0] == "barrel" else null
		camp.append({"name": str(pair[0]), "node": a, "shape": shape, "tile": tile, "feet": feet})
	if spots.has("cart"):
		var tile: Vector2i = spots["cart"]
		var home := (Vector2(tile) + Vector2(0.5, 0.8)) * TILE
		var n := Piece.new()
		n.draws = _draw_cart
		world.add_child(n)
		cart = {"node": n, "shape": _solid(home - Vector2(26, 16), Vector2(52, 16)), "at": home, "home": home, "who": null, "up": false,
			"tiles": _tiles_of(Rect2(home - Vector2(26, 16), Vector2(52, 16))).filter(func(t): return t == tile or not t in spots.values())}


func _draw_cart(n: Piece) -> void:
	_oval(n, Vector2(0, SORT_BIAS - 2.0), Vector2(30, 6), Color(0.03, 0.03, 0.05, 0.36))
	var rock := roundf(sin(clock * 13.0)) * PX if _hauling() else 0.0
	_put(n, "cart", Vector2(0, SORT_BIAS + rock))


func _hauling() -> bool:
	return not cart.is_empty() and cart["who"] != null and is_instance_valid(cart["who"]) and bool(cart.get("drags", false))


## A piece of the camp stands there or not.
func _stand_piece(c: Dictionary, up: bool) -> void:
	(c["node"] as Node2D).visible = up
	if c["shape"] != null:
		(c["shape"] as CollisionShape2D).set_deferred("disabled", not up)
		_block(c["tile"], up)
	if str(c["name"]) == "fire":
		Foe.fires.erase(c["feet"])
		if up:
			Foe.fires.append(c["feet"])


func _stand_camp(up: bool) -> void:
	for c in camp:
		_stand_piece(c, up)
	if not cart.is_empty():
		cart["who"] = null
		cart["at"] = cart["home"]
		_cart_up(up)


func _cart_up(up: bool) -> void:
	cart["up"] = up
	cart["node"].visible = up
	_cart_solid(up)
	_place_cart()


func _cart_solid(on: bool) -> void:
	on = on and (cart["at"] as Vector2).distance_to(cart["home"]) < 1.0      # (it only stands in the way in its own place)
	(cart["shape"] as CollisionShape2D).set_deferred("disabled", not on)
	for t in cart["tiles"]:
		_block(t, on)


func _place_cart() -> void:
	cart["node"].position = (cart["at"] as Vector2) - Vector2(0, SORT_BIAS)
	cart["node"].queue_redraw()


func _puff(at: Vector2) -> void:
	var p := Puff.new()
	p.position = at
	p.seed_value = int(at.x + at.y * 3.0) & 0xff
	world.add_child(p)


func _pack():
	return _foes().packs.get(group) if _foes() != null and group >= 0 else null


func _living() -> Array:
	var pack = _pack()
	return pack.living() if pack != null else []


## How far the nearest player is from a spot (world units).
func _nearest(at: Vector2) -> float:
	var best := INF
	for p in players:
		if is_instance_valid(p):
			best = minf(best, (p.global_position as Vector2).distance_to(at))
	return best


## Can nobody see this spot?
func _unseen(at: Vector2) -> bool:
	if players.size() > 1:
		return _nearest(at) > UNSEEN       # (two players' screen is wider: the camera stands between them)
	for p in players:
		if is_instance_valid(p):
			var d: Vector2 = (p.global_position as Vector2) - at
			if absf(d.x) < SCREEN.x and absf(d.y) < SCREEN.y:
				return false
	return true


func middle() -> Vector2:
	return origin + Vector2(80, 64) if ok() else (plan["at"] as Vector2) * TILE


func away_at() -> Vector2:
	return (Vector2(plan["away"]) + Vector2(0.5, 0.5)) * TILE


## Would the caravan camp there if it were day? Not while its elite is beaten and the squad has what it carried.
func wants_back() -> bool:
	if not beaten:
		return true
	if game == null or not ("loot" in game) or game.loot == null:
		return false
	if game.loot.squad_holds(BELL) or game.loot.drops.has(BELL):
		return false
	# "The caravan comes back after the horn is blown, with a new bell elite; until then it is gone once beaten."
	var blown: bool = "crown" in game and game.crown != null and bool(game.crown.gate_open)
	return blown or not game.loot._horn_mended()


## How things stand as a world opens: camped by day, gone in the dark.
func _start() -> void:
	if plan.is_empty():
		return
	told_leave = false
	var there := not LandLight.dark() and wants_back()
	if there:
		beaten = false
	state = "camp" if there else "gone"
	_quiet(not there)
	_stand_camp(there)
	_end_ghost()
	_show()


## The enemies' plan leaves the caravan's place empty, or fills it.
func _quiet(on: bool) -> void:
	if _foes() == null or group < 0:
		return
	if on:
		_foes().quiet[group] = true
	else:
		_foes().quiet.erase(group)


## Is somebody of the caravan close to player i (pages.gd: no card of words before their noses)?
func camp_near(i: int) -> bool:
	return i >= 0 and i < players.size() and _living().any(func(e): return e.global_position.distance_to(players[i].global_position) < 14.0 * TILE)


func _tick_caravan(delta: float) -> void:
	if group < 0 or _foes() == null:
		return
	var pack = _pack()
	var dark := LandLight.dark()
	if not beaten and state != "gone" and (_foes().fallen.get(group, {}) as Dictionary).has(0):
		beaten = true
		_save()
	match state:
		"camp":
			if not dark and not beaten:
				return
			_quiet(true)
			if _living().is_empty():
				# Nobody left to pack: what stands there goes once nobody is there to see it.
				if _nearest(middle()) > OFF_SCREEN * TILE:
					_gone()
			elif not pack.alert:
				state = "leaving"
				pack_t = 0.0
				if not told_leave and dark and _nearest(middle()) < 14.0 * TILE:
					told_leave = true
					_tell(SAYS["leave"])
		"leaving":
			if _living().is_empty():
				if not _cart_seen() and _nearest(middle()) > OFF_SCREEN * TILE:
					_gone()
				return
			if pack.alert:
				_drop_cart()
				return
			pack_t += delta
			_pack_up()
			_walk_off(pack)
		"gone":
			if not cart.is_empty() and bool(cart["up"]) and not _cart_seen():
				_cart_up(false)
			if dark or not wants_back():
				return
			if pack != null:
				return                 # (somebody of the last one is still about)
			if _nearest(middle()) > OFF_SCREEN * TILE:
				_back_again()
				_stand_camp(true)
				state = "camp"
			elif _unseen(away_at()) and _foes().on:
				_back_again()
				state = "coming"
				pack_t = 0.0
				_walk_in()
		"coming":
			if pack == null or _living().is_empty():
				_stand_camp(not _living().is_empty() or not beaten)
				state = "camp"
				return
			if pack.alert:
				_drop_cart()
				return
			if dark or beaten:
				state = "leaving"
				_quiet(true)
				return
			_come_on(delta)


func _gone() -> void:
	state = "gone"
	_quiet(true)
	_stand_camp(false)


func _back_again() -> void:
	if beaten:
		beaten = false
		_save()
	_foes().fallen.erase(group)
	_quiet(false)


func _cart_seen() -> bool:
	return not cart.is_empty() and bool(cart["up"]) and not _unseen(cart["at"])


## The camp's small pieces go one after another, each in a puff of smoke; the fire last.
func _pack_up() -> void:
	var order := ["barrel", "pot", "banner", "fire"]
	for c in camp:
		if (c["node"] as Node2D).visible and pack_t > 0.8 + 0.7 * float(order.find(str(c["name"]))):
			_stand_piece(c, false)
			_puff(c["feet"])
			if _nearest(c["feet"]) < 500.0:
				Sfx.play(game, "thud", -14.0, 1.3)


## Everybody of the caravan walks off by the way out, one of them with the cart; out of sight, they are gone.
func _walk_off(pack) -> void:
	var out := away_at()
	var there: Array = _living()
	if not cart.is_empty() and bool(cart["up"]):
		_haul(there, out)
	for k in there.size():
		var e = there[k]
		if not cart.is_empty() and e == cart["who"]:
			continue
		if pack_t < 1.0 + 0.6 * float(k):
			continue
		_send(e, out + Vector2.from_angle(float(k) * 2.1) * 30.0)
	for e in there:
		if e.global_position.distance_to(out) < 80.0 and _unseen(e.global_position):
			if not cart.is_empty() and e == cart["who"]:
				cart["who"] = null
				_cart_up(false)
			pack.members.erase(e)
			e.queue_free()
	if pack.living().is_empty():
		_foes().packs.erase(group)
		_gone()


## Its own code walks it "home"; home is where we say (as quarry.gd's goblins with the kegs).
func _send(e, to: Vector2) -> void:
	e.home = to
	if e.global_position.distance_to(to) > 28.0:
		e.life = "home"
		e.life_t = 30.0


## One of `there` takes the cart and drags it to `to`: a warrior before the elite, never the dog.
func _haul(there: Array, to: Vector2) -> void:
	if cart["who"] == null or not is_instance_valid(cart["who"]) or not (cart["who"] in there):
		cart["who"] = null
		cart["drags"] = false
		for e in there:
			if str(e.kind) != "scrap_hound" and (cart["who"] == null or bool(cart["who"].elite)):
				cart["who"] = e
		if cart["who"] == null:
			return
	var e = cart["who"]
	var at: Vector2 = cart["at"]
	if not bool(cart["drags"]):
		_send(e, at)
		if e.global_position.distance_to(at) < 58.0:
			cart["drags"] = true
			_cart_solid(false)
		return
	_send(e, to)
	# It comes along behind him, no faster than he pulls.
	var feet: Vector2 = e.global_position + Vector2(0, SORT_BIAS)
	var d := feet - at
	if d.length() > 40.0:
		cart["at"] = feet - d.normalized() * 40.0
	_place_cart()


func _drop_cart() -> void:
	if not cart.is_empty() and cart["who"] != null:
		cart["who"] = null
		cart["drags"] = false
		cart["node"].queue_redraw()


## Morning, with somebody at the ruin: the caravan comes in by the way it left.
func _walk_in() -> void:
	var pack = _foes()._wake(group)
	var from := away_at()
	for k in pack.members.size():
		var e = pack.members[k]
		e.set_meta("camp_home", e.home)
		var spot: Vector2 = from + Vector2.from_angle(float(k) * 1.7) * 22.0
		if not _foes().nav.is_free(Vector2i(floori(spot.x / TILE), floori(spot.y / TILE))):
			spot = from + Vector2(float(k) * 3.0, float(k) * 2.0)
		e.global_position = spot
		_send(e, e.home)
	if not cart.is_empty():
		cart["at"] = from
		cart["who"] = null
		_cart_up(true)


func _come_on(_delta: float) -> void:
	var there := _living()
	if not cart.is_empty():
		_haul(there, cart["home"])
	for e in there:
		if not cart.is_empty() and e == cart["who"]:
			continue
		_send(e, e.get_meta("camp_home", e.home))
	var here: bool = _nearest(middle()) > OFF_SCREEN * TILE       # (nobody looks: they are there)
	if cart.is_empty():
		here = here or there.any(func(e): return e.global_position.distance_to(e.home) < 60.0)
	else:
		# (He stops within 28 of its place and it is 40 behind him: coming straight up from the south it never got nearer.)
		here = here or ((cart["at"] as Vector2).distance_to(cart["home"]) < 72.0)
	if not here:
		return
	for e in there:
		e.home = e.get_meta("camp_home", e.home)
	for c in camp:
		_puff(c["feet"])
	_stand_camp(true)
	state = "camp"


# --- The keeper's echo -------------------------------------------------------------------------------------

func _make_ghost() -> void:
	var n := Piece.new()
	n.draws = _draw_ghost
	n.visible = false
	n.add_to_group("unlit")          # (he is his own light)
	world.add_child(n)
	ghost = {"on": false, "node": n, "at": Vector2.ZERO, "way": PackedVector2Array(), "k": 0, "stand": 0.0, "alpha": 0.0, "going": false,
		"alone": 0.0, "look": "front", "flip": false, "leave": false, "shown": false}


func _end_ghost() -> void:
	if ghost.is_empty():
		return
	ghost["on"] = false
	ghost["alpha"] = 0.0
	ghost["node"].visible = false


## May he walk now? In the dark, with a door to show, once the goblins are gone and nobody is being hunted there.
func ghost_may() -> bool:
	return ok() and has_cellar() and LandLight.dark() and _living().is_empty()


var _whisper := 0.0                  # seconds until he is heard again (only for the ear)

func _tick_ghost(delta: float) -> void:
	if not ok():
		return
	if not bool(ghost["on"]):
		ghost_rest = maxf(ghost_rest - delta, 0.0)
		var from := (Vector2(plan["start"]) + Vector2(0.5, 0.5)) * TILE
		if ghost_rest <= 0.0 and ghost_may() and _nearest(from) < GHOST_SEES * TILE:
			ghost.merge({"on": true, "at": from, "alpha": 0.0, "leave": false, "alone": 0.0, "going": true, "shown": false}, true)
			_find_way()
			if not ghost_seen:
				ghost_seen = true
				_tell(SAYS["ghost"])
			_whisper = 0.0
		return
	_whisper -= delta
	if _whisper <= 0.0 and not bool(ghost["leave"]):
		_whisper = randf_range(4.0, 8.0)
		Sounds.say(game, "ghost_whisper", 1.0, 0.0, ghost["at"])
	var near := _nearest(ghost["at"]) / TILE
	if not ghost_may() or near > 24.0:
		ghost["leave"] = true
	if bool(ghost["leave"]):
		ghost["alpha"] = maxf(float(ghost["alpha"]) - delta / 1.4, 0.0)
		if float(ghost["alpha"]) <= 0.0:
			_end_ghost()
			ghost_rest = float(GHOST_AGAIN)
			return
	else:
		ghost["alpha"] = minf(float(ghost["alpha"]) + delta / 1.4, 1.0)
	if near > float(GHOST_WAITS):
		ghost["going"] = false
	elif near < float(GHOST_GOES):
		ghost["going"] = true
	var way: PackedVector2Array = ghost["way"]
	if int(ghost["k"]) < way.size():
		if bool(ghost["going"]) and float(ghost["alpha"]) > 0.6 and not bool(ghost["leave"]):
			var at: Vector2 = ghost["at"]
			var to: Vector2 = way[int(ghost["k"])]
			var d := to - at
			ghost["at"] = at.move_toward(to, float(GHOST_PACE) * delta)
			if d.length() > 1.0:
				_ghost_looks(d)
			if (ghost["at"] as Vector2).distance_to(to) < 0.5:
				ghost["k"] = int(ghost["k"]) + 1
	elif not bool(ghost["leave"]):
		# He is there: with his back to you, at the rock.
		ghost["look"] = "back"
		if not bool(ghost["shown"]):
			if near < float(GHOST_WAITS):
				ghost["shown"] = true
				ghost["stand"] = 0.0
				_show_door()
		else:
			ghost["stand"] = float(ghost["stand"]) + delta
			if float(ghost["stand"]) > float(GHOST_STANDS):
				ghost["leave"] = true
	ghost["node"].visible = true
	ghost["node"].position = (ghost["at"] as Vector2) - Vector2(0, SORT_BIAS)
	ghost["node"].queue_redraw()


func _ghost_looks(d: Vector2) -> void:
	if absf(d.x) > absf(d.y) * 0.8:
		ghost["look"] = "side"
		ghost["flip"] = d.x < 0.0
	else:
		ghost["look"] = "front" if d.y > 0.0 else "back"


## His whole way: past the lectern, without stopping, and on to the cellar's door.
func _find_way() -> void:
	ghost["k"] = 0
	var way := PackedVector2Array()
	var from: Vector2 = ghost["at"]
	for to: Vector2 in [lectern_foot() + Vector2(0, 22), door_at() + Vector2(0, 8)]:
		if _foes() != null and _foes().nav != null:
			var part: PackedVector2Array = _foes().nav.path(from, to)
			if part.size() > 0:
				part.remove_at(0)    # (the tile he stands on)
			way.append_array(part)
		way.append(to)
		from = to
	ghost["way"] = way


func _show_door() -> void:
	if door_found:
		return
	door_found = true
	_tell(SAYS["door"])
	Sfx.play(game, "pickup", -10.0, 0.7)
	_show()
	_save()


func _draw_ghost(n: Piece) -> void:
	var f := int(clock * 5.0) % 4
	var a := float(ghost["alpha"]) * 0.86
	var bob := roundf(sin(clock * 2.2) * 1.4) * PX
	_oval(n, Vector2(0, SORT_BIAS), Vector2(12, 4), Color(0.55, 0.85, 0.85, 0.14 * a))
	_put(n, "keeper_%s_%d" % [ghost["look"], f], Vector2(0, SORT_BIAS - 3.0 + bob), bool(ghost["flip"]) and str(ghost["look"]) == "side", Color(1, 1, 1, a))


# --- The journal and the cellar --------------------------------------------------------------------------------

func _holds(i: int, item: String) -> bool:
	return _tools() != null and i >= 0 and i < _tools().hands.size() and _tools().bag_of(i).count(item) > 0


func _about(item: String) -> bool:
	for i in players.size():
		if _holds(i, item):
			return true
	return game != null and "loot" in game and game.loot != null and game.loot.drops.has(item)


func take_journal(i: int) -> bool:
	if journal != "" or _tools() == null:
		return false
	_tools().bag_of(i).put_back(JOURNAL)
	journal = "taken"
	_tell(SAYS["journal"])
	if "pages" in game and game.pages != null:
		game.pages.read_journal(i)       # (its words, and the side quest it is the first of)
	Sfx.play(game, "pickup", -6.0, 0.9)
	_show()
	_save()
	return true


## Player i hands the journal to the old smith: his own hand, and a blank stone for it.
func give_journal(i: int) -> bool:
	if not _holds(i, JOURNAL):
		return false
	_tools().bag_of(i).take(JOURNAL, 1)
	if journal != "given":           # (one journal, one stone)
		game.loot.give(i, "passive_blank", 1, game.folk.smith_home())
		_tell(SAYS["given"])
	journal = "given"
	game.folk.smith_will_say("smith_journal")
	Sfx.play(game, "pickup", -6.0, 1.1)
	_save()
	if "pages" in game and game.pages != null:
		game.pages.handed()              # (one of the keepers' four: it may be the last)
	return true


func door_at() -> Vector2:
	return (plan["cellar"]["mark"] as Vector2) * 2.0


func is_open() -> bool:
	return has_cellar() and map.opened.has(int(plan["cellar"]["veil"]))


func _make_door() -> void:
	door = Piece.new()
	door.position = door_at() - Vector2(0, SORT_BIAS)
	door.draws = func(n: Piece) -> void: _put(n, "door_open" if is_open() else "door", Vector2(0, SORT_BIAS))
	world.add_child(door)
	if game != null and "interactables" in game:
		game.interactables.append({"at": door_at() + Vector2(0, 10), "radius": REACH, "lift": 62.0, "text": "The cellar door",
			"words": func(i): return "Unlock the cellar" if _holds(i, KEY) else "Try the cellar door",
			"can": func(_i): return door_found and not is_open(), "use": func(i): use_door(i)})


func use_door(i: int) -> bool:
	if not door_found or is_open():
		return false
	if not _holds(i, KEY):
		_tell(SAYS["locked"])
		Sounds.play(game, "ui_no", "click", -8.0, 0.6)
		return false
	_tools().bag_of(i).take(KEY, 1)
	Sfx.play(game, "click", -6.0, 0.8)
	game.find_room(int(plan["cellar"]["veil"]))
	_tell(SAYS["open"])
	_show()
	_save()
	return true


func _show() -> void:
	if lectern != null:
		lectern.queue_redraw()
	if door != null:
		door.visible = door_found or is_open()
		door.queue_redraw()


## Nothing here can be lost for good: a journal or a key that nobody playing has is back where it was found.
func _look_after() -> void:
	if journal == "taken" and not _about(JOURNAL):
		journal = ""
		_show()
	var quarry = game.quarry if game != null and "quarry" in game else null
	if quarry != null and quarry.key_taken and has_cellar() and not is_open() and not _about(KEY):
		quarry.key_taken = false
		quarry._show()


func _tell(text: String) -> void:
	if game != null and "loot" in game and game.loot != null:
		game.loot.say(text, 4.5)


func _save() -> void:
	if game != null and game.has_method("save_now"):
		game.save_now()


# --- Each tick, and the save ------------------------------------------------------------------------------------

func tick(delta: float) -> void:
	if plan.is_empty():
		return
	clock += delta
	_tick_arrivals(delta)
	if ok():
		_tick_caravan(delta)
		_tick_ghost(delta)
		for c in camp:
			if (c["node"] as Node2D).visible:
				c["node"].step(delta)
	_look -= delta
	if _look <= 0.0:
		_look = 1.0
		_look_after()
		_show()


## Somebody who was far off a moment ago and now stands here came by the waystone: the camp takes a moment to notice.
func _tick_arrivals(delta: float) -> void:
	var here := middle()
	for i in players.size():
		if not is_instance_valid(players[i]):
			continue
		var at: Vector2 = players[i].global_position
		if i < _last.size() and at.distance_to(_last[i]) > 400.0 and at.distance_to(here) < 20.0 * TILE:
			_calm = float(ARRIVE_CALM)
		if i < _last.size():
			_last[i] = at
		else:
			_last.append(at)
	if group < 0 or _foes() == null:
		return
	if _calm > 0.0:
		_calm -= delta
		_foes().plan[group]["left"] = _calm > 0.0


func world_data() -> Dictionary:
	if plan.is_empty():
		return {}
	return {"watchpost": {"beaten": beaten, "journal": journal, "door": door_found, "seen": ghost_seen}}


func set_world_data(d) -> void:
	if plan.is_empty():
		return
	if d is Dictionary and (d as Dictionary).get("watchpost") is Dictionary:
		var w: Dictionary = d["watchpost"]
		beaten = w.get("beaten") is bool and bool(w["beaten"])
		# ("desk" was a journal the ghost had shown and nobody had taken, until 26 December: on the lectern now)
		journal = str(w["journal"]) if str(w.get("journal", "")) in ["taken", "given"] else ""
		door_found = w.get("door") is bool and bool(w["door"])
		ghost_seen = w.get("seen") is bool and bool(w["seen"])


## Everybody has what they carry (highlands.gd, once the hands are filled): only now can it be told whether the bell is
## still about, and so whether the caravan is back in its camp.
func arrive() -> void:
	_start()


## Online: what must be the same on both computers (README, "Playing online"; asked by the Highlands' own `net_state`).
func net_state() -> Array:
	var out: Array = [state, beaten, pack_t, journal, door_found, ghost_seen, ghost_rest, _calm]
	if cart.get("at") is Vector2:
		out.append(cart["at"])
	if not ghost.is_empty():
		out.append_array([ghost.get("on"), ghost.get("at"), ghost.get("k"), ghost.get("stand"), ghost.get("alone")])
	return out
