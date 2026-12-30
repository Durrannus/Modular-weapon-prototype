extends SceneTree
## Pictures of how attacks warn now that the red marks are gone (Darren, 29 December 2026: "all red marks gone"),
## and of the old marks beside them (Warn.MARKS = 1): the guardian's slam, a falling rock, the quake's cracks, the
## guardian's charge, the horned crab's charge, the cave crawler rearing, the burrower about to lunge.
## Each is set off in the arena and taken at a third, two thirds and the end of its warning.
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 --fixed-fps 60 -s tools/warn_shots.gd -- out=/tmp/warn
## Writes <out>/<what>_<new|old>_<1..3>.png, 480 x 300 round the warning (one world unit is two of its pixels).

const PlayerInput := preload("res://scripts/player_input.gd")
const Warn := preload("res://scripts/fx/warn.gd")
const Hazard := preload("res://scripts/cave/hazard.gd")
const EnemyScript := preload("res://scripts/enemy.gd")
const Crawler := preload("res://scripts/cave/crawler.gd")
const Burrower := preload("res://scripts/cave/burrower.gd")

const SIZE := Vector2i(480, 300)
var out := "/tmp/warn"
var boot: Node
var g: Node
var p: Node
var home := Vector2.ZERO


func _init() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out = a.substr(4)
	DirAccess.make_dir_recursive_absolute(out)
	boot = load("res://scenes/boot.tscn").instantiate()
	root.add_child(boot)
	_run()


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _save(name: String, at: Vector2) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = root.get_texture().get_image()
	var scale := float(img.get_width()) / root.get_visible_rect().size.x
	var c: Vector2 = (root.get_canvas_transform() * at) * scale
	var x := clampi(roundi(c.x) - SIZE.x / 2, 0, img.get_width() - SIZE.x)
	var y := clampi(roundi(c.y) - SIZE.y / 2, 0, img.get_height() - SIZE.y)
	img.get_region(Rect2i(Vector2i(x, y), SIZE)).save_png("%s/%s.png" % [out, name])
	print("took ", name)


func _hazard(what: String) -> Node2D:
	var h := Hazard.new()
	h.delay = 1.2
	match what:
		"slam":
			h.radius = 92.0
		"rock":
			h.radius = 58.0
			h.impact = "rock"
		"cracks":
			h.shape = "lane"
			h.width = 36.0
			h.length = 220.0
			h.impact = "crack"
			h.lock_before = h.delay
		"charge":
			h.shape = "lane"
			h.width = 60.0
			h.length = 260.0
			h.damage = 0.0
	# A picture hurts nobody (a lane that hurts is a crack, so it keeps a crumb; nobody stands on it).
	h.damage = 0.01 if what == "cracks" else 0.0
	g.world.add_child(h)
	h.global_position = home + Vector2(-50, 0) if h.shape == "lane" else home
	return h


func _foe(what: String) -> Node2D:
	var e
	match what:
		"crab_charge":
			e = EnemyScript.new()
			e.kind = "charger"
		"crawler":
			e = Crawler.new()
		"burrower":
			e = Burrower.new()
	e.position = home
	g.world.add_child(e)
	e.speed = 0.0
	e.contact_damage = 0.0
	return e


## Holds an enemy in its warning: `k` 0 to 1 through it.
func _hold(e: Node2D, what: String, k: float) -> void:
	e.velocity = Vector2.ZERO
	e.global_position = home
	match what:
		"crab_charge":
			e.state = "windup"
			e.state_timer = 0.6 * (1.0 - k)
			e.charge_dir = Vector2.RIGHT
		"crawler":
			e.mode = "rear"
			e.mode_t = Crawler.REAR_TIME * (1.0 - k)
		"burrower":
			e.mode = "warn"
			e.mode_t = Burrower.WARN_TIME * (1.0 - k)
			e.lunge_dir = Vector2.RIGHT


func _shoot(what: String, old: bool) -> void:
	Warn.MARKS = 1 if old else 0
	var tag := "%s_%s" % [what, "old" if old else "new"]
	if what in ["slam", "rock", "cracks", "charge"]:
		var h := _hazard(what)
		for n in [1, 2, 3]:
			while h.t < 1.2 * float(n) / 3.0 - 0.02:
				await _frames(1)
			await _save("%s_%d" % [tag, n], home + (Vector2(40, 0) if h.shape == "lane" else Vector2.ZERO))
		await _frames(30)
		return
	var e := _foe(what)
	for n in [1, 2, 3]:
		for f in 3:
			_hold(e, what, float(n) / 3.0 - 0.03)
			await _frames(1)
		await _save("%s_%d" % [tag, n], home)
	e.queue_free()
	await _frames(5)


func _run() -> void:
	await process_frame
	await process_frame
	boot._start("arena", [PlayerInput.make("script")])
	await _frames(10)
	g = boot.game
	p = g.player
	g.spawning = false
	g.hud.visible = false
	for e in get_nodes_in_group("enemies"):
		e.queue_free()
	home = g.ARENA.get_center()
	p.global_position = home + Vector2(-150, 60)
	p.reset_physics_interpolation()
	g.rig.snap()
	await _frames(20)
	for what in ["slam", "rock", "cracks", "charge", "crab_charge", "crawler", "burrower"]:
		for old in [false, true]:
			await _shoot(what, old)
	quit(0)
