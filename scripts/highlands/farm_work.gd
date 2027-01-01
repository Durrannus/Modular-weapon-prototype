extends RefCounted
## THE MOVES OF THE WEE FARM (farm.gd): the hoe going in, the can pouring, bending to put a seed in or to pick. tools.gd holds
## one of these for each player, as it does the shovel's: it says when the attack button is down with one of the farm's things
## in the hand (`button`) and asks it once a tick (`tick`).
##
## The pictures are the art thread's stand-ins (art/body/tools/: hoe.json, watering_can.json say the times); sowing and picking
## use the move of putting a thing down (put_move.gd).
##
## Claude's: you stand still for each stroke; held down, the button goes on by itself wherever you aim next that wants it, so a
## row is hoed or watered by walking along it, and never says that it can't until it is pressed afresh.

const Plants := preload("res://scripts/highlands/farm_plants.gd")
const Art := preload("res://scripts/art.gd")
const Sfx := preload("res://scripts/sfx.gd")
const Sounds := preload("res://scripts/sounds.gd")

const HOE := "iron_hoe"
const CAN := "watering_can"
const BOOKS := {HOE: "body/tools/hoe.json", CAN: "body/tools/watering_can.json"}
const FILL_FRAMES := [0, 1, 1, 1, 6, 7]           # dipping the can: tipped and up again, no water out of it
const DRY_FRAMES := [0, 1, 1, 6, 7]
const EARTH := ["5c4632", "735a40", "46362a", "8a6c4c"]
const WATER := ["8ab4c8", "b4d4e0", "6c98b0"]

var what := ""                    # "" nothing, else what farm.gd `asks` said
var id := ""                      # and with what in hand
var tile := Vector2i.ZERO
var dir := Vector2.DOWN
var t := 0.0                      # seconds into it
var done := false                 # its blow has landed, its water is out


static func takes(item: String) -> bool:
	return item == HOE or item == CAN or Plants.is_seed(item)


static func sheet(p, item: String) -> Texture2D:
	return p.dressed("body/tools/%s_%s.png" % [str(p.character), item])


## How a player carries it: [tool, make], as tools.gd `_carried` says it ([]: a seed, nothing in the hand).
static func carried(item: String) -> Array:
	return ["hoe", "iron"] if item == HOE else ["can", "watering"] if item == CAN else []


## The attack button is down with `item` in player i's hand.
func button(tools, i: int, item: String, fresh: bool) -> void:
	var p = tools.players[i]
	var h = tools.hands[i]
	if what != "" or tools.farm == null or p.need_release or p.current_step >= 0 or p.dodge_timer > 0.0 or h.put.t >= 0.0:
		return
	var at: Vector2i = tools.farm.aim(i)
	var got: Array = tools.farm.asks(i, item, at)
	if got[0] == "" or got[0] == "dry" and not fresh:
		if fresh and got[1] != "":
			tools._tell(p, h, got[1])
			Sounds.play(tools.game, "ui_no", "click", -10.0, 0.6)
		return
	var way: Vector2 = (Vector2(at) + Vector2(0.5, 0.5)) * 32.0 - p.global_position
	if got[0] == "pick" or got[0] == "sow":
		h.put.start(p, way)
		if got[0] == "pick":
			tools.farm.harvest(i, at)
		elif tools.farm.sow(i, at, item):
			Sounds.play(tools.game, "hoe", "thud", -16.0, 1.6)
		return
	what = got[0]
	id = item
	tile = at
	t = 0.0
	done = false
	if what == "fill":
		way = tools.farm.water_near(i) - p.global_position
	dir = way.normalized() if way.length() > 8.0 else p.face_dir


func tick(tools, i: int, delta: float) -> void:
	if what == "":
		return
	var p = tools.players[i]
	t += delta
	if p.is_down or p.frozen or p.dodge_timer > 0.0 or p.current_step >= 0 or tools.slot_of(i, tools.hands[i].slot) != id:
		stop(p)
		return
	p.tool_dir = dir
	p.tool_move = 0.0
	match what:
		"hoe":
			_hoe(tools, i, p)
		"pour":
			_pour(tools, i, p)
		_:
			_dip(tools, i, p)


func stop(p) -> void:
	what = ""
	p.tool_dir = Vector2.ZERO
	p.tool_move = 1.0


## How much water is in the can, along the foot of its slot on the bar.
static func draw_water(ci: CanvasItem, r: Rect2, share: float, fade: float, lit: float) -> void:
	var at := Vector2(r.position.x + 3.0, r.end.y - 4.0)
	var wide := r.size.x - 6.0
	ci.draw_rect(Rect2(at, Vector2(wide, 2.0)), Color(0.05, 0.05, 0.09, 0.85 * fade))
	ci.draw_rect(Rect2(at, Vector2(ceilf(wide * clampf(share, 0.0, 1.0)), 2.0)), Color(Color("#7fb4d0").lerp(Color("#e6f4fa"), lit), fade))


func _ms() -> Array:
	return Art.json(BOOKS[id]).get("ms", [100, 100, 100, 100, 100, 100, 100, 100])


## Seconds until frame n of these frames begins.
func _until(frames: Array, n: int) -> float:
	var out := 0.0
	for k in mini(n, frames.size()):
		out += float(_ms()[frames[k]]) / 1000.0
	return out


func _frame(frames: Array) -> int:
	for k in frames.size():
		if t < _until(frames, k + 1):
			return frames[k]
	return -1


func _hoe(tools, i: int, p) -> void:
	var all := range(_ms().size())
	var n := _frame(all)
	if n < 0:
		stop(p)
		return
	if not done and n >= int(Art.json(BOOKS[HOE]).get("hit", 5)):
		done = true
		if tools.farm.hoe(i, tile):
			tools._burst(tools.farm.foot(tile) - Vector2(0, 6), 8, EARTH, 0.6)
			Sounds.play(tools.game, "hoe", "thud", -8.0, 1.25)
			p.squash = Vector2(1.05, 0.96)
	p.tool_look = _look(p, n)


## Held out, tipped, then it pours; and it goes on pouring while the button is held and the tile you aim at is thirsty.
func _pour(tools, i: int, p) -> void:
	var pour: Array = Art.json(BOOKS[CAN]).get("pour", [2, 3, 4, 5])
	var first := range(int(pour[0]))
	var frames := first + pour + range(int(pour[-1]) + 1, _ms().size())
	if not done and t >= _until(frames, first.size()):
		done = true
		tools.hands[i].water = maxi(int(tools.hands[i].water) - 1, 0)
		tools.farm.pour(tile)
		Sounds.say(p, "water")
		_splash(tools, tools.farm.foot(tile) - Vector2(0, 10))
	if done and t >= _until(frames, first.size() + pour.size()) and p.input.attack_held:
		var next: Vector2i = tools.farm.aim(i)
		if next != tile and tools.farm.asks(i, CAN, next)[0] == "pour":
			tile = next
			dir = ((Vector2(tile) + Vector2(0.5, 0.5)) * 32.0 - p.global_position).normalized()
			t = _until(frames, first.size())
			done = false
	var n := _frame(frames)
	if n < 0:
		stop(p)
		return
	p.tool_look = _look(p, n)


## Drops as small as those at the can's spout, hopping on the wet earth.
func _splash(tools, at: Vector2) -> void:
	for k in 16:
		var way := Vector2.RIGHT.rotated(TAU * (float(k) + tools.dice.randf()) / 16.0)
		tools.chips.append({"at": at + way * Vector2(1.0, 0.6) * tools.dice.randf_range(1.0, 12.0), "vel": way * tools.dice.randf_range(6.0, 34.0) + Vector2(0, tools.dice.randf_range(-62.0, -26.0)),
			"life": tools.dice.randf_range(0.16, 0.34), "col": WATER[k % WATER.size()], "size": Vector2(1 + k % 2, 1 + k / 2 % 2), "px": Art.NEW_PX})


## The can dipped where there is water, or tipped over thirsty earth with nothing in it.
func _dip(tools, i: int, p) -> void:
	var frames: Array = FILL_FRAMES if what == "fill" else DRY_FRAMES
	if not done and t >= _until(frames, 2):
		done = true
		if what == "fill":
			tools.hands[i].water = int(tools.farm.HOLDS)
			tools.hands[i].gained[CAN] = tools.clock
			Sounds.say(p, "bottle_fill")
		else:
			tools._tell(p, tools.hands[i], "The can is empty")
			Sounds.play(tools.game, "ui_no", "click", -8.0, 0.6)
	var n := _frame(frames)
	if n < 0:
		stop(p)
		return
	p.tool_look = _look(p, n)


func _look(p, col: int) -> Dictionary:
	var book: Dictionary = Art.json(BOOKS[id])
	var tex := sheet(p, id)
	if tex == null or book.is_empty():
		return {}
	return {"tex": tex, "col": col, "rest": false, "cell": Vector2(book["cell"][0], book["cell"][1]), "feet": Vector2(book["feet"][0], book["feet"][1])}
