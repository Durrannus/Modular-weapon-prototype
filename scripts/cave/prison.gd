extends Node2D
## THE SMITH'S PRISON (the Game Bible, "Opening and tutorial cave": "A grander prison replaces the small cage: a large
## keeper-built chamber, the smith held in the middle by heavy keeper-carved chains anchored to four faintly glowing
## stone pillars ... When the guardian falls, the chains go dark one by one and snap."). East of the forge room, open to
## walk into until the guardian wakes, when three posts stand up in the way in, and again when he has fallen.
##
## The pictures are stand-ins (tools/new_art/make_prison.py). A chain is links hung in a curve between a pillar's eye
## and the band round the smith; each is a solid model's picture at the heading and slope it hangs at, sorted by the
## ground under it, so people pass before and behind it. Nobody walks through a chain that holds. Freeing him goes by
## the cave's own ticks (tick()); how the links fall and lie is only for the eye.

const Art := preload("res://scripts/art.gd")
const Sfx := preload("res://scripts/sfx.gd")
const Sounds := preload("res://scripts/sounds.gd")
const StripSprite := preload("res://scripts/cave/strip_sprite.gd")
const Glow := preload("res://scripts/glow.gd")

const TILE := 32.0
const CHAMBER := Rect2i(38, 5, 13, 12)       # tiles (make_prison.py paints the same)
const WAY := Rect2i(34, 10, 4, 3)
const MID := Vector2(44.5, 11.4)             # where he is held, in tiles
const PILLARS := [Vector2(40.9, 8.3), Vector2(48.1, 8.3), Vector2(48.1, 14.9), Vector2(40.9, 14.9)]
const POSTS := [Vector2(36.6, 10.75), Vector2(36.6, 11.7), Vector2(36.6, 12.65)]
const STANDS := Vector2(44.5, 13.7)          # where he steps out to, and is talked to
const BRAZIERS := [Vector2(42.6, 6.3), Vector2(46.4, 6.3)]
const EAST := 53                             # the map's width in tiles, with it

const LOOK := 1.1                            # seconds the view takes to come to him,
const FIRST := 1.35                          # then the first chain starts to go dark,
const EACH := 0.75                           # the next one this much later,
const DARKENS := 0.55                        # and this is how long the dark runs down a chain before it snaps
const SAG := 9.0                             # how far a chain hangs below a straight line, in art pixels
const BAND_UP := 9.0                        # the band's height round him
const PILLAR_LIGHT := 0.46
const TEAL := Color(0.34, 0.74, 0.62)        # the keepers' light, soft

var cave
var info: Dictionary = {}
var chains: Array = []                       # [{links, body, lamp, glow: the pillar's marks, lit, snapped}]
var held: Node2D                             # the smith and the band round him
var band: Array = []
var solid_mid: StaticBody2D
var posts: Array = []
var posts_body: StaticBody2D
var posts_up := 0.0
var posts_want := 0.0
var braziers: Array = []
var brazier_lamps: Array = []
var lamp_mid: PointLight2D
var running := -1.0                          # seconds into freeing him (-1: not begun, or long over)
var free := false
var t := 0.0
var from_view := Vector2.ZERO


## Is this tile the chamber's floor or the way's?
static func holds(x: int, y: int) -> bool:
	if WAY.has_point(Vector2i(x, y)):
		return true
	if not CHAMBER.has_point(Vector2i(x, y)):
		return false
	return mini(x - CHAMBER.position.x, CHAMBER.end.x - 1 - x) + mini(y - CHAMBER.position.y, CHAMBER.end.y - 1 - y) >= 2


## Is this spot past the posts?
static func beyond(at: Vector2) -> bool:
	return at.x > (POSTS[0].x - 1.4) * TILE and at.y < float(CHAMBER.end.y + 1) * TILE


## Puts everything in the cave's world; the smith's own picture is the cave's (`cave.smith`).
func setup(of_cave) -> void:
	cave = of_cave
	info = Art.json("cave/prison.json")
	var world: Node2D = cave.world
	for p in PILLARS:
		var s := StripSprite.new()
		s.origin = _pair("pillar_feet")
		s.glow_on = false
		s.show_strip("cave/prison_pillar.png")
		s.position = p * TILE - Vector2(0, StripSprite.SORT_BIAS)
		world.add_child(s)
		var g := Glow.new()
		s.add_child(g)
		g.put(Art.texture("cave/prison_pillar_glow.png"), 1, 0, Vector2(0, StripSprite.SORT_BIAS), s.origin)
		cave._solid(p * TILE - Vector2(0, 10), Vector2(46, 26))
		var lamp: PointLight2D = cave._lamp(p * 16.0 - Vector2(0, 30), 96, TEAL, PILLAR_LIGHT)
		chains.append({"links": [], "body": null, "lamp": lamp, "glow": g, "lit": 1.0, "snapped": false, "at": p})
	lamp_mid = cave._lamp(MID * 16.0 - Vector2(0, 12), 96, Color(0.78, 0.83, 0.86), 0.7)
	held = Node2D.new()
	held.position = MID * TILE - Vector2(0, StripSprite.SORT_BIAS)
	world.add_child(held)
	var so: Array = cave.cave_data.get("props", {}).get("smith", {}).get("origin_feet", [28, 52])
	for part in ["back", "smith", "front"]:
		var s := StripSprite.new()
		held.add_child(s)
		if part == "smith":
			s.origin = Vector2(so[0], so[1])
			s.show_strip("cave/smith_caged.png", 4, 4.0)
			cave.smith = s
		else:
			s.origin = _pair("band_feet") + Vector2(0, BAND_UP)
			s.show_strip("cave/prison_band_%s.png" % part)
			band.append(s)
	solid_mid = cave._solid(MID * TILE - Vector2(0, 8), Vector2(44, 26))
	for c in chains:
		_hang(c)
	for at in POSTS:
		var p := Post.new()
		p.tex = Art.texture("cave/prison_post.png")
		p.foot = _pair("post_feet")
		p.position = at * TILE - Vector2(0, StripSprite.SORT_BIAS)
		world.add_child(p)
		var g := Post.new()
		g.tex = Art.texture("cave/prison_post_glow.png")
		g.foot = p.foot
		g.material = Art.unshaded()
		p.add_child(g)
		posts.append([p, g])
	posts_body = _wall(Vector2(POSTS[0].x, 11.5) * TILE, Vector2(26, 3.0 * TILE), 0.0)
	_shut_way(false)
	cave._mushrooms(Vector2(35.5, 12.75))        # something glows in the way in
	for b in BRAZIERS:
		braziers.append(cave._prop("brazier_unlit", b, Vector2(22, 14)))
		brazier_lamps.append(cave._lamp(b * 16.0 - Vector2(0, 28), 128, cave.WARM, 0.0))


func _pair(key: String) -> Vector2:
	var a: Array = info.get(key, [0, 0])
	return Vector2(a[0], a[1])


func _wall(at: Vector2, size: Vector2, turned: float) -> StaticBody2D:
	var body := StaticBody2D.new()
	body.collision_layer = 4
	body.collision_mask = 0
	body.position = at
	body.rotation = turned
	var shape := CollisionShape2D.new()
	var box := RectangleShape2D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	cave.world.add_child(body)
	return body


func _shut_way(shut: bool) -> void:
	for s in posts_body.get_children():
		(s as CollisionShape2D).set_deferred("disabled", not shut)


## The posts stand up (the guardian wakes) or go down again. Nobody is left on the far side of them.
func shut_way(shut: bool) -> void:
	if (posts_want > 0.0) == shut:
		return
	posts_want = 1.0 if shut else 0.0
	_shut_way(shut)
	Sounds.say(cave, "posts_rise", 1.0 if shut else 0.85)
	if shut:
		var n := 0
		for p in cave.players:
			if beyond(p.global_position):
				p.global_position = Vector2(33.0, 11.5 + 1.4 * float(n)) * TILE
				p.reset_physics_interpolation()
				n += 1


# --- The chains ----------------------------------------------------------------------------------------

## Hangs a chain's links between its pillar's eye and the band, in art pixels: x and y on the ground, z up.
func _hang(c: Dictionary) -> void:
	var side := (MID - (c["at"] as Vector2)).sign()
	var a := Vector3((c["at"] as Vector2).x * 16.0 + side.x * 4.0, (c["at"] as Vector2).y * 16.0 + 5.0, float(info.get("eye", 40.0)))
	var b := Vector3(MID.x * 16.0 - side.x * 13.0, MID.y * 16.0 - side.y * 7.0, BAND_UP - 1.0)
	var flat := Vector2(b.x - a.x, (b.y - a.y) / 0.65).length()
	var long := sqrt(flat * flat + (b.z - a.z) * (b.z - a.z)) * 1.02
	var many := maxi(roundi(long / float(info["links"]["pitch"])), 2)
	var spot := func(u: float) -> Vector3:
		var p := a.lerp(b, u)
		p.z = maxf(p.z - SAG * 4.0 * u * (1.0 - u), 3.0)
		return p
	for k in many:
		var u := (float(k) + 0.5) / float(many)
		var p: Vector3 = spot.call(u)
		var d: Vector3 = (spot.call(minf(u + 0.05, 1.0)) as Vector3) - (spot.call(maxf(u - 0.05, 0.0)) as Vector3)
		var l := Link.new()
		l.sheet = Art.texture("cave/prison_links.png")
		l.shine = Art.texture("cave/prison_links_glow.png")
		l.info = info["links"]
		l.at = p
		l.roll = k % 2
		# (A step up the map is a step away from the eye: y runs down the screen.)
		l.point(Vector3(d.x, -d.y / 0.65, d.z))
		cave.world.add_child(l)
		l.settle()
		c["links"].append(l)
	var mid := Vector2(a.x + b.x, a.y + b.y) * 0.5 * Art.PIXEL
	var run := Vector2(b.x - a.x, b.y - a.y) * Art.PIXEL
	c["body"] = _wall(mid, Vector2(run.length() - 20.0, 12.0), run.angle())


func _snap(n: int) -> void:
	var c: Dictionary = chains[n]
	c["snapped"] = true
	(c["body"] as StaticBody2D).queue_free()
	Sounds.say(cave, "chain_snap", 1.0 + 0.05 * float(n))
	cave.rig.add_shake(3.5)
	var rng := RandomNumberGenerator.new()
	rng.seed = 77 + n
	var links: Array = c["links"]
	var where := float(links.size()) * 0.4       # it parts here, and both ends whip away from the break
	for k in links.size():
		var l: Link = links[k]
		var from := float(k) - where
		var kick := clampf(1.4 - absf(from) * 0.22, 0.25, 1.4)
		var along := (MID - (c["at"] as Vector2)).normalized()
		# (The pillar's end swings back to it; his end falls outward, beside him and not on him.)
		along = -along if from < 0.0 else -along * 0.7 + along.orthogonal() * (1.0 if k % 2 == 0 else -1.0)
		l.vel = Vector3(along.x * 26.0 * kick + rng.randf_range(-9, 9), along.y * 17.0 * kick + rng.randf_range(-6, 6), 44.0 * kick + rng.randf_range(0, 14))
		l.spin = Vector2(rng.randf_range(-7, 7), rng.randf_range(-6, 6))
		l.wait = absf(from) * 0.018
		l.falling = true
	cave._dust_at((links[int(where)] as Link).position)


# --- Freeing him ---------------------------------------------------------------------------------------

## The guardian has fallen: the view goes over to him, and his chains go one by one.
func start() -> void:
	running = 0.0
	from_view = cave.rig.global_position
	cave.rig.watch = from_view


## The cave's tick while its stage is "chains". True when the last of them is off him.
func tick(delta: float) -> bool:
	running += delta
	cave.rig.watch = from_view.lerp(MID * TILE + Vector2(0, 8), smoothstep(0.0, 1.0, minf(running / LOOK, 1.0)))
	for n in chains.size():
		var c: Dictionary = chains[n]
		var into := running - FIRST - EACH * float(n)
		if into >= 0.0 and into - delta < 0.0:
			Sounds.say(cave, "chain_dark")
		c["lit"] = clampf(1.0 - into / DARKENS, 0.0, 1.0)
		if into >= DARKENS + 0.12 and not bool(c["snapped"]):
			_snap(n)
	return running >= FIRST + EACH * float(chains.size() - 1) + DARKENS + 0.75


## He is out of them (and stays so: the band falls round his feet and the chamber's own fires take over the light).
func let_go() -> void:
	free = true
	running = 0.0
	solid_mid.queue_free()
	for c in chains:
		c["lit"] = 0.0
	Sfx.play(cave, "gate", -5.0, 1.9)
	cave._dust_at(MID * TILE)
	for k in braziers.size():
		cave._show(braziers[k], "brazier_lit")


func _process(delta: float) -> void:
	t += delta
	posts_up = move_toward(posts_up, posts_want, delta / 0.45)
	for pair in posts:
		for p in pair:
			if p.up != posts_up:
				p.up = posts_up
				p.queue_redraw()
	for n in chains.size():
		var c: Dictionary = chains[n]
		var breath := 0.93 + 0.07 * sin(t * 1.3 + float(n) * 1.1)
		var lit := float(c["lit"])
		(c["lamp"] as PointLight2D).energy = PILLAR_LIGHT * breath * lit
		(c["glow"] as Node2D).modulate.a = 0.85 * breath * lit
		# The dark runs from the pillar down to him, link by link.
		var links: Array = c["links"]
		for k in links.size():
			var u := float(k) / float(links.size())
			links[k].glow = 0.8 * breath * clampf(lit * 1.6 - (1.0 - u) * 0.6, 0.0, 1.0)
	if free:
		running += delta
		for b in band:
			b.position.y = minf(running / 0.22, 1.0) * minf(running / 0.22, 1.0) * BAND_UP * Art.PIXEL
			b.glow_on = false
			if b.z_index == 0 and running > 0.22:
				b.z_index = -1                    # it lies on the floor: everyone walks over it
				b.refresh()
		for l in brazier_lamps:
			l.energy = 0.95 * clampf(running / 0.6, 0.0, 1.0)
		lamp_mid.color = Color(0.62, 0.74, 0.86).lerp(Color(1.0, 0.76, 0.54), clampf(running / 1.2, 0.0, 1.0))
		# The view goes back to whoever is playing.
		if cave.rig.watch != Vector2.INF and running > 1.0:
			var home: Vector2 = cave.rig.players_middle()
			var u := smoothstep(0.0, 1.0, (running - 1.0) / 0.9)
			cave.rig.watch = (MID * TILE + Vector2(0, 8)).lerp(home, u) if u < 1.0 else Vector2.INF


## A post that slides up out of the floor: only what is above it shows.
class Post extends Node2D:
	var tex: Texture2D
	var foot := Vector2.ZERO
	var up := 0.0
	func _draw() -> void:
		if tex == null:
			return
		var full := foot.y
		var show := roundf(full * up)
		if show >= 1.0:
			var tall := show + (float(tex.get_height()) - full) * up
			draw_texture_rect_region(tex, Rect2(Vector2(-foot.x, -show) * 2.0 + Vector2(0, 14.0), Vector2(tex.get_width(), tall) * 2.0), Rect2(0, 0, tex.get_width(), tall))
		else:
			draw_rect(Rect2(-9, 11, 18, 5), Color(0.137, 0.137, 0.22))      # its cap, level with the floor


## One link: a place in space, a heading and a slope.
class Link extends Node2D:
	var sheet: Texture2D
	var shine: Texture2D
	var info: Dictionary
	var at := Vector3.ZERO
	var heading := 0.0
	var slope := 0.0
	var roll := 0
	var glow := 0.0:
		set(v):
			if absf(v - glow) > 0.01 or (v == 0.0 and glow != 0.0):
				glow = v
				if light != null:
					light.modulate.a = v
	var falling := false
	var vel := Vector3.ZERO
	var spin := Vector2.ZERO
	var wait := 0.0
	var light: Node2D

	func _ready() -> void:
		light = Node2D.new()
		light.material = preload("res://scripts/art.gd").unshaded()
		light.modulate.a = 0.0
		add_child(light)
		light.draw.connect(func(): _put(light, shine))

	func point(d: Vector3) -> void:
		heading = atan2(d.y, d.x)
		slope = atan2(d.z, Vector2(d.x, d.y).length())

	func settle() -> void:
		position = Vector2(at.x, at.y) * 2.0 - Vector2(0, 14.0)
		queue_redraw()
		if light != null:
			light.queue_redraw()

	func _draw() -> void:
		_put(self, sheet)

	func _put(on: Node2D, tex: Texture2D) -> void:
		if tex == null:
			return
		var cell := float(info["cell"])
		var turns := int(info["headings"])
		var a := wrapf(heading, -PI, PI)
		var b := slope
		# (From its other end it is the same link: half a turn of headings is enough.)
		if a < 0.0:
			a += PI
			b = -b
		var col := roundi(a / PI * float(turns))
		if col >= turns:
			col = 0
			b = -b
		var row := clampi(roundi((rad_to_deg(b) + 75.0) / 15.0), 0, int(info["slopes"]) - 1) + roll * int(info["slopes"])
		on.draw_texture_rect_region(tex, Rect2(Vector2(-cell, -cell - at.z * 2.0 + 14.0).round(), Vector2(cell, cell) * 2.0), Rect2(float(col) * cell, float(row) * cell, cell, cell))

	func _process(delta: float) -> void:
		if not falling:
			return
		if wait > 0.0:
			wait -= delta
			return
		vel.z -= 300.0 * delta
		at += vel * delta
		heading += spin.x * delta
		slope = wrapf(slope + spin.y * delta, -PI * 0.5, PI * 0.5)
		if at.z <= 2.0:
			at.z = 2.0
			if vel.z < -40.0:
				vel = Vector3(vel.x * 0.45, vel.y * 0.45, -vel.z * 0.28)
				spin *= 0.5
			else:
				# It lies where it fell, flat.
				falling = false
				slope = 0.0
				roll = 0
				z_index = -1
		settle()
