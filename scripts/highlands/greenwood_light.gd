extends Node2D
## FOLLOW THE LIGHT (23 December 2026; README "Follow the light").
##
## The Bible (Progression doc, "Core loop"; Highlands doc): with Rattlecrown's Twice thread mended at the forge, the
## forge's light fires and shows the way to the next land, Hollowoak Forest (the Greenwood until version 169), whose edge is seen "over the Scrapyard walls".
## The smith's approved line for it (voice.gd "smith_greenwood") says it shines toward Hollowoak Forest, and the goal
## tracker's sixth line is "Follow the light.".
##
## What happens: the thread is handed in (loot.gd `forge_twice`), everybody leaves the forge's screen, the smith says
## his line about the crown, and then a soft pillar of warm light rises at the cave's mouth. Light runs out from it over
## the ground toward the forest, and far off another pillar stands beside the middle way in (`by_the_way_in`). Sparks
## near each player drift that way. The pillar at home sinks to a low glow. Both maps show where the far one is. Once
## somebody is there all of it fades: the way leads on. (While the forest is not joined, biomes.gd `ON`, it stands by the
## Scrapyard's wall as it did before, and whoever gets there reads that no way leads on yet.)
##
## Every light here is one soft picture made in code (`_beam`, `_glow`), drawn in the game's own pixels and pale enough
## to see the land through: nothing has an edge. ALL STAND-IN ART.
##
## Claude's (the Bible does not say): everything about how it looks and how long it lasts; the far light standing at
## the way in, or the Scrapyard's outer side without a forest; the sparks; that an older world whose
## thread was handed in long ago sees it the next time somebody comes home. The world's save keeps it as "light".

const LandMap := preload("res://scripts/highlands/land_map.gd")
const Art := preload("res://scripts/art.gd")
const Sounds := preload("res://scripts/sounds.gd")
const Net := preload("res://scripts/net/net.gd")

const TILE := 32.0
const AIM := "Follow the light."
const HERE := "It shines from behind the wall. No way through yet."
const RUN := 30.0                # tiles the stronger light runs over the ground from each foot
const RIBBON := 0.2              # how strong the faint light over the land between them is
const WIDE := 4.6                # tiles across it
const RISES := 3.0               # seconds the pillar takes to come up
const HOME_LOW := 0.38           # how strong the light at home is after its first blaze
const FADES := 14.0              # seconds it all takes to go, once it was followed
const REACHED := 13.0            # tiles from the far light's foot that count as having followed it
const HEARS := 26.0              # tiles from the cave's mouth: somebody is home to see it
const WARM := Color(1.0, 0.93, 0.76)
const EDGE := Color(0.96, 0.74, 0.44)
const MOTES := 7                 # sparks round each player
const MOTE_LIFE := 4.0

static var OFF := 0.0            # 1: the light never fires (the lab)
static var BLAZE := 22.0         # seconds the pillar at home stands at its tallest
static var HEIGHT := 34.0        # tiles the far pillar goes up
static var STRENGTH := 0.5       # how much of the land behind the middle of a pillar it covers

static var _pic_beam: Texture2D
static var _pic_glow: Texture2D
static var _pic_ribbon: Texture2D

var game
var map: LandMap
var loot
var folk
var players: Array = []
var fired := false
var followed := false
var since := 0.0                 # seconds since it fired (this time the world is open)
var gone := 0.0                  # seconds since somebody got there
var clock := 0.0
var foot := Vector2.INF          # the far light's foot (world units); INF: this land has no Scrapyard
var to_forest := false            # the forest is there, and the light stands by its way in
var home := Vector2.ZERO
var ground: Node2D               # what lies on the land, under everybody
var _laid := -9.0
var _laid_at: Array = []
var motes: Array = []            # [where, seconds lived, how it sways]


func setup() -> void:
	home = (Vector2(map.mouth) + Vector2(0.5, 0.6)) * TILE
	var way: Array = game.biomes.main_way() if game != null and game.get("biomes") != null else []
	to_forest = not way.is_empty()
	foot = by_the_way_in(map, way) if to_forest else far_foot(map)
	z_index = 41                 # (over everything that stands on the land and the rock tops, as the Roost's smoke)
	ground = Node2D.new()
	ground.z_index = -50         # (-9 with this node's own: on the land, under everybody)
	add_child(ground)
	ground.draw.connect(_draw_ground)
	visible = false


## Where the far light stands: in the rock beside the court before the Scrapyard's gate, level with its front wall, on
## the side away from the cave. (Not behind the wall: the court is reached from below, and a light that starts above
## the gate would be off the top of the screen from all of it.) World units; INF in a land without the Scrapyard.
static func far_foot(land: LandMap) -> Vector2:
	if not land.sites.has("scrapyard") or not (land.sites["scrapyard"] as Dictionary).has("rect"):
		return Vector2.INF
	var yard: Rect2i = land.sites["scrapyard"]["rect"]
	var gate: Vector2i = land.sites["scrapyard"]["gate"]
	var side := -1 if gate.x < land.mouth.x else 1
	var y := yard.end.y + 1
	for out in range(6, 14):
		var x := gate.x + side * out
		if land.is_rock(x, y) and land.is_rock(x + side, y) and land.is_rock(x + side * 2, y):
			return (Vector2(x + side, y) + Vector2(0.5, 0.5)) * TILE
	return (Vector2(gate.x + side * 9, yard.end.y - 1) + Vector2(0.5, 0.5)) * TILE


## Where it stands once the forest is joined to the Highlands (biomes.gd): in the rock beside the middle way in, a few
## steps past where that way leaves them, so whoever walks to it stands on the way. `way`: its line, the mouth last.
static func by_the_way_in(land: LandMap, way: Array) -> Vector2:
	var mouth: Vector2 = way[-1]
	var on := (way[-2] - mouth as Vector2).normalized()
	var best := mouth
	var least := INF
	for y in range(-9, 10):
		for x in range(-9, 10):
			var t := Vector2i(mouth.floor()) + Vector2i(x, y)
			var off := Vector2(x, y) - on * 4.0
			if off.length() < least and land.is_rock(t.x - 1, t.y) and land.is_rock(t.x, t.y) and land.is_rock(t.x + 1, t.y) and land.is_rock(t.x, t.y + 1):
				least = off.length()
				best = Vector2(t)
	return (best + Vector2(0.5, 0.5)) * TILE


## Is it there to be followed (the goal, the maps' mark)?
func leads() -> bool:
	return fired and not followed and foot != Vector2.INF


func tick(delta: float) -> void:
	if OFF > 0.5:
		visible = false
		return
	if not fired:
		if _may_fire():
			fire()
		return
	clock += delta
	since += delta
	if followed:
		gone += delta
	elif _anyone_near(foot, REACHED):
		arrive()
	visible = strength() > 0.0
	if not visible:
		motes = []
		return
	_tick_motes(delta)
	queue_redraw()
	ground.modulate.a = strength()
	# (The light on the ground is laid again when a player has walked a tile, and now and then for what was dug or sinks.)
	var where: Array = players.map(func(p): return Vector2i((p.global_position / TILE).floor()) if is_instance_valid(p) else Vector2i.ZERO)
	if where != _laid_at or clock - _laid > (0.05 if since < RISES * 2.6 else 0.5):
		_laid_at = where
		_laid = clock
		ground.queue_redraw()


## Not while anything covers the screen or the smith still has something to say about the crown, and only once somebody
## is home to see it.
func _may_fire() -> bool:
	if foot == Vector2.INF or loot == null or not bool(loot.forge_twice) or game.ui.busy():
		return false
	if not Net.online() and game.hall != null and game.hall.is_open or folk != null and folk.smith_queue.has("smith_crown_thread"):
		return false
	return _anyone_near(home, HEARS)


func fire() -> void:
	fired = true
	since = 0.0
	Sounds.say(game, "light_rise")
	if folk != null:
		folk.smith_will_say("smith_greenwood")
	if game.has_method("save_now"):
		game.save_now()


func arrive() -> void:
	followed = true
	gone = 0.0
	if not to_forest:
		loot.say(HERE)
	if game.has_method("save_now"):
		game.save_now()


func _anyone_near(at: Vector2, tiles: float) -> bool:
	return players.any(func(p): return is_instance_valid(p) and not p.is_down and (p.global_position as Vector2).distance_to(at) < tiles * TILE)


# --- How strong -------------------------------------------------------------------------

## All of it, 0 to 1: up as it fires, down once it was followed.
func strength() -> float:
	var up := smoothstep(0.0, RISES, since)
	return up * (1.0 - smoothstep(0.0, FADES, gone)) if followed else up


## The pillar at home: at its tallest for BLAZE seconds, then it sinks to a low glow.
func home_share() -> float:
	return lerpf(1.0, HOME_LOW, smoothstep(BLAZE, BLAZE + 12.0, since))


# --- The sparks -------------------------------------------------------------------------

func _tick_motes(delta: float) -> void:
	for m in motes:
		m[1] += delta
	motes = motes.filter(func(m): return m[1] < MOTE_LIFE)
	if followed or since < RISES:
		return
	for i in players.size():
		var p = players[i]
		if not is_instance_valid(p) or p.is_down or motes.size() >= MOTES * players.size():
			continue
		if (p.global_position as Vector2).distance_to(foot) < 24.0 * TILE or randf() > delta * float(MOTES) / MOTE_LIFE:
			continue
		var at: Vector2 = p.global_position + Vector2.from_angle(randf() * TAU) * randf_range(2.5, 8.0) * TILE
		if not map.is_rock(floori(at.x / TILE), floori(at.y / TILE)):
			motes.append([at, 0.0, randf() * TAU])


# --- Drawing ----------------------------------------------------------------------------

func _draw() -> void:
	var all := strength()
	for m in motes:
		var way: Vector2 = ((foot - m[0]) as Vector2).normalized()
		var t: float = m[1] / MOTE_LIFE
		var at: Vector2 = m[0] + way * m[1] * 1.6 * TILE + Vector2(0, sin(m[1] * 2.2 + m[2]) * 5.0 - 14.0)
		var a := sin(PI * t) * 0.75 * all * _open(at)      # (never over the dark of the rock)
		var px := Art.NEW_PX * 2.0
		draw_rect(Rect2((at / px).round() * px, Vector2(px, px)), Color(WARM, a))
		draw_texture_rect(glow(), Rect2(at - Vector2(9, 9), Vector2(20, 20)), false, Color(EDGE, a * 0.35))
	_pillar(home, HEIGHT * (0.45 + 0.55 * home_share()), 3.4, all * home_share())
	if foot != Vector2.INF:
		_pillar(foot, HEIGHT, 5.0, all)


## One pillar: a wide faint one, a narrower one in it, each breathing slowly in its own time.
func _pillar(at: Vector2, tiles: float, wide: float, share: float) -> void:
	if share <= 0.0:
		return
	var h := tiles * TILE * smoothstep(0.0, 1.0, clampf(since / RISES, 0.0, 1.0))
	var a := STRENGTH * share
	var slow := sin(clock * 0.7)
	var w := wide * TILE * (1.0 + 0.05 * slow)
	draw_texture_rect(beam(), Rect2(at + Vector2(-w * 0.5, -h), Vector2(w, h * 1.045 + TILE)), false, Color(EDGE, a * 0.75))
	w = wide * TILE * 0.46 * (1.0 + 0.09 * sin(clock * 1.1 + 1.0))
	draw_texture_rect(beam(), Rect2(at + Vector2(-w * 0.5, -h * 0.93), Vector2(w, h * 0.975 + TILE * 0.8)), false, Color(WARM, a * (0.9 + 0.1 * slow)))


## What lies on the land: a pool of light round each foot, and light over the ground between the two, strong by each and
## faint all the way. It lies on open ground only, and thins out where rock begins (`_open`).
func _draw_ground() -> void:
	if foot == Vector2.INF:
		return
	for f in [[home + Vector2(0, 1.6 * TILE), home_share()], [foot, 1.0]]:
		var r := Vector2(5.5, 3.6) * TILE
		_lay(glow(), Transform2D(Vector2(r.x * 2.0, 0), Vector2(0, r.y * 2.0), (f[0] as Vector2) - r), Vector2i(11, 7), func(_v): return 0.5 * float(f[1]))
	var way := (foot - home).normalized()
	var far := home.distance_to(foot) / TILE
	var ran := far * smoothstep(RISES * 0.5, RISES * 2.5, since)
	var side := way.orthogonal() * WIDE * TILE
	var here := home_share()
	for p in players:
		if not is_instance_valid(p):
			continue
		# Only the stretch of it near a player (24 tiles each way).
		var s := ((p.global_position as Vector2) - home).dot(way) / TILE
		var from := maxi(floori(s) - 24, 0)
		var to := mini(floori(s) + 24, ceili(ran))
		if to <= from or absf(((p.global_position as Vector2) - home).dot(way.orthogonal())) > 26.0 * TILE:
			continue
		var n := to - from
		_lay(ribbon(), Transform2D(side, way * float(n) * TILE, home + way * float(from) * TILE - side * 0.5), Vector2i(6, n), func(v):
			var at: float = float(from) + float(v) * float(n)
			return smoothstep(0.0, 3.0, at) * smoothstep(0.0, 2.0, ran - at) * (RIBBON + 0.3 * maxf(here * (1.0 - smoothstep(4.0, RUN, at)), 1.0 - smoothstep(4.0, RUN, far - at))))


## A picture laid on the ground in `cells` little squares, each corner as strong as the ground there is open.
func _lay(tex: Texture2D, form: Transform2D, cells: Vector2i, much: Callable) -> void:
	var points := PackedVector2Array()
	var colors := PackedColorArray()
	var uvs := PackedVector2Array()
	var index := PackedInt32Array()
	for y in cells.y + 1:
		var v := float(y) / float(cells.y)
		var a: float = much.call(v)
		for x in cells.x + 1:
			var uv := Vector2(float(x) / float(cells.x), v)
			var at := form * uv
			points.append(at)
			uvs.append(uv)
			colors.append(Color(EDGE, a * _open(at)))
			if x < cells.x and y < cells.y:
				var k := y * (cells.x + 1) + x
				index.append_array([k, k + 1, k + cells.x + 1, k + 1, k + cells.x + 2, k + cells.x + 1])
	RenderingServer.canvas_item_add_triangle_array(ground.get_canvas_item(), index, points, colors, uvs, PackedInt32Array(), PackedFloat32Array(), tex.get_rid())


## How open the ground is at a point, 0 (rock all round) to 1.
func _open(at: Vector2) -> float:
	var n := 0
	for d in [Vector2(-0.6, -0.6), Vector2(0.6, -0.6), Vector2(-0.6, 0.6), Vector2(0.6, 0.6), Vector2.ZERO]:
		var q: Vector2 = at / TILE + d
		n += 0 if map.is_rock(floori(q.x), floori(q.y)) else 1
	return float(n) / 5.0


## A pillar's picture: strongest along its middle and near its foot, nothing at all at every edge.
static func beam() -> Texture2D:
	if _pic_beam == null:
		_pic_beam = _picture(48, 128, func(u: float, v: float):
			var side := pow(maxf(cos(PI * (u - 0.5)), 0.0), 2.4)
			return side * smoothstep(0.0, 0.85, v) * (1.0 - smoothstep(0.93, 1.0, v)))
	return _pic_beam


## The light over the land between the two: soft on both sides, the same all along (`_draw_ground` ends it softly).
static func ribbon() -> Texture2D:
	if _pic_ribbon == null:
		_pic_ribbon = _picture(48, 4, func(u: float, _v: float): return pow(maxf(cos(PI * (u - 0.5)), 0.0), 2.2))
	return _pic_ribbon


static func glow() -> Texture2D:
	if _pic_glow == null:
		_pic_glow = _picture(48, 48, func(u: float, v: float): return pow(maxf(1.0 - Vector2(u - 0.5, v - 0.5).length() * 2.0, 0.0), 1.8))
	return _pic_glow


static func _picture(w: int, h: int, much: Callable) -> Texture2D:
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in h:
		for x in w:
			img.set_pixel(x, y, Color(1, 1, 1, clampf(much.call((x + 0.5) / w, (y + 0.5) / h), 0.0, 1.0)))
	return ImageTexture.create_from_image(img)


# --- What is saved ----------------------------------------------------------------------

func world_data() -> Dictionary:
	return {"light": {"fired": fired, "followed": followed, "forest": to_forest}}


func set_world_data(d: Dictionary) -> void:
	var s = d.get("light")
	fired = s is Dictionary and bool(s.get("fired", false))
	followed = s is Dictionary and s.get("followed") == true and (not to_forest or s.get("forest") == true)   # (it led to the wall before the forest was there: it shines again)
	since = BLAZE + 12.0 if fired else 0.0       # (it burns low when a world is opened again)
	gone = FADES if followed else 0.0
