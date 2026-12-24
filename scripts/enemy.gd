extends CharacterBody2D

const Threat := preload("res://scripts/foes/threat.gd")
const WeaponBuild := preload("res://scripts/weapon/weapon_build.gd")
## Enemies. Set `kind` before adding to the scene:
## "slime" (chaser), "charger" (winds up and dashes), "brute" (slow and tough),
## "dummy" (training dummy: never moves, never dies).
## The cave's enemies (scripts/cave/) extend this and override _setup, _think,
## _anim and _on_hit.
##
## Being hit: the enemy freezes for a few frames (the hit "sticks"), is knocked
## back, and can't act for a moment (hit_stun). Nothing else in the game stops.

signal died(enemy)

const DamageNumber := preload("res://scripts/fx/damage_number.gd")
const Words := preload("res://scripts/fx/words.gd")
const Fx := preload("res://scripts/fx/fx.gd")
const Art := preload("res://scripts/art.gd")
const ItemArt := preload("res://scripts/highlands/item_art.gd")
const SpriteOnce := preload("res://scripts/fx/sprite_once.gd")
const Sfx := preload("res://scripts/sfx.gd")
const Sounds := preload("res://scripts/sounds.gd")
const Glow := preload("res://scripts/glow.gd")
const Warn := preload("res://scripts/fx/warn.gd")
const Sim := preload("res://scripts/sim.gd")

var kind := "slime"
var max_hp := 30.0
var hp := 30.0
var speed := 85.0
var radius := 14.0
var color := Color(0.5, 0.9, 0.4)
var contact_damage := 10.0
var knock_resist := 1.0
var dead := false
var art_set := "enemies"   # "enemies": art/enemies + anchors.json. "cave": art/cave + cave.json
var show_bar := true       # small health bar over its head once hurt
var immune := false        # can't be hurt right now (burrowed, a statue)
var elite := false         # a marked, stronger one of its kind: it always counts as the toughest (none in the game yet)
var held := false          # "Pause enemies" in the test arena: it stands still and hurts nobody, but can still be hit

var knock := Vector2.ZERO
var flash := 0.0
var flash_tint := 3.0     # how hard the sprite whites out when hit
var lift := 1.0           # sprite brightness; set above 1 for an enemy that sinks into a dark floor
var art_scale := 1.0      # its picture drawn this much bigger than the art (a Highlands elite, version 69)
var freeze := 0.0          # frozen on the frame it was hit
var hit_stun := 0.0        # can't move or attack after a hit
# A blow from a player's weapon (version 127, Darren: enemies are "annoying to fight rn with running away constantly").
# Every ordinary blow holds it at least HIT_HOLD (times its share), longer than the gap to the next blow of a combo, and
# pushes it only HIT_PUSH of the blow's knockback, so it stays in reach; the combo's finisher pushes it the whole way
# (and so ends the hold). For PRESSED after a blow it does not back away (slinger, shaman) or circle out (hound).
static var HIT_HOLD := 0.4
static var HIT_PUSH := 0.5
static var PRESSED := 1.5
static var PRESSED_PACE := 0.35   # a hound's circling pace meanwhile, against its own
var flinch := -1.0         # the share of a hit's hold it takes; below 0 worked out from knock_resist as before
var pressed := 0.0         # seconds left of PRESSED
var burn_time := 0.0
var burn_tick := 0.0
var burn_damage := 2.0
var slow_time := 0.0
var slow_amount := 0.0
var stun_time := 0.0
var blow_weight := 0       # what the hit now landing counts for against a shield (version 130): set by the player's `_hit_enemy` just before it; 0 for a rune's effect
var facing := Vector2.RIGHT
var anim_time := randf() * 2.0
var hit_anim := 99.0  # time since the last hit, while the hit animation plays
var target = null     # the player it's after: the nearest one still standing; with more than one player, threat.gd's choice
var threat := Threat.new()
var burn_by = null    # whose fire it burns with (the last to set it alight)

# Training dummy: damage log for the damage-per-second readout.
const DPS_WINDOW := 3.0
var dps_log: Array = []  # [[time_seconds, damage], ...]

# Charger state
var state := "chase"
var state_timer := 0.0
var charge_dir := Vector2.RIGHT

# Weak Point marks (the sword rune, 11 November). A marked enemy takes a big crit
# from the next sword hit on the mark. A small enemy glows all over and any sword
# hit counts. A big one (the brute, the guardian) gets a bright spot on one side
# of its body, and the swing has to reach that spot from that side.
const WEAK_BIG := 24.0          # this radius and up counts as big
static var WEAK_LIFE := 8.0          # a mark fades after this many seconds
const WEAK_SPOT := 9.0          # the spot's own radius, times the mark's size
const WEAK_SIDE := 50.0         # how far round from the spot you may stand, in degrees
const WEAK_COLOR := Color("#ffec98")
var weak_marks: Array = []      # [{by, power, size, angle, left, age}]
var weak_popped := 9.0          # seconds since a mark on it was last struck

# The role trees' words (version 45; the Game Bible, "Role trees (agreed 12 Nov)").
# CHALLENGED (the Warden's Challenge): for a few seconds it turns on the player who Challenged it, whoever is
# nearer, and its hits on that player do a quarter less (the player's own script takes the quarter off).
# OPEN (the Striker's Punish): "while they recover from a missed attack, a stun or being knocked flat". A stun is
# stun_time or a Stagger break; a missed attack is told by each enemy itself (open_for()).
var challenged_by = null        # the player who Challenged it
var challenge_left := 0.0       # seconds of the Challenge left
var challenge_rest := 0.0       # a boss: seconds before it can be Challenged again
var open_left := 0.0            # seconds it is still Open after an attack of its own that hit nobody
var exposed_left := 0.0         # seconds it is still Exposed: a Striker's crit on a boss or elite (version 53)
var last_hit_by = null          # the player whose hit last landed on it: who the kill is credited to (version 53)
static var show_open := false   # somebody playing can use an Open enemy: only then is the mark drawn
static var exposed_more := 0.15 # an Exposed enemy takes this much more from every hit (levels.gd's EXPOSE_MORE, set each tick)
const FLANK_BEHIND := 0.34      # Flank: behind is within about 70 degrees of straight behind it



## What an epic main part's element asks (version 121): does it carry a shield ("of Stone" hits it harder), does it
## fly ("of Wind")? The Scrap Brute and the bat say yes.
func carries_shield() -> bool:
	return false


func flies() -> bool:
	return false


func _ready() -> void:
	add_to_group("enemies")
	add_to_group("foes")
	_setup()
	hp = max_hp
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	collision_layer = 2
	collision_mask = 2 | 4
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = radius
	shape.shape = circle
	add_child(shape)
	# Two extra surfaces the dark never dims: warnings painted on the floor under
	# everyone, and the health bar, stars and warnings on top of the sprite.
	_ground = Node2D.new()
	_ground.material = Art.unshaded()
	_ground.z_index = -5
	add_child(_ground)
	_ground.draw.connect(func(): _draw_ground(_ground))
	_over = Node2D.new()
	_over.material = Art.unshaded()
	add_child(_over)
	_over.draw.connect(func(): _draw_over(_over))


## The numbers of the arena's three kinds: health, walking speed and what a
## touch does. They live in a table so the lab can change them while the game runs
## (scripts/lab.gd).
static var STATS := {
	"slime": {"hp": 30.0, "speed": 85.0, "damage": 10.0},
	"charger": {"hp": 22.0, "speed": 120.0, "damage": 14.0},
	"brute": {"hp": 120.0, "speed": 52.0, "damage": 20.0},
}


## Stats for this kind. Cave enemies override this.
func _setup() -> void:
	_stats()
	match kind:
		"charger":
			radius = 13.0
			color = Color(0.95, 0.45, 0.35)
		"brute":
			radius = 26.0
			color = Color(0.55, 0.45, 0.8)
			knock_resist = 0.3
		"dummy":
			max_hp = 100.0
			speed = 0.0
			radius = 18.0
			color = Color(0.7, 0.55, 0.35)
			contact_damage = 0.0
			knock_resist = 0.0
		_:
			pass


## The numbers the lab can change: health, speed and damage. Called when this
## enemy appears and again when a number is changed in the lab. Cave enemies
## override this with their own.
func _stats() -> void:
	var s: Dictionary = STATS.get(kind, {})
	if s.is_empty():
		return
	max_hp = float(s["hp"])
	speed = float(s["speed"])
	contact_damage = float(s["damage"])


## A number was changed in the lab: take the new ones, keeping the same share of
## health.
func lab_changed() -> void:
	var frac := hp / max_hp if max_hp > 0.0 else 1.0
	_stats()
	hp = max_hp * frac


## A boss: too heavy for a chain to drag (the hammer's Hook pulls its player
## towards it instead).
const BOSSES := ["guardian", "rattlecrown", "wyrm"]

func is_boss() -> bool:
	return kind in BOSSES


## The "toughest enemy" rule (Darren, 19 November), for every rune and thread that
## picks the toughest: of the enemies within `reach` of `from` (to their edge) it
## is the one with the most health left, but an elite in reach always counts as
## tougher than one that is not. Two alike: the nearer one. null with nobody in
## reach. skip: instance ids to leave out. Enemies that can't be hurt right now
## (burrowed, a statue) are never picked.
static func toughest(enemies: Array, from: Vector2, reach: float, skip: Dictionary = {}):
	var best = null
	for e in enemies:
		if not is_instance_valid(e) or e.dead or e.immune or skip.has(e.get_instance_id()):
			continue
		var d: float = e.global_position.distance_to(from)
		if d - float(e.radius) > reach:
			continue
		if best == null or tougher(e, d, best, best.global_position.distance_to(from)):
			best = e
	return best


## Is `a` (this far away) tougher than `b` (that far away)?
static func tougher(a, a_far: float, b, b_far: float) -> bool:
	if a.elite != b.elite:
		return a.elite
	if not is_equal_approx(float(a.hp), float(b.hp)):
		return float(a.hp) > float(b.hp)
	return a_far < b_far


## Is it in the middle of a wind-up or a blow? Then it does not turn to another player (threat.gd).
func mid_blow() -> bool:
	var m = get("mode")
	return not (state if m == null else str(m)) in Threat.FREE


## Above 0: it goes for the back line, the player furthest off within this many world units (a slinger, a bat, a hound
## in three). 0: for whoever threat.gd's list says.
func back_line() -> float:
	return 0.0


## Everyone still standing.
func players() -> Array:
	var out: Array = []
	for p in get_tree().get_nodes_in_group("player"):
		if is_instance_valid(p) and not p.is_down:
			out.append(p)
	return out


func nearest_player():
	var best = null
	var best_d := INF
	for p in players():
		var d: float = p.global_position.distance_squared_to(global_position)
		if d < best_d:
			best_d = d
			best = p
	return best


func _physics_process(delta: float) -> void:
	if dead:
		return
	_tick_marks(delta)
	_tick_stagger(delta)
	flash = maxf(flash - delta, 0.0)
	hit_anim += delta
	if freeze > 0.0:
		freeze -= delta
		return
	slow_time = maxf(slow_time - delta, 0.0)
	stun_time = maxf(stun_time - delta, 0.0)
	hit_stun = maxf(hit_stun - delta, 0.0)
	pressed = maxf(pressed - delta, 0.0)
	challenge_left = maxf(challenge_left - delta, 0.0)
	challenge_rest = maxf(challenge_rest - delta, 0.0)
	open_left = maxf(open_left - delta, 0.0)
	exposed_left = maxf(exposed_left - delta, 0.0)
	_update_burn(delta)
	if kind == "dummy":
		return

	target = threat.choose(self, delta)
	# Challenged: it is after whoever Challenged it, while they are standing.
	if challenge_left > 0.0:
		if is_instance_valid(challenged_by) and not challenged_by.is_down:
			target = challenged_by
		else:
			challenge_left = 0.0
	var desired := Vector2.ZERO
	if stun_time <= 0.0 and hit_stun <= 0.0 and not held:
		desired = _think(delta)
	if slow_time > 0.0:
		desired *= 1.0 - slow_amount
	if knock.length() > 60.0:
		desired *= 0.2
	knock = knock.move_toward(Vector2.ZERO, 1300.0 * delta)
	velocity = desired + knock
	move_and_slide()


## What it wants to do this tick: returns the velocity it wants. Not called while
## it's stunned or reeling from a hit.
func _think(delta: float) -> Vector2:
	if target == null:
		return Vector2.ZERO
	var to_p: Vector2 = target.global_position - global_position
	if to_p.length() > 0.01:
		facing = to_p.normalized()
	touch_damage()
	if kind == "charger":
		return _charger_ai(to_p, delta)
	return facing * speed


## Hurts any player it's touching.
func touch_damage(amount := -1.0, extra_reach := 0.0) -> bool:
	var dmg := contact_damage if amount < 0.0 else amount
	if dmg <= 0.0:
		return false
	var any := false
	for p in players():
		if p.global_position.distance_to(global_position) < radius + 16.0 + 2.0 + extra_reach and p.can_be_hit(self):
			p.take_damage(dmg, global_position, self)
			any = true
	return any


## A Warden's finisher Challenges it: for `time` seconds it is after that player. A boss turns for its shorter
## time and then cannot be Challenged again for `rest` seconds. Returns false if it could not be Challenged.
func challenge(by, time: float, rest := 0.0, say := true) -> bool:
	if dead or kind == "dummy" or time <= 0.0:
		return false
	if is_boss():
		if challenge_rest > 0.0:
			return false
		challenge_rest = time + rest
	var fresh: bool = challenge_left <= 0.0 or challenged_by != by
	challenged_by = by
	challenge_left = time
	threat.taunted(self, by)
	if fresh and say:
		_word("CHALLENGED", Color("#e8e4bc"))
	return true


## Its own attack has just ended without hitting anybody: it is Open while it recovers, for this long.
func open_for(time: float) -> void:
	if not dead:
		open_left = maxf(open_left, time)


## A Striker's crit on a boss or an elite leaves it Exposed for this long (Expose: everyone's hits on it do more). A
## second Striker's Expose only starts the time again: two never stack.
func expose(time: float) -> void:
	if not dead and kind != "dummy":
		exposed_left = maxf(exposed_left, time)


## Is this place behind it (Flank, version 53)? Behind is the side its back is drawn on: within about 70 degrees of
## straight behind, as the player sees it.
func behind(at: Vector2) -> bool:
	var to := at - global_position
	if dead or kind == "dummy" or to.length() < 1.0:
		return false
	return to.normalized().dot(drawn_back()) > FLANK_BEHIND


## Which way its back is drawn. An enemy is drawn facing left or right, its back to the other side (a goblin that has
## turned its back on the camera, version 89, has it down the screen: foe.gd).
func drawn_back() -> Vector2:
	return Vector2.RIGHT if _flip("idle") else Vector2.LEFT


## How `anim` is shown just now: [the strip of its book, is it mirrored, where its feet are in a frame]. Most enemies
## have the one view (a goblin seen from behind, version 89, shows its `<anim>_back` strip: foe.gd).
func _shown(anim: String, info: Dictionary) -> Array:
	var o: Array = info["origin_feet"]
	return [anim, _flip(anim), Vector2(o[0], o[1])]


## Open: recovering from a missed attack, stunned, or reeling from a Stagger break.
func is_open() -> bool:
	return not dead and kind != "dummy" and (open_left > 0.0 or stun_time > 0.0 or staggered > 0.0)


## A word over its head (CHALLENGED). It keeps clear of the other words on the screen (scripts/fx/words.gd). Only with
## the lab's switch on since version 114 (`Words.SHOWN`).
func _word(word: String, col: Color) -> void:
	if Words.SHOWN <= 0:
		return
	var n := DamageNumber.new()
	n.text = word
	n.color = col
	get_parent().add_child(n)
	n.global_position = global_position + Vector2(0, _head_y() - 4.0)


func _charger_ai(to_p: Vector2, delta: float) -> Vector2:
	state_timer -= delta
	match state:
		"chase":
			if to_p.length() < 240.0 and state_timer <= 0.0:
				state = "windup"
				state_timer = 0.55
				return Vector2.ZERO
			return to_p.normalized() * speed
		"windup":
			charge_dir = to_p.normalized()
			if state_timer <= 0.0:
				state = "charge"
				state_timer = 0.35
			return Vector2.ZERO
		"charge":
			if state_timer <= 0.0:
				state = "rest"
				state_timer = 0.7
			return charge_dir * 560.0
		"rest":
			if state_timer <= 0.0:
				state = "chase"
				state_timer = 0.5
			return Vector2.ZERO
	return Vector2.ZERO


func _update_burn(delta: float) -> void:
	if burn_time <= 0.0:
		return
	burn_time -= delta
	burn_tick -= delta
	if burn_tick <= 0.0:
		burn_tick = 0.5
		Threat.dealer = burn_by
		_apply_damage(burn_damage, false, WeaponBuild.ELEMENT_COLORS["fire"])


# --- Weak Point marks -----------------------------------------------------------

func weak_big() -> bool:
	return radius >= WEAK_BIG


## Marks this enemy. by: the player's index. angle: where on its body the spot
## sits (big enemies only), as a direction from its centre.
func add_weak_mark(by: int, power: float, size: float, angle: float) -> Dictionary:
	var m := {"by": by, "power": power, "size": size, "angle": angle, "left": WEAK_LIFE, "age": 0.0}
	weak_marks.append(m)
	return m


## Where a mark's spot is on the ground, relative to this enemy (the hit test).
func weak_spot(m: Dictionary) -> Vector2:
	return Vector2.RIGHT.rotated(float(m["angle"])) * radius * 0.75


## Can a sword swing from `from` (a world position) reach this mark? swing is the
## swing's shape: {shape, dir, reach, half_arc, width}. A small enemy's mark is
## its whole body. A big one's is the spot, and you must be on the spot's side.
func weak_reached(m: Dictionary, from: Vector2, swing: Dictionary) -> bool:
	if not weak_big():
		return true
	var size := float(m["size"])
	var spot := weak_spot(m)
	var to_player := from - global_position
	var side := deg_to_rad(WEAK_SIDE * (1.5 if size > 1.0 else 1.0))
	if to_player.length() > 0.5 and absf(spot.angle_to(to_player)) > side:
		return false
	var rel := global_position + spot - from
	var r := WEAK_SPOT * size + 6.0
	var dir: Vector2 = swing.get("dir", Vector2.RIGHT)
	var reach := float(swing.get("reach", 0.0))
	match str(swing.get("shape", "arc")):
		"line":
			return rel.dot(dir) > -r and rel.dot(dir) <= reach + r and absf(rel.dot(dir.orthogonal())) <= float(swing.get("width", 16.0)) + r
		"circle":
			return rel.length() <= reach + r
	return rel.length() <= reach + r and absf(dir.angle_to(rel)) <= float(swing.get("half_arc", 1.0)) + 0.15


## Takes the first mark that this swing reaches off the enemy and returns it
## (empty if none): the hit that follows is the crit.
func pop_weak_mark(from: Vector2, swing: Dictionary) -> Dictionary:
	for m in weak_marks:
		if weak_reached(m, from, swing):
			weak_marks.erase(m)
			weak_popped = 0.0
			return m
	return {}


func _tick_marks(delta: float) -> void:
	weak_popped += delta
	for m in weak_marks.duplicate():
		m["left"] = float(m["left"]) - delta
		m["age"] = float(m["age"]) + delta
		if float(m["left"]) <= 0.0:
			weak_marks.erase(m)


var _mark_body: Node2D     # the whole-body glow (small enemies)
var _mark_spots: Node2D    # the spots (big enemies)

func _update_marks() -> void:
	if weak_marks.is_empty() and _mark_body == null:
		return
	if _mark_body == null:
		_mark_body = Node2D.new()
		var mat := ShaderMaterial.new()
		mat.shader = load("res://shaders/mark_glow.gdshader")
		mat.set_shader_parameter("tint", WEAK_COLOR)
		_mark_body.material = mat
		add_child(_mark_body)
		_mark_body.draw.connect(_draw_mark_body)
		_mark_spots = Node2D.new()
		var add := CanvasItemMaterial.new()
		add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		add.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
		_mark_spots.material = add
		add_child(_mark_spots)
		_mark_spots.draw.connect(_draw_mark_spots)
	_mark_body.queue_redraw()
	_mark_spots.queue_redraw()


func _draw_mark_body() -> void:
	if weak_marks.is_empty() or weak_big() or dead:
		return
	var sp := _sprite()
	# A slow pulse; in its last second and a half the mark flickers before it goes.
	var m: Dictionary = weak_marks[0]
	var pulse := 0.75 + 0.25 * sin(float(m["age"]) * 9.0)
	if float(m["left"]) < 1.5 and int(float(m["left"]) * 10.0) % 2 == 0:
		pulse *= 0.35
	if not sp.is_empty():
		Art.draw_strip(_mark_body, sp["tex"], sp["frames"], sp["frame"], _feet(), sp["origin"], sp["flip"], Color(1, 1, 1, pulse), art_px())


## Where a spot is drawn: on the body, which stands taller than its footprint.
func weak_spot_drawn(m: Dictionary) -> Vector2:
	var middle := (_feet().y + _head_y()) * 0.5
	var s := weak_spot(m)
	return Vector2(s.x, middle + s.y * 0.6)


func _draw_mark_spots() -> void:
	if dead or weak_marks.is_empty():
		return
	if not weak_big():
		# No picture to light up (a stand-in shape): a ring round it instead.
		if _sprite().is_empty():
			_mark_spots.draw_arc(Vector2.ZERO, radius + 4.0, 0.0, TAU, 24, WEAK_COLOR, 2.0)
		return
	var info := Art.piece("weak_mark")
	var n := int(info.get("frames", 6))
	for m in weak_marks:
		var at := weak_spot_drawn(m)
		var fading := float(m["left"]) < 1.5 and int(float(m["left"]) * 10.0) % 2 == 0
		var tint := Color(1, 1, 1, 0.35 if fading else 1.0)
		var px := Art.PIXEL * (1.5 if float(m["size"]) > 1.0 else 1.0)
		if not Art.draw_piece(_mark_spots, "weak_mark", int(float(m["age"]) * float(info.get("fps", 10))) % maxi(n, 1), at, 0.0, false, tint, px):
			_mark_spots.draw_circle(at, WEAK_SPOT * float(m["size"]), Color(WEAK_COLOR, tint.a))


## A hit from the player. num_color colours the damage number (by element).
## stun: how long it can't act afterwards. freeze_time: the hit-frame freeze.
func take_hit(dmg: float, dir: Vector2, knockback: float, crit: bool, num_color: Color, stun := 0.0, freeze_time := 0.0) -> void:
	if dead or immune:
		return
	flash = maxf(0.1, freeze_time + 0.05)
	hit_anim = 0.0
	knock = dir * knockback * knock_resist
	hit_stun = maxf(hit_stun, stun * (flinch if flinch >= 0.0 else minf(knock_resist * 1.5, 1.0)))
	freeze = maxf(freeze, freeze_time)
	_on_hit()
	# Exposed (a Striker's Expose): every hit on it does more, whoever's.
	_apply_damage(dmg * (1.0 + exposed_more if exposed_left > 0.0 else 1.0), crit, num_color)


## Called on every hit that lands. A good hit interrupts a charger's wind-up.
func _on_hit() -> void:
	if kind == "charger" and state == "windup":
		state = "rest"
		state_timer = 0.6


func apply_burn(damage_per_tick: float, duration: float) -> void:
	burn_damage = maxf(burn_damage if burn_time > 0.0 else 0.0, damage_per_tick)
	burn_time = maxf(burn_time, duration)
	burn_by = Threat.dealer


func apply_slow(amount: float, duration: float) -> void:
	slow_amount = amount
	slow_time = maxf(slow_time, duration)


func apply_stun(duration: float) -> void:
	if kind == "dummy" or knock_resist <= 0.0:
		return
	stun_time = maxf(stun_time, duration)


# Stagger (the hammer's passive rune, 15 November): a hammer's swings fill a meter
# on the enemy. Full, it breaks: a heavy blow and a long stun (player.gd,
# _add_stagger). The meter is the enemy's own, so two hammers fill it together.
static var STAGGER_FULL := 4.0       # in swings (a slam counts as strong as it hits: 1.1 since Darren's lab, version 57)
static var STAGGER_HOLD := 3.0       # seconds without a hit before it starts to empty...
static var STAGGER_DRAIN := 2.0      # ...this fast, in swings a second
var stagger := 0.0              # the meter, 0 to STAGGER_FULL
var stagger_idle := 0.0         # seconds since it was last added to
var staggered := 0.0            # seconds of a break's stun left; the meter stays empty meanwhile


## Adds to the meter. True when that fills it: the caller then breaks it.
func add_stagger(points: float) -> bool:
	if dead or immune or staggered > 0.0 or points <= 0.0:
		return false
	stagger_idle = 0.0
	stagger = minf(stagger + points, STAGGER_FULL)
	return stagger >= STAGGER_FULL - 0.001


## The meter breaks: it empties, and the enemy is stunned for `time` seconds.
## (What nothing stuns, like the forge guardian, only takes the blow.)
func stagger_break(time: float) -> void:
	stagger = 0.0
	stagger_idle = 0.0
	apply_stun(time)
	if stun_time > 0.0 or kind == "dummy":
		staggered = maxf(staggered, time)


func _tick_stagger(delta: float) -> void:
	staggered = maxf(staggered - delta, 0.0)
	if stagger > 0.0:
		stagger_idle += delta
		if stagger_idle > STAGGER_HOLD:
			stagger = maxf(stagger - STAGGER_DRAIN * delta, 0.0)


func _apply_damage(dmg: float, crit: bool, num_color: Color) -> void:
	threat.hurt(self, minf(dmg, hp))
	hp -= dmg
	var n := DamageNumber.new()
	n.text = str(roundi(dmg)) + ("!" if crit else "")
	n.color = num_color
	n.crit = crit
	get_parent().add_child(n)
	n.global_position = global_position + Vector2(randf_range(-8, 8), -radius - 6.0)
	if kind == "dummy":
		dps_log.append([Time.get_ticks_msec() / 1000.0, dmg])
		if hp <= 0.0:
			hp = max_hp
		return
	if hp <= 0.0:
		_die()


## Damage per second over the last few seconds (training dummy).
func current_dps() -> float:
	var now := Time.get_ticks_msec() / 1000.0
	while not dps_log.is_empty() and now - float(dps_log[0][0]) > DPS_WINDOW:
		dps_log.pop_front()
	if dps_log.is_empty():
		return 0.0
	var total := 0.0
	for entry in dps_log:
		total += float(entry[1])
	var span := clampf(now - float(dps_log[0][0]), 1.0, DPS_WINDOW)
	return total / span


func _die() -> void:
	dead = true
	_death_burst()
	var info := _art_info()
	if info.get("strips", {}).has("death") and _art_tex("death") != null:
		# (It falls the way it is seen: a goblin with its back to the camera falls in its back view.)
		var seen := _shown("death", info)
		var fall := str(seen[0])
		var splat := SpriteOnce.new()
		splat.texture = _art_tex(fall)
		splat.glow_texture = _art_tex(fall + "_glow")
		splat.frames = int(info["strips"][fall]["frames"])
		splat.fps = float(info["strips"][fall]["fps"])
		# Version 118: each frame its own time, the last (lying) frame held a moment, fading; and at the enemy's own
		# pixel size (the new look's goblins are 0.8 world units a pixel times an elite's growth, not Art.PIXEL).
		splat.ms = info["strips"][fall].get("ms", [])
		splat.hold = float(info["strips"][fall].get("hold", 0.0))
		splat.size = art_px() / Art.PIXEL
		splat.origin = seen[2]
		splat.feet = _feet()
		splat.flip = bool(seen[1])
		splat.z_index = 0
		get_parent().add_child(splat)
		splat.global_position = global_position
	_death_sound()
	died.emit(self)
	queue_free()


## (An enemy with a voice of its own has that instead: foe.gd.)
func _death_sound() -> void:
	Sfx.play(self, "squish", -9.0)


## What bursts out of it as it dies. The forge's bronze creatures go back to green: a verdigris ring and bronze
## flakes. (The Highlands' goblins and hounds are flesh and blood, and have their own: scripts/foes/foe.gd.)
func _death_burst() -> void:
	if Art.play_piece(self, "death_burst", global_position, 0.0, clampf(radius / 14.0, 0.8, 2.0)) == null:
		var b := Fx.new()
		b.kind = "burst"
		b.radius = radius * 1.6
		b.color = color
		b.life = 0.25
		get_parent().add_child(b)
		b.global_position = global_position


func _process(delta: float) -> void:
	if freeze <= 0.0 and not held:
		anim_time += delta
	_redraw()


## Everything this enemy draws: the sprite, its glow, and the two bright surfaces.
func _redraw() -> void:
	queue_redraw()
	_ground.queue_redraw()
	_over.queue_redraw()
	_update_glow()
	_update_marks()


# --- Drawing ------------------------------------------------------------------

func _art_info() -> Dictionary:
	if art_set == "cave":
		return Art.json("cave/cave.json").get("enemies", {}).get(kind, {})
	return Art.anchors().get("enemies", {}).get(kind, {})


func _art_tex(anim: String) -> Texture2D:
	if anim == "":
		return Art.texture("%s/%s.png" % [art_set, kind])
	return Art.texture("%s/%s_%s.png" % [art_set, kind, anim])


func _feet() -> Vector2:
	return Vector2(0, radius * 0.7)


## How big one pixel of its picture is drawn, in world units.
func art_px() -> float:
	return float(_art_info().get("px", Art.PIXEL)) * art_scale   # (the new look's pictures are 0.8: version 115)


## Sprites are drawn facing right and mirrored to look left. Front views say no.
func _flip(_anim: String) -> bool:
	return facing.x < 0.0


## The strip and frame to show right now: {tex, glow, frames, frame, origin, flip, anim, shown (the strip drawn: anim,
## or a view of it)}, or empty when this enemy has no sprite.
func _sprite() -> Dictionary:
	var info := _art_info()
	if info.is_empty() or not info.has("strips"):
		return {}
	var a := _anim()
	var anim: String = a[0]
	var strip: Dictionary = info["strips"].get(anim, {})
	if strip.is_empty():
		strip = Art.piece("%s_%s" % [kind, anim])   # strips drawn later live in art/gaps.json
	if strip.is_empty():
		anim = "idle"
		strip = info["strips"].get(anim, {})
	# Which view of it is seen (version 89): that view's strip, mirrored and stood its own way.
	var seen := _shown(anim, info)
	var shown := str(seen[0])
	if shown != anim and info["strips"].has(shown):
		strip = info["strips"][shown]
	else:
		shown = anim
	var tex := _art_tex(shown)
	var glow := _art_tex(shown + "_glow")
	if tex == null:
		tex = _art_tex("")
		glow = _art_tex("glow")
	if tex == null or strip.is_empty():
		return {}
	var frame := Art.strip_frame(strip, float(a[1]), bool(a[2]))
	return {"tex": tex, "glow": glow, "frames": int(strip["frames"]), "frame": frame, "origin": seen[2], "flip": bool(seen[1]), "anim": anim, "shown": shown}


var _sprite_kept := {}
var _sprite_at := -1       # the frame it was worked out in

## `_sprite()`, worked out once a frame: the glow, an elite's rim and the body are drawn from the same one.
func _sprite_now() -> Dictionary:
	var now := Engine.get_process_frames()
	if _sprite_at != now:
		_sprite_at = now
		_sprite_kept = _sprite()
	return _sprite_kept


var _glow: Node2D

## Eyes, embers and runes on the sprite stay bright in the dark (see glow.gd).
func _update_glow() -> void:
	_sprite_at = -1
	var sp := _sprite_now()
	var tex: Texture2D = sp.get("glow")
	if tex == null and _glow == null:
		return
	if _glow == null:
		_glow = Glow.new()
		add_child(_glow)
	if tex == null or flash > 0.0 or held:   # held: its eyes and embers go out
		_glow.put(null)
	else:
		_glow.put(tex, sp["frames"], sp["frame"], _feet(), sp["origin"], sp["flip"], art_px())


## Which strip to show: [name, seconds into it, loops].
func _anim() -> Array:
	var strips: Dictionary = _art_info().get("strips", {})
	var hit_strip: Dictionary = strips.get("hit", {})
	if not hit_strip.is_empty() and hit_anim < float(hit_strip["frames"]) / float(hit_strip["fps"]):
		return ["hit", hit_anim, false]
	if kind == "charger" and state == "windup":
		return ["windup", anim_time, true]
	if velocity.length() > 15.0 and strips.has("move"):
		return ["move", anim_time, true]
	return ["idle", anim_time, true]


func _draw_shadow() -> void:
	var size := "s" if radius <= 14.0 else ("m" if radius <= 20.0 else ("l" if radius <= 30.0 else "xl"))
	if Art.draw_piece(self, "shadow_" + size, 0, _feet()):
		return
	draw_set_transform(_feet(), 0.0, Vector2(1.0, 0.4))
	draw_circle(Vector2.ZERO, radius * 1.1, Color(0, 0, 0, 0.3))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


var _over: Node2D      # on top of the sprite, never dimmed
var _ground: Node2D    # on the floor under everyone, never dimmed

## Held still by "Pause enemies": dull and cold, like the bronze it was.
const HELD_TINT := Color(0.60, 0.68, 0.78)

## How far a charger's dash carries it (its speed times its dash time).
const CHARGE_REACH := 560.0 * 0.35


## Warnings on the floor. The horned crab shows the lane it is about to dash down.
func _draw_ground(ci: CanvasItem) -> void:
	if kind == "charger" and state == "windup" and not held:
		Warn.lane(ci, "thin", state_timer < 0.15, Vector2.ZERO, charge_dir, CHARGE_REACH + radius, anim_time)


static var _tops: Dictionary = {}

## The name its pictures go by (an elite of the Highlands has its own).
func _art_key() -> String:
	return "%s/%s" % [art_set, kind]


## How high the top of its picture is above this node (world units, negative is up),
## so the bar and the stars sit over the head whatever its size.
func _head_y() -> float:
	var info := _art_info()
	var tex := _art_tex("idle")
	if tex == null or not info.has("origin_feet"):
		return -radius
	var key := _art_key()
	if not _tops.has(key):
		var top := 0.0
		var img := tex.get_image()
		if img != null and not img.is_empty():
			if img.is_compressed():
				img.decompress()
			top = float(img.get_used_rect().position.y)
		_tops[key] = top
	var o: Array = info["origin_feet"]
	return minf(_feet().y - (float(o[1]) - float(_tops[key])) * art_px(), -radius)


## Is it reeling with stars round its head?
func _starry() -> bool:
	return stun_time > 0.0 or staggered > 0.0


## Stars and the health bar, above the head.
func _draw_over(ci: CanvasItem) -> void:
	if _starry():
		# (A Stagger break has its own stars, in the rune's colour.)
		var which := "stagger_stars" if staggered > 0.0 and Art.piece_texture("stagger_stars") != null else "stun_stars"
		var stars := Art.piece(which)
		var n := int(stars.get("frames", 6))
		if not Art.draw_piece(ci, which, int(Time.get_ticks_msec() / 1000.0 * float(stars.get("fps", 10))) % maxi(n, 1), Vector2(0, _head_y() - 10.0)):
			for i in 3:
				var ang := Time.get_ticks_msec() / 150.0 + i * TAU / 3.0
				ci.draw_circle(Vector2(cos(ang), sin(ang) * 0.4) * radius * 0.8 + Vector2(0, -radius - 6.0), 2.5, Color(1.0, 0.95, 0.5))
	var bar := show_bar and hp < max_hp and kind != "dummy" and not dead
	if bar:
		_draw_bar(ci)
	if stagger > 0.0 and not dead:
		_draw_stagger(ci)
	if held and not dead:
		_draw_held_mark(ci, _bar_y() - 4.0 if bar else _head_y() - 6.0)
	if not dead and (challenge_left > 0.0 or (show_open and is_open()) or exposed_left > 0.0):
		_draw_role_marks(ci, _bar_y() - 3.0 if (bar or stagger > 0.0) else _head_y() - 5.0 - (22.0 if _starry() else 0.0))


## The role trees' marks over its head, their bottom edge at y (the Art builder's first drafts, art/roles/):
## CHALLENGED is a ring in the scarf colour of the player it has turned on (the picture is white and grey, and takes
## that colour here); OPEN is a guard cut in two. An enemy that is both wears the cut guard above the ring. The ring
## blinks in its last half second, as a mark about to go does. If a picture is missing, a plain mark is drawn in
## its place.
func _draw_role_marks(ci: CanvasItem, y: float) -> void:
	var px := Art.PIXEL
	var dark := Color("#19142a")
	var now := Time.get_ticks_msec() / 1000.0
	var open := show_open and is_open()
	var ring := challenge_left > 0.0
	if ring and not (challenge_left < 0.5 and int(challenge_left * 12.0) % 2 == 0):
		var who: Color = Art.PLAYER_COLORS[int(challenged_by.index) % Art.PLAYER_COLORS.size()] if is_instance_valid(challenged_by) else Color("#e8e4bc")
		if ItemArt.draw(ci, "challenged", Vector2(0, y) - ItemArt.origin("challenged") * px, px, who, int(now * 6.0)) == Vector2.ZERO:
			ci.draw_rect(Rect2(-4.0 * px, y - 9.0 * px, 8.0 * px, 7.0 * px), dark)
			ci.draw_rect(Rect2(-3.0 * px, y - 8.0 * px, 6.0 * px, 5.0 * px), who)
	if open:
		var lift := 9.0 * px if ring else 0.0
		if ItemArt.draw(ci, "open", Vector2(0, y - lift) - ItemArt.origin("open") * px, px, Color.WHITE, int(now * 10.0)) == Vector2.ZERO:
			for row in 4:
				var half := float(3 - row)
				ci.draw_rect(Rect2(-(half + 2.0) * px, y - lift - float(6 - row) * px - px, (half * 2.0 + 4.0) * px, 3.0 * px), dark)
			for row in 4:
				var half := float(3 - row)
				ci.draw_rect(Rect2(-(half + 1.0) * px, y - lift - float(6 - row) * px, px * 2.0, px), Color("#fff0b4"))
				ci.draw_rect(Rect2((half - 1.0) * px, y - lift - float(6 - row) * px, px * 2.0, px), Color("#fff0b4"))
	# EXPOSED (version 53): four bone brackets above the others (the Art builder's "exposed"; a cracked plate is drawn
	# in its place if the picture is missing). It blinks in its last half second.
	if exposed_left > 0.0 and not (exposed_left < 0.5 and int(exposed_left * 12.0) % 2 == 0):
		var open_tall := maxf(ItemArt.size("open").y - 2.0, 8.0)
		var up := y - (9.0 * px if ring else 0.0) - (open_tall * px if open else 0.0)
		if ItemArt.draw(ci, "exposed", Vector2(0, up) - ItemArt.origin("exposed") * px, px, Color.WHITE, int(now * 6.0)) == Vector2.ZERO:
			var bone := Color("#e8e4bc")
			ci.draw_rect(Rect2(-4.0 * px, up - 8.0 * px, 8.0 * px, 8.0 * px), dark)
			ci.draw_rect(Rect2(-3.0 * px, up - 7.0 * px, 6.0 * px, 6.0 * px), bone)
			for k in 3:
				ci.draw_rect(Rect2(float(k - 1) * px, up - float(6 - k * 2) * px, px, px * 2.0), dark)


## The "paused" mark over a held enemy: two small bars, its bottom edge at y.
func _draw_held_mark(ci: CanvasItem, y: float) -> void:
	var px := Art.PIXEL
	for x in [-3.0, 1.0]:
		ci.draw_rect(Rect2((x - 1.0) * px, y - 7.0 * px, 4.0 * px, 7.0 * px), Color("#19142a"))
		ci.draw_rect(Rect2(x * px, y - 6.0 * px, 2.0 * px, 5.0 * px), Color("#ffc850"))


## Where the top of the health bar is (the stars circle between the head and the bar).
func _bar_y() -> float:
	return _head_y() - 18.0 - (22.0 if _starry() else 0.0)


## The Stagger meter, right under where the health bar is.
func _draw_stagger(ci: CanvasItem) -> void:
	var frac := clampf(stagger / STAGGER_FULL, 0.0, 1.0)
	var frame := Art.texture("hud/stagger_frame.png")
	var fill := Art.texture("hud/stagger_fill.png")
	var at := Vector2(-13.0 * Art.PIXEL, _bar_y() + 5.0 * Art.PIXEL)
	if frame == null or fill == null:
		ci.draw_rect(Rect2(at, Vector2(26.0, 3.0) * Art.PIXEL), Color(0, 0, 0, 0.6))
		ci.draw_rect(Rect2(at + Vector2(2, 1) * Art.PIXEL, Vector2(22.0 * frac, 1.0) * Art.PIXEL), Color("#e0e2d0"))
		return
	ci.draw_set_transform(at, 0.0, Vector2(Art.PIXEL, Art.PIXEL))
	ci.draw_texture(frame, Vector2.ZERO)
	var fw := roundf(22.0 * frac)
	if fw > 0.0:
		ci.draw_texture_rect_region(fill, Rect2(2, 1, fw, 2), Rect2(0, 0, fw, 2))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_bar(ci: CanvasItem) -> void:
	var frac := clampf(hp / max_hp, 0.0, 1.0)
	var fill := Art.piece_texture("enemy_bar_fill")
	# In art pixels: the frame is a nine-patch with a 2 px edge, the fill sits 2 in and 1 down.
	var w := clampf(roundf(radius * 1.2), 14.0, 40.0)
	var at := Vector2(-w, _bar_y())
	ci.draw_set_transform(at, 0.0, Vector2(Art.PIXEL, Art.PIXEL))
	if fill != null and Art.draw_nine(ci, "hud/enemy_bar_frame.png", Rect2(0, 0, w, 5), 2):
		var fw := roundf((w - 4.0) * frac)
		if fw > 0.0:
			ci.draw_texture_rect_region(fill, Rect2(2, 1, fw, 3), Rect2(0, 0, 22.0 * frac, 3))
		ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		return
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var ww := radius * 2.0
	ci.draw_rect(Rect2(-ww * 0.5, -radius - 10.0, ww, 4.0), Color(0, 0, 0, 0.6))
	ci.draw_rect(Rect2(-ww * 0.5, -radius - 10.0, ww * frac, 4.0), Color(0.9, 0.25, 0.25))


func _draw() -> void:
	var c := color
	if held:
		c = c.darkened(0.45)
	if burn_time > 0.0:
		c = c.lerp(WeaponBuild.ELEMENT_COLORS["fire"], 0.45)
	elif slow_time > 0.0:
		c = c.lerp(WeaponBuild.ELEMENT_COLORS["water"], 0.4)
	if flash > 0.0:
		c = Color.WHITE

	_draw_shadow()
	var sp := _sprite_now()
	if sp.is_empty():
		_draw_shape(c)
	else:
		var tint := Color(lift, lift, lift)
		if flash > 0.0:
			tint = Color(flash_tint, flash_tint, flash_tint)
		elif burn_time > 0.0:
			tint *= Color(1.0, 0.7, 0.55)
		elif slow_time > 0.0:
			tint *= Color(0.65, 0.8, 1.0)
		elif held:
			tint *= HELD_TINT
		Art.draw_strip(self, sp["tex"], sp["frames"], sp["frame"], _feet(), sp["origin"], sp["flip"], tint, art_px())

	if kind == "dummy":
		var dps := current_dps()
		if dps > 0.0:
			var font := Art.font(Art.TEXT_SMALL)
			var label := "DPS %.1f" % dps
			draw_string_outline(font, Vector2(-60, -radius - 14.0), label, HORIZONTAL_ALIGNMENT_CENTER, 120, Art.TEXT_SMALL_SIZE * 2, 8, Color(0.06, 0.04, 0.09))
			draw_string(font, Vector2(-60, -radius - 14.0), label, HORIZONTAL_ALIGNMENT_CENTER, 120, Art.TEXT_SMALL_SIZE * 2, Color("#ffc850"))


## Stand-in shapes until the enemy sprites land.
func _draw_shape(c: Color) -> void:
	match kind:
		"charger":
			var tip := facing * (radius + 6.0)
			var side := facing.orthogonal() * radius
			draw_colored_polygon(PackedVector2Array([tip, -facing * radius + side, -facing * radius - side]), c)
			if state == "windup":
				var pulse := 0.5 + 0.5 * sin(state_timer * 40.0)
				draw_line(Vector2.ZERO, charge_dir * 200.0, Color(1, 0.2, 0.2, 0.3 + 0.4 * pulse), 4.0)
		"dummy":
			draw_circle(Vector2.ZERO, radius, c)
			draw_line(Vector2(-radius, 0), Vector2(radius, 0), c.darkened(0.4), 3.0)
			draw_line(Vector2(0, -radius), Vector2(0, radius), c.darkened(0.4), 3.0)
		_:
			draw_circle(Vector2.ZERO, radius, c)
			draw_arc(Vector2.ZERO, radius, 0.0, TAU, 28, c.darkened(0.4), 2.5)
			draw_circle(facing * radius * 0.45, radius * 0.18, Color(0.1, 0.1, 0.1))
