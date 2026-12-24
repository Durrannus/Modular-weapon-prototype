extends Node2D
## THE DOWSING ROD AT WORK (the Game Bible, "Accessories": "Buried caches, hidden blanks and keepers' remains glint and
## hum nearby"). While somebody wears it in their Accessory Satchel, what is hidden within REACH tiles of them glints: a
## small pale light that comes and goes on the ground over it. The rod hums, low, and the more often the nearer it is.
##
## What it finds: buried caches (nib.gd), accessory stashes (stashes.gd) and the keeper who sat down (pages.gd). Blank
## stones lie only in chests, so there are none hidden for it to find.
## Claude's choices: the reach; and that a cache under the wearer's feet (UNDER) is found as if Nib had barked at it, so
## the rod is worth wearing before he is won, or without him. Everybody sees the glints. Nothing here is saved.

const Art := preload("res://scripts/art.gd")
const Net := preload("res://scripts/net/net.gd")
const Sounds := preload("res://scripts/sounds.gd")
const PX := Art.NEW_PX
const TILE := 32.0
const ROD := "dowsing_rod"

static var REACH := 11.0             # tiles
static var UNDER := 1.6              # tiles: this near a buried cache, it is found
const FAINT := 3.0                   # tiles over which a glint fades out at the edge of the reach
const TINT := Color(0.98, 0.82, 0.42)
const HEART := Color(1.0, 0.95, 0.76)
const GLOW := Color(0.98, 0.7, 0.3)
const SAYS := "The rod dips. Something is buried here."

var game
var players: Array = []
var glints := {}                     # what -> [where, how strong 0 to 1, is it wanted]
var clock := 0.0
var _look := 0.0
var _near := INF                     # tiles to the nearest thing, of all who wear one here


func _ready() -> void:
	z_index = 3
	add_to_group("unlit")            # (it is a light: the night does not darken it)


## Everything hidden that a rod would find: [[a name that stays the same, where]].
func hidden() -> Array:
	var out: Array = []
	var den = game.den if game != null and "den" in game else null
	if den != null and den.nib != null:
		for k in den.nib.caches.size():
			if str(den.nib.caches[k]["state"]) != "dug":
				out.append(["cache%d" % k, den.nib.caches[k]["at"]])
	var stashes = game.stashes if game != null and "stashes" in game else null
	if stashes != null:
		for k in stashes.plan.size():
			if not stashes.is_undone(k):
				out.append(["stash%d" % k, stashes.at(k) - Vector2(0, 14)])
	var pages = game.pages if game != null and "pages" in game else null
	if pages != null and str(pages.state.get("body", "gone")) == "":
		out.append(["body", pages.at("body") - Vector2(0, 20)])
	return out


func wearers() -> Array:
	var gear = game.gear if game != null and "gear" in game else null
	if gear == null:
		return []
	return range(players.size()).filter(func(i): return is_instance_valid(players[i]) and not players[i].is_down and gear.has(i, ROD))


func tick(delta: float) -> void:
	clock += delta
	_look -= delta
	if _look <= 0.0:
		_look = 0.2
		_search()
	for k in glints.keys():
		var g: Array = glints[k]
		g[1] = move_toward(float(g[1]), float(g[2]), delta * 1.6)
		if float(g[1]) <= 0.0 and float(g[2]) <= 0.0:
			glints.erase(k)
	if not glints.is_empty() or visible:
		visible = not glints.is_empty()
		queue_redraw()
	if _near < INF:
		Sounds.hum(game, "dowsing_hum_loop", lerpf(1.0, 0.4, clampf(_near / float(REACH), 0.0, 1.0)))


func _search() -> void:
	_near = INF
	for k in glints:
		glints[k][2] = 0.0
	var who := wearers()
	if who.is_empty():
		return
	for row in hidden():
		var d := INF
		for i in who:
			d = minf(d, (players[i].global_position + Vector2(0, 14)).distance_to(row[1]) / TILE)
		if d > float(REACH):
			continue
		for i in who:
			if not Net.away(i):                # (a rod is heard by whoever wears it)
				_near = minf(_near, (players[i].global_position + Vector2(0, 14)).distance_to(row[1]) / TILE)
		var strong := clampf((float(REACH) - d) / FAINT, 0.0, 1.0)
		if not glints.has(row[0]):
			glints[row[0]] = [row[1], 0.0, strong]
		glints[row[0]][2] = strong
		if d <= float(UNDER) and str(row[0]).begins_with("cache"):
			var k := int(str(row[0]).trim_prefix("cache"))
			if str(game.den.nib.caches[k]["state"]) == "":
				game.den.nib.find(k)
				game.den.tell(SAYS)
				game.den.save()


## Its glints: a four-pointed light of whole pixels that swells and sinks, softest at its tips, and round it two small
## ones that come and go in turn, over a soft warm patch, so that it is seen by day too. Never white.
func _draw() -> void:
	for k in glints:
		var g: Array = glints[k]
		var at: Vector2 = (g[0] as Vector2).snapped(Vector2(PX, PX))
		var off := float(absi(hash(k)) % 100) * 0.063
		var share := float(g[1])
		var beat := 0.5 + 0.5 * sin(clock * 2.6 + off)
		for n in 5:
			draw_circle(at, (22.0 - 4.0 * float(n)), Color(GLOW, 0.05 * share * (0.6 + 0.4 * beat)))
		_spark(at, 3 + roundi(3.0 * beat), share * (0.65 + 0.35 * beat))
		for n in 2:
			var own := maxf(sin(clock * 1.9 + off + PI * float(n)), 0.0)
			_spark(at + (Vector2(9, -5) if n == 0 else Vector2(-8, 4)) * PX, 1 + roundi(own), share * 0.85 * own)


func _spark(at: Vector2, arm: int, a: float) -> void:
	draw_rect(Rect2(at, Vector2(PX, PX)), Color(TINT.lerp(HEART, 0.6), a))
	for n in range(1, arm + 1):
		var fade := a * (1.0 - float(n) / float(arm + 1))
		for d: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
			draw_rect(Rect2(at + d * PX * float(n), Vector2(PX, PX)), Color(TINT, fade))
