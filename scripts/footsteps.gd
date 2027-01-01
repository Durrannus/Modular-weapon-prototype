extends RefCounted
## FOOTSTEPS (version 181): a small sound each time a foot of a player comes down, by the ground under that foot. Sound
## only: no dice of the game's (sim.gd), nothing that two games online have to agree on, and nothing the animals or the
## goblins hear (noise.gd has its own idea of somebody walking).
##
## The walk's eight pictures have a foot coming down in the first and in the fifth, which is every STEP of the player's
## `walk_phase`. Nothing is heard while they roll, are carried, knocked out or held still, or only push against a rock:
## the feet have to get somewhere. Each ground is a line of the sounds' book (sounds.gd, the lab's Sounds page).

const Sounds := preload("res://scripts/sounds.gd")
const Art := preload("res://scripts/art.gd")
const Net := preload("res://scripts/net/net.gd")
const LandMap := preload("res://scripts/highlands/land_map.gd")
const ForestMap := preload("res://scripts/forest/forest_map.gd")
const Pieces := preload("res://scripts/highlands/build_pieces.gd")
const Snow := preload("res://scripts/highlands/snow.gd")

const TILE := 32.0
const STEP := 3.0                     # of walk_phase from foot to foot (player.gd: a whole walk is 6.0 of it)
const WALKS := 30.0                   # as fast as this the walk is drawn (player.gd) ...
const MOVES := 15.0                   # ... and the feet really get somewhere
const STONES := 0.5                   # loose stones lie scattered in the grass: this share of the feet comes down on some
const IN_WATER := 0.55 * TILE         # this near the middle of a tile of a stream the foot is in it

static var THEIRS := -7.0             # online: how much quieter the other player's are than your own (dB)
static var HEARD := 1                 # 0 switches them off

const ON := {
	LandMap.GRASS: "step_grass", LandMap.SCRUB: "step_grass", LandMap.HEATH: "step_grass", LandMap.PATH: "step_path",
	LandMap.YARD: "step_path", LandMap.WATER: "step_water", LandMap.FLOOR: "step_rock", LandMap.SCREE: "step_scree",
}
## The forest's own grounds: what lies under the trees. (The hills and the open woods are moss.)
const WOODS := {ForestMap.OLD_WOODS: "step_leaves", ForestMap.THORNS: "step_leaves", ForestMap.FERNS: "step_leaves"}

static var _bog: Image                # the bog's painting: its pools are where a foot splashes

var _foot := {}                       # player's number -> how many steps their walk had come to
var last := {}                        # player's number -> the ground of their last step (for the checks)


## Once a tick, for every walker: [[their number, who walks], ...]. `ground` says what somebody at a place walks on.
func tick(walkers: Array, ground: Callable) -> void:
	for w in walkers:
		var p = w[1]
		if not is_instance_valid(p):
			continue
		var n := floori(p.walk_phase / STEP)
		var before := int(_foot.get(w[0], n))
		_foot[w[0]] = n
		if n == before or HEARD <= 0 or not walks(p):
			continue
		var on := str(ground.call(p))
		last[w[0]] = on
		if on == "step_scree" and randf() > STONES:
			on = "step_grass"
		Sounds.say(p, on, 1.0, THEIRS if Net.away(int(w[0])) else 0.0)


static func walks(p) -> bool:
	return p.walk_vel.length() > WALKS and p.get_real_velocity().length() > MOVES and p.dodge_timer <= 0.0 \
			and p.carried == "" and not p.is_down and not p.frozen and p.hit_pause <= 0.0


## What somebody standing there on the land walks on. `streams`: the moor's (streams.gd), `beds`: the earth the players hoed (farm.gd).
static func on_land(map: LandMap, at: Vector2, streams, beds: Dictionary) -> String:
	var t := Vector2i((at / TILE).floor())
	var key := LandMap.key(t.x, t.y)
	if map.laid.has(key):
		return "step_rock" if int(map.laid[key]) == Pieces.STONE else "step_wood"
	if beds.has(t) and int(beds[t]["up"]) == 0:      # (round a tree that has grown there the ground is green again)
		return "step_path"
	var kind := map.kind(t.x, t.y)
	var its = map if "grounds" in map else map.own_map(t.x, t.y)      # (the lab's forest is a map of its own)
	if its != null and kind in [LandMap.GRASS, LandMap.SCRUB, LandMap.HEATH] and its.ground(t.x, t.y) != ForestMap.MOOR:
		var g: int = its.ground(t.x, t.y)
		return in_bog(at) if g == ForestMap.BOG else str(WOODS.get(g, "step_grass"))
	if streams != null and streams.nearer(at, Vector2.INF, IN_WATER) != Vector2.INF:
		return "step_water"
	if kind != LandMap.FLOOR and Snow.snowy_px(map, at / TILE * LandMap.TILE_PX):
		return "step_snow"
	return str(ON.get(kind, "step_rock"))


## The bog is pools, mud and moss, and a foot finds which: asked of its painting, laid as shaders/forest_ground.gdshader lays it
## (40 of its pixels to a tile, over and over).
static func in_bog(at: Vector2) -> String:
	if _bog == null:
		var made := Art.texture("forest/ground/bog.png")
		_bog = made.get_image() if made != null else null
		if _bog == null:
			return "step_path"
		if _bog.is_compressed():
			_bog.decompress()
	var c := _bog.get_pixel(posmod(floori(at.x * 1.25), _bog.get_width()), posmod(floori(at.y * 1.25), _bog.get_height()))
	if c.b > c.r + 0.03:
		return "step_water"
	return "step_grass" if c.g > c.r + 0.02 else "step_path"
