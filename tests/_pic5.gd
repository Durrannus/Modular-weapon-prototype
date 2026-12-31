extends SceneTree
## stills of a way: seed= form= way= night= land= ; /tmp/f/5/<seed>_<way>_<night+2*land>_<0..7>.png
const Highlands := preload("res://scripts/highlands/highlands.gd")
const Biomes := preload("res://scripts/highlands/biomes.gd")
const PlayerInput := preload("res://scripts/player_input.gd")
const LL := preload("res://scripts/highlands/land_light.gd")
const WorldGen := preload("res://scripts/highlands/world_gen.gd")
const Breath := preload("res://scripts/breath.gd")
var g
func _init() -> void: _run()
func _run() -> void:
	var a := {"seed": "7", "form": "0", "way": "0", "night": "0", "land": "0"}
	for q in OS.get_cmdline_user_args():
		a[q.split("=")[0]] = q.split("=")[1]
	await process_frame
	Biomes.ON = true
	Breath.REST = 0.0
	Biomes.ForestLife.FOES = 0
	Biomes.NEAR = 5000.0 if a["land"] == "1" else -1.0
	LL.ALWAYS_DAY = 1 - int(a["night"])
	if a["night"] == "1": LL.fixed = 1.0
	g = Highlands.new()
	g.inputs = [PlayerInput.make("script")]
	g.world_seed = int(a["seed"])
	if int(a["form"]) > 0: g.world_save = {"seed": g.world_seed, "count": 2, "land": WorldGen.GEN, "form": int(a["form"])}
	g.with_events = false
	g.welcome = false
	root.add_child(g)
	g.foes.on = false
	var b: Dictionary = g.biomes.all[0]
	if a["land"] == "1":
		while b["state"] != "here": await process_frame
	var line: Array = b["ways"][int(a["way"])]["line"]
	var spots: Array = [line[-1], line[-2], line[-3], line[line.size() / 2], line[3], line[2], line[1] + Vector2(0, 8), line[1] + Vector2(0, 3)]
	if a["land"] == "1": spots = [line[1], line[0], line[0] + Vector2(0, -6), line[0] + Vector2(0, -11), line[0] + Vector2(0, -16), line[0] + Vector2(0, -22), line[0] + Vector2(-9, -14), line[0] + Vector2(9, -14)]
	for k in 8:
		var at: Vector2 = spots[k]
		var free: Vector2i = g.foes.nav.nearest_free(Vector2i(at.floor()), 8)
		if free != Biomes.LandMap.NOWHERE: at = Vector2(free) + Vector2(0.5, 0.5)
		g.players[0].global_position = at * 32.0
		for i in 3: await physics_frame
		g.rig.snap(); g.land.settle()
		for i in 70: await process_frame
		root.get_texture().get_image().save_png("/tmp/f/5/%s_%s_%d_%d.png" % [a["seed"], a["way"], int(a["night"]) + 2 * int(a["land"]), k])
	quit()
