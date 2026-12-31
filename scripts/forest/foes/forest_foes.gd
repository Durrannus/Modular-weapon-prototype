extends "res://scripts/highlands/foes.gd"
## The enemies out in Hollowoak Forest (30 December 2026): the Highlands' keeping of them (scripts/highlands/foes.gd: a group is
## on the land while somebody is near its home, the dead come back after a day and a night) with the forest's own plan
## (forest_plan.gd), its own way round (forest_nav.gd), and what they do to people besides hurting them (ills.gd).
## NOTHING OF IT IS SAVED: the forest is still the lab's.

const Ills := preload("res://scripts/forest/foes/ills.gd")
const ForestNav := preload("res://scripts/forest/foes/forest_nav.gd")
const ForestPlan := preload("res://scripts/forest/foes/forest_plan.gd")

const Art := preload("res://scripts/art.gd")
const Wares := preload("res://scripts/highlands/pips_wares.gd")
const Sfx := preload("res://scripts/sfx.gd")
const BOOK := "forest/foes.json"
const SOUNDS := ["slam", "rumble", "swing", "warn", "dodge", "thud", "squish", "hit"]      # what they are heard by

static var ON := 1                   # the lab's: 0 leaves the forest empty, as it was


## The plan alone, before anything of the land is drawn: the pegs where somebody lives are not stood (`lives`).
func plan_for(map_) -> void:
	map = map_
	plan = ForestPlan.make(map) if ON > 0 else []
	for g in plan:
		g["spot"]["lives"] = true
		g["spot"]["band"] = g["band"]      # (the map says who: forest_charts.gd)


func setup() -> void:
	rare.land = int(map.seed_value)
	nav = ForestNav.new()
	nav.setup(map)
	nav.labels()
	for p in players:
		p.knocked_out.connect(func(who): Ills.of(who).fell())


## Their pictures and sounds got ready while the forest opens: read when the first of a kind came on the screen, they held the
## game up for a tenth of a second.
func _ready() -> void:
	for who in Art.json(BOOK).get("actors", {}).values():
		Art.texture(str(who["sheet"]))
	for sound in SOUNDS:
		Sfx.stream(sound)


func tick(delta: float) -> void:
	super(delta)
	for i in players.size():
		var p = players[i]
		Ills.of(p).mossy = _mossy(i)
		Ills.of(p).tick(p, map, delta)
		p.burden *= Ills.of(p).pace()


## Are Mossweave Boots on their feet? (The lab's forest has no page to put them on: there a pair in the inventory does.)
func _mossy(i: int) -> bool:
	if game == null or not "tools" in game or game.tools == null:
		return false
	if "gear" in game and game.gear != null:
		return game.gear.boots_of(i) == Wares.MOSSWEAVE
	return game.tools.bag_of(i).count(Wares.MOSSWEAVE) > 0


func _process(delta: float) -> void:
	for p in players:
		if is_instance_valid(p):
			Ills.of(p).show(p, delta)


func net_state() -> Array:
	var out: Array = []
	for i in packs:
		out.append([i, packs[i].alert, packs[i].members.size()])
	for p in players:
		out.append(Ills.of(p).net_state())
	for e in all():
		out.append(e.net_bits())
	return out + [fallen]
