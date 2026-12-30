extends SceneTree
## Pictures of the falling shadow (scripts/fx/warn.gd `shadow`) on the Highlands' grass by day, beside the player:
## a third, two thirds and the end of its warning, at the two sizes the game uses (a falling rock 58, the slam 92).
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 --fixed-fps 60 -s tools/shadow_shots.gd -- out=/tmp/shadow
const PlayerInput := preload("res://scripts/player_input.gd")
const Painter := preload("res://scripts/highlands/land_painter.gd")
const Highlands := preload("res://scripts/highlands/highlands.gd")
const LandLight := preload("res://scripts/highlands/land_light.gd")
const Warn := preload("res://scripts/fx/warn.gd")

const SIZE := Vector2i(480, 300)
var out := "/tmp/shadow"


class Mark extends Node2D:
	var radius := 58.0
	var k := 0.0
	func _draw() -> void:
		Warn.shadow(self, Vector2.ZERO, radius, k, 0.4, 3)


func _init() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out = a.substr(4)
	DirAccess.make_dir_recursive_absolute(out)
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


func _run() -> void:
	await physics_frame
	Painter.load_kit()
	LandLight.ALWAYS_DAY = 1
	var g = Highlands.new()
	g.inputs = [PlayerInput.make("script")]
	g.characters = [{"id": "character_1", "name": "Shots"}]
	g.world_save = {}
	g.world_seed = 424242
	g.with_foes = false
	g.with_events = false
	root.add_child(g)
	for k in 900:
		await physics_frame
		if g.players.size() > 0:
			break
	await _frames(240)
	if "ui" in g and g.ui != null:
		g.ui.visible = false
	var p = g.players[0]
	var mark := Mark.new()
	mark.z_index = 5
	p.get_parent().add_child(mark)
	for r in [58.0, 92.0]:
		mark.radius = r
		mark.global_position = p.global_position + Vector2(-r - 30.0, r + 50.0)
		for n in 3:
			mark.k = float(n + 1) / 3.0
			mark.queue_redraw()
			await _frames(2)
			await _save("shadow_grass_r%d_%d" % [int(r), n + 1], mark.global_position + Vector2(40.0, -40.0))
	quit(0)
