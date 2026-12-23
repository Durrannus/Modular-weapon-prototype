extends RefCounted
## Where a land's four unique weapon parts lie (the Game Bible, Loot tab): "The four Highlands uniques (Cairn Head,
## Faultline Blade, Cliffstone Limbs, Geode Crystal) are shuffled across about 10 hard-to-reach chest spots each world.
## Spots without a unique hold other good loot (hidden-chest odds). One of each per world in co-op."
##
## The spots (Claude's list, until the Deep Quarry is built): the chest in Echo Gorge's alcove, in Cairn Field's vault
## and in the Fault's cavern (each says "unique" in the chest plan), and seven of the hidden rooms behind fake walls far
## out, picked by the land's number. A chest that has a unique holds it in place of the weapon part it would have had,
## and everything else a hidden room's chest holds.
##
## Worked out while the land is laid, on its thread: plain values only. Its dice are its own. What was dealt is kept in
## the world's save, so a later version with more spots never moves one; a world saved before this deals its four over
## the chests nobody has opened yet, so none is lost in one that stands open.

const SwingBuild := preload("res://scripts/weapon/swing_build.gd")

const SPOTS := 10
const FAR_OUT := 110.0               # a hidden room this far from the cave mouth is hard to reach (tiles) ...
const APART := 24.0                  # ... and no two that are picked are nearer each other than this, where the land allows


## The numbers of the chests that can hold one, in an order of their own.
static func spots(chest_plan: Array, home: Vector2, seed_value: int) -> Array:
	var out: Array = []
	var at: Array = []
	for c in chest_plan:
		if c.has("unique"):
			out.append(int(c["id"]))
			at.append(Vector2(c["tile"]))
	var rooms: Array = chest_plan.filter(func(c): return str(c["kind"]) == "hidden" and not c.has("unique") and Vector2(c["tile"]).distance_to(home) >= FAR_OUT)
	_shuffle(rooms, _dice(seed_value, "the hidden rooms"))
	for near: float in [APART, 0.0]:
		for c in rooms:
			if out.size() >= SPOTS:
				break
			if not (int(c["id"]) in out) and not at.any(func(o): return o.distance_to(Vector2(c["tile"])) < near):
				out.append(int(c["id"]))
				at.append(Vector2(c["tile"]))
	return out


## Which chest each lies in: {part: the chest's number}. `saved`: what this world's save says was dealt; `opened`: the
## numbers of its chests that stand open.
static func deal(chest_plan: Array, home: Vector2, seed_value: int, saved = null, opened = null) -> Dictionary:
	var ids := {}
	for c in chest_plan:
		ids[int(c["id"])] = true
	var out := {}
	if saved is Dictionary:
		for part in SwingBuild.UNIQUE_PARTS:
			var id = (saved as Dictionary).get(part)
			if (id is float or id is int) and ids.has(int(id)) and not (int(id) in out.values()):
				out[part] = int(id)
	var shut := func(id: int) -> bool: return not (opened is Array) or not (opened as Array).any(func(o): return (o is float or o is int) and int(o) == id)
	var free: Array = spots(chest_plan, home, seed_value)
	_shuffle(free, _dice(seed_value, "the uniques"))
	# (with every one of the ten open: any hidden room that is not)
	free.append_array(chest_plan.filter(func(c): return str(c["kind"]) == "hidden").map(func(c): return int(c["id"])))
	for part in SwingBuild.UNIQUE_PARTS:
		if out.has(part):
			continue
		for id: int in free:
			if not (id in out.values()) and shut.call(id):
				out[part] = id
				break
	return out


## Puts them in their chests.
static func place(chest_plan: Array, dealt: Dictionary) -> void:
	for part in dealt:
		for c in chest_plan:
			if int(c["id"]) == int(dealt[part]):
				c["part"] = part


static func _dice(seed_value: int, what: String) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed_value, what])
	return rng


static func _shuffle(rows: Array, rng: RandomNumberGenerator) -> void:
	for i in range(rows.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t = rows[i]
		rows[i] = rows[j]
		rows[j] = t
