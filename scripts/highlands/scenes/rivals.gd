extends "res://scripts/highlands/scenes/scene.gd"
## RIVALS: a goblin band and a pack of hounds are at each other's throats. Come near and they go for you as well,
## whoever is nearest; hold back and one side wins, and is the worse for it. Each strikes the other as it would strike a
## player, but at SHARE of it, so that there is still a fight when you get there.

static var SHARE := 0.4

var goblins: Pack
var hounds: Pack


## What a foe of one side sees of a foe of the other: where a player would be, its rival is.
class Rival extends RefCounted:
	var foe
	var index := -1
	var hounds_due := 0.0
	var share := 1.0                 # how much of a blow it takes
	var is_down: bool:
		get: return not is_instance_valid(foe) or foe.dead
	var global_position: Vector2:
		get: return foe.global_position if is_instance_valid(foe) else Vector2.INF
	var velocity: Vector2:
		get: return foe.velocity if is_instance_valid(foe) else Vector2.ZERO
	var game_time: float:
		get: return float(Sim.tick) / 60.0

	func can_be_hit(_by) -> bool:
		return not is_down

	func take_damage(amount: float, from: Vector2, _by = null) -> void:
		if not is_down:
			Threat.dealer = null
			foe.take_hit(amount * share, (foe.global_position - from).normalized(), 50.0, false, Color("#c9c2a6"))

	const Threat := preload("res://scripts/foes/threat.gd")


static func fits(g, t: Vector2i) -> bool:
	return g.open_round(t, 3) and not g.at_peace()      # (goblins who trade fight nobody's hounds: goblin_split.gd)


func start() -> void:
	goblins = _band(["goblin", "goblin", "goblin"], at + Vector2(-60, 0), "goblins")
	hounds = _band(["hound", "hound", "hound"], at + Vector2(60, 10), "hounds")
	_set_on_each_other()


func _set_on_each_other() -> void:
	# (One Rival for each foe, the same for all who are after it: goblins and hounds take turns at whoever they share.)
	var them := [_stand_ins(goblins), _stand_ins(hounds)]
	for k in 2:
		var side: Pack = [goblins, hounds][k]
		side.feud = true
		side.alert = true
		for e in side.members:
			e.rivals = them[1 - k]


static func _stand_ins(side: Pack) -> Array:
	return side.members.map(func(o):
		var r := Rival.new()
		r.foe = o
		r.share = SHARE
		return r)


func tick(delta: float) -> void:
	super.tick(delta)
	var up := [goblins.living(), hounds.living()]
	if goblins.feud and (up[0].is_empty() or up[1].is_empty()):
		_settle(goblins)
		_settle(hounds)
	over = up[0].is_empty() and up[1].is_empty()


## One side has won: it is a group like any other now, but for the wounds it keeps.
static func _settle(side: Pack) -> void:
	side.feud = false
	for e in side.members:
		if is_instance_valid(e):
			e.rivals = []
			e.worn = true
			e.home = e.global_position


func net_state() -> Array:
	return super.net_state() + [goblins.feud] + (goblins.living() + hounds.living()).map(func(e): return [snappedf(e.hp, 0.01), e.global_position.snappedf(0.01), e.worn])
