extends "res://scripts/highlands/scenes/rivals.gd"
## THE TWO GANGS MEET, about once a day (goblin_split.gd). Darren, 31 December 2026: "they periodically fight in the middle which
## you will see when exploring". A few of each walk in from their own half of the map, onto open ground along the line between them,
## and go for each other. A horn from either side is heard first. Come near and a gang that hates you goes for you as well; one that
## is wary of you only if you come too close; one you are friends with fights beside you, and no blow of yours hurts it. A band
## that is beaten with your help counts, as in their camps. Never near the market or a way into the forest (QUIET).
##
## They set out where nobody sees them, each from ground the others can be reached from on foot. The side that wins goes home to
## its own half; with nobody about, they are gone. What the fallen had lies there for anybody, if somebody came to see it.
## Claude's: how many they are, how far off they start (SIDE), the horns, SPOILS.

const Deal := preload("res://scripts/highlands/goblin_deal.gd")
const SIDE := [11, 9, 13, 8]         # tiles to each side of the spot that each sets out from, the first that will do
const WAY := 26                      # steps from one side to the other, at most
const HOME := 26                     # tiles to its own side that the winners walk
const BAND := ["scrap_brute", "goblin", "goblin"]
const SPOILS := ["tin_ore", "hide_small", "meat", "wood"]
const QUIET := 25.0                  # tiles from the market and the forest
const CLEAR := 3                     # tiles round the spot with no heather and no scrub: they are seen fighting (the Overseer, 31 December 2026)
const HORN := 60.0 * 32.0            # how far off the horn is heard (world units)

var horn := 1.4                      # seconds until the other side's horn answers


static func fits(g, t: Vector2i) -> bool:
	return absf(Deal.aside(g.map, Vector2(t) + Vector2(0.5, 0.5))) <= Deal.STRIP and g.game.split.quiet().all(func(at): return at.distance_to(Vector2(t)) > QUIET) \
		and g.open_round(t, 2) and _in_sight(g.map, t) and not _sides(g, t).is_empty()


## Is the ground there a path or short grass, not bushes that six goblins vanish in?
static func _in_sight(land, t: Vector2i) -> bool:
	for y in range(-CLEAR, CLEAR + 1):
		for x in range(-CLEAR, CLEAR + 1):
			if land.kind(t.x + x, t.y + y) in [LandMap.HEATH, LandMap.SCRUB]:
				return false
	return true


## Where the two set out from: [on the line's left hand, on its right] of tile t (tiles), out of everybody's sight, on foot to each other. []: nowhere.
static func _sides(g, t: Vector2i) -> Array:
	var nav = g.game.foes.nav
	var way := Deal.across(g.map)
	for far: int in SIDE:
		var two := [nav.nearest_free(t - Vector2i((way * far).round()), 2), nav.nearest_free(t + Vector2i((way * far).round()), 2)]
		if two.any(func(o): return not nav.is_free(o) or g.players.any(func(p): return p.global_position.distance_to(Nav.middle_of(o)) < g.UNSEEN)):
			continue
		var steps: int = nav.steps(Nav.middle_of(two[0]), Nav.middle_of(two[1]))
		if steps >= 0 and steps <= WAY:
			return two
	return []


func start() -> void:
	var two := _sides(game.scenes, Vector2i((at / TILE).floor()))
	if two.is_empty():
		var way := Vector2i((Deal.across(map) * 4.0).round())
		two = [Vector2i((at / TILE).floor()) - way, Vector2i((at / TILE).floor()) + way]
	var step: int = game.split.step()
	var each: Array = BAND + Deal.more(step).map(func(m): return m[0])
	goblins = _band(each, Nav.middle_of(two[0]), "goblins")
	hounds = _band(each, Nav.middle_of(two[1]), "goblins")
	goblins.grow(step)
	hounds.grow(step)
	goblins.turn("brute", game.split.mood("brute"))        # (red to the left of the line, blue to the right: goblin_deal.gd)
	hounds.turn("shaman", game.split.mood("shaman"))
	_set_on_each_other()
	_blow(two[0], 0.62)


func tick(delta: float) -> void:
	var was := horn
	horn -= delta
	if was > 0.0 and horn <= 0.0:
		_blow(Vector2i((hounds.home / TILE).floor()), 0.5)
	var fought := goblins.feud
	super.tick(delta)
	if fought and not goblins.feud:
		_go_home(goblins, -1)
		_go_home(hounds, 1)


func _blow(t: Vector2i, pitch: float) -> void:
	var near := Sounds.nearness(Nav.middle_of(t), HORN)
	if near > 0.0:
		Sfx.play(self, "warn", lerpf(-26.0, -9.0, near), pitch)


## The winners' home is on their own side from now on, as far as there is a way.
func _go_home(side: Pack, way: int) -> void:
	for far in [HOME, HOME - 8, HOME - 16]:
		var t: Vector2i = foes.nav.nearest_free(Vector2i((at / TILE).floor()) + Vector2i((Deal.across(map) * way * far).round()), 5)
		if side.mood == "friendly":
			side.alert = false               # (it was after the others alone)
		if foes.nav.is_free(t) and foes.nav.steps(at, Nav.middle_of(t)) >= 0:
			side.home = Nav.middle_of(t)
			for e in side.living():
				e.home = side.home + Vector2(Sim.between(-40.0, 40.0), Sim.between(-30.0, 30.0))
			return


## One fell to the other side, not to a player: something of his lies there.
func _fell(e) -> void:
	super._fell(e)
	game.split.gone(e.pack)
	if met and e.threat.hurt_by.is_empty() and e.last_hit_by == null:
		game.loot.drops.drop(SPOILS[mini(int(Sim.chance() * SPOILS.size()), SPOILS.size() - 1)], 1, e.global_position, false, e.global_position)
