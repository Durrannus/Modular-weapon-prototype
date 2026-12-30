extends SceneTree
## NO LIGHT IS CUT OFF (version 138). Darren, 22 December 2026: "we don't want it to be cut off like the lantern
## was. We want to keep that for all lighting." Every kind of light the Highlands have is looked at in the running
## game, through the real shader: the lantern posts (by open ground, deep in a tunnel, in the Old Quarry), the cave
## mouth, the Roost's fire, an ember beside a cliff, and the small light everybody carries in a dark tunnel. The
## shader's switch `only_light` draws how much pool light each pixel takes as a grey; with everything but the land
## hidden, that picture may hold no STRAIGHT CUT: a run of pixels along one row or one column where the light jumps
## at once, as it did on the tiles' lines before. One jump is the land's own shape and is let be: where a wall's
## painted face meets the rock's top (the top edge of a wall, or the corner where a side wall begins), found with the
## shader's other switch `only_kind`. There the light follows the painted rock, which is what is wanted.
## The dark under the hill is looked at the same way wherever a place has both dark and open ground in view
## (`only_dark`): it fades in dithered steps and draws no band's edge across a tunnel's floor (`Cuts.steepest`).
##
## It needs a window:
##   xvfb-run -a godot --path . --rendering-driver opengl3 --fixed-fps 60 -s tests/light_cuts.gd [-- all out=<folder>/ only=<part of a name>]
## (`out=` keeps each place's picture and its light picture. `all`: every lantern post, beacon and grotto of the world,
## about ten minutes, for a change to the light itself.)
const PlayerInput := preload("res://scripts/player_input.gd")
const Painter := preload("res://scripts/highlands/land_painter.gd")
const Highlands := preload("res://scripts/highlands/highlands.gd")
const LandLight := preload("res://scripts/highlands/land_light.gd")
const LandMap := preload("res://scripts/highlands/land_map.gd")

const Cuts := preload("res://tests/cut_finder.gd")      # what a straight cut is: its STEP, SHARP and RUN

const CORNERS := [1, 13, 14, 21, 22, 28]

var out := ""
var all := false
var only := ""              # only=<part of a name>: just those places
var house := Vector2i.ZERO       # where the house with a gap in its wall stands
var fails := 0
var checks := 0


func _init() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out = a.substr(4)
		elif a.begins_with("only="):
			only = a.substr(5)
		all = all or a == "all"
	_run()


func _check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		fails += 1
	print(("ok    " if ok else "FAIL  ") + what)


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _go(g, at: Vector2) -> void:
	var p = g.players[0]
	p.get_up(at, 1.0)
	p.input.move = Vector2.ZERO
	g.rig.snap()
	g.land.prime()
	await _frames(30)
	g.land.settle()
	await _frames(10)


## Open ground to stand on beside a spot (world units).
func _beside(m, at: Vector2) -> Vector2:
	for off in [Vector2(-44, 4), Vector2(44, 4), Vector2(-30, 26), Vector2(30, 26), Vector2(0, 40), Vector2(-60, 0), Vector2(60, 0)]:
		var q: Vector2 = at + off
		if m.walkable(floori(q.x / 32.0), floori(q.y / 32.0)):
			return q
	return at + Vector2(0, 40)


## Everything but the land's own pictures out of sight (the player stays "visible", so their small light stays).
func _only_land(g, on: bool, kinds := false, dark := false) -> void:
	var keep := {}
	for key in g.land.chunks:
		var s = g.land.chunks[key]["sprite"]
		if s == null:
			continue
		(s.material as ShaderMaterial).set_shader_parameter("only_light", on and not kinds and not dark)
		(s.material as ShaderMaterial).set_shader_parameter("only_kind", on and kinds)
		(s.material as ShaderMaterial).set_shader_parameter("only_dark", on and dark)
		var n: Node = s
		while n != null:
			keep[n] = true
			n = n.get_parent()
	if not on:
		return
	# (The Roost's smoke is shown again every tick, so it is told to draw nothing.)
	if g.folk != null and g.folk.smoke != null:
		g.folk.smoke.folk = null
		g.folk.smoke.queue_redraw()
	# (So is the falling snow, in whose tunnel by the Hound Den the small light stands: its flakes are no band.)
	if g.snowfall != null:
		g.snowfall.modulate.a = 0.0
	var todo: Array = [root]
	while not todo.is_empty():
		var n: Node = todo.pop_back()
		# (A layer under something hidden still draws, so everything is gone through.)
		if n is CanvasLayer:
			(n as CanvasLayer).visible = false
		elif n in g.players:
			(n as CanvasItem).modulate.a = 0.0
		elif n is CanvasItem and not keep.has(n):
			(n as CanvasItem).visible = false
		for c in n.get_children():
			todo.append(c)


## Looks at one place. `lit` false: there is no light in it, only the dark is looked at.
func _look(g, name: String, stand: Vector2, lit := true) -> void:
	if only != "" and not only in name:
		return
	await _go(g, stand)
	await _frames(6)
	if out != "":
		root.get_texture().get_image().save_png(out + name + ".png")
	_only_land(g, true)
	await _frames(4)
	var img := root.get_texture().get_image()
	if out != "":
		img.save_png(out + name + "_light.png")
	var most := 0
	var probe := img.duplicate() as Image
	probe.convert(Image.FORMAT_L8)
	for b in probe.get_data():
		most = maxi(most, b)
	_only_land(g, true, true)
	await _frames(4)
	var kinds := root.get_texture().get_image()
	if out != "":
		kinds.save_png(out + name + "_kinds.png")
	kinds.convert(Image.FORMAT_L8)
	var cuts := Cuts.cuts(probe.get_data(), kinds.get_data(), probe.get_width(), probe.get_height())
	_check(most > 60 or not lit, "%s: there is light to look at (the brightest %d of 255)" % [name, most])
	_check(cuts.is_empty(), "%s: no light is cut off in a straight line%s" % [name, Cuts.words(cuts)])
	# The dark under the hill is light too: it comes on in dithered steps as a pool goes out, with no band's edge
	# drawn across a tunnel's floor (the shader's third switch, `only_dark`).
	_only_land(g, true, false, true)
	await _frames(4)
	var shade := root.get_texture().get_image()
	if out != "":
		shade.save_png(out + name + "_dark.png")
	shade.convert(Image.FORMAT_L8)
	var least := 255
	var top := 0
	for b in shade.get_data():
		least = mini(least, b)
		top = maxi(top, b)
	if top - least > 60:
		var steep := Cuts.steepest(shade.get_data(), shade.get_width(), shade.get_height())
		var edge := Cuts.faint(shade.get_data(), shade.get_width(), shade.get_height(), 1.0 - LandLight.DEEP)
		_check(edge[0] < Cuts.FAINT, "%s: and no faint edge where it ends (the light changes by %.2f of itself along a %s at %d, %d; under %.2f)" % [name, edge[0], edge[3], edge[1], edge[2], Cuts.FAINT])
		_check(steep < Cuts.BAND, "%s: the dark under the hill fades in, with no band's edge (its steepest step %.3f of the whole, under %.2f)" % [name, steep, Cuts.BAND])
	_only_land(g, false)
	# (What was hidden stays hidden: only the land is looked at from here on.)


## A lit house at night (30 December): the lantern beside its wall lights the floor right up to it, nothing at all on the
## grass outside, and through a gap in the wall it spills out as softly as any other light.
func _house(g) -> void:
	if only != "" and not only in "a house":
		return
	var s := Vector2i(-1, -1)
	for ty in range(20, LandMap.SIZE - 20):
		for tx in range(20, LandMap.SIZE - 20):
			if s.x >= 0 or g.map.kind(tx, ty) != LandMap.GRASS:
				continue
			var clear := true
			for y in range(-1, 7):
				for x in range(-4, 8):
					if clear and (not g.map.walkable(tx + x, ty + y) or g.homes.why_not("wall_wood", Vector2i(tx + x, ty + y), Vector2i(-1, -1)) != ""):
						clear = false
			for l in g.map.lamps + LandLight.extra:
				clear = clear and Vector2(float(l["x"]) / 16.0 - tx, float(l["y"]) / 16.0 - ty).length() > 24.0
			if clear:
				s = Vector2i(tx, ty)
	_check(s.x >= 0, "there is room for a house")
	if s.x < 0:
		return
	house = s
	for y in 5:
		for x in 7:
			if (x == 0 or y == 0 or x == 6 or y == 4) and Vector2i(x, y) != Vector2i(0, 2):
				g.homes.put("wall_wood", s + Vector2i(x, y), Vector2i(-1, -1), 0, -1, true)
			elif x > 0:
				g.homes.put("floor_plank", s + Vector2i(x, y), Vector2i(-1, -1), 0, -1, true)
	g.homes.put("tin_lantern", s + Vector2i(5, 2), Vector2i(-1, -1), 0, -1, true)
	g.homes.put("tin_lantern", s + Vector2i(1, 2), Vector2i(-1, -1), 0, -1, true)
	await _look(g, "a house with a gap in its wall", (Vector2(s) + Vector2(3.5, 2.5)) * 32.0)
	_only_land(g, true)
	await _frames(4)
	var img := root.get_texture().get_image()
	img.convert(Image.FORMAT_L8)
	var lit := {"in": 0, "out": 0, "gap": 0}
	# (From the canvas to the picture itself: the window's own transform also holds the black bars of a screen of another
	# shape, xvfb-run's own 1280 x 1024 for one, and the picture has none.)
	var to: Transform2D = Transform2D.IDENTITY.scaled(Vector2(img.get_size()) / root.get_visible_rect().size) * root.get_canvas_transform()
	for y in range(s.y * 16 - 24, (s.y + 5) * 16 + 24):
		for x in range((s.x - 3) * 16, (s.x + 10) * 16):
			var p := Vector2(x - s.x * 16, y - s.y * 16) + Vector2(0.5, 0.5)
			var px := Vector2i(to * ((Vector2(s) * 16.0 + p) * 2.0))
			if px.x < 0 or px.y < 0 or px.x >= img.get_width() or px.y >= img.get_height():
				continue
			var v := int(img.get_pixelv(px).r * 255.0)
			if p.x > 5.0 * 16.0 and p.x < 6.0 * 16.0 and absf(p.y - 40.0) < 8.0:
				lit["in"] = maxi(lit["in"], v)
			elif p.x < 0.0 and absf(p.y - 40.0) < 8.0:
				lit["gap"] = maxi(lit["gap"], v)
			elif p.x > 6.0 * 16.0 + 11.0 or p.y < 5.0 or p.y > 4.0 * 16.0 + 11.0:
				lit["out"] = maxi(lit["out"], v)
	_check(lit["in"] > 60 and lit["gap"] > 60, "a house's lantern lights its floor (%d of 255) and the grass outside a gap (%d)" % [lit["in"], lit["gap"]])
	_check(lit["out"] <= 1, "and nothing of it shows outside its walls (the brightest %d)" % lit["out"])


## The keepers' beacons, lit, and a grotto of each kind, dug open (version 173); with `all`, every one of them.
func _fillers(g) -> void:
	var fires: Array = g.beacons.spots if all else [g.beacons.spots[0], g.beacons.spots[-1]]
	for s in fires:
		s.lit = true
		s.fire.visible = true
	g.beacons._lights()
	for s in fires:
		await _look(g, "a keepers' beacon %d" % (g.beacons.spots.find(s) + 1), s.foot + Vector2(50, 50))
	for kind in ["crystal", "cache", "bats", "frozen"]:
		var of: Array = g.cracks.spots.filter(func(s): return s.plan["kind"] == kind)
		for k in of.size() if all else mini(of.size(), 1):
			for t: Vector2i in of[k].way:
				g.map.dig(t.x, t.y)
				g.land.changed(t)
				g.foes.nav.tile_changed(t)
				g.dug_at(t)
			await _look(g, "a grotto: %s %d" % [kind, k + 1], (Vector2(of[k].way[-1]) + Vector2(0.5, -0.4)) * 32.0)


## A TORCH IN THE HAND (version 173), carried step by step along a cliff's foot, round a corner of rock in a tunnel, and in at
## a house's doorway, its bearer standing between the pixels as walkers do: at no step may its light be cut off in a line.
func _carried(g, cliff: Vector2i, lamps: Array) -> void:
	if only != "" and not only in "carried":
		return
	g.tools.bag_of(0).add("wall_torch", 1)
	g.tools.put_on(0, "wall_torch")
	g.tools._choose(0, g.tools.hotbar_slot(0, "wall_torch"))
	var by := Vector2(float(lamps[CORNERS[0] - 1]["x"]), float(lamps[CORNERS[0] - 1]["y"])) * 2.0
	for walk in [["along a cliff", (Vector2(cliff) + Vector2(-2.6, 0.4)) * 32.0, Vector2(13.3, 2.1)], ["round a corner", by - Vector2(70, 8), Vector2(17.7, 3.3)],
			["in at a doorway", (Vector2(house) + Vector2(-1.6, 2.6)) * 32.0, Vector2(12.3, 0.0)]]:
		_only_land(g, false)
		await _go(g, walk[1])
		var bad := 0
		var most := 0
		var words := ""
		for k in 9:
			var p = g.players[0]
			p.global_position = walk[1] + walk[2] * float(k)
			await _frames(3)
			_only_land(g, true)
			await _frames(2)
			var lit := _round_player(g)
			_only_land(g, true, true)
			await _frames(2)
			var kinds := _round_player(g)
			if out != "":
				lit.save_png(out + "carried %s %d_light.png" % [walk[0], k])
			for b in lit.get_data():
				most = maxi(most, b)
			var cuts := Cuts.cuts(lit.get_data(), kinds.get_data(), lit.get_width(), lit.get_height())
			if not cuts.is_empty():
				bad += 1
				words += " step %d%s" % [k, Cuts.words(cuts)]
		_check(most > 60 and bad == 0, "a torch carried %s is never cut off in a straight line (9 steps, the brightest %d of 255)%s" % [walk[0], most, words])
	g.tools.hold_weapon(0)
	await _frames(20)


## The picture on the screen round the first player, as far as a light in the hand reaches, in greys.
func _round_player(g) -> Image:
	var img := root.get_texture().get_image()
	var to: Transform2D = Transform2D.IDENTITY.scaled(Vector2(img.get_size()) / root.get_visible_rect().size) * root.get_canvas_transform()
	var mid := Vector2i(to * (g.players[0].global_position as Vector2))
	img = img.get_region(Rect2i(mid - Vector2i(180, 150), Vector2i(360, 300)).intersection(Rect2i(Vector2i.ZERO, img.get_size())))
	img.convert(Image.FORMAT_L8)
	return img


## The Shale Wyrm's round (version 173: its lanterns' pools over their own faint glow): from its middle, by its wall and on
## the way in, and then the wall and the way again with a torch in the hand.
func _wyrms_round(g) -> void:
	if not g.deep.ok() or (only != "" and not only in "the Wyrm's round"):
		return
	g.find_room(int(g.deep.plan["veil"]))
	var way: Array = g.deep.plan["way"]
	var in_way := (Vector2(way[way.size() / 2]) + Vector2(0.5, 0.5)) * 32.0
	var spot := func(deg: float) -> Vector2: return g.deep.home + Vector2.from_angle(deg_to_rad(deg)) * 7.0 * 32.0
	await _look(g, "the Wyrm's round, its middle", g.deep.home)
	for deg in [-60.0, 40.0, 160.0]:
		await _look(g, "the Wyrm's round, by its wall at %d" % int(deg), spot.call(deg))
	await _look(g, "the Wyrm's round, the way in", in_way)
	g.tools.bag_of(0).add("wall_torch", 1)
	g.tools.put_on(0, "wall_torch")
	g.tools._choose(0, g.tools.hotbar_slot(0, "wall_torch"))
	await _look(g, "the Wyrm's round, by its wall with a torch in the hand", spot.call(-125.0))
	await _look(g, "the Wyrm's round, the way in with a torch in the hand", in_way)
	g.tools.hold_weapon(0)
	await _frames(20)


## A torch hung on the rock in a dug tunnel, and many torches close together.
func _torches(g, lamps: Array) -> void:
	for l in lamps:
		var t := Vector2i(int(l["x"]) / 16, int(l["y"]) / 16)
		for d in range(1, 9):
			var up := t + Vector2i(0, -d)
			if not g.map.is_rock(up.x, up.y):
				continue
			if d < 2 or g.homes.put("wall_torch", up, up + Vector2i(0, 1), 0, -1, true) != "":
				break
			await _look(g, "a torch hung on the rock", (Vector2(up) + Vector2(0.5, 1.6)) * 32.0)
			for k in 12:
				g.homes.put("wall_torch", t + Vector2i(k % 4 - 1, k / 4 - 1), Vector2i(-1, -1), 0, -1, true)
			await _look(g, "a dozen torches together", (Vector2(t) + Vector2(0.5, 0.5)) * 32.0)
			return


## Torches and lanterns (lantern posts until version 173) beside a corner of rock, one side of it lit and the other in shadow (`CORNERS`: six of the 58 in this
## world, in the map's order, where until version 173 the light stopped along the tile's edge for 25 to 33 pixels, as it
## did at one of the six beacons and two of the fourteen grottos); with `all`, every post.
func _corners(g, lamps: Array) -> void:
	for k in lamps.size():
		if all or k + 1 in CORNERS:
			await _look(g, "lantern post %d" % (k + 1), _beside(g.map, Vector2(float(lamps[k]["x"]), float(lamps[k]["y"])) * 2.0))


## Pale floor in the Hound Den by torchlight (30 December, seen in the film for version 173): the snow under the hole in the
## roof and in the snowed-in store takes the flame's colour and keeps its own light and dark. It burnt out to one plain
## patch: a sixth and a tenth of what is round the torch had no colour left. (Asked first: later the floors are hidden.)
func _pale(g) -> void:
	if only != "" and not only in "pale floor":
		return
	g.tools.bag_of(0).add("wall_torch", 1)
	g.tools.put_on(0, "wall_torch")
	for place in ["hall", "store"]:
		await _go(g, g.den.hunt.middle(place))
		g.tools._choose(0, g.tools.hotbar_slot(0, "wall_torch"))
		await _frames(30)
		var img := root.get_texture().get_image()
		img.convert(Image.FORMAT_RGB8)
		img = img.get_region(Rect2i(img.get_width() / 2 - 120, img.get_height() / 2 - 120, 240, 220))
		if out != "":
			img.save_png(out + "pale floor, %s.png" % place)
		var px := img.get_data()
		var burnt := 0
		var bright := 0
		for i in range(0, px.size(), 3):
			burnt += int(mini(px[i], mini(px[i + 1], px[i + 2])) >= 215)
			bright += int(px[i] >= 150)
		var all_of := float(px.size() / 3)
		_check(bright / all_of > 0.1 and burnt / all_of < 0.01, "the Den's %s by torchlight: its snow is lit (%.0f%% of what is round the torch) and none of it burnt out (%.1f%%)" % [place, 100.0 * bright / all_of, 100.0 * burnt / all_of])
	g.tools.hold_weapon(0)
	await _frames(20)


func _run() -> void:
	await physics_frame
	Painter.load_kit()
	var g = Highlands.new()
	g.inputs = [PlayerInput.make("script")]
	g.world_seed = 424242
	g.with_foes = false
	g.welcome = false
	g.with_events = false
	root.add_child(g)
	await _frames(10)
	LandLight.fixed = 1.0           # night: the fire, the cave mouth and embers burn
	var m = g.map
	g.players[0].unhurt = true
	await _pale(g)
	# A torch or a lantern where each of the land's lantern posts stood until version 173 (land_dark.gd): the one nearest
	# open ground, the one furthest from it, the Old Quarry's.
	var lamps: Array = []
	for t in g.posts:
		if g.homes.put("tin_lantern" if lamps.size() % 3 == 2 else "wall_torch", Vector2i(int(t["x"]) / 16, int(t["y"]) / 16), Vector2i(-1, -1), 0, -1, true) == "":
			lamps.append(t)
	var quarry: Vector2 = Vector2(m.sites["quarry"]["at"]) * 32.0 if m.sites.has("quarry") else Vector2.ZERO
	var near_open = null
	var near_d := 99
	var deep = null
	var deep_d := 0
	var at_quarry = null
	var q_d := INF
	for t in lamps:
		var tx := int(t["x"]) / 16
		var ty := int(t["y"]) / 16
		var near := 99
		for dy in range(-8, 9):
			for dx in range(-8, 9):
				if m.kind(tx + dx, ty + dy) in [LandMap.GRASS, LandMap.SCRUB, LandMap.HEATH, LandMap.PATH]:
					near = mini(near, absi(dx) + absi(dy))
		var qd := (Vector2(float(t["x"]), float(t["y"])) * 2.0).distance_to(quarry)
		if qd < q_d:
			q_d = qd
			at_quarry = t
		if near < near_d:
			near_d = near
			near_open = t
		if near > deep_d:
			deep_d = near
			deep = t
	_check(lamps.size() > 3, "torches and lanterns stand where the land had lantern posts (%d of %d)" % [lamps.size(), g.posts.size()])
	for pair in [["a lantern by open ground", near_open], ["a lantern deep in a tunnel", deep], ["the Old Quarry's lantern", at_quarry]]:
		if pair[1] != null:
			var foot := Vector2(float(pair[1]["x"]), float(pair[1]["y"])) * 2.0
			await _look(g, str(pair[0]), _beside(m, foot))
	# The cave mouth (the forge's light spilling out) and the Roost's fire.
	await _look(g, "the cave mouth", Vector2(m.mouth.x * 32 + 16, (m.mouth.y + 2) * 32 + 20))
	if g.folk != null:
		await _look(g, "the Roost's fire", g.folk.fire_feet() + Vector2(70, 30))
	# An ember, set down on open ground right under a cliff (the land's own fall wherever the dusk puts them).
	var mouth := Vector2i(m.mouth)
	var spot := Vector2i(-1, -1)
	var best := INF
	for ty in range(mouth.y - 40, mouth.y + 40):
		for tx in range(mouth.x - 40, mouth.x + 40):
			if not m.walkable(tx, ty) or m.kind(tx, ty) == LandMap.FLOOR or not LandMap.rocky(m.kind(tx, ty - 1)) or not LandMap.rocky(m.kind(tx + 1, ty)):
				continue
			var d := Vector2(tx - mouth.x, ty - mouth.y).length()
			if d > 12.0 and d < best:
				best = d
				spot = Vector2i(tx, ty)
	_check(spot.x >= 0, "there is open ground in a cliff's corner for an ember")
	if spot.x >= 0:
		var at := Vector2(spot.x * 16 + 8, spot.y * 16 + 8)
		LandLight.extra.append({"x": at.x, "y": at.y - 2.0, "r": 40.0, "night": true, "fire": true, "strength": 0.8, "ember": true})
		g.land.lights_changed()
		await _look(g, "an ember under a cliff", at * 2.0 + Vector2(-70, 40) if m.walkable(spot.x - 2, spot.y + 1) else at * 2.0 + Vector2(0, 34))
	await _corners(g, lamps)
	await _torches(g, lamps)
	# The daylight's end in a tunnel's mouth, with no lamp by it (the lights put down there are taken up again).
	for k in [lamps.find(near_open), lamps.find(at_quarry)]:
		var t := Vector2i(int(lamps[k]["x"]) / 16, int(lamps[k]["y"]) / 16)
		g.homes.take_down({"what": "thing", "k": t.y * LandMap.SIZE + t.x, "tile": t})
		await _look(g, "the daylight's end in a tunnel %d" % (k + 1), _beside(m, Vector2(float(lamps[k]["x"]), float(lamps[k]["y"])) * 2.0), false)
	await _fillers(g)
	# Somebody's own small light, in a dug tunnel no lamp reaches: beside a wall, and in a corner.
	var dark := Vector2i(-1, -1)
	for l in lamps:
		var tx := int(l["x"]) / 16
		var ty := int(l["y"]) / 16
		for r in range(6, 14):
			for dir in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var q: Vector2i = Vector2i(tx, ty) + dir * r
				if m.kind(q.x, q.y) != LandMap.FLOOR or not LandMap.rocky(m.kind(q.x - 1, q.y)):
					continue
				var lit := false
				for l2 in lamps:
					if Vector2(float(l2["x"]) / 16.0 - q.x, float(l2["y"]) / 16.0 - q.y).length() < 5.5:
						lit = true
				if not lit:
					dark = q
					break
			if dark.x >= 0:
				break
		if dark.x >= 0:
			break
	_check(dark.x >= 0, "there is a dug tunnel no lamp reaches")
	if dark.x >= 0:
		await _look(g, "the small light you carry, by a tunnel's wall", Vector2(dark.x * 32 + 6, dark.y * 32 + 16))
	# Version 142 (Darren: "player has some sort of glow on them too which shouldnt be there"): on open ground, far from
	# every lamp, nobody lights the ground they stand on, by day or by night.
	var plain := Vector2i(-1, -1)
	for ty in range(20, LandMap.SIZE - 20):
		for tx in range(20, LandMap.SIZE - 20):
			if plain.x >= 0 or m.kind(tx, ty) != LandMap.GRASS:
				continue
			var clear := true
			for d in [Vector2i(-7, 0), Vector2i(7, 0), Vector2i(0, -5), Vector2i(0, 5), Vector2i(-4, -3), Vector2i(4, 3), Vector2i(4, -3), Vector2i(-4, 3), Vector2i(-2, 0), Vector2i(2, 0)]:
				clear = clear and not LandMap.rocky(m.kind(tx + d.x, ty + d.y)) and m.kind(tx + d.x, ty + d.y) != LandMap.FLOOR
			for l in m.lamps + LandLight.extra:
				clear = clear and Vector2(float(l["x"]) / 16.0 - tx, float(l["y"]) / 16.0 - ty).length() > 24.0
			if clear:
				plain = Vector2i(tx, ty)
	_check(plain.x >= 0, "there is open ground far from any lamp")
	for held in [0.0, 1.0]:
		LandLight.fixed = held
		await _go(g, (Vector2(plain) + Vector2(0.5, 0.5)) * 32.0)
		_only_land(g, true)
		await _frames(6)
		var img := root.get_texture().get_image()
		img.convert(Image.FORMAT_L8)
		var most := 0
		for y in range(img.get_height() / 2 - 90, img.get_height() / 2 + 90):
			for x in range(img.get_width() / 2 - 120, img.get_width() / 2 + 120):
				most = maxi(most, int(img.get_pixel(x, y).r * 255.0))
		_check(most <= 1, "standing on the open moor %s, no light goes with you (the brightest round you %d of 255)" % ["by night" if held > 0.0 else "by day", most])
		_only_land(g, false)
	LandLight.fixed = 1.0
	await _wyrms_round(g)
	await _house(g)
	await _carried(g, spot, lamps)
	print("\n%d checks, %d failed" % [checks, fails])
	quit(1 if fails > 0 else 0)
