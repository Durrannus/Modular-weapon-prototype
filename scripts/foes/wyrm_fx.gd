extends RefCounted
## What the Shale Wyrm leaves on the floor and throws (wyrm.gd): the hole it breaks, the crack before it breaks through,
## its acid in the air and lying. All stand-ins (wyrm_art.gd's small pictures).

const Art := preload("res://scripts/art.gd")
const WyrmArt := preload("res://scripts/foes/wyrm_art.gd")
const UniqueFx := preload("res://scripts/weapon/unique_fx.gd")
const Sfx := preload("res://scripts/sfx.gd")
const Sounds := preload("res://scripts/sounds.gd")
const Sim := preload("res://scripts/sim.gd")
const SORT := 14.0


## A hole in the floor with broken stone round it: the dark and the far half under whatever comes out of it, the near
## half over it. It closes with rubble once nothing has gone through it for a while.
class Hole extends Node2D:
	const LASTS := 0.9
	const CLOSES := 0.7
	var open := 0.0              # how far it has broken open, 0 to 1
	var left := LASTS            # seconds before it closes
	var near: Node2D

	func _ready() -> void:
		z_index = -4
		near = Node2D.new()
		near.z_as_relative = false
		near.draw.connect(_draw_near)
		get_parent().add_child.call_deferred(near)

	func _exit_tree() -> void:
		if is_instance_valid(near):
			near.queue_free()

	## Something is going through it.
	func used() -> void:
		left = LASTS

	func _process(delta: float) -> void:
		open = minf(open + delta * 9.0, 1.0)
		left -= delta
		if left < -CLOSES:
			queue_free()
		queue_redraw()
		if near.is_inside_tree():
			near.global_position = global_position + Vector2(0, 16)
			near.queue_redraw()

	func _gone() -> float:
		return clampf(-left / CLOSES, 0.0, 1.0)

	func _draw() -> void:
		var k := _gone()
		WyrmArt.bit(self, "hole", Vector2(0, 2), Color(1, 1, 1, 1.0 - k), 0.6 + 0.4 * open)
		WyrmArt.bit(self, "rim_back", Vector2(0, 2 + 7.0 * k), Color(1, 1, 1, 1.0 - k))

	func _draw_near() -> void:
		var k := _gone()
		WyrmArt.bit(near, "rim_front", Vector2(0, -14 + 7.0 * k), Color(1, 1, 1, 1.0 - k))


## Where something is about to come down or up: the red danger ring every enemy uses.
class Mark extends Node2D:
	const Warn := preload("res://scripts/fx/warn.gd")
	var reach := 40.0
	var time := 1.0
	var t := 0.0

	func _ready() -> void:
		z_index = -4
		material = Art.unshaded()

	func _process(delta: float) -> void:
		t += delta
		if t > time + 0.06:
			queue_free()
		queue_redraw()

	func _draw() -> void:
		Warn.circle(self, reach, t / time)


## The floor cracking over it as it comes up: `time` seconds from the first crack to the burst.
class Crack extends Node2D:
	var time := 1.0
	var t := 0.0
	var _spit := 0.0

	func _ready() -> void:
		z_index = -5

	func _process(delta: float) -> void:
		t += delta
		_spit -= delta
		if _spit <= 0.0 and t < time:
			_spit = 0.17
			UniqueFx.Bits.chips(get_parent(), global_position + Vector2(randf_range(-26, 26), randf_range(-16, 16)) * (0.4 + t / time * 0.6), 3, randf() < 0.25)
		if t > time + 0.2:
			queue_free()
		queue_redraw()

	func _draw() -> void:
		var k := clampf(t / time, 0.0, 1.0)
		# The floor heaves up a little and shakes, harder and harder.
		var shake := Vector2(roundf(sin(t * 61.0)), 0) * Art.NEW_PX * (0.0 if k < 0.35 else 1.0)
		WyrmArt.bit(self, "crack_%d" % mini(int(k * 3.0), 2), shake)
		if k > 0.45:
			for j in 6:
				var a := float(j) / 6.0 * TAU + 0.4
				var up := absf(sin(t * 23.0 + float(j) * 1.9)) * 5.0 * k
				WyrmArt.bit(self, "chip_%d" % (j % 3), Vector2(cos(a) * 27.0, sin(a) * 17.0 - up))


## A gob of acid on its way; where it lands it splashes and lies as a pool.
class Blob extends Node2D:
	var by = null
	var from := Vector2.ZERO
	var to := Vector2.ZERO
	var up := 60.0               # how high it leaves the mouth
	var flight := 0.7
	var damage := 5.8
	var t := 0.0
	var pool: Dictionary = {}    # {life, every, damage}: the pool it leaves

	func _ready() -> void:
		global_position = from
		add_to_group("acid_gobs")

	func dry() -> void:
		queue_free()

	func _physics_process(delta: float) -> void:
		t += delta
		var k := clampf(t / flight, 0.0, 1.0)
		global_position = from.lerp(to, k)
		if k >= 1.0:
			_land()

	func _land() -> void:
		if is_instance_valid(by):
			for p in by.players():
				if p.global_position.distance_to(to - Vector2(0, SORT)) < 24.0 and p.can_be_hit(by):
					p.take_damage(damage, to, by, true)
			var q := Pool.new()
			q.by = by
			q.life = float(pool.get("life", 6.0))
			q.every = float(pool.get("every", 0.5))
			q.damage = float(pool.get("damage", 1.8))
			get_parent().add_child(q)
			q.global_position = to
		Sounds.say(self, "acid_splash")
		queue_free()

	func _process(_delta: float) -> void:
		queue_redraw()

	func _draw() -> void:
		var k := clampf(t / flight, 0.0, 1.0)
		UniqueFx.Bits.oval(self, Vector2.ZERO, 6.0 + 7.0 * k, 0.18 + 0.2 * k)
		var h := lerpf(up, 0.0, k) + sin(k * PI) * 46.0
		WyrmArt.bit(self, "blob_%d" % (int(t * 12.0) % 4), Vector2(0, -h * WyrmArt.LIFT))


## Acid lying on the floor: it hurts a little for as long as you stand in it.
class Pool extends Node2D:
	const FADES := 0.8
	const HALF := Vector2(29, 19)      # how far it reaches, each way (a middling one)
	var by = null
	var life := 6.0
	var every := 0.5
	var damage := 1.8
	var t := 0.0
	var _next := {}                    # player index -> seconds until it bites them again
	var flip := false
	var wide := Vector2.ONE            # each lies a little differently: its size, each way
	var ahead := 0                     # and which of its pictures it began with

	func _ready() -> void:
		z_index = -5
		for q in get_tree().get_nodes_in_group("acid_pools"):      # (one that lands on somebody just bitten waits as long)
			for k in q._next:
				_next[k] = maxf(float(_next.get(k, 0.12)), float(q._next[k]))
		add_to_group("acid_pools")
		flip = randf() < 0.5
		wide = Vector2(Sim.between(0.8, 1.2), Sim.between(0.84, 1.16))   # (how far it reaches, so the game's dice)
		ahead = randi() % 4

	## It dries up, wherever it had got to.
	func dry() -> void:
		life = minf(life, t + FADES)

	func holds(feet: Vector2) -> bool:
		var d := (feet - global_position) / (HALF * wide)
		return t < life - 0.3 and d.length() < 1.0

	func _physics_process(delta: float) -> void:
		t += delta
		if t >= life:
			queue_free()
			return
		if not is_instance_valid(by):
			return
		for p in by.players():
			var k: int = p.get_instance_id()
			_next[k] = maxf(float(_next.get(k, 0.12)) - delta, 0.0)
			if float(_next[k]) <= 0.0 and p.invuln <= 0.0 and holds(p.global_position + Vector2(0, SORT)):
				for q in get_tree().get_nodes_in_group("acid_pools"):
					q._next[k] = every         # two lying over each other hurt as one
				p.take_share(damage)
				Sfx.play(p, "squish", -20.0, 1.5)

	func _process(_delta: float) -> void:
		queue_redraw()

	func _draw() -> void:
		var out := clampf((t - (life - FADES)) / FADES, 0.0, 1.0)
		var size := minf(0.45 + t * 5.0, 1.0)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(-wide.x if flip else wide.x, wide.y))
		WyrmArt.bit(self, "pool_%d" % ((int(t * 5.0) + ahead) % 4), Vector2.ZERO, Color(1, 1, 1, 1.0 - out), size)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## What is left of a ring of it once it falls: a heap of broken shale that settles into the floor.
class Rubble extends Node2D:
	var look := 0
	var t := 0.0
	var stays := 9.0

	func _ready() -> void:
		UniqueFx.Bits.chips(get_parent(), global_position, 9, true)

	func _process(delta: float) -> void:
		t += delta
		if t > stays + 1.5:
			queue_free()
		queue_redraw()

	func _draw() -> void:
		WyrmArt.bit(self, "rubble_%d" % (look % 3), Vector2(0, 2), Color(1, 1, 1, 1.0 - clampf((t - stays) / 1.5, 0.0, 1.0)))
