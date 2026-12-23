extends SceneTree
## The weapons' meters (scripts/weapon/meters.gd, scripts/ui/meter_row.gd): Focus fills with hits, drops when you are
## hurt and quickens the sword; Force fills, stuns the next enemy hit and empties, and doubles the blow on a boss; every
## weapon has its meter in the same place under the health bar.
##   godot --headless --path . --fixed-fps 60 -s tests/weapon_meters.gd

const PlayerInput := preload("res://scripts/player_input.gd")
const EnemyScript := preload("res://scripts/enemy.gd")
const Meters := preload("res://scripts/weapon/meters.gd")
const MeterRow := preload("res://scripts/ui/meter_row.gd")
const SwingBuild := preload("res://scripts/weapon/swing_build.gd")
const HandArt := preload("res://scripts/weapon/hand_art.gd")

var m
var p
var checks := 0
var fails := 0


func _init() -> void:
	m = load("res://scripts/main.gd").new()
	m.inputs = [PlayerInput.make("script")]
	root.add_child(m)
	_run()


func _check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		fails += 1
		print("FAIL: " + what)


func _foe(boss := false):
	var e = EnemyScript.new()
	e.kind = "rattlecrown" if boss else "slime"
	m.world.add_child(e)
	e.global_position = p.global_position + Vector2(40, 0)
	e.max_hp = 1000000.0
	e.hp = e.max_hp
	e.set_physics_process(false)
	return e


func _take(kind: String) -> void:
	m.builds[0].take(kind)
	await physics_frame
	await physics_frame


## The glint on the weapon's head (version 147, the Overseer: "The glint must sit on the head, and never on top of the body
## when the player faces away"): in every blow, each way round, it is on a drawn pixel's row and column of the head, and
## it is laid under the part of the body that is in front of the weapon.
func _glint_with_the_body() -> void:
	var who: String = p.character
	p.character = "man"
	for kind in ["sword", "hammer"]:
		await _take(kind)
		var on := 0
		var off := 0
		var under := 0
		var none := 0
		for way in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]:
			p._reset_combo()
			p.input.stick_aim = way
			for k in 150:
				p.input.attack_pressed = k % 10 < 5
				await physics_frame
				var b: Dictionary = p._body_now()
				var at: int = p._head_layer(b)
				if at < 0:
					none += 1
					continue
				var l: Array = b["layers"][at]
				var hand: Dictionary = p._blow_look(p._held())["hand"]
				var spot: Vector2 = HandArt.middle_of(l, kind == "hammer") - (l[2] as Vector2)
				var img: Image = (l[0] as Texture2D).get_image().get_region(Rect2i(l[1]))
				var hit := false
				for d in [Vector2i.ZERO, Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1)]:
					var px: Vector2i = Vector2i(spot) + d
					hit = hit or (Rect2i(Vector2i.ZERO, img.get_size()).has_point(px) and img.get_pixelv(px).a > 0.5)
				on += 1 if hit else 0
				off += 0 if hit else 1
				for j in range(at + 1, (b["layers"] as Array).size()):
					if b["layers"][j][0] == hand["over"]:
						under += 1
						break
		p.input.attack_pressed = false
		_check(on > 300 and off == 0, "the %s's glint is on its head in every blow (%d on it, %d off, %d with no head to see)" % [kind, on, off, none])
		_check(under == on, "and under what of the body is in front of it (%d of %d)" % [under, on])
		p.weapon_glint(1.0)
		_check(not p.head_glint.is_empty(), "it is drawn with the body, not over it")
		for k in 40:
			await process_frame
	p.character = who


## A real swing at an enemy beside the player: what it lost.
func _swing(e) -> float:
	var had: float = e.hp
	p._reset_combo()
	p.weapon["crit"] = 0.0
	p.input.stick_aim = Vector2.RIGHT
	e.global_position = p.global_position + Vector2(40, 0)
	p.input.attack_pressed = true
	for k in 90:
		await physics_frame
		p.input.attack_pressed = false
		if e.hp < had:
			break
	return had - e.hp


func _run() -> void:
	await physics_frame
	await physics_frame
	p = m.players[0]
	m.enemies_paused = true if "enemies_paused" in m else false
	var t = p.meters
	await _take("sword")
	_check(t.kind == "sword" and t.fill == 0.0 and t.pace() == 1.0, "a sword in the hand has an empty Focus")
	var e = _foe()
	t.landed([e])
	var one: float = t.fill
	_check(one > 0.0, "a hit fills Focus (%.3f)" % one)
	t.landed([e, _foe()])
	_check(t.fill - one > one and t.fill - one < one * 1.6, "a second enemy in one swing adds less than the first")
	var boss = _foe(true)
	_check(boss.is_boss(), "(a boss to hit)")
	t.fill = 0.0
	t.landed([boss])
	_check(absf(t.fill - one * Meters.FOCUS_BOSS) < 0.001, "a boss fills it slower (%.3f against %.3f)" % [t.fill, one])
	t.fill = 0.6
	t.hurt()
	_check(absf(t.fill - 0.35) < 0.001 and t.lost > 0.2, "being hurt knocks a quarter off (%.2f)" % t.fill)
	t.fill = 0.1
	t.hurt()
	_check(t.fill == 0.0, "and never below nothing")
	t.fill = 0.99
	t.landed([e])
	_check(t.focused > 0.0 and t.pace() > 1.1 and t.shown() > 0.95, "full: Focused, and faster (%.2f times)" % t.pace())
	var left: float = t.focused
	t.hurt()
	t.landed([e])
	_check(t.focused == left and t.fill == 0.0, "nothing knocks Focused off, and it does not fill meanwhile")
	for k in 60:
		await physics_frame
	_check(t.focused < left - 0.9 and t.focused > left - 1.1, "it runs out in its own time")
	t.focused = 0.02
	await physics_frame
	await physics_frame
	_check(t.focused == 0.0 and t.pace() == 1.0, "and then the sword is as fast as before")
	# Every sword and hammer type fills its bar in about the same time (a blow is worth its weight).
	t.empty()
	var hit := await _swing(e)
	_check(hit > 0.0 and t.fill > 0.0, "a real swing that lands fills it (%.0f damage, %.3f)" % [hit, t.fill])
	t.fill = 0.5
	await _take("hammer")
	_check(t.kind == "hammer" and t.fill == 0.0, "another weapon in the hand starts empty")
	t.landed([e])
	one = t.fill
	t.fill = 0.0
	t.landed([boss])
	_check(absf(t.fill - one * Meters.FORCE_BOSS) < 0.001 and is_equal_approx(Meters.FORCE_BOSS, 0.25), "Force: a boss fills it at a quarter of the rate")
	t.hurt()
	_check(t.fill > 0.0, "being hurt takes no Force")
	t.fill = 1.0
	_check(t.full() and t.blow(e) == 1.0, "a full Force does not make an ordinary enemy's blow bigger")
	t.spent_tick = -1
	e.stun_time = 0.0
	t.landed([e])
	_check(e.stun_time >= Meters.FORCE_STUN - 0.01 and t.fill == 0.0, "it stuns the enemy it hits, and empties (%.1f s)" % e.stun_time)
	await physics_frame
	t.fill = 1.0
	_check(t.blow(boss) == Meters.FORCE_BLOW and t.fill == 0.0, "on a boss the blow does double, and it empties")
	t.landed([boss])
	_check(t.fill == 0.0, "(that blow does not start the next bar)")
	await physics_frame
	# In a real swing: the same blow, empty and full.
	e.queue_free()
	for k in 60:
		await physics_frame
	t.fill = 0.0
	var plain := await _swing(boss)
	for k in 80:
		await physics_frame
	t.fill = 1.0
	var big := await _swing(boss)
	_check(plain > 0.0 and big > plain * 1.7, "a real blow on a boss: %.0f empty, %.0f with a full Force" % [plain, big])
	t.fill = 1.0
	p.is_down = true
	await physics_frame
	_check(t.fill == 0.0, "falling empties it")
	p.is_down = false
	# One place for all four, and the numbers are read as they stand (Forge Sparks raise what a quiver and a staff hold).
	for kind in ["sword", "hammer", "bow", "staff"]:
		await _take(kind)
		_check(MeterRow.has(p) and MeterRow.room(p) == MeterRow.DROP, "the %s's meter is under the health bar" % kind)
		var at: Vector2 = p.head_spot()
		_check(p.stowed or kind == "bow" or (at != Vector2.INF and at.distance_to(p.global_position) < 90.0), "(and its glint would be at the %s in the hand)" % kind)
	await _glint_with_the_body()
	await _take("bow")
	var was: int = p.QUIVER
	p.set("QUIVER", 41)
	_check(p.quiver_most() >= 41 and p.quiver_most() > MeterRow.PICTURED, "a big quiver is drawn as one bar in cuts")
	p.set("QUIVER", was)
	_check(m.hud.has_method("_draw_meter") and p.quiver_on_hud, "the count is on the HUD, not at the archer's feet too")
	print("RESULT: %d checks, %d failed" % [checks, fails])
	quit(0 if fails == 0 else 1)
