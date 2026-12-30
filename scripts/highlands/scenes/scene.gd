extends "res://scripts/highlands/place.gd"
## What the little scenes on the long ways share (scenes.gd runs them): where it happens, whether somebody has come to it
## yet, and tidying up after itself. Each scene is one script beside this one.

const Pack := preload("res://scripts/foes/pack.gd")
const Make := preload("res://scripts/foes/make.gd")
const Nav := preload("res://scripts/highlands/nav.gd")
const Sim := preload("res://scripts/sim.gd")
const Sounds := preload("res://scripts/sounds.gd")
const Sfx := preload("res://scripts/sfx.gd")

const KEY := -200000                 # their groups' places among the land's (night.gd's count down from -1, its bats have -100000)
const MET := 460.0                   # somebody this near has come to it (world units)

var at := Vector2.ZERO               # where it happens (world units)
var met := false
var over := false
var clock := 0.0
var foes
var _things: Array = []
var _its: Array = []
var _strikes: Array = []
var _keys: Array = []


## Can it happen at tile `t`? `g`: scenes.gd.
static func fits(_g, _t: Vector2i) -> bool:
	return true


## The nearest place to tile `t` where it could be; `t` itself where any open ground does.
static func by(_g, t: Vector2i) -> Vector2i:
	return t


func start() -> void:
	pass


func tick(delta: float) -> void:
	clock += delta
	met = met or _nearest(at) < MET


## How near anybody is to any of it: where it happens, what it has put there and whoever of it is up, wherever they have got to.
func nearest() -> float:
	var near := _nearest(at)
	for n in _things:
		if is_instance_valid(n) and n is Node2D:
			near = minf(near, _nearest(n.global_position))
	for k in _keys:
		if foes.packs.has(k):
			for e in foes.packs[k].members:
				if is_instance_valid(e):
					near = minf(near, _nearest(e.global_position))
	return near


## Something of the scene's own, taken away with it.
func _own(n: Node) -> Node:
	_things.append(n)
	return n


func _ask(where: Vector2, radius: float, lift: float, text: String, can: Callable, use: Callable) -> void:
	_its.append(_use(where, radius, lift, text, can, use))


## A group of foes of the scene's own: `kinds` round `where`, all of them up already.
func _band(kinds: Array, where: Vector2, what: String) -> Pack:
	var pack := Pack.new()
	pack.id = KEY - _keys.size()
	pack.plan = {"what": what, "members": [], "home": where / TILE, "r": 3.0, "scene": true}
	pack.nav = foes.nav
	pack.home = where
	pack.reach = 200.0
	foes.packs[pack.id] = pack
	_keys.append(pack.id)
	for kind in kinds:
		var e = Make.make(kind) if kind is String else kind.new()
		_join(pack, e, foes._apart(where + Vector2(Sim.between(-40.0, 40.0), Sim.between(-30.0, 30.0)), pack))
	return pack


func _join(pack: Pack, e, where: Vector2) -> void:
	e.pack = pack
	e.nav = foes.nav
	var spot := Nav.middle_of(foes.nav.nearest_free(Nav.tile_of(where), 4)) if not foes.nav.is_free(Nav.tile_of(where)) else where
	e.home = spot
	e.position = spot
	world.add_child(e)
	pack.members.append(e)
	e.died.connect(_fell)


## One of them fell: by the players' hand it leaves what its kind leaves.
func _fell(e) -> void:
	if e.threat.hurt_by.is_empty() and e.last_hit_by == null:
		return
	game.loot.foe_died(e)
	foes.credit(e)


## Everything it put on the land goes with it.
func _exit_tree() -> void:
	for n in _things:
		if is_instance_valid(n):
			n.queue_free()
	for it in _its:
		game.interactables.erase(it)
	for s in _strikes:
		game.tools.extras.erase(s)
	for k in _keys:
		if foes.packs.has(k):
			for e in foes.packs[k].members:
				if is_instance_valid(e):
					e.queue_free()
			foes.packs.erase(k)


func net_state() -> Array:
	return [snappedf(clock, 0.01), met, over]
