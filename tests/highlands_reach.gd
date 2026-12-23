extends SceneTree
## Checks that everything on the land that can be taken or used can be got at from the front: somebody walks up to it,
## stands before it within its reach, and is in plain sight there (the test bot, 23 December: the goat hides at the
## hunter's hide could only be taken from behind the tent, where nobody sees you).
##   godot --headless --path . --fixed-fps 60 -s tests/highlands_reach.gd [-- seeds=1,2,3] [all]     (all: say what is well too)

const PlayerInput := preload("res://scripts/player_input.gd")
const Highlands := preload("res://scripts/highlands/highlands.gd")
const LandMap := preload("res://scripts/highlands/land_map.gd")
const Landing := preload("res://scripts/highlands/landing.gd")
const Painter := preload("res://scripts/highlands/land_painter.gd")
const Art := preload("res://scripts/art.gd")
const Save := preload("res://scripts/save.gd")

const SEEDS := [424242, 1, 460260, 12345]      # (each had something nobody could get at; 66 lands were gone through once)
const TILE := 32.0
const ROUND := 7                     # tiles looked at each way
const STEP := 4.0
const BODY := 16.0                   # a player's circle
const GIVE := 4.0                    # what rock stands back (land_view.gd)
const LOOK := Vector2(22, 40)        # what is drawn of somebody, up from their feet
const FEET := 14.0
const SEEN := 0.6                    # the share of them that nothing may cover
const COMING := 256                  # places in a stretch somebody can come from: four tiles' worth
## What lies flat (one stands on it) and what is come upon from whichever side its way in is.
const ANY_SIDE := ["Search the remains", "Take a loose bone", "Look at the boards"]

var fails := 0
var checks := 0
var loud := false
var _pictures := {}


func _init() -> void:
	Save.root = "user://scratch_reach_checks_%d" % OS.get_process_id()
	_run()


func _check(ok: bool, what: String) -> void:
	checks += 1
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok:
		fails += 1


func _run() -> void:
	await process_frame
	var seeds: Array = SEEDS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("seeds="):
			seeds = Array(a.substr(6).split(",")).map(func(s): return int(s))
		loud = loud or a == "all"
	for s in seeds:
		await _land(s)
	print("%d checks, %d failed" % [checks, fails])
	quit(1 if fails > 0 else 0)


func _land(seed_value: int) -> void:
	Art.seen = []
	var g = Highlands.new()
	g.inputs = [PlayerInput.make("script")]
	g.world_seed = seed_value
	g.welcome = false
	g.with_events = false
	root.add_child(g)
	for i in 4:
		await physics_frame
	paused = false
	await process_frame
	await process_frame
	# The hidden rooms count as found, and a bothy's roof fades over whoever is inside.
	for v in g.map.veils.size():
		g.map.unveil(v)
	var roofs := {}
	for b in g.sites.sites:
		if b.kind == "bothy":
			roofs[b.nodes["shell"]] = true
	# What stops you that is not the land's own, and what is drawn that stands: each by its place.
	var solids: Array = []
	var chunks := {}
	for key in g.land.chunks:
		chunks[g.land.chunks[key]["body"]] = true
	for b in g.find_children("*", "StaticBody2D", true, false):
		if not chunks.has(b) and b.collision_layer & 4:
			for c in b.get_children():
				if c is CollisionShape2D and not c.disabled and c.shape != null:
					var r: Rect2 = c.shape.get_rect()
					solids.append(Rect2(c.global_position + r.position, r.size))
	var pictures: Array = []
	var had := {}
	for e in Art.seen:
		var n = e[0]
		if is_instance_valid(n) and n.is_inside_tree() and n.is_visible_in_tree() and n.z_index == 0 and not roofs.has(n) and not had.has([n, e[1]]):
			had[[n, e[1]]] = true
			pictures.append([n.global_position.y + 14.0, Rect2(n.global_position + (e[1] as Rect2).position, (e[1] as Rect2).size)])
	Art.seen = null
	var bad := {}
	var n := 0
	for it in g.interactables:
		var at: Vector2 = it["at"]
		var t := Vector2i((at / TILE).floor())
		if not at.is_finite() or not g.map.region.has_point(t) or at == Vector2.ZERO or str(it["text"]) == "Take the Forge Spark":      # (a Spark lies in the rock: you dig your way to it)
			continue
		n += 1
		var why := _front(g, it, solids, pictures)
		if why != "":
			bad[str(it["text"])] = (bad.get(str(it["text"]), []) as Array) + ["%s: %s" % [t, why]]
		elif loud:
			print("      %s at %s" % [it["text"], t])
	_check(n > 40 and bad.is_empty(), "world %d: all %d things to take or use can be got at from the front" % [seed_value, n])
	for text in bad:
		print("      %s %s" % [text, bad[text]])
	root.remove_child(g)
	g.queue_free()
	for i in 3:
		await physics_frame


## Why nobody can stand before it, or "".
func _front(g, it: Dictionary, solids: Array, pictures: Array) -> String:
	var at: Vector2 = it["at"]
	var middle := Vector2i((at / TILE).floor())
	var from := Vector2(middle - Vector2i(ROUND, ROUND)) * TILE
	var wide := int(float(ROUND * 2 + 1) * TILE / STEP) + 1
	var window := Rect2(from, Vector2.ONE * float(wide) * STEP).grow(BODY)
	var boxes: Array = solids.filter(func(r): return r.intersects(window))
	var near: Array = Landing._things(g, at)
	for row in near:
		if (row["solid"] as Rect2).size.x > 0.0:
			boxes.append(row["solid"])
	var open := func(x: int, y: int) -> bool: return g.map.walkable(x, y)
	for y in range(middle.y - ROUND - 1, middle.y + ROUND + 2):
		for x in range(middle.x - ROUND - 1, middle.x + ROUND + 2):
			if not open.call(x, y):
				var l := GIVE if open.call(x - 1, y) else 0.0
				var u := GIVE if open.call(x, y - 1) else 0.0
				boxes.append(Rect2(x * TILE + l, y * TILE + u, TILE - l - (GIVE if open.call(x + 1, y) else 0.0), TILE - u - (GIVE if open.call(x, y + 1) else 0.0)))
	var free := PackedByteArray()
	free.resize(wide * wide)
	free.fill(1)
	for r: Rect2 in boxes:
		var a := ((r.position - from - Vector2(BODY, BODY)) / STEP).ceil()
		var b := ((r.end - from + Vector2(BODY, BODY)) / STEP).floor()
		for y in range(maxi(int(a.y), 0), mini(int(b.y), wide - 1) + 1):
			for x in range(maxi(int(a.x), 0), mini(int(b.x), wide - 1) + 1):
				var p := from + Vector2(x, y) * STEP
				if p.distance_to(p.clamp(r.position, r.end)) < BODY - 0.1:
					free[y * wide + x] = 0
	var shows: Array = pictures.filter(func(p): return p[1].intersects(window))
	for row in near:
		if row["picture"].size != Vector2(52, 72) and row["picture"].size != Vector2(28, 48):
			continue                     # (the land's own things come with their pictures, below)
		shows.append([(row["foot"] as Vector2).y, row["picture"]])
	var chunk := float(LandMap.CHUNK) * TILE
	for cy in range(floori(window.position.y / chunk), floori(window.end.y / chunk) + 2):
		for cx in range(floori(window.position.x / chunk), floori(window.end.x / chunk) + 1):
			for t in g.map.things_in(cx, cy):
				var row := Landing._row(g.map, t)
				if not row.is_empty() and (row["picture"] as Rect2).intersects(window):
					var snow := Painter.snowy_thing(g.map, t)
					shows.append([(row["foot"] as Vector2).y, row["picture"], _picture(g, str(t["n"]), snow), bool(t.get("f", false))])
	var why := "nowhere to stand within reach"
	var reach := float(it["radius"])
	for y in wide:
		for x in wide:
			var p := from + Vector2(x, y) * STEP
			if free[y * wide + x] == 0 or p.distance_to(at) >= reach:
				continue
			if not (str(it["text"]) in ANY_SIDE) and (p.y < at.y - 2.0 or absf(p.x - at.x) > p.y - at.y + 20.0):
				if why == "nowhere to stand within reach":
					why = "only from behind or from its end"
				continue
			var feet := p + Vector2(0, FEET)
			var look := Rect2(feet - Vector2(LOOK.x * 0.5, LOOK.y), LOOK)
			var over := 0.0
			var by := Rect2()
			for s in shows:
				if float(s[0]) > feet.y:
					var a := look.intersection(s[1]).get_area() / look.get_area()
					if a > over and s.size() > 2:
						a = _covers(look, s)
					if a > over:
						over = a
						by = s[1]
			if over > 1.0 - SEEN:
				why = "in front, but hidden (by %s, %s from it)" % [by.size, by.get_center() - at]
				continue
			if not _comes(free, wide, y * wide + x):
				if not why.begins_with("in front, but hidden"):
					why = "in front, but shut in"
				continue
			return ""
	return why


func _picture(g, name: String, snow: bool) -> Image:
	var key := name + ("@" if snow else "")
	if not _pictures.has(key):
		_pictures[key] = g.land.thing_texture(name, 0, snow and not Painter.art_info(name, true).is_empty()).get_image()
	return _pictures[key]


## The share of `look` that a thing's picture really paints over: `s` is [foot, where it is drawn, its picture, mirrored].
func _covers(look: Rect2, s: Array) -> float:
	var r: Rect2 = s[1]
	var img: Image = s[2]
	var hit := 0
	var all := 0
	for j in 20:
		for i in 11:
			all += 1
			var p := look.position + (Vector2(i, j) + Vector2(0.5, 0.5)) * 2.0
			if r.has_point(p):
				var q := Vector2i(((p - r.position) / r.size * Vector2(img.get_size())).floor()).min(img.get_size() - Vector2i.ONE)
				if s[3]:
					q.x = img.get_width() - 1 - q.x
				if img.get_pixelv(q).a > 0.5:
					hit += 1
	return float(hit) / float(all)


## Is it part of a stretch somebody can come from?
func _comes(free: PackedByteArray, wide: int, at: int) -> bool:
	var seen := {at: true}
	var todo: Array = [at]
	var k := 0
	while k < todo.size() and todo.size() < COMING:
		var i: int = todo[k]
		k += 1
		for d in [1, -1, wide, -wide]:
			var u: int = i + d
			if u >= 0 and u < free.size() and free[u] == 1 and not seen.has(u) and (absi(d) > 1 or u / wide == i / wide):
				seen[u] = true
				todo.append(u)
	return todo.size() >= COMING
