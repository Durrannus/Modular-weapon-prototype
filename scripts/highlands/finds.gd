extends Node2D
## The keepers' finds (version 110): a thread or a unique part lying at a named place, for each character to take
## once. The fix list's group 7, items 22 to 24, and the Bible's places for them: the Wider thread "hidden in Keeper's
## Watchpost near the keeper's journal" (19 November), the Split thread "on a keepers' shrine at the bottom of the Old
## Quarry pit, reached by rebuilding the collapsed scaffolds with the mallet while scavenging goblins attack" (30
## November), the Shale Limbs in Echo Gorge's sealed alcove (30 November, Claude's in the Highlands doc).
##
## Split lies in the Shale Wyrm's hoard under the Old Quarry since version 172 (Darren, 29 December: "split at the wyrm boss
## reward"; `move`, deep_quarry_plan.gd `split_spot`; until then in the room behind the rockfall) and Wider in the
## Watchpost's locked cellar (watchpost_plan.gd): each tells `plan` its spot, and nobody sees or takes a find while its room is shut (`shut_in`).
## The third, the Cliffstone Limbs, is one of the four uniques now and lies in a chest (uniques.gd). Each is on a slab of
## grey shale. The slab and the thing on it are drawn here in code until the Art builder draws them.
##
## A character takes it once: it goes on to their `owned` (the parts and fittings they can use at the forge), which
## their save keeps. It lies there for as long as anybody playing has still to take it, so the world's save holds
## nothing about it. (A character who can use every part, as the test ones can, has it already.)
##
## Taken, it rises off its slab and fades, as a Forge Spark does (forge_sparks.gd), and the bare slab stays: until 23
## December a weapon's white burst flashed and the stone vanished with the thread.

const Art := preload("res://scripts/art.gd")
const LandMap := preload("res://scripts/highlands/land_map.gd")
const LootPlan := preload("res://scripts/highlands/loot_plan.gd")
const SwingBuild := preload("res://scripts/weapon/swing_build.gd")
const SwordArt := preload("res://scripts/weapon/sword_art.gd")
const Sfx := preload("res://scripts/sfx.gd")

## What lies where. by: the kit things it lies beside, the first kind the place has (the one nearest the place's
## middle whose name starts so: the cairns are "cairn_0" and "cairn_1"; a Watchpost too cramped for its cairn has only
## its posts), or "cut" (the Quarry's old cut, WorldGen's `sites.quarry.cut`). With none of them, by the middle.
const FINDS := [
	{"id": "wider", "site": "watchpost", "by": ["cairn", "post"], "name": "the Wider thread"},
	{"id": "split", "site": "quarry", "by": ["cut"], "name": "the Split thread"},
]
const UNIT := Art.PIXEL
const SORT_BIAS := 14.0          # as land_view.gd: players sort by their middle, things by their feet
const REACH := 54.0              # how near it you stand to take it
const NEAR := 4.0                # tiles: a spot this near where it should lie will do
const BY_REACH := 5.0            # tiles: the thing it lies by stands within the place, or this far past its edge
const GLINT_EVERY := 1.7         # the thing on the slab glints this often
const LEAVES := 0.6              # seconds a taken thing rises and fades in (as a Forge Spark: forge_sparks.gd) ...
const RISES := 6.0               # ... and how far, in art pixels (a Spark's 14 of the new look's)

var game                         # the Highlands scene (its `owned`, interactables, loot to say things, save_now)
var world: Node2D                # the y-sorted layer everything stands in
var players: Array = []
var spots: Array = []            # [{id, name, site, tile, foot, node, leaving (seconds left of a taken one's rise)}]
var clock := 0.0


## Where each find lies on this land: [{id, name, site, tile, foot}]. Worked out from the land as it was made (as the
## chests are), clear of the chests, the waystone and Pip's camp.
## `fixed`: {a find's id: the tile it lies on}, for a find whose place has been built.
static func plan(map: LandMap, chest_plan: Array, folk_plan: Dictionary, fixed: Dictionary = {}) -> Array:
	var avoid: Array = []
	for c in chest_plan:
		if c.get("tile") is Vector2i:
			avoid.append(c["tile"])
	for key in ["stone", "pip", "roost"]:
		var f = folk_plan.get(key, {})
		if f is Dictionary and f.get("tile") is Vector2i:
			avoid.append(f["tile"])
	var out: Array = []
	for f in FINDS:
		var site := str(f["site"])
		if not map.sites.has(site):
			continue
		if fixed.get(str(f["id"])) is Vector2i:
			var on: Vector2i = fixed[str(f["id"])]
			out.append({"id": str(f["id"]), "name": str(f["name"]), "site": site, "tile": on, "foot": Vector2(on.x * 16 + 8, on.y * 16 + 12), "fixed": true})
			continue
		var s: Dictionary = map.sites[site]
		var p: Dictionary = map.pockets[int(s["pocket"])]
		var middle: Vector2 = p["at"]
		var want := middle
		if "cut" in f["by"] and s.has("cut"):
			var cut: Rect2i = s["cut"]
			want = Vector2(cut.position) + Vector2(cut.size) * 0.5
		else:
			for by in f["by"]:
				var best_d := maxf(float(p["rx"]), float(p["ry"])) + BY_REACH
				for th in map.things:
					if not str(th["n"]).begins_with(str(by)):
						continue
					var t := Vector2(float(th["x"]) / 16.0, float(th["y"]) / 16.0)
					if t.distance_to(middle) < best_d:
						best_d = t.distance_to(middle)
						want = t + Vector2(0.0, 1.6)      # (in front of it, as you look at it)
				if want != middle:
					break
		# The roomiest ground near the spot, but not far from it: a tighter spot much nearer wins (a gorge is narrow).
		var tile := LandMap.NOWHERE
		var tile_d := INF
		for need in [9, 6, 4]:
			var t := LootPlan._stand(map, middle, want, maxf(float(p["rx"]), float(p["ry"])), need, avoid)
			if t == LandMap.NOWHERE:
				continue
			var d := (Vector2(t) + Vector2(0.5, 0.5)).distance_to(want)
			if tile == LandMap.NOWHERE or d < tile_d - 1.5:
				tile = t
				tile_d = d
			if tile_d <= NEAR:
				break
		if tile == LandMap.NOWHERE:
			continue
		avoid.append(tile)
		out.append({"id": str(f["id"]), "name": str(f["name"]), "site": site, "tile": tile, "foot": Vector2(tile.x * 16 + 8, tile.y * 16 + 12)})
	return out


## Find `id` lies on another tile than was planned.
static func move(plan_: Array, id: String, tile: Vector2i) -> void:
	for f in plan_:
		if str(f["id"]) == id and tile != LandMap.NOWHERE:
			f["tile"] = tile
			f["foot"] = Vector2(tile.x * 16 + 8, tile.y * 16 + 12)


func setup(plan_: Array) -> void:
	for f in plan_:
		var spot: Dictionary = (f as Dictionary).duplicate()
		var n := Node2D.new()
		n.position = (spot["foot"] as Vector2) * UNIT - Vector2(0, SORT_BIAS)
		world.add_child(n)
		var k := spots.size()
		n.draw.connect(func() -> void: _draw_spot(n, k))
		spot["node"] = n
		spot["leaving"] = 0.0
		spots.append(spot)
		if game != null and "interactables" in game:
			game.interactables.append({"at": (spot["foot"] as Vector2) * UNIT - Vector2(0, 10), "radius": REACH, "lift": 44.0,
				"text": "Take %s" % spot["name"], "can": func(i): return not shut_in(k) and not has(i, k), "use": func(i): take(i, k)})
	_refresh()


## Does find k lie in a room nobody has opened yet (watchpost_plan.gd's cellar)? Then it is not seen.
func shut_in(k: int) -> bool:
	var t: Vector2i = spots[k]["tile"]
	return game != null and "map" in game and game.map != null and game.map.veil_at(t.x, t.y) >= 0


## Has player i taken find k (or can they use everything)?
func has(i: int, k: int) -> bool:
	if game == null or not ("owned" in game) or i < 0 or i >= (game.owned as Array).size() or k < 0 or k >= spots.size():
		return true
	var o = game.owned[i]
	if not (o is Array) or str(spots[k]["id"]) in o:
		return true
	# (A part found here is carried to the forge in the inventory since version 137: carried, it is had.)
	return "tools" in game and game.tools != null and i < game.tools.hands.size() and game.tools.bag_of(i).count("part:%s:0" % str(spots[k]["id"])) > 0


## Is find k still to be taken by anybody playing?
func wanted(k: int) -> bool:
	for i in players.size():
		if is_instance_valid(players[i]) and not has(i, k):
			return true
	return false


## Does find k lie there to be seen and taken? (Its slab is seen either way, once its room is open.)
func lies(k: int) -> bool:
	return wanted(k) and not shut_in(k)


## Player i takes find k. False if they had it.
func take(i: int, k: int) -> bool:
	if has(i, k):
		return false
	var id := str(spots[k]["id"])
	var who := "You" if players.size() == 1 else "Player %d" % (i + 1)
	var line := "%s found %s: thread it on a rune at the forge" % [who, spots[k]["name"]]
	if SwingBuild.FITTINGS.has(id):
		(game.owned[i] as Array).append(id)        # (a thread is the forge's at once: it is no inventory thing)
	else:
		# A part goes into the inventory, and the forge keeps it once it is taken there (version 137). (With no
		# inventories, the forge keeps it at once.)
		line = "%s found %s, a unique bow part: take it to the forge" % [who, spots[k]["name"]]
		if "tools" in game and game.tools != null:
			if game.tools.bag_of(i).add("part:%s:0" % id, 1) < 1:
				if "loot" in game and game.loot != null:
					game.loot.say("Your inventory is full")
				return false
		else:
			(game.owned[i] as Array).append(id)
			line = "%s found %s, a unique bow part: fit it at the forge" % [who, spots[k]["name"]]
	if "loot" in game and game.loot != null:
		game.loot.say(line)
	Sfx.play(game, "pickup", -6.0, 0.9)
	Sfx.play(game, "click", -10.0, 1.6)
	spots[k]["leaving"] = LEAVES
	_refresh()
	if game.has_method("save_now"):
		game.save_now()
	return true


func _refresh() -> void:
	for k in spots.size():
		var n: Node2D = spots[k]["node"]
		if is_instance_valid(n):
			n.visible = not shut_in(k)
			n.queue_redraw()


func _process(delta: float) -> void:
	clock += delta
	for k in spots.size():
		var n: Node2D = spots[k]["node"]
		if not is_instance_valid(n):
			continue
		n.visible = not shut_in(k)
		var going := float(spots[k]["leaving"])
		spots[k]["leaving"] = maxf(going - delta, 0.0)
		if n.visible and (going > 0.0 or wanted(k)):
			n.queue_redraw()                       # (the last of a taken one too; then the bare slab stands still)


## The picture of what lies there: a thread's ring or a part's own icon.
func picture(k: int) -> Texture2D:
	var id := str(spots[k]["id"])
	if SwingBuild.FITTINGS.has(id):
		return Art.texture("spirit/threads/%s_icon.png" % id)
	return SwordArt.lying(id)          # (a part's approved picture, lying across: version 121)


## One find: a slab of grey shale on the ground with the thing lying flat on it, and a glint now and then so it can
## be found; a taken one rising off it and fading, then the slab alone. (Claude's stand-in drawing, in art pixels: the forge's pictures, laid down and made smaller.)
func _draw_spot(n: Node2D, k: int) -> void:
	n.draw_set_transform(Vector2(0, SORT_BIAS), 0.0, Vector2(UNIT, UNIT))
	# Its shadow, then the slab: a flat stone, darker at its front edge.
	n.draw_colored_polygon(PackedVector2Array([Vector2(-10, -1), Vector2(10, -1), Vector2(11, 1), Vector2(-11, 1)]), Color(0.05, 0.04, 0.07, 0.45))
	n.draw_colored_polygon(PackedVector2Array([Vector2(-9, -5), Vector2(8, -6), Vector2(10, -3), Vector2(9, -1), Vector2(-9, -1), Vector2(-10, -3)]),
		Color("#5f6668"))
	n.draw_colored_polygon(PackedVector2Array([Vector2(-8, -5), Vector2(7, -6), Vector2(9, -4), Vector2(-9, -3)]), Color("#8d9693"))
	n.draw_line(Vector2(-9, -1), Vector2(9, -1), Color("#2c2f36"), 1.0)
	n.draw_line(Vector2(-3, -5), Vector2(1, -4), Color("#6e7674"), 1.0)
	var here := wanted(k)
	var going := float(spots[k]["leaving"])
	var tex := picture(k)
	var top := -4.0
	if tex != null and (here or going > 0.0):
		# Laid flat on the slab: a thread's ring seen from above at a slant, a part lying across it.
		var size := tex.get_size()
		# (A part's picture is in the new look's pixels, one to a window pixel: 0.3 of them to one of ours is three
		# quarters of its true size, so the longest limbs still lie on the slab. Version 121.)
		var squash := Vector2(0.5, 0.3) if SwingBuild.FITTINGS.has(str(spots[k]["id"])) else Vector2(0.3, 0.3)
		var w := roundf(size.x * squash.x)
		var h := maxf(roundf(size.y * squash.y), 3.0)
		top = -3.0 - h
		var box := Rect2(Vector2(-roundf(w * 0.5), top), Vector2(w, h))
		var gone := 1.0 - going / LEAVES
		n.draw_colored_polygon(PackedVector2Array([Vector2(-w * 0.5, -3), Vector2(w * 0.5, -3), Vector2(w * 0.5 - 1, -2), Vector2(-w * 0.5 + 1, -2)]),
			Color(0.1, 0.1, 0.13, 0.5 if here else 0.5 * (1.0 - gone)))
		if here:
			n.draw_texture_rect(tex, box, false)
		if going > 0.0:
			# (With two players the thing still lies there for the other: what the first took rises off it.)
			n.draw_texture_rect(tex, Rect2(box.position - Vector2(0, roundf(RISES * gone)), box.size), false, Color(1, 1, 1, 1.0 - gone))
	# The glint: a small four-pointed star at its top right, for a moment.
	var g := fmod(clock + float(k) * 0.6, GLINT_EVERY)
	if here and g < 0.24:
		var s := 2.0 if g < 0.12 else 1.0
		var c := Vector2(5, top)
		var col := Color(1.0, 0.97, 0.85, 0.95)
		n.draw_line(c - Vector2(s, 0), c + Vector2(s, 0), col, 1.0)
		n.draw_line(c - Vector2(0, s), c + Vector2(0, s), col, 1.0)
	n.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
