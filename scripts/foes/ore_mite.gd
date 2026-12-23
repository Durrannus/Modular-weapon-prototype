extends "res://scripts/foes/foe.gd"
## The ore mite (23 December 2026; README "Ore Mites"). The Bible: "small cave beetles that eat ore if left alone; kill
## them, then mine."
##
## Two to four of them live at a vein (scripts/highlands/mites.gd: where, and what they eat). Left alone each stands at
## the ore and gnaws. They take no notice of anybody walking past: a noise close by (a pick on their vein, a weapon
## swung) or a touch turns the whole nest on you. Then one scuttles up, crouches for a moment, and snaps. (All of
## its numbers are Claude's.) Its picture is a STAND-IN (tools/new_art/make_mites.py).

static var HP := 12.0
static var SPEED := 92.0
static var BITE := 4.0
static var REACH := 38.0             # it stops to bite this near (world units)
static var WINDUP := 0.4             # the crouch before a snap
static var REST := 0.8               # after it
static var TOUCH := 46.0             # nearer than this, or a noise it hears, and the nest turns on you
const SNAP := 0.12                   # the snap itself
const SNAP_SPEED := 240.0
const ITS_BOOK := "foes/new/ore_mite.json"

var shy := 0.0                       # (what pack.gd asks of a neutral group's: how near before it stirs)
var spot := Vector2.INF              # where it stands to gnaw (mites.gd)
var bite_at := Vector2.INF           # the ore's middle, which it faces
var snap_dir := Vector2.RIGHT
var bitten := false


func _setup() -> void:
	kind = "ore_mite"
	_stats()
	radius = 9.0
	contact_damage = 0.0
	knock_resist = 1.0
	color = Color("#525268")
	add_to_group("mites")


func _stats() -> void:
	max_hp = HP
	speed = SPEED
	shy = TOUCH


## Is it at the ore, eating?
func gnawing() -> bool:
	return not dead and not fighting() and spot != Vector2.INF and global_position.distance_to(spot) < 12.0


func _calm(delta: float) -> Vector2:
	if spot == Vector2.INF or summoned:
		return super._calm(delta)
	if mode != "idle":
		_stand_down()
	hp = minf(hp + max_hp * 0.4 * delta, max_hp)
	if global_position.distance_to(spot) >= 12.0:
		return _walk(spot, 0.6, delta)
	_face_to(bite_at)
	return Vector2.ZERO


func _fight(delta: float) -> Vector2:
	var to: Vector2 = target.global_position - global_position
	match mode:
		"windup":
			if mode_t <= 0.0:
				_set_mode("snap", SNAP)
				bitten = false
				Sfx.play(self, "swing", -16.0, 1.9)
			return Vector2.ZERO
		"snap":
			if not bitten:
				for p in players():
					if p.global_position.distance_to(global_position + snap_dir * 10.0) < radius + 18.0 and p.can_be_hit(self):
						bitten = true
						p.take_damage(BITE, global_position - snap_dir * 10.0, self)
						break
			if mode_t <= 0.0:
				_set_mode("rest", REST)
				if not bitten:
					open_for(REST)
			return snap_dir * SNAP_SPEED
		"rest":
			if mode_t <= 0.0:
				_set_mode("close")
			return Vector2.ZERO
	if to.length() < REACH and (nav == null or nav.sees(global_position, target.global_position)):
		facing = to.normalized()
		snap_dir = facing
		_set_mode("windup", WINDUP)
		return Vector2.ZERO
	return _go(target.global_position, speed * pace(), delta)


## A blow while it crouches spoils the snap.
func _on_hit() -> void:
	if mode == "windup":
		_set_mode("rest", REST * 0.5)


func _anim() -> Array:
	var hs: Dictionary = _art_info().get("strips", {}).get("hit", {})
	if not hs.is_empty() and hit_anim < float(hs["frames"]) / float(hs["fps"]):
		return ["hit", hit_anim, false]
	match mode:
		"windup":
			return _fit("windup", 1.0 - mode_t / maxf(WINDUP, 0.01))
		"snap":
			return ["bite", SNAP - mode_t, false]
		"rest":
			return ["bite", SNAP + REST - mode_t, false]
	if velocity.length() > 12.0:
		return ["move", anim_time, true]
	return ["gnaw" if gnawing() else "idle", anim_time, true]


func _art_info() -> Dictionary:
	return Art.json(ITS_BOOK).get("actors", {}).get(kind, {})


func _art_tex(anim: String) -> Texture2D:
	var info := _art_info()
	return strip_tex(info.get("strips", {}).get(anim, {}).get("box"), str(info.get("sheet", "")))


func _art_key() -> String:
	return "mites/" + kind
