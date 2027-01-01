extends Node
## RATTLECROWN'S OWN GATE, once the goblins have split (goblin_split.gd): the one at the back of the Gatehouse, which is the goblins'
## market from then on. Darren, 31 December 2026: "To re-do rattlecrown you go up to his main gate and blow the horn. The horn has to
## be sold in the market so you can re run it whenever you want".
##
## It works as the Scrapyard's front gate did before the market came (crown.gd). It is shut; the Rusted Warhorn opens it, and then
## everybody behind it is back in his place, while what was solved in there stays solved. It comes down again behind whoever went
## through, and until he has fallen anybody raises it from either side without the horn. As he falls it goes up by itself; once nobody
## is left in there and nothing of his lies there, it comes down and wants another horn.
##
## Nobody ever comes through it into the market, and nobody behind it is after anybody in there. (`foes.rooms`, `foes.haven`.)

const Sfx := preload("res://scripts/sfx.gd")
const Sounds := preload("res://scripts/sounds.gd")

const NAME := "gatehouse"            # what the Scrapyard's book calls it (yard.gd)
const HEARD := 900.0                 # nobody this near: the bars are simply up, or down

var game
var crown
var foes
var players: Array = []
var run := true                      # is somebody at him: the gate may be raised without the horn. (As the goblins split he has just fallen, and whoever beat him may be in there.)
var fell := -1                       # how often he had been beaten as the horn was blown
var up := true                       # its bars, right now
var _in := -1.0                      # seconds until they go up, after the horn
var _clear := 0.0                    # how long nobody has stood in the gateway


func setup(kept) -> void:
	var d: Dictionary = kept if kept is Dictionary else {}
	run = bool(d.get("run", true))
	fell = int(d.get("fell", -1))


func data() -> Dictionary:
	return {"run": run, "fell": fell}


func begin() -> void:
	up = run and done()
	foes.rooms = foes.yard
	foes.rooms.end.y = at().y + crown.GATE_LINE
	var wall := StaticBody2D.new()   # (the enemies' own layer: crown.gd, `_stand_gate_wall`)
	wall.collision_layer = 2
	wall.collision_mask = 0
	var shape := CollisionShape2D.new()
	var box := RectangleShape2D.new()
	box.size = Vector2(130.0, 24.0) * crown.PX
	shape.shape = box
	shape.position = at() - Vector2(0, 14.0 * crown.PX)
	wall.add_child(shape)
	add_child(wall)
	crown.yard.set_gate("pen", true, true)
	_show()
	game.interactables.append({"at": at() + Vector2(0, 22), "radius": crown.REACH, "lift": 112.0, "text": "Rattlecrown's gate",
		"words": func(_i): return words(), "can": func(_i): return not up and _in < 0.0, "use": func(_i): use()})


func words() -> String:
	if run:
		return "Raise Rattlecrown's gate"
	return "Blow the Rusted Warhorn" if crown.horn else "Rattlecrown's gate: only the Rusted Warhorn opens it"


## Where it stands (world units).
func at() -> Vector2:
	return crown.yard.gate_feet(NAME)


## Has he fallen since the horn was blown?
func done() -> bool:
	return crown.beaten > fell


func _show() -> void:
	crown.yard.set_gate(NAME, up, not players.any(func(p): return is_instance_valid(p) and p.global_position.distance_to(at()) < HEARD))


func use() -> void:
	if up or _in >= 0.0:
		return
	if run:
		_raise(true)
	elif crown.horn:
		run = true
		fell = crown.beaten
		_in = crown.HORN_WAIT
		crown._blare()
		for i in foes.plan.size():
			if foes.plan[i].has("room") and not foes.packs.has(i):
				foes.fallen.erase(i)
				foes.quiet.erase(i)
		crown.keep()
	else:
		Sounds.play(game, "ui_no", "click", -8.0, 0.6)      # (the prompt says what it wants)


func _raise(to: bool) -> void:
	up = to
	_clear = 0.0
	_show()


## The game's ticks.
func tick(delta: float) -> void:
	if _in >= 0.0:
		_in -= delta
		if _in < 0.0:
			_raise(true)
		return
	if run and done():
		if not up and not crown.fighting():
			_raise(true)
		elif _empty():
			run = false
			_raise(false)
			crown.keep()
		return
	if not up:
		return
	var foot := at()
	var late := false
	for p in players:
		if is_instance_valid(p) and p.global_position.distance_to(foot) < crown.GATE_NEAR:
			_clear = 0.0
			return
		late = late or is_instance_valid(p) and not p.is_down and p.global_position.y > foot.y and p.global_position.distance_to(foot) < crown.GATE_LATE
	_clear += delta
	if _clear >= float(crown.GATE_WAITS if late else crown.GATE_STAYS):
		_raise(false)


## Is there nothing of his left in there, and nobody?
func _empty() -> bool:
	return crown.stage in ["wait", "won"] and crown.hoard == "" and crown.thread_in <= 0.0 and crown.loot.thread_about() != "ground" \
		and not players.any(func(p): return is_instance_valid(p) and foes.rooms.grow(crown.GATE_NEAR).has_point(p.global_position))


func net_state() -> Array:
	return [run, fell, up, _in, _clear]
