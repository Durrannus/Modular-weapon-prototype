extends RefCounted
## DIGGING WITH THE SHOVEL (version 172, Darren, 29 December 2026: "cant ad shovel to hotbar"). It goes on the bar like a
## potion does (tools.gd USABLE), is carried in the hand while its slot is picked, and the attack button digs with it:
## one dig a press, dig after dig while it is held. Where Nib has scraped the ground open, or a cross on the map says
## so, the dig opens the cache (nib.gd `dig`); anywhere else it only throws a little earth. The "Dig here" prompt still
## works with the shovel anywhere in the inventory, and plays the same move.
##
## The pictures are the art thread's (art/body/tools/<body>_basic_shovel.png, their times and the point where the blade
## goes in in shovel.json), a stand-in. tools.gd holds one of these for each player and asks it once a tick, as put_move.gd.
##
## Claude's choices: you stand still while you dig, and a dodge, a blow or a card ends it; digging where nothing is
## buried costs nothing and says nothing.

const Art := preload("res://scripts/art.gd")
const Sfx := preload("res://scripts/sfx.gd")
const Sounds := preload("res://scripts/sounds.gd")
const ID := "shovel"
const BOOK := "body/tools/shovel.json"
const EARTH := ["5c4632", "735a40", "46362a", "8a6c4c"]
const FACE := {"down": "south", "right": "east", "left": "west", "up": "north"}
const LEN := 0.8                # without the book (a character with no pictures of it)
const HIT := 0.45

static var REACH := 44.0        # world units from where the blade goes in: a cache this near is dug

var t := -1.0                   # seconds into it (-1: not digging)
var dir := Vector2.DOWN
var struck := false
var cache := -1                 # the one the prompt was used on (-1: whatever lies there)


static func sheet(p) -> Texture2D:
	return p.dressed("body/tools/%s_basic_shovel.png" % str(p.character))


static func length() -> float:
	return _until(Art.json(BOOK).get("ms", []).size())


## When the blade goes in.
static func hits_at() -> float:
	return _until(int(Art.json(BOOK).get("hit", 0))) if not Art.json(BOOK).is_empty() else HIT


static func _until(n: int) -> float:
	var ms: Array = Art.json(BOOK).get("ms", [])
	if ms.is_empty():
		return LEN
	var out := 0.0
	for k in mini(n, ms.size()):
		out += float(ms[k]) / 1000.0
	return out


static func frame(at: float) -> int:
	var ms: Array = Art.json(BOOK).get("ms", [])
	var till := 0.0
	for k in ms.size():
		till += float(ms[k]) / 1000.0
		if at < till:
			return k
	return maxi(ms.size() - 1, 0)


## Starts a dig that way; `k`: on this cache (the prompt). Not while one is going.
func start(p, way: Vector2, k := -1) -> void:
	if t >= 0.0:
		return
	t = 0.0
	struck = false
	cache = k
	dir = way.normalized() if way.length() > 0.1 else p.face_dir


## Once a tick, after the tools have had their say.
func tick(tools, i: int, delta: float) -> void:
	if t < 0.0:
		return
	var p = tools.players[i]
	t += delta
	if t >= length() or p.is_down or p.frozen or p.dodge_timer > 0.0 or p.current_step >= 0:
		stop(p)
		return
	p.tool_dir = dir
	p.tool_move = 0.0
	if not struck and t >= hits_at():
		struck = true
		_strike(tools, i, p)
	p.tool_look = look(p, frame(t))


func stop(p) -> void:
	t = -1.0
	p.tool_dir = Vector2.ZERO
	p.tool_move = 1.0


static func look(p, col: int) -> Dictionary:
	var book: Dictionary = Art.json(BOOK)
	var tex := sheet(p)
	if tex == null or book.is_empty():
		return {}
	return {"tex": tex, "col": col, "rest": false, "cell": Vector2(book["cell"][0], book["cell"][1]), "feet": Vector2(book["feet"][0], book["feet"][1])}


## Where the blade goes in, in the world.
func blade(p) -> Vector2:
	var pt: Array = Art.json(BOOK).get("strike", {}).get(str(p.character), {}).get(str(FACE.get(str(p.facing), "south")), [])
	if pt.size() != 2:
		return p.global_position + dir * 22.0
	var turned := -1.0 if p.body_left and str(p.facing) != "left" else 1.0
	return p.tool_point(Vector2(float(pt[0]) * turned, float(pt[1])))


func _strike(tools, i: int, p) -> void:
	var at := blade(p)
	tools._burst(at, 7, EARTH)
	Sounds.play(tools.game, "hoe", "thud", -9.0, 1.35)
	var nib = _nib(tools)
	if nib == null:
		return
	var k: int = cache if cache >= 0 else nib.open_near(at, p.global_position, REACH)
	if k >= 0:
		nib.dig(k, i)


static func _nib(tools):
	var den = tools.game.den if tools.game != null and "den" in tools.game else null
	return den.nib if den != null and "nib" in den else null
