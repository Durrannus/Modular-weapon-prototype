extends Node
## THE LOST WOODCUTTER OF HOLLOWOAK FOREST (31 December 2026; the Game Bible, forest tab). The forest has grown his hut shut. Any
## axe chops him out, but the noise draws root grabbers. He wants a room at your base, as Pip did, and then teaches the
## Mossweave Boots (Darren, 27 December: "you can make mossweave boots or feathered mossweave boots"). Steel tools are his to teach
## once somebody brings him a steel bar: steel_lesson.gd.
##
## THE WEE FARM (Darren, 31 December: "can we also get a hoe and the ability to craft a watering can from him so you can clear ground to
## plant trees and flowers"): with the boots he hands over his hoe, to everybody who has none, and teaches the watering can (at an anvil:
## stations.gd); from then on he sells saplings (wood_shop.gd). What is done with them is farm.gd's.
##
## What has come of it is `kept`, a few words the world keeps: "heard" (somebody knocked), "half" (cut),
## "free", "asked" (he has said that he wants a room), "taught". Which grabbers come is the game's dice; the rest goes by its tick.
##
## FOR WHOEVER PUTS HIM IN A WORLD (the lab's forest does: forest.gd), as herbalist.gd: set game, map (only read), world, land (the
## forest's view, which stands his hut anew), players, tools, ui, loot, foes, and `homes` (build.gd) where there is a base; add it to the
## tree and call `setup()` (it may be in the middle of play); `tick(delta)` every tick. `uses` is what there is to use. `world_data()`
## and `set_world_data()` work without `setup()`.
##
## Claude's: his words, how many blows, how many grabbers come and when, that he stays in his door until they are gone, that the room he wants is as Pip's, that he waits before his hut
## until it is there, that what he teaches is everybody's in that world, what a sapling costs, and that the lab's forest, which has
## no base, gives you a pair, a hoe and a can to try.

const Art := preload("res://scripts/art.gd")
const Bag := preload("res://scripts/highlands/bag.gd")
const Folk := preload("res://scripts/highlands/folk.gd")
const Helpers := preload("res://scripts/highlands/helpers.gd")
const LandMap := preload("res://scripts/highlands/land_map.gd")
const Nav := preload("res://scripts/highlands/nav.gd")
const Net := preload("res://scripts/net/net.gd")
const Sfx := preload("res://scripts/sfx.gd")
const Sounds := preload("res://scripts/sounds.gd")
const Sim := preload("res://scripts/sim.gd")
const Tools := preload("res://scripts/highlands/tools.gd")
const WoodShop := preload("res://scripts/forest/wood_shop.gd")
const Work := preload("res://scripts/highlands/farm_work.gd")
const SteelLesson := preload("res://scripts/forest/steel_lesson.gd")

const WHO := "woodcutter"
const NAME := "The woodcutter"
const INSIDE := "Somebody inside"
const FACE := "forest/folk/woodcutter_portrait.png"
const BOOK := "forest/folk/woodcutter.json"
const SHEET := "forest/folk/woodcutter.png"
const TILE := 32.0
const UNIT := Art.NEW_PX
const BOOTS := "mossweave_boots"
const TEACH := ["mossweave", Work.CAN]      # what he teaches, as loot.gd keeps it
const SAPLINGS := ["pine_sapling", "rowan_sapling", "oak_sapling"]
const WORDS := ["heard", "half", "free", "asked", "taught", "steel"]

static var BLOWS := 64.0             # blows of a shoddy axe: eight swings of an iron one
static var FIRST := 3                # root grabbers that come at the first noise ...
static var THEN := 4                 # ... and when his hut is half free ...
static var MORE := 1                 # ... and as many again for each further player
static var SAPLING_PRICE := 6        # coins for a pine or a rowan ...
static var OAK_PRICE := 10           # ... and for an oak
const HEARD_AT := 0.2                # the share of the work after which they have heard it
const REACH := 62.0                  # world units
const TURNS := 3.6                   # tiles from him: that near, he turns to you
const BLINKS := 4.0
const FLAT := -6                     # as the forest's other flat things
const DOOR := Vector2(-6, 6)         # his feet in the doorway, from the hut's foot, in its pictures' pixels
const FRONT := Rect2(-96, -58, 176, 68)      # what an axe finds of the hut, the same way
const STANDS := [Vector2(-0.15, 2.0), Vector2(2.6, 2.0), Vector2(-3.0, 2.2), Vector2(-0.15, 3.6)]      # tiles from the hut's foot: the first with nobody on it
const SHAKE := [2.0, 2.0, -1.0]      # the hut, at a blow: so many of its pixels aside, each this long
const SHAKES := 0.07
const FAR := [14, 17, 20, 11]        # tiles from the hut: where the grabbers come from
const NEAR := 14.0                   # tiles: a grabber this near his hut keeps him in his door
const SEEN := Vector2(660, 400)      # half of what a player sees, and a little (world units)

## Coming out: he stands in the dark of his door, shades his eyes, shakes the leaves off, and walks into the light.
const DARK := 0.33                   # how much light he has in there
const WAITS := 0.7                   # seconds
const SHADES := 0.5                  # each of the first two pictures of `step_out` is held this long
const PACE := 1.5                    # tiles a second: what his walk was drawn for
const MOVE_TIME := 1.2               # seconds from one home to another (Pip's)

const KNOCK := ["Who's there? The forest's grown my door shut.", "Have you an axe? Any axe will do. But the roots don't like the noise."]
const HEARD := "The roots have heard you."
const OUT := ["Daylight! I'd near forgotten it.", "I'll not sleep in there again. Have you a room going, where you live?"]
const NO_ROOM := "Shut in all round, with a wooden door. A lantern, a bedroll, a table and a chair. I'll wait here."
const LACKS := "Coming on, is it? It still needs %s."
const BROKEN := "There's a draught. My room needs %s."
const TEACHES := ["Four walls, and not a root in sight.", "Here's how my boots are made. Moss, woven tight into leather: they don't mind a bog.",
	"And take my hoe. For a can to water with, it's iron and a bit of oak."]
const TO_TRY := ["Try these. Moss, woven tight into leather: they don't mind a bog.", "And here's my hoe, and a can. Trees want planting, too."]
const HOE_TOO := ["You've no hoe? Take one."]
const GREETINGS := ["When you've steel, bring me the first bars. I'll show you what an axe should be.", "Still dry, those boots?", "Quiet here. I like it."]
const ROOM_DONE := "The woodcutter's room is done. He is moving in."
const TAUGHT := "You can make Mossweave Boots and a watering can now."
const LAB := "(In a real world he'd want a room at your base first.)"

# (What scripts/ui/shop.gd asks of whoever keeps a shop, as herbalist.gd.)
const NET_NAME := "woodcutter"
const NET_ACTS := ["buy"]
const BLUEPRINTS := {}
const GIFTS := {}
const RUG_LINE := " "
var found := {}
var said_next := ""

var game
var map
var world: Node2D
var land
var players: Array = []
var tools
var ui
var loot
var foes
var homes                            # build.gd: the pieces the players built (null: no base here)

var kept := {}
var chops := 0.0
var sent := 0                        # how many times grabbers have come
var out := INF                       # seconds since his door opened
var stands := 0                      # which of STANDS he waits on
var bed := -1                        # his bed's tile number, once he lives with the players
var room := LandMap.NOWHERE         # the tile he stands on there
var room_ok := false
var greeted := 0
var speaking := false
var uses: Array = []
var hut := {}                        # the map's entry
var him: Folk.Actor
var body: CollisionShape2D
var shop: WoodShop
var group := -1                      # the grabbers', in foes.gd's plan
var _talk := {}
var _left: Array = []                # what lies cut before his door: a sprite after each half
var _shaken := INF
var _blink := BLINKS
var _seen := -1                      # build.gd's `touched` when the rooms were last looked at
var _rooms: Array = []
var _moving := 0.0
var _to := LandMap.NOWHERE


func setup() -> void:
	for t in map.stood:
		if str(t["piece"]).begins_with("hut_wood"):
			hut = t
	if hut.is_empty():
		return
	shop = WoodShop.new()
	shop.folk = self
	add_child(shop)
	shop.closed.connect(func(_i): game._swallow_presses())
	chops = BLOWS if kept.has("free") else BLOWS * 0.5 if kept.has("half") else 0.0
	sent = 2 if kept.has("half") else 0
	var book := Art.json(BOOK)
	var its: Dictionary = book["actors"][WHO]
	him = Folk.Actor.new()
	him.sheet = Art.texture(SHEET)
	him.strips = its["strips"]
	him.origin = Vector2(its["origin_feet"][0], its["origin_feet"][1])
	him.size = UNIT / Folk.Actor.PX
	him.under = "shadow_m"
	world.add_child(him)
	him.play("idle")
	_make_body()
	for k in 2:
		_left.append(_cuttings(book["pieces"]["cuttings_%d" % (k + 1)]))
	_show_hut()
	_place()
	if homes != null and bed >= 0:
		Helpers.lives(homes, NAME, bed)      # (before anybody else looks for a room)
	var front := Rect2(hut["at"] * TILE + FRONT.position * UNIT, FRONT.size * UNIT)
	tools.extras.append({"box": front, "tool": "axe", "can": func(): return not kept.has("free"),
		"blows": func(): return ceili(float(BLOWS) / 8.0), "strike": strike})
	_talk = {"at": _feet() * TILE, "radius": REACH, "lift": 72.0, "text": "Talk to the woodcutter", "can": func(_i): return waits() and not speaking, "use": talk}
	uses = [{"at": (hut["at"] + Vector2(-0.15, 0.6)) * TILE, "radius": REACH, "lift": 60.0, "text": "Knock",
		"can": func(_i): return not kept.has("heard") and chops <= 0.0 and not speaking, "use": knock}, _talk]


func _make_body() -> void:
	var stops := StaticBody2D.new()
	stops.collision_layer = 4            # as the land's rock
	stops.collision_mask = 0
	body = CollisionShape2D.new()
	body.shape = CircleShape2D.new()
	(body.shape as CircleShape2D).radius = 9.0
	body.disabled = true
	stops.add_child(body)
	world.add_child(stops)


func _cuttings(its: Dictionary) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = Art.texture(SHEET)
	s.region_enabled = true
	s.region_rect = Rect2(its["rect"][0], its["rect"][1], its["rect"][2], its["rect"][3])
	s.centered = false
	s.scale = Vector2(UNIT, UNIT)
	s.position = (hut["at"] * TILE + Vector2(its["from_foot"][0], its["from_foot"][1]) * UNIT).round()
	s.z_index = FLAT
	world.add_child(s)
	return s


func tick(delta: float) -> void:
	if him == null:
		return
	_shake(delta)
	if kept.has("free"):
		out = minf(out + delta, WAITS) if out <= WAITS and _roots_near() else out + delta      # (he looks out, and waits until they are gone)
		_tick_room(delta)
		_look(delta)
	var feet := _feet() * TILE
	body.get_parent().position = feet - Vector2(0, Folk.SORT_BIAS)
	if not waits():
		body.disabled = true
	elif body.disabled and players.all(func(p): return p.global_position.distance_to(feet) > 26.0):
		body.disabled = false                # (nobody is ever shut in where he stands)


# --- Chopping him out ----------------------------------------------------------------------------------------------------------

func strike(i: int, where: Vector2, worth := 1.0) -> void:
	chops += float(Tools.POWER.get(tools.make_of(i, "axe"), 1.0)) * worth
	_shaken = 0.0
	tools._chip(where, players[i].global_position, 7, tools._cols("wood"))
	tools._play("burst_wood", where)
	tools._sound("wood")
	if sent == 0 and chops >= float(BLOWS) * HEARD_AT:
		_send(int(FIRST))
		loot.say(HEARD)
	if not kept.has("half") and chops >= float(BLOWS) * 0.5:
		kept["half"] = true
		_falls(i)
		if sent < 2:
			_send(int(THEN))
	if chops >= float(BLOWS) - 0.001:
		_free(i)


## Are any of those who came to the noise still about?
func _roots_near() -> bool:
	var pack = foes.packs.get(group) if foes != null else null
	return pack != null and pack.living().any(func(e): return e.global_position.distance_to(hut["at"] * TILE) < NEAR * TILE)


## A root comes down before his door.
func _falls(i: int) -> void:
	_show_hut()
	var at: Vector2 = hut["at"] * TILE + Vector2(-4, 2)
	for off: float in [-26.0, 0.0, 26.0]:
		tools._play("burst_wood", at + Vector2(off, -10))
		tools._burst(at + Vector2(off, -10), 6, tools._cols("wood"))
		tools._dust(at + Vector2(off, 0))
	Sfx.play(game, "slam", -11.0, 1.1)
	Sfx.play(game, "thud", -6.0, 0.7)
	players[i].shake = maxf(players[i].shake, 3.0)


func _free(i: int) -> void:
	kept["free"] = true
	out = 0.0
	for k in STANDS.size():
		var at: Vector2 = hut["at"] + STANDS[k]
		if map.walkable(floori(at.x), floori(at.y)) and players.all(func(p): return p.global_position.distance_to(at * TILE) > 40.0):
			stands = k
			break
	_falls(i)
	_place()
	_save()


## How the hut stands now, and what has been cut lies before it.
func _show_hut() -> void:
	var piece := "hut_wood_open" if kept.has("free") else "hut_wood_half" if kept.has("half") else "hut_wood"
	if str(hut["piece"]) != piece:
		hut["piece"] = piece
		land.restand(hut)
	_left[0].visible = kept.has("half") and not kept.has("free")
	_left[1].visible = kept.has("free")


## The hut gives at a blow: two pixels aside, one back, still. (Looks only.)
func _shake(delta: float) -> void:
	if _shaken == INF:
		return
	var k := int(_shaken / SHAKES)
	_shaken = _shaken + delta if k < SHAKE.size() else INF
	var n: Node2D = land.node_of(hut)
	if n != null:
		n.position.x = roundf(hut["at"].x * TILE) + (SHAKE[k] * UNIT if k < SHAKE.size() else 0.0)


## Root grabbers come to the noise, from out of sight where there is such a place.
func _send(n: int) -> void:
	sent += 1
	n += int(MORE) * (players.size() - 1)
	if foes == null or not foes.on or n <= 0:
		return
	var home: Vector2 = hut["at"] + Vector2(-0.15, 2.0)
	if group < 0:
		group = foes.plan.size()
		foes.plan.append({"id": group, "pocket": -1, "home": home, "r": 5.0, "members": [], "what": "grabbers", "band": "to the noise", "site": "woodcutter", "left": true})
		foes.quiet[group] = true             # (nobody lives here: only the noise brings them)
	var members: Array = foes.plan[group]["members"]
	var pack = foes.packs.get(group)
	if pack == null:
		pack = foes._wake(group)
		for e in pack.members:
			e.queue_free()
		pack.members.clear()
	pack.home = home * TILE
	var ways := _ways_in(n)
	for k in n:
		members.append(["root_grabber", false])
		foes._put(pack, group, members.size() - 1, ways[k % ways.size()])
		pack.members[-1].home = pack.home
	pack.wake()


func _ways_in(n: int) -> Array:
	var nav = foes.nav
	var mid: Vector2 = (hut["at"] + Vector2(-0.15, 2.0)) * TILE
	var turn := Sim.between(0.0, TAU)
	var out_of_sight: Array = []
	var in_sight: Array = []
	for far: int in FAR:
		for s in 18:
			var at := mid + Vector2.from_angle(turn + TAU * (s * 7 % 18) / 18.0) * far * TILE
			if not nav.is_free(Nav.tile_of(at)):
				continue
			var steps: int = nav.steps(at, mid)
			if steps < 0 or steps > far * 3:
				continue
			var seen := players.any(func(p): return absf(p.global_position.x - at.x) < SEEN.x and absf(p.global_position.y - at.y) < SEEN.y)
			(in_sight if seen else out_of_sight).append(Nav.middle_of(Nav.tile_of(at)))
			if out_of_sight.size() >= n:
				return out_of_sight
	var all := out_of_sight + in_sight
	return all if not all.is_empty() else [mid]


# --- Where he is, and what is seen of him -----------------------------------------------------------------------------------------

## Has he a room with the players?
func has_room() -> bool:
	return bed >= 0


## Is he where he lives now, and not on his way?
func waits() -> bool:
	return kept.has("free") and out >= _comes_out() and _moving <= 0.0


func _door() -> Vector2:
	return hut["at"] + DOOR / 40.0


func _spot() -> Vector2:
	return hut["at"] + STANDS[stands]


## Until when he stands in his door, and until when he walks.
func _in_door() -> float:
	return WAITS + SHADES * 2.0 + 1.0


func _comes_out() -> float:
	var way := _spot() - _door()
	return _in_door() + (absf(way.x) + absf(way.y)) / PACE


## His feet, in tiles.
func _feet() -> Vector2:
	if room != LandMap.NOWHERE:
		return Vector2(room) + Vector2(0.5, 0.75)
	if not kept.has("free") or out >= _comes_out():
		return _spot()
	var gone := maxf(out - _in_door(), 0.0) * PACE
	var way := _spot() - _door()
	var down := minf(gone, way.y)
	return _door() + Vector2(minf(gone - down, absf(way.x)) * signf(way.x), down)


func _place() -> void:
	him.visible = kept.has("free")
	him.position = _feet() * TILE - Vector2(0, Folk.SORT_BIAS)
	him.ahead = maxf(roundf(hut["at"].y * TILE) + 1.0 - him.position.y, 0.0) if room == LandMap.NOWHERE else 0.0      # (in his doorway he is before the hut)
	him.position.y += him.ahead
	if not _talk.is_empty():
		_talk["at"] = _feet() * TILE


func _look(delta: float) -> void:
	_place()
	him.scale.x = 1.0
	him.modulate = Color.WHITE
	if _moving > 0.0:
		him.modulate.a = absf(_moving / (MOVE_TIME * 0.5) - 1.0)
	if out >= _comes_out():
		_stand(delta)
		return
	var in_door := _in_door()
	var light := lerpf(DARK, 1.0, clampf((out - in_door + 0.6) / 1.2, 0.0, 1.0))
	him.modulate = Color(light, light, light)
	if out < WAITS:
		him.play("idle")
	elif out < in_door:
		him.play("step_out", false)
		var t := out - WAITS
		him.at = (t / SHADES if t < SHADES * 2.0 else 2.0 + (t - SHADES * 2.0) * 6.0) / him.fps() + 0.0001
		him.step(0.0)
		return
	elif (out - in_door) * PACE < _spot().y - _door().y:
		him.play("walk_down")
	else:
		him.play("walk_side")
		him.scale.x = signf(_spot().x - _door().x)
	him.step(delta)


## He looks about him until somebody comes near; then he turns to them.
func _stand(delta: float) -> void:
	var at := _feet() * TILE
	var near := players.any(func(p): return p.global_position.distance_to(at) < TURNS * TILE)
	_blink -= delta
	if speaking:
		him.play("talk")
	elif not near:
		him.play("idle_side")
	elif him.anim == "idle_side":
		him.play("turn", false)
	elif not him.anim in ["idle", "turn", "blink"] or him.done():
		him.play("idle")
	elif him.anim == "idle" and _blink <= 0.0:
		_blink = BLINKS
		him.play("blink", false)
	him.step(delta)


# --- Talking to him ----------------------------------------------------------------------------------------------------------------

func knock(i: int) -> void:
	if ui.busy():
		return
	Sfx.play(game, "thud", -10.0, 1.7)
	_say(KNOCK, i, Callable(), true)
	kept["heard"] = true


func talk(i: int) -> void:
	if ui.busy() or not waits():
		return
	if not kept.has("asked"):
		kept["asked"] = true
		_say(OUT, i, func(): loot.say(LAB) if homes == null else null)
		_save()
	elif homes == null:
		_gives(i)
	elif bed < 0:
		var best := Helpers.started(_rooms)
		_say([NO_ROOM if best.is_empty() else LACKS % Helpers.missing_words(WHO, best)], i)
	elif not kept.has("taught"):
		kept["taught"] = true
		_teach()
		_hands(i, [Work.HOE])
		_say(TEACHES, i, func():
			loot.say(TAUGHT)
			shop.open(i))
		_save()
	elif not SteelLesson.shows(self, i):
		_teach()                             # (somebody who came to this world later)
		if _hands(i, [Work.HOE]):
			_say(HOE_TOO, i, func(): shop.open(i))
		else:
			shop.open(i)


## The lab's forest has no base to live at and nothing to make boots with.
func _gives(i: int) -> void:
	kept["taught"] = true
	if _hands(i, [BOOTS, Work.HOE, Work.CAN]):
		_say(TO_TRY, i, func(): shop.open(i))
	else:
		shop.open(i)


## Hands player i whichever of these they have none of, seen to fly over to them. True if there was one.
func _hands(i: int, these: Array) -> bool:
	var bag = tools.bag_of(i)
	var at := _feet() * TILE
	var n := 0
	for item: String in these:
		if bag.count(item) > 0:
			continue
		bag.put_back(item)                   # (it always finds room)
		tools.flies.append({"from": at + Vector2(0, -20), "spot": at + Vector2(14 * n - 7 * (these.size() - 1), 14), "i": i, "t": 0.0, "wait": 0.1 + 0.12 * n, "item": item})
		n += 1
	if n > 0:
		Sounds.play(game, "pick_up", "pickup", -8.0, 0.9)
	return n > 0


func _teach() -> void:
	for k in players.size():
		for what: String in TEACH:
			loot.learn(k, what)


# --- His shop (wood_shop.gd draws it) ------------------------------------------------------------------------------------------------

## What he says as his shop opens.
func greeting(_i: int) -> String:
	greeted += 1
	return BROKEN % Helpers.missing_words(WHO, Helpers.look(homes, WHO, homes.tile_at(bed))) if bed >= 0 and not room_ok else GREETINGS[(greeted - 1) % GREETINGS.size()]


func wares() -> Array:
	return SAPLINGS


func price(item: String) -> int:
	return int(OAK_PRICE if item == "oak_sapling" else SAPLING_PRICE)


func ware_name(item: String) -> String:
	return Bag.name_of(item)


func ware_text(item: String) -> String:
	return Bag.text_of(item)


## Player i buys one: "" it is theirs, else why not.
func buy(i: int, item: String) -> String:
	return WoodShop.sell(self, i, item, wares() if kept.has("taught") else [])


func _say(lines: Array, i: int, done := Callable(), hidden := false) -> void:
	speaking = true
	ui.say(INSIDE if hidden else NAME, "" if hidden else FACE, lines, func():
		speaking = false
		game._swallow_presses()
		if done.is_valid():
			done.call(), [], i)


func _save() -> void:
	if game.has_method("save_now"):
		game.save_now()


# --- His room (helpers.gd says what makes one; as Pip's, folk.gd) -------------------------------------------------------------------------

func _tick_room(delta: float) -> void:
	if homes == null or not kept.has("asked") or out < _comes_out():
		return
	if _moving > 0.0:
		var was := _moving
		_moving = maxf(_moving - delta, 0.0)
		if was > MOVE_TIME * 0.5 and _moving <= MOVE_TIME * 0.5:
			room = _to
			if room != LandMap.NOWHERE:
				Sfx.play(game, "pickup", -8.0, 1.0)
	elif int(homes.touched) != _seen:
		_look_at_rooms()


## Something was built, taken down or dug: is there a room for him, and is his own still whole?
func _look_at_rooms() -> void:
	var opening := _seen < 0 and bed >= 0
	_seen = int(homes.touched)
	_rooms = Helpers.rooms(homes, WHO)
	var home := Helpers.home(_rooms, bed, Helpers.taken(homes, NAME, game))
	room_ok = not home.is_empty()
	if room_ok:
		var first := bed < 0
		bed = int(home["bed"])
		Helpers.lives(homes, NAME, bed)
		if room == LandMap.NOWHERE or not (home["tiles"] as Dictionary).has(homes.key(room)) or homes.stands(room):
			var to := Helpers.stand(homes, home)
			_go_to(to if to != LandMap.NOWHERE else homes.tile_at(bed), opening)
		if first:
			_moves_in()
	elif bed >= 0 and str((homes.things.get(bed, {}) as Dictionary).get("id", "")) != "bedroll":
		bed = -1                             # (his bed is gone: back to his hut)
		Helpers.lives(homes, NAME, -1)
		_go_to(LandMap.NOWHERE, opening)


## HE HAS HIS ROOM: whatever is to come of that hangs here (on both computers, on the same tick; once for each time he gets one).
func _moves_in() -> void:
	loot.say(ROOM_DONE)
	_save()


func _go_to(tile: Vector2i, now: bool) -> void:
	Helpers.stands_on(homes, NAME, tile)
	_to = tile
	if now:
		room = tile
	else:
		_moving = MOVE_TIME


# --- What the quests show, what the world keeps, and what two computers must agree on ---------------------------------------------------------

func aim() -> String:
	if not kept.has("free"):
		return "Cut the woodcutter out of his hut" if kept.has("heard") or chops > 0.0 else ""
	return "Make a room for the woodcutter" if kept.has("asked") and homes != null and not has_room() else ""


func world_data() -> Dictionary:
	return {WHO: {"kept": kept.keys(), "stands": stands, "bed": bed}}


func set_world_data(d) -> void:
	var told = d.get(WHO) if d is Dictionary else null
	kept = {}
	stands = 0
	bed = -1
	out = INF
	if not told is Dictionary:
		return
	for word in told.get("kept") if told.get("kept") is Array else []:
		if str(word) in WORDS:
			kept[str(word)] = true
	for what in ["stands", "bed"]:
		if told.get(what) is int or told.get(what) is float:
			set(what, int(told[what]))
	stands = clampi(stands, 0, STANDS.size() - 1)


func net_state() -> Array:
	return [kept.keys(), chops, sent, stands, bed, room, _moving, greeted, speaking, out if out < 60.0 else INF]
