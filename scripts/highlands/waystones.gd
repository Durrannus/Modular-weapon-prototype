extends Node2D
## THE KEEPERS' WAYSTONES (getting around, the version after 143): the broken stones that stand about the
## Highlands, mended with what you carry, and the journeys between them. Where each stands and what it takes is waystone_plan.gd's; the list you choose from is
## scripts/ui/waystone_screen.gd.
##
## The first stone (version 46) is the Watchpost's, and stays folk.gd's, with the quest "Light the Watch": this looks
## after the others, and counts that one in wherever stones are listed. Which are lit is `folk.stones` for all of them
## (saved with the world there), and a journey is folk.gd's (`go`): the whole squad, never while an enemy is after them.
##
## A mended stone:
##   - links to every other and to the forge. With one place to go you go there at once; with more, you choose.
##   - clears the map's fog round it (CLEARS tiles).
##   - keeps its ground: what lived in the open place round it does not come back. (Not at the Old Quarry, whose brute is
##     needed again for every new horn, nor at the Watchpost, whose caravan comes and goes: Claude's.)
## Claude's choices: those, the size of the clearing, the marks on the maps, every word on the screen.

const Art := preload("res://scripts/art.gd")
const Bag := preload("res://scripts/highlands/bag.gd")
const Plan := preload("res://scripts/highlands/waystone_plan.gd")
const Screen := preload("res://scripts/ui/waystone_screen.gd")
const LandMap := preload("res://scripts/highlands/land_map.gd")
const LandLight := preload("res://scripts/highlands/land_light.gd")
const Music := preload("res://scripts/music.gd")
const Sfx := preload("res://scripts/sfx.gd")
const Sounds := preload("res://scripts/sounds.gd")
const Net := preload("res://scripts/net/net.gd")

const FORGE := "forge"
const MEND_TIME := 0.9             # seconds from the last bar going in to the light
const SEEN := 260.0                # within this many world units a broken stone is noticed
const LIGHT := 46.0                # art pixels a mended stone lights round it in the dark
const LIGHT_FULL := 0.8            # ... how strongly, and
const LIGHT_IN := 0.8              # ... the seconds it takes to come up
static var CLEARS := 42.0          # tiles round a mended stone that come out of the map's fog


## One of the stones, as it stands.
class Stone:
	var id := ""
	var name := ""
	var tile := Vector2i.ZERO
	var pocket := -1
	var feet := Vector2.ZERO       # world units
	var actor                      # folk.gd's Actor
	var glows := false
	var mending := -1.0            # seconds left until it lights (< 0: not being mended)


var game
var folk                           # folk.gd: what is lit, the journeys, the pictures
var map: LandMap
var players: Array = []
var stones: Array = []             # a Stone each, the Watchpost's not among them
var screen
var _shine := {}                   # stone id -> how far its light has come up, 0 to 1
var _shining := ""                 # what the land was last told of them
var _looked := false


func setup(plan: Array) -> void:
	screen = Screen.new()
	screen.stones = self
	add_child(screen)
	screen.chosen.connect(_chosen)
	for p: Dictionary in plan:
		var s := Stone.new()
		s.id = str(p["id"])
		s.name = str(p["name"])
		s.tile = p["tile"]
		s.pocket = int(p["pocket"])
		s.feet = (p["foot"] as Vector2) * Art.PIXEL
		var got: Array = folk.stand_stone(s.feet, s.tile)
		s.actor = got[0]
		s.glows = got[1]
		stones.append(s)
		game.interactables.append({"at": s.feet - Vector2(0, 6), "radius": folk.REACH + 6.0, "lift": 100.0, "text": "The waystone",
			"words": func(_i): return words(s), "can": func(i): return s.mending < 0.0 and not folk.travelling(i) and (Net.online() or not screen.is_open), "use": func(i): use(s, i)})
	show_all()


## Each as it is: broken, or lit.
func show_all() -> void:
	for s: Stone in stones:
		if s.mending < 0.0:
			s.actor.play("waystone_lit" if folk.lit(s.id) else "waystone_broken")
			folk.glow(s.actor, s.glows)
		if folk.lit(s.id):
			_keep(s)


func by_id(id: String) -> Stone:
	for s: Stone in stones:
		if s.id == id:
			return s
	return null


## Where a journey to a stone ends: in front of it, or as near there as is clear (landing.gd).
func spot(s: Stone) -> Vector2:
	return s.feet + Vector2(0, 30)


func need(s: Stone) -> Dictionary:
	return Plan.cost(s.id, s.tile)


func words(s: Stone) -> String:
	if folk.lit(s.id):
		return leave_words(s.id)
	return "Mend the waystone: %s" % Plan.words(need(s), Bag, ", ")


## What using a lit stone does, in words: with one place to go to, it says so.
func leave_words(id: String) -> String:
	return "Travel to the forge" if places(id).size() <= 1 else "Travel by waystone"


## Everywhere the stones lead, but the one you stand at: [{id, name, at (world units)}], the forge first, then the stones
## as they lie outward from it.
func places(from := "") -> Array:
	var out: Array = []
	if from != FORGE:
		out.append({"id": FORGE, "name": "The forge", "at": folk.forge_spot()})
	var lit: Array = []
	if folk.has_stone() and folk.lit("watchpost") and from != "watchpost":
		lit.append({"id": "watchpost", "name": Plan.NAMES["watchpost"], "at": folk.stone_spot()})
	for s: Stone in stones:
		if folk.lit(s.id) and s.id != from:
			lit.append({"id": s.id, "name": s.name, "at": spot(s)})
	var home: Vector2 = folk.forge_spot()
	lit.sort_custom(func(a, b): return (a["at"] as Vector2).distance_to(home) < (b["at"] as Vector2).distance_to(home))
	for p in lit:
		p["name"] = str(p["name"]).left(1).to_upper() + str(p["name"]).substr(1)
	return out + lit


func any_lit() -> bool:
	return not places(FORGE).is_empty()


func use(s: Stone, i: int) -> void:
	if folk.lit(s.id):
		leave(s.id, i)
	else:
		mend(s, i)


## Player i sets off from a lit stone or from the forge: at once if there is one place to go, else they choose.
func leave(from: String, i: int) -> bool:
	var to := places(from)
	if to.is_empty() or screen.is_open and not Net.online():
		return false
	if to.size() == 1:
		return folk.go(to[0]["at"], i)
	var why: String = folk.cannot_travel(i)
	if why != "":
		folk._tell(i, why)
		Sounds.play(game, "ui_no", "click", -8.0, 0.6)
		return false
	if Net.away(i):
		return true                  # (online: the list opens on their own computer)
	screen.open(i, to, from)
	if game.ui != null and game.ui.root != null:
		game.ui.root.queue_redraw()      # (the world stands still now: its words by the stone are taken off, not left over the list)
	return true


func _chosen(i: int, place: Dictionary) -> void:
	if game != null:
		game._swallow_presses()
	if not place.is_empty():
		Net.act(self, "travel", i, [screen.from, str(place["id"])])


const NET_NAME := "waystones"         # what the list may ask online (scripts/net/net.gd `act`)
const NET_ACTS := ["travel"]


## Player i goes from one of the lit stones (or the forge) to the place `id`, if it is still to be had.
func travel(i: int, from: String, id: String) -> bool:
	for p in places(from):
		if str(p["id"]) == id:
			return folk.go(p["at"], i)
	return false


## Player i mends it with what the squad carries, their own things first. False if there is not enough.
func mend(s: Stone, i: int) -> bool:
	if folk.lit(s.id) or s.mending >= 0.0:
		return false
	var takes := need(s)
	if not Plan.pay(folk.tools, players, i, takes):
		folk.loot.say("Not enough yet. %s" % Plan.have_words(folk.tools, players, takes, Bag))
		Sounds.play(game, "ui_no", "click", -8.0, 0.6)
		return false
	folk.stones[s.id] = true
	s.mending = MEND_TIME
	s.actor.play("waystone_repair", false, true)
	lit_up(s.feet)
	folk.loot.say(("The waystone by %s is mended." if s.id != "quarry" else "The waystone at %s is mended.") % s.name)
	_keep(s)
	game.save_now()
	return true


## What mending any stone sounds like, and the map's fog clearing round it (the Watchpost's too: folk.gd).
func lit_up(feet: Vector2) -> void:
	Sfx.play(game, "anvil", -8.0, 1.2)
	Music.sting(game, "sting_waystone")
	Sfx.play(game, "pickup", -10.0, 0.8)
	if "charts" in game and game.charts != null:
		game.charts.clear_round(feet, CLEARS)


## What lived in the open place round it does not come back.
func _keep(s: Stone) -> void:
	if s.id == "quarry" or folk.foes == null:
		return
	for g in folk.foes.plan.size():
		if int((folk.foes.plan[g] as Dictionary).get("pocket", -1)) == s.pocket:
			folk.foes.quiet[g] = true


## The marks for the two maps: [[tile, is it lit?]]. A stone is marked once its ground has been seen; the Old Quarry's
## on the whole map from when Pip has told you of it.
func marks(whole: bool) -> Array:
	var out: Array = []
	if folk.has_stone() and folk.found.has("watch"):
		out.append([Vector2(folk.plan["stone"]["tile"]) + Vector2(0.5, 0.5), folk.lit("watchpost")])
	for s: Stone in stones:
		if folk.lit(s.id) or folk.found.has("stone_" + s.id) or whole and s.id == "quarry" and folk.found.has("stone_tip"):
			out.append([Vector2(s.tile) + Vector2(0.5, 0.5), folk.lit(s.id)])
	return out


## A mended stone (the Watchpost's too) lights the ground round it in the dark, fading out like every other light
## (LandLight.extra). One just mended comes up softly; one already lit when the world opens simply is.
func _lights(delta: float) -> void:
	var all := [["watchpost", folk.stone, folk.stone_feet()]]
	for s: Stone in stones:
		all.append([s.id, s.actor, s.feet])
	var said := ""
	for row in all:
		if row[1] == null or row[1].anim != "waystone_lit":
			_shine.erase(row[0])
			continue
		_shine[row[0]] = minf(1.0, float(_shine.get(row[0], 0.0 if _looked else 1.0)) + delta / LIGHT_IN)
		said += "%s %d " % [row[0], int(float(_shine[row[0]]) * 10.0)]
	_looked = true
	if said == _shining:
		return
	_shining = said
	LandLight.extra = LandLight.extra.filter(func(l): return not l.has("way"))
	for row in all:
		if _shine.has(row[0]):
			var at: Vector2 = (row[2] as Vector2) / Art.PIXEL
			LandLight.extra.append({"x": at.x, "y": at.y - 4.0, "r": LIGHT, "night": true, "fire": true, "strength": LIGHT_FULL * float(_shine[row[0]]), "way": row[0]})
	if game.land != null and game.land.has_method("lights_changed"):
		game.land.lights_changed()


func tick(delta: float) -> void:
	_lights(delta)
	for s: Stone in stones:
		s.actor.step(delta)
		if s.mending >= 0.0:
			s.mending -= delta
			if s.mending < 0.0:
				s.actor.play("waystone_lit")
				folk.glow(s.actor, s.glows)
		if not folk.found.has("stone_" + s.id) and folk._near(s.feet, SEEN):
			folk.found["stone_" + s.id] = true
