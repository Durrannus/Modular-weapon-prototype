extends RefCounted
## GRANITE: the dark, blocky rock that only a bronze pickaxe breaks (the version after 143).
##
## The Game Bible: "Granite sits in pockets and shells all over and only a bronze pick mines it (a hard gate)."
## "Granite hides sealed pockets with better chests and found parts, and hidden rooms players spotted but couldn't
## reach. The way to Hollowoak Forest is not behind granite." "No tool tier is ever a key except the bronze pick."
##
## Where it is: `LandMap.granite`, tile number -> true, over tiles that stay plain ROCK in the land's kinds, so what
## you walk into, the light, the enemies' way-finding and the maps have nothing new to know. `lay` works it out every
## time a world is opened, from the land as it was made, before a save's digging is done to it again: no save holds it,
## the land's maker is untouched (no older world is laid out again), and what somebody dug in an older world stays dug.
##   - SHELLS: round about half of the places sealed in the rock farther than SHELL_FROM from the cave, SHELL_THICK
##     tiles thick all round, and the thin wall that is a hidden room's door. One with a hidden chest keeps it, and the chest holds more (`richer`).
##   - POCKETS: lumps of it here and there in the rock by open ground, one to about every POCKET_EACH x POCKET_EACH
##     tiles, so you meet it, and learn it, long before you have bronze.
## Never on ore, near the cave (NEAR), in or by a named place, by a wall you are meant to dig, or on rock kept for good.
##
## How it looks is granite_paint.gd; what a pickaxe does to it is tools.gd (`_strike`); crushed granite is an item.
## Claude's choices: all the numbers here; about half the sealed places; that granite gives crushed granite (the Bible's
## Ironhide potion will want it) and never plain stone; what a richer chest holds.

const LandMap := preload("res://scripts/highlands/land_map.gd")
const WorldGen := preload("res://scripts/highlands/world_gen.gd")

const NEAR := 45.0                 # tiles from the cave: no granite nearer
const SHELL_FROM := 60.0
const SHELL_SHARE := 0.5
const SHELL_FEWEST := 7            # the smaller form of the land has fewer rooms in its rock: at least this many of those with a chest have a shell
const SHELL_THICK := 2
const POCKET_EACH := 44
const POCKET_R := [1.7, 3.4]       # a lump's least and most half-width, in tiles
const SITE_ROOM := 9.0             # tiles past a named place's own half-width that stay plain rock
static var RICH_COINS := 1.5       # a chest behind granite holds this many times the coins and Memory
const CRACK_ROOM := 14.0           # tiles from the Fault's crack that stay plain rock
const MAKE := "bronze"             # the least pickaxe that breaks it (`breaks`)
const WORDS := "Granite. Only a bronze pickaxe or better breaks it."


## Works out the granite of land `m` (as it was made and stamped, not yet dug again) and makes the chests behind it
## richer. `plain` are tiles that must stay plain rock (walls and rubble the player is meant to dig).
static func lay(m: LandMap, chest_plan: Array, plain: Array = []) -> void:
	var out := {}
	var cave := Vector2(LandMap.MID + 0.5, LandMap.MID + 0.5)
	var keep_off := _named(m)
	var soft := {}
	for t in plain:
		if t is Vector2i:
			soft[t] = true
	# The shells.
	var chests := {}
	for c in chest_plan:
		if str(c.get("kind", "")) == "hidden":
			chests[int(c["pocket"])] = c
	var share := _share(m, chests, keep_off)
	for v: Dictionary in m.veils:
		var pocket := int(v.get("pocket", -1))
		if pocket < 0 or pocket >= m.pockets.size():
			continue
		var at: Vector2 = m.pockets[pocket]["at"]
		if at.distance_to(cave) < SHELL_FROM or _near_named(at, keep_off) or _hash(m, pocket, 1) >= share:
			continue
		var tiles: PackedInt32Array = v["tiles"]
		var inside := {}
		for k in tiles:
			inside[int(k)] = true
		var ring := {}
		for k in tiles:
			var at_t := LandMap.tile(int(k))
			var tx := at_t.x
			var ty := at_t.y
			for j in range(-SHELL_THICK, SHELL_THICK + 1):
				for i in range(-SHELL_THICK, SHELL_THICK + 1):
					var q := LandMap.key(tx + i, ty + j)
					if not inside.has(q):
						ring[q] = true
		var whole := {}
		for q in ring:
			var t := LandMap.tile(int(q))
			# (Ore in the shell is under granite too, or it would be a door for any pickaxe.)
			if m.is_rock(t.x, t.y) and not m.veil_of.has(q) and not m.fixed(t.x, t.y):
				whole[q] = true
		var at_door := false
		# (A hidden room lies right behind a thin wall by open ground: that wall is its door, and is granite as well.)
		for k in tiles:
			var t := LandMap.tile(int(k))
			for s: Vector2i in [Vector2i(0, 1), Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, -1)]:
				var q := LandMap.key(t.x + s.x, t.y + s.y)
				if not inside.has(q) and not whole.has(q) and m.walkable(t.x + s.x, t.y + s.y):
					whole[int(k)] = true
					at_door = at_door or soft.has(t)
		# (A chest that stands in the door itself cannot be walled in.)
		if at_door and m.form != WorldGen.FIRST:
			continue
		out.merge(whole)
		if chests.has(pocket):
			_richer(chests[pocket])
	# The pockets.
	var r: Rect2i = m.region if m.region.size.x > 0 else Rect2i(0, 0, LandMap.SIZE, LandMap.SIZE)
	for cy in range(floori(r.position.y / float(POCKET_EACH)), floori(r.end.y / float(POCKET_EACH)) + 1):
		for cx in range(floori(r.position.x / float(POCKET_EACH)), floori(r.end.x / float(POCKET_EACH)) + 1):
			var id := cy * 1000 + cx
			var mid := _edge_of(m, Vector2i(cx, cy) * POCKET_EACH, id)
			if mid == LandMap.NOWHERE or Vector2(mid).distance_to(cave) < NEAR + 4.0 or _near_named(Vector2(mid), keep_off):
				continue
			var rx := lerpf(POCKET_R[0], POCKET_R[1], _hash(m, id, 5))
			var ry := lerpf(POCKET_R[0], POCKET_R[1], _hash(m, id, 6)) * 0.8
			for j in range(-4, 5):
				for i in range(-4, 5):
					var t := mid + Vector2i(i, j)
					var rag := 0.8 + 0.4 * _hash(m, t.y * 768 + t.x, 7)          # (dice, not a tile's number: it must stay as it was if `LandMap.key` ever counts another way)
					if Vector2(float(i) / rx, float(j) / ry).length() > rag:
						continue
					if m.kind(t.x, t.y) != LandMap.ROCK or m.fixed(t.x, t.y) or m.veil_of.has(LandMap.key(t.x, t.y)) or soft.has(t) \
							or Vector2(t).distance_to(cave) < NEAR:
						continue
					out[LandMap.key(t.x, t.y)] = true
	for t: Vector2i in soft:
		out.erase(LandMap.key(t.x, t.y))
	m.granite = out


## The share of the sealed places with a shell: SHELL_SHARE, and on the smaller form as many as SHELL_FEWEST with a chest take.
static func _share(m: LandMap, chests: Dictionary, keep_off: Array) -> float:
	if m.form == WorldGen.FIRST:
		return SHELL_SHARE
	var cave := Vector2(LandMap.MID + 0.5, LandMap.MID + 0.5)
	var each: Array = []
	for pocket: int in chests:
		var at: Vector2 = m.pockets[pocket]["at"]
		if at.distance_to(cave) >= SHELL_FROM and not _near_named(at, keep_off):
			each.append(_hash(m, pocket, 1))
	each.sort()
	return maxf(SHELL_SHARE, 1.0 if each.size() <= SHELL_FEWEST else float(each[SHELL_FEWEST]))


## A tile of rock beside open ground in the square of land at `from`: the middle of its lump. (-1, -1): it has none.
static func _edge_of(m: LandMap, from: Vector2i, id: int) -> Vector2i:
	for n in 24:
		var t := from + Vector2i(int(_hash(m, id, 20 + n * 2) * float(POCKET_EACH)), int(_hash(m, id, 21 + n * 2) * float(POCKET_EACH)))
		if m.kind(t.x, t.y) != LandMap.ROCK or m.fixed(t.x, t.y):
			continue
		for s: Vector2i in [Vector2i(0, 1), Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, -1), Vector2i(0, 2), Vector2i(2, 0), Vector2i(-2, 0)]:
			if m.walkable(t.x + s.x, t.y + s.y):
				return t
	return LandMap.NOWHERE


## The named places: [middle, how far round it stays plain rock].
static func _named(m: LandMap) -> Array:
	var out: Array = []
	for name in m.sites:
		var site: Dictionary = m.sites[name]
		var r := 8.0
		if site.has("pocket") and int(site["pocket"]) >= 0 and int(site["pocket"]) < m.pockets.size():
			var p: Dictionary = m.pockets[int(site["pocket"])]
			r = maxf(float(p.get("rx", 8.0)), float(p.get("ry", 8.0)))
			out.append([p["at"], r + SITE_ROOM])
		if site.get("at") is Vector2:
			out.append([site["at"], r + SITE_ROOM])
		# The Fault is a long crack with falls of rock across it that any pickaxe must get through: all of it stays plain.
		var line: Array = site.get("line", [])
		for i in range(1, line.size()):
			var long: float = (line[i - 1] as Vector2).distance_to(line[i])
			for n in ceili(long / 4.0) + 1:
				out.append([(line[i - 1] as Vector2).lerp(line[i], minf(float(n) * 4.0 / maxf(long, 1.0), 1.0)), CRACK_ROOM])
	return out


static func _near_named(at: Vector2, named: Array) -> bool:
	for n in named:
		if at.distance_to(n[0]) < float(n[1]):
			return true
	return false


static func _richer(c: Dictionary) -> void:
	c["granite"] = true
	c["coins"] = roundi(float(c["coins"]) * RICH_COINS)
	c["memory"] = roundi(float(c["memory"]) * RICH_COINS)
	(c["items"] as Array).append(["bronze_bar", 1])


## 0 to 1, always the same for one land and one number.
static func _hash(m: LandMap, id: int, salt: int) -> float:
	return float(WorldGen._mix(int(m.seed_value) & 0xffffffff, id, 7700 + salt) & 0xffff) / 65536.0


## May a pickaxe of this make break it? One whose blow is worth at least a bronze one's (tools.gd POWER, which it is
## handed): iron does, and whatever comes after it.
static func breaks(make: String, power: Dictionary) -> bool:
	return power.has(make) and float(power[make]) >= float(power[MAKE])
