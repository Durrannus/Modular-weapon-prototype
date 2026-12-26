extends SceneTree
## How the player turns while attacking, walks on the slant and stands to dig and to chop (version 166, Darren's test of
## 26 December: "when attacking the player feels kinda lockedd to a direction", "player doesnt walk visually correct when
## moving down left and up right", "player still looks a little in the wall when mining and holding a direction to walk",
## "chopping trees has same problem as mining player clips into it").
##
## godot --headless --path . --fixed-fps 60 -s tests/turning.gd
const Highlands := preload("res://scripts/highlands/highlands.gd")
const Player := preload("res://scripts/player.gd")
const PlayerInput := preload("res://scripts/player_input.gd")
const Tools := preload("res://scripts/highlands/tools.gd")
const Save := preload("res://scripts/save.gd")
const SwingBuild := preload("res://scripts/weapon/swing_build.gd")

var checks := 0
var failed := 0
var g
var p
var first := Vector2.ZERO        # where they stood as the world opened


func _init() -> void:
	Save.root = "user://check_turning"
	_run()


func _check(ok: bool, what: String) -> void:
	checks += 1
	failed += 0 if ok else 1
	print(("ok    " if ok else "FAIL  ") + what)


func _ticks(n: int) -> void:
	for i in n:
		await physics_frame


func _run() -> void:
	await process_frame
	g = Highlands.new()
	g.inputs = [PlayerInput.make("script")]
	g.world_seed = 424242
	g.with_foes = false
	g.welcome = false
	g.with_events = false
	root.add_child(g)
	await _ticks(10)
	p = g.players[0]
	first = p.global_position
	p.input.kind = "net"            # (nothing but what this script says; "script" would look the way it walks)
	p.input.using_pad = false
	await _views()
	await _swings()
	await _room("pickaxe")
	await _room("axe")
	print("%d checks, %d failed" % [checks, failed])
	quit(1 if failed > 0 else 0)


## Open ground with nothing standing near, in world units.
func _open_spot() -> Vector2:
	var taken := {}
	for t in g.map.things:
		taken[Vector2i(int(t["x"]) >> 4, int(t["y"]) >> 4)] = true
	var home := Vector2i((first / 32.0).floor())
	for r in range(4, 90):
		for k in range(-r, r + 1):
			for at in [home + Vector2i(k, r), home + Vector2i(k, -r), home + Vector2i(r, k), home + Vector2i(-r, k)]:
				if _clear(at, taken) and _bare(at):
					return Vector2(at) * 32.0 + Vector2(16, 16)
	_check(false, "(there is open ground)")
	return first


func _clear(at: Vector2i, taken: Dictionary) -> bool:
	for y in range(-3, 5):
		for x in range(-3, 4):
			if not g.map.walkable(at.x + x, at.y + y) or taken.has(at + Vector2i(x, y)):
				return false
	return true


## Nothing solid there that isn't one of the land's own things either (what a place has put down, an animal).
func _bare(at: Vector2i) -> bool:
	var box := RectangleShape2D.new()
	box.size = Vector2(180, 180)
	var ask := PhysicsShapeQueryParameters2D.new()
	ask.shape = box
	ask.transform = Transform2D(0.0, Vector2(at) * 32.0 + Vector2(16, 16))
	ask.collision_mask = p.collision_mask
	ask.exclude = [p.get_rid()]
	return p.get_world_2d().direct_space_state.intersect_shape(ask, 1).is_empty()


func _stand(at: Vector2) -> void:
	p.input.move = Vector2.ZERO
	p.input.attack_held = false
	p.global_position = at
	p.velocity = Vector2.ZERO
	await _ticks(50)


## Walking each of the eight ways: which picture, and whether it is mirrored.
func _views() -> void:
	print("WALKING ON THE SLANT")
	var c := _open_spot()
	var want := {Vector2(0, 1): ["down", false], Vector2(1, 1): ["down", false], Vector2(-1, 1): ["down", true],
		Vector2(0, -1): ["up", false], Vector2(-1, -1): ["up", false], Vector2(1, -1): ["up", true],
		Vector2(1, 0): ["right", false], Vector2(-1, 0): ["left", true]}
	for way in want:
		await _stand(c)
		# (From straight up or down, as a thumb goes: on the slant the front and back views are kept.)
		p.input.move = Vector2(0, way.y) if way.y != 0.0 else way
		p.input.aim_offset = p.input.move * 100.0
		await _ticks(6)
		p.input.move = (way as Vector2).normalized()
		p.input.aim_offset = p.input.move * 100.0
		await _ticks(12)
		_check(p.facing == want[way][0] and p.body_left == want[way][1] and p._body_now().get("scale", Vector2.ONE).x * (-1.0 if want[way][1] else 1.0) > 0.0,
				"walking %s: the view from %s, %s" % [str(way), want[way][0], "mirrored, so he looks where he goes" if want[way][1] else "as drawn"])
	# A thumb trembling round the slant does not flick the body to and fro.
	await _stand(c)
	p.input.move = Vector2(0, 1)
	await _ticks(8)
	var turns := 0
	var was: String = p.facing
	for n in 30:
		p.input.move = Vector2.from_angle(PI * 0.25 + (0.05 if n % 2 == 0 else -0.05))
		p.input.aim_offset = p.input.move * 100.0
		await _ticks(1)
		turns += 0 if p.facing == was else 1
		was = p.facing
	_check(turns <= 1, "a thumb trembling round the slant does not flick the body (%d turns)" % turns)
	p.input.move = Vector2.ZERO


## One click of the attack button.
func _strike() -> void:
	p.input.attack_pressed = true
	await _ticks(1)
	p.input.attack_pressed = false


func _wait_for(what: Callable, most: int) -> int:
	for n in most:
		if what.call():
			return n
		await _ticks(1)
	return -1


func _swings() -> void:
	print("A BLOW AND THE WAY YOU LOOK")
	var c := _open_spot()
	for head in ["tin_sabre", "tin_blade", "tin_maul"]:
		if not await _arm(head):
			continue
		# The aim goes elsewhere while the blow is still coming: the blow goes with it.
		await _stand(c)
		p.input.aim_offset = Vector2(100, 0)
		await _ticks(6)
		await _strike()
		_check(p.current_step >= 0 and p.facing == "right", "%s: a blow to the right begins" % head)
		p.input.aim_offset = Vector2(0, -100)
		await _wait_for(func(): return p.hit_time < 0.0 or p.hit_time - p.step_elapsed < 0.02, 200)
		_check(p.anim_dir.y < -0.9 and p.facing == "up", "%s: the aim gone up before it lands, the blow goes up (%s)" % [head, str(p.anim_dir.snapped(Vector2(0.01, 0.01)))])
		# (just before it lands it is settled)
		p.input.aim_offset = Vector2(-100, 0)
		await _ticks(1)
		_check(p.anim_dir.y < -0.9, "%s: from %.2f s before it lands it stays" % [head, Player.AIM_UNTIL])
		await _wait_for(func(): return p.current_step < 0, 200)
		# Running the other way once it has landed: the body turns soon after, not when all is over.
		await _stand(c)
		p.input.move = Vector2.RIGHT
		p.input.aim_offset = Vector2(100, 0)
		await _ticks(12)
		await _strike()
		await _wait_for(func(): return p.hit_time < 0.0, 200)
		var rest: float = p.step_duration - p.step_hit_at
		p.input.move = Vector2.LEFT
		p.input.aim_offset = Vector2(-100, 0)
		var n := await _wait_for(func(): return p.facing == "left", 200)
		var took := float(n) / 60.0
		_check(n >= 0 and took >= rest * Player.FACE_FREE - 0.05 and took <= rest * Player.FACE_FREE + 0.12,
				"%s: turned to run the other way %.2f s after the blow landed (%.2f of the swing were left)" % [head, took, rest])
		await _wait_for(func(): return p.current_step < 0, 200)
		p.input.move = Vector2.ZERO
	await _ticks(30)


## The weapon with this tin head in player 1's hand.
func _arm(head: String) -> bool:
	var fits := ["tin_haft", "tin_weight"] if head == "tin_maul" else ["tin_grip", "tin_knob"]
	g.builds[0].set_data([head, fits[0], fits[1], ["", "", ""]])
	g.builds[0].changed.emit()
	g.tools.hold_weapon(0)
	await _ticks(30)
	var ok: bool = str(g.builds[0].get_data()[0]) == head
	_check(ok, "(the %s is in hand)" % head)
	return ok


## Digging into a rock face and chopping a tree, the way toward it held down all the while: the body keeps its room, the
## work gets done, and it isn't pushed about while it swings.
func _room(tool: String) -> void:
	print("ROOM FOR THE %s" % tool.to_upper())
	for d in [Vector2i(0, 1), Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1)]:
		var way := Vector2(d)
		var at := _face(d) if tool == "pickaxe" else _tree()
		if at == Vector2.INF:
			_check(false, "(nothing to work on toward %s)" % str(d))
			continue
		await _stand(at if tool == "pickaxe" else at - way * 60.0)
		_check(g.tools.hold_tool(0, tool), "(the %s in hand)" % tool)
		p.input.move = way
		p.input.aim_offset = way * 100.0
		await _ticks(40)               # (pushed up against it)
		p.input.attack_held = true
		p.input.attack_pressed = true
		await _ticks(1)
		p.input.attack_pressed = false
		var least := 999.0
		var most_back := 0.0
		var asked := 0.0
		var was: Vector2 = p.global_position
		for n in 200:
			await _ticks(1)
			if p.work_gap > 0.0 and p.tool_dir != Vector2.ZERO:
				asked = maxf(asked, p.work_gap)
				var gap: float = Player._way_to(p.work_box, p.global_position, p.tool_dir)
				if n > 25 and gap >= 0.0:
					least = minf(least, gap - p.work_gap)
			most_back = maxf(most_back, (was - p.global_position).dot(way))
			was = p.global_position
		p.input.attack_held = false
		p.input.move = Vector2.ZERO
		_check(asked > 0.0 and least > -2.5 and least < 900.0, "%s, %s: held against it he keeps his room (asked %.0f, never more than %.1f nearer)" % [tool, str(d), asked, maxf(-least, 0.0)])
		_check(most_back <= Player.STEP_BACK / 60.0 + 0.6, "(he steps back, he isn't thrown: %.2f a tick at most)" % most_back)
		await _ticks(40)
		_check(p.work_gap == 0.0, "(and with the tool still, nothing holds him off)")


## The middle of an open tile with rock on its `way` side, three wide and three deep, and open ground on the other.
func _face(way: Vector2i) -> Vector2:
	var side := Vector2i(way.y, way.x).abs()
	var taken := {}
	for t in g.map.things:
		taken[Vector2i(int(t["x"]) >> 4, int(t["y"]) >> 4)] = true
	var home := Vector2i((g.map.mouth as Vector2i))
	for r in range(3, 120):
		for k in range(-r, r + 1):
			for at in [home + Vector2i(k, r), home + Vector2i(k, -r), home + Vector2i(r, k), home + Vector2i(-r, k)]:
				if _is_face(at, way, side, taken):
					return Vector2(at) * 32.0 + Vector2(16, 16)
	return Vector2.INF


func _is_face(at: Vector2i, way: Vector2i, side: Vector2i, taken: Dictionary) -> bool:
	for s in range(-2, 3):
		for d in range(-3, 4):
			var q := at + side * s + way * d
			if g.map.is_rock(q.x, q.y) != (d > 0) or (d <= 0 and (taken.has(q) or not g.map.walkable(q.x, q.y))):
				return false
	return true


## A pine put on open ground, alone: where its foot is.
func _tree() -> Vector2:
	var c := _open_spot()
	var t := {"n": "pine_2", "x": int(c.x / 2.0), "y": int(c.y / 2.0), "f": false}
	g.map.add_thing(t)
	g.land.changed(Vector2i(int(t["x"]) >> 4, int(t["y"]) >> 4))
	g.land.settle()
	return Vector2(float(t["x"]), float(t["y"])) * 2.0
