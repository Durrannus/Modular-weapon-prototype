extends "res://tests/online_highlands.gd"
## Another biome laid while two play (scripts/highlands/biomes.gd): one goes near it and the other stays at home, one computer is
## much slower at laying it than the other, and it must be put in on the same tick on both; meanwhile one falls and is carried
## off. Then both walk in it. tests/online_biomes.sh plays that, and again from the worlds as they were saved in the
## middle and at the end: a friend who joins then has the same land.
##   mid=/file.json end=/file.json    (host) where to put the world as it stood half way in, and at the end
##   dawdle=12                        seconds this computer takes longer to lay it
##   there                            the world's players have been in it: it must be there from the start

const Biomes := preload("res://scripts/highlands/biomes.gd")
const ForestJob := preload("res://scripts/forest/forest_job.gd")

var files := {}
var there := false
var came_at := -1
var in_at := -1


func _initialize() -> void:
	Biomes.ON = true
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=", true, 1)
		match kv[0]:
			"mid", "end": files[kv[0]] = kv[1]
			"dawdle": ForestJob.SLOW = float(kv[1])
			"there": there = true
	super()


func _write(what: String) -> void:
	if role == "host" and files.has(what):
		var d: Dictionary = g._world_now().duplicate()
		d["unsaved"] = false                             # (as in a written save)
		var f := FileAccess.open(files[what], FileAccess.WRITE)
		f.store_string(JSON.stringify(d))
		f.close()


func _said_ready() -> Array:
	return g.biomes.all[0]["ready"].keys()


func _life() -> void:
	var b: Dictionary = g.biomes.all[0]
	var box: Rect2i = b["box"]
	g.biomes.came.connect(func(_id): came_at = session.tick)
	for p in g.players:
		p.unhurt = true
	await _rest(60)
	if there != (b["state"] == "here"):
		print("FAIL: as the world opens the forest is \"%s\"" % b["state"])
	var one_first := 0
	if not there:
		if me == 1:
			Net.command(["test_go", float(box.get_center().x) * TILE, float(box.end.y + 100) * TILE])
		while not over and b["state"] == "far":
			await _step()
		if me == 1:
			await _rest(30)
			Net.command(["test_fall"])                     # (whoever came near falls, and gets up at home)
		while not over and b["state"] == "laying":
			await _step()
			one_first += 1 if _said_ready().size() == 1 else 0
		in_at = session.tick
		while not over and int(b["row"]) < 100 and b["state"] == "in":
			await _step()
		_write("mid")
		if me == 0:
			var far: Vector2 = Vector2(g.map.region.end - Vector2i(60, 60)) * TILE
			Net.command(["test_go", far.x, far.y])         # (and the other is carried off while the rows go in)
		while not over and b["state"] != "here":
			await _step()
		print("[%s] one was ready %d ticks before the other; put in from tick %d, there at tick %d" % [role, one_first, in_at, came_at])
	# In it, each at a place of their own, then together.
	var its = b["own"]
	for turn in 4:
		if over:
			break
		var at: Vector2 = its.places[(turn * 2 + (me if turn < 3 else 0)) % its.places.size()]["door"] if its.places[0]["door"] is Vector2 else Vector2(its.places[0]["door"])
		Net.command(["test_go", at.x * TILE, at.y * TILE])
		await _rest(20)
		for k in 6:
			await _walk_to(_me().global_position + Vector2.from_angle(rng.randf() * TAU) * 160.0, 20.0, 90)
	_count("walked in the forest")
	await _rest(120)
	if not b["been"] or b["view"] == null or b["view"].chunks.is_empty():
		print("FAIL: they were in it, and it is not known or not to be seen")
	_write("end")
	Net.command(["test_done"])
	while not over and through.size() < g.players.size():
		await _step()
	over = true
	print("[%s] the forest's ground: %d" % [role, _ground(box)])
	_report(b["state"] == "here" and b["been"])


func _ground(box: Rect2i) -> int:
	var all := PackedByteArray()
	for y in range(box.position.y, box.end.y):
		var i := LandMap.key(box.position.x, y)
		all.append_array(g.map.kinds.slice(i, i + box.size.x))
		all.append_array(g.map.thick.slice(i, i + box.size.x))
	return hash(all)
