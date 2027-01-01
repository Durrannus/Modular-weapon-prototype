extends "res://scripts/foes/goblin.gd"
## The goblin who is after the Memory you dropped, and once he has it your RIVAL (highlands/memory_rival.gd, which says where he goes
## and keeps him). On his way to it he is a Goblin Warrior like any other, and minds nobody who does not hit him. With it he is an
## elite: your colour in his sash and all his cloth (undyed while you are not playing), the Memory itself over his shoulder, the same star
## that lay on the ground, by day and by night, more health, and now and then one active rune of the
## weapon you fell with, a goblin's size of it (goblin_runes.gd). He never grows (Darren, 31 December 2026: "Don't make it get
## stronger over time"). Every number is Claude's.

const Runes := preload("res://scripts/foes/goblin_runes.gd")
const LOOKS := "foes/rival.json"

static var RIVAL_HP := 220.0         # (a warrior has 38, the elite brute 200)
static var RIVAL_CHOP := 15.0        # (a warrior's does 10)
static var RIVAL_WAIT := 0.55        # between his blows, against a warrior's
static var RUNE_FIRST := 1.6         # seconds into a fight before his rune ...
static var RUNE_EVERY := 4.0         # ... and between one and the next
static var WALK := 62.0              # going for a Memory, and home with it (you walk at 143)
const SPRING := 0.34                 # seconds of springing back, for a rune that wants room
const TAKE := 1.1                    # bending over it
const PLAIN := 4                     # the look of one whose player is not playing: undyed cloth (tools/new_art/cut_rival.py)
const UP := 0.45                     # seconds the star takes from the ground to his shoulder
const STAR := Vector2(8, 19)         # its middle in its picture (levels.gd draws the one on the ground)

var look := -1                       # whose colour he wears: that player's, or PLAIN (-1: he has no Memory yet)
var _up := 1.0                       # the star on its way up to his shoulder
var _behind: Node2D                  # what is seen past him: the star, when he faces you
var rune := ""
var goal := Vector2.INF              # where he goes while he fights nobody
var taking := 0.0                    # he bends over it, for so long yet
var _rune_in := 0.0
var _spoilt := false                 # a hit has spoilt his last one: nothing but a stun spoils the next, so that every fight sees it
var _to := Vector2.ZERO
var _back := Vector2.ZERO            # springing back: how fast
var _beat := 0.0                     # till the next blow of a spin
var _struck := {}
var _ghost := 0.0                    # Ghostwield: a second spear strikes after his own, for so long yet
var _on_ground := false
var _echo := -1.0                    # ... in this long


func _stats() -> void:
	max_hp = RIVAL_HP if elite else own_hp(HP)
	speed = SPEED


## He has it: from now on he is that player's rival.
func holds(rune_: String, whose: int, now := false) -> void:
	wears(whose)
	_up = 0.0 if now else 1.0
	rune = rune_ if Runes.knows(rune_) else ""
	elite = true
	_stats()
	hp = max_hp
	toughen()
	_grow()
	_rune_in = RUNE_FIRST


## The colour of the player it was taken from (-1: they are not playing).
func wears(whose: int) -> void:
	look = whose % Art.PLAYER_COLORS.size() if whose >= 0 else PLAIN


## Not bigger than his kind: his colour and the star mark him.
func _grow() -> void:
	art_scale = 1.0


func _art_info() -> Dictionary:
	return actors_of(LOOKS, "enemies").get(art_name(), {}) if look >= 0 else super._art_info()


func art_name() -> String:
	return "sash_%d" % look if look >= 0 else super.art_name()


func _physics_process(delta: float) -> void:
	if mode == "rune" or mode == "rune_up" and _spoilt:
		hit_stun = 0.0               # (nothing stops one he is in the middle of; a hit while the spear is up does, once)
	super._physics_process(delta)
	_up = minf(_up + delta / UP, 1.0)
	_ghost = maxf(_ghost - delta, 0.0)
	if _echo > 0.0 and not dead:
		_echo -= delta
		if _echo <= 0.0:
			_echo_chop()


## Fighting nobody he goes where he is sent, and stands there.
func _calm(delta: float) -> Vector2:
	if goal == Vector2.INF:
		return super._calm(delta)
	if mode != "idle":
		_stand_down()
	life = "busy" if taking > 0.0 else ""
	if hp < max_hp:
		hp = minf(hp + max_hp * 0.4 * delta, max_hp)
	if taking > 0.0:
		taking -= delta
		return Vector2.ZERO
	home = global_position
	var v := _go(goal, WALK / pace(), delta)
	if v.length() > 1.0:
		facing = v.normalized()
	return v


func _fight(delta: float) -> Vector2:
	taking = 0.0
	if look >= 0 and mode == "rest" and mode_t <= 0.0:
		_set_mode("close")
		wait = Sim.between(WAIT_MIN, WAIT_MAX) * RIVAL_WAIT
	if rune == "":
		return super._fight(delta)
	_rune_in -= delta
	var to: Vector2 = target.global_position - global_position
	match mode:
		"rune_up":
			facing = to.normalized() if to.length() > 0.01 and mode_t > LOCK_TIME else facing
			if mode_t <= 0.0:
				_cast(to)
			return Vector2.ZERO
		"rune":
			return _casting(to, delta)
		"spring":
			if mode_t > 0.0:
				hit_stun = 0.0
				return _back / pace()
			_rune_in = 0.0
			_set_mode("close")
	var its: Dictionary = Runes.FROM[rune]
	if _rune_in <= 0.0 and mode in ["idle", "advance", "close", "flank"] and to.length() >= float(its["near"]) and to.length() <= float(its["far"]) and sees(target.global_position):
		_set_mode("rune_up", float(its["warn"]))
		Sfx.play(self, "warn", -11.0, 0.8)
		return Vector2.ZERO
	if _rune_in <= 0.0 and mode in ["advance", "close", "flank"] and to.length() < float(its["near"]) and _springs(to, float(its["near"]) + 24.0):
		return _back / pace()
	return super._fight(delta)


## A rune that wants room, and you are right before him: he springs back, straight or to one side, as the ground allows.
func _springs(to: Vector2, want: float) -> bool:
	for turn in [0.0, 0.6, -0.6, 1.2, -1.2]:
		var by: Vector2 = -to.normalized().rotated(turn) * (want - to.length() * cos(turn))
		if to.length() > 0.01 and nav != null and nav.is_free(nav.tile_of(global_position + by)) and nav.clear(global_position, global_position + by):
			_back = by / SPRING
			_set_mode("spring", SPRING)
			Sfx.play(self, "swing", -14.0, 1.4)
			return true
	_rune_in = 0.8
	return false


## The spear comes down: the rune.
func _cast(to: Vector2) -> void:
	_set_mode("rune", float(Runes.FROM[rune]["time"]))
	_rune_in = RUNE_EVERY
	_spoilt = false
	_struck.clear()
	_beat = 0.0
	Sounds.foe(self, "attack")
	var at := global_position
	match rune:
		"leap":
			_to = target.global_position
			Runes.play(self, "leap_trail", at, to.angle(), 0.8)
			Sfx.play(self, "swing", -6.0, 0.9)
		"ghostwield":
			_ghost = Runes.GHOST
			Runes.play(self, "spectre_appear", at + _feet())
			Sfx.play(self, "swing", -8.0, 0.7)
		"volley":
			for turn in [-0.3, 0.0, 0.3]:
				Runes.make(self, "shot", rune, at + facing * 14.0, {"dir": facing.rotated(turn), "speed": 330.0, "left": 300.0, "strip": "orbit_orb"})
			Runes.play(self, "volley_fan", at + facing * 14.0 + Vector2(0, -10), facing.angle(), 0.8)
			Sfx.play(self, "bow", -6.0, 1.1)
		"snipe":
			Runes.make(self, "shot", rune, at + facing * 14.0, {"dir": facing, "speed": 640.0, "left": 520.0, "strip": "snipe_trail"})
			Sfx.play(self, "bow", -3.0, 0.8)
		"arrow_rain":
			Runes.make(self, "rain", rune, target.global_position)
			Sfx.play(self, "bow", -6.0, 0.7)
		"quake":
			_quake()
		"bulwark":
			warded = Runes.SHIELD
			for half in ["bulwark_shield", "bulwark_shield_back"]:
				var n := Runes.play(self, half, at, 0.0, 1.0, Runes.SHIELD)
				if n != null:
					n.follow = self
					n.z_index = 30 if half == "bulwark_shield" else -1
			Sfx.play(self, "anvil", -14.0, 1.4)
		"hook":
			_hook(to)
		"nova":
			Runes.play(self, "nova_ring", at + _feet(), 0.0, Runes.RING.x / (60.0 * Art.PIXEL))
			Runes.round_about(self, at, Runes.RING, Runes.HURT[rune])
			Sfx.play(self, "slam", -8.0, 1.5)
		"lance":
			Runes.make(self, "beam", rune, at, {"dir": facing, "left": float(Runes.FROM[rune]["time"])})
			Sfx.play(self, "bow", -6.0, 0.6)
		"spectre":
			Runes.play(self, "spectre_appear", at + _feet() + facing.orthogonal() * 34.0)
			Runes.make(self, "ghost", rune, at + facing.orthogonal() * 34.0, {"left": Runes.GHOST, "_next": 0.8})


func _quake() -> void:
	var from := global_position + _feet()
	Runes.make(self, "crack", rune, from, {"dir": facing, "speed": 300.0, "left": Runes.LINE, "wide": 18.0})
	var crack := Runes.RuneFx.new()
	crack.kind = "crack"
	crack.dir = facing
	crack.reach = Runes.LINE
	crack.color = Runes.color_of(rune)
	crack.run = Runes.LINE / 300.0
	crack.life = crack.run + 0.45
	get_parent().add_child(crack)
	crack.z_index = 0
	crack.global_position = from
	for k in 3:
		var n := Runes.play(self, "quake_rock", from + facing * Runes.LINE * (k + 0.6) / 3.0)
		if n != null:
			n.wait = crack.run * (k + 0.6) / 3.0
	Sfx.play(self, "slam", -7.0, 1.2)


## The chain flies at you; if it takes hold it drags you to him.
func _hook(to: Vector2) -> void:
	var chain := Runes.RuneFx.new()
	chain.kind = "chain"
	chain.from_node = self
	chain.from_offset = Vector2(0, -10)
	chain.color = Runes.color_of(rune)
	chain.life = 0.4
	var caught: bool = target.can_be_hit(self) and to.length() <= float(Runes.FROM[rune]["far"]) + 30.0
	chain.to_node = target if caught else null
	chain.to_at = Vector2.INF if caught else target.global_position
	get_parent().add_child(chain)
	Sfx.play(self, "hook", -4.0)
	if caught:
		target.take_damage(Runes.HURT[rune], global_position, self, true)
		if not target.is_down:
			target.shove(-to.normalized() * sqrt(3600.0 * maxf(to.length() - REACH, 0.0)))      # (what the ground takes off again over just that far)


## While a rune lasts: how he moves.
func _casting(to: Vector2, delta: float) -> Vector2:
	var v := Vector2.ZERO
	match rune:
		"whirlwind":
			_beat -= delta
			if _beat <= 0.0:
				_beat = Runes.SPIN_EVERY
				Runes.round_about(self, global_position, Vector2.ONE * (Runes.SPIN + 8.0), Runes.HURT[rune])
				var n := Runes.play(self, "whirlwind_spin", global_position, to.angle(), Runes.SPIN / (36.0 * Art.PIXEL))
				if n != null:
					n.follow = self
				Sfx.play(self, "swing", -7.0, 1.1)
			facing = facing.rotated(delta * TAU * 2.2)
			v = to.normalized() * minf(to.length() * 4.0, 118.0) / pace()
		"leap":
			var left := _to - global_position
			v = left / maxf(mode_t, 0.02) if left.length() > 4.0 else Vector2.ZERO
			v = v.limit_length(620.0)
		"lance":
			facing = facing.rotated(clampf(facing.angle_to(to), -0.75 * delta, 0.75 * delta))
	if mode_t <= 0.0:
		if rune == "leap":
			Runes.play(self, "leap_land", global_position + _feet(), 0.0, 0.9)
			Runes.round_about(self, global_position, Vector2.ONE * (Runes.LAND + 8.0), Runes.HURT[rune])
			Sfx.play(self, "slam", -6.0, 1.3)
		_set_mode("rest", REST)
		return Vector2.ZERO
	return v


func _chop() -> void:
	Sfx.play(self, "swing", -7.0, 1.2)
	Sounds.foe(self, "attack")
	for p in players():
		var rel: Vector2 = p.global_position - global_position
		if rel.length() < REACH + 8.0 and absf(facing.angle_to(rel)) <= CHOP_ARC:
			p.take_damage(RIVAL_CHOP if look >= 0 else CHOP, global_position, self)
	if _ghost > 0.0:
		_echo = 0.32


func _echo_chop() -> void:
	var at := global_position + facing * 34.0
	Runes.play(self, "cleave_echo", at + Vector2(0, -6), facing.angle())
	Sfx.play(self, "swing", -9.0, 0.8)
	for p in players():
		var rel: Vector2 = p.global_position - global_position
		if rel.length() < REACH + 12.0 and absf(facing.angle_to(rel)) <= CHOP_ARC:
			p.take_damage(Runes.HURT["ghostwield"], global_position, self)


## A hit while the spear is up spoils the rune, as it does his blow; the next one after it goes through.
func _on_hit() -> void:
	if mode == "rune_up":
		if _spoilt:
			return
		_spoilt = true
		_set_mode("close")
		_rune_in = 1.6
		wait = 0.6
	else:
		super._on_hit()


## Stunned in the middle of a rune (or before it, or springing back for it), he has lost it.
func _reels() -> void:
	if mode in ["rune_up", "rune", "spring"]:
		_set_mode("close")
		_rune_in = maxf(_rune_in, 1.6)
		wait = 0.6
	super._reels()


func _stand_down() -> void:
	super._stand_down()
	_rune_in = RUNE_FIRST
	_spoilt = false
	_ghost = 0.0


func _anim() -> Array:
	if mode == "rune_up":
		return _fit("windup", 1.0 - mode_t / maxf(float(Runes.FROM[rune]["warn"]), 0.01))
	if mode == "rune":
		return _fit("windup", 0.9) if rune in ["leap", "lance"] else ["chop", float(Runes.FROM[rune]["time"]) - mode_t, false]
	return super._anim()


# --- What is seen ------------------------------------------------------------------------------------------------------------

## A leap goes up and comes down.
func _hop() -> float:
	return sin(clampf(1.0 - mode_t / float(Runes.FROM["leap"]["time"]), 0.0, 1.0) * PI) * 30.0 if mode == "rune" and rune == "leap" else 0.0


func _feet() -> Vector2:
	return super._feet() - Vector2(0, 0.0 if _on_ground else _hop())


## (His shadow stays on the ground.)
func _draw_shadow() -> void:
	_on_ground = true
	super._draw_shadow()
	_on_ground = false


func _ready() -> void:
	super._ready()
	_behind = Node2D.new()
	_behind.show_behind_parent = true
	_behind.material = Art.unshaded()
	add_child(_behind)
	_behind.draw.connect(_draw_star.bind(_behind, true))


func _process(delta: float) -> void:
	super._process(delta)
	_behind.queue_redraw()


## Is the star past him, away from you? Only when he faces you: from the side and from behind it hangs on the near side of him.
func _star_behind() -> bool:
	return front_now


## The Memory he carries over the shoulder that has no spear, as it lay on the ground: from there it comes up as he takes it.
func _draw_star(ci: CanvasItem, behind: bool) -> void:
	if look < 0 or dead or behind != _star_behind():
		return
	var at := Vector2(15.0 if front_now else -13.0 if back_now else 15.0 if left_now else -15.0, _head_y() + 17.0 + sin(anim_time * 3.0) * 1.5)
	at = (_feet() - Vector2(0, 24.0)).lerp(at, ease(_up, 0.5)) if _up < 1.0 else at
	ItemArt.draw(ci, "memory_marker", ((at / Art.PIXEL).round() - STAR) * Art.PIXEL, Art.PIXEL, Color.WHITE, int(anim_time * 6.0))


## The star where he does not hide it, and the rune's colour at his spear as he raises it.
func _draw_over(ci: CanvasItem) -> void:
	_draw_star(ci, false)
	super._draw_over(ci)
	if look < 0 or dead:
		return
	var up := _head_y()
	if mode == "rune_up":
		var k := 1.0 - mode_t / maxf(float(Runes.FROM[rune]["warn"]), 0.01)
		var at := Vector2(facing.x * 14.0, up + 4.0)
		var c := Runes.color_of(rune)
		var r := roundf(lerpf(2.0, 6.0, k))
		for d in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
			ci.draw_rect(Rect2((at + d * r).round() - Vector2.ONE, Vector2(2, 2)), Color(c, 0.4 + 0.6 * k))
		ci.draw_rect(Rect2(at.round() - Vector2(2, 2), Vector2(4, 4)), Color(c, 0.4 + 0.6 * k))

