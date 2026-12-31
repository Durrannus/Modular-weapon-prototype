extends RefCounted
## WHAT HOLLOWOAK FOREST'S ENEMIES DO TO SOMEBODY BESIDES HURTING THEM (30 December 2026; the Bible, forest tab, "How each
## forest enemy attacks"). One of these belongs to each player (`of`), and forest_foes.gd ticks it.
##   poison     2 a second for 4 seconds; another hit starts it again, never adds to it
##   slowed     each root grabber on their feet takes a quarter of their pace
##   held       three grabbers at once: a second on the spot, or until fewer than three are left on them. NEVER HELD TWICE RUNNING: once free, nothing holds them again
##              for 4 seconds
##   (the herbalist's cure stops poison at once, and for a minute nothing poisons them: `cure`)
##   shoved     thrown at the bog or the thorns: bog mires them, thorns hurt ("Bog slows you, thorns hurt")
##
## Claude's: how long the bog holds on and how much, what thorns take, that poison goes through a dodge and can finish you,
## that a dodge tears you out of the grabbers, and that no more than three of them slow you.

const Art := preload("res://scripts/art.gd")
const Sfx := preload("res://scripts/sfx.gd")
const Bits := preload("res://scripts/forest/foes/bits.gd")
const ForestMap := preload("res://scripts/forest/forest_map.gd")
const SteelHelms := preload("res://scripts/highlands/steel_helms.gd")

const TILE := 32.0
static var POISON := 2.0             # health a second ...
static var POISON_FOR := 4.0         # ... for this long
static var CURE_FOR := 60.0          # the cure keeps poison off for this long
static var GRAB_SLOW := 0.25         # each grabber on you takes this share of your pace ...
static var GRAB_MOST := 3            # ... this many of them count
static var HOLD_AT := 3              # so many at once hold you still ...
static var HOLD_FOR := 1.0           # ... for this long
static var HOLD_AGAIN := 4.0         # and nothing holds you again until you have been free this long
static var MIRE := 0.5               # shoved into the bog: this much slower ...
static var MIRE_FOR := 2.0           # ... for this long
static var THORNS := 6.0             # shoved into the thorns: this much health
static var MOSS := 0.5               # in Mossweave Boots, this share of what bog and thorns do (the Bible: "soften ... but don't switch them off")
const DRIP := 0.5                    # poison takes its health this often
const FLIGHT := 0.55                 # a shove is watched for this long
const TOUCH := 3.0                   # their body this near it (world units), the bog or the thorns have them
const BOGGED := 99
const SICK := Color("a9c766")
const SICK_DARK := Color("6c8c3e")
const SICK_EDGE := Color("26331f")
const MUD := Color("2e3a2c")
const MUD_WET := Color("6d7a4c")

var poison := 0.0                    # seconds of it left
var proof := 0.0                     # seconds nothing poisons them yet: the cure
var held := 0.0
var free := 0.0                      # seconds nothing may hold them yet
var mired := 0.0
var clinging: Array = []             # the grabbers on them
var mossy := false                   # Mossweave Boots are on their feet (forest_foes.gd says so)
var elves_due := 0.0                 # no elf raises its knives at them before this (their own game_time)
var _drip := 0.0
var _flight := 0.0
var _way := Vector2.ZERO
var _look: Node2D
var _clock := 0.0


static func of(p):
	if not p.has_meta("ills"):
		p.set_meta("ills", (load("res://scripts/forest/foes/ills.gd") as GDScript).new())
	return p.get_meta("ills")


func poisoned(p) -> void:
	var share := float(p.poison_lasts)      # (bog myrtle in a potion: brews.gd)
	if proof > 0.0 or share <= 0.0:
		return
	if poison <= 0.0:
		_drip = DRIP
	poison = float(POISON_FOR) * share


## They drink the herbalist's cure: "" and it is drunk, else why not (it still works, and no poison is in them).
func cure() -> String:
	if poison <= 0.0 and proof > float(CURE_FOR) * 0.5:
		return "Still working"
	poison = 0.0
	proof = float(CURE_FOR)
	return ""


## A blow has thrown them this way: whatever ground they are thrown into has its say.
func thrown(way: Vector2) -> void:
	_way = way
	_flight = FLIGHT


## Can they be held still now? (Not twice running.)
func hold(time: float) -> bool:
	if held > 0.0 or free > 0.0:
		return false
	held = time
	return true


## The share of their pace they have.
func pace() -> float:
	if held > 0.0:
		return 0.0
	var much := 1.0 - minf(float(GRAB_SLOW) * mini(clinging.size(), int(GRAB_MOST)), 0.9)
	return much * (1.0 - float(MIRE) * _bears() if mired > 0.0 else 1.0)


func _bears() -> float:
	return float(MOSS) if mossy else 1.0


func clear() -> void:
	poison = 0.0
	proof = 0.0
	held = 0.0
	free = 0.0
	mired = 0.0
	_flight = 0.0


## They have fallen (and may wake somewhere else in the same moment): nothing ails them, and what clung to them stays there.
func fell() -> void:
	clear()
	for g in clinging.duplicate():
		if is_instance_valid(g):
			g._let_go(Vector2.ZERO)
	clinging.clear()


func tick(p, map, delta: float) -> void:
	clinging = clinging.filter(func(g): return is_instance_valid(g) and not g.dead)
	if p.is_down or p.knocked_out_timer > 0.0:
		clear()
	var off := delta * SteelHelms.off(p)      # (a steel guard helm: what ails them is over twice as fast)
	if held > 0.0:
		held -= off
		if held <= 0.0 or clinging.size() < int(HOLD_AT):      # (swept off or torn out of, they hold nobody any longer)
			held = 0.0
			free = float(HOLD_AGAIN)
	else:
		free = maxf(free - delta, 0.0)
		if clinging.size() >= int(HOLD_AT) and hold(float(HOLD_FOR)):
			Sfx.play(p, "thud", -10.0, 0.7)
	mired = maxf(mired - off, 0.0)
	proof = maxf(proof - delta, 0.0)
	if poison > 0.0:
		poison = maxf(poison - off, 0.0)
		_drip -= delta
		if _drip <= 0.0001:
			_drip += DRIP
			var red: float = p.hurt_flash
			p.take_share(float(POISON) * DRIP)
			p.hurt_flash = red               # (it is seen by its drops, not by a flash twice a second)
	_fly(p, map, delta)


func _fly(p, map, delta: float) -> void:
	if _flight <= 0.0:
		return
	_flight -= delta
	if map == null or p.hurt_vel.length() < 40.0:
		return
	match _into(p, map):
		ForestMap.BRAMBLES:
			_flight = 0.0
			p.hurt_vel = Vector2.ZERO
			p.shake = maxf(p.shake, 5.0)
			p.take_share(float(THORNS) * _bears())
			Sfx.play(p, "hit", -8.0, 0.7)
			Bits.burst(p, p.global_position + _way * 16.0, 14, Bits.THORN)
		BOGGED:
			_flight = 0.0
			p.hurt_vel = Vector2.ZERO
			mired = float(MIRE_FOR)
			Sfx.play(p, "squish", -6.0, 0.6)
			Bits.burst(p, p.global_position + p.FEET + _way * 8.0, 16, Bits.BOG, 14.0, 110.0)


## What their body has come up against the way they fly: thorns, the bog, or nothing of the two (0).
func _into(p, map) -> int:
	var at: Vector2 = p.global_position
	var r: float = p.body_circle.radius
	var mid := Vector2i((at / TILE).floor())
	for y in range(mid.y - 1, mid.y + 2):
		for x in range(mid.x - 1, mid.x + 2):
			var gap := at.clamp(Vector2(x, y) * TILE, Vector2(x + 1, y + 1) * TILE) - at
			if not map.inside(x, y) or gap.length() > r + TOUCH or gap.dot(_way) < gap.length() * 0.3:
				continue
			var i := y * ForestMap.SIZE + x
			if map.thick[i] == ForestMap.BRAMBLES:
				return ForestMap.BRAMBLES
			if map.kinds[i] == ForestMap.WATER:
				return BOGGED
	return 0


# --- What of it is seen --------------------------------------------------------------------------------------------------

## Drawn over the player while anything ails them: poison comes off them in slow dull green drops, mud clings to their feet.
func show(p, delta: float) -> void:
	_clock += delta
	if poison <= 0.0 and mired <= 0.0:
		if _look != null:
			_look.visible = false
		return
	if _look == null or not is_instance_valid(_look):
		_look = Node2D.new()
		_look.z_index = 1
		p.add_child(_look)
		_look.draw.connect(_draw)
	_look.visible = not p.is_down
	_look.queue_redraw()


func _draw() -> void:
	var u := Art.NEW_PX
	if mired > 0.0:
		var a := minf(mired * 2.0, 1.0)
		for k in 11:                     # mud up to the knees, uneven, lighter along its wet top, sliding off as it goes
			var h := 5 + (k * 7) % 4 - roundi((1.0 - a) * 4.0)
			_look.draw_rect(Rect2((k * 2 - 11) * u, (13 - h) * u, 2 * u, h * u), Color(MUD, a))
			_look.draw_rect(Rect2((k * 2 - 11) * u, (13 - h) * u, 2 * u, u), Color(MUD_WET, a))
	if poison > 0.0:
		var a := minf(poison * 1.5, 1.0)
		for k in 8:
			var life := fposmod(_clock * 0.6 + k * 0.37, 1.0)
			var at := Vector2(sin(k * 2.4) * 13.0 + sin(_clock * 2.0 + k) * 1.5, 8.0 - 26.0 * life - (k % 3) * 9.0).round()
			_bubble(at, 3 if life < 0.6 else 2, SICK if k % 3 else SICK_DARK, a * minf(1.0, 3.0 * (1.0 - life)))


## A round bubble `r` art pixels across its middle, dark at its edge, with a light on it.
func _bubble(at: Vector2, r: int, col: Color, seen: float) -> void:
	var u := Art.NEW_PX
	var edge := Color(SICK_EDGE, seen * 0.8)
	_look.draw_rect(Rect2((at - Vector2(1, 0)) * u, Vector2(r + 2, r) * u), edge)
	_look.draw_rect(Rect2((at - Vector2(0, 1)) * u, Vector2(r, r + 2) * u), edge)
	_look.draw_rect(Rect2(at * u, Vector2(r, r) * u), Color(col, seen))
	_look.draw_rect(Rect2(at * u, Vector2(1, 1) * u), Color(col.lightened(0.45), seen))


func net_state() -> Array:
	return [poison, proof, held, free, mired, mossy, clinging.size(), elves_due, _flight]
