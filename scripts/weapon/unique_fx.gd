extends RefCounted
## What the Highlands' four unique weapon parts do (the Game Bible, Weapons: Parts, rarity and loot, "Zone uniques";
## Darren's, 8 to 14 December). One of these belongs to each player (player.gd `unique_fx`), which tells it what happens:
##
##  - FAULTLINE BLADE, Rock Shower: every swing calls a shower of small and big burning rocks down out of the sky, at a
##    slant, to where you aim (sky_rock.gd; Darren, 29 December: "look at starfury from terraria thats what i want but
##    with rocks maybe burning as they come down and go cool when they hit the ground"; 30 December: "make it shower smal
##    and big ones for small damage"). Each does a little; all of them together are worth about half a swing. They set
##    off no rune and hurt nobody but enemies.
##  - CAIRN HEAD: while Bulwark is up, what it blocks goes back at whoever dealt it: half, and a fifth for a
##    boss or a mini boss.
##  - CLIFFSTONE LIMBS: Volley fires boulders: a shorter way, a wide splash and a hard shove. The threads on Volley work
##    as ever (Wider sends more, Split splits each into three stones).
##  - GEODE CRYSTAL: under 30% mana a small stone golem forms beside you and fights what you fight (golem.gd).
##
## Threads never touch the rocks, the golem or what Bulwark sends back. Every number is in the lab (All weapons >
## The Highlands' uniques). Which one is in the hand is compute()'s "unique".

const Threat := preload("res://scripts/foes/threat.gd")
const Art := preload("res://scripts/art.gd")
const Sfx := preload("res://scripts/sfx.gd")
const Sim := preload("res://scripts/sim.gd")
const Foe := preload("res://scripts/foes/foe.gd")
const Golem := preload("res://scripts/weapon/golem.gd")
const SkyRock := preload("res://scripts/weapon/sky_rock.gd")

static var ROCK_BIG := 0.14           # a big rock's hit, against the swing that called it ...
static var ROCK_SMALL := 0.07         # ... and a small one's
static var ROCK_BIGS := 1             # how many big ones a swing calls (the combo's last: one more) ...
static var ROCK_SMALLS := 5           # ... and how many small
static var ROCK_WIDE := 34.0          # a big one hurts who is this near where it lands (world units; a tile is 32) ...
static var ROCK_NARROW := 22.0        # ... and a small one
static var ROCK_PUSH := 130.0         # a big one's shove
static var ROCK_SPREAD := 48.0        # how far round the aimed spot they come down
static var ROCK_OVER := 0.5           # the shower lasts this long (seconds)
static var ROCK_KEEP := 14            # no more than this many of one player's lie cooling at once
static var REFLECT := 0.5             # of what Bulwark blocks, what goes back
static var REFLECT_TOUGH := 0.2
static var BOULDER_RANGE := 0.6       # against the arrows they take the place of
static var BOULDER_PACE := 0.5
static var BOULDER_SPLASH := 52.0
static var BOULDER_ROUND := 0.6       # what those round the one it hits take, against the hit
static var BOULDER_KNOCK := 420.0
static var GOLEM_MANA := 0.3          # it forms under this share of your mana ...
static var GOLEM_LIFE := 10.0
static var GOLEM_AGAIN := 5.0         # ... and not again until this long after the last one crumbled
static var GOLEM_HIT := 1.0           # its blow, against the staff's basic attack

const ROCK_FAR := 104.0               # with nobody ahead it lands this far off, the way you aim ...
const ROCK_SEEK := 210.0              # ... and it finds an enemy this far off, within ROCK_ASIDE of that way
const ROCK_ASIDE := 0.6
const ROCK_STUN := 0.12
const KEPT := 5.0                     # the golem goes on after what you last hit for this long
const STONE := Color("#b2bcbf")
const VIOLET := Color("#c8a0e8")

var p                                 # the player
var golem = null
var golem_wait := 0.0
var target = null                     # what this player last hit ...
var target_t := 0.0                   # ... and how much longer that counts
var rocks := 0                        # how many rocks this player has called (which side they come from, by turns)
var fallen: Array = []                # ... and those still about


func has(part: String) -> bool:
	return p != null and str(p.weapon.get("unique", "")) == part


## Online: what must be the same on both computers (README, "Playing online").
func net_state() -> Array:
	var out: Array = [golem_wait, target_t, rocks]
	if is_instance_valid(golem):
		out.append_array([golem.global_position, golem.mode, golem.t, golem.life, golem.rest])
	return out


## Every tick.
func tick(delta: float) -> void:
	target_t = maxf(target_t - delta, 0.0)
	if golem != null and not is_instance_valid(golem):
		golem = null
	if golem != null:
		if p.is_down or not has("geode_crystal"):
			golem.crumble()
		return
	golem_wait = maxf(golem_wait - delta, 0.0)
	if golem_wait <= 0.0 and has("geode_crystal") and not p.is_down and p.is_inside_tree() and p.mana < p.mana_cap() * GOLEM_MANA:
		_form()


## The player's own hit is landing on e.
func hitting(e) -> void:
	target = e
	target_t = KEPT


# --- The Faultline Blade --------------------------------------------------------------------------------------------

## A swing is made the way `dir`, for `dmg` a hit, landing on `hits` (it needs none). `last`: the combo's last.
func swung(dir: Vector2, hits: Array, dmg: float, last: bool) -> void:
	if not has("faultline_blade") or not p.is_inside_tree():
		return
	var at := _rock_spot(dir, hits)
	var bigs := maxi(int(ROCK_BIGS), 0) + (1 if last else 0)
	var many := bigs + maxi(int(ROCK_SMALLS), 0)
	# It comes over your shoulder: down to the right when you strike to the right.
	var side := (1.0 if dir.x > 0.0 else -1.0) if absf(dir.x) > 0.35 else (1.0 if rocks % 2 == 0 else -1.0)
	var turn := Sim.between(0.0, TAU)
	for k in many:
		var r := SkyRock.new()
		r.by = p
		# (The first big one comes right where you aim, a second one last of all, and the small ones between and round them.)
		r.small = k >= 1 and k < many - (bigs - 1) if bigs > 0 else true
		r.damage = dmg * (ROCK_SMALL if r.small else ROCK_BIG)
		r.wide = ROCK_NARROW if r.small else ROCK_WIDE
		r.push = 0.0 if r.small else ROCK_PUSH
		r.stun = 0.0 if r.small else ROCK_STUN
		r.count = rocks
		r.look = int(Sim.between(0.0, 1000.0))
		r.loud = not r.small or k % 3 == 1
		r.side = side
		r.wait = ROCK_OVER * (float(k) + (Sim.between(-0.3, 0.3) if k > 0 else 0.0)) / float(maxi(many - 1, 1))
		var off := Vector2.ZERO
		if k > 0:
			var a := turn + float(k) * 2.4     # (each well away from the last)
			off = Vector2(cos(a), sin(a) * 0.75) * Sim.between(0.3, 1.0) * ROCK_SPREAD * (1.0 if r.small else 0.6)
		p.get_parent().add_child(r)
		r.global_position = at + off - Vector2(0, SkyRock.SORT_BIAS)
		r.reset_physics_interpolation()
		fallen.append(r)
		rocks += 1
	_tidy()


## Only so many lie about at once: the oldest go first.
func _tidy() -> void:
	fallen = fallen.filter(func(r): return is_instance_valid(r) and not r.is_queued_for_deletion())
	var lie: Array = fallen.filter(func(r): return r.down)
	for k in maxi(lie.size() - maxi(int(ROCK_KEEP), 0), 0):
		lie[k].hurry()


## Where it comes down: on the nearest enemy the swing hit, else the nearest one ahead, where they will be when it lands;
## with nobody there, a few steps off the way you aim, this side of any wall.
func _rock_spot(dir: Vector2, hits: Array) -> Vector2:
	var best = null
	var near := ROCK_SEEK
	for e in (hits if not hits.is_empty() else p.get_tree().get_nodes_in_group("enemies")):
		if not is_instance_valid(e) or e.dead or e.immune:
			continue
		var off: Vector2 = e.global_position - p.global_position
		if off.length() < near and (not hits.is_empty() or off.length() < 24.0 or off.normalized().dot(dir) > ROCK_ASIDE):
			near = off.length()
			best = e
	if best != null:
		var goes: Vector2 = best.velocity if "velocity" in best else Vector2.ZERO
		return (best.global_position as Vector2) + Vector2(0, 8) + (goes * SkyRock.FALL).limit_length(48.0)
	var from: Vector2 = p.global_position
	var q := PhysicsRayQueryParameters2D.create(from, from + dir * ROCK_FAR, 4)
	var stop: Dictionary = p.get_world_2d().direct_space_state.intersect_ray(q)
	return (stop["position"] - dir * 12.0 if not stop.is_empty() else from + dir * ROCK_FAR) + Vector2(0, 8)


# --- The Cairn Head -------------------------------------------------------------------------------------------------

## Bulwark stopped a hit of `amount` dealt by `by` (null: nobody it could go back to).
func blocked(amount: float, by) -> void:
	if not has("cairn_head") or by == null or not is_instance_valid(by) or not by.has_method("take_hit") or bool(by.get("dead")):
		return
	var tough: bool = (by.has_method("is_boss") and by.is_boss()) or bool(by.get("elite"))
	var way: Vector2 = by.global_position - p.global_position
	way = way.normalized() if way.length() > 0.5 else Vector2.RIGHT
	_hurt(by, amount * (REFLECT_TOUGH if tough else REFLECT), way, 60.0, 0.1)
	Art.play_piece(p, "hit_spark", by.global_position - way * float(by.radius) * 0.4, way.angle(), 1.3)
	Bits.chips(p.get_parent(), by.global_position, 6)


# --- The Cliffstone Limbs -------------------------------------------------------------------------------------------

## Makes one of Volley's arrows a boulder (`big` 1), or one of the stones it splits into.
func boulder(a, big := 1.0) -> void:
	a.boulder = big
	a.speed = float(a.speed) * BOULDER_PACE
	a.half_width = 11.0 * big
	if big >= 1.0:
		a.left = float(a.left) * BOULDER_RANGE
		a.knock = BOULDER_KNOCK
		a.stun = maxf(float(a.stun), 0.25)
	a.way = float(a.left)


## A boulder breaks at `at`: everybody round it but `skip` (whom it hit) takes a share of it and is shoved away.
func burst(a, at: Vector2, skip: Dictionary) -> void:
	if not p.is_inside_tree():
		return
	for e in p.get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(e) or e.dead or e.immune or skip.has(e.get_instance_id()):
			continue
		var off: Vector2 = e.global_position - at
		if off.length() <= BOULDER_SPLASH * float(a.boulder) + float(e.radius):
			_hurt(e, float(a.damage) * BOULDER_ROUND, off.normalized() if off.length() > 0.5 else a.dir, float(a.knock) * 0.7, 0.15)
	Bits.chips(p.get_parent(), at + Vector2(0, 6), 14 if a.boulder >= 1.0 else 6, a.boulder >= 1.0)
	Sfx.play(p, "thud", -7.0 if a.boulder >= 1.0 else -14.0, 0.8)
	p.shake = maxf(p.shake, 5.0 * float(a.boulder))


## A boulder in the air, drawn by its arrow (arrow.gd): it goes up and over a little, turning, over its own shadow.
static func draw_boulder(a: Node2D) -> void:
	var k := clampf(1.0 - float(a.left) / maxf(float(a.way), 1.0), 0.0, 1.0)
	var px := Art.NEW_PX
	Bits.oval(a, Vector2(0, 4), 9.0 * float(a.boulder), 0.3)
	var at := Vector2(0, -14.0 - 16.0 * sin(PI * k)).snapped(Vector2(px, px))
	if a.boulder >= 1.0:
		Foe.draw_shot(a, "big_rock", int(float(a.flown) / 14.0) % 16, at, 0.0, px)
	else:
		Bits.draw_rock(a, 2, int(float(a.flown) / 16.0) % 4, at)


# --- The Geode Crystal ----------------------------------------------------------------------------------------------

func _form() -> void:
	golem = Golem.new()
	golem.owner_fx = self
	golem.player = p
	golem.life = GOLEM_LIFE
	p.get_parent().add_child(golem)
	golem.global_position = golem.beside()
	golem.reset_physics_interpolation()
	Sfx.play(p, "thud", -8.0, 0.6)


## What a blow of it is worth: the staff's first cast.
func golem_blow() -> float:
	var steps: Array = p.weapon.get("steps", [])
	var power := float(p.MOVES.get(str(steps[0]["move"]), {}).get("power", 1.0)) if not steps.is_empty() else 1.0
	return float(p.weapon.get("damage", 4.0)) * power * GOLEM_HIT


func golem_gone() -> void:
	golem = null
	golem_wait = GOLEM_AGAIN


## Who it goes for: what the player last hit, else the nearest enemy that is up and after somebody.
func golem_foe(at: Vector2, leash: float):
	if target_t > 0.0 and _is_foe(target) and (target.global_position as Vector2).distance_to(p.global_position) < leash:
		return target
	var best = null
	var near := leash * 0.75
	for e in p.get_tree().get_nodes_in_group("enemies"):
		if not _is_foe(e) or (e.global_position as Vector2).distance_to(p.global_position) > leash * 0.75:
			continue
		var pack = e.get("pack")
		if pack != null and (not bool(pack.alert) or e.get("timid") == true):
			continue
		var d: float = at.distance_to(e.global_position)
		if d < near:
			near = d
			best = e
	return best


func _is_foe(e) -> bool:
	return e != null and is_instance_valid(e) and not e.dead and not e.immune


# --- What they share ------------------------------------------------------------------------------------------------

## A hit that is none of the player's own blows: no rune, no crit, no perk hangs on it.
func _hurt(e, dmg: float, dir: Vector2, knock: float, stun: float) -> void:
	Bits.hurt(p, e, dmg, dir, knock, stun, STONE)


## (A class of its own so that the two below can ask it.)
class Bits:
	static func hurt(who, e, dmg: float, dir: Vector2, knock: float, stun: float, col: Color) -> void:
		if who != null and is_instance_valid(who) and "last_hit_by" in e:
			e.last_hit_by = who
		if "blow_weight" in e:
			e.blow_weight = 0
		Threat.dealer = who
		e.take_hit(dmg, dir, knock, false, col, stun, 0.0)

	## Splinters of stone (and with `dust` a breath of the land's grey dust) where something breaks.
	static func chips(world: Node, at: Vector2, n: int, dust := false) -> void:
		if world == null:
			return
		var c := Chips.new()
		c.many = n
		c.dust = dust
		world.add_child(c)
		c.global_position = at

	## One of the three small rocks, one of its four ways up.
	static func draw_rock(ci: CanvasItem, look: int, turn: int, at: Vector2, tint := Color.WHITE) -> void:
		var tex := Art.texture("uniques/rocks.png")
		if tex == null:
			ci.draw_circle(at, 4.0, Color(STONE, tint.a))
			return
		var px := Art.NEW_PX
		ci.draw_texture_rect_region(tex, Rect2(at - Vector2(8, 8) * px, Vector2(16, 16) * px), Rect2(turn * 16, look * 16, 16, 16), tint)

	## A soft dark oval on the ground, in whole pixel rows.
	static func oval(ci: CanvasItem, at: Vector2, half: float, dark: float) -> void:
		var px := Art.NEW_PX
		var tall := half * 0.5
		var y := -tall
		while y <= tall:
			var w := snappedf(half * sqrt(maxf(1.0 - (y / tall) * (y / tall), 0.0)), px)
			if w > 0.0:
				ci.draw_rect(Rect2(at + Vector2(-w, snappedf(y, px)), Vector2(w * 2.0, px)), Color(0.05, 0.06, 0.09, dark))
			y += px


class Chips extends Node2D:
	const LIFE := 0.6
	const TONES := [Color("#485159"), Color("#707b82"), Color("#98a3a8"), Color("#b2bcbf")]
	const CELL := Vector2(62, 44)      # the approved smoke's cell and its middle (art/smoke/new/smoke.json)
	var many := 8
	var dust := false
	var t := 0.0
	var bits: Array = []

	func _ready() -> void:
		z_index = 1
		for k in many:
			# (only a picture: the game's own dice are left alone)
			var a := randf() * TAU
			var sp := randf_range(25.0, 110.0)
			bits.append([Vector2(cos(a), sin(a) * 0.6) * sp, randf_range(60.0, 170.0), TONES[randi() % 4], Art.NEW_PX * float(randi_range(1, 3))])

	func _process(delta: float) -> void:
		t += delta
		if t >= LIFE:
			queue_free()
		queue_redraw()

	func _draw() -> void:
		var px := Art.NEW_PX
		var smoke: Texture2D = Art.texture("smoke/new/smoke.png") if dust else null
		if smoke != null:
			for k in 3:
				var at := (Vector2(-18.0 + 18.0 * float(k), 2.0 if k == 1 else -2.0) * (0.6 + t)).snapped(Vector2(px, px))
				draw_texture_rect_region(smoke, Rect2(at - CELL * 0.5 * px, CELL * px), Rect2(CELL.x * float(mini(3 + int(t / LIFE * 4.0), 6)), CELL.y * float(k), CELL.x, CELL.y), Color(1, 1, 1, 0.8))
		for b in bits:
			var up: float = maxf(float(b[1]) * t - 420.0 * t * t, 0.0)
			var at: Vector2 = ((b[0] as Vector2) * minf(t, 0.4) - Vector2(0, up)).snapped(Vector2(px, px))
			draw_rect(Rect2(at, Vector2(float(b[3]), float(b[3]))), Color(b[2], clampf((LIFE - t) / 0.2, 0.0, 1.0)))
